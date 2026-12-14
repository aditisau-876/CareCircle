-- CareCircle Batch 6 lifecycle migration (Neon/PostgreSQL)
-- Safe to execute more than once.
ALTER TABLE care_requests
  ADD COLUMN IF NOT EXISTS arrival_code_hash VARCHAR(64),
  ADD COLUMN IF NOT EXISTS arrival_code_expires_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS arrival_code_attempts INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS arrival_verified_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS completion_notes TEXT,
  ADD COLUMN IF NOT EXISTS purchase_amount DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS receipt_added BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS family_confirmed_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS ix_care_requests_status_completed_at
  ON care_requests (status, completed_at);

CREATE INDEX IF NOT EXISTS ix_care_status_events_request_created
  ON care_status_events (care_request_id, created_at);
