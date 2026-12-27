'use strict';
const { add, sub, mul, mix, dir, unit, cross, sin, cos, smooth, cycle, clamp } = require('./rig');
const SIDES = [-1, 1];
const depth = (v, d) => [v[0], v[1], d];
const plus = (v, x = 0, y = 0, z = 0) => [v[0] + x, v[1] + y, v[2] + z];
function axis(p, a, b, d = 0.02, color = 'rail') {
  p.rod([a, b, -d], [a, b, d], 0.026, color);
}
function upright(p, x, height, z = 0, base = 0) {
  p.rod([x, base, z], [x, height, z], 0.032, 'rail');
}
function rail(p, x, height = 1.25, z = 0) {
  upright(p, x, height, z);
  p.rod([x - 0.2, 0.028, z], [x + 0.18, 0.028, z], 0.028);
}
function smith(p, x, top = 1.84, stop = 0.77) {
  for (let i of SIDES) {
    rail(p, x, top, 0.585 * i);
    p.rod([x, stop - 0.04, i * 0.585], [x, stop + 0.025, i * 0.585], 0.055, 'pad');
  }
}
function seat(p, x = 0, top = 0.475, back = true) {
  p.bench([x - 0.12, top, 0], [x + 0.36, top, 0], 0.36);
  if (back) p.box([x - 0.155, top + 0.035, 0], [x - 0.22, top + 0.66, 0], 0.08, 0.4, 'pad');
}
function sideGrips(p, shift = 0.13) {
  for (let i of SIDES) {
    let h = plus(p.h, shift, 0.06, i * 0.31);
    p.reach(i, h, [-1, 0, i * 0.22]);
    p.rod(plus(h, -0.11), plus(h, 0.085), 0.026, 'dark');
    p.rod(plus(h, -0.11), plus(h, -0.11, -0.16, -i * 0.155), 0.025);
  }
}
function rack(p, style = 'back', r = 0.15) {
  let front = style === 'front',
    bag = style === 'bag';
  let center = add(p.c, mul(p.front, front ? 0.103 : -0.083), mul(p.up, 0.042));
  for (let i of SIDES) {
    let hand = plus(center, 0, 0, i * (front ? 0.34 : bag ? 0.29 : 0.38));
    if (bag) hand = add(hand, mul(p.front, 0.18));
    // Keep the front rack parallel to the floor even as the torso inclines.
    p.reach(i, hand, front ? [1, 0.05, 0] : add(mul(p.up, -1), [0, 0, i * 0.55]));
  }
  if (bag) {
    p.rod(depth(center, -0.305), depth(center, 0.305), 0.104, 'pad');
    for (let i of SIDES) p.rod(depth(center, i * 0.265), p.hand(i), 0.022, 'dark');
  } else p.bar(p.hand(-1), p.hand(1), r, 1.76);
}
function dbs(p, thick = 1) {
  for (let i of SIDES) {
    p.limb(i, 9, 6, 90);
    p.db(p.hand(i), [1, 0, 0], thick);
  }
}
function hips(p) {
  for (let i of SIDES) p.reach(i, plus(p.h, 0.07, 0.083, i * 0.145), [-1, 0.2, i * 0.72]);
}
function crossed(p) {
  for (let i of SIDES) {
    let chest = add(p.c, mul(p.front, 0.125), mul(p.up, -0.08), [0, 0, -i * 0.1]);
    p.reach(i, chest, sub(mul(p.front, 0.44), p.up));
  }
}
function goblet(p, type) {
  let center = add(p.c, mul(p.front, 0.232), mul(p.up, -0.09));
  for (let i of SIDES) p.reach(i, plus(center, 0, 0, i * 0.074), [-0.1, -1, i * 0.12]);
  if (type === 'db') p.db(plus(center, 0, -0.075), [0, 1, 0], 0.87);
  if (type === 'kb') p.kb(center, [0, -1, 0], 0.86);
}
function shoulderPads(p, anchorX = 0.54) {
  let pad = add(p.c, mul(p.up, 0.108));
  for (let i of SIDES) {
    const contact = plus(pad, 0, 0, 0.192 * i),
      nose = add(contact, mul(p.front, 0.175));
    p.rod(add(contact, mul(p.front, -0.155)), nose, 0.055, 'pad');
    let target = plus(nose, 0.046, -0.087);
    p.rod(nose, target, 0.022, 'steel');
    p.reach(i, target, [0.34, -1, i * 0.35]);
  }
  if (anchorX !== null) {
    upright(p, anchorX, 1.98, -0.325);
    p.rod(plus(pad, 0, 0, -0.2), [anchorX, pad[1], -0.325], 0.043, 'rail');
    p.plate([anchorX, pad[1] - 0.19, -0.325], 0.132);
    p.rod([anchorX, 0.029, -0.325], [-0.2, 0.029, -0.325], 0.029);
  }
}
function plateHug(p) {
  let point = add(p.c, mul(p.front, 0.121), mul(p.up, -0.16));
  p.plate(point, 0.139, p.front);
  for (let i of SIDES) p.reach(i, plus(point, 0, 0, 0.14 * i), mul(p.up, -1));
}
function squats(p) {
  const { id, u } = p;
  const wide = id >= 407 && id <= 410;
  const pistol = id === 8 || id === 255;
  const hold = id === 444;
  const machine = id === 385;
  const front = [130, 137, 189, 246, 450].includes(id);
  let drop = id === 249 || hold ? smooth(u / (hold ? 0.35 : 0.73)) : u;
  let stance = wide ? 0.345 : pistol ? 0.098 : id === 384 ? 0.145 : 0.19;
  let low =
    id === 131 ? 0.413 : pistol ? 0.392 : hold ? 0.545 : wide ? 0.553 : id === 39 ? 0.561 : 0.527;
  let top = 0.095 + Math.sqrt(0.899 ** 2 - (stance - 0.1) ** 2 - (hold ? 0.39 ** 2 : 0));
  let lean = hold || machine ? 0 : (pistol ? 36 : wide ? 18 : front ? 21 : id === 39 ? 36 : 31) * drop;
  let hx = hold
    ? -0.409
    : machine
      ? -0.174
      : wide
        ? -0.19 * drop
        : front
          ? -0.191 * drop
          : id === 39
            ? -0.337 * drop
            : pistol
              ? -0.252 * drop
              : -0.257 * drop;
  if (id === 386) hx = -0.04 - 0.592 * sin(lean) + 0.083 * (cos(lean) - 1);
  p.body([hx, mix(top, low, drop), pistol ? 0.099 : 0], lean);
  p.camera = wide ? 57 : pistol ? 22 : id === 386 ? 14 : 26;
  p.elevation = 9;
  for (let i of SIDES) {
    if (pistol && i === 1) {
      p.stride(i, 55 + 38 * drop, 51 + 39 * drop, 57 + 30 * drop);
      // The free knee points up even as the torso leans past the thigh.
      p.j[i].quadForward = [0, 1, 0];
      continue;
    }
    let z = pistol ? 0 : stance * i;
    if (pistol) p.j[i].shinForward = [1, 0, 0];
    p.plant(i, [0, 0.095, z], [1, 0, i * (wide ? 0.94 : pistol ? 0.06 : 0.19)]);
  }
  if ([39, 131, 249, 382, 386, 408].includes(id)) {
    rack(p);
    if (id === 386) smith(p, -0.123);
    if (id === 39) p.bench([-0.57, 0.472, 0], [-0.04, 0.472, 0], 0.44);
  } else if (id === 130) rack(p, 'front');
  else if (id === 450) {
    for (let i of SIDES) {
      let e = add(p.shoulder(i), mul(p.front, 0.176), mul(p.up, -0.266));
      p.arm(i, e, plus(e, 0.109, 0.201, -i * 0.16));
    }
    p.bar(plus(p.elbow(-1), 0, 0.03), plus(p.elbow(1), 0, 0.03), 0.138, 1.69);
  } else if (id === 137 || id === 189 || id === 407)
    goblet(p, id === 137 ? 'db' : id === 189 ? 'kb' : '');
  else if (id === 409 || id === 410) {
    let loc = plus(p.c, 0.032, -0.59);
    for (let i of SIDES) p.reach(i, plus(loc, 0, 0, i * 0.072), [0.2, -1, i * 0.5]);
    if (id === 409) p.db(plus(loc, 0, -0.077), [0, 1, 0], 0.92);
    else p.kb(loc);
  } else if (id === 18) {
    p.rod(plus(p.h, 0, 0, -0.146), plus(p.h, 0, 0, 0.146), 0.073, 'dark');
    p.cable(p.h, [-0.056, 0.014, 0]);
    p.box([-0.24, 0.006, 0], [0.25, 0.006, 0], 0.029, 0.6, 'rail');
    for (let i of SIDES) {
      let z = i * 0.31;
      let grip = [0.343, 1.12, z];
      p.reach(i, grip, [-1, -0.65, i * 0.16]);
      upright(p, 0.555, 1.12, z);
      p.rod([0.555, 1.12, z], [0.225, 1.12, z], 0.026, 'dark');
      p.rod([0.555, 0.026, z], [-0.23, 0.026, z], 0.034);
    }
  } else if (id === 8) {
    for (let i of SIDES) {
      let z = 0.19 * i,
        target = [0.5, 1.35 - 0.48 * drop, z];
      p.reach(i, target, [-0.1, -1, i * 0.18]);
      p.cable(target, [0.81, 1.98, 0]);
      p.rod(plus(target, 0, 0, -0.06), plus(target, 0, 0, 0.06), 0.022, 'dark');
    }
    rail(p, 0.81, 1.98, -0.18);
    axis(p, 0.81, 1.98, 0.18);
  } else if (id === 246) {
    for (let i of SIDES)
      p.reach(
        i,
        [0.035, p.c[1] + Math.sqrt(0.606 ** 2 - (p.c[0] - 0.035) ** 2 - 0.286 ** 2), 0.486 * i],
        [0, 0, i],
      );
    p.bar(p.hand(-1), p.hand(1), 0, 1.52);
  } else if (id === 381) {
    for (let i of SIDES) {
      p.reach(i, plus(p.shoulder(i), 0.125, 0.012, i * 0.069), [0.21, -1, i * 0.14]);
      p.rod(p.hand(i), [0.052, 0.025, i * stance], 0.013, 'blue');
    }
  } else if (id === 384) dbs(p);
  else if (machine) {
    shoulderPads(p);
    p.box(plus(p.h, -0.143, -0.04), plus(p.c, -0.143, 0.06), 0.081, 0.42);
    p.box([-0.34, 0.01, 0], [0.28, 0.01, 0], 0.025, 0.61, 'rail');
  } else if (id === 387 || id === 388) {
    let anchor = [1.07, id === 387 ? 2.01 : 1.08, 0];
    rail(p, anchor[0], anchor[1], -0.17);
    axis(p, anchor[0], anchor[1], 0.17);
    for (let i of SIDES) {
      let root = p.shoulder(i),
        aim = depth(anchor, 0.12 * i);
      let reach = add(root, mul(unit(sub(aim, root)), 0.604));
      let hand =
        id === 388 ? mix(plus(root, 0.135, -0.226, 0.058 * i), reach, smooth(drop * 1.72)) : reach;
      p.reach(i, hand, [-1, -1, i * 0.2]);
      p.cable(p.hand(i), anchor);
      p.rod(plus(p.hand(i), 0, 0, -0.058), plus(p.hand(i), 0, 0, 0.058), 0.023, 'dark');
    }
  } else if (hold) {
    p.duration = 6.1;
    p.box([-0.57, 0.012, 0], [-0.57, 1.765, 0], 0.087, 0.65, 'rail');
    crossed(p);
  } else {
    for (let i of SIDES) {
      p.limb(i, 77 + 13 * drop, 83 + 9 * drop);
      if (pistol) p.j[i].bicepsForward = [0, 1, 0];
    }
  }
}
function sledSquat(p) {
  const { id, u } = p;
  let pend = id === 251;
  let phi = pend ? 24 + 31 * u : 33;
  let bottom = [-0.289, 0.568, 0];
  let hip = pend
    ? [0.037 - 0.166 * u - 0.088 * Math.sin(Math.PI * u), 0.98 - 0.407 * u]
    : [-0.066 - 0.249 * u, 0.951 - 0.375 * u];
  p.body([hip[0], hip[1], 0], -phi);
  p.camera = 17;
  for (let i of SIDES) p.plant(i, [0.148, 0.112, i * 0.182], [1, 0.6, 0.19 * i], 13);
  let a = add(p.h, mul(p.front, -0.134)),
    b = add(p.c, mul(p.front, -0.134));
  p.box(a, b, 0.095, 0.371);
  shoulderPads(p, null);
  p.box([-0.06, -0.047, 0], [0.37, 0.052, 0], 0.065, 0.62, 'rail');
  p.rod([-0.99, 0.03, -0.22], [0.255, 0.03, -0.22], 0.031);
  if (pend) {
    let pivot = [-0.98, 1.295, -0.236];
    upright(p, pivot[0], pivot[1], pivot[2]);
    p.rod(pivot, depth(a, -0.236), 0.049);
    p.plate(depth(mix(a, b, 0.42), -0.285), 0.169);
  } else {
    let aa = add(a, mul(p.front, -0.083)),
      bb = add(b, mul(p.front, -0.083));
    let foot = add(aa, mul(p.up, -aa[1] / p.up[1]));
    p.rod(depth(foot, -0.18), depth(add(bb, mul(p.up, 0.64 * u + 0.135)), -0.18), 0.045);
    p.rod(aa, a, 0.052);
    p.plate(depth(mix(a, b, 0.55), -0.26), 0.176);
  }
}
function sissy(p) {
  let { u } = p;
  let a = -32 * u;
  let ankle = [0.031 * u, 0.095 + 0.064 * u, 0];
  let k = add(ankle, dir(39 * u + 180, 0.45));
  k[0] = ankle[0] + 0.45 * sin(39 * u);
  let h = add(k, dir(180 - a, 0.46));
  p.body(h, a);
  p.camera = 23;
  for (let i of SIDES) p.leg(i, depth(k, 0.132 * i), depth(ankle, 0.132 * i), a);
  plateHug(p);
  rail(p, 0.283, 1.527, -0.434);
  p.reach(-1, [0.283, 1.31 - 0.158 * u, -0.434], [0, -1, 0]);
}
function calf(p) {
  let { id, u } = p;
  let single = id <= 361,
    machine = id === 361 || id === 395,
    step = machine || id === 358;
  let angle = (step ? 11 : 0) - (step ? 47 : 34) * u;
  let base = step ? 0.108 : 0;
  let ay = base + 0.095 - 0.15 * sin(angle) + 0.041 * (cos(angle) - 1),
    ax = 0.115 * (1 - cos(angle)) - 0.042 * sin(angle);
  let nearZ = single ? 0 : 0.137;
  p.body([ax, ay + 0.892, single ? -0.1 : 0], 1);
  p.duration = 2.75;
  p.camera = 18;
  for (let i of SIDES) {
    if (single && i === -1) p.stride(i, 4, -62, -51);
    else p.plant(i, [ax, ay, i * nearZ], [1, 0, i * 0.06], angle);
  }
  if (step) p.box([0.042, base / 2, 0], [0.284, base / 2, 0], base, 0.5, 'pad');
  if ([359, 393, 396].includes(id)) {
    rack(p, 'back', 0.128);
    if (id === 396) smith(p, -0.03);
  } else if (id === 360) {
    p.limb(1, 9, 6, 90);
    p.db(p.hand(1), [1, 0, 0], 0.89);
  } else if (id === 394) dbs(p, 0.89);
  else if (machine) shoulderPads(p);
  else hips(p);
  if (id === 358 || id === 360) {
    rail(p, 0.387, 1.341, -0.361);
    p.reach(-1, [0.387, 1.341, -0.361], [0, -1, 0]);
  }
}
function hinge(p) {
  const { id, u } = p;
  const roman = [302, 303, 304, 356, 357, 403, 138, 50].includes(id),
    single = id === 356 || id === 357,
    sumo = id === 406,
    trap = id === 91,
    hack = id === 140,
    rackPull = id === 278,
    deadlift = (id >= 87 && id <= 90) || sumo || rackPull;
  const stance = sumo ? 0.369 : 0.122,
    reach = single ? 0.335 : roman ? 0.389 : trap ? 0.247 : 0.231;
  const x = hack ? -0.125 : trap ? 0 : roman ? 0.136 : 0.135;
  const z = sumo ? 0.134 : trap ? 0.314 : id === 89 ? 0.305 : 0.249;
  const drop = (cx) => Math.sqrt((roman || hack ? 0.607 : 0.61) ** 2 - (cx - x) ** 2 - (z - 0.2) ** 2);

  // On the way down, hinge before bending the knees. Reverse that same
  // path on the pull so the shaft clears the knees with straight arms.
  const lift = roman || hack || id === 87 ? u : 1 - u;
  const range = rackPull ? 0.57 : 1;
  const phase = lift * range;
  const hingePhase = deadlift ? 1 - (1 - phase) ** 3 : phase;
  const hips = (t) =>
    deadlift ? (sumo ? 0.238 : 0.381) * (1 - (1 - t) ** 4) - (sumo ? 0.026 : 0.05) * t ** 4 : reach * t;
  const setback = hips(phase);
  const lean = single ? 71 : roman ? 65 : sumo ? 46 : trap ? 48 : hack ? 36 : 61;
  const tilt = lean * hingePhase;
  // Work back from the plate touching the floor to set the starting hip height.
  const radius = hack ? 0.226 : id === 89 ? 0.088 : 0.213;
  const handleRise = trap ? 0.08 : 0;
  const bottom = roman
    ? single
      ? 0.829
      : id === 403
        ? 0.835
        : 0.785
    : hack
      ? 0.39
      : radius + handleRise + drop(0.55 * sin(lean) - hips(1)) - 0.55 * cos(lean);
  const top = sumo ? 0.959 : deadlift ? 0.999 : 0.993;
  p.body([-setback, mix(top, bottom, phase), single ? 0.098 : 0], tilt);
  p.camera = sumo ? 53 : trap ? 26 : hack ? -22 : 18;
  p.duration = 4.15;
  for (let i of SIDES) {
    if (single && i === -1) p.stride(i, -tilt - 2, -tilt - 5, -tilt);
    else p.plant(i, [0, 0.095, single ? 0 : i * stance], [1, 0, i * (sumo ? 1.33 : 0.1)]);
  }
  if (id === 138) {
    rack(p);
    return;
  }
  if (id === 50) {
    let cable = [-1.063, 0.113, 0],
      grip = plus(p.c, -0.453 * u, -0.543 + 0.097 * u);
    upright(p, -1.063, 0.61);
    for (let i of SIDES) {
      p.reach(i, depth(grip, 0.054 * i), [0.1, -1, i * 0.2]);
      p.cable(cable, p.hand(i));
    }
    p.camera = -25;
    return;
  }
  const dy = drop(p.c[0]);
  for (let i of SIDES) p.reach(i, [x, p.c[1] - dy, i * z], [-1, -0.17, 0.25 * i]);
  if (id === 87) {
    for (let i of SIDES) p.rod([0.05, 0, i * stance], p.hand(i), 0.014, 'blue');
  } else if ([89, 303, 357].includes(id)) {
    for (let i of SIDES) p.db(p.hand(i), id === 89 ? [1, 0, 0] : [0.5, 0, 1], 1);
  } else if (trap) {
    const y = p.hand(1)[1] - handleRise;
    for (let i of SIDES) {
      const side = z * i;
      // The raised grip sits above the frame. Leave room for both knees
      // to pass between the front and rear crossbars.
      p.rod([-0.31, y, side], [0.36, y, side], 0.019, 'steel');
      p.rod([-0.11, y + handleRise, side], [0.11, y + handleRise, side], 0.016, 'steel');
      for (let k of [-1, 1])
        p.rod([0.11 * k, y, side], [0.11 * k, y + handleRise, side], 0.016, 'steel');
      for (let k of [-0.31, 0.36]) p.rod([k, y, side], [k, y, 0], 0.018, 'steel');
      p.rod([0, y, side], [0, y, 0.66 * i], 0.025, 'steel');
      p.plate([0, y, 0.53 * i], radius);
    }
  } else {
    p.bar(p.hand(-1), p.hand(1), roman || rackPull ? 0.164 : radius);
    if (id === 90 || id === 304) smith(p, x, 1.18, roman ? 0.38 : 0.19);
    if (rackPull) {
      // Seat the shaft on the pins at the bottom of the shortened lift.
      const angle = lean * (1 - (1 - range) ** 3);
      const y =
        mix(top, bottom, range) + 0.55 * cos(angle) - drop(0.55 * sin(angle) - hips(range)) - 0.042;
      for (let i of SIDES) {
        p.rod([-0.124, y, 0.467 * i], [0.33, y, 0.467 * i], 0.026);
        upright(p, 0.33, 1.03, 0.467 * i);
        upright(p, -0.124, y, 0.467 * i);
      }
    }
  }
}
function lunges(p) {
  let { id, u, t } = p;
  const walking = id >= 440,
    reverse = id >= 294 && id <= 296,
    split = id === 379,
    bg = id === 41 || id === 42,
    curtsy = id === 83;
  let f = walking ? (t * 2) % 1 : t;
  let move = cycle(f),
    lead = walking && t >= 0.5 ? -1 : 1;
  let step =
    split || bg ? 1 : walking ? smooth(f * 4) * (1 - smooth((f - 0.67) / 0.33)) : smooth(move * 3.4);
  step = clamp(step);
  let bend =
    split || bg
      ? move
      : walking
        ? smooth((f - 0.22) * 3.9) * (1 - smooth((f - 0.48) * 4.6))
        : smooth((move - 0.26) / 0.74);
  let lift = sin(180 * step) * 0.097;
  let stride = bg ? 0.948 : curtsy ? 0.675 : 0.802;
  let x1 = reverse || curtsy || bg || split ? 0 : step * stride;
  let x2 = x1 - step * stride;
  let center = reverse || curtsy ? -0.305 * step : bg ? -0.263 : split ? -0.36 : 0.459 * step;
  if (walking) {
    x1 = 0.46 * step;
    x2 = -0.342 * step;
    center = 0;
  }
  let x = center + 0.033 * bend;
  let y = 0.995 - (bg ? 0.04 : 0.079) * step - (bg ? 0.408 : 0.362) * bend;
  p.body([x, y, curtsy ? 0.094 * step : 0], (bg ? 15 : 9) * bend);
  p.camera = curtsy ? -48 : 21;
  p.duration = walking ? 5.35 : 3.75;
  p.plant(
    lead,
    [x1, 0.095 + (walking ? (f < 0.42 ? lift : 0) : reverse || curtsy ? 0 : lift), lead * 0.113],
    [1, 0, lead * 0.09],
  );
  let angle = bg ? -93 : -29 * step - 28 * bend;
  let rearZ = curtsy ? -0.13 + 0.366 * step : -lead * 0.113;
  p.plant(
    -lead,
    [
      x2,
      bg
        ? 0.43
        : 0.095 +
          0.102 * step +
          0.018 * bend +
          (walking ? (f > 0.48 ? lift : 0) : curtsy || reverse ? lift : 0),
      rearZ,
    ],
    [1, 0, -0.065 * lead],
    angle,
  );
  if (bg) p.bench([-1.107, 0.296, 0], [-0.836, 0.296, 0], 0.62);
  if ([41, 224, 295].includes(id)) rack(p);
  else if (id === 442) rack(p, 'bag');
  else if (id === 241)
    for (let i of SIDES) {
      p.limb(i, 180, 179);
      p.db(p.hand(i), [1, 0, 0], 0.875);
    }
  else if ([223, 294, 440].includes(id)) hips(p);
  else dbs(p, 0.89);
}
function stepUp(p) {
  let { id, u } = p,
    up = smooth((u - 0.12) / 0.66),
    trail = smooth((u - 0.39) / 0.6);
  let y = 0.998 + 0.297 * up - 0.054 * sin(180 * up);
  p.body([-0.324 + 0.405 * up, y, 0], 17 - 15 * up);
  p.duration = 4;
  p.camera = 26;
  p.plant(1, [0.076, 0.396, 0.104], [1, 0, 0.06]);
  p.plant(
    -1,
    [-0.39 + 0.457 * trail, 0.095 + 0.301 * trail + 0.141 * sin(180 * trail), -0.11],
    [1, 0, 0],
    -24 * sin(180 * trail),
  );
  p.box([-0.055, 0.15, 0], [0.342, 0.15, 0], 0.3, 0.554, 'pad');
  if (id === 109) dbs(p, 0.87);
  else for (let i of SIDES) p.limb(i, 12 + i * 23 * (1 - up), 46 + i * 46 * (1 - up));
}
function lateral(p) {
  let { id, u, s, t } = p;
  p.camera = 76;
  let band = id === 208;
  let shift = band ? u : Math.sign(s) * smooth(Math.abs(s));
  let bend = band ? 0.49 : Math.abs(shift);
  let side = band || id === 211;
  let spread = band ? 0.229 : side ? 0.174 + 0.358 * smooth(2 * bend) : 0.534;
  let half = side || band ? 0.972 : 0.88;
  let height = band ? 0.791 : mix(half, 0.584, bend);
  let z = band ? -0.193 + 0.39 * u : (id === 211 ? 0.665 : 0.31) * shift;
  p.body([-0.195 * bend, height, z], bend * 31);
  for (let i of SIDES) {
    let footZ = i * spread;
    let lift = 0;
    if (band) {
      let d = i === 1 ? smooth(u * 2) : smooth(u * 2 - 1);
      footZ = i * 0.178 - 0.192 + 0.384 * d;
      lift = 0.067 * sin(d * 180);
    } else if (id === 211) {
      let d = smooth(1.47 * bend);
      footZ = i * (0.174 + (shift * i > 0 ? 0.675 * d : 0));
      lift = shift * i > 0 ? 0.054 * sin(180 * d) : 0;
    }
    p.plant(i, [0, 0.095 + lift, footZ], [1, 0, i * 0.236]);
  }
  if (band)
    for (let j of SIDES)
      p.rod(...SIDES.map((i) => plus(mix(p.knee(i), p.hip(i), 0.18), 0.061 * j)), 0.024, 'blue');
  goblet(p);
  p.duration = band ? 3.85 : 5.66;
}
function bridge(p) {
  let { id, u } = p;
  let high = [161, 162, 163, 164, 165, 248, 353, 354].includes(id),
    frog = id === 122;
  let single = id >= 352,
    weighted = [122, 133, 162, 163, 165, 248, 354].includes(id);
  let height = high ? 0.54 : 0.119;
  let angle = high ? (id === 248 ? 9 * (1 - u) : 34 * (1 - u)) : -23 * u;
  let x = 0.55 * cos(angle),
    y = height - 0.55 * sin(angle);
  p.body([x, y, 0], -90 + angle);
  p.headTilt = high ? 18 + 14 * u : 23 * u;
  p.camera = 17;
  p.elevation = 17;
  if (high) p.bench([-0.29, 0.401, 0], [0.081, 0.401, 0], 0.756);
  for (let i of SIDES) {
    if (single && i === 1) {
      if (high) p.stride(i, 125, 24, 10);
      else p.stride(i, 93 + 22 * u, 90 + 23 * u, 85);
    } else
      p.plant(
        i,
        [high ? 0.99 : frog ? 0.66 : 0.887, 0.095, i * (frog ? 0.049 : 0.156)],
        [0, 1, i * (frog ? 1.83 : 0.108)],
        0,
      );
  }
  if (weighted || id === 164) {
    let center = plus(p.h, 0, 0.129);
    for (let i of SIDES) p.reach(i, depth(center, i * (weighted ? 0.17 : 0.206)), [0, -1, i * 0.56]);
    if ([122, 163, 354].includes(id)) p.db(center, [0, 0, 1], 1.16);
    else if (id === 164) {
      p.rod(depth(center, -0.195), depth(center, 0.195), 0.076, 'dark');
      for (let i of SIDES) p.rod(depth(center, i * 0.225), [-0.09, 0.117, 0.225 * i], 0.038, 'rail');
      p.box([0.84, 0.013, 0], [1.22, 0.013, 0], 0.031, 0.546);
    } else {
      p.bar(p.hand(-1), p.hand(1), 0.153, 1.42);
      p.rod(depth(center, -0.154), depth(center, 0.154), 0.056, 'pad');
      if (id === 165) smith(p, 0.511, 0.9, 0.332);
    }
  } else if (high) crossed(p);
  else for (let i of SIDES) p.reach(i, [0.595, 0.065, i * 0.294], [0, -1, 0.3 * i]);
}
function legMachine(p) {
  const { id, u } = p;
  let extension = id === 217 || id === 351;
  p.body([0, 0.605, 0], -5);
  p.camera = 16;
  seat(p, 0, 0.487);
  sideGrips(p);
  for (let i of SIDES) {
    let z = i === -1 && id === 351 ? -0.153 : 0.132 * i;
    let a = id === 351 && i === -1 ? 0 : extension ? -8 + 94 * u : 84 - 97 * u;
    let k = [0.458, 0.585, z];
    p.leg(i, k, add(k, dir(a, 0.45)), a);
  }
  let point = plus(
    mix(p.ankle(1), p.knee(1), 0.164),
    ...dir((extension ? -8 + 94 * u : 84 - 97 * u) + (extension ? 90 : -90), 0.099),
  );
  let end = id === 351 ? -0.008 : -0.239;
  p.rod(depth(point, end), depth(point, 0.238), 0.062, 'dark');
  let pivot = depth(p.knee(1), 0.26);
  p.rod(pivot, depth(point, 0.26), 0.023);
  p.rod(pivot, [0.19, 0.212, 0.26], 0.029);
  p.ball(pivot, 0.04, 'steel');
  if (id === 323) p.rod([0.353, 0.695, -0.24], [0.353, 0.695, 0.24], 0.053, 'pad');
}
function press(p) {
  let { id, u } = p;
  const vertical = id === 218 || id === 54,
    calf = id === 53 || id === 54,
    single = id === 355;
  let a = vertical ? 45 : 0,
    v = [cos(a), sin(a), 0],
    n = [-sin(a), cos(a), 0];
  let h = [0, vertical ? 0.478 : 0.559, 0];
  p.body(h, vertical ? -44 : -12);
  p.camera = calf ? 7 : 22;
  p.elevation = 6;
  let pad = add(h, mul(p.front, -0.134));
  p.box(add(pad, mul(p.up, -0.107)), add(pad, mul(p.up, 0.742)), 0.082, 0.403);
  p.bench([-0.097, h[1] - 0.119, 0], [0.301, h[1] - 0.119, 0], 0.373);
  sideGrips(p, 0.045);
  let foot = 90 + a + (calf ? 13 - u * 43 : 0);
  let span = calf ? 0.861 : 0.502 + 0.38 * u;
  for (let i of SIDES) {
    if (single && i === -1) {
      p.plant(-1, [0.287, 0.143, -0.211], [1, 0, -0.061], 0);
      p.box([0.237, 0.026, -0.211], [0.488, 0.026, -0.211], 0.05, 0.208);
    } else
      p.plant(i, depth(add(h, mul(v, span), mul(n, 0.087)), 0.143 * i), add(n, [0, 0, 0.19 * i]), foot);
  }
  let d = calf ? 0.086 + 0.129 * sin(foot - 90 - a + 180) : 0.111;
  let center = add(h, mul(v, span + d), mul(n, calf ? 0.324 : 0.112));
  p.box(add(center, mul(n, -0.185)), add(center, mul(n, 0.184)), 0.06, 0.538, 'pad');
  let base = add(h, mul(n, -0.163));
  let pivot = add(base, mul(v, span + d));
  p.rod(pivot, center, 0.033);
  p.rod(add(base, mul(v, 0.379)), add(base, mul(v, 1.17)), 0.042);
  p.plate(depth(pivot, -0.143), 0.155);
  for (let x of [0.432, 1.091]) {
    const point = add(base, mul(v, x));
    upright(p, point[0], point[1], -0.014);
  }
}
function back(p) {
  let { id, u } = p,
    angled = id === 11;
  p.camera = 17;
  if (id === 10) {
    p.body([0, 0.6, 0], 28 * (1 - u));
    seat(p, 0, 0.475, false);
    crossed(p);
    for (let i of SIDES) p.plant(i, [0.554, 0.095, 0.123 * i], [1, 1, 0]);
    let a = add(p.c, mul(p.front, -0.151));
    p.rod(depth(a, -0.237), depth(a, 0.237), 0.076, 'pad');
    p.rod(depth(a, -0.243), [-0.218, 0.6, -0.243], 0.033);
    upright(p, -0.218, 0.6, -0.243);
    p.plate([-0.218, 0.6, -0.243], 0.107);
    return;
  }
  let a = angled ? 45 : 90;
  let height = angled ? 0.805 : 1.01;
  p.body([0, height, 0], a + 56 * u);
  for (let i of SIDES) p.stride(i, -a, -a, -a);
  if (angled) plateHug(p);
  else crossed(p);
  let ankle = depth(p.ankle(1), 0);
  let pad = add(p.h, dir(-a, 0.235), dir(90 - a, 0.113));
  let anklepad = add(ankle, dir(-90 - a, 0.095));
  p.rod(depth(anklepad, -0.255), depth(anklepad, 0.255), 0.077, 'pad');
  p.rod(depth(pad, -0.211), depth(pad, 0.211), 0.122, 'pad');
  let foot = add(ankle, dir(-a, 0.102));
  p.box(add(foot, dir(90 - a, 0.211)), add(foot, dir(-90 - a, 0.089)), 0.046, 0.402);
  p.rod(anklepad, foot, 0.025);
  p.rod(foot, pad, 0.046);
  upright(p, pad[0], pad[1]);
  upright(p, foot[0], foot[1]);
  p.rod([foot[0] - 0.104, 0.031, 0], [0.108, 0.031, 0], 0.035);
}
function prone(p) {
  let { id, u } = p;
  let reverse = id === 293,
    h = reverse ? 0.998 : 0.664;
  p.body([0, h, 0], 90);
  p.camera = 14;
  p.bench([reverse ? -0.04 : -0.371, h - 0.116, 0], [0.563, h - 0.116, 0], 0.395);
  for (let i of SIDES) {
    let hand = [0.659, h - 0.211, 0.216 * i];
    p.reach(i, hand, [1, 0.13, i * 0.34]);
    p.rod(hand, [0.472, h - 0.111, i * 0.149], 0.026, 'pad');
    if (reverse) p.stride(i, -26 - 64 * u, -26 - 64 * u, -32 - 57 * u);
    else p.stride(i, -90, -94 - 97 * u, -90 - 75 * u);
  }
  if (reverse) {
    let a = mix(p.ankle(1), p.knee(1), 0.126);
    p.rod(depth(a, -0.175), depth(a, 0.175), 0.048, 'pad');
    p.rod([0.005, h - 0.15, 0], depth(a, 0), 0.031);
    p.plate(depth(mix(a, p.h, 0.371), 0), 0.16);
  } else {
    let a = add(mix(p.ankle(1), p.knee(1), 0.135), dir(-184 - 97 * u, 0.105));
    p.rod(depth(a, -0.255), depth(a, 0.255), 0.073, 'dark');
    p.rod(depth(a, 0.25), depth(p.knee(1), 0.25), 0.024);
    p.rod(depth(p.knee(1), 0.25), [-0.215, h - 0.147, 0.2], 0.034);
  }
}
function ham(p) {
  const { id, u } = p;
  const ghd = id === 134;
  let knee = ghd ? 0.98 : 0.128;
  let tilt = (ghd ? 83 : 73) * u;
  let h = add([0, knee, 0], dir(180 - tilt, 0.46));
  p.body(h, tilt);
  p.camera = 13;
  for (let i of SIDES) {
    p.stride(i, -tilt, -90, -78);
    if (!ghd) {
      let start = add(p.shoulder(i), mul(p.front, 0.221), mul(p.up, -0.14));
      p.reach(i, mix(start, [1.057, 0.065, 0.17 * i], smooth((u - 0.747) / 0.255)), [-1, -1, 0.4 * i]);
    }
  }
  axisRoll(p, [-0.425, knee + 0.111, 0], 0.075);
  if (ghd) {
    crossed(p);
    axisRoll(p, [-0.4, knee - 0.111, 0], 0.069);
    axisRoll(p, [0, knee - 0.215, 0], 0.148);
    p.box([-0.546, knee - 0.2, 0], [-0.546, knee + 0.102, 0], 0.052, 0.44);
    p.rod([-0.541, knee - 0.186, 0], [0.064, knee - 0.3, 0], 0.043);
    upright(p, -0.427, knee - 0.186);
    upright(p, 0, knee - 0.341);
    p.rod([-0.612, 0.034, 0], [0.264, 0.034, 0], 0.033);
  } else {
    upright(p, -0.425, knee + 0.111, -0.227);
    upright(p, -0.425, knee + 0.111, 0.227);
    p.box([-0.52, 0.027, 0], [0.127, 0.027, 0], 0.054, 0.482);
  }
}
function axisRoll(p, a, r = 0.076) {
  p.rod(depth(a, -0.24), depth(a, 0.24), r, 'pad');
}
function abduction(p) {
  let { id, u } = p;
  let open = id === 158 ? u : 1 - u;
  p.body([0, 0.599, 0], -9);
  p.elevation = 22;
  p.camera = 70;
  seat(p, 0, 0.479);
  sideGrips(p, -0.061);
  for (let i of SIDES) {
    p.stride(i, 87, 6, 4, 4 + 36 * open);
    let hit = plus(p.knee(i), 0, 0, i * (id === 158 ? 0.093 : -0.091));
    let shoe = plus(p.ankle(i), 0.073, -0.083, 0);
    p.box(plus(hit, 0, -0.083), plus(hit, 0, 0.083), 0.132, 0.063);
    p.box(plus(shoe, -0.069), plus(shoe, 0.118), 0.023, 0.128);
    p.rod(hit, shoe, 0.02);
    p.rod(shoe, [0.156, 0.204, 0], 0.025);
  }
}
function calfSeat(p) {
  let { u } = p;
  p.body([0, 0.689, 0], 4);
  p.camera = 16;
  seat(p, 0, 0.569, false);
  // Pivot about the forefoot and keep the shoe sole tangent to the footplate.
  const angle = -37 * u, s = sin(angle), c = cos(angle);
  const x = 0.595 - 0.138 * c - 0.076 * s;
  const y = 0.116 - 0.057 * s + 0.076 * c + Math.hypot(0.124 * s, 0.017 * c);
  for (let i of SIDES) {
    p.plant(i, [x, y, i * 0.127], [1, 1, 0], angle);
    // A seated knee crosses 90° during the raise. Keep the calf behind the shin.
    p.j[i].shinForward = [1, 0, 0];
  }
  let top = depth(plus(mix(p.knee(1), p.hip(1), 0.16), 0, 0.108), 0);
  axisRoll(p, top, 0.071);
  for (let i of SIDES) p.reach(i, plus(top, -0.103, 0.033, i * 0.187), [-1, -0.84, 0.194 * i]);
  p.rod([-0.124, 0.42, -0.215], depth(top, -0.215), 0.03);
  p.rod(plus(top, -0.101, 0.027, -0.24), plus(top, -0.101, 0.027, 0.24), 0.025, 'steel');
  p.plate(plus(top, 0, 0, -0.306), 0.121);
  p.box([0.54, 0.058, 0], [0.724, 0.058, 0], 0.116, 0.482);
}
function isolation(p) {
  let { id, u } = p;
  let adduct = id === 159,
    abduct = id === 157 || id === 210;
  let curl = id === 397,
    cable = id === 391;
  let lateral = adduct || abduct;
  let tilt = lateral ? 0 : curl ? 6 : cable ? 19 : 33;
  p.camera = lateral ? 71 : 9;
  p.body([0, 0.975, 0], tilt);
  p.plant(-1, [0, 0.095, -0.105], [1, 0, 0]);
  if (lateral) {
    let stance = [0.04, 0.095, -0.111];
    let angle = adduct ? 0.48 - 0.791 * u : 0.049 + 0.58 * u;
    let x = adduct ? 0.194 : 0;
    let leg = unit([x, -Math.cos(angle), Math.sin(angle)]);
    p.plant(1, add(p.hip(1), mul(leg, 0.885)), [1, 0, 0]);
    let z = adduct ? 0.665 : -0.628;
    rail(p, 0.167, 1.52, z);
    p.reach(adduct ? 1 : -1, [0.167, 1.291, z], [0, -1, 0]);
    let j = adduct ? -1 : 1;
    p.limb(j, 17, 5, 70);
    if (id !== 210) {
      let cuff = mix(p.ankle(1), p.knee(1), 0.14);
      p.ball(cuff, 0.062, 'pad');
      p.cable(cuff, [0.167, 0.155, z]);
    }
    return;
  }
  let x = curl ? 0.488 : 0.792;
  for (let i of SIDES) {
    let hand = [x, curl ? 1.21 : 1.096, 0.237 * i];
    p.reach(i, hand, [0, -1, 0.146 * i]);
    p.rod(plus(hand, -0.116), plus(hand, 0.053), 0.025, 'pad');
  }
  rail(p, x, curl ? 1.21 : 1.096, -0.17);
  axis(p, x, curl ? 1.21 : 1.096, 0.241);
  if (cable) {
    p.stride(1, -28 * u, -12 - 34 * u, -17 - 22 * u);
    let cuff = mix(p.ankle(1), p.knee(1), 0.146);
    p.cable(cuff, [x, 0.145, 0.129]);
    p.ball(cuff, 0.058, 'pad');
    axis(p, x, 0.145, 0.195);
    return;
  }
  if (curl) {
    p.stride(1, 2, -9 - 91 * u, -12 - 81 * u);
    let a = add(mix(p.ankle(1), p.knee(1), 0.155), dir(-99 - 91 * u, 0.095));
    p.rod(depth(a, 0.029), depth(a, 0.224), 0.062, 'pad');
    p.rod(depth(a, 0.24), depth(p.knee(1), 0.24), 0.025);
    p.rod(depth(p.knee(1), 0.24), [x, 0.456, 0], 0.031);
  } else {
    let pad = add(p.c, mul(p.front, 0.135), mul(p.up, -0.102));
    p.rod(pad, [x, 0.898, 0], 0.037);
    p.box(add(pad, mul(p.up, -0.164)), add(pad, mul(p.up, 0.092)), 0.078, 0.328);
    if (id === 135) {
      p.stride(1, 5 - 42 * u, -19 - 29 * u, -16 - 36 * u);
      let a = plus(p.knee(1), -0.132, 0.023);
      p.rod(depth(a, 0.016), depth(a, 0.234), 0.079, 'pad');
      p.rod(depth(a, 0.26), depth(p.h, 0.26), 0.026);
      p.rod(depth(p.h, 0.26), [x, 0.862, 0], 0.024);
    } else {
      p.stride(1, 35 - 58 * u, -45 - 14 * u, -39 - 20 * u);
      let a = add(p.ankle(1), dir(-129 - 20 * u, 0.114));
      p.box(plus(a, -0.104, -0.077), plus(a, 0.114, 0.076), 0.056, 0.202);
      p.rod(depth(a, 0.239), depth(p.h, 0.24), 0.026);
      p.rod(depth(p.h, 0.24), [x, 0.852, 0], 0.025);
    }
  }
}
function floor(p) {
  let { id, u } = p;
  if (id === 71) {
    p.body([0, 0.187, 0], 0, 0, 90);
    p.camera = 31;
    p.elevation = 18;
    let a = [-0.107, 0.107, -0.684];
    p.plant(1, a, [1, 0, -0.3], -5);
    let d = add(a, [0, 0.085, 0]);
    p.plant(-1, d, [1, 1.94 * u, -0.15], -5);
    // The band follows both thighs just above the knees. Join the two outer
    // half circles with tangents that lengthen as the knees separate.
    const [top, bottom] = SIDES.map((i) => mix(p.knee(i), p.hip(i), 0.22));
    const across = unit(sub(top, bottom));
    const along = sub(mix(top, bottom, 0.5), p.h);
    const edge = unit(cross(along, across));
    const band = [];
    for (const i of SIDES) {
      const center = i < 0 ? top : bottom;
      for (let a = 0; a <= 180; a += 18) {
        band.push(add(center, mul(edge, i * 0.088 * cos(a)), mul(across, -i * 0.078 * sin(a))));
      }
    }
    band.forEach((point, j) => {
      p.rod(point, band[(j + 1) % band.length], 0.015, 'blue');
      p.ball(point, 0.015, 'blue');
    });
    p.reach(1, [0, 0.133, 0.728], [1, 0, 0]);
    p.reach(-1, [0.22, 0.077, 0.21], [1, 0.2, -0.3]);
    return;
  }
  p.body([0, 0.528, 0], 83);
  p.camera = id === 116 ? -42 : 13;
  for (let i of SIDES) {
    p.reach(i, [0.59, 0.073, 0.204 * i], [-1, 0, 0]);
    if (i === -1) p.stride(i, 0, -90, -88);
    else if (id === 136) p.stride(i, -87 * u, -90, -86);
    else {
      let knee = add(p.hip(i), dir(53 * u, 0.46, 90, i));
      p.leg(i, knee, plus(knee, -0.45), -89);
    }
  }
}
module.exports = function (p) {
  const id = p.id;
  if (
    [
      8, 18, 39, 130, 131, 137, 189, 246, 249, 255, 381, 382, 383, 384, 385, 386, 387, 388, 407, 408,
      409, 410, 444, 450,
    ].includes(id)
  )
    squats(p);
  else if ([141, 251].includes(id)) sledSquat(p);
  else if (id === 362) sissy(p);
  else if ([358, 359, 360, 361, 392, 393, 394, 395, 396].includes(id)) calf(p);
  else if ([50, 87, 88, 89, 90, 91, 138, 140, 278, 302, 303, 304, 356, 357, 403, 406].includes(id))
    hinge(p);
  else if ([41, 42, 83, 223, 224, 225, 241, 294, 295, 296, 379, 440, 441, 442].includes(id)) lunges(p);
  else if ([109, 400].includes(id)) stepUp(p);
  else if ([208, 211, 216].includes(id)) lateral(p);
  else if ([122, 132, 133, 161, 162, 163, 164, 165, 248, 352, 353, 354].includes(id)) bridge(p);
  else if ([217, 323, 351].includes(id)) legMachine(p);
  else if ([53, 54, 218, 219, 355].includes(id)) press(p);
  else if ([9, 10, 11].includes(id)) back(p);
  else if ([227, 293].includes(id)) prone(p);
  else if ([134, 237].includes(id)) ham(p);
  else if ([158, 160].includes(id)) abduction(p);
  else if (id === 317) calfSeat(p);
  else if ([135, 157, 159, 210, 282, 391, 397].includes(id)) isolation(p);
  else if ([71, 116, 136].includes(id)) floor(p);
  else throw Error('Missing legs motion ' + id);
};
