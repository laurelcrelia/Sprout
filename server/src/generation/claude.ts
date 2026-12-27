import Anthropic, { type AutoParseableOutputFormat } from "@anthropic-ai/sdk";
import { jsonSchemaOutputFormat } from "@anthropic-ai/sdk/helpers/json-schema";
import { type Candidate, numberInWords } from "./candidate.ts";
import type { Article } from "./wikipedia.ts";

/** A candidate as a player would see it. */
export interface Quiz {
  prompt: string;
  /** For a multiple-choice question. */
  choices?: string[];
  /** For a guess-the-number question: the ends of the slider and what the number counts. */
  slider?: { min: number; max: number; unit: string };
  /** For a tap-the-place question: the place the player is asked to tap. */
  place?: string;
  /** For a put-in-order question: the items in a random order. */
  items?: string[];
}

export interface Verdict {
  /** The choice the checker picked without being told the answer, or `null` if none or several fit. */
  pickedIndex: number | null;
  /** For a guess-the-number question: the checker's own answer, or `null` if the article doesn't settle it. */
  pickedNumber: number | null;
  /**
   * For a tap-the-place question: where the checker puts the middle of the place and how far it reaches from there,
   * or `null` if the article doesn't settle it.
   */
  pickedPlace: { latitude: number; longitude: number; reachKm: number } | null;
  /** For a put-in-order question: the item numbers (from 0) in the right order, or `null` if the article doesn't settle it. */
  pickedOrder: number[] | null;
  clear: boolean;
  /** From 1 (dull) to 5 (you'd tell a friend). */
  interest: number;
  inGoodTaste: boolean;
  repeatsEarlierQuestion: boolean;
  /** For a multiple-choice question: the right choice differs from the wrong ones in a way that gives it away. */
  answerStandsOut: boolean;
  /** For a multiple-choice question: a wrong choice is a name or term that doesn't exist. */
  madeUpChoice: boolean;
  /** Only someone who studies the subject could answer it. */
  specialist: boolean;
}

export interface QuestionAI {
  readonly costUsd: number;
  write(article: Article, topic: string, count: number): Promise<Candidate[]>;
  /** One verdict for each quiz, in the same order. */
  answerBlind(article: Article, quizzes: Quiz[], earlierPrompts: string[]): Promise<Verdict[]>;
  /** Whether the article supports each explanation, in the same order. */
  supports(article: Article, explanations: string[]): Promise<boolean[]>;
}

/** US dollars for a million tokens, from https://platform.claude.com/docs/en/about-claude/pricing */
const prices: Record<string, { input: number; output: number }> = {
  "claude-haiku-5-5": { input: 0.1, output: 0.5 },
  "claude-sonnet-5-6": { input: 2, output: 10 },
};

const WRITER = `You write multiple-choice questions for Sprout, a friendly general knowledge app for curious adults. You are given a Wikipedia article.

Write questions that:
- teach something people would enjoy telling a friend: a surprising origin, a striking comparison, a turning point, a strange but true detail
- make sense to someone who has never studied the subject, so avoid academic terms, scholars' definitions, lists of dates and rules that differ from place to place
- can be understood without having seen the article, so never say "according to the article"
- name what they are about: never say "this period", "this era", "this city" or "the war" for something the question doesn't name, because the player hasn't read the article. Write "Romanesque art" or "Cologne" in full, in the explanation too
- have exactly one right answer, stated in the article
- have wrong answers of the same kind and similar length as the right one, believable but clearly wrong to someone who knows. They must be real names, places or things, never invented ones, and the right answer must not share word parts with the question or look different from the others in any way
- stay true for years, so avoid current office holders, populations, prices and records that are often broken
- each test a different fact
- are for adults: any subject is fine, but nothing sexually explicit or gory

The explanation is two or three short, warm sentences in your own words that tell the story behind the answer, with a concrete detail that isn't in the question. Use only facts from the article. The quote is copied word for word from the article and proves the answer.

You may also write at most one guess-the-number question, in "number_questions", when the article gives a striking number that will not change: a year, a height, a length, a count. The player slides to a number and is right if close enough. For it:
- the answer is a whole number the article states, and the quote contains it
- the prompt asks for it without saying it, such as "In what year ...?" or "How tall is ...?"
- unit is "year" for years (use negative numbers for BC), otherwise the plural unit such as "metres", or an empty string if it counts nothing
- min and max are the ends of the slider: a range that makes sense for the question without hinting at the answer, with the answer well inside it but not near the middle, where the slider starts
- tolerance is how far off a guess may be and still be right: about a twentieth of the range, so that careful guessing is rewarded and one lucky slide is not
You may also write at most one tap-the-place question, in "place_questions", when the article gives a place that is easy to find on a world map: a city, a country, a mountain, a river, a landmark. For it:
- the prompt names the place, such as "Tap Cairo." or "Where is Mount Everest? Tap it."; never put coordinates in it
- the quote is copied from the article and contains the place's name
- latitude and longitude are in degrees, as exact as you can be for the middle of the place
- tolerance_km is how far from the middle a tap may be and still be right. A tap anywhere in the place must be right, so it reaches the farthest part: about 100 for a city, 200 for a small country such as Belgium, 600 for a long one such as Finland, up to 2500 for a huge one

You may also write at most one put-in-order question, in "order_questions", when the article gives three to five events, objects or things whose order it states: dates, sizes, steps. For it:
- the prompt says how to order, such as "Put these in order, earliest first."
- items are short (at most 60 characters), different from each other, and listed in the right order. The app shuffles them
- quotes has one quote for each item, in the same order, each copied from the article. Together they settle the order
- never put the dates or numbers that give the order in the items

Number, place and order questions count towards the number of questions asked for.

If the article can't support the number of questions asked for, write fewer.`;

const CHECKER = `You check quiz questions before they are published. You are given a Wikipedia article, the questions, and questions that were published earlier. For each question:

- picked_index: for a multiple-choice question, the choice the article shows to be right, counting from 0. Use null if no choice or more than one choice could be right, or if the article doesn't settle it. Always null for a guess-the-number question.
- picked_number: for a guess-the-number question (it has a "slider"), the whole number the article gives as the answer, or null if the article doesn't settle it. Give the exact number, and a negative one for a year BC. Always null for a multiple-choice question.
- picked_place: for a tap-the-place question (it has a "place"), where the middle of that place is, in degrees, and reach_km, how far the farthest part of its mainland is from that middle. Use null if the article doesn't settle which place is meant. Always null for other questions.
- picked_order: for a put-in-order question (it has "items"), the item numbers, counting from 0, in the right order as the article shows. Use null if the article doesn't settle the order. Always null for other questions.
- clear: false if the wording is ambiguous, relies on having seen the article, points to something it doesn't name (such as "this period", "this city" or "the war", where only the article says which), or gives the answer away, for example when the right choice looks like a word in the question.
- interest: how much a curious adult with no background in the subject would enjoy learning the answer. Most questions deserve 2 or 3.
  5: they would tell a friend tonight. Example: which food can keep for thousands of years?
  4: a memorable fact about something most people have heard of.
  3: fine, but soon forgotten.
  2: only of interest to people who study the subject. Example: what was an academic field called before?
  1: dull, or likely to change or differ from place to place. Example: what is the minimum age to enter a casino?
- in_good_taste: the players are adults, so subjects such as gambling, alcohol, drugs and war are fine. False only if it is sexually explicit, gory or demeaning.
- repeats_earlier_question: true if an earlier question, or one before it in this list, has the same answer for the same reason. Sharing only a subject is not a repeat.
- answer_stands_out: for a multiple-choice question, true if the right choice can be spotted without knowing the subject, for example because it alone shares word parts with the question (such as "dam" and "Amstel" for "What does the name Amsterdam mean?"), or is much longer, more specific or in a different style than the others. Always false for other questions.
- made_up_choice: for a multiple-choice question, true if any wrong choice is a name, place, term or title that doesn't really exist. Wrong choices must be real things that are wrong here. Always false for other questions.
- specialist: true if only someone who studies the subject could answer it, for example an obscure name, term or date that most curious adults have never met and can't work out.

Be strict. A rejected question costs nothing, but a wrong one misleads people.`;

const FACT_CHECKER = `You check facts before they are published. You are given a Wikipedia article and numbered explanations. For each one, say whether the article supports every fact in it. If any part is missing from the article or contradicts it, supported is false.`;

const candidatesFormat = jsonSchemaOutputFormat({
  type: "object",
  properties: {
    questions: {
      type: "array",
      items: {
        type: "object",
        properties: {
          quote: { type: "string" },
          prompt: { type: "string", description: "The question, at most 150 characters" },
          answer: { type: "string", description: "At most 60 characters" },
          wrong_answers: {
            type: "array",
            items: { type: "string" },
            description: "Exactly three",
          },
          explanation: { type: "string", description: "At most 350 characters" },
        },
        required: ["quote", "prompt", "answer", "wrong_answers", "explanation"],
        additionalProperties: false,
      },
    },
    place_questions: {
      type: "array",
      description: "At most one",
      items: {
        type: "object",
        properties: {
          quote: { type: "string" },
          prompt: { type: "string", description: "The question, at most 150 characters" },
          place: { type: "string", description: "At most 60 characters" },
          latitude: { type: "number" },
          longitude: { type: "number" },
          tolerance_km: { type: "number" },
          explanation: { type: "string", description: "At most 350 characters" },
        },
        required: ["quote", "prompt", "place", "latitude", "longitude", "tolerance_km", "explanation"],
        additionalProperties: false,
      },
    },
    order_questions: {
      type: "array",
      description: "At most one",
      items: {
        type: "object",
        properties: {
          quotes: { type: "array", items: { type: "string" }, description: "One for each item" },
          prompt: { type: "string", description: "The question, at most 150 characters" },
          items: { type: "array", items: { type: "string" }, description: "Three to five, in the right order" },
          explanation: { type: "string", description: "At most 350 characters" },
        },
        required: ["quotes", "prompt", "items", "explanation"],
        additionalProperties: false,
      },
    },
    number_questions: {
      type: "array",
      description: "At most one",
      items: {
        type: "object",
        properties: {
          quote: { type: "string" },
          prompt: { type: "string", description: "The question, at most 150 characters" },
          answer: { type: "integer" },
          unit: { type: "string" },
          min: { type: "integer" },
          max: { type: "integer" },
          tolerance: { type: "integer" },
          explanation: { type: "string", description: "At most 350 characters" },
        },
        required: ["quote", "prompt", "answer", "unit", "min", "max", "tolerance", "explanation"],
        additionalProperties: false,
      },
    },
  },
  required: ["questions", "number_questions", "place_questions", "order_questions"],
  additionalProperties: false,
});

const verdictsFormat = jsonSchemaOutputFormat({
  type: "object",
  properties: {
    verdicts: {
      type: "array",
      description: "One for each question, in the same order",
      items: {
        type: "object",
        properties: {
          picked_index: { anyOf: [{ type: "integer" }, { type: "null" }] },
          picked_number: { anyOf: [{ type: "integer" }, { type: "null" }] },
          picked_place: {
            anyOf: [
              {
                type: "object",
                properties: {
                  latitude: { type: "number" },
                  longitude: { type: "number" },
                  reach_km: { type: "number" },
                },
                required: ["latitude", "longitude", "reach_km"],
                additionalProperties: false,
              },
              { type: "null" },
            ],
          },
          picked_order: { anyOf: [{ type: "array", items: { type: "integer" } }, { type: "null" }] },
          clear: { type: "boolean" },
          interest: { type: "integer", enum: [1, 2, 3, 4, 5] },
          in_good_taste: { type: "boolean" },
          repeats_earlier_question: { type: "boolean" },
          answer_stands_out: { type: "boolean" },
          made_up_choice: { type: "boolean" },
          specialist: { type: "boolean" },
        },
        required: [
          "picked_index",
          "picked_number",
          "picked_place",
          "picked_order",
          "clear",
          "interest",
          "in_good_taste",
          "repeats_earlier_question",
          "answer_stands_out",
          "made_up_choice",
          "specialist",
        ],
        additionalProperties: false,
      },
    },
  },
  required: ["verdicts"],
  additionalProperties: false,
});

const supportFormat = jsonSchemaOutputFormat({
  type: "object",
  properties: {
    explanations: {
      type: "array",
      description: "One for each explanation, in the same order",
      items: {
        type: "object",
        properties: { supported: { type: "boolean" } },
        required: ["supported"],
        additionalProperties: false,
      },
    },
  },
  required: ["explanations"],
  additionalProperties: false,
});

export class Claude implements QuestionAI {
  costUsd = 0;
  private readonly client: Anthropic;
  private readonly model: string;
  private readonly price: { input: number; output: number };

  constructor(apiKey: string, model: string) {
    const price = prices[model];
    if (!price) throw new Error(`Add the price of ${model}, or spending can't be limited`);
    this.client = new Anthropic({ apiKey, timeout: 120_000 });
    this.model = model;
    this.price = price;
  }

  async write(article: Article, topic: string, count: number): Promise<Candidate[]> {
    const { questions, number_questions, place_questions, order_questions } = await this.ask(
      WRITER,
      `${inTags(article)}\n\nTopic: ${topic}\nWrite ${count} questions.`,
      candidatesFormat,
      8_000,
    );
    const numbers = number_questions.slice(0, 1).map((question) => ({
      prompt: question.prompt,
      answer: numberInWords(question.answer, question.unit.trim()),
      wrongAnswers: [],
      explanation: question.explanation,
      quote: question.quote,
      number: {
        value: question.answer,
        min: question.min,
        max: question.max,
        tolerance: question.tolerance,
        unit: question.unit.trim(),
      },
    }));
    const places = place_questions.slice(0, 1).map((question) => ({
      prompt: question.prompt,
      answer: question.place,
      wrongAnswers: [],
      explanation: question.explanation,
      quote: question.quote,
      place: {
        name: question.place,
        latitude: question.latitude,
        longitude: question.longitude,
        toleranceKm: question.tolerance_km,
      },
    }));
    const orders = order_questions.slice(0, 1).map((question) => ({
      prompt: question.prompt,
      answer: question.items.join(" → "),
      wrongAnswers: [],
      explanation: question.explanation,
      quote: question.quotes[0] ?? "",
      order: { items: question.items, quotes: question.quotes },
    }));
    const others = [...numbers, ...places, ...orders];
    const choices = questions.slice(0, Math.max(0, count - others.length)).map((question) => ({
      prompt: question.prompt,
      answer: question.answer,
      wrongAnswers: question.wrong_answers,
      explanation: question.explanation,
      quote: question.quote,
    }));
    return [...choices, ...others].slice(0, count);
  }

  async answerBlind(article: Article, quizzes: Quiz[], earlierPrompts: string[]): Promise<Verdict[]> {
    const { verdicts } = await this.ask(
      CHECKER,
      `${inTags(article)}\n\n<earlier_questions>\n${earlierPrompts.join("\n")}\n</earlier_questions>\n\n` +
        `<questions>\n${JSON.stringify(quizzes, null, 1)}\n</questions>`,
      verdictsFormat,
      4_000,
    );
    return sameLength(verdicts, quizzes).map((verdict) => ({
      pickedIndex: verdict.picked_index,
      pickedNumber: verdict.picked_number,
      pickedPlace: verdict.picked_place && {
        latitude: verdict.picked_place.latitude,
        longitude: verdict.picked_place.longitude,
        reachKm: verdict.picked_place.reach_km,
      },
      pickedOrder: verdict.picked_order,
      clear: verdict.clear,
      interest: verdict.interest,
      inGoodTaste: verdict.in_good_taste,
      repeatsEarlierQuestion: verdict.repeats_earlier_question,
      answerStandsOut: verdict.answer_stands_out,
      madeUpChoice: verdict.made_up_choice,
      specialist: verdict.specialist,
    }));
  }

  async supports(article: Article, explanations: string[]): Promise<boolean[]> {
    const result = await this.ask(
      FACT_CHECKER,
      `${inTags(article)}\n\n${explanations.map((text, index) => `${index + 1}. ${text}`).join("\n")}`,
      supportFormat,
      4_000,
    );
    return sameLength(result.explanations, explanations).map(({ supported }) => supported);
  }

  private async ask<T>(
    system: string,
    content: string,
    format: AutoParseableOutputFormat<T>,
    maxTokens: number,
  ): Promise<T> {
    const response = await this.client.messages.create({
      model: this.model,
      max_tokens: maxTokens,
      system,
      messages: [{ role: "user", content }],
      output_config: { effort: "medium", format },
    });
    // Counted before anything can fail, because a reply that can't be used is still paid for.
    this.costUsd +=
      (response.usage.input_tokens * this.price.input +
        response.usage.output_tokens * this.price.output) /
      1_000_000;
    if (response.stop_reason !== "end_turn") {
      throw new Error(`Claude stopped early: ${response.stop_reason}`);
    }
    const text = response.content.findLast((block) => block.type === "text")?.text;
    if (!text) throw new Error("Claude sent no answer");
    return format.parse(text);
  }
}

function inTags(article: Article): string {
  return `<article title=${JSON.stringify(article.title)}>\n${article.text}\n</article>`;
}

function sameLength<T>(results: T[], inputs: unknown[]): T[] {
  if (results.length !== inputs.length) {
    throw new Error(`Expected ${inputs.length} results from Claude, got ${results.length}`);
  }
  return results;
}
