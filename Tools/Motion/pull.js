// Pulling family. World positions are metres, all angles in degrees.
// Props are attached to solved wrists, or to a fixed joint for machine movements.
const { add, sub, mul, mix, dir, unit, sin, cos, clamp, smooth, cycle, len } = require('./rig');
const sides = [-1, 1],
  Z = [0, 0, 1],
  X = [1, 0, 0],
  Y = [0, 1, 0];
function parallel(p, a, b, z, r = 0.022, c = 'rail') {
  for (let i of sides) p.rod([a[0], a[1], i * z], [b[0], b[1], i * z], r, c);
}
function rail(p, x, y, z, d, r = 0.021, color = 'steel') {
  p.rod([x, y, z - d], [x, y, z + d], r, color);
}
function anchor(p, q) {
  const [x, y, z] = q;
  p.rod([x, 0.02, z], [x, Math.max(y, 0.56), z], 0.033);
  p.rod([x - 0.12, 0.025, z], [x + 0.12, 0.025, z], 0.027);
  p.ball(q, 0.052, 'pad');
}
function handle(p, h, d = X, r = 0.075) {
  p.rod(sub(h, mul(d, r)), add(h, mul(d, r)), 0.017, 'dark');
}
function rope(p, q) {
  const a = p.hand(1),
    b = p.hand(-1);
  const m = mix(mix(a, b, 0.5), q, 0.24);
  p.cable(q, m);
  for (const h of [a, b]) {
    p.rod(m, h, 0.015, 'pad');
    p.ball(h, 0.03);
  }
}
function smith(p, x, y, low = 0.72) {
  parallel(p, [x, 0.02], [x, y], 0.62);
  for (const i of sides) {
    p.rod([x - 0.23, 0.022, 0.62 * i], [x + 0.23, 0.022, 0.62 * i]);
    p.rod([x, low - 0.045, 0.62 * i], [x, low + 0.01, 0.62 * i], 0.042, 'pad');
  }
}
function stand(p, z = 0.15) {
  p.body([0, 0.987, 0]);
  for (let i of sides) p.plant(i, [0, 0.095, z * i], [1, 0, 0.11 * i]);
}
function seated(p, tilt = 0, spread = 0.16) {
  p.body([0, 0.565, 0], tilt);
  p.bench([-0.19, 0.46, 0], [0.2, 0.46, 0], 0.34);
  for (let i of sides) p.plant(i, [0.465, 0.095, i * spread], [1, 1, (spread - 0.1) * 2.4 * i]);
}
function supported(p, spider = false) {
  // Front of chest is supported by angled bench; both feet straddle it.
  p.body([0, 0.7, 0], spider ? 42 : 51);
  const a = add(p.h, mul(p.front, 0.115), mul(p.up, -0.14));
  p.bench(a, add(a, mul(p.up, 0.67)), 0.3);
  for (let i of sides) p.plant(i, [-0.532, 0.095, i * 0.247], [0.86, 0.3, 0.22 * i]);
}
function floorCable(p, attached, x = 0.73) {
  const q = [x, 0.112, 0];
  anchor(p, q);
  p.cable(attached, q);
}
function ez(p) {
  const pts = [
    [-0.62, 0],
    [-0.34, 0],
    [-0.25, -0.034],
    [-0.13, 0.035],
    [0, 0],
    [0.13, 0.035],
    [0.25, -0.034],
    [0.34, 0],
    [0.62, 0],
  ];
  let h = mix(p.hand(-1), p.hand(1), 0.5),
    u;
  for (let [z, y] of pts) {
    let q = add(h, [0, y, z]);
    if (u) p.rod(u, q, 0.017, 'steel');
    u = q;
  }
  for (let i of sides) p.plate(add(h, [0, 0, 0.49 * i]), 0.125);
}
function phase(t, knots) {
  for (let j = 1; j < knots.length; j++) {
    if (t <= knots[j][0]) {
      let [a, x] = knots[j - 1],
        [b, y] = knots[j];
      return mix(x, y, smooth((t - a) / (b - a)));
    }
  }
  return knots[knots.length - 1][1];
}
function curl(p) {
  const { id, n, t } = p;
  let u = p.u,
    width = 0.213,
    top = 143,
    start = 15,
    upper = 4;
  const machine = id === 33 || id === 266,
    preacher = [264, 265, 266, 33].includes(id);
  const incline = id === 320 || id === 321,
    spider = id === 374 || id === 375;
  const alternating = id === 79 || id === 254;
  const ropeGrip = id === 143 || id === 305;
  const single = id === 345 || id === 16;
  const neutral = [142, 143, 144, 188, 305, 321].includes(id);
  const db = [32, 144, 265, 288, 320, 321, 375, 451].includes(id);
  p.camera = 21;
  if (id === 1) {
    p.duration = 9;
    // Sample the lower, upper and full ranges of the three-part set.
    u = phase(t, [
      [0, 0],
      [0.115, 0.57],
      [0.23, 0],
      [0.345, 0.57],
      [0.46, 1],
      [0.575, 0.57],
      [0.69, 0],
      [0.845, 1],
      [1, 0],
    ]);
    p.camera = 18;
  }
  if (alternating) {
    p.camera = 65;
    p.duration = 5.2;
  }
  if (id === 451) {
    p.duration = 4.3;
    u = phase(t, [
      [0, 0],
      [0.38, 1],
      [0.53, 1],
      [0.92, 0],
      [1, 0],
    ]);
  }
  if (ropeGrip || id === 31 || id === 287 || single) p.camera = 16;
  if (id === 287) {
    p.camera = 46;
    top = 131;
    width = 0.245;
    p.overhand = true;
  }
  if (id === 305) {
    p.camera = 49;
    upper = 7;
    top = 148;
  }
  if (preacher) {
    seated(p, 14, 0.22);
    upper = id === 266 ? 46 : 34;
    start = upper + 6;
    top = upper + 122;
    width = 0.22;
    let startPad = add(p.c, [0.005, -0.13, 0]);
    let endPad = add(startPad, dir(upper, 0.31));
    p.box(startPad, endPad, 0.074, 0.59);
    p.rod(add(endPad, [-0.05, -0.01, 0]), [0.258, 0.03, 0]);
    p.camera = id === 266 ? 31 : 17;
  } else if (incline) {
    seated(p, -24);
    p.box([-0.12, 0.51, 0], [-0.411, 1.16, 0], 0.103, 0.31);
    upper = 0;
    start = 6;
    top = 137;
    width = 0.296;
    p.camera = 28;
  } else if (spider) {
    supported(p, true);
    upper = -2;
    start = 3;
    top = 124;
    width = 0.23;
    p.camera = 14;
  } else stand(p, 0.145);
  if (id === 16) {
    upper = -23;
    start = -17;
    top = 111;
  }
  if (id === 258) {
    p.camera = 33;
    width = 0.151;
    upper = 10;
    start = 24;
    top = 135;
  }
  if (id === 438) {
    p.camera = 32;
    width = 0.055;
    upper = 14;
    start = 33;
    top = 128;
  }
  if (id === 112) p.camera = 36;
  if (id === 103) {
    p.camera = 13;
    for (let i of sides) p.reach(i, [0.161, 0.96 + 0.425 * u, 0.209 * i], [-1, -0.3, 0.09 * i]);
    p.bar(undefined, undefined, 0.118, 1.31);
    return;
  }
  for (const i of sides) {
    if (single && i < 0) {
      p.limb(i, -11, 22, 6);
      continue;
    }
    if (alternating) {
      let wave = cycle(t * 2);
      const z = t < 0.5 === (i === 1) ? wave : 0;
      const e = add(p.shoulder(i), dir(1 + 16 * z, 0.32), [0, 0, (0.04 - 0.079 * z) * i]);
      const angle = 4 + (id === 79 ? 132 : 127) * z;
      const w = add(e, dir(angle, 0.29, -52 * z, i));
      p.arm(i, e, w);
      p.db(w, unit([cos(angle), sin(angle), 0.05 * i]), 0.78);
      continue;
    }
    let a = mix(start, top, u);
    let offset = width;
    if (neutral || id === 32) offset = incline ? 0.29 : 0.265;
    if (ropeGrip) offset = id === 305 ? 0.111 + 0.153 * u : 0.135 + 0.075 * u;
    if (id === 288) offset = 0.237;
    if (id === 451) offset = 0.245;
    if (id === 265 || id === 375) offset = 0.248;
    if (id === 16 || id === 345) offset = 0.26;
    let elbowZ = 0.2 + clamp(offset - 0.2, -0.056, 0.051);
    let e = add(p.shoulder(i), dir(upper, Math.sqrt(0.32 ** 2 - (elbowZ - 0.2) ** 2)), [
      0,
      0,
      i * (elbowZ - 0.2),
    ]);
    let w = add(e, dir(a, Math.sqrt(0.29 ** 2 - (offset - elbowZ) ** 2)), [
      0,
      0,
      i * (offset - elbowZ),
    ]);
    p.arm(i, e, w);
    if (single) {
      let q = [id === 16 ? -0.72 : 0.75, 0.1, 0.265];
      anchor(p, q);
      p.cable(q, w);
      handle(p, w, Z);
    } else if (db) {
      let pronation = neutral ? 90 : 0;
      if (id === 32) pronation = 90 * (1 - u);
      if (id === 451)
        pronation =
          180 *
          phase(t, [
            [0, 0],
            [0.38, 0],
            [0.53, 1],
            [0.92, 1],
            [1, 0],
          ]);
      let axis = [cos(a) * sin(pronation), sin(a) * sin(pronation), cos(pronation) * i];
      p.db(w, axis, id === 288 || id === 375 ? 0.76 : 0.83);
    } else if (id === 188) p.kb(w, [0, -1, 0], 0.8);
    else if (id === 142) p.rod([0.05, 0.025, 0.149 * i], w, 0.011, 'blue');
    else if (machine) {
      let q = add(e, [0, 0, 0.147 * i]),
        r = add(w, [0, 0, 0.147 * i]);
      p.rod([q[0], 0.04, q[2]], q, 0.024);
      p.rod(q, r, 0.023, 'steel');
      p.rod(r, w, 0.019, 'dark');
      p.ball(q, 0.047, 'dark');
    }
  }
  if (db || id === 188 || id === 142 || machine || single) return;
  let middle = mix(p.hand(-1), p.hand(1), 0.5);
  if (ropeGrip) {
    let q = [0.74, 0.109, 0];
    anchor(p, q);
    rope(p, q);
  } else if (id === 31 || id === 287) {
    p.bar(undefined, undefined, 0, 0.575);
    floorCable(p, middle);
  } else if (id === 258) {
    p.plate(middle, 0.156, [cos(mix(start, top, u)), sin(mix(start, top, u)), 0]);
  } else if (id === 438) {
    p.db(add(middle, [0, -0.07, 0]), Y, 0.84);
  } else if (id === 112) ez(p);
  else p.bar(undefined, undefined, preacher || spider ? 0.123 : 0.141, id === 286 ? 1.25 : 1.39);
}
function concentration(p) {
  let u = p.u;
  p.overhand = p.id === 290;
  p.camera = p.overhand ? 32 : 51;
  p.elevation = p.overhand ? 18 : 13;
  p.body([0, 0.555, 0], 32, -12);
  p.bench([-0.27, 0.45, 0], [0.12, 0.45, 0], 0.37);
  for (let i of sides) p.plant(i, [0.4, 0.095, 0.414 * i], [0.9, 1, 0.64 * i]);
  let knee = p.knee(1),
    e = add(knee, [-0.064, 0.009, -0.112]),
    s = p.shoulder(1);
  e = add(s, mul(unit(sub(e, s)), 0.32));
  let angle = mix(2, p.overhand ? 127 : 139, u);
  let w = add(e, dir(angle, 0.29, -15, 1));
  p.arm(1, e, w);
  p.db(w, unit([0.18, 0, 1]), 0.73);
  p.reach(-1, add(p.knee(-1), [-0.064, 0.086, 0.015]), [-1, 0, -0.38]);
}
function bicepsHigh(p) {
  p.camera = 71;
  p.elevation = 7;
  const a = 81 + p.u * 128;
  for (let i of sides) {
    const e = add(p.shoulder(i), [0.042, 0.027, 0.316 * i]),
      b = dir(a, 0.29, 86, i);
    const h = add(e, b),
      q = [0.035, 1.803, 1.14 * i];
    p.arm(i, e, h);
    handle(p, h);
    p.cable(h, q);
    p.rod(add(q, [0, -0.32, 0]), add(q, [0, 0.08, 0]), 0.029);
    p.ball(q, 0.046);
  }
}
function wrist(p) {
  const { id, t, u } = p;
  p.duration = 2.65;
  p.camera = 24;
  p.elevation = 18;
  if (id === 448) {
    stand(p);
    p.camera = 34;
    p.elevation = 12;
    p.duration = 6.4;
    for (let i of sides) {
      let e = add(p.shoulder(i), dir(85, 0.32));
      p.arm(i, e, add(e, dir(90 + i * 9 * sin(1440 * t), 0.29)));
    }
    let h = mix(p.hand(-1), p.hand(1), 0.5);
    p.bar(undefined, undefined, 0, 0.54);
    let bottom = [h[0], mix(0.15, 1.21, u), 0];
    p.rod(add(h, [0.029, 0, 0]), add(bottom, [0, 0.111, 0]), 0.007, 'line');
    p.plate(bottom, 0.128, X);
    let m = mul(dir(630 * u), 0.026);
    p.rod(add(h, m, [0, 0, -0.111]), add(h, m, [0, 0, 0.111]), 0.011, 'blue');
    return;
  }
  if (id === 17) {
    stand(p);
    p.camera = -25;
    p.elevation = 9;
    for (let i of sides) {
      let e = add(p.shoulder(i), dir(-18, 0.32));
      let w = add(e, dir(-10, 0.215), dir(-6 - 58 * u, 0.075));
      p.arm(i, e, w);
    }
    p.bar(undefined, undefined, 0.098, 1.12);
    return;
  }
  seated(p, 32, 0.217);
  for (let i of sides) {
    let e = add(p.shoulder(i), dir(-5, 0.32));
    let pivot = add(e, dir(87, 0.214));
    let w = add(pivot, dir(mix(56, 127, u), 0.079));
    p.arm(i, e, w);
    if (id === 298 || id === 326) p.db(w, Z, 0.61);
  }
  if (id === 330 || id === 331) p.bar(undefined, undefined, 0.095, 1.15);
  if (id === 331 || id === 298) p.camera = 17;
}

function row(p) {
  const { id, t, u } = p;
  const seal = id === 312 || id === 313;
  const chest = id === 64 || id === 66;
  const bell = id === 139,
    single = id === 106 || id === 233,
    pendlay = id === 250;
  const landmine = id === 202 || id === 413 || id === 66;
  p.camera = -29;
  p.elevation = 13;
  if (seal) {
    p.body([0, 0.983, 0], 90);
    // Supports outside the vertical path of the load.
    p.box([-0.46, 0.829, 0], [0.66, 0.829, 0], 0.078, 0.293);
    for (let x of [-0.42, 0.634]) {
      p.rod([x, 0.03, 0], [x, 0.806, 0], 0.026);
      rail(p, x, 0.029, 0, 0.229, 0.028, 'rail');
    }
    for (let i of sides) p.stride(i, -87, -88, -62);
    p.camera = -13;
  } else if (chest) {
    supported(p);
    p.camera = -18;
  } else {
    let h = pendlay ? 0.808 : bell ? 0.777 : single ? 0.861 : 0.86;
    let tilt = pendlay ? 88 : bell ? 87 : single ? 78 : landmine ? 49 : 59;
    p.body([-0.211, h, 0], tilt);
    for (let i of sides) {
      let footZ = bell ? 0.411 : landmine ? 0.262 : 0.162;
      p.plant(i, [single ? -0.063 * i : 0, 0.095, i * footZ], [1, 0.1, i * (bell ? 0.78 : 0.15)]);
    }
    if (pendlay || single) p.camera = 21;
    if (bell) {
      p.camera = 43;
      p.duration = 4.85;
    }
  }
  if (id === 106) {
    p.bench([0.33, 0.464, -0.28], [0.905, 0.464, -0.28], 0.34);
    p.reach(-1, [0.522, 0.5, -0.272], [-1, 0.1, -0.3]);
  }
  if (id === 233) {
    p.reach(-1, add(p.knee(-1), [-0.054, 0.091, -0.015]), [-1, 0, -0.3]);
    p.camera = 21;
  }
  const originX = p.c[0],
    originY = p.c[1];
  let bottom = pendlay ? 0.221 : originY - 0.604;
  let end = add(p.c, mul(p.up, -0.21), mul(p.front, 0.169));
  if (seal) end = [0.345, 0.736, 0];
  if (id === 29) smith(p, 0.213, 1.59, bottom - 0.055);
  const initialX = id === 29 ? 0.213 : originX;
  let peakX = id === 29 ? 0.213 : end[0];
  let peakY = end[1];
  if (landmine) {
    const lowX = initialX,
      pivotX = lowX - 1.67;
    let radius = Math.hypot(lowX - pivotX, bottom - 0.101);
    let a = mix(Math.atan2(bottom - 0.101, lowX - pivotX), Math.asin((peakY - 0.101) / radius), u);
    let handlePoint = [pivotX + Math.cos(a) * radius, 0.101 + Math.sin(a) * radius, 0];
    let vector = [Math.cos(a), Math.sin(a), 0];
    let base = [pivotX, 0.081, 0],
      end = add(handlePoint, mul(vector, 0.329));
    p.rod([pivotX - 0.115, 0.036, 0], [pivotX + 0.106, 0.036, 0], 0.035);
    p.rod(base, add(handlePoint, [0, -0.057, 0]), 0.021, 'steel');
    p.rod(add(handlePoint, [0, -0.057, 0]), end, 0.024, 'steel');
    p.plate(add(end, mul(vector, -0.108)), 0.159, vector);
    let hw = id === 66 ? 0.249 : id === 413 ? 0.107 : 0.094;
    rail(p, handlePoint[0], handlePoint[1], 0, hw, 0.022);
    for (let i of sides) {
      let w = add(handlePoint, [0, 0, i * hw]);
      p.reach(i, w, [-1, 0.76, 0.675 * i]);
      handle(p, w);
    }
    if (id === 413 || id === 66) {
      for (let i of sides) p.box([-0.18, 0.019, 0.265 * i], [0.195, 0.019, 0.265 * i], 0.031, 0.175);
    }
    p.camera = id === 66 ? -13 : 20;
    return;
  }
  for (let i of sides) {
    if (single && i < 0) continue;
    let lift = bell
      ? t < 0.5 === (i === 1)
        ? cycle(2 * t)
        : 0
      : pendlay
        ? smooth((u - 0.09) / 0.91)
        : u;
    const db = [28, 64, 106, 313].includes(id);
    let z = db ? 0.264 : bell ? 0.142 : single ? 0.312 : seal ? 0.295 : 0.235;
    let w = mix([initialX, bell ? 0.211 : bottom, i * z], [peakX, peakY, i * z], lift);
    if (id === 233) w[2] += 0.04 * lift;
    let hand = p.reach(i, w, [-1, 0.59, i * (bell ? 0.485 : 0.314)]);
    if (db) p.db(hand, X, 0.82);
    if (id === 26) p.rod([0.06, 0.025, 0.184 * i], hand, 0.012, 'blue');
    if (bell) p.kb(hand, [0, -1, 0], 0.82);
    if (id === 233) {
      let base = [0.353, 0.043, -1.21],
        shaft = unit(sub(hand, base));
      p.rod(base, add(hand, mul(shaft, 0.079)), 0.022, 'steel');
      p.plate(add(hand, mul(shaft, -0.176)), 0.166, shaft);
      p.rod(add(base, [-0.144, 0, 0]), add(base, [0.138, 0, 0]), 0.039);
    }
  }
  if ([27, 29, 250, 312].includes(id)) p.bar(undefined, undefined, pendlay ? 0.218 : 0.157, 1.63);
}
function horizontal(p) {
  const { id, u } = p;
  const apparatus = [175, 176, 177, 327].includes(id);
  const wide = id === 315,
    vee = id === 316,
    single = id === 344,
    high = id === 175,
    low = id === 176;
  p.camera = id === 327 ? 16 : apparatus ? -22 : 19;
  if (single) {
    p.body([0, 0.94, 0]);
    for (let i of sides) p.plant(i, [-i * 0.19, 0.095, i * 0.165], [1, 0.1, 0.1 * i]);
    p.reach(-1, [0.075, 1.011, -0.172], [-1, 0, -0.42]);
  } else if (apparatus) {
    seated(p, 7);
    p.box([0.165, 0.762, 0], [0.192, 1.01, 0], 0.092, 0.235);
    p.rod([0.158, 0.742, 0], [0.173, 0.036, 0]);
    p.rod([0.155, 0.036, 0], [0.856, 0.037, 0]);
  } else {
    p.body([0, 0.396, 0], -3);
    p.bench([-0.22, 0.295, 0], [0.222, 0.295, 0], 0.355);
    for (let i of sides) {
      p.plant(i, [0.825, 0.121, 0.165 * i], [0.31, 1, 0.055 * i], 59);
      p.box([0.842, 0.019, 0.165 * i], [0.978, 0.296, 0.165 * i], 0.046, 0.194);
    }
  }
  let z = vee ? 0.088 : wide ? 0.345 : id === 327 ? 0.215 : apparatus ? 0.255 : 0.202;
  for (let i of sides) {
    if (single && i < 0) continue;
    const root = p.shoulder(i);
    let start = high ? [0.39, 0.436, 0] : low ? [0.476, -0.343, 0] : [0.572, wide ? -0.101 : -0.164, 0];
    let end = high ? [0.169, -0.107, 0] : [0.16, wide ? -0.101 : low ? -0.243 : -0.188, 0];
    if (id === 327) {
      start[1] = -0.075;
      end[1] = -0.154;
    }
    let w = add(root, mix(start, end, u));
    w[2] = i * z;
    // Cable rows travel from a low pulley to the ribs.
    if (!apparatus && !single) w[1] -= (1 - u) * 0.031;
    if (low || high) w[0] += 0.022 * sin(180 * u);
    let hand = p.reach(i, w, [-0.73, -1, (wide ? 1.62 : vee ? 0.61 : 0.31) * i]);
    if (apparatus) {
      let pivot = [0.84, high ? 0.645 : low ? 1.26 : 0.319, 0.35 * i];
      let joint = [hand[0], hand[1], 0.35 * i];
      p.rod([0.854, 0.034, 0.35 * i], pivot, 0.027);
      p.rod(pivot, joint, 0.021, 'steel');
      p.rod(joint, hand, 0.014, 'steel');
      p.plate(add(mix(pivot, joint, 0.258), [0, 0, 0.086 * i]), 0.105);
      handle(p, hand, high ? Z : Y);
    }
  }
  if (apparatus) return;
  if (single) {
    let w = p.hand(1),
      q = [1.064, 1.23, 0.196];
    p.rod([q[0], 0.819, q[2]], [q[0], 1.547, q[2]], 0.03);
    p.ball(q, 0.045);
    handle(p, w, Y);
    p.cable(q, w);
  } else {
    let mid = mix(p.hand(-1), p.hand(1), 0.5);
    let q = [1.134, 0.525, 0];
    anchor(p, q);
    if (vee) {
      mid = add(mid, [0.076, 0, 0]);
      for (let i of sides) {
        handle(p, p.hand(i), Y);
        p.rod(p.hand(i), mid, 0.014, 'steel');
      }
    } else p.bar(undefined, undefined, 0, wide ? 0.829 : 0.565);
    p.cable(mid, q);
  }
}
function suspendedRow(p) {
  const { u, id } = p;
  const bicep = id === 34;
  const inverted = id === 173;
  let tilt = inverted ? mix(-77, -58, u) : bicep ? mix(-35, -15, u) : mix(-48, -25, u);
  const up = [sin(tilt), cos(tilt), 0];
  const heel = [0, 0.086, 0];
  p.body(add(heel, mul(up, 0.9)), tilt);
  p.camera = inverted ? 9 : 20;
  for (let i of sides) {
    p.stride(i, -tilt, -tilt, -tilt * 0.8);
    if (inverted) {
      const target = [-1.206, 0.885, 0.258 * i];
      p.reach(i, target, [-0.91, -0.27, 0.45 * i]);
      p.rod([target[0], 0.02, 0.493 * i], [target[0], 0.95, 0.493 * i], 0.024);
    } else {
      // Solve the intersection of the strap's pendulum arc and a hand arc.
      const gripZ = i * 0.219;
      const q = bicep ? [0.309, 2.116, gripZ] : [0.449, 2.047, gripZ];
      function pos(a, off) {
        return add(heel, [sin(a) * 1.45, cos(a) * 1.45, gripZ], off);
      }
      let a = bicep ? pos(-35, [0.465, 0.393, 0]) : pos(-48, [0.478, 0.375, 0]);
      let b = bicep ? pos(-15, [0.176, 0.159, 0]) : pos(-25, [0.224, -0.099, 0]);
      // Choose the anchor's x so both end ranges have the same strap length.
      q[0] = (b[0] ** 2 - a[0] ** 2 + (b[1] - q[1]) ** 2 - (a[1] - q[1]) ** 2) / (2 * (b[0] - a[0]));
      let w = add(q, mul(unit(sub(mix(a, b, u), q)), len(sub(a, q))));
      let h = p.reach(i, w, bicep ? [0.922, 0.165, i * 0.19] : [-0.75, -1, 0.22 * i]);
      handle(p, h, Z);
      p.rod(q, h, 0.012, 'line');
      if (i === 1) rail(p, q[0], q[1], 0, 0.29);
    }
  }
  if (inverted) rail(p, -1.206, 0.885, 0, 0.51, 0.019, 'steel');
}
function lat(p) {
  const { id, u } = p;
  const machine = id === 207 || id === 437,
    kneel = id === 198,
    band = id === 205 || kneel;
  const single = id === 347,
    vGrip = id === 204,
    reverse = id === 291;
  const outward = id === 437;
  p.camera = band ? -28 : single ? 18 : outward ? 40 : reverse ? 19 : -35;
  if (kneel) {
    p.body([0, 0.575, 0], -3);
    for (let i of sides) p.stride(i, 4, -88, -71);
  } else {
    seated(p, outward ? 0 : -9, 0.194);
    if (outward) p.box([-0.13, 0.51, 0], [-0.13, 1.221, 0], 0.082, 0.314);
    else if (!band) {
      rail(p, 0.282, 0.689, 0, 0.333, 0.069, 'pad');
      p.rod([0.282, 0.692, 0], [0.282, 0.045, 0]);
    }
  }
  let x = outward ? 0.071 : single ? 0.245 : 0.19;
  let width = vGrip ? 0.084 : reverse ? 0.192 : band ? 0.238 : single ? 0.225 : 0.351;
  for (let i of sides) {
    if (single && i < 0) {
      p.reach(i, [0.257, 0.754, -0.182], [-1, -1, -0.311]);
      continue;
    }
    let x0 = kneel ? 0.304 : 0.154;
    let root = p.shoulder(i);
    let end = [x + (machine ? -0.105 : 0), p.c[1] - 0.025, width * i];
    let start = [
      root[0] + x0,
      root[1] + Math.sqrt(0.607 ** 2 - x0 * x0 - (width - 0.2) ** 2),
      width * i,
    ];
    let w = mix(start, end, u);
    w[0] += (machine ? 0.048 : 0.042) * sin(180 * u);
    let bend = band
      ? [-0.46, -0.91, 0.69 * i]
      : reverse || vGrip || single
        ? [0.39 * (1 - u) - 0.15, -0.91, 0.48 * i]
        : [-0.408, -0.44, 0.94 * i];
    let hand = p.reach(i, w, bend);
    if (machine) {
      let pivot = [outward ? -0.402 : 0.628, 1.32, 0.4 * i];
      let grip = [hand[0], hand[1], 0.459 * i];
      p.rod([pivot[0], 0.027, pivot[2]], pivot, 0.03);
      p.rod(pivot, grip, 0.024, 'steel');
      p.ball(pivot, 0.047);
      p.rod(hand, grip, 0.02, 'pad');
      p.plate(add(mix(pivot, grip, 0.29), [0, 0, 0.08 * i]), 0.116);
    } else if (band) {
      const q = [kneel ? 0.526 : 0.302, 1.932, 0];
      p.rod(q, hand, 0.012, 'blue');
      handle(p, hand, Z);
      if (i === 1) rail(p, q[0], q[1], 0, 0.225);
    }
  }
  if (machine || band) return;
  let center = single ? p.hand(1) : mix(p.hand(-1), p.hand(1), 0.5);
  if (vGrip) {
    center = add(center, [0, 0.089, 0]);
    for (let i of sides) {
      handle(p, p.hand(i));
      p.rod(p.hand(i), center, 0.013, 'steel');
    }
  } else if (single) handle(p, center, Z);
  else p.bar(undefined, undefined, 0, reverse ? 0.659 : 0.918);
  const q = [0.156, 1.927, single ? 0.221 : 0];
  p.cable(center, q);
  p.ball(q, 0.048);
  let railEnd = add(q, [0.537, 0, 0]);
  p.rod(q, railEnd, 0.028);
  p.rod(railEnd, [railEnd[0], 0.031, railEnd[2]], 0.027);
}

function hang(p) {
  const { id, t } = p;
  const assist = id === 69 || id === 269,
    weighted = id === 70 || id === 271;
  const chin = [68, 69, 70].includes(id),
    ring = id === 300,
    kip = id === 196;
  const sternum = id === 401,
    neg = id === 236,
    scap = id === 311,
    isometric = id === 86;
  let barY = 2.4,
    width = chin ? 0.175 : ring ? 0.231 : id === 446 ? 0.413 : 0.294;
  p.camera = chin ? 32 : ring ? 35 : kip || sternum ? 15 : -39;
  p.elevation = 5;
  let rise = p.u;
  if (neg) {
    rise = phase(t, [
      [0, 1],
      [0.68, 0],
      [0.751, 0],
      [0.95, 1],
      [1, 1],
    ]);
    p.duration = 5.4;
    p.camera = 28;
  }
  if (isometric) {
    p.duration = 5.7;
    rise = phase(t, [
      [0, 0.309],
      [0.18, 0],
      [0.82, 0],
      [1, 0.309],
    ]);
  }
  let chestX = -mix(0.046, 0.167, rise),
    tilt = -2 - 5 * rise;
  if (sternum) {
    chestX = -mix(0.058, 0.279, rise);
    tilt = -4 - 31 * rise;
  }
  if (kip) {
    p.duration = 3.1;
    rise = phase(t, [
      [0, 0],
      [0.16, 0.052],
      [0.56, 1],
      [0.64, 0.938],
      [0.84, 0.285],
      [1, 0],
    ]);
    chestX = 0.14 * sin(360 * t + 12) - 0.09 * rise;
    tilt = 12 * sin(360 * t) - 5 * rise;
  }
  let initial = Math.sqrt(0.606 ** 2 - (width - 0.2) ** 2 - chestX ** 2);
  let chestY = barY - mix(initial, sternum ? -0.121 : ring ? -0.046 : 0.066, rise);
  if (scap || isometric) {
    let shrug = isometric ? 0.055 : 0.06 - 0.087 * rise;
    let elbowRoom = isometric ? rise * 0.17 : 0;
    chestX = -0.04 - 0.028 * rise;
    chestY = barY - Math.sqrt(0.61 ** 2 - (width - 0.2) ** 2 - chestX ** 2) - shrug + elbowRoom;
    tilt = 0;
    p.shrug = shrug;
  }
  p.body([chestX - 0.55 * sin(tilt), chestY - 0.55 * cos(tilt), 0], tilt);
  for (let i of sides) {
    const h = [0, barY, i * width],
      bend = chin ? [0.41 * (1 - rise) - 0.21, -0.94, 0.195 * i] : [-0.18, -0.94, 0.855 * i];
    p.reach(i, h, bend);
    if (ring) {
      let center = add(h, [0, 0.092, 0]);
      for (let j = 1; j <= 14; j++) {
        p.rod(
          add(center, dir((360 * (j - 1)) / 14, 0.092)),
          add(center, dir((360 * j) / 14, 0.092)),
          0.012,
          'pad',
        );
      }
      p.rod(add(h, [0, 0.184, 0]), add(h, [0, 0.486, 0]), 0.011, 'line');
    }
    if (assist) p.stride(i, 4, -84, -72);
    else if (kip) {
      let kick = -sin(360 * t + 30);
      p.stride(i, 6 + kick * 24, -7 + kick * 32, -52);
    } else if ((neg || isometric) && i === -1) {
      const step = isometric ? 0.407 : 0.851;
      const planted = isometric
        ? phase(t, [
            [0, 1],
            [0.205, 0],
            [0.79, 0],
            [1, 1],
          ])
        : phase(t, [
            [0, 1],
            [0.184, 0],
            [0.48, 0],
            [0.785, 1],
            [1, 1],
          ]);
      const support = [0.117, step + 0.098, -0.327];
      const raised = add(support, [0, 0.059, 0.202]);
      const free = add(p.h, [0.021, -0.879, -0.105]);
      let foot =
        planted > 0.5
          ? mix(raised, support, smooth(2 * planted - 1))
          : mix(free, raised, smooth(2 * planted));
      p.plant(i, foot, [1, 0.3, -0.27]);
      p.box([-0.049, step / 2, -0.35], [0.383, step / 2, -0.35], step, 0.205);
    } else if (id === 270) p.stride(i, 2, -8, -13);
    else p.stride(i, sternum ? 9 - 22 * rise : 6, sternum ? -2 - 22 * rise : -6, -40);
  }
  if (!ring) rail(p, 0, barY, 0, 0.633, 0.021, 'steel');
  if (assist) {
    parallel(p, [0, 0.021], [0, barY], 0.569, 0.029);
    let knee = p.knee(1),
      pad = add(knee, [0, -0.11, 0]);
    p.box([pad[0] - 0.195, pad[1], 0], [pad[0] + 0.087, pad[1], 0], 0.083, 0.417);
    p.rod([pad[0], 0.055, 0], [pad[0], pad[1], 0], 0.043);
    p.rod([-0.15, 0.03, 0], [0.205, 0.03, 0], 0.034);
  }
  if (weighted) {
    let q = add(p.h, [0.07, -0.334, 0]);
    for (let i of sides) p.cable(add(p.h, [0.06, 0, i * 0.12]), q);
    p.plate(q, 0.15, X);
  }
  if (id === 270) {
    let sole = add(p.ankle(1), [0.063, -0.096, 0]);
    for (let i of sides) p.rod([0, barY, 0.063 * i], add(sole, [0, 0, i * 0.045]), 0.011, 'blue');
  }
}
function muscleUp(p) {
  // Transition keeps the bar at the waist before raising into support.
  p.camera = 20;
  p.duration = 5.5;
  const u = cycle(p.t);
  let x = phase(u, [
    [0, -0.07],
    [0.36, -0.276],
    [0.59, -0.162],
    [0.73, 0.088],
    [1, -0.042],
  ]);
  let y = phase(u, [
    [0, -0.595],
    [0.373, -0.15],
    [0.571, 0.103],
    [0.76, 0.358],
    [1, 0.575],
  ]);
  let tilt = phase(u, [
    [0, 1],
    [0.37, -8],
    [0.529, 7],
    [0.73, 35],
    [1, 10],
  ]);
  const bar = 2.26;
  p.body([x - 0.55 * sin(tilt), bar + y - 0.55 * cos(tilt), 0], tilt);
  rail(p, 0, bar, 0, 0.618, 0.021);
  for (let i of sides) {
    p.reach(i, [0, bar, i * 0.281], [-1, 0.02, 0.443 * i]);
    p.stride(i, 9 + 19 * sin(247 * u), 1 - 7 * u, -34);
  }
}
function sweep(p) {
  const { id, u } = p;
  if (id === 113) {
    p.body([0, 0.955, 0], -6);
    p.camera = -35;
    p.elevation = 11;
    for (let i of sides) {
      p.plant(i, [i * 0.198, 0.095, i * 0.17], [1, 0.05, 0.055 * i]);
      let hand = mix([0.526, 1.622, 0.068 * i], [0.115, 1.663, 0.279 * i], u);
      p.reach(i, hand, [-0.45, -0.317, 1.262 * i]);
    }
    let a = [1.051, 1.681, 0];
    p.rod([1.051, 0.801, 0], [1.051, 1.787, 0], 0.031);
    p.ball(a, 0.048, 'dark');
    rope(p, a);
    return;
  }
  p.body([-0.085, 0.964, 0], 15);
  for (let i of sides) {
    p.plant(i, [0, 0.095, i * 0.144]);
    let angle = mix(115, 2, u);
    p.limb(i, angle - 5, angle + 5);
  }
  let q = [1.02, 1.99, 0];
  p.camera = 16;
  p.rod([1.02, 1.153, 0], [1.02, 1.99, 0], 0.03);
  p.ball(q, 0.049);
  if (id === 306) rope(p, q);
  else {
    p.bar(undefined, undefined, 0, 0.6);
    p.cable(q, mix(p.hand(-1), p.hand(1), 0.5));
  }
}
function shrug(p) {
  const { id, u } = p;
  stand(p);
  p.shrug = 0.089 * smooth(clamp(u * 1.18));
  p.camera = id === 337 ? 41 : id === 338 ? -38 : 29;
  p.duration = 2.7;
  for (let i of sides) {
    const w = p.limb(
      i,
      id === 337 || id === 338 ? 7 : 15,
      id === 337 || id === 338 ? 9 : 17,
      id === 337 || id === 338 ? 63 : 16,
    );
    if (id === 337) p.db(w, X, 0.92);
    if (id === 338) {
      let pivot = [0.611, 0.604, i * 0.31];
      p.rod(pivot, [pivot[0], 0.023, pivot[2]]);
      p.rod(w, pivot, 0.026, 'steel');
      p.rod([-0.124, 0.025, pivot[2]], [0.681, 0.025, pivot[2]]);
      p.plate(add(mix(pivot, w, 0.548), [0, 0, 0.131 * i]), 0.157);
      handle(p, w, X, 0.114);
    }
  }
  if (id === 337 || id === 338) return;
  if (id === 336) {
    p.bar(undefined, undefined, 0, 0.601);
    floorCable(p, mix(p.hand(1), p.hand(-1), 0.5), 0.399);
  } else {
    p.bar(undefined, undefined, 0.173, 1.68);
    if (id === 339) smith(p, p.hand(1)[0], 1.538, 0.892);
  }
}
function uprightRow(p) {
  const { id, u } = p;
  stand(p);
  p.camera = id === 434 ? 47 : 61;
  for (let i of sides) {
    const w = p.reach(
      i,
      [0.162 + 0.022 * u, 0.949 + 0.403 * u, i * (id === 433 ? 0.281 : 0.234)],
      [0.014, 0.379, i],
    );
    if (id === 435) p.db(w, Z, 0.839);
  }
  if (id === 433) p.bar(undefined, undefined, 0.141, 1.493);
  if (id === 434) {
    p.bar(undefined, undefined, 0, 0.642);
    floorCable(p, mix(p.hand(1), p.hand(-1), 0.5), 0.459);
  }
}
module.exports = function pull(p) {
  const n = p.id;
  if (
    [
      1, 16, 30, 31, 32, 33, 79, 103, 112, 142, 143, 144, 188, 254, 258, 264, 265, 266, 286, 287, 288,
      305, 320, 321, 345, 374, 375, 438, 451,
    ].includes(n)
  )
    return curl(p);
  if (n === 78 || n === 290) return concentration(p);
  if ([17, 298, 326, 330, 331, 448].includes(n)) return wrist(p);
  if (n === 240) return bicepsHigh(p);
  if ([26, 27, 28, 29, 64, 66, 106, 139, 202, 233, 250, 312, 313, 413].includes(n)) return row(p);
  if ([175, 176, 177, 314, 315, 316, 327, 344].includes(n)) return horizontal(p);
  if ([34, 173, 222].includes(n)) return suspendedRow(p);
  if ([198, 204, 205, 206, 207, 291, 347, 437].includes(n)) return lat(p);
  if ([68, 69, 70, 86, 196, 236, 268, 269, 270, 271, 300, 311, 401, 446].includes(n)) return hang(p);
  if (n === 235) return muscleUp(p);
  if ([113, 306, 402].includes(n)) return sweep(p);
  if (n >= 335 && n <= 339) return shrug(p);
  if (n >= 433 && n <= 435) return uprightRow(p);
  throw Error('Unhandled exercise ' + n);
};
