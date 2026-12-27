// Metric-space keyframing for the floor, suspended and resisted trunk drills.
const { add, sub, mul, mix, dir, unit, sin, cos, clamp, smooth, cycle } = require('./rig');
const sides = [-1, 1],
  X = [1, 0, 0],
  Y = [0, 1, 0],
  Z = [0, 0, 1];
const phase = (x, a, b) => smooth((x - a) / (b - a));
const alternate = (p, i) => smooth(i * p.s);
const local = (p, o, x, y, z = 0) => add(o, mul(p.front, x), mul(p.up, y), mul(p.side, z));
function temples(p) {
  for (const i of sides)
    p.reach(i, local(p, p.c, 0.014, 0.163, 0.104 * i), local(p, [0, 0, 0], 0.42, -0.13, i));
}
function crossed(p, weighted = false, d = 0.161) {
  const center = local(p, p.c, d, -0.128);
  for (const i of sides)
    p.reach(
      i,
      add(center, mul(p.side, weighted ? 0.119 * i : -0.063 * i)),
      local(p, [0, 0, 0], 0.58, -1, 0.4 * i),
    );
  if (weighted) p.plate(center, 0.134, p.front);
}
function armsDown(p, y = 0.05) {
  for (const i of sides) p.reach(i, [0.047, y, 0.24 * i], [0, -0.15, i]);
}
function supine(p) {
  const { u, id, s } = p;
  p.camera = 22;
  p.elevation = 21;
  p.body([0, 0.143, 0], -90);
  if (id === 2 || id === 120) {
    p.camera = id === 2 ? 39 : 20;
    p.elevation = id === 2 ? 35 : 13;
    p.duration = 2.3;
    armsDown(p);
    for (const i of sides) {
      let d = 109 + (id === 2 ? 6 : 14) * i * s,
        w = id === 2 ? 3 + 22 * cos(720 * p.t) : 0;
      p.stride(i, d + 1, d - 2, 71, w);
    }
  } else if (id === 35 || id === 36) {
    p.duration = 4;
    p.camera = 29;
    p.body([0, 0.14, 0], -69 + 8 * Math.abs(s), 34 * s);
    p.headTilt = 11;
    temples(p);
    for (const i of sides) {
      const v = 0.5 + 0.5 * i * s;
      p.stride(
        i,
        mix(id === 35 ? 104 : 132, 204, v),
        mix(id === 35 ? 100 : 127, 87, v),
        mix(60, 31, v),
      );
    }
  } else if (id === 85) {
    p.duration = 5;
    p.camera = 24;
    for (const i of sides) {
      let v = alternate(p, i),
        a = alternate(p, -i);
      p.stride(i, 180 - 85 * v, 90 + v, 70);
      p.limb(i, 184 + 88 * a, 176 + 88 * a, 4);
    }
  } else if (id === 151) {
    p.body([0, 0.14, 0], -74, 0, 21 * s);
    p.camera = 9;
    p.elevation = 48;
    for (const i of sides) {
      p.plant(i, [0.32, 0.095, 0.156 * i], Y);
      p.reach(i, [0.108 + 0.139 * i * s, 0.109, i * 0.239 + 0.063 * s], [0, 0.32, i]);
    }
  } else if (id === 166 || id === 253) {
    const rock = id === 166 ? s * 10 : 0;
    p.duration = id === 166 ? 2.8 : 1.9;
    p.body([0, 0.14, 0], -68 + rock);
    p.headTilt = 6;
    for (const i of sides) {
      p.stride(i, 114 - rock, 111 - rock, 61 - rock);
      if (id === 166) p.limb(i, 247 - rock, 242 - rock, 2);
      else p.limb(i, 69 + 5 * s, 68 + 6 * s, 4);
    }
  } else if ([179, 436, 416].includes(id)) {
    const bent = id === 179,
      touch = id === 416;
    p.body([0, 0.14, 0], touch ? -90 + 28 * u : -89 + (bent ? 57 : 52) * u);
    p.headTilt = 8 * u;
    for (const i of sides) {
      const theta = touch ? 179 : 94 + (bent ? 97 : 64) * u;
      p.stride(i, theta, theta - (bent ? 105 * u : 5), touch ? 67 : 50);
      if (touch) p.reach(i, add(p.ankle(i), [-0.04, 0.017, i * 0.05]), [-1, 0, i * 0.5]);
      else if (bent) p.limb(i, 84 + 23 * u, 83 + 14 * u, 4);
      else p.limb(i, 267 - 130 * u, 264 - 135 * u, -2);
    }
  } else if ([226, 228, 285].includes(id)) {
    const curl = id === 285 ? u : id === 226 ? phase(u, 0.65, 1) * 0.64 : 0;
    p.body([0, 0.14 + 0.131 * curl, 0], -90 - 13 * curl);
    armsDown(p);
    for (const i of sides) {
      if (id === 228) p.stride(i, 97 + 82 * u, 93 + 82 * u, 51 + 29 * u);
      else if (id === 285) p.stride(i, 180 + 28 * u, 90 + 22 * u, 62);
      else p.stride(i, 139 + 65 * u, 36 + 53 * u, 38 * u);
    }
  } else {
    const decline = id === 98 || id === 99,
      sit = id === 363 || id === 364;
    const base = decline ? 0.641 : 0.14,
      offset = decline ? -20 : 0;
    p.body(
      [0, base, 0],
      -90 + offset + (sit ? 69 : 21) * u,
      id === 110 ? 27 * u : id === 238 ? 11 * u : 0,
    );
    p.headTilt = 7 * u;
    if (decline) {
      p.bench([-0.91, 0.17, 0], [0.401, 0.65, 0]);
      p.rod([0.47, 0.84, -0.235], [0.47, 0.84, 0.235], 0.076, 'pad');
      p.rod([0.752, 0.623, -0.234], [0.752, 0.623, 0.234], 0.06, 'pad');
      for (let i of sides) {
        p.rod([0.34, 0.576, i * 0.172], [0.47, 0.84, i * 0.172]);
        p.rod([0.34, 0.576, i * 0.172], [0.752, 0.623, i * 0.172]);
        p.plant(i, [0.696, 0.519, i * 0.092], Y, 22);
      }
    } else if (id === 110) {
      p.camera = 32;
      p.plant(-1, [0.54, 0.095, -0.125], Y);
      p.plant(1, add(p.knee(-1), [-0.051, 0.069, 0.017]), [0, 0.1, 1], 62);
    } else if (id === 238) {
      p.camera = 39;
      p.elevation = 29;
      for (let i of sides) p.plant(i, [0.41, 0.155 + i * 0.059, -0.265], [0, 0.114, -1], 11);
    } else for (const i of sides) p.plant(i, [0.587, 0.095, i * 0.133], Y);
    if ([110, 238, 80].includes(id)) temples(p);
    else crossed(p, [82, 99, 364].includes(id));
  }
}
function twists(p) {
  const { id, u, s } = p;
  p.camera = 53;
  p.elevation = 19;
  if (id === 309 || id === 310) {
    p.body([0, 0.14, 0], -30, 38 * s);
    p.duration = 4.4;
    for (const i of sides) p.plant(i, [0.71, 0.094, 0.128 * i], Y);
    if (id === 310) crossed(p, true, 0.273);
    else for (let i of sides) p.reach(i, local(p, p.c, 0.454, -0.104, i * 0.042), [0, -1, 0.25 * i]);
  } else if (id === 340) {
    p.camera = 72;
    p.body([0, 0.81, 0], 0, 0, 44 + 26 * u);
    for (let i of sides) {
      p.plant(i, [0, 0.139, -0.602 + 0.138 * i], [1, 0, 0], 0);
      p.rod([i * 0.205, 0.12, -0.641], [i * 0.205, 0.662, 0.014], 0.031);
      p.rod([i * 0.205, 0.033, -0.569], [i * 0.205, 0.033, 0.305], 0.031);
      p.rod([i * 0.205, 0.033, 0.25], [i * 0.205, 0.662, 0.014], 0.031);
    }
    p.rod([-0.189, 0.633, 0.046], [0.189, 0.633, 0.046], 0.09, 'pad');
    p.rod([-0.207, 0.116, -0.581], [0.207, 0.116, -0.581], 0.086, 'pad');
    p.box([0, 0.047, -0.816], [0, 0.047, -0.387], 0.087, 0.39, 'pad');
    crossed(p);
  } else {
    p.camera = 68;
    p.body([0, 0.977, 0], 0, 0, 22 * u);
    for (let i of sides) p.plant(i, [0, 0.094, 0.207 * i]);
    p.db(p.limb(1, -2, 6, 64), X);
    p.reach(-1, [0.07, 1.039, -0.17], [-1, 0, -1]);
  }
}
function neck(p) {
  const { id, u } = p;
  const faceUp = id < 231,
    weighted = id % 2 === 0,
    d = faceUp ? 1 : -1;
  p.camera = faceUp ? -17 : 17;
  p.elevation = 16;
  p.body([0, 0.65, 0], -90 * d);
  p.headTilt = faceUp ? 21 * u : 22 * (1 - u);
  p.bench([-0.616 * d, 0.515, 0], [1.1 * d, 0.515, 0]);
  const nu = add(mul(p.up, cos(p.headTilt)), mul(p.front, sin(p.headTilt)));
  const nf = add(mul(p.front, cos(p.headTilt)), mul(p.up, -sin(p.headTilt)));
  const o = add(local(p, p.c, 0.014, 0.055), mul(nu, 0.204), mul(nf, d * 0.148));
  for (let i of sides) {
    p.stride(i, 90 * d, 89 * d, 90 * d);
    if (weighted) p.reach(i, add(o, [0, 0, i * 0.116]), [0.33 * d, 0.7, i]);
    else p.reach(i, [0, 0.561, i * 0.218], [0, -1, i]);
  }
  if (weighted) p.plate(o, 0.12, nf);
}
function quadruped(p) {
  const { id, u, s } = p;
  p.camera = 22;
  p.elevation = 13;
  if (id === 3 || id === 48) {
    let wheel = id === 3;
    let angle = wheel ? 55 + 20 * u : 14 + 60 * u;
    let ha = wheel ? 35 + 31 * u : -9;
    let hip = add([0, 0.069, 0], dir(180 - ha, 0.46));
    p.body(hip, angle);
    p.headTilt = wheel ? -9 : 8 + 11 * u;
    for (let i of sides) {
      p.leg(i, [0, 0.069, i * 0.1], [-0.447, 0.107, i * 0.1], -103);
      if (wheel)
        p.reach(
          i,
          [p.c[0] + Math.sqrt(Math.max(0.006, 0.603 ** 2 - (p.c[1] - 0.154) ** 2)), 0.154, i * 0.12],
          [-1, 0, i * 0.3],
        );
    }
    if (wheel) {
      let center = mix(p.hand(-1), p.hand(1), 0.5);
      p.plate(center, 0.154);
      p.rod(add(center, [0, 0, -0.195]), add(center, [0, 0, 0.195]), 0.017, 'steel');
      let spoke = [0.11 * sin(349 * u), -0.11 * cos(349 * u), 0.034];
      p.ball(add(center, spoke), 0.009, 'steel');
    } else {
      let anchor = [1.07, 1.826, 0],
        knot = local(p, p.c, -0.092, 0.36);
      p.rod([1.148, 0.025, 0], [1.148, 1.909, 0]);
      p.rod([1.148, 1.826, 0], anchor);
      p.plate(anchor, 0.059);
      p.cable(anchor, knot);
      temples(p);
      for (let i of sides) p.rod(knot, p.hand(i), 0.017, 'dark');
    }
  } else if (id === 411) {
    p.body([0, 0.139, 0], 90 - 11 * u);
    for (let i of sides) {
      p.stride(i, -88 - 9 * u, -87 - 12 * u, -161, -4);
      p.limb(i, 88 + 13 * u, 87 + 14 * u, 7);
    }
  } else if (id === 102) {
    p.duration = 5.1;
    let angle = 76 + 55 * u;
    p.body([-0.263 * u, 0.527 + 0.39 * u, 0], angle);
    for (let i of sides) {
      p.plant(i, [-0.448 - 0.12 * u, 0.19 - 0.078 * u, 0.135 * i], [0.85, -1, 0], -84 + 70 * u);
      p.reach(i, [0.565, 0.048, 0.213 * i], [-1, -0.38, 0.19 * i]);
    }
  } else {
    const crawl = id === 15;
    p.duration = crawl ? 2.8 : 6;
    p.body([0, crawl ? 0.578 + 0.007 * cos(720 * p.t) : 0.522, 0], crawl ? 82 : 76);
    p.headTilt = -6;
    for (let i of sides) {
      if (crawl) {
        const step = s * i * 0.115,
          lift = 0.067 * smooth(cos(360 * p.t) * i);
        p.plant(
          i,
          [-0.401 - step, 0.19 + 0.067 * smooth(-cos(360 * p.t) * i), i * 0.137],
          [1, -1, 0],
          -77,
        );
        p.reach(i, [0.54 + step, 0.049 + lift, 0.224 * i], [-1, 0, i * 0.3]);
      } else {
        let arm = alternate(p, i),
          leg = alternate(p, -i);
        p.stride(i, -89 * leg, -86 - 7 * leg, -134 - 12 * leg);
        p.limb(i, 89 * arm - 1, 91 * arm + 2, 0);
      }
    }
  }
}
function planks(p) {
  const { id, u, s } = p;
  p.camera = 19;
  p.elevation = 13;
  if (id === 297) {
    p.duration = 4.8;
    let x = phase(u, 0.01, 0.72);
    p.body([0, 0.142 + 0.283 * x, 0], -36 - 32 * x);
    for (let i of sides) {
      p.plant(i, [0.85, 0.09, 0.13 * i], Y, 59);
      p.reach(i, [-0.547, 0.051, 0.224 * i], [-1, 0, i * 0.16]);
    }
  } else if (id === 342) {
    p.camera = 26;
    p.elevation = 10;
    p.duration = 5.1;
    const x = phase(u, 0, 0.67);
    p.body([0, 0.238 + 0.145 * x, 0], 53 + 24 * x, 90);
    for (let i of sides) {
      p.j[i].hip = add(p.h, mul(p.side, i * 0.098));
      p.plant(i, [-0.838, 0.109 + 0.091 * (i + 1), 0.013 * i], [0, 0, 1], 41);
    }
    p.arm(-1, [0.564, 0.055, 0], [0.564, 0.055, 0.29]);
    p.reach(1, add(p.h, [0, 0.185, 0.035]), [0.083, 1, 0]);
  } else {
    const row = id === 284,
      walk = id === 257,
      climber = id === 234,
      strap = id === 178,
      spider = id === 376;
    p.duration = row ? 5.2 : walk ? 6.5 : climber ? 2.4 : spider ? 4.1 : 4.7;
    const t = (p.t * 2) % 1,
      first = p.t < 0.5 ? 1 : -1;
    let high = row || climber ? 1 : walk ? phase(cycle(t), 0.03, 0.96) : 0;
    const c = 0.378 + 0.277 * high + (row ? 0.043 : 0) + (id === 256 ? 0.006 * s : 0);
    const hip =
      0.308 +
      0.176 * high +
      (strap ? 0.22 * u + 0.13 * sin(180 * u) : 0) +
      (id === 256 ? 0.006 * s : 0);
    const theta = 90 - (Math.asin((c - hip) / 0.55) * 180) / Math.PI;
    p.body([0.535 - 0.55 * sin(theta), hip, 0], theta);
    if (row) p.camera = 32;
    if (spider) p.camera = 35;
    for (let i of sides) {
      let d = alternate(p, i);
      if (strap) {
        let a = [-0.92 + 0.883 * u, 0.219 + 0.134 * u, 0.135 * i];
        p.plant(i, a, [1, -1, 0.04 * i], -95);
        let start = [-0.535, 1.867, 0];
        p.rod(start, a, 0.014, 'dark');
        p.rod(add(a, [0, -0.038, -0.051]), add(a, [0, -0.038, 0.051]), 0.025, 'pad');
      } else if (spider || climber) {
        let a = [
          (spider ? -0.916 : -0.857) + 0.854 * d,
          0.19 + 0.018 * d,
          (0.156 + (spider ? 0.193 : 0.012) * d) * i,
        ];
        p.plant(i, a, [1, spider ? -0.176 : -1, (spider ? 1.54 : 0.11) * i], -77);
      } else
        p.plant(
          i,
          [row ? -0.806 : -0.913 + 0.072 * high, 0.19, (row ? 0.34 : walk ? 0.245 : 0.129) * i],
          [1, -1, 0],
          -83,
        );
      if (row) {
        let w = p.reach(i, [0.548 - 0.354 * d, 0.089 + 0.395 * d, 0.272 * i], [-1, 0.15, i * 0.14]);
        p.db(w, X);
      } else if (walk) {
        let progress = cycle(t);
        let v = i === first ? phase(progress, 0, 0.55) : phase(progress, 0.45, 1);
        p.reach(i, [0.826 - 0.29 * v, 0.054 + 0.074 * sin(v * 180), 0.222 * i], [-1, 0.02, i * 0.136]);
      } else if (climber) p.reach(i, [0.543, 0.048, i * 0.219], [-1, 0, i * 0.1]);
      else p.arm(i, [0.535, 0.055, 0.21 * i], [0.825, 0.055, 0.21 * i]);
    }
    if (strap) p.rod([-0.535, 1.867, -0.219], [-0.535, 1.867, 0.219], 0.028, 'rail');
  }
}
function dragon(p) {
  const { id, u } = p;
  p.camera = 26;
  p.elevation = 12;
  p.duration = 6;
  const advanced = id === 104;
  let a = phase(u, 0.135, 0.913),
    tuck = phase(u, 0.004, 0.288);
  const slope = advanced ? 67 * a : 53 * a;
  const up = dir(270 + slope);
  const shoulder = [-0.532, 0.609, 0];
  p.body(sub(shoulder, mul(up, 0.55)), -90 - slope);
  p.headTilt = 4 + 1.035 * slope;
  p.bench([-1.061, 0.454, 0], [0.92, 0.454, 0]);
  p.rod([-1.016, 0.539, -0.308], [-1.016, 0.539, 0.308], 0.019, 'steel');
  for (let i of sides) {
    p.reach(i, [-1.016, 0.539, i * 0.222], [0, 1, i * 0.39]);
    let extension = advanced ? phase(u, 0.325, 0.96) : 0;
    p.stride(
      i,
      mix(93 + 92 * tuck + 32 * a, 92 + slope, extension),
      mix(87 + 27 * a, 90 + slope, extension),
      48 + 34 * a,
    );
  }
}
function parallel(p) {
  const { id, u } = p;
  const l = id === 200;
  let tuck = l ? phase(u, 0.012, 0.431) : u,
    extend = l ? phase(u, 0.326, 0.796) : id === 220 ? u : 0;
  p.camera = l ? 32 : 27;
  p.duration = l ? 5.6 : 3.8;
  p.body([0, l ? 0.373 + 0.076 * tuck : 1.117, 0], l ? -5 : 0);
  for (let i of sides) {
    let h = l ? 0.397 : 1.351;
    p.rod([-0.32, h, 0.281 * i], [0.36, h, 0.281 * i], 0.027, 'steel');
    for (let x of [-0.25, 0.287]) p.rod([x, 0.035, 0.281 * i], [x, h, 0.281 * i], 0.033);
    if (!l) {
      p.box([-0.147, h + 0.024, 0.281 * i], [0.203, h + 0.024, 0.281 * i], 0.082, 0.147);
      p.rod([0.259, h, 0.281 * i], [0.259, h + 0.267, 0.281 * i], 0.022, 'dark');
      p.reach(i, [0.259, h + 0.19, 0.281 * i], [-1, -1, i * 0.12]);
    } else p.reach(i, [-0.023, h, 0.281 * i], [-1, 0, i * 0.139]);
    const k = l ? mix(95 + 25 * tuck, 93, extend) : id === 220 ? 4 + 89 * u : 4 + 109 * u;
    const a = l ? mix(-42 + 48 * tuck, 90, extend) : id === 220 ? -4 + 92 * u : -4 + 12 * u;
    p.stride(i, k, a, l ? -5 - 18 * extend : id === 220 ? -37 * u : -61 * u);
  }
  p.rod([-0.25, 0.031, -0.44], [-0.25, 0.031, 0.44], 0.032);
  p.rod([0.287, 0.031, -0.44], [0.287, 0.031, 0.44], 0.032);
  if (!l) {
    p.box([-0.163, 1.146, 0], [-0.163, 1.642, 0], 0.083, 0.396);
    p.rod([-0.251, 1.35, -0.281], [-0.251, 1.35, 0.281]);
    p.rod([-0.254, 1.35, 0], [-0.16, 1.35, 0]);
  }
}
function hanging(p) {
  const { id, u } = p;
  const lever = id === 123 || id === 124,
    toes = id === 417,
    bend = id === 149;
  p.camera = 26;
  p.elevation = 7;
  p.duration = lever ? 5.7 : toes ? 4.8 : 3.8;
  const v = lever ? phase(u, 0.24, id === 123 ? 0.724 : 0.961) : phase(u, 0.05, 0.989);
  let angle = lever ? 89 * v : toes ? 45 * v : bend ? 11 * v : 6 * v;
  let armAngle = 180 - v * (lever ? 35 : toes ? 39 : 5);
  const root = [0, 2.356, 0],
    shoulder = sub(root, dir(armAngle, 0.61));
  p.body(sub(shoulder, [-0.55 * sin(angle), 0.55 * cos(angle), 0]), -angle);
  p.rod([0, 2.356, -0.56], [0, 2.356, 0.56], 0.019, 'steel');
  p.headTilt = toes ? 11 * v : 0;
  for (let i of sides) {
    p.limb(i, armAngle, armAngle);
    if (lever) {
      let a = phase(u, 0.011, 0.404),
        ex = id === 123 ? 0.31 * phase(u, 0.568, 0.92) : 0;
      p.stride(i, 3 + 93 * a + angle - 68 * ex, -4 + angle + 16 * a - 8 * ex, -25 + 85 * v);
    } else if (toes) p.stride(i, 3 + 182 * v, -3 + 182 * v, -13 + 17 * v);
    else if (bend) p.stride(i, 4 + 117 * v, -4 + 23 * v, -13 - 28 * v);
    else p.stride(i, 4 + 91 * v, -4 + 94 * v, -11 - 33 * v);
  }
}
function machine(p) {
  const { id, u } = p;
  const abs = id === 81;
  p.camera = abs ? 31 : 55;
  p.elevation = 13;
  p.duration = 4;
  p.body([0, 0.553, 0], abs ? 4 + 37 * u : 0, abs ? 0 : 41 * u - 18);
  p.bench([-0.18, 0.431, 0], [0.321, 0.431, 0]);
  p.rod([-0.244, 0.072, 0], [-0.244, 1.17, 0], 0.043);
  p.rod([-0.244, 0.081, 0], [0.472, 0.081, 0], 0.038);
  p.rod([0.476, 0.085, -0.32], [0.476, 0.085, 0.32], 0.034);
  let center = local(p, p.c, 0.206, -0.052);
  let spindle = [-0.242, 1.342, 0];
  p.rod([-0.244, 1.102, 0], spindle, 0.034);
  let top = local(p, p.c, 0.22, 0.276);
  p.rod(spindle, top, 0.028, 'steel');
  if (!abs) p.rod([0, 0.476, 0], [0, 0.665, 0], 0.075, 'pad');
  for (let i of sides) {
    p.plant(i, [0.564, 0.112, 0.129 * i], X);
    let handle = local(p, p.c, 0.236, 0.062, 0.19 * i);
    p.reach(i, handle, [-0.1, -1, i * 0.634]);
    p.rod(add(center, mul(p.side, 0.19 * i)), handle, 0.02, 'dark');
    p.rod(top, handle, 0.024, 'steel');
    if (!abs) p.rod([0.225, 0.589, i * 0.214], [0.416, 0.589, i * 0.214], 0.056, 'pad');
  }
  p.rod(add(center, mul(p.side, -0.19)), add(center, mul(p.side, 0.19)), 0.063, 'pad');
}
function cable(p) {
  const { id, u, s } = p;
  const land = id === 201,
    press = id === 47,
    low = id === 51;
  p.camera = land ? 48 : press ? 46 : 58;
  p.elevation = 13;
  p.duration = land ? 5.3 : 3.9;
  const d = low ? 1 : -1,
    turn = land ? s : press ? 0 : 2 * u - 1;
  p.body([0, 0.942, 0], land ? 5 : 0, turn * (land ? 45 : 51));
  // Rotate hips gently with the pulley sweep while keeping a broad stance.
  p.right = [-sin(21 * turn), 0, cos(21 * turn)];
  let palm = local(
    p,
    p.c,
    press ? 0.19 + 0.375 * u : land ? 0.485 : 0.438,
    press ? -0.095 : land ? 0.103 - 0.394 * s * s : d * turn * 0.342,
  );
  let anchor = land ? [1.819, 0.065, 0] : [0.31, low ? 0.132 : press ? 1.399 : 2.014, -1.29];
  if (land) {
    palm[0] = anchor[0] - Math.sqrt(2.047 ** 2 - (palm[1] - anchor[1]) ** 2 - palm[2] ** 2);
    let axis = unit(sub(palm, anchor));
    p.rod(anchor, add(palm, mul(axis, 0.089)), 0.021, 'steel');
    p.plate(add(palm, mul(axis, -0.188)), 0.142, axis);
    p.ball(anchor, 0.069, 'dark');
    p.rod(add(anchor, [0, 0, -0.191]), add(anchor, [0, 0, 0.191]), 0.03, 'pad');
  } else {
    let pivot = [anchor[0], anchor[1], anchor[2] - 0.061];
    p.rod([0.31, 0.021, pivot[2]], [0.31, Math.max(1.706, pivot[1] + 0.106), pivot[2]], 0.038);
    p.plate(pivot, 0.078, X);
    p.cable(anchor, palm);
    p.rod(add(palm, [0, -0.092, 0]), add(palm, [0, 0.092, 0]), 0.014, 'dark');
  }
  for (let i of sides) {
    p.j[i].hip = add(p.h, mul(p.right, 0.1 * i));
    let pivot = phase(-i * turn, 0.35, 1);
    p.plant(i, [0, 0.095 + 0.049 * pivot, 0.327 * i], [1, 0, i * 0.45], -21 * pivot);
    p.reach(i, add(palm, [0, -0.043 * i, 0.017 * i]), [-0.68, -1, i * 0.22]);
  }
}
function mat(p) {
  const { u, id } = p;
  p.duration = 6;
  p.camera = 36;
  p.elevation = 18;
  let h = phase(u, 0.011, 0.69);
  if (id === 449) {
    p.body([0, 0.141, 0], 4 - 5 * h);
    p.camera = 56;
    for (let i of sides) {
      p.plant(i, [0.318 + 0.088 * i, 0.147, -0.147 * i], [0, 0.34, i], 52);
      p.limb(i, 15 + 147 * h, 25 + 141 * h, 63);
    }
  } else {
    p.body([0, 0.141, 0], 4 + 41 * h);
    for (let i of sides) {
      p.stride(i, 90, 84, 78);
      p.reach(i, [0.713 + 0.129 * h, 0.142, 0.155 * i], [0, -1, i * 0.72]);
    }
  }
}
module.exports = (p) => {
  switch (p.id) {
    case 2:
    case 35:
    case 36:
    case 80:
    case 82:
    case 85:
    case 98:
    case 99:
    case 110:
    case 120:
    case 151:
    case 166:
    case 179:
    case 226:
    case 228:
    case 238:
    case 253:
    case 285:
    case 363:
    case 364:
    case 416:
    case 436:
      return supine(p);
    case 309:
    case 310:
    case 340:
    case 341:
      return twists(p);
    case 229:
    case 230:
    case 231:
    case 232:
      return neck(p);
    case 3:
    case 15:
    case 37:
    case 48:
    case 102:
    case 411:
      return quadruped(p);
    case 178:
    case 234:
    case 256:
    case 257:
    case 284:
    case 297:
    case 342:
    case 376:
      return planks(p);
    case 104:
    case 105:
      return dragon(p);
    case 197:
    case 200:
    case 220:
      return parallel(p);
    case 123:
    case 124:
    case 149:
    case 150:
    case 417:
      return hanging(p);
    case 81:
    case 418:
      return machine(p);
    case 47:
    case 51:
    case 52:
    case 201:
      return cable(p);
    case 404:
    case 449:
      return mat(p);
    default:
      throw Error('Unmapped core exercise ' + p.id);
  }
};
