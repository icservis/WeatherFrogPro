import { useEffect, useRef, useState, type CSSProperties } from "react";
import { Phone } from "../components/Device";
import { MotionButton } from "../components/MotionButton";
import { Title } from "../components/Title";
import { content } from "../content";
import type { Lang } from "../lib/site";

/** Where Apple's weather is shown, its other sources have to be one step away. */
export const SOURCES = "https://weatherkit.apple.com/legal-attribution.html";

const LIGHT = { today: "stage-noon", days: "stage-evening", places: "stage-night" } as const;
const ALL = -1;

/**
 * Three pages of the real app. While one scrolls, the iPhone stands still, and the next sky with the next page rises
 * over the last one like a sheet. Without a script, on a very low window or with less motion they stand in a row.
 */
export function Today({ lang }: { lang: Lang }) {
  const { today, pictures, hero } = content[lang];
  const track = useRef<HTMLDivElement>(null);
  const pane = useRef<HTMLDivElement>(null);
  const [chosen, setChosen] = useState(0);
  const last = today.pages.length - 1;

  useEffect(() => {
    const layers = [...pane.current!.querySelectorAll<HTMLElement>(".show-layer")];
    let frame = 0;
    function draw() {
      frame = 0;
      if (getComputedStyle(pane.current!).position !== "sticky") return setChosen(ALL);
      const box = track.current!.getBoundingClientRect();
      const way = Math.min(1, Math.max(0, -box.top / (box.height - pane.current!.offsetHeight))) * last;
      layers.forEach((layer, i) => {
        // Each page rests a while before the next one comes.
        const share = Math.min(1, Math.max(0, (way - i + 0.8) / 0.6));
        layer.style.setProperty("--shown", i === 0 ? "1" : String(share * share * (3 - 2 * share)));
      });
      setChosen(Math.round(way));
    }
    const ask = () => {
      frame ||= requestAnimationFrame(draw);
    };
    draw();
    addEventListener("scroll", ask, { passive: true });
    addEventListener("resize", ask);
    return () => {
      cancelAnimationFrame(frame);
      removeEventListener("scroll", ask);
      removeEventListener("resize", ask);
    };
  }, [last]);

  function goTo(page: number) {
    const box = track.current!.getBoundingClientRect();
    const way = box.height - pane.current!.offsetHeight;
    window.scrollTo({ top: window.scrollY + box.top + (way * page) / last, behavior: "smooth" });
  }

  return (
    <section className="show" aria-labelledby="today">
      <div ref={track} className="show-track">
        <div ref={pane} className="show-pane">
          <div className="page show-grid">
            <Title id="today" text={today.title} />
            <div className="show-stage">
              {today.pages.map(({ shot }, i) => (
                <div key={shot} className={`show-layer ${LIGHT[shot]}`} style={{ "--i": i } as CSSProperties}>
                  {shot === "places" && <span className="stars" aria-hidden="true" />}
                  <Phone film={shot} lang={lang} alt={pictures[shot]} isChosen={chosen === i || chosen === ALL} />
                </div>
              ))}
              <MotionButton text={hero} className="show-pause" />
            </div>
            <div className="show-words">
              {today.pages.map(({ shot, name, text }, i) => (
                <div
                  key={shot}
                  className="show-word"
                  data-on={chosen === i ? "" : undefined}
                  style={{ "--i": i } as CSSProperties}
                >
                  <h3>{name}</h3>
                  <div>
                    <p>{text}</p>
                  </div>
                  <button type="button" onClick={() => goTo(i)} aria-label={name} />
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>
      <p className="page small show-source">
        {today.source}{" "}
        <a href={SOURCES} className="link">
          {today.sources}
        </a>
      </p>
    </section>
  );
}
