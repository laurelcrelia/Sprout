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

/** Plenty for practice, and reached within a few days of hourly requests. */
const ENOUGH = 1_500;
const SERVED_AT_ONCE = 10;
const source = { title: "Open Trivia Database", url: "https://opentdb.com" };

interface TriviaResponse {
  response_code: number;
  /** Every text is percent-encoded. */
  results: { category: string; question: string; correct_answer: string; incorrect_answers: string[] }[];
}

/** Saves up to 50 more questions. Makes one request, because more than one in 5 seconds is refused. */
export async function collectPracticeQuestions(db: D1Database): Promise<void> {
  const saved = await db.prepare("SELECT count(*) AS count FROM practice_questions").first<number>("count");
  if (saved! >= ENOUGH) return;

  const response = await fetch("https://opentdb.com/api.php?amount=50&type=multiple&encode=url3986", {
    headers: { "User-Agent": "SproutQuiz/0.1" },
  });
  if (!response.ok) throw new Error(`Open Trivia Database answered ${response.status}`);
  const { response_code, results }: TriviaResponse = await response.json();
  if (response_code !== 0) throw new Error(`Open Trivia Database answered with code ${response_code}`);

  const insert = db.prepare(
    "INSERT OR IGNORE INTO practice_questions (topic, prompt, content) VALUES (?, ?, ?)",
  );
  const inserts = results.flatMap((result) => {
    const topic = topics.get(decodeURIComponent(result.category));
    const answer = decodeURIComponent(result.correct_answer).trim();
    const choices = result.incorrect_answers.map((choice) => decodeURIComponent(choice).trim());
    if (!topic || new Set([answer, ...choices]).size !== choices.length + 1) return [];
    const answerIndex = Math.floor(Math.random() * (choices.length + 1));
    choices.splice(answerIndex, 0, answer);
    return [
      insert.bind(topic, decodeURIComponent(result.question).trim(), JSON.stringify({ choices, answerIndex })),
    ];
  });
  if (inserts.length > 0) await db.batch(inserts);
}

/** A few random questions. Looks them up by number, so it stays fast however many there are. */
export async function practiceQuestions(db: D1Database): Promise<Question[]> {
  const last = (await db.prepare("SELECT max(id) AS last FROM practice_questions").first<number>("last")) ?? 0;
  const ids = new Set<number>();
  while (ids.size < Math.min(SERVED_AT_ONCE, last)) ids.add(1 + Math.floor(Math.random() * last));

  const { results } = await db
    .prepare(
      `SELECT id, topic, prompt, content FROM practice_questions
       WHERE id IN (SELECT value FROM json_each(?)) ORDER BY random()`,
    )
    .bind(JSON.stringify([...ids]))
    .all<{ id: number; topic: string; prompt: string; content: string }>();
  return results.map((row) => ({
    id: `practice-${row.id}`,
    type: "multiple_choice",
    topic: row.topic,
    prompt: row.prompt,
    content: JSON.parse(row.content),
    explanation: "",
    source,
  }));
}
