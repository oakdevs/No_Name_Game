// Baku Psychoscript: builds 6 unique character / class tabletop miniatures
// (single joined multi-material GLB each) and renders a 4-angle Cycles QA
// contact sheet per miniature.
//
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-mini-chars-trials \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_trials_classes.js
//
// Minis (all face -Y, feet at Z=0, <= 2800 tris, <= 7 materials, 1 mesh, footprint <= +-0.42):
//   mini_trial_reaver.glb     "Pit Reaver"       (brigand deluxe, height 0.92-1.08)
//   mini_trial_commander.glb  "Commander Thorne" (knight boss,  height 0.92-1.08)
//   mini_berserker.glb        (class berserker,   height 0.92-1.08)
//   mini_ironbreaker.glb      (class ironbreaker, height 0.92-1.08)
//   mini_goblin_shaman.glb    (class goblin_shaman, height 0.92-1.08)
//   mini_frost_warden.glb     (class frost_warden, height 0.92-1.08)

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

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  place(ob, scale || [1, 1, 1], loc, rot);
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

function l2w(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
  return [v.x, v.y, v.z];
}

const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

function shaftBand(mat, a, b, t, len, r, sides, name) {
  return cylBetween(mat, sides, r, r, lerp3(a, b, t), lerp3(a, b, t + len), name);
}

// ===========================================================================
// 1. mini_trial_reaver — "Pit Reaver": scarred green-skinned arena pit-fighter
//    chain + leather harness crossed over bare painted torso, spiked iron
//    pauldron, fur mantle, topknot + tusks, tall cruel hooked cleaver.
// ===========================================================================

function buildTrialReaver() {
  const Skin = makeMat('ReaverSkin', '#7f9d58', 0.72, 0.0);
  const Leather = makeMat('ReaverLeather', '#7a4a28', 0.85, 0.0);
  const Dark = makeMat('ReaverDark', '#2f2722', 0.82, 0.15);
  const Fur = makeMat('ReaverFur', '#b0a186', 0.94, 0.0);
  const Steel = makeMat('ReaverSteel', '#b2b9c3', 0.32, 0.86);
  const Iron = makeMat('ReaverIron', '#343a45', 0.50, 0.58);
  const Red = makeMat('ReaverRed', '#b5252b', 0.66, 0.0);

  // ---- Legs: wide brawler stance, leather boots, wrapped shins ----
  for (const sx of [-1, 1]) {
    shape(Leather, [0.17, 0.27, 0.12], [sx * 0.145, -0.035, 0.06], null, null, 0.028, 'rv_boot');
    box(Steel, [0.14, 0.06, 0.05], [sx * 0.145, -0.155, 0.045], null, 0.014, 'rv_toecap');
    shape(Skin, [0.155, 0.17, 0.25], [sx * 0.145, 0.0, 0.265], null, dTaperTop(1.06, 1.05), 0.03, 'rv_shin');
    strut(Leather, [sx * 0.145 - 0.065, -0.088, 0.19], [sx * 0.145 + 0.065, -0.088, 0.33], 0.045, 0.022, 0, 'rv_wrap_a', [0, 0, 1]);
    strut(Leather, [sx * 0.145 + 0.065, -0.09, 0.19], [sx * 0.145 - 0.065, -0.09, 0.33], 0.045, 0.022, 0, 'rv_wrap_b', [0, 0, 1]);
    ico(Iron, [0.072, 0.062, 0.062], [sx * 0.145, -0.088, 0.39], null, 1, 'rv_knee');
  }

  // ---- Hips, belt, red arena loincloth, hanging waist chain ----
  shape(Leather, [0.36, 0.25, 0.13], [0, 0, 0.44], null, dTaperBot(0.95, 0.95), 0.028, 'rv_hips');
  box(Dark, [0.39, 0.27, 0.065], [0, 0, 0.498], null, 0.016, 'rv_belt');
  box(Steel, [0.09, 0.035, 0.078], [0, -0.14, 0.498], null, 0.012, 'rv_buckle');
  box(Red, [0.05, 0.038, 0.05], [0, -0.142, 0.498], [0, Math.PI / 4, 0], 0, 'rv_buckle_gem');
  shape(Red, [0.17, 0.04, 0.27], [0.05, -0.13, 0.33], [0.06, 0, 0.10], dTaperBot(0.86, 1), 0.012, 'rv_loin_f');
  shape(Red, [0.16, 0.038, 0.24], [-0.04, 0.125, 0.335], [-0.08, 0, -0.08], dTaperBot(0.82, 1), 0.01, 'rv_loin_b');
  for (let i = 0; i < 5; i++) {
    const t = i / 4;
    const sag = Math.sin(t * Math.PI) * 0.035;
    ico(Steel, [0.03, 0.024, 0.032], [-0.15 + 0.30 * t, -0.135 - Math.sin(t * Math.PI) * 0.014, 0.462 - sag], null, 1, 'rv_chain_hip');
  }

  // ---- Bare muscular torso with red arena paint ----
  shape(Skin, [0.46, 0.27, 0.34], [0, 0, 0.655], null, (c) => {
    if (c.z < 0) { c.x *= 0.70; c.y *= 0.84; } else { c.x *= 1.04; c.y *= 0.98; }
  }, 0.045, 'rv_torso');
  ico(Skin, [0.105, 0.05, 0.075], [0.105, -0.128, 0.75], null, 1, 'rv_pec_l');
  ico(Skin, [0.105, 0.05, 0.075], [-0.105, -0.128, 0.75], null, 1, 'rv_pec_r');
  // red arena paint stripes across ribs / chest
  box(Red, [0.115, 0.022, 0.038], [0.085, -0.128, 0.618], [0, -0.25, 0], 0, 'rv_paint_a');
  box(Red, [0.10, 0.022, 0.032], [-0.085, -0.127, 0.60], [0, 0.25, 0], 0, 'rv_paint_b');
  box(Red, [0.085, 0.022, 0.03], [0.16, -0.14, 0.775], [0, -0.35, 0], 0, 'rv_paint_c');
  box(Red, [0.08, 0.022, 0.03], [-0.155, -0.14, 0.77], [0, 0.35, 0], 0, 'rv_paint_d');
  // pale chest scar
  box(Fur, [0.02, 0.022, 0.15], [0.175, -0.115, 0.64], [0, 0.30, 0], 0, 'rv_scar_chest');
  // leather harness strap (left shoulder down to right hip)
  strut(Leather, [0.175, -0.146, 0.80], [-0.15, -0.132, 0.535], 0.075, 0.03, 0.008, 'rv_harness', [0, 0, 1]);
  // chain harness strap crossing (right shoulder down to left hip)
  for (let i = 0; i < 5; i++) {
    const t = 0.08 + i * 0.21;
    const p = lerp3([-0.165, -0.152, 0.80], [0.145, -0.14, 0.54], t);
    ico(Steel, [0.03, 0.024, 0.032], p, null, 1, 'rv_chain_chest');
  }
  ico(Dark, [0.055, 0.03, 0.055], [0, -0.168, 0.668], null, 1, 'rv_harness_ring');
  ico(Steel, [0.028, 0.036, 0.028], [0, -0.172, 0.668], null, 1, 'rv_harness_pin');
  // bone fang necklace
  for (const x of [-0.085, -0.03, 0.03, 0.085]) {
    cone(Fur, 4, 0.004, 0.02, 0.066, [x, -0.154, 0.815], null, 'rv_fang');
  }

  // ---- Fur mantle ----
  ico(Fur, [0.26, 0.12, 0.095], [0, 0.085, 0.84], null, 1, 'rv_fur_back');
  ico(Fur, [0.15, 0.16, 0.105], [0.215, 0.015, 0.835], null, 1, 'rv_fur_l');
  ico(Fur, [0.125, 0.145, 0.095], [-0.205, 0.02, 0.83], null, 1, 'rv_fur_r');
  ico(Fur, [0.115, 0.075, 0.08], [0.165, -0.088, 0.84], null, 1, 'rv_fur_fl');
  ico(Fur, [0.115, 0.075, 0.08], [-0.165, -0.088, 0.84], null, 1, 'rv_fur_fr');

  // ---- Spiked iron pauldron on left (+X) shoulder ----
  shape(Iron, [0.20, 0.25, 0.10], [0.285, 0.01, 0.86], [0, 0.30, 0], dTaperBot(0.80, 0.88), 0.032, 'rv_pauldron');
  shape(Steel, [0.155, 0.21, 0.07], [0.315, 0.01, 0.80], [0, 0.48, 0], dTaperBot(0.85, 0.88), 0.024, 'rv_pauldron_lame');
  cone(Steel, 4, 0.03, 0.002, 0.115, [0.335, -0.06, 0.905], [0, 0.55, 0], 'rv_spike_a');
  cone(Steel, 4, 0.03, 0.002, 0.115, [0.34, 0.065, 0.905], [0, 0.55, 0], 'rv_spike_b');
  cone(Steel, 4, 0.022, 0.002, 0.075, [0.30, 0.01, 0.925], [0, 0.35, 0], 'rv_spike_c');

  // ---- Head: orc-like pit fighter, tusks, topknot, pointed ears, war paint ----
  shape(Skin, [0.17, 0.17, 0.17], [0, -0.02, 0.91], null, null, 0.042, 'rv_head');
  shape(Skin, [0.15, 0.13, 0.085], [0, -0.075, 0.858], null, dTaperBot(0.88, 0.92), 0.03, 'rv_jaw');
  for (const sx of [-1, 1]) {
    cone(Fur, 4, 0.022, 0.004, 0.075, [sx * 0.058, -0.135, 0.892], [0, sx * 0.22, 0], 'rv_tusk');
    cone(Skin, 4, 0.04, 0.004, 0.12, [sx * 0.115, -0.015, 0.935], [0, sx * 1.2, 0], 'rv_ear');
    box(Red, [0.026, 0.02, 0.075], [sx * 0.068, -0.106, 0.892], [0, 0, sx * 0.1], 0, 'rv_cheek_paint');
  }
  box(Skin, [0.05, 0.045, 0.05], [0, -0.118, 0.905], null, 0.012, 'rv_nose');
  box(Dark, [0.15, 0.03, 0.028], [0, -0.108, 0.95], [0.15, 0, 0], 0, 'rv_brow');
  box(Fur, [0.03, 0.02, 0.016], [0.045, -0.116, 0.93], null, 0, 'rv_eye_l');
  box(Fur, [0.03, 0.02, 0.016], [-0.045, -0.116, 0.93], null, 0, 'rv_eye_r');
  // scar over right brow
  box(Fur, [0.016, 0.02, 0.065], [-0.05, -0.11, 0.945], [0.1, 0.45, 0], 0, 'rv_scar_face');
  // topknot
  ico(Dark, [0.105, 0.115, 0.06], [0, -0.005, 0.985], null, 1, 'rv_hair');
  cone(Steel, 6, 0.048, 0.044, 0.03, [0, 0.022, 1.004], [-0.85, 0, 0], 'rv_hair_tie');
  cone(Dark, 5, 0.055, 0.014, 0.13, [0, 0.058, 1.012], [-0.85, 0, 0], 'rv_topknot');

  // ---- Left arm (+X): raised clenched fist, iron bracer, red arm band ----
  const shL = [0.235, 0.0, 0.785];
  const elL = [0.325, -0.085, 0.685];
  const fistL = [0.295, -0.255, 0.73];
  strut(Skin, shL, elL, 0.135, 0.14, 0.034, 'rv_uparm_l', [0, 0, 1]);
  ico(Skin, [0.078, 0.075, 0.078], [0.28, -0.042, 0.735], null, 1, 'rv_bicep_l');
  strut(Red, lerp3(shL, elL, 0.30), lerp3(shL, elL, 0.56), 0.154, 0.158, 0.015, 'rv_band_l', [0, 0, 1]);
  ico(Skin, [0.066, 0.066, 0.066], elL, null, 1, 'rv_elbow_l');
  strut(Skin, elL, fistL, 0.12, 0.125, 0.028, 'rv_forearm_l', [0, 0, 1]);
  strut(Iron, lerp3(elL, fistL, 0.40), lerp3(elL, fistL, 0.94), 0.136, 0.14, 0.024, 'rv_bracer_l', [0, 0, 1]);
  ico(Skin, [0.075, 0.08, 0.075], fistL, null, 1, 'rv_fist_l');
  cone(Steel, 4, 0.02, 0.002, 0.065, [0.27, -0.322, 0.748], [1.45, 0, 0], 'rv_knuckle_a');
  cone(Steel, 4, 0.02, 0.002, 0.065, [0.322, -0.312, 0.74], [1.45, 0, 0], 'rv_knuckle_b');

  // ---- Right arm (-X): grips tall hooked cleaver ----
  const shR = [-0.24, 0.0, 0.78];
  const elR = [-0.33, -0.06, 0.665];
  const handR = [-0.31, -0.212, 0.585];
  strut(Skin, shR, elR, 0.135, 0.14, 0.034, 'rv_uparm_r', [0, 0, 1]);
  ico(Skin, [0.078, 0.075, 0.078], [-0.285, -0.03, 0.722], null, 1, 'rv_bicep_r');
  strut(Red, lerp3(shR, elR, 0.28), lerp3(shR, elR, 0.50), 0.154, 0.158, 0.015, 'rv_band_r', [0, 0, 1]);
  ico(Skin, [0.066, 0.066, 0.066], elR, null, 1, 'rv_elbow_r');
  strut(Skin, elR, handR, 0.12, 0.125, 0.028, 'rv_forearm_r', [0, 0, 1]);
  strut(Leather, lerp3(elR, handR, 0.38), lerp3(elR, handR, 0.95), 0.138, 0.143, 0.024, 'rv_bracer_r', [0, 0, 1]);
  ico(Skin, [0.065, 0.07, 0.07], [-0.31, -0.222, 0.585], null, 1, 'rv_hand_r');

  // ---- Cruel hooked cleaver (tall, right side): dark iron body, bright steel edge + hook ----
  const haftBot = [-0.305, -0.165, 0.10];
  const haftTop = [-0.312, -0.165, 0.95];
  cylBetween(Dark, 6, 0.028, 0.026, haftBot, haftTop, 'rv_haft');
  cylBetween(Leather, 6, 0.036, 0.036, lerp3(haftBot, haftTop, 0.48), lerp3(haftBot, haftTop, 0.66), 'rv_grip');
  shaftBand(Steel, haftBot, haftTop, 0.18, 0.05, 0.035, 6, 'rv_haft_band_a');
  shaftBand(Steel, haftBot, haftTop, 0.82, 0.05, 0.035, 6, 'rv_haft_band_b');
  cone(Steel, 4, 0.036, 0.006, 0.11, [-0.303, -0.165, 0.075], [Math.PI, 0, 0], 'rv_haft_spike');
  // cleaver body (dark iron, in XZ plane, front face y=-0.188, thickness 0.05)
  const by = -0.188;
  const bladePts = [
    [-0.205, by, 0.845], [-0.365, by, 0.838], [-0.412, by, 0.882], [-0.412, by, 1.008],
    [-0.37, by, 1.066], [-0.265, by, 1.036], [-0.205, by, 1.005], [-0.205, by, 0.925],
  ];
  plate(Iron, bladePts, [0, 0.05, 0], 0.008, 'rv_blade');
  // bright forged cutting edge overlay along the outer curve
  plate(Steel, [
    [-0.36, by - 0.006, 0.838], [-0.418, by - 0.006, 0.88],
    [-0.418, by - 0.006, 1.012], [-0.37, by - 0.006, 1.072],
    [-0.382, by - 0.006, 0.99], [-0.382, by - 0.006, 0.90],
  ], [0, 0.012, 0], 0, 'rv_blade_edge');
  // cruel steel hook wedge curving down toward the body
  plate(Steel, [
    [-0.215, by, 0.845], [-0.135, by, 0.752], [-0.172, by, 0.902],
  ], [0, 0.05, 0], 0, 'rv_hook');
  // dark blood-groove / notch cut into the inner edge top
  plate(Dark, [
    [-0.21, by - 0.005, 0.955], [-0.275, by - 0.005, 0.925], [-0.21, by - 0.005, 0.905],
  ], [0, 0.009, 0], 0, 'rv_notch');
  shape(Iron, [0.10, 0.085, 0.20], [-0.305, -0.165, 0.885], null, null, 0.022, 'rv_socket');
  for (const z of [0.845, 0.925]) {
    ico(Steel, [0.02, 0.05, 0.02], [-0.305 + (z < 0.9 ? -0.01 : 0.01), -0.168, z], null, 1, 'rv_socket_rivet');
  }
}

// ===========================================================================
// 2. mini_trial_commander — "Commander Thorne": blackened gothic plate,
//    crimson cloak/tabard, horned crowned helm, greatshield + war lance.
// ===========================================================================

function buildTrialCommander() {
  const Black = makeMat('CmdBlack', '#3b3f49', 0.40, 0.82);
  const Edge = makeMat('CmdSteel', '#98a1ae', 0.30, 0.88);
  const Crimson = makeMat('CmdCrimson', '#a51f2c', 0.64, 0.04);
  const Cloak = makeMat('CmdCloak', '#6d1521', 0.80, 0.0);
  const Gold = makeMat('CmdGold', '#d2a13f', 0.32, 0.80);
  const Horn = makeMat('CmdHorn', '#ddd2b4', 0.52, 0.05);
  const Dark = makeMat('CmdDark', '#14161b', 0.58, 0.30);

  // ---- Legs ----
  for (const sx of [-1, 1]) {
    shape(Black, [0.17, 0.19, 0.24], [sx * 0.12, 0, 0.44], null, dTaperTop(1.05, 1.05), 0.034, 'cm_thigh');
    shape(Black, [0.14, 0.155, 0.25], [sx * 0.12, -0.005, 0.20], null, dTaperBot(0.84, 0.84), 0.03, 'cm_greave');
    box(Edge, [0.034, 0.03, 0.21], [sx * 0.12, -0.088, 0.20], null, 0.008, 'cm_shin_ridge');
    ico(Black, [0.085, 0.078, 0.075], [sx * 0.12, -0.075, 0.33], null, 1, 'cm_knee');
    cone(Edge, 4, 0.048, 0.004, 0.10, [sx * 0.12, -0.125, 0.33], [Math.PI / 2, 0, 0], 'cm_knee_spike');
    shape(Black, [0.155, 0.24, 0.105], [sx * 0.12, -0.035, 0.0525], null, null, 0.028, 'cm_boot');
    box(Edge, [0.115, 0.055, 0.058], [sx * 0.12, -0.14, 0.047], null, 0.014, 'cm_toecap');
  }

  // ---- Faulds, tassets, belt, crimson tabard ----
  shape(Black, [0.37, 0.275, 0.14], [0, 0, 0.575], null, dTaperBot(1.14, 1.10), 0.032, 'cm_fauld');
  for (const sx of [-1, 1]) {
    shape(Black, [0.125, 0.235, 0.20], [sx * 0.21, 0, 0.50], [0, sx * 0.18, 0], dTaperBot(0.86, 0.92), 0.026, 'cm_tasset');
    ico(Gold, [0.026, 0.026, 0.026], [sx * 0.232, -0.115, 0.525], null, 1, 'cm_tasset_stud');
  }
  box(Dark, [0.36, 0.27, 0.06], [0, 0, 0.66], null, 0.016, 'cm_belt');
  box(Gold, [0.08, 0.035, 0.075], [0, -0.143, 0.66], null, 0.012, 'cm_buckle');
  box(Dark, [0.036, 0.04, 0.036], [0, -0.146, 0.66], [0, Math.PI / 4, 0], 0, 'cm_buckle_gem');
  shape(Crimson, [0.20, 0.03, 0.34], [0, -0.168, 0.43], null, dTaperTop(0.92, 1), 0.008, 'cm_tabard');
  box(Gold, [0.19, 0.034, 0.03], [0, -0.17, 0.275], null, 0, 'cm_tabard_hem');
  box(Gold, [0.03, 0.034, 0.15], [0, -0.17, 0.48], null, 0, 'cm_tabard_cross_v');
  box(Gold, [0.115, 0.034, 0.03], [0, -0.17, 0.515], null, 0, 'cm_tabard_cross_h');
  box(Gold, [0.062, 0.036, 0.062], [0, -0.172, 0.515], [0, Math.PI / 4, 0], 0, 'cm_tabard_diamond');
  shape(Cloak, [0.22, 0.03, 0.30], [0, 0.152, 0.45], null, dTaperTop(0.94, 1), 0.008, 'cm_tabard_b');
  box(Gold, [0.21, 0.034, 0.028], [0, 0.154, 0.31], null, 0, 'cm_tabard_bhem');

  // ---- Breastplate, gorget, emblems ----
  shape(Black, [0.43, 0.29, 0.29], [0, 0, 0.795], null, (c) => {
    if (c.z < 0) { c.x *= 0.78; c.y *= 0.86; } else { c.x *= 1.05; c.y *= 1.0; }
  }, 0.048, 'cm_breastplate');
  shape(Edge, [0.24, 0.05, 0.17], [0, -0.15, 0.845], [0.10, 0, 0], dTaperBot(0.68, 1), 0.022, 'cm_chest_ridge');
  box(Gold, [0.064, 0.032, 0.064], [0, -0.184, 0.825], [0.10, Math.PI / 4, 0], 0, 'cm_emblem');
  box(Crimson, [0.036, 0.036, 0.036], [0, -0.187, 0.825], [0.10, Math.PI / 4, 0], 0, 'cm_emblem_gem');
  cone(Edge, 8, 0.125, 0.105, 0.075, [0, 0, 0.962], null, 'cm_gorget');
  cone(Gold, 8, 0.132, 0.132, 0.022, [0, 0, 0.932], null, 'cm_gorget_ring');

  // ---- Oversized gothic pauldrons ----
  for (const sx of [-1, 1]) {
    shape(Black, [0.25, 0.275, 0.155], [sx * 0.265, 0, 0.90], [0, sx * 0.18, 0], dTaperBot(0.82, 0.88), 0.046, 'cm_pauldron');
    shape(Edge, [0.175, 0.24, 0.08], [sx * 0.298, 0, 0.825], [0, sx * 0.42, 0], dTaperBot(0.85, 0.9), 0.026, 'cm_pauldron_lame');
    ico(Gold, [0.03, 0.028, 0.03], [sx * 0.255, -0.142, 0.90], null, 1, 'cm_pauldron_stud');
    cone(Edge, 4, 0.032, 0.002, 0.10, [sx * 0.30, 0.0, 0.99], [0, sx * 0.5, 0], 'cm_pauldron_fin');
  }

  // ---- Cloak (long crimson) ----
  shape(Cloak, [0.38, 0.11, 0.13], [0, 0.10, 0.90], [0.22, 0, 0], null, 0.028, 'cm_mantle');
  shape(Cloak, [0.36, 0.06, 0.26], [0, 0.19, 0.82], [0.32, 0, 0], dTaperTop(0.86, 1), 0.016, 'cm_cloak1');
  shape(Cloak, [0.40, 0.055, 0.26], [0, 0.265, 0.66], [0.52, 0, 0], dTaperBot(1.05, 1), 0.014, 'cm_cloak2');
  shape(Cloak, [0.35, 0.05, 0.20], [0, 0.31, 0.485], [0.30, 0, 0], dTaperBot(0.94, 1), 0.012, 'cm_cloak3');
  box(Gold, [0.35, 0.056, 0.028], [0, 0.34, 0.392], [0.30, 0, 0], 0, 'cm_cloak_hem');
  for (const sx of [-1, 1]) {
    ico(Gold, [0.03, 0.028, 0.032], [sx * 0.165, -0.085, 0.93], null, 1, 'cm_clasp');
  }

  // ---- Left arm (+X) + gothic greatshield ----
  const shL = [0.265, 0.0, 0.87];
  const elL = [0.315, -0.05, 0.755];
  strut(Black, shL, elL, 0.115, 0.12, 0.028, 'cm_uparm_l', [0, 0, 1]);
  ico(Edge, [0.062, 0.062, 0.062], elL, null, 1, 'cm_elbow_l');
  strut(Black, elL, [0.295, -0.185, 0.72], 0.105, 0.11, 0.025, 'cm_forearm_l', [0, 0, 1]);
  box(Black, [0.09, 0.09, 0.09], [0.27, -0.19, 0.70], null, 0.02, 'cm_hand_l');

  const sLoc = [0.245, -0.205, 0.70];
  const sRot = [-0.05, 0, -0.10];
  const sOuter = [
    [-0.065, 0, -0.32], [0.065, 0, -0.32], [0.145, 0, -0.17], [0.15, 0, 0.12],
    [0.125, 0, 0.27], [0, 0, 0.33], [-0.125, 0, 0.27], [-0.15, 0, 0.12], [-0.145, 0, -0.17],
  ];
  const shOuter = plate(Edge, sOuter, [0, 0.05, 0], 0, 'cm_shield_rim');
  place(shOuter, [1, 1, 1], sLoc, sRot);
  const shFace = plate(Crimson, sOuter.map((p) => [p[0] * 0.80, -0.014, p[2] * 0.80]), [0, 0.02, 0], 0, 'cm_shield_face');
  place(shFace, [1, 1, 1], sLoc, sRot);
  box(Gold, [0.042, 0.022, 0.42], [0.245, -0.228, 0.70], sRot, 0, 'cm_shield_cross_v');
  box(Gold, [0.175, 0.022, 0.042], [0.245, -0.228, 0.775], sRot, 0, 'cm_shield_cross_h');
  ico(Gold, [0.05, 0.026, 0.05], [0.245, -0.24, 0.775], sRot, 1, 'cm_shield_boss');
  for (const sx of [-1, 1]) {
    ico(Gold, [0.022, 0.016, 0.022], l2w(sLoc, sRot, [sx * 0.095, -0.02, 0.19]), sRot, 1, 'cm_shield_stud_t');
    ico(Gold, [0.022, 0.016, 0.022], l2w(sLoc, sRot, [sx * 0.09, -0.02, -0.23]), sRot, 1, 'cm_shield_stud_b');
  }

  // ---- Right arm (-X) + war lance with crimson pennon ----
  const shR = [-0.265, 0.0, 0.87];
  const elR = [-0.325, -0.05, 0.765];
  const handR = [-0.262, -0.22, 0.835];
  strut(Black, shR, elR, 0.115, 0.12, 0.028, 'cm_uparm_r', [0, 0, 1]);
  ico(Edge, [0.062, 0.062, 0.062], elR, null, 1, 'cm_elbow_r');
  strut(Black, elR, handR, 0.105, 0.11, 0.025, 'cm_forearm_r', [0, 0, 1]);
  strut(Edge, lerp3(elR, handR, 0.35), lerp3(elR, handR, 0.88), 0.118, 0.123, 0.02, 'cm_vambrace_r', [0, 0, 1]);
  box(Black, [0.095, 0.095, 0.095], [-0.262, -0.228, 0.835], null, 0.022, 'cm_hand_r');

  const lButt = [-0.33, 0.12, 0.42];
  const lBase = [-0.22, -0.345, 1.00];
  const lTip = [-0.205, -0.405, 1.05];
  cylBetween(Edge, 6, 0.021, 0.021, lButt, lBase, 'cm_lance_shaft');
  const bladeBase = [-0.229, -0.305, 0.955];
  cylBetween(Edge, 4, 0.058, 0.004, bladeBase, lTip, 'cm_lance_tip');
  shaftBand(Gold, lButt, lBase, 0.64, 0.05, 0.046, 8, 'cm_lance_guard');
  shaftBand(Gold, lButt, lBase, 0.80, 0.035, 0.043, 8, 'cm_lance_ring');
  cylBetween(Dark, 6, 0.028, 0.028, lerp3(lButt, lBase, 0.66), lerp3(lButt, lBase, 0.78), 'cm_lance_grip');
  // flowing crimson pennon streaming outward (-X) near the tip (front-facing sheet)
  const pA = lerp3(lButt, lBase, 0.82);
  const pB = lerp3(lButt, lBase, 0.93);
  plate(Crimson, [
    [pA[0], pA[1], pA[2]], [pB[0], pB[1], pB[2]],
    [pB[0] - 0.12, pB[1] + 0.03, pB[2] - 0.06], [pA[0] - 0.085, pA[1] + 0.055, pA[2] - 0.085],
  ], [0, 0.014, 0], 0, 'cm_lance_pennon');
  // pennon gold tail edge
  plate(Gold, [
    [pB[0] - 0.10, pB[1] + 0.029, pB[2] - 0.053], [pB[0] - 0.133, pB[1] + 0.031, pB[2] - 0.064],
    [pA[0] - 0.098, pA[1] + 0.055, pA[2] - 0.09], [pA[0] - 0.076, pA[1] + 0.054, pA[2] - 0.079],
  ], [0, 0.016, 0], 0, 'cm_pennon_trim');

  // ---- Horned, crowned gothic helm ----
  shape(Black, [0.20, 0.225, 0.16], [0, -0.015, 0.955], null, (c) => {
    if (c.z > 0) { c.x *= 0.86; c.y *= 0.90; }
  }, 0.04, 'cm_helm');
  box(Dark, [0.16, 0.02, 0.032], [0, -0.13, 0.972], null, 0, 'cm_visor_slit');
  box(Edge, [0.028, 0.024, 0.15], [0, -0.136, 0.965], null, 0.006, 'cm_nasal');
  for (const sx of [-1, 1]) {
    box(Dark, [0.018, 0.015, 0.016], [sx * 0.048, -0.128, 0.905], null, 0, 'cm_breath');
    box(Edge, [0.032, 0.05, 0.09], [sx * 0.092, -0.095, 0.93], null, 0.008, 'cm_cheek');
    // large wide-sweeping bull-demon horns curling up outside the crown
    const hb = [sx * 0.095, -0.012, 0.998];
    const hm = [sx * 0.228, 0.005, 0.988];
    const ht = [sx * 0.258, 0.028, 1.062];
    cylBetween(Horn, 5, 0.052, 0.038, hb, hm, 'cm_horn_a');
    cylBetween(Horn, 5, 0.038, 0.005, hm, ht, 'cm_horn_b');
  }
  cone(Gold, 8, 0.13, 0.122, 0.038, [0, -0.015, 1.022], null, 'cm_circlet');
  const crownAngles = [-68, -34, 0, 34, 68].map((d) => (d * Math.PI) / 180);
  for (const a of crownAngles) {
    cone(Gold, 4, 0.024, 0.002, 0.05, [0.104 * Math.sin(a), -0.015 - 0.108 * Math.cos(a), 1.04], null, 'cm_crown_spike');
  }
}

// ===========================================================================
// 3. mini_berserker — wild fur-clad orc barbarian, horned iron helm, bare
//    painted arms, raised roaring fist, huge double-bitted great axe.
// ===========================================================================

function buildBerserker() {
  const Skin = makeMat('BskSkin', '#7a9356', 0.70, 0.0);
  const Fur = makeMat('BskFur', '#4f3d2f', 0.95, 0.0);
  const Leather = makeMat('BskLeather', '#7a4e2a', 0.85, 0.0);
  const Iron = makeMat('BskIron', '#50565f', 0.45, 0.78);
  const Steel = makeMat('BskSteel', '#b6bec9', 0.30, 0.88);
  const Horn = makeMat('BskHorn', '#ddd0b0', 0.50, 0.05);
  const Paint = makeMat('BskPaint', '#e07a2a', 0.62, 0.0);

  // ---- Short thick legs, fur boots ----
  for (const sx of [-1, 1]) {
    shape(Fur, [0.20, 0.29, 0.15], [sx * 0.155, -0.03, 0.075], null, null, 0.04, 'bk_boot');
    ico(Fur, [0.115, 0.16, 0.06], [sx * 0.155, -0.01, 0.158], null, 1, 'bk_boot_cuff');
    shape(Leather, [0.175, 0.185, 0.23], [sx * 0.155, 0, 0.26], null, dTaperTop(1.05, 1.05), 0.03, 'bk_shin');
    ico(Steel, [0.062, 0.055, 0.055], [sx * 0.155, -0.092, 0.385], null, 1, 'bk_knee');
  }

  // ---- Hips, fur belt, pelt skirt ----
  shape(Leather, [0.39, 0.26, 0.13], [0, 0, 0.445], null, dTaperBot(0.95, 0.95), 0.028, 'bk_hips');
  box(Fur, [0.42, 0.29, 0.075], [0, 0, 0.505], null, 0.02, 'bk_belt');
  box(Steel, [0.095, 0.035, 0.085], [0, -0.15, 0.505], null, 0.012, 'bk_buckle');
  shape(Fur, [0.22, 0.055, 0.27], [0, -0.142, 0.35], [0.04, 0, 0], dTaperBot(0.70, 1), 0.022, 'bk_pelt_f');
  for (const sx of [-1, 1]) {
    shape(Fur, [0.11, 0.23, 0.20], [sx * 0.205, 0.0, 0.375], [0, sx * 0.22, 0], dTaperBot(0.8, 0.9), 0.026, 'bk_pelt_s');
  }
  shape(Fur, [0.26, 0.055, 0.28], [0, 0.205, 0.715], [0.28, 0, 0], dTaperBot(0.8, 1), 0.02, 'bk_pelt_back');

  // ---- Bare muscular torso, crossed straps, orange war paint ----
  shape(Skin, [0.48, 0.28, 0.35], [0, 0, 0.675], null, (c) => {
    if (c.z < 0) { c.x *= 0.70; c.y *= 0.84; } else { c.x *= 1.04; c.y *= 0.98; }
  }, 0.055, 'bk_torso');
  ico(Skin, [0.115, 0.055, 0.08], [0.11, -0.128, 0.76], null, 1, 'bk_pec_l');
  ico(Skin, [0.115, 0.055, 0.08], [-0.11, -0.128, 0.76], null, 1, 'bk_pec_r');
  strut(Leather, [0.195, -0.152, 0.82], [-0.155, -0.135, 0.53], 0.07, 0.03, 0.008, 'bk_strap_a', [0, 0, 1]);
  strut(Leather, [-0.195, -0.152, 0.82], [0.155, -0.135, 0.53], 0.07, 0.03, 0.008, 'bk_strap_b', [0, 0, 1]);
  ico(Steel, [0.055, 0.03, 0.055], [0, -0.158, 0.68], null, 1, 'bk_ring');
  ico(Iron, [0.028, 0.036, 0.028], [0, -0.162, 0.68], null, 1, 'bk_ring_pin');
  box(Paint, [0.07, 0.022, 0.034], [0.14, -0.142, 0.715], [0, 0.3, 0], 0, 'bk_paint_a');
  box(Paint, [0.07, 0.022, 0.034], [0.155, -0.136, 0.66], [0, 0.3, 0], 0, 'bk_paint_b');
  box(Paint, [0.065, 0.022, 0.034], [-0.145, -0.142, 0.71], [0, -0.3, 0], 0, 'bk_paint_c');
  box(Paint, [0.065, 0.022, 0.034], [-0.16, -0.136, 0.655], [0, -0.3, 0], 0, 'bk_paint_d');

  // ---- Huge shaggy fur mantle ----
  ico(Fur, [0.30, 0.14, 0.12], [0, 0.10, 0.845], null, 1, 'bk_fur_back');
  ico(Fur, [0.16, 0.175, 0.115], [0.235, 0.015, 0.85], null, 1, 'bk_fur_l');
  ico(Fur, [0.16, 0.175, 0.115], [-0.235, 0.015, 0.85], null, 1, 'bk_fur_r');
  ico(Fur, [0.115, 0.08, 0.085], [0.14, -0.10, 0.85], null, 1, 'bk_fur_fl');
  ico(Fur, [0.115, 0.08, 0.085], [-0.14, -0.10, 0.85], null, 1, 'bk_fur_fr');

  // ---- Head: green brute with horned iron helm, tusks, braided beard ----
  shape(Skin, [0.175, 0.175, 0.18], [0, -0.02, 0.915], null, null, 0.045, 'bk_head');
  shape(Skin, [0.15, 0.125, 0.09], [0, -0.07, 0.868], null, dTaperBot(0.86, 0.92), 0.03, 'bk_jaw');
  box(Skin, [0.05, 0.045, 0.05], [0, -0.118, 0.898], null, 0.012, 'bk_nose');
  for (const sx of [-1, 1]) {
    box(Paint, [0.032, 0.018, 0.018], [sx * 0.048, -0.111, 0.918], null, 0, 'bk_eye');
    cone(Horn, 4, 0.026, 0.004, 0.08, [sx * 0.062, -0.128, 0.89], [0, sx * 0.25, 0], 'bk_tusk');
  }
  // braided beard with bone beads
  shape(Fur, [0.145, 0.07, 0.13], [0, -0.15, 0.845], [0.10, 0, 0], dTaperBot(0.70, 1), 0.022, 'bk_beard');
  for (const sx of [-1, 1]) {
    strut(Fur, [sx * 0.048, -0.185, 0.80], [sx * 0.06, -0.198, 0.715], 0.05, 0.05, 0.014, 'bk_braid', [0, 1, 0]);
    cone(Horn, 6, 0.032, 0.032, 0.03, [sx * 0.058, -0.196, 0.74], null, 'bk_bead');
    box(Fur, [0.042, 0.042, 0.05], [sx * 0.062, -0.20, 0.695], [0.1, 0, 0], 0.01, 'bk_braid_tip');
  }
  // horned iron helm
  shape(Iron, [0.205, 0.215, 0.13], [0, -0.015, 0.965], null, (c) => {
    if (c.z > 0) { c.x *= 0.80; c.y *= 0.84; }
  }, 0.036, 'bk_helm');
  box(Steel, [0.212, 0.236, 0.036], [0, -0.015, 0.948], null, 0.012, 'bk_helm_band');
  box(Steel, [0.036, 0.22, 0.032], [0, -0.015, 1.03], null, 0.008, 'bk_helm_ridge');
  for (const sx of [-1, 1]) {
    ico(Steel, [0.02, 0.016, 0.02], [sx * 0.07, -0.136, 0.948], null, 1, 'bk_helm_rivet');
    const hb = [sx * 0.098, -0.015, 0.962];
    const hm = [sx * 0.185, -0.025, 0.955];
    const ht = [sx * 0.225, -0.05, 1.03];
    cylBetween(Horn, 5, 0.05, 0.034, hb, hm, 'bk_horn_a');
    cylBetween(Horn, 5, 0.034, 0.004, hm, ht, 'bk_horn_b');
  }

  // ---- Left arm (+X): raised roaring fist, orange war paint ----
  const shL = [0.25, 0.0, 0.80];
  const elL = [0.32, -0.10, 0.735];
  const fistL = [0.285, -0.265, 0.83];
  strut(Skin, shL, elL, 0.155, 0.15, 0.036, 'bk_uparm_l', [0, 0, 1]);
  ico(Skin, [0.085, 0.082, 0.085], [0.285, -0.05, 0.7675], null, 1, 'bk_bicep_l');
  strut(Paint, lerp3(shL, elL, 0.28), lerp3(shL, elL, 0.50), 0.168, 0.164, 0.016, 'bk_armband', [0, 0, 1]);
  ico(Skin, [0.07, 0.07, 0.07], elL, null, 1, 'bk_elbow_l');
  strut(Skin, elL, fistL, 0.13, 0.125, 0.028, 'bk_forearm_l', [0, 0, 1]);
  strut(Leather, lerp3(elL, fistL, 0.44), lerp3(elL, fistL, 0.94), 0.146, 0.14, 0.024, 'bk_bracer_l', [0, 0, 1]);
  ico(Skin, [0.078, 0.082, 0.078], fistL, null, 1, 'bk_fist_l');
  cone(Horn, 4, 0.02, 0.002, 0.06, [0.255, -0.33, 0.85], [1.5, 0, 0], 'bk_knuckle_a');
  cone(Horn, 4, 0.02, 0.002, 0.06, [0.31, -0.32, 0.845], [1.5, 0, 0], 'bk_knuckle_b');

  // ---- Right arm (-X): grips huge double-bitted axe ----
  const shR = [-0.25, 0.0, 0.80];
  const elR = [-0.315, -0.07, 0.685];
  const handR = [-0.243, -0.222, 0.60];
  strut(Skin, shR, elR, 0.155, 0.15, 0.036, 'bk_uparm_r', [0, 0, 1]);
  ico(Skin, [0.085, 0.082, 0.085], [-0.2825, -0.035, 0.7425], null, 1, 'bk_bicep_r');
  strut(Paint, lerp3(shR, elR, 0.30), lerp3(shR, elR, 0.50), 0.168, 0.164, 0.016, 'bk_armband_r', [0, 0, 1]);
  ico(Skin, [0.07, 0.07, 0.07], elR, null, 1, 'bk_elbow_r');
  strut(Skin, elR, handR, 0.13, 0.125, 0.028, 'bk_forearm_r', [0, 0, 1]);
  strut(Leather, lerp3(elR, handR, 0.42), lerp3(elR, handR, 0.95), 0.15, 0.145, 0.025, 'bk_bracer_r', [0, 0, 1]);
  ico(Skin, [0.07, 0.075, 0.072], [-0.243, -0.232, 0.60], null, 1, 'bk_hand_r');

  // ---- Great axe (haft leaning slightly outward on right side) ----
  const B = [-0.19, -0.205, 0.06];
  const T = [-0.27, -0.205, 0.94];
  cylBetween(Leather, 6, 0.03, 0.028, B, T, 'bk_haft');
  shaftBand(Iron, B, T, 0.22, 0.06, 0.037, 6, 'bk_haft_band_a');
  shaftBand(Iron, B, T, 0.68, 0.06, 0.037, 6, 'bk_haft_band_b');
  cone(Steel, 4, 0.036, 0.006, 0.09, [-0.196, -0.205, 0.085], [Math.PI, 0, 0], 'bk_haft_spike');
  const H = [-0.262, -0.205, 0.855];
  shape(Iron, [0.125, 0.085, 0.125], H, [0, -0.108, 0], null, 0.022, 'bk_axe_socket');
  cone(Steel, 4, 0.036, 0.003, 0.14, [T[0], -0.205, 0.985], null, 'bk_axe_top_spike');
  const by = -0.262;
  const rel = [[0.04, -0.085], [0.072, -0.148], [0.118, -0.125], [0.14, -0.05], [0.148, 0.0],
    [0.14, 0.05], [0.118, 0.125], [0.072, 0.148], [0.04, 0.085]];
  for (const sx of [1, -1]) {
    const pts = rel.map(([a, b]) => [H[0] + sx * a, by, H[2] + b]);
    plate(Steel, pts, [0, 0.057, 0], 0.008, 'bk_blade');
    const inlay = [[0.045, -0.072], [0.092, -0.085], [0.096, 0.0], [0.092, 0.085], [0.045, 0.072]]
      .map(([a, b]) => [H[0] + sx * a, by - 0.006, H[2] + b]);
    plate(Iron, inlay, [0, 0.008, 0], 0, 'bk_blade_inlay');
  }
}

// ===========================================================================
// 4. mini_ironbreaker — stout armored dwarf ironbreaker: horned full plate,
//    braided orange beard, tower shield + massive rune warhammer, red cape.
// ===========================================================================

function buildIronbreaker() {
  const Steel = makeMat('IbkSteel', '#8d95a1', 0.34, 0.85);
  const Bright = makeMat('IbkBright', '#c8ced7', 0.26, 0.90);
  const Dark = makeMat('IbkDark', '#3b3f47', 0.48, 0.70);
  const Gold = makeMat('IbkGold', '#d4a244', 0.32, 0.80);
  const Cloth = makeMat('IbkCloth', '#8a2622', 0.72, 0.02);
  const Beard = makeMat('IbkBeard', '#c96a2c', 0.80, 0.0);
  const Horn = makeMat('IbkHorn', '#ddd1b4', 0.50, 0.05);

  // ---- Short, thick armored legs ----
  for (const sx of [-1, 1]) {
    shape(Dark, [0.175, 0.25, 0.115], [sx * 0.14, -0.03, 0.0575], null, null, 0.03, 'ib_boot');
    box(Bright, [0.13, 0.055, 0.062], [sx * 0.14, -0.142, 0.052], null, 0.014, 'ib_toecap');
    shape(Steel, [0.165, 0.18, 0.235], [sx * 0.14, -0.005, 0.235], null, dTaperBot(0.88, 0.88), 0.032, 'ib_greave');
    shape(Bright, [0.12, 0.06, 0.10], [sx * 0.14, -0.088, 0.36], null, null, 0.02, 'ib_knee');
    ico(Gold, [0.024, 0.02, 0.024], [sx * 0.14, -0.122, 0.36], null, 1, 'ib_knee_stud');
    shape(Steel, [0.175, 0.20, 0.17], [sx * 0.14, 0, 0.42], null, null, 0.035, 'ib_thigh');
  }

  // ---- Wide faulds, tassets, belt, red tabard ----
  shape(Steel, [0.44, 0.31, 0.16], [0, 0, 0.545], null, dTaperBot(1.12, 1.08), 0.035, 'ib_fauld');
  for (const sx of [-1, 1]) {
    shape(Steel, [0.14, 0.26, 0.20], [sx * 0.225, 0, 0.465], [0, sx * 0.22, 0], dTaperBot(0.86, 0.92), 0.03, 'ib_tasset');
  }
  box(Dark, [0.42, 0.30, 0.065], [0, 0, 0.632], null, 0.018, 'ib_belt');
  box(Gold, [0.10, 0.04, 0.085], [0, -0.158, 0.632], null, 0.014, 'ib_buckle');
  box(Dark, [0.05, 0.044, 0.045], [0, -0.162, 0.632], null, 0, 'ib_buckle_inset');
  shape(Cloth, [0.14, 0.035, 0.26], [0, -0.175, 0.405], [-0.04, 0, 0], null, 0.01, 'ib_tabard');
  box(Gold, [0.135, 0.038, 0.028], [0, -0.177, 0.29], null, 0, 'ib_tabard_trim');
  box(Gold, [0.046, 0.038, 0.046], [0, -0.192, 0.43], [0, Math.PI / 4, 0], 0, 'ib_tabard_gem');

  // ---- Barrel cuirass, bright chest plate, gold emblems ----
  shape(Steel, [0.50, 0.34, 0.34], [0, 0, 0.785], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.86; } else { c.x *= 1.0; c.y *= 0.96; }
  }, 0.058, 'ib_cuirass');
  shape(Bright, [0.30, 0.06, 0.20], [0, -0.158, 0.805], null, dTaperBot(0.72, 1), 0.025, 'ib_chestplate');
  box(Gold, [0.072, 0.03, 0.072], [0, -0.191, 0.80], [0, Math.PI / 4, 0], 0, 'ib_emblem');
  box(Dark, [0.036, 0.034, 0.036], [0, -0.194, 0.80], [0, Math.PI / 4, 0], 0, 'ib_emblem_core');
  for (const sx of [-1, 1]) {
    ico(Gold, [0.026, 0.022, 0.026], [sx * 0.115, -0.183, 0.865], null, 1, 'ib_chest_rivet');
  }
  cone(Steel, 8, 0.14, 0.12, 0.07, [0, 0, 0.965], null, 'ib_gorget');
  cone(Gold, 8, 0.147, 0.147, 0.022, [0, 0, 0.94], null, 'ib_gorget_ring');

  // ---- Huge layered pauldrons ----
  for (const sx of [-1, 1]) {
    shape(Steel, [0.23, 0.285, 0.16], [sx * 0.27, 0, 0.91], [0, sx * 0.22, 0], dTaperBot(0.82, 0.88), 0.048, 'ib_pauldron');
    shape(Bright, [0.17, 0.25, 0.085], [sx * 0.30, 0, 0.835], [0, sx * 0.45, 0], dTaperBot(0.85, 0.9), 0.028, 'ib_pauldron_lame');
    ico(Gold, [0.03, 0.026, 0.03], [sx * 0.25, -0.143, 0.915], null, 1, 'ib_pauldron_stud');
  }

  // ---- Short red cape with gold hem ----
  shape(Cloth, [0.36, 0.06, 0.24], [0, 0.19, 0.84], [0.32, 0, 0], dTaperTop(0.86, 1), 0.016, 'ib_cape1');
  shape(Cloth, [0.40, 0.055, 0.26], [0, 0.27, 0.68], [0.55, 0, 0], dTaperBot(1.04, 1), 0.014, 'ib_cape2');
  shape(Cloth, [0.34, 0.05, 0.17], [0, 0.325, 0.52], [0.40, 0, 0], dTaperBot(0.92, 1), 0.012, 'ib_cape3');
  box(Gold, [0.33, 0.056, 0.028], [0, 0.352, 0.452], [0.40, 0, 0], 0, 'ib_cape_hem');

  // ---- Left arm (+X) + tower shield ----
  const shL = [0.27, 0.0, 0.895];
  const elL = [0.325, -0.05, 0.78];
  strut(Steel, shL, elL, 0.125, 0.13, 0.03, 'ib_uparm_l', [0, 0, 1]);
  ico(Bright, [0.068, 0.068, 0.068], elL, null, 1, 'ib_elbow_l');
  strut(Steel, elL, [0.30, -0.19, 0.76], 0.115, 0.12, 0.026, 'ib_forearm_l', [0, 0, 1]);
  box(Dark, [0.095, 0.095, 0.095], [0.288, -0.20, 0.75], null, 0.022, 'ib_hand_l');

  const sLoc = [0.245, -0.225, 0.70];
  const sRot = [-0.04, 0, -0.10];
  const sOuter = [
    [-0.07, 0, -0.33], [0.07, 0, -0.33], [0.145, 0, -0.18], [0.15, 0, 0.15],
    [0.15, 0, 0.29], [-0.15, 0, 0.29], [-0.15, 0, 0.15], [-0.145, 0, -0.18],
  ];
  const shOuter = plate(Steel, sOuter, [0, 0.055, 0], 0, 'ib_shield_rim');
  place(shOuter, [1, 1, 1], sLoc, sRot);
  const shFace = plate(Dark, sOuter.map((p) => [p[0] * 0.80, -0.015, p[2] * 0.80]), [0, 0.02, 0], 0, 'ib_shield_face');
  place(shFace, [1, 1, 1], sLoc, sRot);
  box(Gold, [0.055, 0.024, 0.46], [0.245, -0.247, 0.70], sRot, 0, 'ib_shield_band_v');
  box(Gold, [0.19, 0.024, 0.05], [0.245, -0.247, 0.77], sRot, 0, 'ib_shield_band_h');
  ico(Bright, [0.062, 0.03, 0.062], [0.245, -0.258, 0.77], sRot, 1, 'ib_shield_boss');
  box(Bright, [0.30, 0.06, 0.04], [0.245, -0.212, 0.975], sRot, 0, 'ib_shield_topband');
  for (const sx of [-1, 1]) {
    ico(Gold, [0.022, 0.016, 0.022], l2w(sLoc, sRot, [sx * 0.095, -0.02, 0.22]), sRot, 1, 'ib_shield_stud_t');
    ico(Gold, [0.022, 0.016, 0.022], l2w(sLoc, sRot, [sx * 0.085, -0.02, -0.25]), sRot, 1, 'ib_shield_stud_b');
  }

  // ---- Right arm (-X) + massive rune warhammer ----
  const shR = [-0.27, 0.0, 0.895];
  const elR = [-0.33, -0.05, 0.79];
  const handR = [-0.268, -0.235, 0.80];
  strut(Steel, shR, elR, 0.125, 0.13, 0.03, 'ib_uparm_r', [0, 0, 1]);
  ico(Bright, [0.068, 0.068, 0.068], elR, null, 1, 'ib_elbow_r');
  strut(Steel, elR, handR, 0.115, 0.12, 0.026, 'ib_forearm_r', [0, 0, 1]);
  box(Dark, [0.10, 0.10, 0.10], [-0.268, -0.235, 0.80], null, 0.024, 'ib_hand_r');

  const hx = -0.268, hy = -0.19;
  cylBetween(Dark, 6, 0.03, 0.03, [hx, hy, 0.14], [hx, hy, 0.92], 'ib_haft');
  for (const z of [0.42, 0.68]) {
    cylBetween(Gold, 6, 0.04, 0.04, [hx, hy, z - 0.016], [hx, hy, z + 0.016], 'ib_haft_ring');
  }
  cone(Steel, 6, 0.036, 0.036, 0.045, [hx, hy, 0.135], null, 'ib_haft_cap');
  box(Dark, [0.17, 0.17, 0.17], [hx, hy, 0.955], null, 0.022, 'ib_hammer_core');
  shape(Bright, [0.075, 0.19, 0.185], [hx - 0.095, hy, 0.955], null, null, 0.018, 'ib_hammer_face_l');
  shape(Bright, [0.075, 0.19, 0.185], [hx + 0.095, hy, 0.955], null, null, 0.018, 'ib_hammer_face_r');
  box(Bright, [0.15, 0.12, 0.03], [hx, hy, 1.028], null, 0.01, 'ib_hammer_cap');
  ico(Gold, [0.04, 0.026, 0.046], [hx, hy - 0.088, 0.955], null, 1, 'ib_hammer_rune');
  box(Gold, [0.03, 0.03, 0.05], [hx - 0.095, hy - 0.098, 0.955], null, 0, 'ib_hammer_inlay_l');
  box(Gold, [0.03, 0.03, 0.05], [hx + 0.095, hy - 0.098, 0.955], null, 0, 'ib_hammer_inlay_r');

  // ---- Horned full-plate helm with braided orange beard ----
  shape(Steel, [0.22, 0.23, 0.18], [0, -0.02, 0.95], null, (c) => {
    if (c.z > 0) { c.x *= 0.86; c.y *= 0.90; }
  }, 0.044, 'ib_helm');
  box(Gold, [0.232, 0.248, 0.034], [0, -0.02, 0.962], null, 0.012, 'ib_helm_band');
  box(Dark, [0.17, 0.02, 0.03], [0, -0.142, 0.995], null, 0, 'ib_visor_slit');
  for (const sx of [-1, 1]) {
    box(Bright, [0.03, 0.016, 0.018], [sx * 0.048, -0.146, 0.995], null, 0, 'ib_eye');
    ico(Gold, [0.02, 0.02, 0.02], [sx * 0.088, -0.148, 0.957], null, 1, 'ib_cheek_rivet');
  }
  box(Bright, [0.03, 0.025, 0.15], [0, -0.146, 0.965], null, 0.006, 'ib_nasal');
  box(Gold, [0.035, 0.24, 0.03], [0, -0.02, 1.038], null, 0.008, 'ib_helm_crest');
  for (const sx of [-1, 1]) {
    const hb = [sx * 0.095, -0.025, 0.995];
    const hm = [sx * 0.165, -0.03, 1.025];
    const ht = [sx * 0.168, -0.06, 1.07];
    cylBetween(Horn, 5, 0.05, 0.036, hb, hm, 'ib_horn_a');
    cylBetween(Horn, 5, 0.036, 0.004, hm, ht, 'ib_horn_b');
  }
  // beard flowing out from under the helm over the chest plate
  shape(Beard, [0.17, 0.08, 0.15], [0, -0.195, 0.875], [0.10, 0, 0], dTaperBot(0.75, 1), 0.026, 'ib_beard');
  for (const sx of [-1, 1]) {
    strut(Beard, [sx * 0.055, -0.208, 0.83], [sx * 0.07, -0.218, 0.72], 0.055, 0.055, 0.016, 'ib_braid', [0, 1, 0]);
    cylBetween(Gold, 6, 0.04, 0.04, [sx * 0.0685, -0.2165, 0.737], [sx * 0.0705, -0.2185, 0.767], 'ib_bead');
    box(Beard, [0.05, 0.05, 0.055], [sx * 0.072, -0.22, 0.70], [0.08, 0, 0], 0.012, 'ib_braid_tip');
  }
}

// ===========================================================================
// 5. mini_goblin_shaman — small hunched goblin shaman, bone skull mask,
//    bone/feather headdress, ragged robes, totem skull staff with glowing
//    green charm + glowing hand orb.
// ===========================================================================

function buildGoblinShaman() {
  const Skin = makeMat('GobSkin', '#7da557', 0.72, 0.0);
  const Robe = makeMat('GobRobe', '#4c6036', 0.86, 0.0);
  const Rag = makeMat('GobRag', '#393125', 0.92, 0.0);
  const Bone = makeMat('GobBone', '#e4d9bd', 0.52, 0.04);
  const Wood = makeMat('GobWood', '#5e4129', 0.82, 0.0);
  const Glow = makeMat('GobGlow', '#7fc92a', 0.30, 0.0, '#7fd426', 1.5);
  const Red = makeMat('GobRed', '#b8402c', 0.72, 0.0);

  // ---- Feet with bone toe-claws peeking out from the ragged hem ----
  for (const sx of [-1, 1]) {
    shape(Rag, [0.125, 0.21, 0.08], [sx * 0.10, -0.13, 0.04], null, null, 0.022, 'gb_foot');
    for (const dx of [-0.032, 0.032]) {
      cone(Bone, 4, 0.022, 0.003, 0.065, [sx * 0.10 + dx, -0.25, 0.035], [1.45, 0, 0], 'gb_toe_claw');
    }
  }

  // ---- Flared ragged robe skirt + tattered hem ----
  cone(Robe, 10, 0.255, 0.13, 0.45, [0, 0.01, 0.285], null, 'gb_skirt', [1, 0.85, 1]);
  for (let i = 0; i < 6; i++) {
    const ang = (i / 6) * Math.PI * 2 + Math.PI / 6;
    cone(Rag, 4, 0.06, 0.0, 0.13, [Math.cos(ang) * 0.225, 0.01 + Math.sin(ang) * 0.19, 0.105],
      [Math.PI, 0, 0], 'gb_tatter');
  }
  // front rag tabard + red tribal stripe
  const tabLoc = [0, -0.18, 0.35];
  const tabRot = [-0.405, 0, 0];
  shape(Rag, [0.125, 0.03, 0.28], tabLoc, tabRot, null, 0.01, 'gb_tabard');
  box(Red, [0.058, 0.02, 0.11], l2w(tabLoc, tabRot, [0, -0.018, 0.0]), tabRot, 0, 'gb_tabard_glyph');
  box(Red, [0.10, 0.02, 0.024], l2w(tabLoc, tabRot, [0, -0.018, -0.075]), tabRot, 0, 'gb_tabard_bar');
  // rope belt + bone charms + hip skull
  cone(Wood, 8, 0.165, 0.165, 0.045, [0, 0.005, 0.535], null, 'gb_belt', [1, 0.85, 1]);
  for (const x of [-0.06, 0, 0.06]) {
    cone(Bone, 4, 0.004, 0.022, 0.07, [x, -0.16, 0.49], null, 'gb_belt_charm');
  }
  ico(Bone, [0.048, 0.042, 0.048], [0.155, -0.10, 0.50], null, 1, 'gb_hip_skull');
  box(Rag, [0.022, 0.02, 0.02], [0.185, -0.132, 0.505], null, 0, 'gb_hip_skull_eye_a');
  box(Rag, [0.022, 0.02, 0.02], [0.135, -0.142, 0.505], null, 0, 'gb_hip_skull_eye_b');

  // ---- Hunched torso, hump, ragged shoulder mantle, bone studs, fangs ----
  cone(Robe, 8, 0.15, 0.18, 0.28, [0, -0.03, 0.63], [0.30, 0, 0], 'gb_torso', [1, 0.82, 1]);
  ico(Rag, [0.19, 0.165, 0.15], [0, 0.105, 0.795], null, 1, 'gb_hump');
  shape(Rag, [0.40, 0.26, 0.075], [0, 0.025, 0.80], [0.16, 0, 0], null, 0.02, 'gb_mantle');
  for (const sx of [-1, 1]) {
    cone(Bone, 4, 0.03, 0.003, 0.10, [sx * 0.175, 0.0, 0.855], [0, sx * 0.45, 0], 'gb_shoulder_bone');
  }
  for (const x of [-0.075, -0.025, 0.025, 0.075]) {
    cone(Bone, 4, 0.004, 0.02, 0.07, [x, -0.214, 0.762], null, 'gb_fang');
  }

  // ---- Big goblin head, pointy ears, bone skull mask with glowing eyes ----
  shape(Skin, [0.18, 0.18, 0.17], [0, -0.075, 0.895], null, null, 0.045, 'gb_head');
  for (const sx of [-1, 1]) {
    cone(Skin, 4, 0.05, 0.004, 0.17, [sx * 0.135, -0.045, 0.915], [0, sx * 1.2, 0], 'gb_ear');
  }
  shape(Bone, [0.175, 0.05, 0.145], [0, -0.16, 0.90], null, null, 0.026, 'gb_mask');
  shape(Bone, [0.185, 0.045, 0.04], [0, -0.175, 0.958], [0.3, 0, 0], null, 0.012, 'gb_mask_brow');
  for (const sx of [-1, 1]) {
    ico(Glow, [0.032, 0.02, 0.028], [sx * 0.05, -0.213, 0.925], null, 1, 'gb_mask_eye');
  }
  box(Bone, [0.036, 0.04, 0.065], [0, -0.226, 0.895], null, 0.01, 'gb_mask_nose');
  box(Rag, [0.10, 0.022, 0.026], [0, -0.218, 0.865], null, 0, 'gb_mask_mouth');
  shape(Bone, [0.13, 0.05, 0.055], [0, -0.17, 0.842], null, null, 0.016, 'gb_mask_jaw');
  for (const sx of [-1, 1]) {
    cone(Bone, 4, 0.03, 0.004, 0.07, [sx * 0.05, -0.224, 0.872], [Math.PI, 0, 0], 'gb_mask_fang');
  }

  // ---- Bone antlers + feather headdress ----
  for (const sx of [-1, 1]) {
    const b0 = [sx * 0.07, -0.055, 0.965];
    const b1 = [sx * 0.125, -0.045, 1.0];
    const b2 = [sx * 0.15, -0.065, 1.04];
    cylBetween(Bone, 4, 0.032, 0.022, b0, b1, 'gb_antler_a');
    cylBetween(Bone, 4, 0.022, 0.003, b1, b2, 'gb_antler_b');
  }
  box(Red, [0.075, 0.03, 0.14], [0, 0.012, 0.992], [-0.55, 0, 0], 0.012, 'gb_feather_c');
  for (const sx of [-1, 1]) {
    box(Bone, [0.045, 0.028, 0.115], [sx * 0.088, 0.035, 0.978], [-0.62, 0, sx * 0.32], 0.01, 'gb_feather_s');
    box(Red, [0.05, 0.026, 0.11], [sx * 0.058, 0.062, 0.972], [-0.85, 0, sx * 0.24], 0.01, 'gb_feather_b');
  }

  // ---- Left arm (+X): grips totem staff ----
  const shL = [0.165, 0.0, 0.765];
  const elL = [0.255, -0.105, 0.665];
  const handL = [0.21, -0.238, 0.70];
  strut(Robe, shL, elL, 0.095, 0.095, 0.02, 'gb_sleeve_l', [0, 0, 1]);
  strut(Skin, elL, handL, 0.062, 0.062, 0.015, 'gb_forearm_l', [0, 0, 1]);
  strut(Bone, lerp3(elL, handL, 0.52), lerp3(elL, handL, 0.66), 0.076, 0.076, 0.008, 'gb_bracelet_l', [0, 0, 1]);
  ico(Skin, [0.052, 0.054, 0.054], [0.21, -0.248, 0.70], null, 1, 'gb_hand_l');

  // ---- Right arm (-X): raised open palm with glowing spirit charm ----
  const shR = [-0.165, 0.0, 0.765];
  const elR = [-0.26, -0.075, 0.675];
  const handR = [-0.25, -0.235, 0.755];
  strut(Robe, shR, elR, 0.095, 0.095, 0.02, 'gb_sleeve_r', [0, 0, 1]);
  strut(Skin, elR, handR, 0.062, 0.062, 0.015, 'gb_forearm_r', [0, 0, 1]);
  strut(Bone, lerp3(elR, handR, 0.52), lerp3(elR, handR, 0.66), 0.076, 0.076, 0.008, 'gb_bracelet_r', [0, 0, 1]);
  ico(Skin, [0.052, 0.054, 0.054], [-0.25, -0.245, 0.765], null, 1, 'gb_hand_r');
  ico(Glow, [0.046, 0.046, 0.05], [-0.25, -0.285, 0.83], null, 1, 'gb_hand_orb');
  for (const dx of [-0.06, 0.06]) {
    ico(Bone, [0.022, 0.022, 0.026], [-0.25 + dx, -0.275, 0.792], null, 1, 'gb_orb_charm');
  }

  // ---- Totem / bone staff with glowing charm ----
  const SB = [0.185, -0.195, 0.035];
  const ST = [0.225, -0.25, 0.90];
  cylBetween(Wood, 6, 0.021, 0.023, SB, ST, 'gb_staff');
  shaftBand(Bone, SB, ST, 0.28, 0.05, 0.032, 6, 'gb_staff_band_a');
  shaftBand(Bone, SB, ST, 0.58, 0.05, 0.032, 6, 'gb_staff_band_b');
  // red cloth strip fluttering off the staff
  const rp = lerp3(SB, ST, 0.45);
  plate(Red, [
    [rp[0] + 0.025, rp[1], rp[2] + 0.05], [rp[0] + 0.025, rp[1], rp[2] - 0.02],
    [rp[0] + 0.115, rp[1] + 0.02, rp[2] - 0.05], [rp[0] + 0.11, rp[1] + 0.02, rp[2] + 0.02],
  ], [0, 0.012, 0], 0, 'gb_staff_ribbon');
  // totem beast skull
  ico(Bone, [0.072, 0.078, 0.075], [0.228, -0.252, 0.945], null, 1, 'gb_totem_skull');
  shape(Bone, [0.055, 0.07, 0.055], [0.228, -0.308, 0.925], null, null, 0.014, 'gb_totem_snout');
  for (const sx of [-1, 1]) {
    ico(Glow, [0.018, 0.014, 0.02], [0.228 + sx * 0.032, -0.325, 0.955], null, 1, 'gb_totem_eye');
    cylBetween(Bone, 4, 0.026, 0.003, [0.228 + sx * 0.06, -0.25, 0.985], [0.228 + sx * 0.115, -0.265, 1.032], 'gb_totem_horn');
    ico(Bone, [0.022, 0.022, 0.026], [0.228 + sx * 0.04, -0.245, 0.862], null, 1, 'gb_staff_charm');
  }
  ico(Glow, [0.042, 0.042, 0.042], [0.228, -0.262, 1.016], null, 1, 'gb_totem_orb');

  // ---- Ragged back cape strips ----
  shape(Rag, [0.30, 0.05, 0.56], [0, 0.185, 0.50], [0.14, 0, 0], null, 0.012, 'gb_cape');
  shape(Rag, [0.16, 0.045, 0.34], [0.085, 0.235, 0.38], [0.18, 0, 0.08], null, 0.01, 'gb_cape_l');
  shape(Rag, [0.14, 0.045, 0.28], [-0.09, 0.225, 0.42], [0.16, 0, -0.10], null, 0.01, 'gb_cape_r');
}

// ===========================================================================
// 6. mini_frost_warden — ice-armored sentinel: pale blue/steel plate, white
//    fur mantle + crest, long blue cloak, crystal spear + round ice shield.
// ===========================================================================

function buildFrostWarden() {
  const Steel = makeMat('FwdSteel', '#b4d0e4', 0.34, 0.65);
  const Deep = makeMat('FwdDeep', '#3b5f88', 0.55, 0.42);
  const Ice = makeMat('FwdIce', '#a9dcfa', 0.14, 0.10, '#7cc8ff', 0.8);
  const Fur = makeMat('FwdFur', '#e6eef2', 0.92, 0.0);
  const Cloth = makeMat('FwdCloth', '#2f5480', 0.78, 0.0);
  const Dark = makeMat('FwdDark', '#1e2a36', 0.58, 0.30);
  const Silver = makeMat('FwdSilver', '#dbe6ef', 0.26, 0.88);

  // ---- Legs: fur-cuffed boots, ice-blue greaves, silver knees ----
  for (const sx of [-1, 1]) {
    shape(Deep, [0.155, 0.18, 0.24], [sx * 0.115, 0, 0.455], null, dTaperTop(1.05, 1.05), 0.032, 'fw_thigh');
    shape(Steel, [0.135, 0.15, 0.25], [sx * 0.115, -0.005, 0.21], null, dTaperBot(0.84, 0.84), 0.03, 'fw_greave');
    ico(Steel, [0.075, 0.07, 0.068], [sx * 0.115, -0.075, 0.34], null, 1, 'fw_knee');
    ico(Ice, [0.028, 0.024, 0.03], [sx * 0.115, -0.138, 0.345], null, 1, 'fw_knee_gem');
    ico(Fur, [0.098, 0.11, 0.062], [sx * 0.115, -0.005, 0.15], null, 1, 'fw_boot_fur');
    shape(Deep, [0.15, 0.235, 0.10], [sx * 0.115, -0.03, 0.05], null, null, 0.028, 'fw_boot');
    box(Silver, [0.11, 0.055, 0.055], [sx * 0.115, -0.142, 0.047], null, 0.014, 'fw_toecap');
  }

  // ---- Faulds, tassets, belt, blue tabard with ice diamond ----
  shape(Steel, [0.35, 0.26, 0.13], [0, 0, 0.585], null, dTaperBot(1.14, 1.10), 0.03, 'fw_fauld');
  for (const sx of [-1, 1]) {
    shape(Deep, [0.13, 0.23, 0.19], [sx * 0.205, 0, 0.50], [0, sx * 0.2, 0], dTaperBot(0.86, 0.92), 0.026, 'fw_tasset');
  }
  box(Dark, [0.345, 0.256, 0.055], [0, 0, 0.654], null, 0.015, 'fw_belt');
  ico(Ice, [0.042, 0.028, 0.048], [0, -0.136, 0.654], null, 1, 'fw_buckle');
  shape(Cloth, [0.17, 0.03, 0.32], [0, -0.155, 0.435], null, dTaperTop(0.92, 1), 0.008, 'fw_tabard');
  box(Silver, [0.165, 0.034, 0.028], [0, -0.157, 0.29], null, 0, 'fw_tabard_trim');
  box(Ice, [0.05, 0.036, 0.05], [0, -0.174, 0.48], [0, Math.PI / 4, 0], 0, 'fw_tabard_gem');
  shape(Cloth, [0.20, 0.03, 0.28], [0, 0.15, 0.44], null, dTaperTop(0.94, 1), 0.008, 'fw_tabard_b');
  box(Silver, [0.19, 0.034, 0.026], [0, 0.152, 0.31], null, 0, 'fw_tabard_btrim');

  // ---- Breastplate, silver chest ridge, ice core gem, gorget ----
  shape(Steel, [0.40, 0.27, 0.29], [0, 0, 0.80], null, (c) => {
    if (c.z < 0) { c.x *= 0.78; c.y *= 0.86; } else { c.x *= 1.04; c.y *= 1.0; }
  }, 0.045, 'fw_breastplate');
  shape(Silver, [0.22, 0.05, 0.16], [0, -0.14, 0.845], [0.10, 0, 0], dTaperBot(0.7, 1), 0.02, 'fw_chest_ridge');
  ico(Ice, [0.045, 0.028, 0.058], [0, -0.164, 0.82], null, 1, 'fw_core_gem');
  cone(Silver, 8, 0.115, 0.10, 0.07, [0, 0, 0.955], null, 'fw_gorget');

  // ---- White fur mantle ----
  ico(Fur, [0.29, 0.14, 0.105], [0, 0.075, 0.905], null, 1, 'fw_fur_back');
  ico(Fur, [0.155, 0.165, 0.11], [0.20, 0.01, 0.90], null, 1, 'fw_fur_l');
  ico(Fur, [0.155, 0.165, 0.11], [-0.20, 0.01, 0.90], null, 1, 'fw_fur_r');
  ico(Fur, [0.115, 0.08, 0.085], [0.13, -0.095, 0.885], null, 1, 'fw_fur_fl');
  ico(Fur, [0.115, 0.08, 0.085], [-0.13, -0.095, 0.885], null, 1, 'fw_fur_fr');
  shape(Fur, [0.28, 0.06, 0.16], [0, 0.18, 0.835], [0.35, 0, 0], null, 0.02, 'fw_fur_drape');

  // ---- Sleek ice-blue pauldrons with crystal shards ----
  for (const sx of [-1, 1]) {
    shape(Steel, [0.20, 0.24, 0.125], [sx * 0.262, 0, 0.925], [0, sx * 0.24, 0], dTaperBot(0.82, 0.88), 0.036, 'fw_pauldron');
    cone(Ice, 4, 0.032, 0.003, 0.11, [sx * 0.30, 0.0, 0.995], [0, sx * 0.45, 0], 'fw_pauldron_ice');
    ico(Silver, [0.026, 0.022, 0.026], [sx * 0.25, -0.123, 0.92], null, 1, 'fw_pauldron_stud');
  }

  // ---- Long deep-blue cloak with silver hem ----
  shape(Cloth, [0.36, 0.06, 0.26], [0, 0.19, 0.83], [0.30, 0, 0], dTaperTop(0.86, 1), 0.016, 'fw_cloak1');
  shape(Cloth, [0.39, 0.055, 0.28], [0, 0.265, 0.64], [0.52, 0, 0], dTaperBot(1.05, 1), 0.014, 'fw_cloak2');
  shape(Cloth, [0.35, 0.05, 0.22], [0, 0.315, 0.425], [0.28, 0, 0], dTaperBot(0.93, 1), 0.012, 'fw_cloak3');
  box(Silver, [0.325, 0.056, 0.028], [0, 0.346, 0.32], [0.28, 0, 0], 0, 'fw_cloak_hem');

  // ---- Left arm (+X) + round ice shield ----
  const shL = [0.255, 0.0, 0.875];
  const elL = [0.31, -0.05, 0.765];
  const handL = [0.295, -0.195, 0.755];
  strut(Steel, shL, elL, 0.11, 0.115, 0.028, 'fw_uparm_l', [0, 0, 1]);
  ico(Silver, [0.058, 0.058, 0.058], elL, null, 1, 'fw_elbow_l');
  strut(Deep, elL, handL, 0.10, 0.105, 0.024, 'fw_forearm_l', [0, 0, 1]);
  box(Deep, [0.085, 0.085, 0.085], [0.295, -0.21, 0.75], null, 0.02, 'fw_hand_l');
  const sc = [0.222, -0.235, 0.735];
  cone(Silver, 10, 0.185, 0.175, 0.05, [sc[0], sc[1], sc[2]], [Math.PI / 2, 0, 0], 'fw_shield_rim');
  cone(Deep, 10, 0.15, 0.135, 0.028, [sc[0], sc[1] - 0.035, sc[2]], [Math.PI / 2, 0, 0], 'fw_shield_face');
  ico(Ice, [0.075, 0.045, 0.075], [sc[0], sc[1] - 0.058, sc[2]], null, 1, 'fw_shield_boss');
  for (const [dx, dz] of [[0.105, 0], [-0.105, 0], [0, 0.105], [0, -0.105]]) {
    ico(Silver, [0.022, 0.018, 0.022], [sc[0] + dx, sc[1] - 0.048, sc[2] + dz], null, 1, 'fw_shield_stud');
  }

  // ---- Right arm (-X) + crystal spear ----
  const shR = [-0.255, 0.0, 0.875];
  const elR = [-0.325, -0.05, 0.775];
  const handR = [-0.25, -0.22, 0.85];
  strut(Steel, shR, elR, 0.11, 0.115, 0.028, 'fw_uparm_r', [0, 0, 1]);
  ico(Silver, [0.058, 0.058, 0.058], elR, null, 1, 'fw_elbow_r');
  strut(Deep, elR, handR, 0.10, 0.105, 0.024, 'fw_forearm_r', [0, 0, 1]);
  box(Deep, [0.09, 0.09, 0.09], [-0.25, -0.228, 0.85], null, 0.022, 'fw_hand_r');

  const SB = [-0.30, 0.16, 0.36];
  const ST = [-0.243, -0.24, 0.895];
  cylBetween(Deep, 6, 0.021, 0.021, SB, ST, 'fw_spear_shaft');
  shaftBand(Silver, SB, ST, 0.0, 0.06, 0.028, 6, 'fw_spear_butt');
  shaftBand(Silver, SB, ST, 0.40, 0.05, 0.03, 6, 'fw_spear_band_a');
  shaftBand(Silver, SB, ST, 0.86, 0.06, 0.032, 6, 'fw_spear_band_b');
  // crystal blade + side shards
  const C0 = [-0.248, -0.235, 0.888];
  const C1 = [-0.222, -0.388, 1.052];
  cylBetween(Ice, 4, 0.06, 0.004, C0, C1, 'fw_spear_crystal');
  ico(Silver, [0.048, 0.048, 0.048], [-0.245, -0.228, 0.883], null, 1, 'fw_spear_collar');
  cylBetween(Ice, 4, 0.03, 0.003, [-0.252, -0.25, 0.915], [-0.315, -0.262, 0.975], 'fw_spear_shard_a');
  cylBetween(Ice, 4, 0.028, 0.003, [-0.24, -0.26, 0.93], [-0.19, -0.275, 1.005], 'fw_spear_shard_b');
  // small blue cloth ribbon on the shaft
  const rp = lerp3(SB, ST, 0.62);
  plate(Cloth, [
    [rp[0] - 0.015, rp[1] - 0.015, rp[2] + 0.045], [rp[0] - 0.015, rp[1] - 0.015, rp[2] - 0.045],
    [rp[0] - 0.11, rp[1] + 0.02, rp[2] - 0.10], [rp[0] - 0.10, rp[1] + 0.02, rp[2] - 0.0],
  ], [0, 0.012, 0], 0, 'fw_spear_ribbon');

  // ---- Full ice-blue helm: glowing visor eyes, silver nasal, ice gem, fur crest ----
  shape(Steel, [0.185, 0.21, 0.155], [0, -0.02, 0.95], null, (c) => {
    if (c.z > 0) { c.x *= 0.86; c.y *= 0.90; }
  }, 0.038, 'fw_helm');
  box(Dark, [0.155, 0.02, 0.03], [0, -0.128, 0.962], null, 0, 'fw_visor_slit');
  for (const sx of [-1, 1]) {
    box(Ice, [0.032, 0.016, 0.018], [sx * 0.043, -0.14, 0.962], null, 0, 'fw_visor_eye');
    box(Dark, [0.016, 0.014, 0.014], [sx * 0.046, -0.122, 0.905], null, 0, 'fw_helm_vent');
  }
  box(Silver, [0.026, 0.022, 0.135], [0, -0.132, 0.955], null, 0.006, 'fw_nasal');
  ico(Ice, [0.03, 0.025, 0.042], [0, -0.122, 1.0], null, 1, 'fw_brow_gem');
  ico(Fur, [0.06, 0.085, 0.045], [0, -0.005, 1.008], null, 1, 'fw_crest_a');
  ico(Fur, [0.06, 0.085, 0.045], [0, 0.07, 0.998], null, 1, 'fw_crest_b');
  ico(Fur, [0.055, 0.08, 0.04], [0, 0.14, 0.975], null, 1, 'fw_crest_c');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 28;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 512;
  C.scene.render.resolution_y = 512;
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
  ground.name = 'MiniQaGround';
  const gm = makeMat('MiniQaGroundMat', '#2c3440', 0.92, 0.0);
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

async function finalizeAndExport(key, name) {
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
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < 0.92 || mx[2] > 1.08) throw new Error(`${name}: height ${mx[2].toFixed(4)} outside 0.92-1.08`);
  const maxAbs = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (maxAbs > 0.42) throw new Error(`${name}: footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  if (exp.gltf && exp.gltf.triangles > 2800) throw new Error(`${name}: exported glb over triangle budget (${exp.gltf.triangles})`);
  if (exp.gltf && exp.gltf.materials > 7) throw new Error(`${name}: exported glb over material budget (${exp.gltf.materials})`);
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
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
    path: `${QA_DIR}/sheet_mini_${key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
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
  { key: 'trial_reaver', name: 'mini_trial_reaver', fn: buildTrialReaver },
  { key: 'trial_commander', name: 'mini_trial_commander', fn: buildTrialCommander },
  { key: 'berserker', name: 'mini_berserker', fn: buildBerserker },
  { key: 'ironbreaker', name: 'mini_ironbreaker', fn: buildIronbreaker },
  { key: 'goblin_shaman', name: 'mini_goblin_shaman', fn: buildGoblinShaman },
  { key: 'frost_warden', name: 'mini_frost_warden', fn: buildFrostWarden },
];

const NO_RENDER = (typeof params !== 'undefined') && params && !!params.no_render;
await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  let sheet = { skipped: true };
  if (!NO_RENDER) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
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
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
