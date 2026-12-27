# Realtime contract

Transport: WebSocket at `GET /api/v1/realtime`. Send the API access token in the `Authorization: Bearer <token>` header. The server authenticates before upgrading. Frames are UTF-8 JSON objects. All timestamps are UTC RFC 3339 strings. UUIDs are strings.

## Client to server

- `conversation.subscribe`: `{ "type": "conversation.subscribe", "conversation_id": "uuid" }`
- `conversation.unsubscribe`: `{ "type": "conversation.unsubscribe", "conversation_id": "uuid" }`
- `typing.set`: `{ "type": "typing.set", "conversation_id": "uuid", "is_typing": true }`
- `presence.set`: `{ "type": "presence.set", "is_online": true }`
- `call.ring`: `{ "type": "call.ring", "call_id": "uuid" }` (sent after REST call creation only if implementation needs an explicit invite ack)
- `ping`: `{ "type": "ping", "nonce": "client-value" }`

Messages are created through REST `POST /conversations/{conversation_id}/messages`. The server persists first, returns the created message, and then emits `message.created` to subscribed members. REST mutation endpoints likewise persist first and broadcast the corresponding event.

## Server to client

- `message.created`: `{ "type": "message.created", "conversation_id": "uuid", "message": Message }`
- `message.updated`: `{ "type": "message.updated", "conversation_id": "uuid", "message": Message }`
- `message.deleted`: `{ "type": "message.deleted", "conversation_id": "uuid", "message_id": "uuid", "scope": "me|everyone", "deleted_by": "uuid", "deleted_at": "timestamp" }`
- `message.pinned`: `{ "type": "message.pinned", "conversation_id": "uuid", "message_id": "uuid", "pinned_by": "uuid", "pinned": true }`
- `message.read`: `{ "type": "message.read", "conversation_id": "uuid", "user_id": "uuid", "through_message_id": "uuid", "read_at": "timestamp" }`
- `conversation.updated`: `{ "type": "conversation.updated", "conversation": Conversation }`
- `conversation.member_added`: `{ "type": "conversation.member_added", "conversation_id": "uuid", "members": [ConversationMember] }`
- `conversation.member_removed`: `{ "type": "conversation.member_removed", "conversation_id": "uuid", "user_id": "uuid" }`
- `typing.changed`: `{ "type": "typing.changed", "conversation_id": "uuid", "user_id": "uuid", "is_typing": true }`
- `presence.changed`: `{ "type": "presence.changed", "user_id": "uuid", "is_online": true, "last_seen_at": null }`
- `call.incoming`: `{ "type": "call.incoming", "call": Call }`
- `call.updated`: `{ "type": "call.updated", "call": Call }`
- `error`: `{ "type": "error", "code": "forbidden", "message": "Not allowed" }`
- `pong`: `{ "type": "pong", "nonce": "client-value" }`

The backend enforces conversation membership on subscribe and every event. A client must not receive events for a conversation after being removed from it. Reconnect clients should use REST history and read-cursor endpoints to catch up; WebSocket is not durable storage.