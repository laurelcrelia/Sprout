-- The questions of each day's round. A question is in at most one round, so nobody sees it twice.
CREATE TABLE round_questions (
  day TEXT NOT NULL,
  position INTEGER NOT NULL,
  question_id TEXT NOT NULL UNIQUE REFERENCES questions (id) ON DELETE CASCADE,
  PRIMARY KEY (day, position)
);
