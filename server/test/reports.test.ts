import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { after, beforeEach, test } from "node:test";
import worker from "../src/index.ts";
import { serverFolder, startPlatform } from "./platform.ts";

const platform = await startPlatform();
after(() => platform.dispose());
beforeEach(() => platform.reset());

const send = (path: string, init?: RequestInit) =>
  worker.fetch(new Request(`https://sprout.test${path}`, init) as any, platform.env as any);
const report = (body: unknown) => send("/v1/reports", { method: "POST", body: JSON.stringify(body) });

test("saves a report in the shape the app sends", async () => {
  const sent = JSON.parse(await readFile(new URL("../shared/sample-report.json", serverFolder), "utf8"));
  assert.equal((await report(sent)).status, 201);
  const saved = await platform.env.DB.prepare("SELECT question_id, reason FROM question_reports").all();
  assert.deepEqual(saved.results, [{ question_id: "sample-1", reason: "wrong" }]);
});

test("refuses reports it cannot use", async () => {
  assert.equal((await report({ questionId: "sample-1", reason: "boring" })).status, 400);
  assert.equal((await report({ reason: "wrong" })).status, 400);
  assert.equal((await report({ questionId: "nope", reason: "wrong" })).status, 404);
  assert.equal((await send("/v1/reports")).status, 405);
});

test("removing a question removes its reports", async () => {
  await report({ questionId: "sample-1", reason: "unclear" });
  await platform.env.DB.prepare("DELETE FROM questions WHERE id = 'sample-1'").run();
  const left = await platform.env.DB.prepare("SELECT count(*) AS n FROM question_reports").first("n");
  assert.equal(left, 0);
});
