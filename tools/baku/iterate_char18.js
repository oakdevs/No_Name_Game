// Baku Psychoscript: Wave-2 detail/uniqueness upgrade for char18 group
//   mini_trial_reaver.glb     "Pit Reaver"       (brigand, height 0.92-1.08)
//   mini_trial_commander.glb  "Commander Thorne" (knight boss, height 0.92-1.08)
// Single joined multi-material GLB each, 4-angle QA sheet per mini.
//
// Run (wrapped in machine-wide slot semaphore):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku; BA=~/.local/bin/ba
//     session="ds-baku-iter-char18"; trap "$BA --session $session session.shutdown >/dev/null 2>&1 || true" EXIT
//     $BA --session "$session" script --timeout_ms 600000 --root <repo> tools/baku/iterate_char18.js
//   '
//
// Optional --params '{"no_render":true}' for a build/validate/export-only pass.

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const P = (typeof params !== 'undefined' && params) ? params : {};
const NO_RENDER = !!P.no_render;
const ONLY = P.only || null;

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

// Unbeveled box (12 tris) unless a bevel is passed.
function box(mat, size, loc, rot, bevel, name) {
  return shape(mat, size, loc, rot, null, bevel, name);
}

const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };
const dTaperBot = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };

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

// Cone/truncated cone. Pass r2 = 0 for a true pointed cone (half the tris).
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

// Plate lying in the XZ plane at depth y, extruded toward +Y.
function plateXZ(mat, pts2d, y, thick, bevel, name) {
  return plate(mat, pts2d.map((p) => [p[0], y, p[1]]), [0, thick, 0], bevel, name);
}

// 4-sided pyramid stud pointing forward (-Y). 8 tris.
function studFwd(mat, r, depth, loc, name, sides) {
  return cone(mat, sides || 4, r, 0, depth, loc, [Math.PI / 2, 0, 0], name);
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
// 1. mini_trial_reaver - "Pit Reaver"
//    Brutal arena pit-fighter: richer orc face (heavy brow, glowing-pale eyes,
//    big two-piece tusks, 3-strand topknot, cheek scar), layered red arena
//    paint, crossed leather + linked-chain harness, shaggy fur mantle with
//    spiky tufts, 4-spike iron pauldron, bone-fang necklace, iron/leather
//    bracers with trims, wide angular hooked cleaver (dark body, bright
//    wrapping edge, twin top horns, beard hook, rivets, fuller groove).
// ===========================================================================

function buildTrialReaver() {
  const Skin = makeMat('RvSkin', '#84a85a', 0.68, 0.0);
  const Dark = makeMat('RvDark', '#2b2420', 0.84, 0.12);
  const Leather = makeMat('RvLeather', '#7c4a27', 0.86, 0.0);
  const Red = makeMat('RvRed', '#b5252b', 0.62, 0.0);
  const Fur = makeMat('RvFur', '#bcae91', 0.95, 0.0);
  const Iron = makeMat('RvIron', '#3a414c', 0.48, 0.62);
  const Steel = makeMat('RvSteel', '#c4cbd4', 0.30, 0.86);

  // ---- Legs: wide brawler stance, fur-cuffed boots, mixed ankle/iron wraps ----
  for (const sx of [-1, 1]) {
    shape(Leather, [0.18, 0.29, 0.13], [sx * 0.15, -0.045, 0.065], null, null, 0.03, 'rv_boot');
    box(Steel, [0.15, 0.065, 0.055], [sx * 0.15, -0.17, 0.05], null, 0.012, 'rv_toecap');
    ico(Fur, [0.11, 0.155, 0.05], [sx * 0.15, -0.01, 0.152], null, 1, 'rv_boot_cuff');
    shape(Skin, [0.16, 0.175, 0.25], [sx * 0.15, 0.005, 0.28], null, dTaperTop(1.06, 1.05), 0.03, 'rv_shin');
    // crossed leather ankle wraps around shin front
    strut(Leather, [sx * 0.15 - 0.065, -0.086, 0.20], [sx * 0.15 + 0.065, -0.086, 0.335], 0.045, 0.024, 0, 'rv_wrap_a', [0, 0, 1]);
    strut(Leather, [sx * 0.15 + 0.065, -0.086, 0.20], [sx * 0.15 - 0.065, -0.086, 0.335], 0.045, 0.024, 0, 'rv_wrap_b', [0, 0, 1]);
    box(Leather, [0.166, 0.181, 0.03], [sx * 0.15, 0.005, 0.335], null, 0, 'rv_shin_band');
    ico(Iron, [0.076, 0.068, 0.07], [sx * 0.15, -0.09, 0.412], null, 1, 'rv_knee');
  }
  // asymmetric extras: iron shin plate + rivets on left (+X) leg, knee spike on right (-X)
  box(Iron, [0.092, 0.034, 0.15], [0.15, -0.092, 0.275], null, 0, 'rv_shin_plate');
  studFwd(Steel, 0.018, 0.03, [0.15, -0.108, 0.32], 'rv_shin_riv_a');
  studFwd(Steel, 0.018, 0.03, [0.15, -0.108, 0.235], 'rv_shin_riv_b');
  cone(Steel, 4, 0.03, 0, 0.075, [-0.15, -0.14, 0.415], [Math.PI / 2, 0, 0], 'rv_knee_spike');

  // ---- Hips, belt, pouches, layered red loincloth, hanging chain + fang ----
  shape(Leather, [0.37, 0.26, 0.14], [0, 0, 0.445], null, dTaperBot(0.95, 0.95), 0.028, 'rv_hips');
  shape(Dark, [0.40, 0.285, 0.07], [0, 0, 0.505], null, null, 0.018, 'rv_belt');
  box(Steel, [0.10, 0.036, 0.086], [0, -0.147, 0.505], null, 0, 'rv_buckle');
  box(Red, [0.042, 0.04, 0.042], [0, -0.153, 0.505], [0, Math.PI / 4, 0], 0, 'rv_buckle_gem');
  // right hip pouch
  box(Leather, [0.085, 0.085, 0.10], [-0.20, -0.07, 0.452], [0, 0, 0.15], 0, 'rv_pouch');
  box(Dark, [0.09, 0.03, 0.034], [-0.204, -0.114, 0.484], [0, 0, 0.15], 0, 'rv_pouch_flap');
  studFwd(Steel, 0.017, 0.028, [-0.204, -0.128, 0.466], 'rv_pouch_stud');
  // left hip bone fang trophy
  box(Dark, [0.02, 0.022, 0.05], [0.195, -0.092, 0.476], [0, 0, 0], 0, 'rv_fang_cord');
  cone(Fur, 4, 0.022, 0, 0.085, [0.195, -0.098, 0.435], [Math.PI, 0, 0], 'rv_hip_fang');
  // layered red arena loincloth (front + fur hem trim + back + side flap)
  shape(Red, [0.18, 0.045, 0.31], [0.04, -0.138, 0.325], [0.06, 0, 0.10], dTaperBot(0.82, 1), 0, 'rv_loin_f');
  box(Fur, [0.15, 0.05, 0.03], [0.055, -0.153, 0.181], [0.06, 0, 0.10], 0, 'rv_loin_hem');
  box(Red, [0.17, 0.04, 0.26], [-0.035, 0.135, 0.335], [-0.08, 0, -0.08], 0, 'rv_loin_b');
  box(Red, [0.03, 0.13, 0.20], [0.195, 0.0, 0.365], [0, -0.08, 0], 0, 'rv_loin_side');
  // sagging steel chain across hips
  for (let i = 0; i < 5; i++) {
    const t = i / 4;
    const sag = Math.sin(t * Math.PI);
    ico(Steel, [0.029, 0.024, 0.031], [-0.145 + 0.29 * t, -0.152 - sag * 0.012, 0.478 - sag * 0.042], null, 1, 'rv_hip_chain');
  }

  // ---- Bare muscular torso + layered red arena paint + scars ----
  shape(Skin, [0.47, 0.275, 0.35], [0, 0, 0.66], null, (c) => {
    if (c.z < 0) { c.x *= 0.68; c.y *= 0.84; } else { c.x *= 1.04; c.y *= 0.98; }
  }, 0.045, 'rv_torso');
  ico(Skin, [0.105, 0.05, 0.078], [0.105, -0.130, 0.752], null, 1, 'rv_pec_l');
  ico(Skin, [0.105, 0.05, 0.078], [-0.105, -0.130, 0.752], null, 1, 'rv_pec_r');
  // layered red paint: two rib bars per side + two claw slashes per side
  box(Red, [0.115, 0.022, 0.036], [0.10, -0.133, 0.695], [0, -0.28, 0.10], 0, 'rv_paint_a');
  box(Red, [0.105, 0.022, 0.032], [0.103, -0.131, 0.648], [0, -0.28, 0.10], 0, 'rv_paint_b');
  box(Red, [0.115, 0.022, 0.036], [-0.10, -0.133, 0.695], [0, 0.28, -0.10], 0, 'rv_paint_c');
  box(Red, [0.105, 0.022, 0.032], [-0.103, -0.131, 0.648], [0, 0.28, -0.10], 0, 'rv_paint_d');
  box(Red, [0.026, 0.022, 0.078], [0.168, -0.136, 0.722], [0, 0, 0.42], 0, 'rv_paint_e');
  // pale scars
  box(Fur, [0.018, 0.022, 0.145], [-0.172, -0.137, 0.652], [0, 0.32, 0], 0, 'rv_scar_chest');
  box(Fur, [0.014, 0.02, 0.06], [-0.152, -0.136, 0.625], [0, -0.22, 0], 0, 'rv_scar_cross');

  // crossed leather + chain harness (front and back)
  strut(Leather, [0.19, -0.158, 0.82], [-0.165, -0.142, 0.53], 0.082, 0.034, 0, 'rv_harness_f', [0, 0, 1]);
  strut(Leather, [0.19, 0.148, 0.82], [-0.165, 0.135, 0.53], 0.082, 0.03, 0, 'rv_harness_b', [0, 0, 1]);
  // leather-strap buckle + pyramids
  box(Steel, [0.052, 0.03, 0.066], [0.098, -0.176, 0.728], [0, 0.36, 0], 0, 'rv_strap_buckle');
  studFwd(Steel, 0.017, 0.03, [0.152, -0.174, 0.792], 'rv_strap_stud_a');
  studFwd(Steel, 0.017, 0.03, [-0.118, -0.16, 0.568], 'rv_strap_stud_b');
  // linked chain strap: alternating link proportions
  for (let i = 0; i < 5; i++) {
    const t = 0.06 + i * 0.215;
    const p = lerp3([-0.19, -0.16, 0.82], [0.16, -0.145, 0.535], t);
    const sz = i % 2 === 0 ? [0.036, 0.027, 0.03] : [0.026, 0.025, 0.042];
    ico(Steel, sz, p, null, 1, 'rv_chain_f');
  }
  // center harness ring
  ico(Dark, [0.062, 0.036, 0.062], [0, -0.182, 0.675], null, 1, 'rv_harness_ring');
  ico(Steel, [0.03, 0.04, 0.03], [0, -0.188, 0.675], null, 1, 'rv_harness_pin');

  // bone-fang necklace strung on a dark cord
  strut(Dark, [0.13, -0.146, 0.842], [0, -0.174, 0.808], 0.018, 0.018, 0, 'rv_cord_a', [0, 0, 1]);
  strut(Dark, [-0.13, -0.146, 0.842], [0, -0.174, 0.808], 0.018, 0.018, 0, 'rv_cord_b', [0, 0, 1]);
  cone(Fur, 4, 0.023, 0, 0.10, [0, -0.178, 0.762], [Math.PI, 0, 0], 'rv_fang_c');
  for (const sx of [-1, 1]) {
    cone(Fur, 4, 0.02, 0, 0.078, [sx * 0.05, -0.176, 0.778], [Math.PI, -sx * 0.22, 0], 'rv_fang_i');
    cone(Fur, 4, 0.017, 0, 0.062, [sx * 0.096, -0.17, 0.798], [Math.PI, -sx * 0.34, 0], 'rv_fang_o');
  }

  // ---- Shaggy fur mantle with spiky tufts ----
  ico(Fur, [0.27, 0.13, 0.10], [0, 0.10, 0.855], null, 1, 'rv_fur_back');
  ico(Fur, [0.145, 0.15, 0.105], [0.215, 0.045, 0.845], null, 1, 'rv_fur_l');
  ico(Fur, [0.145, 0.15, 0.105], [-0.215, 0.045, 0.845], null, 1, 'rv_fur_r');
  ico(Fur, [0.105, 0.085, 0.085], [0.17, -0.085, 0.855], null, 1, 'rv_fur_fl');
  ico(Fur, [0.105, 0.085, 0.085], [-0.17, -0.085, 0.855], null, 1, 'rv_fur_fr');
  cone(Fur, 4, 0.06, 0, 0.13, [0.272, 0.075, 0.90], [0, 1.15, 0], 'rv_fur_tuft_l');
  cone(Fur, 4, 0.06, 0, 0.13, [-0.272, 0.075, 0.90], [0, -1.15, 0], 'rv_fur_tuft_r');
  cone(Fur, 4, 0.058, 0, 0.115, [0, 0.238, 0.825], [-2.0, 0, 0], 'rv_fur_tuft_c');
  cone(Fur, 4, 0.052, 0, 0.105, [0.125, 0.218, 0.84], [-2.0, 0, -0.3], 'rv_fur_tuft_br');
  cone(Fur, 4, 0.052, 0, 0.105, [-0.125, 0.218, 0.84], [-2.0, 0, 0.3], 'rv_fur_tuft_bl');

  // ---- Spiked iron pauldron with silver ridge + 4 spikes (left / +X) ----
  shape(Iron, [0.22, 0.27, 0.115], [0.285, 0.01, 0.875], [0, 0.30, 0], dTaperBot(0.80, 0.88), 0.032, 'rv_pauldron');
  shape(Steel, [0.165, 0.23, 0.075], [0.32, 0.01, 0.812], [0, 0.50, 0], dTaperBot(0.85, 0.88), 0.024, 'rv_pauldron_lame');
  box(Steel, [0.065, 0.252, 0.045], [0.272, 0.01, 0.935], [0, 0.30, 0], 0, 'rv_pauldron_ridge');
  cone(Steel, 4, 0.034, 0, 0.125, [0.335, -0.065, 0.915], [0, 0.72, -0.12], 'rv_spike_f');
  cone(Steel, 4, 0.034, 0, 0.125, [0.34, 0.07, 0.912], [0, 0.72, 0.14], 'rv_spike_b');
  cone(Steel, 4, 0.03, 0, 0.10, [0.285, 0.005, 0.95], [0, 0.30, 0], 'rv_spike_c');
  cone(Steel, 4, 0.026, 0, 0.085, [0.265, -0.105, 0.89], [0.55, 0.35, 0], 'rv_spike_s');
  studFwd(Steel, 0.018, 0.03, [0.30, -0.128, 0.862], 'rv_pauldron_riv_a');
  studFwd(Steel, 0.018, 0.03, [0.262, -0.136, 0.87], 'rv_pauldron_riv_b');

  // ---- Head: heavy-browed orc pit fighter ----
  ico(Skin, [0.088, 0.085, 0.06], [0, -0.002, 0.842], null, 1, 'rv_neck');
  shape(Skin, [0.185, 0.18, 0.175], [0, -0.02, 0.925], null, null, 0.045, 'rv_head');
  // heavy brow ridge, angry dark brows, deep sockets, bright eyes
  shape(Skin, [0.19, 0.055, 0.042], [0, -0.104, 0.963], [0.15, 0, 0], null, 0, 'rv_brow_ridge');
  for (const sx of [-1, 1]) {
    box(Dark, [0.068, 0.022, 0.024], [sx * 0.05, -0.131, 0.968], [0.15, -sx * 0.32, 0], 0, 'rv_brow');
    box(Dark, [0.06, 0.02, 0.034], [sx * 0.05, -0.125, 0.94], null, 0, 'rv_socket');
    box(Fur, [0.036, 0.018, 0.022], [sx * 0.048, -0.138, 0.939], null, 0, 'rv_eye');
    box(Dark, [0.013, 0.016, 0.02], [sx * 0.043, -0.146, 0.938], null, 0, 'rv_pupil');
  }
  // broad nose + strong underbite jaw
  shape(Skin, [0.058, 0.055, 0.055], [0, -0.128, 0.905], null, null, 0, 'rv_nose');
  shape(Skin, [0.172, 0.14, 0.085], [0, -0.086, 0.852], null, dTaperBot(0.86, 0.92), 0.03, 'rv_jaw');
  box(Dark, [0.108, 0.02, 0.018], [0, -0.153, 0.867], [0, 0, 0], 0, 'rv_mouth');
  // two-piece curving tusks + small lower teeth
  for (const sx of [-1, 1]) {
    cylBetween(Fur, 4, 0.03, 0.021, [sx * 0.066, -0.146, 0.852], [sx * 0.081, -0.17, 0.9], 'rv_tusk_a');
    cylBetween(Fur, 4, 0.021, 0, [sx * 0.081, -0.17, 0.897], [sx * 0.072, -0.176, 0.945], 'rv_tusk_b');
    cone(Fur, 4, 0.017, 0, 0.038, [sx * 0.026, -0.152, 0.888], [0.12, 0, 0], 'rv_tooth');
    // pointed ears
    cone(Skin, 4, 0.045, 0, 0.135, [sx * 0.118, -0.005, 0.928], [-0.2, sx * 1.1, 0], 'rv_ear');
  }
  // iron earring on the left ear
  cone(Steel, 4, 0.018, 0, 0.05, [0.136, -0.014, 0.898], [Math.PI, 0, 0], 'rv_earring');

  // hair cap + wild 3-tuft topknot with iron tie
  ico(Dark, [0.108, 0.122, 0.07], [0, 0.0, 0.995], null, 1, 'rv_hair');
  ico(Steel, [0.048, 0.052, 0.032], [0, 0.038, 1.018], [-0.9, 0, 0], 1, 'rv_hair_tie');
  cone(Dark, 4, 0.06, 0, 0.16, [0, 0.075, 1.022], [-1.0, 0, 0], 'rv_topknot_c');
  cone(Dark, 4, 0.032, 0, 0.125, [0.032, 0.066, 1.02], [-1.0, 0, -0.28], 'rv_topknot_l');
  // face scar over right eye + arena war paint
  box(Fur, [0.016, 0.02, 0.085], [-0.054, -0.13, 0.962], [0.15, 0.42, 0], 0, 'rv_scar_face');
  box(Red, [0.024, 0.02, 0.068], [0.068, -0.122, 0.9], [0.18, 0, 0], 0, 'rv_facepaint_a');
  box(Red, [0.024, 0.02, 0.072], [-0.084, -0.12, 0.9], [0.12, 0, -0.2], 0, 'rv_facepaint_b');

  // ---- Left arm (+X): raised clenched fist, plated iron bracer ----
  const shL = [0.24, 0.0, 0.79], elL = [0.322, -0.085, 0.69], fistL = [0.29, -0.252, 0.748];
  strut(Skin, shL, elL, 0.14, 0.145, 0.032, 'rv_uparm_l', [0, 0, 1]);
  strut(Red, lerp3(shL, elL, 0.28), lerp3(shL, elL, 0.58), 0.162, 0.168, 0, 'rv_band_l', [0, 0, 1]);
  strut(Red, lerp3(shL, elL, 0.66), lerp3(shL, elL, 0.78), 0.15, 0.156, 0, 'rv_band2_l', [0, 0, 1]);
  ico(Skin, [0.07, 0.07, 0.07], elL, null, 1, 'rv_elbow_l');
  strut(Skin, elL, fistL, 0.125, 0.13, 0.028, 'rv_forearm_l', [0, 0, 1]);
  strut(Iron, lerp3(elL, fistL, 0.36), lerp3(elL, fistL, 0.95), 0.148, 0.152, 0.022, 'rv_bracer_l', [0, 0, 1]);
  strut(Steel, lerp3(elL, fistL, 0.38), lerp3(elL, fistL, 0.43), 0.154, 0.158, 0, 'rv_bracer_trim_la', [0, 0, 1]);
  strut(Steel, lerp3(elL, fistL, 0.89), lerp3(elL, fistL, 0.95), 0.154, 0.158, 0, 'rv_bracer_trim_lb', [0, 0, 1]);
  studFwd(Steel, 0.02, 0.03, [0.378, -0.19, 0.728], 'rv_bracer_riv_l');
  ico(Skin, [0.082, 0.086, 0.082], fistL, null, 1, 'rv_fist_l');
  cone(Steel, 4, 0.022, 0, 0.075, [0.258, -0.33, 0.758], [1.42, 0, 0], 'rv_knuckle_a');
  cone(Steel, 4, 0.022, 0, 0.075, [0.314, -0.324, 0.75], [1.42, 0, 0], 'rv_knuckle_b');

  // ---- Right arm (-X): grips the cleaver, strapped leather bracer ----
  const shR = [-0.24, 0.0, 0.785], elR = [-0.32, -0.065, 0.67], handR = [-0.305, -0.205, 0.595];
  strut(Skin, shR, elR, 0.14, 0.145, 0.032, 'rv_uparm_r', [0, 0, 1]);
  strut(Red, lerp3(shR, elR, 0.26), lerp3(shR, elR, 0.56), 0.162, 0.168, 0, 'rv_band_r', [0, 0, 1]);
  strut(Red, lerp3(shR, elR, 0.66), lerp3(shR, elR, 0.78), 0.15, 0.156, 0, 'rv_band2_r', [0, 0, 1]);
  ico(Skin, [0.07, 0.07, 0.07], elR, null, 1, 'rv_elbow_r');
  strut(Skin, elR, handR, 0.125, 0.13, 0.028, 'rv_forearm_r', [0, 0, 1]);
  strut(Leather, lerp3(elR, handR, 0.34), lerp3(elR, handR, 0.95), 0.148, 0.153, 0.022, 'rv_bracer_r', [0, 0, 1]);
  strut(Steel, lerp3(elR, handR, 0.34), lerp3(elR, handR, 0.44), 0.158, 0.162, 0, 'rv_bracer_trim_ra', [0, 0, 1]);
  strut(Steel, lerp3(elR, handR, 0.62), lerp3(elR, handR, 0.70), 0.156, 0.16, 0, 'rv_bracer_trim_rm', [0, 0, 1]);
  strut(Steel, lerp3(elR, handR, 0.86), lerp3(elR, handR, 0.95), 0.158, 0.162, 0, 'rv_bracer_trim_rb', [0, 0, 1]);
  ico(Skin, [0.07, 0.075, 0.072], handR, null, 1, 'rv_hand_r');

  // ---- Wide angular hooked cleaver: dark body, wrap-around bright edge ----
  const hBot = [-0.30, -0.158, 0.10], hTop = [-0.305, -0.158, 0.965];
  cylBetween(Dark, 6, 0.03, 0.026, hBot, hTop, 'rv_haft');
  cylBetween(Leather, 6, 0.037, 0.037, lerp3(hBot, hTop, 0.50), lerp3(hBot, hTop, 0.72), 'rv_grip');
  shaftBand(Steel, hBot, hTop, 0.11, 0.045, 0.036, 6, 'rv_haft_band_a');
  shaftBand(Steel, hBot, hTop, 0.43, 0.032, 0.034, 6, 'rv_haft_band_b');
  shaftBand(Steel, hBot, hTop, 0.74, 0.032, 0.035, 6, 'rv_haft_band_c');
  shaftBand(Steel, hBot, hTop, 0.865, 0.04, 0.035, 6, 'rv_haft_band_d');
  cone(Steel, 4, 0.036, 0, 0.11, [-0.299, -0.158, 0.075], [Math.PI, 0, 0], 'rv_haft_spike');
  // iron socket collar + leather wrap + rivets
  shape(Iron, [0.115, 0.10, 0.22], [-0.30, -0.158, 0.895], null, null, 0.024, 'rv_socket');
  box(Leather, [0.12, 0.103, 0.03], [-0.30, -0.158, 0.812], null, 0, 'rv_socket_wrap');
  studFwd(Steel, 0.022, 0.03, [-0.30, -0.207, 0.958], 'rv_socket_riv_c');
  studFwd(Steel, 0.02, 0.03, [-0.263, -0.207, 0.9], 'rv_socket_riv_a');
  studFwd(Steel, 0.02, 0.03, [-0.337, -0.207, 0.9], 'rv_socket_riv_b');
  // blade body (twin top horns + broad angular belly) - vertical extrude 0.055
  const by = -0.20;
  plateXZ(Iron, [
    [-0.195, 0.868], [-0.362, 0.852], [-0.404, 0.895], [-0.406, 1.003], [-0.372, 1.064],
    [-0.305, 1.043], [-0.238, 1.06], [-0.188, 1.016], [-0.2, 0.958], [-0.196, 0.905],
  ], by, 0.055, 0, 'rv_blade');
  // bright forged cutting edge wrapping both faces of the outer curve
  plateXZ(Steel, [
    [-0.353, 0.848], [-0.412, 0.892], [-0.413, 1.006], [-0.376, 1.069], [-0.35, 1.032],
    [-0.382, 1.0], [-0.381, 0.906], [-0.336, 0.872],
  ], -0.237, 0.074, 0, 'rv_blade_edge');
  // cruel hooked beard wedge curving down toward the body
  plateXZ(Steel, [
    [-0.222, 0.842], [-0.125, 0.742], [-0.152, 0.812], [-0.168, 0.90],
  ], -0.232, 0.07, 0, 'rv_hook');
  // dark notch at the socket shoulder + fuller groove cut along the blade face
  plateXZ(Dark, [
    [-0.206, 0.996], [-0.282, 0.962], [-0.206, 0.932],
  ], -0.213, 0.018, 0, 'rv_notch');
  box(Dark, [0.022, 0.016, 0.13], [-0.348, -0.207, 0.955], [0, 0.12, 0], 0, 'rv_fuller');
}

// ===========================================================================
// 2. mini_trial_commander - "Commander Thorne"
//    Arena boss: blackened gothic plate with silver ridge trims + filigree,
//    open-faced crowned helm (stern skin face, glowing gold slit eyes, scar,
//    cheek guards), large 3-segment sweeping bull-demon horns with gold
//    bands, big 8-point gold crown circlet with crimson gem, 3-tier floor-
//    length cloak with gold hems + fold ridges, ornate tower shield with
//    silver/gold/crimson layers, cross + crown emblem, boss + rivets; war
//    lance with crescent guard, gold langet, fluted head, swallowtail
//    crimson pennon with gold trim + star stud.
// ===========================================================================

function buildTrialCommander() {
  const Black = makeMat('CmBlack', '#2f3340', 0.42, 0.82);
  const Edge = makeMat('CmSteel', '#aab3c2', 0.28, 0.90);
  const Gold = makeMat('CmGold', '#d7a13b', 0.30, 0.85, '#ffc266', 0.25);
  const Cloak = makeMat('CmCloak', '#761322', 0.84, 0.0);
  const Crimson = makeMat('CmCrimson', '#b6212e', 0.60, 0.0);
  const Horn = makeMat('CmHorn', '#e2d6b8', 0.50, 0.05);
  const Skin = makeMat('CmSkin', '#bf957a', 0.68, 0.0);

  // ---- Legs: blackened plate, silver ridges, gold knee studs, pointed sabatons ----
  for (const sx of [-1, 1]) {
    shape(Black, [0.175, 0.20, 0.24], [sx * 0.13, 0, 0.45], null, dTaperTop(1.05, 1.05), 0.034, 'cm_thigh');
    ico(Black, [0.09, 0.085, 0.082], [sx * 0.13, -0.07, 0.35], null, 1, 'cm_knee');
    cone(Edge, 4, 0.045, 0, 0.105, [sx * 0.13, -0.125, 0.35], [Math.PI / 2, 0, 0], 'cm_knee_fin');
    studFwd(Gold, 0.024, 0.034, [sx * 0.13, -0.148, 0.383], 'cm_knee_stud');
    shape(Black, [0.145, 0.16, 0.26], [sx * 0.13, -0.005, 0.20], null, dTaperBot(0.84, 0.84), 0.03, 'cm_greave');
    box(Edge, [0.04, 0.032, 0.21], [sx * 0.13, -0.093, 0.20], null, 0, 'cm_shin_ridge');
    shape(Black, [0.16, 0.25, 0.11], [sx * 0.13, -0.035, 0.055], null, null, 0.03, 'cm_boot');
    box(Edge, [0.125, 0.065, 0.062], [sx * 0.13, -0.14, 0.052], null, 0, 'cm_toecap');
    cone(Edge, 4, 0.048, 0, 0.09, [sx * 0.13, -0.19, 0.05], [Math.PI / 2, 0, 0], 'cm_toe_point');
  }

  // ---- Faulds, tassets, belt, ornate crimson tabard with cross-crown heraldry ----
  shape(Black, [0.38, 0.28, 0.15], [0, 0, 0.585], null, dTaperBot(1.14, 1.10), 0.034, 'cm_fauld');
  strut(Edge, [-0.155, -0.153, 0.60], [0, -0.162, 0.538], 0.03, 0.022, 0, 'cm_fauld_trim_l', [0, 0, 1]);
  strut(Edge, [0, -0.162, 0.538], [0.155, -0.153, 0.60], 0.03, 0.022, 0, 'cm_fauld_trim_r', [0, 0, 1]);
  for (const sx of [-1, 1]) {
    shape(Black, [0.13, 0.245, 0.22], [sx * 0.215, 0, 0.50], [0, sx * 0.18, 0], dTaperBot(0.86, 0.92), 0.028, 'cm_tasset');
    box(Edge, [0.115, 0.25, 0.03], [sx * 0.198, 0, 0.40], [0, sx * 0.18, 0], 0, 'cm_tasset_trim');
    box(Gold, [0.03, 0.03, 0.03], [sx * 0.228, -0.132, 0.525], [0, Math.PI / 4, 0], 0, 'cm_tasset_stud');
  }
  shape(Black, [0.37, 0.275, 0.065], [0, 0, 0.668], null, null, 0.018, 'cm_belt');
  studFwd(Gold, 0.018, 0.028, [0.12, -0.139, 0.668], 'cm_belt_stud_l');
  studFwd(Gold, 0.018, 0.028, [-0.12, -0.139, 0.668], 'cm_belt_stud_r');
  shape(Gold, [0.095, 0.04, 0.085], [0, -0.148, 0.668], null, null, 0.012, 'cm_buckle');
  box(Black, [0.045, 0.045, 0.045], [0, -0.153, 0.668], [0, Math.PI / 4, 0], 0, 'cm_buckle_in');
  box(Crimson, [0.025, 0.047, 0.025], [0, -0.155, 0.668], [0, Math.PI / 4, 0], 0, 'cm_buckle_gem');
  // front tabard (crimson, gold hem + side trims, layered gold cross + gem)
  shape(Crimson, [0.205, 0.032, 0.36], [0, -0.178, 0.435], null, dTaperTop(0.92, 1), 0, 'cm_tabard');
  box(Gold, [0.198, 0.036, 0.03], [0, -0.179, 0.27], null, 0, 'cm_tabard_hem');
  box(Gold, [0.018, 0.034, 0.295], [0.088, -0.179, 0.418], null, 0, 'cm_tabard_side_l');
  box(Gold, [0.018, 0.034, 0.295], [-0.088, -0.179, 0.418], null, 0, 'cm_tabard_side_r');
  box(Gold, [0.032, 0.036, 0.15], [0, -0.181, 0.475], null, 0, 'cm_tabard_cross_v');
  box(Gold, [0.115, 0.036, 0.032], [0, -0.181, 0.52], null, 0, 'cm_tabard_cross_h');
  box(Gold, [0.068, 0.04, 0.068], [0, -0.183, 0.52], [0, Math.PI / 4, 0], 0, 'cm_tabard_diamond');
  box(Crimson, [0.034, 0.042, 0.034], [0, -0.185, 0.52], [0, Math.PI / 4, 0], 0, 'cm_tabard_gem');

  // ---- Blackened breastplate with silver ridge, filigree + gem emblem ----
  shape(Black, [0.44, 0.30, 0.30], [0, 0, 0.805], null, (c) => {
    if (c.z < 0) { c.x *= 0.78; c.y *= 0.86; } else { c.x *= 1.05; c.y *= 1.0; }
  }, 0.048, 'cm_breastplate');
  shape(Edge, [0.25, 0.05, 0.15], [0, -0.158, 0.79], [0.10, 0, 0], dTaperBot(0.62, 1), 0.022, 'cm_chest_ridge');
  strut(Edge, [0.175, -0.155, 0.862], [0.068, -0.172, 0.752], 0.022, 0.02, 0, 'cm_filigree_l', [0, 0, 1]);
  strut(Edge, [-0.175, -0.155, 0.862], [-0.068, -0.172, 0.752], 0.022, 0.02, 0, 'cm_filigree_r', [0, 0, 1]);
  studFwd(Gold, 0.018, 0.028, [0.064, -0.178, 0.746], 'cm_filigree_stud_l');
  studFwd(Gold, 0.018, 0.028, [-0.064, -0.178, 0.746], 'cm_filigree_stud_r');
  box(Gold, [0.078, 0.036, 0.078], [0, -0.192, 0.79], [0.10, Math.PI / 4, 0], 0, 'cm_emblem');
  box(Crimson, [0.042, 0.04, 0.042], [0, -0.195, 0.79], [0.10, Math.PI / 4, 0], 0, 'cm_emblem_gem');
  cone(Black, 6, 0.14, 0.112, 0.085, [0, 0, 0.965], null, 'cm_gorget');
  cone(Gold, 6, 0.146, 0.142, 0.024, [0, 0, 0.935], null, 'cm_gorget_ring');

  // ---- Oversized gothic pauldrons: silver crest, trim, gold studs, fin ----
  for (const sx of [-1, 1]) {
    shape(Black, [0.25, 0.285, 0.165], [sx * 0.258, 0, 0.905], [0, sx * 0.18, 0], dTaperBot(0.82, 0.88), 0.046, 'cm_pauldron');
    box(Edge, [0.07, 0.265, 0.05], [sx * 0.252, 0, 0.985], [0, sx * 0.18, 0], 0, 'cm_pauldron_crest');
    shape(Black, [0.185, 0.25, 0.085], [sx * 0.30, 0, 0.83], [0, sx * 0.42, 0], dTaperBot(0.85, 0.9), 0.026, 'cm_pauldron_lame');
    box(Edge, [0.168, 0.235, 0.028], [sx * 0.309, 0, 0.798], [0, sx * 0.42, 0], 0, 'cm_lame_trim');
    studFwd(Gold, 0.028, 0.036, [sx * 0.245, -0.143, 0.915], 'cm_pauldron_stud');
    studFwd(Gold, 0.022, 0.03, [sx * 0.295, -0.126, 0.845], 'cm_lame_stud');
    cone(Edge, 4, 0.036, 0, 0.11, [sx * 0.315, 0.0, 1.0], [0, sx * 0.62, 0], 'cm_pauldron_fin');
  }

  // ---- 3-tier floor-length crimson cloak with gold hems, folds + drapes ----
  shape(Cloak, [0.42, 0.14, 0.14], [0, 0.10, 0.905], [0.22, 0, 0], null, 0.03, 'cm_mantle');
  studFwd(Gold, 0.032, 0.042, [0.155, -0.138, 0.912], 'cm_clasp_l');
  studFwd(Gold, 0.032, 0.042, [-0.155, -0.138, 0.912], 'cm_clasp_r');
  // side drapes framing the torso
  shape(Cloak, [0.07, 0.14, 0.42], [0.235, 0.12, 0.62], [0.12, -0.06, 0], dTaperBot(0.85, 1), 0, 'cm_drape_l');
  shape(Cloak, [0.07, 0.14, 0.42], [-0.235, 0.12, 0.62], [0.12, 0.06, 0], dTaperBot(0.85, 1), 0, 'cm_drape_r');
  // upper cape (deep berry) + gold hem
  shape(Cloak, [0.40, 0.065, 0.30], [0, 0.20, 0.83], [0.34, 0, 0], dTaperTop(0.84, 1), 0, 'cm_cloak_up');
  box(Gold, [0.408, 0.062, 0.024], [0, 0.262, 0.692], [0.34, 0, 0], 0, 'cm_cloak_up_hem');
  // middle cape + gold hem
  shape(Cloak, [0.45, 0.06, 0.28], [0, 0.285, 0.655], [0.26, 0, 0], dTaperBot(1.06, 1), 0.016, 'cm_cloak_mid');
  box(Gold, [0.478, 0.062, 0.026], [0, 0.351, 0.52], [0.26, 0, 0], 0, 'cm_cloak_mid_hem');
  // lower cape to the floor + gold hem, bright fold ridges + gold vertical trims
  shape(Cloak, [0.47, 0.055, 0.42], [0, 0.325, 0.29], [0.10, 0, 0], dTaperBot(1.06, 1), 0.014, 'cm_cloak_low');
  box(Gold, [0.505, 0.06, 0.034], [0, 0.368, 0.088], [0.10, 0, 0], 0, 'cm_cloak_low_hem');
  box(Crimson, [0.045, 0.032, 0.405], [0.10, 0.36, 0.295], [0.10, 0, 0], 0, 'cm_cloak_fold_l');
  box(Crimson, [0.045, 0.032, 0.405], [-0.10, 0.36, 0.295], [0.10, 0, 0], 0, 'cm_cloak_fold_r');
  box(Gold, [0.022, 0.024, 0.40], [0.176, 0.357, 0.295], [0.10, 0, 0], 0, 'cm_cloak_trim_l');
  box(Gold, [0.022, 0.024, 0.40], [-0.176, 0.357, 0.295], [0.10, 0, 0], 0, 'cm_cloak_trim_r');

  // ---- Left arm (+X, mostly behind shield) + ornate tower greatshield ----
  const shL = [0.26, 0.0, 0.875], elL = [0.315, -0.05, 0.762], handL = [0.268, -0.175, 0.70];
  strut(Black, shL, elL, 0.115, 0.12, 0, 'cm_uparm_l', [0, 0, 1]);
  ico(Edge, [0.064, 0.064, 0.064], elL, null, 1, 'cm_elbow_l');
  strut(Black, elL, handL, 0.105, 0.11, 0, 'cm_forearm_l', [0, 0, 1]);
  ico(Black, [0.058, 0.062, 0.06], [0.268, -0.178, 0.698], null, 1, 'cm_hand_l');

  const sLoc = [0.248, -0.205, 0.665];
  const sRot = [-0.04, 0, -0.10];
  const sOuter = [
    [0.0, 0, 0.345], [0.115, 0, 0.315], [0.155, 0, 0.24], [0.155, 0, -0.20], [0.125, 0, -0.29],
    [0.0, 0, -0.36], [-0.125, 0, -0.29], [-0.155, 0, -0.20], [-0.155, 0, 0.24], [-0.115, 0, 0.315],
  ];
  const mkSh = (scale, y) => sOuter.map((p) => [p[0] * scale, y, p[2] * scale]);
  const shLayer = (mat, pts, thick, name) => {
    const ob = plate(mat, pts, [0, thick, 0], 0, name);
    place(ob, [1, 1, 1], sLoc, sRot);
    return ob;
  };
  const shBox = (mat, size, lp, name) => box(mat, size, l2w(sLoc, sRot, lp), sRot, 0, name);
  const shPin = (mat, r, depth, lp, name) => {
    // 4-sided pyramid pointing forward (local -Y) on the shield face
    bpy.ops.mesh.primitive_cone_add({ vertices: 4, radius1: r, radius2: 0, depth: depth, end_fill_type: 'TRIFAN' });
    const ob = C.active_object;
    const M = Matrix.Translation(Vector(sLoc))
      .matmul(Euler(sRot, 'XYZ').to_matrix().to_4x4())
      .matmul(Matrix.Translation(Vector(lp)))
      .matmul(Euler([Math.PI / 2, 0, 0], 'XYZ').to_matrix().to_4x4());
    ob.data.transform(M);
    ob.data.update();
    return register(ob, mat, name);
  };

  // silver rim -> blackened border field -> crimson field
  shLayer(Edge, mkSh(1.0, 0.0), 0.055, 'cm_shield_rim');
  shLayer(Black, mkSh(0.90, -0.014), 0.045, 'cm_shield_border');
  shLayer(Crimson, mkSh(0.80, -0.024), 0.04, 'cm_shield_face');
  // silver spine backing the cross
  shBox(Edge, [0.08, 0.02, 0.44], [0, -0.032, 0.0], 'cm_shield_spine');
  // gold cross with layered boss + crimson gem
  shBox(Gold, [0.048, 0.022, 0.39], [0, -0.044, 0.0], 'cm_shield_cross_v');
  shBox(Gold, [0.175, 0.022, 0.048], [0, -0.044, 0.085], 'cm_shield_cross_h');
  ico(Gold, [0.062, 0.03, 0.062], l2w(sLoc, sRot, [0, -0.048, 0.085]), sRot, 1, 'cm_shield_boss');
  shPin(Crimson, 0.03, 0.044, [0, -0.072, 0.085], 'cm_shield_boss_gem');
  // crown emblem above the cross
  shBox(Gold, [0.13, 0.024, 0.03], [0, -0.046, 0.205], 'cm_crown_base');
  const crownTri = (pts, name) => shLayer(Gold, pts.map((p) => [p[0], -0.046, p[1]]), 0.022, name);
  crownTri([[-0.028, 0.218], [0.028, 0.218], [0.0, 0.278]], 'cm_crown_pt_c');
  crownTri([[-0.068, 0.218], [-0.022, 0.218], [-0.056, 0.262]], 'cm_crown_pt_l');
  crownTri([[0.068, 0.218], [0.022, 0.218], [0.056, 0.262]], 'cm_crown_pt_r');
  // gold rivets on the blackened border band
  const rivetPts = [[0.131, 0.20], [-0.131, 0.20], [0.131, 0.0], [-0.131, 0.0], [0.131, -0.17], [-0.131, -0.17]];
  for (const rp of rivetPts) shPin(Gold, 0.02, 0.038, [rp[0], -0.036, rp[1]], 'cm_shield_rivet');
  // gothic corner spikes on the shield top shoulders
  cone(Edge, 4, 0.024, 0, 0.07, l2w(sLoc, sRot, [0.112, 0.0, 0.345]), sRot, 'cm_shield_horn_l');

  // ---- Right arm (-X) + detailed war lance with crescent guard + pennon ----
  const shR = [-0.26, 0.0, 0.875], elR = [-0.322, -0.05, 0.768], handR = [-0.268, -0.218, 0.835];
  strut(Black, shR, elR, 0.115, 0.12, 0.028, 'cm_uparm_r', [0, 0, 1]);
  ico(Edge, [0.064, 0.064, 0.064], elR, null, 1, 'cm_elbow_r');
  strut(Black, elR, handR, 0.105, 0.11, 0.024, 'cm_forearm_r', [0, 0, 1]);
  strut(Edge, lerp3(elR, handR, 0.32), lerp3(elR, handR, 0.88), 0.118, 0.123, 0, 'cm_vambrace_r', [0, 0, 1]);
  strut(Gold, lerp3(elR, handR, 0.78), lerp3(elR, handR, 0.88), 0.126, 0.131, 0, 'cm_wrist_gold', [0, 0, 1]);
  ico(Black, [0.06, 0.062, 0.06], handR, null, 1, 'cm_hand_r');

  const lButt = [-0.332, 0.10, 0.40], lTipBase = [-0.228, -0.30, 0.985], lTip = [-0.208, -0.348, 1.068];
  cylBetween(Edge, 6, 0.023, 0.02, lButt, lTipBase, 'cm_lance_shaft');
  // gold butt spike, lower ring, grip wrap
  const lDir = new Vector(lTipBase).sub(new Vector(lButt));
  lDir.normalize();
  const butEnd = [lButt[0] - lDir.x * 0.075, lButt[1] - lDir.y * 0.075, lButt[2] - lDir.z * 0.075];
  cylBetween(Gold, 4, 0.028, 0, lButt, [butEnd[0], butEnd[1], butEnd[2]], 'cm_lance_butt');
  cylBetween(Cloak, 6, 0.033, 0.033, lerp3(lButt, lTipBase, 0.60), lerp3(lButt, lTipBase, 0.74), 'cm_lance_grip');
  // gold collar under the guard
  shaftBand(Gold, lButt, lTipBase, 0.83, 0.045, 0.05, 6, 'cm_lance_collar');
  // guard point + crescent wings + gold block + wing studs
  const g = lerp3(lButt, lTipBase, 0.90);
  const gy = g[1] - 0.02;
  plate(Edge, [
    [g[0] - 0.03, gy, g[2] - 0.012], [g[0] - 0.155, gy, g[2] + 0.03],
    [g[0] - 0.145, gy, g[2] + 0.088], [g[0] - 0.045, gy, g[2] + 0.052],
  ], [0, 0.035, 0], 0, 'cm_guard_wing_l');
  plate(Edge, [
    [g[0] + 0.155, gy, g[2] + 0.03], [g[0] + 0.03, gy, g[2] - 0.012],
    [g[0] + 0.045, gy, g[2] + 0.052], [g[0] + 0.145, gy, g[2] + 0.088],
  ], [0, 0.035, 0], 0, 'cm_guard_wing_r');
  studFwd(Gold, 0.022, 0.036, [g[0] - 0.093, gy - 0.004, g[2] + 0.042], 'cm_guard_stud_l');
  studFwd(Gold, 0.022, 0.036, [g[0] + 0.093, gy - 0.004, g[2] + 0.042], 'cm_guard_stud_r');
  box(Gold, [0.075, 0.078, 0.07], [g[0], g[1] - 0.003, g[2]], null, 0, 'cm_guard_block');
  // gold langet + flared steel lance head
  cylBetween(Gold, 4, 0.062, 0.05, lerp3(lButt, lTipBase, 0.92), lTipBase, 'cm_langet');
  cylBetween(Edge, 4, 0.074, 0, lTipBase, lTip, 'cm_lance_head');
  // swallowtail crimson pennon with gold edge trim + gold star stud
  const pA = lerp3(lButt, lTipBase, 0.88);
  const pB = lerp3(lButt, lTipBase, 0.76);
  const t1 = [pA[0] - 0.145, pA[1] + 0.05, pA[2] - 0.04];
  const t2 = [pB[0] - 0.148, pB[1] - 0.012, pB[2] - 0.068];
  const tn = [pB[0] - 0.088, pB[1] - 0.006, pB[2] - 0.012];
  plate(Crimson, [pA, t1, tn, t2, pB], [0, 0.016, 0], 0, 'cm_pennon');
  strut(Gold, pA, t1, 0.015, 0.024, 0, 'cm_pennon_trim_t', [0, 0, 1]);
  strut(Gold, pB, t2, 0.015, 0.024, 0, 'cm_pennon_trim_b', [0, 0, 1]);
  studFwd(Gold, 0.027, 0.04, [-0.324, -0.207, 0.849], 'cm_pennon_star');

  // ---- Head: open-faced crowned gothic helm + sweeping bull-demon horns ----
  shape(Black, [0.205, 0.23, 0.175], [0, -0.005, 0.945], null, (c) => {
    if (c.z > 0) { c.x *= 0.86; c.y *= 0.90; }
  }, 0.042, 'cm_helm');
  // silver brow band around the helm rim
  box(Edge, [0.19, 0.05, 0.04], [0, -0.126, 0.996], [0.10, 0, 0], 0, 'cm_brow_band');
  // stern ashen face pushed forward of the gorget, framed by gothic cheek guards
  shape(Skin, [0.14, 0.075, 0.14], [0, -0.158, 0.925], null, null, 0.02, 'cm_face');
  box(Skin, [0.125, 0.075, 0.07], [0, -0.155, 0.86], null, 0, 'cm_jaw');
  for (const sx of [-1, 1]) {
    box(Black, [0.055, 0.13, 0.155], [sx * 0.102, -0.13, 0.915], null, 0, 'cm_cheek_guard');
    box(Edge, [0.022, 0.022, 0.14], [sx * 0.079, -0.198, 0.915], null, 0, 'cm_cheek_trim');
    // angry brows, deep sockets, glowing gold eyes with black slit pupils
    box(Black, [0.06, 0.022, 0.021], [sx * 0.037, -0.201, 0.975], [0, -sx * 0.32, 0], 0, 'cm_brow');
    box(Black, [0.044, 0.02, 0.028], [sx * 0.036, -0.199, 0.948], null, 0, 'cm_socket');
    box(Gold, [0.028, 0.018, 0.018], [sx * 0.035, -0.208, 0.948], null, 0, 'cm_eye');
    box(Black, [0.008, 0.016, 0.02], [sx * 0.032, -0.216, 0.948], null, 0, 'cm_pupil');
  }
  box(Skin, [0.042, 0.06, 0.068], [0, -0.214, 0.928], null, 0, 'cm_nose');
  box(Black, [0.075, 0.02, 0.015], [0, -0.197, 0.885], null, 0, 'cm_mouth');
  box(Horn, [0.013, 0.02, 0.062], [-0.054, -0.198, 0.914], [0, 0.35, 0], 0, 'cm_face_scar');
  // large gold crown circlet with crimson gem + 5 front crown points
  cone(Gold, 8, 0.148, 0.134, 0.05, [0, -0.005, 1.022], null, 'cm_circlet');
  ico(Crimson, [0.028, 0.024, 0.036], [0, -0.152, 1.02], null, 1, 'cm_circlet_gem');
  const spikeAngles = [-66, -33, 0, 33, 66].map((d) => (d * Math.PI) / 180);
  for (const a of spikeAngles) {
    const rr = 0.122;
    const dep = Math.abs(a) < 0.01 ? 0.046 : 0.04;
    const zc = Math.abs(a) < 0.01 ? 1.053 : 1.055;
    cone(Gold, 4, 0.024, 0, dep, [rr * Math.sin(a), -0.005 - rr * Math.cos(a), zc], null, 'cm_crown_spike');
  }
  // larger sweeping bull-demon horns (3 forward-swept segments, 5-sided) with gold base bands
  for (const sx of [-1, 1]) {
    const hb = [sx * 0.105, -0.005, 0.998];
    const h1 = [sx * 0.212, -0.025, 0.996];
    const h2 = [sx * 0.288, -0.058, 1.032];
    const ht = [sx * 0.282, -0.092, 1.074];
    cylBetween(Horn, 5, 0.058, 0.045, hb, h1, 'cm_horn_a');
    cylBetween(Horn, 5, 0.045, 0.03, h1, h2, 'cm_horn_b');
    cylBetween(Horn, 5, 0.03, 0, h2, ht, 'cm_horn_c');
    cylBetween(Gold, 5, 0.066, 0.06, lerp3(hb, h1, 0.06), lerp3(hb, h1, 0.28), 'cm_horn_band');
  }
}

// ---------------------------------------------------------------------------
// QA stage, validation, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 24;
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

// Join parts, validate contract, export (optional), keep object in scene for QA.
async function finalizeAndExport(key, name, doExport) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const root = D.objects.new(name, D.meshes.new(name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  parts = [];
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
  const b = { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) };
  const errs = [];
  if (tris > 2800) errs.push(`over triangle budget (${tris} > 2800)`);
  if (matList.length > 7) errs.push(`over material budget (${matList.length} > 7)`);
  if (Math.abs(mn[2]) > 0.003) errs.push(`not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < 0.92 || mx[2] > 1.08) errs.push(`height ${mx[2].toFixed(4)} outside 0.92-1.08`);
  const maxAbs = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (maxAbs > 0.42) errs.push(`footprint exceeds +-0.42 (${b.min.join(',')} .. ${b.max.join(',')})`);
  if (errs.length) {
    D.objects.remove(ob, { do_unlink: true });
    throw new Error(`${name} [${key}] contract violation: ${errs.join('; ')} | tris=${tris} mats=${matList.length} bounds=${JSON.stringify(b)}`);
  }
  const stats = {
    key, name, tris, verts: mesh.vertices.length, materials: matList, bounds: b, exported: false,
  };
  if (doExport) {
    const exp = await ba.asset.export({
      path: `${MODEL_DIR}/${name}.glb`, format: 'GLB', objects: [ob.name], apply_modifiers: true,
    });
    if (exp.gltf) {
      if (exp.gltf.triangles > 2800) throw new Error(`${name}: exported glb over triangle budget (${exp.gltf.triangles})`);
      if (exp.gltf.materials > 7) throw new Error(`${name}: exported glb over material budget (${exp.gltf.materials})`);
      if (exp.gltf.primitives > 7) throw new Error(`${name}: exported glb too many primitives (${exp.gltf.primitives})`);
    }
    stats.exported = true;
    stats.export = {
      path: exp.path, bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
    };
  }
  return { ob, stats };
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
    preset: 'scene', tile_width: 512, tile_height: 512, cols: 2,
    title: `mini_${key} (iterated) - 4-Angle QA`,
    views,
  });
  return {
    path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height,
    elapsed_ms: sheet.elapsed_ms, warnings: sheet.warnings || [],
  };
}

const BUILDERS = [
  { key: 'trial_reaver', name: 'mini_trial_reaver', fn: buildTrialReaver },
  { key: 'trial_commander', name: 'mini_trial_commander', fn: buildTrialCommander },
].filter((b) => !ONLY || b.key === ONLY);

await buildStage();

// Phase 1: build + validate both before any export/render (fail fast on budget).
const pre = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const { ob, stats } = await finalizeAndExport(b.key, b.name, false);
  D.objects.remove(ob, { do_unlink: true });
  pre.push(stats);
}

// Phase 2: build again, export, render QA sheet (if not no_render), then clean up.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const { ob, stats } = await finalizeAndExport(b.key, b.name, true);
  let sheet = { skipped: true };
  if (!NO_RENDER) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  D.objects.remove(ob, { do_unlink: true });
  results.push({ ...stats, sheet });
}

return { group: 'char18', minis: results, precheck: pre.map((p) => ({ key: p.key, tris: p.tris, bounds: p.bounds })) };
