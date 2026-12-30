// Written by scripts/art.py, do not edit. The boxes are percentages of the whole picture.
import edge from "./edge.webp";
import edgeAsleep from "./edge-asleep.webp";
import edgeBase from "./edge-base.webp";
import eyesClosed from "./eyes-closed.webp";
import eyesHalf from "./eyes-half.webp";
import eyesOpen from "./eyes-open.webp";
import finger0 from "./finger-0.webp";
import finger1 from "./finger-1.webp";
import finger2 from "./finger-2.webp";
import finger3 from "./finger-3.webp";
import finger4 from "./finger-4.webp";
import finger5 from "./finger-5.webp";
import waiting from "./waiting.webp";
import waitingBase from "./waiting-base.webp";
import waitingFinger1 from "./waiting-finger-1.webp";
import waitingFinger2 from "./waiting-finger-2.webp";
import waitingFinger3 from "./waiting-finger-3.webp";
import waitingFinger4 from "./waiting-finger-4.webp";
import waitingLidsClosed from "./waiting-lids-closed.webp";
import waitingLidsHalf from "./waiting-lids-half.webp";

export const edgeFrog = {
  width: 1272,
  height: 384,
  whole: edge,
  asleep: edgeAsleep,
  base: edgeBase,
  layers: {
    eyesOpen: {
      src: eyesOpen,
      left: 23.5849,
      top: 0,
      width: 50.4717,
      height: 59.8958,
    },
    eyesHalf: {
      src: eyesHalf,
      left: 23.5849,
      top: 0,
      width: 50.4717,
      height: 59.8958,
    },
    eyesClosed: {
      src: eyesClosed,
      left: 23.5849,
      top: 0,
      width: 50.4717,
      height: 59.8958,
    },
    finger0: {
      src: finger0,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
    finger1: {
      src: finger1,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
    finger2: {
      src: finger2,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
    finger3: {
      src: finger3,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
    finger4: {
      src: finger4,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
    finger5: {
      src: finger5,
      left: 79.0881,
      top: 57.2917,
      width: 19.3396,
      height: 40.625,
    },
  },
} as const;

export const waitingFrog = {
  width: 474,
  height: 653,
  whole: waiting,
  base: waitingBase,
  layers: {
    finger1: {
      src: waitingFinger1,
      left: 37.5527,
      top: 26.9525,
      width: 23.6287,
      height: 5.513,
    },
    finger2: {
      src: waitingFinger2,
      left: 39.2405,
      top: 28.7902,
      width: 21.519,
      height: 10.7198,
    },
    finger3: {
      src: waitingFinger3,
      left: 46.4135,
      top: 30.9342,
      width: 17.7215,
      height: 9.4946,
    },
    finger4: {
      src: waitingFinger4,
      left: 52.7426,
      top: 32.1593,
      width: 15.6118,
      height: 9.4946,
    },
    lidsHalf: {
      src: waitingLidsHalf,
      left: 10.9705,
      top: 0.3063,
      width: 54.0084,
      height: 16.2328,
    },
    lidsClosed: {
      src: waitingLidsClosed,
      left: 10.9705,
      top: 0.3063,
      width: 54.0084,
      height: 16.2328,
    },
  },
} as const;
