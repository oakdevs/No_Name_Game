// Baku Psychoscript: Wave-2 detail/uniqueness upgrade for the three flagship
// lead heroes (group char01): rowan, lyra, maren.
//
// Overwrites ONLY:
//   assets/models/units/mini_rowan.glb   (heraldic sun-knight vanguard)
//   assets/models/units/mini_lyra.glb    (teal/forest ranger, auburn braid)
//   assets/models/units/mini_maren.glb   (silver-haired arcane witch)
// QA sheets:
//   /tmp/baku_qa/iterate_<key>.png       (4-angle: Hero 3/4, Front, Rear, Top)
//
// Run (under the machine-wide slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char01"
//     trap "$BA --session \"$session\" session.shutdown >/dev/null 2>&1 || true" EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char01.js
//   '
//
// Hard contract (validated in-script, throws + rolls back on violation):
//   single joined multi-material mesh, <= 2800 tris, <= 7 Principled materials,
//   feet at Z=0, footprint within +-0.42 X/Y, height 0.92..1.08, faces -Y.

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// Debug toggles (flip ONLY while tuning; final run uses all=false / fast=false).
const SKIP_QA = false;
const ONLY_KEY = null;
const QA_SAMPLES = 20;
const QA_TILE = 480;

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let miniMats = [];
let parts = [];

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

function tf(M, p) {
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

// rings: [{z, rx, ry, cx?, cy?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M, caps) {
  const useCaps = caps !== false;
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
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

function ringLoft(mat, rings, sides, smooth, name) {
  return ringLoftWithM(mat, rings, sides, smooth, name, null, true);
}

// Profile [[z, r], ...] revolved around local Z, optionally placed via M.
function latheWithM(mat, profile, sides, M, smooth, name) {
  const rings = profile.map((p) => ({ z: p[0], rx: Math.max(p[1], 1e-4), ry: Math.max(p[1], 1e-4) }));
  return ringLoftWithM(mat, rings, sides, smooth, name, M, true);
}

// Extrude 2D polygon in local XZ plane along local Y (front face at -Y).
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

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...], widthDirs [x,y,z].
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

// ===========================================================================
// 1. mini_rowan — flagship heraldic sun-knight vanguard
//    Cobalt/gold layered plate, sunburst cuirass, 3-tier pauldrons with crest
//    fin, sculpted auburn swept fringe + high voluminous ponytail w/ strand,
//    gold circlet + glowing brow gem, bird-wing hilts longsword, layered
//    sun-kite heraldic shield with raised 8-ray sun emblem, gold-trimmed
//    shoulder mantle + sweeping folded cape, sun clasps + chain + medallion.
// ===========================================================================

function buildRowan() {
  const Steel = makeMat('RowanSteel', '#c6d1e0', 0.25, 0.88);
  const Gold = makeMat('RowanGold', '#e8b445', 0.27, 0.82);
  const Cobalt = makeMat('RowanCobalt', '#2b62cf', 0.66, 0.0);
  const Leather = makeMat('RowanLeather', '#5b3c26', 0.82, 0.0);
  const Skin = makeMat('RowanSkin', '#edb991', 0.62, 0.0);
  const Hair = makeMat('RowanHair', '#a9491d', 0.66, 0.0);
  const Gem = makeMat('RowanGem', '#ffcf7a', 0.30, 0.10, '#ffb84a', 1.8);

  // ---- legs / boots / greaves ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.140, 0.215, 0.105], [sx * 0.108, -0.040, 0.0525], [0, 0, sx * 0.10], 0.022, 'rv_boot');
    icoAt(Steel, [0.056, 0.052, 0.048], [sx * 0.108, -0.128, 0.056], null, 1, 'rv_toecap');
    boxAt(Gold, [0.148, 0.050, 0.026], [sx * 0.108, -0.098, 0.094], [0, 0, sx * 0.10], 0, 'rv_ankle_band');
    limb(Steel, [sx * 0.106, -0.012, 0.272], [sx * 0.106, -0.032, 0.092], 0.070, 0.056, 6, 'rv_greave');
    icoAt(Steel, [0.068, 0.062, 0.060], [sx * 0.106, -0.048, 0.274], null, 1, 'rv_knee');
    boxAt(Gold, [0.044, 0.020, 0.044], [sx * 0.106, -0.104, 0.274], [0, Math.PI / 4, 0], 0, 'rv_knee_diamond');
    limb(Cobalt, [sx * 0.090, 0.018, 0.458], [sx * 0.105, -0.004, 0.265], 0.086, 0.064, 6, 'rv_thigh');
  }

  // ---- hips / layered tunic skirt / tassets / belt ----
  boxAt(Cobalt, [0.260, 0.190, 0.140], [0, 0.006, 0.470], null, 0, 'rv_pelvis');
  ringLoft(Cobalt, [
    { z: 0.300, rx: 0.186, ry: 0.143, cy: 0.008 },
    { z: 0.392, rx: 0.168, ry: 0.129, cy: 0.006 },
    { z: 0.492, rx: 0.150, ry: 0.118, cy: 0.004 },
  ], 8, false, 'rv_skirt');
  // front tabard with gold piping + sun diamond
  boxAt(Cobalt, [0.138, 0.032, 0.270], [0, -0.146, 0.315], [0.07, 0, 0], 0.010, 'rv_tabard');
  boxAt(Gold, [0.146, 0.028, 0.030], [0, -0.166, 0.188], [0.07, 0, 0], 0, 'rv_tabard_trim');
  boxAt(Gold, [0.054, 0.022, 0.054], [0, -0.174, 0.305], [0, Math.PI / 4, 0], 0, 'rv_tabard_emblem');
  icoAt(Gem, [0.022, 0.016, 0.022], [0, -0.190, 0.305], null, 1, 'rv_tabard_gem');
  // steel tassets with gold lower trim
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.056, 0.155, 0.125], [sx * 0.162, 0.0, 0.432], [0, 0, sx * 0.12], 0, 'rv_tasset');
    boxAt(Gold, [0.060, 0.160, 0.026], [sx * 0.171, 0.0, 0.372], [0, 0, sx * 0.12], 0, 'rv_tasset_trim');
  }
  ringLoft(Leather, [
    { z: 0.452, rx: 0.172, ry: 0.133 },
    { z: 0.490, rx: 0.178, ry: 0.137 },
  ], 8, false, 'rv_belt');
  boxAt(Gold, [0.064, 0.026, 0.064], [0, -0.142, 0.471], [0, Math.PI / 4, 0], 0, 'rv_buckle');
  icoAt(Gem, [0.022, 0.016, 0.022], [0, -0.160, 0.471], null, 1, 'rv_buckle_gem');

  // ---- sculpted breastplate + raised sunburst heraldry ----
  ringLoft(Steel, [
    { z: 0.474, rx: 0.166, ry: 0.126 },
    { z: 0.548, rx: 0.194, ry: 0.143 },
    { z: 0.638, rx: 0.213, ry: 0.152 },
    { z: 0.712, rx: 0.200, ry: 0.139 },
    { z: 0.770, rx: 0.118, ry: 0.095 },
  ], 8, false, 'rv_cuirass');
  ringLoft(Gold, [
    { z: 0.466, rx: 0.176, ry: 0.134 },
    { z: 0.496, rx: 0.182, ry: 0.139 },
  ], 8, false, 'rv_waist_trim');
  // gold chevron piping from gorget to sun emblem
  for (const sx of [-1, 1]) {
    beam(Gold, [sx * 0.105, -0.128, 0.722], [0, -0.160, 0.658], 0.020, 0.014, 0, 'rv_chevron');
  }
  // raised 8-ray sun emblem (center disc + 4 long + 4 short rays + gem core)
  icoAt(Gold, [0.036, 0.020, 0.036], [0, -0.162, 0.630], null, 1, 'rv_sun_disc');
  boxAt(Gold, [0.016, 0.016, 0.104], [0, -0.160, 0.630], null, 0, 'rv_sun_ray_v');
  boxAt(Gold, [0.104, 0.016, 0.016], [0, -0.160, 0.630], null, 0, 'rv_sun_ray_h');
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      boxAt(Gold, [0.016, 0.014, 0.070], [sx * 0.034, -0.158, 0.630 + sz * 0.034], [0, sx * sz * Math.PI / 4, 0], 0, 'rv_sun_ray_d');
    }
  }
  icoAt(Gem, [0.022, 0.016, 0.022], [0, -0.176, 0.630], null, 1, 'rv_sun_core');
  // gorget + gold collar trim
  ringLoft(Steel, [
    { z: 0.764, rx: 0.102, ry: 0.091 },
    { z: 0.800, rx: 0.080, ry: 0.074 },
  ], 8, false, 'rv_gorget');
  ringLoft(Gold, [
    { z: 0.760, rx: 0.110, ry: 0.099 },
    { z: 0.780, rx: 0.102, ry: 0.092 },
  ], 8, false, 'rv_gorget_trim');

  // ---- asymmetric 3-tier layered pauldrons + gold crest fin ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.116, 0.122, 0.092], [sx * 0.245, 0.0, 0.752], null, 1, 'rv_pauldron_dome');
    boxAt(Cobalt, [0.075, 0.208, 0.024], [sx * 0.284, 0.0, 0.726], [0, sx * 0.42, 0], 0, 'rv_pauldron_inset');
    boxAt(Steel, [0.152, 0.205, 0.075], [sx * 0.292, 0.0, 0.700], [0, sx * 0.42, 0], 0.016, 'rv_pauldron_mid');
    boxAt(Steel, [0.140, 0.188, 0.055], [sx * 0.308, 0.0, 0.652], [0, sx * 0.58, 0], 0, 'rv_pauldron_low');
    boxAt(Gold, [0.146, 0.194, 0.024], [sx * 0.320, 0.0, 0.630], [0, sx * 0.58, 0], 0, 'rv_pauldron_rim');
    icoAt(Gold, [0.038, 0.042, 0.040], [sx * 0.238, 0.0, 0.822], null, 1, 'rv_pauldron_crest');
  }
  limb(Gold, [0.250, 0.030, 0.822], [0.276, 0.052, 0.902], 0.034, 0.005, 5, 'rv_crest_fin');

  // ---- shoulder mantle + sweeping folded cape + heraldic clasp chain ----
  ringLoft(Cobalt, [
    { z: 0.728, rx: 0.204, ry: 0.140 },
    { z: 0.762, rx: 0.176, ry: 0.122 },
    { z: 0.796, rx: 0.112, ry: 0.098 },
  ], 8, false, 'rv_mantle');
  ringLoft(Gold, [
    { z: 0.760, rx: 0.180, ry: 0.126 },
    { z: 0.774, rx: 0.172, ry: 0.120 },
  ], 8, false, 'rv_mantle_trim');
  ribbon(Cobalt, [
    [0.000, 0.112, 0.752],
    [0.012, 0.190, 0.636],
    [0.036, 0.262, 0.478],
    [0.066, 0.316, 0.310],
    [0.092, 0.336, 0.158],
  ], [0.188, 0.224, 0.254, 0.272, 0.262], 0.016, [1, 0, 0], 'rv_cape');
  ribbon(Gold, [
    [0.099, 0.339, 0.172],
    [0.105, 0.341, 0.130],
  ], [0.262, 0.254], 0.019, [1, 0, 0], 'rv_cape_hem');
  // heraldic sun-diamond crest on the back of the cape
  boxAt(Gold, [0.084, 0.020, 0.084], [0.048, 0.290, 0.468], [0.342, Math.PI / 4, 0], 0, 'rv_cape_crest');
  icoAt(Gem, [0.024, 0.016, 0.024], [0.048, 0.306, 0.468], null, 1, 'rv_cape_crest_gem');
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.042, 0.028, 0.042], [sx * 0.128, -0.126, 0.742], null, 1, 'rv_clasp');
    icoAt(Gem, [0.021, 0.014, 0.021], [sx * 0.128, -0.150, 0.742], null, 1, 'rv_clasp_gem');
  }
  beam(Gold, [-0.102, -0.134, 0.738], [0.102, -0.134, 0.738], 0.020, 0.014, 0, 'rv_chain');
  boxAt(Gold, [0.044, 0.020, 0.044], [0, -0.150, 0.726], [0, Math.PI / 4, 0], 0, 'rv_medallion');
  icoAt(Gem, [0.018, 0.012, 0.018], [0, -0.164, 0.726], null, 1, 'rv_medallion_gem');

  // ---- arms ----
  const handR = [-0.252, -0.128, 0.548];
  const handL = [0.246, -0.126, 0.574];
  // right (-X): sword arm
  limb(Cobalt, [-0.212, 0.0, 0.695], [-0.250, -0.026, 0.580], 0.064, 0.054, 6, 'rv_uarm_r');
  icoAt(Gold, [0.058, 0.058, 0.054], [-0.252, -0.030, 0.570], null, 1, 'rv_elbow_r');
  limb(Steel, [-0.250, -0.030, 0.572], handR, 0.058, 0.050, 6, 'rv_vambrace_r');
  limb(Gold, [-0.250, -0.102, 0.558], [-0.252, -0.123, 0.551], 0.060, 0.058, 6, 'rv_cuff_r');
  icoAt(Skin, [0.048, 0.050, 0.050], handR, null, 1, 'rv_hand_r');
  // left (+X): shield arm
  limb(Cobalt, [0.212, 0.0, 0.695], [0.280, -0.010, 0.580], 0.064, 0.054, 6, 'rv_uarm_l');
  icoAt(Gold, [0.058, 0.058, 0.054], [0.282, -0.012, 0.570], null, 1, 'rv_elbow_l');
  limb(Steel, [0.280, -0.012, 0.572], handL, 0.058, 0.050, 6, 'rv_vambrace_l');
  icoAt(Skin, [0.046, 0.048, 0.048], handL, null, 1, 'rv_hand_l');

  // ---- ornate winged-guard longsword in diagonal guard ----
  const bladeDir = new Vector([-0.090, -0.170, 0.981]).normalized();
  const guardPos = new Vector(handR).add(bladeDir.mul(0.062));
  const SM = frameMatrix([guardPos.x, guardPos.y, guardPos.z], [bladeDir.x, bladeDir.y, bladeDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.006, hw: 0.040, ht: 0.016 },
    { z: 0.052, hw: 0.052, ht: 0.015 },
    { z: 0.080, hw: 0.040, ht: 0.012 },
    { z: 0.160, hw: 0.044, ht: 0.011 },
    { z: 0.280, hw: 0.050, ht: 0.012 },
    { z: 0.362, hw: 0.036, ht: 0.009 },
    { z: 0.414, hw: 0.004, ht: 0.003 },
  ], SM, 'rv_blade');
  // gold ricasso inlay
  boxWithM(Gold, [0.024, 0.032, 0.082], SM.matmul(TRS([0, 0, 0.118], null, null)), 0, 'rv_blade_inlay');
  // winged crossguard: gold center block + upswept wings + quillon studs
  boxWithM(Gold, [0.092, 0.052, 0.042], SM.matmul(TRS([0, 0, -0.006], null, null)), 0.010, 'rv_guard_core');
  for (const sx of [-1, 1]) {
    boxWithM(Gold, [0.090, 0.040, 0.030], SM.matmul(TRS([sx * 0.080, 0, 0.010], [0, -sx * 0.38, 0], null)), 0, 'rv_guard_wing');
    icoWithM(Gold, [0.023, 0.025, 0.027], SM.matmul(TRS([sx * 0.128, 0, 0.026], null, null)), 1, 'rv_guard_stud');
  }
  limb(Leather, tf(SM, [0, 0, -0.010]), tf(SM, [0, 0, -0.104]), 0.023, 0.021, 6, 'rv_grip');
  icoWithM(Gold, [0.036, 0.034, 0.040], SM.matmul(TRS([0, 0, -0.124], null, null)), 1, 'rv_pommel');
  icoWithM(Gem, [0.020, 0.018, 0.022], SM.matmul(TRS([0, 0, -0.150], null, null)), 1, 'rv_pommel_gem');

  // ---- heraldic sun-kite shield (layered rim + raised sun emblem) ----
  const shieldM = TRS([0.230, -0.190, 0.566], [0.03, 0, 0.20], null);
  const outerPts = [
    [0.000, 0.276], [0.132, 0.168], [0.166, 0.030], [0.118, -0.132],
    [0.000, -0.266], [-0.118, -0.132], [-0.166, 0.030], [-0.132, 0.168],
  ];
  const sm = (loc, rot) => shieldM.matmul(TRS(loc, rot || null, null));
  extrudePoly(Gold, outerPts, 0.054, shieldM, 0, 'rv_shield_rim');
  extrudePoly(Cobalt, outerPts.map((p) => [p[0] * 0.80, p[1] * 0.80 + 0.004]), 0.022, sm([0, -0.030, 0]), 0, 'rv_shield_field');
  extrudePoly(Gold, outerPts.map((p) => [p[0] * 0.62, p[1] * 0.62 + 0.004]), 0.018, sm([0, -0.040, 0]), 0, 'rv_shield_inner_rim');
  extrudePoly(Cobalt, outerPts.map((p) => [p[0] * 0.50, p[1] * 0.50 + 0.004]), 0.016, sm([0, -0.048, 0]), 0, 'rv_shield_inner_field');
  // raised sun emblem (heraldic, upper-center)
  icoWithM(Gold, [0.056, 0.024, 0.056], sm([0, -0.060, 0.040]), 1, 'rv_shield_sun');
  boxWithM(Gold, [0.022, 0.018, 0.200], sm([0, -0.060, 0.040]), 0, 'rv_shield_ray_v');
  boxWithM(Gold, [0.180, 0.018, 0.022], sm([0, -0.060, 0.040]), 0, 'rv_shield_ray_h');
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      boxWithM(Gold, [0.022, 0.016, 0.115], sm([sx * 0.058, -0.060, 0.040 + sz * 0.058], [0, sx * sz * Math.PI / 4, 0]), 0, 'rv_shield_ray_d');
    }
  }
  icoWithM(Gem, [0.028, 0.022, 0.028], sm([0, -0.082, 0.040]), 1, 'rv_shield_core');
  // lower heraldic "sunrise" chevron on the point
  for (const sx of [-1, 1]) {
    boxWithM(Gold, [0.048, 0.016, 0.018], sm([sx * 0.026, -0.064, -0.090], [0, sx * 0.55, 0]), 0, 'rv_shield_v');
  }

  // ---- head: warm face, sculpted auburn hair, high ponytail, circlet ----
  limb(Skin, [0, -0.004, 0.752], [0, -0.008, 0.816], 0.052, 0.050, 6, 'rv_neck');
  icoAt(Skin, [0.114, 0.108, 0.120], [0, -0.010, 0.880], null, 2, 'rv_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Skin, [0.022, 0.018, 0.030], [sx * 0.110, -0.010, 0.880], null, 1, 'rv_ear');
    icoAt(Cobalt, [0.020, 0.011, 0.027], [sx * 0.044, -0.108, 0.892], null, 1, 'rv_eye');
    icoAt(Gem, [0.006, 0.005, 0.008], [sx * 0.039, -0.119, 0.899], null, 1, 'rv_eye_glint');
    boxAt(Hair, [0.052, 0.012, 0.015], [sx * 0.045, -0.111, 0.929], [0, -sx * 0.22, 0], 0, 'rv_brow');
    limb(Hair, [sx * 0.100, -0.028, 0.925], [sx * 0.116, -0.058, 0.800], 0.038, 0.014, 5, 'rv_sidelock');
  }
  icoAt(Skin, [0.016, 0.018, 0.018], [0, -0.117, 0.864], null, 1, 'rv_nose');
  // hair cap + back mass + chunky swept fringe + top wisp
  icoAt(Hair, [0.128, 0.124, 0.108], [0, 0.022, 0.938], null, 2, 'rv_hair_cap');
  icoAt(Hair, [0.106, 0.082, 0.106], [0, 0.072, 0.884], null, 1, 'rv_hair_back');
  limb(Hair, [0.045, -0.052, 0.998], [-0.078, -0.112, 0.930], 0.055, 0.010, 5, 'rv_fringe_a');
  limb(Hair, [0.072, -0.038, 0.986], [0.112, -0.086, 0.904], 0.044, 0.010, 5, 'rv_fringe_c');
  limb(Hair, [0.004, -0.066, 1.004], [0.010, -0.122, 0.946], 0.038, 0.008, 5, 'rv_fringe_d');
  limb(Hair, [0.018, 0.004, 1.012], [0.062, -0.012, 1.050], 0.026, 0.005, 5, 'rv_hair_wisp');
  // high voluminous ponytail + secondary strand + gold cuff
  tubePolyline(Hair, [
    [0.032, 0.116, 0.962], [0.074, 0.170, 0.942], [0.116, 0.218, 0.874],
    [0.140, 0.246, 0.786], [0.148, 0.250, 0.706], [0.140, 0.238, 0.644],
  ], [0.044, 0.062, 0.058, 0.046, 0.032, 0.010], 6, [0, 1, 0], 'rv_ponytail');
  tubePolyline(Hair, [
    [0.020, 0.122, 0.950], [0.040, 0.190, 0.900], [0.048, 0.236, 0.812], [0.044, 0.240, 0.736],
  ], [0.030, 0.036, 0.028, 0.008], 5, [0, 1, 0], 'rv_ponytail_strand');
  limb(Gold, [0.036, 0.134, 0.959], [0.052, 0.156, 0.946], 0.052, 0.050, 6, 'rv_pony_cuff');
  // gold circlet + diamond bezel + brow gem
  ringLoftWithM(Gold, [
    { z: 0.896, rx: 0.126, ry: 0.122 },
    { z: 0.912, rx: 0.125, ry: 0.121 },
  ], 8, false, 'rv_circlet', Matrix.Translation(Vector([0, 0.006, 0])));
  boxAt(Gold, [0.046, 0.016, 0.046], [0, -0.113, 0.905], [0, Math.PI / 4, 0], 0, 'rv_circlet_bezel');
  icoAt(Gem, [0.022, 0.014, 0.028], [0, -0.126, 0.905], null, 1, 'rv_circlet_gem');
}

// ===========================================================================
// 2. mini_lyra — flagship ranger archer
//    Graceful auburn center-parted bangs + thick 7-segment plait over shoulder
//    with gold cuff + teal ribbon + tuft, gold earring, green eyes w/ glints,
//    forest under-mantle + gold-trimmed teal mantle + folded-down hood + gold
//    hemmed flowing cloak, laced leather cuirass w/ V pendant, ornate recurve
//    bow (grip wrap, gold collars, nocks, string, feather charm), quilted
//    quiver w/ 4 two-tone fletched arrows, spare arrow held in right hand.
// ===========================================================================

function buildLyra() {
  const Teal = makeMat('LyraTeal', '#1e8f7f', 0.72, 0.0);
  const Forest = makeMat('LyraForest', '#2f6b3d', 0.76, 0.0);
  const Leather = makeMat('LyraLeather', '#8a5a32', 0.80, 0.0);
  const Dark = makeMat('LyraDark', '#3a2516', 0.84, 0.0);
  const Gold = makeMat('LyraGold', '#e2b24c', 0.30, 0.78);
  const Skin = makeMat('LyraSkin', '#f1c09a', 0.62, 0.0);
  const Hair = makeMat('LyraHair', '#b5481c', 0.64, 0.0);

  // ---- tall folded-cuff boots ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.134, 0.218, 0.028], [sx * 0.098, -0.038, 0.014], [0, 0, sx * 0.08], 0, 'ly_sole');
    boxAt(Leather, [0.120, 0.195, 0.085], [sx * 0.098, -0.036, 0.060], [0, 0, sx * 0.08], 0.020, 'ly_boot');
    limb(Leather, [sx * 0.098, -0.004, 0.100], [sx * 0.100, -0.002, 0.345], 0.058, 0.075, 6, 'ly_bootshaft');
    ringLoft(Dark, [
      { z: 0.322, rx: 0.086, ry: 0.086, cx: sx * 0.100, cy: -0.002 },
      { z: 0.356, rx: 0.090, ry: 0.090, cx: sx * 0.100, cy: -0.002 },
    ], 8, false, 'ly_bootcuff');
    boxAt(Gold, [0.048, 0.024, 0.032], [sx * 0.100, -0.092, 0.340], null, 0, 'ly_cuff_buckle');
    icoAt(Leather, [0.064, 0.060, 0.056], [sx * 0.100, -0.048, 0.326], null, 1, 'ly_knee');
    limb(Forest, [sx * 0.086, 0.012, 0.456], [sx * 0.100, 0.0, 0.336], 0.082, 0.064, 6, 'ly_thigh');
  }

  // ---- hips / forest tunic skirt / teal drape / belts / pouch ----
  boxAt(Dark, [0.250, 0.180, 0.130], [0, 0.005, 0.462], null, 0, 'ly_pelvis');
  ringLoft(Forest, [
    { z: 0.330, rx: 0.192, ry: 0.146, cy: 0.012 },
    { z: 0.402, rx: 0.170, ry: 0.129, cy: 0.006 },
    { z: 0.478, rx: 0.150, ry: 0.116, cy: 0.004 },
  ], 8, false, 'ly_tunic_skirt');
  // asymmetric teal hip drape with gold hem (+X)
  boxAt(Teal, [0.108, 0.036, 0.255], [0.130, -0.110, 0.324], [0.05, 0, 0.17], 0.010, 'ly_hip_drape');
  boxAt(Gold, [0.112, 0.028, 0.028], [0.146, -0.131, 0.202], [0.05, 0, 0.17], 0, 'ly_drape_trim');
  // gold leaf studs on the opposite tunic hem
  boxAt(Gold, [0.028, 0.016, 0.028], [-0.078, -0.142, 0.348], [0, Math.PI / 4, 0], 0, 'ly_hem_stud_a');
  ringLoft(Dark, [
    { z: 0.482, rx: 0.156, ry: 0.118 },
    { z: 0.518, rx: 0.162, ry: 0.122 },
  ], 8, false, 'ly_belt');
  boxAt(Gold, [0.064, 0.026, 0.060], [0, -0.128, 0.500], null, 0, 'ly_buckle');
  icoAt(Forest, [0.020, 0.014, 0.020], [0, -0.146, 0.500], null, 1, 'ly_buckle_gem');
  // quiver strap (two-segment, follows chest) + gold stud
  beam(Dark, [0.116, -0.084, 0.726], [0.002, -0.148, 0.630], 0.040, 0.022, 0, 'ly_strap_a');
  beam(Dark, [0.002, -0.148, 0.630], [-0.136, -0.084, 0.524], 0.040, 0.022, 0, 'ly_strap_b');
  icoAt(Gold, [0.020, 0.014, 0.022], [0.002, -0.160, 0.630], null, 1, 'ly_strap_stud');
  // hip pouch with dark flap (right hip)
  boxAt(Leather, [0.090, 0.070, 0.100], [-0.166, -0.044, 0.426], [0, 0, -0.20], 0.016, 'ly_pouch');
  boxAt(Dark, [0.094, 0.076, 0.028], [-0.166, -0.044, 0.464], [0, 0, -0.20], 0, 'ly_pouch_flap');

  // ---- leather cuirass + laced forest panel + V pendant ----
  ringLoft(Leather, [
    { z: 0.496, rx: 0.150, ry: 0.112 },
    { z: 0.560, rx: 0.163, ry: 0.120 },
    { z: 0.655, rx: 0.180, ry: 0.128 },
    { z: 0.735, rx: 0.158, ry: 0.113 },
    { z: 0.765, rx: 0.088, ry: 0.078 },
  ], 8, false, 'ly_cuirass');
  boxAt(Forest, [0.076, 0.024, 0.190], [0, -0.128, 0.625], [0.06, 0, 0], 0.008, 'ly_chest_panel');
  icoAt(Gold, [0.017, 0.014, 0.017], [0, -0.144, 0.548], null, 1, 'ly_stud_a');
  icoAt(Gold, [0.017, 0.014, 0.017], [0, -0.152, 0.692], null, 1, 'ly_stud_b');
  for (const sx of [-1, 1]) {
    beam(Gold, [sx * 0.086, -0.110, 0.744], [0, -0.142, 0.676], 0.016, 0.014, 0, 'ly_necklace');
  }
  icoAt(Gold, [0.026, 0.018, 0.032], [0, -0.148, 0.664], null, 1, 'ly_pendant');
  icoAt(Forest, [0.014, 0.012, 0.018], [0, -0.162, 0.664], null, 1, 'ly_pendant_gem');

  // ---- forest under-mantle + gold-trimmed teal mantle + folded hood-down + cloak ----
  ringLoft(Forest, [
    { z: 0.626, rx: 0.218, ry: 0.160 },
    { z: 0.656, rx: 0.228, ry: 0.167 },
    { z: 0.682, rx: 0.222, ry: 0.160 },
  ], 8, false, 'ly_under_mantle');
  ringLoft(Teal, [
    { z: 0.662, rx: 0.230, ry: 0.169 },
    { z: 0.700, rx: 0.220, ry: 0.157 },
    { z: 0.732, rx: 0.130, ry: 0.108 },
    { z: 0.750, rx: 0.090, ry: 0.082 },
  ], 8, false, 'ly_mantle');
  ringLoft(Gold, [
    { z: 0.658, rx: 0.231, ry: 0.170 },
    { z: 0.674, rx: 0.230, ry: 0.168 },
  ], 10, false, 'ly_mantle_trim');
  // hood-down cowl around back of neck + drooping hood tip
  tubePolyline(Teal, [
    [-0.118, 0.040, 0.792], [-0.082, 0.106, 0.796], [0.000, 0.136, 0.776],
    [0.082, 0.106, 0.796], [0.118, 0.040, 0.792],
  ], [0.040, 0.058, 0.068, 0.058, 0.040], 5, [0, 1, 0], 'ly_hood_roll');
  limb(Teal, [0.000, 0.134, 0.772], [0.012, 0.196, 0.686], 0.062, 0.020, 6, 'ly_hood_tip');
  // flowing cloak + gold hem
  ribbon(Teal, [
    [0.000, 0.100, 0.745],
    [0.018, 0.172, 0.610],
    [0.050, 0.226, 0.450],
    [0.082, 0.256, 0.290],
    [0.102, 0.266, 0.150],
  ], [0.172, 0.202, 0.224, 0.230, 0.218], 0.014, [1, 0, 0], 'ly_cloak');
  ribbon(Gold, [
    [0.107, 0.268, 0.164],
    [0.113, 0.270, 0.124],
  ], [0.216, 0.208], 0.017, [1, 0, 0], 'ly_cloak_hem');
  // double clasps + chain + leaf medallion
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.038, 0.032, 0.038], [sx * 0.114, -0.130, 0.706], null, 1, 'ly_clasp');
  }
  beam(Gold, [-0.102, -0.155, 0.701], [0.102, -0.155, 0.701], 0.018, 0.014, 0, 'ly_clasp_chain');
  boxAt(Gold, [0.044, 0.020, 0.044], [0, -0.172, 0.686], [0, Math.PI / 4, 0], 0, 'ly_medallion');
  icoAt(Forest, [0.018, 0.012, 0.018], [0, -0.186, 0.686], null, 1, 'ly_medallion_gem');

  // ---- arms ----
  // left (+X) bow arm
  limb(Teal, [0.196, 0.0, 0.700], [0.292, -0.050, 0.616], 0.062, 0.050, 6, 'ly_uarm_l');
  icoAt(Leather, [0.050, 0.050, 0.048], [0.296, -0.054, 0.610], null, 1, 'ly_elbow_l');
  limb(Leather, [0.294, -0.052, 0.612], [0.328, -0.152, 0.604], 0.056, 0.046, 6, 'ly_forearm_l');
  limb(Gold, [0.318, -0.120, 0.606], [0.330, -0.156, 0.603], 0.053, 0.052, 6, 'ly_bracer_band_l');
  icoAt(Skin, [0.044, 0.048, 0.046], [0.336, -0.172, 0.602], null, 1, 'ly_hand_l');
  // right (-X) arrow arm
  limb(Teal, [-0.196, 0.0, 0.700], [-0.274, -0.028, 0.604], 0.062, 0.050, 6, 'ly_uarm_r');
  icoAt(Leather, [0.050, 0.050, 0.048], [-0.278, -0.032, 0.598], null, 1, 'ly_elbow_r');
  limb(Leather, [-0.276, -0.030, 0.600], [-0.264, -0.122, 0.548], 0.056, 0.046, 6, 'ly_forearm_r');
  limb(Gold, [-0.268, -0.090, 0.570], [-0.264, -0.122, 0.548], 0.052, 0.052, 6, 'ly_bracer_band_r');
  icoAt(Skin, [0.044, 0.046, 0.046], [-0.262, -0.140, 0.538], null, 1, 'ly_hand_r');

  // ---- spare arrow in right hand (nock + shaft + gold head + twin teal vanes) ----
  const aTop = [-0.234, -0.096, 0.650];
  const aLow = [-0.320, -0.200, 0.318];
  limb(Gold, aTop, aLow, 0.012, 0.011, 5, 'ly_spare_shaft');
  limb(Gold, aLow, [-0.336, -0.220, 0.248], 0.034, 0.002, 4, 'ly_spare_head');
  icoAt(Gold, [0.018, 0.018, 0.020], aTop, null, 1, 'ly_spare_nock');
  const sDirV = new Vector(aLow).sub(new Vector(aTop)).normalized();
  const fM = frameMatrix([-0.242, -0.105, 0.620], [sDirV.x, sDirV.y, sDirV.z], [1, 0, 0]);
  boxWithM(Teal, [0.014, 0.084, 0.100], fM, 0, 'ly_spare_fletch_v');
  boxWithM(Teal, [0.084, 0.014, 0.100], fM, 0, 'ly_spare_fletch_h');
  boxWithM(Gold, [0.032, 0.032, 0.016], fM.matmul(TRS([0, 0, -0.052], null, null)), 0, 'ly_spare_fletch_band');

  // ---- ornate recurve bow (S-curve, wrapped grip, gold collars/nocks, string, charm) ----
  const bowPts = [
    [0.112, -0.172, 0.996], [0.160, -0.174, 0.980], [0.230, -0.180, 0.886],
    [0.298, -0.186, 0.750], [0.332, -0.188, 0.628], [0.302, -0.186, 0.500],
    [0.232, -0.180, 0.372], [0.160, -0.174, 0.286], [0.112, -0.172, 0.266],
  ];
  tubePolyline(Gold, bowPts, [0.012, 0.022, 0.028, 0.026, 0.030, 0.026, 0.028, 0.022, 0.012], 5, [0, 1, 0], 'ly_bow');
  limb(Teal, [0.326, -0.188, 0.556], [0.336, -0.188, 0.696], 0.035, 0.035, 6, 'ly_bow_grip');
  boxAt(Gold, [0.080, 0.052, 0.016], [0.321, -0.188, 0.546], [0, 0.12, 0], 0, 'ly_bow_collar_lo');
  boxAt(Gold, [0.080, 0.052, 0.016], [0.340, -0.188, 0.706], [0, -0.12, 0], 0, 'ly_bow_collar_hi');
  icoAt(Gold, [0.020, 0.020, 0.024], [0.112, -0.172, 0.996], null, 1, 'ly_bow_nock_top');
  icoAt(Gold, [0.020, 0.020, 0.024], [0.112, -0.172, 0.266], null, 1, 'ly_bow_nock_bot');
  limb(Dark, [0.112, -0.172, 0.992], [0.112, -0.172, 0.270], 0.005, 0.005, 4, 'ly_bowstring');
  // feather charm at upper limb
  icoAt(Gold, [0.015, 0.015, 0.015], [0.228, -0.204, 0.842], null, 1, 'ly_bow_bead');
  icoAt(Teal, [0.028, 0.026, 0.034], [0.228, -0.203, 0.864], null, 1, 'ly_bow_charm');
  limb(Teal, [0.228, -0.203, 0.842], [0.214, -0.211, 0.760], 0.026, 0.004, 5, 'ly_bow_feather');

  // ---- back quiver w/ gold rim, leather base, 4 two-tone fletched arrows ----
  const qBot = [0.098, 0.192, 0.500];
  const qTop = [-0.130, 0.242, 0.822];
  const qDirV = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const qd = [qDirV.x, qDirV.y, qDirV.z];
  limb(Dark, qBot, qTop, 0.050, 0.060, 8, 'ly_quiver');
  const rimA = [qTop[0] - qd[0] * 0.018, qTop[1] - qd[1] * 0.018, qTop[2] - qd[2] * 0.018];
  const rimB = [qTop[0] + qd[0] * 0.012, qTop[1] + qd[1] * 0.012, qTop[2] + qd[2] * 0.012];
  limb(Gold, rimA, rimB, 0.066, 0.066, 8, 'ly_quiver_rim');
  limb(Leather, qBot, [qBot[0] + qd[0] * 0.085, qBot[1] + qd[1] * 0.085, qBot[2] + qd[2] * 0.085], 0.058, 0.055, 6, 'ly_quiver_base');
  const qOffs = [[0.032, -0.016], [-0.034, -0.002], [0.002, 0.034], [-0.008, -0.006]];
  for (let i = 0; i < qOffs.length; i++) {
    const ox = qOffs[i][0], oy = qOffs[i][1];
    const s = [qTop[0] - qd[0] * 0.030 + ox, qTop[1] - qd[1] * 0.030 + oy, qTop[2] - qd[2] * 0.030];
    const e = [qTop[0] + qd[0] * 0.205 + ox, qTop[1] + qd[1] * 0.205 + oy, qTop[2] + qd[2] * 0.205];
    limb(Gold, s, e, 0.009, 0.009, 4, 'ly_q_arrow');
    const mid = [qTop[0] + qd[0] * 0.128 + ox, qTop[1] + qd[1] * 0.128 + oy, qTop[2] + qd[2] * 0.128];
    const FM = frameMatrix(mid, qd, [1, 0, 0]);
    boxWithM(i % 2 === 0 ? Teal : Gold, [0.012, 0.052, 0.115], FM, 0, 'ly_q_vane_a');
    boxWithM(i % 2 === 0 ? Gold : Teal, [0.052, 0.012, 0.115], FM, 0, 'ly_q_vane_b');
  }

  // ---- head: graceful face, green eyes, auburn center-parted hair, plait ----
  limb(Skin, [0, 0.0, 0.750], [0, -0.014, 0.820], 0.050, 0.046, 6, 'ly_neck');
  icoAt(Skin, [0.106, 0.100, 0.114], [0, -0.036, 0.870], null, 2, 'ly_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Skin, [0.020, 0.018, 0.030], [sx * 0.104, -0.028, 0.870], null, 1, 'ly_ear');
    icoAt(Forest, [0.019, 0.011, 0.026], [sx * 0.040, -0.128, 0.882], null, 1, 'ly_eye');
    icoAt(Gold, [0.007, 0.006, 0.008], [sx * 0.034, -0.140, 0.890], null, 1, 'ly_eye_glint');
    boxAt(Hair, [0.046, 0.012, 0.013], [sx * 0.041, -0.130, 0.914], [0, -sx * 0.20, 0], 0, 'ly_brow');
    limb(Hair, [sx * 0.092, -0.050, 0.910], [sx * 0.106, -0.080, 0.818], 0.034, 0.012, 5, 'ly_sidelock');
  }
  icoAt(Gold, [0.015, 0.013, 0.018], [0.108, -0.032, 0.844], null, 1, 'ly_earring');
  icoAt(Gold, [0.010, 0.010, 0.022], [0.109, -0.034, 0.822], null, 1, 'ly_earring_drop');
  icoAt(Skin, [0.014, 0.018, 0.017], [0, -0.137, 0.862], null, 1, 'ly_nose');
  boxAt(Dark, [0.030, 0.008, 0.008], [0, -0.134, 0.838], null, 0, 'ly_mouth');
  // hair cap + back mass + center-parted swept bangs
  icoAt(Hair, [0.120, 0.118, 0.112], [0, 0.014, 0.915], null, 2, 'ly_hair_cap');
  icoAt(Hair, [0.100, 0.076, 0.116], [0, 0.074, 0.866], null, 1, 'ly_hair_back');
  limb(Hair, [0.004, -0.060, 0.978], [-0.088, -0.112, 0.918], 0.044, 0.009, 5, 'ly_bang_l');
  limb(Hair, [0.004, -0.060, 0.978], [0.088, -0.112, 0.918], 0.044, 0.009, 5, 'ly_bang_r');
  limb(Hair, [0.012, -0.070, 0.966], [0.022, -0.126, 0.930], 0.028, 0.007, 5, 'ly_bang_c');
  limb(Hair, [0.055, -0.040, 0.975], [0.098, -0.086, 0.935], 0.036, 0.009, 5, 'ly_bang_side');
  // thick 7-segment plait over left shoulder (+X)
  const braidSegs = [
    [[0.080, -0.050, 0.882], [0.040, 0.034, 0.042], 0.35],
    [[0.102, -0.090, 0.822], [0.042, 0.036, 0.044], -0.35],
    [[0.120, -0.128, 0.756], [0.042, 0.038, 0.046], 0.35],
    [[0.116, -0.148, 0.688], [0.040, 0.036, 0.044], -0.35],
    [[0.104, -0.158, 0.620], [0.036, 0.032, 0.042], 0.35],
    [[0.094, -0.162, 0.560], [0.030, 0.028, 0.036], -0.35],
    [[0.088, -0.164, 0.506], [0.021, 0.019, 0.034], 0.30],
  ];
  for (let i = 0; i < braidSegs.length; i++) {
    icoAt(Hair, braidSegs[i][1], braidSegs[i][0], [0, braidSegs[i][2], 0], 1, 'ly_braid_seg');
  }
  limb(Gold, [0.098, -0.162, 0.594], [0.096, -0.163, 0.578], 0.039, 0.038, 6, 'ly_braid_cuff');
  limb(Teal, [0.088, -0.165, 0.528], [0.086, -0.166, 0.512], 0.031, 0.028, 6, 'ly_braid_tie');
  limb(Hair, [0.088, -0.164, 0.486], [0.088, -0.168, 0.446], 0.022, 0.004, 5, 'ly_braid_tuft');
}

// ===========================================================================
// 3. mini_maren — flagship silver-haired arcane witch
//    Silver-lavender parted hair (long back mass + front-draped side locks +
//    swept bangs), silver tiara w/ glowing brow crystal, tall crooked-brim
//    witch hat w/ silver band, crescent+star badge, brim stars & tip star,
//    tiered violet/indigo robe w/ silver hem + glowing rune placket + hem
//    embroidery, indigo mantle w/ silver trim, wing collar petals, flowing
//    silver-hemmed cape w/ violet inner fold, wide bell sleeves w/ silver
//    cuffs, ornate crescent-pronged crystal staff w/ faceted Glow crystal,
//    floating large open tome (pages, glyphs, clasps, bookmark) + star motes.
// ===========================================================================

function buildMaren() {
  const Violet = makeMat('MarenViolet', '#6339b8', 0.70, 0.0);
  const Indigo = makeMat('MarenIndigo', '#2b2c80', 0.76, 0.0);
  const Silver = makeMat('MarenSilver', '#d3dbec', 0.30, 0.62);
  const Hair = makeMat('MarenHair', '#c9c7df', 0.54, 0.04);
  const Dark = makeMat('MarenDark', '#2c2239', 0.82, 0.0);
  const Skin = makeMat('MarenSkin', '#f2c4a2', 0.62, 0.0);
  const Glow = makeMat('MarenGlow', '#63d8ff', 0.32, 0.0, '#35b8ff', 2.2);

  // ---- boots ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.126, 0.195, 0.088], [sx * 0.100, -0.068, 0.044], [0, 0, sx * 0.10], 0.022, 'mr_boot');
    boxAt(Silver, [0.072, 0.034, 0.028], [sx * 0.100, -0.152, 0.052], null, 0, 'mr_toe_trim');
  }

  // ---- tiered layered robes: violet habit + silver hem + indigo peplum ----
  ringLoft(Violet, [
    { z: 0.050, rx: 0.222, ry: 0.172 },
    { z: 0.125, rx: 0.216, ry: 0.166 },
    { z: 0.300, rx: 0.186, ry: 0.143 },
    { z: 0.500, rx: 0.152, ry: 0.120 },
  ], 8, false, 'mr_habit');
  ringLoft(Silver, [
    { z: 0.044, rx: 0.224, ry: 0.174 },
    { z: 0.074, rx: 0.228, ry: 0.177 },
  ], 8, false, 'mr_hem_band');
  ringLoft(Indigo, [
    { z: 0.310, rx: 0.204, ry: 0.158 },
    { z: 0.400, rx: 0.186, ry: 0.144 },
    { z: 0.490, rx: 0.164, ry: 0.128 },
    { z: 0.560, rx: 0.152, ry: 0.120 },
  ], 8, false, 'mr_peplum');
  ringLoft(Silver, [
    { z: 0.304, rx: 0.206, ry: 0.160 },
    { z: 0.322, rx: 0.203, ry: 0.157 },
  ], 8, false, 'mr_peplum_trim');
  ringLoft(Violet, [
    { z: 0.545, rx: 0.150, ry: 0.117 },
    { z: 0.600, rx: 0.146, ry: 0.113 },
    { z: 0.665, rx: 0.170, ry: 0.130 },
    { z: 0.722, rx: 0.122, ry: 0.098 },
  ], 8, false, 'mr_bodice');

  // indigo rune placket + silver piping + glowing runes
  beam(Indigo, [0, -0.168, 0.085], [0, -0.132, 0.520], 0.100, 0.030, 0.008, 'mr_placket');
  for (const sx of [-1, 1]) {
    boxAt(Silver, [0.012, 0.020, 0.420], [sx * 0.050, -0.152, 0.303], [-0.0826, 0, 0], 0, 'mr_placket_piping');
  }
  const runeZ = [0.150, 0.290, 0.430];
  const runeY = [-0.182, -0.170, -0.158];
  for (let i = 0; i < 3; i++) {
    boxAt(Glow, [0.040, 0.016, 0.040], [0, runeY[i], runeZ[i]], [-0.0826, Math.PI / 4, 0], 0, 'mr_rune');
  }
  // hem embroidery: glowing + silver diamonds around the front hem
  const hemAngles = [24, 50, -24, -50];
  for (let i = 0; i < hemAngles.length; i++) {
    const aDeg = hemAngles[i];
    const a = aDeg * Math.PI / 180;
    const hx = 0.226 * Math.sin(a);
    const hy = -0.176 * Math.cos(a);
    boxAt(i < 2 ? Glow : Silver, [0.030, 0.016, 0.030], [hx, hy, 0.098], [0, Math.PI / 4, a], 0, 'mr_hem_diamond');
  }

  // ---- indigo mantle w/ silver trim, clasp brooch, high collar petals, cape ----
  ringLoft(Indigo, [
    { z: 0.634, rx: 0.198, ry: 0.150 },
    { z: 0.688, rx: 0.212, ry: 0.160 },
    { z: 0.728, rx: 0.134, ry: 0.110 },
    { z: 0.762, rx: 0.088, ry: 0.080 },
  ], 8, false, 'mr_mantle');
  ringLoft(Silver, [
    { z: 0.640, rx: 0.206, ry: 0.157 },
    { z: 0.658, rx: 0.214, ry: 0.162 },
  ], 8, false, 'mr_mantle_trim');
  for (const sx of [-1, 1]) {
    icoAt(Silver, [0.032, 0.026, 0.032], [sx * 0.124, -0.116, 0.710], null, 1, 'mr_clasp');
  }
  boxAt(Silver, [0.048, 0.020, 0.048], [0, -0.164, 0.700], [0, Math.PI / 4, 0], 0, 'mr_brooch');
  icoAt(Glow, [0.020, 0.014, 0.024], [0, -0.180, 0.700], null, 1, 'mr_brooch_gem');
  // swept-up pointed wing collar petals framing the head
  const petalR = [[0.025, -0.020], [0.090, 0.000], [0.160, 0.040], [0.150, 0.135], [0.075, 0.050]];
  const petalL = petalR.map((p) => [-p[0], p[1]]);
  extrudePoly(Indigo, petalR, 0.022, TRS([0.062, 0.068, 0.742], [-0.18, 0.30, 0.08], null), 0, 'mr_collar_r');
  extrudePoly(Indigo, petalL, 0.022, TRS([-0.062, 0.068, 0.742], [-0.18, -0.30, -0.08], null), 0, 'mr_collar_l');
  // silver waist belt + rune gem setting + hanging star charm
  ringLoft(Silver, [
    { z: 0.548, rx: 0.152, ry: 0.119 },
    { z: 0.576, rx: 0.156, ry: 0.122 },
  ], 8, false, 'mr_belt');
  boxAt(Silver, [0.050, 0.020, 0.050], [0, -0.130, 0.562], [0, Math.PI / 4, 0], 0, 'mr_belt_gem_set');
  icoAt(Glow, [0.022, 0.016, 0.026], [0, -0.146, 0.562], null, 1, 'mr_belt_gem');
  limb(Silver, [-0.132, -0.090, 0.555], [-0.150, -0.106, 0.470], 0.010, 0.006, 5, 'mr_charm_chain');
  icoAt(Glow, [0.018, 0.016, 0.022], [-0.151, -0.108, 0.452], null, 1, 'mr_charm_star');
  // flowing cape + violet inner fold + silver hem
  ribbon(Indigo, [
    [0.000, 0.105, 0.735],
    [0.018, 0.176, 0.600],
    [0.048, 0.228, 0.432],
    [0.078, 0.254, 0.258],
    [0.098, 0.260, 0.130],
  ], [0.175, 0.205, 0.228, 0.222, 0.198], 0.014, [1, 0, 0], 'mr_cape');
  ribbon(Violet, [
    [0.000, 0.142, 0.716],
    [0.004, 0.216, 0.585],
    [0.014, 0.270, 0.420],
    [0.026, 0.292, 0.262],
    [0.032, 0.288, 0.168],
  ], [0.052, 0.086, 0.102, 0.098, 0.058], 0.016, [1, 0, 0], 'mr_cape_fold');
  ribbon(Silver, [
    [0.103, 0.262, 0.142],
    [0.109, 0.264, 0.104],
  ], [0.196, 0.188], 0.017, [1, 0, 0], 'mr_cape_hem');

  // ---- arms: bell sleeves with silver cuff rings ----
  // left (+X) tome arm
  limb(Violet, [0.160, 0.0, 0.672], [0.226, -0.050, 0.585], 0.066, 0.058, 6, 'mr_uarm_l');
  limb(Violet, [0.224, -0.048, 0.588], [0.176, -0.196, 0.612], 0.060, 0.096, 8, 'mr_bell_l');
  limb(Silver, [0.180, -0.182, 0.609], [0.170, -0.208, 0.615], 0.100, 0.094, 8, 'mr_cuff_l');
  icoAt(Skin, [0.042, 0.046, 0.042], [0.160, -0.232, 0.598], null, 1, 'mr_hand_l');
  // right (-X) staff arm
  limb(Violet, [-0.160, 0.0, 0.672], [-0.248, -0.040, 0.600], 0.066, 0.058, 6, 'mr_uarm_r');
  limb(Violet, [-0.246, -0.038, 0.603], [-0.288, -0.146, 0.696], 0.060, 0.090, 8, 'mr_bell_r');
  limb(Silver, [-0.282, -0.132, 0.680], [-0.292, -0.156, 0.708], 0.094, 0.088, 8, 'mr_cuff_r');
  icoAt(Skin, [0.044, 0.046, 0.044], [-0.290, -0.170, 0.728], null, 1, 'mr_hand_r');

  // ---- ornate crescent-crystal staff (right hand) ----
  const staffBot = [-0.312, -0.176, 0.045];
  const staffTop = [-0.286, -0.178, 0.905];
  limb(Dark, staffBot, staffTop, 0.027, 0.021, 6, 'mr_staff');
  limb(Silver, [staffBot[0], staffBot[1], 0.045], [staffBot[0] + 0.003, staffBot[1], 0.105], 0.030, 0.028, 6, 'mr_ferrule');
  limb(Silver, [-0.304, -0.177, 0.303], [-0.302, -0.177, 0.345], 0.030, 0.029, 6, 'mr_staff_band_lo');
  limb(Silver, [-0.2995, -0.177, 0.492], [-0.297, -0.177, 0.534], 0.029, 0.028, 6, 'mr_staff_band_hi');
  limb(Indigo, [-0.297, -0.178, 0.655], [-0.289, -0.178, 0.790], 0.030, 0.030, 6, 'mr_staff_grip');
  icoAt(Silver, [0.062, 0.054, 0.042], [-0.286, -0.178, 0.900], null, 1, 'mr_staff_cup');
  // crescent prongs hugging the crystal
  tubePolyline(Silver, [
    [-0.292, -0.178, 0.898], [-0.346, -0.178, 0.924], [-0.372, -0.178, 0.974],
    [-0.360, -0.178, 1.024], [-0.336, -0.178, 1.046],
  ], [0.024, 0.022, 0.018, 0.012, 0.004], 5, [0, 1, 0], 'mr_prong_l');
  tubePolyline(Silver, [
    [-0.280, -0.178, 0.898], [-0.226, -0.178, 0.924], [-0.200, -0.178, 0.974],
    [-0.212, -0.178, 1.024], [-0.236, -0.178, 1.046],
  ], [0.024, 0.022, 0.018, 0.012, 0.004], 5, [0, 1, 0], 'mr_prong_r');
  // faceted glowing crystal
  ringLoft(Glow, [
    { z: 0.882, rx: 0.014, ry: 0.014, cx: -0.286, cy: -0.178 },
    { z: 0.926, rx: 0.052, ry: 0.046, cx: -0.286, cy: -0.178 },
    { z: 0.992, rx: 0.048, ry: 0.042, cx: -0.286, cy: -0.178 },
    { z: 1.046, rx: 0.004, ry: 0.004, cx: -0.286, cy: -0.178 },
  ], 6, false, 'mr_crystal');
  icoAt(Glow, [0.016, 0.014, 0.022], [-0.360, -0.178, 1.012], null, 1, 'mr_prong_gem_l');
  icoAt(Glow, [0.016, 0.014, 0.022], [-0.212, -0.178, 1.012], null, 1, 'mr_prong_gem_r');
  icoAt(Glow, [0.012, 0.012, 0.012], [-0.350, -0.208, 0.940], null, 1, 'mr_staff_mote_a');
  icoAt(Glow, [0.012, 0.012, 0.012], [-0.222, -0.202, 0.936], null, 1, 'mr_staff_mote_b');

  // ---- floating large open arcane tome ----
  const BM = TRS([0.158, -0.270, 0.700], [0.92, 0, 0.10], null);
  const lm = (loc, rot) => BM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  boxWithM(Violet, [0.132, 0.186, 0.022], lm([-0.066, 0, 0.004], [0, 0.20, 0]), 0, 'mr_cover_l');
  boxWithM(Violet, [0.132, 0.186, 0.022], lm([0.066, 0, 0.004], [0, -0.20, 0]), 0, 'mr_cover_r');
  boxWithM(Hair, [0.118, 0.168, 0.028], lm([-0.060, 0, 0.027], [0, 0.20, 0]), 0, 'mr_pages_l');
  boxWithM(Hair, [0.118, 0.168, 0.028], lm([0.060, 0, 0.027], [0, -0.20, 0]), 0, 'mr_pages_r');
  boxWithM(Silver, [0.032, 0.194, 0.040], lm([0, 0, 0.008]), 0, 'mr_spine');
  boxWithM(Silver, [0.016, 0.040, 0.050], lm([-0.130, -0.040, 0.016]), 0, 'mr_clasp_l');
  boxWithM(Silver, [0.016, 0.040, 0.050], lm([0.130, -0.040, 0.016]), 0, 'mr_clasp_r');
  boxWithM(Glow, [0.040, 0.052, 0.008], lm([-0.054, 0.022, 0.046], [0, 0.20, 0]), 0, 'mr_glyph_l');
  boxWithM(Glow, [0.040, 0.052, 0.008], lm([0.054, 0.022, 0.046], [0, -0.20, 0]), 0, 'mr_glyph_r');
  boxWithM(Indigo, [0.072, 0.010, 0.007], lm([-0.056, -0.030, 0.0455], [0, 0.20, 0]), 0, 'mr_text_l');
  boxWithM(Indigo, [0.072, 0.010, 0.007], lm([0.056, -0.030, 0.0455], [0, -0.20, 0]), 0, 'mr_text_r');
  ribbon(Indigo, [[0.160, -0.346, 0.642], [0.172, -0.360, 0.580]], [0.017, 0.014], 0.004, [1, 0, 0], 'mr_bookmark');
  // arcane sigil + star motes floating above the pages
  icoAt(Glow, [0.036, 0.032, 0.046], [0.160, -0.296, 0.782], null, 1, 'mr_sigil_core');
  icoAt(Glow, [0.014, 0.014, 0.014], [0.210, -0.300, 0.816], null, 1, 'mr_tome_mote_a');
  icoAt(Glow, [0.012, 0.012, 0.012], [0.104, -0.296, 0.808], null, 1, 'mr_tome_mote_b');
  icoAt(Glow, [0.010, 0.010, 0.010], [0.180, -0.318, 0.846], null, 1, 'mr_tome_mote_c');

  // ---- head: warm face, silver-lavender hair, tiara, tall crooked hat ----
  limb(Skin, [0, 0.0, 0.700], [0, -0.006, 0.762], 0.048, 0.044, 6, 'mr_neck');
  icoAt(Skin, [0.105, 0.102, 0.112], [0, -0.010, 0.860], null, 2, 'mr_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Skin, [0.020, 0.018, 0.028], [sx * 0.102, -0.010, 0.860], null, 1, 'mr_ear');
    icoAt(Indigo, [0.019, 0.011, 0.026], [sx * 0.041, -0.102, 0.870], null, 1, 'mr_eye');
    icoAt(Hair, [0.007, 0.006, 0.008], [sx * 0.035, -0.113, 0.878], null, 1, 'mr_eye_glint');
    boxAt(Hair, [0.050, 0.012, 0.014], [sx * 0.043, -0.106, 0.898], [0, -sx * 0.20, 0], 0, 'mr_brow');
  }
  icoAt(Skin, [0.014, 0.018, 0.017], [0, -0.110, 0.848], null, 1, 'mr_nose');
  boxAt(Dark, [0.032, 0.008, 0.008], [0, -0.108, 0.824], null, 0, 'mr_mouth');
  // silver hair: cap + long back mass + front-draped side locks + swept bangs
  icoAt(Hair, [0.120, 0.120, 0.112], [0, 0.020, 0.910], null, 2, 'mr_hair_cap');
  ribbon(Hair, [
    [0.0, 0.098, 0.900],
    [0.0, 0.132, 0.790],
    [0.0, 0.142, 0.660],
    [0.0, 0.138, 0.545],
  ], [0.102, 0.118, 0.112, 0.076], 0.026, [1, 0, 0], 'mr_hair_back');
  for (const sx of [-1, 1]) {
    tubePolyline(Hair, [
      [sx * 0.092, -0.060, 0.895],
      [sx * 0.122, -0.105, 0.800],
      [sx * 0.132, -0.135, 0.700],
      [sx * 0.124, -0.152, 0.610],
      [sx * 0.108, -0.160, 0.556],
    ], [0.032, 0.038, 0.038, 0.030, 0.010], 5, [0, 1, 0], 'mr_hair_lock');
  }
  limb(Hair, [0.000, -0.052, 0.962], [-0.082, -0.102, 0.902], 0.040, 0.010, 5, 'mr_bang_l');
  limb(Hair, [0.000, -0.052, 0.962], [0.082, -0.102, 0.902], 0.040, 0.010, 5, 'mr_bang_r');
  limb(Hair, [0.008, -0.066, 0.958], [0.018, -0.114, 0.916], 0.030, 0.008, 5, 'mr_bang_c');
  limb(Hair, [0.062, -0.038, 0.952], [0.106, -0.076, 0.906], 0.034, 0.010, 5, 'mr_bang_sr');
  limb(Hair, [-0.062, -0.038, 0.952], [-0.106, -0.076, 0.906], 0.034, 0.010, 5, 'mr_bang_sl');
  // silver circlet band + diamond tiara points + glowing brow crystal
  ringLoftWithM(Silver, [
    { z: 0.884, rx: 0.124, ry: 0.122 },
    { z: 0.900, rx: 0.123, ry: 0.121 },
  ], 8, false, 'mr_circlet', Matrix.Translation(Vector([0, 0.008, 0])));
  boxAt(Silver, [0.040, 0.016, 0.046], [0, -0.112, 0.902], [0, Math.PI / 4, 0], 0, 'mr_tiara_c');
  for (const sx of [-1, 1]) {
    boxAt(Silver, [0.022, 0.012, 0.030], [sx * 0.046, -0.102, 0.898], [0, Math.PI / 4, 0], 0, 'mr_tiara_s');
  }
  icoAt(Glow, [0.018, 0.014, 0.028], [0, -0.126, 0.903], null, 1, 'mr_tiara_gem');

  // wide-brimmed crooked witch hat (tilted back so the brim frames her face)
  const H = TRS([0, 0.016, 0.888], [-0.14, 0.06, 0], null);
  latheWithM(Violet, [
    [-0.026, 0.140], [-0.016, 0.244], [0.010, 0.252], [0.034, 0.146],
  ], 10, H.matmul(TRS([0, 0, 0], null, [1, 0.94, 1])), false, 'mr_hat_brim');
  ringLoftWithM(Violet, [
    { z: 0.016, rx: 0.148, ry: 0.148 },
    { z: 0.050, rx: 0.130, ry: 0.130, cx: 0.004 },
    { z: 0.084, rx: 0.106, ry: 0.106, cx: 0.006 },
    { z: 0.112, rx: 0.080, ry: 0.080, cx: 0.020, cy: 0.004 },
    { z: 0.132, rx: 0.054, ry: 0.054, cx: 0.044, cy: 0.010 },
    { z: 0.146, rx: 0.028, ry: 0.028, cx: 0.080, cy: 0.016 },
    { z: 0.134, rx: 0.004, ry: 0.004, cx: 0.134, cy: 0.022 },
  ], 8, false, 'mr_hat_crown', H, true);
  latheWithM(Silver, [
    [0.018, 0.158], [0.040, 0.143], [0.062, 0.122],
  ], 8, H, false, 'mr_hat_band');
  // crescent + star badge on the hat band front
  const badgePts = [[-0.034, -0.146, 0.068], [-0.048, -0.148, 0.046], [-0.036, -0.148, 0.022], [-0.010, -0.146, 0.010]];
  tubePolyline(Silver, badgePts.map((p) => tf(H, p)), [0.010, 0.013, 0.010, 0.004], 4, [0, 1, 0], 'mr_hat_crescent');
  icoWithM(Glow, [0.016, 0.012, 0.018], H.matmul(TRS([0.016, -0.148, 0.044], null, null)), 1, 'mr_hat_star');
  // brim stars + dangling hat-tip star
  for (const sx of [-1, 1]) {
    icoWithM(Silver, [0.020, 0.016, 0.020], H.matmul(TRS([sx * 0.190, -0.070, 0.022], null, null)), 1, 'mr_brim_star');
  }
  icoWithM(Glow, [0.015, 0.013, 0.015], H.matmul(TRS([0.150, -0.125, 0.022], null, null)), 1, 'mr_brim_star_glow');
  icoWithM(Glow, [0.014, 0.014, 0.018], H.matmul(TRS([0.140, 0.018, 0.118], null, null)), 1, 'mr_hat_tip_star');
}

// ---------------------------------------------------------------------------
// QA stage, export with validation, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = QA_SAMPLES;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = QA_TILE;
  C.scene.render.resolution_y = QA_TILE;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.001] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  miniMats.pop(); // stage-owned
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
  addArea('QaKey', [1.8, -2.4, 2.6], [0, 0, 0.55], 170, [1.0, 0.86, 0.70], 2.2);
  addArea('QaFill', [-2.3, -1.4, 1.6], [0, 0, 0.55], 65, [0.66, 0.78, 1.0], 2.8);
  addArea('QaRim', [-1.5, 2.4, 2.2], [0, 0, 0.60], 150, [0.72, 0.84, 1.0], 1.5);
}

async function finalizeAndExport(name, rules, doExport) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  // per-part bounds diagnostics computed pre-join (parts are consumed by join)
  const partBounds = [];
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i];
    const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
    for (const v of p.data.vertices) {
      const c = [v.co.x, v.co.y, v.co.z];
      for (let k = 0; k < 3; k++) { if (c[k] < lo[k]) lo[k] = c[k]; if (c[k] > hi[k]) hi[k] = c[k]; }
    }
    partBounds.push({ name: String(p.name), lo, hi });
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
  const height = mx[2] - mn[2];
  // ---- contract validation (throws -> Baku rolls scene edits back) ----
  const violations = [];
  if (tris > 2800) violations.push(`over triangle budget (${tris})`);
  if (matList.length > 7) violations.push(`over material budget (${matList.length}: ${matList.join(',')})`);
  if (Math.abs(mn[2]) > 0.006) violations.push(`not grounded (minZ=${mn[2].toFixed(4)})`);
  if (height < rules.zmin[0] || height > rules.zmin[1]) {
    violations.push(`height out of range ${height.toFixed(4)} (want ${rules.zmin[0]}..${rules.zmin[1]})`);
  }
  const lim = 0.42;
  if (mn[0] < -lim || mx[0] > lim || mn[1] < -lim || mx[1] > lim) {
    violations.push(`footprint exceeds +-${lim} min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  // report worst offenders for X/Y footprint when violated
  let offenders = [];
  if (violations.length) {
    for (let i = 0; i < partBounds.length; i++) {
      const b = partBounds[i];
      if (b.lo[0] < -lim + 0.004 || b.hi[0] > lim - 0.004 || b.lo[1] < -lim + 0.004 || b.hi[1] > lim - 0.004) {
        offenders.push(`${b.name}[x ${b.lo[0].toFixed(3)}..${b.hi[0].toFixed(3)} y ${b.lo[1].toFixed(3)}..${b.hi[1].toFixed(3)}]`);
      }
    }
  }
  const errMsg = violations.length
    ? `${name}: ${violations.join('; ')}${offenders.length ? ' || near-limit parts: ' + offenders.join(', ') : ''}`
    : null;
  if (!violations.length && doExport) {
    await ba.asset.export({
      path: `${MODEL_DIR}/${name}.glb`,
      format: 'GLB',
      objects: [ob.name],
      apply_modifiers: true,
    });
  }
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
    violations,
    errMsg,
  };
}

async function renderSheet(key, zmax, outPath) {
  const tz = 0.50 * zmax + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.42, -2.02, 1.04 + 0.36 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Front', location: [0, -2.62, 0.58 + 0.30 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Rear', location: [-1.28, 2.34, 0.96 + 0.30 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Tactical Top', location: [0.80, -1.42, 2.30 + 0.35 * zmax], target: [0, 0, 0.45 * zmax], lens: 56 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: outPath,
    preset: 'scene',
    tile_width: QA_TILE,
    tile_height: QA_TILE,
    cols: 2,
    title: `${key} - 4-Angle QA (iterate)`,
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

const BUILDERS = [
  { key: 'mini_rowan', fn: buildRowan, zmin: [0.92, 1.08] },
  { key: 'mini_lyra', fn: buildLyra, zmin: [0.92, 1.08] },
  { key: 'mini_maren', fn: buildMaren, zmin: [0.92, 1.08] },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY_KEY && b.key !== ONLY_KEY) continue;
  parts = [];
  b.fn();
  const partCount = parts.length;
  const stats = await finalizeAndExport(b.key, b, true);
  let sheet = { skipped: true };
  if (!SKIP_QA && !stats.violations.length) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2], `${QA_DIR}/iterate_${b.key.replace(/^mini_/, '')}.png`);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.key,
    parts: partCount,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials.length,
    materialNames: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    error: stats.errMsg,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
  cleanupMini();
}

const failed = results.filter((r) => r.error);
if (failed.length && !SKIP_QA) throw new Error(failed.map((r) => r.error).join(' || '));

return { skipQa: SKIP_QA, minis: results };
