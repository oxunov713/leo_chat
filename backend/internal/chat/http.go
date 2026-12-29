package chat

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/leo-chat/backend/internal/auth"
	"github.com/leo-chat/backend/internal/httpx"
	"github.com/leo-chat/backend/internal/media"
	"github.com/leo-chat/backend/internal/realtime"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

type Handler struct {
	db    *pgxpool.Pool
	auth  *auth.Service
	hub   *realtime.Hub
	media *media.Store
}

func NewHandler(db *pgxpool.Pool, a *auth.Service, hub *realtime.Hub) *Handler {
	return &Handler{db: db, auth: a, hub: hub, media: media.NewStoreFromEnv()}
}
func (h *Handler) RegisterRoutes(m *http.ServeMux) {
	m.HandleFunc("GET /api/v1/conversations", h.list)
	m.HandleFunc("POST /api/v1/conversations", h.create)
	m.HandleFunc("GET /api/v1/conversations/{conversation_id}", h.get)
	m.HandleFunc("PATCH /api/v1/conversations/{conversation_id}", h.updateConversation)
	m.HandleFunc("GET /api/v1/conversations/{conversation_id}/members", h.members)
	m.HandleFunc("POST /api/v1/conversations/{conversation_id}/members", h.addMembers)
	m.HandleFunc("DELETE /api/v1/conversations/{conversation_id}/members", h.removeMember)
	m.HandleFunc("GET /api/v1/conversations/{conversation_id}/messages", h.messages)
	m.HandleFunc("POST /api/v1/conversations/{conversation_id}/messages", h.send)
	m.HandleFunc("POST /api/v1/conversations/{conversation_id}/read", h.read)
	m.HandleFunc("PATCH /api/v1/messages/{message_id}", h.edit)
	m.HandleFunc("DELETE /api/v1/messages/{message_id}", h.delete)
	m.HandleFunc("PUT /api/v1/messages/{message_id}/pin", h.pin)
	m.HandleFunc("DELETE /api/v1/messages/{message_id}/pin", h.unpin)
	m.HandleFunc("GET /api/v1/users/search", h.search)
	m.HandleFunc("POST /api/v1/calls", h.startCall)
	m.HandleFunc("POST /api/v1/calls/{call_id}/accept", h.acceptCall)
	m.HandleFunc("POST /api/v1/calls/{call_id}/decline", h.declineCall)
	m.HandleFunc("POST /api/v1/calls/{call_id}/end", h.endCall)
	m.HandleFunc("POST /api/v1/calls/{call_id}/token", h.callToken)
	m.HandleFunc("POST /api/v1/media/audio", h.uploadAudio)
	m.HandleFunc("GET /api/v1/media/{attachment_id}", h.downloadAudio)
}
func (h *Handler) uid(w http.ResponseWriter, r *http.Request) (string, bool) {
	id, e := h.auth.Authenticate(auth.BearerToken(r))
	if e != nil {
		httpx.WriteJSON(w, 401, httpx.ErrorBody("unauthorized", "Sign in again to continue."))
		return "", false
	}
	return id, true
}
func decode(w http.ResponseWriter, r *http.Request, v any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, 64<<10)
	d := json.NewDecoder(r.Body)
	d.DisallowUnknownFields()
	if d.Decode(v) != nil {
		httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_json", "Request body is invalid."))
		return false
	}
	return true
}
func errJSON(w http.ResponseWriter, e error) {
	if errors.Is(e, pgx.ErrNoRows) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Resource was not found."))
	} else {
		httpx.WriteJSON(w, 500, httpx.ErrorBody("internal_error", "Request could not be completed."))
	}
}
func (h *Handler) allowed(r *http.Request, c, u string) bool {
	var ok bool
	_ = h.db.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM conversation_members WHERE conversation_id=$1 AND user_id=$2)`, c, u).Scan(&ok)
	return ok
}

type Conversation struct {
	ID        string    `json:"id"`
	Kind      string    `json:"kind"`
	Title     *string   `json:"title"`
	CreatedBy string    `json:"created_by"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

func (h *Handler) list(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	limit := 50
	if n, e := fmt.Sscan(r.URL.Query().Get("limit"), &limit); e != nil || n == 0 || limit < 1 || limit > 100 {
		limit = 50
	}
	before := r.URL.Query().Get("before")
	after := r.URL.Query().Get("after")
	if before != "" && after != "" {
		httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_cursor", "Only one conversation cursor may be provided."))
		return
	}
	cursor := before
	if after != "" {
		cursor = after
	}
	var cursorAt any
	var cursorID any
	if cursor != "" {
		decoded, decodeErr := base64.RawURLEncoding.DecodeString(cursor)
		parts := strings.SplitN(string(decoded), "|", 2)
		if decodeErr != nil || len(parts) != 2 || parts[1] == "" {
			httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_cursor", "Conversation cursor is invalid."))
			return
		}
		parsedAt, parseErr := time.Parse(time.RFC3339Nano, parts[0])
		normalizedID := strings.ReplaceAll(parts[1], "-", "")
		_, idErr := hex.DecodeString(normalizedID)
		if parseErr != nil || len(parts[1]) != 36 || strings.Count(parts[1], "-") != 4 || len(normalizedID) != 32 || idErr != nil {
			httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_cursor", "Conversation cursor is invalid."))
			return
		}
		cursorAt = parsedAt
		cursorID = parts[1]
	}
	order := "DESC"
	if after != "" {
		order = "ASC"
	}
	operator := "<"
	if after != "" {
		operator = ">"
	}
	query := `
		SELECT c.id,c.kind,c.title,c.created_by,c.created_at,c.updated_at,
		       (SELECT count(*)::int FROM conversation_members cm
		        WHERE cm.conversation_id=c.id) AS member_count,
		       COALESCE((SELECT count(*)::int FROM messages unread
		        WHERE unread.conversation_id=c.id
		          AND unread.sender_id<>$1
		          AND unread.deleted_at IS NULL
		          AND NOT EXISTS (SELECT 1 FROM message_user_hides h
		                          WHERE h.message_id=unread.id AND h.user_id=$1)
		          AND CASE WHEN m.last_read_message_id IS NULL
		                   THEN unread.created_at>COALESCE(m.last_read_at,m.joined_at)
		                   ELSE (unread.created_at,unread.id)>(read_cursor.created_at,read_cursor.id)
		              END),0) AS unread_count,
		       last_message.id,last_message.sender_id,last_message.kind,
		       CASE WHEN last_message.deleted_at IS NULL THEN last_message.body ELSE NULL END,
		       last_message.deleted_at,last_message.created_at,
		       peer.id,peer.username,peer.first_name,peer.last_name,peer.avatar_url
		FROM conversations c
		JOIN conversation_members m ON m.conversation_id=c.id AND m.user_id=$1
		LEFT JOIN messages read_cursor ON read_cursor.id=m.last_read_message_id
		LEFT JOIN LATERAL (
		  SELECT x.id,x.sender_id,x.kind,x.body,x.deleted_at,x.created_at
		  FROM messages x
		  WHERE x.conversation_id=c.id
		    AND NOT EXISTS (SELECT 1 FROM message_user_hides h
		                    WHERE h.message_id=x.id AND h.user_id=$1)
		  ORDER BY x.created_at DESC,x.id DESC LIMIT 1
		) last_message ON true
		LEFT JOIN LATERAL (
		  SELECT u.id,u.username,u.first_name,u.last_name,NULL::text AS avatar_url
		  FROM conversation_members other_member
		  JOIN users u ON u.id=other_member.user_id
		  WHERE other_member.conversation_id=c.id AND other_member.user_id<>$1
		  ORDER BY other_member.joined_at,u.id LIMIT 1
		) peer ON c.kind='direct'
		WHERE ($2::timestamptz IS NULL OR (c.updated_at,c.id)` + operator + `($2::timestamptz,$3::uuid))
		ORDER BY c.updated_at ` + order + `,c.id ` + order + ` LIMIT $4`
	rows, e := h.db.Query(r.Context(), query, u, cursorAt, cursorID, limit+1)
	if e != nil {
		errJSON(w, e)
		return
	}
	defer rows.Close()
	type conversationListItem struct {
		Conversation
		MemberCount int            `json:"member_count"`
		UnreadCount int            `json:"unread_count"`
		LastMessage map[string]any `json:"last_message"`
		OtherUser   map[string]any `json:"other_user"`
	}
	a := []conversationListItem{}
	for rows.Next() {
		var item conversationListItem
		var messageID, senderID, messageKind, messageBody *string
		var messageDeletedAt, messageCreatedAt *time.Time
		var peerID, peerUsername, peerFirstName, peerLastName, peerAvatarURL *string
		if rows.Scan(&item.ID, &item.Kind, &item.Title, &item.CreatedBy, &item.CreatedAt, &item.UpdatedAt,
			&item.MemberCount, &item.UnreadCount,
			&messageID, &senderID, &messageKind, &messageBody, &messageDeletedAt, &messageCreatedAt,
			&peerID, &peerUsername, &peerFirstName, &peerLastName, &peerAvatarURL) == nil {
			if messageID != nil {
				item.LastMessage = map[string]any{
					"id": *messageID, "sender_id": *senderID, "kind": *messageKind,
					"body": messageBody, "deleted_at": messageDeletedAt,
					"created_at": messageCreatedAt,
				}
			}
			if peerID != nil {
				item.OtherUser = map[string]any{
					"id": *peerID, "username": *peerUsername,
					"first_name": *peerFirstName, "last_name": *peerLastName,
					"avatar_url": peerAvatarURL,
					"is_online":  h.hub.IsOnline(*peerID),
				}
			}
			a = append(a, item)
		}
	}
	hasMore := len(a) > limit
	if hasMore {
		a = a[:limit]
	}
	var nextCursor any
	if hasMore {
		last := a[len(a)-1]
		raw := last.UpdatedAt.UTC().Format(time.RFC3339Nano) + "|" + last.ID
		nextCursor = base64.RawURLEncoding.EncodeToString([]byte(raw))
	}
	var syncCursor any
	if after == "" && len(a) > 0 {
		newest := a[0]
		raw := newest.UpdatedAt.UTC().Format(time.RFC3339Nano) + "|" + newest.ID
		syncCursor = base64.RawURLEncoding.EncodeToString([]byte(raw))
	} else if after != "" {
		if len(a) > 0 {
			last := a[len(a)-1]
			raw := last.UpdatedAt.UTC().Format(time.RFC3339Nano) + "|" + last.ID
			syncCursor = base64.RawURLEncoding.EncodeToString([]byte(raw))
		} else {
			syncCursor = after
		}
	}
	httpx.WriteJSON(w, 200, map[string]any{"items": a, "next_cursor": nextCursor, "sync_cursor": syncCursor})
}
func (h *Handler) create(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var in struct {
		Kind      string   `json:"kind"`
		UserID    string   `json:"user_id"`
		Title     string   `json:"title"`
		MemberIDs []string `json:"member_ids"`
	}
	if !decode(w, r, &in) {
		return
	}
	ids := []string{u}
	if in.Kind == "direct" {
		if in.UserID == "" || in.UserID == u {
			httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Choose one other user."))
			return
		}
		ids = append(ids, in.UserID)
	} else if in.Kind == "group" {
		in.Title = strings.TrimSpace(in.Title)
		if in.Title == "" || len(in.Title) > 120 || len(in.MemberIDs) == 0 || len(in.MemberIDs) > 499 {
			httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Group title and members are required."))
			return
		}
		ids = append(ids, in.MemberIDs...)
	} else {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Conversation kind must be direct or group."))
		return
	}
	ids = uniq(ids)
	tx, e := h.db.Begin(r.Context())
	if e != nil {
		errJSON(w, e)
		return
	}
	defer tx.Rollback(r.Context())
	var c Conversation
	if in.Kind == "direct" {
		sort.Strings(ids)
		key := ids[0] + ":" + ids[1]
		e = tx.QueryRow(r.Context(), `INSERT INTO conversations(id,kind,created_by,direct_key) VALUES(gen_random_uuid(),'direct',$1,$2) ON CONFLICT(direct_key) DO UPDATE SET updated_at=conversations.updated_at RETURNING id,kind,title,created_by,created_at,updated_at`, u, key).Scan(&c.ID, &c.Kind, &c.Title, &c.CreatedBy, &c.CreatedAt, &c.UpdatedAt)
	} else {
		e = tx.QueryRow(r.Context(), `INSERT INTO conversations(id,kind,title,created_by) VALUES(gen_random_uuid(),'group',$1,$2) RETURNING id,kind,title,created_by,created_at,updated_at`, in.Title, u).Scan(&c.ID, &c.Kind, &c.Title, &c.CreatedBy, &c.CreatedAt, &c.UpdatedAt)
	}
	if e != nil {
		errJSON(w, e)
		return
	}
	for _, id := range ids {
		role := "member"
		if id == u {
			role = "owner"
		}
		if _, e = tx.Exec(r.Context(), `INSERT INTO conversation_members(conversation_id,user_id,role) VALUES($1,$2,$3) ON CONFLICT DO NOTHING`, c.ID, id, role); e != nil {
			errJSON(w, e)
			return
		}
	}
	if e = tx.Commit(r.Context()); e != nil {
		errJSON(w, e)
		return
	}
	status := 201
	if in.Kind == "direct" {
		status = 200
	}
	httpx.WriteJSON(w, status, c)
}
func uniq(a []string) []string {
	m := map[string]bool{}
	o := []string{}
	for _, x := range a {
		x = strings.TrimSpace(x)
		if x != "" && !m[x] {
			m[x] = true
			o = append(o, x)
		}
	}
	return o
}
func (h *Handler) get(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var c Conversation
	e := h.db.QueryRow(r.Context(), `SELECT c.id,c.kind,c.title,c.created_by,c.created_at,c.updated_at FROM conversations c JOIN conversation_members m ON m.conversation_id=c.id WHERE c.id=$1 AND m.user_id=$2`, r.PathValue("conversation_id"), u).Scan(&c.ID, &c.Kind, &c.Title, &c.CreatedBy, &c.CreatedAt, &c.UpdatedAt)
	if e != nil {
		errJSON(w, e)
		return
	}
	httpx.WriteJSON(w, 200, c)
}
func (h *Handler) members(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	c := r.PathValue("conversation_id")
	if !h.allowed(r, c, u) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Conversation was not found."))
		return
	}
	rows, e := h.db.Query(r.Context(), `SELECT u.id,u.username,u.first_name,u.last_name,u.bio,m.role,m.joined_at,u.last_seen_at FROM conversation_members m JOIN users u ON u.id=m.user_id WHERE m.conversation_id=$1 ORDER BY m.joined_at`, c)
	if e != nil {
		errJSON(w, e)
		return
	}
	defer rows.Close()
	a := []map[string]any{}
	for rows.Next() {
		var id, un, fn, ln, bio, role string
		var joined time.Time
		var lastSeen *time.Time
		if rows.Scan(&id, &un, &fn, &ln, &bio, &role, &joined, &lastSeen) == nil {
			a = append(a, map[string]any{"id": id, "username": un, "first_name": fn, "last_name": ln, "bio": bio, "role": role, "joined_at": joined, "is_online": h.hub.IsOnline(id), "last_seen_at": lastSeen})
		}
	}
	httpx.WriteJSON(w, 200, map[string]any{"items": a})
}
func (h *Handler) addMembers(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	cid := r.PathValue("conversation_id")
	var in struct {
		UserIDs []string `json:"user_ids"`
	}
	if !decode(w, r, &in) {
		return
	}
	var admin bool
	e := h.db.QueryRow(r.Context(), `SELECT c.kind='group' AND m.role IN ('owner','admin') FROM conversations c JOIN conversation_members m ON m.conversation_id=c.id WHERE c.id=$1 AND m.user_id=$2`, cid, u).Scan(&admin)
	if e != nil || !admin {
		httpx.WriteJSON(w, 403, httpx.ErrorBody("forbidden", "Only group admins can add members."))
		return
	}
	added := uniq(in.UserIDs)
	for _, id := range added {
		if _, e = h.db.Exec(r.Context(), `INSERT INTO conversation_members(conversation_id,user_id) VALUES($1,$2) ON CONFLICT DO NOTHING`, cid, id); e != nil {
			errJSON(w, e)
			return
		}
	}
	h.hub.Broadcast(r.Context(), cid, map[string]any{"type": "conversation.member_added", "conversation_id": cid, "members": added})
	w.WriteHeader(204)
}
func (h *Handler) removeMember(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	cid := r.PathValue("conversation_id")
	target := r.URL.Query().Get("user_id")
	tag, e := h.db.Exec(r.Context(), `DELETE FROM conversation_members x WHERE x.conversation_id=$1 AND x.user_id=$2 AND (x.user_id=$3 OR EXISTS(SELECT 1 FROM conversation_members a WHERE a.conversation_id=x.conversation_id AND a.user_id=$3 AND a.role IN ('owner','admin')))`, cid, target, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	if tag.RowsAffected() == 0 {
		httpx.WriteJSON(w, 403, httpx.ErrorBody("forbidden", "You cannot remove this member."))
		return
	}
	event := map[string]any{"type": "conversation.member_removed", "conversation_id": cid, "user_id": target}
	h.hub.Broadcast(r.Context(), cid, event)
	h.hub.BroadcastUser(target, event)
	w.WriteHeader(204)
}

type Message struct {
	ID             string     `json:"id"`
	ConversationID string     `json:"conversation_id"`
	SenderID       string     `json:"sender_id"`
	Kind           string     `json:"kind"`
	Body           *string    `json:"body"`
	ReplyTo        *string    `json:"reply_to_message_id"`
	ForwardedFrom  *string    `json:"forwarded_from_message_id"`
	AttachmentID   *string    `json:"attachment_id"`
	EditedAt       *time.Time `json:"edited_at"`
	DeletedAt      *time.Time `json:"deleted_at"`
	CreatedAt      time.Time  `json:"created_at"`
}

const msgCols = `id,conversation_id,sender_id,kind,body,reply_to_message_id,forwarded_from_message_id,attachment_id,edited_at,deleted_at,created_at`

func scanMsg(row pgx.Row) (Message, error) {
	var m Message
	e := row.Scan(&m.ID, &m.ConversationID, &m.SenderID, &m.Kind, &m.Body, &m.ReplyTo, &m.ForwardedFrom, &m.AttachmentID, &m.EditedAt, &m.DeletedAt, &m.CreatedAt)
	return m, e
}
func (h *Handler) messages(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	c := r.PathValue("conversation_id")
	if !h.allowed(r, c, u) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Conversation was not found."))
		return
	}
	limit := 50
	if _, e := fmt.Sscan(r.URL.Query().Get("limit"), &limit); e != nil || limit < 1 || limit > 100 {
		limit = 50
	}
	before := r.URL.Query().Get("before")
	var cursorAt any
	var cursorID any
	if before != "" {
		decoded, decodeErr := base64.RawURLEncoding.DecodeString(before)
		parts := strings.SplitN(string(decoded), "|", 2)
		if decodeErr != nil || len(parts) != 2 || parts[1] == "" {
			httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_cursor", "Message cursor is invalid."))
			return
		}
		parsedAt, parseErr := time.Parse(time.RFC3339Nano, parts[0])
		normalizedID := strings.ReplaceAll(parts[1], "-", "")
		_, idErr := hex.DecodeString(normalizedID)
		if parseErr != nil || len(parts[1]) != 36 || strings.Count(parts[1], "-") != 4 || len(normalizedID) != 32 || idErr != nil {
			httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_cursor", "Message cursor is invalid."))
			return
		}
		cursorAt = parsedAt
		cursorID = parts[1]
	}
	rows, e := h.db.Query(r.Context(), `SELECT `+msgCols+` FROM messages x WHERE conversation_id=$1 AND NOT EXISTS(SELECT 1 FROM message_user_hides h WHERE h.message_id=x.id AND h.user_id=$2) AND ($3::timestamptz IS NULL OR (x.created_at,x.id)<($3::timestamptz,$4::uuid)) ORDER BY x.created_at DESC,x.id DESC LIMIT $5`, c, u, cursorAt, cursorID, limit+1)
	if e != nil {
		errJSON(w, e)
		return
	}
	defer rows.Close()
	a := []Message{}
	for rows.Next() {
		m, e := scanMsg(rows)
		if e == nil {
			a = append(a, m)
		}
	}
	var nextCursor any
	if len(a) > limit {
		a = a[:limit]
		last := a[len(a)-1]
		raw := last.CreatedAt.UTC().Format(time.RFC3339Nano) + "|" + last.ID
		nextCursor = base64.RawURLEncoding.EncodeToString([]byte(raw))
	}
	httpx.WriteJSON(w, 200, map[string]any{"items": a, "next_cursor": nextCursor})
}
func (h *Handler) send(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	c := r.PathValue("conversation_id")
	if !h.allowed(r, c, u) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Conversation was not found."))
		return
	}
	var in struct {
		Kind       string  `json:"kind"`
		Body       *string `json:"body"`
		Reply      *string `json:"reply_to_message_id"`
		Forward    *string `json:"forwarded_from_message_id"`
		Attachment *string `json:"attachment_id"`
	}
	if !decode(w, r, &in) {
		return
	}
	if in.Attachment != nil {
		var owns bool
		if e := h.db.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM attachments WHERE id=$1 AND owner_id=$2)`, *in.Attachment, u).Scan(&owns); e != nil || !owns {
			httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Attachment was not found."))
			return
		}
	}
	if (in.Kind != "text" && in.Kind != "voice" && in.Kind != "audio") || ((in.Body == nil || strings.TrimSpace(*in.Body) == "") && in.Attachment == nil) || (in.Body != nil && len(*in.Body) > 10000) {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Message content is invalid."))
		return
	}
	m, e := scanMsg(h.db.QueryRow(r.Context(), `INSERT INTO messages(id,conversation_id,sender_id,kind,body,reply_to_message_id,forwarded_from_message_id,attachment_id) VALUES(gen_random_uuid(),$1,$2,$3,$4,$5,$6,$7) RETURNING `+msgCols, c, u, in.Kind, in.Body, in.Reply, in.Forward, in.Attachment))
	if e != nil {
		errJSON(w, e)
		return
	}
	_, _ = h.db.Exec(r.Context(), `UPDATE conversations SET updated_at=now() WHERE id=$1`, c)
	h.hub.Broadcast(r.Context(), c, map[string]any{"type": "message.created", "conversation_id": c, "message": m})
	httpx.WriteJSON(w, 201, m)
}
func (h *Handler) edit(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var in struct {
		Body string `json:"body"`
	}
	if !decode(w, r, &in) {
		return
	}
	if strings.TrimSpace(in.Body) == "" || len(in.Body) > 10000 {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Message text is invalid."))
		return
	}
	m, e := scanMsg(h.db.QueryRow(r.Context(), `UPDATE messages SET body=$1,edited_at=now() WHERE id=$2 AND sender_id=$3 AND kind='text' AND deleted_at IS NULL RETURNING `+msgCols, in.Body, r.PathValue("message_id"), u))
	if e != nil {
		errJSON(w, e)
		return
	}
	h.hub.Broadcast(r.Context(), m.ConversationID, map[string]any{"type": "message.updated", "conversation_id": m.ConversationID, "message": m})
	httpx.WriteJSON(w, 200, m)
}
func (h *Handler) delete(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("message_id")
	var cid string
	e := h.db.QueryRow(r.Context(), `SELECT m.conversation_id FROM messages m JOIN conversation_members cm ON cm.conversation_id=m.conversation_id AND cm.user_id=$2 WHERE m.id=$1`, id, u).Scan(&cid)
	if e != nil {
		errJSON(w, e)
		return
	}
	all := r.URL.Query().Get("for_everyone") == "true"
	if all {
		tag, e := h.db.Exec(r.Context(), `UPDATE messages SET deleted_at=now(),deleted_by=$1,body=NULL,attachment_id=NULL WHERE id=$2 AND sender_id=$1 AND deleted_at IS NULL`, u, id)
		if e != nil {
			errJSON(w, e)
			return
		}
		if tag.RowsAffected() == 0 {
			httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Message was not found."))
			return
		}
		h.hub.Broadcast(r.Context(), cid, map[string]any{"type": "message.deleted", "conversation_id": cid, "message_id": id, "scope": "everyone", "deleted_by": u, "deleted_at": time.Now().UTC()})
	} else {
		_, e = h.db.Exec(r.Context(), `INSERT INTO message_user_hides(message_id,user_id) VALUES($1,$2) ON CONFLICT DO NOTHING`, id, u)
		if e != nil {
			errJSON(w, e)
			return
		}
		h.hub.BroadcastUser(u, map[string]any{"type": "message.deleted", "conversation_id": cid, "message_id": id, "scope": "me", "deleted_by": u, "deleted_at": time.Now().UTC()})
	}
	w.WriteHeader(204)
}
func (h *Handler) pin(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("message_id")
	var cid string
	e := h.db.QueryRow(r.Context(), `SELECT m.conversation_id FROM messages m JOIN conversation_members cm ON cm.conversation_id=m.conversation_id AND cm.user_id=$2 WHERE m.id=$1`, id, u).Scan(&cid)
	if e != nil {
		errJSON(w, e)
		return
	}
	_, e = h.db.Exec(r.Context(), `INSERT INTO message_pins(conversation_id,message_id,pinned_by) VALUES($1,$2,$3) ON CONFLICT DO NOTHING`, cid, id, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	h.hub.Broadcast(r.Context(), cid, map[string]any{"type": "message.pinned", "conversation_id": cid, "message_id": id, "pinned_by": u, "pinned": true})
	w.WriteHeader(204)
}
func (h *Handler) read(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var in struct {
		MessageID string `json:"message_id"`
	}
	if !decode(w, r, &in) {
		return
	}
	cid := r.PathValue("conversation_id")
	now := time.Now().UTC()
	var msgExists bool
	if e := h.db.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM messages WHERE id=$1 AND conversation_id=$2)`, in.MessageID, cid).Scan(&msgExists); e != nil {
		errJSON(w, e)
		return
	}
	if !msgExists || !h.allowed(r, cid, u) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Conversation was not found."))
		return
	}
	tag, e := h.db.Exec(r.Context(), `
		UPDATE conversation_members cm
		SET last_read_message_id=$1, last_read_at=$4
		FROM messages target
		LEFT JOIN messages cur ON cur.id=(SELECT last_read_message_id FROM conversation_members WHERE conversation_id=$2 AND user_id=$3)
		WHERE cm.conversation_id=$2 AND cm.user_id=$3 AND target.id=$1 AND target.conversation_id=$2
		  AND (cm.last_read_message_id IS NULL OR (target.created_at, target.id) >= (cur.created_at, cur.id))`,
		in.MessageID, cid, u, now)
	if e != nil {
		errJSON(w, e)
		return
	}
	if tag.RowsAffected() > 0 {
		h.hub.Broadcast(r.Context(), cid, map[string]any{"type": "message.read", "conversation_id": cid, "user_id": u, "through_message_id": in.MessageID, "read_at": now})
	}
	w.WriteHeader(204)
}

func (h *Handler) search(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	q := strings.TrimPrefix(strings.TrimSpace(r.URL.Query().Get("q")), "@")
	if len(q) < 2 || len(q) > 80 {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Search text must be 2 to 80 characters."))
		return
	}
	limit := 20
	if n, e := fmt.Sscan(r.URL.Query().Get("limit"), &limit); e != nil || n == 0 || limit < 1 || limit > 50 {
		limit = 20
	}
	rows, e := h.db.Query(r.Context(), `
		SELECT id, username, COALESCE(first_name,''), COALESCE(last_name,''), COALESCE(bio,''), created_at
		FROM users
		WHERE id<>$1
		  AND (username ILIKE '%'||$2||'%'
		       OR COALESCE(first_name,'') ILIKE '%'||$2||'%'
		       OR COALESCE(last_name,'') ILIKE '%'||$2||'%'
		       OR (COALESCE(first_name,'')||' '||COALESCE(last_name,'')) ILIKE '%'||$2||'%')
		ORDER BY username LIMIT $3`, u, q, limit)
	if e != nil {
		errJSON(w, e)
		return
	}
	defer rows.Close()
	items := []map[string]any{}
	for rows.Next() {
		var id, username, first, last, bio string
		var created time.Time
		if rows.Scan(&id, &username, &first, &last, &bio, &created) == nil {
			items = append(items, map[string]any{"id": id, "username": username, "first_name": first, "last_name": last, "bio": bio, "avatar_url": nil, "created_at": created})
		}
	}
	httpx.WriteJSON(w, 200, map[string]any{"items": items})
}
func (h *Handler) unpin(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("message_id")
	var cid string
	e := h.db.QueryRow(r.Context(), `SELECT m.conversation_id FROM messages m JOIN conversation_members cm ON cm.conversation_id=m.conversation_id AND cm.user_id=$2 JOIN message_pins p ON p.message_id=m.id WHERE m.id=$1`, id, u).Scan(&cid)
	if e != nil {
		errJSON(w, e)
		return
	}
	_, e = h.db.Exec(r.Context(), `DELETE FROM message_pins WHERE message_id=$1`, id)
	if e != nil {
		errJSON(w, e)
		return
	}
	h.hub.Broadcast(r.Context(), cid, map[string]any{"type": "message.pinned", "conversation_id": cid, "message_id": id, "pinned_by": u, "pinned": false})
	w.WriteHeader(204)
}

func (h *Handler) uploadAudio(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	r.Body = http.MaxBytesReader(w, r.Body, 26<<20)
	if e := r.ParseMultipartForm(1 << 20); e != nil {
		httpx.WriteJSON(w, 413, httpx.ErrorBody("too_large", "Audio upload exceeds 25 MB."))
		return
	}
	file, head, e := r.FormFile("file")
	if e != nil {
		httpx.WriteJSON(w, 400, httpx.ErrorBody("invalid_upload", "Audio file is required."))
		return
	}
	defer file.Close()
	data, e := io.ReadAll(io.LimitReader(file, (25<<20)+1))
	if e != nil || len(data) == 0 || len(data) > 25<<20 {
		httpx.WriteJSON(w, 413, httpx.ErrorBody("too_large", "Audio upload is empty or exceeds 25 MB."))
		return
	}
	content := http.DetectContentType(data[:min(len(data), 512)])
	if !strings.HasPrefix(content, "audio/") && content != "application/ogg" && content != "application/octet-stream" {
		httpx.WriteJSON(w, 415, httpx.ErrorBody("unsupported_media_type", "Only audio files are accepted."))
		return
	}
	var duration *int64
	if raw := r.FormValue("duration_ms"); raw != "" {
		var n int64
		if _, e := fmt.Sscan(raw, &n); e != nil || n < 0 {
			httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "duration_ms must be zero or greater."))
			return
		}
		duration = &n
	}
	idBytes := make([]byte, 16)
	if _, e = rand.Read(idBytes); e != nil {
		errJSON(w, e)
		return
	}
	key := hex.EncodeToString(idBytes)
	if e = h.media.Put(r.Context(), key, content, data); e != nil {
		errJSON(w, e)
		return
	}
	name := filepath.Base(head.Filename)
	if name == "." || name == "" {
		name = "audio"
	}
	var out struct {
		ID          string    `json:"id"`
		FileName    string    `json:"file_name"`
		ContentType string    `json:"content_type"`
		ByteSize    int64     `json:"byte_size"`
		Duration    *int64    `json:"duration_ms"`
		Created     time.Time `json:"created_at"`
	}
	e = h.db.QueryRow(r.Context(), `INSERT INTO attachments(id,owner_id,storage_key,file_name,content_type,byte_size,duration_ms) VALUES(gen_random_uuid(),$1,$2,$3,$4,$5,$6) RETURNING id,file_name,content_type,byte_size,duration_ms,created_at`, u, key, name, content, len(data), duration).Scan(&out.ID, &out.FileName, &out.ContentType, &out.ByteSize, &out.Duration, &out.Created)
	if e != nil {
		_ = h.media.Delete(r.Context(), key)
		errJSON(w, e)
		return
	}
	httpx.WriteJSON(w, 201, map[string]any{"id": out.ID, "file_name": out.FileName, "content_type": out.ContentType, "byte_size": out.ByteSize, "duration_ms": out.Duration, "created_at": out.Created})
}
func (h *Handler) downloadAudio(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var key, content, name string
	e := h.db.QueryRow(r.Context(), `SELECT a.storage_key,a.content_type,a.file_name FROM attachments a WHERE a.id=$1 AND (a.owner_id=$2 OR EXISTS(SELECT 1 FROM messages m JOIN conversation_members cm ON cm.conversation_id=m.conversation_id WHERE m.attachment_id=a.id AND cm.user_id=$2))`, r.PathValue("attachment_id"), u).Scan(&key, &content, &name)
	if e != nil {
		errJSON(w, e)
		return
	}
	h.media.Serve(w, r, key, content, name)
}

func (h *Handler) updateConversation(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var in struct {
		Title *string `json:"title"`
	}
	if !decode(w, r, &in) {
		return
	}
	if in.Title == nil || strings.TrimSpace(*in.Title) == "" || len(*in.Title) > 120 {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "A group title is required."))
		return
	}
	var c Conversation
	e := h.db.QueryRow(r.Context(), `UPDATE conversations c SET title=$1,updated_at=now() FROM conversation_members m WHERE c.id=$2 AND m.conversation_id=c.id AND m.user_id=$3 AND c.kind='group' AND m.role IN ('owner','admin') RETURNING c.id,c.kind,c.title,c.created_by,c.created_at,c.updated_at`, strings.TrimSpace(*in.Title), r.PathValue("conversation_id"), u).Scan(&c.ID, &c.Kind, &c.Title, &c.CreatedBy, &c.CreatedAt, &c.UpdatedAt)
	if e != nil {
		errJSON(w, e)
		return
	}
	h.hub.Broadcast(r.Context(), c.ID, map[string]any{"type": "conversation.updated", "conversation": c})
	httpx.WriteJSON(w, 200, c)
}

type Call struct {
	ID             string     `json:"id"`
	ConversationID string     `json:"conversation_id"`
	InitiatedBy    string     `json:"initiated_by"`
	MediaKind      string     `json:"media_kind"`
	Status         string     `json:"status"`
	Provider       string     `json:"provider"`
	Channel        string     `json:"channel"`
	CreatedAt      time.Time  `json:"created_at"`
	AnsweredAt     *time.Time `json:"answered_at"`
	EndedAt        *time.Time `json:"ended_at"`
}

func scanCall(row pgx.Row) (Call, error) {
	var c Call
	e := row.Scan(&c.ID, &c.ConversationID, &c.InitiatedBy, &c.MediaKind, &c.Status, &c.Provider, &c.Channel, &c.CreatedAt, &c.AnsweredAt, &c.EndedAt)
	return c, e
}

const callCols = `id,conversation_id,initiated_by,media_kind,status,provider,provider_channel,created_at,answered_at,ended_at`

func (h *Handler) startCall(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	var in struct {
		ConversationID string `json:"conversation_id"`
		MediaKind      string `json:"media_kind"`
	}
	if !decode(w, r, &in) {
		return
	}
	if in.MediaKind != "audio" && in.MediaKind != "video" {
		httpx.WriteJSON(w, 422, httpx.ErrorBody("validation_error", "Call type must be audio or video."))
		return
	}
	if !h.allowed(r, in.ConversationID, u) {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Conversation was not found."))
		return
	}
	c, e := scanCall(h.db.QueryRow(r.Context(), `INSERT INTO call_sessions(id,conversation_id,initiated_by,media_kind,status,provider,provider_channel) VALUES(gen_random_uuid(),$1,$2,$3,'ringing','livekit',replace(gen_random_uuid()::text,'-','')) RETURNING `+callCols, in.ConversationID, u, in.MediaKind))
	if e != nil {
		errJSON(w, e)
		return
	}
	_, e = h.db.Exec(r.Context(), `INSERT INTO call_participants(call_id,user_id,status) SELECT $1,user_id,'invited' FROM conversation_members WHERE conversation_id=$2 AND user_id<>$3`, c.ID, in.ConversationID, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	_, _ = h.db.Exec(r.Context(), `INSERT INTO call_participants(call_id,user_id,status,joined_at) VALUES($1,$2,'joined',now())`, c.ID, u)
	h.hub.Broadcast(r.Context(), in.ConversationID, map[string]any{"type": "call.incoming", "call": c})
	httpx.WriteJSON(w, 201, c)
}
func (h *Handler) acceptCall(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("call_id")
	tag, e := h.db.Exec(r.Context(), `UPDATE call_participants SET status='joined',joined_at=now() WHERE call_id=$1 AND user_id=$2 AND status='invited'`, id, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	if tag.RowsAffected() == 0 {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Incoming call was not found."))
		return
	}
	_, _ = h.db.Exec(r.Context(), `UPDATE call_sessions SET status='active',answered_at=COALESCE(answered_at,now()) WHERE id=$1 AND status='ringing'`, id)
	c, e := scanCall(h.db.QueryRow(r.Context(), `SELECT `+callCols+` FROM call_sessions WHERE id=$1`, id))
	if e != nil {
		errJSON(w, e)
		return
	}
	h.hub.Broadcast(r.Context(), c.ConversationID, map[string]any{"type": "call.updated", "call": c})
	httpx.WriteJSON(w, 200, c)
}
func (h *Handler) declineCall(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("call_id")
	tag, e := h.db.Exec(r.Context(), `UPDATE call_participants SET status='declined',left_at=now() WHERE call_id=$1 AND user_id=$2 AND status='invited'`, id, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	if tag.RowsAffected() == 0 {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Incoming call was not found."))
		return
	}
	_, _ = h.db.Exec(r.Context(), `UPDATE call_sessions SET status='missed',ended_at=now() WHERE id=$1 AND status='ringing' AND NOT EXISTS(SELECT 1 FROM call_participants WHERE call_id=$1 AND status='invited')`, id)
	c, e := scanCall(h.db.QueryRow(r.Context(), `SELECT `+callCols+` FROM call_sessions WHERE id=$1`, id))
	if e == nil {
		h.hub.Broadcast(r.Context(), c.ConversationID, map[string]any{"type": "call.updated", "call": c})
	}
	w.WriteHeader(204)
}
func (h *Handler) endCall(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	id := r.PathValue("call_id")
	tag, e := h.db.Exec(r.Context(), `UPDATE call_participants SET status='left',left_at=now() WHERE call_id=$1 AND user_id=$2 AND status IN ('invited','joined')`, id, u)
	if e != nil {
		errJSON(w, e)
		return
	}
	if tag.RowsAffected() == 0 {
		httpx.WriteJSON(w, 404, httpx.ErrorBody("not_found", "Call was not found."))
		return
	}
	_, _ = h.db.Exec(r.Context(), `UPDATE call_sessions SET status='ended',ended_at=now() WHERE id=$1 AND status IN ('ringing','active') AND (initiated_by=$2 OR NOT EXISTS(SELECT 1 FROM call_participants WHERE call_id=$1 AND status='joined'))`, id, u)
	c, e := scanCall(h.db.QueryRow(r.Context(), `SELECT `+callCols+` FROM call_sessions WHERE id=$1`, id))
	if e == nil {
		h.hub.Broadcast(r.Context(), c.ConversationID, map[string]any{"type": "call.updated", "call": c})
	}
	w.WriteHeader(204)
}
func (h *Handler) callToken(w http.ResponseWriter, r *http.Request) {
	u, ok := h.uid(w, r)
	if !ok {
		return
	}
	livekitURL := strings.TrimSpace(os.Getenv("LIVEKIT_URL"))
	apiKey := strings.TrimSpace(os.Getenv("LIVEKIT_API_KEY"))
	apiSecret := strings.TrimSpace(os.Getenv("LIVEKIT_API_SECRET"))
	if livekitURL == "" || apiKey == "" || apiSecret == "" {
		httpx.WriteJSON(w, 503, httpx.ErrorBody("provider_not_configured", "LiveKit call service is not configured."))
		return
	}
	id := r.PathValue("call_id")
	var channel, status string
	e := h.db.QueryRow(r.Context(), `SELECT c.provider_channel,c.status FROM call_sessions c JOIN call_participants p ON p.call_id=c.id WHERE c.id=$1 AND p.user_id=$2 AND p.status='joined'`, id, u).Scan(&channel, &status)
	if e != nil {
		errJSON(w, e)
		return
	}
	if status != "ringing" && status != "active" {
		httpx.WriteJSON(w, 409, httpx.ErrorBody("call_not_active", "This call is no longer active."))
		return
	}
	ttl := 15 * time.Minute
	token, e := buildLiveKitToken(apiKey, apiSecret, channel, u, ttl)
	if e != nil {
		httpx.WriteJSON(w, 500, httpx.ErrorBody("token_error", "Could not create call token."))
		return
	}
	httpx.WriteJSON(w, 200, map[string]any{"provider": "livekit", "url": livekitURL, "room": channel, "token": token, "expires_at": time.Now().UTC().Add(ttl)})
}

func buildLiveKitToken(apiKey, apiSecret, room, identity string, ttl time.Duration) (string, error) {
	now := time.Now().UTC()
	headerJSON, err := json.Marshal(map[string]string{"alg": "HS256", "typ": "JWT"})
	if err != nil {
		return "", err
	}
	claimsJSON, err := json.Marshal(map[string]any{
		"iss":  apiKey,
		"sub":  identity,
		"name": identity,
		"nbf":  now.Unix(),
		"exp":  now.Add(ttl).Unix(),
		"video": map[string]any{
			"roomJoin":       true,
			"room":           room,
			"canPublish":     true,
			"canSubscribe":   true,
			"canPublishData": true,
		},
	})
	if err != nil {
		return "", err
	}
	signingInput := base64.RawURLEncoding.EncodeToString(headerJSON) + "." + base64.RawURLEncoding.EncodeToString(claimsJSON)
	mac := hmac.New(sha256.New, []byte(apiSecret))
	_, _ = mac.Write([]byte(signingInput))
	sig := base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	return signingInput + "." + sig, nil
}
