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
  /** Set for a tap-the-place question. Then `answer` is the place and there are no wrong answers. */
  place?: PlaceAnswer;
  /** Set for a put-in-order question. Then `answer` is the items in order and there are no wrong answers. */
  order?: OrderAnswer;
}

/** A place on the map and how close a tap may be. */
export interface PlaceAnswer {
  name: string;
  latitude: number;
  longitude: number;
  toleranceKm: number;
}

/** Items in the right order, and the words in the article that settle where each one goes. */
export interface OrderAnswer {
  items: string[];
  quotes: string[];
}

/** The most the checker's spot may be from the writer's for the two to count as the same place. */
export const SAME_PLACE_KM = 25;

type Point = { latitude: number; longitude: number };

/** Straight-line distance over the Earth's surface, in kilometres. */
export function distanceKm(a: Point, b: Point): number {
  const radians = Math.PI / 180;
  const dLat = (b.latitude - a.latitude) * radians;
  const dLon = (b.longitude - a.longitude) * radians;
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(a.latitude * radians) * Math.cos(b.latitude * radians) * Math.sin(dLon / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** The farthest a tap may ever be from the middle of a place. */
const MAX_TOLERANCE_KM = 2500;

/** Makes sure that a tap anywhere in the place is right, however far the checker says it reaches. */
export function reaching(place: PlaceAnswer, reachKm: number): PlaceAnswer {
  if (!Number.isFinite(reachKm)) return place;
  return { ...place, toleranceKm: Math.min(Math.max(place.toleranceKm, Math.ceil(reachKm)), MAX_TOLERANCE_KM) };
}

/** What the app is sent for a tap-the-place question. */
export function placeContent({ name, latitude, longitude, toleranceKm }: PlaceAnswer) {
  return { placeName: name, latitude, longitude, toleranceKm };
}

/** What the app is sent for a put-in-order question: the items in the right order. */
export function orderContent({ items }: OrderAnswer) {
  return { items };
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
  const problem = candidate.number
    ? numberProblem(candidate, candidate.number)
    : candidate.place
      ? placeProblem(candidate, candidate.place)
      : candidate.order
        ? orderProblem(candidate, candidate.order)
        : choiceProblem(candidate);
  if (problem) return problem;
  if (pointsAtSomethingUnnamed(candidate.prompt)) return "points to something it doesn't name";
  const text = normalize(article.text);
  const quotes = candidate.order ? candidate.order.quotes : [candidate.quote];
  if (quotes.some((words) => normalize(words).length < 15 || !text.includes(normalize(words)))) {
    return "quotes words that are not in the article";
  }
  if (candidate.place && !normalize(candidate.quote).includes(normalize(candidate.place.name))) {
    return "quotes words without the place";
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

/** What is wrong with a guess-the-number question, whatever its source. */
export function numberProblem(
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

/** What is wrong with a tap-the-place question, whatever its source. */
export function placeProblem(candidate: Candidate, place: PlaceAnswer): string | null {
  const { name, latitude, longitude, toleranceKm } = place;
  if (normalize(name) === "" || name.length > 60) return "has a bad place name";
  if (![latitude, longitude, toleranceKm].every(Number.isFinite)) return "needs numbers for the place";
  if (Math.abs(latitude) > 90 || Math.abs(longitude) > 180) return "has a place that is not on Earth";
  if (toleranceKm < 10 || toleranceKm > MAX_TOLERANCE_KM) return "has a bad tolerance";
  if (candidate.prompt.trim() === "" || candidate.prompt.length > 200) return "has a bad length";
  if (candidate.explanation.length < 40 || candidate.explanation.length > 600) {
    return "has an explanation of a bad length";
  }
  // The player is told which place to tap, so the prompt has to name it.
  if (!` ${normalize(candidate.prompt)} `.includes(` ${normalize(name)} `)) return "doesn't name the place";
  return null;
}

const ORDER_WORDS =
  /\b(first|last|oldest|newest|earliest|latest|smallest|biggest|largest|shortest|longest|tallest|lowest|highest)\b/i;

/** What is wrong with a put-in-order question, whatever its source. */
export function orderProblem(candidate: Candidate, { items, quotes }: OrderAnswer): string | null {
  const normalized = items.map(normalize);
  if (items.length < 3 || items.length > 5) return "needs three to five items";
  if (normalized.some((item) => item === "")) return "has an empty item";
  if (new Set(normalized).size !== items.length) return "repeats an item";
  if (items.some((item) => item.length > 60)) return "has an item that is too long";
  if (quotes.length !== items.length) return "needs a quote for each item";
  if (candidate.prompt.trim() === "" || candidate.prompt.length > 200) return "has a bad length";
  if (candidate.explanation.length < 40 || candidate.explanation.length > 600) {
    return "has an explanation of a bad length";
  }
  if (!ORDER_WORDS.test(candidate.prompt)) return "doesn't say how to order";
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

const THIS_THING =
  /\b(this|these) (period|era|age|epoch|century|decade|city|town|country|region|war|battle|empire|dynasty|kingdom)s?\b/iu;
const THE_THING = /\bthe (period|era|war|battle|empire|dynasty)\b/iu;

/**
 * Whether the question says "this period", "this city" or "the war" without naming it. The AI
 * checker has the article, so it knows what is meant. Players don't. Only catches the plain cases,
 * because a good question that is rejected has already been paid for.
 */
function pointsAtSomethingUnnamed(prompt: string): boolean {
  // "the war" is fine when the question names something, such as a capitalised word or a year.
  const named = /\p{L}\s+\p{Lu}|\p{N}/u.test(prompt);
  return THIS_THING.test(prompt) || (!named && THE_THING.test(prompt));
}

/** Ignores differences in case, spacing and punctuation. */
function normalize(text: string): string {
  return text
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
}
