import type { Lang } from "../lib/site";

/** Real pictures of the app, made by `scripts/pictures.py`: `today-en-light.webp`, `today-en-dark.webp`. */
const files = import.meta.glob<string>("../assets/app/*.webp", { eager: true, import: "default" });
const find = (name: string) => files[`../assets/app/${name}.webp`];

export const SHOTS = {
  today: [804, 1748],
  day: [804, 1748],
  places: [804, 1748],
  ipad: [1600, 1200],
  mac: [2000, 1250],
} as const;
type Shot = keyof typeof SHOTS;

/** While one works on the site, a missing picture shows its place. The built page goes without it. */
export function AppPicture({
  shot,
  lang,
  alt,
  isSwapped = false,
  className = "",
}: {
  shot: Shot;
  lang: Lang;
  alt: string;
  /** The other look: dark on a light page, light on a dark one. */
  isSwapped?: boolean;
  className?: string;
}) {
  const [width, height] = SHOTS[shot];
  const light = find(`${shot}-${lang}-light`) ?? find(`${shot}-${lang}-dark`);
  const dark = find(`${shot}-${lang}-dark`) ?? light;
  if (!light) {
    if (!import.meta.env.DEV) return null;
    return (
      <div
        className={`grid place-items-center border-2 border-dashed border-ink-2/60 p-6 text-center text-base text-ink-2 ${className}`}
        style={{ aspectRatio: `${width} / ${height}` }}
      >
        [{shot}] {alt}
      </div>
    );
  }
  const [usual, atNight] = isSwapped ? [dark, light] : [light, dark];
  return (
    <picture className={`app-picture ${className}`}>
      {atNight !== usual && <source media="(prefers-color-scheme: dark)" srcSet={atNight} />}
      <img src={usual} alt={alt} width={width} height={height} loading="lazy" decoding="async" />
    </picture>
  );
}
