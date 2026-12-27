import type { Question } from "./questions.ts";

/** Which Open Trivia Database categories to use, and what Sprout calls them. */
const topics = new Map([
  ["General Knowledge", "general knowledge"],
  ["Entertainment: Books", "books"],
  ["Entertainment: Film", "film"],
  ["Entertainment: Music", "music"],
  ["Entertainment: Musicals & Theatres", "theatre"],
  ["Entertainment: Television", "television"],
  ["Entertainment: Video Games", "video games"],
  ["Entertainment: Board Games", "board games"],
  ["Science & Nature", "nature"],
  ["Science: Computers", "computers"],
  ["Science: Mathematics", "mathematics"],
  ["Mythology", "mythology"],
  ["Sports", "sports"],
  ["Geography", "geography"],
  ["History", "history"],
  ["Politics", "politics"],
  ["Art", "art"],
  ["Celebrities", "celebrities"],
  ["Animals", "animals"],
  ["Vehicles", "vehicles"],
  ["Entertainment: Comics", "comics"],
  ["Science: Gadgets", "gadgets"],
  ["Entertainment: Japanese Anime & Manga", "anime and manga"],
  ["Entertainment: Cartoon & Animations", "cartoons"],
]);

export const LEVELS = ["easy", "medium", "hard"];
const SERVED_AT_ONCE = 10;
const BIGGEST_REQUEST = 50;
/** Once everything is collected, the database is asked for new questions this often. */
const LOOK_AGAIN_AFTER = "-7 days";
const api = "https://opentdb.com";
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

async function ask<T>(path: string): Promise<T> {
  const response = await fetch(`${api}/${path}`, { headers: { "User-Agent": "SproutQuiz/0.1" } });
  if (!response.ok) throw new Error(`Open Trivia Database answered ${response.status}`);
  return response.json();
}

/**
 * Makes one request to Open Trivia Database, because more than one in 5 seconds is refused.
 * With a session token the database sends every question once, so all of them are saved within days.
 * Once it has sent everything, it is asked again only after a week.
 */
export async function collectPracticeQuestions(db: D1Database): Promise<void> {
  await db.prepare("INSERT OR IGNORE INTO practice_collection (id) VALUES (1)").run();
  const state = (await db
    .prepare(
      `SELECT token, amount, finished_at IS NOT NULL AS finished,
              coalesce(finished_at <= datetime('now', ?), 0) AS lookAgain
       FROM practice_collection`,
    )
    .bind(LOOK_AGAIN_AFTER)
    .first<{ token: string | null; amount: number; finished: number; lookAgain: number }>())!;
  if (state.finished && !state.lookAgain) return;

  if (!state.token || state.finished) {
    // Questions the database sent before are sent again under a new token. Saving them again is harmless.
    const { response_code, token } = await ask<{ response_code: number; token?: string }>(
      "api_token.php?command=request",
    );
    if (response_code !== 0 || !token) {
      throw new Error(`Open Trivia Database gave no token, code ${response_code}`);
    }
    await db
      .prepare("UPDATE practice_collection SET token = ?, amount = ?, finished_at = NULL")
      .bind(token, BIGGEST_REQUEST)
      .run();
    return;
  }

  const { response_code, results }: TriviaResponse = await ask(
    `api.php?amount=${state.amount}&token=${encodeURIComponent(state.token)}&encode=url3986`,
  );
  if (response_code === 4) {
    // The token has had everything.
    await db.prepare("UPDATE practice_collection SET finished_at = datetime('now')").run();
    return;
  }
  if (response_code === 3) {
    // The token is gone, because it wasn't used for 6 hours. A new one comes next time.
    await db.prepare("UPDATE practice_collection SET token = NULL").run();
    return;
  }
  if (response_code === 1) {
    // Fewer are left than asked for, and then it sends none. Ask for fewer next time.
    await db.prepare("UPDATE practice_collection SET amount = max(1, amount / 2)").run();
    return;
  }
  if (response_code !== 0) throw new Error(`Open Trivia Database answered with code ${response_code}`);

  const insert = db.prepare(
    `INSERT INTO practice_questions (topic, prompt, content, level) VALUES (?, ?, ?, ?)
     ON CONFLICT (prompt) DO UPDATE SET level = excluded.level WHERE practice_questions.level IS NULL`,
  );
  const unknown = new Set<string>();
  const inserts = results.flatMap((result) => {
    const category = decodeURIComponent(result.category);
    const topic = topics.get(category);
    if (!topic) {
      unknown.add(category);
      return [];
    }
    const answer = decodeURIComponent(result.correct_answer).trim();
    const text = decodeURIComponent(result.question).trim();
    const level = LEVELS.includes(result.difficulty ?? "") ? result.difficulty : null;
    if (result.type === "boolean") {
      if (answer !== "True" && answer !== "False") return [];
      // True always comes first. The prompt says up front that it is a statement to judge.
      const content = { choices: ["True", "False"], answerIndex: answer === "True" ? 0 : 1 };
      return [insert.bind(topic, `True or false: ${text}`, JSON.stringify(content), level)];
    }
    const choices = result.incorrect_answers.map((choice) => decodeURIComponent(choice).trim());
    if (new Set([answer, ...choices]).size !== choices.length + 1) return [];
    const answerIndex = Math.floor(Math.random() * (choices.length + 1));
    choices.splice(answerIndex, 0, answer);
    return [insert.bind(topic, text, JSON.stringify({ choices, answerIndex }), level)];
  });
  for (const category of unknown) console.log(`Practice: skipped unknown category "${category}"`);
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
