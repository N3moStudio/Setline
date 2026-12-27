// A thumbnail uses the same articulated pose, camera and equipment as an actual
// frame in the corresponding loop. Favor characteristic phases over a neutral stance.
const phases = new Map();
function select(t, ids) {
  for (let i of ids) phases.set(i, t);
}
select(0, [181]);
select(0.06, [18, 51, 68, 177, 347]);
select(0.08, [7, 92, 233, 250]);
select(0.115, [4]);
select(
  0.15,
  [55, 56, 73, 75, 136, 169, 218, 219, 239, 270, 285, 293, 311, 321, 332, 391, 400, 416, 420, 428, 429],
);
select(
  0.17,
  [
    20, 21, 22, 23, 24, 25, 93, 94, 95, 96, 115, 117, 118, 167, 173, 192, 211, 247, 254, 264, 341, 376,
    412,
  ],
);
select(0.19, [16, 49, 74, 116, 155, 198, 317, 349, 402, 435]);
select(
  0.23,
  [
    43, 58, 83, 111, 147, 152, 226, 227, 253, 262, 265, 272, 276, 279, 313, 333, 338, 340, 403, 406,
    411, 433,
  ],
);
select(
  0.24,
  [
    2, 14, 15, 26, 27, 28, 29, 32, 35, 37, 47, 60, 81, 110, 120, 139, 142, 153, 154, 156, 166, 184, 186,
    195, 208, 216, 221, 224, 225, 235, 236, 241, 271, 315, 316, 334, 365, 373, 380, 405, 439, 440, 441,
  ],
);
select(0.26, [12, 36, 85, 124, 203, 214, 223, 266, 289, 302, 308, 324, 344, 381, 421]);
select(
  0.38,
  [
    3, 8, 19, 39, 64, 69, 70, 72, 78, 80, 82, 98, 99, 102, 122, 130, 131, 132, 133, 137, 141, 149, 150,
    161, 162, 163, 164, 165, 174, 176, 189, 210, 217, 228, 237, 251, 255, 268, 269, 280, 281, 290, 291,
    300, 303, 304, 312, 352, 353, 354, 356, 357, 362, 363, 364, 382, 384, 385, 386, 387, 407, 408, 410,
    436, 446,
  ],
);
select(
  0.385,
  [
    41, 42, 50, 57, 88, 89, 90, 91, 97, 104, 107, 114, 121, 138, 140, 148, 151, 185, 191, 201, 246, 257,
    284, 294, 295, 296, 314, 328, 355, 366, 392, 396, 409, 422, 425, 426, 431, 434, 444,
  ],
);
select(0.41, [45, 190]);
select(
  0.46,
  [
    30, 65, 79, 86, 101, 109, 135, 168, 175, 183, 187, 194, 197, 234, 244, 249, 278, 283, 288, 307, 320,
    327, 343, 350, 374, 377, 383, 388, 397, 430, 442, 450,
  ],
);
select(
  0.47,
  [
    13, 38, 59, 67, 105, 113, 125, 126, 127, 128, 129, 170, 179, 193, 206, 212, 213, 215, 220, 242, 252,
    259, 263, 322, 348, 372, 399, 417, 443,
  ],
);
select(0.855, [44]);

function iconTime(id, frames) {
  return Math.round((phases.get(id) ?? 0.31) * frames) / frames;
}

// Slightly deepen the lightest materials to retain contrast at 32–44 points.
function iconTone(color) {
  if (color >> 16 < 170 || ((color >> 8) & 255) < 165) return color;
  const r = (color >> 16) - 31,
    g = ((color >> 8) & 255) - 29,
    b = (color & 255) - 21;
  return (r << 16) | (g << 8) | b;
}

// A square bounding box clips diagonally opposed extremities in the circular
// mask. Fit support planes to the projected ellipsoids, cylinders and boxes.
function iconFrame(parts, bounds, size) {
  let x = (bounds[0] + bounds[2]) / 2,
    y = (bounds[1] + bounds[3]) / 2;
  const edges = Array.from({ length: 64 }, (_, i) => {
    const angle = (2 * Math.PI * i) / 64,
      u = Math.cos(angle),
      v = Math.sin(angle);
    const project = (a) => u * a[0] + v * a[1];
    let extent = -Infinity;
    for (const [shape, , center, A, B, D] of parts) {
      if (shape === 3) continue; // Ground shadow.
      const a = project(A),
        b = project(B),
        d = project(D);
      const radius =
        shape === 0
          ? Math.hypot(a, b, d)
          : shape === 1
            ? Math.hypot(a, b) + Math.abs(d)
            : Math.abs(a) + Math.abs(b) + Math.abs(d);
      extent = Math.max(extent, project(center) + radius);
    }
    return { u, v, extent };
  });
  function radius(cx, cy) {
    let r = 0;
    for (const { u, v, extent } of edges) r = Math.max(r, extent - cx * u - cy * v);
    return r;
  }
  let best = radius(x, y);
  for (let delta = best / 4; delta > 0.0005; delta /= 2) {
    const cx = x,
      cy = y;
    for (let i = 0; i < 16; i++) {
      const q = (2 * Math.PI * i) / 16;
      const px = cx + delta * Math.cos(q),
        py = cy + delta * Math.sin(q);
      const r = radius(px, py);
      if (r < best) {
        x = px;
        y = py;
        best = r;
      }
    }
  }
  const scale = (0.451 * size) / best;
  return { scale, offset: [size / 2 - x * scale, size / 2 - y * scale, 0] };
}
module.exports = { iconTime, iconTone, iconFrame };
