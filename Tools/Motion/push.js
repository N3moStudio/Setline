'use strict';
// Motion clips in a right-handed body frame. The long axes of equipment follow the wrists.
const { add, sub, mul, mix, dir, unit, sin, cos, clamp, smooth, cycle } = require('./rig');
const sides = [-1, 1],
  X = [1, 0, 0],
  Y = [0, 1, 0],
  Z = [0, 0, 1];
const off = (v, x = 0, y = 0, z = 0) => add(v, [x, y, z]);
const toDeg = (x) => (x * 180) / Math.PI;
const center = (p) => mix(p.hand(-1), p.hand(1), 0.5);
function stand(p, split = 0, tilt = 0, wide = 0.16) {
  p.body([0, split ? 0.922 : 0.99, 0], tilt);
  for (const i of sides) p.plant(i, [split * i, 0.095, wide * i], [1, 0, i * 0.18]);
}
function seat(p, tilt = -4, pad = true) {
  p.body([0, 0.56, 0], tilt);
  for (const i of sides) p.plant(i, [0.48, 0.095, 0.21 * i], [1, 1, 0.2 * i]);
  p.bench([-0.145, 0.45, 0], [0.3, 0.45, 0], 0.34);
  if (pad) {
    let s = add(p.h, mul(p.front, -0.141));
    p.box(s, add(s, mul(p.up, 0.66)), 0.085, 0.3);
  }
}
function pulley(p, pos, bottom = 0.035) {
  const [x, y, z] = pos;
  p.rod([x, bottom, z], [x, y + 0.11, z], 0.021);
  p.ball(pos, 0.042, 'dark');
}
function rails(p, x, width, h, lo = 0.08) {
  for (const i of sides) {
    const z = width * i;
    p.rod([x - 0.25, 0.027, z], [x + 0.27, 0.027, z], 0.027, 'rail');
    p.rod([x, 0.027, z], [x, h, z], 0.022, 'rail');
    p.rod([x, Math.max(0.03, lo - 0.03), z], [x, lo + 0.01, z], 0.039, 'dark');
    const y = p.hand(i)[1];
    p.rod([x, y - 0.05, z], [x, y + 0.05, z], 0.043, 'steel');
  }
}
function ring(p, h, i, anchor, at = 0.073) {
  const center = off(h, 0, at);
  let b = h;
  for (let j = 1; j <= 16; j++) {
    let a = off(center, at * sin(j * 22.5), -at * cos(j * 22.5));
    p.rod(b, a, 0.012, 'dark');
    b = a;
  }
  p.rod(off(center, 0, at), anchor, 0.012, 'line');
}
// Solve the lean about both planted ankles, keeping the suspension straps taut and fixed-length.
function lean(offset, anchor, length, sign) {
  const [x, y, z] = sub(offset, anchor);
  let lo = 0,
    hi = 45;
  for (let n = 0; n < 18; n++) {
    const a = (lo + hi) * 0.5;
    const radius = Math.hypot(x + sign * 1.45 * sin(a), y + 0.095 + 1.45 * cos(a), z);
    if (radius < length) lo = a;
    else hi = a;
  }
  return sign * lo;
}
function strap(p, w, a) {
  let s = add(w, mul(unit(sub(a, w)), 0.09));
  p.rod(off(w, 0, 0, -0.05), off(w, 0, 0, 0.05), 0.013, 'dark');
  for (const i of sides) p.cable(off(w, 0, 0, 0.05 * i), s);
  p.rod(s, a, 0.012, 'line');
}
function machineLever(p, i, origin, load = false, axis = Z) {
  let end = p.hand(i);
  let outer = off(end, 0, 0, i * 0.12);
  p.rod(origin, outer, 0.023, 'rail');
  p.rod(outer, off(end, 0, 0, -i * 0.07), 0.017, 'steel');
  p.ball(origin, 0.035, 'dark');
  if (load) p.plate(mix(origin, outer, 0.68), 0.125, axis);
}
function wallBench(p, tilt, floor = false) {
  const decline = tilt < -90;
  p.body([0, floor ? 0.115 : decline ? 0.75 : 0.57, 0], tilt);
  let underside = add(p.h, mul(p.front, -0.118));
  if (!floor) {
    const a = add(underside, mul(p.up, 0.89));
    const b = add(underside, mul(p.up, decline ? -0.38 : -0.065));
    p.bench(a, b, 0.32);
    if (!decline) p.bench(b, [0.31, 0.45, 0], 0.32);
    else {
      p.rod(b, [0.476, 0.595, 0], 0.032);
      p.rod([0.476, 0.595, -0.28], [0.476, 0.595, 0.28], 0.053, 'pad');
    }
  }
  for (const i of sides) {
    if (decline) p.plant(i, [0.415, 0.401, 0.135 * i], [0.55, 1, 0], -6);
    else if (p.id === 115) p.stride(i, 105, 93, 47);
    else p.plant(i, [floor ? 0.605 : 0.46, 0.096, (floor ? 0.18 : 0.246) * i], [0.65, 1, 0.26 * i]);
  }
  p.elevation = 18;
  p.camera = 33;
}
function presses(p) {
  const { id, u } = p,
    floor = id === 117 || id === 118,
    inc = id >= 167 && id <= 170,
    dec = id >= 93 && id <= 97;
  wallBench(p, inc ? -60 : dec ? -105 : -90, floor);
  if (id === 7) {
    // Supinated, horizontal sweeps. Keep both weights level above the back pad.
    p.camera = 12;
    p.elevation = 57;
    p.duration = 5.4;
    const sweep = 8 + 162 * u;
    for (const i of sides) {
      let w = p.reach(
        i,
        off(p.shoulder(i), 0.565 * cos(sweep), 0.112, 0.565 * sin(sweep) * i),
        [0, -1, 0],
      );
      p.db(w, [-sin(sweep), 0, cos(sweep) * i], 0.7);
    }
    return;
  }
  if (id === 272) {
    p.camera = 17;
    p.elevation = 12;
    let arc = 4 - 87 * u;
    for (const i of sides)
      p.reach(i, off(p.shoulder(i), 0.546 * sin(arc), 0.546 * cos(arc), -0.155 * i), [0, -1, 0.9 * i]);
    p.db(off(center(p), -0.035, -0.08), Y, 0.96);
    return;
  }
  if ([59, 97, 170].includes(id)) {
    p.camera = 50;
    p.elevation = 23;
    let arc = -8 + 80 * u;
    for (const i of sides) {
      const w = p.reach(i, off(p.shoulder(i), 0.076, 0.581 * cos(arc), 0.581 * sin(arc) * i), [
        0.88,
        -0.48,
        0.2 * i,
      ]);
      p.db(w, X, 0.84);
    }
    return;
  }
  const close = id === 20,
    wide = id === 21,
    cable = id === 23,
    smith = [25, 96, 169].includes(id);
  const squeeze = id === 108 || id === 152,
    db = [24, 94, 108, 118, 152, 168].includes(id);
  const bottomZ = close ? 0.219 : wide ? 0.49 : squeeze ? 0.071 : db || cable ? 0.417 : 0.392;
  const x0 = inc
    ? 0.085
    : dec
      ? 0.204
      : close
        ? 0.253
        : wide
          ? 0.112
          : squeeze
            ? 0.216
            : floor
              ? 0.156
              : 0.179;
  const z = mix(squeeze ? bottomZ : db || cable ? 0.194 : bottomZ, bottomZ, u);
  const x = mix(smith ? x0 : dec ? 0.067 : 0.005, x0, u);
  const high = Math.sqrt(0.607 ** 2 - (z - 0.2) ** 2 - x * x);
  const low = squeeze
    ? 0.275
    : floor
      ? 0.235
      : wide
        ? 0.206
        : db || cable
          ? 0.214
          : close
            ? 0.173
            : 0.157;
  const y = mix(high, low, u);
  p.camera = id === 152 ? 57 : squeeze ? 24 : wide ? 44 : inc ? 38 : 29;
  if (id === 152) p.elevation = 28;
  for (const i of sides) {
    const w = p.reach(i, off(p.c, x, y, z * i), [
      x0,
      0,
      (squeeze ? 0.042 : Math.max(0.047, bottomZ - 0.2)) * i,
    ]);
    if (db) p.db(w, squeeze ? X : [0.245, 0, i], squeeze ? 0.805 : 0.94);
    if (cable) {
      let a = [p.c[0] + 0.08, 0.09, 0.81 * i];
      p.cable(w, a);
      p.rod(off(a, -0.13, -0.055), off(a, 0.17, -0.055), 0.028);
      p.ball(a, 0.05, 'dark');
      p.rod(off(w, 0, 0, -0.06), off(w, 0, 0, 0.06), 0.019, 'steel');
    }
  }
  if (!cable && !db) {
    p.bar(p.hand(-1), p.hand(1), 0.156, 1.71);
    if (smith) rails(p, p.c[0] + x, 0.616, p.c[1] + 0.75, p.c[1] + 0.085);
  }
}
function chestPress(p) {
  const { id, u } = p,
    band = id === 62,
    decline = id === 95,
    incline = id === 171,
    iso = id === 174;
  if (band) stand(p, 0.247, 6);
  else seat(p, incline ? -17 : -5);
  p.camera = 37;
  p.elevation = 13;
  for (const i of sides) {
    const start = [0.16, -0.11, 0.4 * i],
      finish = [
        incline ? 0.455 : decline ? 0.515 : 0.592,
        incline ? 0.38 : decline ? -0.3 : -0.02,
        (iso ? 0.171 : 0.25) * i,
      ];
    const path = mix(start, finish, u);
    let w = p.reach(i, add(p.c, path, [0.017 * sin(u * 180), 0.012 * sin(u * 180), 0]), [
      0,
      -0.75,
      i * 0.7,
    ]);
    if (band) {
      const a = [-0.78, 1.4, 0.07 * i];
      p.rod([a[0], 0.02, 0], [a[0], 1.56, 0], 0.024);
      p.rod(w, a, 0.01, 'blue');
    } else {
      const pivot = [-0.242, 1.75, 0.48 * i];
      p.rod([-0.242, 0.028, 0.48 * i], pivot, 0.03);
      p.rod([-0.242, 0.028, 0.48 * i], [0.24, 0.028, 0.48 * i], 0.026);
      machineLever(p, i, pivot, iso || incline);
    }
  }
}
function uprightFly(p) {
  const { id, u } = p,
    pec = id === 46,
    seated = pec || id === 60 || id === 318;
  const low = id === 221,
    over = id === 49 || low,
    rev = [13, 279, 281, 289].includes(id),
    single = [289, 343].includes(id);
  const suspension = id === 61;
  let f = rev ? 1 - u : u;
  if (over) {
    f = cycle(p.t * 2);
    p.duration = 6;
  }
  if (suspension) {
    f = 1 - u;
    const a = 59 - 74 * f,
      e = -25 + 11 * f;
    const offset = [0.586 * cos(a) * cos(e), 0.586 * sin(e), 0.2 + 0.586 * sin(a) * cos(e)];
    const tilt = lean(offset, [-1.2, 2.2, 0.72], 2.16, 1);
    p.body([0.9 * sin(tilt), 0.095 + 0.9 * cos(tilt), 0], tilt);
    for (const i of sides) p.plant(i, [0, 0.095, 0.168 * i], [1, 0, 0]);
  } else if (seated) seat(p);
  else if (id === 281) {
    seat(p, 3, false);
    p.box([0.17, 0.72, 0], [0.17, 1.2, 0], 0.08, 0.26);
  } else stand(p, over || id === 58 ? 0.21 : 0, over ? 8 : 0);
  p.camera = rev ? -55 : 61;
  p.elevation = pec ? 14 : 17;
  for (const i of sides) {
    if (single && i < 0) {
      p.limb(i, -20, 55, 24);
      continue;
    }
    if (pec) {
      // The forearm pads sweep forward together, maintaining the elbow bend.
      const b = 69 - 89 * f;
      const el = off(p.shoulder(i), 0.316 * cos(b), -0.05, 0.316 * i * sin(b));
      const w = off(el, 0, 0.29, 0);
      p.arm(i, el, w);
      const pad = off(el, 0.038, 0, 0.043 * i),
        pivot = [0, 1.664, 0.2 * i];
      p.rod(pad, off(pad, 0, 0.23), 0.05, 'pad');
      p.rod(off(pad, 0, 0.23), off(pad, 0, 1.664 - pad[1]), 0.024);
      p.rod(off(pad, 0, 1.664 - pad[1]), pivot, 0.024);
      p.rod(pivot, [-0.229, 1.664, 0.2 * i], 0.022);
      p.rod([-0.229, 0.02, 0.2 * i], [-0.229, 1.664, 0.2 * i], 0.021);
      continue;
    }
    const open = low ? 63 : suspension ? 59 : 79;
    const near = single ? -38 : over ? -24 : rev ? (id === 13 ? 4 : -11) : -15;
    const a = mix(open, near, f);
    const elevation = low
      ? mix(-59, 5, f)
      : id === 49
        ? mix(5, -23, f)
        : suspension
          ? -25 + 11 * f
          : -5;
    const crossing = over ? i * 0.044 * (p.t < 0.5 ? 1 : -1) * smooth((f - 0.75) * 4) : 0;
    const r = 0.586;
    const w = p.reach(
      i,
      off(
        p.shoulder(i),
        r * cos(a) * cos(elevation),
        r * sin(elevation) + crossing,
        i * r * sin(a) * cos(elevation),
      ),
      [-0.3, -1, 0.4 * i],
    );
    if (suspension) strap(p, w, [-1.2, 2.2, 0.72 * i]);
    if (id === 58) {
      let a = [-0.78, 1.47, 0.079 * i];
      p.rod(a, w, 0.009, 'blue');
      p.rod([-0.78, 0.03, 0], [-0.78, 1.63, 0], 0.023);
    }
    if (id === 60 || id === 281) {
      const pivot = [id === 281 ? 0.19 : -0.195, 1.67, 0.2 * i],
        top = [w[0], 1.67, w[2]];
      p.rod(top, off(w, 0, -0.08), 0.015, 'steel');
      p.rod(top, pivot, 0.02);
      p.rod(pivot, [pivot[0], 0.033, pivot[2]], 0.021);
      p.ball(pivot, 0.034, 'dark');
    }
    if ([49, 221, 279, 289, 318, 343].includes(id)) {
      const a = [
        rev ? 0.86 : seated ? -0.29 : -0.34,
        low ? 0.075 : seated ? 1.09 : id === 49 ? 1.76 : 1.48,
        (rev ? -1 : 1) * i * 1.01,
      ];
      pulley(p, a);
      p.cable(w, a);
    }
  }
  if (id === 13) {
    const mid = midBand(p);
    p.rod(p.hand(-1), mid, 0.011, 'blue');
    p.rod(mid, p.hand(1), 0.011, 'blue');
  }
}
function midBand(p) {
  const mid = center(p);
  mid[0] = Math.max(mid[0], p.c[0] + 0.138);
  return mid;
}
function upperBack(p) {
  const { id, u } = p,
    supported = id !== 280,
    y = id === 67;
  p.camera = y ? -38 : -54;
  p.elevation = 18;
  if (supported) {
    p.body([0, 0.735, 0], 52);
    let surface = add(p.h, mul(p.front, 0.138));
    p.bench(add(surface, mul(p.up, -0.234)), add(surface, mul(p.up, 0.55)), 0.296);
    for (const i of sides) p.plant(i, [-0.602, 0.095, 0.203 * i], [1, 1, 0.3 * i]);
  } else {
    p.body([-0.135, 0.875, 0], 70);
    for (const i of sides) p.plant(i, [0.006, 0.095, 0.206 * i], [1, 0.12, 0.33 * i]);
  }
  for (const i of sides) {
    const a = y ? 128 : 86;
    const w = p.limb(i, 7 + (a - 7) * u, 6 + (a - 21) * u, y ? 37 : 84);
    p.db(w, y ? [0.73, 0, -i] : X, 0.8);
  }
}
function shoulderPress(p) {
  const { id, u } = p;
  const kb = id === 192,
    arn = id === 6,
    smith = id === 245,
    bar = [243, 245, 324, 398].includes(id);
  const machine = id === 328 || id === 333,
    seated = [6, 324, 325, 328, 332, 333].includes(id);
  if (seated) seat(p, bar ? -8 : -5, ![6, 325].includes(id));
  else stand(p, 0, bar ? -3 : 0, id === 398 ? 0.114 : 0.17);
  p.camera = bar ? 39 : kb ? 42 : 52;
  p.elevation = 10;
  if (bar) p.headTilt = -6 * (1 - u);
  for (const i of sides) {
    if (kb && i < 0) {
      p.limb(i, 2, 16, 69);
      continue;
    }
    let w;
    if (arn) {
      const start = off(p.c, 0.258, 0.01, i * 0.15),
        wide = off(p.c, 0.136, 0.192, i * 0.391);
      const mid = mix(start, wide, smooth(u / 0.54)),
        top = off(p.c, 0.033, 0.592, i * 0.216);
      w = p.reach(i, mix(mid, top, smooth((u - 0.34) / 0.66)), [
        0.03,
        -1,
        i * (0.08 + 0.91 * smooth(u / 0.56)),
      ]);
      p.db(w, [sin(u * 180), 0, i * cos(u * 180)], 0.827);
    } else {
      const dx = bar
        ? smith
          ? 0.192
          : 0.209 - 0.201 * smooth((u - 0.38) / 0.62)
        : (kb ? 0.216 : 0.139) - 0.124 * u;
      const z = bar
        ? id === 398
          ? 0.257
          : 0.284
        : kb
          ? 0.219 + 0.071 * sin(u * 180)
          : 0.394 - 0.178 * u;
      const y0 = bar ? -0.01 : kb ? 0.042 : machine ? 0.067 : 0.086;
      const y1 = Math.sqrt(0.604 ** 2 - (z - 0.2) ** 2 - dx * dx);
      w = p.reach(i, off(p.c, dx, mix(y0, y1, u), i * z), [
        bar ? 0.46 : 0.21,
        -1,
        i * (bar ? 0.25 : kb ? 0.42 : 0.7),
      ]);
      if (machine) {
        const a = [-0.36, 0.81, i * 0.525];
        p.rod([-0.36, 0.03, 0.525 * i], a, 0.029);
        p.rod([-0.36, 0.03, 0.525 * i], [0.2, 0.03, 0.525 * i], 0.028);
        machineLever(p, i, a, id === 333);
      } else if (kb) p.kb(w, [-0.33, -0.77, 0.446], 0.875);
      else if (!bar) p.db(w, [0.235, 0, i], 0.969);
    }
  }
  if (bar) p.bar(p.hand(-1), p.hand(1), 0.151, 1.57);
  if (smith) rails(p, p.c[0] + 0.192, 0.53, p.c[1] + 0.71, p.c[1] - 0.07);
}
function lateralRaise(p) {
  const { id, u } = p;
  if (id === 322 || id === 215) seat(p, 0, id === 215);
  else stand(p);
  p.camera = 53;
  p.elevation = 9;
  for (const i of sides) {
    if (id === 348 && i < 0) {
      p.reach(i, [0.084, 1.43, -0.72], [0, -1, 0]);
      p.rod([0.084, 0.024, -0.72], [0.084, 1.58, -0.72], 0.029);
      continue;
    }
    if (id === 215) {
      const el = off(p.shoulder(i), 0.048, -0.316 * cos(8 + 76 * u), 0.316 * i * sin(8 + 76 * u));
      const w = off(el, 0.286, 0.048, 0);
      p.arm(i, el, w);
      const pivot = [-0.16, p.c[1], 0.2 * i];
      p.rod(pivot, [-0.16, 0.035, 0.2 * i], 0.025);
      let pad = add(mix(p.shoulder(i), el, 0.79), [
        0,
        0.067 * sin(8 + 76 * u),
        0.068 * i * cos(8 + 76 * u),
      ]);
      p.rod(pivot, [pivot[0], pad[1], pad[2]], 0.025);
      p.rod([pivot[0], pad[1], pad[2]], off(pad, 0.08), 0.026);
      p.rod(off(pad, -0.045), off(pad, 0.085), 0.059, 'pad');
      p.rod(off(pad, 0.082), w, 0.014, 'steel');
      continue;
    }
    const y = id === 399;
    const axis = y ? 67 : 80;
    const a = id === 242 ? 164 : y ? 137 : 86;
    let w;
    if ([213, 348, 399].includes(id)) {
      const angle = (y ? 3 : 1) + u * (a - 1);
      const dx = mix(0.19, y ? 0.303 : 0.127, u);
      const extent = Math.sqrt(0.593 ** 2 - dx * dx);
      w = p.reach(
        i,
        off(p.shoulder(i), dx, -extent * cos(angle), i * (extent * sin(angle) - 0.137 * (1 - u))),
        [-0.7, 0, i * 0.44],
      );
      const anchor = id === 348 ? [0.084, 0.079, -0.72] : [0.26, 0.074, -0.57 * i];
      if (id !== 348) pulley(p, anchor);
      p.cable(w, anchor);
    } else {
      const theta = 10 + (a - 10) * u;
      w = p.limb(i, theta + 3, theta - 8, axis);
      if (id === 212) p.rod([0, 0.025, 0.163 * i], w, 0.01, 'blue');
      else if (id === 242) p.plate(w, 0.093, X);
      else p.db(w, X, 0.86);
    }
  }
}
function frontRaise(p) {
  const { id, u } = p;
  p.camera = id === 129 ? 27 : 39;
  if (id === 129) {
    const d = 118 + 55 * u;
    let a = lean([0.592 * sin(d), -0.592 * cos(d), 0.23], [1.05, 2.28, 0.35], 1.05, -1);
    p.body([0.9 * sin(a), 0.095 + 0.9 * cos(a), 0], a);
    for (const i of sides) p.plant(i, [0, 0.095, i * 0.154]);
  } else stand(p);
  if (id === 260 || id === 261) {
    let z = id === 261 ? 0.044 : 0.153;
    for (const i of sides) p.reach(i, off(p.c, 0.21 + 0.359 * u, -0.09, i * z), [-0.14, -1, i * 0.7]);
    p.plate(center(p), 0.161, id === 261 ? Z : X);
    return;
  }
  for (const i of sides) {
    const suspension = id === 129;
    const d = suspension ? 118 + 55 * u : 18 + 72 * u;
    const w = p.reach(
      i,
      off(p.shoulder(i), 0.592 * sin(d), -0.592 * cos(d), (id === 259 ? -0.053 : 0.03) * i),
      [-1, -1, 0.09 * i],
    );
    if (id === 128) p.db(w, Z, 0.87);
    if (id === 125) p.rod([0.013, 0.02, 0.17 * i], w, 0.009, 'blue');
    if (suspension) strap(p, w, [1.05, 2.28, 0.35 * i]);
  }
  if (id === 259) p.plate(center(p), 0.161, [sin(90 * u), -cos(90 * u), 0]);
  if (id === 126 || id === 127)
    p.bar(p.hand(-1), p.hand(1), id === 126 ? 0.111 : 0, id === 126 ? 1.33 : 0.68);
  if (id === 127) {
    let a = [-0.525, 0.073, 0];
    pulley(p, a);
    p.cable(center(p), a);
  }
}
function dips(p) {
  const { id, u } = p,
    assist = id === 56 || id === 421,
    weighted = id === 57 || id === 422,
    rings = id === 299,
    triceps = id >= 420;
  p.camera = 29;
  const tilt = triceps ? 4 + 3 * u : 15 + 8 * u;
  const sh = [triceps ? 0 : 0.076 + 0.051 * u, 1.71 - 0.239 * u, 0],
    hands = 1.12;
  p.body(off(sh, -0.55 * sin(tilt), -0.55 * cos(tilt)), tilt);
  for (const i of sides) {
    p.stride(i, assist ? 3 : 6, -71, -55);
    const z = i * (triceps ? 0.247 : rings ? 0.292 : 0.31);
    const w = p.reach(i, [0, hands, z], [-1, 0, i * (triceps ? 0.134 : 0.45)]);
    if (rings) ring(p, w, i, [0, 2.18, z + i * 0.16], 0.092);
    else {
      p.rod([-0.318, hands, z], [0.25, hands, z], 0.025, 'steel');
      p.rod([0.25, 0.028, z], [0.25, hands, z], 0.027);
      p.rod([-0.304, 0.03, z], [0.41, 0.03, z], 0.029);
    }
  }
  if (assist) {
    const top = p.knee(1)[1] - 0.104;
    p.box([-0.43, top, 0], [0.03, top, 0], 0.074, 0.37);
    p.rod([-0.24, 0.015, 0], [-0.24, top, 0], 0.042);
    p.rod([0.364, 0.034, 0], [0.364, 1.394, 0], 0.044);
    p.rod([0.364, top, 0], [0, top, 0], 0.025);
  }
  if (weighted) {
    const k = off(p.h, 0.05, -0.306);
    p.plate(k, 0.128, X);
    for (const i of sides) p.cable(off(p.h, 0, 0.042, i * 0.164), k);
  }
}
function backDip(p) {
  const { id, u } = p,
    bench = id === 19;
  p.camera = 22;
  const ht = bench ? 0.45 : 0;
  const x = bench ? 0.176 : 0.224;
  const h = ht + (bench ? 0.069 : 0.161) - (bench ? 0.12 : 0.054) * u;
  p.body([x, h, 0], bench ? 3 : -26);
  for (const i of sides) {
    p.plant(i, [bench ? 0.91 : 0.85, 0.095, 0.162 * i], [1, 1, 0], bench ? 27 : 0);
    p.reach(i, [0, ht + 0.052, 0.248 * i], [-1, 0, 0.25 * i]);
  }
  if (bench) p.bench([-0.338, 0.45, 0], [0.059, 0.45, 0], 0.75);
}
function dipLever(p) {
  const { u, id } = p;
  seat(p, id === 319 ? 1 : -6);
  p.camera = 28;
  for (const i of sides) {
    const w = p.reach(i, [0.14 - 0.07 * u, 0.845 - 0.324 * u, 0.317 * i], [-1, 0, 0.21 * i]);
    const ax = [-0.353, 0.72, 0.443 * i];
    p.rod(ax, [-0.353, 0.029, 0.443 * i], 0.035);
    p.rod([-0.353, 0.029, 0.443 * i], [0.21, 0.029, 0.443 * i], 0.027);
    machineLever(p, i, ax, id === 319);
  }
  p.rod([0.216, 0.68, -0.243], [0.216, 0.68, 0.243], 0.043, 'pad');
}
function pushUp(p) {
  const { id, u, t } = p,
    kn = id === 199,
    diamond = id === 101,
    narrow = id === 276,
    rings = id === 301;
  const clap = id === 72,
    taps = id === 334,
    single = id === 239;
  p.camera = taps ? 47 : diamond ? 43 : 22;
  p.elevation = taps ? 34 : diamond ? 25 : 15;
  const h = rings ? 0.4 : single ? 0.415 : id === 172 ? 0.398 : 0;
  const by = kn ? 0.069 : id === 100 ? 0.561 : 0.17;
  const len = kn ? 1.008 : single || taps ? 1.405 : 1.455;
  let r = taps ? 0 : u,
    air = 0;
  if (clap) {
    p.duration = 2.4;
    r =
      smooth(t / 0.26) * (1 - smooth((t - 0.26) / 0.21)) +
      0.39 * smooth((t - 0.781) / 0.072) * (1 - smooth((t - 0.853) / 0.147));
    air = t > 0.47 && t < 0.781 ? sin(((t - 0.47) / 0.311) * 180) : 0;
  }
  const top = h + (diamond ? 0.61 : 0.649);
  const sh = top - r * (diamond ? 0.263 : 0.321) + air * 0.159;
  const theta = toDeg(Math.asin((sh - by) / len));
  const x = len * cos(theta),
    ax = Math.sqrt(len ** 2 - (top - by) ** 2) - 0.027;
  p.body([x - 0.55 * cos(theta), sh - 0.55 * sin(theta), 0], 90 - theta, taps ? 3 * sin(t * 360) : 0);
  for (const i of sides) {
    if (kn) p.leg(i, [0, by, 0.1 * i], [-0.398, 0.271, 0.098 * i], -48);
    else p.plant(i, [0, by, i * (single || taps ? 0.36 : 0.152)], [0, 1, 0], -76);
    let z = i * (diamond ? 0.051 : narrow ? 0.179 : single ? 0.172 : 0.253);
    let w = [ax, h + 0.052, z];
    if (taps) {
      const f = t * 2 - (i === 1 ? 0 : 1),
        a = f >= 0 && f <= 1 ? cycle(f) : 0;
      w = mix(w, off(p.shoulder(-i), -0.045, -0.08, 0.015 * i), a);
      w[1] += 0.049 * sin(a * 180);
      p.duration = 4.2;
    }
    if (clap) w = [ax + 0.145 * air, 0.052 + 0.325 * air, mix(z, 0.038 * i, air)];
    if (single && i < 0) {
      p.reach(i, off(p.h, 0.071, 0.15, -0.073), [-1, 1, -1]);
      continue;
    }
    const hand = p.reach(i, w, [-1, 0, i * (diamond || narrow ? 0.17 : 0.595)]);
    if (rings) ring(p, hand, i, [ax, 1.478, 0.497 * i]);
  }
  if (id === 277) p.plate(add(p.h, mul(p.up, 0.337), mul(p.front, -0.149)), 0.169, p.front);
  if (h && !rings) p.bench([ax - 0.196, h, 0], [ax + 0.18, h, 0], 0.725);
  if (id === 100) p.bench([-0.242, 0.391, 0], [0.18, 0.391, 0], 0.46);
}
function inverted(p) {
  const { id, u } = p;
  p.camera = 26;
  if (id === 252) {
    let a = 132 + 23 * u;
    let height = 0.642 - 0.221 * u;
    const y = height - 0.55 * cos(a);
    const hx = Math.sqrt(0.909 ** 2 - (y - 0.17) ** 2);
    p.body([hx, y, 0], a);
    for (const i of sides) {
      p.plant(i, [0, 0.17, i * 0.165], [0, 1, 0.1 * i], -75);
      p.reach(i, [0.878, 0.055, 0.25 * i], [-1, 0, 0.53 * i]);
    }
  } else {
    const hold = id === 145,
      tilt = hold ? 179.3 + 1.46 * sin(360 * p.t) : 178 - 9 * u;
    const c = [
      hold ? 0.014 * sin(p.t * 360) : 0.05 + 0.027 * u,
      hold ? 0.661 + 0.002 * p.s : 0.66 - 0.258 * u,
      0,
    ];
    p.body(off(c, -0.55 * sin(tilt), -0.55 * cos(tilt)), tilt);
    p.headTilt = -17;
    for (const i of sides) {
      p.reach(i, [0, 0.055, 0.262 * i], [-1, 0, 0.58 * i]);
      p.stride(i, -tilt, -tilt, 114);
    }
    if (!hold) p.box([-0.281, 0.012, 0], [0.29, 0.012, 0], 0.024, 0.8, 'pad');
  }
}
function landmine(p) {
  stand(p, 0.16, 5);
  p.camera = 36;
  const a = [1.89, 0.06, 0.224],
    d = 2.228;
  const theta = 40.6 + p.u * 13.33;
  const b = off(a, -d * cos(theta), d * sin(theta));
  const hand = p.reach(1, b, [0, -1, 0.34]);
  p.limb(-1, 12, 33, 30);
  p.rod(a, add(hand, mul(unit(sub(hand, a)), 0.09)), 0.018, 'steel');
  p.plate(mix(hand, a, 0.1), 0.166, unit(sub(hand, a)));
  p.ball(a, 0.065, 'dark');
}
function pulleyOver(p) {
  seat(p, -8);
  const a = 150 - 118 * p.u;
  p.camera = 24;
  for (const i of sides) {
    const w = p.limb(i, a, a + 81, 4);
    const origin = off(p.c, 0, 0, 0.338 * i);
    const elbow = p.elbow(i);
    const pad = off(elbow, 0.04 * sin(a), -0.04 * cos(a));
    p.rod(origin, [origin[0], 0.034, origin[2]], 0.029);
    const outer = [pad[0], pad[1], origin[2]];
    p.rod(origin, outer, 0.025);
    p.rod(pad, outer, 0.044, 'pad');
    p.rod(outer, off(w, 0, 0, i * 0.069), 0.02);
  }
  p.bar(p.hand(-1), p.hand(1), 0, 0.71);
}
module.exports = (p) => {
  switch (p.id) {
    case 7:
    case 20:
    case 21:
    case 22:
    case 23:
    case 24:
    case 25:
    case 59:
    case 93:
    case 94:
    case 96:
    case 97:
    case 108:
    case 115:
    case 117:
    case 118:
    case 152:
    case 167:
    case 168:
    case 169:
    case 170:
    case 272:
      return presses(p);
    case 62:
    case 63:
    case 95:
    case 171:
    case 174:
      return chestPress(p);
    case 13:
    case 46:
    case 49:
    case 58:
    case 60:
    case 61:
    case 221:
    case 279:
    case 281:
    case 289:
    case 318:
    case 343:
      return uprightFly(p);
    case 65:
    case 67:
    case 280:
      return upperBack(p);
    case 6:
    case 192:
    case 243:
    case 244:
    case 245:
    case 324:
    case 325:
    case 328:
    case 332:
    case 333:
    case 398:
      return shoulderPress(p);
    case 212:
    case 213:
    case 214:
    case 215:
    case 242:
    case 322:
    case 348:
    case 399:
      return lateralRaise(p);
    case 125:
    case 126:
    case 127:
    case 128:
    case 129:
    case 259:
    case 260:
    case 261:
      return frontRaise(p);
    case 55:
    case 56:
    case 57:
    case 299:
    case 420:
    case 421:
    case 422:
      return dips(p);
    case 19:
    case 119:
      return backDip(p);
    case 319:
    case 329:
      return dipLever(p);
    case 72:
    case 100:
    case 101:
    case 172:
    case 199:
    case 239:
    case 275:
    case 276:
    case 277:
    case 301:
    case 334:
      return pushUp(p);
    case 145:
    case 146:
    case 252:
      return inverted(p);
    case 273:
      return pulleyOver(p);
    case 346:
      return landmine(p);
    default:
      throw Error('Not a push pose: ' + p.id);
  }
};
