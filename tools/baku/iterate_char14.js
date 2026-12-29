// Baku Psychoscript: Wave-2 detail/uniqueness iteration for group char14
//   assets/models/units/mini_brug_chieftain.glb  (Brug Big-Stick, orc chieftain boss)
//   assets/models/units/mini_vexis.glb           (Vexis, wyvern rider boss/flier)
// QA sheets:
//   /tmp/baku_qa/iterate_brug_chieftain.png
//   /tmp/baku_qa/iterate_vexis.png
//
// Run under the machine-wide Baku slot wrapper:
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char14"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char14.js
//   '
//
// Contract (all face -Y, single joined mesh, <= 2800 tris, <= 7 materials):
//   brug_chieftain : feet at Z=0, height 1.10..1.22, footprint +-0.42
//   vexis          : flier hover minZ 0.08..0.14, height 1.10..1.22, footprint +-0.42

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Materials, scene & triangle tally helpers
// ---------------------------------------------------------------------------

let miniMats = [];
let parts = [];
let curGroup = 'misc';
let tally = {};
let tallyTotal = 0;

function group(name) { curGroup = name; }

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
  tally = {};
  tallyTotal = 0;
  curGroup = 'misc';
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
  tally = {};
  tallyTotal = 0;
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
  let t = 0;
  const pl = ob.data.polygons;
  for (let i = 0; i < pl.length; i++) t += pl[i].vertices.length - 2;
  tally[curGroup] = (tally[curGroup] || 0) + t;
  tallyTotal += t;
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

// Strut from p1 to p2: length along axis, thickness d, height w.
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
  const exa = [ex.x, ex.y, ex.z], eya = [ey.x, ey.y, ey.z], eza = [ez.x, ez.y, ez.z];
  const m = Matrix([
    [exa[0] * len, eya[0] * d, eza[0] * w, mid.x],
    [exa[1] * len, eya[1] * d, eza[1] * w, mid.y],
    [exa[2] * len, eya[2] * d, eza[2] * w, mid.z],
    [0, 0, 0, 1],
  ]);
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  ob.data.transform(m);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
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

function tri(mat, p0, p1, p2, offset, name) {
  return plate(mat, [p0, p1, p2], offset, 0, name);
}

// ===========================================================================
// 1. BRUG BIG-STICK — massive orc chieftain boss showpiece
//    bulkier sculpted torso/arms, red war paint, layered fur pelt/harness,
//    big horned iron helm + tusks/face, spiked iron pauldron, skull belt /
//    tooth necklace, wrapped haft + huge spiked bone-studded Big-Stick.
//    (boss scale: feet Z=0, height 1.10..1.22, footprint +-0.42)
// ===========================================================================

function buildBrug() {
  const Skin = makeMat('BrugSkin', '#6f9c3d', 0.62, 0.0);
  const Leather = makeMat('BrugLeather', '#5c3a21', 0.82, 0.0);
  const Fur = makeMat('BrugFur', '#4b3d2d', 0.95, 0.0);
  const Iron = makeMat('BrugIron', '#5a6679', 0.38, 0.80);
  const Wood = makeMat('BrugWood', '#8a5a2c', 0.80, 0.0);
  const Bone = makeMat('BrugBone', '#e4d9b9', 0.58, 0.0);
  const Paint = makeMat('BrugPaint', '#c22a26', 0.62, 0.0);

  // ---- heavy armored boots + fur-cuffed greaves (grounded Z=0) ----
  group('legs');
  for (const sx of [-1, 1]) {
    shape(Leather, [0.195, 0.30, 0.135], [sx * 0.158, -0.035, 0.0675], [0, 0, sx * 0.07], null, 0.03, 'brug_boot');
    shape(Iron, [0.176, 0.115, 0.10], [sx * 0.158, -0.152, 0.052], [0, 0, sx * 0.07], (c) => { if (c.y < 0) c.x *= 0.82; }, 0.022, 'brug_toecap');
    shape(Iron, [0.17, 0.18, 0.235], [sx * 0.16, -0.012, 0.255], [0, 0, sx * 0.05], (c) => {
      if (c.z > 0) c.x *= 1.10;
      if (c.z < 0) { c.x *= 0.92; c.y *= 0.95; }
    }, 0.03, 'brug_greave');
    ico(Iron, [0.086, 0.07, 0.078], [sx * 0.16, -0.102, 0.36], null, 1, 'brug_knee');
    limb(Fur, 6, 0.116, 0.094, [sx * 0.158, -0.004, 0.385], [sx * 0.152, 0.004, 0.462], 'brug_kneefur');
    limb(Skin, 6, 0.12, 0.098, [sx * 0.15, 0.018, 0.69], [sx * 0.158, -0.006, 0.45], 'brug_thigh');
  }

  // ---- war-kilt, fur loincloth, iron belt with big skull buckle ----
  group('kilt');
  ringLoft(Leather, [
    { z: 0.43, rx: 0.268, ry: 0.198 },
    { z: 0.54, rx: 0.265, ry: 0.197 },
    { z: 0.63, rx: 0.24, ry: 0.178 },
    { z: 0.68, rx: 0.228, ry: 0.168 },
  ], 10, false, 'brug_kilt');
  for (const sx of [-1, 1]) {
    leafPlate(Leather, [sx * 0.10, -0.196, 0.615], [sx * 0.132, -0.218, 0.405], [1, 0, 0], 0.115, 0.026, 'brug_tasset', 0.58);
  }
  shape(Fur, [0.155, 0.055, 0.31], [0, -0.208, 0.475], [-0.08, 0, 0], (c) => { if (c.z < 0) c.x *= 1.18; }, 0.014, 'brug_loin');
  ringLoft(Iron, [{ z: 0.632, rx: 0.246, ry: 0.184 }, { z: 0.686, rx: 0.234, ry: 0.174 }], 10, false, 'brug_belt');
  ico(Bone, [0.074, 0.058, 0.072], [0, -0.20, 0.668], null, 1, 'brug_skull_buckle');
  for (const sx of [-1, 1]) {
    box(Iron, [0.026, 0.024, 0.024], [sx * 0.027, -0.246, 0.678], null, 0, 'brug_buckle_eye');
  }
  box(Bone, [0.058, 0.03, 0.032], [0, -0.222, 0.626], null, 0, 'brug_buckle_jaw');

  // ---- huge sculpted green torso + pecs + abs ----
  group('torso');
  ringLoft(Skin, [
    { z: 0.66, rx: 0.23, ry: 0.165 },
    { z: 0.75, rx: 0.268, ry: 0.188 },
    { z: 0.845, rx: 0.325, ry: 0.208 },
    { z: 0.915, rx: 0.352, ry: 0.215 },
    { z: 0.97, rx: 0.285, ry: 0.18 },
    { z: 1.005, rx: 0.165, ry: 0.13 },
  ], 10, false, 'brug_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.134, 0.074, 0.09], [sx * 0.125, -0.172, 0.905], null, 1, 'brug_pec');
  }

  // ---- red war paint: claw slashes over pecs/ribs + cheek stripes ----
  group('paint');
  box(Paint, [0.128, 0.024, 0.028], [0.135, -0.237, 0.947], [0.20, 0.52, 0.05], 0, 'brug_paint_pec1');
  box(Paint, [0.118, 0.024, 0.026], [0.128, -0.242, 0.908], [0.10, 0.52, 0.05], 0, 'brug_paint_pec2');
  box(Paint, [0.092, 0.024, 0.024], [0.118, -0.235, 0.871], [0.0, 0.52, 0.05], 0, 'brug_paint_pec3');
  box(Paint, [0.085, 0.024, 0.026], [-0.142, -0.229, 0.955], [0.15, -0.5, 0.05], 0, 'brug_paint_pec4');
  box(Paint, [0.15, 0.02, 0.028], [-0.132, -0.194, 0.795], [0.12, -0.42, -0.05], 0, 'brug_paint_rib1');
  box(Paint, [0.12, 0.02, 0.024], [-0.116, -0.186, 0.752], [0.08, -0.45, -0.05], 0, 'brug_paint_rib2');
  box(Paint, [0.022, 0.02, 0.07], [-0.096, -0.128, 1.086], [0, 0.20, 0.25], 0, 'brug_cheekpaint1');
  box(Paint, [0.018, 0.02, 0.058], [-0.066, -0.145, 1.082], [0, 0.18, 0.10], 0, 'brug_cheekpaint2');

  // ---- crossed leather harness + iron studs/boss + bone fang necklace ----
  group('harness');
  strut(Leather, [0.232, -0.232, 0.935], [-0.158, -0.172, 0.665], 0.085, 0.036, 0.01, 'brug_strap_a', [0, 0, 1]);
  strut(Leather, [-0.232, -0.232, 0.935], [0.158, -0.172, 0.665], 0.075, 0.036, 0.01, 'brug_strap_b', [0, 0, 1]);
  box(Iron, [0.075, 0.032, 0.075], [0, -0.214, 0.774], [0, Math.PI / 4, 0], 0, 'brug_strap_boss');
  box(Iron, [0.036, 0.026, 0.036], [0.154, -0.222, 0.881], [0, Math.PI / 4, 0], 0, 'brug_strap_stud');
  box(Iron, [0.036, 0.026, 0.036], [-0.154, -0.222, 0.881], [0, Math.PI / 4, 0], 0, 'brug_strap_stud');
  limb(Leather, 3, 0.014, 0.014, [0.15, -0.248, 0.952], [0, -0.222, 0.86], 'brug_cord_l');
  limb(Leather, 3, 0.014, 0.014, [-0.15, -0.248, 0.952], [0, -0.222, 0.86], 'brug_cord_r');
  limb(Bone, 3, 0.028, 0.005, [0, -0.234, 0.868], [0, -0.248, 0.79], 'brug_fang_c');
  limb(Bone, 3, 0.022, 0.004, [0.05, -0.243, 0.92], [0.056, -0.256, 0.86], 'brug_fang_i');
  limb(Bone, 3, 0.022, 0.004, [-0.05, -0.243, 0.92], [-0.056, -0.256, 0.86], 'brug_fang_i');
  limb(Bone, 3, 0.019, 0.004, [0.10, -0.24, 0.89], [0.106, -0.253, 0.838], 'brug_fang_o');
  limb(Bone, 3, 0.019, 0.004, [-0.10, -0.24, 0.89], [-0.106, -0.253, 0.838], 'brug_fang_o');

  // ---- wide shaggy fur mantle + hanging back pelt with tail tufts ----
  group('pelt');
  shape(Fur, [0.56, 0.20, 0.095], [0, 0.055, 0.975], null, (c) => {
    if (c.z < 0) { c.y *= 1.12; c.x *= 0.94; }
  }, 0.03, 'brug_fur_mantle');
  shape(Fur, [0.36, 0.06, 0.42], [0, 0.20, 0.81], [0.06, 0, 0], (c) => {
    if (c.z < 0) c.x *= (1 + 0.72 * c.z);
  }, 0.016, 'brug_pelt');
  for (const sx of [-1, 1]) {
    limb(Fur, 3, 0.062, 0.008, [sx * 0.072, 0.222, 0.622], [sx * 0.086, 0.236, 0.528], 'brug_pelt_tail');
    limb(Fur, 3, 0.06, 0.008, [sx * 0.155, 0.188, 1.0], [sx * 0.19, 0.228, 0.932], 'brug_fur_tuft');
  }
  limb(Fur, 3, 0.062, 0.008, [0, 0.205, 1.0], [0, 0.238, 0.928], 'brug_fur_tuft');

  // ---- thick neck + orc head: jaw, tusks, teeth, ears, eyes, brows ----
  group('head');
  limb(Skin, 6, 0.122, 0.106, [0, 0.005, 0.985], [0, -0.04, 1.055], 'brug_neck');
  ico(Skin, [0.12, 0.116, 0.108], [0, -0.05, 1.088], null, 2, 'brug_head');
  shape(Skin, [0.19, 0.145, 0.092], [0, -0.105, 1.03], [0.10, 0, 0], (c) => { if (c.z < 0) c.x *= 1.06; }, 0.026, 'brug_jaw');
  box(Leather, [0.10, 0.026, 0.022], [0, -0.181, 1.04], [0.06, 0, 0], 0, 'brug_mouth');
  ico(Skin, [0.042, 0.044, 0.034], [0, -0.168, 1.088], null, 1, 'brug_nose');
  for (const sx of [-1, 1]) {
    box(Paint, [0.044, 0.022, 0.022], [sx * 0.054, -0.158, 1.128], [0, -sx * 0.12, 0], 0, 'brug_eye');
    box(Leather, [0.088, 0.032, 0.032], [sx * 0.056, -0.142, 1.158], [0.24, -sx * 0.30, 0], 0, 'brug_brow');
    limb(Bone, 4, 0.038, 0.028, [sx * 0.082, -0.157, 1.018], [sx * 0.094, -0.192, 1.078], 'brug_tusk_a');
    limb(Bone, 3, 0.028, 0.005, [sx * 0.094, -0.192, 1.078], [sx * 0.102, -0.196, 1.135], 'brug_tusk_b');
    limb(Bone, 3, 0.017, 0.004, [sx * 0.03, -0.186, 1.036], [sx * 0.032, -0.194, 1.07], 'brug_tooth');
    limb(Skin, 3, 0.044, 0.005, [sx * 0.112, -0.02, 1.10], [sx * 0.198, -0.005, 1.155], 'brug_ear');
  }

  // ---- big horned iron helm: dome, band, cheek guards, noseguard,
  //      crest ridge + big bone horns, red horsehair plume ----
  group('helm');
  ico(Iron, [0.142, 0.144, 0.09], [0, -0.024, 1.118], null, 2, 'brug_helm_dome');
  ringLoft(Iron, [{ z: 1.086, rx: 0.149, ry: 0.152, cx: 0, cy: -0.022 }, { z: 1.124, rx: 0.143, ry: 0.146, cx: 0, cy: -0.022 }], 8, false, 'brug_helm_band');
  box(Iron, [0.034, 0.036, 0.108], [0, -0.17, 1.118], [0.10, 0, 0], 0, 'brug_noseguard');
  for (const sx of [-1, 1]) {
    plate(Iron, [[sx * 0.10, -0.145, 1.105], [sx * 0.148, -0.075, 1.11], [sx * 0.143, -0.05, 1.048], [sx * 0.105, -0.12, 1.036]], [sx * 0.012, 0, 0], 0, 'brug_cheek_guard');
    limb(Bone, 4, 0.052, 0.036, [sx * 0.12, -0.03, 1.136], [sx * 0.19, -0.042, 1.152], 'brug_horn_a');
    limb(Bone, 4, 0.036, 0.005, [sx * 0.19, -0.042, 1.152], [sx * 0.236, -0.062, 1.206], 'brug_horn_b');
  }
  box(Iron, [0.028, 0.18, 0.03], [0, -0.005, 1.198], null, 0, 'brug_helm_crest');
  leafPlate(Paint, [0, 0.015, 1.197], [0, 0.168, 1.146], [1, 0, 0], 0.08, 0.036, 'brug_helm_plume', 0.35);

  // ---- massive arms: right grips the Big-Stick, left fist forward at hip ----
  group('arms');
  const shR = [-0.30, -0.012, 0.90], elR = [-0.322, -0.108, 0.79], handR = [-0.293, -0.222, 0.738];
  limb(Skin, 8, 0.115, 0.098, shR, elR, 'brug_uarm_r');
  ico(Skin, [0.095, 0.09, 0.092], [-0.314, -0.052, 0.86], null, 1, 'brug_bicep_r');
  limb(Skin, 8, 0.098, 0.084, elR, handR, 'brug_farm_r');
  limb(Leather, 6, 0.094, 0.086, lerp3(elR, handR, 0.42), lerp3(elR, handR, 0.96), 'brug_bracer_r');
  limb(Iron, 4, 0.094, 0.09, lerp3(elR, handR, 0.84), lerp3(elR, handR, 0.99), 'brug_bracer_band_r');
  ico(Skin, [0.082, 0.084, 0.08], handR, null, 1, 'brug_hand_r');

  const shL = [0.30, -0.006, 0.90], elL = [0.322, -0.072, 0.785], handL = [0.312, -0.178, 0.68];
  limb(Skin, 8, 0.115, 0.098, shL, elL, 'brug_uarm_l');
  ico(Skin, [0.095, 0.09, 0.092], [0.316, -0.04, 0.855], null, 1, 'brug_bicep_l');
  limb(Skin, 8, 0.098, 0.084, elL, handL, 'brug_farm_l');
  limb(Leather, 6, 0.094, 0.086, lerp3(elL, handL, 0.42), lerp3(elL, handL, 0.96), 'brug_bracer_l');
  limb(Iron, 4, 0.094, 0.09, lerp3(elL, handL, 0.84), lerp3(elL, handL, 0.99), 'brug_bracer_band_l');
  ico(Skin, [0.084, 0.086, 0.08], handL, null, 1, 'brug_hand_l');

  // ---- right leather shoulder guard + huge spiked iron pauldron on left ----
  group('shoulders');
  shape(Leather, [0.165, 0.235, 0.09], [-0.30, 0.0, 0.985], [0, -0.34, 0], (c) => {
    if (c.z < 0) { c.x *= 0.86; c.y *= 0.9; }
  }, 0.026, 'brug_rsh_guard');
  for (const dy of [-0.07, 0.07]) {
    limb(Bone, 3, 0.034, 0.004, [-0.335, dy, 1.012], [-0.398, dy * 1.1, 1.078], 'brug_rsh_spike');
  }
  shape(Iron, [0.20, 0.28, 0.11], [0.30, 0.0, 0.995], [0, 0.36, 0], (c) => {
    if (c.z < 0) { c.x *= 0.85; c.y *= 0.9; }
  }, 0.03, 'brug_pauldron_top');
  shape(Iron, [0.16, 0.255, 0.082], [0.325, 0.0, 0.905], [0, 0.48, 0], (c) => {
    if (c.z < 0) { c.x *= 0.86; c.y *= 0.88; }
  }, 0.024, 'brug_pauldron_lame');
  box(Iron, [0.03, 0.29, 0.032], [0.315, 0.0, 1.05], [0, 0.36, 0], 0, 'brug_pauldron_ridge');
  for (const dy of [-0.095, 0, 0.095]) {
    limb(Bone, 4, 0.036, 0.004, [0.32, dy, 1.025], [0.395, dy * 1.08, 1.122], 'brug_pauldron_spike');
  }
  for (const sy of [-1, 1]) {
    limb(Bone, 3, 0.032, 0.004, [0.385, sy * 0.10, 0.91], [0.412, sy * 0.135, 0.965], 'brug_pauldron_side_spike');
  }

  // ---- BIG-STICK: huge layered spiked, bone-studded club planted at his side ----
  group('club');
  const B = [-0.305, -0.205, 0.0];
  const N = [-0.278, -0.215, 0.87];
  const cx = -0.278, cy = -0.215;
  const haft = (z) => lerp3(B, N, z / 0.87);
  limb(Wood, 6, 0.048, 0.064, haft(0.004), N, 'brug_club_shaft');
  limb(Iron, 6, 0.054, 0.068, [B[0], B[1], 0.0], [B[0], B[1], 0.085], 'brug_club_butt');
  limb(Leather, 6, 0.068, 0.076, haft(0.47), haft(0.84), 'brug_club_wrap');
  limb(Iron, 6, 0.084, 0.082, haft(0.84), haft(0.878), 'brug_club_wrap_ring');
  ringLoft(Wood, [
    { z: 0.865, rx: 0.07, ry: 0.07, cx, cy },
    { z: 0.93, rx: 0.112, ry: 0.114, cx, cy },
    { z: 1.0, rx: 0.138, ry: 0.14, cx, cy },
    { z: 1.07, rx: 0.134, ry: 0.138, cx, cy },
    { z: 1.15, rx: 0.072, ry: 0.072, cx, cy },
  ], 8, false, 'brug_club_head');
  ringLoft(Iron, [
    { z: 0.882, rx: 0.088, ry: 0.088, cx, cy },
    { z: 0.93, rx: 0.112, ry: 0.115, cx, cy },
  ], 8, false, 'brug_club_band_low');
  ringLoft(Iron, [
    { z: 1.05, rx: 0.142, ry: 0.146, cx, cy },
    { z: 1.095, rx: 0.128, ry: 0.131, cx, cy },
  ], 8, false, 'brug_club_band_mid');
  ringLoft(Iron, [
    { z: 1.13, rx: 0.098, ry: 0.098, cx, cy },
    { z: 1.165, rx: 0.078, ry: 0.078, cx, cy },
    { z: 1.192, rx: 0.028, ry: 0.028, cx, cy },
  ], 8, false, 'brug_club_cap');
  // big bone spikes radiating from the club head (kept inside +-0.42 footprint)
  const spikes = [
    [[-0.278, -0.335, 1.035], [-0.285, -0.404, 1.06]],
    [[-0.276, -0.095, 1.02], [-0.272, -0.022, 1.045]],
    [[-0.152, -0.215, 1.03], [-0.082, -0.215, 1.05]],
    [[-0.36, -0.305, 1.0], [-0.40, -0.36, 1.02]],
    [[-0.36, -0.125, 1.01], [-0.402, -0.07, 1.03]],
    [[-0.30, -0.29, 1.11], [-0.31, -0.345, 1.165]],
  ];
  for (const s of spikes) limb(Bone, 4, 0.036, 0.004, s[0], s[1], 'brug_club_spike');
  // smaller bone studs around the lower bulge
  const studs = [
    [[-0.33, -0.30, 0.955], [-0.365, -0.34, 0.965]],
    [[-0.20, -0.30, 0.965], [-0.175, -0.335, 0.975]],
  ];
  for (const s of studs) limb(Bone, 4, 0.028, 0.004, s[0], s[1], 'brug_club_stud');
}

// ===========================================================================
// 2. VEXIS — armored wyvern rider on a dark teal/green wyvern:
//    layered scales/plates, horned crested head with teeth, muscular legs +
//    talons, long curling tail with fin, broad layered bat wings (bones +
//    scalloped cream membranes), saddle/harness; armored rider with horned
//    silver helm + crimson plume, crimson/steel armor, layered mantle/cape,
//    silver-tipped steel lance with grip/guard/pennon.
//    (flier: hover minZ 0.08..0.14, height 1.10..1.22, footprint +-0.42)
// ===========================================================================

function buildVexis() {
  const Teal = makeMat('VexTeal', '#1f5a55', 0.55, 0.05);
  const Green = makeMat('VexGreen', '#3f9366', 0.62, 0.05);
  const Cream = makeMat('VexCream', '#dccb9c', 0.58, 0.0);
  const Crimson = makeMat('VexCrimson', '#b02b3a', 0.55, 0.08);
  const Steel = makeMat('VexSteel', '#5d6a78', 0.36, 0.82);
  const Silver = makeMat('VexSilver', '#dde3ec', 0.24, 0.90);
  const Leather = makeMat('VexLeather', '#4a3122', 0.85, 0.0);

  // ---- wyvern body: chest, barrel, hips, cream belly plates ----
  group('body');
  ico(Teal, [0.158, 0.175, 0.16], [0, -0.12, 0.655], null, 2, 'vex_chest');
  ico(Teal, [0.145, 0.235, 0.145], [0, 0.025, 0.65], null, 2, 'vex_barrel');
  shape(Teal, [0.24, 0.24, 0.23], [0, 0.175, 0.638], null, (c) => {
    if (c.z > 0) { c.x *= 0.9; c.y *= 0.92; }
  }, 0.04, 'vex_hips');
  shape(Cream, [0.205, 0.19, 0.05], [0, -0.10, 0.522], [0.12, 0, 0], null, 0.014, 'vex_belly1');
  shape(Cream, [0.20, 0.18, 0.045], [0, 0.065, 0.512], [-0.04, 0, 0], null, 0, 'vex_belly2');

  // ---- layered scale plates on shoulders + haunches ----
  group('scales');
  for (const sx of [-1, 1]) {
    leafPlate(Green, [sx * 0.09, -0.10, 0.785], [sx * 0.198, -0.06, 0.665], [0, 0, 1], 0.115, 0.024, 'vex_shoulder_plate', 0.36);
    tri(Green, [sx * 0.135, 0.20, 0.67], [sx * 0.18, 0.06, 0.49], [sx * 0.075, 0.10, 0.55], [sx * 0.016, 0, 0.004], 'vex_haunch_plate');
  }

  // ---- neck, throat plate, horned crested head with teeth ----
  group('head');
  limb(Teal, 6, 0.118, 0.102, [0, -0.155, 0.70], [0, -0.225, 0.775], 'vex_neck1');
  limb(Green, 6, 0.10, 0.085, [0, -0.225, 0.775], [0, -0.28, 0.825], 'vex_neck2');
  leafPlate(Cream, [0, -0.20, 0.63], [0, -0.30, 0.745], [1, 0, 0], 0.085, -0.03, 'vex_throat_plate', 0.4);
  shape(Green, [0.155, 0.20, 0.12], [0, -0.278, 0.845], [0.16, 0, 0], (c) => {
    if (c.y < 0) { c.x *= 0.72; c.z *= 0.78; }
  }, 0.03, 'vex_skull');
  shape(Green, [0.12, 0.17, 0.052], [0, -0.272, 0.775], [0.42, 0, 0], (c) => {
    if (c.y < 0) c.x *= 0.72;
  }, 0.014, 'vex_jaw');
  box(Leather, [0.095, 0.125, 0.042], [0, -0.285, 0.80], [0.30, 0, 0], 0, 'vex_mouth');
  // upper teeth (2 pairs) + big lower fangs
  for (const sx of [-1, 1]) {
    limb(Cream, 3, 0.018, 0.003, [sx * 0.042, -0.36, 0.808], [sx * 0.042, -0.364, 0.764], 'vex_tooth_u');
    limb(Cream, 3, 0.018, 0.003, [sx * 0.05, -0.31, 0.808], [sx * 0.05, -0.313, 0.768], 'vex_tooth_u');
    limb(Cream, 3, 0.026, 0.004, [sx * 0.056, -0.342, 0.782], [sx * 0.054, -0.362, 0.85], 'vex_fang_l');
    // brow, red eye, swept main horn (2 seg), cheek horn
    box(Teal, [0.062, 0.04, 0.028], [sx * 0.066, -0.302, 0.892], [0.1, 0, -sx * 0.25], 0, 'vex_brow');
    limb(Crimson, 3, 0.032, 0.008, [sx * 0.072, -0.312, 0.868], [sx * 0.098, -0.332, 0.874], 'vex_eye');
    limb(Cream, 4, 0.044, 0.03, [sx * 0.058, -0.258, 0.888], [sx * 0.095, -0.17, 0.952], 'vex_horn_a');
    limb(Cream, 4, 0.03, 0.005, [sx * 0.095, -0.17, 0.952], [sx * 0.118, -0.085, 0.972], 'vex_horn_b');
    limb(Cream, 3, 0.024, 0.004, [sx * 0.072, -0.25, 0.795], [sx * 0.14, -0.205, 0.765], 'vex_cheekhorn');
  }
  limb(Cream, 3, 0.028, 0.004, [0, -0.36, 0.868], [0, -0.398, 0.908], 'vex_nosehorn');
  leafPlate(Green, [0, -0.27, 0.898], [0, -0.10, 0.985], [1, 0, 0], 0.105, 0.032, 'vex_crest_a', 0.35);
  leafPlate(Cream, [0, -0.215, 0.888], [0, -0.05, 0.958], [1, 0, 0], 0.085, 0.028, 'vex_crest_b', 0.35);
  limb(Cream, 4, 0.024, 0.003, [0, -0.20, 0.848], [0, -0.155, 0.912], 'vex_neck_spike');

  // ---- broad layered bat wings: bones, claws, scalloped cream membranes ----
  group('wings');
  for (const sx of [-1, 1]) {
    const R = [sx * 0.115, 0.02, 0.78];
    const E = [sx * 0.245, -0.02, 0.96];
    const W = [sx * 0.34, 0.02, 1.155];
    const F1 = [sx * 0.405, 0.06, 1.075];
    const F2 = [sx * 0.372, 0.185, 0.94];
    const F3 = [sx * 0.262, 0.25, 0.805];
    const Hp = [sx * 0.125, 0.155, 0.725];
    const Fm12 = [sx * 0.3778, 0.10, 1.04];
    const Fm23 = [sx * 0.3216, 0.178, 0.929];
    limb(Teal, 5, 0.052, 0.04, R, E, 'vex_warm1');
    limb(Teal, 4, 0.04, 0.03, E, W, 'vex_warm2');
    limb(Cream, 4, 0.024, 0.003, W, [sx * 0.36, -0.035, 1.19], 'vex_wclaw');
    limb(Teal, 3, 0.024, 0.009, W, F1, 'vex_wfinger1');
    limb(Teal, 3, 0.022, 0.008, W, F2, 'vex_wfinger2');
    limb(Teal, 3, 0.02, 0.007, W, F3, 'vex_wfinger3');
    const memOff = [0, 0.016, 0];
    tri(Cream, W, F1, Fm12, memOff, 'vex_mem1');
    tri(Cream, W, Fm12, F2, memOff, 'vex_mem2');
    tri(Cream, W, F2, Fm23, memOff, 'vex_mem3');
    tri(Cream, W, Fm23, F3, memOff, 'vex_mem4');
    plate(Cream, [E, W, F3, Hp], memOff, 0, 'vex_mem5');
    tri(Cream, R, E, Hp, memOff, 'vex_mem6');
  }

  // ---- long curling tail with cream blade fins + spine ----
  group('tail');
  const t0 = [0.0, 0.235, 0.63], t1 = [0.025, 0.315, 0.595], t2 = [0.105, 0.355, 0.525];
  const t3 = [0.205, 0.37, 0.475], t4 = [0.295, 0.335, 0.475], t5 = [0.36, 0.265, 0.525];
  limb(Teal, 6, 0.105, 0.082, t0, t1, 'vex_tail1');
  limb(Teal, 6, 0.082, 0.062, t1, t2, 'vex_tail2');
  limb(Green, 6, 0.062, 0.042, t2, t3, 'vex_tail3');
  limb(Green, 4, 0.042, 0.024, t3, t4, 'vex_tail4');
  limb(Green, 3, 0.024, 0.006, t4, t5, 'vex_tail5');
  leafPlate(Cream, [0.33, 0.30, 0.50], [0.412, 0.18, 0.585], [0.3, 0.5, 0.81], 0.135, 0.018, 'vex_tail_fin', 0.38);
  tri(Cream, [0.285, 0.33, 0.49], [0.345, 0.26, 0.575], [0.355, 0.25, 0.485], [0, 0, 0.016], 'vex_tail_fin2');
  limb(Cream, 4, 0.024, 0.003, [0.055, 0.315, 0.655], [0.07, 0.35, 0.725], 'vex_tail_spike');

  // ---- muscular hind legs tucked, cream talons (hover minZ ~0.104) ----
  group('legs');
  for (const sx of [-1, 1]) {
    limb(Teal, 8, 0.118, 0.084, [sx * 0.085, 0.145, 0.575], [sx * 0.155, 0.025, 0.445], 'vex_thigh');
    limb(Green, 6, 0.074, 0.056, [sx * 0.155, 0.025, 0.445], [sx * 0.152, 0.068, 0.258], 'vex_shin');
    shape(Teal, [0.10, 0.145, 0.072], [sx * 0.152, 0.028, 0.212], [0.20, 0, 0], null, 0.016, 'vex_foot');
    for (const dx of [-0.03, 0, 0.03]) {
      limb(Cream, 3, 0.027, 0.005, [sx * 0.152 + dx, -0.002, 0.196], [sx * 0.152 + dx * 1.8, -0.075, 0.104], 'vex_talon');
    }
    limb(Cream, 3, 0.026, 0.005, [sx * 0.152, 0.085, 0.196], [sx * 0.152, 0.15, 0.128], 'vex_talon_r');
  }
  // ---- front clawed legs reaching forward-down ----
  for (const sx of [-1, 1]) {
    limb(Teal, 6, 0.092, 0.068, [sx * 0.10, -0.165, 0.60], [sx * 0.163, -0.158, 0.47], 'vex_farm1');
    limb(Green, 6, 0.064, 0.054, [sx * 0.163, -0.158, 0.47], [sx * 0.156, -0.288, 0.398], 'vex_farm2');
    box(Teal, [0.074, 0.07, 0.06], [sx * 0.156, -0.30, 0.384], [0.4, 0, 0], 0, 'vex_knuckle');
    for (const dx of [-0.028, 0, 0.028]) {
      limb(Cream, 3, 0.026, 0.005, [sx * 0.156 + dx, -0.316, 0.372], [sx * 0.156 + dx * 1.7, -0.37, 0.295], 'vex_ftalon');
    }
  }

  // ---- saddle, crimson saddle cloth, pommel, chest harness + silver medallion,
  //      stirrup leathers/irons, reins ----
  group('tack');
  shape(Leather, [0.23, 0.27, 0.06], [0, 0.025, 0.80], null, null, 0.016, 'vex_saddle');
  for (const sx of [-1, 1]) {
    plate(Crimson, [[sx * 0.128, -0.11, 0.805], [sx * 0.135, 0.15, 0.805], [sx * 0.19, 0.12, 0.60], [sx * 0.18, -0.085, 0.61]], [sx * 0.016, 0, 0], 0, 'vex_saddle_drape');
    limb(Leather, 4, 0.024, 0.024, [sx * 0.13, -0.01, 0.79], [sx * 0.06, -0.272, 0.70], 'vex_harness');
    limb(Leather, 3, 0.018, 0.018, [sx * 0.148, 0.025, 0.78], [sx * 0.212, -0.015, 0.635], 'vex_stirrup_strap');
    box(Steel, [0.07, 0.035, 0.04], [sx * 0.22, -0.055, 0.588], null, 0, 'vex_stirrup');
  }
  limb(Leather, 5, 0.042, 0.024, [0, -0.092, 0.815], [0, -0.122, 0.90], 'vex_pommel');
  plate(Silver, [[0, -0.302, 0.705], [0.052, -0.294, 0.655], [0, -0.286, 0.598], [-0.052, -0.294, 0.655]], [0, -0.016, 0], 0, 'vex_medallion');
  limb(Leather, 3, 0.012, 0.012, [0.125, -0.205, 0.94], [0.058, -0.35, 0.815], 'vex_rein');

  // ---- rider: crimson/steel armor, horned silver helm + plume, layered mantle ----
  group('rider');
  shape(Steel, [0.20, 0.17, 0.10], [0, 0.02, 0.888], null, null, 0.022, 'vex_pelvis');
  for (const sx of [-1, 1]) {
    limb(Steel, 5, 0.074, 0.064, [sx * 0.085, 0.025, 0.885], [sx * 0.185, -0.02, 0.80], 'vex_rthigh');
    limb(Steel, 5, 0.062, 0.052, [sx * 0.185, -0.02, 0.795], [sx * 0.212, 0.0, 0.665], 'vex_rshin');
    shape(Steel, [0.082, 0.155, 0.075], [sx * 0.215, -0.035, 0.625], null, null, 0, 'vex_rboot');
  }
  shape(Crimson, [0.25, 0.195, 0.26], [0, 0.0, 0.985], null, (c) => {
    if (c.z < 0) { c.x *= 0.80; c.y *= 0.86; }
    if (c.z > 0.2) c.x *= 0.92;
  }, 0.032, 'vex_breastplate');
  shape(Steel, [0.155, 0.04, 0.135], [0, -0.108, 1.005], null, (c) => { if (c.z < 0) c.x *= 0.62; }, 0, 'vex_chestplate');
  plate(Silver, [[0, -0.142, 1.06], [0.045, -0.14, 1.01], [0, -0.138, 0.96], [-0.045, -0.14, 1.01]], [0, -0.012, 0], 0, 'vex_chest_emblem');
  box(Leather, [0.228, 0.195, 0.042], [0, 0.0, 0.868], null, 0, 'vex_belt');
  box(Silver, [0.056, 0.03, 0.05], [0, -0.112, 0.868], null, 0, 'vex_buckle');
  shape(Crimson, [0.095, 0.03, 0.21], [0, -0.126, 0.785], [-0.16, 0, 0], (c) => { if (c.z < 0) c.x *= 1.2; }, 0, 'vex_tabard');

  for (const sx of [-1, 1]) {
    shape(Crimson, [0.155, 0.185, 0.105], [sx * 0.19, 0.0, 1.09], [0, sx * 0.32, 0], (c) => {
      if (c.z < 0) { c.x *= 0.86; c.y *= 0.88; }
    }, 0.026, 'vex_pauldron');
    shape(Silver, [0.16, 0.195, 0.028], [sx * 0.208, 0.0, 1.043], [0, sx * 0.32, 0], null, 0, 'vex_pauldron_rim');
    limb(Silver, 3, 0.028, 0.003, [sx * 0.205, 0.0, 1.135], [sx * 0.252, 0.0, 1.192], 'vex_pspike');
  }

  // arms: right grips lance, left holds reins
  const shR = [-0.182, 0.0, 1.045], elR = [-0.268, -0.065, 0.978], handR = [-0.243, -0.197, 1.03];
  limb(Steel, 5, 0.06, 0.052, shR, elR, 'vex_uarm_r');
  limb(Steel, 5, 0.052, 0.045, elR, handR, 'vex_farm_r');
  ico(Steel, [0.054, 0.058, 0.054], [handR[0], handR[1] - 0.006, handR[2]], null, 1, 'vex_hand_r');
  const shL = [0.182, 0.0, 1.045], elL = [0.238, -0.055, 0.955], handL = [0.125, -0.202, 0.938];
  limb(Steel, 5, 0.06, 0.052, shL, elL, 'vex_uarm_l');
  limb(Steel, 5, 0.052, 0.045, elL, handL, 'vex_farm_l');
  ico(Steel, [0.052, 0.056, 0.052], [handL[0], handL[1] - 0.006, handL[2]], null, 1, 'vex_hand_l');

  // horned silver helm + steel faceplate/visor + crimson plume
  ico(Silver, [0.098, 0.10, 0.086], [0, -0.006, 1.13], null, 2, 'vex_helm_dome');
  ringLoft(Steel, [{ z: 1.098, rx: 0.103, ry: 0.105, cx: 0, cy: -0.006 }, { z: 1.126, rx: 0.10, ry: 0.102, cx: 0, cy: -0.006 }], 6, false, 'vex_helm_band');
  shape(Steel, [0.105, 0.05, 0.10], [0, -0.083, 1.088], null, (c) => { if (c.z < 0) c.x *= 0.7; }, 0.014, 'vex_faceplate');
  box(Leather, [0.088, 0.022, 0.022], [0, -0.111, 1.104], null, 0, 'vex_visor_slit');
  box(Leather, [0.02, 0.022, 0.048], [0, -0.109, 1.068], null, 0, 'vex_breath_slit');
  for (const sx of [-1, 1]) {
    limb(Silver, 3, 0.036, 0.024, [sx * 0.082, -0.012, 1.155], [sx * 0.148, -0.022, 1.178], 'vex_riderhorn_a');
    limb(Silver, 3, 0.022, 0.004, [sx * 0.148, -0.022, 1.178], [sx * 0.178, -0.028, 1.205], 'vex_riderhorn_b');
  }
  leafPlate(Crimson, [0, 0.015, 1.196], [0, 0.162, 1.14], [1, 0, 0], 0.105, 0.046, 'vex_plume1', 0.32);
  leafPlate(Crimson, [0, 0.03, 1.17], [0, 0.238, 1.052], [1, 0, 0], 0.09, 0.038, 'vex_plume2', 0.32);

  // layered crimson mantle/cape streaming behind the saddle
  leafPlate(Crimson, [0, 0.025, 1.075], [0, 0.225, 0.86], [1, 0, 0], 0.235, 0.03, 'vex_mantle_a', 0.3);
  leafPlate(Crimson, [0, 0.035, 1.055], [0, 0.275, 0.745], [1, 0, 0], 0.19, 0.026, 'vex_mantle_b', 0.3);

  // ---- silver-tipped steel lance with leather grip, guard and crimson pennon ----
  group('lance');
  const lB = [-0.29, 0.12, 0.88];
  const lS = [-0.225, -0.325, 1.09];
  const lT = [-0.205, -0.414, 1.155];
  limb(Steel, 6, 0.03, 0.025, lB, lS, 'vex_lance_shaft');
  limb(Leather, 6, 0.038, 0.038, lerp3(lB, lS, 0.60), lerp3(lB, lS, 0.78), 'vex_lance_grip');
  limb(Silver, 4, 0.058, 0.042, lerp3(lB, lS, 0.95), lS, 'vex_lance_guard');
  limb(Silver, 6, 0.062, 0.003, lS, lT, 'vex_lance_head');
  limb(Silver, 3, 0.03, 0.003, lB, [-0.302, 0.142, 0.862], 'vex_lance_butt');
  leafPlate(Crimson, [-0.218, -0.30, 1.082], [-0.13, -0.215, 1.005], [0, 0, 1], 0.105, 0.012, 'vex_pennon', 0.34);
}

// ---------------------------------------------------------------------------
// QA stage / validation / export / contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 18;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 480;
  scene.render.resolution_y = 480;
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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 190, [1.0, 0.87, 0.72], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.55], 62, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.58], 160, [0.72, 0.84, 1.0], 1.6);

  const camData = D.cameras.new('QaCam');
  camData.lens = 55;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  const qaCam = D.objects.new('QaCam', camData);
  scene.collection.objects.link(qaCam);
  scene.camera = qaCam;
  qaCam.location = [1.45, -2.0, 1.3];
  qaCam.rotation_euler = Vector([0, 0, 0.55]).sub(Vector(qaCam.location)).to_track_quat('-Z', 'Y').to_euler();
}

const SPECS = {
  brug_chieftain: { zmin: 0.0, zmax: [1.10, 1.22] },
  vexis: { zmin: [0.08, 0.14], zmax: [1.10, 1.22] },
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
  const errs = [];
  if (tris > 2800) errs.push(`${name}: over triangle budget (${tris}) tally=${JSON.stringify(tally)}`);
  if (matList.length > 7) errs.push(`${name}: over material budget (${matList.length})`);
  if (Array.isArray(spec.zmin)) {
    if (mn[2] < spec.zmin[0] || mn[2] > spec.zmin[1]) {
      errs.push(`${name}: hover minZ ${mn[2].toFixed(4)} outside ${spec.zmin[0]}-${spec.zmin[1]}`);
    }
  } else if (Math.abs(mn[2] - spec.zmin) > 0.001) {
    errs.push(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  }
  if (mx[2] < spec.zmax[0] || mx[2] > spec.zmax[1]) {
    errs.push(`${name}: height ${mx[2].toFixed(4)} outside ${spec.zmax[0]}-${spec.zmax[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) {
    errs.push(`${name}: footprint ${fp.toFixed(4)} > 0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
  }
  if (errs.length) throw new Error(errs.join(' | '));
  if (!doExport) {
    return {
      ob, tris, verts: mesh.vertices.length, materials: matList,
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
      tally: Object.assign({}, tally),
    };
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob, tris, verts: mesh.vertices.length, materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    tally: Object.assign({}, tally),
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
  const s = 1.0;
  const tz = 0.5 * (zmax + zmin) + 0.0;
  const views = [
    { label: 'Hero 3/4', location: [1.00 * s, -1.60 * s, tz + 0.36 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -1.94 * s, tz + 0.05 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-0.84 * s, 1.82 * s, tz + 0.40 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 1.78 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - Wave 2 Iterate QA`,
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
  { key: 'brug_chieftain', name: 'mini_brug_chieftain', fn: buildBrug },
  { key: 'vexis', name: 'mini_vexis', fn: buildVexis },
];

await buildStage();

// Pass 1: validate every miniature first so all budget/bounds violations are
// reported together (the run rolls back if anything throws).
const specErrors = [];
const dryStats = [];
for (const b of BUILDERS) {
  parts = [];
  tally = {};
  tallyTotal = 0;
  curGroup = 'misc';
  b.fn();
  try {
    const st = await finalizeAndExport(b.key, b.name, false);
    dryStats.push({ key: b.key, tris: st.tris, materials: st.materials, bounds: st.bounds, tally: st.tally });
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
  tally = {};
  tallyTotal = 0;
  curGroup = 'misc';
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
    tally: stats.tally,
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return { minis: results };
