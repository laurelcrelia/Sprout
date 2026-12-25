interface Env {
  /** A secret, so it isn't in wrangler.jsonc. Without it, no questions are written. */
  ANTHROPIC_API_KEY?: string;
}
