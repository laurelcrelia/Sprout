-- A multiple-choice question that takes the place of a round question for versions of the app that can't show that
-- question's type. It holds the position of the question it replaces. Rounds that already exist have none.
ALTER TABLE round_questions ADD COLUMN stand_in_for INTEGER;
