import { SKIES, type SkyName } from "../lib/sky";

const inside: Record<SkyName, React.ReactNode> = {
  sun: (
    <div className="haze">
      <i />
      <i />
      <i />
    </div>
  ),
  rain: (
    <div className="fall">
      <i className="rain-far" />
      <i className="rain-mid" />
    </div>
  ),
  night: (
    <>
      <div className="stars" />
      <i className="shooting-star" />
    </>
  ),
  frost: (
    <div className="fall snow">
      <span>
        <i className="snow-far" />
      </span>
      <span>
        <i className="snow-mid" />
      </span>
    </div>
  ),
};

/** All four skies, of which `html[data-sky]` shows one. */
export function LivingSky() {
  return (
    <div className="sky" aria-hidden="true">
      {SKIES.map((sky) => (
        <div key={sky} className={`sky-${sky}`}>
          {inside[sky]}
        </div>
      ))}
    </div>
  );
}

/**
 * One sky that stays, whatever is chosen above. It stands still on pages without a script, because nothing there
 * could stop it.
 */
export function FixedSky({ sky, isStill = false }: { sky: SkyName; isStill?: boolean }) {
  return (
    <div className={`sky ${isStill ? "is-still" : ""}`} aria-hidden="true">
      <div className={`sky-${sky} is-fixed`}>{inside[sky]}</div>
    </div>
  );
}
