import type { Content } from "../content";
import { IS_IN_STORE, STORE_URL, type Lang } from "../lib/site";

/*
 * Until the app is out (`IS_IN_STORE` in `site.ts`) both say so and cannot be pressed.
 *
 * Apple wants its own badge there, for an app one can download, and only one of them on a page. So it stands at the top,
 * and the link further down is a button of ours without the name of the store. The badge stays as Apple made it: at
 * least 40 pixels high, clear of everything by a quarter of its height, and it never moves or fades (`pieces.css`,
 * `enter.css`).
 */
const badges = IS_IN_STORE
  ? import.meta.glob<string>("../assets/store/badge-*.svg", { eager: true, import: "default", query: "?url" })
  : {};

export function StoreBadge({ text, lang, className = "" }: { text: Content["store"]; lang: Lang; className?: string }) {
  if (!IS_IN_STORE) return <Soon text={text} className={className} />;
  return (
    <a href={STORE_URL} className={`store-badge ${className}`}>
      <img src={badges[`../assets/store/badge-${lang}.svg`]} alt={text.badge} width={120} height={40} />
    </a>
  );
}

export function StoreButton({ text, className = "" }: { text: Content["store"]; className?: string }) {
  if (!IS_IN_STORE) return <Soon text={text} className={className} />;
  return (
    <a href={STORE_URL} className={`button ${className}`}>
      {text.get}
    </a>
  );
}

function Soon({ text, className }: { text: Content["store"]; className: string }) {
  return <p className={`soon ${className}`}>{text.soon}</p>;
}
