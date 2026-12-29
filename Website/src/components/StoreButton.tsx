import type { Content } from "../content";
import { IS_IN_STORE, STORE_URL } from "../lib/site";

/** Until the app is out (`IS_IN_STORE` in `site.ts`) it says so and cannot be pressed. */
export function StoreButton({ text, className = "" }: { text: Content["store"]; className?: string }) {
  if (!IS_IN_STORE) return <p className={`soon ${className}`}>{text.soon}</p>;
  return (
    <a href={STORE_URL} className={`button ${className}`}>
      {text.get}
    </a>
  );
}
