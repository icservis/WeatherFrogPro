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
      header nav, .soon, .store-badge, .sheet > .page, .skip { display: none !important }
      .hero-first { min-height: 0 !important; height: 535px }
      .hero-first .hero-words { padding-block: 5rem 0 }
      .hero-first .hero-weather { --size: 30rem !important }
      .sheet { height: 95px }
    `,
  });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(300);
  await page.screenshot({ path: `public/og-${lang}.jpg`, type: "jpeg", quality: 84 });
  await page.close();
}

await browser.close();
await server.close();
