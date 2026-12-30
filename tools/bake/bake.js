// Makes datafiles/run.motion from the 100STYLE recordings, with the extension's own GML (in Node, no GameMaker needed).
//     node tools/bake/bake.js <folder with the .bvh files>
// Download 100STYLE.zip from https://zenodo.org/records/8127870 (Ian Mason, CC BY 4.0) and unpack the folders Neutral and Rushed.
// The parts that are taken are those of the data set's own Frame_Cuts.csv.
const path = require('path'), fs = require('fs'), root = path.join(__dirname, '..', '..', 'source', 'GMMotionMatching_gml');
require('./gml.js').load(path.join(root, 'scripts', 'GMMotionMatching', 'GMMotionMatching.gml'));
const parts = [['Neutral_ID', 655, 1555], ['Neutral_FW', 327, 7445], ['Neutral_TR1', 304, 6775], ['Rushed_FR', 399, 2724], ['Rushed_FW', 489, 3514], ['Rushed_ID', 917, 1413], ['Rushed_SR', 329, 1673]];
const files = fs.readdirSync(process.argv[2], { recursive: true }).map(String), clips = parts.map(([name, a, b]) => {
    const f = files.find(x => x.endsWith(name + '.bvh')); if (!f) throw new Error('no ' + name + '.bvh');
    const c = motion_bvh_load(path.join(process.argv[2], f)); if (!c) throw new Error(motion_last_error());
    const k = c.cut(a, b); k.name = name;
    // in the recordings the head hangs by 25 degrees, standing too: it is raised, by the neck and by itself
    for (const [bone, up] of [['Neck', 10], ['Head', 16]]) {
        const at = k.bones.findIndex(x => x.name == bone) * 4 + 3, q = [Math.sin(up * Math.PI / 360), 0, 0, Math.cos(up * Math.PI / 360)];
        k.frames = k.frames.map(f => { const g = f.slice(), r = __motion_mul(q, f.slice(at, at + 4)); for (let i = 0; i < 4; i++) g[at + i] = r[i]; return g; });
    }
    return k;
});
const d = motion_database_build(clips, { info: 'Motion: 100STYLE data set by Ian Mason, Sebastian Starke and Taku Komura, CC BY 4.0, https://zenodo.org/records/8127870; cut, 30 frames a second, head raised' });
if (!d) throw new Error(motion_last_error());
motion_database_save(d, path.join(root, 'datafiles', 'run.motion')); console.log(d.count, 'frames');
