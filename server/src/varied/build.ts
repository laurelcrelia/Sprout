import {
  type Candidate,
  type NumberAnswer,
  type PlaceAnswer,
  numberContent,
  numberProblem,
  orderContent,
  orderProblem,
  placeContent,
  placeProblem,
} from "../generation/candidate.ts";
import { type Fact, type Kind, type Level, type MapKind, type NumberKind, type OrderKind, yearText } from "./kinds.ts";

/** A question ready for practice. */
export interface Built {
  kind: string;
  type: "map_tap" | "number_guess" | "put_in_order";
  topic: string;
  level: Level;
  prompt: string;
  content: unknown;
  explanation: string;
  sourceTitle: string;
  sourceUrl: string;
  /** Wikidata numbers of what the question is about. */
  subjects: string[];
}

export interface Rejected {
  kind: string;
  subject: string;
  reason: string;
}

export const wikidataPage = (id: string) => `https://www.wikidata.org/wiki/${id}`;

/** The best known are easy. */
export function levelFor(languages: number): Level {
  return languages >= 120 ? "easy" : languages >= 85 ? "medium" : "hard";
}

const hardest = (levels: Level[]): Level =>
  (["hard", "medium", "easy"] as const).find((level) => levels.includes(level))!;

/** The same number for the same text, so that the same facts always make the same questions. */
export function hash(text: string): number {
  let h = 2166136261;
  for (const char of text) h = Math.imul(h ^ char.codePointAt(0)!, 16777619) >>> 0;
  return h;
}

/** A random generator that gives the same numbers for the same seed. */
function random(seed: string): () => number {
  let state = hash(seed) || 1;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function shuffled<T>(items: T[], seed: string): T[] {
  const next = random(seed);
  const copy = [...items];
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(next() * (i + 1));
    [copy[i], copy[j]] = [copy[j]!, copy[i]!];
  }
  return copy;
}

const sentence = (text: string) => (/[.!?]$/.test(text) ? text : `${text}.`);
const about = (fact: Fact) => (fact.description ? `${fact.label} (${fact.description})` : fact.label);
const coordinates = ({ latitude = 0, longitude = 0 }: Fact) =>
  `${Math.abs(latitude).toFixed(1)}° ${latitude < 0 ? "S" : "N"}, ${Math.abs(longitude).toFixed(1)}° ${longitude < 0 ? "W" : "E"}`;

/** Questions of one kind, one for each fact that passes every check, and what was left out. */
export function questionsFor(kind: Kind, facts: Fact[]): { questions: Built[]; rejected: Rejected[] } {
  const questions: Built[] = [];
  const rejected: Rejected[] = [];
  const known = facts.filter((fact) => fact.description.length >= 8);
  for (const fact of facts) {
    if (known.includes(fact)) continue;
    rejected.push({ kind: kind.key, subject: fact.label, reason: "has no description to explain with" });
  }
  if (kind.type === "order") {
    for (const group of orderGroups(kind, known)) {
      const result = orderQuestion(kind, group);
      if ("reason" in result) rejected.push({ kind: kind.key, subject: result.subject, reason: result.reason });
      else questions.push(result);
    }
    return { questions, rejected };
  }
  for (const fact of known) {
    const result = kind.type === "map" ? mapQuestion(kind, fact) : numberQuestion(kind, fact);
    if ("reason" in result) rejected.push({ kind: kind.key, subject: fact.label, reason: result.reason });
    else questions.push(result);
  }
  return { questions, rejected };
}

type Outcome = Built | { subject: string; reason: string };
const wording = <T>(options: T[], fact: Fact): T => options[hash(fact.id) % options.length]!;

function candidate(prompt: string, explanation: string, extra: Partial<Candidate>): Candidate {
  return { prompt, answer: "", wrongAnswers: [], explanation, quote: "", ...extra };
}

function mapQuestion(kind: MapKind, fact: Fact): Outcome {
  const subject = fact.label;
  const toleranceKm = kind.tolerance(fact);
  if (toleranceKm === null) return { subject, reason: "is too big or has no size to set how close a tap must be" };
  if (fact.latitude === undefined || fact.longitude === undefined) return { subject, reason: "has no place" };
  const place: PlaceAnswer = { name: fact.label, latitude: fact.latitude, longitude: fact.longitude, toleranceKm };
  const prompt = wording(kind.wordings, fact)(fact.label);
  const explanation = `${about(fact)}${fact.extra ? ` is in ${fact.extra}` : " lies"}, at about ${coordinates(fact)}.`;
  const problem = placeProblem(candidate(prompt, explanation, { place }), place);
  if (problem) return { subject, reason: problem };
  return {
    kind: kind.key,
    type: "map_tap",
    topic: kind.topic,
    level: levelFor(fact.languages),
    prompt,
    content: placeContent(place),
    explanation,
    sourceTitle: `Wikidata: ${fact.label}`,
    sourceUrl: wikidataPage(fact.id),
    subjects: [fact.id],
  };
}

function numberQuestion(kind: NumberKind, fact: Fact): Outcome {
  const subject = fact.label;
  const level = levelFor(fact.languages);
  const prompt = wording(kind.wordings, fact)(fact.label, fact.extra ?? "");
  const explanation = `${sentence(about(fact))} ${kind.outcome(fact)}`;
  let problem: string | null = "has no slider that fits";
  for (const [min, max] of kind.ranges) {
    const number: NumberAnswer = { value: fact.value, min, max, tolerance: kind.tolerance[level], unit: kind.unit };
    problem = numberProblem(candidate(prompt, explanation, { number }), number);
    if (problem) continue;
    // The title or the explanation of a close year in the question would give the answer away.
    if (kind.unit === "year" && closeYearIn(prompt, fact.value, number.tolerance)) {
      return { subject, reason: "has a year close to the answer in its question" };
    }
    return {
      kind: kind.key,
      type: "number_guess",
      topic: kind.topic,
      level,
      prompt,
      content: numberContent(number),
      explanation,
      sourceTitle: `Wikidata: ${fact.label}`,
      sourceUrl: wikidataPage(fact.id),
      subjects: [fact.id],
    };
  }
  return { subject, reason: problem! };
}

function closeYearIn(text: string, year: number, tolerance: number): boolean {
  return (text.match(/\d{3,4}/g) ?? []).some((found) => Math.abs(Number(found) - year) <= tolerance);
}

/** Groups of three to five things at least `gap` apart, each thing in one group at most. */
function orderGroups(kind: OrderKind, facts: Fact[]): Fact[][] {
  const pool = shuffled(facts, `${kind.key}:groups`);
  const groups: Fact[][] = [];
  const used = new Set<string>();
  for (const first of pool) {
    if (used.has(first.id)) continue;
    const size = 4 + (hash(first.id) % 2);
    const group = [first];
    for (const next of pool) {
      if (group.length === size) break;
      if (used.has(next.id) || group.includes(next)) continue;
      if (group.every((member) => Math.abs(member.value - next.value) >= kind.gap)) group.push(next);
    }
    if (group.length < 3) continue;
    for (const member of group) used.add(member.id);
    groups.push(group);
  }
  return groups;
}

function orderQuestion(kind: OrderKind, group: Fact[]): Outcome {
  const subject = group.map((fact) => fact.label).join(", ");
  const ordered = [...group].sort((a, b) => a.value - b.value);
  const alphabetical = group.map((fact) => fact.label).sort((a, b) => a.localeCompare(b, "en"));
  const prompt = wording(kind.wordings, ordered[0]!)(alphabetical.join(", "));
  const explanation = `From earliest to latest: ${ordered.map((fact) => `${fact.label} (${yearText(fact.value)})`).join(", ")}.`;
  const items = ordered.map((fact) => fact.label);
  const problem = orderProblem(candidate(prompt, explanation, { order: { items, quotes: items } }), {
    items,
    quotes: items,
  });
  if (problem) return { subject, reason: problem };
  return {
    kind: kind.key,
    type: "put_in_order",
    topic: kind.topic,
    level: hardest(group.map((fact) => levelFor(fact.languages))),
    prompt,
    content: orderContent({ items, quotes: items }),
    explanation,
    sourceTitle: `Wikidata: ${items.join(", ")}`,
    sourceUrl: wikidataPage(ordered[0]!.id),
    subjects: ordered.map((fact) => fact.id),
  };
}

/** The most questions about one thing. */
export const MOST_PER_SUBJECT = 2;
/** No kind of question may be more than about this share of the set. */
export const MOST_PER_KIND = 0.1;
/** The biggest type may have this many times the questions of the smallest. */
export const TYPE_BALANCE = 1.25;

/**
 * Chooses the set from every question that passed: at most two about the same thing,
 * no kind above a tenth, and the three types roughly the same size. Quality comes before number,
 * so nothing is made up to fill a gap: the set only shrinks to what the rules allow.
 */
export function chooseSet(perKind: Map<string, Built[]>): Built[] {
  // Takes turns between the kinds, so that the ones with few questions are not squeezed out.
  const lists = new Map([...perKind].map(([key, list]) => [key, shuffled(list, `${key}:set`)]));
  const uses = new Map<string, number>();
  const chosen = new Map<string, Built[]>([...lists.keys()].map((key) => [key, []]));
  for (let round = 0; ; round++) {
    let any = false;
    for (const [key, list] of lists) {
      const question = list[round];
      if (!question) continue;
      any = true;
      if (question.subjects.some((id) => (uses.get(id) ?? 0) >= MOST_PER_SUBJECT)) continue;
      for (const id of question.subjects) uses.set(id, (uses.get(id) ?? 0) + 1);
      chosen.get(key)!.push(question);
    }
    if (!any) break;
  }

  const size = () => [...chosen.values()].reduce((sum, list) => sum + list.length, 0);
  const typeOf = (key: string) => chosen.get(key)![0]?.type;
  // Trimming one limit can break the other, so go round until both hold.
  for (let changed = true; changed; ) {
    changed = false;
    const mostPerKind = Math.floor(size() * MOST_PER_KIND);
    for (const list of chosen.values()) {
      if (list.length > mostPerKind) {
        list.length = mostPerKind;
        changed = true;
      }
    }
    const totals = new Map<string, number>();
    for (const [key, list] of chosen) {
      const type = typeOf(key);
      if (type) totals.set(type, (totals.get(type) ?? 0) + list.length);
    }
    const mostPerType = Math.floor(Math.min(...totals.values()) * TYPE_BALANCE);
    for (const [type, total] of totals) {
      for (let excess = total - mostPerType; excess > 0; excess--) {
        const biggest = [...chosen].filter(([key]) => typeOf(key) === type).sort((a, b) => b[1].length - a[1].length)[0]!;
        biggest[1].pop();
        changed = true;
      }
    }
  }
  return [...chosen.values()].flat();
}

/** About `count` questions for Laurel to look at first: every type, and as many kinds as possible. */
export function chooseSample(set: Built[], count = 30): Built[] {
  const byKind = new Map<string, Built[]>();
  for (const question of set) byKind.set(question.kind, [...(byKind.get(question.kind) ?? []), question]);
  const perType = Math.ceil(count / 3);
  const taken: Built[] = [];
  for (const type of ["map_tap", "number_guess", "put_in_order"] as const) {
    const lists = [...byKind.values()].filter((list) => list[0]!.type === type);
    for (let round = 0; taken.filter((q) => q.type === type).length < perType; round++) {
      const before = taken.length;
      for (const list of lists) {
        if (taken.filter((q) => q.type === type).length < perType && list[round]) taken.push(list[round]!);
      }
      if (taken.length === before) break;
    }
  }
  return taken.slice(0, count);
}

const quote = (text: string) => `'${text.replaceAll("'", "''")}'`;

/** The migration that adds questions to practice. */
export function toSql(questions: Built[], heading: string): string {
  const rows = questions.map(
    (q) =>
      `INSERT OR IGNORE INTO practice_questions (topic, prompt, content, level, type, explanation, source_title, source_url)\n` +
      `VALUES (${[q.topic, q.prompt, JSON.stringify(q.content), q.level, q.type, q.explanation, q.sourceTitle, q.sourceUrl].map(quote).join(", ")});`,
  );
  return `${heading}\n${rows.join("\n")}\n`;
}

/** What Laurel reads: every question with its answer, and counts of what the set is made of. */
export function toMarkdown(questions: Built[], title: string): string {
  const count = (key: (q: Built) => string) => {
    const counts = new Map<string, number>();
    for (const q of questions) counts.set(key(q), (counts.get(key(q)) ?? 0) + 1);
    return [...counts].sort().map(([name, n]) => `${name} ${n}`).join(", ");
  };
  const answer = (q: Built): string => {
    const content = q.content as Record<string, any>;
    if (q.type === "map_tap") return `${content.placeName}, within ${content.toleranceKm} km of ${content.latitude}, ${content.longitude}`;
    if (q.type === "number_guess") {
      const unit = content.unit === "year" ? "" : ` ${content.unit}`;
      return `${content.answer}${unit}, within ${content.tolerance} (slider ${content.min} to ${content.max})`;
    }
    return (content.items as string[]).join(" → ");
  };
  return [
    `# ${title}`,
    `${questions.length} questions.`,
    `Types: ${count((q) => q.type)}.`,
    `Topics: ${count((q) => q.topic)}.`,
    `Levels: ${count((q) => q.level)}.`,
    `Kinds: ${count((q) => q.kind)}.`,
    ...questions.map(
      (q, i) =>
        `## ${i + 1}. ${q.prompt}\n\n${q.type}, ${q.topic}, ${q.level}, ${q.kind}\n\nAnswer: ${answer(q)}\n\n${q.explanation}\n\nSource: [${q.sourceTitle}](${q.sourceUrl})`,
    ),
  ].join("\n\n");
}
