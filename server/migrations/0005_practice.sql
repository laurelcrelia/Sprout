-- Ready-made questions from Open Trivia Database (https://opentdb.com), under CC BY-SA 4.0.
-- Kept apart from Sprout's own questions, which have an explanation and their own source.
CREATE TABLE practice_questions (
  id INTEGER PRIMARY KEY,
  topic TEXT NOT NULL,
  prompt TEXT NOT NULL UNIQUE,
  content TEXT NOT NULL CHECK (json_valid(content))
);
