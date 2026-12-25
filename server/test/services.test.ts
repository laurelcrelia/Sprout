import assert from "node:assert/strict";
import { afterEach, mock, test } from "node:test";
import { Claude } from "../src/generation/claude.ts";
import { Wikipedia } from "../src/generation/wikipedia.ts";

const requests: Request[] = [];
function answerWith(...bodies: object[]) {
  requests.length = 0;
  mock.method(globalThis, "fetch", async (input: any, init: any) => {
    requests.push(new Request(input, init));
    return Response.json(bodies.shift());
  });
}
afterEach(() => mock.restoreAll());

const article = { title: "Honey", url: "https://en.wikipedia.org/wiki/Honey", text: "Bees make it." };

function claudeSays(text: string, stop_reason = "end_turn") {
  return {
    id: "msg_1",
    type: "message",
    role: "assistant",
    model: "claude-haiku-5-5",
    content: [{ type: "thinking", thinking: "", signature: "x" }, { type: "text", text }],
    stop_reason,
    usage: { input_tokens: 1_000_000, output_tokens: 1_000_000 },
  };
}

test("asks Claude for structured answers and adds up the cost", async () => {
  answerWith(claudeSays('{"explanations":[{"supported":true},{"supported":false}]}'));
  const claude = new Claude("key", "claude-haiku-5-5");
  assert.deepEqual(await claude.supports(article, ["One", "Two"]), [true, false]);
  assert.ok(Math.abs(claude.costUsd - 0.6) < 1e-9);
  const body = (await requests[0]!.json()) as any;
  assert.equal(body.model, "claude-haiku-5-5");
  assert.equal(body.output_config.format.type, "json_schema");
});

test("counts the cost of a reply it can't use", async () => {
  answerWith(claudeSays('{"questions":[', "max_tokens"));
  const claude = new Claude("key", "claude-haiku-5-5");
  await assert.rejects(claude.write(article, "culture", 3), /max_tokens/);
  assert.ok(claude.costUsd > 0);
});

test("refuses a reply that doesn't cover every question", async () => {
  answerWith(claudeSays('{"explanations":[{"supported":true}]}'));
  await assert.rejects(new Claude("key", "claude-haiku-5-5").supports(article, ["One", "Two"]));
});

test("won't use a model whose price it doesn't know", () => {
  assert.throws(() => new Claude("key", "claude-unknown"), /price/);
});

test("reads every page of a Wikipedia list", async () => {
  const page = (title: string) => ({ query: { pages: [{ title: "List", links: [{ title }] }] } });
  answerWith({ ...page("Asia"), continue: { plcontinue: "1|0|K", continue: "||" } }, page("Zagreb"));
  assert.deepEqual(await new Wikipedia().titles("List"), ["Asia", "Zagreb"]);
  assert.equal(new URL(requests[1]!.url).searchParams.get("plcontinue"), "1|0|K");
  assert.match(requests[0]!.headers.get("User-Agent")!, /Sprout/);
});

test("leaves out the closing sections of an article", async () => {
  const extract = `${"Baikal is deep. ".repeat(120)}\n\n\n== See also ==\n\nOther lakes`;
  answerWith({ query: { pages: [{ title: "Lake Baikal", canonicalurl: "https://x.test", extract }] } });
  const found = await new Wikipedia().article("Lake Baikal");
  assert.ok(found!.text.endsWith("Baikal is deep."));
});

test("skips missing and very short articles", async () => {
  const short = { title: "B", canonicalurl: "https://x.test", extract: "Short." };
  answerWith({ query: { pages: [{ title: "A", missing: true }] } }, { query: { pages: [short] } });
  assert.equal(await new Wikipedia().article("A"), null);
  assert.equal(await new Wikipedia().article("B"), null);
});

test("waits as long as Wikipedia asks, then tries again", async (t) => {
  t.mock.timers.enable({ apis: ["setTimeout"] });
  const replies = [
    new Response("", { status: 429, headers: { "Retry-After": "7" } }),
    Response.json({ query: { pages: [{ title: "List", links: [{ title: "Asia" }] }] } }),
  ];
  const fetched = mock.method(globalThis, "fetch", async () => replies.shift()!);
  const titles = new Wikipedia().titles("List");
  await new Promise(setImmediate);
  t.mock.timers.tick(6_999);
  await new Promise(setImmediate);
  assert.equal(fetched.mock.callCount(), 1);
  t.mock.timers.tick(1);
  assert.deepEqual(await titles, ["Asia"]);
});

test("gives up when Wikipedia asks for a long wait", async () => {
  mock.method(
    globalThis,
    "fetch",
    async () => new Response("", { status: 429, headers: { "Retry-After": "3600" } }),
  );
  await assert.rejects(new Wikipedia().titles("List"), /429/);
});
