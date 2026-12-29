/** The lit temperature of the app. `size` is a CSS length. Say it in words beside it: it is hidden from screen readers. */
export function BigNumber({ value, className = "" }: { value: number; className?: string }) {
  return (
    <span className={`figure ${className}`} aria-hidden="true">
      {value < 0 && <span className="minus">{"\u2212"}</span>}
      {Math.abs(value)}
      <span className="ring">°</span>
    </span>
  );
}

export const degrees = (value: number) => `${value < 0 ? "\u2212" : ""}${Math.abs(value)}°`;
