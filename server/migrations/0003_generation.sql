-- Articles that questions can be written from. One article is used once.
CREATE TABLE articles (
  title TEXT PRIMARY KEY,
  topic TEXT NOT NULL,
  used_at TEXT
);

CREATE INDEX unused_articles ON articles (topic) WHERE used_at IS NULL;

-- One row for each attempt to write questions, so spending and quality can be checked.
CREATE TABLE generation_runs (
  id INTEGER PRIMARY KEY,
  started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  topic TEXT NOT NULL,
  article TEXT,
  outcome TEXT NOT NULL DEFAULT 'started',
  kept INTEGER NOT NULL DEFAULT 0,
  rejected TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(rejected)),
  -- Holds the most a run may cost until the real cost is known.
  cost_usd REAL NOT NULL
);

CREATE INDEX generation_runs_by_start ON generation_runs (started_at);

ALTER TABLE questions ADD COLUMN run_id INTEGER REFERENCES generation_runs (id);
