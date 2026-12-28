// Makes practice questions from Wikidata (CC0), with no AI and no cost. Run it once, on a computer.
//
//   node scripts/wikidata-questions.ts sample   writes wikidata-sample.md, about 30 questions to look at first
//   node scripts/wikidata-questions.ts full     writes the whole set as a migration, and wikidata-set.md
//
// Both build the same set from the same answers, which are kept in .wikidata-cache/ so that Wikidata is asked
// once. Delete that folder to ask again. Every question is checked by the rules in src/varied and
// src/generation/candidate.ts, and what is left out is listed in wikidata-rejected.md.
import { mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import { type Built, type Rejected, chooseSample, chooseSet, questionsFor, toMarkdown, toSql } from "../src/varied/build.ts";
import { datasets, kinds } from "../src/varied/kinds.ts";
import { endpoint, parseFacts, sparql } from "../src/varied/wikidata.ts";

const mode = process.argv[2];
if (mode !== "sample" && mode !== "full") {
  console.error("Say what to make: node scripts/wikidata-questions.ts sample, or full");
  process.exit(1);
}

const server = new URL("..", import.meta.url);
const cache = new URL(".wikidata-cache/", server);
/** How many facts to ask for each dataset, the best known first. */
const LIMIT = 3000;
const PAUSE_MS = 5_000;

await mkdir(cache, { recursive: true });

async function ask(id: string, query: string): Promise<{ results: { bindings: any[] } } | null> {
  const file = new URL(`${id}.json`, cache);
  try {
    return JSON.parse(await readFile(file, "utf8"));
  } catch {
    // Not asked yet.
  }
  const response = await fetch(`${endpoint}?format=json`, {
    method: "POST",
    headers: {
      "Content-Type": "application/sparql-query",
      Accept: "application/sparql-results+json",
      "User-Agent": "SproutQuiz/0.1 (practice question builder)",
    },
    body: query,
  });
  if (!response.ok) {
    console.warn(`${id}: Wikidata answered ${response.status}, so there are no questions from it yet. Run again to retry.`);
    return null;
  }
  const reply = await response.json();
  await writeFile(file, JSON.stringify(reply));
  await new Promise((resolve) => setTimeout(resolve, PAUSE_MS)); // Goes easy on Wikidata.
  return reply;
}

const factsOf = new Map<string, ReturnType<typeof parseFacts>>();
for (const dataset of datasets) {
  const reply = await ask(dataset.id, sparql(dataset, LIMIT));
  if (!reply) continue;
  factsOf.set(dataset.id, parseFacts(dataset, reply));
  console.log(`${dataset.id}: ${factsOf.get(dataset.id)!.length} facts`);
}

const perKind = new Map<string, Built[]>();
const rejected: Rejected[] = [];
for (const kind of kinds) {
  const facts = factsOf.get(kind.dataset);
  if (!facts) continue;
  const made = questionsFor(kind, facts);
  perKind.set(kind.key, made.questions);
  rejected.push(...made.rejected);
  console.log(`${kind.key}: ${made.questions.length} questions, ${made.rejected.length} left out`);
}

const set = chooseSet(perKind);
const topics = new Set(set.map((question) => question.topic));
console.log(`${set.length} questions in the set, from ${topics.size} topics`);
if (topics.size < 5) console.warn("Fewer than five topics: some datasets are missing. Run again.");

const rejectedList = rejected.map((r) => `- ${r.kind}: ${r.subject} ${r.reason}`).join("\n");
await writeFile(new URL("wikidata-rejected.md", server), `# Left out\n\n${rejectedList || "Nothing"}\n`);

if (mode === "sample") {
  const sample = chooseSample(set);
  await writeFile(new URL("wikidata-sample.md", server), `${toMarkdown(sample, "Sample of the Wikidata questions for practice")}\n`);
  console.log(`${sample.length} questions for Laurel to look at: server/wikidata-sample.md`);
} else {
  const file = "0013_wikidata_practice_questions.sql";
  const existing = await readdir(new URL("migrations/", server));
  if (existing.includes(file)) console.log(`${file} is replaced`);
  const heading =
    "-- Practice questions made from Wikidata (CC0) by scripts/wikidata-questions.ts: places to tap, things to put in order and numbers to guess.\n" +
    "-- Nothing here is written by AI. Each has an explanation and a link to the Wikidata page of what it is about.";
  await writeFile(new URL(`migrations/${file}`, server), toSql(set, heading));
  await writeFile(new URL("wikidata-set.md", server), `${toMarkdown(set, "The Wikidata questions for practice")}\n`);
  console.log(`${set.length} questions in migrations/${file}, listed in server/wikidata-set.md`);
}
