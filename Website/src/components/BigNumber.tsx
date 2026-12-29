/** The large temperature of the app. Say it in words beside it: it is hidden from screen readers. */
export function BigNumber({ value }: { value: number }) {
  return (
    <span className="figure" aria-hidden="true">
      {value < 0 && <span className="minus" />}
      {Math.abs(value)}
      <span className="degree">°</span>
    </span>
  );
}

export const degrees = (value: number) => `${value < 0 ? "\u2212" : ""}${Math.abs(value)}°`;
