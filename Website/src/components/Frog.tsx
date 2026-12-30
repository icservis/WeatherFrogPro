import { useEffect, useRef, useState } from "react";
import croak from "../assets/croak.mp3";
import { edgeFrog, waitingFrog } from "../assets/frog/layers";

type Layer = keyof typeof edgeFrog.layers;

const EYES: readonly [Layer, string][] = [
  ["eyesOpen", "frog-open"],
  ["eyesHalf", "frog-half"],
  ["eyesClosed", "frog-closed"],
];
const FINGERS = [0, 1, 2, 3, 4, 5] as const;

function Part({ layer, className }: { layer: Layer; className: string }) {
  const { src, left, top, width, height } = edgeFrog.layers[layer];
  return (
    <img
      src={src}
      alt=""
      className={className}
      style={{ left: `${left}%`, top: `${top}%`, width: `${width}%`, height: `${height}%` }}
    />
  );
}

/** The original frog, made of layers. The styles in `frog.css` let it blink, breathe and lift a finger. */
export function Frog({ isAsleep = false, className = "" }: { isAsleep?: boolean; className?: string }) {
  return (
    <span className={`frog ${className}`} aria-hidden="true">
      <span className="frog-body">
        {isAsleep ? (
          <img src={edgeFrog.asleep} alt="" className="inset-0 size-full" loading="lazy" />
        ) : (
          <>
            <img src={edgeFrog.base} alt="" className="inset-0 size-full" />
            {EYES.map(([layer, name]) => (
              <Part key={layer} layer={layer} className={name} />
            ))}
            {FINGERS.map((i) => (
              <Part key={i} layer={`finger${i}`} className={`frog-finger frog-finger-${i}`} />
            ))}
          </>
        )}
      </span>
    </span>
  );
}

function useCroak() {
  const sound = useRef<HTMLAudioElement>(null);
  return () => {
    sound.current ??= new Audio(croak);
    sound.current.volume = 0.4;
    sound.current.currentTime = 0;
    // A browser may refuse to play. Then the frog only moves.
    void sound.current.play().catch(() => {});
  };
}

/** Tapped, it blinks and croaks quietly, as in the app. */
export function TappableFrog({ label, className = "" }: { label: string; className?: string }) {
  const [taps, setTaps] = useState(0);
  const croaks = useCroak();

  function answer() {
    setTaps((count) => count + 1);
    croaks();
  }

  return (
    <button type="button" onClick={answer} aria-label={label} className={`frog-button ${className}`}>
      {/* A new key starts the blink again. */}
      <span
        key={taps}
        className={taps > 0 ? "is-tapped block" : "block"}
        onAnimationEnd={(event) => {
          if (event.animationName.startsWith("frog-tap")) event.currentTarget.classList.remove("is-tapped");
        }}
      >
        <Frog />
      </span>
    </button>
  );
}

/** It sleeps. Tapped, it opens its eyes and croaks, and after a while it sleeps again. */
export function SleepyFrog({ label }: { label: string }) {
  const [wakings, setWakings] = useState(0);
  const [isAwake, setIsAwake] = useState(false);
  const croaks = useCroak();

  useEffect(() => {
    if (!isAwake) return;
    const timer = setTimeout(() => setIsAwake(false), 5000);
    return () => clearTimeout(timer);
  }, [isAwake, wakings]);

  function wake() {
    setWakings((count) => count + 1);
    setIsAwake(true);
    croaks();
  }

  return (
    <button type="button" onClick={wake} aria-label={label} className="frog-button w-full">
      <Frog isAsleep={!isAwake} />
    </button>
  );
}

type WaitingLayer = keyof typeof waitingFrog.layers;

/** Knuckles in the pixels of the picture, and how far each finger is lifted at most, as in the app. */
const DRUMMING: readonly { layer: WaitingLayer; x: number; y: number; turn: number }[] = [
  { layer: "finger1", x: 279.8, y: 190.7, turn: 0.13 },
  { layer: "finger2", x: 278.2, y: 198.9, turn: 0.155 },
  { layer: "finger3", x: 293, y: 208.8, turn: 0.17 },
  { layer: "finger4", x: 311.2, y: 217.9, turn: 0.2 },
];

/** The original frog with the stopwatch. It drums on the glass and blinks. */
export function WaitingFrog({ alt, className = "" }: { alt: string; className?: string }) {
  const { layers, width, height, base } = waitingFrog;
  const box = ({ left, top, width, height }: (typeof layers)[WaitingLayer]) => ({
    left: `${left}%`,
    top: `${top}%`,
    width: `${width}%`,
    height: `${height}%`,
  });
  return (
    <span className={`frog frog-waiting ${className}`} role="img" aria-label={alt}>
      <img src={base} alt="" loading="lazy" className="inset-0 size-full" />
      {DRUMMING.map(({ layer, x, y, turn }, i) => {
        const own = layers[layer];
        const style = {
          ...box(own),
          transformOrigin: `${(((x / width) * 100 - own.left) / own.width) * 100}% ${(((y / height) * 100 - own.top) / own.height) * 100}%`,
          "--turn": `${turn}rad`,
          "--late": `${(3 - i) * 0.1}s`,
        };
        return <img key={layer} src={own.src} alt="" loading="lazy" className="waiting-finger" style={style} />;
      })}
      <img src={layers.lidsHalf.src} alt="" loading="lazy" className="frog-half" style={box(layers.lidsHalf)} />
      <img src={layers.lidsClosed.src} alt="" loading="lazy" className="frog-closed" style={box(layers.lidsClosed)} />
    </span>
  );
}
