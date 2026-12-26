import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { after, afterEach, beforeEach, mock, test } from "node:test";
import worker from "../src/index.ts";
import { collectPracticeQuestions, practiceQuestions } from "../src/practice.ts";
import { serverFolder, startPlatform } from "./platform.ts";

const platform = await startPlatform();
const db = platform.env.DB;
after(() => platform.dispose());
beforeEach(() => platform.reset());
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
  return mock.method(globalThis, "fetch", async () => Response.json({ response_code, results }));
}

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

test("saves a question only once", async () => {
  triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  await collectPracticeQuestions(db);
  assert.equal(await count(), 1);
});

test("leaves out other categories and questions with a repeated choice", async () => {
  triviaAnswers([
    { ...islands, category: "Entertainment%3A%20Video%20Games" },
    { ...islands, incorrect_answers: ["Honshu", "Shikoku", "Kyushu"] },
  ]);
  await collectPracticeQuestions(db);
  assert.equal(await count(), 0);
});

test("stops asking for more once there are enough", async () => {
  await db
    .prepare(
      `WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1500)
       INSERT INTO practice_questions (topic, prompt, content, level) SELECT 'art', i, '{}', 'easy' FROM n`,
    )
    .run();
  const fetched = triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 0);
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

test("keeps collecting while the saved questions have no level", async () => {
  await db
    .prepare(
      `WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1500)
       INSERT INTO practice_questions (topic, prompt, content) SELECT 'art', i, '{}' FROM n`,
    )
    .run();
  const fetched = triviaAnswers([islands]);
  await collectPracticeQuestions(db);
  assert.equal(fetched.mock.callCount(), 1);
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
