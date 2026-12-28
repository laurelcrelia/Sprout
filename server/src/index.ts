import { Claude } from "./generation/claude.ts";
import { writeQuestions } from "./generation/run.ts";
import { settings } from "./generation/settings.ts";
import { Store } from "./generation/store.ts";
import { Wikipedia } from "./generation/wikipedia.ts";
import { LEVELS, collectPracticeQuestions, practiceQuestions, practiceTopics } from "./practice.ts";
import { withinLimit } from "./limits.ts";
import { latestQuestion } from "./questions.ts";
import { REASONS, saveReport } from "./reports.ts";
import { planRounds, roundDays, roundFor } from "./rounds.ts";

export default {
  async fetch(request, env): Promise<Response> {
    const { pathname, searchParams } = new URL(request.url);
    const limit = pathname === "/v1/reports" ? env.REPORT_LIMIT : env.REQUEST_LIMIT;
    if (!(await withinLimit(limit, request))) return problem(429, "Too many requests", { "Retry-After": "60" });
    const day = pathname.match(/^\/v1\/rounds\/(\d{4}-\d{2}-\d{2})$/)?.[1];
    const others = ["/v1/rounds", "/v1/practice", "/v1/practice/topics", "/v1/questions/latest"];
    if (pathname === "/v1/reports") {
      if (request.method !== "POST") return problem(405, "Method not allowed", { Allow: "POST" });
      const body = (await request.json().catch(() => null)) as { questionId?: unknown; reason?: unknown } | null;
      if (typeof body?.questionId !== "string" || typeof body.reason !== "string" || !REASONS.includes(body.reason)) {
        return problem(400, "Send questionId and a reason of wrong or unclear");
      }
      return (await saveReport(env.DB, body.questionId, body.reason))
        ? json({}, 201)
        : problem(404, "No such question");
    }
    if (!day && !others.includes(pathname)) return problem(404, "Not found");
    if (request.method !== "GET") return problem(405, "Method not allowed", { Allow: "GET" });

    if (day) {
      // Versions of the app that send no types get multiple choice only.
      const types = searchParams.get("types");
      const round = await roundFor(env.DB, day, types === null ? undefined : types.split(","));
      return round ? json(round) : problem(404, "No round yet");
    }
    if (pathname === "/v1/rounds") {
      // The player's own day, because it may already be tomorrow where they are.
      const through = searchParams.get("through") ?? "";
      if (!/^\d{4}-\d{2}-\d{2}$/.test(through)) return problem(400, "Add ?through=YYYY-MM-DD");
      return json({ days: await roundDays(env.DB, through) });
    }
    if (pathname === "/v1/practice/topics") return json({ topics: await practiceTopics(env.DB) });
    if (pathname === "/v1/practice") {
      // Older versions of the app send no topics and get a mix of everything.
      const topics = (searchParams.get("topics") ?? "").split(",").filter(Boolean);
      // Older versions of the app send no level and get a mix of all levels.
      const level = searchParams.get("level") ?? undefined;
      if (level !== undefined && !LEVELS.includes(level)) return problem(400, "Level is easy, medium or hard");
      // Older versions of the app send nothing here, and may get questions they have already had.
      const exclude = (searchParams.get("exclude") ?? "")
        .split(",")
        .map((id) => id.replace(/^practice-/, ""))
        .filter((id) => /^\d{1,9}$/.test(id))
        .map(Number);
      // Versions of the app that send no types get multiple choice only.
      const types = searchParams.get("types");
      const questions = await practiceQuestions(
        env.DB,
        topics,
        level,
        exclude,
        types === null ? undefined : types.split(","),
      );
      return questions.length > 0 ? json({ questions }) : problem(404, "No practice questions yet");
    }
    // Only the first version of the app uses this.
    const question = await latestQuestion(env.DB);
    return question ? json(question) : problem(404, "No questions yet");
  },

  /** Runs on the schedule in wrangler.jsonc. */
  async scheduled(_controller, env): Promise<void> {
    const roundsReady = await planRounds(env.DB);
    try {
      await collectPracticeQuestions(env.DB);
    } catch (error) {
      // The saved ones still work, and the next hour tries again.
      console.error("No practice questions collected:", error);
    }
    if (roundsReady) {
      console.log("No questions written: tomorrow's round is ready");
      return;
    }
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
    await planRounds(env.DB); // So the new questions don't wait another hour.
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
