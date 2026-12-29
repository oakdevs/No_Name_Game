// Baku Psychoscript: Wave-2 detail/uniqueness iteration for class08 group.
// Rebuilds two generic class tabletop minis (single joined multi-material GLB
// each) and renders a 4-angle QA contact sheet per mini under /tmp/baku_qa.
//
// Run (under the machine-wide Baku slot wrapper):
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-iter-class08 \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/iterate_class08.js
//
// Outputs (overwrite only these):
//   assets/models/units/mini_ironbreaker.glb   (stout forge-dwarf heavy infantry)
//   assets/models/units/mini_frost_warden.glb   (crystal-crowned ice sentinel)
//   /tmp/baku_qa/iterate_ironbreaker.png
//   /tmp/baku_qa/iterate_frost_warden.png
//
// Contract: faces -Y, feet at Z=0, <= 2800 tris, <= 7 materials, 1 mesh,
// footprint within +-0.42 in X/Y, height 0.92..1.08.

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

// Place an already-built object (local coords) into a rotated parent frame.
function mount(ob, loc, rot) {
  place(ob, [1, 1, 1], loc, rot);
  return ob;
}

// ===========================================================================
// 1. mini_ironbreaker — generic forge-dwarf heavy infantry (class iconic).
//    Gunmetal + charcoal plate with bronze/bright-bronze trim, dark braided
//    beard with bronze rings, ram-horned full helm with ember visor eyes,
//    huge layered pauldrons, short heavy bronze-hemmed charcoal cape, tall
//    kite-tower shield bearing a bronze gear + anvil crest with ember rune,
//    rune-etched two-tone warhammer with flared bronze faces + top spike.
//    Deliberately distinct from Thrain (blue-steel/red, orange beard, round
//    shield, block hammer) and Warden Dori (stone-grey/bronze, crenellated
//    rectangular tower shield, no cape).
// ===========================================================================

function buildIronbreaker() {
  const Gun = makeMat('IbkGunmetal', '#737d8a', 0.36, 0.80);
  const Coal = makeMat('IbkCharcoal', '#38383f', 0.86, 0.05);
  const Bronze = makeMat('IbkBronze', '#c07a36', 0.35, 0.78);
  const Bright = makeMat('IbkBrightBronze', '#e8ac5e', 0.26, 0.85);
  const Beard = makeMat('IbkBeard', '#6a4327', 0.80, 0.0);
  const Horn = makeMat('IbkHorn', '#e2d3b0', 0.50, 0.04);
  const Ember = makeMat('IbkEmberRune', '#ffb055', 0.30, 0.0, '#ff8628', 1.45);

  // ---- Stout armored legs: charcoal sabatons, bronze toes/knees, gunmetal greaves ----
  for (const sx of [-1, 1]) {
    shape(Coal, [0.185, 0.265, 0.105], [sx * 0.145, -0.035, 0.0525], [0, 0, sx * 0.05], null, 0.026, 'ib_boot');
    shape(Bronze, [0.145, 0.08, 0.07], [sx * 0.145, -0.155, 0.058], [0, 0, sx * 0.05], null, 0.016, 'ib_toecap');
    shape(Gun, [0.155, 0.17, 0.245], [sx * 0.145, -0.01, 0.24], null, dTaperBot(0.86, 0.86), 0.028, 'ib_greave');
    box(Bronze, [0.03, 0.028, 0.18], [sx * 0.145, -0.095, 0.245], null, 0, 'ib_shin_ridge');
    shape(Bronze, [0.11, 0.05, 0.11], [sx * 0.145, -0.088, 0.372], [0, Math.PI / 4, 0], null, 0.014, 'ib_knee_diamond');
    shape(Coal, [0.17, 0.19, 0.165], [sx * 0.145, 0.005, 0.44], null, dTaperTop(1.03, 1.03), 0.0, 'ib_thigh');
    box(Gun, [0.135, 0.05, 0.14], [sx * 0.145, -0.092, 0.45], null, 0, 'ib_cuisse');
  }

  // ---- Flared fauld with bronze hem, side tassets, belt, charcoal tabard with anvil ----
  shape(Gun, [0.46, 0.32, 0.17], [0, 0, 0.575], null, dTaperBot(1.10, 1.06), 0.034, 'ib_fauld');
  box(Bronze, [0.52, 0.365, 0.032], [0, 0, 0.508], null, 0, 'ib_fauld_hem');
  for (const sx of [-1, 1]) {
    shape(Gun, [0.135, 0.27, 0.205], [sx * 0.245, -0.01, 0.475], [0, sx * 0.18, 0], dTaperBot(0.80, 0.90), 0.026, 'ib_tasset');
    box(Bronze, [0.125, 0.235, 0.028], [sx * 0.268, -0.01, 0.39], [0, sx * 0.18, 0], 0, 'ib_tasset_rim');
  }
  shape(Coal, [0.475, 0.335, 0.062], [0, 0, 0.662], null, null, 0.014, 'ib_belt');
  box(Bright, [0.115, 0.04, 0.10], [0, -0.176, 0.662], null, 0, 'ib_buckle');
  box(Gun, [0.055, 0.02, 0.045], [0, -0.20, 0.662], null, 0, 'ib_buckle_inset');
  box(Ember, [0.026, 0.016, 0.026], [0, -0.208, 0.662], [0, Math.PI / 4, 0], 0, 'ib_buckle_ember');
  shape(Coal, [0.17, 0.04, 0.31], [0, -0.188, 0.505], [-0.06, 0, 0], dTaperBot(0.88, 1), 0.01, 'ib_tabard');
  box(Bronze, [0.155, 0.042, 0.028], [0, -0.207, 0.362], [-0.06, 0, 0], 0, 'ib_tabard_trim');
  // anvil crest on tabard
  box(Bright, [0.105, 0.022, 0.03], [0, -0.202, 0.478], [-0.06, 0, 0], 0, 'ib_tab_anvil_top');
  box(Bright, [0.045, 0.022, 0.034], [0, -0.203, 0.445], [-0.06, 0, 0], 0, 'ib_tab_anvil_waist');
  box(Bright, [0.085, 0.022, 0.026], [0, -0.205, 0.416], [-0.06, 0, 0], 0, 'ib_tab_anvil_base');
  box(Ember, [0.026, 0.016, 0.026], [0, -0.216, 0.446], [-0.06, Math.PI / 4, 0], 0, 'ib_tab_anvil_ember');

  // ---- Barrel cuirass, gorget, bronze shoulder straps, rivets ----
  shape(Gun, [0.52, 0.35, 0.31], [0, 0, 0.79], null, (c) => {
    if (c.z < 0) { c.x *= 0.78; c.y *= 0.84; } else { c.x *= 0.92; c.y *= 0.93; }
  }, 0.055, 'ib_cuirass');
  for (const sx of [-1, 1]) {
    strut(Bronze, [sx * 0.165, -0.165, 0.675], [sx * 0.155, -0.14, 0.905], 0.05, 0.028, 0, 'ib_strap', [0, 0, 1]);
    box(Bright, [0.05, 0.022, 0.05], [sx * 0.168, -0.178, 0.865], [0, Math.PI / 4, 0], 0, 'ib_chest_rivet');
  }
  cone(Gun, 8, 0.155, 0.125, 0.085, [0, 0, 0.945], null, 'ib_gorget');
  box(Bronze, [0.31, 0.275, 0.028], [0, -0.002, 0.912], null, 0, 'ib_gorget_bronze');

  // ---- Huge layered pauldrons (cap + bronze crest + lame + bronze trim + diamond) ----
  for (const sx of [-1, 1]) {
    shape(Gun, [0.225, 0.30, 0.15], [sx * 0.268, 0, 0.915], [0, sx * 0.24, 0], dTaperBot(0.80, 0.86), 0.044, 'ib_pauldron');
    box(Bronze, [0.06, 0.315, 0.036], [sx * 0.268, 0, 0.986], [0, sx * 0.24, 0], 0, 'ib_pauldron_crest');
    shape(Gun, [0.19, 0.265, 0.085], [sx * 0.308, 0, 0.855], [0, sx * 0.5, 0], dTaperBot(0.85, 0.90), 0.026, 'ib_pauldron_lame');
    box(Bronze, [0.175, 0.245, 0.026], [sx * 0.33, 0, 0.812], [0, sx * 0.5, 0], 0, 'ib_pauldron_trim');
    box(Bright, [0.058, 0.024, 0.058], [sx * 0.262, -0.152, 0.915], [0, Math.PI / 4, 0], 0, 'ib_pauldron_boss');
  }

  // ---- Short heavy charcoal cape, bronze hem, scalloped points, back sigil ----
  shape(Coal, [0.40, 0.06, 0.24], [0, 0.195, 0.855], [0.32, 0, 0], dTaperTop(0.86, 1), 0.014, 'ib_cape_upper');
  shape(Coal, [0.44, 0.06, 0.26], [0, 0.268, 0.685], [0.44, 0, 0], dTaperBot(1.02, 1), 0.014, 'ib_cape_mid');
  box(Coal, [0.41, 0.055, 0.20], [0, 0.322, 0.50], [0.24, 0, 0], 0, 'ib_cape_low');
  box(Bronze, [0.395, 0.06, 0.03], [0, 0.342, 0.415], [0.24, 0, 0], 0, 'ib_cape_hem');
  for (const fx of [-0.125, 0, 0.125]) {
    shape(Coal, [0.085, 0.045, 0.08], [fx, 0.352, 0.372], [0.24, 0, fx * 0.6], dTaperBot(0.5, 1), 0, 'ib_cape_flap');
  }
  // bronze anvil crest on the back of the cape (matches shield + tabard heraldry)
  const capeSurf = (dz) => l2w([0, 0.268, 0.685], [0.44, 0, 0], [0, 0.036, dz]);
  mount(box(Bright, [0.135, 0.022, 0.038], [0, 0, 0], null, 0, 'ib_cape_anvil_top'), capeSurf(0.026), [0.44, 0, 0]);
  mount(box(Bright, [0.056, 0.022, 0.042], [0, 0, 0], null, 0, 'ib_cape_anvil_waist'), capeSurf(-0.008), [0.44, 0, 0]);
  mount(box(Bright, [0.108, 0.022, 0.032], [0, 0, 0], null, 0, 'ib_cape_anvil_base'), capeSurf(-0.045), [0.44, 0, 0]);

  // ---- Left arm (+X) + kite-tower shield with bronze gear + anvil crest ----
  const shL = [0.262, 0.0, 0.865];
  const elL = [0.325, -0.05, 0.762];
  const handL = [0.30, -0.19, 0.755];
  strut(Gun, shL, elL, 0.12, 0.13, 0.026, 'ib_uparm_l', [0, 0, 1]);
  ico(Bronze, [0.068, 0.068, 0.068], elL, null, 1, 'ib_elbow_l');
  strut(Gun, elL, handL, 0.115, 0.12, 0.024, 'ib_forearm_l', [0, 0, 1]);
  shape(Coal, [0.10, 0.11, 0.11], [0.295, -0.205, 0.752], null, null, 0.02, 'ib_hand_l');

  const sLoc = [0.25, -0.245, 0.70];
  const sRot = [-0.04, 0, -0.06];
  const sOuter = [
    [-0.075, 0, 0.245], [0.0, 0, 0.275], [0.075, 0, 0.245], [0.14, 0, 0.185],
    [0.15, 0, 0.03], [0.125, 0, -0.12], [0.07, 0, -0.24], [0.0, 0, -0.33],
    [-0.07, 0, -0.24], [-0.125, 0, -0.12], [-0.15, 0, 0.03], [-0.14, 0, 0.185],
  ];
  mount(plate(Bronze, sOuter, [0, 0.06, 0], 0, 'ib_shield_rim'), sLoc, sRot);
  mount(plate(Coal, sOuter.map((p) => [p[0] * 0.85, -0.008, p[2] * 0.85 + 0.004]), [0, 0.03, 0], 0, 'ib_shield_face'), sLoc, sRot);
  const logo = [0, 0.02];
  const gearY = -0.03;
  // gear ring disc + charcoal well + 8 teeth
  mount(cone(Bronze, 8, 0.108, 0.108, 0.03, [logo[0], gearY, logo[1]], [Math.PI / 2, 0, 0], 'ib_shield_gear'), sLoc, sRot);
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
    const r = 0.103;
    const tooth = box(Bronze, [0.034, 0.028, 0.04], [logo[0] + Math.sin(a) * r, gearY, logo[1] + Math.cos(a) * r], [0, a, 0], 0, 'ib_shield_tooth');
    mount(tooth, sLoc, sRot);
  }
  mount(cone(Coal, 8, 0.076, 0.076, 0.034, [logo[0], gearY - 0.008, logo[1]], [Math.PI / 2, 0, 0], 'ib_shield_well'), sLoc, sRot);
  // anvil crest inside the gear
  const ay = gearY - 0.036;
  for (const [nm, sz, off] of [
    ['top', [0.118, 0.022, 0.032], [0, 0, 0.024]],
    ['waist', [0.046, 0.022, 0.036], [0, 0, -0.008]],
    ['base', [0.094, 0.022, 0.028], [0, 0, -0.04]],
  ]) {
    const b = box(Bright, sz, [logo[0] + off[0], ay, logo[1] + off[2]], [0, 0, 0], 0, `ib_shield_anvil_${nm}`);
    mount(b, sLoc, sRot);
  }
  const gem = box(Ember, [0.022, 0.016, 0.022], [logo[0], ay - 0.014, logo[1] + 0.024], [0, Math.PI / 4, 0], 0, 'ib_shield_anvil_ember');
  mount(gem, sLoc, sRot);

  // ---- Right arm (-X) + rune warhammer (flared bronze faces, ember runes, top spike) ----
  const shR = [-0.262, 0.0, 0.865];
  const elR = [-0.325, -0.05, 0.762];
  const handR = [-0.262, -0.22, 0.80];
  strut(Gun, shR, elR, 0.12, 0.13, 0.026, 'ib_uparm_r', [0, 0, 1]);
  ico(Bronze, [0.068, 0.068, 0.068], elR, null, 1, 'ib_elbow_r');
  strut(Gun, elR, handR, 0.115, 0.12, 0.024, 'ib_forearm_r', [0, 0, 1]);
  shape(Coal, [0.10, 0.11, 0.11], [-0.262, -0.23, 0.80], null, null, 0.02, 'ib_hand_r');

  const hx = -0.25, hy = -0.215;
  cylBetween(Coal, 6, 0.029, 0.029, [hx, hy, 0.06], [hx, hy, 0.90], 'ib_haft');
  cylBetween(Bronze, 6, 0.05, 0.010, [hx, hy, 0.10], [hx, hy, 0.018], 'ib_pommel_spike');
  for (const z of [0.34, 0.56]) {
    cone(Bronze, 6, 0.04, 0.04, 0.032, [hx, hy, z], null, 'ib_haft_ring');
  }
  cone(Bronze, 6, 0.066, 0.054, 0.075, [hx, hy, 0.838], null, 'ib_haft_collar');
  shape(Gun, [0.16, 0.21, 0.21], [hx, hy, 0.94], null, null, 0.024, 'ib_hammer_core');
  box(Bronze, [0.158, 0.216, 0.026], [hx, hy, 1.032], null, 0, 'ib_hammer_band_top');
  box(Bronze, [0.158, 0.216, 0.026], [hx, hy, 0.848], null, 0, 'ib_hammer_band_bot');
  for (const f of [-1, 1]) {
    const sgn = f;
    shape(Bright, [0.072, 0.236, 0.236], [hx + sgn * 0.104, hy, 0.94], null, (c) => {
      if (c.x * sgn > 0) { c.y *= 1.06; c.z *= 1.06; }
    }, 0.02, 'ib_hammer_face');
  }
  cone(Bronze, 4, 0.05, 0.004, 0.07, [hx, hy, 1.04], null, 'ib_hammer_top_spike');
  // ember runes on both hammer faces (vertical bar + diamond) + core ember
  for (const f of [-1, 1]) {
    const fx = hx + f * 0.104;
    box(Ember, [0.017, 0.022, 0.072], [fx, hy - 0.128, 0.93], null, 0, 'ib_hammer_rune_bar');
    box(Ember, [0.03, 0.022, 0.03], [fx, hy - 0.129, 0.982], [0, Math.PI / 4, 0], 0, 'ib_hammer_rune_gem');
  }
  box(Ember, [0.032, 0.02, 0.044], [hx, hy - 0.106, 0.94], null, 0, 'ib_hammer_core_rune');

  // ---- Ram-horned full helm with ember visor eyes, braided dark beard ----
  shape(Gun, [0.235, 0.245, 0.18], [0, -0.015, 0.952], null, (c) => {
    if (c.z > 0) { c.x *= 0.84; c.y *= 0.88; }
  }, 0.04, 'ib_helm');
  shape(Bronze, [0.248, 0.262, 0.04], [0, -0.015, 0.958], null, null, 0.01, 'ib_helm_brow_band');
  box(Bronze, [0.034, 0.245, 0.04], [0, -0.012, 1.036], null, 0, 'ib_helm_crest');
  box(Coal, [0.175, 0.022, 0.04], [0, -0.14, 0.94], null, 0, 'ib_visor_slit');
  for (const sx of [-1, 1]) {
    box(Ember, [0.038, 0.016, 0.02], [sx * 0.048, -0.148, 0.94], null, 0, 'ib_visor_eye');
    box(Gun, [0.055, 0.075, 0.115], [sx * 0.092, -0.115, 0.898], null, 0, 'ib_cheek_guard');
  }
  box(Bronze, [0.03, 0.026, 0.09], [0, -0.152, 0.952], null, 0, 'ib_nasal');
  // horns: bronze socket + two curved ivory segments (base -> mid -> inward tip)
  for (const sx of [-1, 1]) {
    const h0 = [sx * 0.108, -0.022, 0.998];
    const h2 = [sx * 0.248, -0.036, 1.038];
    const h3 = [sx * 0.214, -0.072, 1.074];
    cylBetween(Bright, 5, 0.064, 0.052, [sx * 0.085, -0.02, 0.992], [sx * 0.132, -0.022, 1.004], 'ib_horn_socket');
    cylBetween(Horn, 5, 0.054, 0.036, h0, h2, 'ib_horn_base');
    cylBetween(Horn, 4, 0.036, 0.004, h2, h3, 'ib_horn_tip');
  }
  // moustache + beard mass
  box(Beard, [0.075, 0.045, 0.038], [0.05, -0.16, 0.89], [0, 0.35, 0], 0, 'ib_moustache_l');
  box(Beard, [0.075, 0.045, 0.038], [-0.05, -0.16, 0.89], [0, -0.35, 0], 0, 'ib_moustache_r');
  shape(Beard, [0.17, 0.085, 0.13], [0, -0.155, 0.83], [0.10, 0, 0], dTaperBot(0.75, 1), 0.024, 'ib_beard');
  // central braid with two bronze rings + tip
  cylBetween(Beard, 6, 0.04, 0.026, [0, -0.19, 0.80], [0, -0.208, 0.665], 'ib_beard_braid');
  cylBetween(Bright, 6, 0.044, 0.044, [0, -0.194, 0.762], [0, -0.198, 0.727], 'ib_beard_ring_a');
  cone(Beard, 5, 0.028, 0.006, 0.06, [0, -0.21, 0.638], [0.15, 0, 0], 'ib_beard_tip');
  // side braids with bronze rings
  for (const sx of [-1, 1]) {
    const p0 = [sx * 0.072, -0.185, 0.842];
    const p1 = [sx * 0.10, -0.20, 0.71];
    cylBetween(Beard, 5, 0.028, 0.02, p0, p1, 'ib_side_braid');
    cylBetween(Bright, 5, 0.033, 0.033, lerp3(p0, p1, 0.72), lerp3(p0, p1, 0.90), 'ib_side_ring');
  }
}

// ===========================================================================
// 2. mini_frost_warden — generic ice sentinel (class iconic).
//    Pale silver / glacier-blue plate, white-blue split-tail cloak, thick
//    snow-fur mantle, crystal-crowned and ice-horned full helm with glowing
//    eyes, crystal-shard pauldrons, faceted crystal spear (two-tone leaf blade
//    + swept crystal wings + ribbon), and a HEATER shield on the left arm
//    bearing a 6-spoke silver snowflake with a crystal boss. Distinct from
//    Eira (bare face + silver hair, deep-blue fur-trimmed cape, round shield
//    on right, plain diamond spear on left, silver/ice-blue palette).
// ===========================================================================

function buildFrostWarden() {
  const Plate = makeMat('FwdPlate', '#b6d0e6', 0.30, 0.78);
  const Silver = makeMat('FwdSilver', '#dfeaf4', 0.24, 0.88);
  const IceBlue = makeMat('FwdIceBlue', '#4a8ac6', 0.46, 0.30);
  const Navy = makeMat('FwdNavy', '#223650', 0.80, 0.05);
  const Fur = makeMat('FwdFur', '#edf2f7', 0.95, 0.0);
  const Cloak = makeMat('FwdCloak', '#a9c8e4', 0.88, 0.0);
  const Crystal = makeMat('FwdCrystal', '#9ce0ff', 0.14, 0.05, '#4fbcff', 1.3);

  // ---- Legs: navy boots + silver toes, fur cuffs, pale plate greaves, ice knees ----
  for (const sx of [-1, 1]) {
    shape(Navy, [0.145, 0.235, 0.095], [sx * 0.11, -0.035, 0.0475], [0, 0, sx * 0.05], null, 0.024, 'fw_boot');
    shape(Silver, [0.115, 0.075, 0.06], [sx * 0.11, -0.145, 0.05], [0, 0, sx * 0.05], null, 0.014, 'fw_toecap');
    ico(Fur, [0.098, 0.105, 0.055], [sx * 0.11, -0.005, 0.135], null, 1, 'fw_boot_fur');
    shape(Plate, [0.13, 0.15, 0.215], [sx * 0.11, -0.005, 0.24], null, dTaperBot(0.84, 0.84), 0.028, 'fw_greave');
    shape(Silver, [0.095, 0.055, 0.095], [sx * 0.11, -0.078, 0.37], [0, Math.PI / 4, 0], null, 0.014, 'fw_knee_cop');
    cone(Crystal, 4, 0.022, 0.002, 0.075, [sx * 0.11, -0.122, 0.415], [0.6, 0, 0], 'fw_knee_shard');
    shape(Navy, [0.15, 0.17, 0.19], [sx * 0.105, 0.005, 0.455], null, dTaperTop(1.05, 1.04), 0.0, 'fw_thigh');
    box(IceBlue, [0.125, 0.045, 0.15], [sx * 0.105, -0.082, 0.46], null, 0, 'fw_cuisse');
  }

  // ---- Fauld, silver hem, pointed ice-blue tassets, navy belt, blue tabard ----
  shape(Plate, [0.355, 0.265, 0.145], [0, 0, 0.615], null, dTaperBot(1.16, 1.10), 0.03, 'fw_fauld');
  box(Silver, [0.418, 0.30, 0.03], [0, 0, 0.555], null, 0, 'fw_fauld_hem');
  for (const sx of [-1, 1]) {
    shape(IceBlue, [0.115, 0.235, 0.215], [sx * 0.215, 0, 0.525], [0, sx * 0.20, 0], dTaperBot(0.55, 0.90), 0.022, 'fw_tasset');
    box(Silver, [0.03, 0.024, 0.03], [sx * 0.228, -0.118, 0.575], [0, Math.PI / 4, 0], 0, 'fw_tasset_stud');
  }
  shape(Navy, [0.375, 0.275, 0.055], [0, 0, 0.675], null, null, 0.014, 'fw_belt');
  box(Silver, [0.07, 0.03, 0.07], [0, -0.142, 0.675], [0, Math.PI / 4, 0], 0, 'fw_buckle');
  box(Crystal, [0.034, 0.02, 0.034], [0, -0.158, 0.675], [0, Math.PI / 4, 0], 0, 'fw_buckle_gem');
  shape(IceBlue, [0.135, 0.035, 0.275], [0, -0.155, 0.49], [-0.05, 0, 0], dTaperBot(0.55, 1), 0.01, 'fw_tabard');
  box(Silver, [0.078, 0.04, 0.026], [0, -0.165, 0.368], [-0.05, 0, 0], 0, 'fw_tabard_trim');
  box(Crystal, [0.042, 0.022, 0.042], [0, -0.178, 0.455], [-0.05, Math.PI / 4, 0], 0, 'fw_tabard_gem');

  // ---- Torso: pale breastplate, ice-blue chest panel, silver rim, crystal core ----
  shape(Plate, [0.42, 0.29, 0.28], [0, 0, 0.82], null, (c) => {
    if (c.z < 0) { c.x *= 0.76; c.y *= 0.86; } else { c.x *= 1.03; c.y *= 0.98; }
  }, 0.046, 'fw_cuirass');
  shape(IceBlue, [0.20, 0.05, 0.185], [0, -0.142, 0.835], [0.06, 0, 0], dTaperBot(0.6, 1), 0.016, 'fw_chest_panel');
  box(Silver, [0.255, 0.036, 0.028], [0, -0.152, 0.9], null, 0, 'fw_chest_rim');
  ico(Crystal, [0.042, 0.03, 0.058], [0, -0.176, 0.84], null, 1, 'fw_core_gem');
  box(Silver, [0.31, 0.255, 0.028], [0, 0, 0.712], null, 0, 'fw_waist_band');
  cone(Silver, 8, 0.128, 0.1, 0.06, [0, 0, 0.955], null, 'fw_gorget');

  // ---- Thick snow-fur mantle across shoulders + back drape ----
  ico(Fur, [0.295, 0.14, 0.105], [0, 0.075, 0.925], null, 1, 'fw_fur_back');
  ico(Fur, [0.15, 0.16, 0.11], [0.205, 0.005, 0.92], null, 1, 'fw_fur_l');
  ico(Fur, [0.15, 0.16, 0.11], [-0.205, 0.005, 0.92], null, 1, 'fw_fur_r');
  ico(Fur, [0.11, 0.08, 0.082], [0.13, -0.095, 0.905], null, 1, 'fw_fur_fl');
  ico(Fur, [0.11, 0.08, 0.082], [-0.13, -0.095, 0.905], null, 1, 'fw_fur_fr');
  box(Fur, [0.30, 0.06, 0.15], [0, 0.195, 0.845], [0.38, 0, 0], 0, 'fw_fur_drape');

  // ---- Pauldrons: pale cap + ice-blue lame + silver trim + crystal shard cluster ----
  for (const sx of [-1, 1]) {
    shape(Plate, [0.205, 0.25, 0.125], [sx * 0.27, 0, 0.94], [0, sx * 0.24, 0], dTaperBot(0.82, 0.88), 0.034, 'fw_pauldron');
    shape(IceBlue, [0.16, 0.215, 0.075], [sx * 0.305, 0, 0.875], [0, sx * 0.5, 0], dTaperBot(0.85, 0.90), 0.022, 'fw_pauldron_lame');
    box(Silver, [0.152, 0.222, 0.022], [sx * 0.325, 0, 0.843], [0, sx * 0.5, 0], 0, 'fw_pauldron_trim');
    box(Silver, [0.052, 0.022, 0.052], [sx * 0.258, -0.128, 0.935], [0, Math.PI / 4, 0], 0, 'fw_pauldron_stud');
    cone(Crystal, 4, 0.038, 0.002, 0.085, [sx * 0.312, 0.0, 0.992], [0, sx * 0.55, 0], 'fw_pauldron_shard_a');
    cone(Crystal, 4, 0.028, 0.002, 0.066, [sx * 0.342, 0.045, 0.965], [0.25, sx * 0.75, 0], 'fw_pauldron_shard_b');
    cone(Crystal, 4, 0.026, 0.002, 0.062, [sx * 0.325, -0.045, 0.965], [-0.25, sx * 0.7, 0], 'fw_pauldron_shard_c');
  }

  // ---- White-blue cloak: three tiers + split swallow tails, silver hems, back snowflake rune ----
  const cTop = [0, 0.20, 0.86];
  const cTopRot = [0.30, 0, 0];
  const cMid = [0, 0.272, 0.675];
  const cMidRot = [0.46, 0, 0];
  shape(Cloak, [0.42, 0.07, 0.24], cTop, cTopRot, dTaperTop(0.86, 1), 0.016, 'fw_cloak_upper');
  shape(Cloak, [0.46, 0.065, 0.28], cMid, cMidRot, dTaperBot(1.04, 1), 0.014, 'fw_cloak_mid');
  for (const sx of [-1, 1]) {
    shape(Cloak, [0.21, 0.055, 0.25], [sx * 0.118, 0.322, 0.45], [0.24, 0, sx * 0.06], dTaperBot(0.82, 1), 0.012, 'fw_cloak_tail');
    box(Silver, [0.185, 0.058, 0.028], [sx * 0.118, 0.352, 0.33], [0.24, 0, sx * 0.06], 0, 'fw_cloak_hem');
  }
  // crystal snowflake rune on the back of the mid cloak tier
  const runeLocal = (lx, lz, size, extraRot, name) => {
    const ob = box(Crystal, size, [0, 0, 0], extraRot, 0, name);
    mount(ob, l2w(cMid, cMidRot, [lx, 0.036, lz]), cMidRot);
    return ob;
  };
  runeLocal(0, 0.0, [0.066, 0.02, 0.066], [0, Math.PI / 4, 0], 'fw_cloak_rune_c');
  for (const [dx, dz] of [[0.07, 0], [-0.07, 0], [0, 0.07], [0, -0.07]]) {
    runeLocal(dx, dz, [0.036, 0.02, 0.036], [0, Math.PI / 4, 0], 'fw_cloak_rune_petal');
  }

  // ---- Left arm (+X) + heater shield with 6-spoke silver snowflake + crystal boss ----
  const shL = [0.25, 0.0, 0.885];
  const elL = [0.32, -0.05, 0.78];
  const handL = [0.285, -0.20, 0.765];
  strut(Plate, shL, elL, 0.11, 0.12, 0.024, 'fw_uparm_l', [0, 0, 1]);
  ico(Silver, [0.062, 0.062, 0.062], elL, null, 1, 'fw_elbow_l');
  strut(IceBlue, elL, handL, 0.105, 0.11, 0.022, 'fw_forearm_l', [0, 0, 1]);
  shape(Navy, [0.09, 0.10, 0.10], [0.285, -0.215, 0.762], null, null, 0.018, 'fw_hand_l');

  const sLoc = [0.248, -0.245, 0.70];
  const sRot = [-0.03, 0, -0.06];
  const hOuter = [
    [0.0, 0, 0.255], [0.085, 0, 0.225], [0.145, 0, 0.15], [0.15, 0, 0.02],
    [0.12, 0, -0.11], [0.06, 0, -0.24], [0.0, 0, -0.32], [-0.06, 0, -0.24],
    [-0.12, 0, -0.11], [-0.15, 0, 0.02], [-0.145, 0, 0.15], [-0.085, 0, 0.225],
  ];
  mount(plate(Silver, hOuter, [0, 0.06, 0], 0, 'fw_shield_rim'), sLoc, sRot);
  mount(plate(IceBlue, hOuter.map((p) => [p[0] * 0.85, -0.008, p[2] * 0.85]), [0, 0.03, 0], 0, 'fw_shield_face'), sLoc, sRot);
  // snowflake: hub disc + 3 crossing spokes + 6 diamond tips + crystal boss
  const hub = [0, 0.0];
  mount(cone(Silver, 8, 0.07, 0.07, 0.026, [hub[0], -0.026, hub[1]], [Math.PI / 2, 0, 0], 'fw_shield_hub'), sLoc, sRot);
  for (let k = 0; k < 3; k++) {
    const ang = k * Math.PI / 3;
    const ob = box(Silver, [0.026, 0.024, 0.24], [0, 0, 0], [0, ang, 0], 0, 'fw_shield_spoke');
    mount(ob, l2w(sLoc, sRot, [hub[0], -0.046, hub[1]]), sRot);
  }
  for (let k = 0; k < 6; k++) {
    const ang = k * Math.PI / 3 + Math.PI / 2;
    const local = [hub[0] + Math.sin(ang) * 0.13, -0.046, hub[1] + Math.cos(ang) * 0.13];
    const ob = box(Silver, [0.03, 0.024, 0.03], [0, 0, 0], [0, Math.PI / 4, 0], 0, 'fw_shield_spoke_tip');
    mount(ob, l2w(sLoc, sRot, local), sRot);
  }
  const boss = ico(Crystal, [0.058, 0.038, 0.058], [0, 0, 0], null, 1, 'fw_shield_boss');
  mount(boss, l2w(sLoc, sRot, [hub[0], -0.064, hub[1]]), sRot);

  // ---- Right arm (-X) + faceted crystal spear (leaf blade, swept wings, ribbon) ----
  const shR = [-0.25, 0.0, 0.885];
  const elR = [-0.328, -0.06, 0.765];
  const handR = [-0.278, -0.228, 0.80];
  strut(Plate, shR, elR, 0.11, 0.12, 0.024, 'fw_uparm_r', [0, 0, 1]);
  ico(Silver, [0.062, 0.062, 0.062], elR, null, 1, 'fw_elbow_r');
  strut(IceBlue, elR, handR, 0.105, 0.11, 0.022, 'fw_forearm_r', [0, 0, 1]);
  shape(Navy, [0.09, 0.10, 0.10], [-0.278, -0.238, 0.80], null, null, 0.018, 'fw_hand_r');

  const SB = [-0.312, 0.055, 0.014];
  const ST = [-0.272, -0.25, 0.875];
  cylBetween(Navy, 6, 0.022, 0.022, SB, ST, 'fw_spear_shaft');
  shaftBand(Silver, SB, ST, 0.0, 0.055, 0.031, 6, 'fw_spear_butt');
  shaftBand(Silver, SB, ST, 0.44, 0.05, 0.03, 6, 'fw_spear_grip');
  // axis-extended crystal head
  const ax = Vector(ST).sub(Vector(SB));
  const alen = ax.length;
  const axn = ax.div(alen);
  const P = (base, t) => {
    const v = Vector(base).add(axn.mul(t));
    return [v.x, v.y, v.z];
  };
  const C0 = ST;
  const Cmid = P(C0, 0.085);
  const Ctip = P(C0, 0.205);
  cylBetween(Silver, 6, 0.042, 0.034, P(C0, -0.045), P(C0, 0.012), 'fw_spear_collar');
  cylBetween(Crystal, 4, 0.03, 0.072, C0, Cmid, 'fw_spear_blade_low');
  cylBetween(Crystal, 4, 0.072, 0.003, Cmid, Ctip, 'fw_spear_blade_high');
  // crystal crossguard wings swept out/back
  const wingL = P(C0, 0.0);
  cylBetween(Crystal, 4, 0.03, 0.003, wingL, [wingL[0] + 0.098, wingL[1] + 0.012, wingL[2] + 0.028], 'fw_spear_wing_a');
  cylBetween(Crystal, 4, 0.03, 0.003, wingL, [wingL[0] - 0.098, wingL[1] + 0.012, wingL[2] + 0.028], 'fw_spear_wing_b');
  // trailing ice-blue ribbon + silver streamer
  const e1 = P(C0, -0.04);
  plate(IceBlue, [
    [e1[0] - 0.012, e1[1] - 0.02, e1[2] + 0.04], [e1[0] - 0.012, e1[1] - 0.02, e1[2] - 0.035],
    [e1[0] - 0.13, e1[1] + 0.035, e1[2] - 0.115], [e1[0] - 0.12, e1[1] + 0.035, e1[2] - 0.02],
  ], [0, 0.012, 0], 0, 'fw_spear_ribbon_a');
  plate(Cloak, [
    [e1[0] + 0.01, e1[1] - 0.005, e1[2] + 0.035], [e1[0] + 0.01, e1[1] - 0.005, e1[2] - 0.025],
    [e1[0] + 0.095, e1[1] + 0.05, e1[2] - 0.085], [e1[0] + 0.088, e1[1] + 0.05, e1[2] - 0.015],
  ], [0, 0.012, 0], 0, 'fw_spear_ribbon_b');

  // ---- Crystal-crowned, ice-horned full helm with glowing eyes + snow-fur crest ----
  shape(Plate, [0.20, 0.215, 0.165], [0, -0.02, 0.965], null, (c) => {
    if (c.z > 0) { c.x *= 0.84; c.y *= 0.88; }
  }, 0.036, 'fw_helm');
  box(IceBlue, [0.208, 0.226, 0.04], [0, -0.02, 0.975], null, 0, 'fw_helm_crown_band');
  box(Silver, [0.216, 0.234, 0.018], [0, -0.02, 0.997], null, 0, 'fw_helm_brow_trim');
  box(Navy, [0.15, 0.022, 0.034], [0, -0.127, 0.972], null, 0, 'fw_visor_slit');
  for (const sx of [-1, 1]) {
    box(Crystal, [0.036, 0.016, 0.018], [sx * 0.04, -0.138, 0.972], null, 0, 'fw_visor_eye');
    box(Plate, [0.052, 0.075, 0.095], [sx * 0.086, -0.108, 0.918], null, 0, 'fw_cheek_guard');
    box(Silver, [0.024, 0.02, 0.024], [sx * 0.09, -0.148, 0.925], [0, Math.PI / 4, 0], 0, 'fw_cheek_stud');
  }
  box(Silver, [0.028, 0.026, 0.105], [0, -0.144, 0.955], null, 0, 'fw_nasal');
  // snow-fur crest behind helm + ice horns
  ico(Fur, [0.078, 0.095, 0.052], [0, 0.078, 1.015], null, 1, 'fw_helm_fur_a');
  ico(Fur, [0.062, 0.08, 0.045], [0, 0.14, 0.99], null, 1, 'fw_helm_fur_b');
  for (const sx of [-1, 1]) {
    cylBetween(Silver, 5, 0.048, 0.038, [sx * 0.082, -0.012, 0.995], [sx * 0.148, -0.008, 1.006], 'fw_horn_socket');
    cylBetween(Crystal, 6, 0.038, 0.028, [sx * 0.142, -0.008, 1.004], [sx * 0.208, 0.004, 1.032], 'fw_horn_a');
    cylBetween(Crystal, 5, 0.028, 0.003, [sx * 0.208, 0.004, 1.032], [sx * 0.254, 0.028, 1.068], 'fw_horn_b');
  }
  // crystal crown: tall central shard + two side shards + back shard
  cone(Crystal, 4, 0.038, 0.002, 0.105, [0, -0.06, 1.022], [0.22, 0, 0], 'fw_crown_c');
  cone(Crystal, 4, 0.028, 0.002, 0.08, [0.074, -0.045, 1.012], [0.15, 0.35, 0], 'fw_crown_l');
  cone(Crystal, 4, 0.028, 0.002, 0.08, [-0.074, -0.045, 1.012], [0.15, -0.35, 0], 'fw_crown_r');
  cone(Crystal, 4, 0.026, 0.002, 0.072, [0, 0.035, 1.02], [-0.35, 0, 0], 'fw_crown_b');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 24;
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
  if (maxAbs > 0.42) throw new Error(`${name}: footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))}) tris=${tris}`);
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
  return await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - iterate QA`,
    views,
  });
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'ironbreaker', name: 'mini_ironbreaker', fn: buildIronbreaker },
  { key: 'frost_warden', name: 'mini_frost_warden', fn: buildFrostWarden },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  let sheet = { skipped: true };
  try {
    const sh = await renderSheet(b.key, stats.bounds.max[2]);
    sheet = { path: sh.path, width: sh.width, height: sh.height, elapsed_ms: sh.elapsed_ms };
  } catch (e) {
    sheet = { error: String(e) };
  }
  D.objects.remove(stats.ob, { do_unlink: true });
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
}

return { minis: results };
