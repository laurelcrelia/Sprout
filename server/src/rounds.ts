import { type Question, type QuestionRow, toQuestion } from "./questions.ts";

export const QUESTIONS_PER_ROUND = 5;

/** With five questions, this gives every round at least three topics. */
const MAX_PER_TOPIC = 2;

export interface Round {
  /** The calendar day the round belongs to, such as "2026-12-31". */
  day: string;
  questions: Question[];
}

/**
 * Prepares today's and tomorrow's rounds from questions that no round has used, oldest first.
 * Tomorrow's is needed early because the day starts up to 14 hours sooner in some time zones.
 * Returns whether both are ready. Until they are, more questions are needed.
 */
export async function planRounds(db: D1Database, now = new Date()): Promise<boolean> {
  const tomorrow = new Date(now.getTime() + 24 * 60 * 60 * 1000);
  const days = [now, tomorrow].map((date) => date.toISOString().slice(0, 10));
  for (const day of days) await planRound(db, day);
  const ready = await roundDays(db, days[1]!);
  return days.every((day) => ready.includes(day));
}

/** Does nothing if the day has a round already, or if there aren't enough questions for one. */
async function planRound(db: D1Database, day: string): Promise<void> {
  await db
    .prepare(
      `WITH unused AS (
         SELECT id, created_at,
           row_number() OVER (PARTITION BY topic ORDER BY created_at, id) AS turn
         FROM questions
         WHERE run_id IS NOT NULL AND id NOT IN (SELECT question_id FROM round_questions)
       ),
       picked AS (
         SELECT id, row_number() OVER (ORDER BY turn, created_at, id) AS position
         FROM unused WHERE turn <= ?2
       )
       INSERT INTO round_questions (day, position, question_id)
       SELECT ?1, position, id FROM picked
       WHERE position <= ?3
         AND (SELECT count(*) FROM picked) >= ?3
         AND NOT EXISTS (SELECT 1 FROM round_questions WHERE day = ?1)`,
    )
    .bind(day, MAX_PER_TOPIC, QUESTIONS_PER_ROUND)
    .run();
}

/** The days that have a round, newest first, up to and including the given day. */
export async function roundDays(db: D1Database, through: string): Promise<string[]> {
  const { results } = await db
    .prepare("SELECT DISTINCT day FROM round_questions WHERE day <= ? ORDER BY day DESC")
    .bind(through)
    .all<{ day: string }>();
  return results.map((row) => row.day);
}

/** The round for a day or, if that one isn't ready, the newest one before it. */
export async function roundFor(db: D1Database, day: string): Promise<Round | null> {
  const { results } = await db
    .prepare(
      `SELECT r.day, q.id, q.type, q.topic, q.prompt, q.content, q.explanation, q.source_title, q.source_url
       FROM round_questions r JOIN questions q ON q.id = r.question_id
       WHERE r.day = (SELECT max(day) FROM round_questions WHERE day <= ?)
       ORDER BY r.position`,
    )
    .bind(day)
    .all<QuestionRow & { day: string }>();
  return results[0] ? { day: results[0].day, questions: results.map(toQuestion) } : null;
}
