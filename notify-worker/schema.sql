CREATE TABLE IF NOT EXISTS matches (
  id TEXT PRIMARY KEY,
  k INTEGER NOT NULL,
  data TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS feedback (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  at INTEGER NOT NULL,
  message TEXT NOT NULL,
  contact TEXT NOT NULL DEFAULT '',
  ip TEXT NOT NULL DEFAULT '',
  version TEXT NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS tips (
  id TEXT PRIMARY KEY,
  day TEXT NOT NULL,
  kick INTEGER NOT NULL,
  league TEXT NOT NULL DEFAULT '',
  league_name TEXT NOT NULL DEFAULT '',
  home_id TEXT NOT NULL,
  home_name TEXT NOT NULL,
  home_logo TEXT NOT NULL DEFAULT '',
  away_id TEXT NOT NULL,
  away_name TEXT NOT NULL,
  away_logo TEXT NOT NULL DEFAULT '',
  market TEXT NOT NULL,
  tier TEXT NOT NULL,
  label TEXT NOT NULL,
  strength TEXT NOT NULL,
  passed INTEGER NOT NULL,
  total INTEGER NOT NULL,
  reasons TEXT NOT NULL,
  goals TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  hg INTEGER,
  ag INTEGER,
  created INTEGER NOT NULL,
  settled INTEGER
);

CREATE INDEX IF NOT EXISTS tips_kick ON tips (kick);

CREATE TABLE IF NOT EXISTS tip_scan (
  match_id TEXT PRIMARY KEY,
  day TEXT NOT NULL,
  kick INTEGER NOT NULL,
  data TEXT NOT NULL
);

-- One row (id 1): the owner's switch for the whole Tips feature. No row means on.
CREATE TABLE IF NOT EXISTS tips_switch (
  id INTEGER PRIMARY KEY,
  enabled INTEGER NOT NULL DEFAULT 1,
  changed INTEGER
);

CREATE TABLE IF NOT EXISTS tip_days (
  day TEXT PRIMARY KEY,
  published INTEGER NOT NULL DEFAULT 0,
  started INTEGER NOT NULL,
  published_at INTEGER
);

-- Goal minutes of past matches, so each one is read only once.
CREATE TABLE IF NOT EXISTS goal_times (
  event_id TEXT PRIMARY KEY,
  data TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS big_tips (
  id TEXT PRIMARY KEY,
  day TEXT NOT NULL,
  kick INTEGER NOT NULL,
  league TEXT NOT NULL DEFAULT '',
  league_name TEXT NOT NULL DEFAULT '',
  home_id TEXT NOT NULL,
  home_name TEXT NOT NULL,
  home_logo TEXT NOT NULL DEFAULT '',
  away_id TEXT NOT NULL,
  away_name TEXT NOT NULL,
  away_logo TEXT NOT NULL DEFAULT '',
  market TEXT NOT NULL,
  tier TEXT NOT NULL,
  label TEXT NOT NULL,
  strength TEXT NOT NULL,
  passed INTEGER NOT NULL,
  total INTEGER NOT NULL,
  reasons TEXT NOT NULL,
  goals TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  hg INTEGER,
  ag INTEGER,
  created INTEGER NOT NULL,
  settled INTEGER
);

-- Web admin: wrong sign in tries, and messages the owner sent.
CREATE TABLE IF NOT EXISTS admin_fails (ip TEXT NOT NULL, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS admin_sent (id INTEGER PRIMARY KEY AUTOINCREMENT, at INTEGER NOT NULL, title TEXT NOT NULL, body TEXT NOT NULL, ok INTEGER NOT NULL);

-- Web admin step 2: one row per installed app (random ID made by the app),
-- the owner's controls, and who received or opened each notification.
CREATE TABLE IF NOT EXISTS installs (id TEXT PRIMARY KEY, first_at INTEGER NOT NULL, last_at INTEGER NOT NULL, build INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS installs_first ON installs (first_at);
CREATE TABLE IF NOT EXISTS app_config (id INTEGER PRIMARY KEY, ads_on INTEGER NOT NULL, gap_minutes INTEGER NOT NULL, min_build INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS app_reports (nid INTEGER NOT NULL, kind TEXT NOT NULL, id TEXT NOT NULL, PRIMARY KEY (nid, kind, id));

-- Feedback the owner has marked as read.
CREATE TABLE IF NOT EXISTS feedback_read (id INTEGER PRIMARY KEY);
