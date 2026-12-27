// The jumping, throwing and Olympic-lift sequences use time in seconds.
// Keep velocity through adjacent phases, ease to zero at each turnaround.
const { add, sub, mul, mix, sin, cos, clamp, smooth, cycle, unit, dir, len } = require('./rig');
const sides = [-1, 1];
function frame(keys, t) {
  let k = 1;
  while (k + 1 < keys.length && keys[k][0] < t) k++;
  let a = keys[k - 1],
    b = keys[k],
    d = b[0] - a[0],
    u = clamp((t - a[0]) / d);
  function v(j, c) {
    let left = keys[j - 1],
      right = keys[j + 1],
      o = keys[j];
    if (!left || !right) return 0;
    let l = (o[c] - left[c]) / (o[0] - left[0]),
      r = (right[c] - o[c]) / (right[0] - o[0]);
    return l * r > 0 ? (2 * l * r) / (l + r) : 0;
  }
  return a
    .slice(1)
    .map(
      (x, i) =>
        mix(x, b[i + 1], smooth(u)) + u * (1 - u) * d * ((1 - u) * v(k - 1, i + 1) - u * v(k, i + 1)),
    );
}
const run = (p, keys) => frame(keys, p.t * (p.duration = keys.at(-1)[0]));
function stand(p, x, y, tilt, w = 0.185, heel = 0, air = 0) {
  p.body([x, y, 0], tilt);
  p.headTilt = -clamp(tilt * 0.46, -5, 21);
  for (let i of sides)
    p.plant(i, [-0.06 * (heel / 45), 0.095 + 0.0019 * heel + air, w * i], [1, 0, 0.19 * i], -heel);
}
function olympic(p) {
  const id = p.id,
    wide = [148, 263, 267, 372].includes(id),
    hang = [147, 148, 182].includes(id),
    power = id === 262 || id === 263;
  const pressing = [267, 274, 378, 414, 415].includes(id);
  const frontSquat = [73, 74, 75, 147, 262, 414].includes(id);
  const jerk = id === 74 || id === 378,
    stick = id === 267,
    bells = id === 415;
  p.camera = wide ? 33 : jerk ? 26 : 30;
  p.elevation = 8;
  // hip, trunk, bar centre, elbow rotation, heel rise, jump, feet, shrug.
  const seq = [];
  let time = 0,
    recovery = Infinity;
  const pose = (dt, x, y, t, b, h, e = 0, r = 0, j = 0, f = 0, l = 0, s = 0) =>
    seq.push([(time += dt), x, y, t, b, h, e, r, j, f, l, s]);
  // Keep the arms extended on the first pull. The knees move back before
  // the hips come through so the shaft travels close past the shins.
  const grip = wide ? 0.554 : bells ? 0.237 : frontSquat ? 0.34 : 0.287;
  const armDrop = (dx) => Math.sqrt(0.61 ** 2 - dx ** 2 - (grip - 0.2) ** 2);
  const floor = (dt) => {
    const tilt = wide ? 60 : 56;
    const back = -0.317;
    const height = 0.216 + armDrop(0.14 - back - 0.55 * sin(tilt)) - 0.55 * cos(tilt);
    pose(dt, back, height, tilt, 0.14, 0.216);
  };
  const knee = (dt) =>
    pose(dt, wide ? -0.375 : -0.35, wide ? 0.733 : 0.825, wide ? 56 : 54, 0.14, 0.545);
  const high = (dt) => pose(dt, -0.163, 0.92, 27, 0.14, wide ? 0.917 : 0.809);
  const hip = (dt) => pose(dt, 0, 0.99, 0, 0.145, wide ? 1.067 : 0.956);
  const rack = (dt) => pose(dt, -0.016, 0.99, 0, 0.096, 1.581, 2);
  const over = (dt) => pose(dt, 0, 0.99, 0, 0.009, wide ? 2.039 : 2.157, 3);
  function catchBar(dt, dip) {
    let x = -0.016 - 0.216 * dip,
      y = 0.99 - 0.536 * dip,
      t = dip * 18;
    pose(
      dt,
      x,
      y,
      t,
      wide ? 0.015 : x + 0.55 * sin(t) + 0.11,
      y + 0.55 * cos(t) + (wide ? 0.5 : 0.041),
      wide ? 3 : 2,
    );
  }
  if (!pressing) {
    if (hang) {
      hip(0);
      knee(0.685);
    } else {
      floor(0);
      knee(0.57);
    }
    high(0.31);
    if (id === 182) {
      pose(0.24, 0.014, 1.04, -2, 0.146, 1.012, 0, 24);
      pose(0.17, 0, 1.194, 0, 0.13, 1.212, 0, 34, 0.132, 0, 0, 0.051);
      pose(0.19, 0, 1.046, 0, 0.13, 1.022, 0, 24);
      pose(0.22, -0.132, 0.821, 19, 0.11, 0.731);
      hip(0.56);
      hip(0.2);
    } else {
      pose(0.245, 0.026, 1.047, -5, 0.15, wide ? 1.177 : 1.041, 0, 26, 0, 0, 0, 0.033);
      if (id === 76 || id === 92) {
        if (id === 92) pose(0.4, 0.006, 0.99, 0, 0.18, 1.371, 0.47, 0, 0, 0, 0, 0.04);
        else pose(0.16, 0.019, 1.035, -3, 0.147, 1.049, 0, 21, 0, 0, 0, 0.054);
        hip(0.44);
        high(0.34);
        knee(0.39);
        floor(0.58);
        floor(0.24);
      } else {
        pose(0.215, -0.014, 0.983, 0, 0.204, wide ? 1.376 : 1.248, 0.56, 6, 0, 0, 0, 0.034);
        if (wide) {
          pose(0.192, -0.09, power ? 0.935 : 0.812, 8, 0.204, power ? 1.671 : 1.483, 0.79);
          pose(0.134, -0.119, power ? 0.857 : 0.675, 10, 0.14, power ? 1.876 : 1.656, 2.56);
        } else {
          pose(0.32, -0.067, power ? 0.927 : 0.88, 5, 0.201, power ? 1.485 : 1.414, 1.28);
          pose(0.35, -0.101, power ? 0.874 : 0.786, 7, 0.091, power ? 1.46 : 1.37, 2);
        }
        catchBar(0.23, power ? 0.41 : 1);
        catchBar(0.155, power ? 0.41 : 1);
        if (wide) over(power ? 0.62 : 0.88);
        else rack(power ? 0.62 : 0.88);
      }
    }
  } else if (stick) {
    pose(0, 0, 0.99, 0, -0.104, 1.544, 2.65);
    pose(0.61, -0.138, 0.721, 12, -0.063, 1.54, 2.79);
    pose(0.77, -0.235, 0.513, 18, 0.011, 1.538, 3);
    pose(0.27, -0.235, 0.513, 18, 0.011, 1.538, 3);
    over(1.12);
    over(0.27);
    pose(0.67, 0, 0.99, 0, -0.171, 1.804, 2.8);
    pose(0.47, 0, 0.99, 0, -0.104, 1.544, 2.65);
  } else rack(0);
  if ([74, 75, 274, 378, 414, 415].includes(id)) {
    if (id === 74 || id === 75) rack(0.24);
    let thruster = id === 414 || bells;
    if (thruster) catchBar(0.88, 0.957);
    else if (id !== 75) pose(0.44, -0.055, 0.852, 3, 0.082, 1.443, 2);
    if (id !== 75)
      pose(
        thruster ? 0.67 : 0.32,
        -0.005,
        jerk ? 1.039 : 0.99,
        -3,
        0.125,
        jerk ? 1.667 : 1.604,
        2.19,
        jerk ? 25 : 0,
      );
    pose(
      id === 75 ? 0.39 : 0.257,
      -0.014,
      jerk ? 0.921 : 0.99,
      -5,
      0.17,
      1.843,
      2.6,
      0,
      0,
      jerk ? 0.243 : 0,
      jerk ? 0.263 : 0,
    );
    if (jerk) {
      for (let dt of [0.301, 0.3]) pose(dt, 0.014, 0.748, 3, 0.036, 1.904, 3, 0, 0, 0.465, 0.533);
      recovery = time;
      pose(0.205, -0.06, 0.819, 2, -0.023, 1.976, 3, 0, 0, 0.337, 0.533);
      pose(0.2, -0.098, 0.856, 1, -0.09, 2.013, 3, 0, 0, 0.184, 0.533);
      pose(0.25, 0.024, 0.934, 0, 0.024, 2.09, 3, 0, 0, 0.184, 0.249);
      pose(0.204, 0.038, 0.981, 0, 0.038, 2.137, 3, 0, 0, 0.184, 0);
      over(0.29);
    } else over(0.433);
  }
  if (!stick && ![182, 76, 92].includes(id)) {
    if (pressing || id === 74 || id === 75 || wide) {
      over(0.265);
      pose(0.538, -0.014, 0.99, -5, 0.165, 1.823, 2.6);
      if (!wide) rack(0.4);
    }
    if (!pressing) {
      if (!wide) rack(0.19);
      pose(frontSquat ? 0.49 : 0.384, -0.045, 0.935, 2, 0.23, 1.365, 1.19);
      pose(0.29, -0.036, 0.918, 6, 0.197, wide ? 1.078 : 0.963, 0.2);
      if (hang) {
        hip(0.29);
        hip(0.161);
      } else {
        high(0.172);
        knee(0.43);
        floor(0.55);
        floor(0.215);
      }
    }
  }
  const [x, y, t, b, h, e, r, j, f, l, s] = run(p, seq);
  p.shrug = s;
  stand(p, x, y, t, wide ? 0.199 : 0.164, r, j);
  if (jerk && (f > 0 || l > 0)) {
    let rear = clamp(l / 0.53);
    // Plant the front foot between recovery steps, while the rear foot
    // comes forward, instead of leaving both feet suspended.
    const step =
      p.t * p.duration < recovery ? f / 0.465 : f > 0.184 ? (f - 0.184) / (0.465 - 0.184) : f / 0.184;
    p.plant(
      1,
      [f - (0.06 * r) / 45, 0.095 + 0.0019 * r + 0.034 * sin(clamp(step) * 180), 0.164],
      [1, 0, 0.05],
      -r,
    );
    p.plant(
      -1,
      [-l - (0.06 * r) / 45, 0.095 + 0.0019 * r + 0.085 * rear + 0.037 * sin(rear * 180), -0.164],
      [1, 0, -0.05],
      -52 * rear - r,
    );
  }
  for (let i of sides) {
    // Roll the elbows around the shaft for the front rack. For a snatch the
    // hands travel past the face, with the elbows continuing out to the sides.
    let elbow = wide
      ? [-0.45, -0.35, i]
      : frame(
          [
            [0, -1, 0, 0.2],
            [0.66, -0.36, 0.35, 1],
            [1.21, 0.16, -0.46, 0.92],
            [1.6, 0.84, -1, 0.45],
            // Keep the upper arms level as the front squat descends.
            frontSquat ? [2, 1, 0.07, 0] : [2, 1, -0.27, 0.05],
            [2.26, 0.66, -0.94, 0.25],
            [2.66, -0.22, -1, 0.81],
            [3, -0.19, 0, 0.99],
          ],
          e,
        );
    let bh = wide ? h : mix(h, p.c[1] + 0.051, smooth(1 - Math.abs(e - 2) / 0.275));
    if (!pressing && e < 0.28) {
      // The shoulder and hand move together until the elbows turn over.
      // Solve bar height from a constant grip and the extended arm span.
      const shoulder = p.shoulder(i);
      const pull = shoulder[1] - armDrop(b - shoulder[0]);
      bh = mix(pull, bh, smooth(e / 0.28));
    }
    let w = p.reach(i, [b, bh, i * grip], [elbow[0], elbow[1], wide ? i : elbow[2] * i]);
    if (bells) p.kb(w, [-0.43, -1, i * 0.85], 0.9);
  }
  if (!bells) p.bar(p.hand(-1), p.hand(1), stick ? 0 : 0.216, wide ? 1.91 : 1.75);
}

function bellPath(p) {
  const id = p.id,
    db = id === 107,
    snatch = db || id === 193,
    both = id === 191 || id === 194;
  p.camera = both ? 27 : 18;
  p.elevation = 8;
  // Follow the load to extension, then punch through the handle. The bell
  // rotates around the outside of the wrist rather than flipping over it.
  let seq;
  if (id === 194) {
    seq = [
      [0, -0.305, 0.79, 60, -0.226, 0.558, -35],
      [0.16, -0.27, 0.8, 50, -0.114, 0.592, -25],
      [0.42, -0.124, 0.908, 20, 0.229, 0.838, 9],
      [0.606, 0, 0.99, 0, 0.421, 1.11, 34],
      [1, 0, 0.99, 0, 0.591, 1.535, 86],
      [1.51, 0, 0.99, 0, 0.376, 1.071, 30],
      [1.72, -0.114, 0.91, 20, 0.197, 0.828, 5],
      [2.1, -0.305, 0.79, 60, -0.226, 0.558, -35],
    ];
  } else if (id === 191) {
    seq = [
      [0, -0.25, 0.564, 56, 0.086, 0.256, 0],
      [0.55, -0.211, 0.749, 43, 0.119, 0.54, 0],
      [1.04, -0.008, 0.976, 0, 0.15, 0.944, 0],
      [1.4, 0, 0.973, 0, 0.225, 1.412, 0],
      [1.63, 0, 0.973, 0, 0.225, 1.412, 0],
      [2.22, 0, 0.973, 0, 0.157, 0.944, 0],
      [2.68, -0.211, 0.749, 43, 0.119, 0.54, 0],
      [3.31, -0.25, 0.564, 56, 0.086, 0.256, 0],
    ];
  } else {
    seq = [db ? [0, -0.269, 0.459, 68, 0.081, 0.084, 0] : [0, -0.245, 0.647, 62, 0.407, 0.248, 0]];
    if (!db) seq.push([0.59, -0.298, 0.759, 60, -0.182, 0.531, -35]);
    const t = db ? 0 : 0.59;
    seq.push(
      [t + 0.38, -0.189, 0.819, 38, db ? 0.113 : 0.069, 0.657, -6],
      [t + 0.714, 0.004, 0.99, 0, 0.225, 0.97, 12],
      [t + 1, -0.016, 0.984, 0, 0.255, 1.361, 18],
    );
    if (snatch)
      seq.push(
        [t + 1.26, -0.054, 0.911, 7, 0.168, 1.804, 70],
        [t + 1.45, -0.087, 0.815, 9, 0.013, 1.978, 146],
        [t + 1.875, 0, 0.99, 0, 0.009, 2.15, 150],
        [t + 2.11, 0, 0.99, 0, 0.009, 2.15, 150],
        [t + 2.61, 0, 0.99, 0, 0.149, 1.699, 132],
        [t + 2.934, 0, 0.99, 0, 0.164, 1.509, 120],
      );
    else
      seq.push(
        [t + 1.27, -0.098, 0.816, 8, 0.143, 1.361, 116],
        [t + 1.689, 0, 0.99, 0, 0.15, 1.535, 119],
        [t + 1.949, 0, 0.99, 0, 0.15, 1.535, 119],
      );
    let k = seq.at(-1)[0];
    seq.push(
      [k + 0.39, -0.02, 0.968, 3, 0.272, 1.133, 23],
      [k + 0.714, -0.156, 0.875, 32, 0.114, 0.744, -6],
    );
    if (!db) seq.push([k + 1.12, -0.298, 0.759, 60, -0.182, 0.531, -35]);
    seq.push([k + (db ? 1.37 : 1.79), ...seq[0].slice(1)]);
  }
  let [x, y, t, h, k, rotation] = run(p, seq);
  stand(p, x, y, t, both || db ? 0.253 : 0.221);
  let z = both ? 0.043 : mix(0.055, 0.222, smooth((k - 0.57) / 0.75));
  for (let i of sides) {
    if (!both && i < 0) {
      p.limb(i, -22 - t * 0.32, -7 - t * 0.32, -51);
      continue;
    }
    let turn = smooth((rotation - 25) / 79),
      elbow =
        id === 194
          ? [-0.96, 0.16, 0.4 * i]
          : [-0.73 + turn * 1.25, -0.93 * turn, i * (1 - 0.61 * turn)];
    p.reach(i, [h, k, z * i], elbow);
  }
  let grip = both ? mix(p.hand(-1), p.hand(1), 0.5) : p.hand(1);
  if (db)
    p.db(grip, [cos(90 * smooth((k - 0.55) / 0.75)), 0, sin(90 * smooth((k - 0.55) / 0.75))], 0.97);
  else {
    let turn = smooth((rotation - 16) / 99);
    p.kb(grip, [
      mix(sin(rotation), -0.61, turn),
      -1 + smooth((rotation - 18) / 64) * 0.22 + (!both ? 0 : 1 - cos(rotation)),
      turn * (0.84 - 0.2 * smooth((rotation - 130) / 30)),
    ]);
  }
}

function orbits(p) {
  const halo = p.id === 190;
  stand(p, 0, 0.982, 0, 0.195);
  p.camera = 48;
  p.elevation = halo ? 23 : 17;
  p.duration = halo ? 6.4 : 5.9;
  let a = 360 * smooth(p.t <= 0.5 ? p.t * 2 : 2 - 2 * p.t);
  if (halo) {
    let head = cos(a),
      y = 1.735 - 0.194 * head - 0.028 * cos(2 * a);
    let point = [0.305 * head, y, 0.311 * sin(a)];
    for (let i of sides) {
      let adjust = add(point, [-0.063 * i * sin(a), 0, 0.063 * i * cos(a)]);
      p.reach(i, adjust, [0.9, -0.48, i * 0.81]);
    }
    p.kb(mix(p.hand(1), p.hand(-1), 0.5), [0, 1, 0], 0.916);
  } else {
    let pos = [0.253 * cos(a), 1.014 + 0.033 * cos(a * 2), 0.416 * sin(a)];
    for (let i of sides) {
      let hold = smooth((i * sin(a) + 0.217) / 0.21);
      // Move the free hand wide so it can receive the handle behind the back.
      let free = [0.258 * cos(a), 0.986, i * (0.042 + 0.401 * Math.abs(sin(a)))];
      p.reach(i, mix(free, add(pos, [0, 0, 0.026 * i]), hold), [-1, -0.45, 0.6 * i]);
    }
    p.kb(pos, [0.16 * cos(a), -1, 0.15 * sin(a)], 0.9);
  }
}

function landmine(p) {
  const r = 2.13,
    ax = 1.864;
  const [x, y, t, a] = run(p, [
    [0, -0.012, 0.99, 0, 40.9],
    [1.16, -0.236, 0.47, 17, 24.1],
    [1.35, -0.236, 0.47, 17, 24.1],
    [2.07, -0.012, 0.99, 0, 40.9],
    [2.59, 0.011, 0.99, 8, 53.2],
    [2.82, 0.011, 0.99, 8, 53.2],
    [3.6, -0.012, 0.99, 0, 40.9],
  ]);
  stand(p, x, y, t);
  p.camera = 13;
  let anchor = [ax, 0.092, 0],
    n = [-cos(a), sin(a), 0],
    tip = add(anchor, mul(n, r));
  for (let i of sides) p.reach(i, add(tip, [0, -0.033, 0.049 * i]), [-0.37, -1, i * 0.68]);
  p.rod(anchor, tip, 0.021, 'steel');
  p.rod(add(tip, mul(n, -0.39)), tip, 0.033, 'steel');
  p.plate(add(tip, mul(n, -0.269)), 0.182, n);
  p.box([ax - 0.11, 0.025, 0], [ax + 0.122, 0.025, 0], 0.046, 0.311);
  p.ball(anchor, 0.054);
}

function throws(p) {
  let slam = p.id === 12;
  p.camera = slam ? 17 : -16;
  p.elevation = 7;
  if (slam) {
    let [x, y, t, b, h, ballX, ballY] = run(p, [
      [0, -0.284, 0.476, 66, 0.34, 0.129, 0.34, 0.129],
      [0.25, -0.215, 0.631, 50, 0.335, 0.417, 0.335, 0.417],
      [0.62, 0, 0.99, 0, 0.447, 1.28, 0.447, 1.28],
      [0.916, 0.016, 1, -3, 0.235, 1.963, 0.235, 1.963],
      [1.17, 0, 0.99, 0, 0.031, 2.142, 0.031, 2.142],
      [1.42, 0, 0.99, 0, 0.031, 2.142, 0.031, 2.142],
      [1.69, -0.057, 0.925, 15, 0.678, 1.585, 0.678, 1.585],
      [1.909, -0.201, 0.779, 39, 0.562, 0.734, 0.476, 0.51],
      [1.97, -0.219, 0.729, 44, 0.489, 0.615, 0.34, 0.129],
      [2.224, -0.254, 0.7, 52, 0.341, 0.471, 0.34, 0.129],
      [2.675, -0.284, 0.476, 66, 0.34, 0.129, 0.34, 0.129],
      [2.871, -0.284, 0.476, 66, 0.34, 0.129, 0.34, 0.129],
    ]);
    stand(p, x, y, t, 0.221);
    for (let i of sides) p.reach(i, [b, h, i * 0.108], [-0.48, -0.41, i]);
    p.ball([ballX, ballY, 0], 0.13);
  } else {
    let [x, y, t, b, h, ballX, ballY] = run(p, [
      [0, -0.012, 0.978, 0, 0.255, 1.473, 0.255, 1.473],
      [0.31, -0.064, 0.875, 5, 0.25, 1.371, 0.25, 1.371],
      [0.641, 0, 0.99, 0, 0.53, 1.853, 0.53, 1.853],
      [0.732, 0, 0.99, 0, 0.534, 1.847, 0.746, 1.979],
      [1.119, 0, 0.99, 0, 0.507, 1.76, 1.665, 2.223],
      [1.501, 0, 0.99, 0, 0.53, 1.839, 0.786, 1.986],
      [1.654, 0, 0.99, 0, 0.53, 1.839, 0.53, 1.839],
      [2.02, -0.047, 0.904, 4, 0.263, 1.39, 0.263, 1.39],
      [2.55, -0.012, 0.978, 0, 0.255, 1.473, 0.255, 1.473],
    ]);
    stand(p, x, y, t, 0.208);
    for (let i of sides) p.reach(i, [b - 0.026, h - 0.038, i * 0.12], [-0.53, -1, i * 0.5]);
    p.box([1.84, 0, 0], [1.84, 2.548, 0], 0.071, 0.65, 'rail');
    p.rod([1.798, 2.223, 0], [1.811, 2.223, 0], 0.184, 'blue');
    p.ball([ballX, ballY, 0], 0.14);
  }
}

function getup(p) {
  // Return along the same route. The right foot stays planted through the
  // bridge and lunge and the weight stays above the right shoulder throughout.
  p.duration = 10;
  p.camera = 141;
  p.elevation = 11;
  const t = Math.min(p.t, 1 - p.t) * p.duration;
  let [x, y, z, tilt, twist, roll] = frame(
    [
      [0, 0, 0.143, 0, -90, 0, 0],
      [0.21, 0, 0.143, 0, -90, 0, 0],
      [0.957, 0, 0.142, -0.02, -49, -46, -15],
      [1.58, 0, 0.153, -0.026, -23, -21, -18],
      [2.18, 0.04, 0.416, -0.015, -40, -27, -39],
      [2.67, 0.035, 0.486, -0.027, -32, -22, -48],
      [3.04, 0.033, 0.532, -0.031, -19, -17, -56.5],
      [3.35, 0.026, 0.55, -0.01, -8, -7, -29],
      [3.66, 0.023, 0.52, 0, 0, 0, 0],
      [3.91, 0.023, 0.52, 0, 0, 0, 0],
      [4.31, 0.199, 0.759, 0.038, 10, 0, 0],
      [4.73, 0.458, 0.988, 0.028, 1, 0, 0],
      [5, 0.458, 0.988, 0.028, 1, 0, 0],
    ],
    t,
  );
  p.body([x, y, z], tilt, twist, roll);
  let leg = [0.455, 0.095, 0.19];
  p.plant(1, leg, [1, 1, 0.24]);
  let [ax, ay, az, angle, dx, dy, dz] = frame(
    [
      [0, 0.877, 0.081, -0.304, 77, 0.21, 1, -0.22],
      [1.66, 0.877, 0.081, -0.304, 77, 0.21, 1, -0.22],
      [2.18, 0.803, 0.104, -0.304, 57, 0.2, 1, -0.19],
      [2.44, 0.557, 0.119, -0.384, 34, 0.94, 0.15, -0.42],
      [2.72, 0.024, 0.151, -0.451, -10, 0.76, -0.62, -0.53],
      [3.06, -0.385, 0.165, -0.31, -58, 1, -1, -0.53],
      [3.57, -0.423, 0.167, -0.128, -66, 1, -1, 0],
      [3.91, -0.423, 0.167, -0.128, -66, 1, -1, 0],
      [4.27, -0.317, 0.23, -0.128, -66, 1, 0, 0.01],
      [4.53, 0.148, 0.223, -0.128, -39, 1, 0, 0.01],
      [4.73, 0.455, 0.095, -0.128, 0, 1, 0, 0.01],
    ],
    t,
  );
  p.plant(-1, [ax, ay, az], [dx, dy, dz], angle);
  p.limb(1, 180, 180);
  p.kb(p.hand(1), [-0.52, -1, 0.61], 0.862);
  let [wx, wy, wz, ex, ey, ez] = frame(
    [
      [0, -0.064, 0.067, -0.561, 0, -0.75, -0.23],
      [0.95, -0.124, 0.055, -0.572, -0.82, -1, 0.66],
      [1.58, -0.124, 0.055, -0.572, -0.97, -0.5, -0.11],
      [2.17, -0.124, 0.055, -0.572, -0.9, -0.6, -0.11],
      [3.05, -0.124, 0.055, -0.572, -0.96, -0.6, -0.11],
      [3.41, 0.051, 0.218, -0.501, -0.99, 0.1, -0.06],
      [3.69, 0.161, 0.519, -0.359, -0.86, 0.22, -0.19],
      [4.37, 0.416, 0.747, -0.339, -1, 0.11, -0.01],
      [4.73, 0.508, 0.94, -0.255, -1, 0.11, -0.01],
    ],
    t,
  );
  p.reach(-1, [wx, wy, wz], [ex, ey, ez]);
  // Keep the support elbow above the floor during the initial roll.
  if (p.elbow(-1)[1] < 0.046) {
    let e = p.elbow(-1),
      q = unit(sub(e, p.shoulder(-1))),
      h = p.shoulder(-1)[1] - 0.046;
    let n = unit([q[0], 0, q[2]]);
    let E = add(p.shoulder(-1), [0, -h, 0], mul(n, Math.sqrt(0.32 * 0.32 - h * h)));
    p.arm(-1, E, add(E, mul(unit(sub(p.hand(-1), E)), 0.29)));
  }
}

module.exports = (p) => {
  switch (p.id) {
    case 195:
      return getup(p);
    case 186:
    case 190:
      return orbits(p);
    case 107:
    case 187:
    case 191:
    case 193:
    case 194:
      return bellPath(p);
    case 203:
      return landmine(p);
    case 12:
    case 443:
      return throws(p);
    default:
      return olympic(p);
  }
};
