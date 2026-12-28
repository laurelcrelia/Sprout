import { type Built, hash, questionsFor } from "../src/varied/build.ts";
import { type Dataset, type Fact, datasets, kinds } from "../src/varied/kinds.ts";

/** Made-up facts that are spread the way real ones are, so that the rules can be tried. */
const ranges: Record<string, [number, number]> = {
  "mountain-heights": [800, 8800],
  books: [1450, 2000],
  films: [1930, 2015],
  albums: [1960, 2020],
  paintings: [1350, 1900],
  elements: [1700, 1900],
  universities: [1100, 1900],
  people: [-500, 1900],
  battles: [-490, 1900],
  inventions: [1450, 1950],
};

export function factsFor(dataset: Dataset, count = 80): Fact[] {
  return Array.from({ length: count }, (_, n): Fact => {
    const id = `Q${hash(dataset.id) % 1000}${n}`;
    const [low, high] = ranges[dataset.id] ?? [0, 0];
    let value = low + Math.floor(((hash(id) % 1000) / 1000) * (high - low));
    if (value === 0) value = 1;
    return {
      id,
      label: `${dataset.id} ${n}`,
      description: `a well-known thing, number ${n}`,
      languages: 60 + (hash(`${id}l`) % 140),
      value,
      ...(dataset.valueType === "point"
        ? { latitude: (hash(`${id}a`) % 120) - 60, longitude: (hash(`${id}o`) % 300) - 150, area: 40_000 }
        : {}),
      ...(dataset.extra ? { extra: `Someone ${n}` } : {}),
    };
  });
}

/** Every kind's questions, made from made-up facts. */
export function everything(): Map<string, Built[]> {
  const perKind = new Map<string, Built[]>();
  for (const kind of kinds) {
    const dataset = datasets.find((d) => d.id === kind.dataset)!;
    perKind.set(kind.key, questionsFor(kind, factsFor(dataset)).questions);
  }
  return perKind;
}
