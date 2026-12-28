BEGIN;
CREATE TABLE installations (
  id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  last_active_at TEXT NOT NULL,
  is_pro INTEGER NOT NULL DEFAULT 0,
  pro_expires_at TEXT
, referral_code TEXT);

CREATE TABLE daily_usage (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  usage_date TEXT NOT NULL, -- UTC YYYY-MM-DD
  free_credits_used INTEGER NOT NULL DEFAULT 0,
  rewarded_credits_earned INTEGER NOT NULL DEFAULT 0,
  rewarded_ads_watched INTEGER NOT NULL DEFAULT 0,
  pro_credits_used INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  UNIQUE(installation_id, usage_date),
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE generation_metadata (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL,
  installation_id TEXT NOT NULL,
  category TEXT NOT NULL, -- 'reply' | 'caption' | 'hooks'
  tone TEXT,
  language TEXT,
  status TEXT NOT NULL, -- 'success' | 'failed' | 'safety_rejected'
  latency_ms INTEGER,
  created_at TEXT NOT NULL,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE subscription_entitlements (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  purchase_token TEXT NOT NULL,
  order_id TEXT,
  status TEXT NOT NULL, -- 'ACTIVE' | 'EXPIRED' | 'CANCELED'
  verified_at TEXT NOT NULL,
  expires_at TEXT,
  UNIQUE(purchase_token),
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE reward_events (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  reward_id TEXT NOT NULL,
  ad_network TEXT,
  credits_granted INTEGER NOT NULL,
  verified_at TEXT NOT NULL,
  UNIQUE(reward_id),
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE feedback_records (
  id TEXT PRIMARY KEY,
  installation_id TEXT,
  message TEXT NOT NULL,
  created_at TEXT NOT NULL
, status TEXT DEFAULT 'OPEN', resolved_by TEXT, resolved_at TEXT);

CREATE TABLE pro_cycle_usage (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  cycle_start TEXT NOT NULL, -- ISO-8601 UTC timestamp of cycle start
  cycle_end TEXT NOT NULL,   -- ISO-8601 UTC timestamp of cycle renewal/expiry
  credits_used INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE admob_ssv_transactions (
  transaction_id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  reward_id TEXT,
  key_id INTEGER NOT NULL,
  verified_at TEXT NOT NULL,
  ad_network TEXT DEFAULT 'admob',
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE ad_nonces (
  nonce TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  used_at TEXT,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE abuse_signals (
  id TEXT PRIMARY KEY,
  ip_hash TEXT NOT NULL,
  device_integrity_hash TEXT,
  request_count INTEGER NOT NULL DEFAULT 1,
  window_start TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE rate_limit_counters (
  key TEXT PRIMARY KEY,
  count INTEGER NOT NULL DEFAULT 1,
  window_start INTEGER NOT NULL, -- Unix timestamp in seconds
  expires_at INTEGER NOT NULL    -- Unix timestamp in seconds
);

CREATE TABLE daily_challenge_cache (
  cache_key TEXT PRIMARY KEY, -- SHA-256 of (challenge_id, tone, language)
  category TEXT NOT NULL,     -- 'reply' | 'caption'
  response_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

CREATE TABLE streaks (
  installation_id TEXT PRIMARY KEY,
  current_streak INTEGER NOT NULL DEFAULT 0,
  longest_streak INTEGER NOT NULL DEFAULT 0,
  last_checkin_date TEXT NOT NULL, -- UTC YYYY-MM-DD
  freeze_count INTEGER NOT NULL DEFAULT 0,
  last_freeze_used_date TEXT,
  pro_freeze_refilled_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL, last_freeze_ad_date TEXT, last_freeze_ads_count INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE xp_events (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  action_type TEXT NOT NULL, -- 'generate' | 'share' | 'save' | 'challenge' | 'streak_milestone'
  xp_points INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE milestone_claims (
  id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  milestone_day INTEGER NOT NULL, -- 3, 7, 14, 30
  reward_type TEXT NOT NULL,      -- 'credit' | 'template_pack' | 'badge'
  bonus_credits INTEGER NOT NULL DEFAULT 0,
  claimed_at TEXT NOT NULL,
  UNIQUE(installation_id, milestone_day),
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE referrals (
  id TEXT PRIMARY KEY,
  referrer_installation_id TEXT NOT NULL,
  referred_installation_id TEXT UNIQUE NOT NULL, -- Each device can only be referred once
  credits_awarded INTEGER NOT NULL DEFAULT 2,
  status TEXT NOT NULL, -- 'PENDING' | 'REWARDED' | 'REJECTED_ABUSE'
  created_at TEXT NOT NULL,
  FOREIGN KEY (referrer_installation_id) REFERENCES installations(id) ON DELETE CASCADE,
  FOREIGN KEY (referred_installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE credit_pack_purchases (
  order_id TEXT PRIMARY KEY,
  installation_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  credits_granted INTEGER NOT NULL,
  purchase_token TEXT NOT NULL,
  purchased_at TEXT NOT NULL, revoked_at TEXT,
  FOREIGN KEY (installation_id) REFERENCES installations(id) ON DELETE CASCADE
);

CREATE TABLE admin_audit_log (
  id TEXT PRIMARY KEY,
  admin_email TEXT NOT NULL,
  action TEXT NOT NULL,
  target_id TEXT,
  details_json TEXT NOT NULL,
  ip_hash TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE remote_config_versions (
  id TEXT PRIMARY KEY,
  config_key TEXT NOT NULL,
  value_json TEXT NOT NULL,
  version INTEGER NOT NULL DEFAULT 1,
  updated_by TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE daily_stats (
  stat_date TEXT PRIMARY KEY, -- UTC YYYY-MM-DD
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

CREATE TABLE rtdn_event_log (
  event_id TEXT PRIMARY KEY,
  purchase_token TEXT NOT NULL,
  notification_type INTEGER NOT NULL,
  event_time_millis BIGINT NOT NULL,
  status TEXT NOT NULL,
  processed_at TEXT NOT NULL
);

CREATE TABLE ai_daily_budget (
  stat_date TEXT PRIMARY KEY, -- UTC YYYY-MM-DD
  total_spend_usd REAL NOT NULL DEFAULT 0.0,
  max_budget_usd REAL NOT NULL DEFAULT 25.0,
  is_tripped INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

CREATE TABLE "idempotency_keys" (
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

CREATE TABLE "bans" (
  installation_id TEXT PRIMARY KEY,
  reason TEXT NOT NULL,
  banned_by TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE analytics_events (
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

CREATE TABLE used_integrity_tokens (
  token_hash TEXT PRIMARY KEY,
  purpose TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX idx_installations_last_active ON installations(last_active_at);

CREATE INDEX idx_generation_metadata_date ON generation_metadata(created_at);

CREATE INDEX idx_pro_cycle_lookup ON pro_cycle_usage(installation_id, cycle_start, cycle_end);

CREATE INDEX idx_admob_ssv_inst ON admob_ssv_transactions(installation_id);

CREATE INDEX idx_ad_nonces_expiry ON ad_nonces(expires_at);

CREATE INDEX idx_abuse_signals_lookup ON abuse_signals(ip_hash, window_start);

CREATE INDEX idx_rate_limit_expiry ON rate_limit_counters(expires_at);

CREATE INDEX idx_challenge_cache_expiry ON daily_challenge_cache(expires_at);

CREATE INDEX idx_streaks_checkin ON streaks(last_checkin_date);

CREATE INDEX idx_xp_events_inst ON xp_events(installation_id, created_at);

CREATE INDEX idx_milestone_claims_lookup ON milestone_claims(installation_id, milestone_day);

CREATE INDEX idx_referrals_referrer ON referrals(referrer_installation_id);

CREATE INDEX idx_credit_pack_installation ON credit_pack_purchases(installation_id);

CREATE INDEX idx_daily_usage_inst_date ON daily_usage(installation_id, usage_date);

CREATE INDEX idx_entitlements_inst ON subscription_entitlements(installation_id);

CREATE INDEX idx_gen_meta_inst ON generation_metadata(installation_id);

CREATE INDEX idx_admin_audit_created ON admin_audit_log(created_at);

CREATE INDEX idx_admin_audit_target ON admin_audit_log(target_id);

CREATE INDEX idx_admin_audit_admin ON admin_audit_log(admin_email);

CREATE INDEX idx_remote_config_key_ver ON remote_config_versions(config_key, version);

CREATE INDEX idx_rtdn_token_time ON rtdn_event_log(purchase_token, event_time_millis);

CREATE INDEX idx_daily_usage_date_credits ON daily_usage(usage_date, free_credits_used);

CREATE INDEX idx_gen_metadata_inst_date ON generation_metadata(installation_id, created_at);

CREATE INDEX idx_feedback_status_created ON feedback_records(status, created_at);

CREATE UNIQUE INDEX idx_credit_pack_token ON credit_pack_purchases(purchase_token);

CREATE INDEX idx_idempotency_expiry ON idempotency_keys(expires_at);

CREATE INDEX idx_idempotency_inst ON idempotency_keys(installation_id, endpoint);

CREATE INDEX idx_bans_created ON bans(created_at);

CREATE UNIQUE INDEX idx_installations_referral_code ON installations(referral_code);

CREATE UNIQUE INDEX idx_admob_ssv_reward_id
  ON admob_ssv_transactions(installation_id, reward_id)
  WHERE reward_id IS NOT NULL;

CREATE UNIQUE INDEX idx_remote_config_unique_ver
  ON remote_config_versions(config_key, version);

CREATE INDEX idx_analytics_event_created
  ON analytics_events(event_name, created_at DESC);

CREATE INDEX idx_analytics_install_created
  ON analytics_events(installation_id, created_at DESC);

CREATE INDEX idx_used_integrity_expiry
  ON used_integrity_tokens(expires_at);

CREATE INDEX idx_installations_created
  ON installations(created_at);

CREATE INDEX idx_entitlements_status_exp
  ON subscription_entitlements(status, expires_at);

CREATE INDEX idx_abuse_req_count
  ON abuse_signals(request_count DESC);

CREATE INDEX idx_xp_action_created
  ON xp_events(installation_id, action_type, created_at DESC);

CREATE INDEX idx_daily_rewarded_earned
  ON daily_usage(installation_id, rewarded_credits_earned, usage_date);
COMMIT;
