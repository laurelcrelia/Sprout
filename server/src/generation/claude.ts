import Anthropic, { type AutoParseableOutputFormat } from "@anthropic-ai/sdk";
import { jsonSchemaOutputFormat } from "@anthropic-ai/sdk/helpers/json-schema";
import type { Candidate } from "./candidate.ts";
import type { Article } from "./wikipedia.ts";

/** A candidate as a player would see it. */
export interface Quiz {
  prompt: string;
  choices: string[];
}

export interface Verdict {
  /** The choice the checker picked without being told the answer, or `null` if none or several fit. */
  pickedIndex: number | null;
  clear: boolean;
  worthAsking: boolean;
  suitsAllAges: boolean;
  repeatsEarlierQuestion: boolean;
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
- teach something surprising, memorable or useful about the subject, not a minor detail
- can be understood without having seen the article, so never say "according to the article"
- have exactly one right answer, stated in the article
- have wrong answers of the same kind and similar length as the right one, believable but clearly wrong to someone who knows
- stay true for years, so avoid current office holders, populations, prices and records that are often broken
- each test a different fact
- suit players of all ages, so leave out sexual content and graphic violence

The explanation is two or three short, warm sentences in your own words that tell the story behind the answer. Use only facts from the article. The quote is copied word for word from the article and proves the answer.

If the article can't support the number of questions asked for, write fewer.`;

const CHECKER = `You check quiz questions before they are published. You are given a Wikipedia article, the questions, and questions that were published earlier. For each question:

- picked_index: the choice the article shows to be right, counting from 0. Use null if no choice or more than one choice could be right, or if the article doesn't settle it.
- clear: false if the wording is ambiguous, relies on having seen the article, or gives the answer away.
- worth_asking: false if it is a minor detail that a curious adult wouldn't care to learn, or could stop being true within a few years.
- suits_all_ages: false if it has sexual content, graphic violence or anything a parent wouldn't want a child to read.
- repeats_earlier_question: true if an earlier question, or one before it in this list, tests the same fact.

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
  },
  required: ["questions"],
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
          clear: { type: "boolean" },
          worth_asking: { type: "boolean" },
          suits_all_ages: { type: "boolean" },
          repeats_earlier_question: { type: "boolean" },
        },
        required: [
          "picked_index",
          "clear",
          "worth_asking",
          "suits_all_ages",
          "repeats_earlier_question",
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
    const { questions } = await this.ask(
      WRITER,
      `${inTags(article)}\n\nTopic: ${topic}\nWrite ${count} questions.`,
      candidatesFormat,
      8_000,
    );
    return questions.slice(0, count).map((question) => ({
      prompt: question.prompt,
      answer: question.answer,
      wrongAnswers: question.wrong_answers,
      explanation: question.explanation,
      quote: question.quote,
    }));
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
      clear: verdict.clear,
      worthAsking: verdict.worth_asking,
      suitsAllAges: verdict.suits_all_ages,
      repeatsEarlierQuestion: verdict.repeats_earlier_question,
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
