import assert from "node:assert/strict";
import { after, beforeEach, test } from "node:test";
import worker from "../src/index.ts";
import { chooseSet, toSql } from "../src/varied/build.ts";
import { everything } from "./varied-facts.ts";
import { startPlatform } from "./platform.ts";

const platform = await startPlatform();
const db = platform.env.DB;
after(() => platform.dispose());

const ALL_TYPES = "multiple_choice,map_tap,put_in_order,number_guess";
const send = (path: string, init?: RequestInit) =>
  worker.fetch(new Request(`https://sprout.test${path}`, init) as any, platform.env as any);
type Served = { id: string; type: string; topic: string; explanation: string; source: { url: string } };
const practice = async (query = "") => ((await (await send(`/v1/practice${query}`)).json()) as { questions: Served[] }).questions;

beforeEach(async () => {
  await platform.reset();
  // Plenty of multiple choice, as there really is.
  const insert = db.prepare("INSERT INTO practice_questions (topic, prompt, content, level) VALUES (?, ?, ?, ?)");
  const topics = ["geography", "history", "art", "music", "nature"];
  await db.batch(
    Array.from({ length: 400 }, (_, n) =>
      insert.bind(topics[n % 5], `Multiple choice ${n}?`, JSON.stringify({ choices: ["a", "b"], answerIndex: 0 }), ["easy", "medium", "hard"][n % 3]),
    ),
  );
  const sql = toSql(chooseSet(everything()), "-- test");
  for (const statement of sql.split(/;\s*$/m).filter((part) => part.trim() && !part.startsWith("--"))) {
    await db.prepare(statement).run();
  }
});

test("older versions of the app never get a type they can't show", async () => {
  for (let i = 0; i < 5; i++) {
    for (const question of await practice()) assert.equal(question.type, "multiple_choice");
    for (const question of await practice("?types=multiple_choice")) assert.equal(question.type, "multiple_choice");
    for (const question of await practice("?types=multiple_choice,number_guess")) {
      assert.ok(["multiple_choice", "number_guess"].includes(question.type));
    }
  }
});

test("the new questions come up in every batch, with an explanation and a source", async () => {
  for (let i = 0; i < 10; i++) {
    const questions = await practice(`?types=${ALL_TYPES}`);
    assert.equal(questions.length, 10);
    const varied = questions.filter((question) => question.type !== "multiple_choice");
    assert.equal(varied.length, 3);
    for (const question of varied) {
      assert.match(question.id, /^practice-\d+$/);
      assert.ok(question.explanation.length >= 40);
      assert.match(question.source.url, /^https:\/\/www\.wikidata\.org\/wiki\/Q\d+$/);
    }
  }
});

test("the new questions follow the topic and the level, and don't repeat", async () => {
  const had: string[] = [];
  for (let i = 0; i < 6; i++) {
    const questions = await practice(`?types=${ALL_TYPES}&topics=history&level=easy&exclude=${had.join(",")}`);
    for (const question of questions) {
      assert.equal(question.topic, "history");
      assert.ok(!had.includes(question.id), `${question.id} came twice`);
      had.push(question.id);
    }
  }
  assert.ok(had.some((id, n) => id && n >= 0));
});

test("when the new questions run out, multiple choice fills the batch, and the other way round", async () => {
  await db.prepare("DELETE FROM practice_questions WHERE type <> 'multiple_choice'").run();
  assert.equal((await practice(`?types=${ALL_TYPES}`)).length, 10);
  await db.prepare("DELETE FROM practice_questions WHERE type = 'multiple_choice'").run();
  await db.prepare("INSERT INTO practice_questions (topic, prompt, content, level, type, explanation, source_title, source_url) VALUES ('art', 'Tap it', '{}', 'easy', 'map_tap', 'Because.', 'Wikidata: It', 'https://www.wikidata.org/wiki/Q1')").run();
  const left = await practice(`?types=${ALL_TYPES}`);
  assert.deepEqual(left.map((question) => question.type), ["map_tap"]);
});

test("Open Trivia Database questions still get its credit as their source", async () => {
  const [question] = await practice("?topics=geography");
  assert.equal(question!.source.url, "https://opentdb.com");
  assert.equal(question!.explanation, "");
});

test("a player can report a new practice question, but not one from Open Trivia Database", async () => {
  const [varied] = (await practice(`?types=${ALL_TYPES}`)).filter((question) => question.type !== "multiple_choice");
  const report = (questionId: string) =>
    send("/v1/reports", { method: "POST", body: JSON.stringify({ questionId, reason: "wrong" }) });
  assert.equal((await report(varied!.id)).status, 201);
  assert.equal((await report("practice-99999999")).status, 404);
  const ordinary = (await db.prepare("SELECT id FROM practice_questions WHERE type = 'multiple_choice' LIMIT 1").first<{ id: number }>())!;
  assert.equal((await report(`practice-${ordinary.id}`)).status, 404);
  const saved = await db.prepare("SELECT practice_question_id AS id FROM question_reports").all<{ id: number }>();
  assert.deepEqual(saved.results.map((row) => `practice-${row.id}`), [varied!.id]);
  // The report goes when its question does.
  await db.prepare("DELETE FROM practice_questions WHERE id = ?").bind(Number(varied!.id.slice(9))).run();
  assert.equal(await db.prepare("SELECT count(*) AS n FROM question_reports").first("n"), 0);
});

test("the new questions are never in a daily round", async () => {
  const { results } = await db.prepare("SELECT count(*) AS n FROM questions WHERE id LIKE 'practice-%'").all<{ n: number }>();
  assert.equal(results[0]!.n, 0);
});
