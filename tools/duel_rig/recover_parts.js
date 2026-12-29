// Recovers the named body parts of every miniature.
//
// The miniatures are exported as one joined mesh, but the scripts in tools/baku still name every piece
// ("rv_blade", "rv_uarm_r", ...). This runs those scripts against a tiny stand-in for Blender that only
// records names, materials and vertex positions, and writes them to a JSON file for build_duel_rigs.py.
//
//   node tools/duel_rig/recover_parts.js <output.json> [mini_key ...]
'use strict';
const fs = require('fs');
const path = require('path');

const BAKU_DIR = path.join(__dirname, '..', 'baku');

// ---- mathutils stand-in ----
class Vec {
  constructor(v) { const a = v && v.x !== undefined ? [v.x, v.y, v.z] : (v || [0, 0, 0]); this.x = a[0]; this.y = a[1]; this.z = a[2] ?? 0; }
  get length() { return Math.hypot(this.x, this.y, this.z); }
  add(o) { o = new Vec(o); return new Vec([this.x + o.x, this.y + o.y, this.z + o.z]); }
  sub(o) { o = new Vec(o); return new Vec([this.x - o.x, this.y - o.y, this.z - o.z]); }
  mul(s) { return new Vec([this.x * s, this.y * s, this.z * s]); }
  div(s) { return this.mul(1 / s); }
  negated() { return this.mul(-1); }
  dot(o) { o = new Vec(o); return this.x * o.x + this.y * o.y + this.z * o.z; }
  cross(o) { o = new Vec(o); return new Vec([this.y * o.z - this.z * o.y, this.z * o.x - this.x * o.z, this.x * o.y - this.y * o.x]); }
  normalized() { const l = this.length; return l > 1e-12 ? this.div(l) : new Vec(this); }
  normalize() { const n = this.normalized(); this.x = n.x; this.y = n.y; this.z = n.z; return this; }
  lerp(o, t) { return this.add(new Vec(o).sub(this).mul(t)); }
  copy() { return new Vec(this); }
  to_track_quat() {
    const ez = this.normalized();
    let ey = new Vec([0, 0, 1]).sub(ez.mul(ez.z));
    if (ey.length < 1e-5) ey = new Vec([0, 1, 0]);
    ey.normalize();
    const ex = ey.cross(ez);
    const m = new Mat([[ex.x, ey.x, ez.x, 0], [ex.y, ey.y, ez.y, 0], [ex.z, ey.z, ez.z, 0], [0, 0, 0, 1]]);
    return { to_matrix: () => m, to_euler: () => ({ to_matrix: () => m }) };
  }
  [Symbol.iterator]() { return [this.x, this.y, this.z][Symbol.iterator](); }
}
for (const [i, k] of ['x', 'y', 'z'].entries()) Object.defineProperty(Vec.prototype, i, { get() { return this[k]; }, set(v) { this[k] = v; } });
class Mat {
  constructor(r) {
    this.m = [0, 1, 2, 3].map((i) => [0, 1, 2, 3].map((j) => (r && r[i] && r[i][j] !== undefined ? r[i][j] : (i === j ? 1 : 0))));
  }
  matmul(o) {
    if (o instanceof Vec || Array.isArray(o)) {
      const v = new Vec(o), m = this.m;
      return new Vec([0, 1, 2].map((i) => m[i][0] * v.x + m[i][1] * v.y + m[i][2] * v.z + m[i][3]));
    }
    return new Mat([0, 1, 2, 3].map((i) => [0, 1, 2, 3].map((j) => [0, 1, 2, 3].reduce((s, k) => s + this.m[i][k] * o.m[k][j], 0))));
  }
  mul(o) { return this.matmul(o); }
  to_matrix() { return this; }
  to_4x4() { return this; }
  to_3x3() { return new Mat(this.m.slice(0, 3).map((r) => r.slice(0, 3))); }
  to_euler() { return this; }
  copy() { return new Mat(this.m); }
}
function euler(e) {
  const [x, y, z] = [e[0] || 0, e[1] || 0, e[2] || 0];
  const rx = new Mat([[1, 0, 0], [0, Math.cos(x), -Math.sin(x)], [0, Math.sin(x), Math.cos(x)]]);
  const ry = new Mat([[Math.cos(y), 0, Math.sin(y)], [0, 1, 0], [-Math.sin(y), 0, Math.cos(y)]]);
  const rz = new Mat([[Math.cos(z), -Math.sin(z), 0], [Math.sin(z), Math.cos(z), 0], [0, 0, 1]]);
  return rz.matmul(ry).matmul(rx);
}
const callable = (fn, extra) => Object.assign(fn, extra || {});
const Vector = callable(function (v) { return new Vec(v); });
const Euler = callable(function (e) { return euler(e || [0, 0, 0]); });
const Matrix = callable(function (r) { return new Mat(r); }, {
  Translation: (v) => { const t = new Vec(v); return new Mat([[1, 0, 0, t.x], [0, 1, 0, t.y], [0, 0, 1, t.z]]); },
  Diagonal: (d) => { const a = Array.from(d); return new Mat([[a[0]], [0, a[1]], [0, 0, a[2]]].map((r) => r.concat([0, 0, 0]).slice(0, 4))); },
  Identity: () => new Mat(),
  Rotation: (a, _n, axis) => euler(axis === 'X' ? [a, 0, 0] : axis === 'Y' ? [0, a, 0] : [0, 0, a]),
  Scale: (s) => new Mat([[s], [0, s], [0, 0, s]]),
});

// ---- bpy stand-in ----
let objects = [];
let active = null;
const anything = new Proxy(function () {}, {
  get: (_t, k) => (k === Symbol.iterator ? [][Symbol.iterator] : k === 'then' ? undefined : k === Symbol.toPrimitive ? () => 0 : anything),
  set: () => true, apply: () => anything, construct: () => anything,
});
class Mesh {
  constructor(name) { this.name = name; this.vertices = []; this.polygons = []; this.loops = []; this.loop_triangles = []; this.materials = Object.assign([], { append(m) { this.push(m); } }); this.users = 1; }
  from_pydata(v, _e, f) {
    this.vertices = v.map((p, i) => ({ co: new Vec(p), index: i }));
    this.loops = [];
    this.polygons = (f || []).map((idx) => {
      const poly = { loop_start: this.loops.length, loop_total: idx.length, vertices: idx, material_index: 0 };
      for (const i of idx) this.loops.push({ vertex_index: i });
      return poly;
    });
  }
  transform(M) { for (const v of this.vertices) v.co = M.matmul(v.co); }
  update() {} validate() {} shade_smooth() {} shade_flat() {} flip_normals() {} calc_loop_triangles() {}
}
function newObject(name, data) {
  const ob = {
    name, data, location: new Vec(), scale: new Vec([1, 1, 1]), matrix_world: new Mat(), users: 1,
    modifiers: { new: () => ({}), clear() {}, remove() {} }, select_set() {}, evaluated_get() { return ob; },
  };
  objects.push(ob);
  active = ob;
  return ob;
}
function primitive(pts, args) {
  const me = new Mesh('prim');
  me.from_pydata(pts);
  const ob = newObject('prim', me);
  if (args.location || args.rotation) me.transform(Matrix.Translation(args.location || [0, 0, 0]).matmul(Euler(args.rotation || [0, 0, 0])));
  return ob;
}
const list = (get, remove) => new Proxy({}, {
  get(_t, k) {
    if (k === Symbol.iterator) return () => get()[Symbol.iterator]();
    if (k === 'length') return get().length;
    if (k === 'remove') return remove;
    if (k === 'get') return (n) => get().find((o) => o.name === n) || null;
    return typeof k === 'string' && /^\d+$/.test(k) ? get()[+k] : undefined;
  },
});
const objList = list(() => objects, (o) => { objects = objects.filter((p) => p !== o); });
const D = {
  objects: new Proxy(objList, { get: (t, k) => (k === 'new' ? newObject : t[k]) }),
  meshes: new Proxy(list(() => [], () => {}), { get: (t, k) => (k === 'new' ? (n) => new Mesh(n) : k === 'new_from_object' ? (o) => o.data : t[k]) }),
  materials: { new: (name) => { const m = { name, users: 0, node_tree: anything }; return m; }, remove() {}, get: () => null, [Symbol.iterator]: () => [][Symbol.iterator]() },
};
const C = { get active_object() { return active; }, scene: anything, collection: anything, view_layer: anything, evaluated_depsgraph_get: () => anything };
// Same corner points as Blender's icosphere.
const [IA, IB, IC, IZ] = [0.7236, 0.52572, 0.85064, 0.447215];
const ICO = [[0, 0, -1], [IA, -IB, -IZ], [-0.276385, -IC, -IZ], [-0.894425, 0, -IZ], [-0.276385, IC, -IZ], [IA, IB, -IZ],
  [0.276385, -IC, IZ], [-IA, -IB, IZ], [-IA, IB, IZ], [0.276385, IC, IZ], [0.894425, 0, IZ], [0, 0, 1]];
function icosphere(a) {
  const pts = ICO.map((p) => p.slice());
  if ((a.subdivisions ?? 2) > 1) {
    for (let i = 0; i < 12; i++) for (let j = i + 1; j < 12; j++) {
      if (Math.hypot(...ICO[i].map((c, k) => c - ICO[j][k])) > 1.1) continue;
      const m = ICO[i].map((c, k) => c + ICO[j][k]), l = Math.hypot(...m);
      pts.push(m.map((c) => c / l));
    }
  }
  return pts.map((p) => p.map((c) => c * (a.radius ?? 1)));
}
const bpyOps = {
  mesh: {
    primitive_cube_add: (a) => { const h = (a.size ?? 2) / 2, p = []; for (const x of [-h, h]) for (const y of [-h, h]) for (const z of [-h, h]) p.push([x, y, z]); primitive(p, a); },
    primitive_cone_add: (a) => {
      const p = [], n = a.vertices || 32, h = (a.depth ?? 2) / 2;
      for (let i = 0; i < n; i++) { const t = (2 * Math.PI * i) / n; for (const [r, z] of [[a.radius1 ?? 1, -h], [a.radius2 ?? 0, h]]) p.push([Math.sin(t) * r, Math.cos(t) * r, z]); }
      primitive(p, a);
    },
    primitive_cylinder_add: (a) => bpyOps.mesh.primitive_cone_add({ ...a, radius1: a.radius ?? 1, radius2: a.radius ?? 1 }),
    primitive_ico_sphere_add: (a) => primitive(icosphere(a), a),
    primitive_uv_sphere_add: (a) => primitive(icosphere(a), a),
    primitive_plane_add: (a) => primitive([[0, 0, 0]], a),
  },
  object: anything,
};
globalThis.bpy = { data: D, context: C, ops: bpyOps };
globalThis.D = D;
globalThis.C = C;
globalThis.ba = anything;

const AsyncFunction = (async () => {}).constructor;
async function runScript(file) {
  let src = fs.readFileSync(path.join(BAKU_DIR, file), 'utf8').replace(/\r\n/g, '\n').replace(/^import .*$/gm, '');
  // Only the helpers and the model builders are needed, not the studio, export and render steps.
  const cut = src.search(/^(if \([^)]*\) )?await buildStage\(\)/m);
  if (cut > 0) src = src.slice(0, cut);
  const keyOf = {};
  for (const m of src.matchAll(/key: '(?:mini_)?([a-z_0-9]+)'[^}\n]*?fn: (build[A-Za-z0-9]+)/g)) keyOf[m[2]] = m[1];
  const names = Object.keys(keyOf).length ? Object.keys(keyOf) : [...src.matchAll(/^function (build[A-Z][A-Za-z0-9]*)\(/gm)].map((m) => m[1]).filter((n) => !/Stage/.test(n));
  const fns = await new AsyncFunction('Matrix', 'Euler', 'Vector', `${src}\nreturn {${names.join(', ')}};`)(Matrix, Euler, Vector);
  const out = {};
  for (const n of names) {
    objects = [];
    await fns[n]();
    const key = keyOf[n] || n.replace(/^build/, '').replace(/([a-z])([A-Z])/g, '$1_$2').toLowerCase();
    out[key] = objects.filter((o) => o.data && o.data.materials.length).map((o) => ({
      name: o.name.replace(/\.\d+$/, ''),
      mats: o.data.materials.map((m) => m.name),
      // Blender is Z up and faces -Y; the exported model is Y up and faces +Z.
      pts: o.data.vertices.map((v) => { const p = o.matrix_world.matmul(v.co); return [p.x, p.z, -p.y].map((c) => +c.toFixed(4)); }),
    }));
  }
  return out;
}

const [outFile, ...only] = process.argv.slice(2);
if (!outFile) { console.error('usage: node recover_parts.js <output.json> [mini_key ...]'); process.exit(2); }
(async () => {
const all = {};
for (const f of fs.readdirSync(BAKU_DIR).filter((n) => /^iterate_.*\.js$/.test(n)).sort()) {
  try {
    const got = await runScript(f);
    for (const [k, parts] of Object.entries(got)) if (!only.length || only.includes(k)) all[k] = parts;
  } catch (e) { console.error(`${f}: ${e.stack.split('\n').slice(0, 3).join(' | ')}`); process.exitCode = 1; }
}
fs.writeFileSync(outFile, JSON.stringify(all));
console.log(`${Object.keys(all).length} miniatures: ${Object.entries(all).map(([k, v]) => `${k}(${v.length})`).join(' ')}`);
})();
