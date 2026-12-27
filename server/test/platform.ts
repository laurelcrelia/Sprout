import { readdir, readFile } from "node:fs/promises";
import { getPlatformProxy } from "wrangler";

export const serverFolder = new URL("..", import.meta.url);

/** A real local database that lives only as long as the tests. */
export async function startPlatform() {
  const { env, dispose } = await getPlatformProxy<{ DB: any }>({
    configPath: new URL("wrangler.jsonc", serverFolder).pathname,
    persist: false,
  });

  /** Goes back to what the migrations create. */
  async function reset() {
    for (const table of ["question_reports", "practice_questions", "practice_topics", "practice_collection", "round_questions", "questions", "articles", "generation_runs"]) {
      await env.DB.prepare(`DROP TABLE IF EXISTS ${table}`).run();
    }
    const folder = new URL("migrations/", serverFolder);
    for (const file of (await readdir(folder)).sort()) {
      const sql = (await readFile(new URL(file, folder), "utf8")).replace(/^\s*--.*$/gm, "");
      for (const statement of sql.split(/;\s*$/m).filter((part) => part.trim())) {
        await env.DB.prepare(statement).run();
      }
    }
  }

  return { env, dispose, reset };
}
