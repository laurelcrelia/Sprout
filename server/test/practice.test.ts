import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { after, afterEach, beforeEach, mock, test } from "node:test";
import worker from "../src/index.ts";
import { collectPracticeQuestions, practiceQuestions, practiceTopics } from "../src/practice.ts";
import { serverFolder, startPlatform } from "./platform.ts";

const platform = await startPlatform();
const db = platform.env.DB;
after(() => platform.dispose());
beforeEach(async () => {
  await platform.reset();
  // Collecting has a token already, unless a test says otherwise.
  await db.prepare("INSERT INTO practice_collection (id, token) VALUES (1, 'token')").run();
});
afterEach(() => mock.restoreAll());

const get = () =>
  worker.fetch(new Request("https://sprout.test/v1/practice") as any, platform.env as any);
const count = () => db.prepare("SELECT count(*) AS n FROM practice_questions").first("n");

const islands = {
  category: "Geography",
  question: "Which%20of%20the%20following%20Japanese%20islands%20is%20the%20biggest%3F",
  correct_answer: "Honshu",
  incorrect_answers: ["Hokkaido", "Shikoku", "Kyushu"],
};
function triviaAnswers(results: object[], response_code = 0) {
  return mock.method(globalThis, "fetch", async (url: string) =>
    String(url).includes("api_token.php")
      ? Response.json({ response_code: 0, token: "new-token" })
      : Response.json({ response_code, results }),
  );
}
const collection = () =>
  db
    .prepare("SELECT token, amount, finished_at AS finishedAt FROM practice_collection")
    .first<{ token: string | null; amount: number; finishedAt: string | null }>();
const savedTopics = async () =>
  (await db.prepare("SELECT topic FROM practice_questions ORDER BY topic").all<{ topic: string }>()).results.map(
    (row) => row.topic,
  );

test("serves practice questions in the shape the app expects", async () => {
  // The app's own tests decode this same file, so the two sides can't drift apart.
  const shared = JSON.parse(
    await readFile(new URL("../shared/sample-practice.json", serverFolder), "utf8"),
  );
  const [question] = shared.questions;
  await db
    .prepare("INSERT INTO practice_questions (topic, prompt, content) VALUES (?, ?, ?)")
    .bind(question.topic, question.prompt, JSON.stringify(question.content))
    .run();
  assert.deepEqual(await (await get()).json(), shared);
});

test("collects questions, with the answer among the choices", async () => {
  triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  const [question] = await practiceQuestions(db);
  assert.equal(question!.prompt, "Which of the following Japanese islands is the biggest?");
  const { choices, answerIndex } = question!.content as { choices: string[]; answerIndex: number };
  assert.equal(choices[answerIndex], "Honshu");
  assert.deepEqual([...choices].sort(), ["Hokkaido", "Honshu", "Kyushu", "Shikoku"]);
});

const statement = {
  type: "boolean",
  category: "History",
  question: "Rome%20was%20founded%20in%20753%20BC.",
  correct_answer: "False",
  incorrect_answers: ["True"],
};
const fill = (prefix: string, total: number, topic: string, content: string) =>
  db
    .prepare(
      `WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < ${total})
       INSERT INTO practice_questions (topic, prompt, content, level) SELECT ?, ? || i, ?, 'easy' FROM n`,
    )
    .bind(topic, prefix, content)
    .run();

test("collects true or false questions, True first, with a prompt that says so", async () => {
  const fetched = triviaAnswers([
    statement,
    { ...statement, question: "Another", correct_answer: "True", incorrect_answers: ["False"] },
  ]);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 1);
  const questions = await practiceQuestions(db, ["history"]);
  const byPrompt = new Map(questions.map((q) => [q.prompt, q]));
  assert.deepEqual(byPrompt.get("True or false: Rome was founded in 753 BC.")!.content, {
    choices: ["True", "False"],
    answerIndex: 1,
  });
  assert.deepEqual(byPrompt.get("True or false: Another")!.content, {
    choices: ["True", "False"],
    answerIndex: 0,
  });
  assert.equal(byPrompt.get("True or false: Another")!.source.title, "Open Trivia Database");
});

test("saves a question only once", async () => {
  triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  await collectPracticeQuestions(db);
  assert.equal(await count(), 1);
});

test("leaves out unknown categories, with a line in the log, and questions with a repeated choice", async () => {
  const log = mock.method(console, "log", () => {});
  triviaAnswers([
    { ...islands, category: "Entertainment%3A%20Unheard%20Of" },
    { ...islands, incorrect_answers: ["Honshu", "Shikoku", "Kyushu"] },
  ]);
  await collectPracticeQuestions(db);
  assert.equal(await count(), 0);
  assert.match(String(log.mock.calls[0]!.arguments[0]), /Entertainment: Unheard Of/);
});

test("collects the topics that were skipped before", async () => {
  triviaAnswers([
    { ...islands, category: "Entertainment%3A%20Japanese%20Anime%20%26%20Manga" },
    { ...islands, question: "Two", category: "Science%3A%20Computers" },
    { ...islands, question: "Three", category: "Entertainment%3A%20Video%20Games" },
  ]);
  await collectPracticeQuestions(db);
  assert.deepEqual(await savedTopics(), ["anime and manga", "computers", "video games"]);
});

test("asks for a session token first, then collects with it", async () => {
  await db.prepare("DELETE FROM practice_collection").run();
  const fetched = triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 1);
  assert.equal(await count(), 0);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 2);
  assert.match(String(fetched.mock.calls[1]!.arguments[0]), /amount=50&token=new-token/);
  assert.equal(await count(), 1);
});

test("asks for fewer when fewer are left than asked for", async () => {
  triviaAnswers([], 1);
  await collectPracticeQuestions(db);
  assert.equal((await collection())!.amount, 25);
  await db.prepare("UPDATE practice_collection SET amount = 1").run();
  await collectPracticeQuestions(db);
  assert.equal((await collection())!.amount, 1);
});

test("gets a new token when the old one has expired", async () => {
  triviaAnswers([], 3);
  await collectPracticeQuestions(db);
  assert.equal((await collection())!.token, null);
  mock.restoreAll();
  triviaAnswers([]);
  await collectPracticeQuestions(db);
  assert.equal((await collection())!.token, "new-token");
});

test("stops when the database has sent everything, and looks again after a week", async () => {
  const fetched = triviaAnswers([], 4);
  await collectPracticeQuestions(db);
  assert.ok((await collection())!.finishedAt);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 1);

  await db.prepare("UPDATE practice_collection SET finished_at = datetime('now', '-8 days')").run();
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 2);
  assert.match(String(fetched.mock.calls[1]!.arguments[0]), /api_token\.php/);
  const after = (await collection())!;
  assert.equal(after.token, "new-token");
  assert.equal(after.finishedAt, null);
});

test("serves a random mix, however many questions there are", async () => {
  await fill("m", 5000, "art", '{"choices":["a","b"],"answerIndex":0}');
  const ids = (await practiceQuestions(db)).map((question) => question.id);
  assert.equal(new Set(ids).size, 10);
  // In number order, the oldest questions would always come first. By chance: once in 3.6 million.
  const number = (id: string) => Number(id.split("-")[1]);
  assert.notDeepEqual(ids, [...ids].sort((a, b) => number(a) - number(b)));
});

test("a refusal doesn't stop the rest of the schedule or the saved questions", async () => {
  triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  mock.restoreAll();
  triviaAnswers([], 5);
  mock.method(console, "error", () => {});
  await worker.scheduled({} as any, { DB: db } as any);
  assert.equal((await get()).status, 200);
});

test("says so when there are no practice questions yet", async () => {
  assert.equal((await get()).status, 404);
});

async function save(topic: string, prompt: string) {
  await db
    .prepare("INSERT INTO practice_questions (topic, prompt, content) VALUES (?, ?, ?)")
    .bind(topic, prompt, JSON.stringify({ choices: ["a", "b"], answerIndex: 0 }))
    .run();
}
const fetchPath = (path: string) =>
  worker.fetch(new Request(`https://sprout.test${path}`) as any, platform.env as any);

test("lists only the topics that have questions", async () => {
  await save("geography", "one");
  await save("art", "two");
  await save("art", "three");
  // The app's own tests decode this same file, so the two sides can't drift apart.
  const shared = JSON.parse(
    await readFile(new URL("../shared/sample-practice-topics.json", serverFolder), "utf8"),
  );
  assert.deepEqual(await (await fetchPath("/v1/practice/topics")).json(), shared);
});

test("serves only the chosen topics", async () => {
  await save("geography", "one");
  await save("art", "two");
  await save("film", "three");
  const questions = await practiceQuestions(db, ["art", "film"]);
  assert.deepEqual(questions.map((q) => q.topic).sort(), ["art", "film"]);
  const body = (await (await fetchPath("/v1/practice?topics=geography")).json()) as {
    questions: { topic: string }[];
  };
  assert.deepEqual(body.questions.map((q) => q.topic), ["geography"]);
});

test("without topics, still serves a mix of everything", async () => {
  await save("geography", "one");
  await save("art", "two");
  assert.equal((await practiceQuestions(db)).length, 2);
});

test("leaves out the questions the player has already had", async () => {
  await save("art", "one");
  await save("art", "two");
  await save("art", "three");
  const all = (await practiceQuestions(db, ["art"])).map((q) => q.id);
  assert.equal(all.length, 3);
  const [had, ...rest] = all;
  const body = (await (
    await fetchPath(`/v1/practice?topics=art&exclude=${had},practice-x,nonsense`)
  ).json()) as { questions: { id: string }[] };
  assert.deepEqual(body.questions.map((q) => q.id).sort(), rest.sort());
  // Also without topics, where questions are otherwise picked by number.
  const mix = await practiceQuestions(db, [], undefined, [Number(had!.replace("practice-", ""))]);
  assert.deepEqual(mix.map((q) => q.id).sort(), rest.sort());
});

test("says so when the player has had every question", async () => {
  await save("art", "one");
  const [only] = await practiceQuestions(db, ["art"]);
  assert.equal((await fetchPath(`/v1/practice?topics=art&exclude=${only!.id}`)).status, 404);
});

test("says so when the chosen topics have no questions", async () => {
  await save("art", "one");
  assert.equal((await fetchPath("/v1/practice?topics=film")).status, 404);
});

async function saveLevel(topic: string, prompt: string, level: string | null) {
  await db
    .prepare("INSERT INTO practice_questions (topic, prompt, content, level) VALUES (?, ?, ?, ?)")
    .bind(topic, prompt, JSON.stringify({ choices: ["a", "b"], answerIndex: 0 }), level)
    .run();
}
const levelOfOnlyQuestion = () => db.prepare("SELECT level FROM practice_questions").first("level");

test("saves the level of a question", async () => {
  triviaAnswers([{ ...islands, difficulty: "hard" }]);
  await collectPracticeQuestions(db);
  assert.equal(await levelOfOnlyQuestion(), "hard");
});

test("saves the level of a true or false question too", async () => {
  triviaAnswers([{ ...statement, difficulty: "medium" }]);
  await collectPracticeQuestions(db);
  assert.equal(await levelOfOnlyQuestion(), "medium");
});

test("adds the level to a question saved before levels, and keeps one it has", async () => {
  await saveLevel("geography", "Which of the following Japanese islands is the biggest?", null);
  triviaAnswers([{ ...islands, difficulty: "easy" }]);
  await collectPracticeQuestions(db);
  assert.equal(await count(), 1);
  assert.equal(await levelOfOnlyQuestion(), "easy");
  mock.restoreAll();
  triviaAnswers([{ ...islands, difficulty: "hard" }]);
  await collectPracticeQuestions(db);
  assert.equal(await levelOfOnlyQuestion(), "easy");
});

test("serves only the chosen level, together with the chosen topics", async () => {
  await saveLevel("art", "one", "easy");
  await saveLevel("film", "two", "easy");
  await saveLevel("art", "three", "hard");
  await saveLevel("art", "four", null);
  const prompts = async (path: string) =>
    ((await (await fetchPath(path)).json()) as { questions: { prompt: string }[] }).questions
      .map((q) => q.prompt)
      .sort();
  assert.deepEqual(await prompts("/v1/practice?level=easy"), ["one", "two"]);
  assert.deepEqual(await prompts("/v1/practice?level=easy&topics=art"), ["one"]);
  assert.deepEqual(await prompts("/v1/practice?topics=art"), ["four", "one", "three"]);
  assert.equal((await practiceQuestions(db)).length, 4);
});

test("says so when the chosen level has no questions, and refuses unknown levels", async () => {
  await saveLevel("art", "one", "easy");
  assert.equal((await fetchPath("/v1/practice?level=hard")).status, 404);
  assert.equal((await fetchPath("/v1/practice?level=impossible")).status, 400);
});

/** The database, counting the rows each call reads. */
function counting() {
  let rows = 0;
  const wrap = (statement: any): any =>
    new Proxy(statement, {
      get(target, name) {
        if (name === "bind") return (...values: unknown[]) => wrap(target.bind(...values));
        if (name === "all")
          return async () => {
            const result = await target.all();
            rows += result.meta.rows_read;
            return result;
          };
        if (name === "first")
          return async (column?: string) => {
            const result = await target.all();
            rows += result.meta.rows_read;
            const row = result.results[0];
            return column && row ? row[column] : (row ?? null);
          };
        const value = target[name];
        return typeof value === "function" ? value.bind(target) : value;
      },
    });
  const meter: any = {
    prepare: (sql: string) => wrap(db.prepare(sql)),
    batch: async (statements: any[]) => {
      const results = await db.batch(statements);
      for (const result of results) rows += result.meta.rows_read;
      return results;
    },
  };
  return { meter, rows: () => rows };
}

async function fillLikeTheRealThing() {
  // 5,300 questions: video games is big, theatre is small.
  const sizes: [string, number][] = [
    ["video games", 1100], ["film", 1000], ["history", 900], ["art", 800],
    ["geography", 700], ["nature", 700], ["theatre", 40], ["comics", 60],
  ];
  const levels = ["easy", "medium", "hard"];
  const content = JSON.stringify({ choices: ["a", "b"], answerIndex: 0 });
  // Topics are mixed together, like questions collected in a random order.
  const pool = sizes.flatMap(([topic, size]) => Array.from({ length: size }, () => topic));
  for (let i = pool.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [pool[i], pool[j]] = [pool[j]!, pool[i]!];
  }
  const insert = db.prepare("INSERT INTO practice_questions (topic, prompt, content, level) VALUES (?, ?, ?, ?)");
  const rows = pool.map((topic, n) => insert.bind(topic, `q${n}`, content, levels[n % 3]));
  for (let i = 0; i < rows.length; i += 500) await db.batch(rows.slice(i, i + 500));
}

test("reads only a few rows however many questions there are", async () => {
  await fillLikeTheRealThing();
  const reads = async (run: (meter: any) => Promise<unknown>) => {
    const { meter, rows } = counting();
    await run(meter);
    return rows();
  };
  const exclude = Array.from({ length: 200 }, (_, i) => i * 20 + 1);
  const measured = {
    mix: await reads((m) => practiceQuestions(m)),
    topics: await reads((m) => practiceTopics(m)),
    topic: await reads((m) => practiceQuestions(m, ["video games"])),
    level: await reads((m) => practiceQuestions(m, [], "hard")),
    topicLevelExcluded: await reads((m) => practiceQuestions(m, ["video games"], "easy", exclude)),
    everythingExcluded: await reads((m) => practiceQuestions(m, [], undefined, exclude)),
  };
  console.log("rows read:", JSON.stringify(measured));
  for (const [name, rows] of Object.entries(measured)) assert.ok(rows < 400, `${name} read ${rows} rows`);
});

test("serves ten different questions, from the right topic and level", async () => {
  await fillLikeTheRealThing();
  for (let i = 0; i < 20; i++) {
    const questions = await practiceQuestions(db, ["film", "art"], "medium", [1, 2, 3]);
    assert.equal(questions.length, 10);
    assert.equal(new Set(questions.map((q) => q.id)).size, 10);
    assert.ok(questions.every((q) => ["film", "art"].includes(q.topic)));
    const medium = await db
      .prepare("SELECT count(*) AS n FROM practice_questions WHERE level = 'medium' AND id IN (SELECT value FROM json_each(?))")
      .bind(JSON.stringify(questions.map((q) => Number(q.id.replace("practice-", "")))))
      .first("n");
    assert.equal(medium, 10);
  }
});

test("gives a small topic all its questions, over several requests, without repeats", async () => {
  await fillLikeTheRealThing();
  const had: number[] = [];
  for (let request = 0; request < 4; request++) {
    const questions = await practiceQuestions(db, ["theatre"], undefined, had);
    assert.equal(questions.length, 10);
    for (const q of questions) {
      const id = Number(q.id.replace("practice-", ""));
      assert.ok(!had.includes(id));
      had.push(id);
    }
  }
  assert.equal(had.length, 40);
  assert.deepEqual(await practiceQuestions(db, ["theatre"], undefined, had), []);
});

test("picks different questions each time", async () => {
  await fillLikeTheRealThing();
  const seen = new Set<string>();
  for (let i = 0; i < 30; i++) for (const q of await practiceQuestions(db, ["video games"])) seen.add(q.id);
  assert.ok(seen.size > 150, `only ${seen.size} different questions`);
});

test("a new topic shows up by itself", async () => {
  await save("art", "one");
  await save("zoology", "two");
  assert.deepEqual(await practiceTopics(db), ["art", "zoology"]);
});
