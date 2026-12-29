// Baku Psychoscript (Wave 2 mini iteration, group class01):
// Upgrades the two generic class/canonical fallback miniatures:
//   assets/models/units/mini_vanguard.glb  (infantry 0.92..1.08, boots Z=0)
//   assets/models/units/mini_cavalier.glb  (mounted 1.10..1.22, hooves Z=0)
// Both are single joined multi-material meshes (<=2800 tris, <=7 materials),
// face Blender -Y, grounded at Z=0, footprint within +/-0.42.
// Writes QA 4-angle Cycles sheets to /tmp/baku_qa/iterate_<key>.png.
//
// Run (through the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku; BA=~/.local/bin/ba
//     session="ds-baku-iter-class01"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class01.js
//   '

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let miniMats = [];
let parts = [];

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
  for (let i = 0; i < miniMats.length; i++) {
    try { D.materials.remove(miniMats[i]); } catch (e) {}
  }
  miniMats = [];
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
  miniMats.push(m);
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers (baked world-space geometry, identity object transforms)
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

const dTaperBot = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };
const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };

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

function shapeAt(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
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
// 1. VANGUARD — iconic class swordsman: steel-blue half-plate over navy
//    brigandine, royal-blue tabard + cape with gold hem, ivory sun heraldry,
//    open sallet helm with gold comb crest + blue/ivory plume, kite shield
//    with steel/gold rim and sunburst, broadsword with flared crossguard,
//    belt + pouch + layered tassets/pauldrons.
// ---------------------------------------------------------------------------

function buildVanguard() {
  const Steel = makeMat('VanguardSteel', '#9fb3cc', 0.28, 0.86);
  const Gold = makeMat('VanguardGold', '#dba740', 0.30, 0.78);
  const Blue = makeMat('VanguardRoyalBlue', '#2a55b6', 0.70, 0.0);
  const Navy = makeMat('VanguardNavy', '#1d2a4a', 0.78, 0.0);
  const Leather = makeMat('VanguardLeather', '#5e4029', 0.80, 0.0);
  const Skin = makeMat('VanguardSkin', '#eab890', 0.62, 0.0);
  const Ivory = makeMat('VanguardIvory', '#e9e1d2', 0.58, 0.0);

  // ---- legs: boots, steel toecaps, greaves, knee cops, navy breeches, tassets ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.132, 0.205, 0.100], [sx * 0.108, -0.040, 0.050], [0, 0, sx * 0.10], 0.022, 'vg_boot');
    boxAt(Steel, [0.102, 0.078, 0.058], [sx * 0.108, -0.118, 0.052], [0, 0, sx * 0.10], 0, 'vg_toecap');
    limb(Steel, [sx * 0.105, -0.010, 0.268], [sx * 0.106, -0.030, 0.085], 0.066, 0.054, 8, 'vg_greave');
    icoAt(Steel, [0.068, 0.064, 0.056], [sx * 0.105, -0.042, 0.272], null, 1, 'vg_knee');
    icoAt(Gold, [0.028, 0.026, 0.028], [sx * 0.105, -0.096, 0.272], null, 1, 'vg_knee_stud');
    limb(Navy, [sx * 0.090, 0.014, 0.455], [sx * 0.105, -0.004, 0.260], 0.083, 0.063, 8, 'vg_thigh');
    // hanging steel tasset + gold hem on each outer hip
    boxAt(Steel, [0.042, 0.150, 0.150], [sx * 0.172, 0.000, 0.405], [0, sx * 0.14, 0], 0.012, 'vg_tasset');
    boxAt(Gold, [0.046, 0.152, 0.024], [sx * 0.178, 0.000, 0.328], [0, sx * 0.14, 0], 0, 'vg_tasset_hem');
  }

  // ---- pelvis / navy tunic skirt / royal-blue tabard with sun heraldry ----
  boxAt(Navy, [0.255, 0.190, 0.140], [0, 0.005, 0.460], null, 0.026, 'vg_pelvis');
  ringLoft(Navy, [
    { z: 0.300, rx: 0.180, ry: 0.138, cy: 0.010 },
    { z: 0.395, rx: 0.164, ry: 0.128, cy: 0.007 },
    { z: 0.490, rx: 0.146, ry: 0.118, cy: 0.004 },
  ], 8, false, 'vg_skirt');
  boxAt(Blue, [0.138, 0.030, 0.255], [0, -0.148, 0.328], [0.065, 0, 0], 0.010, 'vg_tabard');
  boxAt(Gold, [0.144, 0.026, 0.028], [0, -0.160, 0.205], [0.065, 0, 0], 0, 'vg_tabard_hem');
  const tabM = TRS([0, -0.167, 0.360], [0.065, 0, 0], null);
  icoWithM(Ivory, [0.038, 0.014, 0.038], tabM, 1, 'vg_tabard_sun');
  icoWithM(Gold, [0.020, 0.012, 0.020], tabM.matmul(Matrix.Translation(Vector([0, -0.010, 0]))), 1, 'vg_tabard_sun_heart');

  // ---- layered torso: navy brigandine plackart + steel breastplate + gold trim ----
  ringLoft(Navy, [
    { z: 0.420, rx: 0.174, ry: 0.130, cy: 0.002 },
    { z: 0.475, rx: 0.188, ry: 0.138, cy: 0.002 },
    { z: 0.535, rx: 0.188, ry: 0.138, cy: 0.002 },
  ], 10, false, 'vg_brigandine');
  ringLoft(Steel, [
    { z: 0.505, rx: 0.184, ry: 0.134, cy: 0.002 },
    { z: 0.560, rx: 0.196, ry: 0.140, cy: 0.002 },
    { z: 0.650, rx: 0.204, ry: 0.146, cy: 0.000 },
    { z: 0.722, rx: 0.188, ry: 0.132, cy: 0.000 },
    { z: 0.755, rx: 0.146, ry: 0.108, cy: 0.000 },
    { z: 0.776, rx: 0.088, ry: 0.080, cy: 0.000 },
  ], 10, false, 'vg_breastplate');
  ringLoft(Gold, [
    { z: 0.500, rx: 0.190, ry: 0.140, cy: 0.002 },
    { z: 0.524, rx: 0.194, ry: 0.143, cy: 0.002 },
  ], 10, false, 'vg_plate_trim');
  // chest sun device: gold diamond + ivory heart
  boxAt(Gold, [0.066, 0.022, 0.066], [0, -0.146, 0.648], [0, Math.PI / 4, 0], 0, 'vg_chest_diamond');
  icoAt(Ivory, [0.022, 0.014, 0.022], [0, -0.160, 0.648], null, 1, 'vg_chest_sun');
  // gorget / collar
  ringLoft(Navy, [
    { z: 0.748, rx: 0.098, ry: 0.088 },
    { z: 0.794, rx: 0.080, ry: 0.074 },
  ], 8, false, 'vg_collar');
  ringLoft(Gold, [
    { z: 0.784, rx: 0.091, ry: 0.083 },
    { z: 0.802, rx: 0.085, ry: 0.079 },
  ], 8, false, 'vg_collar_trim');
  // leather belt + gold buckle + ivory stud
  ringLoft(Leather, [
    { z: 0.446, rx: 0.186, ry: 0.136, cy: 0.002 },
    { z: 0.486, rx: 0.194, ry: 0.142, cy: 0.002 },
  ], 10, false, 'vg_belt');
  boxAt(Gold, [0.064, 0.028, 0.064], [0, -0.146, 0.466], null, 0, 'vg_buckle');
  boxAt(Ivory, [0.028, 0.014, 0.032], [0, -0.160, 0.466], null, 0, 'vg_buckle_gem');
  // diagonal leather baldric with gold stud
  beam(Leather, [-0.132, -0.124, 0.738], [0.152, -0.158, 0.500], 0.040, 0.020, 0, 'vg_baldric');
  icoAt(Gold, [0.024, 0.016, 0.024], [-0.058, -0.148, 0.668], null, 1, 'vg_baldric_stud');
  // belt pouch on right hip
  boxAt(Leather, [0.082, 0.072, 0.096], [-0.182, -0.070, 0.398], [0, 0, -0.22], 0.018, 'vg_pouch');
  boxAt(Leather, [0.088, 0.078, 0.034], [-0.182, -0.072, 0.436], [0, 0, -0.22], 0, 'vg_pouch_flap');
  icoAt(Gold, [0.018, 0.018, 0.018], [-0.194, -0.112, 0.418], null, 1, 'vg_pouch_clasp');

  // ---- layered pauldrons with gold ridge + stud ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.108, 0.114, 0.090], [sx * 0.234, 0.0, 0.740], null, 1, 'vg_pauldron_dome');
    boxAt(Gold, [0.024, 0.150, 0.034], [sx * 0.242, 0.0, 0.812], null, 0, 'vg_pauldron_ridge');
    boxAt(Steel, [0.156, 0.190, 0.074], [sx * 0.270, 0.0, 0.686], [0, sx * 0.42, 0], 0.018, 'vg_pauldron_mid');
    boxAt(Navy, [0.142, 0.176, 0.060], [sx * 0.292, 0.0, 0.638], [0, sx * 0.52, 0], 0, 'vg_pauldron_low');
    boxAt(Gold, [0.152, 0.184, 0.024], [sx * 0.300, 0.0, 0.610], [0, sx * 0.52, 0], 0, 'vg_pauldron_trim');
    icoAt(Gold, [0.026, 0.026, 0.026], [sx * 0.282, -0.094, 0.688], null, 1, 'vg_pauldron_stud');
  }

  // ---- sweeping royal-blue cape with gold hem + gold clasps/chain ----
  ribbon(Blue, [
    [0.000, 0.108, 0.735],
    [0.012, 0.165, 0.615],
    [0.028, 0.225, 0.455],
    [0.045, 0.272, 0.295],
    [0.060, 0.300, 0.155],
  ], [0.170, 0.200, 0.228, 0.246, 0.250], 0.014, [1, 0, 0], 'vg_cape');
  ribbon(Gold, [
    [0.060, 0.300, 0.174],
    [0.064, 0.311, 0.136],
  ], [0.246, 0.244], 0.010, [1, 0, 0], 'vg_cape_hem');
  // sun heraldry on the back of the cape (faces the rear camera)
  const EM = frameMatrix([0.0175, 0.2005, 0.5656], [0, 0.9323, 0.3496], [1, 0, 0]);
  icoWithM(Gold, [0.030, 0.030, 0.014], EM.matmul(Matrix.Translation(Vector([0, 0, 0.008]))), 1, 'vg_cape_sun');
  const capeRays = [[0.0, 0.106], [Math.PI / 4, 0.088], [Math.PI / 2, 0.106], [3 * Math.PI / 4, 0.088]];
  for (let i = 0; i < capeRays.length; i++) {
    const L = EM.matmul(TRS([0, 0, 0.006], [0, 0, capeRays[i][0]], null));
    boxWithM(Ivory, [0.016, capeRays[i][1], 0.012], L, 0, 'vg_cape_ray_' + i);
  }
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.040, 0.030, 0.040], [sx * 0.112, -0.128, 0.742], null, 1, 'vg_cape_clasp');
  }
  beam(Gold, [-0.098, -0.140, 0.740], [0, -0.152, 0.722], 0.016, 0.014, 0, 'vg_chain_r');
  beam(Gold, [0.098, -0.140, 0.740], [0, -0.152, 0.722], 0.016, 0.014, 0, 'vg_chain_l');

  // ---- right arm + broadsword ----
  limb(Navy, [-0.212, 0.0, 0.700], [-0.268, -0.032, 0.572], 0.062, 0.052, 8, 'vg_uarm_r');
  icoAt(Gold, [0.064, 0.064, 0.058], [-0.272, -0.036, 0.552], null, 1, 'vg_elbow_r');
  limb(Steel, [-0.268, -0.034, 0.556], [-0.296, -0.122, 0.638], 0.058, 0.050, 8, 'vg_vambrace_r');
  icoAt(Skin, [0.046, 0.046, 0.048], [-0.300, -0.138, 0.652], null, 1, 'vg_hand_r');

  const handR = [-0.300, -0.138, 0.652];
  const bladeDir = new Vector([-0.06, -0.10, 0.993]).normalized();
  const guardPos = new Vector(handR).add(bladeDir.mul(0.058));
  const SM = frameMatrix([guardPos.x, guardPos.y, guardPos.z], [bladeDir.x, bladeDir.y, bladeDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.010, hw: 0.048, ht: 0.016 },
    { z: 0.072, hw: 0.054, ht: 0.016 },
    { z: 0.220, hw: 0.046, ht: 0.012 },
    { z: 0.310, hw: 0.036, ht: 0.009 },
    { z: 0.356, hw: 0.004, ht: 0.003 },
  ], SM, 'vg_blade');
  boxWithM(Gold, [0.164, 0.046, 0.036], SM, 0.010, 'vg_guard');
  for (const sx of [-1, 1]) {
    icoWithM(Gold, [0.023, 0.023, 0.023], SM.matmul(Matrix.Translation(Vector([sx * 0.086, 0, 0]))), 1, 'vg_guard_finial');
  }
  limb(Leather, tf(SM, 0, 0, -0.006), tf(SM, 0, 0, -0.112), 0.024, 0.022, 8, 'vg_grip');
  icoWithM(Gold, [0.034, 0.030, 0.034], SM.matmul(Matrix.Translation(Vector([0, 0, -0.128]))), 1, 'vg_pommel');
  icoWithM(Ivory, [0.015, 0.014, 0.015], SM.matmul(Matrix.Translation(Vector([0, 0, -0.158]))), 1, 'vg_pommel_gem');

  // ---- left arm + sunburst kite shield ----
  limb(Navy, [0.212, 0.0, 0.700], [0.276, -0.012, 0.570], 0.062, 0.052, 8, 'vg_uarm_l');
  icoAt(Gold, [0.064, 0.064, 0.058], [0.280, -0.016, 0.548], null, 1, 'vg_elbow_l');
  limb(Steel, [0.278, -0.014, 0.554], [0.250, -0.104, 0.566], 0.058, 0.050, 8, 'vg_vambrace_l');
  icoAt(Skin, [0.046, 0.046, 0.048], [0.246, -0.118, 0.566], null, 1, 'vg_hand_l');

  const shieldM = TRS([0.246, -0.190, 0.556], [0, 0, 0.215], null);
  const outerPts = [
    [0, -0.232], [0.126, -0.026], [0.146, 0.200], [-0.146, 0.200], [-0.126, -0.026],
  ];
  extrudePoly(Steel, outerPts, 0.050, shieldM, 0.010, 'vg_shield_rim');
  const scalePts = (pts, s, cz) => pts.map((p) => [p[0] * s, cz + (p[1] - cz) * s]);
  extrudePoly(Gold, scalePts(outerPts, 0.88, 0.020), 0.018,
    shieldM.matmul(Matrix.Translation(Vector([0, -0.022, 0]))), 0, 'vg_shield_frame');
  extrudePoly(Blue, scalePts(outerPts, 0.76, 0.020), 0.018,
    shieldM.matmul(Matrix.Translation(Vector([0, -0.032, 0]))), 0, 'vg_shield_face');
  // ivory sunburst rays (4 crossed bars = 8 rays) + gold heart
  const sunC = [0, 0.026];
  const raySpecs = [[0.0, 0.108], [Math.PI / 4, 0.090], [Math.PI / 2, 0.108], [3 * Math.PI / 4, 0.090]];
  for (let i = 0; i < raySpecs.length; i++) {
    const L = shieldM.matmul(TRS([sunC[0], -0.046, sunC[1]], [0, raySpecs[i][0], 0], null));
    boxWithM(Ivory, [0.018, 0.014, raySpecs[i][1]], L, 0, 'vg_sun_ray_' + i);
  }
  icoWithM(Ivory, [0.032, 0.014, 0.032],
    shieldM.matmul(TRS([sunC[0], -0.048, sunC[1]], null, null)), 1, 'vg_sun_disc');
  icoWithM(Gold, [0.024, 0.018, 0.024],
    shieldM.matmul(TRS([sunC[0], -0.058, sunC[1]], null, null)), 1, 'vg_shield_boss');

  // ---- head / face / sallet helm with comb crest + blue-ivory plume ----
  limb(Skin, [0, -0.004, 0.748], [0, -0.008, 0.808], 0.054, 0.050, 8, 'vg_neck');
  icoAt(Skin, [0.110, 0.106, 0.116], [0, -0.008, 0.862], null, 2, 'vg_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Ivory, [0.026, 0.012, 0.024], [sx * 0.044, -0.102, 0.872], null, 1, 'vg_eye_white');
    icoAt(Navy, [0.014, 0.010, 0.016], [sx * 0.044, -0.110, 0.870], null, 1, 'vg_eye');
    boxAt(Leather, [0.050, 0.014, 0.014], [sx * 0.044, -0.108, 0.904], [0, -sx * 0.16, 0], 0, 'vg_brow');
  }
  icoAt(Skin, [0.020, 0.022, 0.024], [0, -0.112, 0.858], null, 1, 'vg_nose');
  // chestnut hair/sideburns under helm
  icoAt(Leather, [0.118, 0.110, 0.098], [0, 0.028, 0.905], null, 1, 'vg_hair');
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.026, 0.050, 0.062], [sx * 0.098, -0.040, 0.855], null, 0, 'vg_sideburn');
  }
  // helm dome + gold brow band
  icoAt(Steel, [0.128, 0.132, 0.100], [0, 0.010, 0.950], null, 2, 'vg_helm', true);
  ringLoft(Gold, [
    { z: 0.928, rx: 0.130, ry: 0.133, cy: 0.010 },
    { z: 0.952, rx: 0.133, ry: 0.135, cy: 0.010 },
  ], 8, false, 'vg_helm_band');
  // raised visor brim + gold lip
  boxAt(Steel, [0.214, 0.060, 0.044], [0, -0.100, 0.964], [-0.18, 0, 0], 0.012, 'vg_visor');
  boxAt(Gold, [0.220, 0.024, 0.018], [0, -0.128, 0.955], [-0.18, 0, 0], 0, 'vg_visor_trim');
  // cheek plates + studs
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.030, 0.088, 0.100], [sx * 0.112, -0.036, 0.872], [0, 0, sx * 0.06], 0.010, 'vg_cheek');
    icoAt(Gold, [0.016, 0.014, 0.016], [sx * 0.126, -0.070, 0.868], null, 1, 'vg_cheek_stud');
  }
  // sallet neck tail flaring at back/sides
  ringLoft(Steel, [
    { z: 0.826, rx: 0.116, ry: 0.104, cy: 0.058 },
    { z: 0.890, rx: 0.132, ry: 0.122, cy: 0.032 },
  ], 8, false, 'vg_necktail');
  // gold comb crest + blue plume with ivory tip
  ribbon(Gold, [
    [0, -0.080, 0.996],
    [0, -0.012, 1.052],
    [0, 0.062, 1.044],
    [0, 0.130, 0.998],
  ], [0.020, 0.028, 0.026, 0.018], 0.010, [1, 0, 0], 'vg_crest');
  ribbon(Blue, [
    [0, 0.010, 1.050],
    [0, 0.075, 1.054],
    [0, 0.140, 1.030],
    [0, 0.198, 0.974],
    [0, 0.232, 0.904],
  ], [0.026, 0.036, 0.038, 0.032, 0.016], 0.015, [1, 0, 0], 'vg_plume');
  ribbon(Ivory, [
    [0, 0.198, 0.974],
    [0, 0.232, 0.904],
    [0, 0.246, 0.842],
  ], [0.032, 0.022, 0.008], 0.014, [1, 0, 0], 'vg_plume_tip');
}

// ---------------------------------------------------------------------------
// 2. CAVALIER — iconic class mounted lancer: golden-dun warhorse with dark
//    points and ivory socks, royal-blue caparison with gold hem + ivory
//    chevrons, steel peytral/crinet/chamfron with gold trim, rider in mid-
//    weight blue-steel armor with surcoat chevron, open sallet with tall
//    blue-ivory plume, short blue cape, chevron kite shield, dark-shafted
//    lance with gold vamplate + blue pennon, saddlebag + stirrups + reins.
// ---------------------------------------------------------------------------

function buildCavalier() {
  const Dun = makeMat('CavalierDun', '#bb8b55', 0.60, 0.05);
  const Point = makeMat('CavalierPoints', '#2f241b', 0.82, 0.0);
  const Steel = makeMat('CavalierSteel', '#a4b4c9', 0.29, 0.86);
  const Gold = makeMat('CavalierGold', '#dca83f', 0.30, 0.78);
  const Blue = makeMat('CavalierRoyalBlue', '#2a55b6', 0.70, 0.0);
  const Ivory = makeMat('CavalierIvory', '#eee6d6', 0.60, 0.0);
  const Skin = makeMat('CavalierSkin', '#eab890', 0.62, 0.0);

  // ---- horse body ----
  icoAt(Dun, [0.138, 0.262, 0.152], [0, 0.015, 0.600], null, 2, 'cv_barrel');
  shapeAt(Dun, [0.228, 0.165, 0.235], [0, -0.192, 0.605], null, null, 0.040, 'cv_chest');
  shapeAt(Dun, [0.250, 0.205, 0.255], [0, 0.228, 0.612], null, dTaperTop(0.92, 0.9), 0.050, 'cv_rump');
  beam(Dun, [0, -0.208, 0.665], [0, -0.274, 0.905], 0.190, 0.158, 0.035, 'cv_neck');
  beam(Dun, [0, -0.266, 0.905], [0, -0.326, 0.812], 0.142, 0.124, 0.030, 'cv_head');
  boxAt(Dun, [0.102, 0.064, 0.076], [0, -0.340, 0.812], [0.86, 0, 0], 0, 'cv_muzzle');
  for (const sx of [-1, 1]) {
    limb(Dun, [sx * 0.050, -0.236, 0.934], [sx * 0.070, -0.228, 0.982], 0.032, 0.004, 4, 'cv_ear');
    icoAt(Point, [0.018, 0.014, 0.019], [sx * 0.070, -0.312, 0.892], null, 1, 'cv_eye');
  }
  // frames for neck armor (local -y = throat) and face armor (local +y = nose bridge)
  const NM = frameMatrix([0, -0.241, 0.785], [0, -0.066, 0.240], [1, 0, 0]);
  const HM = frameMatrix([0, -0.296, 0.8585], [0, -0.060, -0.093], [1, 0, 0]);
  // dark mane locks along neck crest + forelock
  boxWithM(Point, [0.062, 0.058, 0.100], NM.matmul(TRS([0, 0.094, 0.075], [0.25, 0, 0], null)), 0, 'cv_mane1');
  boxWithM(Point, [0.066, 0.060, 0.100], NM.matmul(TRS([0, 0.094, 0.000], [0.20, 0, 0], null)), 0, 'cv_mane2');
  boxWithM(Point, [0.068, 0.060, 0.095], NM.matmul(TRS([0, 0.092, -0.075], [0.15, 0, 0], null)), 0, 'cv_mane3');
  // dark flowing tail
  tubePolyline(Point, [
    [0.0, 0.300, 0.745],
    [0.008, 0.330, 0.650],
    [0.014, 0.338, 0.540],
    [0.010, 0.326, 0.430],
    [0.0, 0.302, 0.362],
  ], [0.048, 0.056, 0.052, 0.040, 0.016], 4, [1, 0, 0], 'cv_tail');

  // ---- four planted legs with ivory socks + dark hooves at Z=0 ----
  for (const sx of [-1, 1]) {
    const fy = -0.196 + sx * 0.028;
    limb(Dun, [sx * 0.105, -0.168, 0.565], [sx * 0.105, fy - 0.004, 0.378], 0.070, 0.052, 6, 'cv_fleg_up');
    limb(Dun, [sx * 0.105, fy - 0.002, 0.366], [sx * 0.105, fy, 0.105], 0.048, 0.040, 6, 'cv_fleg_lo');
    limb(Ivory, [sx * 0.105, fy, 0.150], [sx * 0.105, fy, 0.100], 0.050, 0.047, 6, 'cv_fsock');
    boxAt(Point, [0.114, 0.128, 0.100], [sx * 0.105, fy - 0.010, 0.050], null, 0, 'cv_fhoof');
    const hy = 0.242 - sx * 0.024;
    limb(Dun, [sx * 0.110, 0.220, 0.568], [sx * 0.112, hy + 0.016, 0.384], 0.084, 0.056, 6, 'cv_hleg_up');
    limb(Dun, [sx * 0.112, hy + 0.010, 0.370], [sx * 0.110, hy, 0.105], 0.050, 0.041, 6, 'cv_hleg_lo');
    limb(Ivory, [sx * 0.110, hy, 0.150], [sx * 0.110, hy, 0.100], 0.047, 0.045, 6, 'cv_hsock');
    boxAt(Point, [0.114, 0.128, 0.100], [sx * 0.110, hy - 0.008, 0.050], null, 0, 'cv_hhoof');
  }

  // ---- barding: royal-blue caparison, gold hems, ivory chevrons, steel peytral/crinet/chamfron ----
  for (const sx of [-1, 1]) {
    shapeAt(Blue, [0.030, 0.300, 0.225], [sx * 0.152, 0.018, 0.632], null, dTaperBot(0.94, 0.92), 0.010, 'cv_caparison');
    boxAt(Gold, [0.036, 0.278, 0.028], [sx * 0.153, 0.018, 0.508], null, 0, 'cv_caparison_hem');
    // ivory chevron (V) on flank
    beam(Ivory, [sx * 0.171, -0.076, 0.692], [sx * 0.171, 0.000, 0.598], 0.016, 0.034, 0, 'cv_chev_a', [1, 0, 0]);
    beam(Ivory, [sx * 0.171, 0.076, 0.692], [sx * 0.171, 0.000, 0.598], 0.016, 0.034, 0, 'cv_chev_b', [1, 0, 0]);
  }
  boxAt(Blue, [0.250, 0.034, 0.150], [0, -0.294, 0.560], null, 0, 'cv_chestcloth');
  boxAt(Gold, [0.242, 0.036, 0.028], [0, -0.296, 0.480], null, 0, 'cv_chestcloth_hem');
  boxAt(Gold, [0.044, 0.018, 0.044], [0, -0.314, 0.545], [0, Math.PI / 4, 0], 0, 'cv_chestcloth_diamond');
  boxAt(Blue, [0.262, 0.034, 0.140], [0, 0.324, 0.600], null, 0, 'cv_rumpcloth');
  boxAt(Gold, [0.254, 0.036, 0.028], [0, 0.326, 0.524], null, 0, 'cv_rumpcloth_hem');
  // steel peytral + gold trim + gold/ivory medallion
  shapeAt(Steel, [0.252, 0.074, 0.165], [0, -0.272, 0.675], null, dTaperBot(0.84, 1), 0.026, 'cv_peytral');
  boxAt(Gold, [0.232, 0.030, 0.030], [0, -0.312, 0.708], null, 0, 'cv_peytral_trim');
  icoAt(Gold, [0.040, 0.022, 0.040], [0, -0.318, 0.650], null, 1, 'cv_peytral_boss');
  // segmented steel crinet lames on the throat
  const crinet = [
    [0.176, 0.036, 0.080, -0.072],
    [0.164, 0.034, 0.078, 0.004],
    [0.152, 0.032, 0.074, 0.078],
  ];
  for (let i = 0; i < crinet.length; i++) {
    const c = crinet[i];
    boxWithM(Steel, [c[0], c[1], c[2]], NM.matmul(TRS([0, -0.088, c[3]], null, null)), 0, 'cv_crinet_' + i);
  }
  // steel chamfron + gold ridge + noseband
  const chM = HM.matmul(TRS([0, 0.070, 0.016], null, null));
  boxWithM(Steel, [0.152, 0.032, 0.104], chM, 0, 'cv_chamfron');
  boxWithM(Gold, [0.028, 0.016, 0.096], chM.matmul(TRS([0, 0.020, 0], null, null)), 0, 'cv_chamfron_ridge');
  boxWithM(Gold, [0.156, 0.028, 0.026], HM.matmul(TRS([0, 0.056, 0.052], null, null)), 0, 'cv_noseband');

  // ---- saddle, blanket, saddlebag, stirrups ----
  boxAt(Blue, [0.300, 0.285, 0.032], [0, 0.026, 0.752], null, 0, 'cv_blanket');
  shapeAt(Point, [0.236, 0.230, 0.072], [0, 0.026, 0.806], null, dTaperBot(0.95, 0.9), 0.022, 'cv_saddle');
  boxAt(Point, [0.094, 0.050, 0.086], [0, -0.082, 0.852], [0.25, 0, 0], 0, 'cv_pommel');
  boxAt(Point, [0.118, 0.050, 0.094], [0, 0.136, 0.860], [-0.30, 0, 0], 0, 'cv_cantle');
  boxAt(Point, [0.078, 0.135, 0.120], [-0.178, 0.185, 0.655], [0, 0.10, 0], 0, 'cv_saddlebag');
  boxAt(Point, [0.084, 0.140, 0.042], [-0.178, 0.183, 0.694], [0.10, 0.10, 0], 0, 'cv_saddlebag_flap');
  boxAt(Gold, [0.020, 0.036, 0.032], [-0.218, 0.172, 0.672], [0, 0.10, 0], 0, 'cv_saddlebag_clasp');
  for (const sx of [-1, 1]) {
    boxAt(Point, [0.020, 0.028, 0.155], [sx * 0.164, 0.030, 0.695], null, 0, 'cv_strap');
    boxAt(Steel, [0.070, 0.060, 0.016], [sx * 0.216, -0.018, 0.546], null, 0, 'cv_stirrup');
  }

  // ---- rider: legs / torso / surcoat ----
  boxAt(Steel, [0.210, 0.165, 0.125], [0, 0.028, 0.872], null, 0.026, 'cv_pelvis');
  for (const sx of [-1, 1]) {
    limb(Steel, [sx * 0.104, 0.030, 0.874], [sx * 0.202, -0.032, 0.800], 0.060, 0.050, 6, 'cv_thigh');
    icoAt(Gold, [0.048, 0.048, 0.044], [sx * 0.204, -0.034, 0.794], null, 1, 'cv_knee');
    limb(Steel, [sx * 0.204, -0.030, 0.788], [sx * 0.220, 0.000, 0.640], 0.054, 0.045, 6, 'cv_shin');
    boxAt(Point, [0.086, 0.145, 0.090], [sx * 0.220, -0.022, 0.598], null, 0, 'cv_boot');
  }
  ringLoft(Steel, [
    { z: 0.835, rx: 0.128, ry: 0.102, cy: 0.026 },
    { z: 0.892, rx: 0.148, ry: 0.112, cy: 0.026 },
    { z: 0.972, rx: 0.154, ry: 0.114, cy: 0.024 },
    { z: 1.030, rx: 0.134, ry: 0.100, cy: 0.022 },
    { z: 1.056, rx: 0.082, ry: 0.072, cy: 0.020 },
  ], 8, false, 'cv_breastplate');
  // royal-blue surcoat panel + gold hem + gold chevron (V)
  boxAt(Blue, [0.122, 0.024, 0.215], [0, -0.080, 0.918], [0.05, 0, 0], 0, 'cv_surcoat');
  boxAt(Gold, [0.126, 0.026, 0.028], [0, -0.092, 0.812], [0.05, 0, 0], 0, 'cv_surcoat_hem');
  beam(Gold, [0.050, -0.094, 0.970], [0.0, -0.102, 0.900], 0.020, 0.024, 0, 'cv_tab_chev_a', [0, 1, 0]);
  beam(Gold, [-0.050, -0.094, 0.970], [0.0, -0.102, 0.900], 0.020, 0.024, 0, 'cv_tab_chev_b', [0, 1, 0]);
  // belt + buckle
  ringLoft(Point, [
    { z: 0.842, rx: 0.150, ry: 0.114, cy: 0.026 },
    { z: 0.870, rx: 0.154, ry: 0.118, cy: 0.026 },
  ], 8, false, 'cv_belt');
  boxAt(Gold, [0.052, 0.024, 0.050], [0, -0.089, 0.856], null, 0, 'cv_buckle');
  // gorget + gold collar
  ringLoft(Steel, [
    { z: 1.046, rx: 0.100, ry: 0.090, cy: 0.022 },
    { z: 1.078, rx: 0.086, ry: 0.080, cy: 0.020 },
  ], 8, false, 'cv_gorget');
  ringLoft(Gold, [
    { z: 1.070, rx: 0.092, ry: 0.085, cy: 0.020 },
    { z: 1.086, rx: 0.086, ry: 0.080, cy: 0.020 },
  ], 8, false, 'cv_gorget_trim');
  // layered pauldrons
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.100, 0.106, 0.082], [sx * 0.196, 0.028, 1.050], null, 1, 'cv_pauldron_dome');
    boxAt(Steel, [0.138, 0.168, 0.078], [sx * 0.228, 0.028, 0.996], [0, sx * 0.42, 0], 0, 'cv_pauldron_lame');
    boxAt(Gold, [0.146, 0.174, 0.024], [sx * 0.242, 0.028, 0.958], [0, sx * 0.42, 0], 0, 'cv_pauldron_trim');
  }

  // ---- short royal-blue cape with gold hem + clasps ----
  ribbon(Blue, [
    [0.000, 0.108, 1.040],
    [0.000, 0.160, 0.975],
    [0.000, 0.208, 0.890],
    [0.000, 0.240, 0.802],
  ], [0.168, 0.192, 0.206, 0.200], 0.012, [1, 0, 0], 'cv_cape');
  ribbon(Gold, [
    [0.000, 0.240, 0.820],
    [0.000, 0.252, 0.790],
  ], [0.202, 0.198], 0.009, [1, 0, 0], 'cv_cape_hem');
  // gold chevron heraldry on the back of the cape (faces the rear camera)
  const capeOut = new Vector([0, 0.8708, 0.4916]);
  const capeDown = new Vector([0, 0.4916, -0.8708]);
  const capeSurf = new Vector([0, 0.2108, 0.9114]);
  const capePt = (a, b) => {
    const p = capeSurf.add(new Vector([a, 0, 0])).add(capeDown.mul(b)).add(capeOut.mul(0.006));
    return [p.x, p.y, p.z];
  };
  const cApex = capePt(0, 0.064);
  const cL = capePt(0.062, -0.010);
  const cR = capePt(-0.062, -0.010);
  beam(Gold, cL, cApex, 0.020, 0.026, 0, 'cv_cape_chev_a', [0, 1, 0]);
  beam(Gold, cR, cApex, 0.020, 0.026, 0, 'cv_cape_chev_b', [0, 1, 0]);
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.030, 0.022, 0.030], [sx * 0.088, -0.062, 1.040], null, 1, 'cv_clasp');
  }

  // ---- right arm + couched lance with vamplate, gold collar, steel head, blue pennon ----
  const handR = [-0.236, -0.150, 0.975];
  limb(Steel, [-0.186, 0.030, 1.032], [-0.228, -0.032, 0.952], 0.058, 0.048, 6, 'cv_uarm_r');
  icoAt(Gold, [0.046, 0.046, 0.042], [-0.230, -0.036, 0.946], null, 1, 'cv_elbow_r');
  limb(Steel, [-0.230, -0.034, 0.942], [-0.234, -0.142, 0.974], 0.050, 0.042, 6, 'cv_vambrace_r');
  icoAt(Point, [0.048, 0.052, 0.050], handR, null, 1, 'cv_hand_r');

  const ld = new Vector([-0.06, -0.90, 0.43]).normalized();
  const hV = new Vector(handR);
  const lButt = hV.sub(ld.mul(0.34));
  const lBase = hV.add(ld.mul(0.175));
  const lTip = lBase.add(ld.mul(0.108));
  limb(Point, [lButt.x, lButt.y, lButt.z], [lBase.x, lBase.y, lBase.z], 0.020, 0.018, 6, 'cv_lance_shaft');
  const vg1 = hV.add(ld.mul(0.032));
  const vg2 = hV.add(ld.mul(0.056));
  limb(Gold, [vg1.x, vg1.y, vg1.z], [vg2.x, vg2.y, vg2.z], 0.056, 0.026, 6, 'cv_lance_vamplate');
  const cl1 = lBase.sub(ld.mul(0.022));
  const cl2 = lBase.add(ld.mul(0.014));
  limb(Gold, [cl1.x, cl1.y, cl1.z], [cl2.x, cl2.y, cl2.z], 0.036, 0.030, 6, 'cv_lance_collar');
  const SM2 = frameMatrix([lBase.x, lBase.y, lBase.z], [ld.x, ld.y, ld.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: -0.012, hw: 0.020, ht: 0.020 },
    { z: 0.020, hw: 0.046, ht: 0.020 },
    { z: 0.070, hw: 0.048, ht: 0.016 },
    { z: 0.112, hw: 0.004, ht: 0.003 },
  ], SM2, 'cv_lance_head');
  // pennon streaming back from below the spearhead
  const p0 = hV.add(ld.mul(0.112));
  ribbon(Blue, [
    [p0.x, p0.y, p0.z],
    [p0.x + 0.030, p0.y + 0.070, p0.z + 0.038],
    [p0.x + 0.052, p0.y + 0.140, p0.z + 0.064],
    [p0.x + 0.058, p0.y + 0.205, p0.z + 0.050],
  ], [0.022, 0.050, 0.052, 0.026], 0.009, [0, 0, 1], 'cv_pennon');
  ribbon(Ivory, [
    [p0.x + 0.056, p0.y + 0.150, p0.z + 0.064],
    [p0.x + 0.058, p0.y + 0.208, p0.z + 0.050],
  ], [0.030, 0.016], 0.005, [0, 0, 1], 'cv_pennon_tip');

  // ---- left arm + chevron kite shield ----
  const handL = [0.186, -0.160, 0.988];
  limb(Steel, [0.186, 0.030, 1.032], [0.224, -0.034, 0.952], 0.058, 0.048, 6, 'cv_uarm_l');
  icoAt(Gold, [0.046, 0.046, 0.042], [0.226, -0.038, 0.946], null, 1, 'cv_elbow_l');
  limb(Steel, [0.226, -0.036, 0.942], [0.190, -0.146, 0.984], 0.050, 0.042, 6, 'cv_vambrace_l');
  icoAt(Point, [0.048, 0.052, 0.050], handL, null, 1, 'cv_hand_l');
  const shM = TRS([0.244, -0.182, 0.930], [0, 0, 0.20], null);
  const shPts = [
    [0, -0.176], [0.102, -0.022], [0.114, 0.134], [-0.114, 0.134], [-0.102, -0.022],
  ];
  extrudePoly(Steel, shPts, 0.044, shM, 0, 'cv_shield_rim');
  const shScale = (pts, s, cz) => pts.map((p) => [p[0] * s, cz + (p[1] - cz) * s]);
  extrudePoly(Gold, shScale(shPts, 0.88, 0.010), 0.016,
    shM.matmul(Matrix.Translation(Vector([0, -0.020, 0]))), 0, 'cv_shield_frame');
  extrudePoly(Blue, shScale(shPts, 0.76, 0.010), 0.016,
    shM.matmul(Matrix.Translation(Vector([0, -0.030, 0]))), 0, 'cv_shield_face');
  const chApex = tf(shM, 0, -0.042, -0.058);
  const chL = tf(shM, 0.066, -0.040, 0.070);
  const chR = tf(shM, -0.066, -0.040, 0.070);
  beam(Gold, chL, chApex, 0.020, 0.024, 0, 'cv_shield_chev_l', [0, 1, 0]);
  beam(Gold, chR, chApex, 0.020, 0.024, 0, 'cv_shield_chev_r', [0, 1, 0]);
  icoWithM(Ivory, [0.026, 0.016, 0.026], shM.matmul(TRS([0, -0.042, 0.032], null, null)), 1, 'cv_shield_boss');

  // ---- reins + gold bit rings ----
  for (const sx of [-1, 1]) {
    beam(Point, [sx * 0.066, -0.326, 0.806], [handL[0] - 0.01, handL[1] - 0.004, handL[2] - 0.004], 0.014, 0.014, 0, 'cv_rein');
  }

  // ---- rider head / face / open sallet helm with gold visor rim + blue-ivory plume ----
  limb(Skin, [0, 0.024, 1.046], [0, 0.004, 1.088], 0.048, 0.044, 8, 'cv_neck');
  icoAt(Skin, [0.106, 0.102, 0.104], [0, 0.000, 1.098], null, 2, 'cv_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Point, [0.016, 0.011, 0.018], [sx * 0.041, -0.098, 1.106], null, 1, 'cv_eye');
    boxAt(Point, [0.048, 0.012, 0.013], [sx * 0.041, -0.094, 1.139], [0, -sx * 0.16, 0], 0, 'cv_brow');
    boxAt(Point, [0.024, 0.048, 0.060], [sx * 0.094, -0.032, 1.088], [0, 0, sx * 0.08], 0, 'cv_sideburn');
  }
  icoAt(Steel, [0.124, 0.118, 0.072], [0, 0.036, 1.130], null, 2, 'cv_helm', true);
  boxAt(Steel, [0.196, 0.058, 0.040], [0, -0.064, 1.170], [-0.20, 0, 0], 0, 'cv_visor');
  boxAt(Gold, [0.202, 0.022, 0.018], [0, -0.096, 1.160], [-0.20, 0, 0], 0, 'cv_visor_trim');
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.028, 0.078, 0.094], [sx * 0.106, -0.010, 1.086], [0, 0, sx * 0.06], 0, 'cv_cheek');
  }
  ringLoft(Steel, [
    { z: 1.050, rx: 0.110, ry: 0.094, cy: 0.050 },
    { z: 1.112, rx: 0.128, ry: 0.110, cy: 0.044 },
  ], 8, false, 'cv_necktail');
  ribbon(Gold, [
    [0, -0.050, 1.184],
    [0, 0.014, 1.202],
    [0, 0.090, 1.196],
    [0, 0.148, 1.168],
  ], [0.020, 0.026, 0.024, 0.016], 0.007, [1, 0, 0], 'cv_crest');
  ribbon(Blue, [
    [0, 0.030, 1.186],
    [0, 0.105, 1.180],
    [0, 0.180, 1.146],
    [0, 0.245, 1.092],
    [0, 0.290, 1.028],
  ], [0.026, 0.040, 0.042, 0.034, 0.018], 0.015, [1, 0, 0], 'cv_plume');
  ribbon(Ivory, [
    [0, 0.245, 1.092],
    [0, 0.290, 1.028],
    [0, 0.318, 0.962],
  ], [0.036, 0.024, 0.008], 0.014, [1, 0, 0], 'cv_plume_tip');
}

// ---------------------------------------------------------------------------
// QA stage, join/measure/validate, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 32;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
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
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.001] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);
  miniMats = [];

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 190, [1.0, 0.86, 0.70], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.55], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.60], 160, [0.72, 0.84, 1.0], 1.6);
}

function joinAndMeasure(name, opts) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  // per-part diagnostics (poly count before join)
  const partInfo = [];
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i];
    let t = 0;
    for (let k = 0; k < p.data.polygons.length; k++) t += p.data.polygons[k].loop_total - 2;
    let px0 = 9, px1 = -9, py0 = 9, py1 = -9, pz0 = 9, pz1 = -9;
    for (let k = 0; k < p.data.vertices.length; k++) {
      const co = p.data.vertices[k].co;
      if (co.x < px0) px0 = co.x; if (co.x > px1) px1 = co.x;
      if (co.y < py0) py0 = co.y; if (co.y > py1) py1 = co.y;
      if (co.z < pz0) pz0 = co.z; if (co.z > pz1) pz1 = co.z;
    }
    p._tris = t;
    p._bb = [px0, px1, py0, py1, pz0, pz1];
    partInfo.push([p.name, t]);
  }
  partInfo.sort((a, b) => b[1] - a[1]);
  const byTrisStr = parts.slice().sort((a, b) => b._tris - a._tris).slice(0, 45).map((p) => `${p.name}:${p._tris}`);
  const offenders = [];
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i], b = p._bb;
    if (b[0] < -0.42 || b[1] > 0.42 || b[2] < -0.42 || b[3] > 0.42 || b[4] < -0.002) {
      offenders.push(`${p.name}[x ${b[0].toFixed(3)}..${b[1].toFixed(3)} y ${b[2].toFixed(3)}..${b[3].toFixed(3)} z ${b[4].toFixed(3)}]`);
    }
  }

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
  const stats = {
    name,
    obj: ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    height: +(mx[2] - mn[2]).toFixed(4),
    topParts: partInfo.slice(0, 10),
  };
  // ---- hard contract validation (throws -> run rolls back) ----
  const errs = [];
  if (tris > 2800) errs.push(`tris ${tris} > 2800`);
  if (matList.length > 7) errs.push(`materials ${matList.length} > 7`);
  if (Math.abs(mn[2]) > 0.004) errs.push(`not grounded (minZ=${mn[2].toFixed(4)})`);
  if (opts.ground) {
    if (mn[2] < -0.002 || mn[2] > 0.002) errs.push(`ground contact off (minZ=${mn[2].toFixed(4)})`);
  }
  if (mx[2] < opts.zmax[0] || mx[2] > opts.zmax[1]) {
    errs.push(`height out of band (maxZ=${mx[2].toFixed(4)}, want ${opts.zmax[0]}..${opts.zmax[1]})`);
  }
  if (Math.abs(mn[0]) > 0.42 || Math.abs(mx[0]) > 0.42 || Math.abs(mn[1]) > 0.42 || Math.abs(mx[1]) > 0.42) {
    errs.push(`footprint out of +/-0.42 (min=${mn.map((v) => v.toFixed(3))}, max=${mx.map((v) => v.toFixed(3))})`);
  }
  // faces -Y check: shield/face/front features should extend further toward -Y than +Y
  if (errs.length) {
    throw new Error(`${name} contract violation: ${errs.join('; ')} | bounds=${JSON.stringify(stats.bounds)} | offenders=${JSON.stringify(offenders)} | parts=${JSON.stringify(byTrisStr)}`);
  }
  parts = [];
  return stats;
}

async function exportStats(stats) {
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${stats.name}.glb`,
    format: 'GLB',
    objects: [stats.name],
    apply_modifiers: true,
  });
  return {
    path: exp.path,
    bytes: exp.bytes,
    glb_triangles: exp.gltf ? exp.gltf.triangles : null,
    glb_materials: exp.gltf ? exp.gltf.materials : null,
    glb_primitives: exp.gltf ? exp.gltf.primitives : null,
  };
}

async function renderSheet(spec, zmax) {
  const mounted = spec.mounted;
  const tz = (mounted ? 0.50 : 0.50) * zmax + (mounted ? 0.03 : 0.02);
  const views = mounted ? [
    { label: 'Hero 3/4', location: [1.48, -2.12, 1.34], target: [0, 0, tz], lens: 56 },
    { label: 'Front', location: [0, -2.62, 0.94], target: [0, 0, tz], lens: 56 },
    { label: 'Rear', location: [-1.36, 2.38, 1.28], target: [0, 0, tz], lens: 56 },
    { label: 'Tactical Top', location: [0.86, -1.42, 2.48], target: [0, 0, tz - 0.06], lens: 56 },
  ] : [
    { label: 'Hero 3/4', location: [1.40, -2.02, 1.22], target: [0, 0, tz], lens: 56 },
    { label: 'Front', location: [0, -2.56, 0.82], target: [0, 0, tz], lens: 56 },
    { label: 'Rear', location: [-1.32, 2.30, 1.18], target: [0, 0, tz], lens: 56 },
    { label: 'Tactical Top', location: [0.84, -1.40, 2.36], target: [0, 0, tz - 0.05], lens: 56 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${spec.key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
    cols: 2,
    title: `${spec.key} - Iterated 4-Angle Cycles QA`,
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
// Main: validate both minis first (no export on failure), then export + QA.
// ---------------------------------------------------------------------------

const SPECS = [
  { key: 'vanguard', fn: buildVanguard, zmax: [0.92, 1.08], ground: true, mounted: false },
  { key: 'cavalier', fn: buildCavalier, zmax: [1.10, 1.22], ground: true, mounted: true },
];

await buildStage();

// pass 1: build + validate both before touching any GLB
const measured = [];
for (const spec of SPECS) {
  parts = [];
  spec.fn();
  const name = `mini_${spec.key}`;
  const stats = joinAndMeasure(name, spec);
  measured.push({ spec, stats });
  D.objects.remove(stats.obj, { do_unlink: true });
  cleanupMini();
}
// pass 2: rebuild, export and render QA sheet per mini
const results = [];
for (const m of measured) {
  parts = [];
  m.spec.fn();
  const stats = joinAndMeasure(`mini_${m.spec.key}`, m.spec);
  const exp = await exportStats(stats);
  const sheet = await renderSheet(m.spec, stats.bounds.max[2]);
  results.push({
    key: m.spec.key,
    name: stats.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    topParts: stats.topParts,
    export: exp,
    sheet,
  });
  D.objects.remove(stats.obj, { do_unlink: true });
  cleanupMini();
}

return { group: 'class01', minis: results };
