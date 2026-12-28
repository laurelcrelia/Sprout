-- Practice questions that are not multiple choice, made from Wikidata (CC0), with an explanation and a source.
-- Questions saved before this stay multiple choice with neither, as Open Trivia Database sends them.
ALTER TABLE practice_questions ADD COLUMN type TEXT NOT NULL DEFAULT 'multiple_choice';
ALTER TABLE practice_questions ADD COLUMN explanation TEXT NOT NULL DEFAULT '';
ALTER TABLE practice_questions ADD COLUMN source_title TEXT;
ALTER TABLE practice_questions ADD COLUMN source_url TEXT;
-- Lets the few that are not multiple choice be found by topic and level among thousands that are.
CREATE INDEX practice_varied_topic_level ON practice_questions (topic, level, id) WHERE type <> 'multiple_choice';
