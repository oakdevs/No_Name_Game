// Baku Psychoscript: builds 5 UNIQUE character-specific tabletop miniatures
// for the Grand Armory + Nightwatch roster (single joined multi-material GLB
// each, <= 2800 tris, <= 7 Principled BSDF materials) and renders a 4-angle
// Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-nightwatch \
//     script --timeout_ms 600000 --root <repo> tools/baku/build_chars_nightwatch.js
//
// Outputs (all face Blender -Y, feet at Z=0, footprint within +-0.42):
//   mini_armory_reaver.glb  (brigand brute, looted heavy axe + rusted scrap armor)   h 0.92..1.08
//   mini_armory_acolyte.glb (scholar-mage, tome + armillary orb, indigo/brass)       h 0.92..1.08
//   mini_seren.glb          (Nightwatch ranger lead, drawn recurve bow + crescent)   h 0.92..1.08
//   mini_draven.glb         (Nightwatch warden lead, lantern-halberd + shield)       h 0.92..1.08
//   mini_veil_queen.glb     (Nightwatch boss, regal crescent-queen + moon staff)     h 1.10..1.22
// QA sheets: /tmp/baku_qa/sheet_mini_<key>.png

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
// Geometry helpers: every part's vertices are baked into world space with an
// identity object transform so joining into the root mesh stays clean.
// ---------------------------------------------------------------------------

let parts = [];

function resetParts() { parts = []; }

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

function TRS(loc, rot, scale) {
  const T = Matrix.Translation(Vector(loc || [0, 0, 0]));
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sx = scale ? scale[0] : 1, sy = scale ? scale[1] : 1, sz = scale ? scale[2] : 1;
  return T.matmul(R).matmul(Matrix.Diagonal([sx, sy, sz, 1]));
}

function localToWorld(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
  return [v.x, v.y, v.z];
}

function frameMatrix(origin, zAxis, xHint) {
  const ez = new Vector(zAxis).normalized();
  let xh = new Vector(xHint || [1, 0, 0]);
  let ey = ez.cross(xh);
  if (ey.length < 1e-4) {
    xh = new Vector([0, 1, 0]);
    ey = ez.cross(xh);
  }
  ey.normalize();
  const ex = ey.cross(ez).normalized();
  return Matrix([
    [ex.x, ey.x, ez.x, origin[0]],
    [ex.y, ey.y, ez.y, origin[1]],
    [ex.z, ey.z, ez.z, origin[2]],
    [0, 0, 0, 1],
  ]);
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
  if (vol < 0) { try { me.flip_normals(); } catch (e) {} }
}

const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };
const dTaperBot = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };

function box(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const m = TRS(loc, rot, size);
  ob.data.transform(m);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Deformed unit cube stretched to `size`; deform(co) edits local [-0.5, 0.5]^3.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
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

// Beam from p1 to p2: width w along local X (xHint), depth h along local Y.
function beam(mat, p1, p2, w, h, bevel, name, xHint) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const mid = a.add(b).div(2);
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], xHint || [1, 0, 0]);
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  ob.data.transform(M.matmul(Matrix.Diagonal([w, h, d.length, 1])));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Tapered limb: radius r1 at p1, r2 at p2.
function limb(mat, p1, p2, r1, r2, sides, name) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides || 6,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], [1, 0, 0]));
  ob.data.update();
  return register(ob, mat, name);
}

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides,
    radius1: r1,
    radius2: r2,
    depth: depth,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const sc = scale || [1, 1, 1];
  ob.data.transform(TRS(loc, rot, [sc[0], sc[1], sc[2]]));
  ob.data.update();
  return register(ob, mat, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot, radii));
  ob.data.update();
  return register(ob, mat, name);
}

// Octahedron / diamond shard: 6 verts, 8 tris.
function octa(mat, radii, loc, rot, name) {
  const [rx, ry, rz] = radii;
  const verts = [[rx, 0, 0], [-rx, 0, 0], [0, ry, 0], [0, -ry, 0], [0, 0, rz], [0, 0, -rz]];
  const faces = [
    [0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4],
    [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5],
  ];
  const me = D.meshes.new(name || 'octa');
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name || 'octa', me);
  C.scene.collection.objects.link(ob);
  ob.data.transform(TRS(loc, rot, [1, 1, 1]));
  ob.data.update();
  return register(ob, mat, name);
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

// Closed lofted solid from rings [{z, rx, ry, cx?, cy?}] (order arbitrary).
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
  const AN = ringIdx[rings.length - 1];
  const cN = verts.length;
  verts.push([rN.cx || 0, rN.cy || 0, rN.z]);
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([AN + s, AN + s2, cN]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name);
}

// Curved band in the XZ plane (depth along Y).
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

// Tube along a 3D polyline.
function tubePolyline(mat, pts, radii, sides, refVec, name) {
  const verts = [];
  const ringIdx = [];
  const n = pts.length;
  const ref = new Vector(refVec || [0, 1, 0]);
  for (let i = 0; i < n; i++) {
    const p = new Vector(pts[i]);
    const prev = new Vector(pts[Math.max(0, i - 1)]);
    const next = new Vector(pts[Math.min(n - 1, i + 1)]);
    const t = next.sub(prev).normalized();
    let u = t.cross(ref);
    if (u.length < 1e-4) u = t.cross(new Vector([1, 0, 0]));
    u.normalize();
    const v = u.cross(t).normalized();
    const rad = Array.isArray(radii) ? radii[i] : radii;
    const base = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      const q = p.add(u.mul(Math.cos(a) * rad)).add(v.mul(Math.sin(a) * rad));
      verts.push([q.x, q.y, q.z]);
    }
    ringIdx.push(base);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  const A0 = ringIdx[0];
  const cap0 = [];
  for (let s = sides - 1; s >= 0; s--) cap0.push(A0 + s);
  faces.push(cap0);
  const AN = ringIdx[n - 1];
  const capN = [];
  for (let s = 0; s < sides; s++) capN.push(AN + s);
  faces.push(capN);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name);
}

// ===========================================================================
// 1. mini_armory_reaver — Grand Armory raider brute: green-skinned orc-ish
//    raider with a fur mantle, rusted armory-forged scrap pauldron + shin
//    plates, a towering looted executioner axe and a hip cleaver.
// ===========================================================================

function buildArmoryReaver() {
  const Skin = makeMat('ReaverSkin', '#7d9a4c', 0.70, 0.0);
  const Rust = makeMat('ReaverRust', '#9c4e2b', 0.58, 0.50);
  const Steel = makeMat('ReaverSteel', '#b8c1cc', 0.28, 0.88);
  const Leather = makeMat('ReaverLeather', '#3d2a1e', 0.88, 0.0);
  const Red = makeMat('ReaverRed', '#a42b27', 0.74, 0.0);
  const Fur = makeMat('ReaverFur', '#9b866e', 0.95, 0.0);
  const Ivory = makeMat('ReaverIvory', '#e8dcc0', 0.55, 0.0);

  // --- legs & heavy boots (rest at Z=0) ---
  for (const sx of [-1, 1]) {
    shape(Leather, [0.165, 0.25, 0.125], [sx * 0.13, -0.03, 0.0625], [0, 0, sx * 0.06], null, 0.028, 'rv_boot');
    shape(Leather, [0.175, 0.185, 0.07], [sx * 0.13, -0.005, 0.15], null, null, 0.02, 'rv_boot_cuff');
    limb(Leather, [sx * 0.13, -0.005, 0.14], [sx * 0.115, 0.0, 0.40], 0.085, 0.098, 6, 'rv_leg');
    shape(Rust, [0.115, 0.055, 0.19], [sx * 0.125, -0.10, 0.255], [-0.05, 0, 0], null, 0.018, 'rv_shin_plate');
    box(Steel, [0.028, 0.028, 0.028], [sx * 0.125, -0.13, 0.32], null, 0, 'rv_shin_rivet');
    ico(Rust, [0.072, 0.062, 0.066], [sx * 0.118, -0.065, 0.395], null, 1, 'rv_knee');
  }
  // --- kilt, red tabard, hip tasset, belt ---
  ringLoft(Leather, [
    { z: 0.36, rx: 0.20, ry: 0.155 },
    { z: 0.43, rx: 0.21, ry: 0.16 },
    { z: 0.47, rx: 0.185, ry: 0.145 },
  ], 8, false, 'rv_kilt');
  shape(Red, [0.155, 0.035, 0.30], [0.02, -0.165, 0.345], [-0.10, 0, 0.05], dTaperBot(0.8, 1), 0.008, 'rv_tabard');
  box(Ivory, [0.12, 0.03, 0.02], [0.023, -0.192, 0.215], [-0.10, 0, 0.05], 0, 'rv_tabard_trim');
  shape(Rust, [0.125, 0.065, 0.19], [0.205, -0.045, 0.40], [0, 0.22, 0.30], dTaperBot(0.8, 0.8), 0.022, 'rv_hip_tasset');
  box(Steel, [0.028, 0.028, 0.028], [0.228, -0.095, 0.44], [0, 0.22, 0.30], 0, 'rv_tasset_rivet');
  shape(Rust, [0.12, 0.06, 0.16], [-0.205, -0.045, 0.405], [0, -0.22, -0.30], dTaperBot(0.8, 0.8), 0.02, 'rv_hip_tasset_l');
  cone(Leather, 8, 0.195, 0.195, 0.06, [0, 0, 0.49], null, 'rv_belt', [1, 0.82, 1]);
  box(Ivory, [0.085, 0.035, 0.07], [0, -0.16, 0.49], null, 0.012, 'rv_buckle');
  ico(Rust, [0.025, 0.02, 0.025], [0, -0.182, 0.49], null, 1, 'rv_buckle_boss');

  // --- broad bare green torso, pecs, crossing harness, fang necklace ---
  shape(Skin, [0.47, 0.275, 0.33], [0, 0, 0.665], null, (c) => {
    if (c.z < 0) { c.x *= 0.68; c.y *= 0.84; } else { c.x *= 1.05; c.y *= 1.0; }
  }, 0.05, 'rv_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.112, 0.064, 0.082], [sx * 0.10, -0.133, 0.725], null, 1, 'rv_pec');
    beam(Leather, [sx * 0.17, -0.148, 0.80], [-sx * 0.15, -0.142, 0.55], 0.058, 0.028, 0, 'rv_strap', [0, 0, 1]);
  }
  cone(Ivory, 4, 0.022, 0.002, 0.062, [0, -0.156, 0.735], [Math.PI, 0, 0], 'rv_fang');
  cone(Ivory, 4, 0.019, 0.002, 0.054, [0.055, -0.152, 0.744], [Math.PI, 0, 0], 'rv_fang');
  cone(Ivory, 4, 0.019, 0.002, 0.054, [-0.055, -0.152, 0.744], [Math.PI, 0, 0], 'rv_fang');

  // --- tan fur mantle across upper back & shoulders ---
  ico(Fur, [0.30, 0.13, 0.105], [0, 0.075, 0.845], null, 1, 'rv_fur_back');
  for (const sx of [-1, 1]) {
    ico(Fur, [0.16, 0.17, 0.11], [sx * 0.22, 0.02, 0.845], null, 1, 'rv_fur_shoulder');
    ico(Fur, [0.115, 0.07, 0.075], [sx * 0.14, -0.10, 0.822], null, 1, 'rv_fur_front');
  }

  // --- big rusted spiked armory pauldron on -X shoulder ---
  shape(Rust, [0.23, 0.27, 0.135], [-0.27, 0.0, 0.885], [0, -0.33, 0], dTaperBot(0.85, 0.9), 0.04, 'rv_pauldron_top');
  shape(Steel, [0.195, 0.25, 0.08], [-0.30, 0.0, 0.80], [0, -0.52, 0], dTaperBot(0.85, 0.9), 0.026, 'rv_pauldron_lame1');
  shape(Rust, [0.16, 0.22, 0.07], [-0.32, 0.0, 0.72], [0, -0.68, 0], dTaperBot(0.85, 0.9), 0.022, 'rv_pauldron_lame2');
  cone(Steel, 4, 0.034, 0.0, 0.125, [-0.30, 0.0, 0.985], [0, -0.82, 0], 'rv_pauldron_spike');
  cone(Steel, 4, 0.03, 0.0, 0.105, [-0.29, -0.085, 0.945], [0, -0.82, 0], 'rv_pauldron_spike');
  cone(Steel, 4, 0.03, 0.0, 0.105, [-0.29, 0.085, 0.945], [0, -0.82, 0], 'rv_pauldron_spike');
  ico(Ivory, [0.024, 0.02, 0.024], [-0.262, -0.132, 0.885], null, 1, 'rv_pauldron_rivet');
  ico(Ivory, [0.024, 0.02, 0.024], [-0.262, 0.132, 0.885], null, 1, 'rv_pauldron_rivet');
  // smaller riveted scrap pauldron on +X shoulder
  shape(Rust, [0.185, 0.23, 0.10], [0.27, 0.0, 0.86], [0, 0.38, 0], dTaperBot(0.85, 0.9), 0.03, 'rv_pauldron_r');
  shape(Steel, [0.125, 0.175, 0.042], [0.278, -0.005, 0.915], [0, 0.38, 0], null, 0.012, 'rv_pauldron_r_plate');
  ico(Ivory, [0.022, 0.02, 0.022], [0.285, -0.095, 0.92], null, 1, 'rv_pauldron_r_rivet');

  // --- head: orc face, tusks, ears, rust helm cap + red topknot crest ---
  limb(Skin, [0, 0, 0.83], [0, -0.02, 0.89], 0.062, 0.058, 6, 'rv_neck');
  ico(Skin, [0.125, 0.118, 0.128], [0, -0.035, 0.935], null, 2, 'rv_head');
  shape(Skin, [0.175, 0.105, 0.095], [0, -0.085, 0.89], null, dTaperBot(0.86, 0.95), 0.028, 'rv_jaw');
  box(Skin, [0.042, 0.05, 0.042], [0, -0.152, 0.93], null, 0.012, 'rv_nose');
  box(Leather, [0.155, 0.035, 0.03], [0, -0.14, 0.978], [0.12, 0, 0], 0, 'rv_brow');
  for (const sx of [-1, 1]) {
    box(Ivory, [0.038, 0.016, 0.024], [sx * 0.057, -0.146, 0.956], [0, 0, sx * 0.12], 0, 'rv_eye');
    box(Leather, [0.015, 0.018, 0.022], [sx * 0.052, -0.153, 0.956], null, 0, 'rv_pupil');
    cone(Ivory, 4, 0.028, 0.003, 0.095, [sx * 0.068, -0.135, 0.925], [0.15, sx * 0.22, 0], 'rv_tusk');
    cone(Skin, 4, 0.035, 0.0, 0.09, [sx * 0.155, -0.02, 0.95], [0, sx * 1.25, 0], 'rv_ear');
  }
  cone(Rust, 8, 0.136, 0.132, 0.045, [0, -0.03, 1.0], null, 'rv_helm_band', [1, 0.94, 1]);
  ico(Rust, [0.123, 0.12, 0.046], [0, -0.02, 1.018], null, 1, 'rv_helm_dome');
  for (const sx of [-1, 1]) {
    ico(Steel, [0.022, 0.02, 0.022], [sx * 0.09, -0.14, 1.0], null, 1, 'rv_helm_rivet');
  }
  shape(Red, [0.06, 0.16, 0.09], [0, 0.03, 0.995], [-0.45, 0, 0], null, 0.016, 'rv_crest1');
  shape(Red, [0.055, 0.15, 0.085], [0, 0.115, 0.972], [-0.95, 0, 0], null, 0.014, 'rv_crest2');
  shape(Red, [0.048, 0.13, 0.075], [0, 0.19, 0.925], [-1.35, 0, 0], null, 0.012, 'rv_crest3');

  // --- +X arm gripping the planted looted heavy axe ---
  const shR = [0.245, 0.0, 0.80];
  const elR = [0.325, -0.085, 0.715];
  const handR = [0.289, -0.187, 0.615];
  limb(Skin, shR, elR, 0.088, 0.072, 6, 'rv_uparm_l');
  ico(Skin, [0.082, 0.078, 0.082], [0.30, -0.055, 0.775], null, 1, 'rv_bicep_l');
  limb(Skin, elR, handR, 0.07, 0.052, 6, 'rv_forearm_l');
  limb(Leather, [elR[0] * 0.55 + handR[0] * 0.45, elR[1] * 0.55 + handR[1] * 0.45, elR[2] * 0.55 + handR[2] * 0.45],
    [elR[0] * 0.1 + handR[0] * 0.9, elR[1] * 0.1 + handR[1] * 0.9, elR[2] * 0.1 + handR[2] * 0.9], 0.068, 0.062, 6, 'rv_bracer_l');
  ico(Skin, [0.06, 0.062, 0.068], handR, null, 1, 'rv_hand_l');

  // --- -X arm raising the looted armory cleaver at the hip ---
  const shL = [-0.245, 0.0, 0.80];
  const elL = [-0.31, -0.065, 0.675];
  const handL = [-0.33, -0.16, 0.53];
  limb(Skin, shL, elL, 0.088, 0.072, 6, 'rv_uparm_r');
  ico(Skin, [0.082, 0.078, 0.082], [-0.285, -0.035, 0.745], null, 1, 'rv_bicep_r');
  limb(Skin, elL, handL, 0.07, 0.052, 6, 'rv_forearm_r');
  limb(Rust, [elL[0] * 0.62 + handL[0] * 0.38, elL[1] * 0.62 + handL[1] * 0.38, elL[2] * 0.62 + handL[2] * 0.38],
    [elL[0] * 0.08 + handL[0] * 0.92, elL[1] * 0.08 + handL[1] * 0.92, elL[2] * 0.08 + handL[2] * 0.92], 0.08, 0.068, 6, 'rv_vambrace_r');
  ico(Rust, [0.05, 0.05, 0.05], [-0.318, -0.095, 0.64], [0, 0.4, 0], 1, 'rv_vambrace_rivet');
  ico(Skin, [0.058, 0.06, 0.064], handL, null, 1, 'rv_hand_r');
  // looted armory cleaver: broad rounded belly blade angled down-forward
  const clC = [-0.335, -0.17, 0.50];
  const clU = [0.028, -0.447, -0.894];
  const clPt = (dx, s) => [clC[0] + dx, clC[1] + clU[1] * s, clC[2] + clU[2] * s];
  const cleaverPts = [
    [-0.062, 0.0], [-0.070, 0.10], [-0.062, 0.24], [-0.032, 0.325],
    [0.012, 0.365], [0.050, 0.30], [0.064, 0.16], [0.060, 0.0],
  ].map(([dx, s]) => clPt(dx, s));
  plate(Steel, cleaverPts, [0, 0.03, 0], 0.008, 'rv_cleaver');
  beam(Rust, [-0.34, -0.196, 0.42], [-0.336, -0.268, 0.31], 0.128, 0.042, 0, 'rv_cleaver_band', [1, 0, 0]);
  ico(Ivory, [0.022, 0.016, 0.022], [-0.392, -0.205, 0.44], null, 1, 'rv_cleaver_rivet');
  beam(Ivory, [-0.34, -0.168, 0.50], [-0.34, -0.148, 0.57], 0.042, 0.042, 0, 'rv_cleaver_grip', [1, 0, 0]);

  // --- planted looted heavy executioner axe on +X ---
  const hBot = [0.315, -0.17, 0.0];
  const hTop = [0.275, -0.20, 0.945];
  limb(Leather, hBot, hTop, 0.028, 0.026, 6, 'rv_haft');
  limb(Steel, [0.313, -0.171, 0.0], [0.308, -0.174, 0.14], 0.036, 0.03, 6, 'rv_ferrule');
  limb(Ivory, [0.293, -0.1875, 0.60], [0.291, -0.1885, 0.63], 0.032, 0.032, 6, 'rv_grip_wrap');
  limb(Ivory, [0.286, -0.192, 0.70], [0.284, -0.193, 0.73], 0.032, 0.032, 6, 'rv_grip_wrap');
  cone(Steel, 4, 0.044, 0.0, 0.105, [0.273, -0.20, 0.995], [0, -0.04, 0], 'rv_haft_spike');
  const H = [0.277, -0.20, 0.855];
  shape(Rust, [0.14, 0.075, 0.15], H, [0, -0.045, 0], null, 0.022, 'rv_axe_socket');
  // big front crescent blade (looted steel)
  const bladePts = [[0.015, 0.085], [0.098, 0.148], [0.137, 0.065], [0.130, -0.045], [0.090, -0.130], [0.015, -0.115]]
    .map(([dx, dz]) => [H[0] + dx, H[1] - 0.03, H[2] + dz]);
  plate(Steel, bladePts, [0, 0.058, 0], 0.008, 'rv_axe_blade');
  // rusty back fluke
  const flukePts = [[-0.01, 0.075], [-0.085, 0.105], [-0.105, 0.02], [-0.075, -0.055], [-0.01, -0.075]]
    .map(([dx, dz]) => [H[0] + dx, H[1] - 0.026, H[2] + dz]);
  plate(Rust, flukePts, [0, 0.05, 0], 0.006, 'rv_axe_fluke');
  ico(Steel, [0.02, 0.012, 0.02], [H[0] + 0.04, H[1] - 0.036, H[2] + 0.045], null, 1, 'rv_axe_rivet');
  ico(Steel, [0.02, 0.012, 0.02], [H[0] + 0.06, H[1] - 0.036, H[2] - 0.03], null, 1, 'rv_axe_rivet');
}

// ===========================================================================
// 2. mini_armory_acolyte — Grand Armory scholar-mage: indigo robes with
//    brass trim & shoulder mantle, violet hair + brass circlet, leather
//    satchel stuffed with scrolls, open brass-bound tome + glowing runes,
//    and a raised brass armillary astrolabe orb.
// ===========================================================================

function buildArmoryAcolyte() {
  const Indigo = makeMat('AcolyteIndigo', '#272b72', 0.78, 0.0);
  const Violet = makeMat('AcolyteViolet', '#6a3fa0', 0.70, 0.0);
  const Brass = makeMat('AcolyteBrass', '#d2a047', 0.32, 0.82);
  const Leather = makeMat('AcolyteLeather', '#5a3a24', 0.82, 0.0);
  const Parchment = makeMat('AcolyteParchment', '#e9dcba', 0.84, 0.0);
  const Skin = makeMat('AcolyteSkin', '#e0ab86', 0.68, 0.0);
  const Glow = makeMat('AcolyteGlow', '#ffb347', 0.28, 0.0, '#ff9f2e', 2.5);

  // --- boots peeking under the robe (Z=0) ---
  for (const sx of [-1, 1]) {
    box(Leather, [0.105, 0.185, 0.085], [sx * 0.085, -0.04, 0.0425], null, 0.022, 'ac_boot');
    box(Brass, [0.088, 0.03, 0.028], [sx * 0.085, -0.12, 0.028], null, 0, 'ac_boot_trim');
  }
  // --- long indigo robe skirt + brass hem ---
  ringLoft(Indigo, [
    { z: 0.03, rx: 0.25, ry: 0.21, cy: 0.005 },
    { z: 0.10, rx: 0.245, ry: 0.205, cy: 0.004 },
    { z: 0.26, rx: 0.21, ry: 0.175, cy: 0.002 },
    { z: 0.42, rx: 0.175, ry: 0.143 },
    { z: 0.55, rx: 0.15, ry: 0.122 },
    { z: 0.60, rx: 0.142, ry: 0.116 },
  ], 10, false, 'ac_skirt');
  ringLoft(Brass, [
    { z: 0.028, rx: 0.256, ry: 0.216, cy: 0.005 },
    { z: 0.058, rx: 0.254, ry: 0.214, cy: 0.005 },
    { z: 0.076, rx: 0.249, ry: 0.21, cy: 0.005 },
  ], 10, false, 'ac_hem');
  // --- violet front placket + brass rune diamonds ---
  shape(Violet, [0.105, 0.032, 0.40], [0, -0.195, 0.28], [-0.22, 0, 0], dTaperBot(0.72, 1), 0.008, 'ac_placket');
  for (const [dz, sz, yy] of [[0.20, 0.036, -0.238], [0.30, 0.044, -0.214], [0.40, 0.036, -0.192]]) {
    box(Brass, [sz, 0.022, sz], [0, yy, dz], [-0.22, Math.PI / 4, 0], 0, 'ac_rune_diamond');
  }
  ico(Glow, [0.018, 0.014, 0.02], [0, -0.232, 0.30], null, 1, 'ac_rune_gem');

  // --- belt, sash, buckle ---
  cone(Leather, 8, 0.155, 0.155, 0.055, [0, 0, 0.585], null, 'ac_belt', [1, 0.82, 1]);
  box(Brass, [0.065, 0.03, 0.058], [0, -0.136, 0.585], null, 0.01, 'ac_buckle');
  ico(Glow, [0.018, 0.014, 0.02], [0, -0.155, 0.585], null, 1, 'ac_buckle_gem');

  // --- torso, violet shoulder mantle with brass rim, clasp ---
  ringLoft(Indigo, [
    { z: 0.60, rx: 0.142, ry: 0.116 },
    { z: 0.70, rx: 0.155, ry: 0.126 },
    { z: 0.79, rx: 0.178, ry: 0.132 },
    { z: 0.835, rx: 0.15, ry: 0.115 },
    { z: 0.86, rx: 0.09, ry: 0.075 },
  ], 8, false, 'ac_torso');
  ringLoft(Violet, [
    { z: 0.90, rx: 0.095, ry: 0.08 },
    { z: 0.875, rx: 0.165, ry: 0.125 },
    { z: 0.82, rx: 0.235, ry: 0.16 },
    { z: 0.775, rx: 0.27, ry: 0.178 },
  ], 10, false, 'ac_mantle');
  cone(Brass, 10, 0.274, 0.268, 0.028, [0, 0, 0.768], null, 'ac_mantle_trim', [1, 0.66, 1]);
  ico(Brass, [0.04, 0.028, 0.045], [0, -0.115, 0.86], null, 1, 'ac_clasp');
  ico(Glow, [0.02, 0.016, 0.024], [0, -0.14, 0.86], null, 1, 'ac_clasp_gem');
  // high scholar collar behind head
  shape(Violet, [0.20, 0.04, 0.11], [0, 0.07, 0.915], [0.18, 0, 0], null, 0.012, 'ac_collar');
  box(Brass, [0.205, 0.044, 0.022], [0, 0.055, 0.965], [0.18, 0, 0], 0, 'ac_collar_trim');

  // --- short indigo back cloak with brass hem ---
  shape(Indigo, [0.32, 0.045, 0.44], [0, 0.165, 0.57], [0.14, 0, 0], dTaperTop(0.85, 1), 0.012, 'ac_back_cloak');
  box(Brass, [0.30, 0.048, 0.03], [0, 0.195, 0.357], [0.14, 0, 0], 0, 'ac_back_cloak_trim');

  // --- satchel on +X hip with scrolls, strap across chest ---
  shape(Leather, [0.15, 0.10, 0.16], [0.205, -0.045, 0.475], [0, 0.12, 0.32], null, 0.028, 'ac_satchel');
  shape(Leather, [0.155, 0.035, 0.09], [0.19, -0.098, 0.505], [0.15, 0.12, 0.32], null, 0.012, 'ac_satchel_flap');
  box(Brass, [0.038, 0.024, 0.042], [0.205, -0.125, 0.497], [0.15, 0.12, 0.32], 0, 'ac_satchel_buckle');
  limb(Parchment, [0.175, -0.02, 0.52], [0.205, -0.005, 0.68], 0.028, 0.028, 6, 'ac_scroll');
  ico(Brass, [0.03, 0.03, 0.02], [0.204, -0.005, 0.678], null, 1, 'ac_scroll_cap');
  limb(Parchment, [0.24, -0.02, 0.52], [0.28, -0.03, 0.66], 0.025, 0.025, 6, 'ac_scroll');
  ico(Brass, [0.027, 0.027, 0.018], [0.279, -0.03, 0.658], null, 1, 'ac_scroll_cap');
  beam(Leather, [0.20, -0.095, 0.82], [-0.11, -0.132, 0.60], 0.05, 0.026, 0, 'ac_satchel_strap', [0, 0, 1]);

  // --- +X arm cradling the open tome ---
  const shA = [0.195, 0.0, 0.80], elA = [0.275, -0.055, 0.70], wrA = [0.16, -0.205, 0.70];
  limb(Indigo, shA, elA, 0.065, 0.058, 6, 'ac_uarm_l');
  limb(Indigo, elA, wrA, 0.058, 0.085, 6, 'ac_farm_l');
  limb(Brass, [elA[0] + (wrA[0] - elA[0]) * 0.80, elA[1] + (wrA[1] - elA[1]) * 0.80, 0.70],
    [elA[0] + (wrA[0] - elA[0]) * 0.95, elA[1] + (wrA[1] - elA[1]) * 0.95, 0.70], 0.09, 0.088, 8, 'ac_cuff_l');
  limb(Parchment, [elA[0] + (wrA[0] - elA[0]) * 0.98, elA[1] + (wrA[1] - elA[1]) * 0.98, 0.70],
    [wrA[0] + 0.01, wrA[1] - 0.01, 0.70], 0.072, 0.076, 8, 'ac_cuff_inner');
  ico(Skin, [0.04, 0.04, 0.046], [0.145, -0.228, 0.698], null, 1, 'ac_hand_l');

  // open brass-bound tome (held tilted toward the camera)
  const BC = [0.035, -0.262, 0.69];
  const pitch = 0.95;
  box(Leather, [0.032, 0.215, 0.038], localToWorld(BC, [pitch, 0, 0.06], [0, 0, -0.018]), [pitch, 0, 0.06], 0, 'ac_book_spine');
  box(Brass, [0.052, 0.228, 0.03], localToWorld(BC, [pitch, 0, 0.06], [0, 0, -0.026]), [pitch, 0, 0.06], 0, 'ac_book_spine_band');
  for (const sx of [-1, 1]) {
    const halfRot = [pitch, sx * 0.20, 0.06];
    box(Leather, [0.155, 0.205, 0.026], localToWorld(BC, halfRot, [sx * 0.078, 0, -0.012]), halfRot, 0.006, 'ac_book_cover');
    box(Parchment, [0.14, 0.19, 0.032], localToWorld(BC, halfRot, [sx * 0.076, 0, 0.014]), halfRot, 0, 'ac_book_pages');
    box(Brass, [0.024, 0.21, 0.042], localToWorld(BC, halfRot, [sx * 0.152, 0, -0.010]), halfRot, 0, 'ac_book_corner');
    box(Glow, [0.082, 0.032, 0.008], localToWorld(BC, halfRot, [sx * 0.078, 0.035, 0.036]), halfRot, 0, 'ac_page_glyph');
    box(Glow, [0.056, 0.024, 0.008], localToWorld(BC, halfRot, [sx * 0.078, -0.045, 0.036]), halfRot, 0, 'ac_page_glyph');
  }
  octa(Glow, [0.03, 0.018, 0.05], [0.035, -0.30, 0.86], [0, 0.3, 0.2], 'ac_rune');
  ico(Glow, [0.014, 0.014, 0.014], [0.105, -0.282, 0.822], null, 1, 'ac_mote');
  ico(Glow, [0.012, 0.012, 0.012], [-0.03, -0.30, 0.80], null, 1, 'ac_mote');

  // --- -X arm raising the brass armillary astrolabe ---
  const shB = [-0.195, 0.0, 0.80], elB = [-0.285, -0.06, 0.72], wrB = [-0.30, -0.145, 0.855];
  limb(Indigo, shB, elB, 0.065, 0.058, 6, 'ac_uarm_r');
  limb(Indigo, elB, wrB, 0.058, 0.08, 6, 'ac_farm_r');
  limb(Brass, [elB[0] + (wrB[0] - elB[0]) * 0.82, elB[1] + (wrB[1] - elB[1]) * 0.82, elB[2] + (wrB[2] - elB[2]) * 0.82],
    [elB[0] + (wrB[0] - elB[0]) * 0.97, elB[1] + (wrB[1] - elB[1]) * 0.97, elB[2] + (wrB[2] - elB[2]) * 0.97], 0.086, 0.082, 8, 'ac_cuff_r');
  ico(Skin, [0.04, 0.04, 0.045], [-0.30, -0.158, 0.872], null, 1, 'ac_hand_r');
  const AC = [-0.295, -0.175, 0.955];
  arc(Brass, 8, 0.088, 0.02, 0.026, AC, 0, 2 * Math.PI, 'ac_astrolabe_ring', 0);
  beam(Brass, [AC[0] - 0.078, AC[1] + 0.006, AC[2] - 0.078], [AC[0] + 0.078, AC[1] - 0.006, AC[2] + 0.078], 0.016, 0.018, 0, 'ac_astrolabe_band', [0, 1, 0]);
  beam(Brass, [AC[0], AC[1] - 0.084, AC[2]], [AC[0], AC[1] + 0.084, AC[2]], 0.02, 0.016, 0, 'ac_astrolabe_band', [1, 0, 0]);
  ico(Glow, [0.042, 0.042, 0.042], AC, null, 2, 'ac_astrolabe_orb');
  ico(Glow, [0.013, 0.013, 0.013], [-0.362, -0.162, 1.0], null, 1, 'ac_mote');
  ico(Glow, [0.012, 0.012, 0.012], [-0.232, -0.20, 1.02], null, 1, 'ac_mote');

  // --- head: warm face, glowing eyes, violet hair, brass circlet ---
  limb(Skin, [0, 0, 0.855], [0, -0.01, 0.905], 0.036, 0.034, 6, 'ac_neck');
  ico(Skin, [0.096, 0.093, 0.102], [0, -0.035, 0.945], null, 2, 'ac_face');
  ico(Skin, [0.017, 0.02, 0.02], [0, -0.128, 0.938], null, 1, 'ac_nose');
  for (const sx of [-1, 1]) {
    box(Leather, [0.044, 0.014, 0.024], [sx * 0.037, -0.12, 0.956], [0, 0, sx * 0.1], 0, 'ac_eye_socket');
    ico(Glow, [0.012, 0.008, 0.013], [sx * 0.037, -0.13, 0.957], null, 1, 'ac_eye');
    box(Violet, [0.042, 0.016, 0.014], [sx * 0.038, -0.118, 0.982], [0, 0, -sx * 0.12], 0, 'ac_brow');
  }
  box(Leather, [0.028, 0.01, 0.01], [0, -0.123, 0.91], null, 0, 'ac_lip');
  ico(Violet, [0.112, 0.108, 0.108], [0, 0.022, 0.955], null, 2, 'ac_hair');
  shape(Violet, [0.15, 0.05, 0.042], [0, -0.086, 1.004], [-0.2, 0, 0], null, 0.012, 'ac_fringe');
  for (const sx of [-1, 1]) {
    limb(Violet, [sx * 0.09, -0.055, 0.985], [sx * 0.105, -0.08, 0.86], 0.034, 0.022, 6, 'ac_lock');
  }
  // long side braid over -X shoulder with brass bead
  limb(Violet, [-0.105, -0.05, 0.9], [-0.125, -0.135, 0.76], 0.036, 0.02, 6, 'ac_braid');
  ico(Brass, [0.028, 0.028, 0.028], [-0.122, -0.125, 0.795], null, 1, 'ac_braid_bead');
  limb(Violet, [-0.126, -0.135, 0.755], [-0.135, -0.15, 0.69], 0.022, 0.0, 6, 'ac_braid_tip');
  // brass circlet arch + glowing brow gem
  arc(Brass, 5, 0.08, 0.02, 0.026, [0, -0.105, 0.955], 2 * Math.PI * (15 / 360), 2 * Math.PI * (165 / 360), 'ac_circlet', 0);
  ico(Glow, [0.022, 0.014, 0.028], [0, -0.132, 1.0], null, 1, 'ac_circlet_gem');
  for (const sx of [-1, 1]) {
    ico(Brass, [0.02, 0.02, 0.02], [sx * 0.076, -0.112, 0.974], null, 1, 'ac_circlet_stud');
  }
}

// ===========================================================================
// 3. mini_seren — Nightwatch lead ranger: deep navy billowing hooded cloak
//    with violet lining, silver-white hair, silver crescent pin, drawn
//    recurve moon-bow with glowing cyan string/arrow and back quiver.
// ===========================================================================

function buildSeren() {
  const Navy = makeMat('SerenNavy', '#1a2444', 0.80, 0.0);
  const Violet = makeMat('SerenViolet', '#3f2c6b', 0.74, 0.0);
  const Silver = makeMat('SerenSilver', '#d5dce8', 0.32, 0.74);
  const Hair = makeMat('SerenHair', '#dfe2ea', 0.60, 0.0);
  const Skin = makeMat('SerenSkin', '#e3b393', 0.68, 0.0);
  const Leather = makeMat('SerenLeather', '#47321f', 0.84, 0.0);
  const Cyan = makeMat('SerenCyan', '#86ecff', 0.25, 0.0, '#7fe6ff', 2.6);

  // --- boots & legs (Z=0) ---
  for (const sx of [-1, 1]) {
    shape(Leather, [0.108, 0.21, 0.095], [sx * 0.10, -0.035, 0.0475], [0, 0, sx * 0.08], null, 0.022, 'sr_boot');
    shape(Silver, [0.095, 0.055, 0.045], [sx * 0.103, -0.135, 0.035], [0, 0, sx * 0.08], null, 0.012, 'sr_toecap');
    shape(Navy, [0.12, 0.145, 0.055], [sx * 0.098, -0.005, 0.125], [0, 0, sx * 0.08], null, 0.014, 'sr_boot_cuff');
    limb(Violet, [sx * 0.098, 0.0, 0.11], [sx * 0.088, 0.0, 0.38], 0.058, 0.074, 6, 'sr_leg');
  }
  // --- tunic skirt + front tabard + belt ---
  ringLoft(Navy, [
    { z: 0.40, rx: 0.17, ry: 0.14 },
    { z: 0.48, rx: 0.16, ry: 0.13 },
    { z: 0.54, rx: 0.15, ry: 0.12 },
    { z: 0.58, rx: 0.142, ry: 0.114 },
  ], 8, false, 'sr_skirt');
  shape(Navy, [0.115, 0.03, 0.24], [0, -0.138, 0.45], [-0.10, 0, 0], dTaperBot(0.75, 1), 0.006, 'sr_tabard');
  box(Silver, [0.085, 0.032, 0.028], [0, -0.155, 0.34], [-0.10, 0, 0], 0, 'sr_tabard_trim');
  cone(Leather, 8, 0.152, 0.152, 0.05, [0, 0, 0.568], null, 'sr_belt', [1, 0.82, 1]);
  box(Silver, [0.055, 0.026, 0.05], [0, -0.13, 0.568], null, 0.008, 'sr_buckle');
  shape(Leather, [0.08, 0.06, 0.09], [0.145, -0.085, 0.505], [0, 0, 0.3], null, 0.015, 'sr_pouch');

  // --- torso, chest strap, violet scarf cowl ---
  ringLoft(Navy, [
    { z: 0.58, rx: 0.14, ry: 0.112 },
    { z: 0.66, rx: 0.148, ry: 0.118 },
    { z: 0.75, rx: 0.172, ry: 0.126 },
    { z: 0.80, rx: 0.145, ry: 0.112 },
    { z: 0.825, rx: 0.09, ry: 0.08 },
  ], 8, false, 'sr_torso');
  beam(Leather, [0.15, -0.132, 0.79], [-0.10, -0.132, 0.60], 0.05, 0.026, 0, 'sr_strap', [0, 0, 1]);
  ico(Silver, [0.018, 0.016, 0.018], [0.03, -0.146, 0.695], null, 1, 'sr_strap_stud');
  ringLoft(Violet, [
    { z: 0.795, rx: 0.19, ry: 0.148 },
    { z: 0.835, rx: 0.175, ry: 0.14 },
    { z: 0.87, rx: 0.115, ry: 0.10 },
    { z: 0.885, rx: 0.085, ry: 0.075 },
  ], 8, false, 'sr_scarf');
  // silver crescent pin + cyan star mote on the scarf
  arc(Silver, 5, 0.05, 0.024, 0.024, [0, -0.15, 0.815], 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'sr_crescent_pin', 0);
  ico(Cyan, [0.02, 0.016, 0.02], [0.058, -0.162, 0.828], null, 1, 'sr_pin_star');

  // --- navy shoulder capelet with violet under-trim ---
  ringLoft(Navy, [
    { z: 0.845, rx: 0.105, ry: 0.09 },
    { z: 0.805, rx: 0.19, ry: 0.14 },
    { z: 0.765, rx: 0.245, ry: 0.165 },
    { z: 0.74, rx: 0.265, ry: 0.175 },
  ], 10, false, 'sr_capelet');
  cone(Violet, 10, 0.267, 0.262, 0.022, [0, 0, 0.733], null, 'sr_capelet_trim', [1, 0.66, 1]);

  // --- wind-swept navy cloak panels (violet lining, silver hem, tatters) ---
  shape(Navy, [0.43, 0.055, 0.32], [0.03, 0.17, 0.69], [0.12, 0, 0.06], dTaperTop(0.82, 1), 0.014, 'sr_cloak1');
  shape(Navy, [0.47, 0.06, 0.35], [0.09, 0.215, 0.47], [0.15, 0, 0.11], dTaperTop(0.88, 1), 0.014, 'sr_cloak2');
  shape(Navy, [0.43, 0.055, 0.25], [0.16, 0.245, 0.26], [0.16, 0, 0.17], dTaperTop(0.9, 1), 0.012, 'sr_cloak3');
  box(Silver, [0.425, 0.058, 0.03], [0.157, 0.264, 0.146], [0.16, 0, 0.17], 0, 'sr_cloak_trim');
  for (const sx of [-1, 1]) {
    shape(Violet, [0.06, 0.05, 0.30], [sx * 0.17, 0.145, 0.52], [0.12, 0, -sx * 0.12], null, 0.012, 'sr_cloak_lining');
  }
  cone(Navy, 4, 0.065, 0.0, 0.15, [-0.03, 0.265, 0.13], [Math.PI, 0, 0.17], 'sr_cloak_tatter');
  cone(Navy, 4, 0.065, 0.0, 0.15, [0.10, 0.27, 0.12], [Math.PI, 0, 0.17], 'sr_cloak_tatter');
  cone(Navy, 4, 0.06, 0.0, 0.14, [0.23, 0.265, 0.15], [Math.PI, 0, 0.17], 'sr_cloak_tatter');

  // --- back quiver with silver fletched arrows ---
  limb(Leather, [0.11, 0.175, 0.42], [0.235, 0.21, 0.80], 0.052, 0.062, 8, 'sr_quiver');
  limb(Silver, [0.228, 0.208, 0.775], [0.238, 0.211, 0.815], 0.068, 0.068, 8, 'sr_quiver_rim');
  limb(Silver, [0.157, 0.187, 0.585], [0.162, 0.188, 0.61], 0.061, 0.061, 8, 'sr_quiver_band');
  limb(Silver, [0.225, 0.205, 0.79], [0.255, 0.225, 0.94], 0.007, 0.007, 4, 'sr_arrow');
  box(Cyan, [0.025, 0.012, 0.05], [0.251, 0.222, 0.918], [0.25, 0, 0.3], 0, 'sr_fletch');
  limb(Silver, [0.20, 0.195, 0.79], [0.205, 0.20, 0.95], 0.007, 0.007, 4, 'sr_arrow');
  box(Cyan, [0.025, 0.012, 0.05], [0.204, 0.20, 0.928], [0.1, 0, 0.35], 0, 'sr_fletch');
  limb(Silver, [0.245, 0.20, 0.78], [0.295, 0.205, 0.92], 0.007, 0.007, 4, 'sr_arrow');
  box(Cyan, [0.025, 0.012, 0.05], [0.288, 0.204, 0.901], [0.15, 0, 0.2], 0, 'sr_fletch');

  // --- shoulder guards ---
  shape(Navy, [0.12, 0.155, 0.06], [-0.235, -0.005, 0.82], [0, -0.35, 0], null, 0.016, 'sr_guard_l');
  ico(Silver, [0.028, 0.026, 0.026], [-0.238, -0.08, 0.833], null, 1, 'sr_guard_stud');
  shape(Navy, [0.125, 0.16, 0.062], [0.228, 0.005, 0.822], [0, 0.35, 0], null, 0.018, 'sr_guard_r');
  shape(Silver, [0.09, 0.12, 0.025], [0.235, 0.005, 0.854], [0, 0.35, 0], null, 0.008, 'sr_guard_r_plate');

  // --- arms: -X extends the bow, +X draws the string to cheek/jaw ---
  const shBow = [-0.19, 0.0, 0.78], elBow = [-0.245, -0.11, 0.705], handBow = [-0.225, -0.262, 0.66];
  limb(Navy, shBow, elBow, 0.06, 0.054, 6, 'sr_uarm_bow');
  limb(Leather, elBow, [-0.225, -0.24, 0.662], 0.052, 0.042, 6, 'sr_bracer_bow');
  ico(Silver, [0.05, 0.048, 0.03], [-0.236, -0.19, 0.682], [0.5, 0, 0], 1, 'sr_bracer_stud');
  ico(Leather, [0.045, 0.05, 0.05], handBow, null, 1, 'sr_hand_bow');
  const shDraw = [0.19, 0.0, 0.78], elDraw = [0.27, -0.12, 0.75], handDraw = [-0.035, -0.165, 0.675];
  limb(Navy, shDraw, elDraw, 0.062, 0.055, 6, 'sr_uarm_draw');
  limb(Leather, elDraw, [-0.01, -0.16, 0.678], 0.055, 0.043, 6, 'sr_bracer_draw');
  ico(Silver, [0.018, 0.018, 0.018], [0.12, -0.155, 0.71], null, 1, 'sr_bracer_stud');
  ico(Leather, [0.045, 0.05, 0.05], handDraw, null, 1, 'sr_hand_draw');

  // --- drawn silver recurve moon-bow + cyan string + nocked glowing arrow ---
  const bx = -0.225;
  const bowPts = [
    [bx, -0.125, 0.315], [bx, -0.20, 0.365], [bx, -0.242, 0.45], [bx, -0.268, 0.555],
    [bx, -0.278, 0.66], [bx, -0.268, 0.765], [bx, -0.242, 0.87], [bx, -0.20, 0.955],
    [bx, -0.125, 1.005],
  ];
  tubePolyline(Silver, bowPts, [0.012, 0.02, 0.024, 0.022, 0.03, 0.022, 0.024, 0.02, 0.012], 4, [1, 0, 0], 'sr_bow');
  limb(Leather, [bx, -0.277, 0.605], [bx, -0.277, 0.715], 0.033, 0.033, 6, 'sr_bow_grip');
  cone(Silver, 6, 0.036, 0.034, 0.022, [bx, -0.277, 0.592], null, 'sr_bow_collar');
  cone(Silver, 6, 0.036, 0.034, 0.022, [bx, -0.277, 0.728], null, 'sr_bow_collar');
  ico(Silver, [0.024, 0.022, 0.03], [bx, -0.125, 0.315], null, 1, 'sr_bow_tip');
  ico(Silver, [0.024, 0.022, 0.03], [bx, -0.125, 1.005], null, 1, 'sr_bow_tip');
  const nock = [-0.052, -0.168, 0.675];
  limb(Cyan, [bx, -0.125, 0.995], nock, 0.0065, 0.0065, 4, 'sr_string');
  limb(Cyan, [bx, -0.125, 0.325], nock, 0.0065, 0.0065, 4, 'sr_string');
  const ad = [-0.173, -0.11, -0.015];
  const alen = Math.hypot(ad[0], ad[1], ad[2]);
  const ah = [ad[0] / alen, ad[1] / alen, ad[2] / alen];
  const ap = (t) => [nock[0] + ah[0] * t, nock[1] + ah[1] * t, nock[2] + ah[2] * t];
  limb(Silver, ap(0.025), ap(0.30), 0.008, 0.008, 4, 'sr_arrow_shaft');
  limb(Cyan, ap(0.285), ap(0.385), 0.026, 0.0, 4, 'sr_arrowhead');
  const angZ = Math.atan2(ah[1], ah[0]);
  const fl = ap(0.06);
  box(Cyan, [0.075, 0.013, 0.032], [fl[0], fl[1], fl[2]], [0, 0, angZ], 0, 'sr_fletch');
  box(Cyan, [0.075, 0.032, 0.013], [fl[0], fl[1], fl[2]], [0, 0, angZ], 0, 'sr_fletch');

  // --- head: face, cyan eyes, silver hair, navy hood with thick rim ---
  limb(Skin, [0, 0, 0.83], [0, -0.01, 0.88], 0.036, 0.034, 6, 'sr_neck');
  ico(Skin, [0.092, 0.09, 0.10], [0, -0.05, 0.915], null, 2, 'sr_face');
  box(Skin, [0.02, 0.022, 0.024], [0, -0.138, 0.905], null, 0.006, 'sr_nose');
  box(Violet, [0.028, 0.01, 0.011], [0, -0.134, 0.888], null, 0, 'sr_lip');
  for (const sx of [-1, 1]) {
    box(Navy, [0.036, 0.014, 0.018], [sx * 0.036, -0.13, 0.926], [0, 0, sx * 0.1], 0, 'sr_eye');
    ico(Cyan, [0.012, 0.008, 0.013], [sx * 0.036, -0.138, 0.927], null, 1, 'sr_eye_glint');
    box(Silver, [0.04, 0.012, 0.01], [sx * 0.036, -0.127, 0.945], [0, 0, -sx * 0.15], 0, 'sr_brow');
  }
  shape(Hair, [0.155, 0.06, 0.05], [0, -0.09, 0.976], [-0.18, 0, 0], null, 0.014, 'sr_fringe');
  shape(Hair, [0.06, 0.05, 0.08], [-0.034, -0.112, 0.955], [-0.1, 0, -0.3], null, 0.012, 'sr_fringe_side');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.085, -0.075, 0.965], [sx * 0.098, -0.10, 0.83], 0.036, 0.022, 6, 'sr_lock');
  }
  limb(Hair, [-0.085, -0.09, 0.94], [-0.10, -0.152, 0.765], 0.04, 0.022, 6, 'sr_braid');
  ico(Silver, [0.026, 0.024, 0.02], [-0.098, -0.142, 0.80], null, 1, 'sr_braid_tie');
  ico(Navy, [0.145, 0.146, 0.135], [0, 0.022, 0.935], null, 2, 'sr_hood');
  cone(Navy, 5, 0.078, 0.0, 0.11, [0, 0.07, 1.0], [-0.55, 0, 0], 'sr_hood_peak');
  arc(Navy, 7, 0.122, 0.042, 0.085, [0, -0.045, 0.925], 2 * Math.PI * (18 / 360), 2 * Math.PI * (162 / 360), 'sr_hood_rim', 0);
  for (const sx of [-1, 1]) {
    ico(Silver, [0.026, 0.024, 0.026], [sx * 0.118, -0.075, 0.955], null, 1, 'sr_hood_clasp');
  }
}

// ===========================================================================
// 4. mini_draven — Nightwatch lead lantern warden: dark teal cloak & mantle,
//    slate/steel plate with brass & amber trim, bare head with brown hair
//    and beard, round lantern-boss shield on -X, tall lantern-halberd on +X.
// ===========================================================================

function buildDraven() {
  const Teal = makeMat('DravenTeal', '#1c4c56', 0.78, 0.0);
  const Slate = makeMat('DravenSlate', '#3d4f5e', 0.46, 0.62);
  const Steel = makeMat('DravenSteel', '#a9b7c7', 0.28, 0.88);
  const Brass = makeMat('DravenBrass', '#c9953c', 0.34, 0.80);
  const Leather = makeMat('DravenLeather', '#4a3321', 0.85, 0.0);
  const Amber = makeMat('DravenAmber', '#ffc14a', 0.30, 0.0, '#ffb638', 4.2);
  const Skin = makeMat('DravenSkin', '#c88e66', 0.70, 0.0);

  // --- boots & greaves (Z=0) ---
  for (const sx of [-1, 1]) {
    shape(Slate, [0.145, 0.24, 0.115], [sx * 0.115, -0.03, 0.0575], [0, 0, sx * 0.05], null, 0.026, 'dr_boot');
    box(Steel, [0.11, 0.06, 0.052], [sx * 0.115, -0.143, 0.05], [0, 0, sx * 0.05], 0, 'dr_toecap');
    limb(Slate, [sx * 0.115, 0.0, 0.11], [sx * 0.105, 0.0, 0.40], 0.082, 0.092, 6, 'dr_greave');
    box(Steel, [0.085, 0.04, 0.21], [sx * 0.11, -0.088, 0.26], [-0.05, 0, 0], 0, 'dr_shin_plate');
    ico(Steel, [0.078, 0.072, 0.07], [sx * 0.105, -0.065, 0.41], null, 1, 'dr_knee');
    ico(Brass, [0.026, 0.02, 0.026], [sx * 0.105, -0.13, 0.41], null, 1, 'dr_knee_stud');
  }
  // --- faulds, teal tabard, side tassets, belt ---
  ringLoft(Slate, [
    { z: 0.385, rx: 0.235, ry: 0.185 },
    { z: 0.44, rx: 0.225, ry: 0.178 },
    { z: 0.49, rx: 0.20, ry: 0.158 },
    { z: 0.52, rx: 0.19, ry: 0.15 },
  ], 8, false, 'dr_faulds');
  shape(Teal, [0.15, 0.035, 0.36], [0, -0.19, 0.365], [-0.11, 0, 0], dTaperBot(0.8, 1), 0.01, 'dr_tabard');
  box(Brass, [0.13, 0.036, 0.028], [0, -0.222, 0.20], [-0.11, 0, 0], 0, 'dr_tabard_trim');
  box(Brass, [0.07, 0.022, 0.07], [0, -0.212, 0.48], [-0.11, Math.PI / 4, 0], 0, 'dr_tabard_emblem');
  ico(Amber, [0.025, 0.016, 0.03], [0, -0.226, 0.48], null, 1, 'dr_tabard_gem');
  for (const sx of [-1, 1]) {
    shape(Slate, [0.075, 0.20, 0.20], [sx * 0.238, 0.0, 0.405], [0, sx * 0.2, 0], null, 0.02, 'dr_tasset');
    ico(Brass, [0.025, 0.022, 0.025], [sx * 0.252, -0.098, 0.45], null, 1, 'dr_tasset_stud');
  }
  cone(Leather, 8, 0.20, 0.20, 0.055, [0, 0, 0.545], null, 'dr_belt', [1, 0.82, 1]);
  box(Brass, [0.075, 0.03, 0.062], [0, -0.168, 0.545], null, 0.01, 'dr_buckle');
  shape(Leather, [0.09, 0.07, 0.10], [-0.17, -0.10, 0.49], [0, 0, -0.3], null, 0.016, 'dr_pouch');

  // --- cuirass, steel breastplate with brass & amber emblem, gorget ---
  ringLoft(Slate, [
    { z: 0.56, rx: 0.19, ry: 0.15 },
    { z: 0.65, rx: 0.21, ry: 0.16 },
    { z: 0.76, rx: 0.235, ry: 0.172 },
    { z: 0.83, rx: 0.18, ry: 0.14 },
    { z: 0.865, rx: 0.12, ry: 0.105 },
  ], 8, false, 'dr_cuirass');
  shape(Steel, [0.29, 0.06, 0.20], [0, -0.155, 0.705], null, dTaperBot(0.78, 1), 0.022, 'dr_breastplate');
  box(Brass, [0.24, 0.03, 0.03], [0, -0.186, 0.792], [0.1, 0, 0], 0, 'dr_plate_trim');
  box(Brass, [0.085, 0.024, 0.085], [0, -0.196, 0.705], [0, Math.PI / 4, 0], 0, 'dr_chest_emblem');
  ico(Amber, [0.036, 0.022, 0.042], [0, -0.212, 0.705], null, 1, 'dr_chest_gem');
  cone(Steel, 8, 0.13, 0.115, 0.065, [0, 0.005, 0.85], null, 'dr_gorget', [1, 0.84, 1]);
  cone(Brass, 8, 0.137, 0.133, 0.02, [0, 0.005, 0.822], null, 'dr_gorget_ring', [1, 0.84, 1]);

  // --- teal shoulder mantle with brass hem ---
  ringLoft(Teal, [
    { z: 0.875, rx: 0.10, ry: 0.09 },
    { z: 0.845, rx: 0.17, ry: 0.13 },
    { z: 0.80, rx: 0.24, ry: 0.17 },
    { z: 0.765, rx: 0.265, ry: 0.185 },
  ], 8, false, 'dr_mantle');
  cone(Brass, 8, 0.268, 0.262, 0.022, [0, 0, 0.757], null, 'dr_mantle_trim', [1, 0.698, 1]);

  // --- layered slate/steel pauldrons with brass studs ---
  for (const sx of [-1, 1]) {
    shape(Slate, [0.215, 0.265, 0.125], [sx * 0.258, 0.0, 0.858], [0, sx * 0.30, 0], dTaperBot(0.85, 0.9), 0.038, 'dr_pauldron');
    shape(Steel, [0.18, 0.235, 0.075], [sx * 0.295, 0.0, 0.79], [0, sx * 0.50, 0], null, 0.024, 'dr_pauldron_lame');
    ico(Brass, [0.034, 0.026, 0.034], [sx * 0.255, -0.134, 0.862], null, 1, 'dr_pauldron_stud');
  }

  // --- swept dark teal cloak with brass hem and tattered points ---
  shape(Teal, [0.47, 0.06, 0.34], [0, 0.19, 0.70], [0.12, 0, 0.0], dTaperTop(0.82, 1), 0.015, 'dr_cloak1');
  shape(Teal, [0.51, 0.06, 0.36], [0.03, 0.24, 0.48], [0.15, 0, 0.05], dTaperTop(0.88, 1), 0.015, 'dr_cloak2');
  shape(Teal, [0.47, 0.055, 0.25], [0.07, 0.265, 0.275], [0.16, 0, 0.08], dTaperTop(0.92, 1), 0.012, 'dr_cloak3');
  box(Brass, [0.475, 0.06, 0.032], [0.0685, 0.283, 0.161], [0.16, 0, 0.08], 0, 'dr_cloak_trim');
  cone(Teal, 4, 0.06, 0.0, 0.14, [-0.10, 0.30, 0.135], [Math.PI, 0, 0.08], 'dr_cloak_tatter');
  cone(Teal, 4, 0.06, 0.0, 0.14, [0.04, 0.305, 0.13], [Math.PI, 0, 0.08], 'dr_cloak_tatter');
  cone(Teal, 4, 0.06, 0.0, 0.14, [0.20, 0.29, 0.145], [Math.PI, 0, 0.08], 'dr_cloak_tatter');

  // --- +X arm + gauntlet gripping the lantern-halberd ---
  const handH = [0.306, -0.167, 0.625];
  limb(Slate, [0.25, 0.0, 0.795], [0.335, -0.065, 0.685], 0.08, 0.068, 6, 'dr_uarm_r');
  ico(Steel, [0.062, 0.062, 0.062], [0.335, -0.065, 0.685], null, 1, 'dr_elbow_r');
  limb(Slate, [0.335, -0.065, 0.685], handH, 0.068, 0.056, 6, 'dr_farm_r');
  limb(Steel, [0.32, -0.10, 0.675], [0.308, -0.158, 0.637], 0.074, 0.066, 6, 'dr_vambrace_r');
  ico(Steel, [0.058, 0.06, 0.064], handH, null, 1, 'dr_gauntlet_r');

  // --- -X arm + round lantern-boss shield ---
  const handS = [-0.26, -0.19, 0.635];
  limb(Slate, [-0.25, 0.0, 0.795], [-0.315, -0.055, 0.685], 0.08, 0.068, 6, 'dr_uarm_l');
  ico(Steel, [0.062, 0.062, 0.062], [-0.315, -0.055, 0.685], null, 1, 'dr_elbow_l');
  limb(Slate, [-0.315, -0.055, 0.685], handS, 0.068, 0.056, 6, 'dr_farm_l');
  ico(Steel, [0.058, 0.06, 0.064], [-0.262, -0.195, 0.635], null, 1, 'dr_gauntlet_l');
  const SC = [-0.25, -0.215, 0.635];
  cone(Steel, 10, 0.155, 0.15, 0.036, SC, [Math.PI / 2, 0, 0.10], 'dr_shield_rim');
  cone(Teal, 10, 0.132, 0.128, 0.036, [-0.2474, -0.236, 0.635], [Math.PI / 2, 0, 0.10], 'dr_shield_face');
  cone(Brass, 8, 0.062, 0.058, 0.03, [-0.246, -0.249, 0.635], [Math.PI / 2, 0, 0.10], 'dr_shield_ring');
  ico(Amber, [0.038, 0.026, 0.038], [-0.245, -0.268, 0.635], null, 1, 'dr_shield_boss');
  for (const [dy, dz] of [[0.10, 0], [-0.10, 0], [0, 0.10], [0, -0.10]]) {
    ico(Brass, [0.02, 0.016, 0.02], [-0.25 + dy * 0.12, -0.238, 0.635 + dz], null, 1, 'dr_shield_stud');
  }

  // --- head: bare face, brown hair + beard, brass headband with amber gem ---
  limb(Skin, [0, 0, 0.845], [0, -0.01, 0.90], 0.058, 0.055, 6, 'dr_neck');
  ico(Skin, [0.098, 0.095, 0.105], [0, -0.045, 0.94], null, 2, 'dr_face');
  shape(Leather, [0.19, 0.195, 0.085], [0, 0.0, 0.988], [-0.10, 0, 0], null, 0.028, 'dr_hair_top');
  shape(Leather, [0.165, 0.07, 0.115], [0, 0.065, 0.94], null, null, 0.022, 'dr_hair_back');
  for (const sx of [-1, 1]) {
    box(Leather, [0.075, 0.05, 0.045], [sx * 0.05, -0.11, 0.99], [0.25, 0, sx * 0.2], 0, 'dr_fringe');
  }
  shape(Leather, [0.13, 0.062, 0.08], [0, -0.088, 0.885], [0.12, 0, 0], dTaperBot(0.7, 0.9), 0.02, 'dr_beard');
  for (const sx of [-1, 1]) {
    box(Leather, [0.06, 0.026, 0.022], [sx * 0.04, -0.136, 0.912], [0, 0, sx * 0.3], 0, 'dr_mustache');
  }
  cone(Leather, 4, 0.03, 0.0, 0.07, [0, -0.10, 0.842], [Math.PI, 0, 0], 'dr_chin_tuft');
  box(Skin, [0.036, 0.04, 0.046], [0, -0.142, 0.925], null, 0.01, 'dr_nose');
  for (const sx of [-1, 1]) {
    box(Leather, [0.032, 0.016, 0.016], [sx * 0.04, -0.13, 0.955], [0, 0, sx * 0.1], 0, 'dr_eye');
    box(Leather, [0.05, 0.02, 0.018], [sx * 0.041, -0.132, 0.974], [0, 0, -sx * 0.2], 0, 'dr_brow');
  }
  cone(Brass, 8, 0.122, 0.112, 0.032, [0, -0.02, 0.992], null, 'dr_headband', [1, 0.95, 1]);
  ico(Amber, [0.024, 0.016, 0.03], [0, -0.138, 0.992], null, 1, 'dr_brow_gem');

  // --- tall lantern-halberd (planted, amber lantern hanging under the blade) ---
  limb(Leather, [0.325, -0.16, 0.0], [0.297, -0.17, 0.90], 0.026, 0.025, 6, 'dr_haft');
  cone(Steel, 6, 0.036, 0.03, 0.08, [0.3237, -0.1604, 0.04], null, 'dr_ferrule');
  cone(Brass, 6, 0.031, 0.031, 0.032, [0.320, -0.1618, 0.16], null, 'dr_band');
  cone(Brass, 6, 0.031, 0.031, 0.032, [0.3113, -0.1649, 0.44], null, 'dr_band');
  cone(Brass, 6, 0.031, 0.031, 0.032, [0.2989, -0.1693, 0.84], null, 'dr_band');
  cone(Steel, 6, 0.038, 0.03, 0.07, [0.296, -0.17, 0.925], null, 'dr_socket');
  octa(Steel, [0.05, 0.024, 0.125], [0.294, -0.17, 0.94], null, 'dr_spearhead');
  const axePts = [[0.305, -0.20, 0.99], [0.378, -0.20, 1.01], [0.408, -0.20, 0.935], [0.402, -0.20, 0.84], [0.362, -0.20, 0.785], [0.305, -0.20, 0.82]];
  plate(Steel, axePts, [0, 0.055, 0], 0.008, 'dr_axe_blade');
  const flukePts = [[0.295, -0.20, 0.98], [0.245, -0.20, 0.975], [0.222, -0.20, 0.925], [0.248, -0.20, 0.885], [0.295, -0.20, 0.87]];
  plate(Steel, flukePts, [0, 0.04, 0], 0.006, 'dr_axe_fluke');
  ico(Brass, [0.018, 0.012, 0.018], [0.34, -0.207, 0.93], null, 1, 'dr_blade_rivet');
  ico(Brass, [0.018, 0.012, 0.018], [0.345, -0.207, 0.87], null, 1, 'dr_blade_rivet');
  // brass crook + hanging hexagonal amber lantern
  arc(Brass, 4, 0.085, 0.024, 0.03, [0.298, -0.17, 0.862], 2 * Math.PI * (95 / 360), 2 * Math.PI * (190 / 360), 'dr_lantern_crook', 0);
  limb(Brass, [0.214, -0.17, 0.847], [0.214, -0.205, 0.828], 0.007, 0.007, 4, 'dr_lantern_chain');
  cone(Brass, 6, 0.056, 0.024, 0.045, [0.214, -0.205, 0.803], null, 'dr_lantern_top');
  cone(Amber, 6, 0.038, 0.048, 0.085, [0.214, -0.205, 0.745], null, 'dr_lantern_glass');
  cone(Brass, 6, 0.026, 0.048, 0.03, [0.214, -0.205, 0.696], null, 'dr_lantern_bottom');
  ico(Brass, [0.018, 0.018, 0.022], [0.214, -0.205, 0.674], null, 1, 'dr_lantern_finial');
}

// ===========================================================================
// 5. mini_veil_queen — upgraded premium Nightwatch boss: midnight-violet
//    sweeping gown with silver hem + jagged overskirt, high fan collar,
//    lilac hair, ornate gold/silver crescent crown, flowing star-trimmed
//    cape, tall crescent moon-staff with glowing orb, and a conjured
//    crescent orb floating over her open palm.
// ===========================================================================

function buildVeilQueen() {
  const Midnight = makeMat('VeilMidnight', '#181132', 0.80, 0.0);
  const Violet = makeMat('VeilViolet', '#45277f', 0.72, 0.0);
  const Lilac = makeMat('VeilLilac', '#6d59ad', 0.62, 0.0);
  const Silver = makeMat('VeilSilver', '#b6c0dd', 0.32, 0.78);
  const Gold = makeMat('VeilGold', '#cf9a3f', 0.34, 0.82);
  const Skin = makeMat('VeilSkin', '#d9a9a2', 0.65, 0.0);
  const Moon = makeMat('VeilMoon', '#a9d2ff', 0.25, 0.0, '#8fc3ff', 2.9);

  // --- sweeping midnight gown base + silver hem (rests at Z=0) ---
  ringLoft(Midnight, [
    { z: 0.0, rx: 0.33, ry: 0.265, cy: 0.01 },
    { z: 0.05, rx: 0.318, ry: 0.255, cy: 0.01 },
    { z: 0.18, rx: 0.268, ry: 0.215, cy: 0.008 },
    { z: 0.36, rx: 0.212, ry: 0.17, cy: 0.005 },
    { z: 0.52, rx: 0.17, ry: 0.138, cy: 0.002 },
    { z: 0.645, rx: 0.145, ry: 0.118 },
  ], 12, false, 'vq_gown');
  ringLoft(Silver, [
    { z: 0.0, rx: 0.342, ry: 0.276, cy: 0.01 },
    { z: 0.028, rx: 0.34, ry: 0.274, cy: 0.01 },
    { z: 0.052, rx: 0.328, ry: 0.264, cy: 0.01 },
  ], 12, false, 'vq_hem');

  // --- royal violet flared overskirt with jagged midnight points ---
  ringLoft(Violet, [
    { z: 0.665, rx: 0.15, ry: 0.12 },
    { z: 0.59, rx: 0.20, ry: 0.158 },
    { z: 0.46, rx: 0.262, ry: 0.205 },
    { z: 0.345, rx: 0.305, ry: 0.24, cy: 0.005 },
  ], 10, false, 'vq_overskirt');
  for (let i = 0; i < 6; i++) {
    const a = 2 * Math.PI * ((i * 60 + 30) / 360);
    cone(Midnight, 4, 0.058, 0.0, 0.15, [0.285 * Math.cos(a), 0.005 + 0.222 * Math.sin(a), 0.305], [Math.PI, 0, 0], 'vq_skirt_point');
  }

  // --- front midnight panel with silver trim + moon runes ---
  shape(Midnight, [0.115, 0.035, 0.40], [0, -0.195, 0.36], [-0.30, 0, 0], dTaperBot(0.55, 1), 0.008, 'vq_front_panel');
  for (const sx of [-1, 1]) {
    shape(Silver, [0.022, 0.04, 0.39], [sx * 0.052, -0.198, 0.36], [-0.30, 0, 0], dTaperBot(0.55, 1), 0, 'vq_panel_trim');
  }
  box(Silver, [0.03, 0.02, 0.03], [0, -0.255, 0.24], [-0.30, Math.PI / 4, 0], 0, 'vq_panel_rune');
  box(Silver, [0.042, 0.02, 0.042], [0, -0.229, 0.33], [-0.30, Math.PI / 4, 0], 0, 'vq_panel_rune');
  ico(Moon, [0.017, 0.012, 0.022], [0, -0.204, 0.43], null, 1, 'vq_panel_gem');

  // --- gold belt + silver crescent buckle ---
  cone(Gold, 10, 0.152, 0.148, 0.045, [0, 0, 0.66], null, 'vq_belt', [1, 0.82, 1]);
  ico(Silver, [0.048, 0.026, 0.052], [0, -0.122, 0.66], null, 1, 'vq_buckle');
  ico(Moon, [0.02, 0.016, 0.024], [0, -0.138, 0.66], null, 1, 'vq_buckle_gem');

  // --- hourglass bodice, silver corset + brooch, necklace ---
  ringLoft(Violet, [
    { z: 0.60, rx: 0.142, ry: 0.115 },
    { z: 0.68, rx: 0.128, ry: 0.104 },
    { z: 0.77, rx: 0.15, ry: 0.118 },
    { z: 0.84, rx: 0.183, ry: 0.132 },
    { z: 0.885, rx: 0.155, ry: 0.115 },
    { z: 0.91, rx: 0.085, ry: 0.075 },
  ], 10, false, 'vq_bodice');
  for (const sx of [-1, 1]) {
    box(Silver, [0.02, 0.02, 0.16], [sx * 0.048, -0.132, 0.765], [0.06, sx * 0.18, 0], 0, 'vq_corset');
  }
  ico(Silver, [0.04, 0.022, 0.045], [0, -0.138, 0.80], null, 1, 'vq_brooch');
  ico(Moon, [0.018, 0.014, 0.022], [0, -0.154, 0.80], null, 1, 'vq_brooch_gem');
  cone(Silver, 8, 0.088, 0.075, 0.032, [0, -0.01, 0.905], null, 'vq_necklace', [1, 0.85, 1]);
  ico(Moon, [0.015, 0.012, 0.02], [0, -0.098, 0.878], null, 1, 'vq_necklace_gem');

  // --- split high collar wings (violet with silver rim) framing the head ---
  for (const sx of [-1, 1]) {
    const wingC = [sx * 0.195, 0.11, 0.975];
    const wingR = [0.10, sx * 0.50, sx * -0.20];
    shape(Violet, [0.17, 0.05, 0.30], wingC, wingR, dTaperTop(0.6, 0.8), 0.014, 'vq_collar_wing');
    box(Silver, [0.105, 0.056, 0.028], [sx * 0.261, 0.0815, 1.104], wingR, 0, 'vq_collar_wing_trim');
  }

  // --- flowing cape / train (midnight + violet, silver hem, tatters, side fins) ---
  shape(Midnight, [0.46, 0.055, 0.36], [0, 0.195, 0.74], [0.12, 0, 0], dTaperTop(0.82, 1), 0.015, 'vq_cape1');
  shape(Violet, [0.50, 0.06, 0.36], [0, 0.25, 0.44], [0.15, 0, 0], dTaperTop(0.9, 1), 0.015, 'vq_cape2');
  shape(Midnight, [0.54, 0.055, 0.20], [0, 0.305, 0.225], [0.12, 0, 0], dTaperTop(0.94, 1), 0.012, 'vq_cape3');
  box(Silver, [0.545, 0.06, 0.03], [0, 0.317, 0.126], [0.12, 0, 0], 0, 'vq_cape_hem');
  for (const tx of [-0.17, 0.0, 0.18]) {
    cone(Midnight, 4, 0.064, 0.0, 0.16, [tx, 0.32, 0.082], [Math.PI, 0, 0], 'vq_cape_tatter');
  }
  for (const sx of [-1, 1]) {
    const finC = [sx * 0.27, 0.16, 0.52];
    const finR = [0.08, sx * 0.18, sx * -0.45];
    shape(Violet, [0.06, 0.21, 0.50], finC, finR, dTaperTop(1, 0.62), 0.012, 'vq_side_train');
    box(Silver, [0.062, 0.20, 0.03], [sx * 0.2385, 0.1974, 0.273], finR, 0, 'vq_side_train_trim');
  }

  // --- shoulders (violet puffs + gold epaulettes) ---
  for (const sx of [-1, 1]) {
    ico(Violet, [0.092, 0.10, 0.085], [sx * 0.195, 0.005, 0.875], null, 1, 'vq_sleeve_puff');
    ico(Gold, [0.042, 0.04, 0.028], [sx * 0.208, -0.03, 0.915], null, 1, 'vq_epaulette');
    ico(Moon, [0.014, 0.012, 0.014], [sx * 0.20, -0.056, 0.913], null, 1, 'vq_epaulette_gem');
  }

  // --- +X arm holding the tall moon staff ---
  const shSt = [0.195, 0.0, 0.865], elSt = [0.27, -0.05, 0.77], wrSt = [0.295, -0.135, 0.745];
  limb(Violet, shSt, elSt, 0.05, 0.044, 6, 'vq_uarm_staff');
  limb(Violet, elSt, wrSt, 0.044, 0.074, 6, 'vq_farm_staff');
  limb(Silver, [elSt[0] + (wrSt[0] - elSt[0]) * 0.82, elSt[1] + (wrSt[1] - elSt[1]) * 0.82, elSt[2] + (wrSt[2] - elSt[2]) * 0.82],
    [elSt[0] + (wrSt[0] - elSt[0]) * 0.97, elSt[1] + (wrSt[1] - elSt[1]) * 0.97, elSt[2] + (wrSt[2] - elSt[2]) * 0.97], 0.079, 0.076, 8, 'vq_cuff_staff');
  ico(Skin, [0.032, 0.032, 0.036], [0.295, -0.152, 0.74], null, 1, 'vq_hand_staff');
  shape(Violet, [0.05, 0.10, 0.24], [0.31, -0.035, 0.64], [0.12, 0.12, -0.10], null, 0.012, 'vq_sleeve_drape');
  box(Silver, [0.05, 0.10, 0.028], [0.30, -0.047, 0.528], [0.12, 0.12, -0.10], 0, 'vq_sleeve_drape_trim');

  // --- -X arm raised open-palmed, conjuring a crescent orb ---
  const shOr = [-0.195, 0.0, 0.865], elOr = [-0.27, -0.045, 0.785], wrOr = [-0.305, -0.135, 0.875];
  limb(Violet, shOr, elOr, 0.05, 0.044, 6, 'vq_uarm_orb');
  limb(Violet, elOr, wrOr, 0.044, 0.074, 6, 'vq_farm_orb');
  limb(Silver, [elOr[0] + (wrOr[0] - elOr[0]) * 0.82, elOr[1] + (wrOr[1] - elOr[1]) * 0.82, elOr[2] + (wrOr[2] - elOr[2]) * 0.82],
    [elOr[0] + (wrOr[0] - elOr[0]) * 0.97, elOr[1] + (wrOr[1] - elOr[1]) * 0.97, elOr[2] + (wrOr[2] - elOr[2]) * 0.97], 0.079, 0.076, 8, 'vq_cuff_orb');
  ico(Skin, [0.032, 0.034, 0.036], [-0.31, -0.152, 0.888], null, 1, 'vq_hand_orb');
  shape(Violet, [0.05, 0.09, 0.20], [-0.315, -0.04, 0.76], [0.15, -0.15, 0.12], null, 0.012, 'vq_sleeve_drape');
  box(Silver, [0.05, 0.09, 0.026], [-0.305, -0.055, 0.655], [0.15, -0.15, 0.12], 0, 'vq_sleeve_drape_trim');
  const FO = [-0.30, -0.175, 0.99];
  ico(Moon, [0.044, 0.044, 0.044], FO, null, 2, 'vq_palm_orb');
  arc(Silver, 5, 0.068, 0.022, 0.03, FO, 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'vq_palm_crescent', 0);
  const pa = 2 * Math.PI * (200 / 360), pb = 2 * Math.PI * (340 / 360);
  octa(Silver, [0.016, 0.014, 0.03], [FO[0] + 0.068 * Math.cos(pa), FO[1], FO[2] + 0.068 * Math.sin(pa)], [0, -0.4, 0], 'vq_palm_horn');
  octa(Silver, [0.016, 0.014, 0.03], [FO[0] + 0.068 * Math.cos(pb), FO[1], FO[2] + 0.068 * Math.sin(pb)], [0, 0.4, 0], 'vq_palm_horn');
  ico(Moon, [0.014, 0.014, 0.014], [-0.362, -0.185, 1.05], null, 1, 'vq_mote');
  ico(Moon, [0.012, 0.012, 0.012], [-0.236, -0.16, 1.075], null, 1, 'vq_mote');

  // --- staff: gold shaft, silver bands, big crescent cradle + glowing moon orb ---
  const stX = 0.30, stY = -0.145;
  limb(Gold, [stX, stY, 0.0], [stX, stY, 1.04], 0.021, 0.018, 6, 'vq_staff_shaft');
  cone(Silver, 6, 0.032, 0.026, 0.07, [stX, stY, 0.035], null, 'vq_staff_ferrule');
  cone(Silver, 6, 0.027, 0.027, 0.03, [stX, stY, 0.36], null, 'vq_staff_band');
  cone(Silver, 6, 0.026, 0.026, 0.03, [stX, stY, 0.70], null, 'vq_staff_band');
  cone(Silver, 6, 0.038, 0.032, 0.055, [stX, stY, 1.052], null, 'vq_staff_collar');
  const SFC = [stX, stY, 1.132];
  arc(Silver, 6, 0.082, 0.026, 0.04, SFC, 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'vq_staff_crescent', 0);
  octa(Silver, [0.018, 0.015, 0.04], [stX - 0.082, stY, 1.10], [0, -0.45, 0], 'vq_staff_horn');
  octa(Silver, [0.018, 0.015, 0.04], [stX + 0.082, stY, 1.10], [0, 0.45, 0], 'vq_staff_horn');
  ico(Moon, [0.054, 0.054, 0.054], [stX, stY, 1.137], null, 2, 'vq_staff_orb');
  octa(Moon, [0.02, 0.016, 0.032], [0.378, -0.13, 1.105], [0.2, 0.3, 0.4], 'vq_star_shard');
  ico(Moon, [0.013, 0.013, 0.013], [0.222, -0.16, 1.16], null, 1, 'vq_mote');

  // --- head: pale face, glowing lilac eyes, lilac hair, crescent crown ---
  limb(Skin, [0, 0, 0.885], [0, -0.005, 0.935], 0.034, 0.032, 6, 'vq_neck');
  ico(Skin, [0.09, 0.086, 0.098], [0, -0.04, 0.99], null, 2, 'vq_face');
  ico(Skin, [0.015, 0.016, 0.018], [0, -0.126, 0.985], null, 1, 'vq_nose');
  box(Violet, [0.03, 0.012, 0.011], [0, -0.124, 0.958], null, 0, 'vq_lip');
  for (const sx of [-1, 1]) {
    box(Midnight, [0.046, 0.014, 0.024], [sx * 0.036, -0.119, 1.002], [0, 0, sx * 0.12], 0, 'vq_eye_socket');
    octa(Moon, [0.014, 0.008, 0.016], [sx * 0.036, -0.127, 1.002], null, 'vq_eye');
    box(Lilac, [0.043, 0.014, 0.012], [sx * 0.036, -0.118, 1.026], [0, 0, -sx * 0.15], 0, 'vq_brow');
  }
  ico(Lilac, [0.106, 0.102, 0.098], [0, 0.025, 1.005], null, 2, 'vq_hair');
  shape(Lilac, [0.16, 0.05, 0.045], [0, -0.085, 1.045], [-0.15, 0, 0], null, 0.012, 'vq_hair_part');
  for (const sx of [-1, 1]) {
    limb(Lilac, [sx * 0.09, -0.02, 1.0], [sx * 0.122, -0.092, 0.78], 0.045, 0.024, 6, 'vq_hair_lock');
  }
  limb(Lilac, [0, 0.07, 0.975], [0.02, 0.145, 0.78], 0.065, 0.038, 6, 'vq_hair_fall');
  ico(Silver, [0.04, 0.026, 0.03], [0.01, 0.132, 0.86], null, 1, 'vq_hair_clasp');
  // gold crown band + silver crescent tiara + gems + side gold spikes
  cone(Gold, 8, 0.108, 0.10, 0.042, [0, 0.0, 1.085], null, 'vq_crown_band', [1, 0.96, 1]);
  arc(Silver, 7, 0.082, 0.03, 0.042, [0, -0.062, 1.155], 2 * Math.PI * (205 / 360), 2 * Math.PI * (335 / 360), 'vq_crown_crescent', 0);
  ico(Moon, [0.026, 0.02, 0.032], [0, -0.088, 1.135], null, 1, 'vq_crown_gem');
  octa(Silver, [0.018, 0.016, 0.04], [-0.075, -0.062, 1.13], [0, -0.35, 0], 'vq_crown_horn');
  octa(Silver, [0.018, 0.016, 0.04], [0.075, -0.062, 1.13], [0, 0.35, 0], 'vq_crown_horn');
  for (const sx of [-1, 1]) {
    cone(Gold, 4, 0.02, 0.0, 0.07, [sx * 0.10, -0.035, 1.11], [0, sx * 0.35, 0], 'vq_crown_spike');
  }
  ico(Moon, [0.016, 0.012, 0.022], [0, -0.108, 1.07], null, 1, 'vq_brow_gem');
  // extra floating sparkles around the gown
  octa(Moon, [0.016, 0.014, 0.028], [-0.21, -0.235, 0.62], [0.2, 0.4, 0.5], 'vq_star_shard');
  ico(Moon, [0.013, 0.013, 0.013], [0.24, -0.205, 0.50], null, 1, 'vq_mote');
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

const SPECS = {
  armory_reaver: { name: 'mini_armory_reaver', height: [0.92, 1.08] },
  armory_acolyte: { name: 'mini_armory_acolyte', height: [0.92, 1.08] },
  seren: { name: 'mini_seren', height: [0.92, 1.08] },
  draven: { name: 'mini_draven', height: [0.92, 1.08] },
  veil_queen: { name: 'mini_veil_queen', height: [1.10, 1.22] },
};

async function finalizeAndExport(key) {
  const spec = SPECS[key];
  const name = spec.name;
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
  const problems = [];
  if (tris > 2800) problems.push(`over triangle budget (${tris} > 2800)`);
  if (matList.length > 7) problems.push(`over material budget (${matList.length} > 7)`);
  if (Math.abs(mn[2]) > 0.003) problems.push(`not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    problems.push(`height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) problems.push(`footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  if (problems.length) {
    throw new Error(`${name}: VALIDATION FAILED: ${problems.join('; ')} | tris=${tris} mats=${matList.length} min=${mn.map((v) => v.toFixed(4))} max=${mx.map((v) => v.toFixed(4))}`);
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
    materialCount: matList.length,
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
  { key: 'armory_reaver', fn: buildArmoryReaver },
  { key: 'armory_acolyte', fn: buildArmoryAcolyte },
  { key: 'seren', fn: buildSeren },
  { key: 'draven', fn: buildDraven },
  { key: 'veil_queen', fn: buildVeilQueen },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  resetParts();
  b.fn();
  const stats = await finalizeAndExport(b.key);
  const sheet = await renderSheet(b.key, stats.bounds.max[2]);
  results.push({
    key: b.key,
    name: SPECS[b.key].name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materialCount,
    matNames: stats.materials,
    bounds: stats.bounds,
    height: +(stats.bounds.max[2] - stats.bounds.min[2]).toFixed(4),
    bytes: stats.export.bytes,
    glb_triangles: stats.export.glb_triangles,
    sheet: sheet.path,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
