import type { Lang } from "../lib/site";
import { cs } from "./cs";
import { en, type Content } from "./en";

export type { Content } from "./en";
export const content: Record<Lang, Content> = { en, cs };
