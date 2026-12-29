/** The headline of a section: the first part in ink, the second one quieter. */
export function Title({
  id,
  text: [first, second],
  className = "",
}: {
  id: string;
  text: readonly [string, string];
  className?: string;
}) {
  return (
    <h2 id={id} className={`title ${className}`} data-enter="title">
      {first} <span>{second}</span>
    </h2>
  );
}
