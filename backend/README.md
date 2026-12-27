# Leo Chat backend

Go API for the Leo Chat Flutter client. PostgreSQL is the source of truth. The backend keeps HTTP handlers, domain services, and PostgreSQL adapters in separate packages.

## Local database

From the repository root:

```powershell
docker compose up -d postgres
```

Copy `.env.example` to `.env` in the backend directory and fill provider values when available. The API loads `.env` without overriding environment variables already set in the shell. It uses `DATABASE_URL`, `HTTP_ADDR`, `JWT_SECRET`, `MEDIA_DIR`, social provider IDs/secrets, and Agora credentials. Defaults are for local development only. `JWT_SECRET` must be at least 32 bytes; set a private value before deploying.

## Implemented API

- Health and readiness endpoints.
- Email/password registration, login, access tokens, refresh token rotation, and logout.
- Authenticated profile read/update and user search.
- Direct and group conversation creation, listing, detail, member listing/management, and group title update.
- Message history, text/audio message metadata, reply/forward references, edit, pin/unpin, read cursor, and delete for me/everyone.
- Authenticated audio upload/download to local disk (25 MB limit).
- PostgreSQL schema and embedded migrations.

Call lifecycle endpoints for start, accept, decline, and end are present. The WebSocket endpoint supports authenticated subscriptions, typing events, ping/pong, and new-message delivery. Google, Apple, Telegram OIDC and Facebook access-token verification are implemented; Agora AccessToken2 is generated for active call participants. Complete mutation/call WebSocket event coverage remains before all mobile flows can go live. Configure the provider values listed in `.env.example` to enable external sign-in and calls.

## Run locally

```powershell
cd backend
go run ./cmd/migrate
go run ./cmd/api
```

The API listens at `http://localhost:8080`. Audio files are stored under `MEDIA_DIR` (default `./data/media`).




