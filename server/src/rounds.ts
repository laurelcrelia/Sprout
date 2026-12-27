import { type Question, type QuestionRow, toQuestion } from "./questions.ts";

export const QUESTIONS_PER_ROUND = 5;

/**
 * With five questions, this gives every round at least three topics.
 * A round also never has two questions from one Wikipedia article: the next one waits for a later day.
 */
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
      `WITH fresh AS (
         SELECT id, topic, created_at,
           row_number() OVER (PARTITION BY source_title ORDER BY created_at, id) AS from_article
         FROM questions
         WHERE run_id IS NOT NULL AND id NOT IN (SELECT question_id FROM round_questions)
       ),
       unused AS (
         SELECT id, created_at,
           row_number() OVER (PARTITION BY topic ORDER BY created_at, id) AS turn
         FROM fresh WHERE from_article = 1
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
  await addStandIns(db, day);
}

/**
 * Gives each question that older versions of the app may not be able to show a multiple-choice stand-in,
 * so that those versions still get five questions. Takes what there is: any question left without one
 * is given one the next time the job runs.
 */
async function addStandIns(db: D1Database, day: string): Promise<void> {
  await db
    .prepare(
      `WITH needing AS (
         SELECT r.position, row_number() OVER (ORDER BY r.position) AS n
         FROM round_questions r JOIN questions q ON q.id = r.question_id
         WHERE r.day = ?1 AND r.stand_in_for IS NULL AND q.type <> 'multiple_choice'
           AND r.position NOT IN (SELECT stand_in_for FROM round_questions WHERE day = ?1 AND stand_in_for IS NOT NULL)
       ),
       spare AS (
         SELECT id, row_number() OVER (ORDER BY created_at, id) AS n
         FROM (
           SELECT id, created_at,
             row_number() OVER (PARTITION BY source_title ORDER BY created_at, id) AS from_article
           FROM questions
           WHERE type = 'multiple_choice' AND run_id IS NOT NULL
             AND id NOT IN (SELECT question_id FROM round_questions)
             AND source_title NOT IN (
               SELECT q.source_title FROM round_questions r JOIN questions q ON q.id = r.question_id WHERE r.day = ?1)
         ) WHERE from_article = 1
       )
       INSERT INTO round_questions (day, position, question_id, stand_in_for)
       SELECT ?1, 100 + needing.position, spare.id, needing.position
       FROM needing JOIN spare ON spare.n = needing.n`,
    )
    .bind(day)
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

/** What versions of the app that don't say which types they can show are given. */
export const BASIC_TYPES = ["multiple_choice"];

/**
 * The round for a day or, if that one isn't ready, the newest one before it.
 * `types` are the question types the app can show. A question of another type is replaced by its stand-in.
 */
export async function roundFor(
  db: D1Database,
  day: string,
  types: string[] = BASIC_TYPES,
): Promise<Round | null> {
  const { results } = await db
    .prepare(
      `SELECT r.day, r.position, r.stand_in_for, q.id, q.type, q.topic, q.prompt, q.content, q.explanation,
              q.source_title, q.source_url
       FROM round_questions r JOIN questions q ON q.id = r.question_id
       WHERE r.day = (SELECT max(day) FROM round_questions WHERE day <= ?)
       ORDER BY r.position`,
    )
    .bind(day)
    .all<QuestionRow & { day: string; position: number; stand_in_for: number | null }>();
  if (!results[0]) return null;
  const standIns = new Map(results.flatMap((row) => (row.stand_in_for === null ? [] : [[row.stand_in_for, row]])));
  const questions = results
    .filter((row) => row.stand_in_for === null)
    .flatMap((row) => (types.includes(row.type) ? [row] : standIns.has(row.position) ? [standIns.get(row.position)!] : []));
  return { day: results[0].day, questions: questions.map(toQuestion) };
}
