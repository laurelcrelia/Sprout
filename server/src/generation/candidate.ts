import type { Article } from "./wikipedia.ts";

/** A question that hasn't passed the checks yet. */
export interface Candidate {
  prompt: string;
  answer: string;
  wrongAnswers: string[];
  explanation: string;
  /** The words in the article that prove the answer. */
  quote: string;
}

/** What is wrong with a candidate that can be found without AI, or `null`. */
export function findProblem(candidate: Candidate, article: Article): string | null {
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
  const quote = normalize(candidate.quote);
  if (quote.length < 15 || !normalize(article.text).includes(quote)) {
    return "quotes words that are not in the article";
  }
  return null;
}

/** Ignores differences in case, spacing and punctuation. */
function normalize(text: string): string {
  return text
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
}
