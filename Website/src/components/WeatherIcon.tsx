export type IconName = "sun" | "partly" | "cloud" | "fog" | "rain" | "snow" | "moon" | "moonCloud";

const CLOUD = "M9.2 26.5a6.2 6.2 0 0 1-.5-12.4 8.6 8.6 0 0 1 16.5-1.6 7 7 0 0 1-.2 14z";
/** Smaller, so that the sun or the moon looks out behind it. */
const LOW_CLOUD = "M7 28a5 5 0 0 1-.4-10 6.9 6.9 0 0 1 13.2-1.2A5.6 5.6 0 0 1 19.6 28z";
const HIGH_CLOUD = "M9.4 21.5a5.4 5.4 0 0 1-.4-10.8A7.8 7.8 0 0 1 24 9.3a6.2 6.2 0 0 1-.3 12.2z";
const MOON = "M21.6 19.8A9.4 9.4 0 0 1 12.3 6.9a9.6 9.6 0 1 0 9.3 12.9z";

/** Eight rays around a disc. */
function Sun({ x, y, size }: { x: number; y: number; size: number }) {
  return (
    <g transform={`translate(${x} ${y}) scale(${size})`}>
      <circle className="wi-sun" r="5.7" fill="var(--sun)" />
      <path
        className="wi-rays"
        d="M0-9v-3.4M6.36-6.36l2.4-2.4M9 0h3.4M6.36 6.36l2.4 2.4M0 9v3.4M-6.36 6.36l-2.4 2.4M-9 0h-3.4M-6.36-6.36l-2.4-2.4"
        stroke="var(--sun)"
        strokeWidth="2.1"
        strokeLinecap="round"
      />
    </g>
  );
}
/** Two stars beside the moon. */
const STARS =
  "M24.2 3.6l1.1 2.9 2.9 1.1-2.9 1.1-1.1 2.9-1.1-2.9-2.9-1.1 2.9-1.1zM19 11.2l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z";

const drawings: Record<IconName, React.ReactNode> = {
  sun: <Sun x={16} y={16} size={0.94} />,
  partly: (
    <>
      <Sun x={19.8} y={12.2} size={0.86} />
      <path className="wi-cloud" d={LOW_CLOUD} fill="var(--cloud)" />
    </>
  ),
  // On a group, because the drift of the cloud takes the place of a transform of its own.
  cloud: (
    <g transform="translate(-1.8 -2.4)">
      <path className="wi-cloud" d={CLOUD} fill="var(--cloud)" />
    </g>
  ),
  fog: (
    <>
      <path d={HIGH_CLOUD} fill="var(--cloud)" />
      <path
        className="wi-cloud"
        d="M7.5 25h17M10.5 29h11"
        stroke="var(--cloud)"
        strokeWidth="2.2"
        strokeLinecap="round"
      />
    </>
  ),
  rain: (
    <g transform="translate(-1.1 -1.1) scale(1.07)">
      <path d={HIGH_CLOUD} fill="var(--cloud)" />
      <g stroke="var(--drop)" strokeWidth="2.4" strokeLinecap="round">
        <path className="wi-drop" d="M10.6 24.4l-1.4 4" />
        <path className="wi-drop" d="M16.6 24.4l-1.4 4" />
        <path className="wi-drop" d="M22.6 24.4l-1.4 4" />
      </g>
    </g>
  ),
  snow: (
    <>
      <path d={HIGH_CLOUD} fill="var(--cloud)" />
      <g fill="var(--drop)">
        <circle className="wi-flake" cx="10" cy="25.6" r="1.6" />
        <circle className="wi-flake" cx="16" cy="28.2" r="1.6" />
        <circle className="wi-flake" cx="22" cy="25.6" r="1.6" />
      </g>
    </>
  ),
  moon: (
    <g fill="var(--moon)" transform="translate(-1 -1) scale(1.06)">
      <path d={MOON} transform="translate(-1 2)" />
      <path d={STARS} />
    </g>
  ),
  moonCloud: (
    <>
      <path d={MOON} fill="var(--moon)" transform="translate(6.6 -3.4) scale(.92)" />
      <path className="wi-cloud" d={LOW_CLOUD} fill="var(--cloud)" />
    </>
  ),
};

/** Our own small signs, in the colours of the app. */
export function WeatherIcon({ name, className = "size-8" }: { name: IconName; className?: string }) {
  return (
    <svg viewBox="0 0 32 32" fill="none" aria-hidden="true" className={className}>
      {drawings[name]}
    </svg>
  );
}
