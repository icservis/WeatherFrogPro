import { useSyncExternalStore } from "react";

export const SKIES = ["sun", "rain", "night", "frost"] as const;
export type SkyName = (typeof SKIES)[number];

/**
 * The sky stands on <html>, where a script in the head puts it before the first paint. So the page never flashes,
 * and the styles alone decide what is seen.
 */
const listeners = new Set<() => void>();
const root = () => document.documentElement;

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => void listeners.delete(listener);
}

export function chooseSky(sky: SkyName) {
  root().dataset.changed = "";
  root().dataset.sky = sky;
  for (const listener of listeners) listener();
}

export const useSky = () =>
  useSyncExternalStore(
    subscribe,
    () => root().dataset.sky as SkyName,
    () => "sun" as SkyName,
  );

export function setStill(isStill: boolean) {
  root().toggleAttribute("data-still", isStill);
}
