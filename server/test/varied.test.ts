import assert from "node:assert/strict";
import { test } from "node:test";
import { type Built, chooseSample, chooseSet, levelFor, questionsFor, toSql } from "../src/varied/build.ts";
import { datasets, kinds } from "../src/varied/kinds.ts";
import { parseFacts, sparql } from "../src/varied/wikidata.ts";
import { everything, factsFor } from "./varied-facts.ts";

test("every kind has several wordings, and every kind makes questions", () => {
  const made = everything();
  for (const kind of kinds) {
    assert.ok(kind.wordings.length >= 3, `${kind.key} needs at least three wordings`);
    assert.ok(made.get(kind.key)!.length > 0, `${kind.key} made no questions`);
    assert.ok(datasets.some((dataset) => dataset.id === kind.dataset));
  }
  assert.ok(kinds.length >= 10, "no kind may be more than a tenth, so there have to be at least ten");
  const prompts = [...made.values()].flat().map((question) => question.prompt);
  assert.equal(new Set(prompts).size, prompts.length, "practice questions need prompts of their own");
  const used = new Set([...made.values()].flat().map((question) => question.prompt.replace(/\d+/g, "")));
  assert.ok(used.size > kinds.length * 2, "the wordings are really used");
});

test("a set is balanced, varied, and has at most two questions about one thing", () => {
  const set = chooseSet(everything());
  assert.ok(set.length > 100);
  const count = (key: (question: Built) => string) => {
    const counts = new Map<string, number>();
    for (const question of set) counts.set(key(question), (counts.get(key(question)) ?? 0) + 1);
    return counts;
  };
  for (const [kind, n] of count((question) => question.kind)) {
    assert.ok(n <= set.length * 0.1, `${kind} has ${n} of ${set.length}`);
  }
  const types = [...count((question) => question.type).values()];
  assert.equal(types.length, 3);
  assert.ok(Math.max(...types) <= Math.min(...types) * 1.25 + 1, `types: ${types}`);
  assert.ok(count((question) => question.topic).size >= 5);
  const subjects = new Map<string, number>();
  for (const question of set) for (const id of question.subjects) subjects.set(id, (subjects.get(id) ?? 0) + 1);
  assert.ok(Math.max(...subjects.values()) <= 2);
  assert.ok(new Set(set.map((question) => question.level)).size === 3, "all levels");
});

test("things to put in order are far enough apart, and in the right order", () => {
  for (const kind of kinds.filter((kind) => kind.type === "order")) {
    const dataset = datasets.find((d) => d.id === kind.dataset)!;
    const facts = factsFor(dataset);
    for (const question of questionsFor(kind, facts).questions) {
      const items = (question.content as { items: string[] }).items;
      const years = items.map((item) => facts.find((fact) => fact.label === item)!.value);
      assert.deepEqual(years, [...years].sort((a, b) => a - b));
      for (let i = 1; i < years.length; i++) {
        assert.ok(years[i]! - years[i - 1]! >= (kind as { gap: number }).gap, `${kind.key}: ${years}`);
      }
      assert.ok(items.length >= 3 && items.length <= 5);
      // The question lists the same things, in another order than the answer's.
      for (const item of items) assert.ok(question.prompt.includes(item));
    }
  }
});

test("an explanation adds something and a source can be opened", () => {
  for (const question of [...everything().values()].flat()) {
    assert.ok(question.explanation.length >= 40);
    assert.match(question.sourceUrl, /^https:\/\/www\.wikidata\.org\/wiki\/Q\d+$/);
    assert.ok(question.sourceTitle.startsWith("Wikidata: "));
    assert.ok(question.explanation !== question.prompt);
  }
});

test("leaves out a thing with nothing to explain it with, a year near the middle and a place too big", () => {
  const city = kinds.find((kind) => kind.key === "city-on-map")!;
  const [fact] = factsFor(datasets.find((d) => d.id === "cities")!, 1);
  const bare = questionsFor(city, [{ ...fact!, description: "" }]);
  assert.equal(bare.questions.length, 0);
  assert.match(bare.rejected[0]!.reason, /description/);

  const country = kinds.find((kind) => kind.key === "country-on-map")!;
  const huge = questionsFor(country, [{ ...fact!, area: 17_000_000 }]);
  assert.equal(huge.questions.length, 0);
  assert.equal(questionsFor(country, [{ ...fact!, area: 30_000 }]).questions.length, 1);

  const film = kinds.find((kind) => kind.key === "film-year")!;
  // Off the slider, whichever of the two is tried.
  assert.equal(questionsFor(film, [{ ...fact!, value: 1850 }]).questions.length, 0);
  // At the middle of the first slider, where it starts, so the second is used.
  const [middle] = questionsFor(film, [{ ...fact!, value: 1972 }]).questions;
  assert.equal((middle!.content as { min: number }).min, 1910);
  assert.equal(questionsFor(film, [{ ...fact!, value: 1990 }]).questions.length, 1);
});

test("the best known are easy", () => {
  assert.equal(levelFor(200), "easy");
  assert.equal(levelFor(100), "medium");
  assert.equal(levelFor(60), "hard");
});

test("a sample has every type and many kinds", () => {
  const sample = chooseSample(chooseSet(everything()));
  assert.equal(sample.length, 30);
  assert.equal(new Set(sample.map((question) => question.type)).size, 3);
  assert.ok(new Set(sample.map((question) => question.kind)).size >= 20);
});

test("reads what Wikidata sends", () => {
  const books = datasets.find((d) => d.id === "books")!;
  const row = (id: string, label: string, value: string, extra: Record<string, string> = {}) => ({
    item: { value: `http://www.wikidata.org/entity/${id}` },
    itemLabel: { value: label },
    itemDescription: { value: "novel" },
    links: { value: "90" },
    value: { value },
    ...Object.fromEntries(Object.entries(extra).map(([k, v]) => [k, { value: v }])),
  });
  const facts = parseFacts(books, {
    results: {
      bindings: [
        row("Q1", "Dune", "1965-08-01T00:00:00Z", { extraLabel: "Frank Herbert" }),
        row("Q1", "Dune again", "1965-08-01T00:00:00Z"),
        row("Q2", "Q2", "1900-01-01T00:00:00Z"),
        row("Q3", "Odyssey", "-0700-01-01T00:00:00Z"),
      ],
    },
  });
  assert.deepEqual(
    facts.map((fact) => [fact.id, fact.label, fact.value, fact.extra]),
    [
      ["Q1", "Dune", 1965, "Frank Herbert"],
      ["Q3", "Odyssey", -700, undefined],
    ],
  );
  const places = datasets.find((d) => d.id === "cities")!;
  const [city] = parseFacts(places, { results: { bindings: [row("Q90", "Paris", "Point(2.35 48.85)")] } });
  assert.equal(city!.latitude, 48.85);
  assert.equal(city!.longitude, 2.35);
});

test("asks Wikidata only for well-known, referenced, single facts", () => {
  for (const dataset of datasets) {
    const query = sparql(dataset, 100);
    assert.match(query, /wikibase:sitelinks \?links \. FILTER\(\?links >= 60\)/);
    assert.match(query, /prov:wasDerivedFrom/);
    assert.match(query, /FILTER NOT EXISTS \{ \?item p:/);
    assert.match(query, /DeprecatedRank/);
    if (dataset.valueType === "year") assert.match(query, /timePrecision \?precision \. FILTER\(\?precision >= 9\)/);
  }
});

test("writes SQL that keeps every quote", () => {
  const [question] = everything().get("film-year")!;
  const sql = toSql([{ ...question!, explanation: "It's the film that wasn't." }], "-- heading");
  assert.match(sql, /'It''s the film that wasn''t\.'/);
});
