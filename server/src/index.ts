import { Claude } from "./generation/claude.ts";
import { writeQuestions } from "./generation/run.ts";
import { settings } from "./generation/settings.ts";
import { Store } from "./generation/store.ts";
import { Wikipedia } from "./generation/wikipedia.ts";
import { latestQuestion } from "./questions.ts";
import { planRounds, roundFor } from "./rounds.ts";

export default {
  async fetch(request, env): Promise<Response> {
    const { pathname } = new URL(request.url);
    const day = pathname.match(/^\/v1\/rounds\/(\d{4}-\d{2}-\d{2})$/)?.[1];
    if (!day && pathname !== "/v1/questions/latest") return problem(404, "Not found");
    if (request.method !== "GET") return problem(405, "Method not allowed", { Allow: "GET" });

    if (day) {
      const round = await roundFor(env.DB, day);
      return round ? json(round) : problem(404, "No round yet");
    }
    // Only the first version of the app uses this.
    const question = await latestQuestion(env.DB);
    return question ? json(question) : problem(404, "No questions yet");
  },

  /** Runs on the schedule in wrangler.jsonc. */
  async scheduled(_controller, env): Promise<void> {
    await planRounds(env.DB);
    if (!env.ANTHROPIC_API_KEY) {
      console.warn("No questions written: ANTHROPIC_API_KEY is not set");
      return;
    }
    const outcome = await writeQuestions({
      store: new Store(env.DB),
      articles: new Wikipedia(),
      ai: new Claude(env.ANTHROPIC_API_KEY, settings.model),
      settings,
    });
    const log = outcome.startsWith("failed") ? console.error : console.log;
    log(`Writing questions: ${outcome}`);
  },
} satisfies ExportedHandler<Env>;

function json(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store", ...headers } });
}

function problem(status: number, error: string, headers?: Record<string, string>): Response {
  return json({ error }, status, headers);
}
