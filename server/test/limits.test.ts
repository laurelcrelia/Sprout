import assert from "node:assert/strict";
import { after, beforeEach, test } from "node:test";
import worker from "../src/index.ts";
import { visitor } from "../src/limits.ts";
import { startPlatform } from "./platform.ts";

const platform = await startPlatform();
after(() => platform.dispose());
beforeEach(() => platform.reset());

async function statuses(times: number, address: string, path: string, body?: unknown) {
  const init = { headers: { "CF-Connecting-IP": address }, ...(body ? { method: "POST", body: JSON.stringify(body) } : {}) };
  const seen: number[] = [];
  for (let i = 0; i < times; i++) {
    const request = new Request(`https://sprout.test${path}`, init);
    seen.push((await worker.fetch(request as any, platform.env as any)).status);
  }
  return seen;
}

// Limits count by the clock's minute, so a run that crosses into the next one may allow twice as many.
test("refuses a visitor who asks far too often, but nobody else", async () => {
  const seen = await statuses(61, "192.0.2.1", "/v1/questions/latest");
  assert.deepEqual(new Set(seen.slice(0, 30)), new Set([200]));
  assert.ok(seen.includes(429));
  assert.deepEqual(await statuses(1, "192.0.2.2", "/v1/questions/latest"), [200]);
});

test("allows fewer reports, and saves none of the refused ones", async () => {
  const seen = await statuses(11, "192.0.2.3", "/v1/reports", { questionId: "sample-1", reason: "wrong" });
  assert.deepEqual(new Set(seen.slice(0, 5)), new Set([201]));
  assert.ok(seen.includes(429));
  const saved = await platform.env.DB.prepare("SELECT count(*) AS n FROM question_reports").first("n");
  assert.equal(saved, seen.filter((status) => status === 201).length);
});

test("counts a home's IPv6 addresses as one visitor", () => {
  assert.equal(visitor("2001:db8:1:2:3:4:5:6"), visitor("2001:db8:1:2:ffff::1"));
  assert.notEqual(visitor("2001:db8:1:2::1"), visitor("2001:db8:1:3::1"));
  assert.equal(visitor("192.0.2.1"), "192.0.2.1");
});
