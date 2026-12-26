import type { Article } from "./wikipedia.ts";

/** A question that hasn't passed the checks yet. */
export interface Candidate {
  prompt: string;
  answer: string;
  wrongAnswers: string[];
  explanation: string;
  /** The words in the article that prove the answer. */
  quote: string;
  /** Set for a guess-the-number question. Then `answer` is the number in words and there are no wrong answers. */
  number?: NumberAnswer;
}

/** A whole number the player slides to, and what counts as close enough. */
export interface NumberAnswer {
  value: number;
  /** The ends of the slider. */
  min: number;
  max: number;
  tolerance: number;
  /** What it counts, such as "metres", or "year" for years. Empty if it counts nothing. */
  unit: string;
}

/** The number as the checker reads it, such as "8849 metres" or "44 BC". */
export function numberInWords(value: number, unit: string): string {
  if (unit === "year") return value < 0 ? `${-value} BC` : String(value);
  return unit ? `${value} ${unit}` : String(value);
}

/** What the app is sent for a guess-the-number question. */
export function numberContent({ value, min, max, tolerance, unit }: NumberAnswer) {
  const step = sliderStep(min, max);
  // There was no year 0, so a slider can't start or end there.
  if (unit === "year") {
    min ||= 1;
    max ||= -1;
  }
  return { ...(unit ? { unit } : {}), answer: value, min, max, tolerance, step };
}

/** The biggest of 1, 2, 5, 10, 20, 50... that gives the slider at least 1,000 notches. */
function sliderStep(min: number, max: number): number {
  const target = (max - min) / 1000;
  if (target < 1) return 1;
  const power = 10 ** Math.floor(Math.log10(target));
  return [5, 2, 1].map((n) => n * power).find((step) => step <= target)!;
}

/** What is wrong with a candidate that can be found without AI, or `null`. */
export function findProblem(candidate: Candidate, article: Article): string | null {
  const problem = candidate.number ? numberProblem(candidate, candidate.number) : choiceProblem(candidate);
  if (problem) return problem;
  if (pointsAtSomethingUnnamed(candidate)) return "points to something it doesn't name";
  const quote = normalize(candidate.quote);
  if (quote.length < 15 || !normalize(article.text).includes(quote)) {
    return "quotes words that are not in the article";
  }
  if (candidate.number) {
    const digits = String(Math.abs(candidate.number.value));
    const numbers: string[] = candidate.quote.replace(/(\d),(?=\d{3})/g, "$1").match(/\d+/g) ?? [];
    if (!numbers.includes(digits)) {
      return "quotes words without the number";
    }
  }
  return null;
}

function numberProblem(
  candidate: Candidate,
  { value, min, max, tolerance, unit }: NumberAnswer,
): string | null {
  if (![value, min, max, tolerance].every(Number.isSafeInteger)) return "needs whole numbers";
  if (min > value || value > max) return "has an answer off the slider";
  if (unit === "year" && value === 0) return "has a year that never was";
  if (tolerance < 1 || tolerance * 10 > max - min) return "has a bad tolerance";
  if (tolerance < sliderStep(min, max)) return "has a tolerance smaller than a notch of the slider";
  // The slider starts in the middle, which must not be a right answer.
  if (Math.abs(value - (min + max) / 2) <= tolerance) return "has an answer where the slider starts";
  if (candidate.prompt.trim() === "" || candidate.prompt.length > 200) return "has a bad length";
  if (candidate.explanation.length < 40 || candidate.explanation.length > 600) {
    return "has an explanation of a bad length";
  }
  if (` ${normalize(candidate.prompt)} `.includes(` ${Math.abs(value)} `)) return "gives away the answer";
  return null;
}

function choiceProblem(candidate: Candidate): string | null {
  const choices = [candidate.answer, ...candidate.wrongAnswers].map(normalize);
  if (choices.length !== 4) return "needs three wrong answers";
  if (choices.some((choice) => choice === "")) return "has an empty choice";
  if (new Set(choices).size !== choices.length) return "repeats a choice";
  if (candidate.prompt.trim() === "" || candidate.prompt.length > 200) return "has a bad length";
  if ([candidate.answer, ...candidate.wrongAnswers].some((choice) => choice.length > 80)) {
    return "has a choice that is too long";
  }
  if (candidate.explanation.length < 40 || candidate.explanation.length > 600) {
    return "has an explanation of a bad length";
  }
  if (` ${normalize(candidate.prompt)} `.includes(` ${choices[0]} `)) return "gives away the answer";
  return null;
}

const THINGS =
  "period|era|age|epoch|time|century|decade|city|town|country|nation|region|area|place|war|battle|conflict|empire|dynasty|kingdom|movement|style|culture|civilization|man|woman|ruler|king|queen|leader|event";
const THIS_THING = new RegExp(`\\b(this|these|such a|the same) (${THINGS})s?\\b`, "iu");
const THE_THING = new RegExp(`\\bthe (${THINGS})s?\\b`, "iu");

/**
 * Whether the question or its explanation says "this period", "this city" or "the war" without
 * naming it. The AI checker has the article, so it knows what is meant. Players don't.
 */
function pointsAtSomethingUnnamed({ prompt, explanation }: Candidate): boolean {
  if (THIS_THING.test(prompt) || THIS_THING.test(explanation)) return true;
  // "the war" is fine when the question names something, such as a capitalised word or a year.
  const named = /\p{L}\s+\p{Lu}|\p{N}/u.test(prompt);
  return !named && THE_THING.test(prompt);
}

/** Ignores differences in case, spacing and punctuation. */
function normalize(text: string): string {
  return text
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
}
