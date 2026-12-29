import { useEffect, useRef, useState } from "react";
import { useInView, useStill } from "../lib/motion";
import type { Lang } from "../lib/site";

/*
 * The app on Apple's own iPhone and iPad, made by `scripts/devices.py`. Apple wants its devices whole, upright, without
 * a shadow, with nothing on top, and never moving. So the device stands still, and only its screen is alive.
 */
const files = import.meta.glob<string>("../assets/app/*.{webp,mp4}", { eager: true, import: "default", query: "?url" });
const find = (name: string) => files[`../assets/app/${name}`];

export type FilmName = "today" | "days" | "places" | "night";

/** The film of the app begins with the same moment that the picture shows, and only plays while it can be seen. */
export function Phone({
  film,
  lang,
  alt,
  isChosen = true,
  className = "",
}: {
  film: FilmName;
  lang: Lang;
  alt: string;
  /** Of several phones in one place only one plays. */
  isChosen?: boolean;
  className?: string;
}) {
  const video = useRef<HTMLVideoElement>(null);
  const [hasBegun, setHasBegun] = useState(false);
  const isNear = useInView(video);
  const isStill = useStill();
  const plays = isNear && isChosen && !isStill;

  useEffect(() => {
    const player = video.current;
    if (!player || !plays) return;
    player.muted = true;
    // A browser may refuse, for example to save power. Then the picture stays.
    void player.play().catch(() => {});
    return () => player.pause();
  }, [plays]);

  // Chosen again, it starts from the beginning.
  useEffect(() => {
    if (isChosen && video.current?.src) video.current.currentTime = 0;
  }, [isChosen]);

  return (
    <span className={`device device-phone ${className}`}>
      <img src={find(`phone-${film}-${lang}.webp`)} alt={alt} loading="lazy" decoding="async" />
      <video
        ref={video}
        src={find(`film-${film}-${lang}.mp4`)}
        preload="none"
        loop
        muted
        playsInline
        disablePictureInPicture
        tabIndex={-1}
        aria-hidden="true"
        onPlaying={() => setHasBegun(true)}
        className={hasBegun ? "is-on" : ""}
      />
    </span>
  );
}

const PAGES = ["blue", "gold", "chart"] as const;
const REST = 3000;

/** The iPad passes from one page of the app to the next. */
export function Pad({ lang, alt, className = "" }: { lang: Lang; alt: string; className?: string }) {
  const area = useRef<HTMLSpanElement>(null);
  const [shown, setShown] = useState(0);
  const isInView = useInView(area, "-20% 0px");
  const isStill = useStill();

  useEffect(() => {
    if (!isInView || isStill) return;
    const timer = setInterval(() => setShown((page) => (page + 1) % PAGES.length), REST);
    return () => clearInterval(timer);
  }, [isInView, isStill]);

  return (
    <span ref={area} className={`device device-pad ${className}`}>
      {PAGES.map((page, i) => (
        <img
          key={page}
          src={find(`ipad-${page}-${lang}.webp`)}
          alt={i === 0 ? alt : ""}
          loading="lazy"
          decoding="async"
          // Each lies on the one before, so the device never gets thin while two pages change. At the end only the
          // last one fades away, and what is between it and the first is gone at once.
          className={i > shown ? (i === PAGES.length - 1 ? "opacity-0" : "opacity-0 transition-none") : ""}
        />
      ))}
    </span>
  );
}
