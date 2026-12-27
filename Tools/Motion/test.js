// Check the articulated model independently of the renderer and media player.
const assert = require('node:assert/strict');
const { Pose, sub, len, rows } = require('./rig');
const groups = require('./assignment.json');
const subset = process.argv.slice(2);
let count = 0;
for (let n = 1; n <= rows.length; n++) {
  const group = groups[n];
  if (subset.length && !subset.includes(group)) continue;
  const animate = require('./' + group);
  const poses = new Set();
  let first, props;
  const name = n + ' ' + rows[n - 1].name;
  for (let f = 0; f <= 80; f++) {
    const p = new Pose(n, f / 80);
    animate(p);
    const points = [p.h, p.c];
    for (const i of [-1, 1]) {
      points.push(p.shoulder(i), p.elbow(i), p.hand(i), p.hip(i), p.knee(i), p.ankle(i));
      const segment = (a, b, d, tolerance = 0.08) =>
        assert(Math.abs(len(sub(a, b)) - d) <= tolerance, name + ' segment at ' + f);
      segment(p.knee(i), p.hip(i), 0.46, 0.085);
      segment(p.ankle(i), p.knee(i), 0.45, 0.085);
      segment(p.hand(i), p.elbow(i), 0.29);
      segment(p.shoulder(i), p.elbow(i), 0.32);
    }
    first ??= points;
    props ??= p.props.length;
    assert.equal(p.props.length, props, name + ' equipment');
    poses.add(JSON.stringify([p.j, p.headTilt, p.props]));
    if (f === 80)
      for (let k = 0; k < first.length; k++)
        assert(len(sub(first[k], points[k])) < 0.01, name + ' loop');
  }
  assert(poses.size > 2, name + ' motion');
  count++;
}
assert(count > 0);
console.log(count + ' articulated movements checked at 81 poses each');
