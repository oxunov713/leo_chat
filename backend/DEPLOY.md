# Render deployment

The repository blueprint at `render.yaml` creates the Go API service. Connect this repository to Render, then create a Neon Postgres project and set `DATABASE_URL` from its connection string (include `sslmode=require`). Render runs the embedded database migrations before starting the API.

Render requires a Git provider repository for automatic deploys. Keep the repository private and do not commit `backend/.env`; it is ignored by `.gitignore`. The Blueprint generates a private JWT secret and asks for the database URL, Google web OAuth client ID, Telegram Login client ID, and Telegram Login client secret.

For Telegram Login, use the OIDC Client ID and Client Secret from the Login Widget section in @BotFather. Keep `TELEGRAM_CLIENT_SECRET` only in Render. The Android/iOS app uses PKCE and sends its authorization code to `POST /api/v1/auth/providers/telegram/exchange`; Render exchanges it with Telegram and validates the returned ID token. Register `leochat://telegram-auth` as an allowed redirect URI in @BotFather. After deploying the web app, add its exact Cloudflare Pages origin (for example, `https://YOUR_PROJECT.pages.dev`) as an allowed website origin in @BotFather and the web login redirect URI; the web SDK redirects back to the current page. Add the same exact origin to the Google OAuth client's authorized JavaScript origins.

Set `CORS_ALLOWED_ORIGINS` in Render to include the exact Cloudflare Pages origin, for example `https://YOUR_PROJECT.pages.dev`. If you add a custom domain or use a preview domain, add each origin explicitly as a comma-separated value. The default Blueprint still includes the former Netlify origin; replace it for the Cloudflare deployment.

The free Render service sleeps after 15 minutes without traffic and can take about one minute to wake. Its filesystem is temporary, so audio uploads stored locally can disappear after restart. The Free Render Postgres option expires after 30 days; use Neon for this setup.
