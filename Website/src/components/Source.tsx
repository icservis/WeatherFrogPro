import { content } from "../content";
import type { Lang } from "../lib/site";

/** Beside every picture with real weather: whose it is, and the way to Apple's other sources. */
export function Source({ lang, className = "" }: { lang: Lang; className?: string }) {
  const { today } = content[lang];
  return (
    <p className={`small ${className}`}>
      {today.source}{" "}
      <a href="https://weatherkit.apple.com/legal-attribution.html" className="link whitespace-nowrap">
        {today.sources}
      </a>
    </p>
  );
}
