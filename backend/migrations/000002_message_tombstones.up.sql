ALTER TABLE messages DROP CONSTRAINT messages_content;
ALTER TABLE messages ADD CONSTRAINT messages_content CHECK (body IS NOT NULL OR attachment_id IS NOT NULL OR kind = 'system' OR deleted_at IS NOT NULL);
