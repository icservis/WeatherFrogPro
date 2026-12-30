// Puts the finished pages online: `npm run online`. Only on the owner's yes.
// GitHub Pages shows a repository that holds what lies in dist/ and nothing else, so whatever else is in there goes.
// To try it, name another repository: `npm run online -- <its address or folder>`.
import { execFileSync } from "node:child_process";
import { cpSync, mkdtempSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [repository = "https://github.com/Rektoooooo/weatherfrog.sebthe.dev.git"] = process.argv.slice(2);
const git = (...words) => execFileSync("git", words, { encoding: "utf8" }).trim();

if (git("status", "--porcelain", ".")) {
  console.error("Commit first, so that one can always tell what is online.");
  process.exit(1);
}
const source = git("rev-parse", "--short", "HEAD");
const folder = mkdtempSync(join(tmpdir(), "weatherfrog-online-"));
try {
  git("clone", "--quiet", repository, folder);
  for (const name of readdirSync(folder)) if (name !== ".git") rmSync(join(folder, name), { recursive: true });
  cpSync("dist", folder, { recursive: true });
  // By force, so that no list of ignored files on this computer leaves a page out.
  git("-C", folder, "add", "--all", "--force");
  if (git("-C", folder, "status", "--porcelain")) {
    git("-C", folder, "commit", "--quiet", "--message", `Pages of ${source}`);
    git("-C", folder, "push", "--quiet", "origin", "HEAD:main");
    console.log(`Sent the pages of ${source} to ${repository}`);
  } else console.log("These pages are there already.");
} finally {
  rmSync(folder, { recursive: true, force: true });
}
