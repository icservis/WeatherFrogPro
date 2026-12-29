import { Marked } from "marked";
import { content } from "../content";
import { FACTS } from "./facts";
import type { Lang } from "./site";

/** The words of the text pages, copied from `Store/Texts`. Only the server turns them into HTML. */
const files = import.meta.glob<string>("../content/words/*.md", { eager: true, query: "?raw", import: "default" });

const marked = new Marked();
const PLACEHOLDER = /\{\{([A-Z_]+)\}\}/g;

export interface Words {
  title: string;
  intro: string;
  sections: readonly { id: string; title: string; html: string }[];
}

function fillIn(text: string, lang: Lang) {
  return text.replace(PLACEHOLDER, (_, name: string) => {
    const fact = FACTS[name] ?? null;
    if (fact === null)
      return `<mark data-open="${name}">[${content[lang].open}: ${name.toLowerCase().replace(/_/g, " ")}]</mark>`;
    const value = typeof fact === "string" ? fact : fact[lang];
    return name.endsWith("EMAIL") ? `[${value}](mailto:${value})` : value;
  });
}

const slug = (title: string) =>
  title
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");

/**
 * A system keeps its number. In Czech a one-letter word does not end a line, and a number keeps its unit.
 * Of a law, "čl. 6", "odst. 1" and "písm. f)" stay together, and the line may end between them.
 */
function bind(text: string, lang: Lang) {
  const bound = text.replace(/\b(iOS|iPadOS|macOS) (?=\d)/g, "$1\u00a0");
  if (lang !== "cs") return bound;
  return bound
    .replace(/(?<=[\s(„])([aikosuvzAIKOSUVZ]) (?=\S)/g, "$1\u00a0")
    .replace(/(?<=[\s(])(čl|odst|písm)\. (?=\S)/g, "$1.\u00a0")
    .replace(/(?<!OS\u00a0)\b(\d+) (?!odst\.|písm\.)(?=\p{L})/gu, "$1\u00a0");
}

export function wordsOf(page: "privacy" | "support", lang: Lang): Words {
  const raw = files[`../content/words/${page}.${lang}.md`];
  const toHtml = (text: string) => marked.parse(bind(fillIn(text, lang), lang), { async: false });
  const [first, ...rest] = raw.trim().split(/^## /m);
  const [title, ...intro] = first.replace(/^# /, "").split("\n");
  return {
    title: bind(title.trim(), lang),
    intro: toHtml(intro.join("\n")),
    sections: rest.map((part) => {
      const [heading, ...body] = part.split("\n");
      return { id: slug(heading), title: bind(heading.trim(), lang), html: toHtml(body.join("\n")) };
    }),
  };
}
