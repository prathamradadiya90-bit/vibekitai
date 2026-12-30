-- ReplyVibe AI Database Migration 0013_replay_ledger.sql
-- Detached non-PII SHA-256 replay ledger (intentionally no FK to installations)
-- so GDPR data erasure deletes user rows without allowing replay of paid credit packs
-- or AdMob SSV transactions.

CREATE TABLE IF NOT EXISTS replay_ledger (
  hash TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_replay_ledger_kind_created
  ON replay_ledger(kind, created_at);
