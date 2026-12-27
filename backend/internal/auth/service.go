package auth

import (
	"context"
	"crypto/hmac"
	"crypto/pbkdf2"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net/mail"
	"regexp"
	"strconv"
	"strings"
	"time"
)

var (
	ErrInvalidCredentials = errors.New("invalid email or password")
	ErrConflict           = errors.New("email or username already exists")
	ErrInvalidInput       = errors.New("invalid input")
	ErrInvalidToken       = errors.New("invalid or expired token")
	ErrNotFound           = errors.New("user not found")
)

var usernamePattern = regexp.MustCompile(`^[A-Za-z0-9_]{3,32}$`)

const passwordIterations = 600_000

type User struct {
	ID        string    `json:"id"`
	Username  string    `json:"username"`
	FirstName string    `json:"first_name"`
	LastName  string    `json:"last_name"`
	Bio       string    `json:"bio"`
	AvatarURL *string   `json:"avatar_url"`
	CreatedAt time.Time `json:"created_at"`
}

type Tokens struct {
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	TokenType    string `json:"token_type"`
	ExpiresIn    int64  `json:"expires_in"`
	User         User   `json:"user"`
}

type RegisterInput struct {
	Email     string
	Password  string
	Username  string
	FirstName string
	LastName  string
}

type Repository interface {
	CreateUser(context.Context, User, string, string) error
	FindUserByEmail(context.Context, string) (User, string, error)
	FindUserByID(context.Context, string) (User, error)
	CreateRefreshSession(context.Context, string, string, []byte, time.Time, string) error
	RotateRefreshSession(context.Context, []byte, string, []byte, time.Time, string) (User, error)
	RevokeRefreshSession(context.Context, []byte) error
	UpdateProfile(context.Context, string, *string, *string, *string, *string) (User, error)
	FindOrCreateProviderUser(context.Context, string, string, string, bool, string, string, string) (User, error)
}

type Service struct {
	repo       Repository
	secret     []byte
	accessTTL  time.Duration
	refreshTTL time.Duration
}

func New(repo Repository, secret string, accessTTL, refreshTTL time.Duration) (*Service, error) {
	if len(secret) < 32 || accessTTL <= 0 || refreshTTL <= accessTTL {
		return nil, errors.New("auth configuration is invalid")
	}
	return &Service{repo: repo, secret: []byte(secret), accessTTL: accessTTL, refreshTTL: refreshTTL}, nil
}

func (s *Service) Profile(ctx context.Context, userID string) (User, error) {
	return s.repo.FindUserByID(ctx, userID)
}

func (s *Service) UpdateProfile(ctx context.Context, userID string, username, firstName, lastName, bio *string) (User, error) {
	if username != nil {
		*username = strings.ToLower(strings.TrimSpace(*username))
		if !usernamePattern.MatchString(*username) {
			return User{}, ErrInvalidInput
		}
	}
	if firstName != nil {
		*firstName = strings.TrimSpace(*firstName)
		if *firstName == "" || len(*firstName) > 80 {
			return User{}, ErrInvalidInput
		}
	}
	if lastName != nil {
		*lastName = strings.TrimSpace(*lastName)
		if len(*lastName) > 80 {
			return User{}, ErrInvalidInput
		}
	}
	if bio != nil {
		*bio = strings.TrimSpace(*bio)
		if len(*bio) > 500 {
			return User{}, ErrInvalidInput
		}
	}
	user, err := s.repo.UpdateProfile(ctx, userID, username, firstName, lastName, bio)
	if isUniqueViolation(err) {
		return User{}, ErrConflict
	}
	return user, err
}
func (s *Service) Register(ctx context.Context, in RegisterInput, userAgent string) (Tokens, error) {
	in.Email = strings.ToLower(strings.TrimSpace(in.Email))
	in.Username = strings.ToLower(strings.TrimSpace(in.Username))
	in.FirstName = strings.TrimSpace(in.FirstName)
	in.LastName = strings.TrimSpace(in.LastName)
	parsed, err := mail.ParseAddress(in.Email)
	if err != nil || parsed.Address != in.Email || !usernamePattern.MatchString(in.Username) || in.FirstName == "" || len(in.FirstName) > 80 || len(in.LastName) > 80 || len(in.Password) < 10 || len(in.Password) > 256 {
		return Tokens{}, ErrInvalidInput
	}
	passwordHash, err := hashPassword(in.Password)
	if err != nil {
		return Tokens{}, fmt.Errorf("hash password: %w", err)
	}
	id, err := newID()
	if err != nil {
		return Tokens{}, err
	}
	user := User{ID: id, Username: in.Username, FirstName: in.FirstName, LastName: in.LastName, CreatedAt: time.Now().UTC()}
	if err := s.repo.CreateUser(ctx, user, in.Email, passwordHash); err != nil {
		if isUniqueViolation(err) {
			return Tokens{}, ErrConflict
		}
		return Tokens{}, fmt.Errorf("create user: %w", err)
	}
	return s.issue(ctx, user, userAgent)
}

func (s *Service) Login(ctx context.Context, email, password, userAgent string) (Tokens, error) {
	email = strings.ToLower(strings.TrimSpace(email))
	user, passwordHash, err := s.repo.FindUserByEmail(ctx, email)
	if errors.Is(err, ErrNotFound) || (err == nil && (passwordHash == "" || !verifyPassword(passwordHash, password))) {
		return Tokens{}, ErrInvalidCredentials
	}
	if err != nil {
		return Tokens{}, fmt.Errorf("find account: %w", err)
	}
	return s.issue(ctx, user, userAgent)
}

func (s *Service) Refresh(ctx context.Context, refreshToken, userAgent string) (Tokens, error) {
	if refreshToken == "" {
		return Tokens{}, ErrInvalidToken
	}
	oldHash := tokenHash(refreshToken)
	newRefresh, err := randomToken(32)
	if err != nil {
		return Tokens{}, err
	}
	newHash := tokenHash(newRefresh)
	expires := time.Now().UTC().Add(s.refreshTTL)
	newSessionID, err := newID()
	if err != nil {
		return Tokens{}, err
	}
	user, err := s.repo.RotateRefreshSession(ctx, oldHash, newSessionID, newHash, expires, userAgent)
	if errors.Is(err, ErrInvalidToken) {
		return Tokens{}, ErrInvalidToken
	}
	if err != nil {
		return Tokens{}, fmt.Errorf("rotate refresh session: %w", err)
	}
	accessToken, err := s.signAccess(user.ID, time.Now().UTC())
	if err != nil {
		return Tokens{}, err
	}
	return Tokens{AccessToken: accessToken, RefreshToken: newRefresh, TokenType: "Bearer", ExpiresIn: int64(s.accessTTL.Seconds()), User: user}, nil
}

func (s *Service) Logout(ctx context.Context, refreshToken string) error {
	if refreshToken == "" {
		return nil
	}
	return s.repo.RevokeRefreshSession(ctx, tokenHash(refreshToken))
}

func (s *Service) Authenticate(accessToken string) (string, error) {
	parts := strings.Split(accessToken, ".")
	if len(parts) != 3 || parts[0] != "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9" {
		return "", ErrInvalidToken
	}
	unsigned := parts[0] + "." + parts[1]
	mac := hmac.New(sha256.New, s.secret)
	_, _ = mac.Write([]byte(unsigned))
	signature, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil || !hmac.Equal(signature, mac.Sum(nil)) {
		return "", ErrInvalidToken
	}
	payload, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return "", ErrInvalidToken
	}
	var claims struct {
		Issuer   string `json:"iss"`
		Subject  string `json:"sub"`
		Audience string `json:"aud"`
		Expires  int64  `json:"exp"`
	}
	if json.Unmarshal(payload, &claims) != nil || claims.Issuer != "leo-chat" || claims.Audience != "leo-chat-client" || claims.Subject == "" || claims.Expires <= time.Now().Unix() {
		return "", ErrInvalidToken
	}
	return claims.Subject, nil
}

func (s *Service) issue(ctx context.Context, user User, userAgent string) (Tokens, error) {
	refreshToken, err := randomToken(32)
	if err != nil {
		return Tokens{}, err
	}
	sessionID, err := newID()
	if err != nil {
		return Tokens{}, err
	}
	if err := s.repo.CreateRefreshSession(ctx, user.ID, sessionID, tokenHash(refreshToken), time.Now().UTC().Add(s.refreshTTL), userAgent); err != nil {
		return Tokens{}, fmt.Errorf("save refresh session: %w", err)
	}
	accessToken, err := s.signAccess(user.ID, time.Now().UTC())
	if err != nil {
		return Tokens{}, err
	}
	return Tokens{AccessToken: accessToken, RefreshToken: refreshToken, TokenType: "Bearer", ExpiresIn: int64(s.accessTTL.Seconds()), User: user}, nil
}

func (s *Service) signAccess(userID string, now time.Time) (string, error) {
	header := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`))
	claims, err := json.Marshal(map[string]any{"iss": "leo-chat", "sub": userID, "aud": "leo-chat-client", "iat": now.Unix(), "exp": now.Add(s.accessTTL).Unix()})
	if err != nil {
		return "", err
	}
	payload := base64.RawURLEncoding.EncodeToString(claims)
	unsigned := header + "." + payload
	mac := hmac.New(sha256.New, s.secret)
	_, _ = mac.Write([]byte(unsigned))
	return unsigned + "." + base64.RawURLEncoding.EncodeToString(mac.Sum(nil)), nil
}

func hashPassword(password string) (string, error) {
	salt := make([]byte, 16)
	if _, err := rand.Read(salt); err != nil {
		return "", err
	}
	key, err := pbkdf2.Key(sha256.New, password, salt, passwordIterations, 32)
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("pbkdf2-sha256$%d$%s$%s", passwordIterations, base64.RawStdEncoding.EncodeToString(salt), base64.RawStdEncoding.EncodeToString(key)), nil
}

func verifyPassword(encoded, password string) bool {
	parts := strings.Split(encoded, "$")
	if len(parts) != 4 || parts[0] != "pbkdf2-sha256" {
		return false
	}
	iterations, err := strconv.Atoi(parts[1])
	if err != nil || iterations < 100_000 || iterations > 2_000_000 {
		return false
	}
	salt, err := base64.RawStdEncoding.DecodeString(parts[2])
	if err != nil || len(salt) < 16 {
		return false
	}
	want, err := base64.RawStdEncoding.DecodeString(parts[3])
	if err != nil || len(want) != 32 {
		return false
	}
	got, err := pbkdf2.Key(sha256.New, password, salt, iterations, len(want))
	return err == nil && hmac.Equal(got, want)
}

func tokenHash(raw string) []byte {
	sum := sha256.Sum256([]byte(raw))
	return sum[:]
}

func randomToken(size int) (string, error) {
	buffer := make([]byte, size)
	if _, err := rand.Read(buffer); err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(buffer), nil
}

func newID() (string, error) {
	buffer := make([]byte, 16)
	if _, err := rand.Read(buffer); err != nil {
		return "", err
	}
	buffer[6] = (buffer[6] & 0x0f) | 0x40
	buffer[8] = (buffer[8] & 0x3f) | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", buffer[0:4], buffer[4:6], buffer[6:8], buffer[8:10], buffer[10:16]), nil
}

type uniqueViolation interface{ SQLState() string }

func isUniqueViolation(err error) bool {
	var pgErr uniqueViolation
	return errors.As(err, &pgErr) && pgErr.SQLState() == "23505"
}
