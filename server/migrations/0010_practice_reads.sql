-- Keeps practice cheap to read when there are thousands of questions.
-- The topics that have questions, so listing them does not read every question.
CREATE TABLE practice_topics (topic TEXT PRIMARY KEY);
INSERT INTO practice_topics (topic) SELECT DISTINCT topic FROM practice_questions;
-- A new topic is added by the database itself, so every version of the server keeps it up to date.
CREATE TRIGGER practice_topics_add AFTER INSERT ON practice_questions
BEGIN INSERT OR IGNORE INTO practice_topics (topic) VALUES (NEW.topic); END;
-- Lets a topic, with or without a level, be searched by number.
CREATE INDEX practice_questions_topic ON practice_questions (topic, id);
CREATE INDEX practice_questions_topic_level ON practice_questions (topic, level, id);
