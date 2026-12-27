import assert from "node:assert/strict";
import { after, beforeEach, test } from "node:test";
import { type Candidate, findProblem, numberContent, numberInWords } from "../src/generation/candidate.ts";
import type { QuestionAI, Quiz, Verdict } from "../src/generation/claude.ts";
import { writeQuestions } from "../src/generation/run.ts";
import { MAX_RUN_COST_USD, settings, topics } from "../src/generation/settings.ts";
import { Store } from "../src/generation/store.ts";
import type { Article, ArticleSource } from "../src/generation/wikipedia.ts";
import { startPlatform } from "./platform.ts";

const platform = await startPlatform();
after(() => platform.dispose());
beforeEach(() => platform.reset());

const article: Article = {
  title: "Honey",
  url: "https://en.wikipedia.org/wiki/Honey",
  text: "Honey is made by bees. Sealed honey can keep for thousands of years without spoiling.",
};

const good: Candidate = {
  prompt: "Which food can keep for thousands of years if it stays sealed?",
  answer: "Honey",
  wrongAnswers: ["Butter", "Bread", "Cheese"],
  explanation: "Sealed honey can last for thousands of years without going bad. Bees make it.",
  quote: "Sealed honey can keep for thousands of years",
};

const numberArticle: Article = {
  ...article,
  text: "Honey is made by bees. A hive can hold 50,000 bees in the summer.",
};

const counted: Candidate = {
  prompt: "About how many bees can live in one hive in summer?",
  answer: "50000 bees",
  wrongAnswers: [],
  explanation: "A busy summer hive can hold around 50,000 bees, nearly all of them workers.",
  quote: "A hive can hold 50,000 bees in the summer",
  number: { value: 50000, min: 0, max: 200000, tolerance: 10000, unit: "bees" },
};

const placeArticle: Article = {
  ...article,
  text: "Cairo is the capital of Egypt. The city sits on the River Nile, close to where the delta begins.",
};

const placed: Candidate = {
  prompt: "Tap Cairo.",
  answer: "Cairo",
  wrongAnswers: [],
  explanation: "Cairo sits on the River Nile, just south of where the river fans out into its delta.",
  quote: "Cairo is the capital of Egypt",
  place: { name: "Cairo", latitude: 30.0444, longitude: 31.2357, toleranceKm: 300 },
};

const orderArticle: Article = {
  ...article,
  text: "The Great Pyramid was finished around 2560 BC. Rome's western empire ended in 476. The printing press reached Europe about 1450. Apollo 11 landed on the Moon in 1969.",
};

const ordered: Candidate = {
  prompt: "Put these in order, earliest first.",
  answer: "Pyramid → Rome → Press → Moon",
  wrongAnswers: [],
  explanation: "The pyramid came first, then Rome's fall, the printing press and finally the Moon landing.",
  quote: "The Great Pyramid was finished around 2560 BC",
  order: {
    items: ["Great Pyramid built", "Fall of Rome in the West", "Printing press in Europe", "First Moon landing"],
    quotes: [
      "The Great Pyramid was finished around 2560 BC",
      "Rome's western empire ended in 476",
      "The printing press reached Europe about 1450",
      "Apollo 11 landed on the Moon in 1969",
    ],
  },
};

const approve: Verdict = {
  pickedIndex: 0,
  pickedNumber: null,
  pickedPlace: null,
  pickedOrder: null,
  clear: true,
  interest: 5,
  inGoodTaste: true,
  repeatsEarlierQuestion: false,
  answerStandsOut: false,
  madeUpChoice: false,
  specialist: false,
};

class FakeArticles implements ArticleSource {
  listed = ["Honey", "Bread", "Tea"];
  found: Article | null = article;
  async titles() {
    return this.listed;
  }
  async article() {
    return this.found;
  }
}

/** Picks the right answer unless told otherwise. */
class FakeAI implements QuestionAI {
  costUsd = 0;
  candidates = [good];
  verdict: Partial<Verdict> = {};
  supported = true;
  earlierPrompts: string[] = [];
  failure: Error | null = null;

  async write() {
    this.costUsd += 0.001;
    if (this.failure) throw this.failure;
    return this.candidates;
  }
  async answerBlind(_: Article, quizzes: Quiz[], earlierPrompts: string[]) {
    this.costUsd += 0.001;
    this.earlierPrompts = earlierPrompts;
    return quizzes.map(({ choices, place, items }) => ({
      ...approve,
      // Any other question has no choices. Its answer is the right one unless told otherwise.
      pickedIndex: choices ? choices.indexOf(good.answer) : null,
      pickedNumber: choices || place || items ? null : counted.number!.value,
      pickedPlace: place ? { latitude: 30.05, longitude: 31.25, reachKm: 20 } : null,
      pickedOrder: items ? ordered.order!.items.map((item) => items.indexOf(item)) : null,
      ...this.verdict,
    }));
  }
  async supports(_: Article, explanations: string[]) {
    this.costUsd += 0.001;
    return explanations.map(() => this.supported);
  }
}

const store = new Store(platform.env.DB);
const run = (ai: QuestionAI, articles: ArticleSource = new FakeArticles()) =>
  writeQuestions({ store, articles, ai, settings });
const rows = async (sql: string): Promise<any[]> => (await platform.env.DB.prepare(sql).all()).results;

test("saves a question that passes every check, with its source", async () => {
  assert.equal(await run(new FakeAI()), "done");
  const [saved] = await rows("SELECT * FROM questions WHERE run_id IS NOT NULL");
  const content = JSON.parse(saved.content);
  assert.equal(content.choices[content.answerIndex], "Honey");
  assert.equal(content.choices.length, 4);
  assert.equal(saved.source_url, article.url);
  assert.equal(saved.type, "multiple_choice");
});

const numberRun = async (change: Partial<Verdict> = {}, candidate: Candidate = counted) => {
  const ai = new FakeAI();
  ai.candidates = [candidate];
  ai.verdict = change;
  const articles = new FakeArticles();
  articles.found = numberArticle;
  await run(ai, articles);
  return rows("SELECT * FROM questions WHERE run_id IS NOT NULL");
};

test("saves a guess-the-number question with its slider and tolerance", async () => {
  const [saved] = await numberRun();
  assert.equal(saved.type, "number_guess");
  assert.deepEqual(JSON.parse(saved.content), {
    unit: "bees",
    answer: 50000,
    min: 0,
    max: 200000,
    tolerance: 10000,
    step: 200,
  });
  assert.equal(saved.source_url, article.url);
});

test("rejects a number question when the checker finds another number, even a close one", async () => {
  assert.equal((await numberRun({ pickedNumber: 20000 })).length, 0);
  assert.equal((await numberRun({ pickedNumber: null })).length, 0);
  assert.equal((await numberRun({ pickedNumber: 50001 })).length, 0);
});

test("rejects a number question that fails the other checks", async () => {
  assert.equal((await numberRun({ clear: false })).length, 0);
  assert.equal((await numberRun({ interest: 1 })).length, 0);
});

const otherRun = async (candidate: Candidate, found: Article, change: Partial<Verdict> = {}) => {
  const ai = new FakeAI();
  ai.candidates = [candidate];
  ai.verdict = change;
  const articles = new FakeArticles();
  articles.found = found;
  await run(ai, articles);
  return rows("SELECT * FROM questions WHERE run_id IS NOT NULL");
};

test("saves a map question with its place and tolerance", async () => {
  const [saved] = await otherRun(placed, placeArticle);
  assert.equal(saved.type, "map_tap");
  assert.deepEqual(JSON.parse(saved.content), {
    placeName: "Cairo",
    latitude: 30.0444,
    longitude: 31.2357,
    toleranceKm: 300,
  });
  assert.equal(saved.source_url, article.url);
});

test("rejects a map question when the checker puts the place somewhere else or finds none", async () => {
  assert.equal((await otherRun(placed, placeArticle, { pickedPlace: { latitude: 31.2, longitude: 29.9, reachKm: 20 } })).length, 0);
  assert.equal((await otherRun(placed, placeArticle, { pickedPlace: null })).length, 0);
});

test("counts a tap anywhere in a big place as right, however far it reaches", async () => {
    const reach = async (reachKm: number) => {
    await platform.env.DB.prepare("DELETE FROM questions WHERE run_id IS NOT NULL").run();
    const pickedPlace = { latitude: 30.05, longitude: 31.25, reachKm };
    const [saved] = await otherRun(placed, placeArticle, { pickedPlace });
    return JSON.parse(saved.content).toleranceKm;
  };
  assert.equal(await reach(599.5), 600);
  assert.equal(await reach(20), 300);
  assert.equal(await reach(9000), 2500);
});

test("saves a put-in-order question with the items in the right order", async () => {
  const [saved] = await otherRun(ordered, orderArticle);
  assert.equal(saved.type, "put_in_order");
  assert.deepEqual(JSON.parse(saved.content), { items: ordered.order!.items });
  assert.equal(saved.source_url, article.url);
});

test("rejects a put-in-order question unless the checker finds exactly the same order", async () => {
  // The items are shuffled, so a fixed answer would sometimes be right. This one never is.
  class SwapsTwo extends FakeAI {
    override async answerBlind(a: Article, quizzes: Quiz[], earlier: string[]) {
      const verdicts = await super.answerBlind(a, quizzes, earlier);
      return verdicts.map((verdict) => {
        const [first, second, ...rest] = verdict.pickedOrder!;
        return { ...verdict, pickedOrder: [second!, first!, ...rest] };
      });
    }
  }
  const ai = new SwapsTwo();
  ai.candidates = [ordered];
  const articles = new FakeArticles();
  articles.found = orderArticle;
  await run(ai, articles);
  assert.equal((await rows("SELECT * FROM questions WHERE run_id IS NOT NULL")).length, 0);

  assert.equal((await otherRun(ordered, orderArticle, { pickedOrder: [0, 1, 2] })).length, 0);
  assert.equal((await otherRun(ordered, orderArticle, { pickedOrder: [0, 1, 2, 9] })).length, 0);
  assert.equal((await otherRun(ordered, orderArticle, { pickedOrder: null })).length, 0);
});

test("shows the checker the items in another order than the right one", async () => {
  const seen: string[][] = [];
  class Spy extends FakeAI {
    override async answerBlind(a: Article, quizzes: Quiz[], earlier: string[]) {
      seen.push(...quizzes.map((quiz) => quiz.items!));
      return super.answerBlind(a, quizzes, earlier);
    }
  }
  for (let i = 0; i < 20; i++) {
    const ai = new Spy();
    ai.candidates = [ordered];
    const articles = new FakeArticles();
    articles.found = orderArticle;
    await run(ai, articles);
    await platform.reset();
  }
  assert.equal(seen.length, 20);
  assert.ok(seen.every((items) => items.join() !== ordered.order!.items.join()));
});

const placeProblems: [string, Partial<Candidate["place"] & object>, Partial<Candidate>][] = [
  ["has a place that is not on Earth", { latitude: 95 }, {}],
  ["has a bad tolerance", { toleranceKm: 5 }, {}],
  ["has a bad tolerance", { toleranceKm: 5000 }, {}],
  ["doesn't name the place", {}, { prompt: "Tap the capital of Egypt." }],
  ["quotes words without the place", {}, { quote: "The city sits on the River Nile" }],
  ["quotes words that are not in the article", {}, { quote: "Cairo is the biggest city in Africa by far" }],
  ["has an explanation of a bad length", {}, { explanation: "Big." }],
];
test("accepts a sound map question", () => {
  assert.equal(findProblem(placed, placeArticle), null);
});
for (const [problem, place, change] of placeProblems) {
  test(`finds a map question that ${problem}`, () => {
    assert.equal(findProblem({ ...placed, ...change, place: { ...placed.place!, ...place } }, placeArticle), problem);
  });
}

const orderProblems: [string, Partial<Candidate["order"] & object>, Partial<Candidate>][] = [
  ["needs three to five items", { items: ["A", "B"], quotes: ["x", "y"] }, {}],
  ["repeats an item", { items: ["Same", "same", "Other"] }, {}],
  ["needs a quote for each item", { quotes: ["Rome's western empire ended in 476"] }, {}],
  ["quotes words that are not in the article", { quotes: ["a", "b", "c", "d"].map((x) => `${x} was made up long ago`) }, {}],
  ["doesn't say how to order", {}, { prompt: "Put these in order." }],
];
test("accepts a sound put-in-order question", () => {
  assert.equal(findProblem(ordered, orderArticle), null);
});
for (const [problem, order, change] of orderProblems) {
  test(`finds a put-in-order question that ${problem}`, () => {
    assert.equal(findProblem({ ...ordered, ...change, order: { ...ordered.order!, ...order } }, orderArticle), problem);
  });
}

test("records what a run kept and cost, and uses the article up", async () => {
  await run(new FakeAI());
  const [saved] = await rows("SELECT * FROM generation_runs");
  assert.equal(saved.kept, 1);
  assert.ok(Math.abs(saved.cost_usd - 0.003) < 1e-9);
  assert.equal((await rows("SELECT * FROM articles WHERE used_at IS NOT NULL")).length, 1);
});

const rejections: [string, Partial<Verdict>][] = [
  ["the checker picks another answer", { pickedIndex: null }],
  ["it is unclear", { clear: false }],
  ["it is dull", { interest: 2 }],
  ["it isn't in good taste", { inGoodTaste: false }],
  ["it repeats an earlier question", { repeatsEarlierQuestion: true }],
  ["its right answer stands out", { answerStandsOut: true }],
  ["a wrong choice is made up", { madeUpChoice: true }],
  ["only a specialist could answer it", { specialist: true }],
];
for (const [reason, verdict] of rejections) {
  test(`rejects a question when ${reason}`, async () => {
    const ai = new FakeAI();
    ai.verdict = verdict;
    assert.equal(await run(ai), "done");
    assert.equal((await rows("SELECT * FROM questions WHERE run_id IS NOT NULL")).length, 0);
    const [saved] = await rows("SELECT * FROM generation_runs");
    assert.equal(JSON.parse(saved.rejected).length, 1);
  });
}

test("rejects a question when the article doesn't support its explanation", async () => {
  const ai = new FakeAI();
  ai.supported = false;
  await run(ai);
  assert.equal((await rows("SELECT * FROM questions WHERE run_id IS NOT NULL")).length, 0);
});

test("keeps only a few questions from one article", async () => {
  const ai = new FakeAI();
  ai.candidates = ["Which food", "Which sweet food", "Which golden food"].map((start) => ({
    ...good,
    prompt: `${start} can keep for thousands of years?`,
  }));
  await run(ai);
  const saved = await rows("SELECT * FROM questions WHERE run_id IS NOT NULL");
  assert.equal(saved.length, settings.keptPerArticle);
});

test("keeps the most interesting questions from an article", async () => {
  const ai = new FakeAI();
  const interest = [3, 5, 3, 4];
  ai.candidates = interest.map((score) => ({ ...good, prompt: `Which food rated ${score} can keep for years?` }));
  const answer = ai.answerBlind.bind(ai);
  ai.answerBlind = async (...args) =>
    (await answer(...args)).map((verdict, index) => ({ ...verdict, interest: interest[index]! }));
  await run(ai);
  const saved = await rows("SELECT prompt FROM questions WHERE run_id IS NOT NULL ORDER BY prompt");
  assert.deepEqual(
    saved.map(({ prompt }) => prompt),
    ["Which food rated 4 can keep for years?", "Which food rated 5 can keep for years?"],
  );
});

test("tells the checker about earlier questions on the topic", async () => {
  await run(new FakeAI());
  const [{ topic }] = await rows("SELECT topic FROM questions WHERE run_id IS NOT NULL");
  // Other topics have more questions now, so the same topic comes up again.
  for (const other of topics.filter(({ id }) => id !== topic)) {
    for (let i = 0; i < 3; i++) {
      await platform.env.DB.prepare(
        `INSERT INTO questions (id, type, topic, prompt, content, explanation, source_title, source_url)
         VALUES (?, 'multiple_choice', ?, 'Other?', '{}', '', '', '')`,
      ).bind(`${other.id}-${i}`, other.id).run();
    }
  }
  const ai = new FakeAI();
  await run(ai);
  assert.deepEqual(ai.earlierPrompts, [good.prompt]);
});

test("never starts a run that could pass the daily spending limit", async () => {
  await platform.env.DB.prepare(
    "INSERT INTO generation_runs (topic, cost_usd) VALUES ('history', ?)",
  ).bind(settings.dailySpendLimitUsd - MAX_RUN_COST_USD + 0.0001).run();
  const ai = new FakeAI();
  assert.equal(await run(ai), "spending limit reached");
  assert.equal(ai.costUsd, 0);
});

test("starts again the next day", async () => {
  await platform.env.DB.prepare(
    "INSERT INTO generation_runs (topic, kept, cost_usd, started_at) VALUES ('history', 99, 9, '2020-01-01T00:00:00.000Z')",
  ).run();
  assert.equal(await run(new FakeAI()), "done");
});

test("keeps saved questions and counts the cost when Claude fails", async () => {
  const ai = new FakeAI();
  ai.failure = new Error("overloaded");
  assert.equal(await run(ai), "failed: overloaded");
  assert.equal((await rows("SELECT * FROM questions")).length, 1);
  const [saved] = await rows("SELECT * FROM generation_runs");
  assert.equal(saved.cost_usd, 0.001);
  assert.equal((await rows("SELECT * FROM articles WHERE used_at IS NOT NULL")).length, 0);
});

test("skips an article that is missing or too short, without paying for it", async () => {
  const articles = new FakeArticles();
  articles.found = null;
  const ai = new FakeAI();
  assert.equal(await run(ai, articles), "article not suitable");
  assert.equal(ai.costUsd, 0);
});

const problems: [string, Partial<Candidate>][] = [
  ["needs three wrong answers", { wrongAnswers: ["Butter", "Bread"] }],
  ["repeats a choice", { wrongAnswers: ["Butter", "honey ", "Bread"] }],
  ["has an empty choice", { wrongAnswers: ["Butter", " ", "Bread"] }],
  ["gives away the answer", { prompt: "How long can honey keep if it stays sealed?" }],
  ["quotes words that are not in the article", { quote: "Honey was invented in 1850 by a baker" }],
  ["has a bad length", { prompt: "?".repeat(201) }],
  [
    "points to something it doesn't name",
    { prompt: "What material is the Cloisters Cross, a crucifix from this period, carved from?" },
  ],
  [
    "points to something it doesn't name",
    { prompt: "In which German city is the famous Shrine of the Three Kings, a reliquary from this period, kept?" },
  ],
  ["points to something it doesn't name", { prompt: "Who won the war that ended in a truce?" }],
  ["has an explanation of a bad length", { explanation: "Because." }],
];
test("accepts questions that name their period or place", () => {
  for (const prompt of [
    "What material is the Cloisters Cross, a Romanesque crucifix, carved from?",
    "Which food kept in the 1800s can still last thousands of years if it stays sealed?",
    "Which food survived the Roman Empire and can keep for thousands of years?",
    "Which food was once used to tell the time of year?",
    "Which food was once called the king of sweets?",
  ]) {
    assert.equal(findProblem({ ...good, prompt }, article), null, prompt);
  }
});
test("accepts an explanation that points back to what the question named", () => {
  const explanation = "Honey was a food and a medicine at the same time, and this city grew rich on it.";
  assert.equal(findProblem({ ...good, explanation }, article), null);
});
test("accepts a sound candidate", () => assert.equal(findProblem(good, article), null));
for (const [problem, change] of problems) {
  test(`finds a candidate that ${problem}`, () => {
    assert.equal(findProblem({ ...good, ...change }, article), problem);
  });
}

const numberProblems: [string, Partial<Candidate["number"] & object>, Partial<Candidate>][] = [
  ["has an answer off the slider", { value: 250000 }, {}],
  ["needs whole numbers", { value: 50000.5 }, {}],
  ["has a bad tolerance", { tolerance: 60000 }, {}],
  ["has a bad tolerance", { tolerance: 0 }, {}],
  ["has a tolerance smaller than a notch of the slider", { min: 0, max: 1_000_000, tolerance: 5 }, {}],
  ["has an answer where the slider starts", { max: 100000 }, {}],
  ["has an answer where the slider starts", { max: 118000 }, {}],
  ["has a year that never was", { value: 0, min: -500, max: 700, tolerance: 50, unit: "year" }, {}],
  ["quotes words without the number", { value: 5000, max: 100000, tolerance: 1000 }, {}],
  ["gives away the answer", {}, { prompt: "Can a hive hold 50000 bees in summer?" }],
  ["quotes words without the number", {}, { quote: "Honey is made by bees. A hive can" }],
  ["has an explanation of a bad length", {}, { explanation: "Lots." }],
];
test("never sends a slider that starts or ends at year 0", () => {
  const years = { value: 1066, min: 0, max: 2000, tolerance: 50, unit: "year" };
  assert.equal(numberContent(years).min, 1);
  assert.equal(numberContent({ ...years, value: -44, min: -500, max: 0 }).max, -1);
  assert.equal(numberContent({ ...years, unit: "bees" }).min, 0);
});
test("tells the checker a number with its unit, and years as BC", () => {
  assert.equal(numberInWords(8849, "metres"), "8849 metres");
  assert.equal(numberInWords(-44, "year"), "44 BC");
  assert.equal(numberInWords(1066, "year"), "1066");
  assert.equal(numberInWords(7, ""), "7");
});
test("accepts a sound number question", () => {
  assert.equal(findProblem(counted, numberArticle), null);
});
for (const [problem, number, change] of numberProblems) {
  test(`finds a number question that ${problem}`, () => {
    const candidate = { ...counted, ...change, number: { ...counted.number!, ...number } };
    assert.equal(findProblem(candidate, numberArticle), problem);
  });
}

test("science and nature is a topic, drawn from its own Wikipedia lists", () => {
  const science = topics.find(({ id }) => id === "science and nature");
  assert.equal(science?.articleLists.length, 3);
  assert.ok(science?.articleLists.every((list) => list.startsWith("Wikipedia:Vital articles/Level 4/")));
});
