import { type Candidate, SAME_PLACE_KM, distanceKm, findProblem, reaching } from "./candidate.ts";
import type { QuestionAI, Quiz, Verdict } from "./claude.ts";
import { MAX_RUN_COST_USD, type Settings, topics } from "./settings.ts";
import type { Rejection, Store } from "./store.ts";
import type { Article, ArticleSource } from "./wikipedia.ts";

interface Tools {
  store: Store;
  articles: ArticleSource;
  ai: QuestionAI;
  settings: Settings;
}

export type Outcome =
  | "spending limit reached"
  | "article not suitable"
  | "done"
  | `failed: ${string}`;

/** Writes questions from one article, checks them and saves the good ones. */
export async function writeQuestions({ store, articles, ai, settings }: Tools): Promise<Outcome> {
  const today = await store.today();
  if (today.spentUsd + MAX_RUN_COST_USD > settings.dailySpendLimitUsd) {
    return "spending limit reached";
  }

  const topic = await topicWithFewestQuestions(store);
  const runId = await store.startRun(topic.id, MAX_RUN_COST_USD);
  let title: string | null = null;
  let kept = 0;
  const rejected: Rejection[] = [];
  let outcome: Outcome;

  try {
    title = await pickArticle(store, articles, topic);
    const article = await articles.article(title);
    if (article) {
      const good = await writeAndCheck(article, topic.id, { store, ai, settings }, rejected);
      await store.saveQuestions(runId, topic.id, article, good);
      kept = good.length;
      outcome = "done";
    } else {
      outcome = "article not suitable";
    }
    await store.markUsed(title);
  } catch (error) {
    // The article stays unused, so it can be tried again another time.
    outcome = `failed: ${error instanceof Error ? error.message : String(error)}`;
  }

  await store.finishRun(runId, { article: title, outcome, kept, rejected, costUsd: ai.costUsd });
  return outcome;
}

async function topicWithFewestQuestions(store: Store) {
  const counts = await store.questionsPerTopic();
  const count = (topic: (typeof topics)[number]) => counts.get(topic.id) ?? 0;
  return topics.reduce((fewest, topic) => (count(topic) < count(fewest) ? topic : fewest));
}

async function pickArticle(
  store: Store,
  articles: ArticleSource,
  topic: (typeof topics)[number],
): Promise<string> {
  const saved = await store.randomUnusedArticle(topic.id);
  if (saved) return saved;
  for (const list of topic.articleLists) {
    await store.addArticles(topic.id, await articles.titles(list));
  }
  const added = await store.randomUnusedArticle(topic.id);
  if (!added) throw new Error(`Every article about ${topic.id} has been used`);
  return added;
}

async function writeAndCheck(
  article: Article,
  topic: string,
  { store, ai, settings }: Omit<Tools, "articles">,
  rejected: Rejection[],
): Promise<{ candidate: Candidate; quiz: Quiz }[]> {
  const written = await ai.write(article, topic, settings.candidatesPerArticle);
  const drafts = written.flatMap((candidate) => {
    const problem = findProblem(candidate, article);
    if (problem) rejected.push({ prompt: candidate.prompt, reason: problem });
    return problem ? [] : [{ candidate, quiz: toQuiz(candidate) }];
  });
  if (drafts.length === 0) return [];

  const verdicts = await ai.answerBlind(
    article,
    drafts.map((draft) => draft.quiz),
    await store.earlierPrompts(topic),
  );
  const answered = drafts
    .map((draft, index) => ({ ...draft, verdict: verdicts[index]! }))
    .filter((draft) => {
      const reason = rejectionReason(draft, draft.verdict, settings.minInterest);
      if (reason) rejected.push({ prompt: draft.candidate.prompt, reason });
      return !reason;
    })
    .map((draft) => {
      const { place } = draft.candidate;
      const { pickedPlace } = draft.verdict;
      if (!place || !pickedPlace) return draft;
      return { ...draft, candidate: { ...draft.candidate, place: reaching(place, pickedPlace.reachKm) } };
    })
    .sort((a, b) => b.verdict.interest - a.verdict.interest);
  if (answered.length === 0) return [];

  const supported = await ai.supports(
    article,
    answered.map(({ candidate }) => `${candidate.prompt} ${candidate.answer}. ${candidate.explanation}`),
  );
  const good = answered.filter((draft, index) => {
    if (!supported[index]) {
      rejected.push({
        prompt: draft.candidate.prompt,
        reason: "has an explanation the article doesn't support",
      });
    }
    return supported[index];
  });
  for (const extra of good.slice(settings.keptPerArticle)) {
    rejected.push({ prompt: extra.candidate.prompt, reason: "is less interesting than others from this article" });
  }
  return good.slice(0, settings.keptPerArticle);
}

function rejectionReason(
  { candidate, quiz }: { candidate: Candidate; quiz: Quiz },
  verdict: Verdict,
  minInterest: number,
): string | null {
  if (candidate.number) {
    // Players may be a little off, but the checker has the article and must find the same number.
    if (verdict.pickedNumber !== candidate.number.value) {
      return "the checker didn't reach the same answer";
    }
  } else if (candidate.place) {
    // The checker must put the place where the writer did, not just somewhere within a tap's tolerance.
    const { pickedPlace } = verdict;
    if (!pickedPlace || !Number.isFinite(pickedPlace.latitude) || !Number.isFinite(pickedPlace.longitude)) {
      return "the checker didn't reach the same answer";
    }
    if (distanceKm(pickedPlace, candidate.place) > SAME_PLACE_KM) {
      return "the checker put the place somewhere else";
    }
  } else if (candidate.order) {
    // Every item must be in exactly the same place.
    const picked = verdict.pickedOrder?.map((index) => quiz.items?.[index]);
    if (
      !picked ||
      picked.length !== candidate.order.items.length ||
      picked.some((item, index) => item !== candidate.order!.items[index])
    ) {
      return "the checker didn't reach the same order";
    }
  } else if (
    verdict.pickedIndex === null ||
    quiz.choices?.[verdict.pickedIndex] !== candidate.answer
  ) {
    return "the checker didn't reach the same answer";
  }
  if (!verdict.clear) return "is unclear";
  if (!verdict.inGoodTaste) return "isn't in good taste";
  if (verdict.repeatsEarlierQuestion) return "repeats an earlier question";
  if (verdict.answerStandsOut) return "has a right answer that stands out";
  if (verdict.madeUpChoice) return "has a wrong choice that is made up";
  if (verdict.specialist) return "is only for specialists";
  if (verdict.interest < minInterest) return `isn't interesting enough (${verdict.interest} of 5)`;
  return null;
}

/** Puts the answer in a random place among the choices. */
function toQuiz(candidate: Candidate): Quiz {
  if (candidate.number) {
    const { min, max, unit } = candidate.number;
    return { prompt: candidate.prompt, slider: { min, max, unit } };
  }
  if (candidate.place) return { prompt: candidate.prompt, place: candidate.place.name };
  if (candidate.order) {
    // Never shown in the right order, or the checker would only have to read it back.
    const items = [...candidate.order.items];
    do {
      for (let i = items.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [items[i], items[j]] = [items[j]!, items[i]!];
      }
    } while (items.every((item, index) => item === candidate.order!.items[index]));
    return { prompt: candidate.prompt, items };
  }
  const choices = [...candidate.wrongAnswers];
  choices.splice(Math.floor(Math.random() * (choices.length + 1)), 0, candidate.answer);
  return { prompt: candidate.prompt, choices };
}
