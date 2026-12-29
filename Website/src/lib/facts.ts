import type { Lang } from "./site";

/**
 * What stands in double braces in the words of the two text pages. Write `{ en, cs }`, or one string for both.
 * `null` is still open: the page then shows a marked gap, and `npm run ready` says so.
 */
export const FACTS: Record<string, string | Record<Lang, string> | null> = {
  /** The day the privacy policy starts to be valid, for example `{ en: "1 January 2027", cs: "1. ledna 2027" }`. */
  DATE: null,
  /** The postal address of the company. */
  ADDRESS: null,
  SUPPORT_EMAIL: null,
  /** How long messages are kept, for example `{ en: "12 months", cs: "12 měsíců" }`. */
  RETENTION: null,
  MAIL_PROVIDER: null,
  WEB_HOST: null,
  /** How long the web host keeps its records. */
  LOG_RETENTION: null,
};
