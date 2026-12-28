import { type Dataset, type Fact, MIN_LANGUAGES } from "./kinds.ts";

export const endpoint = "https://query.wikidata.org/sparql";

/**
 * The query for a dataset's facts, the best known first. A fact is only asked for when
 * - the thing has an article in at least `MIN_LANGUAGES` languages and one in English,
 * - it has exactly one value for the property,
 * - the value is not marked as wrong, and has a reference that is more than "imported from Wikipedia",
 * - for a date, it is exact to the year or better.
 */
export function sparql(dataset: Dataset, limit: number): string {
  const { classes, property, valueType, extra, extraRequired, withArea } = dataset;
  const lines = [
    "SELECT ?item ?itemLabel ?itemDescription ?links ?value ?precision ?area ?extraLabel WHERE {",
    classes.length > 0 ? `  VALUES ?class { ${classes.map((id) => `wd:${id}`).join(" ")} }\n  ?item wdt:P31 ?class .` : "",
    `  ?item wikibase:sitelinks ?links . FILTER(?links >= ${MIN_LANGUAGES})`,
    "  ?article schema:about ?item ; schema:isPartOf <https://en.wikipedia.org/> .",
    `  ?item p:${property} ?statement .`,
    "  ?statement wikibase:rank ?rank . FILTER(?rank != wikibase:DeprecatedRank)",
    valueType === "quantity"
      ? `  ?statement psn:${property}/wikibase:quantityAmount ?value .`
      : `  ?statement ps:${property} ?value .`,
    valueType === "year"
      ? `  ?statement psv:${property}/wikibase:timePrecision ?precision . FILTER(?precision >= 9)`
      : "",
    "  ?statement prov:wasDerivedFrom ?reference . ?reference ?referenceProperty [] .",
    // "Imported from Wikimedia project", and when it was looked up, aren't references.
    '  FILTER(STRSTARTS(STR(?referenceProperty), "http://www.wikidata.org/prop/reference/P"))',
    "  FILTER(?referenceProperty NOT IN (pr:P143, pr:P4656, pr:P813))",
    `  FILTER NOT EXISTS { ?item p:${property} ?other . FILTER(?other != ?statement) }`,
    withArea ? "  OPTIONAL { ?item wdt:P2046 ?area }" : "",
    extra
      ? `  ${extraRequired ? "" : "OPTIONAL "}{ ?item wdt:${extra} ?extra . FILTER NOT EXISTS { ?item wdt:${extra} ?another . FILTER(?another != ?extra) } }`
      : "",
    '  SERVICE wikibase:label { bd:serviceParam wikibase:language "en" . }',
    "}",
    `ORDER BY DESC(?links) LIMIT ${limit}`,
  ];
  return lines.filter(Boolean).join("\n");
}

interface Binding {
  [name: string]: { value: string } | undefined;
}

/** The facts in a reply of Wikidata, without the ones a question can't be made from. */
export function parseFacts(dataset: Dataset, reply: { results: { bindings: Binding[] } }): Fact[] {
  const facts = new Map<string, Fact>();
  for (const row of reply.results.bindings) {
    const id = row.item?.value.match(/\/(Q\d+)$/)?.[1];
    const label = row.itemLabel?.value.trim();
    const description = row.itemDescription?.value.trim() ?? "";
    // A thing with no English label is shown by its number.
    if (!id || !label || /^Q\d+$/.test(label) || facts.has(id)) continue;
    const base = {
      id,
      label,
      description,
      languages: Number(row.links?.value),
      ...(row.area ? { area: Number(row.area.value) } : {}),
      ...(row.extraLabel && !/^Q\d+$/.test(row.extraLabel.value) ? { extra: row.extraLabel.value } : {}),
    };
    const raw = row.value?.value ?? "";
    if (dataset.valueType === "point") {
      const point = raw.match(/^Point\((-?[\d.]+) (-?[\d.]+)\)$/);
      if (point) facts.set(id, { ...base, value: 0, longitude: Number(point[1]), latitude: Number(point[2]) });
    } else if (dataset.valueType === "year") {
      // Such as "1876-03-10T00:00:00Z" or "-0490-09-12T00:00:00Z".
      const year = raw.match(/^([+-]?\d+)-\d\d-\d\dT/)?.[1];
      if (year !== undefined && Number(year) !== 0) facts.set(id, { ...base, value: Number(year) });
    } else if (Number.isFinite(Number(raw)) && raw !== "") {
      facts.set(id, { ...base, value: Math.round(Number(raw)) });
    }
  }
  return [...facts.values()].filter((fact) => Number.isFinite(fact.languages));
}
