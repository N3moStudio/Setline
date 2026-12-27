# Setline motion renderer

Run these commands from Tools/Motion with Node 20+, a C++17 compiler and FFmpeg with libx264. The phone plays the checked-in assets locally and needs none of these dependencies.

```sh
c++ -std=c++17 -O3 draw.cpp -o draw
node test.js
P=3 W=320 H=208 node render.js 22 168
node render.js 22 168
```

Exercise numbers are one-based positions in Resources/Art/Exercises.json. Keep the order stable and update the assignment and motion tables together if it changes. The preview command renders three poses per exercise under previews/. The last command renders the full loops into a local Studio directory.

To rebuild every clip, run `seq 1 451 | xargs -P 3 -n 5 node render.js` followed by `node inventory.js`. Review the output before copying Studio into Resources. Use `ICON=1 AA=3 node render.js 1` for a square icon of an added movement. Validate with `python3 ../check.py` and `python3 ../check_frames.py` after copying. Keep existing icons for historical references.

The rig uses metres with positive x forward, y up and z toward the side camera. Each movement module computes a frame from normalized time. The renderer fits one camera across the full loop, shades the articulated model and equipment, and samples a poster directly from the encoded stream.
