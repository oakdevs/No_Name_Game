// Baku Psychoscript (Wave 2 detail/uniqueness iteration — group class03)
//
// Iterates the two generic martial CLASS miniatures:
//   mini_knight.glb   (heavily armored shield-lancer, bright steel + navy/burgundy quartered)
//   mini_brigand.glb  (stocky human brute bandit, scavenged leather/fur/iron, bandana, war paint,
//                      bearded war axe + iron buckler + bedroll)
//
// Single joined multi-material GLB each (<= 2800 tris, <= 7 Principled BSDF materials),
// faces Blender -Y, feet at Z = 0, footprint within +-0.42, height 0.92..1.08.
// Validates tris/materials/bounds/height and throws on violation (rollback).
// Renders 4-angle QA sheets to /tmp/baku_qa/iterate_mini_<key>.png.
//
// Run (machine-wide slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-class03"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class03.js
//   '
// Optional params: --params '{"fast":true}' (validate/build only, no export or QA render)

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const FAST = (typeof params !== 'undefined') && params && !!params.fast;

// ---------------------------------------------------------------------------
// Materials & geometry helpers
// ---------------------------------------------------------------------------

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

const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

// ===========================================================================
// 1. mini_knight — bright-steel shield-lancer, navy/burgundy quartered heraldry
// ===========================================================================

function buildKnight() {
  const KSteel = makeMat('KSteel', '#6e7a8d', 0.34, 0.85);
  const KSteelLt = makeMat('KSteelLt', '#c3ccd9', 0.24, 0.90);
  const KNavy = makeMat('KNavy', '#1c2f63', 0.66, 0.03);
  const KBurg = makeMat('KBurg', '#8e1f2c', 0.66, 0.03);
  const KGold = makeMat('KGold', '#d9a53e', 0.30, 0.82);
  const KDark = makeMat('KDark', '#26201f', 0.72, 0.15);
  const KIvory = makeMat('KIvory', '#e4dcc9', 0.60, 0.0);

  // ---- Sabatons, greaves, poleyns, cuisses (feet at Z=0) ----
  for (const sx of [-1, 1]) {
    const x0 = sx * 0.122;
    // pointed sabaton (toe tapers in X and drops in Z at the front, sole stays at Z=0)
    shape(KSteel, [0.15, 0.24, 0.10], [x0, -0.035, 0.05], null, (c) => {
      if (c.y < 0) { c.x *= 0.72; if (c.z > 0) c.z *= 0.55; }
    }, 0.024, 'k_sabaton');
    // bright steel toe cap
    shape(KSteelLt, [0.112, 0.075, 0.064], [x0, -0.142, 0.032], null, (c) => {
      if (c.y < 0) { c.x *= 0.76; if (c.z > 0) c.z *= 0.78; }
    }, 0.012, 'k_toecap');
    // greave (tapered toward ankle) + bright shin ridge
    shape(KSteelLt, [0.135, 0.155, 0.225], [x0, -0.008, 0.205], null, dTaperBot(0.82, 0.86), 0.028, 'k_greave');
    box(KSteel, [0.034, 0.028, 0.175], [x0, -0.086, 0.205], null, 0, 'k_shin_ridge');
    // poleyn knee cop + gold diamond stud
    ico(KSteelLt, [0.082, 0.078, 0.072], [x0, -0.068, 0.335], null, 1, 'k_poleyn');
    box(KGold, [0.04, 0.022, 0.04], [x0, -0.142, 0.335], [0, Math.PI / 4, 0], 0, 'k_knee_stud');
    // cuisse
    shape(KSteel, [0.155, 0.18, 0.19], [x0, 0.0, 0.455], null, (c) => {
      if (c.z > 0) { c.x *= 1.04; c.y *= 1.04; }
    }, 0.03, 'k_cuisse');
  }

  // ---- Fauld, belt, tassets, quartered tabard ----
  shape(KSteel, [0.345, 0.26, 0.125], [0, 0, 0.59], null, (c) => {
    if (c.z < 0) { c.x *= 1.16; c.y *= 1.12; } else { c.x *= 0.96; c.y *= 0.95; }
  }, 0.03, 'k_fauld');
  shape(KSteelLt, [0.36, 0.27, 0.06], [0, 0, 0.512], null, (c) => {
    if (c.z < 0) { c.x *= 1.10; c.y *= 1.08; }
  }, 0.02, 'k_fauld_lame');
  box(KDark, [0.345, 0.268, 0.052], [0, 0, 0.66], null, 0.014, 'k_belt');
  box(KGold, [0.078, 0.03, 0.066], [0, -0.14, 0.66], null, 0, 'k_buckle');
  box(KBurg, [0.034, 0.022, 0.03], [0, -0.156, 0.66], null, 0, 'k_buckle_gem');

  // layered side tassets (two lames per hip, flaring outward)
  for (const sx of [-1, 1]) {
    shape(KSteel, [0.12, 0.225, 0.10], [sx * 0.205, 0.0, 0.535], [0, sx * -0.18, 0], dTaperBot(0.96, 0.96), 0.025, 'k_tasset_u');
    shape(KSteelLt, [0.125, 0.235, 0.085], [sx * 0.226, 0.0, 0.448], [0, sx * -0.26, 0], dTaperBot(0.92, 0.94), 0.022, 'k_tasset_l');
    box(KGold, [0.04, 0.022, 0.04], [sx * 0.262, -0.105, 0.448], [0, Math.PI / 4 + sx * -0.26, 0], 0, 'k_tasset_stud');
  }

  // quartered front tabard (navy / burgundy halves) with gold hem + diamond
  shape(KNavy, [0.108, 0.032, 0.31], [0.0545, -0.16, 0.495], [0.05, 0, 0], dTaperBot(0.93, 1.0), 0.008, 'k_tabard_fL');
  shape(KBurg, [0.108, 0.032, 0.31], [-0.0545, -0.16, 0.495], [0.05, 0, 0], dTaperBot(0.93, 1.0), 0.008, 'k_tabard_fR');
  box(KGold, [0.212, 0.04, 0.03], [0, -0.172, 0.348], [0.05, 0, 0], 0.006, 'k_tabard_hem');
  box(KGold, [0.054, 0.022, 0.054], [0, -0.183, 0.50], [0.05, Math.PI / 4, 0], 0, 'k_tabard_star');

  // rear tabard (navy) with gold hem + burgundy diamond
  shape(KNavy, [0.245, 0.032, 0.31], [0, 0.16, 0.475], [-0.04, 0, 0], dTaperBot(0.92, 1.0), 0.008, 'k_tabard_b');
  box(KGold, [0.232, 0.04, 0.03], [0, 0.172, 0.335], [-0.04, 0, 0], 0.006, 'k_tabard_bhem');
  box(KBurg, [0.064, 0.022, 0.064], [0, 0.186, 0.50], [0, Math.PI / 4, 0], 0, 'k_tabard_bdiamond');
  box(KGold, [0.028, 0.02, 0.028], [0, 0.199, 0.50], [0, Math.PI / 4, 0], 0, 'k_tabard_bstud');

  // ---- Breastplate, plastron ridge, heraldic trim, gorget ----
  shape(KSteel, [0.41, 0.28, 0.275], [0, 0, 0.765], null, (c) => {
    if (c.z < 0) { c.x *= 0.74; c.y *= 0.84; } else { c.x *= 1.04; c.y *= 0.98; }
  }, 0.045, 'k_breastplate');
  shape(KSteelLt, [0.27, 0.055, 0.155], [0, -0.14, 0.82], [0.14, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.62;
  }, 0.022, 'k_plastron');
  box(KGold, [0.245, 0.035, 0.03], [0, -0.146, 0.872], [0.1, 0, 0], 0.008, 'k_collar_trim');
  box(KGold, [0.06, 0.026, 0.06], [0, -0.183, 0.782], [0.05, Math.PI / 4, 0], 0, 'k_chest_diamond');
  shape(KSteelLt, [0.22, 0.035, 0.17], [0, 0.132, 0.795], [-0.1, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.7;
  }, 0.016, 'k_backridge');
  cone(KSteel, 8, 0.125, 0.098, 0.08, [0, -0.004, 0.93], null, 'k_gorget');
  cone(KGold, 8, 0.132, 0.132, 0.022, [0, -0.004, 0.897], null, 'k_gorget_ring');

  // ---- Layered pauldrons (main dome + bright cap + lower lame + gold stud) ----
  for (const sx of [-1, 1]) {
    shape(KSteel, [0.225, 0.265, 0.125], [sx * 0.262, 0.0, 0.878], [0, sx * 0.22, 0], dTaperBot(0.84, 0.88), 0.038, 'k_pauldron');
    shape(KSteelLt, [0.17, 0.225, 0.07], [sx * 0.268, 0.0, 0.925], [0, sx * 0.26, 0], dTaperBot(0.88, 0.90), 0.022, 'k_pauldron_cap');
    shape(KSteelLt, [0.185, 0.245, 0.075], [sx * 0.305, 0.0, 0.812], [0, sx * 0.45, 0], dTaperBot(0.86, 0.90), 0.024, 'k_pauldron_lame');
    box(KGold, [0.045, 0.022, 0.045], [sx * 0.268, -0.135, 0.882], [0, Math.PI / 4, 0], 0, 'k_pauldron_stud');
  }

  // ---- Right arm (-X): lance arm ----
  const shR = [-0.25, 0.0, 0.815];
  const elR = [-0.335, -0.04, 0.70];
  const handR = [-0.29, -0.182, 0.78];
  strut(KSteel, shR, elR, 0.115, 0.12, 0.026, 'k_uparm_r');
  ico(KSteelLt, [0.066, 0.064, 0.062], [-0.335, -0.042, 0.70], null, 1, 'k_elbow_r');
  strut(KSteelLt, elR, handR, 0.105, 0.11, 0.024, 'k_vambrace_r');
  shape(KSteel, [0.095, 0.10, 0.10], [handR[0], handR[1], handR[2]], [0.2, 0, 0], null, 0.022, 'k_gauntlet_r');

  // ---- Left arm (+X): shield arm (behind the tower shield) ----
  const shL = [0.25, 0.0, 0.815];
  const elL = [0.325, -0.04, 0.705];
  const handL = [0.305, -0.155, 0.69];
  strut(KSteel, shL, elL, 0.115, 0.12, 0.026, 'k_uparm_l');
  ico(KSteelLt, [0.062, 0.062, 0.06], [0.325, -0.042, 0.705], null, 1, 'k_elbow_l');
  strut(KSteelLt, elL, handL, 0.105, 0.11, 0.024, 'k_vambrace_l');
  shape(KSteel, [0.095, 0.095, 0.095], handL, null, null, 0.02, 'k_gauntlet_l');

  // ---- Tower shield (local plane XZ, thickness +Y, then placed on left arm) ----
  const shObjs = [];
  const sOuter = [
    [-0.112, 0.310], [0.112, 0.310], [0.150, 0.245], [0.146, -0.145], [0.095, -0.260],
    [0.0, -0.315], [-0.095, -0.260], [-0.146, -0.145], [-0.150, 0.245],
  ];
  shObjs.push(plate(KSteelLt, sOuter.map(([x, z]) => [x, 0, z]), [0, 0.04, 0], 0, 'k_shield_body'));
  // quartered field (scaled 0.84), split at x=0 / z=0.012
  const Q1 = [[0, 0.012], [0, 0.2604], [0.0941, 0.2604], [0.126, 0.2058], [0.126, 0.012]];
  const Q2 = [[0, 0.012], [-0.126, 0.012], [-0.126, 0.2058], [-0.0941, 0.2604], [0, 0.2604]];
  const Q3 = [[0, 0.012], [0.126, 0.012], [0.1226, -0.1218], [0.0798, -0.2184], [0, -0.2646]];
  const Q4 = [[0, 0.012], [0, -0.2646], [-0.0798, -0.2184], [-0.1226, -0.1218], [-0.126, 0.012]];
  shObjs.push(plate(KNavy, Q1.map(([x, z]) => [x, -0.018, z]), [0, 0.02, 0], 0, 'k_shield_q1'));
  shObjs.push(plate(KBurg, Q2.map(([x, z]) => [x, -0.018, z]), [0, 0.02, 0], 0, 'k_shield_q2'));
  shObjs.push(plate(KBurg, Q3.map(([x, z]) => [x, -0.018, z]), [0, 0.02, 0], 0, 'k_shield_q3'));
  shObjs.push(plate(KNavy, Q4.map(([x, z]) => [x, -0.018, z]), [0, 0.02, 0], 0, 'k_shield_q4'));
  // gold cross crest + gold corner lozenges
  shObjs.push(box(KGold, [0.046, 0.026, 0.42], [0, -0.032, 0.042], null, 0, 'k_shield_cross_v'));
  shObjs.push(box(KGold, [0.236, 0.026, 0.046], [0, -0.032, 0.115], null, 0, 'k_shield_cross_h'));
  shObjs.push(box(KGold, [0.034, 0.024, 0.034], [0.126, -0.026, 0.262], [0, Math.PI / 4, 0], 0, 'k_shield_riv1'));
  shObjs.push(box(KGold, [0.034, 0.024, 0.034], [-0.126, -0.026, 0.262], [0, Math.PI / 4, 0], 0, 'k_shield_riv2'));
  shObjs.push(box(KGold, [0.038, 0.024, 0.038], [0, -0.026, -0.286], [0, Math.PI / 4, 0], 0, 'k_shield_riv3'));
  const sLoc = [0.262, -0.182, 0.655];
  const sRot = [-0.05, 0, -0.10];
  for (const ob of shObjs) place(ob, [1, 1, 1], sLoc, sRot);

  // ---- War lance (right hand): long shaft, slim gold vamplate, leaf blade, two-tone pennon ----
  const lButt = [-0.315, 0.105, 0.40];
  const lBase = [-0.275, -0.345, 1.005];
  const lTip = [-0.267, -0.392, 1.072];
  const ld = Vector(lBase).sub(Vector(lButt));
  const lLen = ld.length;
  const lu = ld.div(lLen);
  const lp = (t) => [lButt[0] + ld.x * t, lButt[1] + ld.y * t, lButt[2] + ld.z * t];
  const lOff = (t, k) => [lp(t)[0] + lu.x * k, lp(t)[1] + lu.y * k, lp(t)[2] + lu.z * k];
  cylBetween(KSteel, 6, 0.019, 0.016, lButt, lBase, 'k_lance_shaft');
  cylBetween(KGold, 6, 0.027, 0.021, lOff(0, -0.03), lOff(0, 0.035), 'k_lance_butt');
  cylBetween(KDark, 6, 0.025, 0.025, lp(0.52), lp(0.66), 'k_lance_grip');
  cylBetween(KGold, 8, 0.046, 0.022, lp(0.72), lp(0.84), 'k_lance_vamplate');
  cylBetween(KGold, 6, 0.027, 0.031, lOff(1.0, -0.03), lOff(1.0, 0.005), 'k_lance_collar');
  cylBetween(KSteelLt, 4, 0.056, 0.004, lBase, lTip, 'k_lance_blade');
  // two-tone pennon (burgundy with navy stripe) fluttering from below the blade
  const p1 = lp(0.87);
  const p2 = lp(0.985);
  const pf3 = [p2[0] - 0.105, p2[1] + 0.050, p2[2] - 0.085];
  const pf4 = [p1[0] - 0.075, p1[1] + 0.060, p1[2] - 0.020];
  plate(KBurg, [p1, p2, pf3, pf4], [0, 0.016, 0], 0, 'k_pennon');
  const s1 = lerp3(p1, pf4, 0.30), s2 = lerp3(p2, pf3, 0.22);
  const s3 = [s2[0] - 0.044, s2[1] - 0.004, s2[2] - 0.032];
  const s4 = [s1[0] - 0.040, s1[1] - 0.004, s1[2] - 0.020];
  plate(KNavy, [[s1[0], s1[1] - 0.009, s1[2]], [s2[0], s2[1] - 0.009, s2[2]], [s3[0], s3[1] - 0.009, s3[2]], [s4[0], s4[1] - 0.009, s4[2]]], [0, 0.012, 0], 0, 'k_pennon_stripe');

  // ---- Great helm: bright face plate, twin eye slits, nasal bar, breath holes, gold crown, cascading plume ----
  shape(KSteel, [0.205, 0.222, 0.165], [0, -0.012, 0.94], null, (c) => {
    if (c.z > 0) { c.x *= 0.94; c.y *= 0.95; } else { c.x *= 0.95; c.y *= 0.96; }
  }, 0.032, 'k_helm');
  shape(KSteelLt, [0.168, 0.03, 0.148], [0, -0.116, 0.947], [0.05, 0, 0], dTaperBot(0.90, 1), 0.016, 'k_faceplate');
  for (const sx of [-1, 1]) {
    box(KDark, [0.058, 0.02, 0.02], [sx * 0.045, -0.134, 0.976], null, 0, 'k_eye_slit');
    box(KDark, [0.019, 0.02, 0.019], [sx * 0.047, -0.133, 0.905], null, 0, 'k_breath_a');
    box(KDark, [0.019, 0.02, 0.019], [sx * 0.047, -0.133, 0.878], null, 0, 'k_breath_b');
    box(KGold, [0.024, 0.032, 0.032], [sx * 0.100, -0.04, 0.972], null, 0, 'k_helm_rivet');
  }
  box(KSteelLt, [0.03, 0.024, 0.17], [0, -0.136, 0.94], [0.05, 0, 0], 0, 'k_nasal_bar');
  box(KGold, [0.206, 0.222, 0.028], [0, -0.012, 1.02], null, 0.008, 'k_crown');
  shape(KBurg, [0.09, 0.10, 0.07], [0, -0.03, 1.024], [-0.45, 0, 0], null, 0.016, 'k_plume1');
  shape(KBurg, [0.095, 0.115, 0.075], [0, 0.03, 1.008], [-0.9, 0, 0], null, 0.018, 'k_plume2');
  shape(KBurg, [0.09, 0.12, 0.07], [0, 0.095, 0.98], [-1.2, 0, 0], null, 0.016, 'k_plume3');
  shape(KBurg, [0.08, 0.11, 0.06], [0, 0.155, 0.93], [-1.45, 0, 0], null, 0.014, 'k_plume4');
  shape(KIvory, [0.062, 0.085, 0.045], [0, 0.20, 0.872], [-1.62, 0, 0], null, 0.010, 'k_plume_tail');
}

// ===========================================================================
// 2. mini_brigand — stocky human brute bandit: scavenged leather/fur/iron,
//    crimson bandana + topknot, cheek war paint, bearded war axe, iron buckler,
//    bedroll + pouches
// ===========================================================================

function buildBrigand() {
  const BSkin = makeMat('BSkin', '#bd8258', 0.72, 0.0);
  const BLeather = makeMat('BLeather', '#7c4a27', 0.86, 0.0);
  const BDark = makeMat('BDark', '#30231c', 0.86, 0.0);
  const BFur = makeMat('BFur', '#6b5a46', 0.96, 0.0);
  const BIron = makeMat('BIron', '#565b64', 0.48, 0.70);
  const BSteel = makeMat('BSteel', '#b6bdc6', 0.30, 0.86);
  const BRed = makeMat('BRed', '#a1282a', 0.72, 0.0);

  // ---- Heavy fur-cuffed boots with scavenged iron toe caps, wrapped trousers ----
  for (const sx of [-1, 1]) {
    const x0 = sx * 0.128;
    shape(BDark, [0.175, 0.265, 0.125], [x0, -0.04, 0.0625], null, (c) => {
      if (c.y < 0) { c.x *= 0.82; if (c.z > 0) c.z *= 0.78; }
    }, 0.026, 'b_boot');
    shape(BIron, [0.13, 0.06, 0.062], [x0, -0.155, 0.031], null, (c) => {
      if (c.y < 0) { c.x *= 0.8; if (c.z > 0) c.z *= 0.75; }
    }, 0.010, 'b_toecap');
    shape(BFur, [0.195, 0.20, 0.07], [x0, -0.003, 0.15], null, (c) => {
      if (c.z > 0) { c.x *= 0.92; c.y *= 0.92; }
    }, 0.024, 'b_boot_fur');
    shape(BDark, [0.165, 0.185, 0.25], [x0, 0.0, 0.295], null, dTaperTop(1.10, 1.06), 0.03, 'b_trouser');
    box(BLeather, [0.172, 0.19, 0.028], [x0, -0.002, 0.215], null, 0, 'b_wrap_a');
    box(BLeather, [0.170, 0.188, 0.026], [x0, 0.0, 0.252], null, 0, 'b_wrap_b');
  }
  // mismatched knee protection: leather patch (+X) / iron cap (-X)
  shape(BLeather, [0.12, 0.055, 0.095], [0.128, -0.088, 0.41], null, null, 0.018, 'b_knee_pad');
  shape(BIron, [0.115, 0.05, 0.09], [-0.128, -0.09, 0.41], null, null, 0.016, 'b_knee_iron');
  box(BSteel, [0.026, 0.022, 0.026], [-0.128, -0.117, 0.41], [0, Math.PI / 4, 0], 0, 'b_knee_rivet');

  // ---- Hips, belt, sash, pouches ----
  shape(BDark, [0.38, 0.255, 0.12], [0, 0, 0.435], null, dTaperBot(0.94, 0.96), 0.028, 'b_hips');
  box(BLeather, [0.395, 0.27, 0.065], [0, 0, 0.478], null, 0.016, 'b_belt');
  box(BIron, [0.09, 0.035, 0.085], [0, -0.14, 0.478], null, 0, 'b_buckle');
  box(BSteel, [0.042, 0.02, 0.042], [0, -0.16, 0.478], [0, Math.PI / 4, 0], 0, 'b_buckle_stud');
  // ragged crimson waist sash at right-front hip (pointed tail)
  shape(BRed, [0.115, 0.038, 0.205], [-0.10, -0.14, 0.365], [0.04, 0, -0.22], (c) => {
    if (c.z < 0) { c.x *= 0.56; }
  }, 0.008, 'b_sash');
  box(BLeather, [0.135, 0.05, 0.04], [-0.098, -0.135, 0.468], [0, 0, -0.22], 0, 'b_sash_tie');
  // leather belt pouch (left-front)
  shape(BDark, [0.105, 0.08, 0.115], [0.178, -0.112, 0.425], [0, 0, 0.32], null, 0.02, 'b_pouch');
  box(BLeather, [0.108, 0.086, 0.036], [0.182, -0.115, 0.47], [0, 0, 0.32], 0, 'b_pouch_flap');
  box(BSteel, [0.024, 0.02, 0.024], [0.196, -0.15, 0.452], [0, 0, 0.32], 0, 'b_pouch_stud');
  // second pouch at right-rear hip
  shape(BDark, [0.095, 0.075, 0.095], [-0.165, 0.112, 0.43], [0, 0, -0.42], null, 0.018, 'b_pouch_rear');

  // ---- Barrel torso (layered leather jerkin), V-neck skin, baldric, iron chest scrap ----
  shape(BLeather, [0.50, 0.295, 0.365], [0, 0, 0.64], null, (c) => {
    if (c.z < 0) { c.x *= 0.66; c.y *= 0.82; } else { c.x *= 1.02; c.y *= 0.96; }
  }, 0.05, 'b_jerkin');
  shape(BSkin, [0.15, 0.045, 0.125], [0, -0.135, 0.782], [0.12, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.40; else c.x *= 1.08;
  }, 0.012, 'b_chest_skin');
  strut(BDark, [-0.17, -0.142, 0.80], [0.15, -0.126, 0.54], 0.066, 0.028, 0.008, 'b_baldric', [0, 0, 1]);
  box(BSteel, [0.055, 0.024, 0.055], [-0.02, -0.152, 0.675], [0, Math.PI / 4, 0], 0, 'b_baldric_buckle');
  // riveted scavenged iron breast scrap over left chest/ribs
  shape(BIron, [0.185, 0.045, 0.185], [0.115, -0.148, 0.665], [0, 0, 0.05], (c) => {
    if (c.z < 0) c.x *= 0.88;
  }, 0.022, 'b_chest_iron');
  for (const [rx, rz] of [[-0.062, 0.062], [0.062, 0.062], [-0.058, -0.062], [0.058, -0.062]]) {
    box(BSteel, [0.024, 0.02, 0.024], [0.115 + rx, -0.173, 0.665 + rz], null, 0, 'b_chest_rivet');
  }

  // ---- Shaggy fur collar (tawny grey-brown, collar-sized so armor reads) ----
  ico(BFur, [0.245, 0.11, 0.085], [0, 0.098, 0.845], null, 1, 'b_fur_back');
  ico(BFur, [0.185, 0.085, 0.07], [0, 0.132, 0.795], null, 1, 'b_fur_back_lo');
  ico(BFur, [0.115, 0.14, 0.08], [0.252, 0.02, 0.848], null, 1, 'b_fur_l');
  ico(BFur, [0.115, 0.14, 0.08], [-0.252, 0.02, 0.848], null, 1, 'b_fur_r');
  ico(BFur, [0.085, 0.062, 0.068], [0.185, -0.10, 0.82], null, 1, 'b_fur_fl');
  ico(BFur, [0.085, 0.062, 0.068], [-0.185, -0.10, 0.82], null, 1, 'b_fur_fr');

  // ---- Left shoulder (+X): riveted scavenged iron scrap pauldron + fur tuft ----
  shape(BIron, [0.205, 0.245, 0.095], [0.292, 0.01, 0.862], [0, 0.32, 0], dTaperBot(0.86, 0.88), 0.03, 'b_iron_pauldron');
  shape(BIron, [0.165, 0.215, 0.07], [0.32, 0.01, 0.795], [0, 0.52, 0], dTaperBot(0.88, 0.90), 0.022, 'b_iron_lame');
  box(BSteel, [0.026, 0.024, 0.026], [0.268, -0.114, 0.876], [0, 0.32, 0], 0, 'b_iron_riv1');
  box(BSteel, [0.026, 0.024, 0.026], [0.306, -0.114, 0.85], [0, 0.32, 0], 0, 'b_iron_riv2');
  box(BSteel, [0.024, 0.022, 0.024], [0.335, -0.10, 0.797], [0, 0.52, 0], 0, 'b_iron_riv3');
  ico(BFur, [0.10, 0.11, 0.06], [0.30, 0.01, 0.762], null, 1, 'b_shoulder_fur');

  // ---- Right shoulder (-X): strapped leather pad ----
  shape(BLeather, [0.185, 0.225, 0.09], [-0.295, 0.01, 0.86], [0, -0.34, 0], dTaperBot(0.86, 0.88), 0.03, 'b_leather_pad');
  box(BDark, [0.03, 0.24, 0.098], [-0.293, 0.01, 0.862], [0, -0.34, 0], 0, 'b_pad_strap');
  box(BSteel, [0.026, 0.024, 0.026], [-0.292, -0.118, 0.862], [0, -0.34, 0], 0, 'b_pad_rivet');

  // ---- Bedroll (worn canvas roll + dark straps + fur blanket end) across the lower back ----
  const rollA = [-0.20, 0.212, 0.575];
  const rollB = [0.20, 0.227, 0.605];
  cylBetween(BLeather, 8, 0.06, 0.06, rollA, rollB, 'b_bedroll');
  for (const sx of [-1, 1]) {
    box(BDark, [0.036, 0.142, 0.142], [sx * 0.105, 0.2225, 0.592], [0, 0.075, 0.0375], 0, 'b_roll_strap');
  }


  // ---- Head: face, brows, eyes, war paint, moustache + chin beard, crimson bandana, topknot ----
  shape(BSkin, [0.115, 0.115, 0.10], [0, 0.0, 0.85], null, null, 0.025, 'b_neck');
  shape(BSkin, [0.17, 0.168, 0.18], [0, -0.022, 0.945], null, (c) => {
    if (c.z < 0) { c.x *= 0.90; c.y *= 0.95; } else { c.x *= 0.92; c.y *= 0.84; }
  }, 0.04, 'b_head');
  for (const sx of [-1, 1]) {
    shape(BSkin, [0.032, 0.045, 0.06], [sx * 0.087, -0.012, 0.94], null, null, 0, 'b_ear');
    box(BDark, [0.028, 0.016, 0.016], [sx * 0.041, -0.109, 0.952], null, 0, 'b_eye');
    box(BDark, [0.054, 0.02, 0.017], [sx * 0.043, -0.114, 0.968], [0, -sx * 0.26, 0], 0, 'b_brow');
    // crimson war paint bars across the cheeks
    box(BRed, [0.056, 0.016, 0.018], [sx * 0.060, -0.107, 0.932], [0, 0, sx * 0.28], 0, 'b_paint_a');
    box(BRed, [0.050, 0.016, 0.016], [sx * 0.061, -0.105, 0.911], [0, 0, sx * 0.30], 0, 'b_paint_b');
    // drooping moustache halves
    box(BDark, [0.044, 0.02, 0.018], [sx * 0.032, -0.116, 0.898], [0, sx * 0.35, 0], 0, 'b_moustache');
  }
  shape(BSkin, [0.044, 0.05, 0.06], [0, -0.12, 0.932], [-0.12, 0, 0], null, 0.012, 'b_nose');
  shape(BDark, [0.14, 0.065, 0.07], [0, -0.086, 0.873], null, (c) => {
    if (c.z < 0) { c.x *= 0.68; c.y *= 0.85; }
  }, 0.016, 'b_beard');
  shape(BDark, [0.15, 0.07, 0.09], [0, 0.05, 0.945], null, null, 0.018, 'b_hair_back');
  // crimson bandana cap pulled low on the forehead
  shape(BRed, [0.198, 0.195, 0.085], [0, -0.018, 1.018], null, dTaperTop(0.72, 0.80), 0.03, 'b_bandana');
  ico(BRed, [0.042, 0.045, 0.042], [0.07, 0.078, 0.995], null, 1, 'b_bandana_knot');
  shape(BRed, [0.046, 0.105, 0.03], [0.095, 0.14, 0.955], [-0.75, 0.2, 0.3], null, 0.012, 'b_bandana_tail1');
  shape(BRed, [0.04, 0.095, 0.028], [0.055, 0.135, 0.915], [-1.0, -0.1, -0.15], null, 0.010, 'b_bandana_tail2');
  // dark hair crest / topknot tufts spilling over the bandana
  shape(BDark, [0.056, 0.105, 0.055], [0, -0.03, 1.03], [0.3, 0, 0], dTaperTop(0.65, 0.55), 0.012, 'b_hair_tuft1');
  shape(BDark, [0.05, 0.09, 0.05], [0, 0.03, 1.03], [-0.35, 0, 0], dTaperTop(0.65, 0.6), 0.012, 'b_hair_tuft2');

  // ---- Arms: bare muscular arms, leather bracers ----
  const shR = [-0.255, 0.0, 0.795];
  const elR = [-0.322, -0.04, 0.70];
  const handR = [-0.245, -0.20, 0.665];
  strut(BSkin, shR, elR, 0.15, 0.145, 0.035, 'b_uparm_r', [0, 0, 1]);
  ico(BSkin, [0.08, 0.078, 0.082], [-0.276, -0.015, 0.77], null, 1, 'b_bicep_r');
  strut(BSkin, elR, handR, 0.125, 0.12, 0.03, 'b_forearm_r', [0, 0, 1]);
  strut(BDark, lerp3(elR, handR, 0.32), lerp3(elR, handR, 0.98), 0.136, 0.13, 0.025, 'b_bracer_r', [0, 0, 1]);
  ico(BSkin, [0.064, 0.066, 0.064], handR, null, 1, 'b_hand_r');

  const shL = [0.255, 0.0, 0.795];
  const elL = [0.325, -0.04, 0.705];
  const handL = [0.295, -0.16, 0.685];
  strut(BSkin, shL, elL, 0.15, 0.145, 0.035, 'b_uparm_l', [0, 0, 1]);
  ico(BSkin, [0.08, 0.078, 0.082], [0.278, -0.015, 0.772], null, 1, 'b_bicep_l');
  strut(BSkin, elL, handL, 0.125, 0.12, 0.03, 'b_forearm_l', [0, 0, 1]);
  strut(BDark, lerp3(elL, handL, 0.32), lerp3(elL, handL, 0.98), 0.136, 0.13, 0.025, 'b_bracer_l', [0, 0, 1]);
  ico(BSkin, [0.064, 0.066, 0.064], handL, null, 1, 'b_hand_l');

  // ---- Bearded war axe (right hand, held high): leather haft, iron socket/poll, two-tone blade ----
  const axB = [-0.200, -0.175, 0.405];
  const axT = [-0.310, -0.175, 1.045];
  const ad = Vector(axT).sub(Vector(axB));
  const au = ad.div(ad.length);
  const ap = [-au.z, 0, au.x]; // outward perpendicular (points -X, slightly down)
  const aTh = Math.atan2(au.x, au.z);
  const axP = (z) => [axB[0] + (z - axB[2]) * (axT[0] - axB[0]) / (axT[2] - axB[2]), axB[1], z];
  cylBetween(BLeather, 6, 0.025, 0.022, axB, axT, 'b_axe_haft');
  cylBetween(BIron, 6, 0.030, 0.027, [axB[0] + au.x * -0.02, axB[1] + au.y * -0.02, axB[2] + au.z * -0.02], axP(0.445), 'b_axe_butt');
  const gA = axP(0.625), gB = axP(0.705);
  cylBetween(BDark, 6, 0.030, 0.030, gA, gB, 'b_axe_grip');
  const uA = axP(0.845), uB = axP(0.885);
  cylBetween(BDark, 6, 0.029, 0.029, uA, uB, 'b_axe_wrap');
  const Hc = axP(0.985);
  box(BIron, [0.074, 0.088, 0.16], [Hc[0], Hc[1], Hc[2]], [0, aTh, 0], 0.022, 'b_axe_socket');
  const pollC = [Hc[0] - ap[0] * 0.06 - au.x * 0.012, Hc[1], Hc[2] - ap[2] * 0.06 - au.z * 0.012];
  box(BIron, [0.064, 0.074, 0.082], pollC, [0, aTh, 0], 0.016, 'b_axe_poll');
  box(BSteel, [0.022, 0.066, 0.068], [pollC[0] - ap[0] * 0.04, pollC[1], pollC[2] - ap[2] * 0.04], [0, aTh, 0], 0, 'b_axe_poll_cap');
  // blade polygon in (a = outward reach, b = along haft) relative to Hc; y is thickness axis
  const bpt = (a, b, y) => [Hc[0] + ap[0] * a + au.x * b, y, Hc[2] + ap[2] * a + au.z * b];
  const bladePts = [
    [0.030, -0.075], [0.044, -0.150], [0.072, -0.160], [0.092, -0.120], [0.103, -0.055],
    [0.105, -0.010], [0.102, 0.040], [0.090, 0.098], [0.055, 0.088], [0.030, 0.070],
  ];
  plate(BSteel, bladePts.map(([a, b]) => bpt(a, b, -0.200)), [0, 0.048, 0], 0, 'b_axe_blade');
  const cheekPts = [
    [0.034, -0.060], [0.043, -0.115], [0.062, -0.122], [0.078, -0.090], [0.088, -0.045],
    [0.090, -0.010], [0.087, 0.038], [0.076, 0.078], [0.052, 0.070], [0.034, 0.054],
  ];
  plate(BIron, cheekPts.map(([a, b]) => bpt(a, b, -0.208)), [0, 0.02, 0], 0, 'b_axe_cheek');

  // ---- Iron-buckler on left forearm (octagonal, wooden face, steel boss + studs) ----
  const bkObjs = [];
  const oct = (R) => {
    const out = [];
    for (let k = 0; k < 8; k++) {
      const ang = (k + 0.5) * Math.PI / 4;
      out.push([Math.cos(ang) * R, 0, Math.sin(ang) * R]);
    }
    return out;
  };
  bkObjs.push(plate(BIron, oct(0.128), [0, 0.03, 0], 0, 'b_buckler_rim'));
  bkObjs.push(plate(BLeather, oct(0.100).map(([x, y, z]) => [x, -0.014, z]), [0, 0.022, 0], 0, 'b_buckler_face'));
  bkObjs.push(ico(BIron, [0.045, 0.03, 0.045], [0, -0.03, 0], null, 1, 'b_buckler_boss'));
  for (const [dx, dz] of [[0.053, 0.053], [-0.053, 0.053], [0.053, -0.053], [-0.053, -0.053]]) {
    bkObjs.push(box(BSteel, [0.024, 0.02, 0.024], [dx, -0.028, dz], [0, Math.PI / 4, 0], 0, 'b_buckler_stud'));
  }
  const bkLoc = [0.286, -0.225, 0.678];
  const bkRot = [-0.06, 0, -0.28];
  for (const ob of bkObjs) place(ob, [1, 1, 1], bkLoc, bkRot);
}

// ===========================================================================
// QA stage, validation, export, contact sheets
// ===========================================================================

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

  const world = D.worlds.new('QaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.001] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  ground.data.materials.append(makeMat('QaGroundMat', '#2c3440', 0.92, 0.0));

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

async function finalizeAndExport(spec, doExport) {
  const { key, hmin, hmax } = spec;
  if (!parts.length) throw new Error(`${key}: no parts`);
  const root = D.objects.new(key, D.meshes.new(key));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(key);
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
  const bound = { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) };
  // Hard contract validation (throw => run rolls back)
  const errs = [];
  if (tris > 2800) errs.push(`tris ${tris} > 2800`);
  if (matList.length > 7) errs.push(`materials ${matList.length} > 7`);
  if (mx[2] < hmin || mx[2] > hmax) errs.push(`height ${mx[2].toFixed(4)} outside [${hmin}, ${hmax}]`);
  if (Math.abs(mn[2]) > 0.003) errs.push(`not grounded: minZ ${mn[2].toFixed(4)}`);
  if (mn[0] < -0.42 || mx[0] > 0.42) errs.push(`X footprint [${mn[0].toFixed(4)}, ${mx[0].toFixed(4)}] outside +-0.42`);
  if (mn[1] < -0.42 || mx[1] > 0.42) errs.push(`Y footprint [${mn[1].toFixed(4)}, ${mx[1].toFixed(4)}] outside +-0.42`);
  if (errs.length) throw new Error(`${key} contract violation: ${errs.join('; ')}`);
  if (!doExport) {
    return { ob, tris, verts: mesh.vertices.length, materials: matList, bounds: bound, export: { path: '(fast)', bytes: 0 } };
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${key}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    bounds: bound,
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `${key} - Wave 2 Iteration QA`,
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
  { key: 'mini_knight', short: 'knight', fn: buildKnight, hmin: 0.92, hmax: 1.08 },
  { key: 'mini_brigand', short: 'brigand', fn: buildBrigand, hmin: 0.92, hmax: 1.08 },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  if (FAST) {
    const off = [];
    for (const p of parts) {
      let mnx = Infinity, mxx = -Infinity, mny = Infinity, mxy = -Infinity, mnz = Infinity, mxz = -Infinity;
      for (const v of p.data.vertices) {
        if (v.co.x < mnx) mnx = v.co.x;
        if (v.co.x > mxx) mxx = v.co.x;
        if (v.co.y < mny) mny = v.co.y;
        if (v.co.y > mxy) mxy = v.co.y;
        if (v.co.z < mnz) mnz = v.co.z;
        if (v.co.z > mxz) mxz = v.co.z;
      }
      if (mnx < -0.415 || mxx > 0.415 || mny < -0.415 || mxy > 0.415) {
        off.push(`${p.name}: x[${mnx.toFixed(3)},${mxx.toFixed(3)}] y[${mny.toFixed(3)},${mxy.toFixed(3)}] z[${mnz.toFixed(3)},${mxz.toFixed(3)}]`);
      }
    }
    if (off.length) results.push({ key: b.key + '_edge_parts', parts: off });
  }
  let stats;
  try {
    stats = await finalizeAndExport(b, !FAST);
  } catch (e) {
    if (!FAST) throw e;
    results.push({ key: b.key + '_error', error: String(e) });
    continue;
  }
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

return { fast: FAST, minis: results };
