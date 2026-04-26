-- =============================================================
--  PropTracker — Esquema de base de datos v2.0
--  Compatible con PostgreSQL 14+
--  Uso: psql -U postgres -d proptracker -f database.sql
-- =============================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ─── USERS ───────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS users (
  id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  username      VARCHAR(50)  UNIQUE NOT NULL,
  display_name  VARCHAR(100) NOT NULL,
  email         VARCHAR(255) UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  avatar        TEXT,                           -- base64 o URL
  bio           TEXT,
  country       VARCHAR(100),
  is_public     BOOLEAN      DEFAULT true,
  xp            INTEGER      DEFAULT 0,
  level         INTEGER      DEFAULT 1,
  badges        TEXT[]       DEFAULT '{}',
  join_date     TIMESTAMPTZ  DEFAULT NOW(),
  created_at    TIMESTAMPTZ  DEFAULT NOW(),
  updated_at    TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── ACCOUNTS (cuentas de prop firms) ────────────────────────
CREATE TABLE IF NOT EXISTS accounts (
  id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID         REFERENCES users(id) ON DELETE CASCADE NOT NULL,
  name        VARCHAR(100) NOT NULL,
  type        VARCHAR(20)  NOT NULL CHECK (type IN ('evaluacion', 'live')),
  status      VARCHAR(20)  NOT NULL DEFAULT 'activa'
                           CHECK (status IN ('activa', 'suspendida', 'completada')),
  company     VARCHAR(100) NOT NULL,
  size        DECIMAL(15,2) NOT NULL DEFAULT 0,
  cost        DECIMAL(15,2) NOT NULL DEFAULT 0,
  earnings    DECIMAL(15,2)          DEFAULT 0,   -- suma de daily_entries.pnl
  withdrawals DECIMAL(15,2)          DEFAULT 0,   -- suma de withdrawals.amount
  start_date  DATE         NOT NULL DEFAULT CURRENT_DATE,
  end_date    DATE,
  created_at  TIMESTAMPTZ  DEFAULT NOW(),
  updated_at  TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── DAILY ENTRIES (P&L diario por cuenta) ───────────────────
CREATE TABLE IF NOT EXISTS daily_entries (
  id         UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id UUID         REFERENCES accounts(id) ON DELETE CASCADE NOT NULL,
  user_id    UUID         REFERENCES users(id)    ON DELETE CASCADE NOT NULL,
  date       DATE         NOT NULL,
  pnl        DECIMAL(15,2) NOT NULL,
  created_at TIMESTAMPTZ  DEFAULT NOW(),
  UNIQUE (account_id, date)                       -- un registro por día/cuenta
);

-- ─── WITHDRAWALS (retiros/payouts) ───────────────────────────
CREATE TABLE IF NOT EXISTS withdrawals (
  id         UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id UUID         REFERENCES accounts(id) ON DELETE CASCADE NOT NULL,
  user_id    UUID         REFERENCES users(id)    ON DELETE CASCADE NOT NULL,
  amount     DECIMAL(15,2) NOT NULL,
  note       TEXT,
  date       TIMESTAMPTZ  DEFAULT NOW(),
  created_at TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── SOCIAL FOLLOWS ──────────────────────────────────────────
CREATE TABLE IF NOT EXISTS user_follows (
  follower_id  UUID REFERENCES users(id) ON DELETE CASCADE,
  following_id UUID REFERENCES users(id) ON DELETE CASCADE,
  created_at   TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (follower_id, following_id)
);

-- ─── CHALLENGES (definiciones globales) ──────────────────────
CREATE TABLE IF NOT EXISTS challenges (
  id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  title       VARCHAR(200) NOT NULL,
  description TEXT,
  type        VARCHAR(20)  DEFAULT 'community'
                           CHECK (type IN ('personal', 'community')),
  metric      VARCHAR(50)  NOT NULL,
  target      INTEGER      NOT NULL,
  period      VARCHAR(20)  CHECK (period IN ('week', 'month', 'quarter', 'alltime')),
  xp_reward   INTEGER      DEFAULT 200,
  difficulty  VARCHAR(20)  DEFAULT 'medium'
                           CHECK (difficulty IN ('easy', 'medium', 'hard', 'legendary')),
  icon        TEXT         DEFAULT '🎯',
  start_date  DATE,
  end_date    DATE,
  is_active   BOOLEAN      DEFAULT true,
  created_at  TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── USER CHALLENGES (progreso por usuario) ──────────────────
CREATE TABLE IF NOT EXISTS user_challenges (
  id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id        UUID         REFERENCES users(id)      ON DELETE CASCADE,
  challenge_id   UUID         REFERENCES challenges(id) ON DELETE CASCADE,
  progress       INTEGER      DEFAULT 0,
  completed      BOOLEAN      DEFAULT false,
  completed_date TIMESTAMPTZ,
  created_at     TIMESTAMPTZ  DEFAULT NOW(),
  UNIQUE (user_id, challenge_id)
);

-- ─── ACTIVITY FEED ───────────────────────────────────────────
CREATE TABLE IF NOT EXISTS activity_feed (
  id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID         REFERENCES users(id) ON DELETE CASCADE NOT NULL,
  type        VARCHAR(50)  NOT NULL,
  description TEXT         NOT NULL,
  metadata    JSONB        DEFAULT '{}',
  reactions   JSONB        DEFAULT '{"👏": 0, "🔥": 0, "💪": 0}',
  created_at  TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── INDEXES ─────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_accounts_user      ON accounts(user_id);
CREATE INDEX IF NOT EXISTS idx_daily_entries_acc  ON daily_entries(account_id);
CREATE INDEX IF NOT EXISTS idx_daily_entries_user ON daily_entries(user_id);
CREATE INDEX IF NOT EXISTS idx_daily_entries_date ON daily_entries(date DESC);
CREATE INDEX IF NOT EXISTS idx_withdrawals_acc    ON withdrawals(account_id);
CREATE INDEX IF NOT EXISTS idx_withdrawals_user   ON withdrawals(user_id);
CREATE INDEX IF NOT EXISTS idx_activity_user      ON activity_feed(user_id);
CREATE INDEX IF NOT EXISTS idx_activity_ts        ON activity_feed(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_users_public       ON users(is_public) WHERE is_public = true;

-- ─── CHALLENGES SEED ─────────────────────────────────────────
INSERT INTO challenges
  (title, description, type, metric, target, period, xp_reward, difficulty, icon)
VALUES
  ('Primera evaluación',  'Aprueba tu primera evaluación y conviértela en cuenta live',  'personal',  'approvals',           1,     'alltime',  50,  'easy',       '🏆'),
  ('Primer retiro',       'Realiza tu primer retiro de beneficios',                       'personal',  'withdrawals_count',   1,     'alltime',  100, 'easy',       '💰'),
  ('Racha de 3',          'Aprueba 3 evaluaciones sin suspender ninguna',                 'personal',  'approvals',           3,     'alltime',  200, 'medium',     '🔥'),
  ('Mes productivo',      'Realiza 3 retiros en el mismo mes',                            'community', 'withdrawals_count',   3,     'month',    300, 'medium',     '📅'),
  ('Top 10 ranking',      'Alcanza el top 10 del ranking global',                         'community', 'ranking',             10,    'alltime',  500, 'hard',       '👑'),
  ('Inversor serio',      'Acumula €10.000 en retiros totales',                           'personal',  'withdrawals_amount',  10000, 'alltime',  400, 'hard',       '💎'),
  ('Maratón',             'Mantén al menos una cuenta activa 90 días seguidos',           'personal',  'active_days',         90,    'alltime',  350, 'medium',     '⏱️'),
  ('Multi-empresa',       'Ten cuentas activas en al menos 3 prop firms distintas',       'personal',  'companies',           3,     'alltime',  250, 'medium',     '🏢')
ON CONFLICT DO NOTHING;
