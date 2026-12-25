export const settings = {
  model: "claude-haiku-5-5",
  /** About $0.90 a month at the very most. */
  dailySpendLimitUsd: 0.03,
  candidatesPerArticle: 4,
  /** Only the most interesting are kept, so a day's questions stay varied. */
  keptPerArticle: 2,
  /** From 1 (dull) to 5 (you'd tell a friend). Questions rated lower are rejected. */
  minInterest: 3,
};

export type Settings = typeof settings;

/** The most one run can cost with the limits in claude.ts. A run only starts if this much is left. */
export const MAX_RUN_COST_USD = 0.012;

/** Each topic takes its articles from Wikipedia's lists of its most important subjects. */
export const topics = [
  { id: "history", articleLists: ["Wikipedia:Vital articles/Level 4/History"] },
  { id: "geography", articleLists: ["Wikipedia:Vital articles/Level 4/Geography"] },
  { id: "culture", articleLists: ["Wikipedia:Vital articles/Level 4/Arts"] },
  { id: "everyday life", articleLists: ["Wikipedia:Vital articles/Level 4/Everyday life"] },
  {
    id: "science and nature",
    articleLists: [
      "Wikipedia:Vital articles/Level 4/Biological and health sciences",
      "Wikipedia:Vital articles/Level 4/Physical sciences",
      "Wikipedia:Vital articles/Level 4/Technology",
    ],
  },
];
