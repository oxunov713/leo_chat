package auth

import (
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math/big"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"
)

var ErrProviderNotConfigured = errors.New("identity provider is not configured")

type identityClaims struct {
	Subject       string
	Email         string
	EmailVerified bool
	FirstName     string
	LastName      string
	Username      string
	Nonce         string
}
type jwtHeader struct {
	Alg string `json:"alg"`
	Kid string `json:"kid"`
}
type jwks struct {
	Keys []struct {
		Kid string `json:"kid"`
		Kty string `json:"kty"`
		N   string `json:"n"`
		E   string `json:"e"`
		Crv string `json:"crv"`
		X   string `json:"x"`
		Y   string `json:"y"`
	} `json:"keys"`
}
type oidcClaims struct {
	Issuer            string `json:"iss"`
	Subject           string `json:"sub"`
	Audience          any    `json:"aud"`
	Expires           int64  `json:"exp"`
	Issued            int64  `json:"iat"`
	NotBefore         int64  `json:"nbf"`
	Email             string `json:"email"`
	EmailVerified     any    `json:"email_verified"`
	Name              string `json:"name"`
	GivenName         string `json:"given_name"`
	FamilyName        string `json:"family_name"`
	PreferredUsername string `json:"preferred_username"`
	Nonce             string `json:"nonce"`
}

func (s *Service) ProviderLogin(ctx context.Context, provider, token, nonce, username, userAgent string) (Tokens, error) {
	provider = strings.ToLower(strings.TrimSpace(provider))
	token = strings.TrimSpace(token)
	if token == "" {
		return Tokens{}, ErrInvalidCredentials
	}
	var c identityClaims
	var err error
	switch provider {
	case "google", "apple", "telegram":
		c, err = verifyOIDC(ctx, provider, token, nonce)
	case "facebook":
		c, err = verifyFacebook(ctx, token)
	default:
		return Tokens{}, ErrInvalidInput
	}
	if err != nil {
		return Tokens{}, err
	}
	user, err := s.repo.FindOrCreateProviderUser(ctx, provider, c.Subject, c.Email, c.EmailVerified, c.FirstName, c.LastName, firstNonEmpty(username, c.Username))
	if isUniqueViolation(err) {
		return Tokens{}, ErrConflict
	}
	if err != nil {
		return Tokens{}, fmt.Errorf("resolve provider identity: %w", err)
	}
	return s.issue(ctx, user, userAgent)
}

// TelegramCodeLogin exchanges a native-app authorization code on the server so
// the Telegram client secret never has to be shipped in a mobile binary.
func (s *Service) TelegramCodeLogin(ctx context.Context, code, codeVerifier, redirectURI, nonce, userAgent string) (Tokens, error) {
	code = strings.TrimSpace(code)
	codeVerifier = strings.TrimSpace(codeVerifier)
	redirectURI = strings.TrimSpace(redirectURI)
	nonce = strings.TrimSpace(nonce)
	clientID := strings.TrimSpace(os.Getenv("TELEGRAM_CLIENT_ID"))
	clientSecret := strings.TrimSpace(os.Getenv("TELEGRAM_CLIENT_SECRET"))
	if clientID == "" || clientSecret == "" {
		return Tokens{}, ErrProviderNotConfigured
	}
	if code == "" || len(code) > 4096 || len(codeVerifier) < 43 || len(codeVerifier) > 128 || len(redirectURI) > 2048 || nonce == "" || len(nonce) > 256 {
		return Tokens{}, ErrInvalidCredentials
	}
	parsedRedirect, err := url.Parse(redirectURI)
	if err != nil || parsedRedirect.Scheme == "" {
		return Tokens{}, ErrInvalidCredentials
	}

	form := url.Values{
		"grant_type":    {"authorization_code"},
		"code":          {code},
		"redirect_uri":  {redirectURI},
		"client_id":     {clientID},
		"code_verifier": {codeVerifier},
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, "https://oauth.telegram.org/token", strings.NewReader(form.Encode()))
	if err != nil {
		return Tokens{}, fmt.Errorf("create Telegram token request: %w", err)
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	req.SetBasicAuth(clientID, clientSecret)
	resp, err := (&http.Client{Timeout: 8 * time.Second}).Do(req)
	if err != nil {
		return Tokens{}, fmt.Errorf("exchange Telegram authorization code: %w", err)
	}
	defer resp.Body.Close()
	if resp.StatusCode < http.StatusOK || resp.StatusCode >= http.StatusMultipleChoices {
		return Tokens{}, ErrInvalidCredentials
	}
	var tokenResponse struct {
		IDToken string `json:"id_token"`
	}
	if err := json.NewDecoder(io.LimitReader(resp.Body, 1<<20)).Decode(&tokenResponse); err != nil || strings.TrimSpace(tokenResponse.IDToken) == "" {
		return Tokens{}, ErrInvalidCredentials
	}
	return s.ProviderLogin(ctx, "telegram", tokenResponse.IDToken, nonce, "", userAgent)
}

func verifyOIDC(ctx context.Context, provider, token, nonce string) (identityClaims, error) {
	clientID, issuer, jwksURL := "", "", ""
	switch provider {
	case "google":
		clientID = os.Getenv("GOOGLE_CLIENT_ID")
		issuer = "https://accounts.google.com"
		jwksURL = "https://www.googleapis.com/oauth2/v3/certs"
	case "apple":
		clientID = os.Getenv("APPLE_CLIENT_ID")
		issuer = "https://appleid.apple.com"
		jwksURL = "https://appleid.apple.com/auth/keys"
	case "telegram":
		clientID = os.Getenv("TELEGRAM_CLIENT_ID")
		issuer = "https://oauth.telegram.org"
		jwksURL = "https://oauth.telegram.org/.well-known/jwks.json"
	}
	if strings.TrimSpace(clientID) == "" {
		return identityClaims{}, ErrProviderNotConfigured
	}
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return identityClaims{}, ErrInvalidCredentials
	}
	hb, e := base64.RawURLEncoding.DecodeString(parts[0])
	if e != nil {
		return identityClaims{}, ErrInvalidCredentials
	}
	var header jwtHeader
	if json.Unmarshal(hb, &header) != nil || (header.Alg != "RS256" && header.Alg != "ES256") {
		return identityClaims{}, ErrInvalidCredentials
	}
	var keys jwks
	if e = getJSON(ctx, jwksURL, &keys); e != nil {
		return identityClaims{}, ErrProviderNotConfigured
	}
	var key *struct {
		Kid string `json:"kid"`
		Kty string `json:"kty"`
		N   string `json:"n"`
		E   string `json:"e"`
		Crv string `json:"crv"`
		X   string `json:"x"`
		Y   string `json:"y"`
	}
	for i := range keys.Keys {
		if keys.Keys[i].Kid == header.Kid {
			key = &keys.Keys[i]
			break
		}
	}
	if key == nil || !verifyJWTSignature(parts, header.Alg, key) {
		return identityClaims{}, ErrInvalidCredentials
	}
	pb, e := base64.RawURLEncoding.DecodeString(parts[1])
	if e != nil {
		return identityClaims{}, ErrInvalidCredentials
	}
	var c oidcClaims
	if json.Unmarshal(pb, &c) != nil || c.Subject == "" || !validAudience(c.Audience, clientID) || c.Expires <= time.Now().Unix() || c.Issued > time.Now().Add(time.Minute).Unix() || (c.NotBefore != 0 && c.NotBefore > time.Now().Unix()) {
		return identityClaims{}, ErrInvalidCredentials
	}
	if provider == "google" {
		if c.Issuer != "https://accounts.google.com" && c.Issuer != "accounts.google.com" {
			return identityClaims{}, ErrInvalidCredentials
		}
	} else if c.Issuer != issuer {
		return identityClaims{}, ErrInvalidCredentials
	}
	if nonce != "" {
		hashed := sha256.Sum256([]byte(nonce))
		want := fmt.Sprintf("%x", hashed)
		if subtle.ConstantTimeCompare([]byte(c.Nonce), []byte(nonce)) != 1 && subtle.ConstantTimeCompare([]byte(c.Nonce), []byte(want)) != 1 {
			return identityClaims{}, ErrInvalidCredentials
		}
	}
	verified := false
	switch v := c.EmailVerified.(type) {
	case bool:
		verified = v
	case string:
		verified = strings.EqualFold(v, "true")
	}
	firstName := firstNonEmpty(c.GivenName, c.Name)
	return identityClaims{Subject: c.Subject, Email: strings.ToLower(strings.TrimSpace(c.Email)), EmailVerified: verified, FirstName: firstName, LastName: c.FamilyName, Username: c.PreferredUsername, Nonce: c.Nonce}, nil
}
func verifyJWTSignature(parts []string, alg string, key *struct {
	Kid string `json:"kid"`
	Kty string `json:"kty"`
	N   string `json:"n"`
	E   string `json:"e"`
	Crv string `json:"crv"`
	X   string `json:"x"`
	Y   string `json:"y"`
}) bool {
	sig, e := base64.RawURLEncoding.DecodeString(parts[2])
	if e != nil {
		return false
	}
	sum := sha256.Sum256([]byte(parts[0] + "." + parts[1]))
	switch alg {
	case "RS256":
		if key.Kty != "RSA" {
			return false
		}
		nb, e := base64.RawURLEncoding.DecodeString(key.N)
		if e != nil {
			return false
		}
		eb, e := base64.RawURLEncoding.DecodeString(key.E)
		if e != nil {
			return false
		}
		ex := 0
		for _, b := range eb {
			ex = ex<<8 | int(b)
		}
		return rsa.VerifyPKCS1v15(&rsa.PublicKey{N: new(big.Int).SetBytes(nb), E: ex}, crypto.SHA256, sum[:], sig) == nil
	case "ES256":
		if key.Kty != "EC" || key.Crv != "P-256" || len(sig) != 64 {
			return false
		}
		xb, e := base64.RawURLEncoding.DecodeString(key.X)
		if e != nil {
			return false
		}
		yb, e := base64.RawURLEncoding.DecodeString(key.Y)
		if e != nil {
			return false
		}
		return ecdsa.Verify(&ecdsa.PublicKey{Curve: elliptic.P256(), X: new(big.Int).SetBytes(xb), Y: new(big.Int).SetBytes(yb)}, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:]))
	}
	return false
}
func validAudience(a any, expected string) bool {
	switch v := a.(type) {
	case string:
		return v == expected
	case []any:
		for _, x := range v {
			if s, ok := x.(string); ok && s == expected {
				return true
			}
		}
	}
	return false
}
func getJSON(ctx context.Context, rawURL string, target any) error {
	req, e := http.NewRequestWithContext(ctx, http.MethodGet, rawURL, nil)
	if e != nil {
		return e
	}
	client := &http.Client{Timeout: 6 * time.Second}
	resp, e := client.Do(req)
	if e != nil {
		return e
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("identity endpoint status %d", resp.StatusCode)
	}
	return json.NewDecoder(io.LimitReader(resp.Body, 1<<20)).Decode(target)
}
func verifyFacebook(ctx context.Context, token string) (identityClaims, error) {
	appID, secret, version := strings.TrimSpace(os.Getenv("FACEBOOK_APP_ID")), strings.TrimSpace(os.Getenv("FACEBOOK_APP_SECRET")), strings.TrimSpace(os.Getenv("FACEBOOK_GRAPH_API_VERSION"))
	if appID == "" || secret == "" || version == "" {
		return identityClaims{}, ErrProviderNotConfigured
	}
	base := "https://graph.facebook.com/" + url.PathEscape(version)
	debugURL := base + "/debug_token?input_token=" + url.QueryEscape(token) + "&access_token=" + url.QueryEscape(appID+"|"+secret)
	var debug struct {
		Data struct {
			AppID     string `json:"app_id"`
			UserID    string `json:"user_id"`
			IsValid   bool   `json:"is_valid"`
			ExpiresAt int64  `json:"expires_at"`
		} `json:"data"`
	}
	if e := getJSON(ctx, debugURL, &debug); e != nil {
		return identityClaims{}, ErrInvalidCredentials
	}
	if !debug.Data.IsValid || debug.Data.AppID != appID || debug.Data.UserID == "" || (debug.Data.ExpiresAt != 0 && debug.Data.ExpiresAt <= time.Now().Unix()) {
		return identityClaims{}, ErrInvalidCredentials
	}
	profileURL := base + "/me?fields=id,first_name,last_name,name,email&access_token=" + url.QueryEscape(token)
	var profile struct {
		ID    string `json:"id"`
		First string `json:"first_name"`
		Last  string `json:"last_name"`
		Name  string `json:"name"`
		Email string `json:"email"`
	}
	if e := getJSON(ctx, profileURL, &profile); e != nil || profile.ID != debug.Data.UserID {
		return identityClaims{}, ErrInvalidCredentials
	}
	if profile.First == "" && profile.Name != "" {
		profile.First = profile.Name
	}
	return identityClaims{Subject: profile.ID, Email: strings.ToLower(profile.Email), EmailVerified: profile.Email != "", FirstName: profile.First, LastName: profile.Last}, nil
}
func firstNonEmpty(values ...string) string {
	for _, v := range values {
		if strings.TrimSpace(v) != "" {
			return strings.TrimSpace(v)
		}
	}
	return ""
}
