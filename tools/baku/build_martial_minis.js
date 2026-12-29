// Baku Psychoscript: builds 5 styled low-poly tabletop character miniatures
// for martial / cavalry / flier classes (single joined multi-material GLB each),
// then renders a 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-martial \
//     script --timeout_ms 360000 --root <repo> \
//     tools/baku/build_martial_minis.js
//
// Minis (all <= 2800 tris, <= 7 materials, single mesh, faces -Y):
//   mini_knight.glb        (infantry 0.96..1.08, boots Z=0)
//   mini_cavalier.glb      (mounted 1.10..1.22, hooves Z=0)
//   mini_brigand.glb       (infantry 0.96..1.08, boots Z=0)
//   mini_paladin.glb       (mounted 1.10..1.22, hooves Z=0)
//   mini_wyvern_rider.glb  (flier 1.10..1.22, hover minZ 0.08..0.14)

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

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
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers (baked into world space, identity object transforms)
// ---------------------------------------------------------------------------

let parts = [];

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

function place(ob, size, loc, rot) {
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([size[0], size[1], size[2], 1]));
  ob.data.transform(m);
  ob.data.update();
}

function register(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  parts.push(ob);
  return ob;
}

// Deformed unit cube stretched to `size`, rotated and positioned.
// `deform(co)` receives local coords in [-0.5, 0.5]^3 before scaling.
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

// Strut from p1 to p2: length along axis, thickness `d` (local Y), width `w` (local Z).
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

function cone(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  place(ob, [1, 1, 1], loc, rot);
  return register(ob, mat, name);
}

function cylBetween(mat, sides, r1, r2, p1, p2, name) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: len, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const axn = axis.div(len);
  const q = axn.to_track_quat('Z', 'Y').to_matrix().to_4x4();
  ob.data.transform(Matrix.Translation(mid).matmul(q));
  ob.data.update();
  return register(ob, mat, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  place(ob, radii, loc, rot);
  return register(ob, mat, name);
}

// Extruded polygon plate from arbitrary 3D polygon points `pts` + `offset` vector.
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
  const ob = D.objects.new(name || 'plate', me);
  C.scene.collection.objects.link(ob);
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

const V3 = (x, y, z) => [x, y, z];

// ===========================================================================
// 1. mini_knight — heavy-plate armored knight, tower shield + war lance
// ===========================================================================

function buildKnight() {
  const KSteel = makeMat('KSteel', '#5b6270', 0.36, 0.82);
  const KSteelLt = makeMat('KSteelLt', '#aeb7c4', 0.28, 0.88);
  const KCrimson = makeMat('KCrimson', '#9c1f2d', 0.66, 0.05);
  const KGold = makeMat('KGold', '#d9a43c', 0.32, 0.78);
  const KLeather = makeMat('KLeather', '#4a3426', 0.86, 0.0);
  const KDark = makeMat('KDark', '#15171c', 0.55, 0.45);
  const KIvory = makeMat('KIvory', '#e3dccb', 0.55, 0.05);

  // Legs + boots (feet at Z=0)
  for (const sx of [-1, 1]) {
    shape(KSteel, [0.155, 0.18, 0.22], [sx * 0.11, 0.0, 0.42], null, dTaperTop(1.05, 1.05), 0.032, 'k_thigh');
    ico(KSteelLt, [0.085, 0.078, 0.072], [sx * 0.11, -0.072, 0.315], null, 1, 'k_knee');
    shape(KSteelLt, [0.13, 0.145, 0.23], [sx * 0.11, -0.005, 0.205], null, dTaperBot(0.86, 0.86), 0.028, 'k_greave');
    shape(KSteel, [0.145, 0.225, 0.10], [sx * 0.11, -0.032, 0.05], null, null, 0.026, 'k_boot');
    box(KSteelLt, [0.115, 0.05, 0.055], [sx * 0.11, -0.132, 0.048], null, 0.014, 'k_toecap');
  }

  // Waist / fauld / tabard
  shape(KSteel, [0.34, 0.26, 0.13], [0, 0, 0.565], null, dTaperBot(1.16, 1.10), 0.03, 'k_fauld');
  box(KLeather, [0.335, 0.255, 0.055], [0, 0, 0.642], null, 0.016, 'k_belt');
  box(KGold, [0.065, 0.03, 0.06], [0, -0.132, 0.642], null, 0.01, 'k_buckle');

  shape(KCrimson, [0.21, 0.03, 0.27], [0, -0.14, 0.475], null, dTaperTop(0.95, 1), 0.008, 'k_tabard_f');
  box(KGold, [0.20, 0.034, 0.035], [0, -0.14, 0.355], null, 0.006, 'k_tabard_trim');
  box(KGold, [0.055, 0.03, 0.055], [0, -0.157, 0.50], [0, Math.PI / 4, 0], 0, 'k_tabard_emblem');
  shape(KCrimson, [0.24, 0.03, 0.30], [0, 0.14, 0.46], null, dTaperTop(0.92, 1), 0.008, 'k_tabard_b');
  box(KGold, [0.225, 0.034, 0.03], [0, 0.14, 0.325], null, 0, 'k_tabard_btrim');

  // Breastplate
  shape(KSteel, [0.40, 0.27, 0.27], [0, 0, 0.745], null, (c) => {
    if (c.z < 0) { c.x *= 0.80; c.y *= 0.86; }
    if (c.z > 0) { c.x *= 1.04; }
  }, 0.045, 'k_breastplate');
  shape(KSteelLt, [0.26, 0.05, 0.15], [0, -0.135, 0.80], [0.12, 0, 0], dTaperBot(0.7, 1), 0.022, 'k_chestridge');
  box(KGold, [0.05, 0.03, 0.05], [0, -0.172, 0.755], [0, Math.PI / 4, 0], 0, 'k_chest_emblem');
  cone(KSteelLt, 8, 0.115, 0.10, 0.07, [0, 0, 0.905], null, 'k_gorget');
  cone(KGold, 8, 0.122, 0.122, 0.02, [0, 0, 0.876], null, 'k_gorget_ring');

  // Oversized layered pauldrons
  for (const sx of [-1, 1]) {
    shape(KSteel, [0.23, 0.26, 0.15], [sx * 0.255, 0, 0.855], [0, sx * 0.15, 0], dTaperBot(0.82, 0.88), 0.045, 'k_pauldron');
    shape(KSteelLt, [0.20, 0.25, 0.09], [sx * 0.295, 0, 0.785], [0, sx * 0.35, 0], dTaperBot(0.85, 0.9), 0.03, 'k_pauldron_lame');
    box(KGold, [0.035, 0.03, 0.035], [sx * 0.27, -0.128, 0.845], [0, sx * 0.15, 0], 0, 'k_pauldron_stud');
  }

  // Left arm (+X) + tower shield
  strut(KSteel, [0.25, 0, 0.79], [0.305, -0.04, 0.68], 0.115, 0.12, 0.028, 'k_uparm_l');
  ico(KSteelLt, [0.062, 0.062, 0.062], [0.305, -0.04, 0.68], null, 1, 'k_elbow_l');
  strut(KSteelLt, [0.305, -0.04, 0.68], [0.30, -0.16, 0.70], 0.105, 0.11, 0.026, 'k_vambrace_l');

  const sLoc = [0.275, -0.185, 0.65];
  const sRot = [-0.06, 0, -0.10];
  const sOuter = [
    [-0.06, 0, -0.27], [0.06, 0, -0.27], [0.135, 0, -0.14], [0.145, 0, 0.12],
    [0.13, 0, 0.25], [-0.13, 0, 0.25], [-0.145, 0, 0.12], [-0.135, 0, -0.14],
  ];
  const shOuter = plate(KSteelLt, sOuter, [0, 0.05, 0], 0, 'k_shield_body');
  place(shOuter, [1, 1, 1], sLoc, sRot);
  const sFace = sOuter.map((p) => [p[0] * 0.80, -0.012, p[2] * 0.80]);
  const shFace = plate(KCrimson, sFace, [0, 0.02, 0], 0, 'k_shield_face');
  place(shFace, [1, 1, 1], sLoc, sRot);
  box(KGold, [0.045, 0.022, 0.36], [0.275, -0.213, 0.65], sRot, 0, 'k_shield_cross_v');
  box(KGold, [0.165, 0.022, 0.045], [0.275, -0.213, 0.695], sRot, 0, 'k_shield_cross_h');
  ico(KGold, [0.036, 0.02, 0.036], [0.275, -0.228, 0.695], sRot, 1, 'k_shield_boss');

  // Right arm (-X) + war lance
  strut(KSteel, [-0.25, 0, 0.79], [-0.315, -0.05, 0.70], 0.115, 0.12, 0.028, 'k_uparm_r');
  ico(KSteelLt, [0.062, 0.062, 0.062], [-0.315, -0.05, 0.70], null, 1, 'k_elbow_r');
  const handR = [-0.245, -0.20, 0.772];
  strut(KSteelLt, [-0.315, -0.05, 0.70], handR, 0.105, 0.11, 0.026, 'k_vambrace_r');
  box(KSteelLt, [0.09, 0.09, 0.09], [-0.245, -0.212, 0.772], null, 0.022, 'k_hand_r');

  const lButt = [-0.31, 0.12, 0.44];
  const lBase = [-0.211, -0.366, 0.944];
  const lTip = [-0.197, -0.435, 1.015];
  cylBetween(KSteel, 6, 0.018, 0.018, lButt, lBase, 'k_lance_shaft');
  cylBetween(KSteelLt, 6, 0.046, 0.004, lBase, lTip, 'k_lance_tip');
  const lv = Vector(lBase).sub(Vector(lButt));
  const lAxis = lv.div(lv.length);
  const gA = Vector(lButt).add(lAxis.mul(0.40));
  const gB = gA.add(lAxis.mul(0.028));
  cylBetween(KGold, 8, 0.04, 0.04, [gA.x, gA.y, gA.z], [gB.x, gB.y, gB.z], 'k_lance_guard');
  const pA = Vector(lButt).add(lAxis.mul(0.50));
  const pB = Vector(lButt).add(lAxis.mul(0.55));
  cylBetween(KDark, 6, 0.021, 0.021, [pA.x, pA.y, pA.z], [pB.x, pB.y, pB.z], 'k_lance_grip');
  const fA = Vector(lButt).add(lAxis.mul(0.56));
  const fB = Vector(lButt).add(lAxis.mul(0.64));
  plate(KCrimson, [
    [fA.x, fA.y, fA.z], [fB.x, fB.y, fB.z],
    [fB.x - 0.045, fB.y + 0.055, fB.z - 0.05], [fA.x + 0.02, fA.y + 0.085, fA.z - 0.015],
  ], [0.012, 0, 0], 0, 'k_lance_pennon');

  // Greathelm + visor + sweeping crest plume
  shape(KSteel, [0.205, 0.225, 0.16], [0, -0.015, 0.945], null, (c) => {
    if (c.z > 0) { c.x *= 0.92; c.y *= 0.94; }
  }, 0.04, 'k_helm');
  box(KSteelLt, [0.035, 0.19, 0.028], [0, -0.015, 1.022], null, 0.008, 'k_helm_ridge');
  box(KDark, [0.17, 0.02, 0.03], [0, -0.128, 0.962], null, 0, 'k_visor_slit');
  box(KSteelLt, [0.026, 0.022, 0.15], [0, -0.133, 0.95], null, 0.006, 'k_visor_bar');
  for (const sx of [-1, 1]) {
    box(KDark, [0.02, 0.015, 0.018], [sx * 0.05, -0.126, 0.9], null, 0, 'k_breath');
  }

  shape(KCrimson, [0.055, 0.12, 0.09], [0, -0.05, 1.0], [-0.35, 0, 0], null, 0.018, 'k_plume1');
  shape(KCrimson, [0.06, 0.14, 0.10], [0, 0.055, 0.985], [-0.75, 0, 0], null, 0.018, 'k_plume2');
  shape(KCrimson, [0.05, 0.14, 0.085], [0, 0.145, 0.945], [-1.15, 0, 0], null, 0.016, 'k_plume3');
  shape(KIvory, [0.042, 0.10, 0.06], [0, 0.21, 0.885], [-1.42, 0, 0], null, 0.012, 'k_plume_tail');
}

// ===========================================================================
// 2. mini_cavalier — mounted cavalry lancer (chestnut bay warhorse)
// ===========================================================================

function buildCavalier() {
  const CHorse = makeMat('CHorse', '#7a4a2b', 0.62, 0.05);
  const CDark = makeMat('CDark', '#3a2619', 0.80, 0.05);
  const CSteel = makeMat('CSteel', '#6a7380', 0.35, 0.82);
  const CSteelLt = makeMat('CSteelLt', '#b6bfcc', 0.28, 0.88);
  const CCrimson = makeMat('CCrimson', '#9a1f2b', 0.66, 0.05);
  const CNavy = makeMat('CNavy', '#1f2f57', 0.68, 0.05);
  const CSkin = makeMat('CSkin', '#b97e5a', 0.70, 0.0);

  // Horse body
  ico(CHorse, [0.135, 0.265, 0.15], [0, 0.02, 0.60], null, 2, 'c_barrel');
  shape(CHorse, [0.225, 0.16, 0.23], [0, -0.195, 0.60], null, null, 0.04, 'c_chest');
  shape(CHorse, [0.245, 0.20, 0.25], [0, 0.235, 0.61], null, dTaperTop(0.92, 0.9), 0.05, 'c_rump');
  strut(CHorse, [0, -0.21, 0.68], [0, -0.31, 0.90], 0.19, 0.155, 0.035, 'c_neck', [0, 1, 0]);
  strut(CHorse, [0, -0.315, 0.90], [0, -0.390, 0.792], 0.13, 0.115, 0.03, 'c_head', [0, 0, 1]);
  // muzzle + ears + eyes
  shape(CDark, [0.095, 0.06, 0.075], [0, -0.384, 0.80], [0.9, 0, 0], null, 0, 'c_muzzle');
  for (const sx of [-1, 1]) {
    cone(CHorse, 4, 0.032, 0.004, 0.085, [sx * 0.052, -0.275, 0.94], [-0.25, 0, sx * 0.22], 'c_ear');
    box(CDark, [0.018, 0.025, 0.022], [sx * 0.06, -0.362, 0.882], null, 0, 'c_eye');
  }
  // Mane (dark)
  shape(CDark, [0.06, 0.10, 0.13], [0, -0.225, 0.935], [0.45, 0, 0], null, 0.02, 'c_mane1');
  shape(CDark, [0.065, 0.11, 0.13], [0, -0.17, 0.85], [0.45, 0, 0], null, 0.02, 'c_mane2');
  shape(CDark, [0.065, 0.10, 0.11], [0, -0.115, 0.765], [0.6, 0, 0], null, 0, 'c_mane3');
  shape(CDark, [0.06, 0.08, 0.06], [0, -0.30, 0.945], [0.85, 0, 0], null, 0, 'c_forelock');

  // Flowing tail
  strut(CDark, [0, 0.31, 0.73], [0, 0.365, 0.61], 0.10, 0.075, 0.02, 'c_tail1', [0, 1, 0]);
  strut(CDark, [0, 0.365, 0.61], [0, 0.385, 0.49], 0.105, 0.07, 0.02, 'c_tail2', [0, 1, 0]);
  strut(CDark, [0, 0.385, 0.49], [0, 0.365, 0.38], 0.08, 0.06, 0.018, 'c_tail3', [0, 1, 0]);

  // Four planted legs + hooves
  for (const sx of [-1, 1]) {
    // front
    strut(CHorse, [sx * 0.10, -0.17, 0.56], [sx * 0.10, -0.20, 0.37], 0.116, 0.098, 0.025, 'c_fleg_up', [0, 1, 0]);
    ico(CHorse, [0.062, 0.062, 0.056], [sx * 0.10, -0.20, 0.36], null, 1, 'c_fknee');
    strut(CHorse, [sx * 0.10, -0.20, 0.35], [sx * 0.10, -0.195, 0.095], 0.084, 0.072, 0.015, 'c_fleg_lo', [0, 1, 0]);
    shape(CDark, [0.115, 0.13, 0.10], [sx * 0.10, -0.205, 0.05], null, null, 0, 'c_fhoof');
    // hind
    strut(CHorse, [sx * 0.105, 0.22, 0.565], [sx * 0.11, 0.262, 0.37], 0.15, 0.108, 0.028, 'c_hleg_up', [0, 1, 0]);
    ico(CHorse, [0.065, 0.065, 0.058], [sx * 0.11, 0.262, 0.36], null, 1, 'c_hknee');
    strut(CHorse, [sx * 0.11, 0.255, 0.35], [sx * 0.11, 0.245, 0.095], 0.084, 0.072, 0.015, 'c_hleg_lo', [0, 1, 0]);
    shape(CDark, [0.115, 0.13, 0.10], [sx * 0.11, 0.235, 0.05], null, null, 0, 'c_hhoof');
  }

  // Steel peytral + chamfron barding
  shape(CSteel, [0.25, 0.075, 0.20], [0, -0.268, 0.615], null, dTaperBot(0.86, 1), 0.028, 'c_peytral');
  box(CSteelLt, [0.22, 0.03, 0.035], [0, -0.305, 0.685], null, 0, 'c_peytral_trim');
  shape(CSteel, [0.135, 0.145, 0.045], [0, -0.342, 0.925], [0.72, 0, 0], null, 0.014, 'c_chamfron');
  box(CSteelLt, [0.135, 0.035, 0.105], [0, -0.384, 0.825], [0.9, 0, 0], 0, 'c_noseband');

  // Saddle + navy skirts with crimson trim
  shape(CNavy, [0.30, 0.28, 0.035], [0, 0.01, 0.765], null, null, 0, 'c_saddlepad');
  for (const sx of [-1, 1]) {
    shape(CNavy, [0.028, 0.26, 0.21], [sx * 0.148, 0.01, 0.665], null, (c) => { if (c.z < 0) c.y *= 0.85; }, 0.010, 'c_skirt');
    box(CCrimson, [0.032, 0.22, 0.03], [sx * 0.15, 0.01, 0.567], null, 0, 'c_skirt_trim');
  }
  shape(CDark, [0.235, 0.23, 0.075], [0, 0.01, 0.805], null, dTaperBot(0.95, 0.9), 0.022, 'c_saddle');
  box(CDark, [0.10, 0.05, 0.09], [0, -0.105, 0.855], [0.25, 0, 0], 0, 'c_pommel');
  box(CDark, [0.12, 0.05, 0.10], [0, 0.125, 0.86], [-0.3, 0, 0], 0, 'c_cantle');
  // stirrups straps
  for (const sx of [-1, 1]) {
    box(CDark, [0.02, 0.028, 0.15], [sx * 0.168, 0.03, 0.70], null, 0, 'c_stirrup_strap');
  }

  // Rider
  shape(CSteel, [0.215, 0.17, 0.13], [0, 0.01, 0.875], null, null, 0.03, 'c_pelvis');
  for (const sx of [-1, 1]) {
    strut(CSteel, [sx * 0.105, 0.01, 0.875], [sx * 0.205, -0.055, 0.795], 0.10, 0.105, 0.024, 'c_thigh');
    strut(CSteel, [sx * 0.205, -0.055, 0.795], [sx * 0.22, -0.02, 0.62], 0.085, 0.09, 0.02, 'c_shin');
    shape(CDark, [0.085, 0.14, 0.085], [sx * 0.22, -0.045, 0.585], null, null, 0, 'c_boot');
  }
  shape(CSteel, [0.285, 0.215, 0.25], [0, 0.005, 0.955], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.88; }
  }, 0.038, 'c_breastplate');
  shape(CCrimson, [0.12, 0.025, 0.22], [0, -0.112, 0.925], [0.05, 0, 0], dTaperBot(1.15, 1), 0.006, 'c_surcoat');
  box(CSteelLt, [0.19, 0.03, 0.04], [0, -0.108, 1.035], [0.12, 0, 0], 0, 'c_chest_trim');
  for (const sx of [-1, 1]) {
    shape(CSteel, [0.145, 0.175, 0.115], [sx * 0.185, 0, 1.065], [0, sx * 0.22, 0], dTaperBot(0.85, 0.88), 0.032, 'c_pauldron');
  }
  cone(CSteelLt, 8, 0.09, 0.08, 0.055, [0, 0.005, 1.09], null, 'c_gorget');

  // Arms
  const handR = [-0.175, -0.185, 1.02];
  strut(CSteel, [-0.185, 0.005, 1.045], [-0.225, -0.06, 0.955], 0.09, 0.095, 0.02, 'c_uparm_r');
  ico(CSteelLt, [0.044, 0.044, 0.044], [-0.225, -0.06, 0.955], null, 1, 'c_elbow_r');
  strut(CSteelLt, [-0.225, -0.06, 0.955], handR, 0.08, 0.085, 0.018, 'c_vambrace_r');
  box(CDark, [0.075, 0.08, 0.075], [-0.175, -0.195, 1.02], null, 0.018, 'c_hand_r');

  const handL = [0.125, -0.19, 0.985];
  strut(CSteel, [0.185, 0.005, 1.045], [0.22, -0.07, 0.96], 0.09, 0.095, 0.02, 'c_uparm_l');
  ico(CSteelLt, [0.044, 0.044, 0.044], [0.22, -0.07, 0.96], null, 1, 'c_elbow_l');
  strut(CSteelLt, [0.22, -0.07, 0.96], handL, 0.08, 0.085, 0.018, 'c_vambrace_l');
  box(CDark, [0.075, 0.08, 0.075], [0.125, -0.20, 0.985], null, 0.018, 'c_hand_l');
  strut(CDark, [0.13, -0.20, 0.982], [0.0, -0.355, 0.855], 0.018, 0.018, 0, 'c_rein', [0, 0, 1]);

  // Head / open helm + face
  shape(CSkin, [0.12, 0.125, 0.115], [0, -0.005, 1.115], null, null, 0.032, 'c_face');
  shape(CSteel, [0.148, 0.158, 0.08], [0, 0.005, 1.152], null, dTaperTop(0.78, 0.82), 0.026, 'c_helm');
  for (const sx of [-1, 1]) {
    box(CSteel, [0.028, 0.10, 0.08], [sx * 0.068, -0.015, 1.112], null, 0, 'c_cheek');
    box(CDark, [0.018, 0.016, 0.018], [sx * 0.03, -0.069, 1.13], null, 0, 'c_eye');
  }
  box(CSteel, [0.025, 0.03, 0.08], [0, -0.072, 1.13], null, 0, 'c_nasal');

  // Swept crimson plume
  shape(CCrimson, [0.05, 0.13, 0.06], [0, 0.06, 1.145], [-0.75, 0, 0], null, 0.015, 'c_plume1');
  shape(CCrimson, [0.05, 0.13, 0.06], [0, 0.135, 1.10], [-1.0, 0, 0], null, 0.015, 'c_plume2');
  shape(CCrimson, [0.045, 0.10, 0.05], [0, 0.19, 1.045], [-1.2, 0, 0], null, 0, 'c_plume3');

  // Cloak: crimson mantle + navy swept back cloak
  shape(CCrimson, [0.34, 0.10, 0.13], [0, 0.085, 1.06], [0.25, 0, 0], null, 0.025, 'c_mantle');
  shape(CNavy, [0.32, 0.06, 0.22], [0, 0.165, 0.985], [0.35, 0, 0], null, 0.016, 'c_cloak1');
  shape(CNavy, [0.35, 0.055, 0.22], [0, 0.25, 0.84], [0.62, 0, 0], null, 0.014, 'c_cloak2');
  shape(CNavy, [0.30, 0.05, 0.16], [0, 0.31, 0.72], [0.45, 0, 0], null, 0.012, 'c_cloak3');

  // Long couched war lance
  const lButt = [-0.21, 0.14, 0.85];
  const lBase = [-0.16, -0.33, 1.095];
  const lTip = [-0.15, -0.427, 1.146];
  cylBetween(CSteel, 6, 0.016, 0.016, lButt, lBase, 'c_lance_shaft');
  cylBetween(CSteelLt, 6, 0.04, 0.004, lBase, lTip, 'c_lance_tip');
  const lv = Vector(lBase).sub(Vector(lButt));
  const la = lv.div(lv.length);
  const lh = Vector(lButt).add(la.mul(0.365));
  cylBetween(CSteelLt, 8, 0.036, 0.036,
    [lh.x - la.x * 0.016, lh.y - la.y * 0.016, lh.z - la.z * 0.016],
    [lh.x + la.x * 0.016, lh.y + la.y * 0.016, lh.z + la.z * 0.016], 'c_lance_guard');
  const pf1 = Vector(lButt).add(la.mul(0.43));
  const pf2 = Vector(lButt).add(la.mul(0.49));
  plate(CCrimson, [
    [pf1.x, pf1.y, pf1.z], [pf2.x, pf2.y, pf2.z],
    [pf2.x + 0.035, pf2.y + 0.07, pf2.z + 0.02], [pf1.x + 0.02, pf1.y + 0.06, pf1.z - 0.03],
  ], [0.012, 0, 0], 0, 'c_lance_pennon');
}

// ===========================================================================
// 3. mini_brigand — rugged raider axe brigand
// ===========================================================================

function buildBrigand() {
  const BSkin = makeMat('BSkin', '#b87a55', 0.70, 0.0);
  const BFur = makeMat('BFur', '#3a2f29', 0.95, 0.0);
  const BLeather = makeMat('BLeather', '#7a4c2a', 0.84, 0.0);
  const BDark = makeMat('BDark', '#34241a', 0.88, 0.0);
  const BSteel = makeMat('BSteel', '#9aa2ad', 0.34, 0.85);
  const BIron = makeMat('BIron', '#454a52', 0.45, 0.80);
  const BRed = makeMat('BRed', '#8f2a28', 0.72, 0.0);

  // Heavy boots + trousers
  for (const sx of [-1, 1]) {
    shape(BDark, [0.165, 0.25, 0.125], [sx * 0.125, -0.03, 0.0625], null, null, 0.028, 'b_boot');
    shape(BLeather, [0.175, 0.185, 0.075], [sx * 0.125, -0.005, 0.155], null, null, 0.02, 'b_boot_cuff');
    shape(BLeather, [0.155, 0.175, 0.25], [sx * 0.125, 0.0, 0.285], null, dTaperTop(1.08, 1.05), 0.03, 'b_leg');
    box(BDark, [0.13, 0.14, 0.04], [sx * 0.125, -0.015, 0.245], null, 0.01, 'b_knee_wrap');
  }

  // Hips / belt / sash / pouch
  shape(BLeather, [0.35, 0.24, 0.11], [0, 0, 0.44], null, dTaperBot(0.95, 0.95), 0.028, 'b_hips');
  box(BDark, [0.37, 0.255, 0.065], [0, 0, 0.475], null, 0.018, 'b_belt');
  box(BSteel, [0.075, 0.035, 0.07], [0, -0.132, 0.475], null, 0.012, 'b_buckle');
  shape(BRed, [0.16, 0.04, 0.19], [0.075, -0.125, 0.36], [0.05, 0, 0.15], null, 0.012, 'b_sash');
  shape(BDark, [0.10, 0.08, 0.11], [-0.16, -0.09, 0.42], [0, 0, 0.3], null, 0.02, 'b_pouch');

  // Broad muscular torso
  shape(BSkin, [0.47, 0.27, 0.35], [0, 0, 0.655], null, (c) => {
    if (c.z < 0) { c.x *= 0.66; c.y *= 0.82; } else { c.x *= 1.04; c.y *= 0.98; }
  }, 0.05, 'b_torso');
  // leather chest harness
  strut(BDark, [0.16, -0.136, 0.79], [-0.13, -0.118, 0.53], 0.065, 0.03, 0, 'b_strap', [0, 0, 1]);

  // Dark fur mantle (5 clumps)
  ico(BFur, [0.27, 0.115, 0.095], [0, 0.085, 0.845], null, 1, 'b_fur_back');
  ico(BFur, [0.155, 0.16, 0.105], [0.215, 0.01, 0.845], null, 1, 'b_fur_l');
  ico(BFur, [0.155, 0.16, 0.105], [-0.215, 0.01, 0.845], null, 1, 'b_fur_r');
  ico(BFur, [0.12, 0.075, 0.08], [0.135, -0.10, 0.82], null, 1, 'b_fur_fl');
  ico(BFur, [0.12, 0.075, 0.08], [-0.135, -0.10, 0.82], null, 1, 'b_fur_fr');

  // Spiked riveted leather pauldron (left, +X)
  shape(BLeather, [0.21, 0.25, 0.11], [0.295, 0.01, 0.865], [0, 0.28, 0], dTaperBot(0.85, 0.9), 0.035, 'b_pauldron1');
  shape(BDark, [0.17, 0.22, 0.085], [0.315, 0.01, 0.785], [0, 0.45, 0], dTaperBot(0.85, 0.85), 0.028, 'b_pauldron2');
  for (const dy of [-0.075, 0.01, 0.09]) {
    cone(BSteel, 4, 0.028, 0.002, 0.115, [0.33, dy, 0.905], [0, 0.55, 0], 'b_spike');
    box(BIron, [0.024, 0.024, 0.024], [0.345, dy, 0.838], [0, 0.28, 0], 0, 'b_rivet');
  }

  // Head + face + beard
  shape(BSkin, [0.155, 0.155, 0.165], [0, -0.025, 0.93], null, null, 0.04, 'b_head');
  shape(BLeather, [0.125, 0.055, 0.085], [0, -0.102, 0.875], [0.1, 0, 0], null, 0.02, 'b_beard');
  box(BDark, [0.125, 0.025, 0.028], [0, -0.10, 0.955], null, 0, 'b_brow');
  box(BSkin, [0.035, 0.035, 0.05], [0, -0.115, 0.93], null, 0.01, 'b_nose');

  // Banded iron cap helm
  cone(BIron, 8, 0.134, 0.128, 0.055, [0, -0.025, 0.985], null, 'b_helm_band');
  ico(BIron, [0.123, 0.133, 0.065], [0, -0.025, 1.005], null, 1, 'b_helm_dome');
  for (const sx of [-1, 1]) {
    box(BSteel, [0.022, 0.022, 0.022], [sx * 0.077, -0.136, 0.985], null, 0, 'b_helm_rivet');
  }

  // Axe haft/head geometry: diagonal across front, head offset to rider's left
  const H = [0.275, -0.185, 0.78];
  const u = [0.90, 0, 0.436];     // haft direction (up-right)
  const p = [-0.436, 0, 0.90];    // blade axis (up-left)
  const haftBot = [H[0] - u[0] * 0.55, H[1], H[2] - u[2] * 0.55];
  const haftTop = [H[0] + u[0] * 0.08, H[1], H[2] + u[2] * 0.08];
  cylBetween(BLeather, 6, 0.026, 0.026, haftBot, haftTop, 'b_haft');
  const capA = [haftBot[0], haftBot[1], haftBot[2]];
  const capB = [haftBot[0] + u[0] * 0.05, haftBot[1], haftBot[2] + u[2] * 0.05];
  cylBetween(BIron, 6, 0.034, 0.034, capA, capB, 'b_haft_cap');
  // Socket block aligned with haft
  const theta = Math.atan2(u[2], u[0]);
  shape(BIron, [0.16, 0.082, 0.115], H, [0, -theta, 0], null, 0.022, 'b_axe_socket');

  const bladePts = (sa, sb) => {
    const raw = [
      [0.045, -0.058], [0.23, -0.13], [0.26, -0.075], [0.212, -0.005],
      [0.26, 0.065], [0.23, 0.13], [0.045, 0.058],
    ];
    const y0 = H[1] - 0.024;
    return raw.map(([a, b]) => [
      H[0] + p[0] * a * sa + u[0] * b * sb,
      y0,
      H[2] + p[2] * a * sa + u[2] * b * sb,
    ]);
  };
  plate(BSteel, bladePts(0.82, 0.82), [0, 0.048, 0], 0, 'b_blade_up');
  plate(BSteel, bladePts(-0.72, 0.72), [0, 0.048, 0], 0, 'b_blade_dn');

  // Arms (two-handed grip on haft)
  // Right arm (-X) grips low at H - u*0.34
  const gripR = [H[0] - u[0] * 0.34, -0.218, H[2] - u[2] * 0.34];
  const shR = [-0.255, 0.0, 0.80];
  const elR = [-0.30, -0.125, 0.68];
  strut(BSkin, shR, elR, 0.14, 0.135, 0.035, 'b_uparm_r', [0, 0, 1]);
  ico(BSkin, [0.072, 0.07, 0.072], [0.5 * (shR[0] + elR[0]), 0.5 * (shR[1] + elR[1]), 0.5 * (shR[2] + elR[2])], null, 1, 'b_bicep_r');
  strut(BSkin, elR, gripR, 0.12, 0.115, 0.03, 'b_forearm_r', [0, 0, 1]);
  strut(BDark, [0.72 * elR[0] + 0.28 * gripR[0], 0.72 * elR[1] + 0.28 * gripR[1], 0.72 * elR[2] + 0.28 * gripR[2]], gripR, 0.13, 0.125, 0.025, 'b_bracer_r', [0, 0, 1]);
  ico(BSkin, [0.06, 0.062, 0.06], gripR, null, 1, 'b_hand_r');

  // Left arm (+X) grips high at H - u*0.15
  const gripL = [H[0] - u[0] * 0.15, -0.218, H[2] - u[2] * 0.15];
  const shL = [0.255, 0.0, 0.80];
  const elL = [0.32, -0.13, 0.72];
  strut(BSkin, shL, elL, 0.14, 0.135, 0.035, 'b_uparm_l', [0, 0, 1]);
  ico(BSkin, [0.072, 0.07, 0.072], [0.5 * (shL[0] + elL[0]), 0.5 * (shL[1] + elL[1]), 0.5 * (shL[2] + elL[2])], null, 1, 'b_bicep_l');
  strut(BSkin, elL, gripL, 0.12, 0.115, 0.03, 'b_forearm_l', [0, 0, 1]);
  strut(BDark, [0.72 * elL[0] + 0.28 * gripL[0], 0.72 * elL[1] + 0.28 * gripL[1], 0.72 * elL[2] + 0.28 * gripL[2]], gripL, 0.13, 0.125, 0.025, 'b_bracer_l', [0, 0, 1]);
  ico(BSkin, [0.06, 0.062, 0.06], gripL, null, 1, 'b_hand_l');
}

// ===========================================================================
// 4. mini_paladin — gilded mounted paladin on white-silver destrier
// ===========================================================================

function buildPaladin() {
  const PSilver = makeMat('PSilver', '#c6cbd4', 0.26, 0.90);
  const PGold = makeMat('PGold', '#e2b348', 0.30, 0.82);
  const PBlue = makeMat('PBlue', '#23418f', 0.66, 0.05);
  const PHorse = makeMat('PHorse', '#cfcdc6', 0.52, 0.10);
  const PDark = makeMat('PDark', '#5a606b', 0.50, 0.40);
  const PLeather = makeMat('PLeather', '#4e3625', 0.84, 0.0);
  const PSkin = makeMat('PSkin', '#c48a66', 0.68, 0.0);

  // Destrier body
  ico(PHorse, [0.14, 0.265, 0.155], [0, 0.02, 0.60], null, 2, 'p_barrel');
  shape(PHorse, [0.23, 0.16, 0.24], [0, -0.195, 0.60], null, null, 0.04, 'p_chest');
  shape(PHorse, [0.25, 0.20, 0.255], [0, 0.235, 0.61], null, dTaperTop(0.92, 0.9), 0.05, 'p_rump');
  strut(PHorse, [0, -0.21, 0.68], [0, -0.31, 0.905], 0.19, 0.155, 0.035, 'p_neck', [0, 1, 0]);
  strut(PHorse, [0, -0.315, 0.905], [0, -0.390, 0.795], 0.13, 0.115, 0.03, 'p_head', [0, 0, 1]);
  shape(PDark, [0.095, 0.06, 0.075], [0, -0.384, 0.805], [0.9, 0, 0], null, 0, 'p_muzzle');
  for (const sx of [-1, 1]) {
    cone(PHorse, 4, 0.032, 0.004, 0.085, [sx * 0.052, -0.275, 0.945], [-0.25, 0, sx * 0.22], 'p_ear');
    box(PDark, [0.018, 0.025, 0.022], [sx * 0.06, -0.364, 0.887], null, 0, 'p_eye');
  }
  // Silver-white mane
  shape(PSilver, [0.06, 0.10, 0.13], [0, -0.225, 0.94], [0.45, 0, 0], null, 0.02, 'p_mane1');
  shape(PSilver, [0.065, 0.11, 0.13], [0, -0.17, 0.855], [0.45, 0, 0], null, 0, 'p_mane2');
  shape(PSilver, [0.065, 0.10, 0.11], [0, -0.115, 0.77], [0.6, 0, 0], null, 0, 'p_mane3');
  shape(PSilver, [0.06, 0.08, 0.06], [0, -0.30, 0.95], [0.85, 0, 0], null, 0, 'p_forelock');

  // Flowing silver tail
  strut(PSilver, [0, 0.31, 0.73], [0, 0.36, 0.61], 0.10, 0.075, 0, 'p_tail1', [0, 1, 0]);
  strut(PSilver, [0, 0.36, 0.61], [0, 0.38, 0.49], 0.105, 0.07, 0, 'p_tail2', [0, 1, 0]);
  strut(PSilver, [0, 0.38, 0.49], [0, 0.36, 0.38], 0.08, 0.06, 0, 'p_tail3', [0, 1, 0]);

  // Four planted legs + dark hooves
  for (const sx of [-1, 1]) {
    strut(PHorse, [sx * 0.105, -0.17, 0.56], [sx * 0.105, -0.20, 0.37], 0.118, 0.098, 0.025, 'p_fleg_up', [0, 1, 0]);
    ico(PHorse, [0.063, 0.063, 0.057], [sx * 0.105, -0.20, 0.36], null, 1, 'p_fknee');
    strut(PHorse, [sx * 0.105, -0.20, 0.35], [sx * 0.105, -0.195, 0.095], 0.086, 0.073, 0, 'p_fleg_lo', [0, 1, 0]);
    shape(PDark, [0.118, 0.132, 0.10], [sx * 0.105, -0.205, 0.05], null, null, 0, 'p_fhoof');
    strut(PHorse, [sx * 0.11, 0.22, 0.565], [sx * 0.115, 0.262, 0.37], 0.15, 0.108, 0.028, 'p_hleg_up', [0, 1, 0]);
    ico(PHorse, [0.065, 0.065, 0.058], [sx * 0.115, 0.262, 0.36], null, 1, 'p_hknee');
    strut(PHorse, [sx * 0.115, 0.255, 0.35], [sx * 0.115, 0.245, 0.095], 0.086, 0.073, 0, 'p_hleg_lo', [0, 1, 0]);
    shape(PDark, [0.118, 0.132, 0.10], [sx * 0.115, 0.235, 0.05], null, null, 0, 'p_hhoof');
  }

  // Royal-blue & gold caparison barding
  for (const sx of [-1, 1]) {
    shape(PBlue, [0.03, 0.33, 0.27], [sx * 0.15, 0.015, 0.615], null, (c) => { if (c.z < 0) c.y *= 0.88; }, 0.010, 'p_skirt');
    box(PGold, [0.036, 0.295, 0.032], [sx * 0.151, 0.015, 0.50], null, 0, 'p_skirt_trim');
    box(PGold, [0.032, 0.075, 0.075], [sx * 0.168, 0.02, 0.63], [Math.PI / 4, 0, 0], 0, 'p_skirt_emblem');
  }
  shape(PBlue, [0.26, 0.034, 0.20], [0, -0.28, 0.60], null, dTaperBot(0.88, 1), 0.010, 'p_chestcloth');
  box(PGold, [0.245, 0.038, 0.03], [0, -0.282, 0.515], null, 0, 'p_chest_trim');
  ico(PGold, [0.045, 0.022, 0.045], [0, -0.305, 0.63], null, 1, 'p_chest_sun');
  shape(PBlue, [0.255, 0.034, 0.17], [0, 0.335, 0.64], null, dTaperBot(0.9, 1), 0.010, 'p_rumpcloth');
  box(PGold, [0.24, 0.038, 0.028], [0, 0.337, 0.572], null, 0, 'p_rump_trim');

  // Silver chamfron + gold sun
  shape(PSilver, [0.135, 0.15, 0.045], [0, -0.342, 0.93], [0.72, 0, 0], null, 0.014, 'p_chamfron');
  box(PGold, [0.135, 0.035, 0.105], [0, -0.386, 0.832], [0.9, 0, 0], 0, 'p_noseband');
  ico(PGold, [0.036, 0.032, 0.036], [0, -0.378, 0.932], [0.72, 0, 0], 1, 'p_brow_sun');

  // Saddle
  shape(PLeather, [0.24, 0.23, 0.07], [0, 0.01, 0.79], null, null, 0.02, 'p_saddle');
  box(PGold, [0.13, 0.05, 0.09], [0, 0.125, 0.85], [-0.3, 0, 0], 0, 'p_cantle');
  box(PGold, [0.10, 0.05, 0.08], [0, -0.105, 0.84], [0.25, 0, 0], 0, 'p_pommel');

  // Rider (bright silver plate, gold accents)
  shape(PSilver, [0.215, 0.17, 0.13], [0, 0.01, 0.875], null, null, 0.03, 'p_pelvis');
  for (const sx of [-1, 1]) {
    strut(PSilver, [sx * 0.105, 0.01, 0.875], [sx * 0.205, -0.055, 0.795], 0.10, 0.105, 0.024, 'p_thigh');
    strut(PSilver, [sx * 0.205, -0.055, 0.795], [sx * 0.22, -0.02, 0.62], 0.085, 0.09, 0.02, 'p_shin');
    shape(PGold, [0.088, 0.145, 0.08], [sx * 0.22, -0.045, 0.575], null, null, 0, 'p_boot');
    box(PGold, [0.10, 0.095, 0.03], [sx * 0.205, -0.055, 0.795], null, 0, 'p_knee_gold');
  }
  shape(PSilver, [0.30, 0.22, 0.26], [0, 0.005, 0.95], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.88; }
  }, 0.038, 'p_breastplate');
  box(PGold, [0.20, 0.03, 0.038], [0, -0.112, 1.03], [0.12, 0, 0], 0, 'p_chest_band');
  box(PGold, [0.06, 0.032, 0.06], [0, -0.118, 0.965], [0.06, Math.PI / 4, 0], 0, 'p_chest_emblem');
  shape(PBlue, [0.125, 0.025, 0.21], [0, -0.116, 0.915], [0.05, 0, 0], dTaperBot(1.15, 1), 0.006, 'p_tabard');
  box(PGold, [0.12, 0.03, 0.028], [0, -0.128, 0.815], [0.05, 0, 0], 0, 'p_tabard_trim');
  for (const sx of [-1, 1]) {
    shape(PSilver, [0.155, 0.185, 0.125], [sx * 0.19, 0, 1.06], [0, sx * 0.22, 0], dTaperBot(0.85, 0.88), 0.034, 'p_pauldron');
    box(PGold, [0.035, 0.16, 0.03], [sx * 0.255, 0, 1.02], [0, sx * 0.5, 0], 0, 'p_pauldron_gold');
    ico(PGold, [0.032, 0.025, 0.032], [sx * 0.16, -0.105, 1.075], null, 1, 'p_clasp');
  }
  cone(PSilver, 8, 0.092, 0.082, 0.055, [0, 0.005, 1.085], null, 'p_gorget');
  cone(PGold, 8, 0.10, 0.10, 0.022, [0, 0.005, 1.065], null, 'p_gorget_gold');

  // Arms
  const handR = [-0.173, -0.18, 1.028];
  strut(PSilver, [-0.19, 0.005, 1.04], [-0.23, -0.06, 0.95], 0.09, 0.095, 0.02, 'p_uparm_r');
  ico(PGold, [0.046, 0.046, 0.046], [-0.23, -0.06, 0.95], null, 1, 'p_elbow_r');
  strut(PSilver, [-0.23, -0.06, 0.95], handR, 0.08, 0.085, 0.018, 'p_vambrace_r');
  box(PSilver, [0.075, 0.08, 0.075], [-0.173, -0.19, 1.028], null, 0, 'p_hand_r');

  const handL = [0.262, -0.155, 0.88];
  strut(PSilver, [0.19, 0.005, 1.04], [0.235, -0.08, 0.94], 0.09, 0.095, 0.02, 'p_uparm_l');
  ico(PGold, [0.046, 0.046, 0.046], [0.235, -0.08, 0.94], null, 1, 'p_elbow_l');
  strut(PSilver, [0.235, -0.08, 0.94], handL, 0.08, 0.085, 0.018, 'p_vambrace_l');
  box(PGold, [0.075, 0.08, 0.075], [0.262, -0.165, 0.88], null, 0, 'p_hand_l');

  // Head: face + crowned silver helm
  shape(PSkin, [0.12, 0.125, 0.115], [0, -0.005, 1.095], null, null, 0.032, 'p_face');
  for (const sx of [-1, 1]) {
    box(PSilver, [0.028, 0.10, 0.08], [sx * 0.068, -0.015, 1.095], null, 0, 'p_cheek');
    box(PDark, [0.018, 0.016, 0.018], [sx * 0.03, -0.069, 1.108], null, 0, 'p_eye');
  }
  box(PGold, [0.024, 0.03, 0.075], [0, -0.072, 1.108], null, 0, 'p_nasal');
  shape(PSilver, [0.17, 0.18, 0.075], [0, 0.0, 1.155], null, dTaperTop(0.62, 0.62), 0.028, 'p_helm_dome');
  cone(PGold, 8, 0.138, 0.132, 0.045, [0, 0, 1.145], null, 'p_circlet');
  const crownAngles = [-80, -40, 0, 40, 80, 180].map((d) => (d * Math.PI) / 180);
  for (const a of crownAngles) {
    const cx = 0.096 * Math.sin(a), cy = -0.096 * Math.cos(a);
    cone(PGold, 4, 0.022, 0.002, 0.055, [cx, cy, 1.185], [0, 0, 0], 'p_crown_spike');
  }

  // Flowing blue half-cape over the rump
  shape(PBlue, [0.30, 0.05, 0.20], [0, 0.155, 0.975], [0.4, 0, 0], null, 0, 'p_cape1');
  shape(PBlue, [0.32, 0.05, 0.20], [0, 0.24, 0.835], [0.65, 0, 0], null, 0, 'p_cape2');
  box(PGold, [0.30, 0.054, 0.028], [0, 0.288, 0.768], [0.65, 0, 0], 0, 'p_cape_trim');

  // Gilded kite shield (left arm)
  const shLoc = [0.283, -0.20, 0.84];
  const shRot = [-0.06, 0, -0.10];
  const kite = [
    [-0.11, 0, -0.10], [0, 0, -0.28], [0.11, 0, -0.10], [0.135, 0, 0.10],
    [0.10, 0, 0.20], [0, 0, 0.235], [-0.10, 0, 0.20], [-0.135, 0, 0.10],
  ];
  const shOuter = plate(PGold, kite.map((p) => [p[0], 0, p[2]]), [0, 0.045, 0], 0, 'p_shield_rim');
  place(shOuter, [1, 1, 1], shLoc, shRot);
  const shInner = plate(PBlue, kite.map((p) => [p[0] * 0.76, -0.014, p[2] * 0.76]), [0, 0.02, 0], 0, 'p_shield_face');
  place(shInner, [1, 1, 1], shLoc, shRot);
  box(PGold, [0.03, 0.022, 0.30], [0.283, -0.226, 0.84], shRot, 0, 'p_shield_cross_v');
  box(PGold, [0.15, 0.022, 0.03], [0.283, -0.226, 0.885], shRot, 0, 'p_shield_cross_h');
  ico(PGold, [0.04, 0.022, 0.04], [0.283, -0.238, 0.885], shRot, 1, 'p_shield_sun');

  // Gleaming sun-crested lance
  const lButt = [-0.21, 0.14, 0.85];
  const lBase = [-0.155, -0.33, 1.11];
  const lTip = [-0.144, -0.426, 1.163];
  cylBetween(PSilver, 6, 0.017, 0.017, lButt, lBase, 'p_lance_shaft');
  cylBetween(PSilver, 6, 0.044, 0.004, lBase, lTip, 'p_lance_tip');
  const lv = Vector(lBase).sub(Vector(lButt));
  const la = lv.div(lv.length);
  for (const t of [0.30, 0.78]) {
    const c = Vector(lButt).add(la.mul(t * Vector(lBase).sub(Vector(lButt)).length));
    cylBetween(PGold, 8, 0.028, 0.028,
      [c.x - la.x * 0.012, c.y - la.y * 0.012, c.z - la.z * 0.012],
      [c.x + la.x * 0.012, c.y + la.y * 0.012, c.z + la.z * 0.012], 'p_lance_band');
  }
  // Sun-crest emblem near the tip
  const sunC = Vector(lButt).add(la.mul(0.80 * Vector(lBase).sub(Vector(lButt)).length));
  const sunPos = [sunC.x, sunC.y, sunC.z];
  cone(PGold, 8, 0.06, 0.06, 0.028, sunPos, [Math.PI / 2, 0, 0], 'p_sun_disc');
  const rayDefs = [[0, 1], [1, 0], [-1, 0], [0, -1], [0.72, 0.72], [-0.72, 0.72], [0.72, -0.72], [-0.72, -0.72]];
  for (const [dx, dz] of rayDefs) {
    const r = Math.hypot(dx, dz);
    const ux = dx / r, uz = dz / r;
    const len = 0.05;
    const cx = sunPos[0] + ux * (0.075 + len * 0.5);
    const cz = sunPos[2] + uz * (0.075 + len * 0.5);
    box(PGold, [0.018, 0.022, len], [cx, sunPos[1], cz], [0, Math.atan2(ux, uz), 0], 0, 'p_sun_ray');
  }
}

// ===========================================================================
// 5. mini_wyvern_rider — aerial wyvern rider on hovering drake
// ===========================================================================

function buildWyvernRider() {
  const WEmerald = makeMat('WEmerald', '#2e5c4b', 0.62, 0.10);
  const WTeal = makeMat('WTeal', '#4d8a73', 0.68, 0.05);
  const WSlate = makeMat('WSlate', '#7b8794', 0.50, 0.35);
  const WBone = makeMat('WBone', '#d2c7ae', 0.50, 0.05);
  const WSteel = makeMat('WSteel', '#3c424d', 0.40, 0.82);
  const WCrimson = makeMat('WCrimson', '#8f2430', 0.68, 0.05);
  const WLeather = makeMat('WLeather', '#4c3424', 0.85, 0.0);

  // Drake torso + belly plates
  ico(WEmerald, [0.145, 0.255, 0.145], [0, 0.0, 0.64], null, 2, 'w_barrel');
  shape(WEmerald, [0.22, 0.14, 0.22], [0, -0.17, 0.65], null, dTaperBot(0.85, 0.9), 0.045, 'w_chest');
  shape(WEmerald, [0.23, 0.18, 0.21], [0, 0.16, 0.62], null, dTaperTop(0.9, 0.9), 0.045, 'w_hips');
  shape(WSlate, [0.20, 0.21, 0.06], [0, -0.10, 0.515], [0.12, 0, 0], null, 0.02, 'w_belly1');
  shape(WSlate, [0.21, 0.21, 0.06], [0, 0.08, 0.505], null, null, 0.02, 'w_belly2');

  // Neck + head + jaw
  strut(WEmerald, [0, -0.17, 0.70], [0, -0.25, 0.80], 0.16, 0.135, 0.032, 'w_neck1', [0, 1, 0]);
  strut(WEmerald, [0, -0.25, 0.80], [0, -0.30, 0.875], 0.135, 0.115, 0.028, 'w_neck2', [0, 1, 0]);
  shape(WEmerald, [0.135, 0.20, 0.115], [0, -0.315, 0.885], [0.18, 0, 0], (c) => {
    if (c.y < 0) { c.x *= 0.72; c.z *= 0.80; }
  }, 0.03, 'w_head');
  shape(WSlate, [0.105, 0.16, 0.045], [0, -0.32, 0.825], [0.22, 0, 0], (c) => {
    if (c.y < 0) c.x *= 0.75;
  }, 0.015, 'w_jaw');
  for (const sx of [-1, 1]) {
    // swept-back horns (two segments)
    const h0 = [sx * 0.055, -0.27, 0.935];
    const h1 = [sx * 0.08, -0.19, 0.98];
    const h2 = [sx * 0.095, -0.115, 1.01];
    cylBetween(WBone, 4, 0.032, 0.021, h0, h1, 'w_horn_a');
    cylBetween(WBone, 4, 0.021, 0.003, h1, h2, 'w_horn_b');
    box(WBone, [0.02, 0.026, 0.02], [sx * 0.06, -0.365, 0.898], null, 0, 'w_eye');
    // cheek horn
    cylBetween(WBone, 4, 0.02, 0.003, [sx * 0.07, -0.24, 0.865], [sx * 0.125, -0.18, 0.845], 'w_cheekhorn');
  }
  // Dorsal neck/back spines
  for (const [sy, sz, rx] of [[-0.13, 0.79, -0.45], [-0.20, 0.845, -0.5], [0.17, 0.745, -0.35]]) {
    cone(WBone, 4, 0.028, 0.002, 0.075, [0, sy, sz], [rx, 0, 0], 'w_backspike');
  }

  // Saddle
  shape(WLeather, [0.22, 0.22, 0.055], [0, 0.0, 0.795], null, null, 0.015, 'w_saddle');
  box(WCrimson, [0.235, 0.06, 0.028], [0, 0.115, 0.815], null, 0, 'w_saddle_trim');
  box(WLeather, [0.09, 0.045, 0.08], [0, -0.095, 0.835], [0.25, 0, 0], 0, 'w_pommel');

  // Hind legs tucked with talons (lowest at ~0.10)
  for (const sx of [-1, 1]) {
    strut(WEmerald, [sx * 0.095, 0.13, 0.565], [sx * 0.135, 0.02, 0.43], 0.14, 0.12, 0.032, 'w_thigh', [0, 1, 0]);
    ico(WEmerald, [0.062, 0.06, 0.06], [sx * 0.135, 0.02, 0.43], null, 1, 'w_knee');
    strut(WEmerald, [sx * 0.135, 0.02, 0.43], [sx * 0.13, 0.06, 0.24], 0.085, 0.08, 0.02, 'w_shin', [0, 1, 0]);
    shape(WEmerald, [0.09, 0.115, 0.07], [sx * 0.13, 0.03, 0.185], null, null, 0.02, 'w_foot');
    for (const dx of [-0.032, 0, 0.032]) {
      cylBetween(WBone, 4, 0.021, 0.003,
        [sx * 0.13 + dx * 0.8, 0.015, 0.155],
        [sx * 0.13 + dx * 1.5, -0.055, 0.102], 'w_talon');
    }
    cylBetween(WBone, 4, 0.02, 0.003, [sx * 0.13, 0.07, 0.165], [sx * 0.13, 0.125, 0.115], 'w_rear_talon');
  }

  // Long spiked tail curving down
  strut(WEmerald, [0, 0.16, 0.63], [0, 0.26, 0.58], 0.16, 0.12, 0.03, 'w_tail1', [0, 0, 1]);
  strut(WEmerald, [0, 0.26, 0.58], [0, 0.33, 0.46], 0.125, 0.095, 0.025, 'w_tail2', [0, 0.3, 1]);
  strut(WEmerald, [0, 0.33, 0.46], [0, 0.37, 0.33], 0.095, 0.075, 0.02, 'w_tail3', [0, 0, 1]);
  cylBetween(WBone, 4, 0.04, 0.004, [0, 0.37, 0.33], [0, 0.385, 0.21], 'w_tail_spike');
  for (const [sy, sz, rx] of [[0.215, 0.705, -0.9], [0.30, 0.605, -1.1], [0.35, 0.49, -1.3]]) {
    cone(WBone, 4, 0.026, 0.002, 0.075, [0, sy, sz], [rx, 0, 0], 'w_tailspike');
  }

  // Outstretched angular bat-like wings (mirrored, within +-0.44 X)
  for (const sx of [-1, 1]) {
    const R = [sx * 0.10, -0.03, 0.75];
    const E = [sx * 0.25, 0.0, 0.94];
    const W = [sx * 0.345, 0.06, 1.06];
    const F1 = [sx * 0.425, 0.19, 0.90];
    const F2 = [sx * 0.365, 0.25, 0.74];
    const F3 = [sx * 0.245, 0.22, 0.63];
    const Hp = [sx * 0.11, 0.15, 0.66];
    cylBetween(WEmerald, 5, 0.040, 0.034, R, E, 'w_wingarm1');
    cylBetween(WEmerald, 5, 0.034, 0.028, E, W, 'w_wingarm2');
    cylBetween(WBone, 4, 0.022, 0.003, W, [sx * 0.365, -0.035, 1.135], 'w_wingclaw');
    cylBetween(WEmerald, 4, 0.022, 0.008, W, F1, 'w_finger1');
    cylBetween(WEmerald, 4, 0.020, 0.008, W, F2, 'w_finger2');
    cylBetween(WEmerald, 4, 0.018, 0.007, W, F3, 'w_finger3');
    plate(WTeal, [W, F1, F2], [0, 0.026, 0], 0, 'w_membrane_a');
    plate(WTeal, [E, W, F2, F3], [0, 0.026, 0], 0, 'w_membrane_b');
    plate(WTeal, [R, E, F3, Hp], [0, 0.026, 0], 0, 'w_membrane_c');
  }

  // Rider (dark-steel knight on saddle)
  shape(WSteel, [0.215, 0.17, 0.13], [0, 0.0, 0.86], null, null, 0.03, 'w_pelvis');
  for (const sx of [-1, 1]) {
    strut(WSteel, [sx * 0.095, 0.0, 0.86], [sx * 0.19, -0.045, 0.785], 0.10, 0.10, 0.022, 'w_thigh');
    strut(WSteel, [sx * 0.19, -0.045, 0.785], [sx * 0.20, -0.015, 0.635], 0.085, 0.088, 0.02, 'w_shin');
    shape(WSteel, [0.085, 0.14, 0.08], [sx * 0.20, -0.035, 0.60], null, null, 0, 'w_boot');
    box(WCrimson, [0.10, 0.095, 0.028], [sx * 0.19, -0.045, 0.785], null, 0, 'w_knee_sash');
  }
  shape(WSteel, [0.29, 0.215, 0.25], [0, -0.005, 0.945], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.88; }
  }, 0.036, 'w_breastplate');
  box(WSlate, [0.19, 0.03, 0.038], [0, -0.111, 1.02], [0.12, 0, 0], 0.008, 'w_chest_band');
  shape(WCrimson, [0.11, 0.025, 0.21], [0, -0.116, 0.91], [0.05, 0, 0], dTaperBot(1.18, 1), 0.006, 'w_tabard');
  for (const sx of [-1, 1]) {
    shape(WSteel, [0.15, 0.18, 0.115], [sx * 0.185, 0, 1.045], [0, sx * 0.22, 0], dTaperBot(0.85, 0.88), 0.032, 'w_pauldron');
    box(WSlate, [0.035, 0.15, 0.028], [sx * 0.245, 0, 1.005], [0, sx * 0.5, 0], 0, 'w_pauldron_trim');
    // small bone spikes on pauldrons
    cone(WBone, 4, 0.02, 0.002, 0.075, [sx * 0.235, 0, 1.09], [0, sx * 0.6, 0], 'w_pauldron_spike');
  }
  cone(WSteel, 8, 0.09, 0.08, 0.055, [0, -0.005, 1.075], null, 'w_gorget');

  // Arms
  const handR = [-0.185, -0.20, 1.035];
  strut(WSteel, [-0.185, 0.0, 1.03], [-0.235, -0.06, 0.945], 0.09, 0.095, 0.02, 'w_uparm_r');
  ico(WSlate, [0.045, 0.045, 0.045], [-0.235, -0.06, 0.945], null, 1, 'w_elbow_r');
  strut(WSteel, [-0.235, -0.06, 0.945], handR, 0.08, 0.085, 0.018, 'w_vambrace_r');
  box(WSteel, [0.075, 0.08, 0.075], [-0.185, -0.21, 1.035], null, 0.018, 'w_hand_r');

  const handL = [0.13, -0.20, 0.985];
  strut(WSteel, [0.185, 0.0, 1.03], [0.225, -0.07, 0.945], 0.09, 0.095, 0.02, 'w_uparm_l');
  ico(WSlate, [0.045, 0.045, 0.045], [0.225, -0.07, 0.945], null, 1, 'w_elbow_l');
  strut(WSteel, [0.225, -0.07, 0.945], handL, 0.08, 0.085, 0.018, 'w_vambrace_l');
  box(WSteel, [0.075, 0.08, 0.075], [0.13, -0.21, 0.985], null, 0.018, 'w_hand_l');
  strut(WLeather, [0.13, -0.21, 0.985], [0.055, -0.33, 0.88], 0.02, 0.02, 0, 'w_rein', [0, 0, 1]);
  box(WLeather, [0.145, 0.05, 0.045], [0, -0.325, 0.865], [0.2, 0, 0], 0, 'w_bridle');

  // Rider helm + crimson plume
  shape(WSteel, [0.145, 0.165, 0.15], [0, -0.005, 1.095], null, dTaperTop(0.88, 0.9), 0.032, 'w_helm');
  box(WLeather, [0.11, 0.022, 0.026], [0, -0.092, 1.105], null, 0, 'w_visor');
  box(WSlate, [0.022, 0.022, 0.105], [0, -0.093, 1.095], null, 0, 'w_visor_bar');
  shape(WCrimson, [0.05, 0.12, 0.06], [0, 0.05, 1.15], [-0.75, 0, 0], null, 0.015, 'w_plume1');
  shape(WCrimson, [0.05, 0.12, 0.055], [0, 0.13, 1.105], [-1.0, 0, 0], null, 0.015, 'w_plume2');
  shape(WCrimson, [0.045, 0.10, 0.05], [0, 0.19, 1.05], [-1.2, 0, 0], null, 0.012, 'w_plume3');

  // Heavy lance
  const lButt = [-0.23, 0.16, 0.84];
  const lBase = [-0.17, -0.32, 1.10];
  const lTip = [-0.158, -0.412, 1.15];
  cylBetween(WSteel, 6, 0.024, 0.024, lButt, lBase, 'w_lance_shaft');
  cylBetween(WSlate, 4, 0.05, 0.004, lBase, lTip, 'w_lance_tip');
  const lv = Vector(lBase).sub(Vector(lButt));
  const la = lv.div(lv.length);
  const lh = Vector(lButt).add(la.mul(0.41));
  cylBetween(WSlate, 6, 0.034, 0.034,
    [lh.x - la.x * 0.014, lh.y - la.y * 0.014, lh.z - la.z * 0.014],
    [lh.x + la.x * 0.014, lh.y + la.y * 0.014, lh.z + la.z * 0.014], 'w_lance_guard');
  cylBetween(WLeather, 6, 0.028, 0.028,
    [0.485 * lButt[0] + 0.515 * lBase[0], 0.485 * lButt[1] + 0.515 * lBase[1], 0.485 * lButt[2] + 0.515 * lBase[2]],
    [0.41 * lButt[0] + 0.59 * lBase[0], 0.41 * lButt[1] + 0.59 * lBase[1], 0.41 * lButt[2] + 0.59 * lBase[2]], 'w_lance_grip');
  const pf1 = Vector(lButt).add(la.mul(0.43));
  const pf2 = Vector(lButt).add(la.mul(0.50));
  plate(WCrimson, [
    [pf1.x, pf1.y, pf1.z], [pf2.x, pf2.y, pf2.z],
    [pf2.x + 0.035, pf2.y + 0.075, pf2.z + 0.015], [pf1.x + 0.02, pf1.y + 0.06, pf1.z - 0.035],
  ], [0.012, 0, 0], 0, 'w_lance_pennon');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 32;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 560;
  C.scene.render.resolution_y = 560;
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
  addArea('QaKey', [1.8, -2.4, 2.6], [0, 0, 0.55], 150, [1.0, 0.86, 0.70], 2.2);
  addArea('QaFill', [-2.3, -1.4, 1.6], [0, 0, 0.55], 55, [0.66, 0.78, 1.0], 2.8);
  addArea('QaRim', [-1.5, 2.4, 2.2], [0, 0, 0.60], 130, [0.72, 0.84, 1.0], 1.5);
}

async function finalizeAndExport(name, doExport) {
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
  for (const v of mesh.vertices) {
    for (let k = 0; k < 3; k++) {
      const c = k === 0 ? v.co.x : k === 1 ? v.co.y : v.co.z;
      if (c < mn[k]) mn[k] = c;
      if (c > mx[k]) mx[k] = c;
    }
  }
  if (doExport && tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (doExport && matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (!doExport) {
    return { ob, tris, verts: mesh.vertices.length, materials: matList, bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) }, export: { path: '(fast)', bytes: 0 } };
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

async function renderSheet(key, zmax) {
  const tz = 0.50 * zmax + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.35, -1.95, 1.05 + 0.35 * zmax], target: [0, 0, tz], lens: 58 },
    { label: 'Front', location: [0, -2.55, 0.55 + 0.30 * zmax], target: [0, 0, tz], lens: 58 },
    { label: 'Rear', location: [-1.25, 2.30, 0.95 + 0.30 * zmax], target: [0, 0, tz], lens: 58 },
    { label: 'Tactical Top', location: [0, 0.0001, 2.55 + 0.35 * zmax], target: [0, 0, 0.45 * zmax], lens: 58 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_${key}.png`,
    preset: 'scene',
    tile_width: 540,
    tile_height: 540,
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

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'mini_knight', fn: buildKnight, zmin: 0.0, zmax: [0.96, 1.08], ground: true },
  { key: 'mini_cavalier', fn: buildCavalier, zmin: 0.0, zmax: [1.10, 1.22], ground: true },
  { key: 'mini_brigand', fn: buildBrigand, zmin: 0.0, zmax: [0.96, 1.08], ground: true },
  { key: 'mini_paladin', fn: buildPaladin, zmin: 0.0, zmax: [1.10, 1.22], ground: true },
  { key: 'mini_wyvern_rider', fn: buildWyvernRider, zmin: [0.08, 0.14], zmax: [1.10, 1.22], ground: false },
];

const FAST = (typeof params !== 'undefined') && params && !!params.fast;
await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  if (FAST) {
    const off = [];
    for (const p of parts) {
      let mny = Infinity, mnx = Infinity, mxx = -Infinity;
      for (const v of p.data.vertices) {
        if (v.co.y < mny) mny = v.co.y;
        if (v.co.x < mnx) mnx = v.co.x;
        if (v.co.x > mxx) mxx = v.co.x;
      }
      if (mny < -0.439) off.push(`${p.name}:y${mny.toFixed(3)}`);
      if (mnx < -0.439) off.push(`${p.name}:x${mnx.toFixed(3)}`);
      if (mxx > 0.439) off.push(`${p.name}:X${mxx.toFixed(3)}`);
    }
    if (off.length) results.push({ key: b.key + '_yover', tris: 0, verts: off.length, materials: off, bounds: { min: [], max: [] }, export: {}, sheet: {} });
  }
  const stats = await finalizeAndExport(b.key, !FAST);
  let sheet = { skipped: true };
  if (!FAST) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.key,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
