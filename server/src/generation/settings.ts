export const settings = {
  model: "claude-haiku-5-5",
  questionsPerDay: 10,
  /** About $0.90 a month at the very most. */
  dailySpendLimitUsd: 0.03,
  candidatesPerArticle: 3,
  /** Keeps a day's questions varied. */
  keptPerArticle: 2,
  /** From 1 (dull) to 5 (you'd tell a friend). Questions rated lower are rejected. */
  minInterest: 4,
};

export type Settings = typeof settings;

/** The most one run can cost with the limits in claude.ts. A run only starts if this much is left. */
export const MAX_RUN_COST_USD = 0.012;

/** Each topic takes its articles from one of Wikipedia's lists of its most important subjects. */
export const topics = [
  { id: "history", articleList: "Wikipedia:Vital articles/Level 4/History" },
  { id: "geography", articleList: "Wikipedia:Vital articles/Level 4/Geography" },
  { id: "culture", articleList: "Wikipedia:Vital articles/Level 4/Arts" },
  { id: "everyday life", articleList: "Wikipedia:Vital articles/Level 4/Everyday life" },
];
