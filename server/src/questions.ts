/** A question as the app receives it. The app decides how to show it from `type`. */
export interface Question {
  id: string;
  type: string;
  topic: string;
  prompt: string;
  content: unknown;
  explanation: string;
  source: { title: string; url: string };
}

export interface QuestionRow {
  id: string;
  type: string;
  topic: string;
  prompt: string;
  content: string;
  explanation: string;
  source_title: string;
  source_url: string;
}

export async function latestQuestion(db: D1Database): Promise<Question | null> {
  const row = await db
    .prepare(
      `SELECT id, type, topic, prompt, content, explanation, source_title, source_url
       FROM questions ORDER BY created_at DESC, id LIMIT 1`,
    )
    .first<QuestionRow>();
  return row && toQuestion(row);
}

export function toQuestion(row: QuestionRow): Question {
  return {
    id: row.id,
    type: row.type,
    topic: row.topic,
    prompt: row.prompt,
    content: JSON.parse(row.content),
    explanation: row.explanation,
    source: { title: row.source_title, url: row.source_url },
  };
}
