import { latestQuestion } from "./questions.ts";

export default {
  async fetch(request, env): Promise<Response> {
    const { pathname } = new URL(request.url);
    if (pathname !== "/v1/questions/latest") return problem(404, "Not found");
    if (request.method !== "GET") return problem(405, "Method not allowed", { Allow: "GET" });

    const question = await latestQuestion(env.DB);
    return question ? json(question) : problem(404, "No questions yet");
  },
} satisfies ExportedHandler<Env>;

function json(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store", ...headers } });
}

function problem(status: number, error: string, headers?: Record<string, string>): Response {
  return json({ error }, status, headers);
}
