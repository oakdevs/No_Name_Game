// Baku Psychoscript: builds 5 unique stylized low-poly 3D tabletop miniatures
// for fantasy_bestiary roster characters (single joined multi-material GLB each,
// <= 2800 tris, <= 7 materials, <= +-0.42 footprint, facing Blender -Y, feet at Z=0)
// and renders a 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-best-a \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_bestiary_a.js
//
// Optional fast geometry/validation pass (skips Cycles renders):
//   ... script --params '{"fast":true}' ...
//
// Outputs:
//   assets/models/units/mini_thrain.glb      (dwarf Ironbreaker, infantry 0.92..1.08)
//   assets/models/units/mini_aldric.glb      (mounted paladin, mounted 1.10..1.22)
//   assets/models/units/mini_krex.glb        (lizardman vanguard, infantry 0.92..1.08)
//   assets/models/units/mini_rattlebones.glb (brittle skeleton soldier, infantry 0.92..1.08)
//   assets/models/units/mini_boneguard.glb   (elite skeletal guard, infantry 0.92..1.08)
//   /tmp/baku_qa/sheet_mini_<key>.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const P = (typeof params !== 'undefined' && params) ? params : {};
const FAST = !!P.fast;
const ONLY = Array.isArray(P.only) ? P.only : null;

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let curMats = [];
let parts = [];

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
  curMats.push(m);
  return m;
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
  for (let i = 0; i < curMats.length; i++) {
    try { D.materials.remove(curMats[i]); } catch (e) {}
  }
  curMats = [];
  parts = [];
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

// Deformed unit cube stretched to `size`, rotated and positioned.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function box(mat, size, loc, rot, bevel, name) {
  return shape(mat, size, loc, rot, null, bevel, name);
}

const dTaperTop = (tx, ty) => (c) => {
  if (c.z > 0) { c.x *= tx; c.y *= ty; }
};
const dTaperBot = (tx, ty) => (c) => {
  if (c.z < 0) { c.x *= tx; c.y *= ty; }
};

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([size[0], size[1], size[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function coneAt(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot || [0, 0, 0], null));
  ob.data.update();
  return register(ob, mat, name);
}

// Limb / cylinder from p1 (radius r1) to p2 (radius r2).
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

function cylBetween(mat, sides, r1, r2, p1, p2, name) {
  return limb(mat, p1, p2, r1, r2, sides, name);
}

// Strut from p1 to p2: length along axis, thickness `d` (local Y), width `w` (local Z).
function strut(mat, p1, p2, w, d, bevel, name, upHint) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const ex = axis.div(len);
  let hint = Vector(upHint || [0, 0, 1]);
  if (Math.abs(ex.dot(hint)) > 0.95) hint = Vector([0, 1, 0]);
  let ez = hint.sub(ex.mul(hint.dot(ex)));
  if (ez.length < 1e-4) { hint = new Vector([1, 0, 0]); ez = hint.sub(ex.mul(hint.dot(ex))); }
  ez = ez.div(ez.length);
  const ey = ez.cross(ex);
  ey.normalize();
  const mid = a.add(b).div(2);
  const M = Matrix([
    [ex.x * len, ey.x * d, ez.x * w, mid.x],
    [ex.y * len, ey.y * d, ez.y * w, mid.y],
    [ex.z * len, ey.z * d, ez.z * w, mid.z],
    [0, 0, 0, 1],
  ]);
  return boxWithM(mat, [1, 1, 1], M, bevel, name);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot || [0, 0, 0], radii));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

function icoWithM(mat, radii, M, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  ob.data.transform(M.matmul(S));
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

// Sagittal fin: polygon in world YZ plane at world X = x, extruded along X.
function finYZ(mat, x, ptsYZ, thickness, bevel, name) {
  return extrudePoly(mat, ptsYZ, thickness, TRS([x, 0, 0], [0, 0, Math.PI / 2], null), bevel || 0, name);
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

// Tube along a polyline with triangulated fan caps. radii: number or array.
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
  const c0 = verts.length;
  verts.push(pts[0].slice());
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([ringIdx[0] + s2, ringIdx[0] + s, c0]);
  }
  const cN = verts.length;
  verts.push(pts[n - 1].slice());
  const AN = ringIdx[n - 1];
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([AN + s, AN + s2, cN]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
}

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...],
// halfThick: number, widthDirs: constant [x,y,z].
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
    let w = new Vector(widthDirs);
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

// ---------------------------------------------------------------------------
// 1. THRAIN — stout dwarf Ironbreaker: forged blue-steel plate, horned helm
//    with red crest, huge braided red-bronze beard, great war-hammer, round shield
// ---------------------------------------------------------------------------

function buildThrain() {
  const Steel = makeMat('ThrainSteel', '#8ea0b6', 0.33, 0.82);
  const DarkSteel = makeMat('ThrainDarkSteel', '#4b5668', 0.45, 0.72);
  const Bronze = makeMat('ThrainBronze', '#cc8f3c', 0.32, 0.80);
  const Beard = makeMat('ThrainBeard', '#c8511f', 0.72, 0.0);
  const Horn = makeMat('ThrainHorn', '#e6d9b8', 0.55, 0.0);
  const Red = makeMat('ThrainRed', '#9a2a22', 0.72, 0.0);
  const Skin = makeMat('ThrainSkin', '#e2a476', 0.62, 0.0);

  // ---- stout armored legs / boots ----
  for (const sx of [-1, 1]) {
    box(DarkSteel, [0.155, 0.24, 0.115], [sx * 0.135, -0.04, 0.0575], [0, 0, sx * 0.08], 0.022, 'th_boot');
    box(Steel, [0.125, 0.095, 0.07], [sx * 0.135, -0.145, 0.055], [0, 0, sx * 0.08], 0, 'th_toecap');
    limb(Steel, [sx * 0.135, -0.015, 0.31], [sx * 0.135, -0.03, 0.10], 0.082, 0.072, 8, 'th_greave');
    icoAt(Steel, [0.074, 0.070, 0.060], [sx * 0.135, -0.04, 0.315], null, 1, 'th_knee');
    icoAt(Bronze, [0.032, 0.028, 0.032], [sx * 0.135, -0.108, 0.315], null, 1, 'th_knee_stud');
    limb(DarkSteel, [sx * 0.118, 0.0, 0.47], [sx * 0.135, -0.012, 0.31], 0.094, 0.078, 8, 'th_thigh');
  }

  // ---- faulds / armored skirt with bronze hem and red tabard ----
  ringLoft(Steel, [
    { z: 0.335, rx: 0.225, ry: 0.175, cy: 0.005 },
    { z: 0.41, rx: 0.21, ry: 0.165, cy: 0.005 },
    { z: 0.49, rx: 0.195, ry: 0.155, cy: 0.005 },
  ], 10, false, 'th_faulds');
  ringLoft(Bronze, [
    { z: 0.322, rx: 0.229, ry: 0.179, cy: 0.005 },
    { z: 0.352, rx: 0.227, ry: 0.177, cy: 0.005 },
  ], 10, false, 'th_fauld_trim');
  box(Red, [0.15, 0.03, 0.245], [0, -0.168, 0.315], [0.08, 0, 0], 0.008, 'th_tabard');
  box(Bronze, [0.156, 0.032, 0.032], [0, -0.183, 0.202], [0.08, 0, 0], 0, 'th_tabard_trim');
  box(Bronze, [0.05, 0.034, 0.05], [0, -0.184, 0.30], [0.06, 0.785, 0], 0, 'th_tabard_emblem');

  // ---- barrel breastplate + bronze belt ----
  ringLoft(Steel, [
    { z: 0.455, rx: 0.198, ry: 0.158, cy: 0.005 },
    { z: 0.545, rx: 0.238, ry: 0.185, cy: 0.0 },
    { z: 0.655, rx: 0.248, ry: 0.19, cy: 0.0 },
    { z: 0.735, rx: 0.218, ry: 0.162, cy: 0.0 },
    { z: 0.778, rx: 0.135, ry: 0.112, cy: 0.0 },
  ], 10, false, 'th_breastplate');
  ringLoft(Bronze, [
    { z: 0.452, rx: 0.205, ry: 0.164, cy: 0.004 },
    { z: 0.492, rx: 0.214, ry: 0.170, cy: 0.004 },
  ], 10, false, 'th_belt');
  box(Bronze, [0.07, 0.03, 0.07], [0, -0.162, 0.472], [0, 0.785, 0], 0, 'th_buckle');
  ringLoft(DarkSteel, [
    { z: 0.768, rx: 0.105, ry: 0.095 },
    { z: 0.802, rx: 0.090, ry: 0.084 },
  ], 8, false, 'th_collar');

  // ---- huge layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.118, 0.142, 0.105], [sx * 0.258, 0.0, 0.758], null, 2, 'th_pauldron_top');
    box(Steel, [0.15, 0.235, 0.085], [sx * 0.294, 0.0, 0.685], [0, sx * 0.42, 0], 0.022, 'th_pauldron_low');
    box(Bronze, [0.16, 0.243, 0.03], [sx * 0.312, 0.0, 0.636], [0, sx * 0.42, 0], 0, 'th_pauldron_trim');
    icoAt(Bronze, [0.036, 0.042, 0.038], [sx * 0.258, 0.0, 0.838], null, 1, 'th_pauldron_stud');
  }

  // ---- arms ----
  limb(Steel, [-0.25, 0.0, 0.705], [-0.302, -0.045, 0.60], 0.072, 0.060, 8, 'th_uarm_r');
  limb(Steel, [-0.302, -0.045, 0.60], [-0.295, -0.135, 0.53], 0.064, 0.056, 8, 'th_farm_r');
  icoAt(Bronze, [0.072, 0.070, 0.070], [-0.302, -0.045, 0.598], null, 1, 'th_elbow_r');
  box(Steel, [0.088, 0.09, 0.088], [-0.295, -0.145, 0.52], null, 0.018, 'th_hand_r');
  limb(Steel, [0.25, 0.0, 0.705], [0.305, -0.035, 0.60], 0.072, 0.060, 8, 'th_uarm_l');
  limb(Steel, [0.305, -0.035, 0.60], [0.272, -0.128, 0.555], 0.064, 0.056, 8, 'th_farm_l');
  icoAt(Bronze, [0.072, 0.070, 0.070], [0.305, -0.035, 0.598], null, 1, 'th_elbow_l');
  box(Steel, [0.085, 0.085, 0.085], [0.266, -0.148, 0.548], null, 0.018, 'th_hand_l');

  // ---- great war-hammer (right hand, butt near ground, rune head aloft) ----
  const hx = -0.295, hy = -0.155;
  cylBetween(DarkSteel, 8, 0.026, 0.024, [hx, hy + 0.02, 0.035], [hx, hy, 0.895], 'th_hammer_haft');
  coneAt(Bronze, 8, 0.036, 0.026, 0.055, [hx, hy + 0.022, 0.055], null, 'th_hammer_butt');
  cylBetween(Red, 8, 0.031, 0.031, [hx, hy + 0.002, 0.452], [hx, hy - 0.004, 0.59], 'th_hammer_grip');
  box(Steel, [0.185, 0.135, 0.145], [hx, hy, 0.885], [0, 0, 0.04], 0.022, 'th_hammer_head');
  for (const sx of [-1, 1]) {
    box(Bronze, [0.03, 0.148, 0.158], [hx + sx * 0.098, hy, 0.885], [0, 0, 0.04], 0, 'th_hammer_cap');
  }
  box(Bronze, [0.10, 0.03, 0.045], [hx, hy - 0.073, 0.885], [0, 0, 0.04], 0, 'th_hammer_band');
  box(Bronze, [0.075, 0.03, 0.032], [hx, hy - 0.072, 0.885], [0, 0.785, 0.04], 0, 'th_hammer_rune');
  coneAt(Bronze, 4, 0.036, 0.004, 0.065, [hx, hy, 0.978], [0, 0, 0.04], 'th_hammer_top');

  // ---- round shield on left arm ----
  const yaw = 0.25;
  const nx = Math.sin(yaw), ny = -Math.cos(yaw);
  const ux = Math.cos(yaw), uy = Math.sin(yaw);
  const sc = [0.225, -0.195, 0.535];
  coneAt(Steel, 12, 0.17, 0.17, 0.032, [sc[0], sc[1], sc[2]], [Math.PI / 2, 0, yaw], 'th_shield_rim');
  coneAt(Red, 12, 0.143, 0.143, 0.018, [sc[0] + nx * 0.017, sc[1] + ny * 0.017, sc[2]], [Math.PI / 2, 0, yaw], 'th_shield_face');
  icoAt(Bronze, [0.052, 0.052, 0.036], [sc[0] + nx * 0.03, sc[1] + ny * 0.03, sc[2]], [Math.PI / 2, 0, yaw], 1, 'th_shield_boss');
  for (let i = 0; i < 6; i++) {
    const a = (i * Math.PI) / 3 + 0.35;
    const rr = 0.112;
    const px = sc[0] + nx * 0.028 + ux * rr * Math.cos(a);
    const py = sc[1] + ny * 0.028 + uy * rr * Math.cos(a);
    const pz = sc[2] + rr * Math.sin(a);
    box(Bronze, [0.03, 0.022, 0.03], [px, py, pz], [0, 0, yaw], 0, 'th_shield_rivet');
  }

  // ---- head ----
  limb(Skin, [0, -0.005, 0.755], [0, -0.02, 0.80], 0.062, 0.058, 8, 'th_neck');
  icoAt(Skin, [0.108, 0.102, 0.108], [0, -0.025, 0.852], null, 2, 'th_head', true);
  icoAt(Skin, [0.034, 0.04, 0.032], [0, -0.128, 0.842], null, 1, 'th_nose');
  for (const sx of [-1, 1]) {
    icoAt(DarkSteel, [0.02, 0.013, 0.024], [sx * 0.044, -0.114, 0.872], null, 1, 'th_eye');
    box(Beard, [0.056, 0.02, 0.018], [sx * 0.047, -0.113, 0.9], [0, -sx * 0.24, 0], 0, 'th_brow');
  }

  // ---- horned helm: dome + bronze band + red crest + cream horns ----
  icoAt(Steel, [0.122, 0.12, 0.096], [0, -0.005, 0.906], null, 2, 'th_helm_dome', true);
  ringLoft(Bronze, [
    { z: 0.893, rx: 0.129, ry: 0.127, cy: -0.008 },
    { z: 0.928, rx: 0.127, ry: 0.125, cy: -0.008 },
  ], 12, false, 'th_helm_band');
  box(Bronze, [0.05, 0.026, 0.062], [0, -0.128, 0.896], [0, 0.785, 0], 0, 'th_helm_nose');
  icoAt(Steel, [0.02, 0.016, 0.026], [0, -0.144, 0.896], null, 1, 'th_helm_nose_inlay');
  box(Red, [0.042, 0.20, 0.07], [0, 0.005, 0.985], [-0.06, 0, 0], 0, 'th_crest_top');
  box(Red, [0.04, 0.10, 0.08], [0, 0.095, 0.95], [-0.7, 0, 0], 0, 'th_crest_back');
  for (const sx of [-1, 1]) {
    limb(Horn, [sx * 0.098, -0.02, 0.902], [sx * 0.172, -0.032, 0.922], 0.043, 0.034, 6, 'th_horn_a');
    limb(Horn, [sx * 0.172, -0.032, 0.922], [sx * 0.212, -0.062, 0.995], 0.034, 0.018, 6, 'th_horn_b');
    limb(Horn, [sx * 0.212, -0.062, 0.995], [sx * 0.218, -0.088, 1.048], 0.018, 0.003, 6, 'th_horn_c');
    cylBetween(Bronze, 6, 0.048, 0.046, [sx * 0.088, -0.019, 0.902], [sx * 0.114, -0.022, 0.906], 'th_horn_ring');
  }

  // ---- huge red-bronze braided beard with bronze rings ----
  for (const sx of [-1, 1]) {
    limb(Beard, [sx * 0.008, -0.13, 0.826], [sx * 0.086, -0.12, 0.792], 0.034, 0.024, 6, 'th_moustache');
    limb(Beard, [sx * 0.086, -0.12, 0.792], [sx * 0.116, -0.104, 0.75], 0.024, 0.006, 6, 'th_moustache_tip');
  }
  limb(Beard, [0, -0.112, 0.822], [0, -0.184, 0.685], 0.084, 0.064, 8, 'th_beard_mid1');
  limb(Beard, [0, -0.184, 0.685], [0, -0.202, 0.568], 0.064, 0.018, 8, 'th_beard_mid2');
  for (const sx of [-1, 1]) {
    limb(Beard, [sx * 0.062, -0.10, 0.808], [sx * 0.098, -0.172, 0.672], 0.052, 0.038, 7, 'th_beard_side1');
    limb(Beard, [sx * 0.098, -0.172, 0.672], [sx * 0.092, -0.196, 0.558], 0.038, 0.012, 7, 'th_beard_side2');
  }
  const rings = [
    [[0, -0.149, 0.757], [0, -0.158, 0.727], 0.077],
    [[0, -0.17, 0.71], [0, -0.178, 0.682], 0.07],
    [[0, -0.187, 0.663], [0, -0.192, 0.638], 0.062],
    [[-0.083, -0.142, 0.75], [-0.086, -0.15, 0.724], 0.05],
    [[0.083, -0.142, 0.75], [0.086, -0.15, 0.724], 0.05],
  ];
  for (let i = 0; i < rings.length; i++) {
    const rg = rings[i];
    cylBetween(Bronze, 6, rg[2], rg[2], rg[0], rg[1], 'th_beard_ring');
  }
}

// ---------------------------------------------------------------------------
// 2. ALDRIC — Ser Aldric, mounted paladin on an armored white/silver destrier:
//    gilded silver plate, blue/white tabard, winged helm + blue plume,
//    ornate upright lance, gold-rimmed blue kite shield, blue caparison
// ---------------------------------------------------------------------------

function buildAldric() {
  const Silver = makeMat('AldricSilver', '#cdd3dc', 0.26, 0.88);
  const Gold = makeMat('AldricGold', '#e3b448', 0.30, 0.82);
  const Blue = makeMat('AldricBlue', '#2749a0', 0.62, 0.0);
  const White = makeMat('AldricWhite', '#efeae0', 0.55, 0.0);
  const Skin = makeMat('AldricSkin', '#eec0a0', 0.60, 0.0);
  const Hair = makeMat('AldricHair', '#e0bd63', 0.55, 0.0);
  const Dark = makeMat('AldricDark', '#4a3828', 0.72, 0.05);

  // ---- destrier body ----
  icoAt(White, [0.145, 0.265, 0.155], [0, 0.025, 0.60], null, 2, 'al_barrel', true);
  shape(White, [0.235, 0.17, 0.25], [0, -0.165, 0.605], null, null, 0.04, 'al_chest');
  shape(White, [0.255, 0.205, 0.26], [0, 0.23, 0.61], null, dTaperTop(0.92, 0.9), 0.045, 'al_rump');
  strut(White, [0, -0.175, 0.675], [0, -0.275, 0.925], 0.20, 0.16, 0.035, 'al_neck', [0, 1, 0]);
  strut(White, [0, -0.28, 0.92], [0, -0.345, 0.805], 0.135, 0.12, 0.028, 'al_head', [0, 0, 1]);
  shape(Dark, [0.092, 0.065, 0.07], [0, -0.35, 0.80], [0.85, 0, 0], null, 0.018, 'al_muzzle');
  for (const sx of [-1, 1]) {
    coneAt(White, 4, 0.03, 0.004, 0.08, [sx * 0.05, -0.245, 0.955], [-0.25, 0, sx * 0.22], 'al_ear');
    box(Dark, [0.018, 0.026, 0.024], [sx * 0.062, -0.315, 0.888], null, 0, 'al_eye');
  }
  // silver mane
  shape(Silver, [0.06, 0.10, 0.12], [0, -0.20, 0.965], [0.5, 0, 0], null, 0.018, 'al_mane1');
  shape(Silver, [0.062, 0.11, 0.12], [0, -0.145, 0.875], [0.55, 0, 0], null, 0, 'al_mane2');
  shape(Silver, [0.062, 0.10, 0.10], [0, -0.095, 0.785], [0.7, 0, 0], null, 0, 'al_mane3');

  // flowing silver tail
  tubePolyline(Silver, [
    [0, 0.285, 0.74], [-0.02, 0.33, 0.64], [-0.05, 0.348, 0.525], [-0.09, 0.338, 0.415],
  ], [0.042, 0.05, 0.046, 0.016], 6, [1, 0, 0], 'al_tail', true);

  // ---- legs & hooves (front-left raised in a proud pawing pose) ----
  // front right (-X) planted
  strut(White, [-0.105, -0.135, 0.56], [-0.105, -0.17, 0.37], 0.118, 0.098, 0.025, 'al_fleg_r_up', [0, 1, 0]);
  icoAt(White, [0.062, 0.062, 0.056], [-0.105, -0.17, 0.36], null, 1, 'al_fknee_r');
  strut(White, [-0.105, -0.17, 0.35], [-0.105, -0.165, 0.095], 0.085, 0.072, 0, 'al_fleg_r_lo', [0, 1, 0]);
  shape(Dark, [0.118, 0.132, 0.10], [-0.105, -0.175, 0.05], null, null, 0, 'al_fhoof_r');
  // front left (+X) raised
  strut(White, [0.105, -0.135, 0.56], [0.118, -0.215, 0.405], 0.118, 0.098, 0.025, 'al_fleg_l_up', [0, 1, 0]);
  icoAt(White, [0.06, 0.06, 0.055], [0.118, -0.222, 0.395], null, 1, 'al_fknee_l');
  strut(White, [0.118, -0.228, 0.382], [0.118, -0.285, 0.235], 0.082, 0.07, 0, 'al_fleg_l_lo', [0, 1, 0]);
  shape(Dark, [0.112, 0.125, 0.095], [0.118, -0.30, 0.205], [0.55, 0, 0], null, 0, 'al_fhoof_l');
  // hind legs
  for (const sx of [-1, 1]) {
    strut(White, [sx * 0.108, 0.205, 0.565], [sx * 0.112, 0.245, 0.375], 0.145, 0.105, 0.028, 'al_hleg_up', [0, 1, 0]);
    icoAt(White, [0.064, 0.064, 0.057], [sx * 0.112, 0.245, 0.365], null, 1, 'al_hknee');
    strut(White, [sx * 0.112, 0.238, 0.352], [sx * 0.112, 0.228, 0.095], 0.084, 0.072, 0, 'al_hleg_lo', [0, 1, 0]);
    shape(Dark, [0.116, 0.13, 0.098], [sx * 0.112, 0.218, 0.049], null, null, 0, 'al_hhoof');
  }

  // ---- blue & gold caparison barding ----
  for (const sx of [-1, 1]) {
    shape(Blue, [0.03, 0.34, 0.29], [sx * 0.152, 0.035, 0.615], null, (c) => { if (c.z < 0) c.y *= 0.86; }, 0.010, 'al_skirt');
    box(Gold, [0.036, 0.30, 0.03], [sx * 0.153, 0.035, 0.487], null, 0, 'al_skirt_trim');
    box(Gold, [0.03, 0.075, 0.075], [sx * 0.170, 0.03, 0.625], [Math.PI / 4, 0, 0], 0, 'al_flank_sun');
  }
  shape(Blue, [0.255, 0.035, 0.20], [0, -0.262, 0.60], null, dTaperBot(0.88, 1), 0, 'al_chestcloth');
  box(Gold, [0.24, 0.038, 0.03], [0, -0.264, 0.51], null, 0, 'al_chest_trim');
  icoAt(Gold, [0.05, 0.026, 0.05], [0, -0.285, 0.625], null, 1, 'al_chest_sun');
  shape(Blue, [0.25, 0.034, 0.18], [0, 0.34, 0.63], null, dTaperBot(0.88, 1), 0, 'al_rumpcloth');
  box(Gold, [0.235, 0.037, 0.028], [0, 0.342, 0.552], null, 0, 'al_rump_trim');

  // chamfron + gold noseband + brow sun + blue forelock tuft
  shape(Silver, [0.138, 0.15, 0.048], [0, -0.305, 0.935], [0.72, 0, 0], null, 0.014, 'al_chamfron');
  box(Gold, [0.135, 0.036, 0.11], [0, -0.342, 0.84], [0.9, 0, 0], 0, 'al_noseband');
  icoAt(Gold, [0.036, 0.03, 0.036], [0, -0.338, 0.945], [0.72, 0, 0], 1, 'al_brow_sun');
  shape(Blue, [0.045, 0.09, 0.06], [0, -0.27, 0.995], [0.65, 0, 0], null, 0, 'al_foretuft');

  // ---- saddle ----
  shape(Dark, [0.24, 0.23, 0.07], [0, 0.03, 0.79], null, null, 0, 'al_saddle');
  box(Gold, [0.125, 0.05, 0.085], [0, 0.14, 0.845], [-0.3, 0, 0], 0, 'al_cantle');
  box(Gold, [0.10, 0.05, 0.075], [0, -0.075, 0.84], [0.25, 0, 0], 0, 'al_pommel');
  for (const sx of [-1, 1]) {
    box(Dark, [0.02, 0.03, 0.15], [sx * 0.168, 0.035, 0.695], null, 0, 'al_stirrup_strap');
  }

  // ---- rider: gilded silver plate, blue/white tabard ----
  shape(Silver, [0.21, 0.17, 0.125], [0, 0.03, 0.868], null, null, 0, 'al_pelvis');
  for (const sx of [-1, 1]) {
    strut(Silver, [sx * 0.10, 0.03, 0.875], [sx * 0.195, -0.03, 0.795], 0.10, 0.105, 0.022, 'al_thigh');
    icoAt(Gold, [0.05, 0.05, 0.046], [sx * 0.198, -0.036, 0.79], null, 1, 'al_knee');
    strut(Silver, [sx * 0.198, -0.036, 0.782], [sx * 0.212, -0.005, 0.625], 0.082, 0.088, 0, 'al_shin');
    shape(Dark, [0.082, 0.14, 0.078], [sx * 0.212, -0.028, 0.59], null, null, 0, 'al_boot');
  }
  shape(Silver, [0.27, 0.205, 0.235], [0, 0.025, 0.975], null, dTaperBot(0.82, 0.88), 0.036, 'al_breastplate');
  // white tabard with blue stripes + gold trim and sun emblem
  shape(White, [0.125, 0.03, 0.215], [0, -0.088, 0.915], [0.05, 0, 0], dTaperBot(1.12, 1), 0, 'al_tabard');
  for (const sx of [-1, 1]) {
    box(Blue, [0.026, 0.032, 0.205], [sx * 0.052, -0.092, 0.915], [0.05, 0, 0], 0, 'al_tabard_stripe');
  }
  box(Gold, [0.132, 0.034, 0.026], [0, -0.103, 0.81], [0.05, 0, 0], 0, 'al_tabard_trim');
  box(Gold, [0.055, 0.03, 0.055], [0, -0.108, 0.985], [0, 0.785, 0], 0, 'al_sun_emblem');
  icoAt(Blue, [0.018, 0.014, 0.018], [0, -0.127, 0.985], null, 1, 'al_sun_gem');
  box(Gold, [0.185, 0.03, 0.032], [0, -0.072, 1.048], [0.15, 0, 0], 0, 'al_chest_band');

  // pauldrons + gorget
  for (const sx of [-1, 1]) {
    shape(Silver, [0.15, 0.185, 0.118], [sx * 0.185, 0.02, 1.06], [0, sx * 0.22, 0], dTaperBot(0.85, 0.88), 0.03, 'al_pauldron');
    box(Gold, [0.034, 0.155, 0.028], [sx * 0.247, 0.02, 1.012], [0, sx * 0.5, 0], 0, 'al_pauldron_trim');
    icoAt(Gold, [0.03, 0.024, 0.03], [sx * 0.16, -0.075, 1.07], null, 1, 'al_clasp');
  }
  coneAt(Silver, 8, 0.092, 0.08, 0.055, [0, 0.02, 1.085], null, 'al_gorget');

  // arms: right raised to lance, left to shield
  strut(Silver, [-0.19, 0.02, 1.045], [-0.245, -0.05, 0.955], 0.088, 0.092, 0.02, 'al_uarm_r');
  icoAt(Gold, [0.045, 0.045, 0.045], [-0.245, -0.05, 0.955], null, 1, 'al_elbow_r');
  strut(Silver, [-0.245, -0.05, 0.955], [-0.282, -0.118, 1.005], 0.078, 0.082, 0, 'al_farm_r');
  box(Silver, [0.075, 0.085, 0.08], [-0.29, -0.132, 1.005], null, 0, 'al_hand_r');
  strut(Silver, [0.19, 0.02, 1.045], [0.24, -0.045, 0.95], 0.088, 0.092, 0.02, 'al_uarm_l');
  icoAt(Gold, [0.045, 0.045, 0.045], [0.24, -0.045, 0.95], null, 1, 'al_elbow_l');
  strut(Silver, [0.24, -0.045, 0.95], [0.275, -0.115, 0.885], 0.078, 0.082, 0, 'al_farm_l');
  box(Silver, [0.075, 0.085, 0.08], [0.278, -0.13, 0.878], null, 0, 'al_hand_l');

  // ---- head: face, blonde hair, winged helm with blue plume ----
  limb(Skin, [0, 0.015, 1.055], [0, -0.005, 1.095], 0.046, 0.043, 8, 'al_neck');
  icoAt(Skin, [0.095, 0.09, 0.096], [0, -0.015, 1.105], null, 2, 'al_face', true);
  icoAt(Skin, [0.016, 0.02, 0.018], [0, -0.104, 1.10], null, 1, 'al_nose');
  for (const sx of [-1, 1]) {
    box(Blue, [0.024, 0.012, 0.018], [sx * 0.036, -0.098, 1.116], null, 0, 'al_eye');
    box(Hair, [0.042, 0.014, 0.012], [sx * 0.037, -0.098, 1.14], [0, -sx * 0.14, 0], 0, 'al_brow');
    limb(Hair, [sx * 0.08, -0.03, 1.12], [sx * 0.098, -0.052, 1.018], 0.03, 0.014, 5, 'al_sidelock');
  }
  icoAt(Hair, [0.102, 0.098, 0.082], [0, 0.022, 1.122], null, 1, 'al_hair');
  limb(Hair, [0, -0.082, 1.168], [0, -0.106, 1.115], 0.028, 0.006, 5, 'al_bang_c');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.046, -0.078, 1.165], [sx * 0.064, -0.098, 1.122], 0.026, 0.006, 5, 'al_bang_s');
  }
  // helm dome, gold circlet, cheek guards, nasal, gold wing fins
  shape(Silver, [0.16, 0.175, 0.07], [0, 0.008, 1.165], null, dTaperTop(0.62, 0.62), 0.026, 'al_helm_dome');
  coneAt(Gold, 8, 0.138, 0.132, 0.032, [0, 0.005, 1.152], null, 'al_circlet');
  for (const sx of [-1, 1]) {
    box(Gold, [0.026, 0.085, 0.075], [sx * 0.078, -0.02, 1.11], null, 0, 'al_cheek');
    box(Gold, [0.022, 0.10, 0.06], [sx * 0.118, 0.035, 1.168], [-0.25, sx * 0.45, 0], 0, 'al_helm_wing');
  }
  box(Gold, [0.022, 0.03, 0.068], [0, -0.098, 1.125], null, 0, 'al_nasal');
  box(Gold, [0.04, 0.03, 0.052], [0, -0.082, 1.172], [0, 0.785, 0], 0, 'al_circlet_gem');
  // sweeping blue plume
  shape(Blue, [0.05, 0.115, 0.05], [0, 0.075, 1.145], [-0.95, 0, 0], null, 0, 'al_plume1');
  shape(Blue, [0.045, 0.115, 0.048], [0, 0.15, 1.112], [-1.25, 0, 0], null, 0, 'al_plume2');
  shape(Blue, [0.04, 0.10, 0.042], [0, 0.205, 1.058], [-1.45, 0, 0], null, 0, 'al_plume3');

  // ---- blue half-cape behind the saddle ----
  shape(Blue, [0.30, 0.05, 0.20], [0, 0.175, 0.97], [0.4, 0, 0], null, 0, 'al_cape1');
  shape(Blue, [0.32, 0.05, 0.21], [0, 0.265, 0.83], [0.65, 0, 0], null, 0, 'al_cape2');
  shape(Blue, [0.30, 0.045, 0.17], [0, 0.325, 0.705], [0.35, 0, 0], null, 0, 'al_cape3');
  box(Gold, [0.305, 0.05, 0.026], [0, 0.35, 0.63], [0.35, 0, 0], 0, 'al_cape_trim');
  box(Gold, [0.075, 0.022, 0.075], [0, 0.203, 0.975], [0.4, 0.785, 0], 0, 'al_cape_emblem');

  // ---- gilded kite shield on left arm ----
  const shM = TRS([0.268, -0.165, 0.885], [0, 0, 0.22], null);
  const sl = (loc, rot) => shM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  const outer = [
    [0, -0.265], [0.105, -0.07], [0.13, 0.10], [0.10, 0.19],
    [0, 0.215], [-0.10, 0.19], [-0.13, 0.10], [-0.105, -0.07],
  ];
  extrudePoly(Gold, outer, 0.045, shM, 0, 'al_shield_rim');
  const inner = outer.map((p) => [p[0] * 0.76, p[1] * 0.78 + 0.005]);
  extrudePoly(Blue, inner, 0.018, sl([0, -0.026, 0]), 0, 'al_shield_face');
  boxWithM(Gold, [0.03, 0.02, 0.30], sl([0, -0.037, -0.015]), 0, 'al_shield_bar_v');
  boxWithM(Gold, [0.185, 0.02, 0.03], sl([0, -0.037, 0.035]), 0, 'al_shield_bar_h');
  icoWithM(Gold, [0.046, 0.024, 0.046], sl([0, -0.037, 0.035]), 1, 'al_shield_sun');
  for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + i * Math.PI / 2;
    boxWithM(Gold, [0.022, 0.02, 0.045], sl([Math.cos(a) * 0.082, -0.037, 0.035 + Math.sin(a) * 0.082], [0, -a + Math.PI / 2, 0]), 0, 'al_shield_ray');
  }

  // ---- ornate lance held upright in right hand ----
  const lx = -0.29, ly = -0.132;
  cylBetween(Silver, 6, 0.017, 0.017, [lx, ly, 0.24], [lx, ly, 1.085], 'al_lance_shaft');
  coneAt(Gold, 6, 0.028, 0.012, 0.06, [lx, ly, 0.235], null, 'al_lance_butt');
  cylBetween(Dark, 8, 0.022, 0.022, [lx, ly, 0.955], [lx, ly, 1.035], 'al_lance_grip');
  coneAt(Gold, 8, 0.058, 0.02, 0.065, [lx, ly, 1.045], null, 'al_vamplate');
  cylBetween(Gold, 8, 0.027, 0.027, [lx, ly, 1.082], [lx, ly, 1.10], 'al_lance_collar');
  box(Gold, [0.165, 0.032, 0.03], [lx, ly, 1.098], null, 0, 'al_lance_guard');
  for (const sx of [-1, 1]) {
    box(Gold, [0.042, 0.034, 0.042], [lx + sx * 0.078, ly, 1.098], [0, 0.785, 0], 0, 'al_guard_finial');
  }
  cylBetween(Silver, 4, 0.046, 0.003, [lx, ly, 1.112], [lx, ly, 1.21], 'al_lance_tip');
  // blue pennon streaming back from below the guard
  box(Blue, [0.02, 0.085, 0.055], [lx, ly + 0.065, 1.06], [0.4, 0, -0.12], 0, 'al_pennon1');
  box(Blue, [0.018, 0.075, 0.042], [lx, ly + 0.112, 1.012], [0.75, 0, -0.18], 0, 'al_pennon2');
}

// ---------------------------------------------------------------------------
// 3. KREX — green-scaled lizardman vanguard: digitigrade legs, sweeping tail,
//    orange-red crest/frill & back spines, cream horns, toothy snout, amber eye,
//    crossed leather straps, spiked pauldron, jagged cleaver, small round shield
// ---------------------------------------------------------------------------

function buildKrex() {
  const Scale = makeMat('KrexScale', '#3a8f7d', 0.52, 0.0);
  const Belly = makeMat('KrexBelly', '#c9d6a3', 0.60, 0.0);
  const Crest = makeMat('KrexCrest', '#d9502a', 0.62, 0.0);
  const Horn = makeMat('KrexHorn', '#e8dcc0', 0.50, 0.0);
  const Steel = makeMat('KrexSteel', '#b4c0ce', 0.30, 0.85);
  const Leather = makeMat('KrexLeather', '#6a4426', 0.78, 0.0);
  const Eye = makeMat('KrexEye', '#ffcf33', 0.30, 0.0, '#ffb81a', 1.8);

  // ---- digitigrade legs with clawed toes ----
  for (const sx of [-1, 1]) {
    limb(Scale, [sx * 0.10, 0.025, 0.51], [sx * 0.15, -0.105, 0.355], 0.092, 0.068, 8, 'kr_thigh', { smooth: true });
    icoAt(Scale, [0.068, 0.072, 0.064], [sx * 0.152, -0.108, 0.352], null, 1, 'kr_knee');
    limb(Scale, [sx * 0.152, -0.10, 0.345], [sx * 0.155, 0.06, 0.175], 0.062, 0.044, 8, 'kr_shin', { smooth: true });
    icoAt(Scale, [0.046, 0.048, 0.05], [sx * 0.155, 0.066, 0.17], null, 1, 'kr_hock');
    limb(Scale, [sx * 0.155, 0.062, 0.168], [sx * 0.155, -0.07, 0.052], 0.044, 0.046, 7, 'kr_foot', { smooth: true });
    const offs = [-0.048, 0, 0.048];
    for (let i = 0; i < 3; i++) {
      const dx = offs[i];
      limb(Scale, [sx * 0.155 + dx * 0.5, -0.062, 0.03], [sx * 0.155 + dx * 1.1, -0.16, 0.028], 0.03, 0.023, 6, 'kr_toe');
      limb(Horn, [sx * 0.155 + dx * 1.1, -0.158, 0.03], [sx * 0.155 + dx * 1.28, -0.21, 0.014], 0.022, 0.002, 5, 'kr_claw');
    }
    // ankle wrap
    limb(Leather, [sx * 0.155, 0.044, 0.175], [sx * 0.155, 0.014, 0.142], 0.05, 0.05, 7, 'kr_ankle_wrap');
  }

  // ---- tail sweeping behind and curling ----
  tubePolyline(Scale, [
    [0, 0.105, 0.505], [0, 0.195, 0.46], [0.03, 0.27, 0.365], [0.09, 0.325, 0.25],
    [0.16, 0.32, 0.16], [0.23, 0.275, 0.13], [0.275, 0.22, 0.165],
  ], [0.092, 0.086, 0.072, 0.058, 0.046, 0.032, 0.014], 6, [0, 0, 1], 'kr_tail', true);
  limb(Crest, [0.095, 0.315, 0.295], [0.13, 0.33, 0.378], 0.028, 0.003, 4, 'kr_tail_spike_a');
  limb(Crest, [0.185, 0.29, 0.195], [0.232, 0.30, 0.262], 0.024, 0.003, 4, 'kr_tail_spike_b');

  // ---- hips, belt, loincloth ----
  shape(Scale, [0.23, 0.175, 0.17], [0, 0.03, 0.525], null, null, 0.035, 'kr_hips');
  ringLoft(Leather, [
    { z: 0.545, rx: 0.128, ry: 0.112, cy: 0.02 },
    { z: 0.59, rx: 0.135, ry: 0.118, cy: 0.018 },
  ], 8, false, 'kr_belt');
  box(Steel, [0.05, 0.028, 0.05], [0, -0.10, 0.567], [0, 0.785, 0], 0, 'kr_buckle');
  box(Leather, [0.095, 0.026, 0.21], [0, -0.105, 0.425], [0.10, 0, 0], 0.008, 'kr_cloth_c');
  box(Leather, [0.06, 0.024, 0.16], [-0.085, -0.088, 0.455], [0.10, 0, 0.18], 0, 'kr_cloth_r');
  box(Leather, [0.06, 0.024, 0.16], [0.085, -0.088, 0.455], [0.10, 0, -0.18], 0, 'kr_cloth_l');
  box(Crest, [0.045, 0.03, 0.19], [0, -0.118, 0.432], [0.10, 0, 0], 0, 'kr_sash');

  // ---- hunched torso + pale belly plates ----
  ringLoft(Scale, [
    { z: 0.56, rx: 0.135, ry: 0.112, cy: 0.022 },
    { z: 0.63, rx: 0.148, ry: 0.115, cy: 0.012 },
    { z: 0.70, rx: 0.175, ry: 0.125, cy: -0.004 },
    { z: 0.77, rx: 0.195, ry: 0.135, cy: -0.018 },
    { z: 0.80, rx: 0.185, ry: 0.13, cy: -0.026 },
    { z: 0.835, rx: 0.105, ry: 0.095, cy: -0.04 },
  ], 10, false, 'kr_torso');
  box(Belly, [0.125, 0.028, 0.048], [0, -0.102, 0.60], [-0.08, 0, 0], 0, 'kr_belly0');
  box(Belly, [0.135, 0.028, 0.05], [0, -0.116, 0.655], [0.02, 0, 0], 0, 'kr_belly1');
  box(Belly, [0.15, 0.03, 0.052], [0, -0.136, 0.712], [0.12, 0, 0], 0, 'kr_belly2');
  box(Belly, [0.155, 0.03, 0.052], [0, -0.154, 0.768], [0.15, 0, 0], 0, 'kr_belly3');
  // crossed leather chest straps + steel clasp
  strut(Leather, [0.135, -0.132, 0.80], [-0.115, -0.128, 0.60], 0.026, 0.046, 0, 'kr_strap_a', [0, 1, 0]);
  strut(Leather, [-0.135, -0.132, 0.80], [0.115, -0.128, 0.60], 0.026, 0.046, 0, 'kr_strap_b', [0, 1, 0]);
  icoAt(Steel, [0.045, 0.026, 0.045], [0, -0.158, 0.70], null, 1, 'kr_clasp');

  // ---- shoulder armor (+X spiked steel pauldron, -X leather pad) ----
  shape(Leather, [0.175, 0.205, 0.09], [0.225, -0.015, 0.805], [0, 0.38, 0], null, 0.022, 'kr_pauldron');
  box(Steel, [0.14, 0.165, 0.038], [0.248, -0.02, 0.855], [0, 0.44, 0], 0, 'kr_pauldron_plate');
  limb(Steel, [0.255, -0.02, 0.862], [0.296, -0.02, 0.958], 0.028, 0.003, 5, 'kr_spike_a');
  limb(Steel, [0.295, 0.02, 0.80], [0.366, 0.032, 0.858], 0.024, 0.003, 5, 'kr_spike_b');
  shape(Leather, [0.11, 0.17, 0.065], [-0.215, -0.005, 0.79], [0, -0.35, 0], null, 0, 'kr_pad_r');
  // small orange crest spines on right shoulder
  limb(Crest, [-0.225, 0.02, 0.815], [-0.265, 0.045, 0.875], 0.026, 0.003, 4, 'kr_sh_spine');

  // ---- right arm + jagged cleaver ----
  limb(Scale, [-0.195, -0.02, 0.775], [-0.268, -0.075, 0.65], 0.064, 0.050, 8, 'kr_uarm_r', { smooth: true });
  icoAt(Scale, [0.052, 0.052, 0.052], [-0.268, -0.078, 0.648], null, 1, 'kr_elbow_r');
  limb(Scale, [-0.268, -0.078, 0.648], [-0.278, -0.172, 0.705], 0.050, 0.042, 8, 'kr_farm_r', { smooth: true });
  limb(Leather, [-0.2715, -0.111, 0.668], [-0.276, -0.153, 0.693], 0.052, 0.047, 8, 'kr_bracer_r');
  icoAt(Scale, [0.05, 0.05, 0.054], [-0.28, -0.185, 0.712], null, 1, 'kr_hand_r');
  const ezR = new Vector([-0.2, -0.22, 0.95]).normalized();
  const gPos = new Vector([-0.28, -0.185, 0.712]).add(ezR.mul(0.05));
  const SM = frameMatrix([gPos.x, gPos.y, gPos.z], [ezR.x, ezR.y, ezR.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.005, cx: 0.0, hw: 0.05, ht: 0.013 },
    { z: 0.075, cx: 0.008, hw: 0.068, ht: 0.014 },
    { z: 0.112, cx: -0.026, hw: 0.048, ht: 0.012 },
    { z: 0.16, cx: 0.012, hw: 0.074, ht: 0.013 },
    { z: 0.20, cx: 0.012, hw: 0.048, ht: 0.011 },
    { z: 0.255, cx: 0.045, hw: 0.048, ht: 0.010 },
    { z: 0.292, cx: 0.08, hw: 0.008, ht: 0.004 },
  ], SM, 'kr_cleaver');
  boxWithM(Steel, [0.155, 0.042, 0.032], SM, 0.008, 'kr_guard');
  boxWithM(Leather, [0.038, 0.036, 0.10], SM.matmul(Matrix.Translation(Vector([0, 0, -0.04]))), 0.008, 'kr_grip');
  icoAt(Steel, [0.032, 0.03, 0.032], tf(SM, 0, 0, -0.095), null, 1, 'kr_pommel');
  // two blade back-teeth
  const tA = tf(SM, 0.085, 0, 0.155);
  const tB = tf(SM, 0.095, 0, 0.225);
  limb(Steel, tA, tf(SM, 0.145, 0, 0.185), 0.018, 0.002, 4, 'kr_blade_tooth_a');
  limb(Steel, tB, tf(SM, 0.15, 0, 0.262), 0.016, 0.002, 4, 'kr_blade_tooth_b');

  // ---- left arm + small round shield ----
  limb(Scale, [0.20, -0.02, 0.775], [0.27, -0.055, 0.66], 0.064, 0.050, 8, 'kr_uarm_l', { smooth: true });
  icoAt(Scale, [0.052, 0.052, 0.052], [0.27, -0.058, 0.658], null, 1, 'kr_elbow_l');
  limb(Scale, [0.27, -0.058, 0.658], [0.25, -0.16, 0.638], 0.050, 0.042, 8, 'kr_farm_l', { smooth: true });
  limb(Leather, [0.263, -0.096, 0.65], [0.255, -0.137, 0.641], 0.052, 0.047, 8, 'kr_bracer_l');
  icoAt(Scale, [0.048, 0.048, 0.052], [0.245, -0.175, 0.635], null, 1, 'kr_hand_l');
  const syaw = 0.28;
  const snx = Math.sin(syaw), sny = -Math.cos(syaw);
  const sux = Math.cos(syaw), suy = Math.sin(syaw);
  const shc = [0.235, -0.20, 0.64];
  coneAt(Steel, 10, 0.15, 0.15, 0.032, shc, [Math.PI / 2, 0, syaw], 'kr_shield_rim');
  coneAt(Leather, 10, 0.126, 0.126, 0.02, [shc[0] + snx * 0.02, shc[1] + sny * 0.02, shc[2]], [Math.PI / 2, 0, syaw], 'kr_shield_face');
  icoAt(Steel, [0.048, 0.048, 0.032], [shc[0] + snx * 0.034, shc[1] + sny * 0.034, shc[2]], [Math.PI / 2, 0, syaw], 1, 'kr_shield_boss');
  for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + i * Math.PI / 2;
    const rr = 0.098;
    const px = shc[0] + snx * 0.032 + sux * rr * Math.cos(a);
    const py = shc[1] + sny * 0.032 + suy * rr * Math.cos(a);
    const pz = shc[2] + rr * Math.sin(a);
    box(Horn, [0.032, 0.022, 0.032], [px, py, pz], [0, 0, syaw], 0, 'kr_shield_stud');
  }

  // ---- neck / lizard head ----
  limb(Scale, [0, -0.04, 0.825], [0, -0.105, 0.885], 0.078, 0.072, 8, 'kr_neck', { smooth: true });
  icoAt(Scale, [0.102, 0.108, 0.082], [0, -0.115, 0.885], null, 2, 'kr_skull', true);
  shape(Scale, [0.115, 0.185, 0.078], [0, -0.225, 0.868], [0.06, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.85;
    if (c.z < 0) c.x *= 0.92;
  }, 0.02, 'kr_snout');
  shape(Belly, [0.098, 0.165, 0.036], [0, -0.215, 0.812], [0.05, 0, 0], null, 0.012, 'kr_jaw');
  box(Leather, [0.096, 0.15, 0.018], [0, -0.212, 0.833], [0.05, 0, 0], 0, 'kr_mouth');
  // teeth along both jaws
  const upperY = [-0.172, -0.212, -0.252, -0.288];
  for (let i = 0; i < upperY.length; i++) {
    for (const sx of [-1, 1]) {
      limb(Horn, [sx * 0.049, upperY[i], 0.834], [sx * 0.048, upperY[i] - 0.004, 0.807], 0.014, 0.001, 4, 'kr_tooth_u');
    }
  }
  for (const sx of [-1, 1]) {
    limb(Horn, [sx * 0.038, -0.293, 0.832], [sx * 0.038, -0.296, 0.786], 0.017, 0.001, 4, 'kr_fang_u');
    limb(Horn, [sx * 0.036, -0.235, 0.828], [sx * 0.036, -0.235, 0.852], 0.012, 0.001, 4, 'kr_tooth_l');
    limb(Horn, [sx * 0.036, -0.275, 0.828], [sx * 0.036, -0.275, 0.85], 0.012, 0.001, 4, 'kr_tooth_l2');
  }
  // nostrils + amber eyes with slit pupils + brow ridges
  for (const sx of [-1, 1]) {
    box(Leather, [0.018, 0.014, 0.012], [sx * 0.03, -0.312, 0.892], null, 0, 'kr_nostril');
    box(Scale, [0.064, 0.055, 0.03], [sx * 0.071, -0.165, 0.923], [0.1, 0, -sx * 0.35], 0.008, 'kr_brow');
    icoAt(Eye, [0.024, 0.02, 0.019], [sx * 0.074, -0.178, 0.905], null, 1, 'kr_eye');
    box(Leather, [0.008, 0.014, 0.026], [sx * 0.081, -0.195, 0.905], null, 0, 'kr_pupil');
  }
  // cream horns sweeping back from the skull
  for (const sx of [-1, 1]) {
    limb(Horn, [sx * 0.07, -0.075, 0.94], [sx * 0.115, -0.02, 0.985], 0.034, 0.024, 6, 'kr_horn_a');
    limb(Horn, [sx * 0.115, -0.02, 0.985], [sx * 0.15, 0.045, 1.008], 0.024, 0.003, 6, 'kr_horn_b');
  }
  // orange-red crest fins over the skull
  finYZ(Crest, 0, [[-0.165, 0.945], [-0.125, 1.036], [-0.075, 0.962]], 0.026, 0, 'kr_fin_a');
  finYZ(Crest, 0, [[-0.095, 0.97], [-0.045, 1.052], [0.0, 0.958]], 0.026, 0, 'kr_fin_b');
  finYZ(Crest, 0, [[-0.005, 0.955], [0.038, 1.024], [0.075, 0.912]], 0.026, 0, 'kr_fin_c');
  // cheek frills
  for (const sx of [-1, 1]) {
    finYZ(Crest, sx * 0.098, [[-0.145, 0.915], [-0.02, 0.928], [-0.105, 0.838]], 0.02, 0, 'kr_frill');
    limb(Crest, [sx * 0.098, -0.07, 0.855], [sx * 0.148, -0.005, 0.825], 0.03, 0.003, 4, 'kr_frill_spike');
  }
  // dorsal spines down the back
  finYZ(Crest, 0, [[0.035, 0.84], [0.128, 0.925], [0.122, 0.82]], 0.03, 0, 'kr_spine_a');
  finYZ(Crest, 0, [[0.085, 0.79], [0.175, 0.86], [0.14, 0.755]], 0.03, 0, 'kr_spine_b');
  finYZ(Crest, 0, [[0.095, 0.71], [0.185, 0.765], [0.14, 0.665]], 0.03, 0, 'kr_spine_c');
  finYZ(Crest, 0, [[0.10, 0.62], [0.175, 0.655], [0.135, 0.575]], 0.03, 0, 'kr_spine_d');
}

// ---------------------------------------------------------------------------
// 4. RATTLEBONES — brittle skeleton soldier: lanky off-white bones, glowing
//    orange eyes in dark sockets, battered rusty kettle helm, ragged crimson
//    hood/cloak and waist cloth, notched rusty sword, round wooden shield
// ---------------------------------------------------------------------------

function buildRattlebones() {
  const Bone = makeMat('RattleBone', '#e3d7b7', 0.74, 0.0);
  const Socket = makeMat('RattleSocket', '#141219', 0.90, 0.0);
  const Rust = makeMat('RattleRust', '#8f6a4a', 0.58, 0.55);
  const Wood = makeMat('RattleWood', '#8b6338', 0.85, 0.0);
  const Cloth = makeMat('RattleCloth', '#8f2633', 0.80, 0.0);
  const ClothDark = makeMat('RattleClothDark', '#5c1a25', 0.84, 0.0);
  const Glow = makeMat('RattleGlow', '#ff9a2a', 0.30, 0.0, '#ff8c1a', 3.5);

  // ---- lanky legs ----
  for (const sx of [-1, 1]) {
    box(Bone, [0.078, 0.165, 0.042], [sx * 0.098, -0.075, 0.021], [0, 0, sx * 0.06], 0.012, 'rb_foot');
    box(Bone, [0.085, 0.05, 0.028], [sx * 0.098, -0.155, 0.014], [0, 0, sx * 0.06], 0, 'rb_toes');
    icoAt(Bone, [0.038, 0.038, 0.04], [sx * 0.098, -0.02, 0.06], null, 1, 'rb_ankle');
    limb(Bone, [sx * 0.098, -0.015, 0.06], [sx * 0.094, -0.01, 0.30], 0.026, 0.036, 6, 'rb_shin');
    icoAt(Bone, [0.05, 0.054, 0.05], [sx * 0.094, -0.015, 0.305], null, 1, 'rb_knee');
    limb(Bone, [sx * 0.094, -0.01, 0.31], [sx * 0.086, 0.005, 0.525], 0.032, 0.04, 6, 'rb_thigh');
  }

  // ---- pelvis, rusty belt, tattered crimson waist cloth ----
  box(Bone, [0.205, 0.115, 0.08], [0, 0.005, 0.545], null, 0.024, 'rb_pelvis');
  ringLoft(Rust, [
    { z: 0.555, rx: 0.112, ry: 0.088 },
    { z: 0.592, rx: 0.118, ry: 0.092 },
  ], 8, false, 'rb_belt');
  box(Rust, [0.05, 0.024, 0.05], [0, -0.088, 0.577], [0, 0.785, 0], 0.006, 'rb_buckle');
  box(Cloth, [0.125, 0.026, 0.20], [0, -0.078, 0.45], [-0.08, 0, 0.03], 0.008, 'rb_rag_front');
  box(Cloth, [0.085, 0.024, 0.15], [-0.085, -0.058, 0.47], [-0.08, 0, 0.28], 0.006, 'rb_rag_r');
  box(ClothDark, [0.085, 0.024, 0.15], [0.085, -0.058, 0.47], [-0.08, 0, -0.28], 0.006, 'rb_rag_l');
  box(ClothDark, [0.13, 0.024, 0.17], [0, 0.085, 0.46], [0.10, 0, 0], 0.006, 'rb_rag_back');
  coneAt(Cloth, 4, 0.038, 0.0, 0.085, [0.0, -0.094, 0.32], [Math.PI + 0.08, 0, 0.785], 'rb_tatter_c');
  coneAt(ClothDark, 4, 0.03, 0.0, 0.07, [-0.10, -0.075, 0.378], [Math.PI + 0.08, 0, 0.785], 'rb_tatter_r');
  coneAt(Cloth, 4, 0.03, 0.0, 0.07, [0.10, -0.075, 0.378], [Math.PI + 0.08, 0, 0.785], 'rb_tatter_l');
  coneAt(Cloth, 4, 0.036, 0.0, 0.08, [0.02, 0.085, 0.35], [Math.PI - 0.1, 0, 0.785], 'rb_tatter_b');

  // ---- spine + ribcage + sternum + clavicles ----
  limb(Bone, [0, 0.02, 0.565], [0, 0.015, 0.845], 0.026, 0.03, 6, 'rb_spine');
  for (const vz of [0.63, 0.69, 0.75]) {
    icoAt(Bone, [0.034, 0.03, 0.028], [0, 0.045, vz], null, 1, 'rb_vertebra');
  }
  icoAt(Socket, [0.086, 0.07, 0.118], [0, 0.005, 0.70], null, 1, 'rb_cavity');
  box(Bone, [0.03, 0.024, 0.185], [0, -0.078, 0.70], null, 0, 'rb_sternum');
  const ribZ = [0.615, 0.67, 0.725, 0.778];
  for (let i = 0; i < ribZ.length; i++) {
    const rz = ribZ[i];
    for (const sx of [-1, 1]) {
      box(Bone, [0.026, 0.135, 0.022], [sx * 0.098, 0.0, rz], null, 0, 'rb_rib_side');
      box(Bone, [0.082, 0.024, 0.022], [sx * 0.062, -0.068, rz], [0, 0, sx * 0.55], 0, 'rb_rib_front');
    }
  }
  for (const sx of [-1, 1]) {
    limb(Bone, [sx * 0.015, -0.01, 0.83], [sx * 0.16, 0.0, 0.812], 0.024, 0.022, 6, 'rb_clavicle');
    icoAt(Bone, [0.042, 0.042, 0.042], [sx * 0.168, 0, 0.81], null, 1, 'rb_shoulder');
  }
  limb(Bone, [0, 0.005, 0.83], [0, -0.015, 0.88], 0.028, 0.026, 6, 'rb_neck');

  // ---- skull: cranium, maxilla, jaw, teeth, sockets + orange glowing eyes ----
  icoAt(Bone, [0.112, 0.104, 0.112], [0, -0.022, 0.905], null, 2, 'rb_skull', true);
  box(Bone, [0.088, 0.06, 0.052], [0, -0.072, 0.845], null, 0.012, 'rb_maxilla');
  box(Bone, [0.082, 0.058, 0.03], [0, -0.066, 0.798], [0.12, 0, 0], 0.008, 'rb_jaw');
  box(Socket, [0.072, 0.02, 0.016], [0, -0.102, 0.821], null, 0, 'rb_mouth_gap');
  for (const tx of [-0.03, -0.01, 0.01, 0.03]) {
    box(Bone, [0.013, 0.016, 0.022], [tx, -0.105, 0.823], null, 0, 'rb_tooth');
  }
  for (const sx of [-1, 1]) {
    icoAt(Socket, [0.035, 0.022, 0.038], [sx * 0.046, -0.102, 0.928], null, 1, 'rb_socket');
    icoAt(Glow, [0.019, 0.015, 0.02], [sx * 0.046, -0.117, 0.928], null, 1, 'rb_eye');
  }
  icoAt(Socket, [0.017, 0.014, 0.024], [0, -0.117, 0.885], null, 1, 'rb_nose');

  // ---- battered tilted rusty kettle helmet ----
  icoAt(Rust, [0.126, 0.124, 0.078], [0, -0.005, 0.978], [0.08, 0.10, 0], 2, 'rb_helm_dome');
  coneAt(Rust, 10, 0.17, 0.15, 0.026, [0, -0.01, 0.955], [0.08, 0.10, 0.12], 'rb_helm_brim');
  icoAt(Rust, [0.03, 0.03, 0.024], [0.04, -0.03, 1.05], null, 1, 'rb_helm_knob');

  // ---- ragged crimson hood/mantle + tattered cloak behind ----
  icoAt(ClothDark, [0.134, 0.105, 0.122], [0, 0.062, 0.90], null, 2, 'rb_hood', true);
  coneAt(ClothDark, 5, 0.065, 0.0, 0.12, [0, 0.145, 0.995], [-0.7, 0, 0], 'rb_hood_peak');
  shape(Cloth, [0.31, 0.15, 0.075], [0, 0.06, 0.83], [0.28, 0, 0], null, 0.022, 'rb_mantle');
  box(Cloth, [0.30, 0.036, 0.32], [0, 0.155, 0.665], [0.20, 0, 0], 0.012, 'rb_cape_up');
  box(ClothDark, [0.26, 0.032, 0.22], [0.015, 0.20, 0.42], [0.12, 0, 0.04], 0.010, 'rb_cape_low');
  coneAt(ClothDark, 4, 0.045, 0.0, 0.09, [-0.08, 0.212, 0.285], [Math.PI, 0, 0], 'rb_cape_tatter_a');
  coneAt(ClothDark, 4, 0.05, 0.0, 0.10, [0.0, 0.222, 0.272], [Math.PI, 0, 0], 'rb_cape_tatter_b');
  coneAt(ClothDark, 4, 0.045, 0.0, 0.09, [0.085, 0.212, 0.285], [Math.PI, 0, 0], 'rb_cape_tatter_c');

  // ---- left shoulder rust spaulder ----
  shape(Rust, [0.12, 0.145, 0.065], [0.185, 0.0, 0.832], [0, 0.42, 0], null, 0.020, 'rb_pauldron_l');
  icoAt(Rust, [0.026, 0.026, 0.026], [0.20, -0.05, 0.855], null, 1, 'rb_pauldron_stud');

  // ---- right arm + notched rusty sword ----
  limb(Bone, [-0.168, 0, 0.808], [-0.245, -0.03, 0.695], 0.028, 0.034, 6, 'rb_uarm_r');
  icoAt(Bone, [0.04, 0.04, 0.04], [-0.245, -0.03, 0.692], null, 1, 'rb_elbow_r');
  limb(Bone, [-0.245, -0.03, 0.69], [-0.30, -0.095, 0.74], 0.032, 0.026, 6, 'rb_farm_r');
  icoAt(Bone, [0.043, 0.043, 0.046], [-0.305, -0.108, 0.748], null, 1, 'rb_hand_r');
  const szR = new Vector([-0.24, -0.16, 0.955]).normalized();
  const gR = new Vector([-0.305, -0.108, 0.748]).add(szR.mul(0.055));
  const SM = frameMatrix([gR.x, gR.y, gR.z], [szR.x, szR.y, szR.z], [1, 0, 0]);
  diamondBlade(Rust, [
    { z: 0.012, cx: 0.0, hw: 0.038, ht: 0.012 },
    { z: 0.07, cx: 0.0, hw: 0.046, ht: 0.012 },
    { z: 0.105, cx: 0.012, hw: 0.032, ht: 0.010 },
    { z: 0.15, cx: 0.004, hw: 0.048, ht: 0.011 },
    { z: 0.20, cx: 0.008, hw: 0.038, ht: 0.009 },
    { z: 0.245, cx: 0.014, hw: 0.024, ht: 0.007 },
    { z: 0.275, cx: 0.022, hw: 0.003, ht: 0.002 },
  ], SM, 'rb_sword_blade');
  boxWithM(Rust, [0.135, 0.042, 0.03], SM, 0.007, 'rb_guard');
  boxWithM(Wood, [0.034, 0.034, 0.095], SM.matmul(Matrix.Translation(Vector([0, 0, -0.042]))), 0.008, 'rb_grip');
  icoAt(Rust, [0.03, 0.028, 0.03], tf(SM, 0, 0, -0.097), null, 1, 'rb_pommel');

  // ---- left arm + battered round wooden/iron shield ----
  limb(Bone, [0.168, 0, 0.808], [0.242, -0.03, 0.695], 0.028, 0.033, 6, 'rb_uarm_l');
  icoAt(Bone, [0.04, 0.04, 0.04], [0.242, -0.03, 0.692], null, 1, 'rb_elbow_l');
  limb(Bone, [0.242, -0.03, 0.69], [0.215, -0.135, 0.645], 0.032, 0.026, 6, 'rb_farm_l');
  icoAt(Bone, [0.042, 0.042, 0.045], [0.21, -0.15, 0.638], null, 1, 'rb_hand_l');
  const syaw = 0.22;
  const snx = Math.sin(syaw), sny = -Math.cos(syaw);
  const sux = Math.cos(syaw), suy = Math.sin(syaw);
  const shc = [0.21, -0.185, 0.635];
  coneAt(Rust, 12, 0.155, 0.155, 0.034, shc, [Math.PI / 2, 0, syaw], 'rb_shield_rim');
  const fc = [shc[0] + snx * 0.018, shc[1] + sny * 0.018, shc[2]];
  coneAt(Wood, 10, 0.13, 0.13, 0.024, fc, [Math.PI / 2, 0, syaw], 'rb_shield_wood');
  icoAt(Rust, [0.05, 0.05, 0.032], [shc[0] + snx * 0.036, shc[1] + sny * 0.036, shc[2]], [Math.PI / 2, 0, syaw], 2, 'rb_shield_boss');
  for (const dz of [-0.07, 0.07]) {
    box(Rust, [0.245, 0.014, 0.022], [fc[0] + snx * 0.008, fc[1] + sny * 0.008, shc[2] + dz], [0, 0, syaw], 0, 'rb_shield_band');
  }
  for (const du of [-0.045, 0.045]) {
    box(Socket, [0.008, 0.012, 0.225], [fc[0] + snx * 0.014 + sux * du, fc[1] + sny * 0.014 + suy * du, shc[2]], [0, 0, syaw], 0, 'rb_plank_gap');
  }
  for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + i * Math.PI / 2;
    const rr = 0.114;
    const px = shc[0] + snx * 0.032 + sux * rr * Math.cos(a);
    const py = shc[1] + sny * 0.032 + suy * rr * Math.cos(a);
    const pz = shc[2] + rr * Math.sin(a);
    box(Rust, [0.028, 0.022, 0.028], [px, py, pz], [0, 0, syaw], 0, 'rb_shield_stud');
  }
}

// ---------------------------------------------------------------------------
// 5. BONEGUARD — elite skeletal guard: aged grey bone, heavy dark-iron plate
//    with verdigris-teal trim, high-collared tattered dark-crimson cloak,
//    crimson-crested iron helm with teal glow eyes, heavy halberd, tower shield
// ---------------------------------------------------------------------------

function buildBoneguard() {
  const Bone = makeMat('BgBone', '#b8ae97', 0.72, 0.0);
  const Iron = makeMat('BgIron', '#3a4552', 0.40, 0.72);
  const Teal = makeMat('BgTeal', '#4d8e8b', 0.38, 0.65);
  const Cloak = makeMat('BgCloak', '#5c1b26', 0.82, 0.0);
  const Socket = makeMat('BgSocket', '#101218', 0.90, 0.0);
  const Glow = makeMat('BgGlow', '#6fe8e2', 0.28, 0.0, '#5fe0dc', 3.2);
  const Steel = makeMat('BgSteel', '#9aa7b3', 0.28, 0.88);

  // ---- armored legs ----
  for (const sx of [-1, 1]) {
    shape(Iron, [0.115, 0.20, 0.08], [sx * 0.10, -0.04, 0.04], [0, 0, sx * 0.06], null, 0.018, 'bg_boot');
    box(Teal, [0.095, 0.07, 0.045], [sx * 0.10, -0.128, 0.034], [0, 0, sx * 0.06], 0, 'bg_toecap');
    limb(Bone, [sx * 0.10, -0.01, 0.075], [sx * 0.10, 0.0, 0.31], 0.032, 0.04, 6, 'bg_shin');
    limb(Iron, [sx * 0.10, -0.02, 0.30], [sx * 0.10, -0.025, 0.10], 0.068, 0.056, 7, 'bg_greave');
    icoAt(Iron, [0.062, 0.066, 0.058], [sx * 0.10, -0.03, 0.315], null, 1, 'bg_knee');
    icoAt(Teal, [0.026, 0.024, 0.026], [sx * 0.10, -0.09, 0.315], null, 1, 'bg_knee_stud');
    limb(Bone, [sx * 0.10, -0.005, 0.32], [sx * 0.092, 0.01, 0.52], 0.036, 0.044, 6, 'bg_thigh');
  }

  // ---- pelvis, faulds, tassets with teal trim, teal belt ----
  box(Iron, [0.215, 0.15, 0.10], [0, 0.015, 0.545], null, 0.02, 'bg_pelvis');
  ringLoft(Iron, [
    { z: 0.44, rx: 0.215, ry: 0.165, cy: 0.01 },
    { z: 0.50, rx: 0.20, ry: 0.155, cy: 0.01 },
    { z: 0.56, rx: 0.185, ry: 0.145, cy: 0.01 },
  ], 10, false, 'bg_faulds');
  shape(Iron, [0.15, 0.035, 0.22], [0, -0.15, 0.40], [-0.10, 0, 0], dTaperBot(0.8, 1), 0.012, 'bg_tasset_f');
  box(Teal, [0.125, 0.038, 0.026], [0, -0.163, 0.30], [-0.10, 0, 0], 0, 'bg_tasset_f_trim');
  for (const sx of [-1, 1]) {
    shape(Iron, [0.04, 0.16, 0.21], [sx * 0.205, 0.005, 0.405], [0, sx * 0.16, 0], dTaperBot(1, 0.82), 0, 'bg_tasset_s');
    box(Teal, [0.043, 0.135, 0.025], [sx * 0.222, 0.005, 0.312], [0, sx * 0.16, 0], 0, 'bg_tasset_s_trim');
  }
  ringLoft(Teal, [
    { z: 0.555, rx: 0.192, ry: 0.152, cy: 0.01 },
    { z: 0.592, rx: 0.196, ry: 0.156, cy: 0.01 },
  ], 10, false, 'bg_belt');
  box(Steel, [0.06, 0.03, 0.06], [0, -0.135, 0.573], [0, 0.785, 0], 0, 'bg_buckle');

  // ---- heavy cuirass, glowing rune emblem, gorget, chest trim ----
  ringLoft(Iron, [
    { z: 0.55, rx: 0.18, ry: 0.14, cy: 0.01 },
    { z: 0.63, rx: 0.20, ry: 0.15, cy: 0.005 },
    { z: 0.72, rx: 0.225, ry: 0.16, cy: 0.0 },
    { z: 0.79, rx: 0.205, ry: 0.145, cy: 0.0 },
    { z: 0.835, rx: 0.12, ry: 0.105, cy: 0.0 },
  ], 10, false, 'bg_cuirass');
  box(Teal, [0.075, 0.028, 0.075], [0, -0.15, 0.70], [0, 0.785, 0], 0, 'bg_emblem_outer');
  icoAt(Glow, [0.021, 0.018, 0.03], [0, -0.168, 0.70], null, 1, 'bg_emblem_glow');
  box(Teal, [0.245, 0.03, 0.03], [0, -0.147, 0.778], [0.02, 0, 0], 0, 'bg_chest_trim');
  ringLoft(Teal, [
    { z: 0.815, rx: 0.13, ry: 0.115 },
    { z: 0.85, rx: 0.108, ry: 0.098 },
  ], 10, false, 'bg_gorget');

  // ---- huge spiked layered pauldrons ----
  for (const sx of [-1, 1]) {
    shape(Iron, [0.20, 0.24, 0.10], [sx * 0.245, 0.0, 0.842], [0, sx * 0.30, 0], dTaperBot(0.85, 0.9), 0.028, 'bg_pauldron_top');
    shape(Iron, [0.17, 0.21, 0.075], [sx * 0.288, 0.0, 0.762], [0, sx * 0.48, 0], null, 0.020, 'bg_pauldron_low');
    box(Teal, [0.178, 0.216, 0.026], [sx * 0.306, 0.0, 0.722], [0, sx * 0.48, 0], 0.006, 'bg_pauldron_trim');
    limb(Teal, [sx * 0.262, 0.0, 0.875], [sx * 0.318, 0.0, 0.972], 0.032, 0.003, 5, 'bg_shoulder_spike_a');
    limb(Teal, [sx * 0.30, 0.035, 0.80], [sx * 0.372, 0.05, 0.862], 0.026, 0.003, 5, 'bg_shoulder_spike_b');
  }

  // ---- high-collared tattered dark-crimson cloak ----
  shape(Cloak, [0.30, 0.045, 0.22], [0, 0.135, 0.94], [0.28, 0, 0], null, 0.012, 'bg_collar_back');
  for (const sx of [-1, 1]) {
    shape(Cloak, [0.045, 0.11, 0.20], [sx * 0.155, 0.105, 0.92], [0.22, sx * 0.28, -sx * 0.25], null, 0, 'bg_collar_wing');
  }
  shape(Cloak, [0.34, 0.14, 0.08], [0, 0.075, 0.845], [0.25, 0, 0], null, 0.022, 'bg_mantle');
  ribbon(Cloak, [
    [0, 0.105, 0.84], [0.01, 0.175, 0.70], [0.03, 0.235, 0.52], [0.05, 0.27, 0.34],
  ], [0.20, 0.23, 0.25, 0.24], 0.016, [1, 0, 0], 'bg_cloak');
  coneAt(Cloak, 4, 0.055, 0.0, 0.12, [-0.16, 0.272, 0.305], [Math.PI, 0, 0], 'bg_tatter_a');
  coneAt(Cloak, 4, 0.06, 0.0, 0.13, [0.0, 0.285, 0.295], [Math.PI, 0, 0], 'bg_tatter_b');
  coneAt(Cloak, 4, 0.055, 0.0, 0.12, [0.16, 0.272, 0.305], [Math.PI, 0, 0], 'bg_tatter_c');
  box(Teal, [0.08, 0.024, 0.08], [0.012, 0.202, 0.70], [0.4, 0.785, 0], 0, 'bg_cloak_emblem');

  // ---- neck + skull + face ----
  limb(Bone, [0, 0.01, 0.825], [0, -0.005, 0.88], 0.03, 0.028, 6, 'bg_neck');
  icoAt(Bone, [0.105, 0.10, 0.108], [0, -0.03, 0.915], null, 2, 'bg_skull', true);
  box(Bone, [0.082, 0.058, 0.05], [0, -0.078, 0.86], null, 0.010, 'bg_maxilla');
  box(Bone, [0.078, 0.056, 0.03], [0, -0.072, 0.816], [0.1, 0, 0], 0.008, 'bg_jaw');
  box(Socket, [0.068, 0.02, 0.014], [0, -0.104, 0.837], null, 0, 'bg_mouth');
  for (const tx of [-0.027, -0.009, 0.009, 0.027]) {
    box(Bone, [0.012, 0.016, 0.022], [tx, -0.107, 0.839], null, 0, 'bg_tooth');
  }
  for (const sx of [-1, 1]) {
    icoAt(Socket, [0.034, 0.022, 0.036], [sx * 0.044, -0.105, 0.94], null, 1, 'bg_socket');
    icoAt(Glow, [0.018, 0.015, 0.019], [sx * 0.044, -0.119, 0.94], null, 1, 'bg_eye');
  }
  icoAt(Socket, [0.016, 0.014, 0.022], [0, -0.12, 0.90], null, 1, 'bg_nose');

  // ---- open-face iron helm with teal brow, gem, cheek guards and crest ----
  icoAt(Iron, [0.122, 0.118, 0.078], [0, 0.0, 0.975], null, 2, 'bg_helm_dome');
  box(Teal, [0.205, 0.04, 0.036], [0, -0.096, 0.983], [-0.12, 0, 0], 0, 'bg_brow_band');
  box(Teal, [0.045, 0.03, 0.06], [0, -0.108, 0.992], [-0.1, 0.785, 0], 0, 'bg_forehead_gem');
  icoAt(Glow, [0.015, 0.016, 0.02], [0, -0.125, 0.994], null, 1, 'bg_forehead_glow');
  for (const sx of [-1, 1]) {
    box(Iron, [0.03, 0.075, 0.11], [sx * 0.096, -0.045, 0.922], [0, 0, -sx * 0.08], 0, 'bg_cheek');
    limb(Teal, [sx * 0.10, 0.0, 1.005], [sx * 0.156, 0.035, 1.052], 0.03, 0.003, 5, 'bg_helm_horn');
  }
  limb(Teal, [0, -0.01, 1.042], [0, 0.0, 1.076], 0.03, 0.003, 5, 'bg_helm_crest_c');
  for (const sx of [-1, 1]) {
    limb(Teal, [sx * 0.055, 0.0, 1.022], [sx * 0.082, 0.02, 1.068], 0.025, 0.003, 5, 'bg_helm_crest_s');
  }

  // ---- right arm + heavy halberd ----
  limb(Iron, [-0.22, 0.0, 0.80], [-0.265, -0.045, 0.69], 0.062, 0.05, 7, 'bg_uarm_r');
  icoAt(Iron, [0.054, 0.054, 0.052], [-0.265, -0.048, 0.688], null, 1, 'bg_elbow_r');
  limb(Iron, [-0.265, -0.048, 0.688], [-0.275, -0.122, 0.738], 0.05, 0.044, 7, 'bg_farm_r');
  limb(Teal, [-0.272, -0.10, 0.722], [-0.275, -0.118, 0.735], 0.05, 0.048, 7, 'bg_cuff_r');
  icoAt(Iron, [0.048, 0.05, 0.052], [-0.275, -0.135, 0.742], null, 1, 'bg_hand_r');
  const px = -0.275, py = -0.145;
  cylBetween(Iron, 8, 0.023, 0.022, [px, py, 0.02], [px, py, 0.99], 'bg_hal_shaft');
  limb(Steel, [px, py, 0.05], [px, py, 0.004], 0.028, 0.004, 5, 'bg_hal_butt');
  cylBetween(Teal, 8, 0.028, 0.028, [px, py, 0.30], [px, py, 0.326], 'bg_hal_band_a');
  cylBetween(Teal, 8, 0.028, 0.028, [px, py, 0.56], [px, py, 0.586], 'bg_hal_band_b');
  cylBetween(Teal, 8, 0.029, 0.029, [px, py, 0.872], [px, py, 0.898], 'bg_hal_band_c');
  const halM = TRS([px, py, 0], null, null);
  extrudePoly(Steel, [
    [0.015, 0.935], [-0.038, 0.962], [-0.105, 1.0], [-0.142, 0.975], [-0.13, 0.912],
    [-0.142, 0.862], [-0.098, 0.798], [-0.035, 0.778], [0.015, 0.812],
  ], 0.034, halM, 0.008, 'bg_hal_blade');
  extrudePoly(Steel, [
    [0.015, 0.915], [0.06, 0.93], [0.078, 0.895], [0.06, 0.868], [0.015, 0.85],
  ], 0.026, halM, 0, 'bg_hal_fluke');
  cylBetween(Iron, 8, 0.036, 0.03, [px, py, 0.962], [px, py, 0.995], 'bg_hal_collar');
  limb(Steel, [px, py, 0.985], [px, py, 1.068], 0.044, 0.003, 4, 'bg_hal_tip');
  box(Teal, [0.028, 0.042, 0.028], [-0.355, py, 0.90], [0, 0.785, 0], 0, 'bg_hal_gem');
  // crimson tattered pennon on the haft
  box(Cloak, [0.024, 0.06, 0.14], [-0.228, -0.15, 0.795], [0.12, 0, 0.08], 0, 'bg_hal_pennon');
  coneAt(Cloak, 4, 0.032, 0.0, 0.06, [-0.231, -0.165, 0.725], [Math.PI, 0, 0.785], 'bg_hal_pennon_tip');

  // ---- left arm + dark tower shield with teal rim ----
  limb(Iron, [0.22, 0.0, 0.80], [0.28, -0.04, 0.69], 0.062, 0.05, 7, 'bg_uarm_l');
  icoAt(Iron, [0.054, 0.054, 0.052], [0.28, -0.042, 0.688], null, 1, 'bg_elbow_l');
  limb(Iron, [0.28, -0.042, 0.688], [0.268, -0.118, 0.662], 0.05, 0.044, 7, 'bg_farm_l');
  limb(Teal, [0.274, -0.095, 0.673], [0.269, -0.114, 0.665], 0.05, 0.048, 7, 'bg_cuff_l');
  icoAt(Iron, [0.046, 0.048, 0.05], [0.265, -0.13, 0.658], null, 1, 'bg_hand_l');
  const shM = TRS([0.268, -0.16, 0.63], [0, 0, 0.22], null);
  const sl = (loc, rot) => shM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  const outer = [
    [-0.125, 0.24], [0.125, 0.24], [0.135, 0.05], [0.11, -0.14],
    [0, -0.285], [-0.11, -0.14], [-0.135, 0.05],
  ];
  extrudePoly(Teal, outer, 0.045, shM, 0.010, 'bg_shield_rim');
  const inner = outer.map((p) => [p[0] * 0.8, p[1] * 0.82 - 0.008]);
  extrudePoly(Iron, inner, 0.022, sl([0, -0.024, 0]), 0.006, 'bg_shield_face');
  boxWithM(Teal, [0.028, 0.02, 0.34], sl([0, -0.037, -0.03]), 0, 'bg_shield_stripe_v');
  boxWithM(Teal, [0.20, 0.02, 0.028], sl([0, -0.037, 0.105]), 0, 'bg_shield_stripe_h');
  icoWithM(Teal, [0.055, 0.03, 0.055], sl([0, -0.042, 0.045]), 1, 'bg_shield_emblem');
  icoWithM(Steel, [0.028, 0.022, 0.028], sl([0, -0.062, 0.045]), 1, 'bg_shield_boss');
  for (const sx of [-1, 1]) {
    boxWithM(Steel, [0.026, 0.022, 0.026], sl([sx * 0.085, -0.037, 0.185]), 0, 'bg_shield_stud');
    boxWithM(Steel, [0.026, 0.022, 0.026], sl([sx * 0.075, -0.037, -0.105]), 0, 'bg_shield_stud');
  }
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 20;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 512;
  C.scene.render.resolution_y = 512;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);
  curMats = [];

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 175, [1.0, 0.87, 0.72], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.55], 58, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.60], 150, [0.72, 0.84, 1.0], 1.6);
}

const SPECS = {
  thrain: { name: 'mini_thrain', height: [0.92, 1.08] },
  aldric: { name: 'mini_aldric', height: [1.10, 1.22] },
  krex: { name: 'mini_krex', height: [0.92, 1.08] },
  rattlebones: { name: 'mini_rattlebones', height: [0.92, 1.08] },
  boneguard: { name: 'mini_boneguard', height: [0.92, 1.08] },
};

async function finalizeAndExport(key) {
  const spec = SPECS[key];
  const name = spec.name;
  if (!parts.length) throw new Error(`${name}: no parts`);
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
  for (let i = 0; i < mesh.vertices.length; i++) {
    const v = mesh.vertices[i];
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const errs = [];
  if (tris > 2800) errs.push(`tris ${tris} > 2800`);
  if (matList.length > 7) errs.push(`materials ${matList.length} > 7`);
  if (Math.abs(mn[2]) > 0.004) errs.push(`not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    errs.push(`height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const foot = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (foot > 0.42) {
    errs.push(`footprint ${foot.toFixed(4)} > 0.42 (min ${mn.map((v) => v.toFixed(3))} max ${mx.map((v) => v.toFixed(3))})`);
  }
  if (errs.length) {
    return {
      failed: true, key, name, tris, verts: mesh.vertices.length, materials: matList,
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) }, errs,
    };
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob,
    failed: false,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +(mx[2] - mn[2]).toFixed(4),
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    export: {
      path: exp.path,
      bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
    },
  };
}

async function renderSheet(key, zmax, framing) {
  const s = (zmax / 1.02) * (framing || 1.0);
  const tz = zmax * 0.49;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_mini_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - 4-Angle Cycles QA`,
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
  { key: 'thrain', fn: buildThrain, framing: 1.0 },
  { key: 'aldric', fn: buildAldric, framing: 1.16 },
  { key: 'krex', fn: buildKrex, framing: 1.02 },
  { key: 'rattlebones', fn: buildRattlebones, framing: 1.0 },
  { key: 'boneguard', fn: buildBoneguard, framing: 1.0 },
];

if (!FAST) await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && ONLY.indexOf(b.key) === -1) continue;
  parts = [];
  b.fn();
  if (FAST) {
    // Geometry-only validation without touching scene stage / export.
    let triEst = 0, vertsN = 0;
    const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
    const badParts = [];
    for (const p of parts) {
      const me = p.data;
      me.calc_loop_triangles();
      triEst += me.loop_triangles.length;
      vertsN += me.vertices.length;
      let pmin = [Infinity, Infinity, Infinity], pmax = [-Infinity, -Infinity, -Infinity];
      for (const v of me.vertices) {
        const c = [v.co.x, v.co.y, v.co.z];
        for (let k = 0; k < 3; k++) {
          if (c[k] < mn[k]) mn[k] = c[k];
          if (c[k] > mx[k]) mx[k] = c[k];
          if (c[k] < pmin[k]) pmin[k] = c[k];
          if (c[k] > pmax[k]) pmax[k] = c[k];
        }
      }
      if (pmin[0] < -0.42 || pmax[0] > 0.42 || pmin[1] < -0.42 || pmax[1] > 0.42 || pmin[2] < -0.002) {
        badParts.push(`${p.name}[${pmin.map((v) => v.toFixed(3))}..${pmax.map((v) => v.toFixed(3))}]`);
      }
    }
    const spec = SPECS[b.key];
    const pt = parts.map((p) => {
      p.data.calc_loop_triangles();
      return [p.name, p.data.loop_triangles.length];
    });
    pt.sort((a, c) => c[1] - a[1]);
    results.push({
      key: b.key, fast: true, tris: triEst, verts: vertsN,
      materials: parts.length ? Array.from(new Set(parts.map((p) => p.data.materials[0].name))) : [],
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
      heightOk: mx[2] >= spec.height[0] && mx[2] <= spec.height[1],
      outOfBoundsParts: badParts,
      topParts: pt.slice(0, 200),
      nParts: parts.length,
    });
    // clean up part objects/materials for the next mini
    for (const p of parts) { try { D.objects.remove(p, { do_unlink: true }); } catch (e) {} }
    for (const m of curMats) { try { D.materials.remove(m); } catch (e) {} }
    curMats = [];
    parts = [];
    continue;
  }
  const stats = await finalizeAndExport(b.key);
  if (stats.failed) {
    throw new Error(`${stats.name} validation failed: ${stats.errs.join('; ')} | bounds ${JSON.stringify(stats.bounds)}`);
  }
  const sheet = await renderSheet(b.key, stats.bounds.max[2], b.framing);
  results.push({
    key: b.key,
    name: stats.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return { minis: results };
