const { iconTime, iconTone, iconFrame } = require('./icons');
const { Pose, add, sub, mul, mix, dot, cos, sin, unit, len, rows } = require('./rig');
const render = require('./model'),
  fs = require('fs'),
  { spawnSync } = require('child_process');
const groups = require('./assignment.json');
function motion(id) {
  let g = groups[id];
  return require('./' + g);
}
function draw(id, preview = 0) {
  const fn = motion(id);
  let first = new Pose(id, 0);
  fn(first);
  let rate = 24;
  let thumb = process.env.ICON === '1';
  let n = thumb ? 1 : preview || Math.round(first.duration * rate);
  const frames = [],
    bounds = [1000, 1000, -1000, -1000];
  for (let f = 0; f < n; f++) {
    let t = thumb
      ? iconTime(id, Math.round(first.duration * rate))
      : preview === 2
        ? f * 0.5
        : preview === 3
          ? f * 0.25
          : f / n;
    let p = new Pose(id, t);
    fn(p);
    let angle = p.camera,
      beta = p.elevation;
    const cx = [cos(angle), 0, -sin(angle)],
      cy = [sin(angle) * sin(beta), -cos(beta), cos(angle) * sin(beta)],
      cz = [sin(angle) * cos(beta), sin(beta), cos(angle) * cos(beta)];
    const proj = (v) => [dot(v, cx), dot(v, cy), dot(v, cz)];
    let data = render(p);
    const shadow = (x, y, z, r, d, c) => [3, c, [x, y, z], [r, 0, 0], [0, 0.008, 0], [0, 0, d]];
    data.unshift(shadow(p.h[0], 0, p.h[2], 0.72, 0.55, 23));
    for (let i of [-1, 1]) {
      for (let a of [p.ankle(i), p.hand(i), p.knee(i), p.shoulder(i)]) {
        if (a[1] < 0.34)
          data.unshift(shadow(a[0] + 0.035, 0, a[2], 0.31, 0.14, Math.max(4, 72 - 220 * a[1])));
      }
    }
    const parts = [];
    for (let [kind, c, center, a, b, d] of data) {
      let P = proj(center),
        A = proj(a),
        B = proj(b),
        D = proj(d);
      if (![kind, c, ...P, ...A, ...B, ...D].every(Number.isFinite))
        throw Error('Invalid ' + id + ' ' + t + ' ' + JSON.stringify([kind, c, center, a, b, d]));
      if (kind !== 3)
        for (let k = 0; k < 2; k++) {
          let r =
            kind === 0
              ? Math.sqrt(A[k] ** 2 + B[k] ** 2 + D[k] ** 2)
              : kind === 1
                ? Math.sqrt(A[k] ** 2 + B[k] ** 2) + Math.abs(D[k])
                : Math.abs(A[k]) + Math.abs(B[k]) + Math.abs(D[k]);
          bounds[k] = Math.min(bounds[k], P[k] - r);
          bounds[k + 2] = Math.max(bounds[k + 2], P[k] + r);
        }
      parts.push([kind, thumb && kind !== 3 ? iconTone(c) : c, P, A, B, D]);
    }
    frames.push(parts);
  }
  let width = thumb ? 160 : Number(process.env.W || 640),
    height = thumb ? 160 : Number(process.env.H || 416),
    aa = Number(process.env.AA || 2);
  let scale = 0.876 * aa * Math.min(width / (bounds[2] - bounds[0]), height / (bounds[3] - bounds[1]));
  let offset = [
    (width * aa - scale * (bounds[2] + bounds[0])) / 2,
    (height * aa - scale * (bounds[3] + bounds[1])) / 2,
    0,
  ];
  if (thumb) ({ scale, offset } = iconFrame(frames[0], bounds, width * aa));
  let packed = [Buffer.from(Int32Array.of(n, width, height, aa).buffer)];
  for (let frame of frames) {
    let buf = new Float32Array(frame.length * 14);
    let k = 0;
    for (let [kind, c, P, A, B, D] of frame) {
      buf[k++] = kind;
      buf[k++] = c;
      for (let a of [P, A, B, D])
        for (let j = 0; j < 3; j++) buf[k++] = a[j] * scale + (a === P ? offset[j] : 0);
    }
    packed.push(Buffer.from(Int32Array.of(frame.length).buffer), Buffer.from(buf.buffer));
  }
  let raw = spawnSync('./draw', { input: Buffer.concat(packed), maxBuffer: n * width * height * 4 });
  if (raw.status !== 0 || raw.stdout.length !== width * height * 3 * n)
    throw Error('render failure ' + id + ' ' + raw.stderr);
  let key = rows[id - 1].id;
  function enc(args, input) {
    let r = spawnSync(
      'ffmpeg',
      [
        '-v',
        'error',
        '-y',
        '-filter_threads',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgb24',
        '-s',
        width + 'x' + height,
        '-framerate',
        String(rate),
        '-i',
        '-',
        '-threads',
        '1',
        ...args,
      ],
      { input },
    );
    if (r.status !== 0) throw Error(id + ' ffmpeg ' + r.stderr);
  }
  if (thumb) {
    enc(['-frames:v', '1', 'Art/' + key + '.png'], raw.stdout);
  } else if (preview) {
    enc(
      ['-vf', 'tile=' + n + 'x1', '-frames:v', '1', '-q:v', '2', 'previews/' + id + '.jpg'],
      raw.stdout,
    );
  } else {
    enc(
      [
        '-an',
        '-c:v',
        'libx264',
        '-preset',
        'veryfast',
        '-threads',
        '1',
        '-crf',
        '19',
        '-pix_fmt',
        'yuv420p',
        '-movflags',
        '+faststart',
        'Studio/' + key + '.mp4',
      ],
      raw.stdout,
    );
    let result = spawnSync('ffmpeg', [
      '-loglevel',
      'error',
      '-y',
      '-threads',
      '1',
      '-i',
      'Studio/' + key + '.mp4',
      '-filter_threads',
      '1',
      '-frames:v',
      '1',
      '-q:v',
      '2',
      'Studio/' + key + '.jpg',
    ]);
    if (result.status !== 0) throw Error(id + ' cover ' + result.stderr);
  }
  console.log(id, key, n, Math.round(scale / aa));
}
for (let directory of ['Studio', 'Art', 'previews']) fs.mkdirSync(directory, { recursive: true });
for (let id of process.argv.slice(2)) {
  if (!Number.isInteger(+id) || +id < 1 || +id > rows.length)
    throw Error('Unknown movement number ' + id);
  draw(Number(id), Number(process.env.P || 0));
}
