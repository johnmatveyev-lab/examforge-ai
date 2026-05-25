-- Reference relational schema for server-side expansion.
-- Current app persists locally in JSON, but this migration models production tables.

CREATE TABLE users (
  id UUID PRIMARY KEY,
  email TEXT UNIQUE,
  subscription_tier TEXT NOT NULL DEFAULT 'free',
  current_streak INT NOT NULL DEFAULT 0,
  longest_streak INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE decks (
  id UUID PRIMARY KEY,
  owner_user_id UUID REFERENCES users(id),
  title TEXT NOT NULL,
  subject TEXT NOT NULL,
  notes TEXT,
  is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE cards (
  id UUID PRIMARY KEY,
  deck_id UUID NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
  front TEXT NOT NULL,
  back TEXT NOT NULL,
  choices JSONB,
  correct_answer_index INT,
  visual_aid TEXT,
  memory_palace_anchor TEXT,
  ease_factor DOUBLE PRECISION NOT NULL DEFAULT 2.5,
  interval_days INT NOT NULL DEFAULT 0,
  repetitions INT NOT NULL DEFAULT 0,
  review_count INT NOT NULL DEFAULT 0,
  correct_count INT NOT NULL DEFAULT 0,
  due_date TIMESTAMP NOT NULL,
  last_reviewed TIMESTAMP,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE exam_attempts (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id),
  deck_id UUID NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
  total_questions INT NOT NULL,
  correct_answers INT NOT NULL,
  duration_seconds INT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE study_sessions (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id),
  subject TEXT NOT NULL,
  minutes INT NOT NULL,
  accuracy INT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE shared_decks (
  id UUID PRIMARY KEY,
  deck_id UUID NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
  share_code TEXT NOT NULL UNIQUE,
  permission TEXT NOT NULL DEFAULT 'clone',
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE deck_permissions (
  id UUID PRIMARY KEY,
  deck_id UUID NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id),
  permission TEXT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE peer_quiz_results (
  id UUID PRIMARY KEY,
  deck_id UUID NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
  seed INT NOT NULL,
  user_alias TEXT NOT NULL,
  score_percent INT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);
