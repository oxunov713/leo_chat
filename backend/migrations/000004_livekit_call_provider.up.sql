ALTER TABLE call_sessions
    DROP CONSTRAINT IF EXISTS call_sessions_provider_check;

ALTER TABLE call_sessions
    ALTER COLUMN provider SET DEFAULT 'livekit';

ALTER TABLE call_sessions
    ADD CONSTRAINT call_sessions_provider_check CHECK (provider IN ('agora', 'livekit'));
