// Writes real questions into the local database and lists them in sample.md for review.
// Needs ANTHROPIC_API_KEY in .dev.vars. Stops at 30 questions or $0.30, whichever comes first.
import { writeFile } from "node:fs/promises";
import { getPlatformProxy } from "wrangler";
import { Claude } from "../src/generation/claude.ts";
import { writeQuestions } from "../src/generation/run.ts";
import { settings } from "../src/generation/settings.ts";
import { Store } from "../src/generation/store.ts";
import { Wikipedia } from "../src/generation/wikipedia.ts";
import { planRounds } from "../src/rounds.ts";

const TARGET = 30;
const MAX_SPEND_USD = 0.3;

const { env, dispose } = await getPlatformProxy<Env>();
try {
  if (!env.ANTHROPIC_API_KEY) throw new Error("Put ANTHROPIC_API_KEY in server/.dev.vars first");
  const firstRun =
    (await env.DB.prepare("SELECT coalesce(max(id), 0) + 1 AS id FROM generation_runs").first<number>("id")) ?? 1;
  const store = new Store(env.DB);
  const before = await store.today();
  const limits = {
    ...settings,
    questionsPerDay: before.questions + TARGET,
    dailySpendLimitUsd: before.spentUsd + MAX_SPEND_USD,
  };

  let failuresInARow = 0;
  while (failuresInARow < 3) {
    const ai = new Claude(env.ANTHROPIC_API_KEY, settings.model);
    const outcome = await writeQuestions({ store, articles: new Wikipedia(), ai, settings: limits });
    console.log(outcome);
    if (outcome === "enough for today" || outcome === "spending limit reached") break;
    await new Promise((resolve) => setTimeout(resolve, 3_000)); // Goes easy on Wikipedia.
    failuresInARow = outcome.startsWith("failed") ? failuresInARow + 1 : 0;
  }

  await planRounds(env.DB); // So the app can play them.

  const questions = await env.DB.prepare(
    "SELECT * FROM questions WHERE run_id >= ? ORDER BY run_id",
  ).bind(firstRun).all<Record<string, string>>();
  const runs = await env.DB.prepare("SELECT * FROM generation_runs WHERE id >= ?")
    .bind(firstRun)
    .all<{ article: string; outcome: string; rejected: string; cost_usd: number }>();

  const cost = runs.results.reduce((sum, run) => sum + run.cost_usd, 0);
  const count = questions.results.length;
  const rejected = runs.results.flatMap((run) =>
    (JSON.parse(run.rejected) as { prompt: string; reason: string }[]).map(
      ({ prompt, reason }) => `- ${prompt} (${run.article}): ${reason}`,
    ),
  );
  const report = [
    "# Sample questions",
    `${count} questions kept, ${rejected.length} rejected, ${runs.results.length} runs with ${settings.model}. ` +
      `Total cost $${cost.toFixed(4)}` +
      (count ? `, or $${(cost / count).toFixed(5)} for each question kept.` : "."),
    ...questions.results.map((question, index) => {
      const { choices, answerIndex } = JSON.parse(question.content!);
      const list = choices.map((choice: string, i: number) => `- ${choice}${i === answerIndex ? " **(right)**" : ""}`);
      return (
        `## ${index + 1}. ${question.prompt}\n\nTopic: ${question.topic}\n\n${list.join("\n")}\n\n` +
        `${question.explanation}\n\nSource: [${question.source_title}](${question.source_url})`
      );
    }),
    "## Rejected",
    rejected.join("\n") || "None",
  ].join("\n\n");
  await writeFile(new URL("../sample.md", import.meta.url), `${report}\n`);
  console.log(`${count} questions for $${cost.toFixed(4)}. See server/sample.md`);
} finally {
  await dispose();
}
