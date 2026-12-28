/**
 * What the questions for practice are made from: facts in Wikidata (CC0), and the kinds of question
 * that can be made from them. Every kind has several wordings.
 * Nothing here changes over time: no populations, records or office holders.
 */

export type Level = "easy" | "medium" | "hard";

/** A well-known thing with one value for a property, which Wikidata has a reference for. */
export interface Fact {
  /** Its Wikidata number, such as "Q90". */
  id: string;
  label: string;
  /** Wikidata's short description in English, such as "capital and largest city of France". */
  description: string;
  /** In how many languages Wikipedia has an article about it. The more, the better known. */
  languages: number;
  /** A year (negative for BC), or an amount, depending on the data. 0 for a place. */
  value: number;
  latitude?: number;
  longitude?: number;
  /** In square kilometres. */
  area?: number;
  /** A country, author, director or the like, when there is exactly one. */
  extra?: string;
}

/** The facts one question or more are made from, and how to ask Wikidata for them. */
export interface Dataset {
  id: string;
  /** The Wikidata numbers of what the things are an instance of. None means any thing with `extra`. */
  classes: string[];
  /** The property with the value: a point in time, an amount or a place on Earth. */
  property: string;
  valueType: "year" | "quantity" | "point";
  /** A property whose single value is shown, such as the country (P17) or the author (P50). */
  extra?: string;
  extraRequired?: boolean;
  /** Also asks for the area, which sets how close a tap on the map has to be. */
  withArea?: boolean;
}

/** Fewer languages than this, and most curious adults haven't heard of it. */
export const MIN_LANGUAGES = 60;

export const datasets: Dataset[] = [
  { id: "cities", classes: ["Q515", "Q1549591", "Q5119"], property: "P625", valueType: "point", extra: "P17" },
  { id: "islands", classes: ["Q23442"], property: "P625", valueType: "point", extra: "P17", withArea: true },
  { id: "countries", classes: ["Q6256", "Q3624078"], property: "P625", valueType: "point", withArea: true },
  {
    id: "landmarks",
    classes: ["Q570116", "Q4989906", "Q16560", "Q23413", "Q12280"],
    property: "P625",
    valueType: "point",
    extra: "P17",
  },
  { id: "mountains", classes: ["Q8502"], property: "P625", valueType: "point", extra: "P17" },
  { id: "lakes", classes: ["Q23397"], property: "P625", valueType: "point", extra: "P17", withArea: true },
  { id: "volcanoes", classes: ["Q8072"], property: "P625", valueType: "point", extra: "P17" },
  { id: "mountain-heights", classes: ["Q8502"], property: "P2044", valueType: "quantity", extra: "P17" },
  { id: "books", classes: ["Q8261", "Q7725634"], property: "P577", valueType: "year", extra: "P50" },
  { id: "films", classes: ["Q11424"], property: "P577", valueType: "year", extra: "P57" },
  { id: "albums", classes: ["Q482994"], property: "P577", valueType: "year", extra: "P175", extraRequired: true },
  { id: "paintings", classes: ["Q3305213"], property: "P571", valueType: "year", extra: "P170" },
  { id: "elements", classes: ["Q11344"], property: "P575", valueType: "year" },
  { id: "universities", classes: ["Q3918"], property: "P571", valueType: "year", extra: "P17" },
  { id: "people", classes: ["Q5"], property: "P569", valueType: "year" },
  { id: "battles", classes: ["Q178561"], property: "P585", valueType: "year", extra: "P17" },
  { id: "inventions", classes: [], property: "P575", valueType: "year", extra: "P61", extraRequired: true },
];

interface Common {
  key: string;
  dataset: string;
  /** One of the topics practice already has. */
  topic: string;
}

export interface MapKind extends Common {
  type: "map";
  /** How far from the middle a tap may be, or null if the place isn't fit for a question. */
  tolerance: (fact: Fact) => number | null;
  wordings: ((label: string) => string)[];
}

export interface NumberKind extends Common {
  type: "number";
  /** "year", or what the amount counts. */
  unit: string;
  /** Ends of the slider. A later one is tried when the answer is too close to the middle of an earlier one. */
  ranges: [number, number][];
  tolerance: Record<Level, number>;
  /** The question for a thing and, if it has one, its extra. */
  wordings: ((label: string, extra: string) => string)[];
  /** What the explanation says about the answer. */
  outcome: (fact: Fact) => string;
}

export interface OrderKind extends Common {
  type: "order";
  /** How many units of the value (years) the items must be apart, so that the order can't be argued about. */
  gap: number;
  /** The question, with the items in alphabetical order, so that the same words are never used twice. */
  wordings: ((items: string) => string)[];
}

export type Kind = MapKind | NumberKind | OrderKind;

/** A year as people say it. */
export function yearText(year: number): string {
  return year < 0 ? `${-year} BC` : String(year);
}

const by = (extra: string) => (extra ? ` by ${extra}` : "");
const inCountry = (extra: string) => (extra ? ` in ${extra}` : "");
const radiusKm = (area: number) => Math.sqrt(area / Math.PI);
/** A tap anywhere in a place must be right, so it reaches far past the middle. Rounded up to 50 km. */
const reach = (area: number | undefined, least: number, most: number) =>
  area === undefined || area <= 0 ? null : clamp(Math.ceil((radiusKm(area) * 2.2) / 50) * 50, least, most);
const clamp = (n: number, least: number, most: number) => Math.min(Math.max(n, least), most);
/** Places so big that a tap anywhere in them would be right for a quarter of the map aren't asked. */
const BIGGEST_REACH_KM = 1500;
const fixed = (km: number) => () => km;

export const kinds: Kind[] = [
  {
    key: "city-on-map",
    type: "map",
    dataset: "cities",
    topic: "geography",
    tolerance: fixed(100),
    wordings: [
      (l) => `Where is ${l}? Tap it on the map.`,
      (l) => `Tap the city of ${l}.`,
      (l) => `Find ${l} on the map.`,
      (l) => `Put your finger on ${l}.`,
    ],
  },
  {
    key: "island-on-map",
    type: "map",
    dataset: "islands",
    topic: "geography",
    tolerance: (f) => {
      const km = reach(f.area, 100, BIGGEST_REACH_KM + 1);
      return km === null || km > BIGGEST_REACH_KM ? null : km;
    },
    wordings: [
      (l) => `Where is the island of ${l}? Tap it on the map.`,
      (l) => `Find ${l} on the map. It is an island.`,
      (l) => `Tap the island ${l}.`,
    ],
  },
  {
    key: "country-on-map",
    type: "map",
    dataset: "countries",
    topic: "geography",
    tolerance: (f) => {
      const km = reach(f.area, 100, BIGGEST_REACH_KM + 1);
      return km === null || km > BIGGEST_REACH_KM ? null : km;
    },
    wordings: [
      (l) => `Where is ${l}? Tap the country on the map.`,
      (l) => `Find ${l} on the map.`,
      (l) => `Tap the country of ${l}.`,
      (l) => `Can you find ${l} on the map?`,
    ],
  },
  {
    key: "landmark-on-map",
    type: "map",
    dataset: "landmarks",
    topic: "history",
    tolerance: fixed(100),
    wordings: [
      (l) => `Where is ${l}? Tap the place on the map.`,
      (l) => `Find ${l} on the map.`,
      (l) => `Put your finger on ${l}.`,
    ],
  },
  {
    key: "mountain-on-map",
    type: "map",
    dataset: "mountains",
    topic: "geography",
    tolerance: fixed(150),
    wordings: [
      (l) => `Where is the mountain ${l}? Tap it on the map.`,
      (l) => `Find ${l} on the map. It is a mountain.`,
      (l) => `Tap ${l}, the mountain.`,
    ],
  },
  {
    key: "lake-on-map",
    type: "map",
    dataset: "lakes",
    topic: "geography",
    tolerance: (f) => {
      const km = reach(f.area, 100, BIGGEST_REACH_KM + 1);
      return km === null || km > 600 ? null : km;
    },
    wordings: [
      (l) => `Where is ${l}? Tap the lake on the map.`,
      (l) => `Find the lake ${l} on the map.`,
      (l) => `Tap ${l}, the lake.`,
    ],
  },
  {
    key: "volcano-on-map",
    type: "map",
    dataset: "volcanoes",
    topic: "nature",
    tolerance: fixed(150),
    wordings: [
      (l) => `Where is the volcano ${l}? Tap it on the map.`,
      (l) => `Find ${l} on the map. It is a volcano.`,
      (l) => `Tap ${l}, the volcano.`,
    ],
  },
  {
    key: "mountain-height",
    type: "number",
    dataset: "mountain-heights",
    topic: "nature",
    unit: "metres",
    ranges: [
      [0, 9000],
      [0, 7000],
    ],
    tolerance: { easy: 400, medium: 250, hard: 150 },
    wordings: [
      (l, e) => `How high is ${l}${inCountry(e)}? Slide to its height in metres.`,
      (l) => `Guess the height of ${l}, in metres above sea level.`,
      (l, e) => `How many metres tall is the mountain ${l}${inCountry(e)}?`,
    ],
    outcome: (f) => `Its top is ${f.value.toLocaleString("en")} metres above sea level.`,
  },
  {
    key: "book-year",
    type: "number",
    dataset: "books",
    topic: "books",
    unit: "year",
    ranges: [
      [1400, 2020],
      [1500, 2024],
    ],
    tolerance: { easy: 5, medium: 3, hard: 2 },
    wordings: [
      (l, e) => `In which year was ${l}${by(e)} first published?`,
      (l, e) => `Guess the year ${l}${by(e)} came out.`,
      (l, e) => `When did ${l}${by(e)} first appear in print? Slide to the year.`,
      (l, e) => `Which year was ${l}${by(e)} published?`,
    ],
    outcome: (f) => `It was first published in ${f.value}.`,
  },
  {
    key: "film-year",
    type: "number",
    dataset: "films",
    topic: "film",
    unit: "year",
    ranges: [
      [1920, 2024],
      [1910, 2020],
    ],
    tolerance: { easy: 3, medium: 2, hard: 1 },
    wordings: [
      (l, e) => `In which year did the film ${l}${by(e)} come out?`,
      (l, e) => `Guess the year the film ${l}${by(e)} was released.`,
      (l, e) => `When was the film ${l}${by(e)} first shown? Slide to the year.`,
    ],
    outcome: (f) => `It was first shown in ${f.value}.`,
  },
  {
    key: "album-year",
    type: "number",
    dataset: "albums",
    topic: "music",
    unit: "year",
    ranges: [
      [1955, 2024],
      [1950, 2020],
    ],
    tolerance: { easy: 3, medium: 2, hard: 1 },
    wordings: [
      (l, e) => `In which year did the album ${l}${by(e)} come out?`,
      (l, e) => `Guess the year ${e} released the album ${l}.`,
      (l, e) => `When was the album ${l}${by(e)} released? Slide to the year.`,
    ],
    outcome: (f) => `It was released in ${f.value}.`,
  },
  {
    key: "painting-year",
    type: "number",
    dataset: "paintings",
    topic: "art",
    unit: "year",
    ranges: [
      [1300, 1950],
      [1250, 1900],
    ],
    tolerance: { easy: 15, medium: 10, hard: 5 },
    wordings: [
      (l, e) => `In which year was ${l}${by(e)} painted?`,
      (l, e) => `Guess the year ${l}${by(e)} was made.`,
      (l, e) => `When was the artwork ${l}${by(e)} created? Slide to the year.`,
    ],
    outcome: (f) => `It dates from ${f.value}.`,
  },
  {
    key: "element-year",
    type: "number",
    dataset: "elements",
    topic: "nature",
    unit: "year",
    ranges: [
      [1650, 1950],
      [1600, 1940],
    ],
    tolerance: { easy: 10, medium: 6, hard: 3 },
    wordings: [
      (l) => `In which year was the chemical element ${l} discovered?`,
      (l) => `Guess the year scientists discovered ${l}.`,
      (l) => `When was ${l}, the element, first found? Slide to the year.`,
    ],
    outcome: (f) => `It was discovered in ${f.value}.`,
  },
  {
    key: "university-year",
    type: "number",
    dataset: "universities",
    topic: "history",
    unit: "year",
    ranges: [
      [1000, 1950],
      [1050, 2000],
    ],
    tolerance: { easy: 25, medium: 15, hard: 10 },
    wordings: [
      (l) => `In which year was ${l} founded?`,
      (l) => `Guess the year ${l} was founded.`,
      (l) => `When did ${l} open its doors? Slide to the year.`,
    ],
    outcome: (f) => `It was founded in ${f.value}.`,
  },
  {
    key: "people-by-birth",
    type: "order",
    dataset: "people",
    topic: "history",
    gap: 30,
    wordings: [
      (i) => `Put these famous people in the order they were born, earliest first: ${i}.`,
      (i) => `Who was born first? Order these people from the earliest birth to the latest: ${i}.`,
      (i) => `Order these people by their birth, the oldest first: ${i}.`,
    ],
  },
  {
    key: "books-by-year",
    type: "order",
    dataset: "books",
    topic: "books",
    gap: 15,
    wordings: [
      (i) => `Put these books in the order they were first published, earliest first: ${i}.`,
      (i) => `Which came first? Order these books from the earliest to the latest published: ${i}.`,
      (i) => `Order these books by the year they came out, the oldest first: ${i}.`,
    ],
  },
  {
    key: "films-by-year",
    type: "order",
    dataset: "films",
    topic: "film",
    gap: 8,
    wordings: [
      (i) => `Put these films in the order they came out, earliest first: ${i}.`,
      (i) => `Which came first? Order these films from the earliest to the latest released: ${i}.`,
      (i) => `Order these films by their release, the oldest first: ${i}.`,
    ],
  },
  {
    key: "albums-by-year",
    type: "order",
    dataset: "albums",
    topic: "music",
    gap: 8,
    wordings: [
      (i) => `Put these albums in the order they were released, earliest first: ${i}.`,
      (i) => `Which came first? Order these albums from the earliest to the latest released: ${i}.`,
      (i) => `Order these albums by the year they came out, the oldest first: ${i}.`,
    ],
  },
  {
    key: "paintings-by-year",
    type: "order",
    dataset: "paintings",
    topic: "art",
    gap: 25,
    wordings: [
      (i) => `Put these artworks in the order they were made, earliest first: ${i}.`,
      (i) => `Which came first? Order these artworks from the earliest to the latest: ${i}.`,
      (i) => `Order these artworks by their date, the oldest first: ${i}.`,
    ],
  },
  {
    key: "battles-by-year",
    type: "order",
    dataset: "battles",
    topic: "history",
    gap: 30,
    wordings: [
      (i) => `Put these battles in the order they were fought, earliest first: ${i}.`,
      (i) => `Which came first? Order these battles from the earliest to the latest: ${i}.`,
      (i) => `Order these battles by date, the oldest first: ${i}.`,
    ],
  },
  {
    key: "inventions-by-year",
    type: "order",
    dataset: "inventions",
    topic: "nature",
    gap: 25,
    wordings: [
      (i) => `Put these inventions and discoveries in the order they came about, earliest first: ${i}.`,
      (i) => `Which came first? Order these inventions and discoveries from the earliest to the latest: ${i}.`,
      (i) => `Order these inventions and discoveries by date, the oldest first: ${i}.`,
    ],
  },
  {
    key: "universities-by-year",
    type: "order",
    dataset: "universities",
    topic: "history",
    gap: 60,
    wordings: [
      (i) => `Put these universities in the order they were founded, earliest first: ${i}.`,
      (i) => `Which came first? Order these universities from the earliest to the latest founded: ${i}.`,
      (i) => `Order these universities by their founding, the oldest first: ${i}.`,
    ],
  },
];
