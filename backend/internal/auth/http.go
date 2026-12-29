package auth

import (
	"encoding/json"
	"errors"
	"net/http"
	"strings"

	"github.com/leo-chat/backend/internal/httpx"
)

type HTTPHandler struct{ service *Service }

func NewHTTPHandler(service *Service) *HTTPHandler { return &HTTPHandler{service: service} }

func (h *HTTPHandler) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("POST /api/v1/auth/register", h.register)
	mux.HandleFunc("POST /api/v1/auth/login", h.login)
	mux.HandleFunc("POST /api/v1/auth/refresh", h.refresh)
	mux.HandleFunc("POST /api/v1/auth/logout", h.logout)
	mux.HandleFunc("POST /api/v1/auth/providers/{provider}", h.provider)
	mux.HandleFunc("POST /api/v1/auth/providers/telegram/exchange", h.telegramExchange)
	mux.HandleFunc("GET /api/v1/me", h.me)
	mux.HandleFunc("PATCH /api/v1/me", h.updateMe)
}

func (h *HTTPHandler) register(w http.ResponseWriter, r *http.Request) {
	var in struct {
		Email     string `json:"email"`
		Password  string `json:"password"`
		Username  string `json:"username"`
		FirstName string `json:"first_name"`
		LastName  string `json:"last_name"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	tokens, err := h.service.Register(r.Context(), RegisterInput{Email: in.Email, Password: in.Password, Username: in.Username, FirstName: in.FirstName, LastName: in.LastName}, r.UserAgent())
	if err != nil {
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, tokens)
}

func (h *HTTPHandler) login(w http.ResponseWriter, r *http.Request) {
	var in struct {
		Email    string `json:"email"`
		Password string `json:"password"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	tokens, err := h.service.Login(r.Context(), in.Email, in.Password, r.UserAgent())
	if err != nil {
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, tokens)
}

func (h *HTTPHandler) refresh(w http.ResponseWriter, r *http.Request) {
	var in struct {
		RefreshToken string `json:"refresh_token"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	tokens, err := h.service.Refresh(r.Context(), in.RefreshToken, r.UserAgent())
	if err != nil {
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, tokens)
}

func (h *HTTPHandler) logout(w http.ResponseWriter, r *http.Request) {
	var in struct {
		RefreshToken string `json:"refresh_token"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	if err := h.service.Logout(r.Context(), in.RefreshToken); err != nil {
		httpx.WriteJSON(w, http.StatusInternalServerError, httpx.ErrorBody("internal_error", "Request could not be completed."))
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (h *HTTPHandler) me(w http.ResponseWriter, r *http.Request) {
	userID, ok := h.authenticatedUser(w, r)
	if !ok {
		return
	}
	user, err := h.service.Profile(r.Context(), userID)
	if err != nil {
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, user)
}

func (h *HTTPHandler) updateMe(w http.ResponseWriter, r *http.Request) {
	userID, ok := h.authenticatedUser(w, r)
	if !ok {
		return
	}
	var in struct {
		Username  *string `json:"username"`
		FirstName *string `json:"first_name"`
		LastName  *string `json:"last_name"`
		Bio       *string `json:"bio"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	if in.Username == nil && in.FirstName == nil && in.LastName == nil && in.Bio == nil {
		httpx.WriteJSON(w, http.StatusUnprocessableEntity, httpx.ErrorBody("validation_error", "Provide at least one profile field."))
		return
	}
	user, err := h.service.UpdateProfile(r.Context(), userID, in.Username, in.FirstName, in.LastName, in.Bio)
	if err != nil {
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, user)
}

func (h *HTTPHandler) authenticatedUser(w http.ResponseWriter, r *http.Request) (string, bool) {
	userID, err := h.service.Authenticate(BearerToken(r))
	if err != nil {
		httpx.WriteJSON(w, http.StatusUnauthorized, httpx.ErrorBody("unauthorized", "Sign in again to continue."))
		return "", false
	}
	return userID, true
}

func decodeJSON(w http.ResponseWriter, r *http.Request, target any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, 64<<10)
	decoder := json.NewDecoder(r.Body)
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(target); err != nil {
		httpx.WriteJSON(w, http.StatusBadRequest, httpx.ErrorBody("invalid_json", "Request body is invalid."))
		return false
	}
	return true
}

func authError(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, ErrInvalidInput):
		httpx.WriteJSON(w, http.StatusUnprocessableEntity, httpx.ErrorBody("validation_error", "Check the submitted fields."))
	case errors.Is(err, ErrConflict):
		httpx.WriteJSON(w, http.StatusConflict, httpx.ErrorBody("account_exists", "Email or username is already in use."))
	case errors.Is(err, ErrInvalidCredentials), errors.Is(err, ErrInvalidToken):
		httpx.WriteJSON(w, http.StatusUnauthorized, httpx.ErrorBody("unauthorized", "Email, password, or token is invalid."))
	case errors.Is(err, ErrNotFound):
		httpx.WriteJSON(w, http.StatusNotFound, httpx.ErrorBody("not_found", "Account was not found."))
	case errors.Is(err, ErrProviderNotConfigured):
		httpx.WriteJSON(w, http.StatusServiceUnavailable, httpx.ErrorBody("provider_not_configured", "Identity provider is not configured."))
	default:
		httpx.WriteJSON(w, http.StatusInternalServerError, httpx.ErrorBody("internal_error", "Request could not be completed."))
	}
}

func BearerToken(r *http.Request) string {
	value := strings.TrimSpace(r.Header.Get("Authorization"))
	if len(value) < 7 || !strings.EqualFold(value[:7], "Bearer ") {
		return ""
	}
	return strings.TrimSpace(value[7:])
}

func (h *HTTPHandler) provider(w http.ResponseWriter, r *http.Request) {
	var in struct {
		ProviderToken string `json:"provider_token"`
		Nonce         string `json:"nonce"`
		Username      string `json:"username"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	tokens, err := h.service.ProviderLogin(r.Context(), r.PathValue("provider"), in.ProviderToken, in.Nonce, in.Username, r.UserAgent())
	if err != nil {
		provider := strings.ToLower(strings.TrimSpace(r.PathValue("provider")))
		if errors.Is(err, ErrInvalidCredentials) {
			switch provider {
			case "google":
				httpx.WriteJSON(w, http.StatusUnauthorized, httpx.ErrorBody("invalid_provider_token", "Google rejected the ID token. Check that the web client ID in the app build matches GOOGLE_CLIENT_ID on the backend and that this site origin is authorized in Google Cloud."))
				return
			case "telegram":
				httpx.WriteJSON(w, http.StatusUnauthorized, httpx.ErrorBody("invalid_provider_token", "Telegram rejected the ID token. Check that the BotFather client ID matches TELEGRAM_CLIENT_ID and that this website origin is authorized for the bot."))
				return
			}
		}
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, tokens)
}

func (h *HTTPHandler) telegramExchange(w http.ResponseWriter, r *http.Request) {
	var in struct {
		Code         string `json:"code"`
		CodeVerifier string `json:"code_verifier"`
		RedirectURI  string `json:"redirect_uri"`
		Nonce        string `json:"nonce"`
	}
	if !decodeJSON(w, r, &in) {
		return
	}
	tokens, err := h.service.TelegramCodeLogin(r.Context(), in.Code, in.CodeVerifier, in.RedirectURI, in.Nonce, r.UserAgent())
	if err != nil {
		if errors.Is(err, ErrInvalidCredentials) {
			httpx.WriteJSON(w, http.StatusUnauthorized, httpx.ErrorBody("invalid_provider_token", "Telegram rejected the authorization code. Check the BotFather client ID, secret, and registered redirect URI."))
			return
		}
		authError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, tokens)
}
