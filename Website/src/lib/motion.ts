import { useEffect, useRef, useState, useSyncExternalStore, type PointerEvent, type RefObject } from "react";

/*
 * What moves by itself stops for two reasons: the reader has pressed "pause" (`html[data-still]`), or their system
 * asks for less motion. A script in the head sets `html.moves` when motion is welcome, and only then do the styles
 * hide what is going to come in. So without a script everything simply stands there.
 */
const CALM = "(prefers-reduced-motion: reduce)";
const listeners = new Set<() => void>();
const root = () => document.documentElement;
const isPaused = () => root().hasAttribute("data-still");
export const isStill = () => isPaused() || window.matchMedia(CALM).matches;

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
export const useStill = () => useSyncExternalStore(subscribe, isStill, () => true);
/** Not before the page's script runs. Until then a control would move and nothing beside it. */
export const useStarted = () =>
  useSyncExternalStore(
    subscribe,
    () => true,
    () => false,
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

/** Tells of every event of a pointer whether it is meant for the element: a finger's only once it goes aside or lifts. */
export function useMeant() {
  const finger = useRef<[x: number, y: number]>(undefined);
  return ({ type, pointerType, clientX, clientY }: PointerEvent) => {
    if (type === "pointerdown") finger.current = pointerType === "mouse" ? undefined : [clientX, clientY];
    if (type === "pointercancel") return false;
    if (finger.current && type !== "pointerup") {
      if (!isAside(clientX - finger.current[0], clientY - finger.current[1])) return false;
      finger.current = undefined;
    }
    return true;
  };
}

/** Calls `draw` with 0 to 1 until the time is over. Returns what stops it. */
export function animate(milliseconds: number, draw: (share: number) => void) {
  const start = performance.now();
  let isOver = false;
  let frame = requestAnimationFrame(function step(now) {
    const share = Math.min(1, Math.max(0, now - start) / milliseconds);
    draw(share);
    // It may have been stopped by what it has just drawn.
    if (share < 1 && !isOver) frame = requestAnimationFrame(step);
  });
  return () => {
    isOver = true;
    cancelAnimationFrame(frame);
  };
}

export const easeInOut = (t: number) => (t < 0.5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2);
export const easeOut = (t: number) => 1 - (1 - t) ** 3;
