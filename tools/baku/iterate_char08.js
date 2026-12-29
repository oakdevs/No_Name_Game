// Baku Psychoscript (iterate wave 2, group char08): upgrades 2 Frostspire
// miniatures — eira (Frostspire lead shield-maiden) and ice_king (boss) —
// to a more detailed, readable and unique level (single joined multi-material
// GLB each, <=2800 tris, <=7 materials), then renders a 4-angle QA sheet per
// key to /tmp/baku_qa/iterate_<key>.png.
//
// Run (inside the machine-wide slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char08"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char08.js
//   '
//
// Outputs (owned):
//   assets/models/units/mini_eira.glb       (frost_warden, 0.92-1.08)
//   assets/models/units/mini_ice_king.glb   (frost_monarch boss, 1.10-1.22)
//   /tmp/baku_qa/iterate_eira.png
//   /tmp/baku_qa/iterate_ice_king.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let heroMats = [];
let parts = [];
let tiers = [];
let TRIM_LIMIT = 2796;
let dropped = [];

function clearAll() {
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    try { D.objects.remove(objs[i], { do_unlink: true }); } catch (e) {}
  }
  const groups = ['meshes', 'materials', 'lights', 'cameras', 'curves', 'worlds'];
  for (let g = 0; g < groups.length; g++) {
    const coll = D[groups[g]];
    if (!coll) continue;
    const arr = Array.from(coll);
    for (let i = 0; i < arr.length; i++) {
      try { coll.remove(arr[i]); } catch (e) {}
    }
  }
}

function cleanupMini() {
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    const o = objs[i];
    if (STAGE_NAMES.indexOf(o.name) === -1) {
      try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
    }
  }
  const meshes = Array.from(D.meshes);
  for (let i = 0; i < meshes.length; i++) {
    if (meshes[i].users === 0) {
      try { D.meshes.remove(meshes[i]); } catch (e) {}
    }
  }
  for (let i = 0; i < heroMats.length; i++) {
    try { D.materials.remove(heroMats[i]); } catch (e) {}
  }
  heroMats = [];
  parts = [];
  tiers = [];
  dropped = [];
}

function lin(hex) {
  const h = hex.replace('#', '');
  const out = [];
  for (let i = 0; i < 3; i++) {
    const c = parseInt(h.slice(i * 2, i * 2 + 2), 16) / 255;
    out.push(c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
  }
  return out;
}

function makeMat(name, hex, rough, metal, emitHex, emitStrength) {
  const m = D.materials.new(name);
  m.use_nodes = true;
  const bs = m.node_tree.nodes.get('Principled BSDF');
  bs.inputs.get('Base Color').default_value = [...lin(hex), 1];
  bs.inputs.get('Roughness').default_value = rough;
  bs.inputs.get('Metallic').default_value = metal ?? 0;
  if (emitHex) {
    bs.inputs.get('Emission Color').default_value = [...lin(emitHex), 1];
    bs.inputs.get('Emission Strength').default_value = emitStrength;
  }
  m.diffuse_color = [...lin(hex), 1];
  heroMats.push(m);
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers: every part is baked into world space with an identity
// object transform so joining into the root mesh stays clean.
// ---------------------------------------------------------------------------

function TRS(loc, rot, scale) {
  const T = Matrix.Translation(Vector(loc || [0, 0, 0]));
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sx = scale ? scale[0] : 1, sy = scale ? scale[1] : 1, sz = scale ? scale[2] : 1;
  const S = Matrix.Diagonal([sx, sy, sz, 1]);
  return T.matmul(R).matmul(S);
}

function frameMatrix(origin, zAxis, xHint) {
  const ez = new Vector(zAxis).normalized();
  let xh = new Vector(xHint || [1, 0, 0]);
  let ey = ez.cross(xh);
  if (ey.length < 1e-4) {
    xh = new Vector([0, 1, 0]);
    ey = ez.cross(xh);
  }
  ey.normalize();
  const ex = ey.cross(ez).normalized();
  return Matrix([
    [ex.x, ey.x, ez.x, origin[0]],
    [ex.y, ey.y, ez.y, origin[1]],
    [ex.z, ey.z, ez.z, origin[2]],
    [0, 0, 0, 1],
  ]);
}

function tf(M, a, b, c) {
  const p = (b === undefined && Array.isArray(a)) ? a : [a, b, c];
  const v = M.matmul(new Vector(p));
  return [v.x, v.y, v.z];
}

function ensureOutward(me) {
  let vol = 0;
  const np = me.polygons.length;
  for (let i = 0; i < np; i++) {
    const p = me.polygons[i];
    const idx = [];
    for (let k = 0; k < p.loop_total; k++) idx.push(me.loops[p.loop_start + k].vertex_index);
    const v0 = me.vertices[idx[0]].co;
    for (let k = 1; k + 1 < idx.length; k++) {
      const v1 = me.vertices[idx[k]].co;
      const v2 = me.vertices[idx[k + 1]].co;
      vol += v0.x * (v1.y * v2.z - v1.z * v2.y) +
        v0.y * (v1.z * v2.x - v1.x * v2.z) +
        v0.z * (v1.x * v2.y - v1.y * v2.x);
    }
  }
  if (vol < 0) {
    try { me.flip_normals(); } catch (e) {}
  }
}

function bevelize(ob, bevel) {
  if (!bevel || bevel <= 0) return;
  const mod = ob.modifiers.new({ name: 'Bevel', type: 'BEVEL' });
  mod.width = bevel;
  mod.segments = 1;
  mod.limit_method = 'ANGLE';
  mod.angle_limit = 0.5236;
  const dg = C.evaluated_depsgraph_get();
  dg.update();
  const baked = D.meshes.new_from_object(ob.evaluated_get(dg));
  ob.modifiers.clear();
  ob.data = baked;
  ob.data.update();
}

function register(ob, mat, name, smooth) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  parts.push(ob);
  tiers.push(0);
  return ob;
}

// Marks every part created inside fn() as optional at the given trim tier.
// Higher tier = dropped first when over the triangle budget (tier 0 = core).
function optWrap(tier, fn) {
  const start = parts.length;
  fn();
  for (let i = start; i < parts.length; i++) tiers[i] = tier;
}

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([size[0], size[1], size[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function boxAt(mat, size, loc, rot, bevel, name) {
  return boxWithM(mat, size, TRS(loc, rot, null), bevel, name);
}

function boxNB(mat, size, loc, rot, name) {
  return boxAt(mat, size, loc, rot, 0, name);
}

function beamNB(mat, p1, p2, w, h, name, xHint) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const mid = a.add(b).div(2);
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], xHint || [1, 0, 0]);
  return boxWithM(mat, [w, h, d.length], M, 0, name);
}

// Tapered cylinder/cone from p1 (radius r1) to p2 (radius r2).
function limb(mat, p1, p2, r1, r2, sides, name, opts) {
  opts = opts || {};
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides || 8,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], opts.xHint || [1, 0, 0]);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, opts.smooth);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, radii);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// rings: [{z, rx, ry, cx?, cy?, twist?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M, caps) {
  const useCaps = caps !== false;
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    const tw = r.twist || 0;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides + tw;
      verts.push([(r.cx || 0) + Math.cos(a) * r.rx, (r.cy || 0) + Math.sin(a) * r.ry, r.z]);
    }
    ringIdx.push(start);
  }
  const faces = [];
  for (let i = 0; i < rings.length - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  if (useCaps) {
    const r0 = rings[0];
    const c0 = verts.length;
    verts.push([r0.cx || 0, r0.cy || 0, r0.z]);
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([ringIdx[0] + s2, ringIdx[0] + s, c0]);
    }
    const rN = rings[rings.length - 1];
    const A = ringIdx[rings.length - 1];
    const cN = verts.length;
    verts.push([rN.cx || 0, rN.cy || 0, rN.z]);
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, cN]);
    }
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  return register(ob, mat, name, smooth);
}

function ringLoft(mat, rings, sides, smooth, name, cx, cy) {
  const rr = rings.map((r) => ({
    z: r.z, rx: r.rx, ry: r.ry ?? r.rx,
    cx: (r.cx ?? 0) + (cx || 0), cy: (r.cy ?? 0) + (cy || 0), twist: r.twist,
  }));
  return ringLoftWithM(mat, rr, sides, smooth, name, null, true);
}

// Extrude 2D polygon in local XZ plane (CCW viewed from -Y) along local Y.
function extrudePoly(mat, pts, thickness, M, bevel, name, smooth) {
  const n = pts.length;
  const hy = thickness / 2;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([pts[i][0], -hy, pts[i][1]]);
  for (let i = 0; i < n; i++) verts.push([pts[i][0], hy, pts[i][1]]);
  const faces = [];
  const front = [];
  for (let i = 0; i < n; i++) front.push(i);
  faces.push(front);
  const back = [];
  for (let i = n - 1; i >= 0; i--) back.push(n + i);
  faces.push(back);
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    faces.push([i, n + i, n + j, j]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  bevelize(ob, bevel);
  return register(ob, mat, name, smooth);
}

// Diamond cross-section blade along local +Z. stations: [{z, cx?, hw, ht}]
function diamondBlade(mat, stations, M, name, smooth) {
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < stations.length; i++) {
    const st = stations[i];
    const cx = st.cx || 0;
    const base = verts.length;
    verts.push([cx - st.hw, 0, st.z]);
    verts.push([cx, -st.ht, st.z]);
    verts.push([cx + st.hw, 0, st.z]);
    verts.push([cx, st.ht, st.z]);
    ringIdx.push(base);
  }
  const faces = [];
  for (let i = 0; i < stations.length - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  const A0 = ringIdx[0];
  faces.push([A0 + 3, A0 + 2, A0 + 1, A0]);
  const AN = ringIdx[stations.length - 1];
  faces.push([AN, AN + 1, AN + 2, AN + 3]);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  return register(ob, mat, name, smooth);
}

// Tube along a polyline. radii can be number or array.
function tubePolyline(mat, pts, radii, sides, refVec, name, smooth) {
  const verts = [];
  const ringIdx = [];
  const n = pts.length;
  const ref = new Vector(refVec || [0, 1, 0]);
  for (let i = 0; i < n; i++) {
    const p = new Vector(pts[i]);
    const prev = new Vector(pts[Math.max(0, i - 1)]);
    const next = new Vector(pts[Math.min(n - 1, i + 1)]);
    const t = next.sub(prev).normalized();
    let u = t.cross(ref);
    if (u.length < 1e-4) u = t.cross(new Vector([1, 0, 0]));
    u.normalize();
    const v = u.cross(t).normalized();
    const rad = Array.isArray(radii) ? radii[i] : radii;
    const base = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      const q = p.add(u.mul(Math.cos(a) * rad)).add(v.mul(Math.sin(a) * rad));
      verts.push([q.x, q.y, q.z]);
    }
    ringIdx.push(base);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  const A0 = ringIdx[0];
  const cap0 = [];
  for (let s = sides - 1; s >= 0; s--) cap0.push(A0 + s);
  faces.push(cap0);
  const AN = ringIdx[n - 1];
  const capN = [];
  for (let s = 0; s < sides; s++) capN.push(AN + s);
  faces.push(capN);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
}

// Closed ribbon strip. widthDirs: constant [x,y,z] or per-point array.
function ribbon(mat, centers, halfWidths, halfThick, widthDirs, name) {
  const n = centers.length;
  const verts = [];
  for (let i = 0; i < n; i++) {
    const c = new Vector(centers[i]);
    const prev = new Vector(centers[Math.max(0, i - 1)]);
    const next = new Vector(centers[Math.min(n - 1, i + 1)]);
    let t = next.sub(prev);
    if (t.length < 1e-5) t = new Vector([0, 0, 1]);
    t.normalize();
    const wd = Array.isArray(widthDirs[0]) ? widthDirs[i] : widthDirs;
    let w = new Vector(wd);
    w = w.sub(t.mul(w.dot(t)));
    if (w.length < 1e-4) w = t.cross(new Vector([0, 0, 1]));
    if (w.length < 1e-4) w = new Vector([1, 0, 0]);
    w.normalize();
    const nn = t.cross(w).normalized();
    const hw = halfWidths[i];
    const c1 = c.sub(w.mul(hw)).sub(nn.mul(halfThick));
    const c2 = c.add(w.mul(hw)).sub(nn.mul(halfThick));
    const c3 = c.add(w.mul(hw)).add(nn.mul(halfThick));
    const c4 = c.sub(w.mul(hw)).add(nn.mul(halfThick));
    verts.push([c1.x, c1.y, c1.z], [c2.x, c2.y, c2.z], [c3.x, c3.y, c3.z], [c4.x, c4.y, c4.z]);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const A = i * 4, B = (i + 1) * 4;
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const B0 = (n - 1) * 4;
  faces.push([B0, B0 + 1, B0 + 2, B0 + 3]);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, false);
}

// 8-triangle octahedron gem / rune / crystal shard: 12 tris cheaper than ico.
function octa8(mat, radii, loc, rot, name) {
  const v = [
    [radii[0], 0, 0], [-radii[0], 0, 0],
    [0, radii[1], 0], [0, -radii[1], 0],
    [0, 0, radii[2]], [0, 0, -radii[2]],
  ];
  const f = [
    [0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4],
    [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5],
  ];
  const me = D.meshes.new(name);
  me.from_pydata(v, [], f);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  ob.data.transform(TRS(loc, rot, null));
  ob.data.update();
  return register(ob, mat, name, false);
}

// Faceted crystal spike: base ring -> shoulder ring (at shoulderT along axis)
// -> apex. sides=4 costs 14 tris, sides=5 costs 18 tris.
function shard(mat, base, tip, radius, sides, name, opts) {
  opts = opts || {};
  const s = sides || 4;
  const a = new Vector(base), b = new Vector(tip);
  const d = b.sub(a);
  const len = d.length;
  const M = frameMatrix(base, [d.x, d.y, d.z], opts.xHint || [1, 0, 0]);
  const baseR = opts.baseR !== undefined ? opts.baseR : radius * 0.78;
  const shT = opts.shoulderT !== undefined ? opts.shoulderT : 0.30;
  const verts = [];
  const rs = [baseR, radius];
  const zs = [0, shT * len];
  const rz = opts.rotZ || 0;
  for (let k = 0; k < 2; k++) {
    for (let i = 0; i < s; i++) {
      const ang = (2 * Math.PI * i) / s + rz;
      verts.push([Math.cos(ang) * rs[k], Math.sin(ang) * rs[k], zs[k]]);
    }
  }
  const apex = 2 * s;
  verts.push([0, 0, len]);
  const faces = [];
  const cap = [];
  for (let i = s - 1; i >= 0; i--) cap.push(i);
  faces.push(cap);
  for (let i = 0; i < s; i++) {
    const i2 = (i + 1) % s;
    faces.push([i, i2, s + i2, s + i]);
  }
  for (let i = 0; i < s; i++) {
    const i2 = (i + 1) % s;
    faces.push([s + i, s + i2, apex]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, false);
}

// Diamond-oriented plate (rotated 45 deg in its local XZ plane) placed in a
// frame tilted by tiltX around X so it can lie flat on a sloped surface.
function diamondOn(mat, size, center, tiltX, name) {
  const M = TRS(center, [tiltX || 0, 0, 0], null)
    .matmul(TRS([0, 0, 0], [0, Math.PI / 4, 0], null));
  return boxWithM(mat, size, M, 0, name);
}

// Snowflake emblem: bright center gem + 4 (or opts.rays) octa rays lying in
// the local XZ plane of the frame TRS(center, rot).
function snowflake(mat, center, rot, s, opts, name) {
  opts = opts || {};
  const M = TRS(center, rot, null);
  if (opts.center !== false) octa8(mat, [0.62 * s, 0.42 * s, 0.90 * s], tf(M, [0, 0, 0]), rot, name + '_c');
  const dirs = opts.rays || [[0, 1], [0, -1], [1, 0], [-1, 0]];
  for (let i = 0; i < dirs.length; i++) {
    const d = dirs[i];
    const rad = d[0] !== 0
      ? [0.56 * s, 0.30 * s, 0.27 * s]
      : [0.27 * s, 0.30 * s, 0.56 * s];
    octa8(mat, rad, tf(M, [d[0] * 1.32 * s, 0, d[1] * 1.32 * s]), rot, name + '_r' + i);
  }
}

// ---------------------------------------------------------------------------
// Budget trimming
// ---------------------------------------------------------------------------

function partTris(ob) {
  const me = ob.data;
  let n = 0;
  const np = me.polygons.length;
  for (let i = 0; i < np; i++) n += me.polygons[i].loop_total - 2;
  return n;
}

function trimParts(limit) {
  let total = 0;
  const costs = parts.map((ob) => partTris(ob));
  for (let i = 0; i < costs.length; i++) total += costs[i];
  while (total > limit) {
    let best = -1;
    let bestTier = 0;
    let bestCost = -1;
    for (let i = 0; i < parts.length; i++) {
      if (tiers[i] <= 0) continue;
      if (tiers[i] > bestTier || (tiers[i] === bestTier && costs[i] > bestCost)) {
        best = i;
        bestTier = tiers[i];
        bestCost = costs[i];
      }
    }
    if (best < 0) break;
    const ob = parts[best];
    dropped.push({ name: ob.name, tris: costs[best], tier: tiers[best] });
    try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
    parts.splice(best, 1);
    tiers.splice(best, 1);
    costs.splice(best, 1);
    total -= bestCost;
  }
  return total;
}

// ---------------------------------------------------------------------------
// 1. EIRA — Frostspire lead shield-maiden: layered silver/ice-blue frost
//    plate with etched trim, fuller white fur mantle + cape with folds,
//    piping, fur hem and frost-snowflake emblem, braided silver hair with
//    ice circlet diadem, round frost-rune shield with crystal boss, ornate
//    crystalline leaf spear with side barbs + wind ribbons + snow charm.
// ---------------------------------------------------------------------------

function buildEira() {
  const Steel = makeMat('EiraSilverSteel', '#cfdcec', 0.26, 0.85);
  const IceBlue = makeMat('EiraIceBlue', '#5d9cd8', 0.42, 0.22);
  const DeepBlue = makeMat('EiraDeepBlue', '#294c8e', 0.72, 0.0);
  const Fur = makeMat('EiraWhiteFur', '#eef1f2', 0.94, 0.0);
  const Hair = makeMat('EiraSilverHair', '#c4d2e7', 0.40, 0.22);
  const Skin = makeMat('EiraSkin', '#f3c8ae', 0.58, 0.0);
  const IceGlow = makeMat('EiraIceGlow', '#86e0ff', 0.20, 0.0, '#55caff', 2.6);

  // ---- armored legs: beveled boots, silver toe caps, greaves, knee cops ----
  for (const sx of [-1, 1]) {
    boxAt(DeepBlue, [0.128, 0.200, 0.090], [sx * 0.10, -0.030, 0.045], [0, 0, sx * 0.08], 0.022, 'eira_boot');
    boxNB(Steel, [0.110, 0.090, 0.060], [sx * 0.10, -0.122, 0.050], [0, 0, sx * 0.08], 'eira_toecap');
    limb(Steel, [sx * 0.10, -0.012, 0.292], [sx * 0.10, -0.030, 0.078], 0.066, 0.050, 8, 'eira_greave');
    icoAt(Steel, [0.064, 0.060, 0.054], [sx * 0.10, -0.040, 0.290], null, 1, 'eira_knee');
    octa8(IceGlow, [0.020, 0.014, 0.028], [sx * 0.10, -0.094, 0.290], null, 'eira_knee_gem');
    limb(DeepBlue, [sx * 0.088, 0.012, 0.475], [sx * 0.10, -0.008, 0.288], 0.080, 0.062, 6, 'eira_thigh');
  }

  // ---- ice-blue fauld skirt, silver hem trim, hip tassets, snowflake tabard ----
  ringLoft(IceBlue, [
    { z: 0.355, rx: 0.216, ry: 0.168 },
    { z: 0.400, rx: 0.212, ry: 0.163 },
    { z: 0.470, rx: 0.180, ry: 0.140 },
    { z: 0.522, rx: 0.156, ry: 0.122 },
  ], 10, false, 'eira_fauld');
  ringLoft(Steel, [
    { z: 0.340, rx: 0.220, ry: 0.172 },
    { z: 0.366, rx: 0.223, ry: 0.174 },
  ], 8, false, 'eira_fauld_trim');
  for (const sx of [-1, 1]) {
    boxNB(Steel, [0.030, 0.120, 0.135], [sx * 0.208, -0.025, 0.445], [0, sx * 0.20, 0], 'eira_tasset');
    octa8(IceGlow, [0.013, 0.014, 0.024], [sx * 0.233, -0.060, 0.442], null, 'eira_tasset_gem');
  }
  boxAt(DeepBlue, [0.140, 0.030, 0.272], [0, -0.152, 0.336], [-0.12, 0, 0], 0.012, 'eira_tabard');
  const Mtab = TRS([0, -0.152, 0.336], [-0.12, 0, 0], null);
  for (const sx of [-1, 1]) {
    boxWithM(IceBlue, [0.012, 0.016, 0.250], Mtab.matmul(Matrix.Translation(Vector([sx * 0.062, -0.020, 0]))), 0, 'eira_tabard_stripe');
  }
  boxWithM(Fur, [0.146, 0.040, 0.030], Mtab.matmul(Matrix.Translation(Vector([0, -0.004, -0.126]))), 0, 'eira_tabard_hem');
  snowflake(IceGlow, [0, -0.171, 0.310], [-0.12, 0, 0], 0.029, null, 'eira_tabard_flake');

  // ---- silver breastplate with ice-blue enamel panel, V trim, frost emblem ----
  ringLoft(Steel, [
    { z: 0.495, rx: 0.158, ry: 0.122 },
    { z: 0.565, rx: 0.178, ry: 0.133 },
    { z: 0.665, rx: 0.190, ry: 0.136 },
    { z: 0.740, rx: 0.162, ry: 0.114 },
  ], 10, false, 'eira_breastplate');
  boxNB(IceBlue, [0.096, 0.024, 0.150], [0, -0.136, 0.645], [-0.08, 0, 0], 'eira_chest_panel');
  for (const sx of [-1, 1]) {
    beamNB(Steel, [sx * 0.134, -0.092, 0.700], [sx * 0.020, -0.148, 0.606], 0.022, 0.018, 'eira_chest_vtrim');
  }
  snowflake(IceGlow, [0, -0.153, 0.650], [-0.08, 0, 0], 0.025, null, 'eira_chest_flake');
  ringLoft(DeepBlue, [
    { z: 0.500, rx: 0.160, ry: 0.124 },
    { z: 0.545, rx: 0.172, ry: 0.132 },
  ], 8, false, 'eira_sash');
  boxNB(Steel, [0.058, 0.026, 0.058], [0, -0.134, 0.522], [0, Math.PI / 4, 0], 'eira_buckle');
  octa8(IceGlow, [0.018, 0.014, 0.024], [0, -0.150, 0.522], null, 'eira_buckle_gem');

  // ---- fuller white fur mantle: ruff loft + puffs + hanging front tufts ----
  ringLoft(Fur, [
    { z: 0.686, rx: 0.198, ry: 0.148 },
    { z: 0.728, rx: 0.222, ry: 0.166 },
    { z: 0.776, rx: 0.192, ry: 0.146 },
    { z: 0.812, rx: 0.096, ry: 0.084 },
  ], 10, false, 'eira_fur_mantle');
  for (const sx of [-1, 1]) {
    icoAt(Fur, [0.056, 0.050, 0.052], [sx * 0.108, -0.138, 0.716], null, 1, 'eira_mantle_puff_f');
    icoAt(Fur, [0.050, 0.058, 0.052], [sx * 0.205, -0.045, 0.720], null, 1, 'eira_mantle_puff_s');
    icoAt(Fur, [0.058, 0.052, 0.054], [sx * 0.150, 0.080, 0.730], null, 1, 'eira_mantle_puff_b');
    icoAt(Fur, [0.044, 0.038, 0.058], [sx * 0.086, -0.150, 0.676], null, 1, 'eira_mantle_tuft');
  }
  // single silver clasp on the +X tuft (the braid drapes over the -X tuft)
  octa8(Steel, [0.024, 0.018, 0.030], [0.086, -0.176, 0.706], null, 'eira_mantle_clasp');

  // ---- sweeping deep-blue cape: folds, ice-blue edge piping, fur hem puffs ----
  ribbon(DeepBlue, [
    [0.000, 0.108, 0.752],
    [0.010, 0.176, 0.640],
    [0.026, 0.238, 0.500],
    [0.040, 0.284, 0.360],
    [0.058, 0.314, 0.238],
    [0.076, 0.330, 0.150],
  ], [0.158, 0.190, 0.214, 0.234, 0.244, 0.232], 0.012, [1, 0, 0], 'eira_cape');
  for (const sg of [-1, 1]) {
    ribbon(IceBlue, [
      [sg > 0 ? 0.1785 : -0.1621, 0.1759, 0.660],
      [sg > 0 ? 0.2251 : -0.1857, 0.2411, 0.520],
      [sg > 0 ? 0.2494 : -0.1854, 0.2894, 0.380],
      [sg > 0 ? 0.2885 : -0.1693, 0.3275, 0.230],
    ], [0.020, 0.020, 0.020, 0.020], 0.010, [1, 0, 0], 'eira_cape_piping');
  }
  {
    const em = TRS([0.0265, 0.304, 0.470], [0.3175, 0, 0], null);
    diamondOn(IceBlue, [0.106, 0.024, 0.106], [0.0265, 0.300, 0.470], 0.3175, 'eira_cape_emblem_plate');
    snowflake(IceGlow, tf(em, [0, 0.018, 0]), [0.3175, 0, 0], 0.033, null, 'eira_cape_flake');
  }
  for (let i = 0; i < 6; i++) {
    const fx = 0.076 + (-0.190 + i * 0.076);
    const fz = 0.150 + 0.112 * (fx - 0.076) + (i % 2 ? 0.007 : -0.006);
    const fy = 0.330 - 0.021 * (fx - 0.076) + 0.010;
    icoAt(Fur, [0.052, 0.044, i % 2 ? 0.050 : 0.060], [fx, fy, fz], null, 1, 'eira_cape_fur_puff');
  }

  // ---- layered silver / ice-blue pauldrons with trim, under-lame, fin, stud ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.106, 0.114, 0.086], [sx * 0.228, 0.0, 0.722], null, 2, 'eira_pauldron');
    boxAt(IceBlue, [0.144, 0.188, 0.072], [sx * 0.258, 0.0, 0.662], [0, sx * 0.42, 0], 0.020, 'eira_pauldron_lame');
    boxNB(Steel, [0.152, 0.196, 0.022], [sx * 0.276, 0.0, 0.616], [0, sx * 0.42, 0], 'eira_pauldron_trim');
    boxNB(Steel, [0.110, 0.160, 0.046], [sx * 0.292, -0.020, 0.590], [0, sx * 0.48, 0], 'eira_pauldron_lame2');
    octa8(IceGlow, [0.026, 0.028, 0.034], [sx * 0.228, 0.0, 0.800], null, 'eira_pauldron_stud');
  }
  optWrap(1, () => {
    for (const sx of [-1, 1]) {
      shard(Steel, [sx * 0.270, 0.020, 0.760], [sx * 0.330, 0.035, 0.868], 0.034, 4, 'eira_pauldron_fin', { baseR: 0.024 });
    }
  });

  // ---- arms: left (+X) holds spear, right (-X) holds shield ----
  limb(DeepBlue, [0.198, 0.0, 0.688], [0.268, -0.042, 0.600], 0.058, 0.048, 6, 'eira_uarm_l');
  limb(Steel, [0.268, -0.042, 0.600], [0.294, -0.112, 0.638], 0.058, 0.044, 6, 'eira_farm_l');
  icoAt(Skin, [0.042, 0.042, 0.044], [0.300, -0.125, 0.646], null, 1, 'eira_hand_l');
  limb(DeepBlue, [-0.198, 0.0, 0.688], [-0.270, -0.036, 0.604], 0.058, 0.048, 6, 'eira_uarm_r');
  limb(Steel, [-0.270, -0.036, 0.604], [-0.252, -0.124, 0.580], 0.058, 0.044, 6, 'eira_farm_r');
  icoAt(Skin, [0.042, 0.042, 0.044], [-0.250, -0.142, 0.576], null, 1, 'eira_hand_r');

  // ---- round frost-rune shield: silver rim, deep-blue field, ice-blue ring,
  //      crystal boss, 6-ray glowing snowflake rune ----
  {
    const shX = -0.252, shZ = 0.576;
    limb(Steel, [shX, -0.160, shZ], [shX, -0.206, shZ], 0.152, 0.142, 10, 'eira_shield_rim');
    limb(DeepBlue, [shX, -0.204, shZ], [shX, -0.224, shZ], 0.124, 0.120, 10, 'eira_shield_field');
    limb(IceBlue, [shX, -0.222, shZ], [shX, -0.240, shZ], 0.096, 0.086, 8, 'eira_shield_ring');
    limb(Steel, [shX, -0.236, shZ], [shX, -0.256, shZ], 0.062, 0.042, 6, 'eira_shield_socket');
    octa8(IceGlow, [0.040, 0.038, 0.044], [shX, -0.266, shZ], [0, 0, 0], 'eira_shield_boss');
    for (let k = 0; k < 6; k++) {
      const a = (Math.PI * k) / 3;
      octa8(IceGlow, [0.038, 0.013, 0.014],
        [shX + Math.cos(a) * 0.060, -0.243, shZ + Math.sin(a) * 0.060],
        [0, -a, 0], 'eira_shield_spoke');
    }
  }

  // ---- ornate crystalline leaf spear: shaft, grip, collar, leaf blade,
  //      swept side barbs, wind ribbons, hanging snow crystal charm ----
  {
    const spX = 0.300, spY = -0.128;
    limb(DeepBlue, [spX, spY, 0.016], [spX, spY, 0.862], 0.017, 0.017, 6, 'eira_spear_shaft');
    limb(IceBlue, [spX, spY, 0.585], [spX, spY, 0.705], 0.027, 0.027, 6, 'eira_spear_grip');
    limb(Steel, [spX, spY, 0.845], [spX, spY, 0.880], 0.024, 0.038, 6, 'eira_spear_collar');
    limb(IceBlue, [spX, spY, 0.878], [spX, spY, 0.896], 0.044, 0.036, 6, 'eira_spear_ring');
    diamondBlade(IceGlow, [
      { z: 0.000, hw: 0.022, ht: 0.018 },
      { z: 0.030, hw: 0.058, ht: 0.030 },
      { z: 0.075, hw: 0.086, ht: 0.036 },
      { z: 0.122, hw: 0.072, ht: 0.028 },
      { z: 0.162, hw: 0.040, ht: 0.016 },
      { z: 0.194, hw: 0.004, ht: 0.003 },
    ], TRS([spX, spY, 0.880], null, null), 'eira_spear_blade');
    const Ms = TRS([spX, spY, 0], null, null);
    for (const sg of [-1, 1]) {
      extrudePoly(IceBlue, [
        [sg * 0.020, 0.892],
        [sg * 0.060, 0.908],
        [sg * 0.105, 0.874],
        [sg * 0.070, 0.864],
        [sg * 0.022, 0.874],
      ], 0.016, Ms, 0, 'eira_spear_barb');
    }
    // wind ribbons trailing from the collar (broadside to the front view)
    const r1 = [
      [0.296, -0.142, 0.860],
      [0.345, -0.150, 0.842],
      [0.380, -0.158, 0.800],
      [0.384, -0.168, 0.752],
      [0.356, -0.176, 0.716],
    ];
    const wd1 = [[-0.7, 0, 0.7], [-0.8, 0, 0.55], [-0.6, 0, 0.8], [0.1, 0, 1], [0.6, 0, 0.8]];
    ribbon(DeepBlue, r1, [0.014, 0.024, 0.028, 0.022, 0.010], 0.006, wd1, 'eira_spear_ribbon');
    const r2 = [
      [0.286, -0.138, 0.862],
      [0.250, -0.152, 0.838],
      [0.228, -0.162, 0.798],
    ];
    const wd2 = [[-0.6, 0, -0.8], [-0.25, 0, -1], [0.3, 0, -1]];
    ribbon(IceBlue, r2, [0.014, 0.022, 0.012], 0.006, wd2, 'eira_spear_ribbon2');
    octa8(IceGlow, [0.017, 0.013, 0.030], [0.354, -0.178, 0.700], [0, 0.25, 0], 'eira_wind_charm');
    optWrap(3, () => {
      octa8(Steel, [0.013, 0.012, 0.016], [0.357, -0.176, 0.724], null, 'eira_wind_charm_clasp');
    });
  }

  // ---- head: warm face, ice-glow eyes with white sclera, brows, lips ----
  limb(Skin, [0, -0.004, 0.748], [0, -0.010, 0.802], 0.050, 0.046, 6, 'eira_neck');
  icoAt(Skin, [0.108, 0.103, 0.112], [0, -0.014, 0.868], null, 2, 'eira_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Fur, [0.027, 0.012, 0.020], [sx * 0.047, -0.106, 0.876], null, 1, 'eira_eye_white');
    octa8(IceBlue, [0.020, 0.014, 0.023], [sx * 0.047, -0.114, 0.875], null, 'eira_eye_iris');
    boxNB(DeepBlue, [0.056, 0.012, 0.008], [sx * 0.048, -0.112, 0.894], [0, -sx * 0.10, 0], 'eira_lash');
    boxNB(Hair, [0.050, 0.014, 0.012], [sx * 0.047, -0.112, 0.909], [0, -sx * 0.16, 0], 'eira_brow');
  }
  boxNB(DeepBlue, [0.028, 0.010, 0.007], [0, -0.112, 0.826], null, 'eira_lip');

  // ---- silver hair: back shell, parted bangs, crown braid, side locks,
  //      braid over the shoulder, silver circlet + ice diadem & gems ----
  icoAt(Hair, [0.124, 0.118, 0.112], [0, 0.022, 0.905], null, 2, 'eira_hair_back', true);
  for (const sx of [-1, 1]) {
    tubePolyline(Hair, [
      [sx * 0.016, -0.062, 0.982],
      [sx * 0.058, -0.094, 0.952],
      [sx * 0.092, -0.080, 0.916],
    ], [0.034, 0.024, 0.007], 5, [0, 1, 0], 'eira_fringe');
    tubePolyline(Hair, [
      [sx * 0.104, -0.050, 0.918],
      [sx * 0.138, -0.105, 0.810],
      [sx * 0.142, -0.168, 0.716],
      [sx * 0.136, -0.190, 0.630],
    ], [0.028, 0.034, 0.028, 0.012], 4, [0, 1, 0], 'eira_sidelock');
  }
  tubePolyline(Hair, [
    [-0.108, -0.034, 0.922],
    [-0.088, 0.004, 0.992],
    [0.0, 0.026, 1.016],
    [0.088, 0.004, 0.992],
    [0.108, -0.034, 0.922],
  ], [0.026, 0.020, 0.032, 0.020, 0.026], 5, [0, 1, 0], 'eira_crown_braid');
  // signature braid resting over the fur stole on her right shoulder (-X)
  tubePolyline(Hair, [
    [-0.092, -0.060, 0.910],
    [-0.108, -0.108, 0.844],
    [-0.096, -0.146, 0.782],
    [-0.080, -0.186, 0.714],
    [-0.090, -0.196, 0.644],
  ], [0.028, 0.020, 0.030, 0.021, 0.010], 5, [0, 1, 0], 'eira_front_braid');
  limb(IceBlue, [-0.087, -0.194, 0.672], [-0.087, -0.194, 0.652], 0.021, 0.020, 4, 'eira_braid_tie');
  ringLoft(Steel, [
    { z: 0.926, rx: 0.124, ry: 0.118, cy: 0.022 },
    { z: 0.950, rx: 0.127, ry: 0.121, cy: 0.022 },
  ], 10, false, 'eira_circlet');
  extrudePoly(IceBlue, [
    [-0.030, 0.944],
    [0.0, 1.006],
    [0.030, 0.944],
    [0.016, 0.928],
    [-0.016, 0.928],
  ], 0.024, TRS([0, -0.100, 0], null, null), 0, 'eira_diadem');
  octa8(IceGlow, [0.016, 0.013, 0.022], [0, -0.115, 0.956], null, 'eira_diadem_gem');
  for (const sx of [-1, 1]) {
    octa8(IceGlow, [0.012, 0.010, 0.016], [sx * 0.098, -0.056, 0.941], null, 'eira_circlet_gem');
  }
  optWrap(2, () => {
    for (const sx of [-1, 1]) {
      octa8(IceBlue, [0.014, 0.013, 0.034], [sx * 0.066, -0.083, 0.964], [0, sx * 0.35, 0], 'eira_diadem_side');
    }
  });
}

// ---------------------------------------------------------------------------
// 2. ICE KING — grand boss-level frozen lich-king: towering dark royal-blue /
//    steel plate with layered pauldrons, asymmetric jagged ice crown, frost
//    beard & icicle collar, glowing chest core + runes, huge frozen greatsword
//    with crossed crystal guard, frost-trimmed folded cape and grounded ice
//    crystal clusters.
// ---------------------------------------------------------------------------

function buildIceKing() {
  const Royal = makeMat('IceKingDarkRoyal', '#20376b', 0.72, 0.05);
  const DarkSteel = makeMat('IceKingDarkSteel', '#3d5078', 0.34, 0.80);
  const Glacial = makeMat('IceKingGlacialBlue', '#5b93c9', 0.36, 0.20);
  const Crystal = makeMat('IceKingCrystal', '#93d0ea', 0.20, 0.10);
  const Glow = makeMat('IceKingGlow', '#82e8ff', 0.22, 0.0, '#5cdcff', 2.9);
  const Lich = makeMat('IceKingLichSkin', '#95abc8', 0.56, 0.0);
  const Beard = makeMat('IceKingFrostBeard', '#e4eef8', 0.55, 0.0);

  // ---- armoured legs: royal boots, steel sabaton toes, greaves, knee spikes ----
  for (const sx of [-1, 1]) {
    boxAt(Royal, [0.150, 0.215, 0.106], [sx * 0.118, -0.030, 0.053], [0, 0, sx * 0.06], 0.024, 'ik_boot');
    boxNB(DarkSteel, [0.128, 0.095, 0.080], [sx * 0.118, -0.120, 0.040], [0, 0, sx * 0.06], 'ik_toecap');
    limb(DarkSteel, [sx * 0.114, -0.008, 0.470], [sx * 0.118, -0.022, 0.086], 0.094, 0.076, 8, 'ik_greave');
    icoAt(DarkSteel, [0.086, 0.086, 0.080], [sx * 0.114, -0.045, 0.472], null, 1, 'ik_knee');
    shard(Crystal, [sx * 0.114, -0.070, 0.478], [sx * 0.114, -0.205, 0.540], 0.040, 4, 'ik_knee_spike', { baseR: 0.030 });
    limb(Royal, [sx * 0.100, 0.014, 0.640], [sx * 0.114, -0.008, 0.468], 0.104, 0.088, 6, 'ik_thigh');
  }
  // optional detail set: crystal toe trim + greave ridges (paired, trim together)
  optWrap(3, () => {
    for (const sx of [-1, 1]) {
      boxNB(Crystal, [0.096, 0.020, 0.024], [sx * 0.118, -0.170, 0.074], [0, 0, sx * 0.06], 'ik_toe_trim');
      boxNB(Crystal, [0.026, 0.022, 0.200], [sx * 0.114, -0.096, 0.270], [0, 0, 0], 'ik_greave_ridge');
    }
  });

  // ---- royal fauld + crystal hem, beveled tassets with rune gems, tabard ----
  ringLoft(Royal, [
    { z: 0.405, rx: 0.280, ry: 0.220 },
    { z: 0.480, rx: 0.246, ry: 0.194 },
    { z: 0.555, rx: 0.210, ry: 0.165 },
    { z: 0.628, rx: 0.184, ry: 0.144 },
  ], 10, false, 'ik_fauld');
  ringLoft(Crystal, [
    { z: 0.390, rx: 0.284, ry: 0.224 },
    { z: 0.416, rx: 0.288, ry: 0.228 },
  ], 10, false, 'ik_fauld_trim');
  for (const sx of [-1, 1]) {
    boxAt(DarkSteel, [0.076, 0.205, 0.250], [sx * 0.244, 0.0, 0.480], [0, sx * 0.14, 0], 0.014, 'ik_tasset');
    octa8(Glow, [0.014, 0.016, 0.030], [sx * 0.287, -0.030, 0.480], null, 'ik_tasset_gem');
    octa8(Glow, [0.016, 0.016, 0.034], [sx * 0.130, -0.106, 0.468], null, 'ik_fauld_rune');
  }
  boxAt(Royal, [0.170, 0.046, 0.335], [0, -0.206, 0.405], [-0.08, 0, 0], 0.014, 'ik_tabard');
  boxNB(Crystal, [0.176, 0.052, 0.026], [0, -0.226, 0.243], [-0.08, 0, 0], 'ik_tabard_hem');
  octa8(Glow, [0.026, 0.016, 0.040], [0, -0.250, 0.300], [-0.08, 0, 0], 'ik_tabard_gem');

  // ---- dark royal cuirass + layered steel chest plate, glowing core & runes ----
  ringLoft(Royal, [
    { z: 0.605, rx: 0.178, ry: 0.140 },
    { z: 0.675, rx: 0.205, ry: 0.156 },
    { z: 0.800, rx: 0.238, ry: 0.172 },
    { z: 0.885, rx: 0.216, ry: 0.150 },
    { z: 0.920, rx: 0.130, ry: 0.108 },
  ], 10, false, 'ik_cuirass');
  boxAt(DarkSteel, [0.245, 0.070, 0.170], [0, -0.155, 0.780], null, 0.022, 'ik_chestplate');
  for (const sx of [-1, 1]) {
    boxAt(Glacial, [0.084, 0.050, 0.128], [sx * 0.130, -0.140, 0.800], [0, 0, sx * 0.32], 0, 'ik_pec_plate');
    boxNB(Glow, [0.056, 0.014, 0.015], [sx * 0.104, -0.197, 0.795], null, 'ik_chest_rune');
    limb(Crystal, [sx * 0.110, -0.198, 0.858], [0, -0.212, 0.810], 0.023, 0.012, 4, 'ik_chest_vtrim');
  }
  diamondOn(Crystal, [0.112, 0.024, 0.112], [0, -0.194, 0.782], 0, 'ik_core_frame');
  octa8(Glow, [0.042, 0.028, 0.062], [0, -0.208, 0.782], null, 'ik_core');
  ringLoft(DarkSteel, [
    { z: 0.600, rx: 0.190, ry: 0.152 },
    { z: 0.646, rx: 0.196, ry: 0.156 },
  ], 8, false, 'ik_belt');
  boxNB(Crystal, [0.070, 0.028, 0.070], [0, -0.166, 0.623], [0, Math.PI / 4, 0], 'ik_buckle');
  octa8(Glow, [0.022, 0.014, 0.030], [0, -0.184, 0.623], null, 'ik_buckle_gem');
  for (const sx of [-1, 1]) {
    octa8(Glow, [0.016, 0.014, 0.028], [sx * 0.150, -0.102, 0.623], [0, sx * -0.3, 0], 'ik_belt_rune');
  }
  ringLoft(DarkSteel, [
    { z: 0.895, rx: 0.172, ry: 0.138 },
    { z: 0.955, rx: 0.140, ry: 0.114 },
  ], 8, false, 'ik_gorget');

  // ---- jagged icicle collar fanning up behind head & frost-ruff shoulder puffs ----
  shard(Crystal, [-0.150, 0.085, 0.895], [-0.262, 0.135, 1.118], 0.052, 4, 'ik_collar_big_l', { baseR: 0.040 });
  shard(Crystal, [0.150, 0.085, 0.895], [0.250, 0.135, 1.092], 0.048, 4, 'ik_collar_big_r', { baseR: 0.038 });
  shard(Glacial, [-0.070, 0.095, 0.915], [-0.102, 0.168, 1.072], 0.036, 4, 'ik_collar_in_l', { baseR: 0.028 });
  shard(Glacial, [0.070, 0.095, 0.915], [0.096, 0.160, 1.066], 0.036, 4, 'ik_collar_in_r', { baseR: 0.028 });
  shard(Crystal, [-0.215, 0.045, 0.880], [-0.318, 0.105, 1.010], 0.036, 4, 'ik_collar_out_l', { baseR: 0.028 });
  shard(Crystal, [0.215, 0.045, 0.880], [0.312, 0.100, 1.000], 0.034, 4, 'ik_collar_out_r', { baseR: 0.026 });
  {
    const puffs = [[-0.165, 0.150, 0.893], [-0.055, 0.152, 0.898], [0.055, 0.152, 0.898], [0.165, 0.150, 0.893]];
    for (let i = 0; i < puffs.length; i++) {
      icoAt(Beard, [0.064, 0.052, 0.056], puffs[i], null, 1, 'ik_ruff_puff');
    }
  }

  // ---- asymmetric layered spiked pauldrons (left grander than right) ----
  // left (+X)
  icoAt(Royal, [0.136, 0.146, 0.104], [0.258, 0.0, 0.872], null, 2, 'ik_pauldron_l_top');
  boxAt(DarkSteel, [0.180, 0.240, 0.076], [0.296, 0.0, 0.812], [0, 0.42, 0], 0.022, 'ik_pauldron_l_lame1');
  boxAt(Glacial, [0.166, 0.224, 0.060], [0.320, 0.0, 0.762], [0, 0.50, 0], 0.018, 'ik_pauldron_l_lame2');
  boxNB(Crystal, [0.172, 0.230, 0.020], [0.322, 0.0, 0.736], [0, 0.50, 0], 'ik_pauldron_l_trim');
  shard(Crystal, [0.285, 0.015, 0.905], [0.362, 0.030, 1.060], 0.046, 4, 'ik_pauldron_l_spike_a', { baseR: 0.036 });
  shard(Crystal, [0.235, 0.050, 0.895], [0.272, 0.078, 1.034], 0.038, 4, 'ik_pauldron_l_spike_b', { baseR: 0.030 });
  shard(Crystal, [0.270, -0.075, 0.895], [0.334, -0.112, 0.996], 0.032, 4, 'ik_pauldron_l_spike_c', { baseR: 0.026 });
  // right (-X)
  icoAt(Royal, [0.128, 0.138, 0.098], [-0.252, 0.0, 0.868], null, 2, 'ik_pauldron_r_top');
  boxAt(DarkSteel, [0.170, 0.228, 0.072], [-0.288, 0.0, 0.808], [0, -0.42, 0], 0.020, 'ik_pauldron_r_lame1');
  boxNB(Crystal, [0.164, 0.220, 0.020], [-0.296, 0.0, 0.756], [0, -0.42, 0], 'ik_pauldron_r_trim');
  shard(Crystal, [-0.280, 0.015, 0.900], [-0.345, 0.030, 1.040], 0.042, 4, 'ik_pauldron_r_spike_a', { baseR: 0.034 });
  shard(Crystal, [-0.232, 0.045, 0.892], [-0.262, 0.070, 1.010], 0.034, 4, 'ik_pauldron_r_spike_b', { baseR: 0.027 });

  // ---- long royal cape with glacial piping, crystal hem trim, frost emblem ----
  ribbon(Royal, [
    [0.000, 0.128, 0.878],
    [0.008, 0.200, 0.755],
    [0.020, 0.272, 0.590],
    [0.034, 0.328, 0.410],
    [0.048, 0.360, 0.255],
    [0.058, 0.376, 0.168],
  ], [0.205, 0.248, 0.284, 0.304, 0.308, 0.296], 0.016, [1, 0, 0], 'ik_cape');
  ribbon(Crystal, [
    [0.050, 0.358, 0.285],
    [0.054, 0.368, 0.225],
    [0.058, 0.376, 0.168],
  ], [0.310, 0.310, 0.300], 0.019, [1, 0, 0], 'ik_cape_hem');
  for (const sg of [-1, 1]) {
    const P = sg > 0
      ? [[0.258, 0.2520, 0.700], [0.3032, 0.3218, 0.520], [0.3298, 0.3663, 0.360], [0.3413, 0.3935, 0.225]]
      : [[-0.234, 0.2520, 0.700], [-0.2524, 0.3218, 0.520], [-0.2528, 0.3663, 0.360], [-0.2385, 0.3935, 0.225]];
    ribbon(Glacial, P, [0.024, 0.024, 0.024, 0.024], 0.010, [1, 0, 0], 'ik_cape_piping');
  }
  {
    const tilt = 0.302;
    const ec = [0.027, 0.324, 0.500];
    const em = TRS(ec, [tilt, 0, 0], null);
    const sc = tf(em, [0, 0.020, 0]);
    diamondOn(Crystal, [0.116, 0.026, 0.116], ec, tilt, 'ik_cape_emblem_plate');
    snowflake(Crystal, sc, [tilt, 0, 0], 0.036, { center: false }, 'ik_cape_flake_rays');
    octa8(Glow, [0.62 * 0.036, 0.42 * 0.036, 0.90 * 0.036], sc, [tilt, 0, 0], 'ik_cape_flake_core');
  }

  // ---- lich head: gaunt face, slanted eye sockets, glowing eyes, crystal
  //      brows, frost moustache, layered icicle beard, flowing white hair ----
  limb(Lich, [0, -0.012, 0.910], [0, -0.026, 0.990], 0.050, 0.046, 6, 'ik_neck');
  icoAt(Lich, [0.104, 0.100, 0.114], [0, -0.040, 1.022], null, 2, 'ik_head', true);
  icoAt(Beard, [0.122, 0.112, 0.106], [0, 0.026, 1.034], null, 1, 'ik_hair_back');
  for (const sx of [-1, 1]) {
    boxNB(DarkSteel, [0.060, 0.022, 0.030], [sx * 0.044, -0.126, 1.036], [0, -sx * 0.28, 0], 'ik_socket');
    octa8(Glow, [0.021, 0.013, 0.014], [sx * 0.043, -0.141, 1.034], [0, -sx * 0.28, 0], 'ik_eye');
    boxNB(Crystal, [0.074, 0.028, 0.026], [sx * 0.048, -0.128, 1.062], [0, -sx * 0.30, 0], 'ik_brow');
    shard(Beard, [sx * 0.028, -0.130, 0.978], [sx * 0.078, -0.172, 0.902], 0.026, 4, 'ik_moustache', { baseR: 0.018 });
    shard(Beard, [sx * 0.060, -0.090, 0.952], [sx * 0.086, -0.155, 0.872], 0.034, 4, 'ik_beard_side', { baseR: 0.028 });
    shard(Beard, [sx * 0.092, -0.040, 1.050], [sx * 0.122, -0.088, 0.892], 0.036, 4, 'ik_sideburn', { baseR: 0.030 });
    limb(Beard, [sx * 0.098, 0.040, 1.040], [sx * 0.146, 0.102, 0.880], 0.040, 0.014, 4, 'ik_hair_lock');
  }
  limb(Lich, [0, -0.132, 1.020], [0, -0.162, 0.988], 0.020, 0.007, 4, 'ik_nose');
  boxNB(DarkSteel, [0.072, 0.016, 0.016], [0, -0.136, 0.970], null, 'ik_mouth');
  shard(Beard, [0, -0.075, 0.928], [0, -0.200, 0.858], 0.070, 4, 'ik_beard_c', { baseR: 0.058 });
  shard(Beard, [0, -0.108, 0.958], [0, -0.182, 0.876], 0.046, 4, 'ik_beard_mid', { baseR: 0.038 });

  // ---- dark steel crown band + gems + asymmetric jagged ice crown ----
  ringLoft(DarkSteel, [
    { z: 1.084, rx: 0.120, ry: 0.128, cy: 0.002 },
    { z: 1.116, rx: 0.115, ry: 0.116, cy: 0.004 },
  ], 10, false, 'ik_crown_band');
  octa8(Glow, [0.026, 0.018, 0.034], [0, -0.130, 1.100], null, 'ik_crown_gem');
  for (const sx of [-1, 1]) {
    octa8(Crystal, [0.014, 0.012, 0.024], [sx * 0.070, -0.100, 1.102], null, 'ik_crown_stud');
  }
  shard(Crystal, [0.008, -0.106, 1.108], [0.024, -0.122, 1.214], 0.046, 4, 'ik_spire_c', { baseR: 0.036 });
  shard(Crystal, [-0.056, -0.096, 1.108], [-0.092, -0.116, 1.192], 0.040, 4, 'ik_spire_fl', { baseR: 0.031 });
  shard(Glacial, [0.052, -0.098, 1.108], [0.084, -0.108, 1.158], 0.034, 4, 'ik_spire_fr', { baseR: 0.027 });
  shard(Crystal, [-0.100, -0.050, 1.108], [-0.174, -0.064, 1.164], 0.034, 4, 'ik_spire_sl', { baseR: 0.027 });
  shard(Crystal, [0.100, -0.054, 1.108], [0.160, -0.062, 1.132], 0.028, 4, 'ik_spire_sr', { baseR: 0.023 });
  shard(Glacial, [-0.100, 0.056, 1.108], [-0.148, 0.094, 1.166], 0.036, 4, 'ik_spire_bl', { baseR: 0.028 });
  shard(Crystal, [0.100, 0.058, 1.108], [0.126, 0.098, 1.146], 0.030, 4, 'ik_spire_br', { baseR: 0.024 });
  shard(Crystal, [0.000, 0.120, 1.108], [0.014, 0.152, 1.190], 0.040, 4, 'ik_spire_bc', { baseR: 0.032 });
  optWrap(1, () => {
    for (const sx of [-1, 1]) {
      shard(Crystal, [sx * 0.122, -0.040, 1.088], [sx * 0.136, -0.052, 1.022], 0.022, 4, 'ik_crown_fang', { baseR: 0.017 });
    }
  });

  // ---- arms & gauntlets gripping the planted frozen greatsword ----
  const swX = 0.000, swY = -0.230;
  limb(Royal, [0.258, 0.0, 0.868], [0.326, -0.062, 0.748], 0.094, 0.074, 8, 'ik_uarm_l');
  limb(DarkSteel, [0.326, -0.062, 0.748], [0.070, -0.214, 0.885], 0.070, 0.052, 8, 'ik_farm_l');
  icoAt(DarkSteel, [0.060, 0.062, 0.062], [0.046, -0.226, 0.884], null, 1, 'ik_hand_l');
  limb(Royal, [-0.252, 0.0, 0.864], [-0.322, -0.060, 0.752], 0.090, 0.072, 8, 'ik_uarm_r');
  limb(DarkSteel, [-0.322, -0.060, 0.752], [-0.080, -0.214, 0.822], 0.070, 0.052, 8, 'ik_farm_r');
  icoAt(DarkSteel, [0.060, 0.062, 0.062], [-0.054, -0.226, 0.820], null, 1, 'ik_hand_r');

  // ---- huge frozen greatsword planted point-down: faceted blade, glowing
  //      fuller + rune gems, jagged ice shards, gemmed crystal-horn guard ----
  diamondBlade(Crystal, [
    { z: 0.004, hw: 0.008, ht: 0.005 },
    { z: 0.110, hw: 0.068, ht: 0.024 },
    { z: 0.205, hw: 0.112, ht: 0.036 },
    { z: 0.330, hw: 0.104, ht: 0.034 },
    { z: 0.500, hw: 0.096, ht: 0.032 },
    { z: 0.660, hw: 0.088, ht: 0.030 },
    { z: 0.708, hw: 0.064, ht: 0.028 },
  ], TRS([swX, swY, 0], null, null), 'ik_greatsword_blade');
  boxNB(Glow, [0.026, 0.078, 0.450], [swX, swY, 0.440], null, 'ik_greatsword_fuller');
  octa8(Glow, [0.016, 0.014, 0.034], [swX + 0.062, swY - 0.022, 0.560], [0, 0.35, 0], 'ik_greatsword_rune_r');
  octa8(Glow, [0.016, 0.014, 0.034], [swX - 0.062, swY - 0.022, 0.360], [0, -0.35, 0], 'ik_greatsword_rune_l');
  shard(Crystal, [swX - 0.090, swY, 0.600], [swX - 0.156, swY, 0.662], 0.028, 4, 'ik_greatsword_jag_a', { baseR: 0.022 });
  shard(Crystal, [swX - 0.096, swY, 0.470], [swX - 0.146, swY, 0.512], 0.024, 4, 'ik_greatsword_jag_b', { baseR: 0.019 });
  shard(Crystal, [swX + 0.090, swY, 0.300], [swX + 0.150, swY, 0.362], 0.028, 4, 'ik_greatsword_jag_c', { baseR: 0.022 });
  shard(Crystal, [swX + 0.094, swY, 0.530], [swX + 0.140, swY, 0.580], 0.024, 4, 'ik_greatsword_jag_d', { baseR: 0.019 });
  boxAt(DarkSteel, [0.310, 0.084, 0.064], [swX, swY, 0.728], null, 0.016, 'ik_guard');
  octa8(Glow, [0.034, 0.026, 0.040], [swX, swY - 0.054, 0.728], null, 'ik_guard_gem');
  shard(Crystal, [swX - 0.140, swY, 0.730], [swX - 0.204, swY, 0.800], 0.032, 4, 'ik_guard_horn_l', { baseR: 0.025 });
  shard(Crystal, [swX + 0.140, swY, 0.730], [swX + 0.204, swY, 0.800], 0.032, 4, 'ik_guard_horn_r', { baseR: 0.025 });
  limb(Royal, [swX, swY, 0.750], [swX, swY, 0.905], 0.030, 0.030, 8, 'ik_grip');
  octa8(Crystal, [0.048, 0.044, 0.060], [swX, swY, 0.925], null, 'ik_pommel');
  octa8(Glow, [0.022, 0.020, 0.028], [swX, swY - 0.040, 0.925], null, 'ik_pommel_gem');

  // ---- floating frost shards + grounded ice crystal clusters ----
  octa8(Crystal, [0.040, 0.034, 0.080], [0.360, 0.090, 1.030], [0.15, 0.30, -0.25], 'ik_float_shard_l');
  octa8(Crystal, [0.036, 0.030, 0.070], [-0.352, 0.085, 0.995], [-0.15, 0.20, 0.30], 'ik_float_shard_r');
  octa8(Glow, [0.020, 0.018, 0.040], [0.235, 0.020, 1.105], [0.10, 0.30, 0.35], 'ik_float_shard_c');
  shard(Crystal, [0.300, 0.135, 0.0], [0.300, 0.135, 0.205], 0.060, 4, 'ik_ice_r1', { baseR: 0.050, rotZ: 0.3 });
  shard(Crystal, [0.248, 0.198, 0.0], [0.248, 0.198, 0.120], 0.038, 4, 'ik_ice_r2', { baseR: 0.030, rotZ: 0.8 });
  shard(Crystal, [0.352, -0.030, 0.0], [0.352, -0.030, 0.118], 0.034, 4, 'ik_ice_r3', { baseR: 0.028, rotZ: 1.2 });
  shard(Crystal, [0.368, 0.115, 0.0], [0.368, 0.115, 0.070], 0.026, 4, 'ik_ice_r4', { baseR: 0.022, rotZ: 0.5 });
  shard(Crystal, [-0.300, 0.135, 0.0], [-0.300, 0.135, 0.190], 0.058, 4, 'ik_ice_l1', { baseR: 0.048, rotZ: 0.6 });
  shard(Crystal, [-0.248, 0.198, 0.0], [-0.248, 0.198, 0.112], 0.036, 4, 'ik_ice_l2', { baseR: 0.030, rotZ: 1.1 });
  shard(Crystal, [-0.338, -0.025, 0.0], [-0.338, -0.025, 0.108], 0.032, 4, 'ik_ice_l3', { baseR: 0.026, rotZ: 0.2 });
  shard(Glow, [-0.198, 0.170, 0.0], [-0.198, 0.170, 0.098], 0.026, 4, 'ik_ice_glow', { baseR: 0.020, rotZ: 0.4 });
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

let qaCam = null;
let qaGround = null;

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 20;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 3;
  scene.render.resolution_x = 500;
  scene.render.resolution_y = 500;
  scene.render.resolution_percentage = 100;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGB';
  scene.render.film_transparent = false;
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.018, 0.026, 0.042, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  qaGround = C.active_object;
  qaGround.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  qaGround.data.materials.append(gm);
  heroMats = [];

  const addArea = (name, loc, target, energy, color, size) => {
    bpy.ops.object.light_add({ type: 'AREA', location: loc });
    const l = C.active_object;
    l.name = name;
    l.data.energy = energy;
    l.data.color = color;
    l.data.size = size;
    l.data.shape = 'DISK';
    l.rotation_euler = Vector(target).sub(Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return l;
  };
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.52], 190, [1.0, 0.86, 0.70], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.52], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.58], 160, [0.72, 0.84, 1.0], 1.6);

  const camData = D.cameras.new('QaCam');
  camData.lens = 55;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  qaCam = D.objects.new('QaCam', camData);
  scene.collection.objects.link(qaCam);
  scene.camera = qaCam;
  qaCam.location = [1.45, -2.0, 1.28];
  qaCam.rotation_euler = Vector([0, 0, 0.52]).sub(Vector(qaCam.location)).to_track_quat('-Z', 'Y').to_euler();
}

const SPECS = {
  eira: { height: [0.92, 1.08] },
  ice_king: { height: [1.10, 1.22] },
};

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const totalBefore = parts.reduce((acc, ob) => acc + partTris(ob), 0);
  const finalPlanned = trimParts(TRIM_LIMIT);
  // sanity: bounds reported in results come from the joined mesh below
  const root = D.objects.new(name, D.meshes.new(name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(name);
  for (let i = ob.material_slots.length - 1; i >= 0; i--) {
    if (!ob.material_slots[i].material) {
      ob.active_material_index = i;
      bpy.ops.object.material_slot_remove({}, { object: ob, active_object: ob, selected_objects: [ob] });
    }
  }
  const mesh = ob.data;
  mesh.calc_loop_triangles();
  const tris = mesh.loop_triangles.length;
  const matList = ob.material_slots.map((s) => s.material.name);
  const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
  for (const v of mesh.vertices) {
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) throw new Error(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob,
    tris,
    planned_tris: finalPlanned,
    tris_before_trim: totalBefore,
    dropped: dropped.slice(),
    verts: mesh.vertices.length,
    materials: matList,
    height: +(mx[2] - mn[2]).toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
    export: {
      path: exp.path,
      bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
    },
  };
}

async function renderSheet(key, zmax, xspan) {
  const s = Math.max(zmax / 1.02, (xspan || 0) / 0.86);
  const tz = zmax * 0.5;
  const views = [
    { label: 'Hero 3/4', location: [1.38 * s, -1.98 * s, tz + 0.68 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.45 * s, tz + 0.24 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.30 * s, 2.25 * s, tz + 0.60 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0.82 * s, -1.42 * s, tz + 1.72 * s], target: [0, 0, tz * 0.92], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - Iteration QA`,
    views,
  });
  return {
    path: sheet.path,
    cells: sheet.cells,
    width: sheet.width,
    height: sheet.height,
    elapsed_ms: sheet.elapsed_ms,
    warnings: sheet.warnings || [],
  };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'eira', name: 'mini_eira', fn: buildEira, limit: 2796 },
  { key: 'ice_king', name: 'mini_ice_king', fn: buildIceKing, limit: 2796 },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  tiers = [];
  dropped = [];
  TRIM_LIMIT = b.limit;
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  const xspan = Math.max(Math.abs(stats.bounds.min[0]), Math.abs(stats.bounds.max[0])) * 2;
  const sheet = await renderSheet(b.key, stats.bounds.max[2], xspan);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    planned_tris: stats.planned_tris,
    tris_before_trim: stats.tris_before_trim,
    dropped: stats.dropped,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    export: stats.export,
    sheet: {
      path: sheet.path,
      elapsed_ms: sheet.elapsed_ms,
      warnings: sheet.warnings,
    },
  });
  cleanupMini();
}

return {
  minis: results,
  scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`),
};
