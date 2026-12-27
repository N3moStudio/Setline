const {
  Pose,
  add,
  sub,
  mul,
  mix,
  dir,
  unit,
  sin,
  cos,
  clamp,
  smooth,
  cycle,
  len,
  perp,
  dot,
  cross,
  rows,
} = require('./rig');
const X = [1, 0, 0],
  Y = [0, 1, 0],
  Z = [0, 0, 1];
const colors = {
  dark: 0x353e4e,
  pad: 0x3c4656,
  rail: 0xb2bdca,
  steel: 0x8996a4,
  line: 0x4b596a,
  blue: 0x4889af,
  red: 0xf6645c,
  body: 0xd6dae0,
  highlight: 0xf3645d,
  soft: 0xc1c9d4,
  medium: 0xd0d6de,
  light: 0xe3e6ea,
  short: 0x404c5e,
  sock: 0x778391,
  shoe: 0x344153,
  sole: 0x949fab,
};
function render(p) {
  let parts = [],
    rad = 0;
  const color = (c) => (typeof c == 'number' ? c : (colors[c] ?? colors.rail));
  const shape = (k, col, o, x, y, z) => parts.push([k, color(col), o, x, y, z]);
  function sphere(o, r, c = 'body') {
    shape(0, c, o, [r, 0, 0], [0, r, 0], [0, 0, r]);
  }
  function ell(o, x, y, z, rx, ry, rz, c) {
    shape(0, c, o, mul(x, rx), mul(y, ry), mul(z, rz));
  }
  function beam(k, a, b, r, c, h = 0, extra = 0, normal = Z) {
    let v = sub(b, a),
      l = len(v);
    if (l < 0.0001 || r < 0.00001) return;
    let axis = unit(v),
      n = perp(axis, normal),
      v2 = cross(axis, n);
    shape(k, c, mix(a, b, 0.5), mul(n, h || r), mul(v2, r), mul(axis, l * 0.5 + extra));
  }
  function rod(a, b, r, c) {
    beam(1, a, b, r, c);
  }
  function box(a, b, r, d, c) {
    beam(2, a, b, r / 2, c, d / 2);
  }
  function mass(a, b, r, c, h = 0, extra = 0.02, n = Z) {
    beam(0, a, b, r, c, h, extra, n);
  }
  function padding(a, b, r, d, c) {
    let v = unit(sub(b, a)),
      n = perp(v),
      q = mul(n, -r * 0.5);
    box(add(a, q), add(b, q), r, d, c);
  }
  function axle(a, n, l, r, c) {
    rod(add(a, mul(n, -l / 2)), add(a, mul(n, l / 2)), r, c);
  }
  function disk(a, n, r, l = 0.057) {
    axle(a, n, l, r, 'dark');
    axle(a, n, l + 0.003, r * 0.86, 0x465160);
    axle(a, n, l + 0.005, r * 0.76, 0x373f4b);
    axle(a, n, l + 0.012, r * 0.29, 0x606b79);
    axle(a, n, l + 0.021, r * 0.151, 'steel');
  }
  function weights(a, b, r, w) {
    let n = unit(sub(b, a)),
      o = mix(a, b, 0.5);
    if (len(n) < 0.01) n = Z;
    axle(o, n, w, 0.016, 'steel');
    if (r > 0)
      for (let i of [-1, 1]) {
        let x = add(o, mul(n, i * (w / 2 - 0.132)));
        disk(x, n, r, r * 0.38);
        axle(add(x, mul(n, i * 0.038)), n, 0.184, 0.025, 'steel');
      }
  }
  function dumbbell(o, n, k = 1) {
    n = unit(n);
    if (len(n) < 0.1) n = Z;
    axle(o, n, 0.277 * k, 0.016 * k, 'steel');
    for (let i of [-1, 1]) {
      let center = add(o, mul(n, i * 0.114 * k));
      axle(center, n, 0.073 * k, 0.088 * k, 'dark');
      axle(center, n, 0.076 * k, 0.075 * k, 0x546070);
      axle(center, n, 0.081 * k, 0.064 * k, 0x344052);
      axle(center, n, 0.084 * k, 0.018 * k, 'steel');
    }
  }
  function kettle(o, d, k) {
    d = unit(d);
    let a = perp(d, Z),
      bottom = add(o, mul(d, 0.16 * k));
    sphere(bottom, 0.096 * k, 'dark');
    let f = (s) => add(o, mul(a, k * s * 0.072));
    rod(f(-1), f(1), 0.014 * k, 'dark');
    for (let i of [-1, 1]) rod(f(i), add(bottom, mul(a, k * i * 0.054)), 0.015 * k, 'dark');
  }
  function bench(a, b, width) {
    if (a[0] > b[0]) [a, b] = [b, a];
    padding(a, b, 0.087, width, 'pad');
    for (let t of [0.14, 0.86]) {
      let point = mix(a, b, t),
        foot = [point[0], 0.031, point[2]];
      box(foot, add(point, [0, -0.055, 0]), 0.059, 0.078, 'rail');
      rod(add(foot, [0, 0, -width * 0.77]), add(foot, [0, 0, width * 0.77]), 0.032, 'steel');
    }
  }
  for (let [key, ...args] of p.props) {
    const fn = {
      rod,
      box,
      ball: sphere,
      db: dumbbell,
      bar: weights,
      kb: kettle,
      bench,
      plate: (o, r, n) => disk(o, unit(n), r),
    };
    fn[key](...args);
  }
  let target = p.row.target;
  let tone = (group, c = 'body') => (group.split('|').includes(target) ? 'highlight' : c);
  let U = p.up,
    F = p.front,
    R = p.side,
    B = p.right,
    H = p.h,
    C = p.c,
    PF = unit(cross(U, B));
  function point(o, x, y, z = 0) {
    return add(o, mul(F, x), mul(U, y), mul(R, z));
  }
  function core(x, y, z = 0) {
    return point(H, x, y, z);
  }
  const atop = (o, x, y, z, rx, ry, rz, c) => ell(point(o, x, y, z), F, U, R, rx, ry, rz, c);
  // Trunk, abdominal wall and ribcage.
  atop(H, -0.006, 0.2, 0, 0.105, 0.218, 0.142, 'soft');
  atop(H, -0.005, 0.36, 0, 0.123, 0.204, 0.184, 'medium');
  atop(H, -0.018, 0.46, 0, 0.113, 0.12, 0.2, 'body');
  for (let i of [-1, 1]) {
    mass(
      core(-0.093, 0.24, 0.08 * i),
      core(-0.076, 0.495, 0.128 * i),
      0.043,
      tone('Back|Lats|Upper back'),
      0.065,
      0.025,
      R,
    );
    mass(
      core(-0.128, 0.404, 0.039 * i),
      core(-0.066, 0.547, 0.152 * i),
      0.041,
      tone('Back|Upper back|Traps'),
      0.061,
      0.032,
      R,
    );
    mass(
      core(-0.089, 0.1, 0.048 * i),
      core(-0.109, 0.296, 0.049 * i),
      0.027,
      tone('Lower back|Back', 'medium'),
      0.044,
      0.029,
      R,
    );
    mass(
      core(0.058, 0.134, 0.1 * i),
      core(0.08, 0.32, 0.115 * i),
      0.03,
      tone('Obliques', 'medium'),
      0.034,
      0.015,
      R,
    );
    atop(H, 0.101, 0.448, 0.086 * i, 0.047, 0.081, 0.093, tone('Chest', 'light'));
    for (let a = 0; a < 3; a++)
      atop(
        H,
        0.089 + 0.012 * a,
        0.18 + 0.074 * a,
        0.037 * i,
        0.017,
        0.041,
        0.035,
        tone('Abs|Core', 0xd4d9e1),
      );
    let s = p.shoulder(i);
    mass(point(C, -0.016, 0.054, 0.038 * i), s, 0.048, tone('Traps|Upper back'), 0.062, 0.022, F);
    mass(point(C, 0.066, -0.015, 0.04 * i), s, 0.031, 'light', 0.035, 0.01, F);
  }
  // Neck and simplified, unidentifiable face.
  let NU = add(mul(U, cos(p.headTilt)), mul(F, sin(p.headTilt))),
    NF = unit(cross(NU, R));
  if (p.headTilt === 0) NF = F;
  let neck = point(C, 0.014, 0.055),
    head = add(neck, mul(NU, 0.151), mul(NF, 0.024));
  mass(C, add(head, mul(NU, -0.058)), 0.067, tone('Neck', 'medium'), 0.059, 0.025, R);
  let face = (x, y, z = 0) => add(head, mul(NF, x), mul(NU, y), mul(R, z));
  function skull(x, y, z, rx, ry, rz, c) {
    ell(face(x, y, z), NF, NU, R, rx, ry, rz, c);
  }
  skull(-0.009, 0.007, 0, 0.105, 0.119, 0.086, 'light');
  skull(0.038, -0.048, 0, 0.068, 0.078, 0.072, 'body');
  skull(0.096, -0.025, 0, 0.022, 0.028, 0.016, 'medium');
  skull(0.062, -0.095, 0, 0.034, 0.031, 0.042, 'body');
  for (let i of [-1, 1]) skull(-0.005, -0.021, 0.081 * i, 0.019, 0.027, 0.011, 'medium');
  // Athletic shorts.
  ell(H, PF, U, B, 0.118, 0.126, 0.17, 'short');
  ell(add(H, mul(U, 0.076)), PF, U, B, 0.107, 0.064, 0.143, 'short');
  axle(add(H, mul(U, 0.109)), U, 0.036, 0.126, 0x303b4a);
  for (let i of [-1, 1]) {
    let S = p.shoulder(i),
      E = p.elbow(i),
      W = p.hand(i),
      A = p.hip(i),
      K = p.knee(i),
      T = p.ankle(i);
    let thigh = unit(sub(K, A)),
      shank = unit(sub(T, K)),
      arm = unit(sub(E, S)),
      fore = unit(sub(W, E));
    let away = mul(B, i),
      outside = mul(R, i);
    let quadDir = perp(thigh, PF),
      fit = perp(thigh, away);
    let ham = unit(sub(K, T));
    if (len(sub(thigh, shank)) > 0.22 && dot(thigh, shank) < 0.98) quadDir = perp(thigh, ham);
    // Some movements have a known bend plane even when the limb is fully
    // extended. Its direction cannot be inferred from collinear joints.
    if (p.j[i].quadForward) quadDir = perp(thigh, p.j[i].quadForward);
    // Sartorius, quadriceps and hamstrings emerge below the hem.
    mass(A, K, 0.084, 'soft', 0.077, 0.04, fit);
    mass(
      add(mix(A, K, 0.19), mul(quadDir, 0.052)),
      add(mix(A, K, 0.88), mul(quadDir, 0.04)),
      0.047,
      tone('Legs|Quads', 'body'),
      0.064,
      0.02,
      fit,
    );
    mass(
      add(mix(A, K, 0.32), mul(fit, 0.053)),
      add(mix(A, K, 0.77), mul(fit, 0.045)),
      0.047,
      tone('Legs|Quads', 'medium'),
      0.028,
      0.025,
      fit,
    );
    mass(
      add(mix(A, K, 0.22), mul(quadDir, -0.053)),
      add(mix(A, K, 0.82), mul(quadDir, -0.037)),
      0.04,
      tone('Hamstrings', 'medium'),
      0.064,
      0.018,
      fit,
    );
    if (target === 'Adductors')
      mass(
        add(mix(A, K, 0.22), mul(fit, -0.056)),
        add(mix(A, K, 0.72), mul(fit, -0.04)),
        0.049,
        'highlight',
        0.031,
        0.023,
        fit,
      );
    let hem = mix(A, K, 0.39);
    mass(add(A, mul(thigh, -0.046)), hem, 0.116, 'short', 0.099, 0.044, fit);
    beam(1, mix(A, K, 0.18), hem, 0.11, 'short', 0.091, 0, fit);
    beam(1, mix(A, K, 0.36), mix(A, K, 0.404), 0.1105, 0x344051, 0.092, 0, fit);
    ell(
      add(A, mul(PF, -0.062), mul(U, 0.012), mul(away, -0.014)),
      PF,
      U,
      B,
      0.102,
      0.111,
      0.092,
      tone('Glutes', 'short'),
    );
    sphere(K, 0.063, 'body');
    let shinFront = perp(shank, p.j[i].shinForward ?? quadDir);
    mass(add(K, mul(shank, 0.028)), add(T, mul(shank, -0.02)), 0.054, 'medium', 0.048, 0.05, away);
    beam(1, mix(K, T, 0.52), T, 0.036, 'medium');
    mass(
      add(mix(K, T, 0.12), mul(shinFront, -0.039)),
      add(mix(K, T, 0.62), mul(shinFront, -0.036)),
      0.04,
      tone('Calves'),
      0.053,
      0.028,
      away,
    );
    mass(
      add(mix(K, T, 0.09), mul(shinFront, 0.028)),
      add(mix(K, T, 0.83), mul(shinFront, 0.02)),
      0.024,
      'body',
      0.035,
      0.021,
      away,
    );
    sphere(T, 0.039, 'medium');
    let angle = p.j[i].foot,
      fx = [cos(angle), sin(angle), 0],
      fy = [-sin(angle), cos(angle), 0];
    let f = (x, y) => add(T, mul(fx, x), mul(fy, y));
    mass(f(-0.028, -0.032), f(0.146, -0.059), 0.046, 'shoe', 0.051, 0.031, Z);
    mass(f(-0.012, -0.007), f(0.098, -0.045), 0.046, 'shoe', 0.045, 0.036, Z);
    mass(f(-0.045, -0.076), f(0.159, -0.076), 0.017, 'sole', 0.053, 0.022, Z);
    beam(1, mix(K, T, 0.86), mix(K, T, 0.985), 0.039, 'sock');
    // Deltoids, biceps, triceps, forearm.
    let ax = perp(arm, outside),
      bi = perp(arm, F);
    if (p.j[i].bicepsForward) bi = perp(arm, p.j[i].bicepsForward);
    else if (Math.abs(dot(arm, fore)) < 0.985) bi = perp(arm, fore);
    mass(S, E, 0.057, 'soft', 0.053, 0.033, ax);
    mass(
      add(mix(S, E, 0.21), mul(bi, 0.033)),
      add(mix(S, E, 0.82), mul(bi, 0.032)),
      0.031,
      tone('Biceps', 'light'),
      0.041,
      0.012,
      ax,
    );
    mass(
      add(mix(S, E, 0.16), mul(bi, -0.033)),
      add(mix(S, E, 0.84), mul(bi, -0.033)),
      0.034,
      tone('Triceps', 'body'),
      0.048,
      0.019,
      ax,
    );
    mass(mix(S, E, -0.04), mix(S, E, 0.28), 0.081, tone('Shoulders', 'light'), 0.077, 0.051, ax);
    sphere(S, 0.077, tone('Shoulders', 'body'));
    sphere(E, 0.046, 'medium');
    mass(mix(E, W, 0.08), mix(E, W, 0.78), 0.052, tone('Forearms|Grip', 'body'), 0.046, 0.036, ax);
    beam(1, mix(E, W, 0.41), W, 0.032, tone('Forearms|Grip', 'medium'));
    sphere(W, 0.036, 'medium');
    let knuckle = add(W, mul(fore, 0.034));
    mass(W, knuckle, 0.042, tone('Grip', 'body'), 0.036, 0.036, ax);
    if (p.overhand) {
      // Show the back of the hand above the grip, thumb curled below.
      mass(
        add(W, mul(fore, -0.041), mul(bi, 0.028)),
        add(W, mul(fore, 0.036), mul(bi, 0.029)),
        0.019,
        'light',
        0.035,
        0.01,
        ax,
      );
      sphere(add(W, mul(bi, -0.032), mul(fore, 0.014)), 0.022, 'soft');
    } else sphere(add(W, mul(bi, 0.028), mul(fore, 0.006)), 0.023, 'light');
  }
  return parts;
}
module.exports = render;
