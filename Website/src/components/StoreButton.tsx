import type { Content } from "../content";
import { STORE_URL } from "../lib/site";

/** Until there is an address in `site.ts` it says so and cannot be pressed. */
export function StoreButton({ text, className = "" }: { text: Content["store"]; className?: string }) {
  if (STORE_URL === null) return <p className={`button is-soon ${className}`}>{text.soon}</p>;
  return (
    <a href={STORE_URL} className={`button ${className}`}>
      {text.get}
    </a>
  );
}
