import type { Question } from "./questions.ts";
import { BASIC_TYPES } from "./rounds.ts";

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
  const { results } = await db.prepare("SELECT topic FROM practice_topics ORDER BY topic").all<{ topic: string }>();
  return results.map((row) => row.topic);
}

type Row = {
  id: number;
  topic: string;
  prompt: string;
  content: string;
  type: string;
  explanation: string;
  source_title: string | null;
  source_url: string | null;
};
type Span = { topic: string; first: number; last: number };

/** How many question numbers a step looks at. Most of the time the first one is taken. */
const LOOK_AT = 5;
/** A safety stop: steps are only repeated for questions already had or taken. */
const MOST_STEPS = 60;
/** Of each ten questions, this many are map, put-in-order or guess-the-number ones, when the app can show them. */
const VARIED_AT_ONCE = 3;

/** Someone walking through the questions of a topic, from a random number up, then from the start. */
type Walker = { span: Span; from: number; wrapped: boolean };

/**
 * A few random questions, from the given topics and level if there are any, otherwise from everything.
 * Questions without a level are never served for a level.
 * Questions numbered in `exclude` (the ones the player has already had) are left out.
 * `types` are the question types the app can show. A few questions of the types besides multiple choice
 * come with every batch, so that they aren't lost among thousands of multiple-choice questions.
 */
export async function practiceQuestions(
  db: D1Database,
  topics: string[] = [],
  level?: string,
  exclude: number[] = [],
  types: string[] = BASIC_TYPES,
): Promise<Question[]> {
  const chosen = topics.length > 0 ? [...new Set(topics)] : await practiceTopics(db);
  const varied = types.filter((type) => !BASIC_TYPES.includes(type));
  const skip = new Set(exclude);
  const found: number[] = [];
  const ask = async (want: number, kinds: string[] | null) => {
    for (const id of await pick(db, { topics: chosen, level, skip, want, types: kinds })) {
      skip.add(id);
      found.push(id);
    }
  };

  if (varied.length > 0) await ask(VARIED_AT_ONCE, varied);
  await ask(SERVED_AT_ONCE - found.length, null);
  // Whichever kind has run out, the other fills the batch.
  if (varied.length > 0) await ask(SERVED_AT_ONCE - found.length, varied);
  return questionsByNumber(db, found);
}

/**
 * Only a few questions are read: each try jumps to a random number within a topic and takes the next
 * question that fits. Questions already taken are left out of later tries, so none repeats, and a small
 * topic gives all its questions. `types` is null for multiple choice, or the other types wanted.
 */
async function pick(
  db: D1Database,
  options: { topics: string[]; level?: string; skip: Set<number>; want: number; types: string[] | null },
): Promise<number[]> {
  const { topics, level, skip, want, types } = options;
  if (want <= 0 || topics.length === 0) return [];
  const levelIs = level ?? null;
  // The words must stay as they are in the index of migration 0011, or the index isn't used.
  const kind = (n: number) =>
    types === null
      ? "type = 'multiple_choice'"
      : `type <> 'multiple_choice' AND type IN (SELECT value FROM json_each(?${n}))`;
  const kindBinds = types === null ? [] : [JSON.stringify(types)];

  const bounds = await db.batch<{ first: number | null; last: number | null }>(
    topics.map((topic) =>
      db
        .prepare(
          `SELECT (SELECT min(id) FROM practice_questions WHERE topic = ?1 AND (?2 IS NULL OR level = ?2) AND ${kind(3)}) AS first,
                  (SELECT max(id) FROM practice_questions WHERE topic = ?1 AND (?2 IS NULL OR level = ?2) AND ${kind(3)}) AS last`,
        )
        .bind(topic, levelIs, ...kindBinds),
    ),
  );
  const spans: Span[] = topics.flatMap((topic, i) => {
    const { first, last } = bounds[i]!.results[0]!;
    return first === null || last === null ? [] : [{ topic, first, last }];
  });

  const weight = (span: Span) => span.last - span.first + 1;
  const pickSpan = () => {
    let at = Math.random() * spans.reduce((sum, span) => sum + weight(span), 0);
    return spans.find((span) => (at -= weight(span)) < 0) ?? spans[spans.length - 1]!;
  };

  // Left out in the program rather than the database, which would read the whole list again for each look.
  const found = new Set<number>();
  let walkers: Walker[] = [];
  for (let step = 0; step < MOST_STEPS && found.size < want && spans.length > 0; step++) {
    while (walkers.length < want - found.size) {
      const span = pickSpan();
      walkers.push({ span, from: span.first + Math.floor(Math.random() * weight(span)), wrapped: false });
    }
    const looks = await db.batch<{ id: number }>(
      walkers.map(({ span, from }) =>
        db
          .prepare(
            `SELECT id FROM practice_questions
             WHERE topic = ?1 AND (?2 IS NULL OR level = ?2) AND id >= ?3 AND ${kind(4)} ORDER BY id LIMIT ${LOOK_AT}`,
          )
          .bind(span.topic, levelIs, from, ...kindBinds),
      ),
    );
    const next: Walker[] = [];
    walkers.forEach((walker, i) => {
      const ids = looks[i]!.results.map((row) => row.id);
      const id = ids.find((id) => !skip.has(id) && !found.has(id));
      if (id !== undefined) {
        found.add(id);
      } else if (ids.length === LOOK_AT) {
        next.push({ ...walker, from: ids[LOOK_AT - 1]! + 1 });
      } else if (!walker.wrapped) {
        next.push({ ...walker, from: walker.span.first, wrapped: true });
      } else {
        // Every question of the topic that fits has been had or taken.
        const at = spans.indexOf(walker.span);
        if (at >= 0) spans.splice(at, 1);
      }
    });
    walkers = next.filter((walker) => spans.includes(walker.span));
  }
  return [...found];
}

async function questionsByNumber(db: D1Database, ids: number[]): Promise<Question[]> {
  if (ids.length === 0) return [];
  const { results } = await db
    .prepare(
      `SELECT id, topic, prompt, content, type, explanation, source_title, source_url FROM practice_questions
       WHERE id IN (SELECT value FROM json_each(?)) ORDER BY random()`,
    )
    .bind(JSON.stringify(ids))
    .all<Row>();
  return results.map(toQuestion);
}

function toQuestion(row: Row): Question {
  return {
    id: `practice-${row.id}`,
    type: row.type,
    topic: row.topic,
    prompt: row.prompt,
    content: JSON.parse(row.content),
    explanation: row.explanation,
    // Open Trivia Database's questions have neither an explanation nor a source of their own.
    source: row.source_url ? { title: row.source_title ?? row.source_url, url: row.source_url } : source,
  };
}
