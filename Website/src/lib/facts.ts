import type { Lang } from "./site";

/**
 * What stands in double braces in the words of the two text pages. Write `{ en, cs }`, or one string for both.
 * `null` is still open: the page then shows a marked gap, and `npm run ready` says so.
 * The repository is public, so the address and the e-mail go in only when the site goes online.
 */
export const FACTS: Record<string, string | Record<Lang, string> | null> = {
  /** The day the privacy policy starts to be valid, for example `{ en: "1 January 2027", cs: "1. ledna 2027" }`. */
  DATE: null,
  /** The postal address of the company. */
  ADDRESS: null,
  SUPPORT_EMAIL: null,
};
