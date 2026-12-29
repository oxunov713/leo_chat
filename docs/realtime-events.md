# Realtime contract

Transport: WebSocket at `GET /api/v1/realtime`. Native clients send the API access token in the `Authorization: Bearer <token>` header. Browser/web clients obtain a short-lived single-use ticket from `POST /api/v1/realtime/ticket` (with Bearer auth) and connect to `GET /api/v1/realtime?ticket=<ticket>`. The server authenticates before upgrading. Frames are UTF-8 JSON objects. All timestamps are UTC RFC 3339 strings. UUIDs are strings.

## Client to server

- `conversation.subscribe`: `{ "type": "conversation.subscribe", "conversation_id": "uuid" }`
- `conversation.unsubscribe`: `{ "type": "conversation.unsubscribe", "conversation_id": "uuid" }`
- `typing.set`: `{ "type": "typing.set", "conversation_id": "uuid", "is_typing": true }`
- `ping`: `{ "type": "ping", "nonce": "client-value" }`

The server checks current conversation membership for subscribe and typing frames. On subscribe it sends a presence snapshot for conversation members. Presence changes are emitted only to peers subscribed to a conversation where the changed user is a current member. Online status is based on live WebSocket connections on this backend instance; `last_seen_at` is persisted when a user's final connection closes. Unsupported client frame types receive an `error` frame with code `unsupported_frame`. There is no explicit call ring frame; call invitations are emitted by the REST call creation endpoint.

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
- `presence.snapshot`: `{ "type": "presence.snapshot", "conversation_id": "uuid", "users": [{ "user_id": "uuid", "is_online": true, "last_seen_at": null }] }`
- `presence.changed`: `{ "type": "presence.changed", "conversation_id": "uuid", "user_id": "uuid", "is_online": false, "last_seen_at": "timestamp" }`
- `call.incoming`: `{ "type": "call.incoming", "call": Call }`
- `call.updated`: `{ "type": "call.updated", "call": Call }`
- `error`: `{ "type": "error", "code": "forbidden", "message": "Not allowed" }`
- `pong`: `{ "type": "pong", "nonce": "client-value" }`

Conversation events are sent only to connected peers that subscribed and are current conversation members. `message.deleted` with `scope: "me"` is sent directly to the deleting user, including their other connected sessions; `conversation.member_removed` is also sent directly to the removed user so their clients can react. A removed user does not receive later conversation broadcasts. Reconnect clients should use REST history and read-cursor endpoints to catch up; WebSocket is not durable storage.

## Flutter handling

The mobile conversation BLoC applies message, presence, typing, and membership events. `CallBloc` handles `call.incoming` and `call.updated` events and coordinates LiveKit media sessions via `ApiCallRepository`.
