# Render deployment

The repository blueprint at `render.yaml` creates the Go API service. Connect this repository to Render, then create a Neon Postgres project and set `DATABASE_URL` from its connection string (include `sslmode=require`). Render runs the embedded database migrations before starting the API.

Render requires a Git provider repository for automatic deploys. Keep the repository private and do not commit `backend/.env`; it is ignored by `.gitignore`. The Blueprint generates a private JWT secret and asks for the database URL and Google web OAuth client ID.

The default Blueprint allows browser calls from `https://leo-chat-portfolio-azizbek.netlify.app`. Add any Netlify preview/custom domains to `CORS_ALLOWED_ORIGINS` as comma-separated exact origins.

The free Render service sleeps after 15 minutes without traffic and can take about one minute to wake. Its filesystem is temporary, so audio uploads stored locally can disappear after restart. The Free Render Postgres option expires after 30 days; use Neon for this setup.
