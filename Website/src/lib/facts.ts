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

/**
 * The line about the company in the footer of every page, or `null` while it is open. Czech law asks for it on the website
 * of a company (Civil Code § 435, Business Corporations Act § 7 (3)): the seat as it stands in the commercial register, the
 * company number (IČO), and the entry in the register with its section (oddíl) and insert (vložka).
 */
export const COMPANY: Record<Lang, string> | null = null;
