const { add, sub, mul, mix, dir, unit, sin, cos } = require('./rig');
const sides = [-1, 1];
function pulley(p, top, handle) {
  p.rod([top[0], 0, top[2]], [top[0], Math.max(top[1], 1.12), top[2]], 0.029);
  p.ball(top, 0.049);
  p.cable(top, handle);
}
function stance(p, offset = 0) {
  for (let i of sides) p.plant(i, [i * offset, 0.095, i * 0.176]);
}
function bench(p, supine) {
  if (supine) {
    p.body([0, 0.57, 0], -90);
    p.bench([-0.81, 0.46, 0], [0.24, 0.46, 0]);
    for (let i of sides) p.plant(i, [0.51, 0.095, i * 0.25]);
  } else {
    p.body([0, 0.57, 0], 0);
    p.bench([-0.2, 0.46, 0], [0.24, 0.46, 0]);
    for (let i of sides) p.plant(i, [0.42, 0.095, i * 0.2]);
  }
}
function lying(p) {
  const { id, u } = p;
  bench(p, true);
  p.camera = id === 447 ? 47 : 18;
  p.elevation = id === 447 ? 28 : 12;
  for (let i of sides) {
    if (id === 447) {
      const e = add(p.shoulder(i), [0.102, 0.302 - u * 0.195, (0.03 + u * 0.22) * i]);
      let axis = unit([0, 0.04 + 1.25 * u, i]);
      let w = p.arm(
        i,
        e,
        add(e, [0.03, 0.285 * Math.cos(1.325 * u), -0.273 * Math.sin(1.325 * u) * i]),
      );
      p.db(w, axis, 0.78);
    } else if (id === 180) {
      p.limb(i, 179 - 37 * u, 180 + 78 * u);
    } else {
      p.j[i].bicepsForward = [-1, 0, 0];
      let w = p.limb(i, 183, 184 + (id === 369 ? 105 : 83) * u);
      if (id === 369) p.db(w, dir(94 + 105 * u), 0.86);
    }
  }
  if (id !== 369 && id !== 447) p.bar(undefined, undefined, 0.115, 1.29);
}
function overhead(p) {
  const { id, u } = p,
    rope = id === 247,
    both = id === 425;
  p.camera = rope ? -23 : id === 423 ? 20 : -28;
  if (rope || both) stance(p, rope ? 0.142 : 0);
  else bench(p, false);
  for (let i of sides) {
    if (id === 349 && i === -1) {
      p.reach(i, [0.31, 0.71, i * 0.15]);
      continue;
    }
    if (!both) p.j[i].bicepsForward = [-1, 0, 0];
    let elbow = add(p.shoulder(i), [-0.015, 0.316, (both || rope ? -0.054 : 0) * i]);
    const theta = 185 + (both ? 104 : 111) * u;
    let w = p.arm(
      i,
      elbow,
      add(elbow, dir(theta, both ? 0.267 : 0.29), [0, 0, (both ? -0.11 : rope ? -0.05 : 0) * i]),
    );
    if (id === 349) p.db(w, dir(theta + 90), 0.77);
  }
  if (id === 423) p.bar(undefined, undefined, 0.093, 1.18);
  let center = mix(p.hand(1), p.hand(-1), 0.5);
  if (rope) {
    let top = [-0.81, 0.12, 0],
      handle = add(center, mul(unit(sub(top, center)), 0.207));
    pulley(p, top, handle);
    for (let i of sides) {
      p.rod(handle, p.hand(i), 0.015, 'line');
      p.ball(p.hand(i), 0.041);
    }
  } else if (both) {
    let down = dir(-21 * (1 - u));
    p.db(add(center, mul(down, 0.082)), down, 0.81);
  }
}
function down(p) {
  const { id, u } = p;
  const single = id === 350 || id === 424,
    rope = id === 432;
  const cross = id === 424;
  p.camera = single ? (cross ? 53 : 26) : rope ? 46 : id === 292 ? 34 : id === 430 ? -22 : 14;
  p.body([0, 0.972, 0], 8);
  stance(p);
  for (let i of sides) {
    if (single && i === -1) {
      if (!cross) p.reach(i, [0.646, 1.51, -0.16]);
      continue;
    }
    let elbow = add(p.shoulder(i), dir(-5, 0.32));
    let theta = mix(id === 292 ? 99 : 107, 2, u);
    let shift = rope ? -0.098 + 0.155 * u : cross ? -0.264 * (1 - u) : 0;
    p.arm(i, elbow, add(elbow, dir(theta, Math.sqrt(0.29 ** 2 - shift ** 2)), [0, 0, i * shift]));
  }
  let top = [0.65, 2.25, cross ? -0.58 : single ? 0.14 : 0];
  let center = single ? p.hand(1) : mix(p.hand(1), p.hand(-1), 0.5);
  if (rope) {
    let anchor = add(center, mul(unit(sub(top, center)), 0.27));
    for (let i of sides) {
      p.rod(p.hand(i), anchor, 0.016, 'line');
      p.ball(p.hand(i), 0.042);
    }
    pulley(p, top, anchor);
  } else {
    const w = single ? 0.086 : id === 431 ? 0.243 : 0.319;
    p.rod(add(center, [0, 0, -w]), add(center, [0, 0, w]), 0.018, 'steel');
    pulley(p, top, center);
  }
}
function kick(p) {
  const cable = p.id === 428;
  p.body([0, 0.872, 0], cable ? 61 : 76);
  p.camera = cable ? -19 : 19;
  if (!cable) {
    p.bench([-0.47, 0.46, -0.15], [0.8, 0.46, -0.15], 0.32);
    p.plant(-1, [-0.394, 0.545, -0.16], [1, 0, 0], -150);
    p.plant(1, [-0.074, 0.096, 0.262]);
    p.reach(-1, [0.687, 0.53, -0.184]);
  } else {
    stance(p, 0.12);
    p.reach(-1, [0.216, 0.67, -0.155]);
  }
  let theta = -p.u * (cable ? 70 : 102);
  const w = p.limb(1, cable ? -70 : -102, theta);
  if (cable) {
    pulley(p, [1.35, 0.12, 0.236], w);
    p.rod(add(w, [0, 0, -0.07]), add(w, [0, 0, 0.07]), 0.017, 'steel');
  } else p.db(w, dir(theta + 90), 0.84);
}
function machine(p) {
  bench(p, false);
  p.camera = 24;
  p.box([-0.164, 0.57, 0], [-0.164, 1.13, 0], 0.091, 0.36);
  for (let i of sides) {
    let w = p.limb(i, 46, 155 - 106 * p.u);
    const elbow = p.elbow(i),
      hinge = add(elbow, [0, 0, 0.133 * i]);
    p.rod(hinge, [hinge[0], 0, hinge[2]]);
    p.rod(hinge, add(w, [0, 0, 0.133 * i]), 0.025, 'steel');
    p.rod(w, add(w, [0, 0, 0.133 * i]), 0.018, 'dark');
    p.ball(hinge, 0.05);
    p.box([0.056, 0.928, 0.2 * i], [0.23, 0.78, 0.2 * i], 0.08, 0.153);
  }
}
function straps(p) {
  let a = 19 + 15 * p.u;
  p.camera = 14;
  p.body(add([0, 0.12, 0], dir(180 - a, 0.902)), a);
  for (let i of sides) {
    p.plant(i, [0, 0.12, i * 0.14], [1, 0, 0], -17);
    let w = p.limb(i, 90 - a + 22 * p.u, 93 + 79 * p.u);
    p.rod([-0.82, 2.3, 0.21 * i], w, 0.013, 'line');
    p.rod(add(w, [0, 0, -0.079]), add(w, [0, 0, 0.079]), 0.018, 'steel');
  }
  p.rod([-0.82, 2.3, -0.26], [-0.82, 2.3, 0.26]);
}
module.exports = (p) => {
  switch (p.id) {
    case 180:
    case 368:
    case 369:
    case 447:
      return lying(p);
    case 247:
    case 349:
    case 423:
    case 425:
      return overhead(p);
    case 292:
    case 350:
    case 424:
    case 430:
    case 431:
    case 432:
      return down(p);
    case 428:
    case 429:
      return kick(p);
    case 426:
      return machine(p);
    case 427:
      return straps(p);
    default:
      throw Error('Unexpected arm exercise');
  }
};
