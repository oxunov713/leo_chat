package httpapi

import (
	"context"
	"encoding/json"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/leo-chat/backend/internal/auth"
	"github.com/leo-chat/backend/internal/chat"
	"github.com/leo-chat/backend/internal/httpx"
	"github.com/leo-chat/backend/internal/realtime"
	"net/http"
	"time"
)

type Server struct {
	db             *pgxpool.Pool
	auth           *auth.HTTPHandler
	chat           *chat.Handler
	realtime       *realtime.Hub
	allowedOrigins []string
}

func New(db *pgxpool.Pool, authService *auth.Service, allowedOrigins []string) *Server {
	hub := realtime.New(db, authService, allowedOrigins)
	return &Server{db: db, auth: auth.NewHTTPHandler(authService), chat: chat.NewHandler(db, authService, hub), realtime: hub, allowedOrigins: allowedOrigins}
}
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", s.health)
	mux.HandleFunc("GET /readyz", s.ready)
	mux.HandleFunc("GET /api/v1/healthz", s.health)
	mux.HandleFunc("GET /api/v1/readyz", s.ready)
	s.auth.RegisterRoutes(mux)
	s.chat.RegisterRoutes(mux)
	mux.HandleFunc("POST /api/v1/realtime/ticket", s.realtime.IssueTicket)
	mux.Handle("GET /api/v1/realtime", s.realtime)
	return httpx.CORS(s.allowedOrigins, securityHeaders(mux))
}
func (s *Server) health(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, 200, map[string]string{"status": "ok"})
}
func (s *Server) ready(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if e := s.db.Ping(ctx); e != nil {
		writeJSON(w, 503, map[string]string{"status": "not_ready", "database": "unavailable"})
		return
	}
	writeJSON(w, 200, map[string]string{"status": "ready", "database": "ok"})
}
func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}
func securityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("Referrer-Policy", "no-referrer")
		w.Header().Set("Cache-Control", "no-store")
		next.ServeHTTP(w, r)
	})
}
