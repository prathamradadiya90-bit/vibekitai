-- ReplyVibe AI — PostgreSQL Schema (equivalent to D1 migrations 0001–0012)
-- Idempotent: safe to run repeatedly on Neon Postgres via direct connection (DATABASE_URL_UNPOOLED).

CREATE TABLE IF NOT EXISTS installations (
  id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  last_active_at TEXT NOT NULL,
  is_pro INTEGER NOT NULL DEFAULT 0,
  pro_expires_at TEXT,
  referral_code TEXT
);

CREATE INDEX IF NOT EXISTS idx_installations_last_active ON installations(last_active_at);
CREATE INDEX IF NOT EXISTS idx_installations_created ON installations(created_at);
CREATE UNIQUE INDEX IF NOT EXISTS idx_installations_referral_code ON installations(referral_code);

CREATE TABLE IF NOT EXISTS daily_usage (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  usage_date TEXT NOT NULL,
  free_credits_used INTEGER NOT NULL DEFAULT 0,
  rewarded_credits_earned INTEGER NOT NULL DEFAULT 0,
  rewarded_ads_watched INTEGER NOT NULL DEFAULT 0,
  pro_credits_used INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  UNIQUE(installation_id, usage_date)
);

CREATE INDEX IF NOT EXISTS idx_daily_usage_inst_date ON daily_usage(installation_id, usage_date);
CREATE INDEX IF NOT EXISTS idx_daily_usage_date_credits ON daily_usage(usage_date, free_credits_used);
CREATE INDEX IF NOT EXISTS idx_daily_rewarded_earned ON daily_usage(installation_id, rewarded_credits_earned, usage_date);

CREATE TABLE IF NOT EXISTS generation_metadata (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  category TEXT NOT NULL,
  tone TEXT,
  language TEXT,
  status TEXT NOT NULL,
  latency_ms INTEGER,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_generation_metadata_date ON generation_metadata(created_at);
CREATE INDEX IF NOT EXISTS idx_gen_meta_inst ON generation_metadata(installation_id);
CREATE INDEX IF NOT EXISTS idx_gen_metadata_inst_date ON generation_metadata(installation_id, created_at);

CREATE TABLE IF NOT EXISTS subscription_entitlements (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  product_id TEXT NOT NULL,
  purchase_token TEXT NOT NULL UNIQUE,
  order_id TEXT,
  status TEXT NOT NULL,
  verified_at TEXT NOT NULL,
  expires_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_entitlements_inst ON subscription_entitlements(installation_id);
CREATE INDEX IF NOT EXISTS idx_entitlements_status_exp ON subscription_entitlements(status, expires_at);

CREATE TABLE IF NOT EXISTS reward_events (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  reward_id TEXT NOT NULL UNIQUE,
  ad_network TEXT,
  credits_granted INTEGER NOT NULL,
  verified_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS feedback_records (
  id TEXT PRIMARY KEY,
  installation_id TEXT,
  message TEXT NOT NULL,
  created_at TEXT NOT NULL,
  status TEXT DEFAULT 'open',
  resolved_by TEXT,
  resolved_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_feedback_status_created ON feedback_records(status, created_at);

CREATE TABLE IF NOT EXISTS pro_cycle_usage (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  cycle_start TEXT NOT NULL,
  cycle_end TEXT NOT NULL,
  credits_used INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_pro_cycle_lookup ON pro_cycle_usage(installation_id, cycle_start, cycle_end);

CREATE TABLE IF NOT EXISTS admob_ssv_transactions (
  transaction_id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  reward_id TEXT,
  key_id BIGINT NOT NULL,
  verified_at TEXT NOT NULL,
  ad_network TEXT DEFAULT 'admob'
);

CREATE INDEX IF NOT EXISTS idx_admob_ssv_inst ON admob_ssv_transactions(installation_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_admob_ssv_reward_id
  ON admob_ssv_transactions(installation_id, reward_id)
  WHERE reward_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS ad_nonces (
  nonce TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  used_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_ad_nonces_expiry ON ad_nonces(expires_at);

CREATE TABLE IF NOT EXISTS abuse_signals (
  id TEXT PRIMARY KEY,
  ip_hash TEXT NOT NULL,
  device_integrity_hash TEXT,
  request_count INTEGER NOT NULL DEFAULT 1,
  window_start TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_abuse_signals_lookup ON abuse_signals(ip_hash, window_start);
CREATE INDEX IF NOT EXISTS idx_abuse_req_count ON abuse_signals(request_count DESC);

CREATE TABLE IF NOT EXISTS rate_limit_counters (
  key TEXT PRIMARY KEY,
  count INTEGER NOT NULL DEFAULT 1,
  window_start BIGINT NOT NULL,
  expires_at BIGINT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_rate_limit_expiry ON rate_limit_counters(expires_at);

CREATE TABLE IF NOT EXISTS daily_challenge_cache (
  cache_key TEXT PRIMARY KEY,
  category TEXT NOT NULL,
  response_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_challenge_cache_expiry ON daily_challenge_cache(expires_at);

CREATE TABLE IF NOT EXISTS streaks (
  installation_id TEXT PRIMARY KEY REFERENCES installations(id) ON DELETE CASCADE,
  current_streak INTEGER NOT NULL DEFAULT 0,
  longest_streak INTEGER NOT NULL DEFAULT 0,
  last_checkin_date TEXT NOT NULL,
  freeze_count INTEGER NOT NULL DEFAULT 0,
  last_freeze_used_date TEXT,
  pro_freeze_refilled_at TEXT,
  last_freeze_ad_date TEXT,
  last_freeze_ads_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_streaks_checkin ON streaks(last_checkin_date);

CREATE TABLE IF NOT EXISTS xp_events (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  action_type TEXT NOT NULL,
  xp_points INTEGER NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_xp_events_inst ON xp_events(installation_id, created_at);
CREATE INDEX IF NOT EXISTS idx_xp_action_created ON xp_events(installation_id, action_type, created_at DESC);

CREATE TABLE IF NOT EXISTS milestone_claims (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  milestone_day INTEGER NOT NULL,
  reward_type TEXT NOT NULL,
  bonus_credits INTEGER NOT NULL DEFAULT 0,
  claimed_at TEXT NOT NULL,
  UNIQUE(installation_id, milestone_day)
);

CREATE INDEX IF NOT EXISTS idx_milestone_claims_lookup ON milestone_claims(installation_id, milestone_day);

CREATE TABLE IF NOT EXISTS referrals (
  id TEXT PRIMARY KEY,
  referrer_installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  referred_installation_id TEXT NOT NULL UNIQUE REFERENCES installations(id) ON DELETE CASCADE,
  credits_awarded INTEGER NOT NULL DEFAULT 2,
  status TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_referrals_referrer ON referrals(referrer_installation_id);

CREATE TABLE IF NOT EXISTS credit_pack_purchases (
  order_id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
  product_id TEXT NOT NULL,
  credits_granted INTEGER NOT NULL,
  purchase_token TEXT NOT NULL,
  purchased_at TEXT NOT NULL,
  revoked_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_credit_pack_installation ON credit_pack_purchases(installation_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_credit_pack_token ON credit_pack_purchases(purchase_token);

CREATE TABLE IF NOT EXISTS admin_audit_log (
  id TEXT PRIMARY KEY,
  admin_email TEXT NOT NULL,
  action TEXT NOT NULL,
  target_id TEXT,
  details_json TEXT NOT NULL,
  ip_hash TEXT,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_admin_audit_created ON admin_audit_log(created_at);
CREATE INDEX IF NOT EXISTS idx_admin_audit_target ON admin_audit_log(target_id);
CREATE INDEX IF NOT EXISTS idx_admin_audit_admin ON admin_audit_log(admin_email);

CREATE TABLE IF NOT EXISTS remote_config_versions (
  id TEXT PRIMARY KEY,
  config_key TEXT NOT NULL,
  value_json TEXT NOT NULL,
  version INTEGER NOT NULL DEFAULT 1,
  updated_by TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_remote_config_key_ver ON remote_config_versions(config_key, version);
CREATE UNIQUE INDEX IF NOT EXISTS idx_remote_config_unique_ver ON remote_config_versions(config_key, version);

-- Intentionally no FK to installations so self-deletion cannot erase bans and pre-bans work.
CREATE TABLE IF NOT EXISTS bans (
  installation_id TEXT PRIMARY KEY,
  reason TEXT NOT NULL,
  banned_by TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_bans_created ON bans(created_at);

CREATE TABLE IF NOT EXISTS daily_stats (
  stat_date TEXT PRIMARY KEY,
  dau INTEGER NOT NULL DEFAULT 0,
  wau INTEGER NOT NULL DEFAULT 0,
  mau INTEGER NOT NULL DEFAULT 0,
  new_installs INTEGER NOT NULL DEFAULT 0,
  total_generations INTEGER NOT NULL DEFAULT 0,
  failed_generations INTEGER NOT NULL DEFAULT 0,
  avg_latency_ms INTEGER NOT NULL DEFAULT 0,
  p95_latency_ms INTEGER NOT NULL DEFAULT 0,
  rewarded_ads INTEGER NOT NULL DEFAULT 0,
  pro_active_count INTEGER NOT NULL DEFAULT 0,
  estimated_revenue_inr INTEGER NOT NULL DEFAULT 0,
  computed_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS idempotency_keys (
  idempotency_key TEXT NOT NULL,
  installation_id TEXT NOT NULL,
  endpoint TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  response_json TEXT NOT NULL,
  status_code INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  PRIMARY KEY (installation_id, endpoint, idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_idempotency_expiry ON idempotency_keys(expires_at);
CREATE INDEX IF NOT EXISTS idx_idempotency_inst ON idempotency_keys(installation_id, endpoint);

CREATE TABLE IF NOT EXISTS rtdn_event_log (
  event_id TEXT PRIMARY KEY,
  purchase_token TEXT NOT NULL,
  notification_type INTEGER NOT NULL,
  event_time_millis BIGINT NOT NULL,
  status TEXT NOT NULL,
  processed_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_rtdn_token_time ON rtdn_event_log(purchase_token, event_time_millis);

CREATE TABLE IF NOT EXISTS ai_daily_budget (
  stat_date TEXT PRIMARY KEY,
  total_spend_usd DOUBLE PRECISION NOT NULL DEFAULT 0.0,
  max_budget_usd DOUBLE PRECISION NOT NULL DEFAULT 25.0,
  is_tripped INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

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

CREATE INDEX IF NOT EXISTS idx_analytics_event_created ON analytics_events(event_name, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_analytics_install_created ON analytics_events(installation_id, created_at DESC);

CREATE TABLE IF NOT EXISTS used_integrity_tokens (
  token_hash TEXT PRIMARY KEY,
  purpose TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_used_integrity_expiry ON used_integrity_tokens(expires_at);

-- Intentionally no FK to installations so GDPR erasure cannot reset payment or SSV replay protection.
CREATE TABLE IF NOT EXISTS replay_ledger (
  hash TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_replay_ledger_kind_created ON replay_ledger(kind, created_at);
