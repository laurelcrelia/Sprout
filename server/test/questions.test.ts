import assert from "node:assert/strict";
import { readdir, readFile } from "node:fs/promises";
import { after, before, beforeEach, test } from "node:test";
import { getPlatformProxy } from "wrangler";
import worker from "../src/index.ts";

const serverFolder = new URL("..", import.meta.url);
let platform: Awaited<ReturnType<typeof getPlatformProxy<{ DB: any }>>>;

before(async () => {
  platform = await getPlatformProxy({
    configPath: new URL("wrangler.jsonc", serverFolder).pathname,
    persist: false,
  });
});

after(() => platform.dispose());

// Each test starts from what the migrations create.
beforeEach(async () => {
  const { DB } = platform.env;
  await DB.prepare("DROP TABLE IF EXISTS questions").run();
  const folder = new URL("migrations/", serverFolder);
  for (const file of (await readdir(folder)).sort()) {
    const sql = (await readFile(new URL(file, folder), "utf8")).replace(/^--.*$/gm, "");
    for (const statement of sql.split(/;\s*$/m).filter((part) => part.trim())) {
      await DB.prepare(statement).run();
    }
  }
});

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
