import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { after, beforeEach, test } from "node:test";
import worker from "../src/index.ts";
import { serverFolder, startPlatform } from "./platform.ts";

const platform = await startPlatform();
after(() => platform.dispose());
beforeEach(() => platform.reset());

const get = (path: string, init?: RequestInit) =>
  worker.fetch(new Request(`https://sprout.test${path}`, init) as any, platform.env as any);

test("serves the sample question in the shape the app expects", async () => {
  const response = await get("/v1/questions/latest");
  assert.equal(response.status, 200);
  const served = await response.json();
  // The app's own tests decode this same file, so the two sides can't drift apart.
  const shared = JSON.parse(
    await readFile(new URL("../shared/sample-question.json", serverFolder), "utf8"),
  );
  assert.deepEqual(served, shared);
});

test("serves a newer question as soon as it is saved", async () => {
  await platform.env.DB.prepare(
    `INSERT INTO questions (id, type, topic, prompt, content, explanation, source_title, source_url, created_at)
     VALUES ('new', 'multiple_choice', 'history', 'New?', '{"choices":["Yes","No"],"answerIndex":0}', '', '', '', '2999-01-01')`,
  ).run();
  const question = (await (await get("/v1/questions/latest")).json()) as { id: string };
  assert.equal(question.id, "new");
});

test("says so when there are no questions", async () => {
  await platform.env.DB.prepare("DELETE FROM questions").run();
  assert.equal((await get("/v1/questions/latest")).status, 404);
});

test("refuses unknown addresses and methods", async () => {
  assert.equal((await get("/nothing-here")).status, 404);
  assert.equal((await get("/v1/questions/latest", { method: "POST" })).status, 405);
});
