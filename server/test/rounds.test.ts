import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { after, afterEach, beforeEach, mock, test } from "node:test";
import worker from "../src/index.ts";
import type { Question } from "../src/questions.ts";
import { planRounds, type Round } from "../src/rounds.ts";
import { serverFolder, startPlatform } from "./platform.ts";

const platform = await startPlatform();
after(() => platform.dispose());
afterEach(() => mock.restoreAll());
beforeEach(async () => {
  await platform.reset();
  await platform.env.DB.prepare(
    "INSERT INTO generation_runs (id, topic, cost_usd) VALUES (1, 'history', 0)",
  ).run();
  saved = 0;
});

const now = new Date("2026-12-31T12:00:00Z");

const get = (day: string) =>
  worker.fetch(new Request(`https://sprout.test/v1/rounds/${day}`) as any, platform.env as any);
const round = async (day: string) => (await (await get(day)).json()) as Round;

let saved = 0;
async function save(question: Partial<Question>) {
  saved += 1;
  await platform.env.DB.prepare(
    `INSERT INTO questions (id, type, topic, prompt, content, explanation, source_title, source_url, created_at, run_id)
     VALUES (?, 'multiple_choice', ?, ?, ?, ?, ?, ?, ?, 1)`,
  )
    .bind(
      question.id ?? `q${saved}`,
      question.topic ?? "history",
      question.prompt ?? "Which?",
      JSON.stringify(question.content ?? { choices: ["A", "B"], answerIndex: 0 }),
      question.explanation ?? "Because.",
      question.source?.title ?? "Title",
      question.source?.url ?? "https://example.org",
      `2026-12-30T00:00:${String(saved).padStart(2, "0")}Z`,
    )
    .run();
}
const saveTopics = async (...topics: string[]) => {
  for (const topic of topics) await save({ topic });
};

test("serves a round in the shape the app expects", async () => {
  // The app's own tests decode this same file, so the two sides can't drift apart.
  const shared = JSON.parse(
    await readFile(new URL("../shared/sample-round.json", serverFolder), "utf8"),
  ) as Round;
  for (const question of shared.questions) await save(question);
  await planRounds(platform.env.DB, now);
  assert.deepEqual(await round(shared.day), shared);
});

test("mixes at least three topics, even when one has the most questions", async () => {
  await saveTopics("history", "history", "history", "history", "geography", "culture", "culture");
  await planRounds(platform.env.DB, now);
  const topics = (await round("2026-12-31")).questions.map((question) => question.topic);
  assert.deepEqual(topics, ["history", "geography", "culture", "history", "culture"]);
});

test("makes no round from too few topics or questions", async () => {
  await saveTopics("history", "history", "history", "geography", "geography", "geography");
  await planRounds(platform.env.DB, now);
  assert.equal((await get("2026-12-31")).status, 404);
});

test("never uses a question twice, and prepares tomorrow's round too", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography");
  await saveTopics("history", "geography", "culture", "history", "geography");
  await planRounds(platform.env.DB, now);
  const today = await round("2026-12-31");
  const tomorrow = await round("2027-01-01");
  assert.equal(tomorrow.day, "2027-01-01");
  const ids = [...today.questions, ...tomorrow.questions].map((question) => question.id);
  assert.equal(new Set(ids).size, 10);
});

test("needs more questions until tomorrow's round is ready", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography");
  assert.equal(await planRounds(platform.env.DB, now), false);
  await saveTopics("history", "geography", "culture", "history", "geography");
  assert.equal(await planRounds(platform.env.DB, now), true);
});

test("the schedule writes questions only while tomorrow's round is missing", async () => {
  mock.method(globalThis, "fetch", async () => Response.json({ response_code: 0, results: [] }));
  const runs = () =>
    platform.env.DB.prepare("SELECT count(*) AS runs FROM generation_runs").first<number>("runs");
  const env = { DB: platform.env.DB, ANTHROPIC_API_KEY: "test" } as any;
  // Today's round alone isn't enough. The run fails, because there is no real Wikipedia here.
  await saveTopics("history", "geography", "culture", "history", "geography");
  await worker.scheduled({} as any, env);
  assert.equal(await runs(), 2);

  await saveTopics("history", "geography", "culture", "history", "geography");
  await worker.scheduled({} as any, env);
  assert.equal(await runs(), 2);
});

test("keeps a day's round the same once it is made", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography");
  await planRounds(platform.env.DB, now);
  const before = await round("2026-12-31");
  await saveTopics("culture", "culture", "history");
  await planRounds(platform.env.DB, now);
  assert.deepEqual(await round("2026-12-31"), before);
});

test("serves the newest earlier round when a day's own isn't ready", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography");
  await planRounds(platform.env.DB, now);
  assert.equal((await round("2027-01-05")).day, "2026-12-31");
  assert.equal((await get("2026-12-30")).status, 404);
});

test("lists the days that have a round, but not tomorrow's", async () => {
  const list = (query: string) =>
    worker.fetch(new Request(`https://sprout.test/v1/rounds${query}`) as any, platform.env as any);
  assert.deepEqual(await (await list("?through=2026-12-31")).json(), { days: [] });

  await saveTopics("history", "geography", "culture", "history", "geography");
  await saveTopics("history", "geography", "culture", "history", "geography");
  await planRounds(platform.env.DB, now);
  assert.deepEqual(await (await list("?through=2026-12-31")).json(), { days: ["2026-12-31"] });
  // The app's own tests decode this same file, so the two sides can't drift apart.
  const shared = JSON.parse(
    await readFile(new URL("../shared/sample-round-days.json", serverFolder), "utf8"),
  );
  assert.deepEqual(await (await list("?through=2027-01-01")).json(), shared);
  assert.equal((await list("")).status, 400);
});

test("the schedule prepares rounds even without an AI key", async () => {
  mock.method(globalThis, "fetch", async () => Response.json({ response_code: 0, results: [] }));
  await saveTopics("history", "geography", "culture", "history", "geography");
  await worker.scheduled({} as any, { DB: platform.env.DB } as any);
  assert.equal((await get("2999-01-01")).status, 200);
});

test("refuses days that aren't written as a date", async () => {
  assert.equal((await get("today")).status, 404);
});
