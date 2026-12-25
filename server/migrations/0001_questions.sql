-- `content` is JSON whose shape depends on `type`, so a new question type needs no new column.
CREATE TABLE questions (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL,
  topic TEXT NOT NULL,
  prompt TEXT NOT NULL,
  content TEXT NOT NULL CHECK (json_valid(content)),
  explanation TEXT NOT NULL,
  source_title TEXT NOT NULL,
  source_url TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE INDEX questions_by_age ON questions (created_at);
