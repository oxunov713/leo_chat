package realtime

import (
	"bufio"
	"context"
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
)

const maxFrame = 64 << 10

var wsGUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

type Hub struct {
	db             *pgxpool.Pool
	auth           *auth.Service
	mu             sync.RWMutex
	peers          map[*peer]struct{}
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
	return &Hub{db: db, auth: a, peers: map[*peer]struct{}{}, allowedOrigins: allowedOrigins}
}
func (h *Hub) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if !httpx.OriginAllowed(r.Header.Get("Origin"), h.allowedOrigins) {
		httpx.WriteJSON(w, 403, httpx.ErrorBody("origin_not_allowed", "This website is not allowed to connect."))
		return
	}
	uid, e := h.auth.Authenticate(auth.BearerToken(r))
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
	h.peers[p] = struct{}{}
	h.mu.Unlock()
	defer func() { h.mu.Lock(); delete(h.peers, p); h.mu.Unlock(); _ = conn.Close() }()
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
			case "conversation.unsubscribe":
				p.mu.Lock()
				delete(p.subs, in.ConversationID)
				p.mu.Unlock()
			case "typing.set":
				h.broadcast(r.Context(), in.ConversationID, map[string]any{"type": "typing.changed", "conversation_id": in.ConversationID, "user_id": uid, "is_typing": in.IsTyping})
			case "ping":
				_ = p.event(map[string]any{"type": "pong", "nonce": in.Nonce})
			default:
				_ = p.event(map[string]any{"type": "error", "code": "unsupported_frame", "message": "Frame type is not supported."})
			}
		}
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
