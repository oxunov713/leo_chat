package media

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

// Store persists and serves uploaded audio attachments using Cloudflare R2
// (S3-compatible API with AWS SigV4) when configured, or local disk otherwise.
type Store struct {
	localDir  string
	endpoint  string
	bucket    string
	accessKey string
	secretKey string
	client    *http.Client
}

func NewStoreFromEnv() *Store {
	dir := strings.TrimSpace(os.Getenv("MEDIA_DIR"))
	if dir == "" {
		dir = "./data/media"
	}
	endpoint := strings.TrimRight(strings.TrimSpace(os.Getenv("R2_ENDPOINT")), "/")
	accountID := strings.TrimSpace(os.Getenv("R2_ACCOUNT_ID"))
	if endpoint == "" && accountID != "" {
		endpoint = "https://" + accountID + ".r2.cloudflarestorage.com"
	}
	return &Store{
		localDir:  dir,
		endpoint:  endpoint,
		bucket:    strings.TrimSpace(os.Getenv("R2_BUCKET")),
		accessKey: strings.TrimSpace(os.Getenv("R2_ACCESS_KEY_ID")),
		secretKey: strings.TrimSpace(os.Getenv("R2_SECRET_ACCESS_KEY")),
		client:    &http.Client{Timeout: 30 * time.Second},
	}
}

func (s *Store) UsesR2() bool {
	return s.endpoint != "" && s.bucket != "" && s.accessKey != "" && s.secretKey != ""
}

func (s *Store) Put(ctx context.Context, key, contentType string, data []byte) error {
	if !s.UsesR2() {
		if err := os.MkdirAll(s.localDir, 0700); err != nil {
			return err
		}
		return os.WriteFile(filepath.Join(s.localDir, key), data, 0600)
	}

	req, err := s.signedRequest(ctx, http.MethodPut, key, data, contentType)
	if err != nil {
		return err
	}
	resp, err := s.client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		body, _ := io.ReadAll(io.LimitReader(resp.Body, 512))
		return fmt.Errorf("r2 put status %d: %s", resp.StatusCode, strings.TrimSpace(string(body)))
	}
	return nil
}

func (s *Store) Delete(ctx context.Context, key string) error {
	if !s.UsesR2() {
		return os.Remove(filepath.Join(s.localDir, key))
	}
	req, err := s.signedRequest(ctx, http.MethodDelete, key, nil, "")
	if err != nil {
		return err
	}
	resp, err := s.client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	return nil
}

func (s *Store) Serve(w http.ResponseWriter, r *http.Request, key, contentType, fileName string) {
	safeName := strings.ReplaceAll(fileName, `"`, "")
	w.Header().Set("Content-Type", contentType)
	w.Header().Set("Content-Disposition", `inline; filename="`+safeName+`"`)

	if !s.UsesR2() {
		http.ServeFile(w, r, filepath.Join(s.localDir, key))
		return
	}

	req, err := s.signedRequest(r.Context(), http.MethodGet, key, nil, "")
	if err != nil {
		http.Error(w, "could not fetch audio", http.StatusInternalServerError)
		return
	}
	resp, err := s.client.Do(req)
	if err != nil {
		http.Error(w, "could not fetch audio", http.StatusBadGateway)
		return
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusNotFound {
		http.NotFound(w, r)
		return
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		http.Error(w, "could not fetch audio", http.StatusBadGateway)
		return
	}
	if resp.ContentLength > 0 {
		w.Header().Set("Content-Length", fmt.Sprintf("%d", resp.ContentLength))
	}
	w.WriteHeader(http.StatusOK)
	_, _ = io.Copy(w, resp.Body)
}

func (s *Store) signedRequest(ctx context.Context, method, key string, payload []byte, contentType string) (*http.Request, error) {
	objectURL := s.endpoint + "/" + url.PathEscape(s.bucket) + "/" + url.PathEscape(key)
	parsed, err := url.Parse(objectURL)
	if err != nil {
		return nil, err
	}
	var bodyReader io.Reader
	if payload != nil {
		bodyReader = bytes.NewReader(payload)
	}
	req, err := http.NewRequestWithContext(ctx, method, objectURL, bodyReader)
	if err != nil {
		return nil, err
	}
	if payload != nil {
		req.ContentLength = int64(len(payload))
	}
	if contentType != "" {
		req.Header.Set("Content-Type", contentType)
	}

	now := time.Now().UTC()
	amzDate := now.Format("20060102T150405Z")
	dateStamp := now.Format("20060102")
	payloadHash := sha256Hex(payload)

	req.Header.Set("Host", parsed.Host)
	req.Header.Set("X-Amz-Date", amzDate)
	req.Header.Set("X-Amz-Content-Sha256", payloadHash)

	headersToSign := map[string]string{
		"host":                 parsed.Host,
		"x-amz-content-sha256": payloadHash,
		"x-amz-date":           amzDate,
	}
	if contentType != "" {
		headersToSign["content-type"] = contentType
	}
	keys := make([]string, 0, len(headersToSign))
	for k := range headersToSign {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	var canonicalHeaders strings.Builder
	for _, k := range keys {
		canonicalHeaders.WriteString(k)
		canonicalHeaders.WriteByte(':')
		canonicalHeaders.WriteString(strings.TrimSpace(headersToSign[k]))
		canonicalHeaders.WriteByte('\n')
	}
	signedHeaders := strings.Join(keys, ";")

	canonicalRequest := strings.Join([]string{
		method,
		parsed.EscapedPath(),
		"",
		canonicalHeaders.String(),
		signedHeaders,
		payloadHash,
	}, "\n")

	scope := dateStamp + "/auto/s3/aws4_request"
	stringToSign := strings.Join([]string{
		"AWS4-HMAC-SHA256",
		amzDate,
		scope,
		sha256Hex([]byte(canonicalRequest)),
	}, "\n")

	kDate := hmacSHA256([]byte("AWS4"+s.secretKey), dateStamp)
	kRegion := hmacSHA256(kDate, "auto")
	kService := hmacSHA256(kRegion, "s3")
	kSigning := hmacSHA256(kService, "aws4_request")
	signature := hex.EncodeToString(hmacSHA256(kSigning, stringToSign))

	req.Header.Set("Authorization", fmt.Sprintf(
		"AWS4-HMAC-SHA256 Credential=%s/%s, SignedHeaders=%s, Signature=%s",
		s.accessKey, scope, signedHeaders, signature,
	))
	return req, nil
}

func sha256Hex(data []byte) string {
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:])
}

func hmacSHA256(key []byte, data string) []byte {
	mac := hmac.New(sha256.New, key)
	_, _ = mac.Write([]byte(data))
	return mac.Sum(nil)
}
