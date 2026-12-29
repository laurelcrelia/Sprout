import { type Question, type QuestionRow, toQuestion } from "./questions.ts";

export const QUESTIONS_PER_ROUND = 5;

/**
 * With five questions, this gives every round at least three topics.
 * A second question from the same Wikipedia article waits for a later day, unless the round would be late without it.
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
 * `noMoreToday` says that no more questions can be written today, so waiting for another article is no use.
 */
export async function planRounds(db: D1Database, now = new Date(), noMoreToday = false): Promise<boolean> {
  const tomorrow = new Date(now.getTime() + 24 * 60 * 60 * 1000);
  const days = [now, tomorrow].map((date) => date.toISOString().slice(0, 10));
  // Today's round is late already.
  await planRound(db, days[0]!, 2);
  await planRound(db, days[1]!, noMoreToday ? 2 : 1);
  const ready = await roundDays(db, days[1]!);
  return days.every((day) => ready.includes(day));
}

/** Does nothing if the day has a round already, or if there aren't enough questions for one. */
async function planRound(db: D1Database, day: string, maxPerArticle: number): Promise<void> {
  await db
    .prepare(
      `WITH fresh AS (
         SELECT id, topic, created_at,
           row_number() OVER (PARTITION BY source_title ORDER BY created_at, id) AS from_article
         FROM questions
         WHERE run_id IS NOT NULL AND id NOT IN (SELECT question_id FROM round_questions)
       ),
       unused AS (
         SELECT id, created_at, from_article,
           row_number() OVER (PARTITION BY topic ORDER BY from_article, created_at, id) AS turn
         FROM fresh WHERE from_article <= ?4
       ),
       picked AS (
         SELECT id, row_number() OVER (ORDER BY from_article, turn, created_at, id) AS position
         FROM unused WHERE turn <= ?2
       )
       INSERT INTO round_questions (day, position, question_id)
       SELECT ?1, position, id FROM picked
       WHERE position <= ?3
         AND (SELECT count(*) FROM picked) >= ?3
         AND NOT EXISTS (SELECT 1 FROM round_questions WHERE day = ?1)`,
    )
    .bind(day, MAX_PER_TOPIC, QUESTIONS_PER_ROUND, maxPerArticle)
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
 * `types` are the question types the app can show. A question of another type is replaced by a multiple-choice one:
 * its stand-in if it has one (rounds made before 30 December 2026), or else one from an earlier round, so that new
 * questions are kept for new rounds.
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
  const inRound = results.filter((row) => row.stand_in_for === null);
  const missing = inRound.filter((row) => !types.includes(row.type) && !standIns.has(row.position));
  const earlier = await earlierQuestions(db, results[0].day, missing.length);
  missing.forEach((row, index) => {
    if (earlier[index]) standIns.set(row.position, { ...row, ...earlier[index] });
  });
  const questions = inRound.flatMap((row) => (types.includes(row.type) ? [row] : (standIns.get(row.position) ?? [])));
  return { day: results[0].day, questions: questions.map(toQuestion) };
}

/** Multiple-choice questions from rounds before a day. Always the same ones for that day, and others the next day. */
async function earlierQuestions(db: D1Database, day: string, count: number): Promise<QuestionRow[]> {
  if (count === 0) return [];
  const { results } = await db
    .prepare(
      `WITH earlier AS (
         SELECT r.question_id, row_number() OVER (ORDER BY r.day, r.position) - 1 AS n, count(*) OVER () AS total
         FROM round_questions r JOIN questions q ON q.id = r.question_id
         WHERE r.day < ?1 AND r.stand_in_for IS NULL AND q.type = 'multiple_choice'
       )
       SELECT q.id, q.type, q.topic, q.prompt, q.content, q.explanation, q.source_title, q.source_url
       FROM earlier e JOIN questions q ON q.id = e.question_id
       ORDER BY (e.n + e.total - (?2 % e.total)) % e.total
       LIMIT ?3`,
    )
    .bind(day, (Date.parse(day) / (24 * 60 * 60 * 1000)) * QUESTIONS_PER_ROUND, count)
    .all<QuestionRow>();
  return results;
}
