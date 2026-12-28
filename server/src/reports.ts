export const REASONS = ["wrong", "unclear"];

/**
 * Saves a player's report. Returns false if there is no such question.
 * Practice questions are reported as `practice-<number>`. Only those with a source of their own can be,
 * not the ones from Open Trivia Database.
 */
export async function saveReport(db: D1Database, questionId: string, reason: string): Promise<boolean> {
  const practice = questionId.match(/^practice-(\d{1,9})$/)?.[1];
  const { meta } = practice
    ? await db
        .prepare(
          `INSERT INTO question_reports (practice_question_id, reason)
           SELECT id, ? FROM practice_questions WHERE id = ? AND source_url IS NOT NULL`,
        )
        .bind(reason, Number(practice))
        .run()
    : await db
        .prepare("INSERT INTO question_reports (question_id, reason) SELECT id, ? FROM questions WHERE id = ?")
        .bind(reason, questionId)
        .run();
  return meta.changes > 0;
}
