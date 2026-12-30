import type { ReactNode } from "react";
import { SKIES, type SkyName } from "../lib/sky";

/** Holds one version for each sky. The styles show the right one, so nothing jumps while the page starts. */
export function BySky({ children }: { children: (sky: SkyName) => ReactNode }) {
  return SKIES.map((sky) => (
    <div key={sky} className={`by-sky by-${sky}`}>
      {children(sky)}
    </div>
  ));
}
