// Baku Psychoscript (iterate_class05): wave-2 detail/uniqueness pass for the
// two mounted/flier generic class minis: paladin + wyvern_rider.
//
// Run (slot-wrapped):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-class05"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class05.js
//   '
// Validation-only (no export / no render): append --params '{"validate_only":true}'.
//
// Outputs (owned):
//   assets/models/units/mini_paladin.glb       (mounted 1.10..1.22, hooves Z=0, footprint +-0.42)
//   assets/models/units/mini_wyvern_rider.glb  (flier hover minZ 0.08..0.14, height 1.10..1.22, footprint +-0.42)
//   /tmp/baku_qa/iterate_paladin.png
//   /tmp/baku_qa/iterate_wyvern_rider.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';
const P = (typeof params !== 'undefined' && params) ? params : {};
const VALIDATE_ONLY = !!P.validate_only;

// ---------------------------------------------------------------------------
// Materials & scene helpers
// ---------------------------------------------------------------------------

let miniMats = [];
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
  miniMats.push(m);
  return m;
}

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
  miniMats = [];
  parts = [];
}

function cleanupMini() {
  const arr = Array.from(D.objects);
  for (let i = 0; i < arr.length; i++) {
    const o = arr[i];
    if (o.name.indexOf('Qa') === 0) continue;
    try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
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

// ---------------------------------------------------------------------------
// Geometry helpers: every part baked into world space (identity transforms)
// ---------------------------------------------------------------------------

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

function register(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  parts.push(ob);
  return ob;
}

function place(ob, size, loc, rot) {
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([size[0], size[1], size[2], 1]));
  ob.data.transform(m);
  ob.data.update();
}

// Deformed unit cube stretched to `size`, rotated and positioned.
// deform(c) receives local coords in [-0.5, 0.5]^3 before scaling.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  place(ob, size, loc, rot);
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

function boxOriented(mat, size, center, ex, ey, ez, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const m = Matrix([
    [ex[0] * size[0], ey[0] * size[1], ez[0] * size[2], center[0]],
    [ex[1] * size[0], ey[1] * size[1], ez[1] * size[2], center[1]],
    [ex[2] * size[0], ey[2] * size[1], ez[2] * size[2], center[2]],
    [0, 0, 0, 1],
  ]);
  ob.data.transform(m);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Strut from p1 to p2: length along axis, thickness d (local Y), width w (local Z).
function strut(mat, p1, p2, w, d, bevel, name, upHint) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const ex = axis.div(len);
  let hint = Vector(upHint || [0, 0, 1]);
  if (Math.abs(ex.dot(hint)) > 0.95) hint = Vector([0, 1, 0]);
  let ez = hint.sub(ex.mul(hint.dot(ex)));
  if (ez.length < 1e-4) { hint = Vector([1, 0, 0]); ez = hint.sub(ex.mul(hint.dot(ex))); }
  ez = ez.div(ez.length);
  const ey = ez.cross(ex);
  ey.normalize();
  const mid = a.add(b).div(2);
  return boxOriented(mat, [len, d, w], [mid.x, mid.y, mid.z],
    [ex.x, ex.y, ex.z], [ey.x, ey.y, ey.z], [ez.x, ez.y, ez.z], bevel, name);
}

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

// Cone (r2 > 0 gives a frustum) at loc/rot; r2 ~ 0 gives a spike.
function cone(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  place(ob, [1, 1, 1], loc, rot);
  return register(ob, mat, name);
}

// Cone/cylinder segment from p1 (radius r1) to p2 (radius r2).
function limb(mat, sides, r1, r2, p1, p2, name) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: len, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const q = axis.div(len).to_track_quat('Z', 'Y').to_matrix().to_4x4();
  ob.data.transform(Matrix.Translation(mid).matmul(q));
  ob.data.update();
  return register(ob, mat, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([radii[0], radii[1], radii[2], 1]));
  ob.data.transform(m);
  ob.data.update();
  return register(ob, mat, name);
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

// Extruded polygon plate from 3D polygon points `pts` + `offset` vector.
function plate(mat, pts, offset, bevel, name) {
  let fp = pts.map((p) => [p[0], p[1], p[2]]);
  const n = new Vector([0, 0, 0]);
  for (let i = 0; i < fp.length; i++) {
    const a = Vector(fp[i]);
    const b = Vector(fp[(i + 1) % fp.length]);
    n.add(a.cross(b));
  }
  const off = Vector(offset);
  if (n.dot(off) > 0) fp = fp.slice().reverse();
  const N = fp.length;
  const verts = fp.concat(fp.map((p) => [p[0] + off.x, p[1] + off.y, p[2] + off.z]));
  const faces = [];
  faces.push(Array.from({ length: N }, (_, i) => i));
  faces.push(Array.from({ length: N }, (_, i) => 2 * N - 1 - i));
  for (let i = 0; i < N; i++) {
    const j = (i + 1) % N;
    faces.push([i, N + i, N + j, j]);
  }
  const me = D.meshes.new(name || 'plate');
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name || 'plate', me);
  C.scene.collection.objects.link(ob);
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Hexagonal leaf/feather polygon from base to tip, optional wide point.
function leafPlate(mat, base, tip, sideHint, width, thick, name, widest) {
  const a = new Vector(base), b = new Vector(tip);
  const d = b.sub(a);
  const ez = d.normalized();
  let w = new Vector(sideHint);
  w = w.sub(ez.mul(w.dot(ez)));
  if (w.length < 1e-4) w = new Vector([1, 0, 0]).sub(ez.mul(ez.x));
  w.normalize();
  const n = ez.cross(w).normalized();
  const f = widest || 0.32;
  const Pp = (t, s) => {
    const p = a.add(d.mul(t)).add(w.mul(s * width));
    return [p.x, p.y, p.z];
  };
  const pts = [
    Pp(0, 0.0), Pp(f, 0.5), Pp(0.72, 0.34), Pp(1, 0), Pp(0.72, -0.34), Pp(f, -0.5),
  ];
  const off = n.mul(thick);
  return plate(mat, pts, [off.x, off.y, off.z], 0, name);
}

// Front-facing (-Y) sun disc in the XZ plane + optional pointed rays (boxes).
function sunXZ(mat, c, radius, depth, rays, rayLen, rayW, rayT, name, rayMat) {
  cone(mat, 8, radius, radius * 0.92, depth, c, [Math.PI / 2, 0, 0], name + '_disc');
  if (!rays) return;
  for (let i = 0; i < rays; i++) {
    const a = (i * 2 * Math.PI) / rays;
    const dx = Math.sin(a), dz = Math.cos(a);
    const d = radius * 0.86 + rayLen * 0.5;
    box(rayMat || mat, [rayW, rayT, rayLen], [c[0] + dx * d, c[1], c[2] + dz * d], [0, a, 0], 0, name + '_ray');
  }
}

// ===========================================================================
// 1. mini_paladin — classic noble holy knight on a chestnut warhorse.
//    Distinct from Aldric (bare-headed blond on a white horse, blue-only
//    barding, sword): chestnut/dark-brown destrier, ivory-white caparison with
//    royal-blue panels and gold cross + sun heraldry, gilded full plate, full
//    great helm with visor slit + blue/white horsehair plume, sun-crested
//    war lance with blue pennon, blue kite shield with white cross + sun.
// ===========================================================================

function buildPaladin() {
  const PGold = makeMat('PGold', '#f0bd50', 0.30, 0.72);
  const PSteel = makeMat('PSteel', '#c9d1db', 0.26, 0.80);
  const PBlue = makeMat('PBlue', '#2447ab', 0.60, 0.04);
  const PWhite = makeMat('PWhite', '#ebe4d6', 0.72, 0.0);
  const PHorse = makeMat('PHorse', '#8a4e2c', 0.55, 0.04);
  const PDark = makeMat('PDark', '#2c1e16', 0.74, 0.05);

  // ---------------- warhorse body (chestnut) ----------------
  ico(PHorse, [0.15, 0.268, 0.16], [0, 0.02, 0.60], null, 2, 'pal_barrel');
  shape(PHorse, [0.235, 0.155, 0.245], [0, -0.18, 0.605], null, dTaperBot(0.84, 0.9), 0.035, 'pal_chest');
  shape(PHorse, [0.25, 0.20, 0.255], [0, 0.235, 0.61], null, dTaperTop(0.90, 0.9), 0.04, 'pal_rump');
  strut(PHorse, [0, -0.19, 0.68], [0, -0.30, 0.90], 0.20, 0.16, 0.03, 'pal_neck', [0, 1, 0]);
  strut(PHorse, [0, -0.295, 0.905], [0, -0.36, 0.832], 0.135, 0.115, 0.022, 'pal_head', [0, 0, 1]);
  shape(PDark, [0.096, 0.056, 0.07], [0, -0.366, 0.812], [0.84, 0, 0], null, 0, 'pal_muzzle');
  for (const sx of [-1, 1]) {
    cone(PHorse, 4, 0.032, 0.004, 0.085, [sx * 0.055, -0.272, 0.938], [-0.25, 0, sx * 0.24], 'pal_ear');
    box(PDark, [0.02, 0.022, 0.024], [sx * 0.062, -0.338, 0.882], null, 0, 'pal_eye');
  }
  // dark flowing mane
  shape(PDark, [0.062, 0.10, 0.125], [0, -0.148, 0.835], [0.50, 0, 0], null, 0, 'pal_mane1');
  shape(PDark, [0.066, 0.11, 0.125], [0, -0.202, 0.908], [0.50, 0, 0], null, 0, 'pal_mane2');
  shape(PDark, [0.066, 0.10, 0.105], [0, -0.252, 0.955], [0.55, 0, 0], null, 0, 'pal_mane3');
  shape(PDark, [0.06, 0.09, 0.06], [0, -0.293, 0.95], [0.9, 0, 0], null, 0, 'pal_forelock');
  // dark tail
  strut(PDark, [0, 0.30, 0.735], [0, 0.345, 0.63], 0.10, 0.07, 0, 'pal_tail1', [0, 1, 0]);
  strut(PDark, [0, 0.345, 0.63], [0, 0.362, 0.51], 0.095, 0.066, 0, 'pal_tail2', [0, 1, 0]);
  strut(PDark, [0, 0.362, 0.51], [0, 0.348, 0.40], 0.075, 0.058, 0, 'pal_tail3', [0, 1, 0]);
  limb(PDark, 4, 0.036, 0.008, [0, 0.348, 0.40], [0, 0.325, 0.31], 'pal_tail4');

  // four legs + hooves (hoof bottom exactly Z=0) + gilded fetlock bands
  for (const sx of [-1, 1]) {
    // forelegs
    strut(PHorse, [sx * 0.105, -0.165, 0.56], [sx * 0.108, -0.20, 0.375], 0.12, 0.10, 0.022, 'pal_fleg_up', [0, 1, 0]);
    ico(PHorse, [0.063, 0.062, 0.058], [sx * 0.108, -0.20, 0.365], null, 1, 'pal_fknee');
    strut(PHorse, [sx * 0.108, -0.20, 0.35], [sx * 0.108, -0.195, 0.10], 0.086, 0.074, 0, 'pal_fleg_lo', [0, 1, 0]);
    box(PGold, [0.10, 0.092, 0.036], [sx * 0.108, -0.196, 0.205], null, 0, 'pal_fband');
    shape(PDark, [0.12, 0.135, 0.10], [sx * 0.108, -0.205, 0.05], null, null, 0, 'pal_fhoof');
    // hind legs
    strut(PHorse, [sx * 0.11, 0.215, 0.565], [sx * 0.118, 0.262, 0.38], 0.15, 0.11, 0.022, 'pal_hleg_up', [0, 1, 0]);
    ico(PHorse, [0.064, 0.064, 0.058], [sx * 0.118, 0.262, 0.37], null, 1, 'pal_hknee');
    strut(PHorse, [sx * 0.118, 0.255, 0.355], [sx * 0.118, 0.245, 0.10], 0.086, 0.074, 0, 'pal_hleg_lo', [0, 1, 0]);
    box(PGold, [0.10, 0.092, 0.036], [sx * 0.118, 0.247, 0.205], null, 0, 'pal_hband');
    shape(PDark, [0.12, 0.135, 0.10], [sx * 0.118, 0.238, 0.05], null, null, 0, 'pal_hhoof');
  }

  // ---------------- caparison: ivory cloth + royal-blue heraldic panels ----------------
  for (const sx of [-1, 1]) {
    // flared ivory skirt (flares outward toward the hem)
    shape(PWhite, [0.034, 0.38, 0.32], [sx * 0.153, 0.02, 0.60], [0, -sx * 0.065, 0],
      (c) => { if (c.z < 0) { c.y *= 0.90; c.x *= 1.35; } }, 0, 'pal_skirt');
    // gold hem
    box(PGold, [0.038, 0.35, 0.028], [sx * 0.167, 0.02, 0.452], [0, -sx * 0.065, 0], 0, 'pal_skirt_hem');
    // blue inner panel
    shape(PBlue, [0.028, 0.25, 0.205], [sx * 0.168, 0.02, 0.612], [0, -sx * 0.065, 0],
      (c) => { if (c.z < 0) c.y *= 0.93; }, 0, 'pal_panel');
    // gold cross flory on the blue panel
    box(PGold, [0.022, 0.048, 0.155], [sx * 0.187, 0.02, 0.612], [0, -sx * 0.065, 0], 0, 'pal_cross_v');
    box(PGold, [0.022, 0.118, 0.044], [sx * 0.187, 0.02, 0.635], [0, -sx * 0.065, 0], 0, 'pal_cross_h');
    box(PGold, [0.026, 0.05, 0.05], [sx * 0.189, 0.02, 0.635], [Math.PI / 4, -sx * 0.065, 0], 0, 'pal_cross_gem');
  }
  // chest caparison (front): ivory field, blue sun panel, gold sun
  shape(PWhite, [0.255, 0.036, 0.235], [0, -0.262, 0.60], [0.10, 0, 0], dTaperBot(0.86, 1), 0, 'pal_chestcloth');
  shape(PBlue, [0.14, 0.03, 0.17], [0, -0.283, 0.605], [0.10, 0, 0], dTaperBot(0.86, 1), 0, 'pal_chestpanel');
  box(PGold, [0.234, 0.042, 0.028], [0, -0.272, 0.497], [0.10, 0, 0], 0, 'pal_chest_hem');
  sunXZ(PGold, [0, -0.303, 0.628], 0.046, 0.028, 4, 0.038, 0.018, 0.022, 'pal_chest_sun');
  // rear caparison: ivory field, blue cross panel, gold cross
  shape(PWhite, [0.265, 0.036, 0.215], [0, 0.338, 0.622], [-0.06, 0, 0], dTaperBot(0.92, 1), 0, 'pal_rumpcloth');
  shape(PBlue, [0.155, 0.03, 0.15], [0, 0.360, 0.622], [-0.06, 0, 0], null, 0, 'pal_rumpanel');
  box(PGold, [0.246, 0.04, 0.028], [0, 0.343, 0.522], [-0.06, 0, 0], 0, 'pal_rump_hem');
  box(PGold, [0.024, 0.03, 0.14], [0, 0.378, 0.622], [-0.06, 0, 0], 0, 'pal_rcross_v');
  box(PGold, [0.108, 0.03, 0.038], [0, 0.378, 0.642], [-0.06, 0, 0], 0, 'pal_rcross_h');

  // ---------------- gilded chamfron with sun brow, plume, bridle ----------------
  shape(PSteel, [0.144, 0.145, 0.05], [0, -0.336, 0.928], [0.70, 0, 0], null, 0.014, 'pal_chamfron');
  box(PGold, [0.138, 0.04, 0.09], [0, -0.364, 0.834], [0.86, 0, 0], 0, 'pal_noseband');
  const chN = [0, -0.644, 0.765];
  const chC = [0, -0.352, 0.944];
  sunXZ(PGold, chC, 0.046, 0.026, 0, 0, 0, 0, 'pal_brow_sun');
  for (const sx of [-1, 1]) {
    box(PGold, [0.036, 0.018, 0.015], [chC[0] + sx * 0.062, chC[1], chC[2]], [0.70, 0, 0], 0, 'pal_brow_ray_h');
    box(PGold, [0.015, 0.018, 0.034], [chC[0], chC[1] + chN[1] * sx * 0.06, chC[2] + chN[2] * sx * 0.06], [0.70, 0, 0], 0, 'pal_brow_ray_v');
  }
  // horse plume: blue + ivory crest streaming from the poll
  box(PGold, [0.072, 0.045, 0.036], [0, -0.278, 0.962], [-0.3, 0, 0], 0, 'pal_hplume_band');
  leafPlate(PBlue, [0, -0.272, 0.966], [0, -0.15, 1.002], [1, 0, 0], 0.07, 0.026, 'pal_hplume_a', 0.34);
  leafPlate(PWhite, [0, -0.25, 0.974], [0, -0.10, 0.958], [1, 0, 0], 0.058, 0.022, 'pal_hplume_b', 0.34);
  // bridle + rein
  for (const sx of [-1, 1]) {
    strut(PDark, [sx * 0.068, -0.325, 0.905], [sx * 0.056, -0.372, 0.826], 0.024, 0.018, 0, 'pal_cheekstrap');
  }
  box(PDark, [0.112, 0.032, 0.038], [0, -0.372, 0.822], [0.86, 0, 0], 0, 'pal_nosepad');
  box(PGold, [0.032, 0.03, 0.032], [0.068, -0.368, 0.812], [0, Math.PI / 4, 0], 0, 'pal_bitring');
  strut(PDark, [0.068, -0.368, 0.812], [0.248, -0.185, 0.878], 0.02, 0.016, 0, 'pal_rein');

  // ---------------- saddle ----------------
  shape(PDark, [0.24, 0.235, 0.065], [0, 0.01, 0.79], null, null, 0.02, 'pal_saddle');
  box(PGold, [0.15, 0.052, 0.09], [0, 0.124, 0.86], [-0.3, 0, 0], 0, 'pal_cantle');
  box(PGold, [0.10, 0.05, 0.085], [0, -0.10, 0.85], [0.25, 0, 0], 0, 'pal_pommel');

  // ---------------- rider: full gilded plate ----------------
  shape(PGold, [0.215, 0.17, 0.125], [0, 0.01, 0.872], null, dTaperBot(0.92, 0.95), 0.026, 'pal_pelvis');
  box(PDark, [0.226, 0.178, 0.04], [0, 0.005, 0.902], null, 0, 'pal_belt');
  box(PSteel, [0.055, 0.028, 0.05], [0, -0.088, 0.902], null, 0, 'pal_buckle');
  for (const sx of [-1, 1]) {
    strut(PGold, [sx * 0.10, 0.01, 0.868], [sx * 0.20, -0.05, 0.79], 0.105, 0.105, 0, 'pal_thigh');
    ico(PSteel, [0.056, 0.05, 0.056], [sx * 0.202, -0.055, 0.79], null, 1, 'pal_knee');
    strut(PGold, [sx * 0.202, -0.055, 0.78], [sx * 0.218, -0.025, 0.632], 0.088, 0.092, 0, 'pal_shin');
    shape(PGold, [0.094, 0.155, 0.085], [sx * 0.218, -0.05, 0.588], null, null, 0, 'pal_sabaton');
    box(PSteel, [0.096, 0.046, 0.055], [sx * 0.218, -0.118, 0.574], null, 0, 'pal_toecap');
  }
  // gilded cuirass
  shape(PGold, [0.30, 0.22, 0.25], [0, 0.005, 0.94], null, (c) => {
    if (c.z < 0) { c.x *= 0.80; c.y *= 0.86; }
  }, 0.036, 'pal_cuirass');
  box(PSteel, [0.21, 0.03, 0.036], [0, -0.106, 1.012], [0.12, 0, 0], 0, 'pal_chest_band');
  // royal-blue tabard with ivory cross + gold sun boss
  shape(PBlue, [0.115, 0.028, 0.225], [0, -0.108, 0.885], [0.04, 0, 0], dTaperBot(1.16, 1), 0, 'pal_tabard');
  box(PWhite, [0.028, 0.022, 0.15], [0, -0.131, 0.885], [0.04, 0, 0], 0, 'pal_tabcross_v');
  box(PWhite, [0.078, 0.022, 0.028], [0, -0.131, 0.915], [0.04, 0, 0], 0, 'pal_tabcross_h');
  ico(PGold, [0.034, 0.022, 0.034], [0, -0.146, 0.915], null, 1, 'pal_tabsun');
  box(PGold, [0.118, 0.032, 0.028], [0, -0.132, 0.784], [0.04, 0, 0], 0, 'pal_tabhem');
  // pauldrons (gold with steel lame + blue trim)
  for (const sx of [-1, 1]) {
    shape(PGold, [0.165, 0.195, 0.13], [sx * 0.195, 0.0, 1.045], [0, sx * 0.22, 0], dTaperBot(0.82, 0.86), 0.03, 'pal_pauldron');
    box(PBlue, [0.04, 0.17, 0.032], [sx * 0.262, 0.0, 1.005], [0, sx * 0.50, 0], 0, 'pal_pauldron_trim');
    box(PSteel, [0.12, 0.17, 0.055], [sx * 0.238, 0.0, 0.982], [0, sx * 0.38, 0], 0, 'pal_pauldron_lame');
    box(PWhite, [0.044, 0.028, 0.044], [sx * 0.178, -0.082, 1.088], [0, Math.PI / 4, 0], 0, 'pal_pauldron_stud');
  }
  // gorget + blue heraldic torse
  cone(PGold, 8, 0.10, 0.086, 0.06, [0, 0.005, 1.075], null, 'pal_gorget');
  cone(PBlue, 8, 0.112, 0.10, 0.036, [0, 0.0, 1.116], null, 'pal_torse');
  box(PWhite, [0.042, 0.022, 0.042], [0, -0.10, 1.116], [0, Math.PI / 4, 0], 0, 'pal_torse_gem');

  // arms
  const armR = { sh: [-0.19, 0.005, 1.03], el: [-0.238, -0.06, 0.94], ha: [-0.178, -0.193, 1.008] };
  const armL = { sh: [0.19, 0.005, 1.03], el: [0.238, -0.075, 0.932], ha: [0.258, -0.165, 0.868] };
  for (const arm of [armR, armL]) {
    strut(PGold, arm.sh, arm.el, 0.092, 0.098, 0, 'pal_uparm');
    ico(PSteel, [0.047, 0.047, 0.047], arm.el, null, 1, 'pal_elbow');
    strut(PGold, arm.el, arm.ha, 0.082, 0.088, 0, 'pal_vambrace');
    box(PSteel, [0.08, 0.085, 0.08], arm.ha, null, 0, 'pal_gauntlet');
  }

  // ---------------- great helm with cross visor + blue/ivory plume ----------------
  shape(PGold, [0.162, 0.172, 0.155], [0, -0.003, 1.128], null, dTaperTop(0.84, 0.86), 0.03, 'pal_helm');
  box(PDark, [0.13, 0.028, 0.024], [0, -0.086, 1.14], null, 0, 'pal_visorslit');
  box(PSteel, [0.028, 0.03, 0.105], [0, -0.089, 1.114], null, 0, 'pal_visor_bar');
  box(PSteel, [0.146, 0.03, 0.024], [0, -0.085, 1.158], null, 0, 'pal_browbar');
  for (const bx of [-0.032, 0.032]) {
    box(PDark, [0.022, 0.02, 0.03], [bx, -0.088, 1.082], null, 0, 'pal_breath');
  }
  box(PGold, [0.05, 0.075, 0.038], [0, 0.022, 1.19], [0.3, 0, 0], 0, 'pal_crest_holder');
  leafPlate(PBlue, [0, 0.015, 1.19], [0, 0.095, 1.202], [1, 0, 0], 0.07, 0.028, 'pal_plume1', 0.36);
  leafPlate(PBlue, [0, 0.045, 1.184], [0, 0.186, 1.164], [1, 0, 0], 0.085, 0.03, 'pal_plume2', 0.34);
  leafPlate(PWhite, [0, 0.062, 1.16], [0, 0.214, 1.086], [1, 0, 0], 0.074, 0.026, 'pal_plume3', 0.34);

  // ---------------- blue half-cape with ivory under-hem + gold trim ----------------
  shape(PBlue, [0.30, 0.05, 0.18], [0, 0.148, 0.975], [0.42, 0, 0], dTaperBot(0.94, 1), 0, 'pal_cape1');
  shape(PBlue, [0.315, 0.05, 0.17], [0, 0.235, 0.865], [0.62, 0, 0], null, 0, 'pal_cape2');
  shape(PWhite, [0.30, 0.045, 0.13], [0, 0.292, 0.782], [0.72, 0, 0], null, 0, 'pal_cape_hem');
  box(PGold, [0.30, 0.05, 0.028], [0, 0.335, 0.752], [0.72, 0, 0], 0, 'pal_cape_trim');
  box(PWhite, [0.03, 0.02, 0.10], [0, 0.164, 1.012], [0.42, 0, 0], 0, 'pal_cape_cross_v');
  box(PWhite, [0.082, 0.02, 0.026], [0, 0.16, 1.026], [0.42, 0, 0], 0, 'pal_cape_cross_h');

  // ---------------- blue kite shield with gold rim, ivory cross, gold sun ----------------
  const shLoc = [0.272, -0.198, 0.83];
  const shRot = [-0.05, 0, -0.10];
  const kite = [
    [0, -0.29], [0.084, -0.175], [0.132, -0.02], [0.138, 0.10], [0.098, 0.205],
    [0, 0.245], [-0.098, 0.205], [-0.138, 0.10], [-0.132, -0.02], [-0.084, -0.175],
  ];
  const shOuter = plate(PGold, kite.map((p) => [p[0], 0, p[1]]), [0, 0.045, 0], 0, 'pal_shield_rim');
  place(shOuter, [1, 1, 1], shLoc, shRot);
  const shInner = plate(PBlue, kite.map((p) => [p[0] * 0.78, -0.014, p[1] * 0.78]), [0, 0.024, 0], 0, 'pal_shield_face');
  place(shInner, [1, 1, 1], shLoc, shRot);
  box(PWhite, [0.042, 0.024, 0.26], [0.270, -0.238, 0.825], shRot, 0, 'pal_shield_cross_v');
  box(PWhite, [0.15, 0.024, 0.042], [0.270, -0.238, 0.87], shRot, 0, 'pal_shield_cross_h');
  sunXZ(PGold, [0.270, -0.258, 0.87], 0.05, 0.03, 4, 0.036, 0.018, 0.022, 'pal_shield_sun');

  // ---------------- sun-crested war lance with gold bands + blue pennon ----------------
  const lButt = [-0.238, 0.15, 0.845];
  const lBase = [-0.178, -0.325, 1.09];
  const lTip = [-0.168, -0.402, 1.14];
  const lv = Vector(lBase).sub(Vector(lButt));
  const L = lv.length;
  const la = lv.div(L);
  const LP = (t) => [lButt[0] + la.x * L * t, lButt[1] + la.y * L * t, lButt[2] + la.z * L * t];
  limb(PSteel, 6, 0.018, 0.018, lButt, lBase, 'pal_lance_shaft');
  limb(PSteel, 4, 0.05, 0.003, lBase, lTip, 'pal_lance_tip');
  limb(PGold, 4, 0.03, 0.02, lButt, LP(0.09), 'pal_lance_butt');
  limb(PGold, 4, 0.03, 0.03, LP(0.47), LP(0.52), 'pal_lance_grip');
  limb(PGold, 4, 0.032, 0.032, LP(0.965), LP(0.995), 'pal_lance_collar');
  // sunburst guard disc + 8 rays near the spearhead
  const sc = LP(0.865);
  const sC = [sc[0], sc[1] - 0.014, sc[2]];
  sunXZ(PGold, sC, 0.064, 0.03, 8, 0.05, 0.018, 0.02, 'pal_lance_sun');
  // blue pennon trailing from the shaft
  const pa = LP(0.56);
  const pb = LP(0.74);
  plate(PBlue, [
    [pa[0], pa[1], pa[2]], [pb[0], pb[1], pb[2]],
    [pb[0] + 0.018, pb[1] + 0.085, pb[2] - 0.105], [pa[0] + 0.03, pa[1] + 0.06, pa[2] - 0.11],
  ], [0.014, 0, 0], 0, 'pal_pennon');
}

// ===========================================================================
// 2. mini_wyvern_rider — rugged wyvern knight on a rust-red/brown wyvern.
//    Distinct from Vexis (dark teal/green wyvern, crimson+dark-steel knight
//    with horned silver helm + crimson plume): rust hide + sandy-gold belly
//    and membranes, bone horns/fin, leather harness + saddle blanket in ochre,
//    bare-faced bearded rider in leather jerkin, steel scale cuirass + steel
//    cap, round ochre/steel shield, wood-shafted steel lance with ochre pennon.
// ===========================================================================

function buildWyvernRider() {
  const WRust = makeMat('WRust', '#9c4629', 0.58, 0.05);
  const WSand = makeMat('WSand', '#dbb46e', 0.64, 0.0);
  const WBone = makeMat('WBone', '#e6d9bb', 0.46, 0.03);
  const WLeather = makeMat('WLeather', '#5c3b23', 0.86, 0.0);
  const WSteel = makeMat('WSteel', '#8f99a6', 0.32, 0.84);
  const WOchre = makeMat('WOchre', '#cc9030', 0.68, 0.04);
  const WSkin = makeMat('WSkin', '#c8916d', 0.66, 0.0);

  // ---------------- wyvern torso + sandy belly plates ----------------
  ico(WRust, [0.152, 0.265, 0.152], [0, 0.01, 0.655], null, 2, 'wyv_barrel');
  shape(WRust, [0.228, 0.155, 0.23], [0, -0.175, 0.655], null, (c) => {
    if (c.z < 0) { c.x *= 0.84; c.y *= 0.9; }
  }, 0.038, 'wyv_chest');
  shape(WRust, [0.235, 0.19, 0.21], [0, 0.17, 0.635], null, dTaperTop(0.9, 0.9), 0.038, 'wyv_hips');
  shape(WSand, [0.19, 0.205, 0.055], [0, -0.085, 0.535], [0.10, 0, 0], null, 0, 'wyv_belly1');
  shape(WSand, [0.195, 0.20, 0.055], [0, 0.085, 0.525], null, null, 0, 'wyv_belly2');

  // leather chest band + steel breast collar + ochre roundel
  shape(WLeather, [0.24, 0.04, 0.046], [0, -0.236, 0.60], [0.12, 0, 0], null, 0, 'wyv_chestband');
  shape(WSteel, [0.185, 0.04, 0.095], [0, -0.256, 0.672], [0.08, 0, 0], dTaperBot(0.8, 1), 0, 'wyv_collar');
  ico(WOchre, [0.036, 0.022, 0.036], [0, -0.280, 0.676], null, 1, 'wyv_roundel');

  // ---------------- neck, head, open jaw, teeth, horns, crest (held low so the rider reads above) ----------------
  limb(WRust, 6, 0.125, 0.105, [0, -0.14, 0.668], [0, -0.25, 0.718], 'wyv_neck1');
  limb(WRust, 6, 0.105, 0.09, [0, -0.25, 0.718], [0, -0.305, 0.768], 'wyv_neck2');
  shape(WRust, [0.148, 0.21, 0.122], [0, -0.305, 0.807], [0.20, 0, 0], (c) => {
    if (c.y < 0) { c.x *= 0.72; c.z *= 0.80; }
  }, 0.03, 'wyv_head');
  for (const sx of [-1, 1]) {
    box(WRust, [0.056, 0.07, 0.03], [sx * 0.062, -0.336, 0.847], [0.18, 0, -sx * 0.2], 0, 'wyv_brow');
  }
  shape(WSand, [0.116, 0.175, 0.05], [0, -0.30, 0.73], [0.40, 0, 0], (c) => {
    if (c.y < 0) c.x *= 0.70;
  }, 0, 'wyv_jaw');
  box(WLeather, [0.086, 0.125, 0.04], [0, -0.315, 0.762], [0.30, 0, 0], 0, 'wyv_mouth');
  for (const sx of [-1, 1]) {
    cone(WBone, 4, 0.017, 0.002, 0.052, [sx * 0.042, -0.374, 0.769], [Math.PI, 0, 0], 'wyv_tooth_u');
    cone(WBone, 4, 0.017, 0.002, 0.046, [sx * 0.034, -0.366, 0.758], [0.30, 0, 0], 'wyv_fang_l');
    // amber eyes
    ico(WOchre, [0.026, 0.02, 0.024], [sx * 0.067, -0.333, 0.824], null, 1, 'wyv_eye');
    // swept-back two-segment horns
    limb(WBone, 4, 0.043, 0.028, [sx * 0.062, -0.27, 0.86], [sx * 0.106, -0.175, 0.924], 'wyv_horn_a');
    limb(WBone, 4, 0.028, 0.003, [sx * 0.106, -0.175, 0.924], [sx * 0.122, -0.07, 0.962], 'wyv_horn_b');
    // jaw / cheek horn
    limb(WBone, 4, 0.024, 0.002, [sx * 0.072, -0.29, 0.786], [sx * 0.128, -0.222, 0.774], 'wyv_cheekhorn');
  }
  cone(WBone, 4, 0.03, 0.003, 0.085, [0, -0.386, 0.842], [0.55, 0, 0], 'wyv_nosehorn');
  leafPlate(WSand, [0, -0.245, 0.852], [0, -0.128, 0.93], [1, 0, 0], 0.088, 0.028, 'wyv_crest', 0.35);
  // leather bridle on the snout + steel bit
  box(WLeather, [0.118, 0.036, 0.046], [0, -0.352, 0.802], [0.22, 0, 0], 0, 'wyv_bridle');
  limb(WSteel, 4, 0.016, 0.016, [0.07, -0.352, 0.79], [0.085, -0.35, 0.77], 'wyv_bit');

  // ---------------- swept bat wings (rust arms, sandy membranes) ----------------
  for (const sx of [-1, 1]) {
    const R = [sx * 0.105, 0.03, 0.765];
    const E = [sx * 0.235, 0.055, 0.90];
    const W = [sx * 0.325, 0.02, 1.07];
    const T = [sx * 0.352, -0.05, 1.155];
    const F1 = [sx * 0.406, 0.095, 1.01];
    const F2 = [sx * 0.40, 0.225, 0.87];
    const F3 = [sx * 0.335, 0.30, 0.755];
    const F4 = [sx * 0.205, 0.295, 0.69];
    const Hp = [sx * 0.105, 0.185, 0.70];
    limb(WRust, 5, 0.046, 0.036, R, E, 'wyv_warm1');
    limb(WRust, 5, 0.036, 0.028, E, W, 'wyv_warm2');
    limb(WBone, 4, 0.026, 0.002, W, T, 'wyv_wclaw');
    limb(WRust, 4, 0.02, 0.007, W, F1, 'wyv_finger1');
    limb(WRust, 4, 0.019, 0.007, W, F2, 'wyv_finger2');
    limb(WRust, 4, 0.018, 0.006, W, F3, 'wyv_finger3');
    limb(WRust, 4, 0.016, 0.006, W, F4, 'wyv_finger4');
    plate(WSand, [W, F1, F2], [0, 0.024, 0], 0, 'wyv_mem_a');
    plate(WSand, [W, F2, F3], [0, 0.024, 0], 0, 'wyv_mem_b');
    plate(WSand, [W, F3, F4], [0, 0.024, 0], 0, 'wyv_mem_c');
    plate(WSand, [E, W, F4, Hp], [0, 0.024, 0], 0, 'wyv_mem_d');
    plate(WSand, [R, E, Hp], [0, 0.024, 0], 0, 'wyv_mem_e');
  }

  // ---------------- long curling tail with bone blade fin + spines ----------------
  limb(WRust, 4, 0.10, 0.082, [0, 0.225, 0.635], [-0.015, 0.305, 0.575], 'wyv_tail1');
  limb(WRust, 4, 0.082, 0.06, [-0.015, 0.305, 0.575], [-0.09, 0.338, 0.512], 'wyv_tail2');
  limb(WRust, 4, 0.06, 0.042, [-0.09, 0.338, 0.512], [-0.18, 0.333, 0.472], 'wyv_tail3');
  limb(WRust, 4, 0.042, 0.024, [-0.18, 0.333, 0.472], [-0.262, 0.295, 0.478], 'wyv_tail4');
  leafPlate(WBone, [-0.252, 0.30, 0.478], [-0.402, 0.225, 0.566], [0, 0, 1], 0.10, 0.018, 'wyv_tail_fin', 0.34);
  limb(WBone, 4, 0.024, 0.002, [-0.008, 0.268, 0.672], [-0.006, 0.30, 0.738], 'wyv_tspike1');

  // ---------------- hind legs tucked (talons hover at Z ~0.11) ----------------
  for (const sx of [-1, 1]) {
    limb(WRust, 6, 0.10, 0.08, [sx * 0.09, 0.14, 0.575], [sx * 0.145, 0.03, 0.445], 'wyv_thigh');
    limb(WRust, 6, 0.068, 0.056, [sx * 0.145, 0.035, 0.43], [sx * 0.142, 0.07, 0.265], 'wyv_shin');
    shape(WRust, [0.088, 0.115, 0.068], [sx * 0.142, 0.035, 0.205], [0.15, 0, 0], null, 0, 'wyv_foot');
    for (const dx of [-0.03, 0, 0.03]) {
      limb(WBone, 4, 0.023, 0.003, [sx * 0.142 + dx, 0.005, 0.19], [sx * 0.142 + dx * 1.7, -0.068, 0.112], 'wyv_talon');
    }
  }

  // ---------------- front legs reaching forward with talons ----------------
  for (const sx of [-1, 1]) {
    limb(WRust, 6, 0.08, 0.064, [sx * 0.09, -0.175, 0.60], [sx * 0.158, -0.175, 0.478], 'wyv_farm1');
    limb(WRust, 6, 0.062, 0.05, [sx * 0.158, -0.18, 0.468], [sx * 0.15, -0.295, 0.405], 'wyv_farm2');
    shape(WRust, [0.088, 0.10, 0.062], [sx * 0.15, -0.30, 0.395], [0.2, 0, 0], null, 0, 'wyv_ffoot');
    for (const dx of [-0.03, 0, 0.03]) {
      limb(WBone, 4, 0.023, 0.003, [sx * 0.15 + dx, -0.335, 0.388], [sx * 0.15 + dx * 1.6, -0.402, 0.315], 'wyv_ftalon');
    }
  }

  // ---------------- saddle, ochre saddle blanket, bedroll, stirrups ----------------
  shape(WOchre, [0.262, 0.24, 0.03], [0, 0.03, 0.778], null, null, 0, 'wyv_blanket');
  shape(WLeather, [0.23, 0.245, 0.06], [0, 0.02, 0.80], null, null, 0, 'wyv_saddle');
  box(WLeather, [0.175, 0.05, 0.085], [0, 0.14, 0.855], [-0.28, 0, 0], 0, 'wyv_cantle');
  box(WLeather, [0.10, 0.05, 0.075], [0, -0.092, 0.84], [0.25, 0, 0], 0, 'wyv_pommel');
  for (const sx of [-1, 1]) {
    shape(WOchre, [0.03, 0.185, 0.165], [sx * 0.15, 0.04, 0.70], [0, -sx * 0.10, 0], (c) => {
      if (c.z < 0) c.y *= 0.88;
    }, 0, 'wyv_drape');
    box(WLeather, [0.036, 0.165, 0.028], [sx * 0.161, 0.04, 0.622], [0, -sx * 0.10, 0], 0, 'wyv_drape_trim');
    limb(WLeather, 4, 0.013, 0.013, [sx * 0.145, 0.0, 0.775], [sx * 0.196, -0.015, 0.635], 'wyv_stirrup_strap');
    box(WSteel, [0.062, 0.05, 0.024], [sx * 0.20, -0.02, 0.612], null, 0, 'wyv_stirrup');
  }
  // rolled bedroll strapped behind the cantle
  limb(WOchre, 6, 0.036, 0.036, [-0.125, 0.186, 0.826], [0.125, 0.186, 0.826], 'wyv_bedroll');

  // ---------------- rider: leather jerkin + steel scale + steel cap ----------------
  shape(WLeather, [0.215, 0.175, 0.115], [0, 0.015, 0.868], null, null, 0, 'wyr_pelvis');
  box(WLeather, [0.226, 0.186, 0.04], [0, 0.012, 0.892], null, 0, 'wyr_belt');
  box(WSteel, [0.052, 0.026, 0.05], [0, -0.086, 0.892], null, 0, 'wyr_buckle');
  // steel scale tassets hanging from the belt
  box(WSteel, [0.078, 0.03, 0.11], [0, -0.094, 0.815], [-0.12, 0, 0], 0, 'wyr_tasset_c');
  for (const sx of [-1, 1]) {
    box(WSteel, [0.072, 0.03, 0.10], [sx * 0.084, -0.075, 0.82], [-0.10, sx * 0.30, 0], 0, 'wyr_tasset_s');
    // legs
    strut(WLeather, [sx * 0.095, 0.015, 0.862], [sx * 0.19, -0.04, 0.785], 0.10, 0.105, 0, 'wyr_thigh');
    strut(WLeather, [sx * 0.192, -0.043, 0.775], [sx * 0.205, -0.015, 0.632], 0.086, 0.09, 0, 'wyr_shin');
    shape(WSteel, [0.072, 0.034, 0.125], [sx * 0.205, -0.056, 0.705], [-0.12, 0, 0], null, 0, 'wyr_greave');
    shape(WLeather, [0.092, 0.155, 0.088], [sx * 0.205, -0.043, 0.59], null, null, 0, 'wyr_boot');
  }
  // torso: rugged leather jerkin
  shape(WLeather, [0.278, 0.21, 0.245], [0, 0.005, 0.94], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.86; }
  }, 0.032, 'wyr_jerkin');
  // steel scale cuirass on the chest
  shape(WSteel, [0.205, 0.046, 0.17], [0, -0.088, 0.975], null, dTaperBot(0.76, 1), 0.014, 'wyr_cuirass');
  // leather baldric across the chest with steel stud
  strut(WLeather, [-0.15, -0.104, 1.045], [0.135, -0.10, 0.885], 0.044, 0.024, 0, 'wyr_baldric');
  box(WSteel, [0.034, 0.026, 0.034], [-0.005, -0.12, 0.966], [0, Math.PI / 4, 0], 0, 'wyr_baldric_stud');
  // ochre scarf collar + trailing scarf tail
  cone(WOchre, 8, 0.112, 0.096, 0.055, [0, 0.0, 1.072], null, 'wyr_scarf');
  leafPlate(WOchre, [0.06, 0.07, 1.075], [0.18, 0.19, 1.01], [0, 0, 1], 0.065, 0.022, 'wyr_scarf_tail', 0.34);
  // asymmetric shoulders: leather spaulder (right) + steel pauldron (left, shield side)
  shape(WLeather, [0.135, 0.165, 0.09], [-0.19, 0.0, 1.045], [0, -0.30, 0], dTaperBot(0.84, 0.86), 0, 'wyr_spaulder');
  box(WSteel, [0.03, 0.16, 0.028], [-0.25, 0.0, 1.012], [0, -0.52, 0], 0, 'wyr_spaulder_rim');
  shape(WSteel, [0.152, 0.18, 0.10], [0.19, 0.0, 1.05], [0, 0.28, 0], dTaperBot(0.84, 0.86), 0.026, 'wyr_pauldron');
  box(WSteel, [0.115, 0.165, 0.05], [0.238, 0.0, 0.992], [0, 0.42, 0], 0, 'wyr_pauldron_lame');
  box(WLeather, [0.03, 0.165, 0.03], [0.264, 0.0, 1.012], [0, 0.48, 0], 0, 'wyr_pauldron_trim');

  // arms
  const armR = { sh: [-0.185, 0.005, 1.025], el: [-0.243, -0.06, 0.94], ha: [-0.185, -0.20, 1.008] };
  const armL = { sh: [0.185, 0.005, 1.025], el: [0.240, -0.075, 0.935], ha: [0.258, -0.165, 0.872] };
  for (const arm of [armR, armL]) {
    strut(WLeather, arm.sh, arm.el, 0.09, 0.095, 0, 'wyr_uparm');
    strut(WLeather, arm.el, arm.ha, 0.082, 0.086, 0, 'wyr_forearm');
    strut(WSteel, lerp3(arm.el, arm.ha, 0.42), lerp3(arm.el, arm.ha, 0.72), 0.094, 0.098, 0, 'wyr_bracer');
    box(WLeather, [0.078, 0.085, 0.08], arm.ha, null, 0, 'wyr_glove');
    ico(WSteel, [0.047, 0.047, 0.047], arm.el, null, 1, 'wyr_elbow');
  }
  // reins from bridle to left hand
  strut(WLeather, [0.085, -0.35, 0.80], [0.25, -0.17, 0.872], 0.02, 0.016, 0, 'wyr_rein');

  // head: bare face, brown beard/moustache, steel cap with nasal + ochre feather
  box(WSkin, [0.078, 0.078, 0.062], [0, -0.005, 1.062], null, 0, 'wyr_neck');
  shape(WSkin, [0.128, 0.13, 0.122], [0, -0.015, 1.115], null, null, 0.03, 'wyr_face');
  box(WSkin, [0.028, 0.032, 0.032], [0, -0.086, 1.108], null, 0, 'wyr_nose');
  for (const sx of [-1, 1]) {
    box(WLeather, [0.024, 0.014, 0.016], [sx * 0.036, -0.078, 1.13], null, 0, 'wyr_eye');
    box(WLeather, [0.042, 0.016, 0.013], [sx * 0.038, -0.079, 1.151], [0, -sx * 0.22, 0], 0, 'wyr_brow');
  }
  box(WLeather, [0.128, 0.052, 0.10], [0, 0.05, 1.105], null, 0, 'wyr_hair_back');
  box(WLeather, [0.078, 0.024, 0.022], [0, -0.086, 1.083], null, 0, 'wyr_moustache');
  shape(WLeather, [0.118, 0.062, 0.08], [0, -0.06, 1.05], null, dTaperBot(0.58, 0.72), 0, 'wyr_beard');
  shape(WSteel, [0.168, 0.172, 0.028], [0, -0.006, 1.148], null, dTaperTop(0.94, 0.95), 0, 'wyr_cap_brim');
  shape(WSteel, [0.148, 0.156, 0.078], [0, -0.008, 1.166], null, dTaperTop(0.66, 0.68), 0.022, 'wyr_cap');
  box(WSteel, [0.03, 0.03, 0.068], [0, -0.088, 1.128], null, 0, 'wyr_nasal');
  leafPlate(WOchre, [0.066, 0.0, 1.162], [0.132, 0.112, 1.118], [0, 0, 1], 0.05, 0.016, 'wyr_feather', 0.35);

  // ---------------- round shield: steel rim, ochre field, steel cross + boss ----------------
  const shR = [Math.PI / 2 - 0.04, 0, -0.08];
  const shC = [0.270, -0.215, 0.878];
  cone(WSteel, 8, 0.14, 0.128, 0.03, [shC[0], shC[1] + 0.012, shC[2]], shR, 'wyr_shield_rim');
  cone(WOchre, 8, 0.116, 0.108, 0.034, [shC[0], shC[1] - 0.007, shC[2]], shR, 'wyr_shield_field');
  box(WSteel, [0.024, 0.022, 0.232], [shC[0] - 0.002, shC[1] - 0.028, shC[2]], [-0.04, 0, -0.08], 0, 'wyr_shield_brace_v');
  box(WSteel, [0.232, 0.022, 0.024], [shC[0] - 0.006, shC[1] - 0.028, shC[2]], [-0.04, 0, -0.08], 0, 'wyr_shield_brace_h');
  ico(WSteel, [0.044, 0.032, 0.044], [shC[0], shC[1] - 0.038, shC[2]], null, 1, 'wyr_shield_boss');

  // ---------------- wood-shafted steel lance with ochre pennon ----------------
  const lButt = [-0.228, 0.15, 0.845];
  const lBase = [-0.168, -0.30, 1.08];
  const lTip = [-0.156, -0.40, 1.155];
  const lv = Vector(lBase).sub(Vector(lButt));
  const L = lv.length;
  const la = lv.div(L);
  const LP = (t) => [lButt[0] + la.x * L * t, lButt[1] + la.y * L * t, lButt[2] + la.z * L * t];
  limb(WLeather, 4, 0.021, 0.021, lButt, lBase, 'wyr_lance_shaft');
  limb(WSteel, 4, 0.052, 0.004, lBase, lTip, 'wyr_lance_head');
  limb(WSteel, 6, 0.04, 0.03, lerp3(lBase, lTip, -0.085), lerp3(lBase, lTip, 0.06), 'wyr_lance_guard');
  limb(WSteel, 4, 0.028, 0.006, lButt, [lButt[0] - la.x * 0.07, lButt[1] - la.y * 0.07, lButt[2] - la.z * 0.07], 'wyr_lance_butt');
  limb(WSteel, 6, 0.028, 0.028, LP(0.19), LP(0.225), 'wyr_lance_band1');
  limb(WOchre, 6, 0.027, 0.027, LP(0.64), LP(0.74), 'wyr_lance_wrap');
  // steel side lugs at the blade base (winged lance head)
  for (const sx of [-1, 1]) {
    limb(WSteel, 4, 0.022, 0.002, [lBase[0] + sx * 0.02, lBase[1] + 0.004, lBase[2] - 0.006],
      [lBase[0] + sx * 0.078, lBase[1] + 0.014, lBase[2] - 0.028], 'wyr_lance_lug');
  }
  // ochre pennon with leather under-stripe trailing back from the shaft
  const pa = LP(0.52);
  const pb = LP(0.70);
  plate(WOchre, [
    [pa[0], pa[1], pa[2]], [pb[0], pb[1], pb[2]],
    [pb[0] + 0.016, pb[1] + 0.088, pb[2] - 0.10], [pa[0] + 0.03, pa[1] + 0.062, pa[2] - 0.105],
  ], [0.014, 0, 0], 0, 'wyr_pennon');
  const pa2 = LP(0.54);
  const pb2 = LP(0.66);
  plate(WLeather, [
    [pa2[0] + 0.016, pa2[1], pa2[2]], [pb2[0] + 0.016, pb2[1], pb2[2]],
    [pb2[0] + 0.03, pb2[1] + 0.068, pb2[2] - 0.074], [pa2[0] + 0.042, pa2[1] + 0.052, pa2[2] - 0.08],
  ], [0.01, 0, 0], 0, 'wyr_pennon_stripe');
}

// ---------------------------------------------------------------------------
// QA stage
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 24;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 512;
  scene.render.resolution_y = 512;
  scene.render.resolution_percentage = 100;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGB';
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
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
    l.data.shape = 'DISK';
    l.rotation_euler = Vector(target).sub(Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return l;
  };
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 200, [1.0, 0.88, 0.74], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.55], 68, [0.68, 0.80, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.58], 160, [0.74, 0.85, 1.0], 1.6);
}

const SPECS = {
  paladin: { name: 'mini_paladin', zmin: 0.0, zmax: [1.10, 1.22], fp: 0.42 },
  wyvern_rider: { name: 'mini_wyvern_rider', zmin: [0.08, 0.14], zmax: [1.10, 1.22], fp: 0.42 },
};

const RELAX = VALIDATE_ONLY && !!P.breakdown;

function partBreakdown() {
  const by = {};
  for (const p of parts) {
    p.data.calc_loop_triangles();
    const t = p.data.loop_triangles.length;
    const base = p.name.replace(/\d+$/, '');
    by[base] = (by[base] || 0) + t;
    if (P.outliers) {
      let a = Infinity, b = -Infinity, c = Infinity, d = -Infinity;
      for (const v of p.data.vertices) {
        if (v.co.x < a) a = v.co.x; if (v.co.x > b) b = v.co.x;
        if (v.co.y < c) c = v.co.y; if (v.co.y > d) d = v.co.y;
      }
      if (a < -0.415 || b > 0.415 || c < -0.415 || d > 0.415) {
        by['OUT_' + p.name] = `x[${a.toFixed(3)},${b.toFixed(3)}] y[${c.toFixed(3)},${d.toFixed(3)}]`;
      }
    }
  }
  return Object.keys(by).sort((a, b) => (typeof by[b] === 'number' ? by[b] : 0) - (typeof by[a] === 'number' ? by[a] : 0)).map((k) => `${k}:${by[k]}`);
}

let lastBreakdown = null;

async function finalizeAndExport(key, name, doExport) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  lastBreakdown = partBreakdown();
  const spec = SPECS[key];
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
  if (!RELAX && tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (!RELAX && matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (!RELAX) {
    if (Array.isArray(spec.zmin)) {
      if (mn[2] < spec.zmin[0] || mn[2] > spec.zmin[1]) {
        throw new Error(`${name}: hover minZ ${mn[2].toFixed(4)} outside ${spec.zmin[0]}-${spec.zmin[1]}`);
      }
    } else if (Math.abs(mn[2] - spec.zmin) > 0.003) {
      throw new Error(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
    }
    if (mx[2] < spec.zmax[0] || mx[2] > spec.zmax[1]) {
      throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.zmax[0]}-${spec.zmax[1]}`);
    }
    const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
    if (fp > spec.fp) {
      throw new Error(`${name}: footprint ${fp.toFixed(4)} > ${spec.fp} (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
    }
  }
  const ext = mesh.vertices.length;
  if (!doExport) {
    return {
      ob, tris, verts: ext, materials: matList,
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
      export: { path: '(validation-only)', bytes: 0 },
    };
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob, tris, verts: ext, materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    export: {
      path: exp.path, bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
    },
  };
}

async function renderSheet(key, zmin, zmax) {
  const s = 1.02;
  const tz = 0.5 * (zmax + zmin) + 0.01;
  const views = [
    { label: 'Hero 3/4', location: [1.38 * s, -1.96 * s, tz + 0.82 * s], target: [0, 0, tz], lens: 58 },
    { label: 'Front', location: [0, -2.46 * s, tz + 0.18 * s], target: [0, 0, tz], lens: 58 },
    { label: 'Rear', location: [-1.18 * s, 2.28 * s, tz + 0.74 * s], target: [0, 0, tz], lens: 58 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.42 * s], target: [0, 0, tz * 0.94], lens: 58 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - iterate_class05 QA`,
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
  { key: 'paladin', name: 'mini_paladin', fn: buildPaladin },
  { key: 'wyvern_rider', name: 'mini_wyvern_rider', fn: buildWyvernRider },
];

await buildStage();

// Pass 1: validate every miniature first so all budget/bounds violations are
// reported together (the run rolls back if anything throws).
const specErrors = [];
const preStats = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  try {
    const st = await finalizeAndExport(b.key, b.name, false);
    preStats.push({ key: b.key, tris: st.tris, verts: st.verts, materials: st.materials, bounds: st.bounds, breakdown: lastBreakdown });
  } catch (e) {
    specErrors.push(String((e && e.message) || e));
  }
  cleanupMini();
}
if (specErrors.length) throw new Error(specErrors.join(' | '));
if (VALIDATE_ONLY) return { validate_only: true, minis: preStats };

// Pass 2: build, export GLB, render the 4-angle QA contact sheet.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name, true);
  const sheet = await renderSheet(b.key, stats.bounds.min[2], stats.bounds.max[2]);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return { minis: results };
