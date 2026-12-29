// Makes public/og-en.jpg and og-cs.jpg, the pictures that links to the site show: `npm run sharing`.
// It photographs the first screen of the home page. A headless Chromium is needed once: npx playwright-core install chromium-headless-shell
import { chromium } from "playwright-core";
import { createServer } from "vite";

const server = await createServer({ server: { port: 5198 }, logLevel: "warn" });
await server.listen();
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM });

for (const [lang, path] of [
  ["en", "/"],
  ["cs", "/cs/"],
]) {
  const page = await browser.newPage({
    viewport: { width: 1200, height: 630 },
    colorScheme: "light",
    reducedMotion: "reduce",
  });
  await page.clock.setSystemTime(new Date("2026-06-04T14:00:00"));
  await page.goto(`http://localhost:5198${path}`, { waitUntil: "networkidle" });
  await page.addStyleTag({
    content: `
      header nav, .needs-script, .skip { display: none !important }
      main > div:first-child { min-height: 0 !important; height: 500px }
      main > div:first-child > .page:not(header) { align-content: center !important; padding-block: 0 3.5rem !important }
      main > div:first-child .figure + p { display: none }
      main > div:first-child .figure { --size: 23rem !important }
      main > .sheet > .page { visibility: hidden }
      main > .sheet > .on-edge { width: 33rem; right: 2.5rem }
    `,
  });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(300);
  await page.screenshot({ path: `public/og-${lang}.jpg`, type: "jpeg", quality: 84 });
  await page.close();
}

await browser.close();
await server.close();
