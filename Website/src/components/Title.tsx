import { Fragment } from "react";

/** Words joined by a no-break space stay on one line, until the letters are too large for that: see `.title wbr`. */
export function Joined({ text }: { text: string }) {
  return text.split(/(?<=\u00a0)/).map((part, i) => (
    <Fragment key={i}>
      {i > 0 && <wbr />}
      {part}
    </Fragment>
  ));
}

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
      <Joined text={first} />{" "}
      <span>
        <Joined text={second} />
      </span>
    </h2>
  );
}
