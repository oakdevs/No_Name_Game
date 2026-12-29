// Baku Psychoscript: Wave-2 detail/uniqueness iteration for char13 group.
// Rebuilds 2 character miniatures with richer, more specific silhouettes and
// exports single joined multi-material GLBs (<= 2800 tris, <= 7 materials):
//
//   assets/models/units/mini_malakor.glb  (gaunt dark sorcerer: layered violet-
//     black robes, jagged mantle/collar, tattered two-layer cape, diadem,
//     obsidian/bone staff cradling green-violet soul flame + orbiting wisps,
//     chained grimoire + skull charm)
//   assets/models/units/mini_zogzog.glb   (hunched goblin witch-doctor: big
//     grinning face/ears/nose/tusks, horned beast-skull headdress + layered
//     feather fan, patched ochre/teal rags, clawed feet, bone necklace,
//     forked totem staff with horned beast skull, spirit flame + charms)
//
// QA contact sheets:
//   /tmp/baku_qa/iterate_malakor.png
//   /tmp/baku_qa/iterate_zogzog.png
//
// Run (inside the machine-wide slot wrapper):
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-iter-char13 \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/iterate_char13.js
//
// Contract: faces -Y, feet at Z=0, height 0.92..1.08, footprint +-0.42,
// validated in-script (throws => Baku rolls back).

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

// Pointed leaf/feather/flap polygon from base to tip, optional widest point.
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

// ---------------------------------------------------------------------------
// 1. MALAKOR — gaunt dark sorcerer
// ---------------------------------------------------------------------------

function buildMalakor() {
  const Robe = makeMat('MalRobe', '#1a142e', 0.86, 0.0);
  const Violet = makeMat('MalViolet', '#3c227a', 0.68, 0.0);
  const Rune = makeMat('MalRune', '#a56bff', 0.35, 0.0, '#8a45ff', 1.9);
  const Bone = makeMat('MalBone', '#ddd2b4', 0.58, 0.0);
  const Skin = makeMat('MalSkin', '#d6d0e2', 0.55, 0.0);
  const Soul = makeMat('MalSoul', '#5ef06b', 0.35, 0.0, '#3ce050', 2.0);
  const Obsidian = makeMat('MalObsidian', '#2b2740', 0.28, 0.55);

  const PI = Math.PI;

  // ---- pointed dark boots + obsidian toe caps (grounded at Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Robe, [0.105, 0.20, 0.088], [sx * 0.088, -0.085, 0.044], [0, 0, sx * 0.06], null, 0, 'mal_boot');
    shape(Obsidian, [0.078, 0.09, 0.066], [sx * 0.088, -0.172, 0.034], [0, 0, sx * 0.06], (c) => {
      if (c.y < 0) c.x *= 0.68;
    }, 0, 'mal_toecap');
    limb(Obsidian, 4, 0.032, 0.004, [sx * 0.086, -0.2, 0.036], [sx * 0.082, -0.262, 0.018], 'mal_toe');
  }

  // ---- flared floor-length under-robe skirt ----
  ringLoft(Robe, [
    { z: 0.025, rx: 0.315, ry: 0.252 },
    { z: 0.12, rx: 0.295, ry: 0.234 },
    { z: 0.28, rx: 0.248, ry: 0.194 },
    { z: 0.46, rx: 0.202, ry: 0.160 },
    { z: 0.60, rx: 0.174, ry: 0.136 },
    { z: 0.70, rx: 0.152, ry: 0.118 },
  ], 8, false, 'mal_skirt');

  // ragged hem points pooling to the floor
  const hemDeg = [-60, -120, -20, -160, 60, 120];
  for (const deg of hemDeg) {
    const a = (deg * PI) / 180;
    const x = Math.cos(a) * 0.298;
    const y = Math.sin(a) * 0.238;
    cone(Robe, 4, 0.064, 0.0, 0.135, [x, y, 0.070], [PI, 0, 0], 'mal_hem_tatter');
  }

  // ---- violet over-skirt (shorter, jagged peplum layer) ----
  ringLoft(Violet, [
    { z: 0.425, rx: 0.252, ry: 0.176 },
    { z: 0.52, rx: 0.222, ry: 0.160 },
    { z: 0.61, rx: 0.190, ry: 0.142 },
    { z: 0.68, rx: 0.168, ry: 0.128 },
  ], 8, false, 'mal_overskirt');
  const overDeg = [-70, -110, -14, -166];
  for (const deg of overDeg) {
    const a = (deg * PI) / 180;
    const x = Math.cos(a) * 0.243;
    const y = Math.sin(a) * 0.168;
    cone(Violet, 4, 0.046, 0.0, 0.12, [x, y, 0.415], [PI, 0, 0], 'mal_over_tatter');
  }

  // ---- long pointed front tabard with rune trim ----
  const ty = (z) => -0.150 - (0.655 - z) * 0.155;
  const tilt = -Math.atan(0.155);
  const tabPts = [
    [-0.085, ty(0.655), 0.655],
    [0.085, ty(0.655), 0.655],
    [0.105, ty(0.56), 0.56],
    [0.128, ty(0.34), 0.34],
    [0.152, ty(0.118), 0.118],
    [0.0, ty(0.04), 0.04],
    [-0.152, ty(0.118), 0.118],
    [-0.128, ty(0.34), 0.34],
    [-0.105, ty(0.56), 0.56],
  ];
  plate(Violet, tabPts, [0, 0.03, 0], 0, 'mal_tabard');
  const runeOnTab = (mat, size, x, z, dy, name) => box(mat, size, [x, ty(z) + dy, z], [tilt, PI / 4, 0], 0, name);
  // top sigil: obsidian diamond + violet rune gem
  runeOnTab(Obsidian, [0.08, 0.022, 0.08], 0, 0.60, -0.007, 'mal_tab_sigil');
  runeOnTab(Rune, [0.038, 0.02, 0.038], 0, 0.60, -0.015, 'mal_tab_sigil_gem');
  // vertical rune spine
  box(Rune, [0.016, 0.02, 0.10], [0, ty(0.50) - 0.002, 0.50], [tilt, 0, 0], 0, 'mal_tab_line1');
  runeOnTab(Rune, [0.044, 0.02, 0.044], 0, 0.395, -0.008, 'mal_tab_rune_mid');
  box(Rune, [0.016, 0.02, 0.12], [0, ty(0.265) - 0.002, 0.265], [tilt, 0, 0], 0, 'mal_tab_line2');
  // bottom corner + tip runes
  runeOnTab(Rune, [0.028, 0.02, 0.028], 0.108, 0.17, -0.010, 'mal_tab_rune_corner');
  runeOnTab(Rune, [0.028, 0.02, 0.028], -0.108, 0.17, -0.010, 'mal_tab_rune_corner');
  runeOnTab(Rune, [0.034, 0.02, 0.034], 0, 0.085, -0.010, 'mal_tab_rune_tip');

  // ---- lank torso + obsidian belt + bone/rune diamond buckle ----
  ringLoft(Robe, [
    { z: 0.66, rx: 0.155, ry: 0.120 },
    { z: 0.74, rx: 0.174, ry: 0.130 },
    { z: 0.82, rx: 0.196, ry: 0.140 },
    { z: 0.875, rx: 0.140, ry: 0.110 },
  ], 8, false, 'mal_torso');
  ringLoft(Obsidian, [
    { z: 0.646, rx: 0.174, ry: 0.137 },
    { z: 0.692, rx: 0.178, ry: 0.140 },
  ], 8, false, 'mal_belt');
  box(Bone, [0.086, 0.022, 0.086], [0, -0.160, 0.680], [0, PI / 4, 0], 0, 'mal_buckle_bone');
  box(Obsidian, [0.054, 0.02, 0.054], [0, -0.170, 0.680], [0, PI / 4, 0], 0, 'mal_buckle_obs');
  box(Rune, [0.028, 0.02, 0.028], [0, -0.178, 0.680], [0, PI / 4, 0], 0, 'mal_buckle_gem');

  // ---- hooded shoulder mantle: base cowl + violet jagged drooping blades ----
  ringLoft(Robe, [
    { z: 0.795, rx: 0.205, ry: 0.150 },
    { z: 0.845, rx: 0.185, ry: 0.136 },
    { z: 0.895, rx: 0.140, ry: 0.112 },
    { z: 0.928, rx: 0.100, ry: 0.090 },
  ], 8, false, 'mal_mantle_base');
  const blades = [
    [[-0.09, -0.06, 0.918], [-0.288, -0.122, 0.772], [0, 1, 0], 0.15],
    [[0.09, -0.06, 0.918], [0.288, -0.122, 0.772], [0, 1, 0], 0.15],
    [[-0.085, 0.075, 0.915], [-0.205, 0.218, 0.778], [1, 0, 0], 0.14],
    [[0.085, 0.075, 0.915], [0.205, 0.218, 0.778], [1, 0, 0], 0.14],
    [[0, 0.085, 0.915], [0, 0.248, 0.775], [1, 0, 0], 0.17],
  ];
  for (const b of blades) leafPlate(Violet, b[0], b[1], b[2], b[3], 0.026, 'mal_mantle_blade', 0.42);
  // violet chest stole + big bone/obsidian/rune brooch
  leafPlate(Violet, [0, -0.078, 0.918], [0, -0.196, 0.762], [1, 0, 0], 0.16, 0.024, 'mal_chest_stole', 0.42);
  box(Bone, [0.076, 0.024, 0.076], [0, -0.140, 0.874], [-0.645, PI / 4, 0], 0, 'mal_brooch_bone');
  box(Obsidian, [0.048, 0.02, 0.048], [0, -0.149, 0.879], [-0.645, PI / 4, 0], 0, 'mal_brooch_obs');
  box(Rune, [0.026, 0.02, 0.026], [0, -0.157, 0.884], [-0.645, PI / 4, 0], 0, 'mal_brooch_gem');

  // ---- tall jagged collar shards rising behind the hood ----
  for (const sx of [-1, 1]) {
    limb(Robe, 4, 0.078, 0.006, [sx * 0.155, 0.07, 0.895], [sx * 0.30, 0.125, 1.025], 'mal_collar_wing');
    limb(Violet, 4, 0.055, 0.005, [sx * 0.105, 0.10, 0.905], [sx * 0.185, 0.175, 1.045], 'mal_collar_violet');
  }
  limb(Robe, 4, 0.06, 0.005, [0, 0.125, 0.895], [0, 0.215, 0.985], 'mal_collar_back');

  // ---- two-layer tattered cape: long dark under-cape + short violet over-cape ----
  shape(Robe, [0.44, 0.046, 0.72], [0, 0.222, 0.415], [0.19, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.78; else c.x *= 1.0 + c.z * 0.14;
  }, 0.012, 'mal_cape_under');
  for (const p of [[-0.155, 0.292, 0.078], [0.0, 0.298, 0.078], [0.155, 0.292, 0.078], [-0.228, 0.268, 0.11], [0.228, 0.268, 0.11]]) {
    cone(Robe, 4, 0.064, 0.0, p[2] * 2, p, [PI, 0, 0], 'mal_cape_tatter');
  }
  // rune spine on the back of the under-cape
  box(Obsidian, [0.074, 0.022, 0.074], [0, 0.281, 0.30], [0.19, PI / 4, 0], 0, 'mal_cape_sigil');
  box(Rune, [0.036, 0.02, 0.036], [0, 0.291, 0.305], [0.19, PI / 4, 0], 0, 'mal_cape_sigil_gem');
  box(Rune, [0.038, 0.02, 0.038], [0, 0.300, 0.205], [0.19, PI / 4, 0], 0, 'mal_cape_rune_mid');
  box(Rune, [0.028, 0.02, 0.028], [0, 0.312, 0.135], [0.19, PI / 4, 0], 0, 'mal_cape_rune_low');

  shape(Violet, [0.46, 0.04, 0.35], [0, 0.228, 0.63], [0.12, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.78;
  }, 0.012, 'mal_cape_over');
  for (const p of [[-0.145, 0.247, 0.43], [0.0, 0.252, 0.425], [0.145, 0.247, 0.43]]) {
    cone(Violet, 4, 0.058, 0.0, 0.13, p, [PI, 0, 0], 'mal_cape_over_tatter');
  }

  // ---- pointed hood, cowl brow, obsidian diadem ----
  ico(Robe, [0.155, 0.150, 0.132], [0, 0.03, 0.94], null, 2, 'mal_hood');
  limb(Robe, 5, 0.088, 0.032, [0, 0.05, 0.965], [0, 0.19, 1.03], 'mal_hood_peak');
  limb(Robe, 4, 0.032, 0.004, [0, 0.19, 1.03], [0.03, 0.258, 1.016], 'mal_hood_tip');
  shape(Robe, [0.25, 0.115, 0.075], [0, -0.095, 0.998], [-0.32, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.8;
  }, 0.018, 'mal_hood_brow');
  box(Obsidian, [0.175, 0.026, 0.022], [0, -0.146, 1.019], [-0.32, 0, 0], 0, 'mal_diadem');
  box(Rune, [0.04, 0.022, 0.04], [0, -0.162, 1.022], [-0.32, PI / 4, 0], 0, 'mal_diadem_gem');
  for (const sx of [-1, 1]) {
    box(Bone, [0.03, 0.02, 0.03], [sx * 0.066, -0.160, 1.023], [-0.32, PI / 4, 0], 0, 'mal_diadem_stud');
  }

  // ---- gaunt pale face: hollow sockets, green eyes, brows, nose, goatee ----
  ico(Skin, [0.080, 0.068, 0.098], [0, -0.085, 0.925], null, 2, 'mal_face');
  for (const sx of [-1, 1]) {
    ico(Robe, [0.036, 0.018, 0.030], [sx * 0.038, -0.144, 0.94], [0, 0, sx * 0.15], 1, 'mal_socket');
    ico(Soul, [0.017, 0.012, 0.012], [sx * 0.038, -0.158, 0.94], null, 1, 'mal_eye');
    box(Robe, [0.064, 0.018, 0.017], [sx * 0.044, -0.146, 0.969], [0, -sx * 0.40, 0], 0, 'mal_brow');
    ico(Skin, [0.026, 0.028, 0.020], [sx * 0.056, -0.128, 0.916], null, 1, 'mal_cheekbone');
    limb(Violet, 5, 0.050, 0.024, [sx * 0.118, -0.065, 0.975], [sx * 0.150, -0.102, 0.795], 'mal_lappet');
    limb(Bone, 4, 0.018, 0.003, [sx * 0.026, -0.140, 0.860], [sx * 0.052, -0.165, 0.795], 'mal_goatee_side');
  }
  limb(Skin, 4, 0.024, 0.008, [0, -0.140, 0.942], [0, -0.192, 0.903], 'mal_nose');
  ico(Skin, [0.017, 0.019, 0.014], [0, -0.193, 0.901], null, 1, 'mal_nose_tip');
  box(Robe, [0.048, 0.016, 0.011], [0, -0.149, 0.876], null, 0, 'mal_mouth');
  limb(Bone, 5, 0.034, 0.004, [0, -0.146, 0.864], [0, -0.176, 0.758], 'mal_goatee');

  // ---- sleeves with violet cuffs + glowing rune rims ----
  // right arm (-X) grips the staff
  limb(Robe, 6, 0.070, 0.078, [-0.185, 0.0, 0.80], [-0.275, -0.045, 0.70], 'mal_uarm_r');
  limb(Robe, 6, 0.080, 0.094, [-0.275, -0.045, 0.70], [-0.278, -0.176, 0.728], 'mal_fsleeve_r');
  limb(Violet, 6, 0.097, 0.090, [-0.278, -0.160, 0.725], [-0.278, -0.198, 0.730], 'mal_cuff_r');
  limb(Rune, 6, 0.099, 0.098, [-0.278, -0.184, 0.728], [-0.278, -0.191, 0.729], 'mal_cuff_rune_r');
  ico(Skin, [0.048, 0.052, 0.046], [-0.278, -0.202, 0.738], null, 1, 'mal_hand_r');
  for (let i = 0; i < 2; i++) {
    limb(Skin, 4, 0.013, 0.011, [-0.305, -0.214, 0.752 - i * 0.026], [-0.253, -0.223 + i * 0.004, 0.748 - i * 0.026], 'mal_rfinger');
  }
  // left arm (+X) raised, conjuring over open palm
  limb(Robe, 6, 0.068, 0.076, [0.185, 0.0, 0.80], [0.272, -0.05, 0.70], 'mal_uarm_l');
  limb(Robe, 6, 0.078, 0.092, [0.272, -0.05, 0.70], [0.246, -0.202, 0.706], 'mal_fsleeve_l');
  limb(Violet, 6, 0.095, 0.088, [0.256, -0.182, 0.701], [0.239, -0.216, 0.708], 'mal_cuff_l');
  limb(Rune, 6, 0.097, 0.096, [0.247, -0.200, 0.705], [0.243, -0.207, 0.706], 'mal_cuff_rune_l');
  ico(Skin, [0.046, 0.050, 0.040], [0.230, -0.246, 0.718], null, 1, 'mal_hand_l');
  const fBase = [[0.196, -0.269, 0.726], [0.222, -0.275, 0.726], [0.248, -0.275, 0.726], [0.272, -0.269, 0.722]];
  const fTip = [[0.156, -0.302, 0.758], [0.206, -0.314, 0.778], [0.262, -0.312, 0.774], [0.308, -0.294, 0.752]];
  for (let i = 0; i < 4; i++) limb(Skin, 4, 0.013, 0.005, fBase[i], fTip[i], 'mal_finger');
  limb(Skin, 4, 0.013, 0.005, [0.270, -0.249, 0.716], [0.315, -0.257, 0.740], 'mal_thumb');

  // ---- green-violet soul flame conjured above the left palm ----
  ico(Soul, [0.058, 0.054, 0.068], [0.232, -0.324, 0.864], null, 1, 'mal_palm_flame');
  ico(Rune, [0.032, 0.028, 0.042], [0.232, -0.344, 0.855], null, 1, 'mal_palm_core');
  limb(Soul, 5, 0.036, 0.003, [0.232, -0.324, 0.907], [0.246, -0.316, 0.972], 'mal_palm_tip');
  limb(Soul, 4, 0.024, 0.003, [0.198, -0.322, 0.887], [0.168, -0.314, 0.937], 'mal_palm_tongue1');
  limb(Soul, 4, 0.020, 0.003, [0.264, -0.324, 0.889], [0.288, -0.318, 0.931], 'mal_palm_tongue2');
  ico(Soul, [0.017, 0.017, 0.019], [0.316, -0.288, 0.904], null, 1, 'mal_palm_ember1');

  // ---- gnarled obsidian/bone staff cradling the soul flame ----
  const stX = -0.278, stY = -0.205;
  limb(Obsidian, 6, 0.028, 0.024, [-0.293, stY + 0.006, 0.001], [-0.282, stY + 0.002, 0.30], 'mal_staff_shaft1');
  limb(Obsidian, 6, 0.024, 0.022, [-0.282, stY + 0.002, 0.30], [-0.276, stY, 0.60], 'mal_staff_shaft2');
  limb(Obsidian, 6, 0.022, 0.023, [-0.276, stY, 0.60], [-0.274, stY, 0.875], 'mal_staff_shaft3');
  limb(Bone, 6, 0.012, 0.038, [-0.2925, stY + 0.006, 0.0015], [-0.290, stY + 0.005, 0.085], 'mal_staff_ferrule');
  for (const rz of [0.30, 0.70, 0.845]) {
    const rx = -0.282 + (rz - 0.30) * 0.014;
    limb(Bone, 5, 0.037, 0.034, [rx, stY, rz - 0.015], [rx, stY, rz + 0.015], 'mal_staff_ring');
  }
  ico(Bone, [0.052, 0.048, 0.045], [-0.274, stY, 0.878], null, 1, 'mal_staff_knuckle');
  // outer obsidian prongs (two segments each, curving inward over the flame)
  limb(Obsidian, 5, 0.026, 0.019, [-0.292, stY, 0.885], [-0.348, stY, 0.945], 'mal_prong_l1');
  limb(Obsidian, 5, 0.019, 0.004, [-0.348, stY, 0.945], [-0.326, stY, 1.022], 'mal_prong_l2');
  limb(Obsidian, 5, 0.026, 0.019, [-0.256, stY, 0.885], [-0.200, stY, 0.945], 'mal_prong_r1');
  limb(Obsidian, 5, 0.019, 0.004, [-0.200, stY, 0.945], [-0.222, stY, 1.022], 'mal_prong_r2');
  // front bone prong + flanking bone spurs
  limb(Bone, 5, 0.022, 0.015, [-0.274, stY - 0.02, 0.888], [-0.274, stY - 0.068, 0.93], 'mal_prong_f1');
  limb(Bone, 5, 0.015, 0.004, [-0.274, stY - 0.068, 0.93], [-0.274, stY - 0.052, 0.975], 'mal_prong_f2');
  limb(Bone, 4, 0.026, 0.004, [-0.288, stY + 0.005, 0.87], [-0.372, stY + 0.012, 0.905], 'mal_spur_l');
  limb(Bone, 4, 0.024, 0.004, [-0.260, stY + 0.005, 0.87], [-0.180, stY + 0.012, 0.90], 'mal_spur_r');
  // soul flame: green outer body, violet core, tongues, orbiting wisps
  ico(Soul, [0.064, 0.060, 0.082], [-0.274, stY, 0.986], null, 1, 'mal_staff_flame');
  ico(Rune, [0.038, 0.034, 0.054], [-0.274, stY - 0.034, 0.976], null, 1, 'mal_staff_core');
  limb(Soul, 5, 0.036, 0.003, [-0.274, stY, 1.026], [-0.264, stY + 0.006, 1.07], 'mal_staff_flame_tip');
  limb(Soul, 4, 0.024, 0.003, [-0.306, stY, 1.008], [-0.338, stY + 0.005, 1.046], 'mal_staff_tongue_l');
  limb(Soul, 4, 0.022, 0.003, [-0.244, stY - 0.003, 1.008], [-0.214, stY - 0.006, 1.038], 'mal_staff_tongue_r');
  ico(Soul, [0.018, 0.018, 0.020], [-0.354, stY - 0.042, 1.0], null, 1, 'mal_wisp_1');
  limb(Soul, 4, 0.014, 0.002, [-0.354, stY - 0.042, 1.008], [-0.368, stY - 0.054, 1.036], 'mal_wisp_1_tail');
  ico(Soul, [0.014, 0.014, 0.015], [-0.188, stY + 0.032, 1.012], null, 1, 'mal_wisp_2');
  ico(Rune, [0.012, 0.012, 0.013], [-0.30, stY - 0.078, 1.038], null, 1, 'mal_wisp_3');

  // ---- chained grimoire on the left hip ----
  ico(Obsidian, [0.016, 0.022, 0.02], [0.186, -0.004, 0.648], null, 1, 'mal_chain_ring');
  limb(Obsidian, 4, 0.009, 0.009, [0.188, -0.008, 0.632], [0.252, -0.02, 0.588], 'mal_chain1');
  limb(Obsidian, 4, 0.009, 0.009, [0.252, -0.02, 0.588], [0.270, -0.024, 0.572], 'mal_chain2');
  box(Obsidian, [0.044, 0.136, 0.180], [0.270, -0.022, 0.488], [0.05, 0, 0.10], 0, 'mal_grimoire_cover');
  box(Bone, [0.038, 0.142, 0.160], [0.273, -0.022, 0.488], [0.05, 0, 0.10], 0, 'mal_grimoire_pages');
  box(Rune, [0.012, 0.05, 0.05], [0.298, -0.019, 0.492], [PI / 4 + 0.05, 0, 0.10], 0, 'mal_grimoire_sigil');
  box(Rune, [0.012, 0.022, 0.022], [0.300, -0.013, 0.432], [PI / 4 + 0.05, 0, 0.10], 0, 'mal_grimoire_sigil2');
  shape(Violet, [0.04, 0.022, 0.09], [0.272, -0.026, 0.385], [0.05, 0, 0.10], (c) => {
    if (c.z < 0) c.x *= 0.3 + 1.4 * (c.z + 0.5);
  }, 0, 'mal_grimoire_ribbon');

  // ---- bone skull charm on the right hip ----
  limb(Obsidian, 4, 0.007, 0.007, [-0.150, -0.070, 0.655], [-0.166, -0.112, 0.59], 'mal_charm_cord');
  ico(Bone, [0.032, 0.028, 0.034], [-0.168, -0.120, 0.562], null, 1, 'mal_charm_skull');
  for (const sx of [-1, 1]) {
    box(Obsidian, [0.014, 0.012, 0.015], [-0.168 + sx * 0.012, -0.146, 0.566], null, 0, 'mal_charm_eye');
  }
}

// ---------------------------------------------------------------------------
// 2. ZOGZOG — hunched goblin witch-doctor
// ---------------------------------------------------------------------------

function buildZogzog() {
  const Skin = makeMat('ZogSkin', '#7fae44', 0.62, 0.0);
  const Ochre = makeMat('ZogOchre', '#cf9433', 0.80, 0.0);
  const Teal = makeMat('ZogTeal', '#2a8f8a', 0.76, 0.0);
  const Bone = makeMat('ZogBone', '#e4d9ba', 0.58, 0.0);
  const Wood = makeMat('ZogWood', '#5a3f28', 0.84, 0.0);
  const Rust = makeMat('ZogRust', '#b8402f', 0.76, 0.0);
  const Spirit = makeMat('ZogSpirit', '#8ce83f', 0.35, 0.0, '#79d92f', 1.8);

  const PI = Math.PI;

  // ---- big bare clawed goblin feet (grounded at Z=0) ----
  for (const sx of [-1, 1]) {
    shape(Skin, [0.135, 0.205, 0.088], [sx * 0.135, -0.045, 0.044], [0, 0, sx * 0.12], (c) => {
      if (c.y < 0) c.x *= 1.18;
    }, 0.022, 'zog_foot');
    const toeDx = [-0.044, 0.0, 0.044];
    const toeSplay = [-0.02, 0.0, 0.02];
    for (let i = 0; i < 3; i++) {
      const dx = toeDx[i];
      const sp = toeSplay[i];
      const tb = [sx * 0.135 + dx * 0.85, -0.135, 0.040];
      const te = [sx * 0.135 + dx * 1.55 + sx * sp, dx === 0 ? -0.226 : -0.206, 0.030];
      limb(Skin, 4, 0.029, 0.017, tb, te, 'zog_toe');
      limb(Bone, 4, 0.016, 0.002, te, [te[0] + dx * 0.3 + sx * sp * 0.8, te[1] - 0.040, 0.013], 'zog_toeclaw');
    }
    // ochre ankle wraps + rust cords
    limb(Ochre, 5, 0.075, 0.064, [sx * 0.132, -0.022, 0.195], [sx * 0.134, -0.030, 0.082], 'zog_ankle_wrap');
    limb(Rust, 5, 0.074, 0.072, [sx * 0.1325, -0.024, 0.152], [sx * 0.133, -0.027, 0.130], 'zog_ankle_cord');
    // short bowed legs + knees
    limb(Skin, 5, 0.082, 0.064, [sx * 0.118, 0.005, 0.42], [sx * 0.146, -0.03, 0.215], 'zog_thigh');
    ico(Skin, [0.068, 0.068, 0.060], [sx * 0.148, -0.052, 0.22], null, 1, 'zog_knee');
  }

  // ---- ragged ochre skirt with hem tatters, hanging front rags + patches ----
  ringLoft(Ochre, [
    { z: 0.30, rx: 0.205, ry: 0.175 },
    { z: 0.40, rx: 0.205, ry: 0.172 },
    { z: 0.50, rx: 0.192, ry: 0.162 },
    { z: 0.575, rx: 0.172, ry: 0.146 },
  ], 8, false, 'zog_skirt');
  for (const p of [[0.172, -0.105, 0.13], [-0.172, -0.105, 0.115], [0.186, 0.078, 0.14], [-0.186, 0.078, 0.12]]) {
    cone(Ochre, 4, 0.058, 0.0, p[2], [p[0], p[1], 0.305], [PI, 0, 0], 'zog_hem_tatter');
  }
  const taperRag = (c) => {
    const k = Math.min(1.0, 0.18 + 1.64 * (c.z + 0.5));
    c.x *= k;
  };
  shape(Teal, [0.09, 0.026, 0.30], [-0.036, -0.180, 0.27], [-0.09, 0, 0.04], taperRag, 0, 'zog_rag_teal');
  shape(Ochre, [0.078, 0.026, 0.26], [0.030, -0.188, 0.29], [-0.09, 0, -0.03], taperRag, 0, 'zog_rag_ochre');
  shape(Rust, [0.06, 0.024, 0.155], [0.090, -0.178, 0.345], [-0.09, -0.18, 0], taperRag, 0, 'zog_rag_rust');
  // patched squares on the skirt
  box(Teal, [0.095, 0.026, 0.088], [-0.1415, -0.120, 0.46], [0, 0, 2.46], 0, 'zog_patch_teal');
  box(Rust, [0.08, 0.026, 0.075], [0.1197, -0.144, 0.40], [0, 0, 3.674], 0, 'zog_patch_rust');

  // ---- hunched teal-robed torso, exposed green chest V, rust sash ----
  ringLoft(Teal, [
    { z: 0.52, rx: 0.172, ry: 0.145, cy: 0.0 },
    { z: 0.62, rx: 0.192, ry: 0.155, cy: 0.01 },
    { z: 0.72, rx: 0.208, ry: 0.166, cy: 0.03 },
    { z: 0.81, rx: 0.192, ry: 0.156, cy: 0.055 },
    { z: 0.878, rx: 0.126, ry: 0.112, cy: 0.07 },
  ], 8, false, 'zog_torso');
  shape(Skin, [0.16, 0.05, 0.155], [0, -0.132, 0.70], [-0.22, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.72;
  }, 0, 'zog_chest');
  ringLoft(Rust, [
    { z: 0.542, rx: 0.180, ry: 0.153 },
    { z: 0.585, rx: 0.184, ry: 0.156 },
  ], 8, false, 'zog_sash');
  ico(Bone, [0.042, 0.032, 0.040], [0, -0.168, 0.563], null, 1, 'zog_buckle_skull');
  for (const sx of [-1, 1]) {
    box(Wood, [0.016, 0.012, 0.015], [sx * 0.016, -0.198, 0.568], null, 0, 'zog_buckle_eye');
  }

  // ---- layered bone-tooth necklace with red bead + skull charm ----
  for (const sx of [-1, 1]) {
    limb(Wood, 4, 0.010, 0.010, [sx * 0.102, -0.078, 0.822], [0, -0.186, 0.706], 'zog_neck_cord');
  }
  const fangTops = [[0.080, -0.101, 0.792], [0.052, -0.128, 0.764]];
  for (const f of fangTops) {
    for (const sx of [-1, 1]) {
      limb(Bone, 4, 0.017, 0.003, [sx * f[0], f[1] - 0.004, f[2]], [sx * f[0] * 0.94, f[1] - 0.032, f[2] - 0.055], 'zog_fang');
    }
  }
  ico(Rust, [0.024, 0.022, 0.024], [0, -0.194, 0.703], null, 1, 'zog_neck_bead');
  ico(Bone, [0.030, 0.027, 0.030], [0, -0.200, 0.666], null, 1, 'zog_neck_skull');

  // ---- ragged teal back cloak + patches + hem feathers/beads ----
  shape(Teal, [0.42, 0.05, 0.50], [0, 0.208, 0.56], [0.27, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.80; else c.x *= 1.0 + c.z * 0.18;
  }, 0.012, 'zog_cloak');
  for (const p of [[-0.145, 0.272, 0.268, 0.14], [0.0, 0.276, 0.262, 0.15], [0.145, 0.272, 0.274, 0.13]]) {
    cone(Teal, 4, 0.066, 0.0, p[3], [p[0], p[1], p[2]], [PI, 0, 0], 'zog_cloak_tatter');
  }
  box(Ochre, [0.095, 0.024, 0.085], [0.085, 0.264, 0.47], [0.27, 0, 0.16], 0, 'zog_cloak_patch_ochre');
  box(Rust, [0.08, 0.024, 0.07], [-0.10, 0.287, 0.39], [0.27, 0, -0.2], 0, 'zog_cloak_patch_rust');
  // hunched cowl bundle bunched behind the neck
  ico(Teal, [0.155, 0.095, 0.085], [0, 0.145, 0.862], [-0.3, 0, 0], 1, 'zog_cowl_hump');

  // ---- big goblin head: ears, hooked nose, toothy grin, tusks, glowing eyes ----
  ico(Skin, [0.138, 0.132, 0.128], [0, -0.088, 0.862], null, 2, 'zog_head');
  shape(Skin, [0.185, 0.13, 0.078], [0, -0.155, 0.798], [0.08, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.82;
    if (c.y < 0) c.x *= 1.06;
  }, 0, 'zog_jaw');
  // huge leaf-shaped ears with rust inner ears + rings
  for (const sx of [-1, 1]) {
    leafPlate(Skin, [sx * 0.108, -0.075, 0.885], [sx * 0.335, -0.035, 1.0], [0, 0, sx], 0.125, 0.016, 'zog_ear', 0.36);
    leafPlate(Rust, [sx * 0.142, -0.088, 0.898], [sx * 0.298, -0.054, 0.978], [0, 0, sx], 0.068, 0.012, 'zog_ear_inner', 0.36);
  }
  ico(Bone, [0.020, 0.022, 0.018], [0.243, -0.072, 0.888], null, 1, 'zog_ear_ring');
  // toothy grin: dark mouth, upper/lower teeth, lower tusks
  box(Wood, [0.135, 0.03, 0.032], [0, -0.212, 0.822], [0.08, 0, 0], 0, 'zog_mouth');
  for (const x of [-0.051, -0.017, 0.017, 0.051]) {
    box(Bone, [0.02, 0.02, 0.022], [x, -0.222, 0.829], [0.08, 0, 0], 0, 'zog_tooth_up');
  }
  for (const x of [-0.034, 0.034]) {
    box(Bone, [0.02, 0.02, 0.020], [x, -0.221, 0.815], [0.08, 0, 0], 0, 'zog_tooth_low');
  }
  for (const sx of [-1, 1]) {
    limb(Bone, 4, 0.024, 0.004, [sx * 0.082, -0.210, 0.80], [sx * 0.098, -0.230, 0.868], 'zog_tusk');
  }
  // hooked nose
  limb(Skin, 5, 0.036, 0.026, [0, -0.192, 0.884], [0, -0.258, 0.862], 'zog_nose_bridge');
  ico(Skin, [0.036, 0.042, 0.030], [0, -0.270, 0.854], null, 1, 'zog_nose_tip');
  limb(Skin, 4, 0.022, 0.008, [0, -0.272, 0.85], [0, -0.252, 0.822], 'zog_nose_hook');
  // cheekbones, eye sockets, glowing eyes, angled brows
  for (const sx of [-1, 1]) {
    ico(Skin, [0.042, 0.032, 0.032], [sx * 0.088, -0.168, 0.868], null, 1, 'zog_cheek');
    ico(Wood, [0.038, 0.020, 0.032], [sx * 0.056, -0.196, 0.897], [0, 0, sx * 0.15], 1, 'zog_socket');
    ico(Spirit, [0.023, 0.014, 0.017], [sx * 0.056, -0.212, 0.897], [0, sx * 0.3, 0], 1, 'zog_eye');
    box(Wood, [0.082, 0.026, 0.024], [sx * 0.056, -0.196, 0.932], [0.1, -sx * 0.36, 0], 0, 'zog_brow');
  }

  // ---- horned beast-skull mask + quill base + layered feather fan ----
  shape(Bone, [0.195, 0.064, 0.12], [0, -0.152, 0.985], [0.22, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.62; else c.x *= 0.70;
    if (c.z > 0) c.y *= 1.0 - 0.35 * c.z;
  }, 0.016, 'zog_mask');
  for (const sx of [-1, 1]) {
    box(Wood, [0.048, 0.02, 0.036], [sx * 0.036, -0.184, 0.992], [0.22, 0, sx * 0.16], 0, 'zog_mask_socket');
    // curved horns sweeping out from the mask temples
    limb(Bone, 4, 0.040, 0.026, [sx * 0.066, -0.150, 1.004], [sx * 0.146, -0.126, 1.03], 'zog_mask_horn1');
    limb(Bone, 4, 0.026, 0.004, [sx * 0.146, -0.126, 1.03], [sx * 0.186, -0.084, 1.056], 'zog_mask_horn2');
  }
  box(Wood, [0.028, 0.02, 0.03], [0, -0.190, 0.956], [0.22, PI / 4, 0], 0, 'zog_mask_nose');
  for (const x of [-0.042, 0.0, 0.042]) {
    limb(Bone, 4, 0.017, 0.003, [x, -0.182, 0.94], [x, -0.19, 0.906], 'zog_mask_tooth');
  }
  // rust quill bundle base behind the mask (anchors the feather fan to the skull)
  shape(Rust, [0.20, 0.105, 0.08], [0, 0.01, 0.975], [-0.42, 0, 0], (c) => {
    if (c.z > 0) { c.x *= 0.86; c.y *= 0.85; }
  }, 0, 'zog_quill_base');
  // long fan: center rust, inner teal, outer ochre
  leafPlate(Rust, [0, 0.055, 0.995], [0, 0.115, 1.066], [1, 0, 0], 0.10, 0.014, 'zog_feather_c', 0.34);
  leafPlate(Teal, [-0.045, 0.05, 0.988], [-0.165, 0.115, 1.045], [0.9, 0, 0.45], 0.095, 0.013, 'zog_feather_l', 0.36);
  leafPlate(Teal, [0.045, 0.05, 0.988], [0.165, 0.115, 1.045], [0.9, 0, -0.45], 0.095, 0.013, 'zog_feather_r', 0.36);
  leafPlate(Ochre, [-0.07, 0.045, 0.968], [-0.25, 0.10, 1.008], [0.88, 0, 0.48], 0.09, 0.012, 'zog_feather_ll', 0.36);
  leafPlate(Ochre, [0.07, 0.045, 0.968], [0.25, 0.10, 1.008], [0.88, 0, -0.48], 0.09, 0.012, 'zog_feather_rr', 0.36);
  // shorter back accents
  leafPlate(Ochre, [-0.03, 0.05, 0.985], [-0.105, 0.175, 1.05], [0.95, 0, 0.3], 0.07, 0.011, 'zog_feather_b_l', 0.36);
  leafPlate(Rust, [0.03, 0.05, 0.985], [0.105, 0.175, 1.05], [0.95, 0, -0.3], 0.07, 0.011, 'zog_feather_b_r', 0.36);

  // ---- long thin arms: right grips totem, left raised with clawed hand + ember ----
  limb(Skin, 6, 0.058, 0.049, [-0.178, -0.02, 0.785], [-0.272, 0.005, 0.662], 'zog_uarm_r');
  limb(Skin, 6, 0.049, 0.040, [-0.272, 0.005, 0.662], [-0.280, -0.172, 0.706], 'zog_farm_r');
  limb(Ochre, 5, 0.049, 0.045, [-0.279, -0.118, 0.688], [-0.280, -0.168, 0.701], 'zog_wrist_r');
  limb(Rust, 5, 0.051, 0.048, [-0.279, -0.138, 0.693], [-0.2795, -0.153, 0.697], 'zog_wristband_r');
  ico(Skin, [0.048, 0.052, 0.050], [-0.281, -0.198, 0.712], null, 1, 'zog_hand_r');
  for (let i = 0; i < 2; i++) {
    limb(Skin, 4, 0.014, 0.012, [-0.312, -0.222, 0.722 - i * 0.022], [-0.255, -0.230, 0.718 - i * 0.022], 'zog_rfinger');
  }
  limb(Skin, 6, 0.058, 0.049, [0.178, -0.02, 0.785], [0.268, -0.058, 0.688], 'zog_uarm_l');
  limb(Skin, 6, 0.049, 0.040, [0.268, -0.058, 0.688], [0.268, -0.206, 0.752], 'zog_farm_l');
  limb(Ochre, 5, 0.047, 0.044, [0.272, -0.146, 0.729], [0.269, -0.198, 0.748], 'zog_wrist_l');
  limb(Rust, 5, 0.049, 0.046, [0.2715, -0.166, 0.735], [0.2705, -0.183, 0.741], 'zog_wristband_l');
  ico(Skin, [0.047, 0.050, 0.047], [0.266, -0.226, 0.762], null, 1, 'zog_hand_l');
  const fSpec = [
    { b: [0.235, -0.238, 0.778], t: [0.200, -0.280, 0.820], c: [0.189, -0.293, 0.856] },
    { b: [0.266, -0.242, 0.784], t: [0.267, -0.296, 0.836], c: [0.267, -0.309, 0.876] },
    { b: [0.297, -0.238, 0.778], t: [0.326, -0.278, 0.820], c: [0.340, -0.291, 0.854] },
  ];
  for (const f of fSpec) {
    limb(Skin, 4, 0.015, 0.010, f.b, f.t, 'zog_finger');
    limb(Bone, 4, 0.011, 0.002, f.t, f.c, 'zog_fclaw');
  }
  // conjured spirit ember hovering over the clawed palm
  ico(Spirit, [0.046, 0.042, 0.054], [0.274, -0.288, 0.935], null, 1, 'zog_ember');
  limb(Spirit, 5, 0.032, 0.003, [0.274, -0.288, 0.98], [0.288, -0.282, 1.03], 'zog_ember_tip');
  limb(Spirit, 4, 0.022, 0.003, [0.244, -0.286, 0.957], [0.226, -0.282, 0.995], 'zog_ember_tongue');

  // ---- forked totem staff: horned beast skull, spirit flame, hanging charms ----
  limb(Wood, 6, 0.033, 0.028, [-0.302, -0.198, 0.0015], [-0.292, -0.202, 0.32], 'zog_staff_a');
  limb(Wood, 6, 0.028, 0.025, [-0.292, -0.202, 0.32], [-0.282, -0.206, 0.60], 'zog_staff_b');
  limb(Wood, 6, 0.025, 0.024, [-0.282, -0.206, 0.60], [-0.278, -0.206, 0.872], 'zog_staff_c');
  limb(Ochre, 5, 0.040, 0.037, [-0.287, -0.203, 0.44], [-0.285, -0.204, 0.51], 'zog_wrap_a');
  limb(Rust, 5, 0.038, 0.035, [-0.283, -0.205, 0.55], [-0.282, -0.206, 0.59], 'zog_wrap_b');
  // forked prongs cradling the beast skull
  limb(Wood, 5, 0.031, 0.023, [-0.280, -0.206, 0.862], [-0.352, -0.206, 0.938], 'zog_fork_l1');
  limb(Wood, 5, 0.023, 0.008, [-0.352, -0.206, 0.938], [-0.324, -0.206, 1.005], 'zog_fork_l2');
  limb(Wood, 5, 0.031, 0.023, [-0.276, -0.206, 0.862], [-0.202, -0.206, 0.935], 'zog_fork_r1');
  limb(Wood, 5, 0.023, 0.008, [-0.202, -0.206, 0.935], [-0.230, -0.206, 1.002], 'zog_fork_r2');
  // horned beast skull
  ico(Bone, [0.062, 0.066, 0.058], [-0.277, -0.212, 0.945], null, 1, 'zog_beast_skull');
  shape(Bone, [0.072, 0.07, 0.048], [-0.277, -0.252, 0.925], [0.12, 0, 0], (c) => {
    if (c.y < 0) c.x *= 0.7;
    if (c.z < 0) c.x *= 0.8;
  }, 0, 'zog_beast_muzzle');
  for (const sx of [-1, 1]) {
    box(Wood, [0.042, 0.022, 0.032], [-0.277 + sx * 0.031, -0.264, 0.956], [0, -sx * 0.3, 0], 0, 'zog_beast_socket');
    box(Spirit, [0.022, 0.016, 0.016], [-0.277 + sx * 0.031, -0.281, 0.956], [0, PI / 4 - sx * 0.3, 0], 0, 'zog_beast_glow');
    limb(Bone, 4, 0.024, 0.015, [-0.277 + sx * 0.042, -0.208, 0.978], [-0.277 + sx * 0.088, -0.196, 1.004], 'zog_beast_horn1');
    limb(Bone, 4, 0.015, 0.004, [-0.277 + sx * 0.088, -0.196, 1.004], [-0.277 + sx * 0.108, -0.178, 1.034], 'zog_beast_horn2');
  }
  // spirit flame rising out of the beast skull
  ico(Spirit, [0.052, 0.048, 0.060], [-0.277, -0.198, 1.008], null, 1, 'zog_flame');
  limb(Spirit, 5, 0.034, 0.003, [-0.277, -0.198, 1.045], [-0.265, -0.192, 1.068], 'zog_flame_tip');
  limb(Spirit, 4, 0.022, 0.003, [-0.312, -0.196, 1.022], [-0.34, -0.192, 1.05], 'zog_flame_tongue_l');
  limb(Spirit, 4, 0.020, 0.003, [-0.242, -0.196, 1.022], [-0.215, -0.192, 1.046], 'zog_flame_tongue_r');
  // dangling charms: skull + red feather on left prong, teal feather on right
  limb(Wood, 4, 0.008, 0.008, [-0.350, -0.208, 0.935], [-0.350, -0.214, 0.888], 'zog_charm_cord1');
  ico(Bone, [0.032, 0.030, 0.034], [-0.350, -0.216, 0.862], null, 1, 'zog_charm_skull');
  leafPlate(Rust, [-0.352, -0.214, 0.84], [-0.358, -0.224, 0.765], [1, 0, 0], 0.055, 0.011, 'zog_charm_feather_l', 0.36);
  limb(Wood, 4, 0.007, 0.007, [-0.204, -0.210, 0.932], [-0.200, -0.216, 0.89], 'zog_charm_cord2');
  leafPlate(Teal, [-0.200, -0.216, 0.89], [-0.188, -0.228, 0.79], [1, 0, 0], 0.055, 0.011, 'zog_charm_feather_r', 0.36);
}

// ---------------------------------------------------------------------------
// QA stage, finalize/validate/export, contact sheet
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 20;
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
  if (!doExport) {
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - Iterated 4-Angle QA`,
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
];

await buildStage();

// Pass 1: validate every miniature first so all budget/bounds violations are
// reported together (the run rolls back if anything throws).
function partBreakdown() {
  const m = {};
  for (const p of parts) {
    p.data.calc_loop_triangles();
    const n = p.data.loop_triangles.length;
    const key = p.name.replace(/\.\d+$/, '');
    m[key] = (m[key] || 0) + n;
  }
  return JSON.stringify(m);
}

const specErrors = [];
const preStats = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const bd = partBreakdown();
  try {
    const st = await finalizeAndExport(b.key, b.name, false);
    preStats.push({ key: b.key, tris: st.tris, materials: st.materials.length, bounds: st.bounds });
  } catch (e) {
    specErrors.push(String((e && e.message) || e) + ' :: ' + bd);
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
