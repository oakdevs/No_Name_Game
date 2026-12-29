// Baku Psychoscript: Wave 2 detail/uniqueness iteration pass for class06:
//   mini_dark_mage.glb  — classic hooded shadow sorcerer (black/indigo robes,
//                         bone/silver trim, faceless hood + glowing violet eyes,
//                         layered high collar/mantle, gnarled skull staff with
//                         violet flame, floating dark orb, belt grimoire, athame)
//   mini_berserker.glb  — wild human barbarian (tan/red-brown skin, horned iron
//                         helm, copper braided beard, layered wolf-fur mantle,
//                         pelt skirt, woad-painted bare chest/arms, arm wraps,
//                         huge double-bitted battle axe, round wooden buckler,
//                         bone fang + skull trophies)
//
// Output: assets/models/units/mini_dark_mage.glb, mini_berserker.glb
// QA:     /tmp/baku_qa/iterate_dark_mage.png, /tmp/baku_qa/iterate_berserker.png
//
// Run (wrapped in /tmp/opencode/baku_slot_run.sh):
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-iter-class06 \
//     script --timeout_ms 600000 --root <repo> tools/baku/iterate_class06.js
//
// Contracts: single joined multi-material mesh, <= 2800 tris, <= 7 materials,
// faces -Y, feet at Z = 0, footprint <= +-0.42, height 0.92-1.08.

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

// Curved band / ring in the XZ plane (centered at center, depth along Y), angles in radians.
function arc(mat, segments, radius, thick, depth, center, a0, a1, name, bevel) {
  for (let i = 0; i < segments; i++) {
    const t0 = a0 + (a1 - a0) * i / segments;
    const t1 = a0 + (a1 - a0) * (i + 1) / segments;
    const p0 = [center[0] + radius * Math.cos(t0), center[1], center[2] + radius * Math.sin(t0)];
    const p1 = [center[0] + radius * Math.cos(t1), center[1], center[2] + radius * Math.sin(t1)];
    const dx = p1[0] - p0[0];
    const dz = p1[2] - p0[2];
    const L = Math.hypot(dx, dz);
    const ex = [dx / L, 0, dz / L];
    const ey = [0, 1, 0];
    const ez = [-ex[2], 0, ex[0]];
    const mid = [(p0[0] + p1[0]) * 0.5, center[1], (p0[2] + p1[2]) * 0.5];
    boxOriented(mat, [L * 1.08, depth, thick], mid, ex, ey, ez, bevel || 0, name);
  }
}

// ===========================================================================
// 1. mini_dark_mage — classic hooded shadow sorcerer
//    Black/indigo layered robes + wide silver-trimmed mantle + high flared
//    collar wings, faceless void hood with glowing violet eyes and curved
//    cowl peak, skull-topped gnarled staff with violet flame, floating dark
//    orb with violet core over the open palm, hip grimoire, athame + bone charms.
// ===========================================================================

function buildDarkMage() {
  const Robe = makeMat('DmRobe', '#1d1b2e', 0.86, 0.0);
  const Indigo = makeMat('DmIndigo', '#27246b', 0.68, 0.0);
  const Bone = makeMat('DmBone', '#ddd3b6', 0.56, 0.02);
  const Silver = makeMat('DmSilver', '#b6bfce', 0.30, 0.85);
  const Wood = makeMat('DmWood', '#3d2e29', 0.88, 0.0);
  const Void = makeMat('DmVoid', '#08070e', 0.95, 0.0);
  const Glow = makeMat('DmGlow', '#8f3fff', 0.35, 0.0, '#8a36ff', 2.4);

  // ---- Boots peeking from under the under-robe, with silver toe caps ----
  for (const sx of [-1, 1]) {
    box(Robe, [0.112, 0.20, 0.095], [sx * 0.085, -0.10, 0.0475], null, 0.02, 'dm_boot');
    box(Silver, [0.098, 0.048, 0.052], [sx * 0.085, -0.188, 0.034], null, 0, 'dm_toecap');
  }

  // ---- Layered robes: black under-robe, indigo over-robe with silver hem ----
  cone(Robe, 10, 0.26, 0.19, 0.215, [0, 0, 0.1925], null, 'dm_underrobe', [1, 0.74, 1]);
  cone(Indigo, 10, 0.245, 0.155, 0.36, [0, 0, 0.485], null, 'dm_overrobe', [1, 0.74, 1]);
  cone(Silver, 10, 0.252, 0.244, 0.032, [0, 0, 0.321], null, 'dm_hem_trim', [1, 0.74, 1]);

  // ---- Front stole panel (black with silver edges + violet runes + pointed tip) ----
  const pC = [0, -0.172, 0.385];
  const pR = [-0.185, 0, 0];
  box(Robe, [0.115, 0.028, 0.40], pC, pR, 0, 'dm_stole');
  for (const sx of [-1, 1]) {
    box(Silver, [0.018, 0.036, 0.40], l2w(pC, pR, [sx * 0.054, -0.002, 0]), pR, 0, 'dm_stole_edge');
  }
  cone(Robe, 4, 0.074, 0.0, 0.11, [0, -0.200, 0.158], [Math.PI, 0, 0], 'dm_stole_tip', [1, 0.32, 1]);
  // rune diamonds down the stole
  const runes = [[0.095, 0.021, 0.033], [0.0, 0.016, 0.026], [-0.09, 0.013, 0.021]];
  for (const [rz, rx, rzz] of runes) {
    const p = l2w(pC, pR, [0, -0.018, rz]);
    ico(Glow, [rx, 0.012, rzz], p, pR, 1, 'dm_rune');
  }

  // ---- Belt, silver buckle with violet gem, hanging bone charms ----
  cone(Robe, 8, 0.166, 0.172, 0.055, [0, 0, 0.645], null, 'dm_belt', [1, 0.76, 1]);
  ico(Silver, [0.048, 0.026, 0.048], [0, -0.132, 0.645], null, 1, 'dm_buckle');
  ico(Glow, [0.019, 0.014, 0.022], [0, -0.154, 0.645], null, 1, 'dm_buckle_gem');
  cylBetween(Silver, 4, 0.008, 0.008, [-0.082, -0.128, 0.632], [-0.086, -0.146, 0.598], 'dm_charm_ring');
  cylBetween(Bone, 5, 0.015, 0.005, [-0.086, -0.148, 0.600], [-0.09, -0.162, 0.545], 'dm_charm_tooth_a');
  cylBetween(Bone, 5, 0.013, 0.004, [-0.055, -0.142, 0.600], [-0.058, -0.157, 0.556], 'dm_charm_tooth_b');

  // ---- Torso robe ----
  cone(Robe, 8, 0.154, 0.186, 0.22, [0, 0, 0.755], null, 'dm_torso', [1, 0.73, 1]);

  // ---- Wide layered shoulder mantle (indigo, silver hem, scalloped tippets) ----
  const mC = [0, 0.01, 0.855];
  cone(Indigo, 8, 0.265, 0.135, 0.135, mC, null, 'dm_mantle', [1, 0.80, 1]);
  cone(Silver, 8, 0.273, 0.264, 0.028, [0, 0.01, 0.799], null, 'dm_mantle_trim', [1, 0.80, 1]);
  const tipAngles = [55, 125, 180, 235, 305];
  for (const deg of tipAngles) {
    const a = deg * Math.PI / 180;
    const x = Math.cos(a) * 0.238;
    const y = 0.01 + Math.sin(a) * 0.80 * 0.238;
    cone(Indigo, 4, 0.052, 0.0, 0.10, [x, y, 0.765], [Math.PI, 0, 0], 'dm_mantle_tippet');
  }

  // ---- High flared collar wings behind the hood (indigo with silver top edge) ----
  for (const sx of [-1, 1]) {
    const cC = [sx * 0.142, 0.09, 0.935];
    const cR = [-0.20, sx * 0.52, sx * -0.12];
    box(Indigo, [0.058, 0.135, 0.175], cC, cR, 0.014, 'dm_collar_wing');
    box(Silver, [0.064, 0.142, 0.022], l2w(cC, cR, [0, 0, 0.088]), cR, 0, 'dm_collar_trim');
  }
  box(Indigo, [0.2, 0.05, 0.12], [0, 0.14, 0.955], [-0.26, 0, 0], 0.012, 'dm_collar_back');
  box(Silver, [0.206, 0.056, 0.02], [0, 0.124, 1.012], [-0.26, 0, 0], 0, 'dm_collar_back_trim');

  // ---- Hood: cowl, void face, layered arched trim, curved peak, violet eyes ----
  ico(Void, [0.094, 0.07, 0.098], [0, -0.070, 0.925], null, 2, 'dm_void_face');
  ico(Robe, [0.152, 0.148, 0.122], [0, 0.012, 0.94], null, 2, 'dm_hood');
  arc(Silver, 7, 0.121, 0.016, 0.036, [0, -0.100, 0.925], -0.42, 3.58, 'dm_hood_rim_outer', 0);
  arc(Indigo, 7, 0.099, 0.032, 0.052, [0, -0.112, 0.925], -0.42, 3.58, 'dm_hood_rim_inner', 0);
  cone(Robe, 5, 0.078, 0.0, 0.14, [0, 0.10, 1.005], [-0.50, 0, 0], 'dm_cowl_peak');
  cone(Robe, 5, 0.04, 0.0, 0.085, [0, 0.155, 1.03], [-1.2, 0, 0], 'dm_cowl_curl');
  for (const sx of [-1, 1]) {
    ico(Glow, [0.028, 0.015, 0.017], [sx * 0.042, -0.137, 0.938], [0, -sx * 0.34, 0], 1, 'dm_eye');
    // hooked silver clasp pinning the mantle at the collar
    ico(Silver, [0.026, 0.022, 0.03], [sx * 0.118, -0.118, 0.845], null, 1, 'dm_mantle_clasp');
  }

  // ---- Right arm (-X): grips the skull staff; bell sleeve with silver cuff ----
  const shR = [-0.172, 0.0, 0.815];
  const elR = [-0.248, -0.045, 0.708];
  const hdR = [-0.298, -0.136, 0.748];
  cylBetween(Robe, 7, 0.074, 0.06, shR, elR, 'dm_sleeve_up_r');
  cylBetween(Indigo, 8, 0.06, 0.09, elR, lerp3(elR, hdR, 0.84), 'dm_sleeve_bell_r');
  cylBetween(Silver, 8, 0.093, 0.092, lerp3(elR, hdR, 0.80), lerp3(elR, hdR, 0.875), 'dm_cuff_trim_r');
  cylBetween(Indigo, 8, 0.086, 0.084, lerp3(elR, hdR, 0.875), lerp3(elR, hdR, 0.975), 'dm_sleeve_lip_r');
  ico(Robe, [0.047, 0.047, 0.05], [-0.298, -0.14, 0.748], null, 1, 'dm_hand_r');

  // ---- Left arm (+X): raised open palm conjuring the dark orb ----
  const shL = [0.172, 0.0, 0.815];
  const elL = [0.262, -0.05, 0.705];
  const hdL = [0.318, -0.19, 0.78];
  cylBetween(Robe, 7, 0.074, 0.06, shL, elL, 'dm_sleeve_up_l');
  cylBetween(Indigo, 8, 0.06, 0.089, elL, lerp3(elL, hdL, 0.84), 'dm_sleeve_bell_l');
  cylBetween(Silver, 8, 0.092, 0.091, lerp3(elL, hdL, 0.80), lerp3(elL, hdL, 0.875), 'dm_cuff_trim_l');
  cylBetween(Indigo, 8, 0.085, 0.083, lerp3(elL, hdL, 0.875), lerp3(elL, hdL, 0.975), 'dm_sleeve_lip_l');
  ico(Robe, [0.048, 0.046, 0.04], [0.319, -0.194, 0.784], null, 1, 'dm_hand_l');

  // ---- Floating dark orb with violet core, silver claw tendrils & motes ----
  const orbC = [0.325, -0.205, 0.895];
  ico(Void, [0.062, 0.062, 0.062], orbC, null, 2, 'dm_orb');
  ico(Glow, [0.023, 0.018, 0.035], [0.325, -0.259, 0.895], null, 1, 'dm_orb_core');
  cylBetween(Silver, 4, 0.013, 0.007, [0.325, -0.2, 0.798], [0.293, -0.205, 0.856], 'dm_orb_claw_a');
  cylBetween(Silver, 4, 0.013, 0.007, [0.325, -0.2, 0.798], [0.359, -0.205, 0.856], 'dm_orb_claw_b');
  ico(Glow, [0.017, 0.017, 0.017], [0.392, -0.175, 0.955], null, 1, 'dm_mote_a');
  ico(Glow, [0.012, 0.012, 0.012], [0.257, -0.192, 0.972], null, 1, 'dm_mote_b');

  // ---- Skull-topped gnarled staff (right hand) ----
  const sB0 = [-0.305, -0.145, 0.012];
  const sB1 = [-0.320, -0.149, 0.44];
  const sB2 = [-0.30, -0.145, 0.862];
  cylBetween(Wood, 6, 0.028, 0.025, sB0, sB1, 'dm_staff_low');
  cylBetween(Wood, 6, 0.026, 0.022, sB1, sB2, 'dm_staff_up');
  cylBetween(Silver, 6, 0.032, 0.026, [-0.3045, -0.145, 0.006], [-0.307, -0.145, 0.078], 'dm_staff_ferrule');
  cylBetween(Silver, 6, 0.031, 0.031, [-0.3145, -0.148, 0.40], [-0.3155, -0.148, 0.432], 'dm_staff_band_a');
  cylBetween(Silver, 6, 0.029, 0.029, [-0.3065, -0.146, 0.63], [-0.3055, -0.146, 0.66], 'dm_staff_band_b');
  // gnarled side branch + twin tendrils cradling the skull
  cylBetween(Wood, 5, 0.016, 0.005, [-0.303, -0.145, 0.69], [-0.358, -0.122, 0.752], 'dm_staff_branch');
  cylBetween(Wood, 5, 0.016, 0.007, [-0.303, -0.145, 0.815], [-0.252, -0.132, 0.888], 'dm_staff_prong_a');
  cylBetween(Wood, 5, 0.016, 0.007, [-0.303, -0.145, 0.815], [-0.352, -0.132, 0.892], 'dm_staff_prong_b');
  // horned demon skull topper
  ico(Bone, [0.06, 0.064, 0.058], [-0.30, -0.145, 0.912], null, 2, 'dm_skull');
  shape(Bone, [0.058, 0.05, 0.04], [-0.30, -0.168, 0.881], null, dTaperBot(0.78, 1), 0.008, 'dm_skull_jaw');
  for (const sx of [-1, 1]) {
    ico(Void, [0.018, 0.013, 0.02], [-0.30 + sx * 0.024, -0.202, 0.921], null, 1, 'dm_skull_socket');
    cylBetween(Bone, 5, 0.024, 0.016, [-0.30 + sx * 0.052, -0.145, 0.916], [-0.30 + sx * 0.086, -0.134, 0.948], 'dm_skull_horn_a');
    cylBetween(Bone, 5, 0.016, 0.004, [-0.30 + sx * 0.086, -0.134, 0.948], [-0.30 + sx * 0.085, -0.128, 0.985], 'dm_skull_horn_b');
    box(Bone, [0.012, 0.014, 0.018], [-0.30 + sx * 0.013, -0.19, 0.868], null, 0, 'dm_skull_fang');
  }
  ico(Void, [0.009, 0.01, 0.012], [-0.30, -0.207, 0.898], null, 1, 'dm_skull_nose');
  // violet flame crown (three licks + pointed tip)
  ico(Glow, [0.043, 0.043, 0.068], [-0.30, -0.145, 0.995], null, 1, 'dm_flame_core');
  ico(Glow, [0.026, 0.026, 0.046], [-0.262, -0.14, 1.003], [0, 0.38, 0], 1, 'dm_flame_l');
  ico(Glow, [0.024, 0.024, 0.042], [-0.338, -0.14, 1.0], [0, -0.32, 0], 1, 'dm_flame_r');
  cone(Glow, 4, 0.026, 0.0, 0.07, [-0.297, -0.145, 1.03], [0, 0.06, 0], 'dm_flame_tip');

  // ---- Back cape panel (black, silver edges, violet rune, pointed tip) ----
  const bcC = [0, 0.166, 0.45];
  const bcR = [0.165, 0, 0];
  box(Robe, [0.155, 0.028, 0.42], bcC, bcR, 0, 'dm_backpanel');
  for (const sx of [-1, 1]) {
    box(Silver, [0.02, 0.036, 0.42], l2w(bcC, bcR, [sx * 0.07, -0.002, 0]), bcR, 0, 'dm_backpanel_edge');
  }
  cone(Robe, 4, 0.085, 0.0, 0.11, [0, 0.211, 0.19], [Math.PI + 0.165, 0, 0], 'dm_backpanel_tip', [1, 0.32, 1]);
  ico(Glow, [0.03, 0.012, 0.05], l2w(bcC, bcR, [0, 0.018, 0.03]), bcR, 1, 'dm_backpanel_rune');

  // ---- Hip grimoire (left hip, +X) with bone pages, silver clasp & glow rune ----
  const bC = [0.175, -0.105, 0.515];
  const bR = [0.06, 0.12, 0.87];
  box(Robe, [0.12, 0.02, 0.165], l2w(bC, bR, [0, -0.017, 0]), bR, 0, 'dm_book_cover_f');
  box(Robe, [0.12, 0.02, 0.165], l2w(bC, bR, [0, 0.017, 0]), bR, 0, 'dm_book_cover_b');
  box(Bone, [0.112, 0.024, 0.152], l2w(bC, bR, [0.004, 0, 0]), bR, 0, 'dm_book_pages');
  box(Silver, [0.03, 0.06, 0.032], l2w(bC, bR, [0.05, 0, 0]), bR, 0, 'dm_book_clasp');
  ico(Silver, [0.03, 0.034, 0.016], l2w(bC, bR, [-0.05, 0, 0.072]), bR, 1, 'dm_book_corner');
  ico(Glow, [0.024, 0.012, 0.036], l2w(bC, bR, [0, -0.031, -0.008]), bR, 1, 'dm_book_rune');
  cylBetween(Silver, 4, 0.008, 0.008, [0.126, -0.125, 0.632], [0.16, -0.108, 0.60], 'dm_book_chain');

  // ---- Ritual athame hanging at right hip (-X): bone grip, silver guard & blade ----
  cylBetween(Bone, 5, 0.019, 0.016, [-0.145, -0.112, 0.64], [-0.16, -0.118, 0.572], 'dm_athame_grip');
  ico(Silver, [0.021, 0.021, 0.021], [-0.143, -0.111, 0.646], null, 1, 'dm_athame_pommel');
  box(Silver, [0.078, 0.028, 0.022], [-0.162, -0.119, 0.564], [0, 0.12, 0], 0, 'dm_athame_guard');
  cone(Silver, 4, 0.03, 0.0, 0.135, [-0.17, -0.122, 0.488], [Math.PI, 0.10, 0], 'dm_athame_blade', [1, 0.3, 1]);
}

// ===========================================================================
// 2. mini_berserker — wild human barbarian warrior
//    Tan/red-brown bare torso + arms with blue woad paint slashes & bands,
//    horned iron helm with nasal guard, copper moustache + central braid,
//    layered wolf-fur mantle (shoulder pads, front tufts, hanging tail tufts,
//    back mane), shaggy pelt skirt + blue loincloth, leather belt with iron
//    skull buckle, bone fang necklace, fang + trophy-skull belt charms,
//    woad arm wraps, round wooden buckler with iron rim/boss/studs (right arm),
//    huge double-bitted crescent battle axe with top spike & horn tips (+X).
// ===========================================================================

function buildBerserker() {
  const Skin = makeMat('BzSkin', '#c08557', 0.66, 0.0);
  const Iron = makeMat('BzIron', '#8d98a7', 0.32, 0.83);
  const Fur = makeMat('BzFur', '#9d8b72', 0.93, 0.0);
  const Leather = makeMat('BzLeather', '#5e3d26', 0.74, 0.0);
  const Bone = makeMat('BzBone', '#e0d4b2', 0.58, 0.02);
  const Hair = makeMat('BzHair', '#a54a24', 0.80, 0.0);
  const Woad = makeMat('BzWoad', '#2f6398', 0.78, 0.0);

  // ---- Boots with fur cuffs, bare shins ----
  for (const sx of [-1, 1]) {
    shape(Leather, [0.155, 0.245, 0.115], [sx * 0.115, -0.035, 0.0575], null, null, 0.028, 'bz_boot');
    ico(Fur, [0.095, 0.10, 0.052], [sx * 0.115, 0.0, 0.14], null, 1, 'bz_boot_cuff');
    cylBetween(Skin, 8, 0.062, 0.078, [sx * 0.112, 0.0, 0.13], [sx * 0.106, -0.005, 0.33], 'bz_shin');
  }

  // ---- Hips under pelt skirt ----
  shape(Leather, [0.37, 0.255, 0.15], [0, 0.0, 0.44], null, dTaperBot(0.94, 0.94), 0, 'bz_hips');

  // ---- Shaggy layered pelt skirt (fur cone + hanging tufts) ----
  cone(Fur, 10, 0.255, 0.185, 0.215, [0, 0, 0.425], null, 'bz_pelt_skirt', [1, 0.82, 1]);
  const tufts = [
    [[-0.145, -0.165, 0.35], [-0.16, -0.19, 0.238]],
    [[-0.05, -0.188, 0.345], [-0.05, -0.21, 0.222]],
    [[0.05, -0.188, 0.345], [0.055, -0.21, 0.228]],
    [[0.15, -0.16, 0.35], [0.165, -0.182, 0.242]],
    [[-0.235, -0.03, 0.35], [-0.262, -0.03, 0.252]],
    [[0.235, -0.03, 0.35], [0.262, -0.03, 0.252]],
    [[0.0, 0.196, 0.35], [0.0, 0.215, 0.244]],
  ];
  for (const [a, b] of tufts) {
    cylBetween(Fur, 4, 0.062, 0.013, a, b, 'bz_pelt_tuft');
  }
  // blue loincloth hanging over the front pelt
  shape(Woad, [0.125, 0.035, 0.23], [0, -0.2, 0.40], [-0.10, 0, 0], dTaperBot(0.75, 1), 0.012, 'bz_loin');

  // ---- Wide leather belt, iron skull buckle ----
  cone(Leather, 10, 0.202, 0.196, 0.078, [0, 0, 0.545], null, 'bz_belt', [1, 0.80, 1]);
  box(Iron, [0.108, 0.036, 0.088], [0, -0.158, 0.545], null, 0, 'bz_buckle');
  ico(Bone, [0.046, 0.036, 0.046], [0, -0.185, 0.55], null, 1, 'bz_buckle_skull');
  box(Bone, [0.042, 0.03, 0.026], [0, -0.198, 0.517], null, 0, 'bz_buckle_jaw');
  for (const sx of [-1, 1]) {
    ico(Leather, [0.014, 0.012, 0.016], [sx * 0.018, -0.215, 0.553], null, 1, 'bz_buckle_socket');
  }

  // ---- Bone trophies: fang string on right hip (-X), trophy skull on left (+X) ----
  ico(Iron, [0.022, 0.022, 0.022], [-0.147, -0.118, 0.515], null, 1, 'bz_trophy_ring');
  cylBetween(Bone, 5, 0.021, 0.004, [-0.155, -0.115, 0.512], [-0.176, -0.13, 0.42], 'bz_fang_a');
  cylBetween(Bone, 5, 0.017, 0.003, [-0.125, -0.13, 0.508], [-0.14, -0.148, 0.438], 'bz_fang_b');
  cylBetween(Leather, 4, 0.01, 0.01, [0.187, -0.1, 0.515], [0.195, -0.102, 0.488], 'bz_skull_strap');
  ico(Bone, [0.042, 0.045, 0.04], [0.196, -0.102, 0.462], null, 1, 'bz_trophy_skull');
  box(Bone, [0.036, 0.034, 0.026], [0.199, -0.108, 0.434], null, 0, 'bz_trophy_jaw');

  // ---- Bare muscular V-taper torso, pecs, abs ----
  shape(Skin, [0.46, 0.27, 0.32], [0, 0, 0.725], null, (c) => {
    if (c.z < 0) { c.x *= 0.68; c.y *= 0.82; } else { c.x *= 0.98; c.y *= 0.94; }
  }, 0.045, 'bz_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.105, 0.052, 0.07], [sx * 0.105, -0.125, 0.79], null, 1, 'bz_pec');
    ico(Skin, [0.042, 0.028, 0.038], [sx * 0.045, -0.132, 0.70], null, 1, 'bz_abs_up');
    ico(Skin, [0.04, 0.026, 0.036], [sx * 0.043, -0.125, 0.645], null, 1, 'bz_abs_low');
  }
  // blue woad slashes across the left pec (+X) and right pec (-X)
  box(Woad, [0.022, 0.022, 0.095], [0.082, -0.174, 0.782], [0, 0.42, 0], 0, 'bz_paint_l1');
  box(Woad, [0.024, 0.022, 0.1], [0.114, -0.181, 0.782], [0, 0.42, 0], 0, 'bz_paint_l2');
  box(Woad, [0.022, 0.022, 0.092], [0.146, -0.172, 0.782], [0, 0.42, 0], 0, 'bz_paint_l3');
  box(Woad, [0.022, 0.022, 0.085], [-0.1, -0.176, 0.778], [0, -0.42, 0], 0, 'bz_paint_r1');
  box(Woad, [0.02, 0.022, 0.075], [-0.132, -0.172, 0.778], [0, -0.42, 0], 0, 'bz_paint_r2');
  // blue woad slashes painted across the bare back
  box(Woad, [0.022, 0.022, 0.1], [-0.07, 0.126, 0.75], [0, 0.40, 0], 0, 'bz_paint_b1');
  box(Woad, [0.024, 0.022, 0.105], [-0.02, 0.128, 0.75], [0, 0.40, 0], 0, 'bz_paint_b2');
  box(Woad, [0.022, 0.022, 0.095], [0.03, 0.128, 0.75], [0, 0.40, 0], 0, 'bz_paint_b3');

  // ---- Layered wolf-fur mantle ----
  ico(Fur, [0.29, 0.132, 0.11], [0, 0.102, 0.875], null, 1, 'bz_fur_back');
  for (const sx of [-1, 1]) {
    ico(Fur, [0.142, 0.155, 0.108], [sx * 0.212, 0.018, 0.866], null, 1, 'bz_fur_shoulder');
    ico(Fur, [0.095, 0.125, 0.075], [sx * 0.272, 0.06, 0.82], null, 1, 'bz_fur_lower');
    ico(Fur, [0.088, 0.058, 0.062], [sx * 0.172, -0.116, 0.868], null, 1, 'bz_fur_front');
  }
  // hanging fur tail tufts down the back
  cylBetween(Fur, 5, 0.062, 0.014, [0.11, 0.2, 0.86], [0.118, 0.232, 0.742], 'bz_fur_tail_r');
  cylBetween(Fur, 5, 0.064, 0.014, [0.0, 0.226, 0.855], [0.0, 0.255, 0.722], 'bz_fur_tail_c');
  cylBetween(Fur, 5, 0.062, 0.014, [-0.11, 0.2, 0.86], [-0.118, 0.232, 0.742], 'bz_fur_tail_l');

  // ---- Neck & head ----
  cylBetween(Skin, 8, 0.086, 0.08, [0, -0.005, 0.86], [0, -0.032, 0.92], 'bz_neck');
  shape(Skin, [0.19, 0.185, 0.185], [0, -0.04, 0.905], null, dTaperBot(0.86, 0.9), 0.04, 'bz_head');
  shape(Skin, [0.056, 0.06, 0.046], [0, -0.148, 0.898], null, dTaperTop(0.72, 0.8), 0, 'bz_nose');
  for (const sx of [-1, 1]) {
    box(Leather, [0.036, 0.02, 0.022], [sx * 0.046, -0.136, 0.918], null, 0, 'bz_eye');
    box(Bone, [0.014, 0.012, 0.013], [sx * 0.043, -0.147, 0.918], null, 0, 'bz_eye_glint');
    box(Hair, [0.058, 0.022, 0.018], [sx * 0.047, -0.138, 0.94], [0, -sx * 0.28, 0], 0, 'bz_brow');
    // copper sideburns joining helm to beard
    strut(Hair, [sx * 0.088, -0.07, 0.925], [sx * 0.06, -0.132, 0.842], 0.042, 0.032, 0, 'bz_sideburn', [0, 0, 1]);
    // iron cheek guards + bone brow rivets
    box(Iron, [0.03, 0.092, 0.078], [sx * 0.1, -0.086, 0.915], [0, 0, sx * -0.08], 0, 'bz_cheek_guard');
    ico(Bone, [0.015, 0.013, 0.015], [sx * 0.074, -0.145, 0.965], null, 1, 'bz_helm_rivet');
  }

  // ---- Copper beard: moustache, full beard, side masses, ringed central braid ----
  shape(Hair, [0.158, 0.072, 0.102], [0, -0.148, 0.83], [0.10, 0, 0], dTaperBot(0.66, 0.85), 0.02, 'bz_beard');
  for (const sx of [-1, 1]) {
    cylBetween(Hair, 5, 0.024, 0.014, [0.0, -0.16, 0.878], [sx * 0.072, -0.146, 0.862], 'bz_moustache');
    cylBetween(Hair, 5, 0.038, 0.02, [sx * 0.074, -0.122, 0.86], [sx * 0.042, -0.155, 0.795], 'bz_beard_side');
  }
  cylBetween(Hair, 6, 0.036, 0.03, [0, -0.176, 0.8], [0, -0.188, 0.762], 'bz_braid_a');
  cylBetween(Iron, 6, 0.036, 0.036, [0, -0.185, 0.781], [0, -0.187, 0.765], 'bz_braid_ring_a');
  cylBetween(Hair, 6, 0.031, 0.024, [0, -0.188, 0.766], [0, -0.197, 0.73], 'bz_braid_b');
  cylBetween(Iron, 6, 0.031, 0.031, [0, -0.194, 0.746], [0, -0.196, 0.73], 'bz_braid_ring_b');
  cylBetween(Hair, 5, 0.024, 0.005, [0, -0.196, 0.734], [0, -0.202, 0.684], 'bz_braid_tip');

  // ---- Horned iron helm: tapered dome, brow band, nasal guard, crest, horns ----
  shape(Iron, [0.216, 0.226, 0.108], [0, -0.02, 0.985], null, (c) => {
    if (c.z > 0) { c.x *= 0.76; c.y *= 0.84; }
  }, 0.03, 'bz_helm');
  shape(Iron, [0.234, 0.244, 0.038], [0, -0.02, 0.968], null, null, 0.012, 'bz_helm_band');
  box(Iron, [0.032, 0.034, 0.08], [0, -0.148, 0.947], [0.06, 0, 0], 0, 'bz_nasal');
  box(Iron, [0.034, 0.19, 0.032], [0, 0.0, 1.038], null, 0, 'bz_helm_crest');
  // copper topknot ponytail sweeping back from the helm crown
  cylBetween(Hair, 5, 0.03, 0.027, [0, 0.04, 1.028], [0, 0.115, 1.034], 'bz_topknot_a');
  cylBetween(Hair, 5, 0.027, 0.018, [0, 0.115, 1.034], [0, 0.178, 0.998], 'bz_topknot_b');
  cylBetween(Hair, 5, 0.018, 0.004, [0, 0.178, 0.998], [0, 0.215, 0.942], 'bz_topknot_tip');
  cylBetween(Iron, 6, 0.03, 0.03, [0, 0.052, 1.031], [0, 0.064, 1.033], 'bz_topknot_ring');
  for (const sx of [-1, 1]) {
    ico(Iron, [0.05, 0.052, 0.05], [sx * 0.112, -0.02, 0.975], null, 1, 'bz_horn_socket');
    cylBetween(Bone, 6, 0.043, 0.035, [sx * 0.118, -0.02, 0.976], [sx * 0.185, -0.03, 0.984], 'bz_horn_a');
    cylBetween(Bone, 6, 0.035, 0.025, [sx * 0.185, -0.03, 0.984], [sx * 0.238, -0.045, 1.02], 'bz_horn_b');
    cylBetween(Bone, 6, 0.025, 0.004, [sx * 0.238, -0.045, 1.02], [sx * 0.231, -0.06, 1.068], 'bz_horn_c');
    // woad painted band on each upper arm
    const sh = [sx * 0.212, 0.0, 0.812];
    const el = sx < 0 ? [-0.275, -0.06, 0.70] : [0.292, -0.075, 0.695];
    cylBetween(Woad, 8, 0.097, 0.094, lerp3(sh, el, 0.24), lerp3(sh, el, 0.44), 'bz_arm_paint_band');
  }

  // ---- Right arm (-X): blue-wrapped forearm holding round wooden buckler ----
  const shR = [-0.212, 0.0, 0.812];
  const elR = [-0.275, -0.062, 0.70];
  const hdR = [-0.25, -0.168, 0.692];
  cylBetween(Skin, 8, 0.092, 0.076, shR, elR, 'bz_uparm_r');
  ico(Skin, [0.084, 0.086, 0.08], [-0.246, -0.028, 0.758], null, 1, 'bz_bicep_r');
  ico(Skin, [0.068, 0.068, 0.068], elR, null, 1, 'bz_elbow_r');
  cylBetween(Skin, 8, 0.07, 0.058, elR, hdR, 'bz_forearm_r');
  cylBetween(Woad, 8, 0.074, 0.066, lerp3(elR, hdR, 0.28), lerp3(elR, hdR, 0.86), 'bz_wrap_r');
  ico(Skin, [0.056, 0.06, 0.056], [-0.252, -0.172, 0.694], null, 1, 'bz_hand_r');
  // buckler: iron base disc + rim, protruding wooden face, iron boss + 4 studs
  const bC = [-0.285, -0.195, 0.70];
  const psi = -0.38;
  const n = [Math.sin(psi), -Math.cos(psi), 0];
  const e1 = [Math.cos(psi), Math.sin(psi), 0];
  const bR = [Math.PI / 2, 0, psi];
  const off = (d, u, v) => [bC[0] + n[0] * d + e1[0] * u, bC[1] + n[1] * d + e1[1] * u, bC[2] + v];
  cone(Iron, 10, 0.136, 0.136, 0.024, off(0, 0, 0), bR, 'bz_buckler_rim');
  cone(Leather, 10, 0.121, 0.121, 0.03, off(0.008, 0, 0), bR, 'bz_buckler_wood');
  ico(Iron, [0.05, 0.026, 0.05], off(0.032, 0, 0), [0, 0, psi], 1, 'bz_buckler_boss');
  const studAngles = [45, 135, 225, 315];
  for (const deg of studAngles) {
    const a = deg * Math.PI / 180;
    ico(Iron, [0.014, 0.01, 0.014], off(0.026, Math.cos(a) * 0.086, Math.sin(a) * 0.086), [0, 0, psi], 1, 'bz_buckler_stud');
  }

  // ---- Left arm (+X): woad-wrapped forearm gripping the great axe ----
  const shL = [0.212, 0.0, 0.812];
  const elL = [0.292, -0.075, 0.695];
  const hdL = [0.32, -0.19, 0.672];
  cylBetween(Skin, 8, 0.092, 0.076, shL, elL, 'bz_uparm_l');
  ico(Skin, [0.084, 0.086, 0.08], [0.252, -0.035, 0.757], null, 1, 'bz_bicep_l');
  ico(Skin, [0.068, 0.068, 0.068], elL, null, 1, 'bz_elbow_l');
  cylBetween(Skin, 8, 0.07, 0.058, elL, hdL, 'bz_forearm_l');
  cylBetween(Woad, 8, 0.074, 0.066, lerp3(elL, hdL, 0.28), lerp3(elL, hdL, 0.86), 'bz_wrap_l');
  ico(Skin, [0.058, 0.062, 0.06], [0.322, -0.192, 0.672], null, 1, 'bz_hand_l');

  // ---- Huge double-bitted crescent battle axe (+X side) ----
  const B = [0.315, -0.186, 0.03];
  const T = [0.32, -0.19, 0.945];
  cylBetween(Leather, 7, 0.028, 0.026, B, T, 'bz_haft');
  cylBetween(Woad, 7, 0.033, 0.032, lerp3(B, T, 0.63), lerp3(B, T, 0.73), 'bz_haft_grip');
  cone(Iron, 4, 0.03, 0.004, 0.085, [0.315, -0.186, 0.052], [Math.PI, 0, 0], 'bz_haft_butt_spike');
  cone(Iron, 4, 0.031, 0.004, 0.115, [T[0], T[1], 0.992], null, 'bz_axe_top_spike');
  const H = [0.315, -0.19, 0.86];
  shape(Iron, [0.07, 0.052, 0.14], H, null, null, 0, 'bz_axe_socket');
  const bY = -0.204;
  const prof = [
    [0.022, 0.053], [0.04, 0.1], [0.073, 0.113], [0.09, 0.075], [0.098, 0.025],
    [0.098, -0.025], [0.09, -0.075], [0.073, -0.113], [0.04, -0.1], [0.022, -0.053],
  ];
  for (const sx of [1, -1]) {
    const pts = prof.map(([dx, dz]) => [H[0] + sx * dx, bY, H[2] + dz]);
    plate(Iron, pts, [0, 0.03, 0], 0, 'bz_blade');
    // upper & lower horn spikes at the crescent tips
    cone(Iron, 4, 0.025, 0.003, 0.075, [H[0] + sx * 0.08, -0.19, H[2] + 0.126], [0, sx * 0.25, 0], 'bz_blade_horn_up');
    cone(Iron, 4, 0.025, 0.003, 0.075, [H[0] + sx * 0.08, -0.19, H[2] - 0.126], [Math.PI, sx * -0.25, 0], 'bz_blade_horn_dn');
  }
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
  C.scene.render.resolution_x = 500;
  C.scene.render.resolution_y = 500;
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

const SPECS = {
  dark_mage: { height: [0.92, 1.08] },
  berserker: { height: [0.92, 1.08] },
};

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const partBreakdown = {};
  for (const p of parts) {
    p.data.calc_loop_triangles();
    const n = p.data.loop_triangles.length;
    partBreakdown[p.name] = (partBreakdown[p.name] || 0) + n;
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
    for (let k = 0; k < 3; k++) {
      const c = k === 0 ? v.co.x : k === 1 ? v.co.y : v.co.z;
      if (c < mn[k]) mn[k] = c;
      if (c > mx[k]) mx[k] = c;
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris}) :: ${JSON.stringify(partBreakdown)}`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const maxAbs = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (maxAbs > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  }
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
    breakdown: partBreakdown,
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - 4-Angle QA (iterate class06)`,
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
  { key: 'dark_mage', name: 'mini_dark_mage', fn: buildDarkMage },
  { key: 'berserker', name: 'mini_berserker', fn: buildBerserker },
];

const NO_RENDER = (typeof params !== 'undefined') && params && !!params.no_render;
const ONLY = (typeof params !== 'undefined') && params && params.only ? String(params.only) : null;
await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && b.key !== ONLY) continue;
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
    breakdown: stats.breakdown,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
