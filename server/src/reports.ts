export const REASONS = ["wrong", "unclear"];

/** Saves a player's report. Returns false if there is no such question. */
export async function saveReport(db: D1Database, questionId: string, reason: string): Promise<boolean> {
  const { meta } = await db
    .prepare("INSERT INTO question_reports (question_id, reason) SELECT id, ? FROM questions WHERE id = ?")
    .bind(reason, questionId)
    .run();
  return meta.changes > 0;
}
