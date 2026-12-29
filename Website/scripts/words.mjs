// Copies the words of the privacy policy and support from the app's repository: `npm run words`.
// They are written and checked there, so they are never changed here. Another folder can be given: `npm run words -- <folder>`.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const from = process.argv[2] ?? "../Store/Texts";
const files = ["privacy.en.md", "privacy.cs.md", "support.en.md", "support.cs.md"];
const missing = files.filter((file) => !existsSync(join(from, file)));
if (missing.length > 0) {
  console.error(`Not in ${from}: ${missing.join(", ")}. Nothing was copied.`);
  process.exit(1);
}
for (const file of files) {
  const [to, words] = [join("src/content/words", file), readFileSync(join(from, file), "utf8")];
  const isSame = existsSync(to) && readFileSync(to, "utf8") === words;
  if (!isSame) writeFileSync(to, words);
  console.log(`${isSame ? "same     " : "changed  "}${file}`);
}
