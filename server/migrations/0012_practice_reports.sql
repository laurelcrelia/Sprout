-- Players can report practice questions that have a source of their own, as well as daily ones.
-- A report is about one or the other. Reports go when their question is removed.
CREATE TABLE question_reports_new (
  id INTEGER PRIMARY KEY,
  question_id TEXT REFERENCES questions (id) ON DELETE CASCADE,
  practice_question_id INTEGER REFERENCES practice_questions (id) ON DELETE CASCADE,
  reason TEXT NOT NULL CHECK (reason IN ('wrong', 'unclear')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  CHECK ((question_id IS NULL) <> (practice_question_id IS NULL))
);

INSERT INTO question_reports_new (id, question_id, reason, created_at)
SELECT id, question_id, reason, created_at FROM question_reports;

DROP TABLE question_reports;
ALTER TABLE question_reports_new RENAME TO question_reports;

CREATE INDEX question_reports_by_question ON question_reports (question_id);
CREATE INDEX question_reports_by_practice_question ON question_reports (practice_question_id);
