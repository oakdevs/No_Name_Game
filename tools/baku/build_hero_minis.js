// Baku Psychoscript: builds 5 heroic stylized low-poly 3D tabletop miniatures
// (single joined multi-material GLB each, <=2800 tris, <=7 materials) plus
// transparent 256x256 RGBA class sprites for cleric & dancer, and renders a
// 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-heroes \
//     script --timeout_ms 360000 --root <repo> tools/baku/build_hero_minis.js
//
// Outputs:
//   assets/models/units/mini_vanguard.glb
//   assets/models/units/mini_archer.glb
//   assets/models/units/mini_mage.glb
//   assets/models/units/mini_cleric.glb
//   assets/models/units/mini_dancer.glb
//   assets/sprites/class_cleric.png
//   assets/sprites/class_dancer.png
//   /tmp/baku_qa/sheet_mini_<key>.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const SPRITE_DIR = `${ROOT}/assets/sprites`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let heroMats = [];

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

function cleanupHero() {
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

let parts = [];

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

// Profile [[z, r], ...] revolved around local Z, optionally scaled / placed via M.
function latheWithM(mat, profile, sides, M, smooth, name) {
  const rings = profile.map((p) => ({ z: p[0], rx: Math.max(p[1], 1e-4), ry: Math.max(p[1], 1e-4) }));
  return ringLoftWithM(mat, rings, sides, smooth, name, M, true);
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

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...],
// halfThick: number, widthDirs: constant [x,y,z] or per-point array.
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
    // remove tangent component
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
// 1. Vanguard — armored swordsman, royal-blue cape, steel kite shield
// ---------------------------------------------------------------------------

function buildVanguard() {
  const Steel = makeMat('VanguardSteel', '#aab6c6', 0.30, 0.85);
  const Gold = makeMat('VanguardGold', '#d8a63e', 0.30, 0.78);
  const Navy = makeMat('VanguardNavy', '#263a66', 0.78, 0.0);
  const Cape = makeMat('VanguardRoyalCape', '#2f55b8', 0.70, 0.0);
  const Leather = makeMat('VanguardLeather', '#5b3d28', 0.80, 0.0);
  const Skin = makeMat('VanguardSkin', '#e8b58e', 0.62, 0.0);
  const Hair = makeMat('VanguardHair', '#5a321c', 0.70, 0.0);

  // ---- legs / boots ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.132, 0.205, 0.098], [sx * 0.108, -0.040, 0.049], [0, 0, sx * 0.10], 0.022, 'vg_boot');
    boxAt(Steel, [0.102, 0.075, 0.055], [sx * 0.108, -0.118, 0.052], [0, 0, sx * 0.10], 0.015, 'vg_toecap');
    limb(Steel, [sx * 0.105, -0.008, 0.255], [sx * 0.106, -0.030, 0.085], 0.064, 0.052, 8, 'vg_greave');
    icoAt(Steel, [0.064, 0.060, 0.052], [sx * 0.105, -0.036, 0.262], null, 1, 'vg_knee');
    icoAt(Gold, [0.028, 0.030, 0.028], [sx * 0.105, -0.090, 0.262], null, 1, 'vg_knee_stud');
    limb(Navy, [sx * 0.090, 0.015, 0.44], [sx * 0.105, -0.005, 0.255], 0.080, 0.062, 8, 'vg_thigh');
  }

  // ---- pelvis / tunic / tabard ----
  boxAt(Navy, [0.265, 0.195, 0.14], [0, 0.005, 0.46], null, 0.028, 'vg_pelvis');
  ringLoft(Navy, [
    { z: 0.30, rx: 0.175, ry: 0.135, cx: 0, cy: 0.01 },
    { z: 0.40, rx: 0.162, ry: 0.128, cx: 0, cy: 0.008 },
    { z: 0.50, rx: 0.145, ry: 0.118, cx: 0, cy: 0.005 },
  ], 8, false, 'vg_tunic');
  boxAt(Navy, [0.145, 0.028, 0.24], [0, -0.145, 0.325], [0.05, 0, 0], 0.012, 'vg_tabard');
  boxAt(Gold, [0.150, 0.024, 0.032], [0, -0.153, 0.214], [0.05, 0, 0], 0.008, 'vg_tabard_trim');

  // ---- breastplate & trim ----
  ringLoft(Steel, [
    { z: 0.475, rx: 0.162, ry: 0.122 },
    { z: 0.555, rx: 0.185, ry: 0.136 },
    { z: 0.655, rx: 0.200, ry: 0.142 },
    { z: 0.735, rx: 0.180, ry: 0.122 },
    { z: 0.762, rx: 0.115, ry: 0.092 },
  ], 10, false, 'vg_breastplate');
  ringLoft(Gold, [
    { z: 0.468, rx: 0.168, ry: 0.128 },
    { z: 0.498, rx: 0.174, ry: 0.132 },
  ], 10, false, 'vg_gold_waist');
  boxAt(Gold, [0.062, 0.020, 0.062], [0, -0.139, 0.635], [0, Math.PI / 4, 0], 0.006, 'vg_emblem');
  ringLoft(Navy, [
    { z: 0.752, rx: 0.088, ry: 0.082 },
    { z: 0.790, rx: 0.072, ry: 0.068 },
  ], 8, false, 'vg_collar');
  ringLoft(Leather, [
    { z: 0.452, rx: 0.168, ry: 0.128 },
    { z: 0.484, rx: 0.173, ry: 0.132 },
  ], 10, false, 'vg_belt');
  boxAt(Gold, [0.058, 0.026, 0.062], [0, -0.136, 0.468], null, 0.008, 'vg_buckle');

  // ---- layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.108, 0.112, 0.088], [sx * 0.232, 0.0, 0.728], null, 2, 'vg_pauldron_top');
    boxAt(Steel, [0.155, 0.19, 0.085], [sx * 0.262, 0.0, 0.672], [0, sx * 0.42, 0], 0.020, 'vg_pauldron_low');
    boxAt(Gold, [0.166, 0.20, 0.026], [sx * 0.278, 0.0, 0.626], [0, sx * 0.42, 0], 0.010, 'vg_pauldron_trim');
    icoAt(Gold, [0.034, 0.038, 0.036], [sx * 0.232, 0.0, 0.795], null, 1, 'vg_pauldron_stud');
  }

  // ---- sweeping royal cape ----
  ribbon(Cape, [
    [0.0, 0.105, 0.735],
    [0.015, 0.175, 0.62],
    [0.035, 0.245, 0.46],
    [0.055, 0.295, 0.29],
    [0.07, 0.315, 0.17],
  ], [0.175, 0.205, 0.230, 0.250, 0.245], 0.014, [1, 0, 0], 'vg_cape');
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.040, 0.030, 0.040], [sx * 0.115, -0.118, 0.735], null, 1, 'vg_cape_clasp');
  }

  // ---- right arm + longsword ----
  limb(Navy, [-0.215, 0.0, 0.685], [-0.272, -0.035, 0.565], 0.062, 0.052, 8, 'vg_uarm_r');
  limb(Steel, [-0.272, -0.035, 0.565], [-0.300, -0.108, 0.625], 0.058, 0.050, 8, 'vg_farm_r');
  icoAt(Skin, [0.046, 0.046, 0.048], [-0.305, -0.125, 0.648], null, 1, 'vg_hand_r');
  limb(Gold, [-0.282, -0.040, 0.545], [-0.272, -0.028, 0.572], 0.068, 0.066, 8, 'vg_elbow_r');

  const handR = [-0.305, -0.125, 0.648];
  const bladeDir = new Vector([-0.08, -0.12, 0.98]).normalized();
  const guardPos = new Vector(handR).add(bladeDir.mul(0.058));
  const SM = frameMatrix([guardPos.x, guardPos.y, guardPos.z], [bladeDir.x, bladeDir.y, bladeDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.015, hw: 0.040, ht: 0.014 },
    { z: 0.070, hw: 0.046, ht: 0.014 },
    { z: 0.220, hw: 0.040, ht: 0.011 },
    { z: 0.300, hw: 0.031, ht: 0.009 },
    { z: 0.340, hw: 0.004, ht: 0.003 },
  ], SM, 'vg_blade');
  boxWithM(Gold, [0.178, 0.046, 0.036], SM, 0.010, 'vg_guard');
  boxWithM(Leather, [0.038, 0.038, 0.10], SM.matmul(Matrix.Translation(Vector([0, 0, -0.052]))), 0.010, 'vg_grip');
  const pommelP = tf(SM, 0, 0, -0.108);
  icoAt(Gold, [0.032, 0.030, 0.032], pommelP, null, 1, 'vg_pommel');

  // ---- left arm + steel/blue kite shield ----
  limb(Navy, [0.215, 0.0, 0.685], [0.278, -0.01, 0.565], 0.062, 0.052, 8, 'vg_uarm_l');
  limb(Steel, [0.278, -0.01, 0.565], [0.252, -0.10, 0.565], 0.058, 0.050, 8, 'vg_farm_l');
  icoAt(Skin, [0.044, 0.044, 0.046], [0.250, -0.112, 0.565], null, 1, 'vg_hand_l');
  limb(Gold, [0.283, -0.005, 0.535], [0.278, -0.012, 0.562], 0.068, 0.066, 8, 'vg_elbow_l');

  const shieldM = TRS([0.245, -0.178, 0.555], [0, 0, 0.235], null);
  const outerPts = [
    [0, -0.215], [0.115, -0.02], [0.135, 0.185], [-0.135, 0.185], [-0.115, -0.02],
  ];
  extrudePoly(Steel, outerPts, 0.050, shieldM, 0.010, 'vg_shield_rim');
  const innerPts = outerPts.map((p) => [p[0] * 0.76, (p[1] + 0.015) * 0.80 - 0.005]);
  extrudePoly(Cape, innerPts, 0.018,
    shieldM.matmul(Matrix.Translation(Vector([0, -0.032, 0]))), 0.006, 'vg_shield_face');
  icoWithM(Gold, [0.036, 0.024, 0.036],
    shieldM.matmul(Matrix.Translation(Vector([0, -0.048, 0.02]))), 1, 'vg_shield_boss');

  // ---- head / face / spiky chestnut hair ----
  limb(Skin, [0, -0.005, 0.745], [0, -0.008, 0.805], 0.055, 0.052, 8, 'vg_neck');
  icoAt(Skin, [0.113, 0.108, 0.118], [0, -0.008, 0.868], null, 2, 'vg_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Navy, [0.017, 0.010, 0.024], [sx * 0.042, -0.108, 0.882], null, 1, 'vg_eye');
    boxAt(Hair, [0.052, 0.014, 0.015], [sx * 0.043, -0.114, 0.916], [0, -sx * 0.20, 0], 0, 'vg_brow');
    limb(Hair, [sx * 0.055, -0.065, 0.955], [sx * 0.086, -0.100, 0.916], 0.030, 0.005, 5, 'vg_fringe');
  }
  icoAt(Hair, [0.123, 0.118, 0.106], [0, 0.022, 0.922], null, 2, 'vg_hair');
  const spikes = [
    [[0.0, 0.005, 0.985], [0.012, -0.040, 1.036], 0.048],
    [[-0.060, -0.030, 0.962], [-0.106, -0.070, 1.016], 0.044],
    [[0.060, -0.030, 0.962], [0.106, -0.070, 1.016], 0.044],
    [[-0.075, 0.055, 0.945], [-0.128, 0.085, 0.992], 0.044],
    [[0.075, 0.055, 0.945], [0.128, 0.085, 0.992], 0.044],
    [[0.0, 0.095, 0.925], [0.0, 0.148, 0.972], 0.050],
    [[-0.035, 0.075, 0.955], [-0.055, 0.115, 1.012], 0.040],
    [[0.035, 0.075, 0.955], [0.055, 0.115, 1.012], 0.040],
  ];
  for (let i = 0; i < spikes.length; i++) {
    const sp = spikes[i];
    limb(Hair, sp[0], sp[1], sp[2], 0.004, 5, 'vg_spike_' + i);
  }
}

// ---------------------------------------------------------------------------
// 2. Archer — hooded emerald ranger, longbow with nocked arrow, back quiver
// ---------------------------------------------------------------------------

function buildArcher() {
  const Green = makeMat('ArcherGreen', '#2f7a4a', 0.74, 0.0);
  const Leather = makeMat('ArcherLeather', '#7a5230', 0.78, 0.0);
  const Dark = makeMat('ArcherDarkBrown', '#402a1a', 0.82, 0.0);
  const Wood = makeMat('ArcherWood', '#a06a36', 0.68, 0.0);
  const Gold = makeMat('ArcherGold', '#d6a63e', 0.30, 0.75);
  const Blonde = makeMat('ArcherSilverBlonde', '#e2cc96', 0.55, 0.0);
  const Skin = makeMat('ArcherSkin', '#e9b78f', 0.62, 0.0);

  // ---- tall laced boots ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.132, 0.215, 0.030], [sx * 0.098, -0.038, 0.015], [0, 0, sx * 0.08], 0.008, 'ar_sole');
    boxAt(Leather, [0.118, 0.190, 0.080], [sx * 0.098, -0.036, 0.062], [0, 0, sx * 0.08], 0.022, 'ar_boot');
    limb(Leather, [sx * 0.098, -0.004, 0.105], [sx * 0.100, -0.002, 0.345], 0.058, 0.076, 8, 'ar_bootshaft');
    ringLoft(Dark, [
      { z: 0.322, rx: 0.083, ry: 0.083, cx: sx * 0.100, cy: -0.002 },
      { z: 0.358, rx: 0.087, ry: 0.087, cx: sx * 0.100, cy: -0.002 },
    ], 8, false, 'ar_bootcuff');
    boxAt(Gold, [0.048, 0.022, 0.036], [sx * 0.100, -0.086, 0.342], null, 0.006, 'ar_bootbuckle');
    for (const lz of [0.155, 0.205, 0.255]) {
      beam(Gold, [sx * 0.100 - 0.050, -0.070, lz], [sx * 0.100 + 0.050, -0.072, lz], 0.016, 0.012, 0, 'ar_lace');
    }
    limb(Leather, [sx * 0.085, 0.01, 0.45], [sx * 0.10, 0.0, 0.34], 0.078, 0.064, 8, 'ar_thigh');
  }

  // ---- pelvis / brigandine ----
  boxAt(Leather, [0.250, 0.180, 0.13], [0, 0.005, 0.465], null, 0.026, 'ar_pelvis');
  ringLoft(Leather, [
    { z: 0.495, rx: 0.145, ry: 0.108 },
    { z: 0.560, rx: 0.158, ry: 0.115 },
    { z: 0.660, rx: 0.172, ry: 0.122 },
    { z: 0.735, rx: 0.152, ry: 0.108 },
    { z: 0.758, rx: 0.085, ry: 0.075 },
  ], 10, false, 'ar_brigandine');
  ringLoft(Dark, [
    { z: 0.480, rx: 0.152, ry: 0.114 },
    { z: 0.515, rx: 0.157, ry: 0.118 },
  ], 10, false, 'ar_belt');
  boxAt(Gold, [0.055, 0.022, 0.055], [0, -0.124, 0.498], null, 0.008, 'ar_buckle');
  // diagonal quiver strap
  beam(Dark, [0.108, -0.115, 0.722], [-0.138, -0.090, 0.502], 0.036, 0.024, 0.006, 'ar_strap');
  // vertical brigandine seam studs
  for (const sz of [0.56, 0.635, 0.70]) {
    icoAt(Gold, [0.017, 0.014, 0.017], [0.0, -0.128 - (sz < 0.6 ? 0.005 : 0.0), sz], null, 1, 'ar_stud');
  }

  // ---- emerald shoulder mantle + back cloak ----
  ringLoft(Green, [
    { z: 0.645, rx: 0.222, ry: 0.162 },
    { z: 0.682, rx: 0.215, ry: 0.152 },
    { z: 0.712, rx: 0.125, ry: 0.102 },
    { z: 0.732, rx: 0.082, ry: 0.076 },
  ], 10, false, 'ar_mantle');
  ribbon(Green, [
    [0.0, 0.095, 0.735],
    [0.020, 0.160, 0.600],
    [0.050, 0.210, 0.440],
    [0.080, 0.240, 0.290],
    [0.100, 0.250, 0.170],
  ], [0.165, 0.190, 0.205, 0.210, 0.200], 0.014, [1, 0, 0], 'ar_cloak');

  // ---- hood / face ----
  icoAt(Green, [0.138, 0.130, 0.145], [0, 0.032, 0.888], null, 2, 'ar_hood', true);
  limb(Green, [0, 0.100, 0.952], [0.0, 0.215, 0.915], 0.070, 0.005, 6, 'ar_hood_peak');
  boxAt(Green, [0.205, 0.060, 0.050], [0, -0.088, 0.976], [-0.24, 0, 0], 0.020, 'ar_cowl');
  limb(Skin, [0, 0.0, 0.75], [0, -0.020, 0.82], 0.050, 0.048, 8, 'ar_neck');
  icoAt(Skin, [0.104, 0.100, 0.112], [0, -0.038, 0.865], null, 2, 'ar_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.010, 0.022], [sx * 0.038, -0.128, 0.878], null, 1, 'ar_eye');
    boxAt(Dark, [0.048, 0.012, 0.013], [sx * 0.039, -0.133, 0.908], [0, -sx * 0.15, 0], 0, 'ar_brow');
  }

  // ---- braided silver-blonde hair peeking beneath hood ----
  limb(Blonde, [0, -0.095, 0.945], [0.005, -0.137, 0.900], 0.036, 0.006, 5, 'ar_bang_c');
  limb(Blonde, [-0.050, -0.085, 0.945], [-0.072, -0.128, 0.902], 0.034, 0.006, 5, 'ar_bang_l');
  limb(Blonde, [0.050, -0.085, 0.945], [0.072, -0.128, 0.902], 0.034, 0.006, 5, 'ar_bang_r');
  for (const sx of [-1, 1]) {
    icoAt(Blonde, [0.036, 0.048, 0.062], [sx * 0.093, -0.060, 0.855], null, 1, 'ar_hair_puff');
    const braid = [
      [sx * 0.095, -0.075, 0.820],
      [sx * 0.118, -0.105, 0.740],
      [sx * 0.112, -0.124, 0.665],
      [sx * 0.100, -0.130, 0.610],
    ];
    tubePolyline(Blonde, braid, [0.030, 0.037, 0.032, 0.014], 5, [0, 1, 0], 'ar_braid');
    limb(Dark, [sx * 0.110, -0.123, 0.672], [sx * 0.106, -0.126, 0.648], 0.030, 0.030, 5, 'ar_braid_tie');
  }

  // ---- arms ----
  // left arm extends forward holding the bow (assembly yawed -25 deg)
  limb(Green, [0.190, 0.0, 0.695], [0.210, -0.105, 0.615], 0.060, 0.050, 8, 'ar_uarm_l');
  limb(Leather, [0.210, -0.105, 0.615], [0.162, -0.210, 0.603], 0.055, 0.047, 8, 'ar_farm_l');
  icoAt(Skin, [0.043, 0.045, 0.045], [0.150, -0.250, 0.600], null, 1, 'ar_hand_l');
  // right arm draws across chest, hand at the drawn nock
  limb(Green, [-0.190, 0.0, 0.695], [-0.030, -0.155, 0.555], 0.060, 0.052, 8, 'ar_uarm_r');
  limb(Leather, [-0.030, -0.155, 0.555], [0.150, -0.150, 0.608], 0.055, 0.046, 8, 'ar_farm_r');
  icoAt(Skin, [0.043, 0.045, 0.045], [0.172, -0.152, 0.615], null, 1, 'ar_hand_r');

  // ---- tall wood-and-gold recurve longbow + nocked arrow ----
  const bx = 0.15;
  const yaw = -0.4363;
  const cs = Math.cos(yaw), sn = Math.sin(yaw);
  const gp = [bx, -0.260, 0.60];
  const rb = (p) => {
    const dx = p[0] - gp[0], dy = p[1] - gp[1];
    return [gp[0] + dx * cs - dy * sn, gp[1] + dx * sn + dy * cs, p[2]];
  };
  const bowPts = [
    [bx, -0.150, 0.255],
    [bx, -0.215, 0.325],
    [bx, -0.250, 0.460],
    [bx, -0.260, 0.600],
    [bx, -0.250, 0.740],
    [bx, -0.215, 0.875],
    [bx, -0.150, 0.945],
  ].map(rb);
  tubePolyline(Wood, bowPts, [0.016, 0.024, 0.029, 0.031, 0.029, 0.024, 0.016], 5, [cs, sn, 0], 'ar_bow');
  limb(Gold, rb([bx, -0.158, 0.272]), rb([bx, -0.142, 0.235]), 0.019, 0.005, 5, 'ar_bowtip_b');
  limb(Gold, rb([bx, -0.158, 0.928]), rb([bx, -0.142, 0.965]), 0.019, 0.005, 5, 'ar_bowtip_t');
  limb(Gold, [bx, -0.261, 0.548], [bx, -0.261, 0.652], 0.035, 0.035, 8, 'ar_bowgrip');
  const stringTop = rb([bx, -0.150, 0.945]);
  const stringBot = rb([bx, -0.150, 0.255]);
  limb(Blonde, stringBot, stringTop, 0.0045, 0.0045, 4, 'ar_bowstring');
  // nocked arrow pointing forward-left (reads clearly in 3/4 and front)
  const nockP = rb([bx, -0.150, 0.620]);
  const aLen = 0.205;
  const tipP = rb([bx, -0.150 - aLen, 0.620]);
  const tipBack = rb([bx, -0.150 - aLen * 0.93, 0.620]);
  const fletchP = rb([bx, -0.150 - aLen * 0.38, 0.620]);
  limb(Wood, nockP, tipP, 0.009, 0.009, 5, 'ar_arrow_shaft');
  limb(Gold, tipBack, rb([bx, -0.150 - aLen * 1.15, 0.620]), 0.023, 0.002, 4, 'ar_arrowhead');
  boxAt(Blonde, [0.007, 0.075, 0.046], [fletchP[0], fletchP[1], fletchP[2] + 0.025], [0, 0, yaw], 0, 'ar_fletch_v');
  boxAt(Blonde, [0.046, 0.075, 0.007], fletchP, [0, 0, yaw], 0, 'ar_fletch_h');
  boxAt(Gold, [0.022, 0.020, 0.022], nockP, [0, 0, yaw], 0, 'ar_nock');

  // ---- back quiver with fletched arrows ----
  const qBot = [-0.090, 0.145, 0.500];
  const qTop = [-0.195, 0.168, 0.800];
  limb(Dark, qBot, qTop, 0.052, 0.060, 8, 'ar_quiver');
  limb(Gold, [-0.186, 0.166, 0.772], [-0.197, 0.168, 0.808], 0.064, 0.064, 8, 'ar_quiver_rim');
  const qDir = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const topV = new Vector(qTop);
  const arrowOffs = [[0.030, -0.030, 0.0], [-0.036, -0.012, 0.0], [0.006, 0.032, 0.0]];
  for (let i = 0; i < arrowOffs.length; i++) {
    const off = new Vector(arrowOffs[i]);
    const s = topV.sub(qDir.mul(0.04)).add(off);
    const e = topV.add(qDir.mul(0.145)).add(off);
    const e2 = topV.add(qDir.mul(0.085)).add(off);
    limb(Wood, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.007, 0.007, 4, 'ar_quiver_arrow');
    limb(Blonde, [e2.x, e2.y, e2.z], [e.x, e.y, e.z], 0.011, 0.024, 4, 'ar_quiver_fletch');
  }
}

// ---------------------------------------------------------------------------
// 3. Mage — indigo robes, wide-brimmed tilted wizard hat, spellbook + flame
// ---------------------------------------------------------------------------

function buildMage() {
  const Indigo = makeMat('MageIndigo', '#2e2e80', 0.76, 0.0);
  const Gold = makeMat('MageGold', '#d9aa44', 0.30, 0.75);
  const Leather = makeMat('MageLeather', '#6a4528', 0.80, 0.0);
  const Parchment = makeMat('MageParchment', '#e8dcc2', 0.86, 0.0);
  const Silver = makeMat('MageSilver', '#d8d4ca', 0.50, 0.0);
  const Skin = makeMat('MageSkin', '#ecba94', 0.62, 0.0);
  const Flame = makeMat('MageFlame', '#c25a0a', 0.45, 0.0, '#a04000', 1.8);

  // ---- boots ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.122, 0.190, 0.090], [sx * 0.105, -0.072, 0.045], [0, 0, sx * 0.10], 0.022, 'mg_boot');
    boxAt(Gold, [0.060, 0.030, 0.030], [sx * 0.105, -0.152, 0.060], null, 0.006, 'mg_toe_trim');
  }

  // ---- long indigo robe with gold hem ----
  ringLoft(Indigo, [
    { z: 0.060, rx: 0.205, ry: 0.155 },
    { z: 0.200, rx: 0.195, ry: 0.148 },
    { z: 0.360, rx: 0.178, ry: 0.135 },
    { z: 0.500, rx: 0.158, ry: 0.122 },
    { z: 0.610, rx: 0.148, ry: 0.114 },
    { z: 0.685, rx: 0.128, ry: 0.100 },
  ], 10, false, 'mg_robe');
  ringLoft(Gold, [
    { z: 0.052, rx: 0.207, ry: 0.157 },
    { z: 0.078, rx: 0.210, ry: 0.160 },
    { z: 0.110, rx: 0.206, ry: 0.156 },
  ], 10, false, 'mg_hem');
  // gold front placket + embroidered motifs
  beam(Gold, [0, -0.159, 0.112], [0, -0.128, 0.500], 0.040, 0.020, 0.005, 'mg_placket');
  for (const sx of [-1, 1]) {
    boxAt(Gold, [0.032, 0.018, 0.042], [sx * 0.082, -0.150, 0.160], [0, Math.PI / 4, 0], 0.004, 'mg_hem_motif');
    boxAt(Gold, [0.028, 0.016, 0.036], [sx * 0.150, -0.098, 0.160], [0, Math.PI / 4, sx * 0.5], 0.004, 'mg_hem_motif_side');
  }

  // ---- collar / belt / satchel ----
  ringLoft(Indigo, [
    { z: 0.635, rx: 0.190, ry: 0.145 },
    { z: 0.680, rx: 0.196, ry: 0.148 },
    { z: 0.720, rx: 0.120, ry: 0.100 },
    { z: 0.748, rx: 0.085, ry: 0.080 },
  ], 10, false, 'mg_collar');
  ringLoft(Leather, [
    { z: 0.555, rx: 0.165, ry: 0.127 },
    { z: 0.595, rx: 0.169, ry: 0.130 },
  ], 10, false, 'mg_belt');
  boxAt(Gold, [0.060, 0.024, 0.058], [0, -0.136, 0.575], null, 0.008, 'mg_buckle');
  boxAt(Leather, [0.115, 0.080, 0.125], [0.162, -0.035, 0.475], [0, 0.10, 0.15], 0.022, 'mg_satchel');
  boxAt(Gold, [0.032, 0.022, 0.036], [0.165, -0.080, 0.488], [0.15, 0, 0.15], 0.006, 'mg_satchel_clasp');

  // ---- arms & wide sleeves ----
  // left arm (+X) holds open spellbook
  limb(Indigo, [0.160, 0.0, 0.655], [0.215, -0.050, 0.565], 0.066, 0.060, 8, 'mg_uarm_l');
  limb(Indigo, [0.215, -0.050, 0.565], [0.150, -0.205, 0.600], 0.060, 0.085, 8, 'mg_farm_l');
  icoAt(Skin, [0.042, 0.044, 0.042], [0.138, -0.215, 0.595], null, 1, 'mg_hand_l');
  // right arm (-X) raised, conjuring
  limb(Indigo, [-0.160, 0.0, 0.655], [-0.230, -0.045, 0.585], 0.066, 0.060, 8, 'mg_uarm_r');
  limb(Indigo, [-0.230, -0.045, 0.585], [-0.200, -0.155, 0.690], 0.060, 0.082, 8, 'mg_farm_r');
  icoAt(Skin, [0.042, 0.045, 0.042], [-0.196, -0.175, 0.710], null, 1, 'mg_hand_r');

  // ---- open leather spellbook (parent frame BM) ----
  const BM = TRS([0.100, -0.255, 0.612], [1.00, 0, 0.08], null);
  const localM = (loc, rot) => BM.matmul(TRS(loc, rot || null, null));
  boxWithM(Leather, [0.118, 0.158, 0.018], localM([-0.060, 0, 0.006], [0, 0.20, 0]), 0.005, 'mg_cover_l');
  boxWithM(Leather, [0.118, 0.158, 0.018], localM([0.060, 0, 0.006], [0, -0.20, 0]), 0.005, 'mg_cover_r');
  boxWithM(Parchment, [0.106, 0.146, 0.024], localM([-0.056, 0, 0.026], [0, 0.20, 0]), 0.004, 'mg_pages_l');
  boxWithM(Parchment, [0.106, 0.146, 0.024], localM([0.056, 0, 0.026], [0, -0.20, 0]), 0.004, 'mg_pages_r');
  boxWithM(Gold, [0.024, 0.162, 0.036], localM([0, 0, 0.012]), 0.005, 'mg_spine');
  boxWithM(Gold, [0.018, 0.050, 0.030], localM([0.122, 0, 0.006]), 0.004, 'mg_book_clasp');
  boxWithM(Flame, [0.026, 0.042, 0.008], localM([-0.052, 0.005, 0.042], [0, 0.20, 0]), 0, 'mg_glyph_l');
  boxWithM(Flame, [0.026, 0.042, 0.008], localM([0.052, 0.005, 0.042], [0, -0.20, 0]), 0, 'mg_glyph_r');

  // ---- floating flame / ember rune above pages ----
  icoAt(Flame, [0.046, 0.042, 0.058], [0.100, -0.268, 0.735], null, 2, 'mg_flame_main', true);
  limb(Flame, [0.100, -0.268, 0.778], [0.118, -0.260, 0.848], 0.038, 0.003, 6, 'mg_flame_tip');
  icoAt(Flame, [0.016, 0.016, 0.020], [0.048, -0.258, 0.782], null, 1, 'mg_ember_1');
  icoAt(Flame, [0.015, 0.015, 0.016], [0.150, -0.272, 0.700], null, 1, 'mg_ember_2');
  icoAt(Flame, [0.011, 0.011, 0.013], [0.145, -0.252, 0.838], null, 1, 'mg_ember_3');

  // ---- sage head, silver hair & beard ----
  limb(Skin, [0, 0.0, 0.685], [0, -0.003, 0.745], 0.050, 0.048, 8, 'mg_neck');
  icoAt(Skin, [0.108, 0.104, 0.112], [0, -0.005, 0.805], null, 2, 'mg_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Indigo, [0.015, 0.010, 0.020], [sx * 0.040, -0.103, 0.825], null, 1, 'mg_eye');
    boxAt(Silver, [0.050, 0.016, 0.018], [sx * 0.041, -0.108, 0.857], [0, -sx * 0.15, 0], 0, 'mg_brow');
  }
  icoAt(Silver, [0.112, 0.105, 0.088], [0, 0.045, 0.855], null, 2, 'mg_hair');
  for (const sx of [-1, 1]) {
    limb(Silver, [sx * 0.104, -0.032, 0.860], [sx * 0.108, -0.048, 0.775], 0.026, 0.020, 6, 'mg_sidelock');
    icoAt(Silver, [0.038, 0.028, 0.020], [sx * 0.036, -0.108, 0.778], null, 1, 'mg_mustache');
  }
  limb(Silver, [0, -0.135, 0.645], [0, -0.082, 0.770], 0.012, 0.078, 8, 'mg_beard');

  // ---- tinted wide-brimmed pointed wizard hat (bent tip, slight tilt) ----
  const H = TRS([0, 0.005, 0.872], [-0.06, 0.10, 0], null);
  latheWithM(Indigo, [
    [-0.022, 0.135], [-0.014, 0.238], [0.010, 0.244], [0.032, 0.135],
  ], 12, H.matmul(TRS([0, 0, 0], null, [1, 0.95, 1])), false, 'mg_hat_brim');
  ringLoftWithM(Indigo, [
    { z: 0.018, rx: 0.152, ry: 0.152, cx: 0.0, cy: 0.0 },
    { z: 0.075, rx: 0.118, ry: 0.118, cx: 0.0, cy: 0.0 },
    { z: 0.125, rx: 0.082, ry: 0.082, cx: 0.018, cy: 0.005 },
    { z: 0.160, rx: 0.050, ry: 0.050, cx: 0.052, cy: 0.014 },
    { z: 0.180, rx: 0.026, ry: 0.026, cx: 0.092, cy: 0.022 },
    { z: 0.188, rx: 0.004, ry: 0.004, cx: 0.125, cy: 0.026 },
  ], 10, false, 'mg_hat_crown', H, true);
  // gold band + buckle
  latheWithM(Gold, [
    [0.020, 0.156], [0.056, 0.139], [0.082, 0.121],
  ], 10, H, false, 'mg_hat_band');
  boxWithM(Gold, [0.050, 0.024, 0.056], H.matmul(TRS([0, -0.146, 0.048], null, null)), 0.008, 'mg_hat_buckle');
}

// ---------------------------------------------------------------------------
// 4. Cleric — ivory/gold vestments, azure mantle, winged sun-staff + crystal
// ---------------------------------------------------------------------------

function buildCleric() {
  const Ivory = makeMat('ClericIvory', '#e8dfc8', 0.72, 0.0);
  const Gold = makeMat('ClericGold', '#dab04a', 0.28, 0.78);
  const Azure = makeMat('ClericAzure', '#3d7cc9', 0.68, 0.0);
  const Auburn = makeMat('ClericAuburn', '#96492a', 0.68, 0.0);
  const Skin = makeMat('ClericSkin', '#f1c19c', 0.60, 0.0);
  const Amber = makeMat('ClericAmber', '#c25a0a', 0.30, 0.0, '#804000', 3.0);
  const DarkWarm = makeMat('ClericDarkWarm', '#5a3a28', 0.78, 0.0);

  // ---- shoes ----
  for (const sx of [-1, 1]) {
    boxAt(DarkWarm, [0.112, 0.185, 0.075], [sx * 0.095, -0.072, 0.0375], [0, 0, sx * 0.08], 0.020, 'cl_shoe');
  }

  // ---- ivory robe with gold hem ----
  ringLoft(Ivory, [
    { z: 0.075, rx: 0.205, ry: 0.152 },
    { z: 0.190, rx: 0.198, ry: 0.146 },
    { z: 0.350, rx: 0.182, ry: 0.136 },
    { z: 0.500, rx: 0.162, ry: 0.122 },
    { z: 0.610, rx: 0.150, ry: 0.114 },
    { z: 0.700, rx: 0.130, ry: 0.100 },
  ], 10, false, 'cl_robe');
  ringLoft(Gold, [
    { z: 0.062, rx: 0.207, ry: 0.154 },
    { z: 0.140, rx: 0.213, ry: 0.160 },
  ], 10, false, 'cl_hem');
  ringLoft(Gold, [
    { z: 0.170, rx: 0.203, ry: 0.151 },
    { z: 0.192, rx: 0.199, ry: 0.147 },
  ], 10, false, 'cl_hem_line');

  // ---- azure stole down the front with gold edges ----
  beam(Azure, [0, -0.128, 0.655], [0, -0.165, 0.135], 0.086, 0.022, 0.006, 'cl_stole');
  for (const sx of [-1, 1]) {
    beam(Gold, [sx * 0.054, -0.130, 0.655], [sx * 0.068, -0.166, 0.135], 0.018, 0.024, 0.004, 'cl_stole_edge');
  }
  boxAt(Gold, [0.050, 0.020, 0.050], [0, -0.170, 0.180], [0, Math.PI / 4, 0], 0.005, 'cl_stole_emblem');

  // ---- azure sash + gold sun buckle ----
  ringLoft(Azure, [
    { z: 0.595, rx: 0.160, ry: 0.121 },
    { z: 0.645, rx: 0.164, ry: 0.124 },
  ], 10, false, 'cl_sash');
  boxAt(Gold, [0.066, 0.024, 0.066], [0, -0.130, 0.620], [0, Math.PI / 4, 0], 0.008, 'cl_sun_buckle');

  // ---- azure shoulder mantle with gold trim ----
  ringLoft(Azure, [
    { z: 0.630, rx: 0.208, ry: 0.158 },
    { z: 0.700, rx: 0.212, ry: 0.158 },
    { z: 0.755, rx: 0.135, ry: 0.108 },
    { z: 0.780, rx: 0.092, ry: 0.084 },
  ], 10, false, 'cl_mantle');
  ringLoft(Gold, [
    { z: 0.618, rx: 0.210, ry: 0.160 },
    { z: 0.642, rx: 0.215, ry: 0.163 },
  ], 10, false, 'cl_mantle_trim');

  // ---- arms & bell sleeves ----
  // right arm (-X) grips the tall staff
  limb(Ivory, [-0.195, 0.0, 0.700], [-0.270, -0.020, 0.585], 0.066, 0.060, 8, 'cl_uarm_r');
  limb(Ivory, [-0.270, -0.020, 0.585], [-0.258, -0.128, 0.635], 0.060, 0.082, 8, 'cl_farm_r');
  icoAt(Skin, [0.044, 0.046, 0.046], [-0.258, -0.148, 0.645], null, 1, 'cl_hand_r');
  // left arm (+X) open hand over heart
  limb(Ivory, [0.195, 0.0, 0.700], [0.255, -0.040, 0.595], 0.066, 0.060, 8, 'cl_uarm_l');
  limb(Ivory, [0.255, -0.040, 0.595], [0.135, -0.185, 0.635], 0.060, 0.082, 8, 'cl_farm_l');
  icoAt(Skin, [0.046, 0.046, 0.048], [0.115, -0.205, 0.645], null, 1, 'cl_hand_l');

  // ---- tall winged golden sun-staff ----
  const sx0 = -0.255, sy0 = -0.135;
  limb(Gold, [sx0, sy0, 0.0], [sx0, sy0, 0.895], 0.021, 0.021, 8, 'cl_staff_shaft');
  icoAt(Gold, [0.032, 0.032, 0.034], [sx0, sy0, 0.036], null, 1, 'cl_staff_finial');
  limb(Gold, [sx0, sy0, 0.085], [sx0, sy0, 0.115], 0.031, 0.031, 8, 'cl_staff_collar_b');
  limb(DarkWarm, [sx0, sy0, 0.585], [sx0, sy0, 0.700], 0.028, 0.028, 8, 'cl_staff_grip');
  limb(Gold, [sx0, sy0, 0.742], [sx0, sy0, 0.768], 0.031, 0.031, 8, 'cl_staff_collar_t');
  limb(Gold, [sx0, sy0, 0.845], [sx0, sy0, 0.875], 0.038, 0.050, 8, 'cl_staff_cup');

  const cz = 0.925;
  limb(Gold, [sx0, -0.118, cz], [sx0, -0.150, cz], 0.068, 0.068, 10, 'cl_sun_disc');
  // radiating sun rays (8)
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4;
    const p1 = [sx0 + Math.cos(a) * 0.074, -0.134, cz + Math.sin(a) * 0.074];
    const p2 = [sx0 + Math.cos(a) * 0.100, -0.134, cz + Math.sin(a) * 0.100];
    limb(Gold, p1, p2, 0.015, 0.002, 4, 'cl_sun_ray_' + i);
  }
  // wings (3 feathers each side)
  const featherTips = [
    [[0.060, 0.928], [0.130, 1.012]],
    [[0.064, 0.922], [0.140, 0.962]],
    [[0.064, 0.914], [0.124, 0.908]],
  ];
  for (const sx of [-1, 1]) {
    for (let i = 0; i < featherTips.length; i++) {
      const ft = featherTips[i];
      limb(Gold,
        [sx0 + sx * ft[0][0], -0.136, ft[0][1]],
        [sx0 + sx * ft[1][0], -0.136, ft[1][1]],
        0.026, 0.003, 5, 'cl_wing');
    }
  }
  // glowing amber healing crystal floating in front of sun disc
  icoAt(Amber, [0.040, 0.036, 0.062], [sx0, -0.180, cz + 0.005], null, 2, 'cl_crystal');
  icoAt(Amber, [0.016, 0.016, 0.024], [sx0, -0.180, cz + 0.082], null, 1, 'cl_crystal_tip');
  icoAt(Amber, [0.016, 0.016, 0.016], [sx0 - 0.062, -0.186, cz + 0.040], null, 1, 'cl_crystal_orb_l');
  icoAt(Amber, [0.016, 0.016, 0.016], [sx0 + 0.062, -0.186, cz - 0.026], null, 1, 'cl_crystal_orb_r');

  // ---- head / auburn hair / golden circlet ----
  limb(Skin, [0, -0.005, 0.690], [0, -0.008, 0.765], 0.052, 0.050, 8, 'cl_neck');
  icoAt(Skin, [0.110, 0.106, 0.116], [0, -0.008, 0.868], null, 2, 'cl_head', true);
  for (const sx of [-1, 1]) {
    icoAt(DarkWarm, [0.015, 0.010, 0.021], [sx * 0.040, -0.108, 0.872], null, 1, 'cl_eye');
    boxAt(Auburn, [0.050, 0.014, 0.014], [sx * 0.041, -0.112, 0.905], [0, -sx * 0.12, 0], 0, 'cl_brow');
    limb(Auburn, [sx * 0.092, -0.050, 0.900], [sx * 0.108, -0.068, 0.752], 0.036, 0.026, 6, 'cl_sidelock');
    limb(Auburn, [sx * 0.055, 0.080, 0.880], [sx * 0.080, 0.120, 0.750], 0.040, 0.018, 6, 'cl_backhair');
  }
  // gentle subtle smile
  boxAt(DarkWarm, [0.020, 0.007, 0.005], [0, -0.111, 0.836], null, 0, 'cl_smile');
  icoAt(Auburn, [0.120, 0.114, 0.108], [0, 0.028, 0.900], null, 2, 'cl_hair');
  limb(Auburn, [0, 0.095, 0.880], [0, 0.140, 0.730], 0.050, 0.022, 6, 'cl_backhair_c');

  // golden circlet crown
  ringLoft(Gold, [
    { z: 0.922, rx: 0.123, ry: 0.119, cx: 0, cy: 0.006 },
    { z: 0.952, rx: 0.125, ry: 0.121, cx: 0, cy: 0.006 },
  ], 12, false, 'cl_circlet');
  limb(Gold, [0, -0.112, 0.955], [0, -0.106, 0.996], 0.028, 0.003, 4, 'cl_crown_point_c');
  for (const sx of [-1, 1]) {
    limb(Gold, [sx * 0.068, -0.090, 0.948], [sx * 0.073, -0.088, 0.982], 0.024, 0.003, 4, 'cl_crown_point_s');
  }
  icoAt(Amber, [0.016, 0.012, 0.020], [0, -0.124, 0.934], null, 1, 'cl_circlet_gem');
}

// ---------------------------------------------------------------------------
// 5. Dancer — crimson/gold silk layers, sweeping veil ribbons, scimitar
// ---------------------------------------------------------------------------

function buildDancer() {
  const Crimson = makeMat('DancerCrimson', '#b8283c', 0.58, 0.0);
  const DeepCrimson = makeMat('DancerDeepCrimson', '#7e1a30', 0.66, 0.0);
  const SilkLight = makeMat('DancerSilkLight', '#dd5a70', 0.55, 0.0);
  const Gold = makeMat('DancerGold', '#e2b652', 0.28, 0.75);
  const HairDark = makeMat('DancerHairDark', '#2a2132', 0.58, 0.0);
  const Skin = makeMat('DancerSkin', '#edbc96', 0.58, 0.0);
  const Steel = makeMat('DancerSteel', '#d2dbe6', 0.20, 0.90);

  // ---- legs: left supports, right extended en pointe ----
  // supporting left leg (+X)
  boxAt(Crimson, [0.090, 0.175, 0.070], [0.055, -0.040, 0.035], [0, 0, 0.12], 0.025, 'dn_slipper_l');
  icoAt(Gold, [0.022, 0.020, 0.016], [0.063, -0.120, 0.024], null, 1, 'dn_toe_gold_l');
  limb(Skin, [0.050, 0.010, 0.490], [0.052, -0.012, 0.290], 0.072, 0.055, 8, 'dn_thigh_l');
  limb(Skin, [0.052, -0.012, 0.290], [0.055, 0.0, 0.085], 0.054, 0.036, 8, 'dn_calf_l');
  limb(Gold, [0.055, -0.002, 0.070], [0.055, 0.0, 0.100], 0.045, 0.045, 8, 'dn_anklet_l');
  limb(Gold, [0.052, -0.010, 0.198], [0.053, -0.009, 0.222], 0.054, 0.054, 8, 'dn_calfband_l');
  // extended right leg (-X)
  limb(Skin, [-0.050, 0.010, 0.490], [-0.125, -0.025, 0.295], 0.070, 0.052, 8, 'dn_thigh_r');
  limb(Skin, [-0.125, -0.025, 0.295], [-0.185, -0.060, 0.155], 0.050, 0.034, 8, 'dn_calf_r');
  limb(Gold, [-0.175, -0.054, 0.172], [-0.188, -0.0615, 0.146], 0.044, 0.042, 8, 'dn_anklet_r');
  limb(Crimson, [-0.185, -0.060, 0.155], [-0.205, -0.090, 0.030], 0.045, 0.014, 6, 'dn_slipper_r');
  icoAt(Gold, [0.016, 0.016, 0.016], [-0.205, -0.090, 0.030], null, 1, 'dn_toe_gold_r');

  // ---- layered silk skirts ----
  ringLoft(DeepCrimson, [
    { z: 0.560, rx: 0.145, ry: 0.112, cx: -0.005, cy: 0.0 },
    { z: 0.400, rx: 0.200, ry: 0.162, cx: 0.005, cy: 0.012 },
    { z: 0.240, rx: 0.235, ry: 0.195, cx: 0.015, cy: 0.022 },
    { z: 0.105, rx: 0.245, ry: 0.205, cx: 0.025, cy: 0.030 },
  ], 12, false, 'dn_skirt_under');
  ringLoft(Crimson, [
    { z: 0.630, rx: 0.142, ry: 0.110, cx: 0.0, cy: 0.0 },
    { z: 0.500, rx: 0.175, ry: 0.142, cx: 0.012, cy: 0.008 },
    { z: 0.360, rx: 0.225, ry: 0.188, cx: 0.035, cy: 0.022 },
    { z: 0.200, rx: 0.262, ry: 0.220, cx: 0.060, cy: 0.040 },
  ], 12, false, 'dn_skirt_outer');
  ringLoft(Gold, [
    { z: 0.186, rx: 0.266, ry: 0.224, cx: 0.061, cy: 0.041 },
    { z: 0.215, rx: 0.260, ry: 0.218, cx: 0.059, cy: 0.039 },
  ], 12, false, 'dn_skirt_trim');

  // ---- bodice / waist / hip coins ----
  ringLoft(Crimson, [
    { z: 0.590, rx: 0.132, ry: 0.106, cx: 0.0, cy: 0.0 },
    { z: 0.660, rx: 0.142, ry: 0.112, cx: 0.008, cy: 0.0 },
    { z: 0.730, rx: 0.165, ry: 0.125, cx: 0.020, cy: 0.0 },
    { z: 0.785, rx: 0.155, ry: 0.112, cx: 0.020, cy: 0.0 },
    { z: 0.812, rx: 0.095, ry: 0.082, cx: 0.018, cy: 0.0 },
  ], 10, false, 'dn_bodice');
  ringLoft(Gold, [
    { z: 0.605, rx: 0.150, ry: 0.118, cx: 0.003 },
    { z: 0.642, rx: 0.155, ry: 0.122, cx: 0.004 },
  ], 12, false, 'dn_belt');
  const coinAngles = [-64, -32, 0, 32, 64];
  for (let i = 0; i < coinAngles.length; i++) {
    const th = (coinAngles[i] * Math.PI) / 180;
    const cxp = 0.004 + Math.sin(th) * 0.152;
    const cyp = -Math.cos(th) * 0.121 - 0.004;
    boxAt(Gold, [0.042, 0.020, 0.042], [cxp, cyp, 0.565], [0, Math.PI / 4, th], 0.005, 'dn_coin');
  }
  // gold necklace/collar trim
  ringLoft(Gold, [
    { z: 0.792, rx: 0.100, ry: 0.086, cx: 0.018 },
    { z: 0.808, rx: 0.098, ry: 0.084, cx: 0.018 },
  ], 10, false, 'dn_neckline');

  // ---- neck & arms ----
  limb(Skin, [0.012, 0.0, 0.790], [0.012, -0.003, 0.848], 0.046, 0.044, 8, 'dn_neck');
  // right arm (-X) holds scimitar
  limb(Skin, [-0.180, 0.0, 0.775], [-0.285, -0.020, 0.680], 0.052, 0.045, 8, 'dn_uarm_r');
  limb(Skin, [-0.285, -0.020, 0.680], [-0.268, -0.140, 0.700], 0.045, 0.038, 8, 'dn_farm_r');
  icoAt(Skin, [0.044, 0.044, 0.046], [-0.268, -0.150, 0.703], null, 1, 'dn_hand_r');
  // armlet + bangles right
  limb(Gold, [-0.222, -0.008, 0.738], [-0.239, -0.013, 0.722], 0.056, 0.056, 6, 'dn_armlet_r');
  limb(Gold, [-0.279, -0.070, 0.688], [-0.274, -0.095, 0.693], 0.047, 0.047, 6, 'dn_bangle_r1');
  limb(Gold, [-0.272, -0.105, 0.696], [-0.270, -0.128, 0.699], 0.045, 0.045, 6, 'dn_bangle_r2');

  // scimitar
  const handR = [-0.268, -0.150, 0.703];
  const ez = new Vector([0.06, -0.50, 0.86]).normalized();
  const gpos = new Vector(handR).add(ez.mul(0.050));
  const FM = frameMatrix([gpos.x, gpos.y, gpos.z], [ez.x, ez.y, ez.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.020, cx: 0.000, hw: 0.026, ht: 0.012 },
    { z: 0.090, cx: 0.006, hw: 0.041, ht: 0.012 },
    { z: 0.190, cx: 0.030, hw: 0.046, ht: 0.010 },
    { z: 0.270, cx: 0.072, hw: 0.034, ht: 0.008 },
    { z: 0.320, cx: 0.118, hw: 0.016, ht: 0.006 },
    { z: 0.335, cx: 0.145, hw: 0.003, ht: 0.002 },
  ], FM, 'dn_scimitar');
  boxWithM(Gold, [0.150, 0.045, 0.035], FM, 0.008, 'dn_guard');
  boxWithM(DeepCrimson, [0.038, 0.036, 0.100], FM.matmul(Matrix.Translation(Vector([0, 0, -0.045]))), 0.010, 'dn_grip');
  icoAt(Gold, [0.028, 0.028, 0.026], tf(FM, 0, 0, -0.100), null, 1, 'dn_pommel');

  // left arm (+X) raised gracefully, holding trailing ribbon
  limb(Skin, [0.182, 0.0, 0.775], [0.275, -0.010, 0.870], 0.050, 0.042, 8, 'dn_uarm_l');
  limb(Skin, [0.275, -0.010, 0.870], [0.280, -0.075, 0.975], 0.042, 0.035, 8, 'dn_farm_l');
  icoAt(Skin, [0.043, 0.043, 0.046], [0.282, -0.082, 0.985], null, 1, 'dn_hand_l');
  limb(Gold, [0.233, -0.005, 0.828], [0.246, -0.007, 0.843], 0.053, 0.053, 6, 'dn_armlet_l');
  limb(Gold, [0.274, -0.032, 0.928], [0.277, -0.045, 0.940], 0.044, 0.044, 6, 'dn_bangle_l1');
  limb(Gold, [0.278, -0.055, 0.952], [0.280, -0.068, 0.964], 0.042, 0.042, 6, 'dn_bangle_l2');

  // ---- sweeping ribbon veil scarves ----
  ribbon(SilkLight, [
    [0.280, -0.075, 0.992],
    [0.294, -0.010, 1.008],
    [0.303, 0.080, 0.995],
    [0.282, 0.175, 0.950],
    [0.222, 0.265, 0.858],
    [0.138, 0.318, 0.728],
    [0.062, 0.330, 0.578],
  ], [0.030, 0.046, 0.060, 0.070, 0.074, 0.068, 0.054], 0.006, [
    [1, 0, 0.15], [0.94, 0.08, 0.30], [0.82, 0.14, 0.52],
    [0.60, 0.16, 0.78], [0.36, 0.14, 0.92], [0.18, 0.08, 0.98], [0.08, 0.04, 1.0],
  ], 'dn_ribbon_hand');
  ribbon(Crimson, [
    [0.090, 0.080, 0.800],
    [0.162, 0.155, 0.760],
    [0.232, 0.235, 0.680],
    [0.268, 0.300, 0.570],
    [0.258, 0.330, 0.450],
    [0.220, 0.340, 0.335],
    [0.165, 0.335, 0.235],
  ], [0.046, 0.058, 0.070, 0.078, 0.074, 0.064, 0.052], 0.006, [
    [1, 0, 0.1], [0.96, 0.06, 0.25], [0.86, 0.1, 0.5],
    [0.66, 0.12, 0.74], [0.42, 0.1, 0.9], [0.22, 0.06, 0.97], [0.1, 0.03, 1.0],
  ], 'dn_ribbon_veil_l');
  ribbon(DeepCrimson, [
    [-0.070, 0.085, 0.790],
    [-0.145, 0.155, 0.750],
    [-0.215, 0.230, 0.670],
    [-0.272, 0.290, 0.565],
    [-0.292, 0.315, 0.445],
    [-0.280, 0.325, 0.330],
    [-0.240, 0.330, 0.240],
  ], [0.040, 0.052, 0.062, 0.070, 0.066, 0.058, 0.048], 0.006, [
    [1, 0, 0.1], [0.96, 0.06, 0.25], [0.86, 0.1, 0.5],
    [0.66, 0.12, 0.74], [0.42, 0.1, 0.9], [0.22, 0.06, 0.97], [0.1, 0.03, 1.0],
  ], 'dn_ribbon_veil_r');

  // ---- head / flowing dark hair / golden diadem ----
  icoAt(Skin, [0.108, 0.104, 0.114], [0.012, -0.006, 0.900], null, 2, 'dn_head', true);
  for (const sx of [-1, 1]) {
    icoAt(HairDark, [0.015, 0.010, 0.021], [0.012 + sx * 0.039, -0.103, 0.905], null, 1, 'dn_eye');
    boxAt(HairDark, [0.046, 0.012, 0.012], [0.012 + sx * 0.039, -0.108, 0.936], [0, -sx * 0.14, 0], 0, 'dn_brow');
  }
  boxAt(Crimson, [0.020, 0.007, 0.006], [0.012, -0.106, 0.860], null, 0, 'dn_lips');
  icoAt(HairDark, [0.121, 0.116, 0.108], [0.008, 0.030, 0.925], null, 2, 'dn_hair', true);
  // bangs
  limb(HairDark, [0.030, -0.082, 0.965], [0.052, -0.112, 0.915], 0.030, 0.005, 5, 'dn_bang_r');
  limb(HairDark, [-0.020, -0.082, 0.968], [-0.045, -0.114, 0.910], 0.032, 0.005, 5, 'dn_bang_l');
  limb(HairDark, [0.010, -0.085, 0.970], [0.006, -0.118, 0.925], 0.028, 0.004, 5, 'dn_bang_c');
  for (const sx of [-1, 1]) {
    limb(HairDark, [0.012 + sx * 0.088, -0.040, 0.940], [0.012 + sx * 0.104, -0.055, 0.780], 0.034, 0.014, 5, 'dn_sidelock');
  }
  tubePolyline(HairDark, [
    [0.008, 0.100, 0.930],
    [-0.010, 0.210, 0.820],
    [-0.040, 0.280, 0.660],
  ], [0.060, 0.045, 0.015], 5, [1, 0, 0], 'dn_hair_tail_c');
  tubePolyline(HairDark, [
    [0.070, 0.090, 0.920],
    [0.130, 0.200, 0.800],
    [0.170, 0.260, 0.620],
  ], [0.045, 0.035, 0.012], 5, [1, 0, 0], 'dn_hair_tail_l');
  tubePolyline(HairDark, [
    [-0.055, 0.090, 0.920],
    [-0.120, 0.190, 0.800],
    [-0.160, 0.270, 0.640],
  ], [0.045, 0.035, 0.012], 5, [1, 0, 0], 'dn_hair_tail_r');

  // golden diadem circlet
  ringLoft(Gold, [
    { z: 0.942, rx: 0.118, ry: 0.114, cx: 0.009, cy: 0.012 },
    { z: 0.972, rx: 0.120, ry: 0.116, cx: 0.009, cy: 0.012 },
  ], 12, false, 'dn_diadem');
  boxAt(Gold, [0.040, 0.020, 0.050], [0.009, -0.108, 0.962], [0, Math.PI / 4, 0], 0.005, 'dn_diadem_crest');
  icoAt(SilkLight, [0.015, 0.012, 0.019], [0.009, -0.122, 0.958], null, 1, 'dn_diadem_gem');
  icoAt(Gold, [0.012, 0.012, 0.020], [0.009, -0.113, 0.925], null, 1, 'dn_diadem_drop');
  for (const sx of [-1, 1]) {
    limb(Gold, [0.009 + sx * 0.075, -0.075, 0.965], [0.009 + sx * 0.086, -0.070, 0.994], 0.020, 0.003, 4, 'dn_diadem_point');
  }
}

// ---------------------------------------------------------------------------
// Stage, export, contact sheets, sprites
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
  scene.render.resolution_x = 512;
  scene.render.resolution_y = 512;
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
  heroMats = []; // ground material persists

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
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.52], 55, [0.66, 0.78, 1.0], 3.0);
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

async function finalizeAndExport(name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const root = D.objects.new(name, D.meshes.new(name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(name);
  // remove any empty material slots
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
  const height = mx[2] - mn[2];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) throw new Error(`${name}: feet not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < 0.94 || mx[2] > 1.05) throw new Error(`${name}: height out of range (maxZ=${mx[2].toFixed(4)})`);
  if (Math.abs(mn[0]) > 0.405 || Math.abs(mx[0]) > 0.405 || Math.abs(mn[1]) > 0.405 || Math.abs(mx[1]) > 0.405) {
    throw new Error(`${name}: footprint out of bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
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
    verts: mesh.vertices.length,
    materials: matList,
    height: +height.toFixed(3),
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

async function renderSheet(key) {
  const views = [
    { label: 'Hero 3/4', location: [1.40, -2.00, 1.26], target: [0, 0, 0.52], lens: 55 },
    { label: 'Front', location: [0, -2.55, 0.82], target: [0, 0, 0.52], lens: 55 },
    { label: 'Rear', location: [-1.32, 2.28, 1.18], target: [0, 0, 0.52], lens: 55 },
    { label: 'Tactical Top', location: [0.85, -1.45, 2.25], target: [0, 0, 0.46], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_${key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
    cols: 2,
    title: `${key} - 4-Angle Cycles QA`,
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

async function renderSprite(joinedName, outPath) {
  const scene = C.scene;
  const oldResX = scene.render.resolution_x;
  const oldResY = scene.render.resolution_y;
  const oldTransparent = scene.render.film_transparent;
  const oldColorMode = scene.render.image_settings.color_mode;
  const oldSamples = scene.cycles.samples;
  const oldCam = scene.camera;
  const oldGroundHide = qaGround.hide_render;

  qaGround.hide_render = true;
  scene.render.film_transparent = true;
  scene.render.image_settings.color_mode = 'RGBA';
  scene.render.resolution_x = 256;
  scene.render.resolution_y = 256;
  scene.cycles.samples = 48;
  scene.render.image_settings.compression = 15;

  // warm key + cool rim (stage lights already warm key + cool rim; give rim a lift)
  const rim = D.objects.get('QaRim');
  const key = D.objects.get('QaKey');
  const fill = D.objects.get('QaFill');
  const rimOldE = rim ? rim.data.energy : null;
  const keyOldE = key ? key.data.energy : null;
  const fillOldE = fill ? fill.data.energy : null;
  if (rim) rim.data.energy = 240;
  if (key) key.data.energy = 230;
  if (fill) fill.data.energy = 45;

  const camData = D.cameras.new('SpriteCam');
  camData.lens = 60;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  const cam = D.objects.new('SpriteCam', camData);
  scene.collection.objects.link(cam);
  scene.camera = cam;
  cam.location = [1.32, -2.15, 1.08];
  cam.rotation_euler = Vector([0, 0, 0.53]).sub(Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler();
  C.view_layer.update();

  await ba.camera.fit({ objects: [joinedName], fill: 0.84, apply: true });
  await ba.render.frame({ path: outPath });

  // restore
  D.objects.remove(cam, { do_unlink: true });
  D.cameras.remove(camData);
  scene.camera = oldCam;
  qaGround.hide_render = oldGroundHide;
  scene.render.film_transparent = oldTransparent;
  scene.render.image_settings.color_mode = oldColorMode;
  scene.render.resolution_x = oldResX;
  scene.render.resolution_y = oldResY;
  scene.cycles.samples = oldSamples;
  if (rim && rimOldE !== null) rim.data.energy = rimOldE;
  if (key && keyOldE !== null) key.data.energy = keyOldE;
  if (fill && fillOldE !== null) fill.data.energy = fillOldE;
  return outPath;
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'vanguard', name: 'mini_vanguard', fn: buildVanguard },
  { key: 'archer', name: 'mini_archer', fn: buildArcher },
  { key: 'mage', name: 'mini_mage', fn: buildMage },
  { key: 'cleric', name: 'mini_cleric', fn: buildCleric, sprite: 'class_cleric.png' },
  { key: 'dancer', name: 'mini_dancer', fn: buildDancer, sprite: 'class_dancer.png' },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.name);
  let spritePath = null;
  if (b.sprite) {
    spritePath = await renderSprite(stats.ob.name, `${SPRITE_DIR}/${b.sprite}`);
  }
  const sheet = await renderSheet(b.key);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    export: stats.export,
    sprite: spritePath,
    sheet,
  });
  cleanupHero();
}

return {
  heroes: results,
  scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`),
};
