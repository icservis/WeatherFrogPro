# The clouds of the sky

Paints lit clouds from numbers alone. No box of cloud is kept: every ray asks for the cloud where it is and from there towards the light, on the graphics chip, with code compiled at the start (`Air.swift`). That takes two to five seconds for a picture and keeps the small heads on the large ones sharp.

```sh
xcrun swiftc -O Tools/sky/air/*.swift -o /tmp/air
Tools/sky/air/paint.sh /tmp/air            # all pictures of the catalogue again
Tools/sky/air/paint.sh /tmp/air Cumulus,Fog  # only these
RAYS=128 Tools/sky/air/paint.sh /tmp/air Cumulus  # a quick, grainy one
WIDGETS=1 Tools/sky/air/paint.sh /tmp/air  # half as large, into the catalogue of the widgets
/tmp/air veil /tmp/try seed=3              # one to look at: try.heic, try.png, try-look.png
```

`paint.sh` holds the words with which each picture was made.

Kinds:

- `cumulus` (`Cumulus.swift`): fair weather clouds. Their large masses are said by hand (`masses=right,down,radius[,back]/…`), for they are the composition; smaller heads grow on them. Then light is followed through the cloud as droplets throw it about, so heads, hollows and the burning edge come of themselves. `key` is the direction of the light on this side, `rear` that of the sun behind, `rays` how many paths a point gets, `heads` and `small` how many balls grow on a ball, `skin` and `lumps` the relief on them, `melt` how far one ball flows into the next, `lee` how torn it is here and there, `fray` how torn on the side away from the light, `sunTone` under 1 lifts the middle lights. About 20 seconds with 768 rays.
- `cirrus` (`Cirrus.swift`): brushed ice. Only its thickness, the app gives it one colour.
- `roof`: a layer from below in the world itself, for a closed or broken sky: dark bellies side by side, light where it is thin between them. The last sixth of the picture passes over into the first, so it repeats from left to right. `cover` at 0.7 is closed, at 0.55 broken; `foot` 1 lays another, bright layer above it, 0 leaves the holes open; from `high` degrees above the horizon at the upper edge to `low` at the lower one. Those whose names end in `Large` are the same skies with more pixels, for the high skies of wide windows, and have the same `rows`
- `veil`: fog, repeats from left to right

The picture holds lights, not colours: red the sun from the side (`sun`, `key`), green the open sky (for a roof the openness towards the land), blue what shines through from behind, alpha the thickness. Each is spread from the darkest to the brightest part, so that in the app (`AirLights`) `base` is the darkest colour that can come out and `base` with all three added the brightest. `bright` is the share of the picture that stays under that.

All of them are painted sharp and then softened by `blur` pixels, as clouds far behind a pane. `paint.sh` says how much for each, so that on a phone's page they are all as soft; it is a share of the picture, so a cloud keeps its look wherever it is shown larger or smaller. What falls, the stars and the lightning are drawn in the app and stay sharp. `BLUR=0 Tools/sky/air/paint.sh /tmp/air` paints the sharp ones.

For `roof` and `veil` the tool also prints `rows`: what each eighth of the height holds on the whole. They stand in `AirRows` of the app (`SkyTones.swift`), which tells the colours of a sky without its pictures. Whoever paints one of the four anew writes them there again.

Other values: `size`, `seed`, `lumps`, `billows` (heads on the skin), `wisps` (how torn), `density`, `soft` (width of the edge), `reach` (how deep the sun goes), `depth`, `thick` (of the roof), `lean`, `steps`, `quality`, and for the third file `base`, `light`, `shade`, `back`, `top`, `bottom`.
