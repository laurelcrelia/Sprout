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
      question.source?.title ?? `Article ${saved}`,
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

const from = (title: string) => ({ source: { title, url: "https://example.org" } });
const articles = (round: Round) => round.questions.map((question) => question.source.title).sort();

test("tomorrow's round waits for five articles, and saves an article's second question for later", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography"); // For today.
  await save({ topic: "history", ...from("A") });
  await save({ topic: "history", ...from("A") });
  await save({ topic: "geography", ...from("B") });
  await save({ topic: "culture", ...from("C") });
  await save({ topic: "culture", ...from("D") });
  assert.equal(await planRounds(platform.env.DB, now), false);
  await save({ topic: "geography", ...from("E") });
  assert.equal(await planRounds(platform.env.DB, now), true);
  assert.deepEqual(articles(await round("2027-01-01")), ["A", "B", "C", "D", "E"]);
});

test("uses an article's second question when no more can be written today, and only as many as needed", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography"); // For today.
  await save({ topic: "history", ...from("A") });
  await save({ topic: "history", ...from("A") });
  await save({ topic: "culture", ...from("C") });
  await save({ topic: "culture", ...from("C") });
  await save({ topic: "geography", ...from("B") });
  await save({ topic: "geography", ...from("E") });
  assert.equal(await planRounds(platform.env.DB, now), false);
  assert.equal(await planRounds(platform.env.DB, now, true), true);
  assert.deepEqual(articles(await round("2027-01-01")), ["A", "A", "B", "C", "E"]);
});

test("doesn't keep today's round waiting for a fifth article", async () => {
  await save({ topic: "history", ...from("A") });
  await save({ topic: "history", ...from("A") });
  await saveTopics("geography", "culture", "geography");
  await planRounds(platform.env.DB, now);
  assert.equal((await round("2026-12-31")).questions.length, 5);
});

test("the schedule finishes tomorrow's round from what there is once the spending limit is reached", async () => {
  mock.method(globalThis, "fetch", async () => Response.json({ response_code: 0, results: [] }));
  await saveTopics("history", "geography", "culture", "history", "geography"); // For today.
  await save({ topic: "history", ...from("A") });
  await save({ topic: "history", ...from("A") });
  await saveTopics("geography", "culture", "geography");
  await platform.env.DB.prepare("UPDATE generation_runs SET cost_usd = 9").run();
  await worker.scheduled({} as any, { DB: platform.env.DB, ANTHROPIC_API_KEY: "test" } as any);
  const { count } = (await platform.env.DB.prepare(
    "SELECT count(DISTINCT day) AS count FROM round_questions",
  ).first<{ count: number }>())!;
  assert.equal(count, 2);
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

const getTypes = (day: string, types: string) =>
  worker.fetch(new Request(`https://sprout.test/v1/rounds/${day}?types=${types}`) as any, platform.env as any);

async function saveNew(id: string, topic: string, type: string, content: unknown) {
  await save({ id, topic });
  await platform.env.DB.prepare("UPDATE questions SET type = ?, content = ? WHERE id = ?")
    .bind(type, JSON.stringify(content), id)
    .run();
}

const newTypes = "multiple_choice,map_tap,put_in_order";
const cairo = { placeName: "Cairo", latitude: 30, longitude: 31, toleranceKm: 300 };

test("older versions get questions from earlier rounds instead of the types they can't show", async () => {
  await saveTopics("history", "geography", "culture", "history", "geography");
  await planRounds(platform.env.DB, now);
  const earlier = (await round("2026-12-31")).questions.map((question) => question.id);
  await saveNew("map", "geography", "map_tap", cairo);
  await saveNew("order", "history", "put_in_order", { items: ["A", "B", "C"] });
  await saveTopics("culture", "history", "geography", "culture");
  await planRounds(platform.env.DB, now);

  const newApp = (await (await getTypes("2027-01-01", newTypes)).json()) as Round;
  assert.equal(newApp.questions.length, 5);
  assert.ok(newApp.questions.every((question) => !earlier.includes(question.id)));
  assert.equal(newApp.questions.filter((question) => question.type !== "multiple_choice").length, 2);

  const oldApp = (await round("2027-01-01")).questions;
  assert.ok(oldApp.every((question) => question.type === "multiple_choice"));
  assert.equal(new Set(oldApp.map((question) => question.id)).size, 5);
  assert.equal(oldApp.filter((question) => earlier.includes(question.id)).length, 2);
  // Someone who opens the round again gets the same questions.
  assert.deepEqual((await round("2027-01-01")).questions, oldApp);

  // A version that knows only maps gets one for the order question.
  const mapsOnly = (await (await getTypes("2027-01-01", "multiple_choice,map_tap")).json()) as Round;
  assert.equal(mapsOnly.questions.length, 5);
  assert.deepEqual(
    mapsOnly.questions.map((question) => question.type).filter((type) => type !== "multiple_choice"),
    ["map_tap"],
  );
  // No new question was used up for this.
  assert.equal(await platform.env.DB.prepare("SELECT count(*) AS n FROM round_questions").first("n"), 10);
});

test("rounds that were given a stand-in earlier keep it", async () => {
  await saveNew("map", "geography", "map_tap", cairo);
  await saveTopics("history", "culture", "history", "culture");
  await planRounds(platform.env.DB, now);
  // Nothing has been played before this round, so there is nothing to put in its place.
  assert.equal((await round("2026-12-31")).questions.length, 4);
  await save({ id: "stand-in" });
  await platform.env.DB.prepare(
    `INSERT INTO round_questions (day, position, question_id, stand_in_for)
     SELECT day, 100 + position, 'stand-in', position FROM round_questions WHERE question_id = 'map'`,
  ).run();
  assert.ok((await round("2026-12-31")).questions.some((question) => question.id === "stand-in"));
  assert.equal(((await (await getTypes("2026-12-31", newTypes)).json()) as Round).questions.length, 5);
});

test("refuses days that aren't written as a date", async () => {
  assert.equal((await get("today")).status, 404);
});
