const add = (a, ...xs) => xs.reduce((a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], a);
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, t) => [a[0] * t, a[1] * t, a[2] * t];
const mix = (a, b, t) => (typeof a == 'number' ? a + (b - a) * t : add(a, mul(sub(b, a), t)));
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
const len = (a) => Math.sqrt(dot(a, a)),
  unit = (a) => mul(a, 1 / (len(a) || 1)),
  sin = (a) => Math.sin((a * Math.PI) / 180),
  cos = (a) => Math.cos((a * Math.PI) / 180);
const dir = (d, l = 1, az = 0, i = 1) => [sin(d) * cos(az) * l, -cos(d) * l, sin(d) * sin(az) * i * l];
const clamp = (x, l = 0, h = 1) => Math.min(h, Math.max(l, x)),
  smooth = (x) => ((x = clamp(x)), x * x * (3 - 2 * x)),
  cycle = (t) => (1 - cos(t * 360)) / 2;
const reject = (a, n) => sub(a, mul(n, dot(a, n)));
function perp(n, y = [0, 1, 0]) {
  let r = reject(y, n);
  if (len(r) < 1e-6) r = reject(Math.abs(n[2]) < 0.85 ? [0, 0, 1] : [1, 0, 0], n);
  return unit(r);
}
function solve(root, goal, bend, a, b) {
  let d = sub(goal, root),
    n = len(d) > 1e-6 ? unit(d) : [0, -1, 0],
    L = clamp(len(d), Math.abs(a - b) + 0.0001, a + b),
    along = (L * L + a * a - b * b) / (2 * L);
  return [
    add(root, mul(n, along), mul(perp(n, bend), Math.sqrt(Math.max(0, a * a - along * along)))),
    add(root, mul(n, L)),
  ];
}
const rows = require('../../Resources/Art/Exercises.json').exercises,
  steps = rows.map((row) => row.steps);
class Pose {
  constructor(id, t) {
    this.id = id;
    this.row = rows[id - 1];
    this.name = this.row.name;
    this.steps = steps[id - 1];
    this.t = t;
    this.u = cycle(t);
    this.s = sin(360 * t);
    this.duration = 3.6;
    this.camera = 25;
    this.elevation = 9;
    this.props = [];
    this.headTilt = 0;
    this.body([0, 0.98, 0]);
  }
  body(hipCenter, tilt = 0, twist = 0, roll = 0) {
    this.h = hipCenter;
    this.tilt = tilt;
    this.twist = twist;
    this.roll = roll;
    let forward = [cos(tilt), -sin(tilt), 0],
      axis = [sin(tilt), cos(tilt), 0];
    this.up = add(mul(axis, cos(roll)), [0, 0, sin(roll)]);
    this.right = unit(cross(forward, this.up));
    this.front = add(mul(forward, cos(twist)), mul(this.right, sin(twist)));
    this.side = cross(this.front, this.up);
    this.c = add(this.h, mul(this.up, 0.55));
    this.j = {};
    for (let i of [-1, 1]) {
      this.j[i] = {
        hip: add(this.h, mul(this.right, 0.1 * i)),
        shoulder: add(this.c, mul(this.side, 0.2 * i)),
      };
      this.stride(i, 5, -5);
      this.limb(i, -6, 12, 4);
    }
    return this;
  }
  hip(i) {
    return this.j[i].hip;
  }
  shoulder(i) {
    return this.shrug ? add(this.j[i].shoulder, mul(this.up, this.shrug)) : this.j[i].shoulder;
  }
  elbow(i) {
    return this.j[i].elbow;
  }
  hand(i) {
    return this.j[i].hand;
  }
  knee(i) {
    return this.j[i].knee;
  }
  ankle(i) {
    return this.j[i].ankle;
  }
  arm(i, e, w) {
    Object.assign(this.j[i], { elbow: e, hand: w });
    return w;
  }
  leg(i, k, a, f = 0) {
    Object.assign(this.j[i], { knee: k, ankle: a, foot: f });
    return a;
  }
  foot(i, f) {
    this.j[i].foot = f;
  }
  reach(i, w, b = [-1, 0, 0]) {
    return this.arm(i, ...solve(this.shoulder(i), w, b, 0.32, 0.29));
  }
  plant(i, a, b = [1, 0, 0], f = 0) {
    return this.leg(i, ...solve(this.hip(i), a, b, 0.46, 0.45), f);
  }
  limb(i, a, b, z = 0) {
    let e = add(this.shoulder(i), dir(a, 0.32, z, i));
    return this.arm(i, e, add(e, dir(b, 0.29, z, i)));
  }
  stride(i, a, b, f = 0, z = 0) {
    let k = add(this.hip(i), dir(a, 0.46, z, i));
    return this.leg(i, k, add(k, dir(b, 0.45, z, i)), f);
  }
  rod(a, b, r = 0.025, c = 'rail') {
    this.props.push(['rod', a, b, r, c]);
  }
  box(a, b, r = 0.08, d = 0.4, c = 'pad') {
    this.props.push(['box', a, b, r, d, c]);
  }
  ball(a, r = 0.12, c = 'dark') {
    this.props.push(['ball', a, r, c]);
  }
  plate(a, r = 0.17, n = [0, 0, 1]) {
    this.props.push(['plate', a, r, n]);
  }
  bench(a, b, w = 0.35) {
    this.props.push(['bench', a, b, w]);
  }
  cable(a, b) {
    this.props.push(['rod', a, b, 0.007, 'line']);
  }
  db(a, n = [0, 0, 1], s = 1) {
    this.props.push(['db', a, n, s]);
  }
  kb(a, n = [0, -1, 0], s = 1) {
    this.props.push(['kb', a, n, s]);
  }
  bar(a = this.hand(-1), b = this.hand(1), r = 0.17, w = 1.75) {
    this.props.push(['bar', a, b, r, w]);
  }
}
module.exports = {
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
  steps,
};
