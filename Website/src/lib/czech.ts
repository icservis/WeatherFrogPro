/** In Czech a one-letter word does not end a line, nor stand there before a link that follows the text. */
export const tie = (text: string) => text.replace(/(?<=^|[\s(„])([aikosuvzAIKOSUVZ]) (?=\S|$)/g, "$1\u00a0");

/** The same for every text of a list or an object. Functions stay as they are. */
export function tied<T>(value: T): T {
  if (typeof value === "string") return tie(value) as T;
  if (Array.isArray(value)) return value.map(tied) as T;
  if (value === null || typeof value !== "object") return value;
  return Object.fromEntries(Object.entries(value).map(([key, part]) => [key, tied(part)])) as T;
}
