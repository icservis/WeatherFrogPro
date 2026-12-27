# How the prototype was made

- `layers.py`: cuts the branch frog's eye frames and the stopwatch frog (dial, two hands, two feet) from the 2013 images, and repairs the dial behind the hands.
- `sit.py`: prepares the crouching frog and softens its shadow at the image edge. Takes the path of `Assets/zaba.png` from the 2014 repository.
- `waiting.py`: cuts four drumming fingers and one cheek finger from the waiting frog, rebuilds the watch rim, chin and cheek behind them, and fits the branch frog's painted lids in this frog's green. Starts from `watch-before.webp`, the output of `layers.py`.
- `elbow.py`: removes a pale smudge beside the branch frog's right elbow.
- `index.src.html` + `sample.json`: the page before and after its data is filled in (`/*DATA*/null` is replaced by the JSON). Forecast data from MET Norway, CC BY 4.0.

The scripts read and write a work folder of their own, named by the environment variable `FROG_WORK`. It holds the files extracted from the old repository's history in `legacy2014/`, `dl/` and `art/`, and what the scripts make in `art/`, `page/` and `unused/`. Run with `FROG_WORK=<folder> uv run --with pillow --with numpy --with scipy python <script>`.
