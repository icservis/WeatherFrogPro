import { tie } from "./czech";
import type { Lang } from "./site";

/**
 * What stands in double braces in the words of the two text pages. Write `{ en, cs }`, or one string for both.
 * `null` is still open: the page then shows a marked gap, and `npm run ready` says so.
 * They are public since the owner had the site put online on 30 December 2026.
 */
export const FACTS: Record<string, string | Record<Lang, string> | null> = {
  /** The day the privacy policy starts to be valid. A new version of it gets a new one. */
  DATE: { en: "30 December 2026", cs: "30. prosince 2026" },
  /** The postal address of the company. */
  ADDRESS: { en: "Okružní 759, 251 68 Sulice, Czech Republic", cs: "Okružní 759, 251 68 Sulice" },
  SUPPORT_EMAIL: "sebastian.kucera@icloud.com",
};

/**
 * The line about the company in the footer of every page, or `null` while it is open. Czech law asks for it on the website
 * of a company (Civil Code § 435, Business Corporations Act § 7 (3)): the seat as it stands in the commercial register, the
 * company number (IČO), and the entry in the register with its section (oddíl) and insert (vložka).
 * As in the register on 30 December 2026 (or.justice.cz), which writes the name in capitals and without a comma.
 */
export const COMPANY: Record<Lang, string> | null = {
  en: "IC SERVIS s.r.o., registered office: Okružní 759, 251 68 Sulice, Czech Republic. Company number (IČO): 25658417. Registered in the Commercial Register kept by the Municipal Court in Prague, section C, insert 58793.",
  cs: tie(
    "IC SERVIS s.r.o., sídlo: Okružní 759, 251 68 Sulice, IČO: 25658417. Zapsána v obchodním rejstříku vedeném Městským soudem v Praze, oddíl C, vložka 58793.",
  ),
};
