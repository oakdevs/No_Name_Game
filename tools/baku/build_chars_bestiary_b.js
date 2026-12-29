// Baku Psychoscript: builds 5 unique character-specific low-poly 3D tabletop
// miniatures for the fantasy_bestiary_b roster group (single joined
// multi-material GLB each, <= 2800 tris, <= 7 materials) and renders a
// 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-best-b \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_bestiary_b.js
//
// Outputs:
//   assets/models/units/mini_malakor.glb        (dark sorcerer, bone/obsidian staff + soul flame)
//   assets/models/units/mini_zogzog.glb         (hunched goblin witch-doctor, bone mask + totem staff)
//   assets/models/units/mini_brug_chieftain.glb (massive orc chieftain, horned helm + spiked big-stick)
//   assets/models/units/mini_vexis.glb          (armored wyvern rider, dark teal wyvern + lance)
//   assets/models/units/mini_crag.glb           (scarred human berserker, notched greataxe)
//   /tmp/baku_qa/sheet_mini_<key>.png
//
// Contract (all face -Y, single joined mesh, <= 2800 tris, <= 7 materials):
//   malakor / zogzog / crag : feet at Z=0, height 0.92..1.08, footprint +-0.42
//   brug_chieftain          : boss-scale, feet at Z=0, height 1.10..1.22
//   vexis                   : flier hover baseline zmin 0.08..0.14, height 1.10..1.22

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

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
    const isStage = (o.name === 'QaGround' || o.name === 'QaKey' || o.name === 'QaFill' || o.name === 'QaRim' || o.name === 'QaCam');
    if (!isStage) {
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

// Strut from p1 to p2: length along axis, thickness d (local Y), height w.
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

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sc = scale || [1, 1, 1];
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([sc[0], sc[1], sc[2], 1]));
  ob.data.transform(m);
  ob.data.update();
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

// Closed loft of elliptical rings [{z, rx, ry, cx?, cy?}] ascending in Z.
function ringLoft(mat, rings, sides, smooth, name) {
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
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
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
  const P = (t, s) => {
    const p = a.add(d.mul(t)).add(w.mul(s * width));
    return [p.x, p.y, p.z];
  };
  const pts = [
    P(0, 0.0), P(f, 0.5), P(0.72, 0.34), P(1, 0), P(0.72, -0.34), P(f, -0.5),
  ];
  const off = n.mul(thick);
  return plate(mat, pts, [off.x, off.y, off.z], 0, name);
}

// ===========================================================================
// 1. MALAKOR — gaunt dark sorcerer, hooded black-violet robes, bone/obsidian
//    staff cradling a purple-green soul flame. (infantry 0.96..1.08)
// ===========================================================================

function buildMalakor() {
  const Robe = makeMat('MalRobe', '#1a1426', 0.84, 0.0);
  const Violet = makeMat('MalViolet', '#3a2168', 0.70, 0.0);
  const Rune = makeMat('MalRune', '#8f4cf2', 0.35, 0.0, '#8a45ff', 1.5);
  const Bone = makeMat('MalBone', '#d8cdb0', 0.60, 0.0);
  const Skin = makeMat('MalSkin', '#cfc9da', 0.56, 0.0);
  const Soul = makeMat('MalSoul', '#4fe05a', 0.35, 0.0, '#35d24a', 1.7);
  const Iron = makeMat('MalIron', '#3b3648', 0.42, 0.75);

  // ---- pointed dark boots peeking under the robe (grounded at Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Robe, [0.105, 0.20, 0.085], [sx * 0.085, -0.085, 0.0425], [0, 0, sx * 0.06], null, 0.02, 'mal_boot');
    limb(Robe, 5, 0.045, 0.006, [sx * 0.078, -0.16, 0.038], [sx * 0.072, -0.235, 0.022], 'mal_toe');
  }

  // ---- flared floor-length robe skirt ----
  ringLoft(Robe, [
    { z: 0.035, rx: 0.30, ry: 0.235 },
    { z: 0.15, rx: 0.275, ry: 0.215 },
    { z: 0.33, rx: 0.235, ry: 0.185 },
    { z: 0.52, rx: 0.19, ry: 0.15 },
    { z: 0.64, rx: 0.165, ry: 0.13 },
    { z: 0.72, rx: 0.148, ry: 0.115 },
  ], 10, false, 'mal_skirt');

  // tattered robe hem points
  const tatters = [
    [-0.165, -0.195], [0.17, -0.20], [-0.275, 0.0], [0.275, 0.02], [0.04, 0.225],
  ];
  for (const p of tatters) {
    cone(Robe, 4, 0.062, 0.0, 0.12, [p[0], p[1], 0.085], [Math.PI, 0, 0], 'mal_tatter');
  }

  // ---- deep-violet front tabard with glowing runes ----
  shape(Violet, [0.175, 0.03, 0.50], [0, -0.185, 0.36], [-0.16, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.28;
  }, 0.008, 'mal_tabard');
  box(Rune, [0.046, 0.018, 0.046], [0, -0.206, 0.445], [-0.16, Math.PI / 4, 0], 0, 'mal_rune_sigil');
  box(Rune, [0.014, 0.016, 0.21], [0, -0.202, 0.275], [-0.16, 0, 0], 0, 'mal_rune_strip');
  for (const sx of [-1, 1]) {
    box(Rune, [0.032, 0.016, 0.032], [sx * 0.105, -0.212, 0.185], [-0.16, Math.PI / 4, 0], 0, 'mal_rune_hem');
  }

  // ---- lank torso + iron belt + rune buckle ----
  ringLoft(Robe, [
    { z: 0.67, rx: 0.152, ry: 0.118 },
    { z: 0.74, rx: 0.168, ry: 0.126 },
    { z: 0.82, rx: 0.19, ry: 0.135 },
    { z: 0.875, rx: 0.135, ry: 0.108 },
  ], 10, false, 'mal_torso');
  ringLoft(Iron, [
    { z: 0.645, rx: 0.172, ry: 0.136 },
    { z: 0.685, rx: 0.176, ry: 0.139 },
  ], 10, false, 'mal_belt');
  box(Rune, [0.05, 0.02, 0.05], [0, -0.148, 0.665], [0, Math.PI / 4, 0], 0, 'mal_buckle');

  // ---- deep-violet shoulder mantle + tall jagged collar shards ----
  ringLoft(Violet, [
    { z: 0.80, rx: 0.215, ry: 0.155 },
    { z: 0.85, rx: 0.222, ry: 0.158 },
    { z: 0.90, rx: 0.155, ry: 0.12 },
    { z: 0.925, rx: 0.105, ry: 0.092 },
  ], 10, false, 'mal_mantle');
  for (const sx of [-1, 1]) {
    limb(Robe, 4, 0.078, 0.006, [sx * 0.185, 0.05, 0.88], [sx * 0.305, 0.10, 1.008], 'mal_collar_spike');
    limb(Violet, 4, 0.05, 0.004, [sx * 0.15, 0.09, 0.90], [sx * 0.225, 0.15, 0.995], 'mal_collar_spike2');
    ico(Rune, [0.026, 0.022, 0.026], [sx * 0.128, -0.135, 0.845], null, 1, 'mal_clasp');
  }

  // ---- trailing violet back cape with ragged tips ----
  shape(Violet, [0.40, 0.04, 0.66], [0, 0.20, 0.42], [0.17, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.12;
  }, 0.012, 'mal_cape');
  for (const sx of [-1, 1]) {
    cone(Violet, 4, 0.068, 0.0, 0.13, [sx * 0.10, 0.262, 0.082], [Math.PI, 0, 0], 'mal_cape_tatter');
  }

  // ---- pointed hood, cowl brow, pale gaunt face, glowing eyes, goatee ----
  ico(Robe, [0.152, 0.158, 0.13], [0, 0.03, 0.935], null, 2, 'mal_hood');
  limb(Robe, 4, 0.085, 0.005, [0, 0.075, 0.965], [0, 0.185, 1.03], 'mal_hood_peak');
  shape(Robe, [0.235, 0.115, 0.075], [0, -0.085, 0.995], [-0.28, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.82;
  }, 0.02, 'mal_hood_brow');
  for (const sx of [-1, 1]) {
    limb(Violet, 5, 0.045, 0.022, [sx * 0.115, -0.065, 0.965], [sx * 0.135, -0.085, 0.80], 'mal_lappet');
  }
  ico(Skin, [0.082, 0.07, 0.098], [0, -0.062, 0.925], null, 2, 'mal_face');
  for (const sx of [-1, 1]) {
    ico(Robe, [0.033, 0.014, 0.027], [sx * 0.038, -0.118, 0.94], null, 1, 'mal_socket');
    ico(Rune, [0.017, 0.012, 0.011], [sx * 0.038, -0.130, 0.94], null, 1, 'mal_eye');
    box(Robe, [0.058, 0.016, 0.015], [sx * 0.042, -0.126, 0.965], [0, -sx * 0.38, 0], 0, 'mal_brow');
  }
  limb(Skin, 4, 0.024, 0.007, [0, -0.118, 0.935], [0, -0.165, 0.903], 'mal_nose');
  limb(Bone, 5, 0.036, 0.003, [0, -0.105, 0.855], [0, -0.138, 0.752], 'mal_goatee');

  // ---- sleeves & bony hands ----
  // right arm (-X) grips the staff
  limb(Robe, 8, 0.068, 0.075, [-0.185, 0.0, 0.80], [-0.268, -0.05, 0.69], 'mal_uarm_r');
  limb(Robe, 8, 0.075, 0.098, [-0.268, -0.05, 0.69], [-0.272, -0.17, 0.725], 'mal_fsleeve_r');
  limb(Violet, 8, 0.10, 0.10, [-0.272, -0.155, 0.722], [-0.272, -0.172, 0.726], 'mal_cuff_r');
  ico(Skin, [0.046, 0.05, 0.044], [-0.272, -0.192, 0.73], null, 1, 'mal_hand_r');
  // left arm (+X) reaches forward conjuring a soul wisp
  limb(Robe, 8, 0.066, 0.072, [0.185, 0.0, 0.80], [0.265, -0.06, 0.69], 'mal_uarm_l');
  limb(Robe, 8, 0.072, 0.092, [0.265, -0.06, 0.69], [0.222, -0.222, 0.728], 'mal_fsleeve_l');
  limb(Violet, 8, 0.094, 0.094, [0.229, -0.205, 0.726], [0.219, -0.23, 0.729], 'mal_cuff_l');
  ico(Skin, [0.044, 0.048, 0.042], [0.205, -0.252, 0.735], null, 1, 'mal_hand_l');
  const fingerTips = [[0.14, -0.335, 0.778], [0.208, -0.35, 0.788], [0.274, -0.332, 0.778]];
  for (let i = 0; i < fingerTips.length; i++) {
    limb(Skin, 4, 0.013, 0.005, [0.205 + (i - 1) * 0.028, -0.285, 0.742], fingerTips[i], 'mal_finger');
  }
  // floating purple-green soul wisp above the open palm
  ico(Soul, [0.056, 0.052, 0.066], [0.208, -0.30, 0.87], null, 1, 'mal_wisp');
  ico(Rune, [0.032, 0.03, 0.042], [0.208, -0.318, 0.862], null, 1, 'mal_wisp_core');
  limb(Soul, 5, 0.032, 0.003, [0.208, -0.30, 0.91], [0.225, -0.292, 0.985], 'mal_wisp_tip');
  limb(Soul, 4, 0.022, 0.003, [0.176, -0.298, 0.892], [0.145, -0.29, 0.945], 'mal_wisp_tongue');
  ico(Soul, [0.016, 0.016, 0.016], [0.276, -0.288, 0.925], null, 1, 'mal_wisp_ember');

  // ---- bone-and-obsidian staff with caged soul flame ----
  const stX = -0.276, stY = -0.205;
  limb(Iron, 6, 0.024, 0.019, [-0.286, stY, 0.0], [stX, stY, 0.905], 'mal_staff_shaft');
  limb(Bone, 6, 0.036, 0.03, [-0.286, stY, 0.0], [-0.285, stY, 0.075], 'mal_staff_ferrule');
  limb(Bone, 6, 0.036, 0.034, [-0.282, stY, 0.245], [-0.281, stY, 0.275], 'mal_bone_collar');
  limb(Bone, 6, 0.035, 0.033, [-0.277, stY, 0.505], [-0.276, stY, 0.535], 'mal_bone_collar');
  limb(Bone, 6, 0.035, 0.034, [-0.271, stY, 0.825], [-0.27, stY, 0.86], 'mal_bone_collar');
  limb(Bone, 4, 0.028, 0.004, [stX, stY, 0.865], [-0.345, stY, 0.90], 'mal_bone_spur_l');
  limb(Bone, 4, 0.024, 0.004, [stX, stY, 0.865], [-0.208, stY, 0.895], 'mal_bone_spur_r');
  limb(Iron, 5, 0.028, 0.004, [stX, stY, 0.90], [-0.348, stY, 0.975], 'mal_claw_l');
  limb(Iron, 5, 0.028, 0.004, [stX, stY, 0.90], [-0.204, stY, 0.975], 'mal_claw_r');
  limb(Iron, 5, 0.026, 0.004, [stX, stY, 0.90], [stX, -0.135, 0.985], 'mal_claw_b');
  ico(Soul, [0.058, 0.055, 0.075], [stX, stY, 0.985], null, 2, 'mal_staff_flame');
  ico(Rune, [0.036, 0.03, 0.05], [stX - 0.004, stY - 0.036, 0.978], null, 1, 'mal_staff_flame_core');
  limb(Soul, 5, 0.032, 0.003, [stX, stY, 1.015], [stX + 0.01, stY + 0.006, 1.072], 'mal_flame_tip');
  limb(Soul, 4, 0.024, 0.003, [stX - 0.03, stY, 1.0], [stX - 0.058, stY + 0.006, 1.045], 'mal_flame_tongue');
  ico(Soul, [0.016, 0.016, 0.018], [stX + 0.06, stY - 0.01, 1.02], null, 1, 'mal_flame_ember');
}

// ===========================================================================
// 2. ZOGZOG — hunched goblin witch-doctor: huge ears, hooked nose, bone
//    skull-mask on forehead, feather headdress, ochre/teal rags, totem staff
//    with glowing spirit charm. (infantry 0.96..1.08)
// ===========================================================================

function buildZogzog() {
  const Skin = makeMat('ZogSkin', '#78a83f', 0.62, 0.0);
  const Ochre = makeMat('ZogOchre', '#c98b2f', 0.80, 0.0);
  const Teal = makeMat('ZogTeal', '#2b8a86', 0.76, 0.0);
  const Bone = makeMat('ZogBone', '#e0d5b6', 0.60, 0.0);
  const Wood = makeMat('ZogWood', '#5c4029', 0.84, 0.0);
  const Rust = makeMat('ZogRust', '#a63a2c', 0.78, 0.0);
  const Spirit = makeMat('ZogSpirit', '#82d93c', 0.35, 0.0, '#79d92f', 1.6);

  // ---- big bare clawed goblin feet (grounded Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Skin, [0.115, 0.20, 0.075], [sx * 0.125, -0.055, 0.0375], [0, 0, sx * 0.10], (c) => {
      if (c.y < 0) c.x *= 1.15;
    }, 0.024, 'zog_foot');
    for (const dx of [-0.032, 0.032]) {
      limb(Skin, 4, 0.026, 0.010, [sx * 0.125 + dx, -0.143, 0.032], [sx * 0.125 + dx * 1.5, -0.205, 0.022], 'zog_toe');
    }
  }

  // ---- short bowed legs with ochre shin wraps ----
  for (const sx of [-1, 1]) {
    limb(Skin, 6, 0.078, 0.06, [sx * 0.115, 0.02, 0.40], [sx * 0.13, -0.02, 0.20], 'zog_thigh');
    limb(Skin, 6, 0.06, 0.052, [sx * 0.13, -0.02, 0.20], [sx * 0.125, -0.035, 0.075], 'zog_shin');
    ico(Skin, [0.062, 0.062, 0.055], [sx * 0.13, -0.035, 0.205], null, 1, 'zog_knee');
    limb(Ochre, 6, 0.064, 0.06, [sx * 0.13, -0.018, 0.185], [sx * 0.125, -0.034, 0.09], 'zog_wrap');
  }

  // ---- ragged ochre skirt + teal loin strip + tatters ----
  ringLoft(Ochre, [
    { z: 0.30, rx: 0.185, ry: 0.16 },
    { z: 0.40, rx: 0.185, ry: 0.16 },
    { z: 0.50, rx: 0.18, ry: 0.152 },
    { z: 0.58, rx: 0.168, ry: 0.142 },
  ], 9, false, 'zog_skirt');
  const hemPts = [[0.0, -0.155], [-0.135, -0.10], [-0.175, 0.03], [0.175, 0.03], [0.03, 0.15]];
  for (const p of hemPts) {
    cone(Ochre, 4, 0.055, 0.0, 0.11, [p[0], p[1], 0.295], [Math.PI, 0, 0], 'zog_tatter');
  }
  shape(Teal, [0.12, 0.03, 0.24], [0, -0.175, 0.26], [-0.12, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.3;
  }, 0.008, 'zog_loin');

  // ---- hunched teal-robed torso with green chest & bone-tooth necklace ----
  ringLoft(Teal, [
    { z: 0.52, rx: 0.165, ry: 0.14, cy: 0.0 },
    { z: 0.62, rx: 0.185, ry: 0.15, cy: 0.005 },
    { z: 0.72, rx: 0.20, ry: 0.16, cy: 0.025 },
    { z: 0.81, rx: 0.185, ry: 0.15, cy: 0.05 },
    { z: 0.87, rx: 0.12, ry: 0.11, cy: 0.065 },
  ], 10, false, 'zog_torso');
  ringLoft(Ochre, [
    { z: 0.545, rx: 0.172, ry: 0.147 },
    { z: 0.578, rx: 0.176, ry: 0.15 },
  ], 10, false, 'zog_belt');
  ico(Bone, [0.036, 0.026, 0.03], [0, -0.16, 0.562], null, 1, 'zog_belt_skull');
  shape(Skin, [0.15, 0.04, 0.14], [0, -0.148, 0.675], [-0.2, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.8;
  }, 0.015, 'zog_chest_skin');
  limb(Ochre, 4, 0.011, 0.011, [-0.095, -0.105, 0.80], [0, -0.16, 0.705], 'zog_cord_l');
  limb(Ochre, 4, 0.011, 0.011, [0.095, -0.105, 0.80], [0, -0.16, 0.705], 'zog_cord_r');
  for (const tx of [-0.062, 0, 0.062]) {
    const by = -0.165 - (tx === 0 ? 0.012 : 0);
    limb(Bone, 4, 0.017, 0.002, [tx, by, 0.715 - Math.abs(tx) * 0.25], [tx * 0.9, by - 0.012, 0.655 - Math.abs(tx) * 0.3], 'zog_tooth');
  }

  // ---- ragged teal back cloak ----
  shape(Teal, [0.40, 0.05, 0.46], [0, 0.20, 0.55], [0.26, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.12;
  }, 0.012, 'zog_cloak');
  for (const sx of [-1, 1]) {
    cone(Teal, 4, 0.06, 0.0, 0.12, [sx * 0.11, 0.265, 0.30], [Math.PI, 0, 0], 'zog_cloak_tatter');
  }
  ico(Ochre, [0.06, 0.05, 0.07], [0.13, 0.215, 0.49], null, 1, 'zog_pouch');

  // ---- big hunched goblin head with huge ears, hooked nose, fangs ----
  ico(Skin, [0.128, 0.122, 0.118], [0, -0.075, 0.855], null, 2, 'zog_head');
  for (const sx of [-1, 1]) {
    limb(Skin, 4, 0.06, 0.004, [sx * 0.105, -0.06, 0.885], [sx * 0.275, -0.03, 0.975], 'zog_ear');
    ico(Bone, [0.02, 0.02, 0.014], [sx * 0.158, -0.078, 0.888], null, 1, 'zog_ear_ring');
  }
  shape(Skin, [0.15, 0.105, 0.07], [0, -0.105, 0.792], [0.1, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.85;
  }, 0.02, 'zog_jaw');
  limb(Skin, 5, 0.034, 0.012, [0, -0.178, 0.875], [0, -0.258, 0.845], 'zog_nose');
  for (const sx of [-1, 1]) {
    box(Wood, [0.058, 0.016, 0.016], [sx * 0.045, -0.186, 0.905], [0, -sx * 0.32, 0], 0, 'zog_brow');
    ico(Spirit, [0.022, 0.014, 0.016], [sx * 0.045, -0.19, 0.886], null, 1, 'zog_eye');
    // upper fangs + lower tusks
    limb(Bone, 4, 0.017, 0.002, [sx * 0.042, -0.19, 0.815], [sx * 0.046, -0.198, 0.772], 'zog_fang');
    limb(Bone, 4, 0.017, 0.002, [sx * 0.064, -0.168, 0.79], [sx * 0.07, -0.185, 0.832], 'zog_tusk');
  }
  box(Wood, [0.112, 0.022, 0.02], [0, -0.182, 0.81], [0.08, 0, 0], 0, 'zog_mouth');

  // bone skull-mask worn pushed up on the forehead
  shape(Bone, [0.172, 0.055, 0.095], [0, -0.148, 0.962], [0.18, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.72;
  }, 0.02, 'zog_mask');
  for (const sx of [-1, 1]) {
    box(Wood, [0.042, 0.016, 0.03], [sx * 0.042, -0.189, 0.965], [0.18, 0, 0], 0, 'zog_mask_socket');
    limb(Bone, 4, 0.013, 0.002, [sx * 0.034, -0.178, 0.922], [sx * 0.036, -0.186, 0.888], 'zog_mask_fang');
  }
  box(Wood, [0.026, 0.016, 0.028], [0, -0.193, 0.938], [0.18, Math.PI / 4, 0], 0, 'zog_mask_nose');

  // feather headdress (rust, teal, ochre quills fanning up and back)
  leafPlate(Rust, [0, 0.0, 0.955], [0, 0.085, 1.058], [1, 0, 0], 0.10, 0.014, 'zog_feather_c', 0.32);
  leafPlate(Teal, [-0.06, 0.015, 0.94], [-0.185, 0.10, 1.04], [0.9, 0, 0.43], 0.085, 0.012, 'zog_feather_l', 0.34);
  leafPlate(Teal, [0.06, 0.015, 0.94], [0.185, 0.10, 1.04], [0.9, 0, -0.43], 0.085, 0.012, 'zog_feather_r', 0.34);
  leafPlate(Ochre, [-0.095, 0.03, 0.91], [-0.245, 0.085, 0.985], [0.88, 0, 0.47], 0.075, 0.012, 'zog_feather_ll', 0.35);
  leafPlate(Ochre, [0.095, 0.03, 0.91], [0.245, 0.085, 0.985], [0.88, 0, -0.47], 0.075, 0.012, 'zog_feather_rr', 0.35);
  leafPlate(Rust, [0, 0.07, 0.94], [0, 0.21, 1.0], [1, 0, 0], 0.085, 0.012, 'zog_feather_back', 0.32);

  // ---- long thin arms with clawed hands ----
  // right arm (-X) grips the totem staff
  limb(Skin, 6, 0.055, 0.048, [-0.175, -0.02, 0.775], [-0.265, 0.01, 0.655], 'zog_uarm_r');
  limb(Skin, 6, 0.048, 0.04, [-0.265, 0.01, 0.655], [-0.272, -0.175, 0.70], 'zog_farm_r');
  limb(Ochre, 6, 0.048, 0.046, [-0.271, -0.13, 0.684], [-0.272, -0.165, 0.695], 'zog_wrist_r');
  ico(Skin, [0.046, 0.05, 0.048], [-0.272, -0.20, 0.705], null, 1, 'zog_hand_r');
  // left arm (+X) raised, clawed hand beckoning
  limb(Skin, 6, 0.055, 0.048, [0.175, -0.02, 0.775], [0.255, -0.06, 0.68], 'zog_uarm_l');
  limb(Skin, 6, 0.048, 0.04, [0.255, -0.06, 0.68], [0.235, -0.20, 0.755], 'zog_farm_l');
  limb(Ochre, 6, 0.046, 0.044, [0.24, -0.15, 0.735], [0.236, -0.185, 0.748], 'zog_wrist_l');
  ico(Skin, [0.046, 0.05, 0.046], [0.235, -0.215, 0.765], null, 1, 'zog_hand_l');
  const clawTips = [[0.185, -0.27, 0.805], [0.235, -0.288, 0.815], [0.285, -0.268, 0.805]];
  for (let i = 0; i < clawTips.length; i++) {
    limb(Skin, 4, 0.014, 0.004, [0.235 + (i - 1) * 0.028, -0.245, 0.772], clawTips[i], 'zog_claw');
  }

  // ---- gnarled totem staff with forked spirit flame + hanging charms ----
  limb(Wood, 6, 0.03, 0.026, [-0.29, -0.20, 0.0], [-0.28, -0.21, 0.45], 'zog_staff_a');
  limb(Wood, 6, 0.026, 0.022, [-0.28, -0.21, 0.45], [-0.27, -0.205, 0.86], 'zog_staff_b');
  limb(Wood, 5, 0.024, 0.010, [-0.27, -0.205, 0.855], [-0.345, -0.205, 0.955], 'zog_fork_l');
  limb(Wood, 5, 0.022, 0.010, [-0.27, -0.205, 0.855], [-0.20, -0.205, 0.945], 'zog_fork_r');
  limb(Wood, 4, 0.016, 0.004, [-0.30, -0.215, 0.90], [-0.335, -0.255, 0.885], 'zog_twig');
  limb(Bone, 6, 0.037, 0.035, [-0.282, -0.21, 0.52], [-0.281, -0.21, 0.555], 'zog_staff_band');
  limb(Bone, 6, 0.034, 0.032, [-0.273, -0.206, 0.795], [-0.272, -0.205, 0.83], 'zog_staff_band2');
  ico(Spirit, [0.046, 0.044, 0.06], [-0.272, -0.205, 0.955], null, 2, 'zog_flame_orb');
  limb(Spirit, 5, 0.032, 0.003, [-0.272, -0.205, 0.995], [-0.26, -0.198, 1.055], 'zog_flame_tip');
  limb(Rust, 4, 0.006, 0.006, [-0.335, -0.21, 0.955], [-0.335, -0.215, 0.90], 'zog_charm_cord');
  ico(Bone, [0.034, 0.03, 0.036], [-0.335, -0.218, 0.872], null, 1, 'zog_charm_skull');
  ico(Spirit, [0.014, 0.012, 0.014], [-0.335, -0.248, 0.878], null, 1, 'zog_charm_glow');
  leafPlate(Rust, [-0.222, -0.208, 0.93], [-0.205, -0.225, 0.83], [0, -1, 0], 0.05, 0.01, 'zog_charm_feather', 0.35);
}

// ===========================================================================
// 3. BRUG CHIEFTAIN — massive orc chieftain (boss scale 1.10..1.22): bare
//    muscular green torso, fur harness/pelt, horned iron helm, crimson war
//    paint, spiked iron pauldron, giant spiked wooden Big-Stick club.
// ===========================================================================

function buildBrug() {
  const Skin = makeMat('BrugSkin', '#6f9a3e', 0.62, 0.0);
  const Leather = makeMat('BrugLeather', '#5e3d24', 0.82, 0.0);
  const Fur = makeMat('BrugFur', '#6d5a45', 0.95, 0.0);
  const Iron = makeMat('BrugIron', '#687280', 0.40, 0.78);
  const Wood = makeMat('BrugWood', '#7a5630', 0.82, 0.0);
  const Bone = makeMat('BrugBone', '#e3d8b8', 0.58, 0.0);
  const Paint = makeMat('BrugPaint', '#c2302a', 0.66, 0.0);

  // ---- heavy armored boots + fur-cuffed greaves (grounded Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Leather, [0.185, 0.285, 0.13], [sx * 0.15, -0.04, 0.065], [0, 0, sx * 0.07], null, 0.028, 'brug_boot');
    shape(Iron, [0.165, 0.10, 0.095], [sx * 0.15, -0.145, 0.048], [0, 0, sx * 0.07], null, 0.02, 'brug_toecap');
    shape(Iron, [0.155, 0.165, 0.215], [sx * 0.15, -0.015, 0.235], null, (c) => {
      if (c.z > 0) c.x *= 1.08;
    }, 0.028, 'brug_greave');
    ico(Iron, [0.082, 0.072, 0.075], [sx * 0.15, -0.09, 0.36], null, 1, 'brug_knee');
    ico(Fur, [0.105, 0.11, 0.055], [sx * 0.15, -0.005, 0.415], null, 1, 'brug_kneefur');
    limb(Skin, 8, 0.108, 0.092, [sx * 0.145, 0.02, 0.63], [sx * 0.15, -0.01, 0.42], 'brug_thigh');
  }

  // ---- war-kilt, fur loincloth, iron belt with skull buckle ----
  ringLoft(Leather, [
    { z: 0.42, rx: 0.25, ry: 0.19 },
    { z: 0.53, rx: 0.248, ry: 0.188 },
    { z: 0.62, rx: 0.225, ry: 0.17 },
    { z: 0.67, rx: 0.215, ry: 0.16 },
  ], 10, false, 'brug_kilt');
  shape(Fur, [0.16, 0.045, 0.30], [0, -0.195, 0.47], [-0.08, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.12;
  }, 0.012, 'brug_loin');
  ringLoft(Iron, [
    { z: 0.625, rx: 0.235, ry: 0.178 },
    { z: 0.675, rx: 0.223, ry: 0.168 },
  ], 10, false, 'brug_belt');
  ico(Bone, [0.062, 0.05, 0.062], [0, -0.185, 0.66], null, 1, 'brug_skull_buckle');
  for (const sx of [-1, 1]) {
    ico(Leather, [0.018, 0.014, 0.02], [sx * 0.024, -0.228, 0.668], null, 1, 'brug_buckle_eye');
  }
  ico(Leather, [0.012, 0.012, 0.014], [0, -0.229, 0.645], null, 1, 'brug_buckle_nose');

  // ---- huge bare V-shaped green torso + pecs + abs ----
  ringLoft(Skin, [
    { z: 0.64, rx: 0.215, ry: 0.155 },
    { z: 0.72, rx: 0.25, ry: 0.175 },
    { z: 0.82, rx: 0.305, ry: 0.195 },
    { z: 0.90, rx: 0.335, ry: 0.20 },
    { z: 0.955, rx: 0.275, ry: 0.17 },
    { z: 0.995, rx: 0.16, ry: 0.125 },
  ], 10, false, 'brug_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.115, 0.065, 0.075], [sx * 0.115, -0.155, 0.89], null, 1, 'brug_pec');
    ico(Skin, [0.062, 0.035, 0.048], [sx * 0.062, -0.183, 0.745], null, 1, 'brug_ab1');
    ico(Skin, [0.058, 0.032, 0.045], [sx * 0.06, -0.168, 0.69], null, 1, 'brug_ab2');
  }
  // red war paint slashes across chest / ribs / abs
  box(Paint, [0.125, 0.022, 0.032], [0.115, -0.213, 0.905], [0, 0.42, 0.12], 0, 'brug_paint_chest1');
  box(Paint, [0.10, 0.022, 0.026], [0.085, -0.205, 0.862], [0, 0.42, 0.12], 0, 'brug_paint_chest2');
  box(Paint, [0.17, 0.02, 0.034], [-0.085, -0.198, 0.77], [0, -0.38, 0], 0, 'brug_paint_ribs');
  box(Paint, [0.03, 0.02, 0.115], [0.055, -0.198, 0.695], [0.05, 0.15, 0], 0, 'brug_paint_abs');

  // ---- crossed leather harness + iron studs + fur pelt over shoulders ----
  strut(Leather, [0.205, -0.20, 0.93], [-0.175, -0.165, 0.64], 0.08, 0.036, 0.01, 'brug_strap_front', [0, 0, 1]);
  strut(Leather, [0.19, 0.202, 0.93], [-0.16, 0.16, 0.64], 0.075, 0.034, 0.01, 'brug_strap_back', [0, 0, 1]);
  const studPts = [[0.108, -0.222, 0.857], [0.013, -0.207, 0.783], [-0.082, -0.191, 0.71]];
  for (const p of studPts) box(Iron, [0.034, 0.02, 0.034], p, null, 0, 'brug_strap_stud');
  ico(Fur, [0.30, 0.115, 0.095], [0, 0.14, 0.975], null, 1, 'brug_fur_back');
  for (const sx of [-1, 1]) {
    ico(Fur, [0.15, 0.145, 0.085], [sx * 0.275, 0.045, 0.97], null, 1, 'brug_fur_sh');
    ico(Fur, [0.095, 0.06, 0.07], [sx * 0.205, -0.135, 0.945], null, 1, 'brug_fur_front');
  }
  shape(Fur, [0.33, 0.05, 0.38], [0, 0.195, 0.80], [0.04, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.85;
  }, 0.015, 'brug_pelt');
  ico(Skin, [0.18, 0.08, 0.06], [0, 0.085, 0.995], null, 1, 'brug_trap');

  // ---- thick neck + orc head with tusks, red eyes, ears, cheek paint ----
  limb(Skin, 8, 0.108, 0.096, [0, 0.01, 0.985], [0, -0.03, 1.045], 'brug_neck');
  ico(Skin, [0.112, 0.11, 0.105], [0, -0.045, 1.085], null, 2, 'brug_head');
  shape(Skin, [0.172, 0.13, 0.085], [0, -0.10, 1.028], [0.10, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.82;
  }, 0.025, 'brug_jaw');
  box(Leather, [0.09, 0.022, 0.02], [0, -0.166, 1.032], null, 0, 'brug_mouth');
  ico(Skin, [0.038, 0.038, 0.03], [0, -0.158, 1.082], null, 1, 'brug_nose');
  for (const sx of [-1, 1]) {
    limb(Bone, 5, 0.032, 0.006, [sx * 0.075, -0.142, 1.012], [sx * 0.092, -0.182, 1.115], 'brug_tusk');
    ico(Paint, [0.018, 0.013, 0.013], [sx * 0.048, -0.152, 1.115], null, 1, 'brug_eye');
    box(Leather, [0.072, 0.024, 0.028], [sx * 0.052, -0.145, 1.142], [0, -sx * 0.28, 0], 0, 'brug_brow');
    limb(Skin, 4, 0.038, 0.005, [sx * 0.105, -0.03, 1.10], [sx * 0.185, -0.01, 1.145], 'brug_ear');
  }
  box(Paint, [0.02, 0.022, 0.06], [-0.088, -0.112, 1.078], [0, 0.1, 0.22], 0, 'brug_cheekpaint1');
  box(Paint, [0.016, 0.022, 0.05], [-0.06, -0.14, 1.07], [0, 0.1, 0.1], 0, 'brug_cheekpaint2');

  // ---- horned iron helm ----
  ico(Iron, [0.132, 0.134, 0.09], [0, -0.022, 1.118], null, 2, 'brug_helm');
  ringLoft(Iron, [
    { z: 1.102, rx: 0.137, ry: 0.137, cx: 0, cy: -0.02 },
    { z: 1.132, rx: 0.134, ry: 0.134, cx: 0, cy: -0.02 },
  ], 10, false, 'brug_helmband');
  box(Iron, [0.03, 0.032, 0.10], [0, -0.152, 1.13], [0.12, 0, 0], 0, 'brug_noseguard');
  for (const sx of [-1, 1]) {
    limb(Bone, 5, 0.046, 0.032, [sx * 0.10, -0.025, 1.14], [sx * 0.18, -0.035, 1.165], 'brug_horn_a');
    limb(Bone, 5, 0.032, 0.005, [sx * 0.18, -0.035, 1.165], [sx * 0.215, -0.045, 1.205], 'brug_horn_b');
  }

  // ---- arms: both hands gripping the Big-Stick ----
  const shR = [-0.285, -0.01, 0.885], elR = [-0.31, -0.09, 0.775], handR = [-0.278, -0.208, 0.72];
  limb(Skin, 8, 0.105, 0.092, shR, elR, 'brug_uarm_r');
  ico(Skin, [0.095, 0.093, 0.088], [-0.30, -0.05, 0.83], null, 1, 'brug_bicep_r');
  limb(Skin, 8, 0.088, 0.072, elR, handR, 'brug_farm_r');
  limb(Leather, 8, 0.084, 0.078, lerp3(elR, handR, 0.45), lerp3(elR, handR, 0.98), 'brug_bracer_r');
  box(Iron, [0.04, 0.03, 0.04], [-0.312, -0.172, 0.752], [0.5, 0, 0.2], 0, 'brug_bracer_stud_r');
  ico(Skin, [0.072, 0.075, 0.07], handR, null, 1, 'brug_hand_r');
  shape(Leather, [0.16, 0.22, 0.085], [-0.30, 0.0, 0.94], [0, -0.36, 0], (c) => {
    if (c.z < 0) { c.x *= 0.88; c.y *= 0.9; }
  }, 0.022, 'brug_rsh_guard');

  const shL = [0.285, -0.01, 0.885], elL = [0.305, -0.085, 0.765], handL = [0.265, -0.205, 0.69];
  limb(Skin, 8, 0.105, 0.092, shL, elL, 'brug_uarm_l');
  ico(Skin, [0.095, 0.09, 0.086], [0.30, -0.05, 0.825], null, 1, 'brug_bicep_l');
  limb(Skin, 8, 0.088, 0.072, elL, handL, 'brug_farm_l');
  limb(Leather, 8, 0.084, 0.078, lerp3(elL, handL, 0.45), lerp3(elL, handL, 0.98), 'brug_bracer_l');
  box(Iron, [0.04, 0.03, 0.04], [0.318, -0.172, 0.72], [0.4, 0, -0.2], 0, 'brug_bracer_stud_l');
  ico(Skin, [0.076, 0.078, 0.072], handL, null, 1, 'brug_hand_l');

  // ---- huge spiked iron pauldron on left shoulder (+X) ----
  shape(Iron, [0.195, 0.26, 0.10], [0.285, 0.0, 0.97], [0, 0.34, 0], (c) => {
    if (c.z < 0) { c.x *= 0.88; c.y *= 0.9; }
  }, 0.028, 'brug_pauldron1');
  shape(Iron, [0.165, 0.235, 0.08], [0.315, 0.0, 0.895], [0, 0.48, 0], (c) => {
    if (c.z < 0) { c.x *= 0.88; c.y *= 0.9; }
  }, 0.024, 'brug_pauldron2');
  for (const dy of [-0.085, 0.0, 0.085]) {
    limb(Bone, 4, 0.032, 0.003, [0.325, dy, 1.012], [0.372, dy, 1.085], 'brug_pauldron_spike');
  }
  box(Iron, [0.03, 0.03, 0.03], [0.375, -0.07, 0.94], [0, 0.34, 0], 0, 'brug_rivet');

  // ---- BIG-STICK: giant spiked wooden club planted beside him ----
  const cx = -0.278, cy = -0.205;
  limb(Wood, 8, 0.045, 0.062, [-0.322, -0.18, 0.02], [cx - 0.004, -0.203, 0.93], 'brug_club_shaft');
  limb(Leather, 8, 0.064, 0.068, [-0.294, -0.201, 0.62], [-0.286, -0.207, 0.80], 'brug_club_grip');
  limb(Iron, 8, 0.05, 0.058, [-0.324, -0.178, 0.015], [-0.318, -0.184, 0.10], 'brug_club_butt');
  ringLoft(Wood, [
    { z: 0.90, rx: 0.07, ry: 0.07, cx: cx, cy: cy },
    { z: 0.98, rx: 0.105, ry: 0.105, cx: cx, cy: cy },
    { z: 1.06, rx: 0.128, ry: 0.128, cx: cx, cy: cy },
    { z: 1.13, rx: 0.125, ry: 0.125, cx: cx, cy: cy },
    { z: 1.175, rx: 0.085, ry: 0.085, cx: cx, cy: cy },
    { z: 1.192, rx: 0.035, ry: 0.035, cx: cx, cy: cy },
  ], 8, false, 'brug_club_head');
  limb(Iron, 8, 0.082, 0.09, [cx, cy, 0.905], [cx, cy, 0.955], 'brug_club_band1');
  limb(Iron, 8, 0.134, 0.133, [cx, cy, 1.10], [cx, cy, 1.145], 'brug_club_band2');
  limb(Iron, 8, 0.062, 0.03, [cx, cy, 1.165], [cx, cy, 1.198], 'brug_club_cap');
  // bone spikes protruding from the club head (front, back, inner, outer)
  limb(Bone, 4, 0.034, 0.004, [cx, -0.325, 1.095], [cx, -0.402, 1.122], 'brug_club_spike');
  limb(Bone, 4, 0.032, 0.004, [cx, -0.313, 1.03], [cx, -0.388, 1.043], 'brug_club_spike');
  limb(Bone, 4, 0.032, 0.004, [cx, -0.086, 1.09], [cx, -0.014, 1.115], 'brug_club_spike');
  limb(Bone, 4, 0.032, 0.004, [cx + 0.122, cy, 1.085], [cx + 0.20, cy, 1.118], 'brug_club_spike');
  limb(Bone, 4, 0.032, 0.004, [-0.355, -0.27, 1.09], [-0.405, -0.315, 1.13], 'brug_club_spike');
  limb(Bone, 4, 0.034, 0.004, [-0.35, cy, 1.155], [-0.405, cy, 1.205], 'brug_club_spike');
}

// ===========================================================================
// 4. VEXIS — armored crimson wyvern rider on a dark teal/green wyvern with
//    cream wings spread, horned silver rider helm, heavy silver lance.
//    (flier: hover zmin 0.08..0.14, height 1.10..1.22)
// ===========================================================================

function buildVexis() {
  const Teal = makeMat('VexTeal', '#215e58', 0.58, 0.05);
  const Green = makeMat('VexGreen', '#3c8f66', 0.64, 0.05);
  const Cream = makeMat('VexCream', '#decfa4', 0.58, 0.0);
  const Crimson = makeMat('VexCrimson', '#b82c3c', 0.58, 0.05);
  const Steel = makeMat('VexSteel', '#7c8794', 0.36, 0.80);
  const Silver = makeMat('VexSilver', '#e2e7ef', 0.24, 0.90);
  const Leather = makeMat('VexLeather', '#4c3324', 0.84, 0.0);

  // ---- wyvern body ----
  ico(Teal, [0.14, 0.25, 0.14], [0, 0.01, 0.645], null, 2, 'vex_barrel');
  shape(Teal, [0.215, 0.145, 0.215], [0, -0.17, 0.64], null, (c) => {
    if (c.z < 0) { c.x *= 0.86; c.y *= 0.9; }
  }, 0.04, 'vex_chest');
  shape(Teal, [0.225, 0.19, 0.20], [0, 0.17, 0.63], null, (c) => {
    if (c.z > 0) { c.x *= 0.88; c.y *= 0.9; }
  }, 0.04, 'vex_hips');
  shape(Cream, [0.185, 0.19, 0.05], [0, -0.095, 0.522], [0.10, 0, 0], null, 0, 'vex_belly1');
  shape(Cream, [0.19, 0.19, 0.05], [0, 0.075, 0.515], [0, 0, 0], null, 0, 'vex_belly2');

  // ---- neck + head with horns, teeth, red eyes, green crest ----
  limb(Teal, 8, 0.125, 0.105, [0, -0.14, 0.675], [0, -0.22, 0.735], 'vex_neck1');
  limb(Green, 8, 0.105, 0.086, [0, -0.22, 0.735], [0, -0.28, 0.78], 'vex_neck2');
  shape(Green, [0.14, 0.20, 0.115], [0, -0.29, 0.812], [0.20, 0, 0], (c) => {
    if (c.y < 0) { c.x *= 0.72; c.z *= 0.80; }
  }, 0.03, 'vex_head');
  shape(Green, [0.11, 0.165, 0.05], [0, -0.29, 0.748], [0.40, 0, 0], (c) => {
    if (c.y < 0) c.x *= 0.72;
  }, 0.016, 'vex_jaw');
  shape(Leather, [0.09, 0.125, 0.038], [0, -0.285, 0.768], [0.30, 0, 0], null, 0.01, 'vex_mouth');
  for (const sx of [-1, 1]) {
    limb(Cream, 4, 0.017, 0.003, [sx * 0.052, -0.355, 0.778], [sx * 0.05, -0.36, 0.745], 'vex_tooth_u');
    limb(Cream, 5, 0.038, 0.026, [sx * 0.058, -0.265, 0.862], [sx * 0.088, -0.165, 0.932], 'vex_horn_a');
    limb(Cream, 5, 0.026, 0.004, [sx * 0.088, -0.165, 0.932], [sx * 0.098, -0.09, 0.962], 'vex_horn_b');
    limb(Cream, 4, 0.022, 0.003, [sx * 0.075, -0.25, 0.782], [sx * 0.13, -0.205, 0.758], 'vex_cheekhorn');
    ico(Crimson, [0.021, 0.015, 0.018], [sx * 0.066, -0.325, 0.84], null, 1, 'vex_eye');
    box(Teal, [0.05, 0.032, 0.02], [sx * 0.055, -0.32, 0.859], [0, 0, -sx * 0.22], 0, 'vex_brow');
  }
  limb(Cream, 4, 0.026, 0.004, [0, -0.37, 0.828], [0, -0.405, 0.86], 'vex_nosehorn');
  leafPlate(Green, [0, -0.265, 0.878], [0, -0.10, 0.972], [1, 0, 0], 0.11, 0.03, 'vex_head_crest', 0.35);
  limb(Cream, 4, 0.026, 0.003, [0, -0.22, 0.82], [0, -0.175, 0.89], 'vex_neck_spike');
  limb(Cream, 4, 0.022, 0.003, [0, 0.1, 0.76], [0, 0.14, 0.825], 'vex_back_spike');

  // ---- spread bat wings: dark teal arms/fingers + cream fan membranes ----
  for (const sx of [-1, 1]) {
    const R = [sx * 0.11, 0.03, 0.78];
    const E = [sx * 0.24, 0.02, 0.97];
    const W = [sx * 0.357, 0.05, 1.14];
    const F1 = [sx * 0.405, 0.13, 1.03];
    const F2 = [sx * 0.31, 0.20, 0.86];
    const F3 = [sx * 0.19, 0.17, 0.70];
    const Hp = [sx * 0.11, 0.14, 0.68];
    limb(Teal, 5, 0.048, 0.036, R, E, 'vex_warm1');
    limb(Teal, 5, 0.036, 0.025, E, W, 'vex_warm2');
    limb(Cream, 4, 0.024, 0.003, W, [sx * 0.372, -0.015, 1.195], 'vex_wclaw');
    limb(Teal, 4, 0.022, 0.008, W, F1, 'vex_wfinger1');
    limb(Teal, 4, 0.02, 0.008, W, F2, 'vex_wfinger2');
    limb(Teal, 4, 0.018, 0.007, W, F3, 'vex_wfinger3');
    plate(Cream, [W, F1, F2], [0, 0.026, 0], 0, 'vex_membrane_a');
    plate(Cream, [W, F2, F3], [0, 0.026, 0], 0, 'vex_membrane_b');
    plate(Cream, [E, W, F3, Hp], [0, 0.026, 0], 0, 'vex_membrane_c');
    plate(Cream, [R, E, Hp], [0, 0.026, 0], 0, 'vex_membrane_d');
  }

  // ---- long curling tail with cream blade fin + spines ----
  limb(Teal, 6, 0.10, 0.078, [0, 0.23, 0.625], [0.02, 0.325, 0.545], 'vex_tail1');
  limb(Teal, 6, 0.078, 0.055, [0.02, 0.325, 0.545], [0.075, 0.355, 0.45], 'vex_tail2');
  limb(Teal, 6, 0.055, 0.034, [0.075, 0.355, 0.45], [0.15, 0.32, 0.375], 'vex_tail3');
  limb(Green, 6, 0.034, 0.014, [0.15, 0.32, 0.375], [0.215, 0.24, 0.36], 'vex_tail4');
  leafPlate(Cream, [0.185, 0.27, 0.365], [0.30, 0.17, 0.40], [0.3, 0.6, 0.7], 0.08, 0.016, 'vex_tail_fin', 0.35);
  limb(Cream, 4, 0.024, 0.003, [0, 0.265, 0.67], [0, 0.295, 0.745], 'vex_tail_spike');
  limb(Cream, 4, 0.022, 0.003, [0.03, 0.345, 0.60], [0.05, 0.39, 0.655], 'vex_tail_spike');

  // ---- hind legs tucked with cream talons (hover zmin ~0.11) ----
  for (const sx of [-1, 1]) {
    limb(Teal, 8, 0.105, 0.085, [sx * 0.09, 0.135, 0.56], [sx * 0.14, 0.02, 0.44], 'vex_thigh');
    limb(Green, 6, 0.072, 0.06, [sx * 0.14, 0.02, 0.44], [sx * 0.135, 0.065, 0.255], 'vex_shin');
    shape(Teal, [0.085, 0.115, 0.065], [sx * 0.135, 0.035, 0.205], [0.2, 0, 0], null, 0, 'vex_foot');
    for (const dx of [-0.028, 0, 0.028]) {
      limb(Cream, 4, 0.022, 0.004, [sx * 0.135 + dx, 0.01, 0.195], [sx * 0.135 + dx * 1.8, -0.055, 0.118], 'vex_talon');
    }
    limb(Cream, 4, 0.02, 0.004, [sx * 0.135, 0.075, 0.185], [sx * 0.135, 0.13, 0.125], 'vex_talon');
  }

  // ---- front clawed legs reaching forward-down ----
  for (const sx of [-1, 1]) {
    limb(Teal, 7, 0.075, 0.06, [sx * 0.095, -0.17, 0.585], [sx * 0.15, -0.15, 0.46], 'vex_farm1');
    limb(Green, 6, 0.058, 0.052, [sx * 0.15, -0.15, 0.46], [sx * 0.145, -0.275, 0.39], 'vex_farm2');
    for (const dx of [-0.022, 0.022]) {
      limb(Cream, 4, 0.019, 0.003, [sx * 0.145 + dx, -0.30, 0.38], [sx * 0.145 + dx * 1.5, -0.33, 0.31], 'vex_ftalon');
    }
  }

  // ---- saddle, blanket, stirrups ----
  shape(Leather, [0.215, 0.245, 0.055], [0, 0.02, 0.795], null, null, 0.015, 'vex_saddle');
  shape(Crimson, [0.25, 0.23, 0.03], [0, 0.03, 0.772], null, null, 0, 'vex_saddlecloth');
  for (const sx of [-1, 1]) {
    shape(Crimson, [0.03, 0.17, 0.19], [sx * 0.132, 0.04, 0.69], [0, sx * 0.10, 0], (c) => {
      if (c.z < 0) c.y *= 0.88;
    }, 0, 'vex_saddle_drape');
    limb(Leather, 5, 0.016, 0.016, [sx * 0.145, 0.02, 0.78], [sx * 0.195, -0.02, 0.635], 'vex_stirrup');
  }

  // ---- rider: crimson/steel armor, horned silver helm, crimson plume ----
  shape(Steel, [0.215, 0.175, 0.115], [0, 0.02, 0.865], null, null, 0.026, 'vex_rider_pelvis');
  for (const sx of [-1, 1]) {
    limb(Steel, 8, 0.072, 0.066, [sx * 0.085, 0.02, 0.87], [sx * 0.175, -0.02, 0.785], 'vex_rthigh');
    limb(Steel, 6, 0.062, 0.056, [sx * 0.175, -0.02, 0.785], [sx * 0.195, 0.0, 0.635], 'vex_rshin');
    shape(Steel, [0.078, 0.135, 0.075], [sx * 0.195, -0.025, 0.60], null, null, 0.018, 'vex_rboot');
  }
  shape(Crimson, [0.245, 0.19, 0.265], [0, -0.005, 0.975], null, (c) => {
    if (c.z < 0) { c.x *= 0.82; c.y *= 0.88; }
  }, 0.032, 'vex_breastplate');
  shape(Steel, [0.15, 0.035, 0.12], [0, -0.108, 0.995], null, (c) => {
    if (c.z < 0) c.x *= 0.72;
  }, 0, 'vex_chestplate');
  box(Leather, [0.225, 0.185, 0.05], [0, 0.0, 0.862], null, 0, 'vex_belt');
  box(Silver, [0.055, 0.022, 0.05], [0, -0.10, 0.862], null, 0, 'vex_buckle');
  shape(Crimson, [0.085, 0.025, 0.20], [0, -0.118, 0.80], [-0.14, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.15;
  }, 0, 'vex_tabard');
  for (const sx of [-1, 1]) {
    shape(Crimson, [0.145, 0.175, 0.10], [sx * 0.175, 0.0, 1.065], [0, sx * 0.30, 0], (c) => {
      if (c.z < 0) { c.x *= 0.86; c.y *= 0.88; }
    }, 0.026, 'vex_pauldron');
    shape(Silver, [0.155, 0.185, 0.024], [sx * 0.19, 0.0, 1.017], [0, sx * 0.30, 0], null, 0, 'vex_pauldron_rim');
    limb(Silver, 4, 0.022, 0.003, [sx * 0.19, 0.0, 1.085], [sx * 0.235, 0.0, 1.135], 'vex_pspike');
  }
  limb(Steel, 8, 0.07, 0.062, [0, 0.0, 1.085], [0, -0.005, 1.125], 'vex_gorget');

  // arms: right grips lance, left holds reins
  const shR = [-0.175, 0.0, 1.045], elR = [-0.245, -0.07, 0.955], handR = [-0.205, -0.205, 1.005];
  limb(Steel, 6, 0.058, 0.052, shR, elR, 'vex_uarm_r');
  limb(Steel, 6, 0.05, 0.045, elR, handR, 'vex_farm_r');
  limb(Silver, 6, 0.053, 0.053, lerp3(elR, handR, 0.55), lerp3(elR, handR, 0.72), 'vex_cuff_r');
  ico(Steel, [0.05, 0.055, 0.05], [-0.20, -0.212, 1.006], null, 1, 'vex_hand_r');
  const shL = [0.175, 0.0, 1.045], elL = [0.225, -0.06, 0.95], handL = [0.12, -0.195, 0.925];
  limb(Steel, 6, 0.058, 0.052, shL, elL, 'vex_uarm_l');
  limb(Steel, 6, 0.05, 0.045, elL, handL, 'vex_farm_l');
  limb(Silver, 6, 0.053, 0.053, lerp3(elL, handL, 0.55), lerp3(elL, handL, 0.72), 'vex_cuff_l');
  ico(Steel, [0.048, 0.05, 0.048], [0.115, -0.205, 0.922], null, 1, 'vex_hand_l');
  limb(Leather, 4, 0.011, 0.011, [0.115, -0.212, 0.92], [0.05, -0.30, 0.855], 'vex_rein');

  // horned silver helm + crimson plume
  ico(Steel, [0.096, 0.10, 0.096], [0, -0.012, 1.10], null, 2, 'vex_helm');
  box(Leather, [0.13, 0.03, 0.024], [0, -0.10, 1.103], null, 0, 'vex_visor');
  box(Silver, [0.024, 0.026, 0.085], [0, -0.102, 1.10], null, 0, 'vex_visor_bar');
  box(Steel, [0.032, 0.16, 0.038], [0, 0.0, 1.185], null, 0, 'vex_crest');
  for (const sx of [-1, 1]) {
    limb(Silver, 5, 0.03, 0.02, [sx * 0.082, -0.02, 1.152], [sx * 0.152, -0.03, 1.18], 'vex_riderhorn_a');
    limb(Silver, 5, 0.02, 0.004, [sx * 0.152, -0.03, 1.18], [sx * 0.176, -0.03, 1.204], 'vex_riderhorn_b');
  }
  leafPlate(Crimson, [0, 0.02, 1.178], [0, 0.17, 1.12], [1, 0, 0], 0.10, 0.045, 'vex_plume1', 0.3);
  leafPlate(Crimson, [0, 0.03, 1.16], [0, 0.225, 1.03], [1, 0, 0], 0.08, 0.035, 'vex_plume2', 0.3);

  // heavy silver-tipped lance angled forward
  const lB = [-0.285, 0.09, 0.885];
  const lS = [-0.17, -0.325, 1.055];
  const lT = [-0.148, -0.405, 1.108];
  limb(Steel, 6, 0.024, 0.022, lB, lS, 'vex_lance_shaft');
  limb(Leather, 6, 0.03, 0.03, [-0.216, -0.16, 0.987], [-0.195, -0.235, 1.018], 'vex_lance_grip');
  limb(Silver, 4, 0.058, 0.003, lS, lT, 'vex_lance_head');
  const gA = [-0.197, -0.235, 1.018], gB = [-0.19, -0.262, 1.029];
  limb(Silver, 6, 0.04, 0.04, gA, gB, 'vex_lance_guard');
  const lButtCap = [-0.30, 0.115, 0.873];
  limb(Silver, 6, 0.03, 0.024, lButtCap, lB, 'vex_lance_butt');
  leafPlate(Crimson, [-0.195, -0.245, 1.022], [-0.215, -0.315, 0.925], [1, 0.2, 0.4], 0.06, 0.01, 'vex_pennon', 0.32);
}

// ===========================================================================
// 5. CRAG — scarred human brute berserker: tan skin, shaved head with dark
//    topknot/ponytail, fur mantle on one shoulder, leather harness/kilt,
//    red war paint, huge two-handed notched greataxe. (infantry 0.92..1.08)
// ===========================================================================

function buildCrag() {
  const Skin = makeMat('CragSkin', '#ad744c', 0.62, 0.0);
  const Hair = makeMat('CragHair', '#2b1e18', 0.72, 0.0);
  const Leather = makeMat('CragLeather', '#6b4526', 0.82, 0.0);
  const Fur = makeMat('CragFur', '#5d5044', 0.95, 0.0);
  const Steel = makeMat('CragSteel', '#d2d9e2', 0.34, 0.35);
  const Iron = makeMat('CragIron', '#4a505b', 0.46, 0.55);
  const Paint = makeMat('CragPaint', '#c02f27', 0.65, 0.0);

  // ---- heavy boots with iron toe caps (grounded Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Leather, [0.145, 0.235, 0.12], [sx * 0.115, -0.035, 0.06], [0, 0, sx * 0.07], null, 0.025, 'crag_boot');
    shape(Iron, [0.125, 0.085, 0.075], [sx * 0.115, -0.135, 0.04], [0, 0, sx * 0.07], null, 0.015, 'crag_toecap');
    shape(Leather, [0.165, 0.20, 0.07], [sx * 0.115, -0.005, 0.155], null, null, 0.018, 'crag_cuff');
    limb(Leather, 7, 0.075, 0.068, [sx * 0.118, -0.01, 0.23], [sx * 0.115, -0.01, 0.14], 'crag_shin');
    limb(Leather, 8, 0.095, 0.08, [sx * 0.10, 0.015, 0.50], [sx * 0.12, -0.01, 0.28], 'crag_thigh');
    ico(Iron, [0.058, 0.045, 0.055], [sx * 0.12, -0.078, 0.285], null, 1, 'crag_knee');
  }

  // ---- hips, iron-buckled belt, kilt strips, red hip sash ----
  shape(Leather, [0.30, 0.215, 0.14], [0, 0.005, 0.52], null, (c) => {
    if (c.z < 0) c.x *= 1.06;
  }, 0.028, 'crag_hips');
  box(Leather, [0.325, 0.235, 0.06], [0, 0.002, 0.575], null, 0.015, 'crag_belt');
  box(Iron, [0.075, 0.028, 0.065], [0, -0.118, 0.575], null, 0.008, 'crag_buckle');
  for (const sx of [-1, 1]) {
    box(Iron, [0.03, 0.02, 0.03], [sx * 0.11, -0.112, 0.575], null, 0, 'crag_belt_stud');
  }
  shape(Hair, [0.125, 0.03, 0.27], [0, -0.135, 0.36], [-0.10, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.18;
  }, 0.008, 'crag_kilt_c');
  for (const sx of [-1, 1]) {
    shape(Leather, [0.10, 0.032, 0.23], [sx * 0.125, -0.108, 0.40], [-0.08, 0, -sx * 0.35], (c) => {
      if (c.z < 0) c.x *= 1.12;
    }, 0.008, 'crag_kilt_s');
  }
  shape(Paint, [0.085, 0.028, 0.24], [0.165, -0.085, 0.405], [-0.08, 0, -0.5], (c) => {
    if (c.z < 0) c.x *= 1.1;
  }, 0.008, 'crag_sash');

  // ---- muscular torso, pecs, abs, red war paint ----
  ringLoft(Skin, [
    { z: 0.55, rx: 0.18, ry: 0.13 },
    { z: 0.64, rx: 0.20, ry: 0.14 },
    { z: 0.75, rx: 0.225, ry: 0.15 },
    { z: 0.82, rx: 0.238, ry: 0.152 },
    { z: 0.875, rx: 0.185, ry: 0.122 },
    { z: 0.90, rx: 0.098, ry: 0.088 },
  ], 10, false, 'crag_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.095, 0.055, 0.062], [sx * 0.09, -0.118, 0.80], null, 1, 'crag_pec');
    ico(Skin, [0.052, 0.03, 0.045], [sx * 0.045, -0.132, 0.70], null, 1, 'crag_ab1');
    ico(Skin, [0.05, 0.028, 0.042], [sx * 0.044, -0.122, 0.645], null, 1, 'crag_ab2');
  }
  box(Paint, [0.03, 0.016, 0.20], [0.068, -0.152, 0.775], [0, -0.5, 0.12], 0, 'crag_paint1');
  box(Paint, [0.028, 0.016, 0.14], [-0.10, -0.146, 0.735], [0, 0.55, 0.0], 0, 'crag_paint2');
  box(Paint, [0.14, 0.016, 0.028], [-0.02, -0.146, 0.69], [0, -0.15, 0.25], 0, 'crag_paint3');

  // ---- diagonal chest harness + studs + fur mantle over left shoulder ----
  strut(Leather, [0.185, -0.135, 0.875], [-0.16, -0.132, 0.59], 0.07, 0.034, 0.01, 'crag_strap', [0, 0, 1]);
  box(Iron, [0.03, 0.02, 0.03], [0.064, -0.15, 0.775], null, 0, 'crag_strap_stud');
  box(Iron, [0.03, 0.02, 0.03], [-0.039, -0.148, 0.69], null, 0, 'crag_strap_stud');
  ico(Fur, [0.175, 0.155, 0.085], [0.205, 0.025, 0.885], null, 1, 'crag_fur_lsh');
  ico(Fur, [0.085, 0.065, 0.07], [0.165, -0.095, 0.858], null, 1, 'crag_fur_lfront');
  ico(Fur, [0.235, 0.095, 0.085], [0.02, 0.115, 0.885], null, 1, 'crag_fur_back');
  ico(Fur, [0.115, 0.09, 0.075], [-0.17, 0.085, 0.875], null, 1, 'crag_fur_rback');
  ico(Fur, [0.075, 0.08, 0.065], [0.27, 0.0, 0.945], null, 1, 'crag_fur_tuft');
  ico(Fur, [0.075, 0.065, 0.06], [0.09, 0.155, 0.85], null, 1, 'crag_fur_tuft2');
  shape(Fur, [0.16, 0.04, 0.24], [0.15, 0.165, 0.745], [0.10, 0, -0.1], (c) => {
    if (c.z < 0) c.x *= 0.85;
  }, 0.012, 'crag_fur_tail');

  // ---- thick neck, human head, square jaw, dark beard, topknot + ponytail ----
  limb(Skin, 8, 0.072, 0.065, [0, 0.0, 0.875], [0, -0.012, 0.93], 'crag_neck');
  ico(Skin, [0.108, 0.105, 0.108], [0, -0.025, 0.95], null, 2, 'crag_head');
  shape(Skin, [0.142, 0.115, 0.075], [0, -0.06, 0.888], [0.08, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.84;
  }, 0.022, 'crag_jaw');
  shape(Skin, [0.04, 0.052, 0.056], [0, -0.125, 0.953], null, null, 0.01, 'crag_nose');
  shape(Hair, [0.112, 0.058, 0.06], [0, -0.104, 0.862], [0.15, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.75;
  }, 0.015, 'crag_beard');
  box(Hair, [0.064, 0.014, 0.013], [0, -0.118, 0.898], null, 0, 'crag_mouth');
  for (const sx of [-1, 1]) {
    box(Hair, [0.066, 0.02, 0.02], [sx * 0.046, -0.112, 0.994], [0, -sx * 0.26, 0], 0, 'crag_brow');
    ico(Fur, [0.024, 0.014, 0.015], [sx * 0.046, -0.108, 0.972], null, 1, 'crag_eye');
    ico(Hair, [0.01, 0.01, 0.011], [sx * 0.044, -0.122, 0.972], null, 1, 'crag_pupil');
  }
  // red war paint bars on left cheek
  box(Paint, [0.02, 0.016, 0.066], [0.064, -0.112, 0.955], [0, 0.15, 0.45], 0, 'crag_facepaint1');
  box(Paint, [0.016, 0.016, 0.052], [0.09, -0.086, 0.948], [0, 0.15, 0.6], 0, 'crag_facepaint2');
  // dark topknot with red tie and swept-back ponytail
  ico(Hair, [0.062, 0.062, 0.03], [0, 0.016, 1.036], null, 1, 'crag_hair_cap');
  ico(Paint, [0.04, 0.04, 0.014], [0, 0.016, 1.046], null, 1, 'crag_knot_tie');
  ico(Hair, [0.042, 0.042, 0.026], [0, 0.012, 1.052], null, 1, 'crag_knot');
  limb(Hair, 6, 0.032, 0.024, [0, 0.035, 1.035], [0, 0.13, 1.015], 'crag_pony1');
  limb(Hair, 5, 0.024, 0.008, [0, 0.13, 1.015], [0.018, 0.195, 0.92], 'crag_pony2');

  // ---- great axe haft geometry (diagonal, two hands) ----
  const hB = [0.22, -0.17, 0.03];
  const hT = [-0.23, -0.21, 1.0];
  const hd = [hT[0] - hB[0], hT[1] - hB[1], hT[2] - hB[2]];
  const hlen = Math.hypot(hd[0], hd[1], hd[2]);
  const u = [hd[0] / hlen, hd[1] / hlen, hd[2] / hlen];
  const pos = (t) => [hB[0] + hd[0] * t, hB[1] + hd[1] * t, hB[2] + hd[2] * t];
  const handR = pos(0.71);
  const handL = pos(0.47);
  const hY = -0.222;

  // ---- arms gripping the haft ----
  // right arm (-X, upper grip)
  const shR = [-0.215, 0.0, 0.80], elR = [-0.31, -0.10, 0.70];
  ico(Skin, [0.092, 0.09, 0.088], [-0.235, 0.0, 0.805], null, 1, 'crag_deltoid_r');
  limb(Skin, 8, 0.085, 0.072, shR, elR, 'crag_uarm_r');
  ico(Skin, [0.078, 0.078, 0.075], [-0.268, -0.052, 0.758], null, 1, 'crag_bicep_r');
  limb(Skin, 8, 0.07, 0.056, elR, [handR[0], handR[1] - 0.008, handR[2]], 'crag_farm_r');
  limb(Leather, 7, 0.068, 0.06, lerp3(elR, handR, 0.5), lerp3(elR, handR, 0.95), 'crag_bracer_r');
  box(Iron, [0.035, 0.035, 0.03], lerp3(elR, handR, 0.66), null, 0, 'crag_bracer_stud');
  ico(Skin, [0.058, 0.06, 0.056], [handR[0], handR[1] - 0.008, handR[2]], null, 1, 'crag_hand_r');
  // painted red band around right bicep
  limb(Paint, 8, 0.084, 0.081, lerp3(shR, elR, 0.42), lerp3(shR, elR, 0.60), 'crag_armband_r');

  // left arm (+X, lower grip)
  const shL = [0.215, 0.0, 0.80], elL = [0.185, -0.125, 0.625];
  limb(Skin, 8, 0.085, 0.072, shL, elL, 'crag_uarm_l');
  ico(Skin, [0.078, 0.078, 0.075], [0.21, -0.055, 0.716], null, 1, 'crag_bicep_l');
  limb(Skin, 8, 0.07, 0.056, elL, [handL[0], handL[1] - 0.006, handL[2]], 'crag_farm_l');
  limb(Leather, 7, 0.068, 0.06, lerp3(elL, handL, 0.5), lerp3(elL, handL, 0.95), 'crag_bracer_l');
  box(Iron, [0.035, 0.035, 0.03], lerp3(elL, handL, 0.66), null, 0, 'crag_bracer_stud');
  ico(Skin, [0.058, 0.06, 0.056], [handL[0], handL[1] - 0.006, handL[2]], null, 1, 'crag_hand_l');

  // ---- greataxe haft, bands, top spike ----
  limb(Leather, 7, 0.024, 0.024, hB, hT, 'crag_haft');
  limb(Iron, 7, 0.031, 0.031, hB, pos(0.055), 'crag_buttcap');
  limb(Iron, 7, 0.03, 0.03, pos(0.40), pos(0.43), 'crag_hafband');
  limb(Iron, 7, 0.031, 0.031, pos(0.655), pos(0.69), 'crag_gripband');
  limb(Iron, 4, 0.032, 0.004, hT, [hT[0] + u[0] * 0.062, hT[1] + u[1] * 0.062, hT[2] + u[2] * 0.062], 'crag_axe_top');

  // ---- huge notched greataxe head (big asymmetric double-lobe blade) ----
  const H = pos(0.80);
  const plen = Math.hypot(u[0], u[2]);
  const p = [-u[2] / plen, 0, u[0] / plen];
  const bladePt = (a, b) => [H[0] + p[0] * a + u[0] * b, hY, H[2] + p[2] * a + u[2] * b];
  // socket block aligned with haft
  const thetaH = Math.atan2(u[0], u[2]);
  shape(Iron, [0.10, 0.085, 0.19], [H[0], H[1], H[2]], [0, thetaH, 0], null, 0.015, 'crag_axe_socket');
  // two convex blade lobes leave a deep V notch on the cutting edge
  const lowerLobe = [
    [0.03, -0.135], [0.115, -0.16], [0.195, -0.12], [0.225, -0.06], [0.155, -0.03], [0.09, -0.024], [0.045, -0.035],
  ].map(([a, b]) => bladePt(a, b));
  const upperLobe = [
    [0.04, 0.0], [0.10, 0.012], [0.165, 0.062], [0.225, 0.105], [0.215, 0.17], [0.135, 0.185], [0.06, 0.15],
  ].map(([a, b]) => bladePt(a, b));
  plate(Steel, lowerLobe, [0, 0.04, 0], 0, 'crag_axe_lobe_l');
  plate(Steel, upperLobe, [0, 0.04, 0], 0, 'crag_axe_lobe_u');
  // back poll spike toward the body
  limb(Steel, 4, 0.034, 0.004, [H[0] - p[0] * 0.02, H[1], H[2] - p[2] * 0.02],
    [H[0] - p[0] * 0.105, H[1], H[2] - p[2] * 0.105], 'crag_axe_poll');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheet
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
  miniMats = []; // keep ground material out of per-mini cleanup list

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.52], 185, [1.0, 0.87, 0.72], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.52], 58, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.56], 155, [0.72, 0.84, 1.0], 1.6);

  const camData = D.cameras.new('QaCam');
  camData.lens = 55;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  const qaCam = D.objects.new('QaCam', camData);
  scene.collection.objects.link(qaCam);
  scene.camera = qaCam;
  qaCam.location = [1.45, -2.0, 1.28];
  qaCam.rotation_euler = Vector([0, 0, 0.52]).sub(Vector(qaCam.location)).to_track_quat('-Z', 'Y').to_euler();
}

const SPECS = {
  malakor: { zmin: 0.0, zmax: [0.92, 1.08] },
  zogzog: { zmin: 0.0, zmax: [0.92, 1.08] },
  brug_chieftain: { zmin: 0.0, zmax: [1.10, 1.22] },
  vexis: { zmin: [0.08, 0.14], zmax: [1.10, 1.22] },
  crag: { zmin: 0.0, zmax: [0.92, 1.08] },
};

async function finalizeAndExport(key, name, doExport) {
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
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Array.isArray(spec.zmin)) {
    if (mn[2] < spec.zmin[0] || mn[2] > spec.zmin[1]) {
      throw new Error(`${name}: hover minZ ${mn[2].toFixed(4)} outside ${spec.zmin[0]}-${spec.zmin[1]}`);
    }
  } else if (Math.abs(mn[2] - spec.zmin) > 0.004) {
    throw new Error(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  }
  if (mx[2] < spec.zmax[0] || mx[2] > spec.zmax[1]) {
    throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.zmax[0]}-${spec.zmax[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) {
    throw new Error(`${name}: footprint ${fp.toFixed(4)} > 0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
  }
  if (matList.length > 7) throw new Error(`${name}: too many materials`);
  if (!doExport) {
    const zero = [0, 0, 0];
    return {
      ob,
      tris,
      verts: mesh.vertices.length,
      materials: matList,
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
      export: { path: '(validation-only)', bytes: 0, glb_triangles: null, glb_materials: null, glb_primitives: null },
    };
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

async function renderSheet(key, zmin, zmax) {
  const s = Math.max(1.0, (zmax + (1 - zmin) * 0.4) / 1.02);
  const tz = 0.5 * (zmax + zmin) + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.12 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_mini_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - 4-Angle Cycles QA`,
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
  { key: 'malakor', name: 'mini_malakor', fn: buildMalakor },
  { key: 'zogzog', name: 'mini_zogzog', fn: buildZogzog },
  { key: 'brug_chieftain', name: 'mini_brug_chieftain', fn: buildBrug },
  { key: 'vexis', name: 'mini_vexis', fn: buildVexis },
  { key: 'crag', name: 'mini_crag', fn: buildCrag },
];

await buildStage();

// Pass 1: validate every miniature first so all budget/bounds violations are
// reported together (the run rolls back if anything throws).
const specErrors = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  try {
    await finalizeAndExport(b.key, b.name, false);
  } catch (e) {
    specErrors.push(String((e && e.message) || e));
  }
  cleanupMini();
}
if (specErrors.length) throw new Error(specErrors.join(' | '));

// Pass 2: build, export GLB, and render the 4-angle QA contact sheet.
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
