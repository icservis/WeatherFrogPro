import { togglePause, usePaused } from "../lib/motion";

/** Stops everything on the page that moves by itself, and lets it go on. Every place that never rests has one. */
export function MotionButton({ text, className = "" }: { text: { pause: string; play: string }; className?: string }) {
  const isPaused = usePaused();
  const label = isPaused ? text.play : text.pause;
  return (
    <button
      type="button"
      onClick={togglePause}
      aria-label={label}
      title={label}
      className={`needs-script grid size-11 shrink-0 place-items-center rounded-full motion-reduce:hidden ${className}`}
    >
      <svg viewBox="0 0 20 20" className="size-4" fill="currentColor" aria-hidden="true">
        {isPaused ? <path d="M6 3.5v13l10-6.5z" /> : <path d="M5.5 3.5h2.6v13H5.5zM11.9 3.5h2.6v13h-2.6z" />}
      </svg>
    </button>
  );
}
