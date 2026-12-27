// Setline motion library. All coordinates are in metres. Moving-ground
// exercises use a tracking camera, keeping equipment stable in the frame.
const { add, sub, mul, mix, dir, unit, sin, cos, clamp, smooth, cycle } = require('./rig');
const signs = [-1, 1],
  wrap = (t) => t - Math.floor(t);
function key(t, keys) {
  for (let j = 1; j < keys.length; j++) {
    let [b, ...B] = keys[j],
      [a, ...A] = keys[j - 1];
    if (t <= b) return A.map((x, k) => mix(x, B[k], smooth((t - a) / (b - a))));
  }
  return keys.at(-1).slice(1);
}
function base(p, x0, x1, w = 0.52, y = 0.035) {
  p.rod([x0, y, 0], [x1, y, 0], 0.03, 'steel');
  for (let x of [x0, x1]) p.rod([x, y, -w / 2], [x, y, w / 2], 0.035, 'dark');
}
function bike(p) {
  const air = p.id === 5,
    rec = p.id === 283,
    spin = p.id === 377;
  const hip = rec ? [0, 0.59, 0] : [0, 1.07, 0],
    crankPoint = rec ? [0.75, 0.29, 0] : [0.22, 0.292, 0];
  const lean = rec ? -16 : air ? 12 : spin ? 39 : 28;
  p.camera = air ? 28 : rec ? 17 : spin ? -19 : 13;
  p.duration = spin ? 1.8 : 2.3;
  p.body(hip, lean, (air ? 6 : 1) * p.s);
  p.headTilt = -lean * 0.62;
  base(p, -0.32, 1.02);
  let seat = add(hip, [0, -0.135, 0]),
    axle = rec ? [0.86, 0.28, 0] : [0.8, 0.335, 0];
  p.box(add(seat, [-0.15, 0, 0]), add(seat, [0.12, 0, 0]), 0.06, rec ? 0.4 : 0.24);
  p.rod([-0.19, 0.04, 0], seat, 0.043);
  p.rod([-0.19, 0.04, 0], crankPoint, 0.045);
  p.rod(axle, crankPoint, 0.06, 'pad');
  p.rod(axle, [0.98, 0.03, 0], 0.035);
  if (rec) p.box([-0.14, 0.43, 0], [-0.305, 1.03, 0], 0.09, 0.4);
  else p.rod([-0.05, 0.72, 0], [0.7, 0.63, 0], 0.04);
  if (air) {
    for (let j = 0; j < 20; j++) {
      let point = (k) => add(axle, dir(k * 18 - 360 * p.t, 0.31));
      p.rod(point(j), point(j + 1), 0.022, 'dark');
      p.rod(axle, point(j), 0.011, 'steel');
    }
    p.plate(axle, 0.08);
  } else p.plate(axle, rec ? 0.245 : 0.287);
  let fixed = rec ? [0.04, 0.645, 0] : [spin ? 0.82 : 0.735, spin ? 1.17 : 1.31, 0];
  if (!air && !rec) {
    p.rod([0.69, 0.32, 0], fixed, 0.032);
    p.rod(add(fixed, [0, 0, -0.255]), add(fixed, [0, 0, 0.255]), 0.022, 'dark');
  }
  let pedals = [];
  for (let i of signs) {
    let a = 360 * p.t + 90 * i;
    let pedal = add(crankPoint, [0.165 * cos(a), -0.165 * sin(a), i * 0.123]);
    p.plant(i, add(pedal, [-0.075, 0.108, 0]), [1, rec ? 1 : 0.14, 0], -4 + 5 * cos(a));
    p.box(add(pedal, [-0.09, 0, 0]), add(pedal, [0.09, 0, 0]), 0.032, 0.09);
    pedals.push(pedal);
    let handle = add(fixed, [0, 0, 0.226 * i]);
    if (air) {
      let o = [0.69, 0.48, 0.24 * i];
      handle = [0.49 - i * 0.165 * p.s, 1.405 - 0.027 * i * p.s, i * 0.24];
      p.rod(pedal, o, 0.014, 'steel');
      p.rod(o, handle, 0.023);
      p.rod(add(handle, [0, -0.09, 0]), add(handle, [0, 0.09, 0]), 0.025, 'dark');
    } else if (rec) {
      p.rod([-0.13, 0.47, handle[2]], handle, 0.022);
      p.rod(add(handle, [-0.075, 0, 0]), add(handle, [0.075, 0, 0]), 0.021, 'dark');
    }
    p.reach(i, handle, [-1, -1, 0.5 * i]);
  }
  // Opposing cranks connect to the central axle, never through the rider's shins.
  for (let v of pedals) p.rod(v, [...crankPoint.slice(0, 2), v[2]], 0.021, 'steel');
  p.rod(add(crankPoint, [0, 0, -0.134]), add(crankPoint, [0, 0, 0.134]), 0.028);
  p.plate(crankPoint, 0.095);
}
function elliptical(p) {
  p.duration = 2.25;
  p.camera = 19;
  p.body([0, 1.045 + 0.026 * cos(720 * p.t), 0], 5, 4 * p.s);
  base(p, -0.68, 0.78, 0.53);
  p.plate([-0.57, 0.19, 0], 0.18);
  p.rod([0.68, 0.05, 0], [0.59, 1.44, 0], 0.035);
  p.box([0.52, 1.45, 0], [0.67, 1.5, 0], 0.05, 0.21);
  for (let i of signs) {
    let pt = [0.287 * i * p.s, 0.175 + 0.083 * i * cos(360 * p.t), 0.15 * i];
    p.plant(i, add(pt, [-0.033, 0.116, 0]));
    p.box(add(pt, [-0.186, 0, 0]), add(pt, [0.187, 0, 0]), 0.045, 0.132);
    let pivot = [0.53, 0.951, 0.245 * i];
    let grip = [0.47 - 0.135 * i * p.s, 1.46, i * 0.245];
    p.rod([-0.57, 0.19 + 0.083 * i * cos(360 * p.t), pt[2]], pt, 0.024);
    let tip = [pt[0] + 0.47, pt[1], pivot[2]];
    p.rod(pt, tip, 0.025);
    p.rod(tip, pivot, 0.025);
    p.rod(pivot, grip, 0.025);
    p.rod(add(grip, [0, 0.075, 0]), add(grip, [0, -0.12, 0]), 0.027, 'dark');
    p.reach(i, grip, [-1, -1, 0.28 * i]);
  }
}
function machine(p) {
  if (p.id === 366) {
    p.camera = 29;
    p.duration = 2.8;
    let u = p.u,
      v = smooth((u - 0.14) / 0.86);
    p.body([-0.17 * u, 0.974 - 0.185 * u, 0], 5 + 56 * u);
    base(p, -0.31, 0.85, 0.65);
    p.rod([0.83, 0.03, 0], [0.83, 2.1, 0], 0.043);
    p.plate([0.78, 0.32, 0], 0.27);
    p.rod([0.83, 2.09, -0.3], [0.83, 2.09, 0.3], 0.033);
    for (let i of signs) {
      p.plant(i, [0, 0.095, 0.175 * i]);
      let w = p.limb(i, 68 - 103 * v, 141 - 156 * v, 7);
      let pulley = [0.82, 2.09, 0.275 * i];
      p.cable(w, pulley);
      p.ball(pulley, 0.043);
      p.rod(add(w, [0, -0.048, 0]), add(w, [0, 0.048, 0]), 0.018, 'dark');
    }
    return;
  }
  p.camera = 17;
  p.duration = 3.55;
  let u = p.t < 0.39 ? smooth(p.t / 0.39) : smooth((1 - p.t) / 0.61);
  let legs = smooth(u / 0.72),
    swing = smooth((u - 0.35) / 0.48),
    arms = smooth((u - 0.652) / 0.348);
  p.body([-0.43 * legs, 0.55, 0], 19 - 32 * swing);
  p.headTilt = -p.tilt * 0.63;
  base(p, -0.84, 1.09);
  p.rod([-0.8, 0.04, 0], [-0.8, 0.36, 0], 0.036);
  p.box([-0.84, 0.35, 0], [0.78, 0.35, 0], 0.076, 0.09, 'rail');
  p.box([p.h[0] - 0.137, 0.406, 0], [p.h[0] + 0.137, 0.406, 0], 0.061, 0.3);
  p.rod([1, 0.035, 0], [1, 0.675, 0], 0.055);
  p.plate([1, 0.655, 0], 0.302);
  for (let i of signs) {
    p.plant(i, [0.432, 0.31, 0.127 * i], [0.41, 1, 0], 44);
    p.box([0.425, 0.17, 0.127 * i], [0.62, 0.407, 0.127 * i], 0.045, 0.115);
    let w = add(p.c, [0.575 - 0.439 * arms, -0.187, 0.203 * i]);
    p.reach(i, w, [-1, -1, 0.26 * i]);
  }
  p.bar(p.hand(-1), p.hand(1), 0, 0.55);
  p.cable(mix(p.hand(-1), p.hand(1), 0.5), [0.938, 0.868, 0]);
}
function ropes(p) {
  if (p.id === 14) {
    p.camera = 32;
    p.duration = 2.1;
    p.body([-0.133, 0.827 + 0.018 * cos(1440 * p.t), 0], 23, 3 * p.s);
    p.headTilt = -15;
    let anchor = [2.42, 0.086, 0];
    p.ball(anchor, 0.082);
    for (let i of signs) {
      p.plant(i, [0, 0.095, i * 0.248]);
      let angle = i * 32 * sin(720 * p.t);
      let hand = p.limb(i, 5 + angle, 65 + angle, 5);
      let last = hand;
      for (let k = 1; k <= 40; k++) {
        let u = k / 40;
        let pt = mix(hand, anchor, u);
        pt[1] =
          mix(hand[1], 0.475 + i * 0.258 * sin(720 * p.t - u * 700), smooth(u * 5)) *
            (1 - smooth((u - 0.61) / 0.39)) +
          0.085 * smooth((u - 0.61) / 0.39);
        p.rod(last, pt, 0.023, 'dark');
        last = pt;
      }
    }
    return;
  }
  p.camera = 36;
  p.duration = p.id === 155 ? 4 : 1.86;
  let t = p.id === 155 ? 4 * p.t + 0.36 * (1 - cos(360 * p.t)) : 2 * p.t;
  let a = t * 360,
    h = 0.105 * cycle(t);
  p.body([0, 0.935 + h, 0], 3);
  for (let i of signs) {
    p.plant(i, [0, 0.095 + h, 0.075 * i], [1, 0, 0], -12 * cycle(t));
    let hand = [0.085 + 0.039 * sin(a), 0.972 + h + 0.04 * cos(a), 0.342 * i];
    p.reach(i, hand, [-1, 0, 0.16 * i]);
  }
  let last = p.hand(-1);
  for (let k = 1; k <= 42; k++) {
    let b = (180 * k) / 42;
    let mid = mix(p.hand(-1), p.hand(1), 0.5);
    let pt = add(mid, [0.97 * sin(a) * sin(b), 1.0 * cos(a) * sin(b), -0.342 * cos(b)]);
    p.rod(last, pt, 0.01, 'line');
    last = pt;
  }
}
function boxing(p) {
  let a = cycle(2 * p.t),
    b = sin(360 * p.t);
  p.duration = 2.44;
  p.camera = 19;
  p.body([0.036 * a, 0.898 + 0.031 * a, 0], 8, -33 * b);
  let bag = [0.978 + 0.035 * a, 0.762, 0];
  p.rod(bag, add(bag, [0, 1.07, 0]), 0.154, 'dark');
  p.cable(add(bag, [0, 1.07, 0]), [1, 2.084, 0]);
  for (let i of signs) {
    p.plant(
      i,
      [-0.24 * i, 0.095 + 0.07 * Math.max(0, b * i), i * 0.17],
      [1, 0, 0.1 * i],
      -24 * Math.max(0, b * i),
    );
    let jab = Math.max(0, b * i) ** 2;
    let w = p.reach(i, mix([0.302, 1.574, i * 0.128], [0.782, 1.469, i * 0.054], jab), [
      0,
      -1,
      i * 0.3,
    ]);
    p.ball(w, 0.076, 'pad');
  }
}
function gait(p) {
  const id = p.id,
    sprint = id === 380,
    running = id === 308 || sprint,
    hike = id === 156,
    treadmill = id === 419;
  const carry = id === 114 || id === 405,
    pull = id === 370,
    push = id === 371,
    skips = id === 153,
    high = id === 154 || skips;
  const walk = id === 439 || hike || carry || treadmill || id === 445;
  const cycles = 2,
    t = cycles * p.t,
    amp = sprint ? 0.34 : running ? 0.275 : high ? 0.067 : hike ? 0.224 : carry ? 0.17 : 0.233;
  p.duration = sprint ? 1.8 : running ? 2.17 : high ? 2.27 : hike ? 3.39 : push || pull ? 2.85 : 3.03;
  p.camera = carry ? 51 : high ? 33 : hike ? -29 : sprint ? 10 : 17;
  let y = treadmill ? 0.128 : 0;
  let h = push ? 0.77 : pull ? 0.87 : high ? 0.936 : hike ? 0.898 : running ? 0.91 : 0.929;
  let hop = skips ? 0.124 * cycle(t * 2) : id === 154 ? 0.026 * cycle(2 * t) : 0;
  let up = running ? 0.081 * cycle(t * 2 + 0.36) : walk ? 0.029 * cycle(2 * t) : 0.024 * cycle(t * 2);
  let lean = push ? 42 : pull ? -12 : hike ? 12 : sprint ? 17 : running ? 9 : 3,
    s = cos(360 * t);
  p.body([0, h + y + up + hop, 0], lean, carry || push || pull ? 0 : -s * (running ? 10 : 5));
  p.headTilt = -lean * 0.76;
  for (let i of signs) {
    let a = wrap(t + (i < 0 ? 0.5 : 0));
    let x = (pull ? -1 : 1) * amp * cos(360 * a) - (push ? 0.325 : pull ? -0.171 : 0);
    let z = 0.109 * i;
    let lift = Math.max(0, -sin(360 * a)),
      angle = 0;
    if (running) {
      let [xf, yf, foot] = key(a, [
        [0, amp, 0.123, 1],
        [0.155, 0.024, 0.094, 0],
        [0.325, -0.352, 0.185, -39],
        [0.534, sprint ? -0.54 : -0.49, sprint ? 0.621 : 0.48, -76],
        [0.735, -0.084, sprint ? 0.467 : 0.344, -46],
        [0.903, amp * 0.72, 0.192, -9],
        [1, amp, 0.123, 1],
      ]);
      p.plant(i, [xf, yf, z], [1, 0.05, 0.03 * i], foot);
    } else if (high) {
      let k = cycle(a),
        d = clamp(2 * k - 1);
      let rest = [-0.033, 0.094 + hop, z];
      let raised = [0.416, 0.567 + hop, z];
      p.plant(i, mix(rest, raised, smooth(d)), [1, 0.06, 0], -8 * d);
    } else {
      let trail = Math.max(0, -cos(360 * a));
      angle = pull ? 0 : -21 * trail ** 2;
      let height =
        y + 0.094 + lift * (hike ? 0.17 : 0.086) + 0.051 * trail ** 2 + (hike ? 0.21 * x : 0);
      p.plant(i, [x, height, z], [1, 0.06, 0.02 * i], angle + (hike ? 10 : 0));
    }
    if (push || pull) {
      let w = push ? [0.817, 1.006, 0.245 * i] : [0.42, 1.039, 0.22 * i];
      let grip = p.reach(i, w, [-1, -1, 0.5 * i]);
      if (push) p.rod([0.817, 0.115, 0.245 * i], [0.817, 1.16, 0.245 * i], 0.029, 'steel');
      else p.rod(grip, [1.277, 0.126, 0.21 * i], 0.013, 'line');
    } else if (carry && (id === 114 || i > 0)) {
      let w = p.limb(i, -5 - s * i * 2, 11 - s * i * 2, 9);
      p.db(add(w, [0, 0, 0.024 * i]), [1, 0, 0], 1.04);
    } else {
      let arm = s * i * (running ? 44 : high ? 38 : id === 445 ? 31 : 18);
      p.limb(i, arm - 7, arm + (running || high ? 78 : hike ? 37 : id === 445 ? 56 : 15), 7);
    }
  }
  if (hike) {
    p.box([-0.574, -0.158, 0], [0.577, 0.084, 0], 0.079, 0.62, 'rail');
    let pack = add(p.h, [-0.144, 0.149, 0]);
    p.box(pack, add(pack, [0.083, 0.39, 0]), 0.162, 0.336);
    for (let i of signs) p.rod(add(pack, [0.068, 0.337, 0.139 * i]), p.shoulder(i), 0.025, 'line');
  }
  if (treadmill) {
    p.box([-0.826, 0.069, 0], [0.933, 0.069, 0], 0.118, 0.717);
    for (let i of signs) {
      p.rod([0.728, 0.09, 0.315 * i], [0.575, 1.171, 0.315 * i], 0.03);
      p.rod([0.575, 1.171, 0.315 * i], [0.325, 1.15, 0.315 * i], 0.024, 'pad');
    }
    p.box([0.532, 1.175, 0], [0.727, 1.28, 0], 0.05, 0.672);
    p.box([0.57, 1.225, 0], [0.685, 1.291, 0], 0.014, 0.37, 'blue');
  }
  if (push || pull) {
    let o = push ? 0.817 : 1.28;
    p.box([o - 0.062, 0.106, 0], [o + 0.631, 0.106, 0], 0.084, 0.55, 'dark');
    for (let i of signs)
      p.box([o - 0.11, 0.034, 0.246 * i], [o + 0.686, 0.034, 0.246 * i], 0.068, 0.077, 'rail');
    p.rod([o + 0.31, 0.149, 0], [o + 0.31, 0.644, 0], 0.026);
    for (let k = 0; k < 3; k++) p.plate([o + 0.31, 0.186 + 0.067 * k, 0], 0.185, [0, 1, 0]);
  }
}
function steps(p) {
  const aero = p.id === 4,
    floor = p.id === 389;
  p.camera = aero ? 33 : floor ? 18 : 28;
  p.duration = aero ? 5.4 : 3.2;
  if (aero) {
    p.box([0.224, 0.084, 0], [0.706, 0.084, 0], 0.168, 0.608);
    let t = wrap(2 * p.t),
      lead = p.t < 0.5 ? 1 : -1;
    let up = smooth((t - 0.163) / 0.252) - smooth((t - 0.587) / 0.251);
    p.body([0.413 * up, 0.951 + 0.168 * up, 0], 5 + 6 * sin(t * 360) ** 2);
    for (let i of signs) {
      let forward = i === lead;
      let start = forward ? 0.012 : 0.264,
        end = forward ? 0.495 : 0.753;
      let a = clamp((t - start) / 0.224),
        b = clamp((t - end) / 0.224);
      let h = smooth(a) - smooth(b);
      let lift = 0.152 * (sin(180 * a) ** 2 + sin(180 * b) ** 2);
      p.plant(i, [0.413 * h, 0.094 + 0.168 * h + lift, 0.13 * i]);
      let swing = -i * lead * sin(720 * t) * 25;
      p.limb(i, swing - 8, swing + 40, 9);
    }
    return;
  }
  let t = p.t * 2,
    d = 0.301,
    rise = 0.171;
  p.body([0, 1.231 + 0.015 * sin(720 * t), 0], 8, 5 * cos(360 * t));
  for (let i of signs) {
    let a = wrap(t + (i < 0 ? 0.5 : 0)),
      u = clamp((a - 0.5) * 2);
    let x = 0.15 - d * 2 * a + d * 2 * smooth(u);
    let y = 0.418 - rise * 2 * a + rise * 2 * smooth(u) + 0.137 * sin(180 * u) ** 2;
    p.plant(i, [x, y + 0.094, 0.122 * i]);
    p.limb(i, 15 * i * cos(t * 360) - 8, 54 + 15 * i * cos(t * 360), 8);
    p.rod([0.636, 0.46, 0.32 * i], [0.538, 1.55, 0.32 * i], 0.028);
    p.rod([0.538, 1.55, 0.32 * i], [-0.247, 1.27, 0.32 * i], 0.024);
  }
  p.box([0.46, 1.575, 0], [0.66, 1.673, 0], 0.055, 0.668);
  p.box([-0.56, 0.059, 0], [0.654, 0.059, 0], 0.103, 0.585, 'rail');
  p.box([-0.389, 0.071, 0], [0.517, 0.492, 0], 0.18, 0.416, 'rail');
  for (let i of signs) p.rod([0.635, 0.064, 0.32 * i], [0.636, 0.468, 0.32 * i], 0.028);
  // Steps circulate through a concealed return below the machine.
  for (let i = 0; i < 7; i++) {
    let k = wrap((i - 2 * t) / 7) * 7 - 2.5;
    let x = 0.15 + d * k,
      y = 0.418 + rise * k;
    let edge = smooth((x + 0.46) / 0.281) * smooth((0.622 - x) / 0.256);
    let cx = clamp(x, -0.424, 0.487) - 0.911 * smooth((x - 0.64) / 0.61);
    let cy = 0.059 + (y - 0.059) * edge;
    p.box([cx - 0.118, cy - 0.026, 0], [cx + 0.183, cy - 0.026, 0], 0.052, 0.544, 'pad');
  }
}
function climb(p) {
  p.camera = -42;
  p.elevation = 8;
  p.duration = 4.32;
  let t = p.t,
    up = smooth((t - 0.198) / 0.194) - smooth((t - 0.596) / 0.194);
  p.body([-0.026 + 0.089 * up, 0.923 + 0.258 * up, 0.075 * sin(360 * t)], 12, -6 * sin(360 * t));
  p.headTilt = -17;
  for (let i of signs) {
    let leg = i > 0 ? smooth(t / 0.201) - smooth((t - 0.799) / 0.201) : up;
    let reach = i > 0 ? up : smooth((t - 0.376) / 0.097) - smooth((t - 0.527) / 0.097);
    p.plant(
      i,
      [0.22 - 0.076 * sin(180 * leg), 0.131 + 0.258 * leg, 0.258 * i],
      [0.36, 0.08, 0.8 * i],
      12,
    );
    p.reach(
      i,
      [0.385 - 0.081 * sin(180 * reach), 1.78 + 0.253 * reach, 0.284 * i],
      [-0.24, -1, 0.86 * i],
    );
    for (let h of [0.035, 0.293, 1.78, 2.033]) {
      p.rod(
        [0.472, h, 0.278 * i],
        [h < 1 ? 0.265 : 0.391, h, 0.278 * i],
        h < 1 ? 0.044 : 0.056,
        'blue',
      );
    }
  }
  p.box([0.507, 0.006, 0], [0.507, 2.254, 0], 0.069, 1.036, 'rail');
}
function jumps(p) {
  p.camera = p.id === 184 ? 58 : p.id === 185 ? 21 : p.id === 121 ? 29 : 19;
  if (p.id === 184) {
    p.duration = 2.48;
    let u = cycle(2 * p.t),
      hop = 0.083 * cycle(4 * p.t);
    p.body([0, 0.947 + hop - 0.048 * u, 0], 3);
    for (let i of signs) {
      p.plant(i, [0, 0.094 + hop, (0.069 + 0.277 * u) * i], [1, 0, 0.23 * i]);
      p.limb(i, 8 + 153 * u, 13 + 153 * u, 86);
    }
    return;
  }
  if (p.id === 185) {
    p.duration = 3.33;
    let side = cos(360 * p.t),
      jump = smooth(1 - Math.abs(side)),
      lunge = 1 - jump;
    p.body([0, 0.579 + 0.52 * jump, 0], 8 * lunge, -11 * side);
    for (let i of signs) {
      let rear = Math.max(0, -side * i);
      let x = 0.388 * clamp(2.4 * side * i, -1, 1);
      let h = 0.094 + 0.097 * rear + 0.244 * jump;
      p.plant(i, [x, h, 0.142 * i], [1, 0.18, 0], -46 * rear - 14 * jump);
      p.limb(i, -9 - 37 * side * i, 45 - 35 * side * i, 5);
    }
    return;
  }
  const frog = p.id === 121;
  p.duration = 2.5;
  let [x, y, h, lean, arm] = key(p.t, [
    [0, 0, 0.962, 0, 2, 0],
    [0.238, -0.19, frog ? 0.533 : 0.695, 0, frog ? 46 : 31, -68],
    [0.395, 0.01, 0.965, 0.018, 7, 45],
    [0.507, 0.036, 1.191, 0.267, 4, 133],
    [0.642, 0, 0.976, 0.027, 5, 85],
    [0.767, -0.133, 0.687, 0, 32, 39],
    [1, 0, 0.962, 0, 2, 0],
  ]);
  p.body([x, y, 0], lean);
  for (let i of signs) {
    p.plant(i, [0, 0.094 + h, (frog ? 0.228 : 0.14) * i], [1, 0, 0.19 * i], -15 * clamp(h * 5));
    p.limb(i, arm, arm + 14, 8);
  }
  if (frog) {
    let travel = smooth((p.t - 0.338) / 0.334);
    for (let i of [-1, 0, 1, 2]) {
      let s = clamp(0.835 * (i - travel), -1.017, 1.017),
        w = 0.68 * clamp(1.47 - Math.abs(s) * 1.5, 0.0001, 1);
      p.box([s - 0.184, 0.004, 0], [s + 0.226, 0.004, 0], 0.008, w, 'rail');
    }
  }
}
function boxJump(p) {
  const lateral = p.id === 209;
  p.duration = 4.08;
  p.camera = lateral ? 65 : 22;
  let d = lateral ? 0.668 : 0.638;
  let [travel, x, y, lean, arm] = key(p.t, [
    [0, 0, 0, 0.97, 2, 2],
    [0.148, 0, -0.18, 0.663, 39, -76],
    [0.231, 0.064, -0.027, 0.99, 10, 59],
    [0.333, 0.79, -0.013, 1.363, 12, 113],
    [0.386, 1, -0.086, 1.133, 24, 83],
    [0.451, 1, -0.167, 0.954, 38, 52],
    [0.548, 1, 0, 1.238, 4, 9],
    [0.623, 0.877, 0, 1.204, 9, 26],
    [0.743, 0.61, -0.019, 0.938, 13, 31],
    [0.859, 0.214, -0.025, 0.935, 13, 21],
    [1, 0, 0, 0.97, 2, 2],
  ]);
  function move(u, dx, y, z) {
    return lateral ? [dx, y, z - u * d] : [dx + u * d, y, z];
  }
  p.body(move(travel, x, y, 0), lean);
  p.headTilt = -lean * 0.57;
  for (let i of signs) {
    let start = i === 1 ? 0.571 : 0.781;
    let down = clamp((p.t - start) / 0.187);
    let flight = clamp((p.t - 0.22) / 0.166);
    let u = smooth(flight) - smooth(down);
    let rise = 0.279 * u + 0.321 * sin(180 * flight) ** 2 + 0.196 * sin(180 * down) ** 2;
    p.plant(i, move(u, 0, 0.094 + rise, 0.128 * i), [1, 0, 0.15 * i], -12 * sin(180 * flight));
    p.limb(i, arm, arm + 12, 10);
  }
  p.box(move(1, -0.269, 0.14, 0), move(1, 0.33, 0.14, 0), 0.28, 0.6);
}
function burpee(p) {
  let over = p.id === 45,
    broad = p.id === 44;
  let t = over ? wrap(2 * p.t) : p.t;
  let side = over ? (wrap(p.t) < 0.5 ? 1 : -1) : 0;
  p.duration = over ? 9.32 : broad ? 4.95 : 4.68;
  p.camera = over ? 48 : 16;
  // Front-facing side hop over a fixed lengthwise bar. Both motion
  // halves end on the same side from which the next repetition begins.
  let z = (0.43 - 0.86 * smooth((t - 0.798) / 0.136)) * side;
  let [x, y, tilt, ax, ay, foot, hx, hy] = key(t, [
    [0, 0, 0.959, 4, 0, 0.094, 0, 0.092, 0.913],
    [0.111, -0.136, 0.535, 56, 0, 0.094, 0, 0.416, 0.243],
    [0.172, -0.129, 0.549, 81, -0.036, 0.112, -6, 0.434, 0.052],
    [0.243, -0.11, 0.63, 84, -0.631, 0.333, -57, 0.434, 0.052],
    [0.305, -0.106, 0.49, 76, -0.981, 0.179, -74, 0.434, 0.052],
    [0.398, -0.107, 0.192, 89, -1.003, 0.179, -74, 0.434, 0.052],
    [0.496, -0.106, 0.49, 76, -0.981, 0.179, -74, 0.434, 0.052],
    [0.569, -0.11, 0.63, 84, -0.631, 0.333, -57, 0.434, 0.052],
    [0.644, -0.129, 0.549, 81, -0.036, 0.112, -6, 0.434, 0.052],
    [0.691, -0.129, 0.642, 34, 0, 0.094, 0, -0.138, 0.661],
    [0.733, -0.025, 0.843, 19, 0, 0.094, 0, 0.395, 0.868],
    [0.775, 0, 0.918, 8, 0, 0.094, 0, 0.625, 1.435],
    [0.807, 0, 0.979, 4, 0, 0.111, -5, 0.478, 1.837],
    [
      0.85,
      0.011,
      over ? 1.309 : 1.137,
      7,
      0.031,
      over ? 0.425 : 0.269,
      -15,
      0.278,
      over ? 2.291 : 2.171,
    ],
    [0.909, -0.06, 0.972, 12, 0, 0.131, -4, 0.632, 1.552],
    [0.947, -0.112, 0.756, 22, 0, 0.094, 0, 0.431, 1.016],
    [1, 0, 0.959, 4, 0, 0.094, 0, 0.092, 0.913],
  ]);
  p.body([x, y, z], tilt);
  p.headTilt = -0.2 * tilt;
  for (let i of signs) {
    p.plant(i, [ax, ay, z + 0.123 * i], [1, -0.51, 0.21 * i], foot);
    let turn = 142 * (smooth((t - 0.698) / 0.1) - smooth((t - 0.865) / 0.102));
    p.reach(i, [hx, hy, z + 0.234 * i], [-cos(turn), -sin(turn), 0.54 * i]);
  }
  if (over) {
    p.bar([-0.75, 0.143, 0], [0.75, 0.143, 0], 0.143, 1.838);
  }
  if (broad) {
    let u = smooth((t - 0.767) / 0.186);
    for (let i of [-1, 0, 1, 2]) {
      let dx = clamp(0.95 * (i - u), -1.05, 1.05),
        w = 0.586 * clamp(1.47 - Math.abs(dx) * 1.41, 0.0001, 1);
      p.box([dx - 0.21, 0.004, 0], [dx + 0.27, 0.004, 0], 0.008, w, 'rail');
    }
  }
}
function swim(p) {
  p.duration = 2.83;
  p.camera = 18;
  p.elevation = 19;
  p.body([0, 0.774, 0], 90, 29 * p.s);
  p.headTilt = 1;
  for (let i of signs) {
    let t = wrap(p.t + (i < 0 ? 0.5 : 0));
    // Freestyle. The elbow bends during recovery and stays high through the catch.
    let [u, l] = key(t, [
      [0, 90, 90],
      [0.133, 73, 19],
      [0.31, 3, -39],
      [0.49, -65, -86],
      [0.56, -99, -101],
      [0.73, -179, -92],
      [0.848, -234, -285],
      [1, -270, -270],
    ]);
    let e = add(p.shoulder(i), dir(u, 0.32));
    p.arm(i, e, add(e, dir(l, 0.29)));
    let a = sin(1080 * t);
    p.stride(i, -87 + 9 * a, -94 + 14 * sin(1080 * t - 34), -160);
  }
  for (let i of signs) {
    let z = i * 0.62;
    p.rod([-1.156, 0.767, z], [1.279, 0.767, z], 0.01, 'rail');
    for (let j = 0; j < 9; j++) {
      let x = -1.156 + j * 0.285;
      p.rod([x, 0.767, z], [x + 0.117, 0.767, z], 0.018, j % 2 ? 'blue' : 'rail');
    }
  }
}
function winter(p) {
  const board = p.id === 373,
    skate = p.id === 365;
  p.camera = board ? 55 : skate ? 48 : 29;
  p.duration = skate ? 2.9 : 4;
  let s = p.s;
  let lean = board ? 11 : skate ? 27 : 23;
  p.body(
    [-0.096, 0.858 + 0.063 * s * s, (board ? 0.113 : 0.219) * s],
    lean,
    board ? 32 + 14 * s : 12 * s,
    board ? 5 * s : 7 * s,
  );
  p.headTilt = -lean * 0.8;
  p.ball(add(p.c, mul(p.up, 0.263), mul(p.front, 0.015)), 0.101, 'pad');
  for (let i of signs) {
    let push = Math.max(0, -s * i),
      lift = skate ? 0.137 * Math.max(0, -cos(360 * p.t) * i) ** 2 : 0;
    let foot = p.plant(
      i,
      [
        skate ? -0.255 * push : board ? 0.06 * s : 0.082 * s * i,
        0.131 + lift,
        (board ? 0.272 : skate ? 0.159 + 0.21 * push : 0.2) * i,
      ],
      [1, 0.13, 0.145 * i],
    );
    let arm = skate ? 23 * s * i : board ? 8 * s * i + 58 : 11 + 14 * s * i;
    let hand = p.limb(i, arm, arm + 35, board ? 76 : skate ? 47 : 18);
    if (skate) {
      let bottom = add(foot, [0, -0.105, 0]);
      p.rod(add(bottom, [-0.084, 0, 0]), add(bottom, [0.195, 0, 0]), 0.016, 'steel');
      for (let k = 0; k < 4; k++)
        p.rod(
          add(bottom, [-0.049 + 0.066 * k, 0, -0.012]),
          add(bottom, [-0.049 + 0.066 * k, 0, 0.012]),
          0.025,
          'dark',
        );
      p.ball(p.knee(i), 0.076, 'pad');
      p.ball(hand, 0.056, 'pad');
    } else if (!board) {
      let o = add(foot, [0, -0.112, 0]);
      let a = add(o, [-0.646, 0, 0]),
        b = add(o, [0.761, 0, 0]);
      p.box(a, b, 0.035, 0.096, 'blue');
      p.box(b, add(b, [0.122, 0.062, 0]), 0.031, 0.096, 'blue');
      let tip = add(hand, [-0.56, -hand[1] + 0.031, 0]);
      p.rod(hand, tip, 0.015, 'steel');
      p.ball(tip, 0.026);
    }
  }
  if (board) {
    let o = [0.054 + 0.06 * s, 0.023, 0];
    for (let j = -3; j <= 3; j++) {
      p.box(add(o, [-0.142, 0, j * 0.198]), add(o, [0.142, 0, j * 0.198]), 0.043, 0.202, 'blue');
    }
    for (let i of signs)
      p.rod(add(o, [0, -0.02, 0.68 * i]), add(o, [0, 0.024, 0.68 * i]), 0.133, 'blue');
  }
}
module.exports = (p) => {
  switch (p.id) {
    case 5:
    case 84:
    case 283:
    case 377:
      return bike(p);
    case 111:
      return elliptical(p);
    case 307:
    case 366:
      return machine(p);
    case 14:
    case 155:
    case 181:
      return ropes(p);
    case 40:
      return boxing(p);
    case 114:
    case 153:
    case 154:
    case 156:
    case 308:
    case 370:
    case 371:
    case 380:
    case 405:
    case 419:
    case 439:
    case 445:
      return gait(p);
    case 4:
    case 389:
    case 390:
      return steps(p);
    case 77:
      return climb(p);
    case 121:
    case 183:
    case 184:
    case 185:
      return jumps(p);
    case 38:
    case 209:
      return boxJump(p);
    case 43:
    case 44:
    case 45:
      return burpee(p);
    case 412:
      return swim(p);
    case 365:
    case 367:
    case 373:
      return winter(p);
    default:
      throw Error('Unknown cardio movement ' + p.id);
  }
};
