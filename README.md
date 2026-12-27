# Leo Chat

A Flutter iOS-first chat client with a Go modular-monolith backend and PostgreSQL.

- `apps/mobile/` — Flutter client (owned by Antigravity).
- `backend/` — Go API, database migrations, authentication, messaging, media and call services.
- `docs/openapi.yaml` — shared REST API contract.
- `docs/realtime-events.md` — WebSocket contract.

Start the local PostgreSQL service with `docker compose up -d postgres`. See `backend/README.md` for backend setup.## Deployment configuration

A Render Blueprint is available in `render.yaml`. The backend needs a hosted PostgreSQL connection string and a public HTTPS URL before the Flutter web build can be rebuilt with `USE_MOCK_DATA=false`, `API_BASE_URL`, and `WS_BASE_URL`. See `backend/DEPLOY.md` for the hosted setup and free-tier limits.
