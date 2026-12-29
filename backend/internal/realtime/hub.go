package realtime

import (
	"bufio"
	"context"
	"crypto/rand"
	"crypto/sha1"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"errors"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/leo-chat/backend/internal/auth"
	"github.com/leo-chat/backend/internal/httpx"
	"io"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"
)

const maxFrame = 64 << 10

var wsGUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

type wsTicket struct {
	userID    string
	expiresAt time.Time
}

type Hub struct {
	db             *pgxpool.Pool
	auth           *auth.Service
	mu             sync.RWMutex
	peers          map[*peer]struct{}
	tickets        map[string]wsTicket
	allowedOrigins []string
}
type peer struct {
	conn net.Conn
	rw   *bufio.ReadWriter
	user string
	subs map[string]bool
	mu   sync.Mutex
}

func New(db *pgxpool.Pool, a *auth.Service, allowedOrigins []string) *Hub {
	return &Hub{
		db:             db,
		auth:           a,
		peers:          map[*peer]struct{}{},
		tickets:        map[string]wsTicket{},
		allowedOrigins: allowedOrigins,
	}
}

func (h *Hub) IssueTicket(w http.ResponseWriter, r *http.Request) {
	uid, err := h.auth.Authenticate(auth.BearerToken(r))
	if err != nil {
		httpx.WriteJSON(w, 401, httpx.ErrorBody("unauthorized", "Sign in again to continue."))
		return
	}
	raw := make([]byte, 24)
	if _, err := rand.Read(raw); err != nil {
		httpx.WriteJSON(w, 500, httpx.ErrorBody("internal_error", "Could not issue realtime ticket."))
		return
	}
	ticket := base64.RawURLEncoding.EncodeToString(raw)
	now := time.Now().UTC()

	h.mu.Lock()
	for k, v := range h.tickets {
		if now.After(v.expiresAt) {
			delete(h.tickets, k)
		}
	}
	h.tickets[ticket] = wsTicket{userID: uid, expiresAt: now.Add(30 * time.Second)}
	h.mu.Unlock()

	httpx.WriteJSON(w, 200, map[string]any{"ticket": ticket, "expires_in": 30})
}

func (h *Hub) consumeTicket(ticket string) (string, bool) {
	ticket = strings.TrimSpace(ticket)
	if ticket == "" {
		return "", false
	}
	now := time.Now().UTC()
	h.mu.Lock()
	defer h.mu.Unlock()
	entry, ok := h.tickets[ticket]
	if ok {
		delete(h.tickets, ticket)
	}
	if !ok || now.After(entry.expiresAt) {
		return "", false
	}
	return entry.userID, true
}

func (h *Hub) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if !httpx.OriginAllowed(r.Header.Get("Origin"), h.allowedOrigins) {
		httpx.WriteJSON(w, 403, httpx.ErrorBody("origin_not_allowed", "This website is not allowed to connect."))
		return
	}
	var uid string
	var e error
	if token := auth.BearerToken(r); token != "" {
		uid, e = h.auth.Authenticate(token)
	} else if ticketUID, ok := h.consumeTicket(r.URL.Query().Get("ticket")); ok {
		uid = ticketUID
	} else {
		e = auth.ErrInvalidToken
	}
	if e != nil {
		httpx.WriteJSON(w, 401, httpx.ErrorBody("unauthorized", "Sign in again to continue."))
		return
	}
	if !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") || !strings.Contains(strings.ToLower(r.Header.Get("Connection")), "upgrade") || r.Header.Get("Sec-WebSocket-Version") != "13" {
		httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_upgrade", "A WebSocket upgrade is required."))
		return
	}
	key := r.Header.Get("Sec-WebSocket-Key")
	if key == "" {
		httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_upgrade", "WebSocket key is missing."))
		return
	}
	hj, ok := w.(http.Hijacker)
	if !ok {
		httpx.WriteJSON(w, 500, httpx.ErrorBody("upgrade_unavailable", "WebSocket is unavailable."))
		return
	}
	conn, rw, e := hj.Hijack()
	if e != nil {
		return
	}
	sum := sha1.Sum([]byte(key + wsGUID))
	accept := base64.StdEncoding.EncodeToString(sum[:])
	_, _ = rw.WriteString("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + accept + "\r\n\r\n")
	if rw.Flush() != nil {
		_ = conn.Close()
		return
	}
	p := &peer{conn: conn, rw: rw, user: uid, subs: map[string]bool{}}
	h.mu.Lock()
	wasOnline := h.userOnlineLocked(uid)
	h.peers[p] = struct{}{}
	h.mu.Unlock()
	if !wasOnline {
		h.broadcastPresence(uid, true, nil)
	}
	defer func() {
		h.mu.Lock()
		delete(h.peers, p)
		stillOnline := h.userOnlineLocked(uid)
		h.mu.Unlock()
		_ = conn.Close()
		if !stillOnline {
			lastSeen := time.Now().UTC()
			_, _ = h.db.Exec(context.Background(), `UPDATE users SET last_seen_at=$2 WHERE id=$1`, uid, lastSeen)
			h.broadcastPresence(uid, false, &lastSeen)
		}
	}()
	for {
		op, data, e := readFrame(rw.Reader)
		if e != nil {
			return
		}
		switch op {
		case 8:
			return
		case 9:
			_ = p.write(10, data)
		case 1:
			var in struct {
				Type           string `json:"type"`
				ConversationID string `json:"conversation_id"`
				Nonce          string `json:"nonce"`
				IsTyping       bool   `json:"is_typing"`
			}
			if json.Unmarshal(data, &in) != nil {
				_ = p.event(map[string]any{"type": "error", "code": "invalid_frame", "message": "Frame must be JSON."})
				continue
			}
			switch in.Type {
			case "conversation.subscribe":
				var yes bool
				_ = h.db.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM conversation_members WHERE conversation_id=$1 AND user_id=$2)`, in.ConversationID, uid).Scan(&yes)
				if !yes {
					_ = p.event(map[string]any{"type": "error", "code": "forbidden", "message": "Conversation is not accessible."})
					continue
				}
				p.mu.Lock()
				p.subs[in.ConversationID] = true
				p.mu.Unlock()
				h.sendPresenceSnapshot(r.Context(), p, in.ConversationID)
			case "conversation.unsubscribe":
				p.mu.Lock()
				delete(p.subs, in.ConversationID)
				p.mu.Unlock()
			case "typing.set":
				var member bool
				if err := h.db.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM conversation_members WHERE conversation_id=$1 AND user_id=$2)`, in.ConversationID, uid).Scan(&member); err != nil || !member {
					_ = p.event(map[string]any{"type": "error", "code": "forbidden", "message": "Conversation is not accessible."})
					continue
				}
				h.broadcast(r.Context(), in.ConversationID, map[string]any{"type": "typing.changed", "conversation_id": in.ConversationID, "user_id": uid, "is_typing": in.IsTyping})
			case "ping":
				_ = p.event(map[string]any{"type": "pong", "nonce": in.Nonce})
			default:
				_ = p.event(map[string]any{"type": "error", "code": "unsupported_frame", "message": "Frame type is not supported."})
			}
		}
	}
}

func (h *Hub) userOnlineLocked(userID string) bool {
	for p := range h.peers {
		if p.user == userID {
			return true
		}
	}
	return false
}

func (h *Hub) IsOnline(userID string) bool {
	h.mu.RLock()
	defer h.mu.RUnlock()
	return h.userOnlineLocked(userID)
}

func (h *Hub) sendPresenceSnapshot(ctx context.Context, p *peer, conversationID string) {
	rows, err := h.db.Query(ctx, `SELECT u.id,u.last_seen_at FROM conversation_members m JOIN users u ON u.id=m.user_id WHERE m.conversation_id=$1`, conversationID)
	if err != nil {
		return
	}
	defer rows.Close()
	users := []map[string]any{}
	for rows.Next() {
		var userID string
		var lastSeen *time.Time
		if rows.Scan(&userID, &lastSeen) != nil {
			continue
		}
		isOnline := h.IsOnline(userID)
		users = append(users, map[string]any{
			"user_id":      userID,
			"is_online":    isOnline,
			"last_seen_at": lastSeen,
		})
	}
	_ = p.event(map[string]any{
		"type":            "presence.snapshot",
		"conversation_id": conversationID,
		"users":           users,
	})
}

func (h *Hub) broadcastPresence(userID string, isOnline bool, lastSeen *time.Time) {
	rows, err := h.db.Query(context.Background(), `SELECT conversation_id FROM conversation_members WHERE user_id=$1`, userID)
	if err != nil {
		return
	}
	var conversationIDs []string
	for rows.Next() {
		var conversationID string
		if rows.Scan(&conversationID) == nil {
			conversationIDs = append(conversationIDs, conversationID)
		}
	}
	rows.Close()
	for _, conversationID := range conversationIDs {
		h.broadcast(context.Background(), conversationID, map[string]any{
			"type":            "presence.changed",
			"conversation_id": conversationID,
			"user_id":         userID,
			"is_online":       isOnline,
			"last_seen_at":    lastSeen,
		})
	}
}

func (h *Hub) Broadcast(ctx context.Context, conversationID string, event any) {
	h.broadcast(ctx, conversationID, event)
}
func (h *Hub) broadcast(ctx context.Context, cid string, event any) {
	rows, e := h.db.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id=$1`, cid)
	if e != nil {
		return
	}
	members := map[string]bool{}
	for rows.Next() {
		var id string
		if rows.Scan(&id) == nil {
			members[id] = true
		}
	}
	rows.Close()
	h.mu.RLock()
	defer h.mu.RUnlock()
	for p := range h.peers {
		p.mu.Lock()
		sub := p.subs[cid]
		p.mu.Unlock()
		if sub && members[p.user] {
			_ = p.event(event)
		}
	}
}
func (p *peer) event(v any) error {
	b, e := json.Marshal(v)
	if e != nil {
		return e
	}
	return p.write(1, b)
}
func (p *peer) write(op byte, b []byte) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	if len(b) > maxFrame {
		return errors.New("frame too large")
	}
	if e := writeFrame(p.rw.Writer, op, b); e != nil {
		return e
	}
	return p.rw.Flush()
}
func readFrame(r *bufio.Reader) (byte, []byte, error) {
	var h [2]byte
	if _, e := io.ReadFull(r, h[:]); e != nil {
		return 0, nil, e
	}
	op := h[0] & 15
	if h[0]&128 == 0 {
		return 0, nil, errors.New("fragmented frames are unsupported")
	}
	masked := h[1]&128 != 0
	if !masked {
		return 0, nil, errors.New("client frame is not masked")
	}
	n := uint64(h[1] & 127)
	if n == 126 {
		var x [2]byte
		if _, e := io.ReadFull(r, x[:]); e != nil {
			return 0, nil, e
		}
		n = uint64(binary.BigEndian.Uint16(x[:]))
	} else if n == 127 {
		var x [8]byte
		if _, e := io.ReadFull(r, x[:]); e != nil {
			return 0, nil, e
		}
		n = binary.BigEndian.Uint64(x[:])
	}
	if n > maxFrame {
		return 0, nil, errors.New("frame too large")
	}
	var mask [4]byte
	if _, e := io.ReadFull(r, mask[:]); e != nil {
		return 0, nil, e
	}
	b := make([]byte, int(n))
	if _, e := io.ReadFull(r, b); e != nil {
		return 0, nil, e
	}
	for i := range b {
		b[i] ^= mask[i%4]
	}
	return op, b, nil
}
func writeFrame(w *bufio.Writer, op byte, b []byte) error {
	if _, e := w.Write([]byte{0x80 | op}); e != nil {
		return e
	}
	n := len(b)
	switch {
	case n < 126:
		if e := w.WriteByte(byte(n)); e != nil {
			return e
		}
	case n <= 65535:
		if e := w.WriteByte(126); e != nil {
			return e
		}
		var x [2]byte
		binary.BigEndian.PutUint16(x[:], uint16(n))
		if _, e := w.Write(x[:]); e != nil {
			return e
		}
	default:
		if e := w.WriteByte(127); e != nil {
			return e
		}
		var x [8]byte
		binary.BigEndian.PutUint64(x[:], uint64(n))
		if _, e := w.Write(x[:]); e != nil {
			return e
		}
	}
	_, e := w.Write(b)
	return e
}

func (h *Hub) BroadcastUser(userID string, event any) {
	h.mu.RLock()
	defer h.mu.RUnlock()
	for p := range h.peers {
		if p.user == userID {
			_ = p.event(event)
		}
	}
}
