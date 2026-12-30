export type IconName = "sun" | "partly" | "cloud" | "rain" | "snow" | "moon" | "moonCloud";

const CLOUD = "M9.2 26.5a6.2 6.2 0 0 1-.5-12.4 8.6 8.6 0 0 1 16.5-1.6 7 7 0 0 1-.2 14z";
const HIGH_CLOUD = "M9.4 21.5a5.4 5.4 0 0 1-.4-10.8A7.8 7.8 0 0 1 24 9.3a6.2 6.2 0 0 1-.3 12.2z";
const MOON = "M21.6 19.8A9.4 9.4 0 0 1 12.3 6.9a9.6 9.6 0 1 0 9.3 12.9z";

const drawings: Record<IconName, React.ReactNode> = {
  sun: <circle className="wi-sun" cx="16" cy="16" r="8.4" fill="var(--sun)" />,
  partly: (
    <>
      <circle className="wi-sun" cx="21.5" cy="11.2" r="6.8" fill="var(--sun)" />
      <path className="wi-cloud" d={CLOUD} fill="var(--cloud)" transform="translate(-1.6 .8)" />
    </>
  ),
  cloud: <path className="wi-cloud" d={CLOUD} fill="var(--cloud)" transform="translate(-.6 -2.4)" />,
  rain: (
    <>
      <path d={HIGH_CLOUD} fill="var(--cloud)" />
      <g stroke="var(--drop)" strokeWidth="2.4" strokeLinecap="round">
        <path className="wi-drop" d="M10.6 24.4l-1.4 4" />
        <path className="wi-drop" d="M16.6 24.4l-1.4 4" />
        <path className="wi-drop" d="M22.6 24.4l-1.4 4" />
      </g>
    </>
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
  moon: <path d={MOON} fill="var(--moon)" />,
  moonCloud: (
    <>
      <path d={MOON} fill="var(--moon)" transform="translate(5.6 -4.4) scale(.9)" />
      <path className="wi-cloud" d={CLOUD} fill="var(--cloud)" transform="translate(-1.6 1)" />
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
