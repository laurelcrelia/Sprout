-- How hard Open Trivia Database says a question is: easy, medium or hard.
-- Questions saved before this have none until they are collected again.
ALTER TABLE practice_questions ADD COLUMN level TEXT;
