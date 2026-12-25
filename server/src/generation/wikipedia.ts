export interface Article {
  title: string;
  url: string;
  text: string;
}

export interface ArticleSource {
  /** Titles of every article on a list page. */
  titles(listPage: string): Promise<string[]>;
  /** `null` if the article is missing or too short to write questions from. */
  article(title: string): Promise<Article | null>;
}

const MAX_ATTEMPTS = 4;
const MAX_WAIT_SECONDS = 60;
const MIN_TEXT = 1_500;
const MAX_TEXT = 12_000;
/** Lists of links and books, which hold no facts to ask about. */
const CLOSING_SECTIONS =
  /^== (?:Gallery|See also|Notes|References|Bibliography|Further reading|External links) ==$/m;

interface QueryResponse {
  continue?: Record<string, string>;
  query?: {
    pages?: {
      title: string;
      missing?: boolean;
      canonicalurl?: string;
      extract?: string;
      links?: { title: string }[];
      pageprops?: { disambiguation?: string };
    }[];
  };
}

export class Wikipedia implements ArticleSource {
  async titles(listPage: string): Promise<string[]> {
    const titles: string[] = [];
    let next: Record<string, string> | undefined = {};
    while (next) {
      const response = await query({
        titles: listPage,
        prop: "links",
        plnamespace: "0",
        pllimit: "max",
        ...next,
      });
      titles.push(...(response.query?.pages?.[0]?.links ?? []).map((link) => link.title));
      next = response.continue;
    }
    if (titles.length === 0) throw new Error(`No articles listed on "${listPage}"`);
    return titles;
  }

  async article(title: string): Promise<Article | null> {
    const response = await query({
      titles: title,
      prop: "extracts|info|pageprops",
      inprop: "url",
      ppprop: "disambiguation",
      explaintext: "1",
    });
    const page = response.query?.pages?.[0];
    if (!page?.extract || !page.canonicalurl || page.pageprops?.disambiguation !== undefined) {
      return null;
    }
    const text = page.extract.split(CLOSING_SECTIONS, 1)[0]!.trim().slice(0, MAX_TEXT);
    if (text.length < MIN_TEXT) return null;
    return { title: page.title, url: page.canonicalurl, text };
  }
}

async function query(parameters: Record<string, string>): Promise<QueryResponse> {
  const url = new URL("https://en.wikipedia.org/w/api.php");
  url.search = new URLSearchParams({
    action: "query",
    format: "json",
    formatversion: "2",
    redirects: "1",
    ...parameters,
  }).toString();
  for (let attempt = 1; ; attempt++) {
    const response = await fetch(url, { headers: { "User-Agent": "SproutQuiz/0.1" } });
    if (response.ok) return response.json();
    const busy = response.status === 429 || response.status === 503;
    const seconds = secondsToWait(response.headers.get("Retry-After"), attempt);
    if (!busy || attempt === MAX_ATTEMPTS || seconds > MAX_WAIT_SECONDS) {
      throw new Error(`Wikipedia answered ${response.status}`);
    }
    await response.body?.cancel();
    await new Promise((resolve) => setTimeout(resolve, seconds * 1000));
  }
}

/** What Wikipedia asks for, or else 5, 10 and then 20 seconds. */
function secondsToWait(retryAfter: string | null, attempt: number): number {
  const asked = Number(retryAfter);
  return asked > 0 ? asked : 5 * 2 ** (attempt - 1);
}
