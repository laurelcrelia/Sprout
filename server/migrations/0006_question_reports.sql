-- Players' reports that a question is wrong or unclear. They go when the question is removed.
CREATE TABLE question_reports (
  id INTEGER PRIMARY KEY,
  question_id TEXT NOT NULL REFERENCES questions (id) ON DELETE CASCADE,
  reason TEXT NOT NULL CHECK (reason IN ('wrong', 'unclear')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE INDEX question_reports_by_question ON question_reports (question_id);
