-- ReplyVibe AI Database Migration 0012_analytics_and_hardening.sql
-- Adds privacy-safe funnel analytics table, Play Integrity replay guard,
-- missing query indexes, and cleans duplicate indexes.

-- 1. Privacy-safe product funnel analytics (whitelisted discrete events only, zero PII/prompts)
CREATE TABLE IF NOT EXISTS analytics_events (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  event_name TEXT NOT NULL,
  action_type TEXT,
  plan_id TEXT,
  source TEXT,
  variant TEXT,
  error_code TEXT,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_analytics_event_created
  ON analytics_events(event_name, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_analytics_install_created
  ON analytics_events(installation_id, created_at DESC);

-- 2. Single-use Play Integrity token replay guard
CREATE TABLE IF NOT EXISTS used_integrity_tokens (
  token_hash TEXT PRIMARY KEY,
  purpose TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_used_integrity_expiry
  ON used_integrity_tokens(expires_at);

-- 3. Performance indexes for stats & quota queries
CREATE INDEX IF NOT EXISTS idx_installations_created
  ON installations(created_at);
CREATE INDEX IF NOT EXISTS idx_installations_last_active
  ON installations(last_active_at);
CREATE INDEX IF NOT EXISTS idx_entitlements_status_exp
  ON subscription_entitlements(status, expires_at);
CREATE INDEX IF NOT EXISTS idx_abuse_req_count
  ON abuse_signals(request_count DESC);
CREATE INDEX IF NOT EXISTS idx_xp_action_created
  ON xp_events(installation_id, action_type, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_daily_rewarded_earned
  ON daily_usage(installation_id, rewarded_credits_earned, usage_date);

-- 4. Drop duplicate indexes that add unnecessary write overhead
DROP INDEX IF EXISTS idx_daily_usage_lookup;
DROP INDEX IF EXISTS idx_entitlements_token;
DROP INDEX IF EXISTS idx_idempotency_inst_endpoint;

