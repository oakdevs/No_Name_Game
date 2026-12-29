// Baku Psychoscript (iteration wave 2, group class09): rebuilds 2 generic class
// minis with richer, more unique silhouettes and renders 4-angle QA sheets.
//
// Run (wrapped in the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     ba --session ds-baku-iter-class09 script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class09.js'
//
// Outputs (ONLY these game assets are overwritten):
//   assets/models/units/mini_frost_monarch.glb  (boss, 1.10-1.22)
//   assets/models/units/mini_night_ranger.glb   (infantry, 0.92-1.08)
//   /tmp/baku_qa/iterate_frost_monarch.png
//   /tmp/baku_qa/iterate_night_ranger.png
//
// Contract per mini: single joined multi-material mesh, <=2800 tris, <=7 mats,
// faces -Y, feet at Z=0, footprint within +-0.42.

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';
const TAU = Math.PI * 2;
const rad = (deg) => (deg * Math.PI) / 180;

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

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

function lin(hex) {
  const h = hex.replace('#', '');
  const out = [];
  for (let i = 0; i < 3; i++) {
    const c = parseInt(h.slice(i * 2, i * 2 + 2), 16) / 255;
    out.push(c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
  }
  return out;
}

let heroMats = [];
let parts = [];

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
  return ob;
}

function boxAt(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, [size[0], size[1], size[2]]);
  ob.data.transform(M);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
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

function beam(mat, p1, p2, w, h, bevel, name, xHint) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const mid = a.add(b).div(2);
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], xHint || [1, 0, 0]);
  return boxWithM(mat, [w, h, d.length], M, bevel, name);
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

// Faceted crystal spike: wide base at p1, sharp tip at p2.
function crystal(mat, p1, p2, r, sides, name) {
  return limb(mat, p1, p2, r, 0.0, sides || 4, name);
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
function ringLoft(mat, rings, sides, smooth, name) {
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    const tw = r.twist || 0;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides + tw;
      verts.push([(r.cx || 0) + Math.cos(a) * r.rx, (r.cy || 0) + Math.sin(a) * (r.ry ?? r.rx), r.z]);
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
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
}

// Extrude 2D polygon in local XZ plane along local Y, then transform by M.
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

// Leaf-shaped feather from base to tip; width along xHint, thickness normal.
function feather(mat, base, tip, halfWidth, thick, name, xHint) {
  const a = new Vector(base), b = new Vector(tip);
  const d = b.sub(a);
  const L = d.length;
  const M = frameMatrix(base, [d.x, d.y, d.z], xHint || [0, 1, 0]);
  return diamondBlade(mat, [
    { z: 0.0, hw: halfWidth * 0.42, ht: thick * 0.50 },
    { z: L * 0.36, hw: halfWidth, ht: thick },
    { z: L * 0.80, hw: halfWidth * 0.58, ht: thick * 0.75 },
    { z: L, hw: 0.004, ht: 0.004 },
  ], M, name, false);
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
    const r = Array.isArray(radii) ? radii[i] : radii;
    const base = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      const q = p.add(u.mul(Math.cos(a) * r)).add(v.mul(Math.sin(a) * r));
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

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...], halfThick.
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

// Octahedron / double-pyramid shard: half-extents radii[0..2] around loc.
function octa(mat, radii, loc, rot, name) {
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const T = Matrix.Translation(Vector(loc));
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  const flip = Euler([Math.PI, 0, 0], 'XYZ').to_matrix().to_4x4();
  for (const sgn of [1, -1]) {
    bpy.ops.mesh.primitive_cone_add({ vertices: 4, radius1: 1, radius2: 0, depth: 1, end_fill_type: 'TRIFAN' });
    const ob = C.active_object;
    let m = T.matmul(R);
    if (sgn === 1) {
      m = m.matmul(Matrix.Translation(Vector([0, 0, radii[2] * 0.5]))).matmul(S);
    } else {
      m = m.matmul(Matrix.Translation(Vector([0, 0, -radii[2] * 0.5]))).matmul(flip).matmul(S);
    }
    ob.data.transform(m);
    ob.data.update();
    register(ob, mat, name);
  }
}

// Curved band / crescent lying in the local XZ plane, transformed by M.
function arcM(mat, segments, radius, thick, depth, a0, a1, M, name) {
  const I = M || Matrix.Identity(4);
  for (let i = 0; i < segments; i++) {
    const t0 = a0 + (a1 - a0) * i / segments;
    const t1 = a0 + (a1 - a0) * (i + 1) / segments;
    const p0 = [radius * Math.cos(t0), 0, radius * Math.sin(t0)];
    const p1 = [radius * Math.cos(t1), 0, radius * Math.sin(t1)];
    const dx = p1[0] - p0[0], dz = p1[2] - p0[2];
    const L = Math.hypot(dx, dz);
    const ex = [dx / L, 0, dz / L];
    const ey = [0, 1, 0];
    const ez = [-ex[2], 0, ex[0]];
    const mid = [(p0[0] + p1[0]) / 2, 0, (p0[2] + p1[2]) / 2];
    const B = Matrix([
      [ex[0], ey[0], ez[0], mid[0]],
      [ex[1], ey[1], ez[1], mid[1]],
      [ex[2], ey[2], ez[2], mid[2]],
      [0, 0, 0, 1],
    ]);
    boxWithM(mat, [L * 1.10, depth, thick], I.matmul(B), 0, name);
  }
}

// ===========================================================================
// MINI 1: mini_frost_monarch -- generic glacial lich-regent boss
// Pale glacier-cyan / frost-white robes + cape, dark steel-blue armor, tall
// jagged ice crown, floating halo of glowing icicle shards, ornate ice
// scepter with a crystal orb, skeletal face with exposed teeth, icicle hems.
// ===========================================================================

function buildFrostMonarch() {
  const Steel = makeMat('FM_Steel', '#26374f', 0.42, 0.55);
  const Glacier = makeMat('FM_Glacier', '#69adcc', 0.58, 0.08);
  const Deep = makeMat('FM_Deep', '#2c5a80', 0.74, 0.0);
  const Frost = makeMat('FM_Frost', '#d2e6f0', 0.42, 0.30);
  const Ice = makeMat('FM_Ice', '#a2dcee', 0.20, 0.15);
  const Glow = makeMat('FM_Glow', '#7ff0ff', 0.25, 0.0, '#6ee8ff', 2.4);
  const Bone = makeMat('FM_Bone', '#b6c6d4', 0.60, 0.05);

  // ---- armoured boots peeking beneath the robe hem ----
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.135, 0.225, 0.095], [sx * 0.105, -0.03, 0.0475], [0, 0, sx * 0.05], 0.022, 'fm_boot');
    boxAt(Frost, [0.104, 0.075, 0.058], [sx * 0.108, -0.135, 0.04], [0, 0, sx * 0.05], 0, 'fm_toe');
    limb(Steel, [sx * 0.102, -0.01, 0.20], [sx * 0.105, -0.025, 0.085], 0.074, 0.062, 6, 'fm_greave');
  }

  // ---- flared lich robe: deep under-robe + frosted hem + pale over-robe ----
  ringLoft(Deep, [
    { z: 0.135, rx: 0.300, ry: 0.235, cy: 0.005 },
    { z: 0.200, rx: 0.285, ry: 0.222, cy: 0.005 },
    { z: 0.340, rx: 0.235, ry: 0.185, cy: 0.005 },
    { z: 0.480, rx: 0.190, ry: 0.150, cy: 0.003 },
    { z: 0.570, rx: 0.172, ry: 0.135, cy: 0.0 },
  ], 8, false, 'fm_underrobe');
  ringLoft(Frost, [
    { z: 0.128, rx: 0.306, ry: 0.240, cy: 0.005 },
    { z: 0.166, rx: 0.301, ry: 0.236, cy: 0.005 },
  ], 8, false, 'fm_underrobe_hem');
  ringLoft(Glacier, [
    { z: 0.260, rx: 0.283, ry: 0.224, cy: 0.005 },
    { z: 0.360, rx: 0.255, ry: 0.200, cy: 0.004 },
    { z: 0.480, rx: 0.212, ry: 0.166, cy: 0.003 },
    { z: 0.570, rx: 0.178, ry: 0.138, cy: 0.0 },
  ], 8, false, 'fm_overrobe');
  ringLoft(Frost, [
    { z: 0.252, rx: 0.289, ry: 0.229, cy: 0.005 },
    { z: 0.278, rx: 0.286, ry: 0.226, cy: 0.005 },
  ], 8, false, 'fm_overrobe_hem');

  // ---- icicle hem hanging from the over-robe rim ----
  const hemAngles = [-68, -42, -16, 16, 42, 68, 112, 138, 164, 196, 222, 248];
  for (let i = 0; i < hemAngles.length; i++) {
    const a = rad(hemAngles[i]);
    const bx = Math.cos(a) * 0.286;
    const by = 0.005 + Math.sin(a) * 0.226;
    const tipZ = (i % 3 === 0) ? 0.072 : (i % 3 === 1) ? 0.102 : 0.086;
    crystal(i % 2 === 0 ? Ice : Frost, [bx, by, 0.262], [bx * 1.01, by * 1.01, tipZ], (i % 2 === 0) ? 0.031 : 0.027, 4, 'fm_hem_icicle');
  }

  // ---- layered front tabard with frost borders, rune and icicle point ----
  const tabR = [-0.262, 0, 0];
  boxAt(Glacier, [0.150, 0.036, 0.42], [0, -0.190, 0.37], tabR, 0.012, 'fm_tabard');
  for (const sx of [-1, 1]) {
    boxAt(Frost, [0.022, 0.042, 0.42], [sx * 0.068, -0.192, 0.37], tabR, 0, 'fm_tabard_border');
  }
  boxAt(Frost, [0.154, 0.044, 0.045], [0, -0.231, 0.186], tabR, 0, 'fm_tabard_bar');
  octa(Glow, [0.022, 0.014, 0.046], [0, -0.221, 0.405], tabR, 'fm_tabard_rune');
  crystal(Ice, [0, -0.238, 0.176], [0, -0.244, 0.040], 0.042, 4, 'fm_tabard_icicle');

  // ---- belt + frost buckle + hip plates ----
  ringLoft(Steel, [
    { z: 0.555, rx: 0.188, ry: 0.148 },
    { z: 0.615, rx: 0.196, ry: 0.154 },
  ], 8, false, 'fm_belt');
  boxAt(Frost, [0.078, 0.032, 0.064], [0, -0.166, 0.585], null, 0.012, 'fm_buckle');
  octa(Glow, [0.020, 0.014, 0.028], [0, -0.186, 0.585], null, 'fm_buckle_gem');
  for (const sx of [-1, 1]) {
    boxAt(Frost, [0.036, 0.022, 0.05], [sx * 0.128, -0.112, 0.585], [0, 0, sx * 0.62], 0, 'fm_belt_plate');
  }

  // ---- glacier torso + dark steel chestplate with frost V-trim and core ----
  ringLoft(Glacier, [
    { z: 0.600, rx: 0.176, ry: 0.138 },
    { z: 0.680, rx: 0.196, ry: 0.148 },
    { z: 0.800, rx: 0.220, ry: 0.158 },
    { z: 0.890, rx: 0.198, ry: 0.145 },
    { z: 0.935, rx: 0.125, ry: 0.108 },
  ], 8, false, 'fm_torso');
  boxAt(Steel, [0.235, 0.06, 0.175], [0, -0.140, 0.795], null, 0.020, 'fm_chestplate');
  boxAt(Frost, [0.245, 0.03, 0.032], [0, -0.154, 0.878], null, 0, 'fm_chest_trim');
  beam(Frost, [-0.112, -0.172, 0.845], [0, -0.186, 0.765], 0.030, 0.024, 0.006, 'fm_chest_v_l');
  beam(Frost, [0.112, -0.172, 0.845], [0, -0.186, 0.765], 0.030, 0.024, 0.006, 'fm_chest_v_r');
  octa(Glow, [0.032, 0.022, 0.050], [0, -0.182, 0.79], null, 'fm_chest_core');
  // frost-rimmed gorget
  ringLoft(Frost, [
    { z: 0.918, rx: 0.152, ry: 0.124 },
    { z: 0.950, rx: 0.128, ry: 0.108 },
  ], 8, false, 'fm_gorget');

  // ---- high fanned regent collar behind the head ----
  boxAt(Glacier, [0.17, 0.032, 0.30], [0, 0.168, 1.03], [-0.32, 0, 0], 0.012, 'fm_collar_c');
  boxAt(Frost, [0.182, 0.040, 0.040], [0, 0.211, 1.157], [-0.32, 0, 0], 0, 'fm_collar_c_cap');
  for (const sx of [-1, 1]) {
    boxAt(Deep, [0.10, 0.028, 0.22], [sx * 0.165, 0.152, 0.985], [-0.32, sx * 0.55, 0], 0.012, 'fm_collar_side');
  }

  // ---- layered pauldrons + asymmetric shoulder ice crystals ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.105, 0.118, 0.075], [sx * 0.235, 0.0, 0.955], null, 1, 'fm_pauldron_dome');
    boxAt(Glacier, [0.185, 0.235, 0.075], [sx * 0.255, 0.0, 0.90], [0, sx * 0.36, 0], 0.022, 'fm_pauldron');
    boxAt(Frost, [0.190, 0.242, 0.028], [sx * 0.288, 0.0, 0.860], [0, sx * 0.44, 0], 0, 'fm_pauldron_rim');
  }
  crystal(Ice, [-0.255, 0.015, 0.95], [-0.360, 0.030, 1.115], 0.045, 4, 'fm_shoulder_ice_l1');
  crystal(Ice, [-0.210, 0.055, 0.95], [-0.245, 0.085, 1.075], 0.034, 4, 'fm_shoulder_ice_l2');
  crystal(Ice, [-0.295, -0.030, 0.93], [-0.352, -0.055, 1.015], 0.028, 4, 'fm_shoulder_ice_l3');
  crystal(Ice, [0.262, 0.015, 0.95], [0.338, 0.030, 1.080], 0.040, 4, 'fm_shoulder_ice_r1');
  crystal(Ice, [0.215, 0.060, 0.95], [0.242, 0.085, 1.045], 0.030, 4, 'fm_shoulder_ice_r2');

  // ---- long pale glacier cape with deep lining, frost hem, spine & icicles ----
  const capeC = [
    [0.0, 0.135, 0.91],
    [0.008, 0.205, 0.77],
    [0.016, 0.265, 0.58],
    [0.024, 0.300, 0.39],
    [0.032, 0.325, 0.24],
  ];
  ribbon(Glacier, capeC, [0.200, 0.245, 0.285, 0.305, 0.295], 0.018, [1, 0, 0], 'fm_cape');
  ribbon(Deep, [
    [0.004, 0.168, 0.86],
    [0.010, 0.228, 0.74],
    [0.016, 0.272, 0.58],
    [0.022, 0.292, 0.43],
  ], [0.170, 0.212, 0.250, 0.262], 0.012, [1, 0, 0], 'fm_cape_lining');
  ribbon(Frost, [
    [0.030, 0.316, 0.305],
    [0.032, 0.327, 0.242],
  ], [0.309, 0.300], 0.021, [1, 0, 0], 'fm_cape_hem');
  ribbon(Frost, [
    [0.0, 0.151, 0.905],
    [0.008, 0.221, 0.77],
    [0.016, 0.281, 0.58],
    [0.024, 0.316, 0.39],
    [0.032, 0.341, 0.255],
  ], [0.036, 0.040, 0.042, 0.042, 0.040], 0.008, [1, 0, 0], 'fm_cape_spine');
  // swallow-tail tatters + icicle tips along the cape hem
  crystal(Glacier, [-0.185, 0.328, 0.262], [-0.192, 0.332, 0.092], 0.072, 4, 'fm_cape_tail_l');
  crystal(Glacier, [0.185, 0.328, 0.262], [0.192, 0.332, 0.092], 0.072, 4, 'fm_cape_tail_r');
  crystal(Ice, [0.0, 0.338, 0.25], [0.0, 0.342, 0.066], 0.046, 4, 'fm_cape_icicle_c');
  crystal(Frost, [-0.10, 0.338, 0.248], [-0.10, 0.342, 0.115], 0.032, 4, 'fm_cape_icicle_l1');
  crystal(Frost, [0.10, 0.338, 0.248], [0.10, 0.342, 0.110], 0.032, 4, 'fm_cape_icicle_r1');
  crystal(Ice, [-0.265, 0.330, 0.262], [-0.272, 0.334, 0.148], 0.032, 4, 'fm_cape_icicle_l2');
  crystal(Ice, [0.265, 0.330, 0.262], [0.272, 0.334, 0.140], 0.032, 4, 'fm_cape_icicle_r2');
  // glowing ice crest mounted on the cape spine
  octa(Ice, [0.066, 0.020, 0.105], [0.016, 0.262, 0.685], null, 'fm_cape_crest');
  octa(Glow, [0.026, 0.026, 0.042], [0.016, 0.266, 0.685], null, 'fm_cape_crest_core');
  // shoulder clasps
  for (const sx of [-1, 1]) {
    icoAt(Frost, [0.034, 0.030, 0.036], [sx * 0.165, 0.092, 0.905], null, 1, 'fm_clasp');
  }

  // ---- skeletal lich head: skull, exposed jaw + teeth, dark sockets, glow eyes ----
  icoAt(Bone, [0.098, 0.096, 0.112], [0, -0.040, 1.025], null, 2, 'fm_skull');
  boxAt(Bone, [0.100, 0.080, 0.060], [0, -0.092, 0.938], null, 0.014, 'fm_jaw');
  boxAt(Steel, [0.078, 0.022, 0.026], [0, -0.122, 0.955], null, 0, 'fm_mouth_recess');
  for (const tx of [-0.027, -0.009, 0.009, 0.027]) {
    boxAt(Frost, [0.013, 0.012, 0.026], [tx, -0.131, 0.955], null, 0, 'fm_tooth');
  }
  octa(Steel, [0.016, 0.014, 0.024], [0, -0.132, 0.996], null, 'fm_nasal');
  for (const sx of [-1, 1]) {
    icoAt(Bone, [0.030, 0.030, 0.028], [sx * 0.064, -0.100, 0.992], null, 1, 'fm_cheek');
    boxAt(Steel, [0.062, 0.028, 0.038], [sx * 0.046, -0.114, 1.038], [0, -sx * 0.30, 0], 0, 'fm_socket');
    icoAt(Glow, [0.021, 0.012, 0.013], [sx * 0.046, -0.131, 1.036], null, 1, 'fm_eye');
    boxAt(Frost, [0.068, 0.024, 0.016], [sx * 0.046, -0.118, 1.066], [0, -sx * 0.34, 0], 0, 'fm_brow');
  }

  // ---- dark steel circlet + tall jagged ice crown + front gem ----
  ringLoft(Steel, [
    { z: 1.102, rx: 0.116, ry: 0.110, cy: -0.038 },
    { z: 1.148, rx: 0.106, ry: 0.101, cy: -0.038 },
  ], 8, false, 'fm_circlet');
  ringLoft(Frost, [
    { z: 1.146, rx: 0.112, ry: 0.107, cy: -0.038 },
    { z: 1.164, rx: 0.104, ry: 0.099, cy: -0.038 },
  ], 8, false, 'fm_circlet_rim');
  octa(Glow, [0.022, 0.016, 0.032], [0, -0.139, 1.128], [0.08, 0, 0], 'fm_crown_gem');
  crystal(Ice, [0, -0.085, 1.150], [0, -0.098, 1.205], 0.040, 4, 'fm_crown_c');
  for (const sx of [-1, 1]) {
    crystal(Ice, [sx * 0.055, -0.075, 1.148], [sx * 0.070, -0.088, 1.190], 0.032, 4, 'fm_crown_f');
    crystal(Ice, [sx * 0.098, -0.030, 1.142], [sx * 0.136, -0.024, 1.183], 0.028, 4, 'fm_crown_s');
    crystal(Ice, [sx * 0.075, 0.036, 1.142], [sx * 0.096, 0.056, 1.176], 0.027, 4, 'fm_crown_b');
  }
  crystal(Ice, [0, 0.064, 1.142], [0, 0.082, 1.176], 0.028, 4, 'fm_crown_cb');

  // ---- floating halo of glowing icicle shards behind the crown ----
  const haloC = [0, 0.070, 1.0];
  const haloAng = [6, 28, 52, 128, 152, 174];
  const haloLen = [0.042, 0.050, 0.046, 0.046, 0.050, 0.042];
  for (let i = 0; i < haloAng.length; i++) {
    const a = rad(haloAng[i]);
    const R = 0.215;
    const pos = [haloC[0] + R * Math.cos(a), haloC[1], haloC[2] + R * Math.sin(a)];
    const rot = [0, Math.PI / 2 - a, 0];
    octa(Ice, [0.023, 0.017, haloLen[i]], pos, rot, 'fm_halo_shard');
    octa(Glow, [0.014, 0.022, 0.020], pos, rot, 'fm_halo_glint');
  }

  // ---- scepter arm (+X) ----
  limb(Steel, [0.235, 0.0, 0.885], [0.325, -0.055, 0.765], 0.072, 0.060, 6, 'fm_uarm_s');
  limb(Steel, [0.325, -0.055, 0.765], [0.315, -0.135, 0.845], 0.058, 0.050, 6, 'fm_farm_s');
  limb(Frost, [0.321, -0.075, 0.790], [0.317, -0.115, 0.825], 0.066, 0.060, 6, 'fm_bracer_s');
  icoAt(Bone, [0.046, 0.050, 0.048], [0.315, -0.148, 0.848], null, 1, 'fm_hand_s');

  // ---- casting arm (-X) with open bony palm + floating ice shard ----
  limb(Steel, [-0.235, 0.0, 0.885], [-0.305, -0.035, 0.745], 0.072, 0.060, 6, 'fm_uarm_c');
  limb(Steel, [-0.305, -0.035, 0.745], [-0.315, -0.150, 0.655], 0.058, 0.050, 6, 'fm_farm_c');
  limb(Frost, [-0.308, -0.065, 0.715], [-0.313, -0.120, 0.675], 0.066, 0.060, 6, 'fm_bracer_c');
  icoAt(Bone, [0.048, 0.052, 0.044], [-0.317, -0.165, 0.648], null, 1, 'fm_hand_c');
  octa(Ice, [0.030, 0.028, 0.070], [-0.330, -0.200, 0.775], [0.12, 0.15, 0.25], 'fm_float_shard');
  octa(Glow, [0.014, 0.019, 0.022], [-0.330, -0.200, 0.775], [0.12, 0.15, 0.25], 'fm_float_glint');
  octa(Ice, [0.016, 0.014, 0.032], [-0.272, -0.215, 0.722], [0.30, 0.0, 0.40], 'fm_float_shard_s');

  // ---- ornate ice scepter (planted, crystal head with glow core) ----
  const sx0 = 0.315, sy0 = -0.155;
  limb(Frost, [sx0, sy0, 0.10], [sx0, sy0, 0.0], 0.028, 0.004, 6, 'fm_staff_ferrule');
  limb(Steel, [sx0, sy0, 0.06], [sx0, sy0, 1.035], 0.022, 0.019, 6, 'fm_staff_shaft');
  limb(Frost, [sx0, sy0, 0.805], [sx0, sy0, 0.835], 0.029, 0.029, 6, 'fm_staff_band1');
  limb(Frost, [sx0, sy0, 0.870], [sx0, sy0, 0.900], 0.029, 0.029, 6, 'fm_staff_band2');
  ringLoft(Frost, [
    { z: 1.005, rx: 0.034, ry: 0.034, cx: sx0, cy: sy0 },
    { z: 1.035, rx: 0.058, ry: 0.058, cx: sx0, cy: sy0 },
    { z: 1.062, rx: 0.030, ry: 0.030, cx: sx0, cy: sy0 },
  ], 8, false, 'fm_staff_collar');
  for (const sx of [-1, 1]) {
    crystal(Ice, [sx0 + sx * 0.034, sy0, 1.040], [sx0 + sx * 0.074, sy0, 1.066], 0.018, 4, 'fm_staff_star_x');
    crystal(Ice, [sx0, sy0 + sx * 0.034, 1.040], [sx0, sy0 + sx * 0.074, 1.066], 0.018, 4, 'fm_staff_star_y');
  }
  for (let k = 0; k < 4; k++) {
    const a = rad(45 + k * 90);
    limb(Frost, [sx0 + Math.cos(a) * 0.038, sy0 + Math.sin(a) * 0.038, 1.055],
      [sx0 + Math.cos(a) * 0.064, sy0 + Math.sin(a) * 0.064, 1.128], 0.012, 0.006, 4, 'fm_staff_prong');
  }
  octa(Ice, [0.056, 0.056, 0.090], [sx0, sy0, 1.095], [0, 0, Math.PI / 4], 'fm_staff_crystal');
  octa(Glow, [0.064, 0.064, 0.032], [sx0, sy0, 1.095], [0, 0, Math.PI / 4], 'fm_staff_core');
  limb(Frost, [sx0 - 0.045, sy0 - 0.01, 1.010], [sx0 - 0.070, sy0 - 0.01, 0.955], 0.007, 0.007, 4, 'fm_staff_chain');
  octa(Ice, [0.018, 0.018, 0.034], [sx0 - 0.070, sy0 - 0.01, 0.928], null, 'fm_staff_charm');
}

// ===========================================================================
// MINI 2: mini_night_ranger -- generic moonlit shadow scout
// Charcoal + deep indigo hooded scout, slate face mask/scarf (no silver hair),
// layered slate/charcoal feathered mantle, light asymmetric cloak with a big
// silver crescent emblem on the back, compact dark recurve bow in the off
// hand + curved silver dagger in the main hand, sheathed second dagger,
// moon-fletched quiver, crescent chest pendant.
// ===========================================================================

function buildNightRanger() {
  const Charcoal = makeMat('NR_Charcoal', '#232932', 0.86, 0.0);
  const Indigo = makeMat('NR_Indigo', '#1d4154', 0.74, 0.0);
  const Silver = makeMat('NR_Silver', '#a8b5c3', 0.34, 0.78);
  const Leather = makeMat('NR_Leather', '#4a3427', 0.74, 0.05);
  const Slate = makeMat('NR_Slate', '#48565f', 0.84, 0.0);
  const Moon = makeMat('NR_Moon', '#7fb6d6', 0.30, 0.0, '#7fd8ff', 1.8);
  const Skin = makeMat('NR_Skin', '#c9956f', 0.70, 0.0);

  // ---- wrapped leather boots + charcoal trousers ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.108, 0.205, 0.092], [sx * 0.098, -0.03, 0.046], [0, 0, sx * 0.07], 0.020, 'nr_boot');
    boxAt(Slate, [0.086, 0.058, 0.045], [sx * 0.101, -0.126, 0.036], [0, 0, sx * 0.07], 0, 'nr_toecap');
    boxAt(Leather, [0.118, 0.155, 0.05], [sx * 0.094, 0.005, 0.115], [0, 0, sx * 0.07], 0, 'nr_boot_cuff');
    boxAt(Silver, [0.034, 0.018, 0.034], [sx * 0.093, -0.066, 0.222], null, 0, 'nr_boot_buckle');
    limb(Charcoal, [sx * 0.094, 0.005, 0.10], [sx * 0.086, 0.0, 0.37], 0.060, 0.070, 6, 'nr_leg');
  }
  // single leather knee pad (+X)
  icoAt(Leather, [0.052, 0.046, 0.046], [0.088, -0.055, 0.365], null, 1, 'nr_knee');
  icoAt(Silver, [0.018, 0.012, 0.018], [0.088, -0.098, 0.365], null, 1, 'nr_knee_stud');

  // ---- indigo tunic skirt, charcoal side tassets, front tabard ----
  ringLoft(Indigo, [
    { z: 0.400, rx: 0.185, ry: 0.148 },
    { z: 0.470, rx: 0.175, ry: 0.140 },
    { z: 0.550, rx: 0.160, ry: 0.128 },
    { z: 0.612, rx: 0.145, ry: 0.115 },
  ], 8, false, 'nr_skirt');
  for (const sx of [-1, 1]) {
    boxAt(Charcoal, [0.050, 0.165, 0.25], [sx * 0.188, 0.0, 0.46], [0, sx * 0.10, 0], 0, 'nr_tasset');
  }
  const tabR = [-0.10, 0, 0];
  boxAt(Indigo, [0.105, 0.030, 0.30], [0, -0.145, 0.43], tabR, 0, 'nr_tabard');
  boxAt(Silver, [0.110, 0.032, 0.024], [0, -0.165, 0.284], tabR, 0, 'nr_tabard_hem');
  octa(Silver, [0.022, 0.012, 0.042], [0, -0.171, 0.40], tabR, 'nr_tabard_emblem');
  octa(Moon, [0.009, 0.012, 0.018], [0, -0.179, 0.40], tabR, 'nr_tabard_glint');

  // ---- belt, buckle, pouch ----
  ringLoft(Leather, [
    { z: 0.565, rx: 0.162, ry: 0.128 },
    { z: 0.612, rx: 0.170, ry: 0.134 },
  ], 8, false, 'nr_belt');
  boxAt(Silver, [0.060, 0.028, 0.052], [0, -0.142, 0.588], null, 0, 'nr_buckle');
  octa(Moon, [0.014, 0.012, 0.016], [0, -0.160, 0.588], null, 'nr_buckle_gem');
  boxAt(Leather, [0.085, 0.060, 0.090], [0.150, -0.080, 0.535], [0, 0, 0.35], 0.014, 'nr_pouch_r');

  // ---- indigo torso with slate cloth wraps + leather X harness + studs ----
  ringLoft(Indigo, [
    { z: 0.600, rx: 0.146, ry: 0.116 },
    { z: 0.670, rx: 0.158, ry: 0.122 },
    { z: 0.770, rx: 0.180, ry: 0.132 },
    { z: 0.825, rx: 0.155, ry: 0.115 },
    { z: 0.860, rx: 0.100, ry: 0.088 },
  ], 8, false, 'nr_torso');
  ringLoft(Slate, [
    { z: 0.622, rx: 0.152, ry: 0.120 },
    { z: 0.658, rx: 0.160, ry: 0.125 },
  ], 8, false, 'nr_wrap1');
  ringLoft(Slate, [
    { z: 0.684, rx: 0.166, ry: 0.128 },
    { z: 0.724, rx: 0.175, ry: 0.133 },
  ], 8, false, 'nr_wrap2');
  beam(Leather, [0.130, -0.126, 0.822], [-0.085, -0.128, 0.606], 0.044, 0.026, 0.008, 'nr_strap_a');
  beam(Leather, [-0.130, -0.126, 0.822], [0.085, -0.128, 0.606], 0.044, 0.026, 0.008, 'nr_strap_b');
  icoAt(Silver, [0.014, 0.012, 0.014], [0.100, -0.140, 0.790], null, 1, 'nr_strap_stud_a');
  icoAt(Silver, [0.014, 0.012, 0.014], [-0.060, -0.140, 0.655], null, 1, 'nr_strap_stud_b');

  // ---- crescent-moon + moonstone chest pendant ----
  limb(Silver, [0, -0.128, 0.840], [0, -0.152, 0.778], 0.007, 0.007, 4, 'nr_pendant_chain');
  arcM(Silver, 5, 0.054, 0.022, 0.022, rad(200), rad(340), Matrix.Translation([0, -0.160, 0.722]), 'nr_pendant_crescent');
  octa(Moon, [0.020, 0.015, 0.024], [0, -0.170, 0.742], null, 'nr_pendant_moon');

  // ---- layered feathered mantle over the shoulders (slate over charcoal over indigo) ----
  for (const sx of [-1, 1]) {
    // upper slate feather layer
    feather(Slate, [sx * 0.080, -0.082, 0.882], [sx * 0.262, -0.135, 0.790], 0.046, 0.013, 'nr_feather_s1', [0, 1, 0]);
    feather(Slate, [sx * 0.086, 0.000, 0.888], [sx * 0.300, 0.005, 0.762], 0.050, 0.014, 'nr_feather_s2', [0, 1, 0]);
    feather(Slate, [sx * 0.080, 0.078, 0.882], [sx * 0.258, 0.140, 0.785], 0.046, 0.013, 'nr_feather_s3', [0, 1, 0]);
    // lower charcoal feather layer (longer, draping)
    feather(Charcoal, [sx * 0.150, -0.060, 0.848], [sx * 0.322, -0.105, 0.712], 0.048, 0.014, 'nr_feather_c1', [0, 1, 0]);
    feather(Charcoal, [sx * 0.150, 0.060, 0.848], [sx * 0.318, 0.118, 0.708], 0.048, 0.014, 'nr_feather_c2', [0, 1, 0]);
    // indigo accent feather near the neck
    feather(Indigo, [sx * 0.058, -0.070, 0.898], [sx * 0.165, -0.115, 0.848], 0.030, 0.012, 'nr_feather_a', [0, 1, 0]);
    // metallic feather epaulette accent
    feather(Silver, [sx * 0.105, 0.000, 0.898], [sx * 0.235, 0.000, 0.870], 0.018, 0.013, 'nr_feather_silver', [0, 1, 0]);
  }

  // ---- pointed charcoal hood + peaked brow arch ----
  limb(Charcoal, [0, 0.005, 0.84], [0, 0.0, 0.90], 0.085, 0.080, 6, 'nr_neck');
  icoAt(Charcoal, [0.150, 0.150, 0.122], [0, 0.035, 0.945], null, 2, 'nr_hood');
  limb(Charcoal, [0.0, 0.078, 1.012], [0.040, 0.185, 1.034], 0.050, 0.010, 4, 'nr_hood_peak');
  for (const sx of [-1, 1]) {
    boxAt(Charcoal, [0.132, 0.072, 0.052], [sx * 0.062, -0.098, 1.012], [0.20, sx * 0.42, 0], 0, 'nr_hood_brow');
    boxAt(Charcoal, [0.042, 0.110, 0.160], [sx * 0.113, -0.030, 0.936], [0, 0, -sx * 0.14], 0, 'nr_hood_side');
  }
  boxAt(Charcoal, [0.055, 0.070, 0.055], [0, -0.106, 1.034], [0.22, 0, 0], 0, 'nr_hood_brow_c');

  // ---- eye slit (warm skin) + shadowed sockets + small moonlit eyes ----
  boxAt(Skin, [0.136, 0.056, 0.054], [0, -0.096, 0.962], [-0.04, 0, 0], 0, 'nr_eyeband');
  for (const sx of [-1, 1]) {
    boxAt(Charcoal, [0.044, 0.020, 0.028], [sx * 0.042, -0.120, 0.967], [0, -sx * 0.26, 0], 0, 'nr_eyesocket');
    icoAt(Moon, [0.013, 0.009, 0.0095], [sx * 0.042, -0.133, 0.963], null, 1, 'nr_eye');
  }
  // slate cloth mask over nose/mouth + bridge + silver side clasp
  icoAt(Slate, [0.108, 0.088, 0.064], [0, -0.075, 0.893], null, 2, 'nr_mask');
  boxAt(Slate, [0.036, 0.042, 0.095], [0, -0.124, 0.930], [-0.16, 0, 0], 0, 'nr_mask_bridge');
  icoAt(Silver, [0.016, 0.014, 0.018], [0.100, -0.070, 0.905], null, 1, 'nr_mask_clasp');

  // ---- slate scarf cowl + trailing tail ----
  ringLoft(Slate, [
    { z: 0.815, rx: 0.150, ry: 0.125 },
    { z: 0.850, rx: 0.172, ry: 0.142 },
    { z: 0.880, rx: 0.148, ry: 0.126 },
    { z: 0.905, rx: 0.112, ry: 0.100 },
  ], 8, false, 'nr_scarf');
  ribbon(Slate, [
    [-0.135, 0.075, 0.855],
    [-0.185, 0.145, 0.800],
    [-0.225, 0.200, 0.720],
    [-0.250, 0.235, 0.620],
  ], [0.048, 0.052, 0.048, 0.032], 0.012, [0.75, 0.66, 0], 'nr_scarf_tail');

  // ---- asymmetric light cloak: charcoal main + indigo outer side panel + tatters ----
  const cloakC = [
    [-0.020, 0.120, 0.860],
    [-0.030, 0.152, 0.720],
    [-0.045, 0.180, 0.550],
    [-0.058, 0.200, 0.380],
    [-0.070, 0.214, 0.262],
  ];
  ribbon(Charcoal, cloakC, [0.170, 0.200, 0.225, 0.230, 0.212], 0.016, [1, 0, 0], 'nr_cloak');
  ribbon(Indigo, [
    [0.070, 0.130, 0.850],
    [0.110, 0.163, 0.720],
    [0.145, 0.193, 0.550],
    [0.172, 0.214, 0.380],
    [0.188, 0.228, 0.262],
  ], [0.090, 0.105, 0.118, 0.112, 0.098], 0.014, [1, 0, 0], 'nr_cloak_side');
  const tatters = [
    [-0.240, 0.220, 0.135], [-0.130, 0.222, 0.100], [-0.020, 0.224, 0.140],
  ];
  for (let i = 0; i < tatters.length; i++) {
    crystal(Charcoal, [tatters[i][0], 0.214, 0.285], tatters[i], 0.056, 4, 'nr_cloak_tatter');
  }
  const tattersI = [
    [0.105, 0.232, 0.148, 0.042], [0.190, 0.232, 0.108, 0.046], [0.262, 0.230, 0.158, 0.036],
  ];
  for (let i = 0; i < tattersI.length; i++) {
    crystal(Indigo, [tattersI[i][0], 0.228, 0.285], [tattersI[i][0], tattersI[i][1], tattersI[i][2]], tattersI[i][3], 4, 'nr_cloak_tatter_i');
  }
  // silver crescent emblem + moonstone star on the back of the cloak
  arcM(Silver, 5, 0.085, 0.030, 0.022, rad(55), rad(305), Matrix.Translation([-0.080, 0.196, 0.630]), 'nr_back_crescent');
  octa(Moon, [0.024, 0.014, 0.032], [-0.016, 0.202, 0.630], null, 'nr_back_star');
  // shoulder clasps
  for (const sx of [-1, 1]) {
    boxAt(Silver, [0.050, 0.030, 0.050], [sx * 0.155, 0.090, 0.885], [0, 0, sx * 0.4], 0, 'nr_cloak_clasp');
  }

  // ---- moon-fletched quiver on the back ----
  limb(Leather, [0.130, 0.235, 0.420], [0.215, 0.205, 0.745], 0.048, 0.056, 6, 'nr_quiver');
  limb(Silver, [0.208, 0.206, 0.715], [0.220, 0.203, 0.757], 0.064, 0.064, 6, 'nr_quiver_rim');
  limb(Indigo, [0.166, 0.222, 0.568], [0.176, 0.218, 0.605], 0.059, 0.060, 6, 'nr_quiver_band');
  limb(Leather, [0.212, 0.200, 0.730], [0.236, 0.188, 0.878], 0.007, 0.007, 4, 'nr_arrow1');
  boxAt(Moon, [0.024, 0.013, 0.050], [0.230, 0.191, 0.846], [0.22, 0, 0.12], 0, 'nr_fletch1');
  limb(Leather, [0.198, 0.196, 0.730], [0.190, 0.186, 0.892], 0.007, 0.007, 4, 'nr_arrow2');
  boxAt(Moon, [0.024, 0.013, 0.050], [0.191, 0.186, 0.862], [0.05, 0, 0.05], 0, 'nr_fletch2');
  limb(Leather, [0.224, 0.192, 0.720], [0.276, 0.176, 0.856], 0.007, 0.007, 4, 'nr_arrow3');
  boxAt(Moon, [0.022, 0.013, 0.046], [0.268, 0.178, 0.830], [0.10, 0, 0.45], 0, 'nr_fletch3');

  // ---- sheathed second dagger on the left hip (-X) ----
  limb(Leather, [-0.180, -0.040, 0.500], [-0.250, -0.120, 0.360], 0.028, 0.016, 6, 'nr_sheath');
  octa(Silver, [0.020, 0.020, 0.036], [-0.253, -0.124, 0.348], [0.45, -0.5, 0], 'nr_sheath_chape');
  limb(Leather, [-0.174, -0.035, 0.497], [-0.150, 0.015, 0.578], 0.022, 0.026, 6, 'nr_sheath_grip');
  icoAt(Silver, [0.023, 0.023, 0.024], [-0.148, 0.020, 0.588], null, 1, 'nr_sheath_pommel');
  beam(Silver, [-0.205, 0.000, 0.505], [-0.148, -0.052, 0.500], 0.030, 0.026, 0.006, 'nr_sheath_guard');

  // ---- off arm (-X) holding compact dark recurve bow ----
  limb(Charcoal, [-0.180, 0.0, 0.800], [-0.265, -0.030, 0.700], 0.062, 0.052, 6, 'nr_uarm_l');
  limb(Indigo, [-0.265, -0.030, 0.700], [-0.305, -0.115, 0.652], 0.050, 0.043, 6, 'nr_farm_l');
  limb(Leather, [-0.277, -0.060, 0.682], [-0.300, -0.105, 0.658], 0.055, 0.050, 6, 'nr_bracer_l');
  limb(Silver, [-0.290, -0.085, 0.669], [-0.296, -0.095, 0.664], 0.058, 0.057, 6, 'nr_bracer_band_l');
  icoAt(Leather, [0.046, 0.050, 0.048], [-0.335, -0.148, 0.642], null, 1, 'nr_hand_l');

  const by = -0.172;
  const bowPts = [
    [-0.275, by, 0.928],
    [-0.312, by, 0.888],
    [-0.358, by, 0.802],
    [-0.375, by, 0.700],
    [-0.375, by, 0.582],
    [-0.358, by, 0.482],
    [-0.312, by, 0.396],
    [-0.275, by, 0.356],
  ];
  tubePolyline(Charcoal, bowPts, [0.011, 0.017, 0.021, 0.024, 0.024, 0.021, 0.017, 0.011], 5, [0, 1, 0], 'nr_bow');
  for (const tz of [0.930, 0.354]) {
    icoAt(Silver, [0.018, 0.018, 0.030], [-0.275, by, tz], null, 1, 'nr_bow_tip');
  }
  limb(Silver, [-0.343, by, 0.826], [-0.353, by, 0.796], 0.026, 0.026, 5, 'nr_bow_collar_t');
  limb(Silver, [-0.353, by, 0.488], [-0.343, by, 0.458], 0.026, 0.026, 5, 'nr_bow_collar_b');
  limb(Leather, [-0.375, by, 0.578], [-0.375, by, 0.704], 0.031, 0.031, 6, 'nr_bow_grip');
  limb(Silver, [-0.275, by, 0.926], [-0.275, by, 0.356], 0.005, 0.005, 4, 'nr_bow_string');

  // ---- main arm (+X) thrust forward with slimmer curved silver dagger ----
  limb(Charcoal, [0.185, 0.0, 0.800], [0.270, -0.055, 0.700], 0.062, 0.052, 6, 'nr_uarm_r');
  limb(Indigo, [0.270, -0.055, 0.700], [0.208, -0.180, 0.704], 0.052, 0.044, 6, 'nr_farm_r');
  limb(Leather, [0.250, -0.088, 0.701], [0.210, -0.176, 0.704], 0.056, 0.048, 6, 'nr_bracer_r');
  icoAt(Leather, [0.048, 0.050, 0.048], [0.180, -0.226, 0.706], null, 1, 'nr_hand_r');

  const G = [0.180, -0.292, 0.752];
  const Mb = frameMatrix(G, [0.04, -0.40, 0.90], [1, 0, 0]);
  diamondBlade(Silver, [
    { z: 0.000, hw: 0.028, ht: 0.009, cx: -0.004 },
    { z: 0.050, hw: 0.038, ht: 0.010, cx: 0.004 },
    { z: 0.130, hw: 0.030, ht: 0.008, cx: 0.020 },
    { z: 0.215, hw: 0.004, ht: 0.003, cx: 0.046 },
  ], Mb, 'nr_dagger_blade');
  limb(Leather, [0.175, -0.222, 0.702], [0.180, -0.290, 0.748], 0.022, 0.025, 6, 'nr_dagger_grip');
  icoAt(Silver, [0.023, 0.023, 0.023], [0.172, -0.207, 0.692], null, 1, 'nr_dagger_pommel');
  beam(Silver, [0.133, -0.281, 0.760], [0.232, -0.302, 0.744], 0.034, 0.028, 0.008, 'nr_dagger_guard');
  octa(Moon, [0.015, 0.014, 0.017], tf(Mb, [0.0, -0.010, 0.004]), [0, 0, 0], 'nr_dagger_gem');
}

// ---------------------------------------------------------------------------
// Validation / export / QA stage
// ---------------------------------------------------------------------------

const SPECS = {
  frost_monarch: { name: 'mini_frost_monarch', height: [1.10, 1.22], fn: buildFrostMonarch },
  night_ranger: { name: 'mini_night_ranger', height: [0.92, 1.08], fn: buildNightRanger },
};

async function finalizeAndValidate(key) {
  const spec = SPECS[key];
  if (!parts.length) throw new Error(`${spec.name}: no parts`);
  const root = D.objects.new(spec.name, D.meshes.new(spec.name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(spec.name);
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
    const c3 = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c3[k] < mn[k]) mn[k] = c3[k];
      if (c3[k] > mx[k]) mx[k] = c3[k];
    }
  }
  if (tris > 2800) throw new Error(`${spec.name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${spec.name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${spec.name}: not grounded at Z=0 (min z ${mn[2]})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${spec.name}: height ${mx[2]} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) throw new Error(`${spec.name}: footprint exceeds +-0.42 (${mn} .. ${mx})`);
  // exported glTF is Y-up rotated: facing Blender -Y = Godot +Z
  return {
    key, ob, tris, verts: mesh.vertices.length, materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
  };
}

async function buildStage() {
  clearAll();
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 32;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 480;
  C.scene.render.resolution_y = 480;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('MiniQaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'MiniQaIterGround';
  const gm = makeMat('MiniQaIterGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);

  const addArea = (name, loc, target, energy, color, size) => {
    bpy.ops.object.light_add({ type: 'AREA', location: loc });
    const l = C.active_object;
    l.name = name;
    l.data.energy = energy;
    l.data.color = color;
    l.data.size = size;
    l.rotation_euler = Vector(target).sub(Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return l;
  };
  addArea('MiniQaKey', [1.9, -2.5, 2.9], [0, 0, 0.5], 190, [1.0, 0.87, 0.72], 2.4);
  addArea('MiniQaFill', [-2.4, -1.4, 1.8], [0, 0, 0.5], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('MiniQaRim', [-1.5, 2.5, 2.4], [0, 0, 0.55], 150, [0.72, 0.84, 1.0], 1.6);
}

async function renderSheet(key, zmax) {
  const s = zmax / 1.02;
  const tz = zmax * 0.5;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - 4-Angle Cycles QA (iterate)`,
    views,
  });
  return {
    path: sheet.path,
    width: sheet.width,
    height: sheet.height,
    elapsed_ms: sheet.elapsed_ms,
    warnings: sheet.warnings || [],
  };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

await ba.session.reset({});
await buildStage();

const KEYS = ['frost_monarch', 'night_ranger'];
const results = [];

// Pass 1: build + validate (and export) each mini, render QA, clean up.
for (const key of KEYS) {
  const spec = SPECS[key];
  parts = [];
  heroMats = [];
  try {
    spec.fn();
    const st = await finalizeAndValidate(key);
    const exp = await ba.asset.export({
      path: `${MODEL_DIR}/${spec.name}.glb`,
      format: 'GLB',
      objects: [st.ob.name],
      apply_modifiers: true,
    });
    const sheet = await renderSheet(key, st.bounds.max[2]);
    results.push({
      key,
      name: spec.name,
      tris: st.tris,
      verts: st.verts,
      materials: st.materials,
      bounds: st.bounds,
      height: st.bounds.max[2],
      export: {
        path: exp.path,
        bytes: exp.bytes,
        glb_triangles: exp.gltf ? exp.gltf.triangles : null,
        glb_materials: exp.gltf ? exp.gltf.materials : null,
        glb_primitives: exp.gltf ? exp.gltf.primitives : null,
      },
      sheet,
    });
  } finally {
    // Remove this mini's joined object + orphan data, keep QA stage.
    const objs = Array.from(D.objects);
    for (let i = 0; i < objs.length; i++) {
      const o = objs[i];
      if (['MiniQaIterGround', 'MiniQaKey', 'MiniQaFill', 'MiniQaRim'].indexOf(o.name) === -1) {
        try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
      }
    }
    const meshes = Array.from(D.meshes);
    for (let i = 0; i < meshes.length; i++) {
      if (meshes[i].users === 0) {
        try { D.meshes.remove(meshes[i]); } catch (e) {}
      }
    }
  }
}

return { minis: results };
