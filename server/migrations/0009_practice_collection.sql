-- Where collecting practice questions stands. One row, made the first time it is needed.
-- The token makes Open Trivia Database send only questions it hasn't sent before.
CREATE TABLE practice_collection (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  token TEXT,
  -- How many to ask for. Goes down when fewer are left than that.
  amount INTEGER NOT NULL DEFAULT 50,
  -- Set once the database has sent everything. Collecting starts over a week later.
  finished_at TEXT
);
