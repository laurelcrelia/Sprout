import { type Candidate, numberContent, orderContent, placeContent } from "./candidate.ts";
import type { Quiz } from "./claude.ts";
import type { Article } from "./wikipedia.ts";

export interface Rejection {
  prompt: string;
  reason: string;
}

/** Everything question writing reads from and saves to the database. */
export class Store {
  private readonly db: D1Database;

  constructor(db: D1Database) {
    this.db = db;
  }

  async today(): Promise<{ questions: number; spentUsd: number }> {
    const row = await this.db
      .prepare(
        `SELECT coalesce(sum(kept), 0) AS questions, coalesce(sum(cost_usd), 0) AS spentUsd
         FROM generation_runs WHERE started_at >= strftime('%Y-%m-%d', 'now')`,
      )
      .first<{ questions: number; spentUsd: number }>();
    return row!;
  }

  async questionsPerTopic(): Promise<Map<string, number>> {
    const { results } = await this.db
      .prepare("SELECT topic, count(*) AS count FROM questions GROUP BY topic")
      .all<{ topic: string; count: number }>();
    return new Map(results.map((row) => [row.topic, row.count]));
  }

  async earlierPrompts(topic: string): Promise<string[]> {
    const { results } = await this.db
      .prepare("SELECT prompt FROM questions WHERE topic = ? ORDER BY created_at DESC LIMIT 200")
      .bind(topic)
      .all<{ prompt: string }>();
    return results.map((row) => row.prompt);
  }

  async addArticles(topic: string, titles: string[]): Promise<void> {
    await this.db
      .prepare("INSERT OR IGNORE INTO articles (topic, title) SELECT ?, value FROM json_each(?)")
      .bind(topic, JSON.stringify(titles))
      .run();
  }

  async randomUnusedArticle(topic: string): Promise<string | null> {
    return this.db
      .prepare("SELECT title FROM articles WHERE topic = ? AND used_at IS NULL ORDER BY random() LIMIT 1")
      .bind(topic)
      .first<string>("title");
  }

  async markUsed(title: string): Promise<void> {
    await this.db
      .prepare("UPDATE articles SET used_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now') WHERE title = ?")
      .bind(title)
      .run();
  }

  async startRun(topic: string, maxCostUsd: number): Promise<number> {
    const id = await this.db
      .prepare("INSERT INTO generation_runs (topic, cost_usd) VALUES (?, ?) RETURNING id")
      .bind(topic, maxCostUsd)
      .first<number>("id");
    return id!;
  }

  async finishRun(
    id: number,
    run: { article: string | null; outcome: string; kept: number; rejected: Rejection[]; costUsd: number },
  ): Promise<void> {
    await this.db
      .prepare(
        `UPDATE generation_runs
         SET article = ?, outcome = ?, kept = ?, rejected = ?, cost_usd = ? WHERE id = ?`,
      )
      .bind(run.article, run.outcome, run.kept, JSON.stringify(run.rejected), run.costUsd, id)
      .run();
  }

  async saveQuestions(
    runId: number,
    topic: string,
    article: Article,
    questions: { candidate: Candidate; quiz: Quiz }[],
  ): Promise<void> {
    if (questions.length === 0) return;
    const insert = this.db.prepare(
      `INSERT INTO questions
         (id, type, topic, prompt, content, explanation, source_title, source_url, run_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    );
    await this.db.batch(
      questions.map(({ candidate, quiz }) =>
        insert.bind(
          crypto.randomUUID(),
          candidate.number
            ? "number_guess"
            : candidate.place
              ? "map_tap"
              : candidate.order
                ? "put_in_order"
                : "multiple_choice",
          topic,
          quiz.prompt,
          JSON.stringify(
            candidate.number
              ? numberContent(candidate.number)
              : candidate.place
                ? placeContent(candidate.place)
                : candidate.order
                  ? orderContent(candidate.order)
                  : { choices: quiz.choices, answerIndex: quiz.choices!.indexOf(candidate.answer) },
          ),
          candidate.explanation,
          `${article.title}, Wikipedia`,
          article.url,
          runId,
        ),
      ),
    );
  }
}
