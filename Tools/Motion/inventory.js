const fs = require('fs'),
  { createHash } = require('crypto'),
  { rows, Pose } = require('./rig');
const map = require('./assignment.json');
const canonical = new Map(require('../../Resources/catalog.json').map((r) => [r.id, r]));
function hash(path) {
  return createHash('sha256').update(fs.readFileSync(path)).digest('hex');
}
const index = rows.map((row, j) => {
  let original = canonical.get(row.id) || row;
  let p = new Pose(j + 1, 0);
  require('./' + map[p.id])(p);
  let frames = Math.round(p.duration * 24);
  let file = 'Studio/' + row.id;
  return {
    id: row.id,
    name: original.name,
    title: row.name,
    equipment: row.equipment,
    metric: row.metric,
    author: 'N3mo Studio',
    kind: 'illustration',
    duration: frames / 24,
    frames,
    rate: 24,
    width: 640,
    height: 416,
    frame: 0,
    videoSHA256: hash(file + '.mp4'),
    posterSHA256: hash(file + '.jpg'),
  };
});
for (let k of ['videoSHA256', 'posterSHA256']) {
  const seen = new Map();
  for (let [i, r] of index.entries()) {
    if (seen.has(r[k])) console.log('DUPLICATE', k, seen.get(r[k]), i + 1, r.title);
    seen.set(r[k], i + 1);
  }
}
fs.writeFileSync('Studio/index.json', JSON.stringify(index, null, 2) + '\n');
fs.writeFileSync(
  'Studio/CREDITS.txt',
  'Setline exercise illustrations\n\nOriginal procedural motion, models and rendering by N3mo Studio.\nEach poster shows the first frame of the corresponding animation.\n',
);
