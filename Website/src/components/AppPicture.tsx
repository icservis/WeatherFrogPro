import type { Lang } from "../lib/site";

/** Real pictures of the app, made by `scripts/pictures.py`: `today-en-light.webp`, `today-en-dark.webp`. */
const files = import.meta.glob<string>("../assets/app/*.webp", { eager: true, import: "default" });
const find = (name: string) => files[`../assets/app/${name}.webp`];

export const SHOTS = {
  today: [804, 1748],
  day: [804, 1748],
  places: [804, 1748],
  ipad: [1200, 1600],
  mac: [2000, 1250],
} as const;
type Shot = keyof typeof SHOTS;

/** A picture that is still missing leaves no gap; `npm run ready` names it. */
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
  if (!light) return null;
  const [usual, atNight] = isSwapped ? [dark, light] : [light, dark];
  return (
    <picture className={className}>
      {atNight !== usual && <source media="(prefers-color-scheme: dark)" srcSet={atNight} />}
      <img src={usual} alt={alt} width={width} height={height} loading="lazy" decoding="async" />
    </picture>
  );
}
