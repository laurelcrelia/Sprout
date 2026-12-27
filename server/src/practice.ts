import type { Question } from "./questions.ts";

/** Which Open Trivia Database categories to use, and what Sprout calls them. */
const topics = new Map([
  ["General Knowledge", "general knowledge"],
  ["Entertainment: Books", "books"],
  ["Entertainment: Film", "film"],
  ["Entertainment: Music", "music"],
  ["Entertainment: Musicals & Theatres", "theatre"],
  ["Science & Nature", "nature"],
  ["Mythology", "mythology"],
  ["Sports", "sports"],
  ["Geography", "geography"],
  ["History", "history"],
  ["Politics", "politics"],
  ["Art", "art"],
  ["Animals", "animals"],
]);

/** Plenty for practice with a level, and reached within a few days of hourly requests. */
const ENOUGH = 1_500;
/** Fewer, so multiple choice stays the most common: true or false is easier to guess. */
const ENOUGH_TRUE_FALSE = 500;
export const LEVELS = ["easy", "medium", "hard"];
const SERVED_AT_ONCE = 10;
const source = { title: "Open Trivia Database", url: "https://opentdb.com" };

interface TriviaResponse {
  response_code: number;
  /** Every text is percent-encoded. */
  results: {
    type?: string;
    category: string;
    difficulty?: string;
    question: string;
    correct_answer: string;
    incorrect_answers: string[];
  }[];
}

/** Saves up to 50 more questions. Makes one request, because more than one in 5 seconds is refused. */
export async function collectPracticeQuestions(db: D1Database): Promise<void> {
  // Questions saved before levels existed don't count: they are collected again, with their level.
  // True or false questions are the ones whose first choice is "True". Older apps play them as multiple choice.
  const counts = await db
    .prepare(
      `SELECT count(*) AS total,
              coalesce(sum(json_extract(content, '$.choices[0]') = 'True'), 0) AS trueFalse
       FROM practice_questions WHERE level IS NOT NULL`,
    )
    .first<{ total: number; trueFalse: number }>();
  const wantTrueFalse = counts!.trueFalse < ENOUGH_TRUE_FALSE;
  const wantMultiple = counts!.total - counts!.trueFalse < ENOUGH;
  if (!wantTrueFalse && !wantMultiple) return;

  // Without a type, Open Trivia Database sends both kinds in one request.
  const type = wantTrueFalse && wantMultiple ? "" : wantTrueFalse ? "&type=boolean" : "&type=multiple";
  const response = await fetch(`https://opentdb.com/api.php?amount=50${type}&encode=url3986`, {
    headers: { "User-Agent": "SproutQuiz/0.1" },
  });
  if (!response.ok) throw new Error(`Open Trivia Database answered ${response.status}`);
  const { response_code, results }: TriviaResponse = await response.json();
  if (response_code !== 0) throw new Error(`Open Trivia Database answered with code ${response_code}`);

  const insert = db.prepare(
    `INSERT INTO practice_questions (topic, prompt, content, level) VALUES (?, ?, ?, ?)
     ON CONFLICT (prompt) DO UPDATE SET level = excluded.level WHERE practice_questions.level IS NULL`,
  );
  const inserts = results.flatMap((result) => {
    const topic = topics.get(decodeURIComponent(result.category));
    const answer = decodeURIComponent(result.correct_answer).trim();
    const text = decodeURIComponent(result.question).trim();
    if (!topic) return [];
    const level = LEVELS.includes(result.difficulty ?? "") ? result.difficulty : null;
    if (result.type === "boolean") {
      if (!wantTrueFalse || (answer !== "True" && answer !== "False")) return [];
      // True always comes first. The prompt says up front that it is a statement to judge.
      const content = { choices: ["True", "False"], answerIndex: answer === "True" ? 0 : 1 };
      return [insert.bind(topic, `True or false: ${text}`, JSON.stringify(content), level)];
    }
    if (!wantMultiple) return [];
    const choices = result.incorrect_answers.map((choice) => decodeURIComponent(choice).trim());
    if (new Set([answer, ...choices]).size !== choices.length + 1) return [];
    const answerIndex = Math.floor(Math.random() * (choices.length + 1));
    choices.splice(answerIndex, 0, answer);
    return [insert.bind(topic, text, JSON.stringify({ choices, answerIndex }), level)];
  });
  if (inserts.length > 0) await db.batch(inserts);
}

/** The topics that have practice questions, in alphabetical order. */
export async function practiceTopics(db: D1Database): Promise<string[]> {
  const { results } = await db
    .prepare("SELECT DISTINCT topic FROM practice_questions ORDER BY topic")
    .all<{ topic: string }>();
  return results.map((row) => row.topic);
}

type Row = { id: number; topic: string; prompt: string; content: string };

/**
 * A few random questions, from the given topics and level if there are any, otherwise from everything.
 * Questions without a level are never served for a level.
 * Questions numbered in `exclude` (the ones the player has already had) are left out.
 */
export async function practiceQuestions(
  db: D1Database,
  topics: string[] = [],
  level?: string,
  exclude: number[] = [],
): Promise<Question[]> {
  if (topics.length === 0 && !level && exclude.length === 0) return randomQuestions(db);
  const { results } = await db
    .prepare(
      `SELECT id, topic, prompt, content FROM practice_questions
       WHERE (?1 = '[]' OR topic IN (SELECT value FROM json_each(?1))) AND (?2 IS NULL OR level = ?2)
         AND id NOT IN (SELECT value FROM json_each(?4))
       ORDER BY random() LIMIT ?3`,
    )
    .bind(JSON.stringify(topics), level ?? null, SERVED_AT_ONCE, JSON.stringify(exclude))
    .all<Row>();
  return results.map(toQuestion);
}

function toQuestion(row: Row): Question {
  return {
    id: `practice-${row.id}`,
    type: "multiple_choice",
    topic: row.topic,
    prompt: row.prompt,
    content: JSON.parse(row.content),
    explanation: "",
    source,
  };
}

/** Looks them up by number, so it stays fast however many there are. */
async function randomQuestions(db: D1Database): Promise<Question[]> {
  const last = (await db.prepare("SELECT max(id) AS last FROM practice_questions").first<number>("last")) ?? 0;
  const ids = new Set<number>();
  while (ids.size < Math.min(SERVED_AT_ONCE, last)) ids.add(1 + Math.floor(Math.random() * last));

  const { results } = await db
    .prepare(
      `SELECT id, topic, prompt, content FROM practice_questions
       WHERE id IN (SELECT value FROM json_each(?)) ORDER BY random()`,
    )
    .bind(JSON.stringify([...ids]))
    .all<Row>();
  return results.map(toQuestion);
}
