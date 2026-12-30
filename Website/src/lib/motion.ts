import { useEffect, useState, useSyncExternalStore, type RefObject } from "react";

/*
 * What moves by itself stops for two reasons: the reader has pressed "pause" (`html[data-still]`), or their system
 * asks for less motion. A script in the head sets `html.moves` when motion is welcome, and only then do the styles
 * hide what is going to come in. So without a script everything simply stands there.
 */
const CALM = "(prefers-reduced-motion: reduce)";
const listeners = new Set<() => void>();
const root = () => document.documentElement;
export const isPaused = () => root().hasAttribute("data-still");

function subscribe(listener: () => void) {
  const calm = window.matchMedia(CALM);
  listeners.add(listener);
  calm.addEventListener("change", listener);
  return () => {
    listeners.delete(listener);
    calm.removeEventListener("change", listener);
  };
}

export function togglePause() {
  root().toggleAttribute("data-still");
  for (const listener of listeners) listener();
}

export const usePaused = () => useSyncExternalStore(subscribe, isPaused, () => false);
export const useStill = () =>
  useSyncExternalStore(
    subscribe,
    () => isPaused() || window.matchMedia(CALM).matches,
    () => true,
  );

/** Whether the element can be seen at the moment. */
export function useInView(ref: RefObject<Element | null>, margin = "0px") {
  const [isInView, setIsInView] = useState(false);
  useEffect(() => {
    if (!ref.current) return;
    const watcher = new IntersectionObserver(([entry]) => setIsInView(entry.isIntersecting), { rootMargin: margin });
    watcher.observe(ref.current);
    return () => watcher.disconnect();
  }, [ref, margin]);
  return isInView;
}

/** Everything with `data-enter` gets `data-in` when it is first seen. The styles do the rest. */
export function useEntrances() {
  useEffect(() => {
    const watcher = new IntersectionObserver(
      (entries) => {
        for (const { isIntersecting, target } of entries) {
          if (!isIntersecting) continue;
          target.setAttribute("data-in", "");
          watcher.unobserve(target);
        }
      },
      { rootMargin: "0px 0px -12% 0px" },
    );
    for (const element of document.querySelectorAll("[data-enter]")) watcher.observe(element);
    // See index.html: from now on the page takes care of what is hidden.
    root().setAttribute("data-ready", "");
    return () => watcher.disconnect();
  }, []);
}

/** A finger that comes down may only want to scroll the page. It wants something here once it goes sideways. */
export const isAside = (x: number, y: number) => Math.abs(x) >= 8 && Math.abs(x) >= Math.abs(y);

/** Calls `draw` with 0 to 1 until the time is over. Returns what stops it. */
export function animate(milliseconds: number, draw: (share: number) => void) {
  const start = performance.now();
  let frame = requestAnimationFrame(function step(now) {
    const share = Math.min(1, Math.max(0, now - start) / milliseconds);
    draw(share);
    if (share < 1) frame = requestAnimationFrame(step);
  });
  return () => cancelAnimationFrame(frame);
}

export const easeInOut = (t: number) => (t < 0.5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2);
export const easeOut = (t: number) => 1 - (1 - t) ** 3;
