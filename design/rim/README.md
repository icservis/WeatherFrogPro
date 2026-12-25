# The moving frog: what was cut from which drawing

Nothing here is redrawn. Pixels of the 2013 drawings are kept, moved, or carried on into a gap. Run every script from anywhere with

    uv run --with pillow --with numpy --with scipy design/rim/<script>

in the order below. `sounds.py` needs only `--with numpy`. The scripts overwrite the pictures and sounds of the app.

| Script | Reads | Writes into `App/` |
|---|---|---|
| `cut-frog.py` | `open2.webp`, `close2.webp` of the study: the branch frog at twice its size | `FrogEdgeOpen`, `FrogEdgeAsleep` |
| `frames.py` | `FrogEdgeOpen`; the eyes of `frog-mid@2x.png` and `frog-close@2x.png` in `../originals` | `FrogEdgeHalf`, `FrogEdgeClosed`, `FrogEdgeFinger1` to `5` |
| `waiting.py` | the app's `WaitingFrog`; watch, fingers and lids of the study | `FrogWaitingBase`, `FrogWaitingFinger1` to `4`, `FrogWaitingLidsHalf`, `FrogWaitingLidsClosed` |
| `sounds.py` | the formulas of `sounds.js` | `Sounds/croak.caf`, `drip.caf`, `tick.caf` |

## The frog on the edge

All pictures are 848 x 256 pixels, shown as 424 x 128 points, with the chin 93.5 points below the top.

- **Eyes.** The nostrils and the mouth sit about a pixel apart in the three drawings, so whole pictures would twitch with every blink. Only an oval around each eye is taken from the half-open and the closed drawing. Everything outside it is `FrogEdgeOpen`, pixel for pixel. The sleeping frog uses `FrogEdgeClosed` too, so that he can blink without a twitch.
- **Finger.** The long finger of the hand on the right is bent about its knuckle: the pixels turn by up to 6 degrees at the tip and not at all at the knuckle, so nothing is cut off and no gap opens. Dark finger and orange finger lie on each other in the drawing and move as one.
- **Left out: looking aside.** The pupil touches the outer rim of the eye. Moved, it would leave a gap that no drawing fills.

## The waiting frog

All layers are 474 x 653 pixels like `WaitingFrog`, which is shown untouched while no finger moves. The study worked on the 768 x 1024 original; `SCALE`, `LEFT` and `TOP` in the script bring its layers onto the app's picture.

- **Fingers.** Behind the four fingers the study carried on the rim of the watch and the chin. The colours of that fill are shifted until they meet the picture around it. Everything the fingers do not cover is `WaitingFrog`, with the palm, the red hand and the marks of the dial.
- **No jump.** Base and fingers keep the Adobe RGB of `WaitingFrog`, whose green sRGB cannot hold. The soft edge of each finger is worked out so that the layers, with every finger down, give `WaitingFrog` again. The script prints how far they are off, and `FrogFilesTests` checks it. What is left lies in the seam between the first two fingers: three pixels, up to 20 of 255.
- **Lids.** The painted lids of the branch frog in the green of this one, from the study, drawn out over the last pixels of the eye. The half-open pair is the closed one with a gap.
- **Left as they are:** the red hands, the dial, the feet and the hand at his cheek. The study moved some of them, but for that it had to paint part of the dial anew.

## Sounds

`croak`, `drip` (the study's "rain") and `tick` (one of its three) at the study's own levels, with the croak held below -14 dB. The noise in `tick` comes from a fixed seed, so every run writes the same file.
