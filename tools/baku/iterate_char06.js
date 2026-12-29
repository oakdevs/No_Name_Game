// Baku Psychoscript: Wave-2 detail/uniqueness iteration for the char06 group.
// Rebuilds two character-specific tabletop miniatures as single joined
// multi-material GLBs (<= 2800 tris, <= 7 Principled BSDF materials each):
//   mini_armory_acolyte.glb — layered Grand Armory scholar-mage (indigo/violet
//     robes with brass trim & rune diamonds, braided violet hair + brass
//     circlet, scroll satchel + hanging keys, detailed open brass-bound tome
//     with page glyphs and ribbon bookmarks, armillary astrolabe staff).
//   mini_seren.glb          — definitive moonlit Nightwatch ranger lead
//     (sculpted navy hood with violet lining, silver crescent pin, double-layer
//     navy/violet cape, silver-white hair + tiara, leather/plate armor with
//     silver trim, detailed recurve moon-bow with glowing string + nocked
//     arrow, fletched quiver, star/moon charm).
//
// Run under the slot wrapper:
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char06"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char06.js
//   '
//
// Outputs:
//   assets/models/units/mini_armory_acolyte.glb
//   assets/models/units/mini_seren.glb
//   /tmp/baku_qa/iterate_armory_acolyte.png (4-angle QA sheet)
//   /tmp/baku_qa/iterate_seren.png          (4-angle QA sheet)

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
let groupTris = {};

function resetParts() { parts = []; groupTris = {}; }

function meshTriCount(me) {
  let n = 0;
  const np = me.polygons.length;
  for (let i = 0; i < np; i++) n += me.polygons[i].loop_total - 2;
  return n;
}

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
  const g = (name || mat.name).split('_').slice(0, 2).join('_');
  groupTris[g] = (groupTris[g] || 0) + meshTriCount(ob.data);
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

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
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

function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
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

// Closed lofted solid from rings [{z, rx, ry, cx?, cy?}].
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
    beamShape(mat, [L * 1.08, depth, thick], mid, ex, ey, ez, bevel || 0, name);
  }
}

function beamShape(mat, size, center, ex, ey, ez, bevel, name) {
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

// Closed ring (torus-like tube) centered at `center` in the plane spanned by
// axA / axB (4-sided tube; 8n-4 triangles before sides=4).
function ringTube(mat, center, radius, axA, axB, tubeR, segs, sides, name) {
  const pts = [];
  for (let i = 0; i <= segs; i++) {
    const t = (2 * Math.PI * i) / segs;
    const c = Math.cos(t), s = Math.sin(t);
    pts.push([
      center[0] + (axA[0] * c + axB[0] * s) * radius,
      center[1] + (axA[1] * c + axB[1] * s) * radius,
      center[2] + (axA[2] * c + axB[2] * s) * radius,
    ]);
  }
  return tubePolyline(mat, pts, tubeR, sides, [0, 0, 1], name);
}

// ===========================================================================
// 1. mini_armory_acolyte — layered Grand Armory scholar-mage
// ===========================================================================

function buildArmoryAcolyte() {
  const Indigo = makeMat('AcolyteIndigo', '#242b70', 0.78, 0.0);
  const Violet = makeMat('AcolyteViolet', '#6d3ea9', 0.68, 0.0);
  const Brass = makeMat('AcolyteBrass', '#d8a648', 0.30, 0.84);
  const Leather = makeMat('AcolyteLeather', '#5c3a22', 0.84, 0.0);
  const Parchment = makeMat('AcolyteParchment', '#d9c496', 0.86, 0.0);
  const Skin = makeMat('AcolyteSkin', '#e3ad88', 0.66, 0.0);
  const Glow = makeMat('AcolyteGlow', '#ffac3c', 0.28, 0.0, '#ff7d12', 2.8);

  // --- boots peeking under the robe (Z = 0) ---
  for (const sx of [-1, 1]) {
    shape(Leather, [0.105, 0.19, 0.085], [sx * 0.085, -0.045, 0.0425], [0, 0, sx * 0.05], null, 0, 'ac_boot');
    box(Brass, [0.088, 0.03, 0.03], [sx * 0.085, -0.137, 0.03], [0, 0, sx * 0.05], 0, 'ac_boot_trim');
  }

  // --- long indigo robe skirt + brass hem ---
  ringLoft(Indigo, [
    { z: 0.03, rx: 0.252, ry: 0.212, cy: 0.005 },
    { z: 0.10, rx: 0.246, ry: 0.206, cy: 0.004 },
    { z: 0.26, rx: 0.212, ry: 0.176, cy: 0.002 },
    { z: 0.42, rx: 0.176, ry: 0.144 },
    { z: 0.55, rx: 0.15, ry: 0.122 },
    { z: 0.60, rx: 0.142, ry: 0.116 },
  ], 10, false, 'ac_skirt');
  ringLoft(Brass, [
    { z: 0.028, rx: 0.258, ry: 0.218, cy: 0.005 },
    { z: 0.056, rx: 0.256, ry: 0.216, cy: 0.005 },
    { z: 0.074, rx: 0.251, ry: 0.211, cy: 0.005 },
  ], 10, false, 'ac_hem');

  // --- layered violet overskirt peplum with brass edge ---
  ringLoft(Violet, [
    { z: 0.612, rx: 0.148, ry: 0.121 },
    { z: 0.555, rx: 0.18, ry: 0.146 },
    { z: 0.44, rx: 0.214, ry: 0.175 },
    { z: 0.365, rx: 0.234, ry: 0.192, cy: 0.003 },
  ], 10, false, 'ac_overskirt');

  // --- front violet placket, brass edge trims, rune diamonds ---
  const plackC = [0, -0.180, 0.30];
  const plackR = [-0.235, 0, 0];
  shape(Violet, [0.112, 0.03, 0.42], plackC, plackR, dTaperBot(0.72, 1), 0.008, 'ac_placket');
  for (const sx of [-1, 1]) {
    box(Brass, [0.016, 0.034, 0.415], [sx * 0.054, -0.183, 0.30], plackR, 0, 'ac_placket_trim');
  }
  for (const [zl, sz] of [[0.10, 1.0], [0.0, 1.15], [-0.10, 1.0]]) {
    const p = localToWorld(plackC, plackR, [0, -0.022, zl]);
    octa(Brass, [0.028 * sz, 0.016, 0.04 * sz], p, plackR, 'ac_rune_diamond');
  }
  const gemP = localToWorld(plackC, plackR, [0, -0.034, 0.0]);
  octa(Glow, [0.024, 0.016, 0.034], gemP, plackR, 'ac_rune_gem');

  // --- belt with brass diamond buckle + glowing keyhole gem ---
  cone(Leather, 8, 0.158, 0.158, 0.055, [0, 0, 0.59], null, 'ac_belt', [1, 0.83, 1]);
  octa(Brass, [0.052, 0.022, 0.044], [0, -0.142, 0.59], null, 'ac_buckle');
  octa(Glow, [0.022, 0.016, 0.024], [0, -0.16, 0.59], null, 'ac_buckle_gem');

  // --- two hanging brass keys on the -X hip ---
  for (const k of [
    { x: -0.105, y: -0.108, tx: -0.098, ty: -0.166, bz: 0.498, tilt: 0.15, len: 0.105 },
    { x: -0.14, y: -0.075, tx: -0.136, ty: -0.138, bz: 0.51, tilt: -0.3, len: 0.095 },
  ]) {
    const kz = 0.588 - k.len;
    limb(Brass, [k.x, k.y, 0.586], [k.tx, k.ty, kz], 0.008, 0.008, 4, 'ac_key_shaft');
    octa(Brass, [0.028, 0.016, 0.03], [k.x, k.y, 0.592], null, 'ac_key_bow');
    box(Brass, [0.038, 0.012, 0.024], [k.tx + 0.017, k.ty - 0.002, k.bz], [0, 0, k.tilt], 0, 'ac_key_bit');
  }

  // --- torso, violet shoulder mantle with brass rim, high collar ---
  ringLoft(Indigo, [
    { z: 0.60, rx: 0.142, ry: 0.116 },
    { z: 0.70, rx: 0.155, ry: 0.126 },
    { z: 0.79, rx: 0.178, ry: 0.132 },
    { z: 0.835, rx: 0.15, ry: 0.115 },
    { z: 0.86, rx: 0.09, ry: 0.075 },
  ], 8, false, 'ac_torso');
  ringLoft(Violet, [
    { z: 0.90, rx: 0.095, ry: 0.08 },
    { z: 0.875, rx: 0.17, ry: 0.13 },
    { z: 0.82, rx: 0.238, ry: 0.162 },
    { z: 0.775, rx: 0.272, ry: 0.18 },
  ], 10, false, 'ac_mantle');
  cone(Brass, 10, 0.276, 0.27, 0.028, [0, 0, 0.768], null, 'ac_mantle_trim', [1, 0.66, 1]);
  ico(Brass, [0.042, 0.028, 0.046], [0, -0.118, 0.862], null, 1, 'ac_clasp');
  octa(Glow, [0.02, 0.014, 0.026], [0, -0.146, 0.862], null, 'ac_clasp_gem');
  for (const sx of [-1, 1]) {
    octa(Brass, [0.026, 0.018, 0.032], [sx * 0.17, -0.126, 0.806], [-0.4, 0, 0], 'ac_mantle_stud');
  }
  shape(Violet, [0.21, 0.04, 0.12], [0, 0.072, 0.92], [0.18, 0, 0], null, 0.012, 'ac_collar');
  box(Brass, [0.216, 0.044, 0.022], [0, 0.057, 0.972], [0.18, 0, 0], 0, 'ac_collar_trim');

  // --- short indigo back cloak: violet centre panel, brass hem + rune emblem ---
  shape(Indigo, [0.33, 0.045, 0.46], [0, 0.17, 0.565], [0.14, 0, 0], dTaperTop(0.85, 1), 0.012, 'ac_back_cloak');
  box(Brass, [0.31, 0.048, 0.03], [0, 0.2, 0.348], [0.14, 0, 0], 0, 'ac_back_cloak_trim');
  shape(Violet, [0.10, 0.032, 0.40], [0, 0.206, 0.555], [0.14, 0, 0], dTaperTop(0.8, 1), 0, 'ac_back_panel');
  octa(Brass, [0.036, 0.016, 0.054], [0, 0.232, 0.56], [0.14, 0, 0], 'ac_back_emblem');

  // --- -X arm raises the armillary astrolabe staff ---
  const stX = -0.295, stY = -0.165;
  const shB = [-0.195, 0.0, 0.80], elB = [-0.275, -0.05, 0.73], wrB = [-0.282, -0.135, 0.80];
  limb(Indigo, shB, elB, 0.068, 0.06, 6, 'ac_uarm_r');
  limb(Indigo, elB, wrB, 0.06, 0.082, 6, 'ac_farm_r');
  limb(Brass, lerp3(elB, wrB, 0.78), lerp3(elB, wrB, 1.0), 0.09, 0.086, 8, 'ac_cuff_r');
  limb(Parchment, lerp3(elB, wrB, 0.96), lerp3(elB, wrB, 1.06), 0.074, 0.078, 8, 'ac_cuff_inner_r');
  ico(Skin, [0.04, 0.042, 0.046], [-0.286, -0.153, 0.812], null, 1, 'ac_hand_r');
  const drapeR = [0.12, -0.14, 0.10];
  shape(Violet, [0.05, 0.10, 0.20], [-0.312, -0.05, 0.665], drapeR, null, 0.012, 'ac_sleeve_drape_r');
  box(Brass, [0.052, 0.102, 0.026], localToWorld([-0.312, -0.05, 0.665], drapeR, [0, 0, -0.098]), drapeR, 0, 'ac_sleeve_trim_r');

  // staff shaft, leather grip, bands, collar
  limb(Brass, [stX, stY, 0.0], [stX, stY, 0.895], 0.022, 0.019, 6, 'ac_staff_shaft');
  cone(Brass, 6, 0.036, 0.027, 0.07, [stX, stY, 0.035], null, 'ac_staff_ferrule');
  limb(Leather, [stX, stY, 0.762], [stX, stY, 0.858], 0.027, 0.027, 6, 'ac_staff_grip');
  for (const bz of [0.28, 0.52]) cone(Brass, 6, 0.03, 0.03, 0.028, [stX, stY, bz], null, 'ac_staff_band');
  cone(Brass, 6, 0.044, 0.032, 0.052, [stX, stY, 0.897], null, 'ac_staff_collar');
  // armillary head: ecliptic ring + tilted meridian ring + inner orbit ring + glowing core
  const AC = [stX, stY, 0.965];
  arc(Brass, 8, 0.098, 0.02, 0.03, AC, 0, 2 * Math.PI, 'ac_armillary_ring', 0);
  const aM = 0.95;
  ringTube(Brass, AC, 0.086, [Math.cos(aM), 0, Math.sin(aM)], [0, 1, 0], 0.011, 8, 4, 'ac_armillary_meridian');
  const aI = 0.55;
  ringTube(Brass, AC, 0.062, [1, 0, 0], [0, Math.cos(aI), Math.sin(aI)], 0.009, 5, 4, 'ac_armillary_inner');
  ico(Glow, [0.042, 0.042, 0.042], AC, null, 2, 'ac_armillary_core');
  octa(Glow, [0.016, 0.014, 0.022], [-0.398, -0.15, 1.015], [0.2, 0.3, 0.4], 'ac_mote');
  octa(Glow, [0.013, 0.012, 0.017], [-0.232, -0.19, 1.03], [0.1, 0.2, 0.3], 'ac_mote');
  octa(Glow, [0.013, 0.012, 0.017], [-0.372, -0.205, 0.905], [0.2, 0.3, 0.1], 'ac_mote');

  // --- +X arm cradling the open brass-bound tome ---
  const shA = [0.195, 0.0, 0.80], elA = [0.275, -0.055, 0.70], wrA = [0.165, -0.20, 0.705];
  limb(Indigo, shA, elA, 0.068, 0.06, 6, 'ac_uarm_l');
  limb(Indigo, elA, wrA, 0.06, 0.08, 6, 'ac_farm_l');
  limb(Brass, lerp3(elA, wrA, 0.78), lerp3(elA, wrA, 1.0), 0.088, 0.084, 8, 'ac_cuff_l');
  limb(Parchment, lerp3(elA, wrA, 0.96), lerp3(elA, wrA, 1.06), 0.072, 0.076, 8, 'ac_cuff_inner_l');
  ico(Skin, [0.04, 0.04, 0.046], [0.146, -0.224, 0.703], null, 1, 'ac_hand_l');

  // --- detailed open brass-bound tome (tilted toward the viewer) ---
  const BC = [0.035, -0.255, 0.70];
  const pitch = 0.98, yaw = 0.04;
  box(Leather, [0.036, 0.215, 0.042], localToWorld(BC, [pitch, 0, yaw], [0, 0, -0.018]), [pitch, 0, yaw], 0, 'ac_book_spine');
  for (const sy of [-1, 1]) {
    box(Brass, [0.06, 0.026, 0.036], localToWorld(BC, [pitch, 0, yaw], [0, sy * 0.08, -0.022]), [pitch, 0, yaw], 0, 'ac_book_spine_band');
  }
  for (const sx of [-1, 1]) {
    const halfRot = [pitch, sx * 0.22, yaw];
    const lw = (p) => localToWorld(BC, halfRot, p);
    box(Leather, [0.16, 0.205, 0.026], lw([sx * 0.082, 0, -0.012]), halfRot, 0, 'ac_book_cover');
    box(Parchment, [0.146, 0.19, 0.034], lw([sx * 0.08, 0, 0.014]), halfRot, 0, 'ac_book_pages');
    for (const sy of [-1, 1]) {
      box(Brass, [0.028, 0.04, 0.05], lw([sx * 0.158, sy * 0.092, -0.004]), halfRot, 0, 'ac_book_corner');
    }
    // glowing page glyph rows + sigil diamond
    box(Glow, [0.096, 0.026, 0.008], lw([sx * 0.08, 0.06, 0.034]), halfRot, 0, 'ac_page_line');
    box(Glow, [0.066, 0.022, 0.008], lw([sx * 0.08, -0.058, 0.034]), halfRot, 0, 'ac_page_line');
    octa(Glow, [0.026, 0.016, 0.034], lw([sx * 0.08, 0.002, 0.038]), halfRot, 'ac_page_sigil');
  }
  // violet ribbon bookmark running down the gutter and out below the pages
  const ribRot = [pitch, 0, yaw];
  box(Violet, [0.03, 0.205, 0.012], localToWorld(BC, ribRot, [0, 0.0, 0.04]), ribRot, 0, 'ac_book_ribbon');
  shape(Violet, [0.03, 0.075, 0.012], localToWorld(BC, ribRot, [-0.004, -0.132, 0.032]), ribRot, null, 0, 'ac_book_ribbon_tail');
  box(Brass, [0.034, 0.024, 0.016], localToWorld(BC, ribRot, [-0.008, -0.176, 0.032]), ribRot, 0, 'ac_book_ribbon_tip');
  // floating rune diamond + motes above the tome
  octa(Glow, [0.026, 0.018, 0.044], [0.02, -0.295, 0.878], [0, 0.3, 0.2], 'ac_rune');
  octa(Glow, [0.013, 0.012, 0.017], [0.095, -0.285, 0.845], [0.2, 0.3, 0.4], 'ac_mote');
  octa(Glow, [0.011, 0.012, 0.015], [-0.045, -0.298, 0.83], [0.3, 0.2, 0.5], 'ac_mote');

  // --- leather satchel on +X hip with scrolls + cross-body strap ---
  shape(Leather, [0.155, 0.105, 0.165], [0.205, -0.045, 0.47], [0, 0.12, 0.32], null, 0.028, 'ac_satchel');
  shape(Leather, [0.16, 0.038, 0.095], [0.19, -0.102, 0.505], [0.15, 0.12, 0.32], null, 0.012, 'ac_satchel_flap');
  box(Brass, [0.042, 0.026, 0.046], [0.205, -0.132, 0.497], [0.15, 0.12, 0.32], 0, 'ac_satchel_buckle');
  beam(Leather, [0.20, -0.105, 0.82], [-0.11, -0.136, 0.60], 0.052, 0.028, 0, 'ac_satchel_strap', [0, 0, 1]);
  octa(Brass, [0.024, 0.018, 0.032], [0.05, -0.134, 0.713], [0.1, 0, 0.2], 'ac_strap_stud');
  const sc1a = [0.178, -0.03, 0.515], sc1b = [0.212, -0.005, 0.70];
  limb(Parchment, sc1a, sc1b, 0.03, 0.03, 6, 'ac_scroll');
  limb(Brass, lerp3(sc1a, sc1b, 0.88), lerp3(sc1a, sc1b, 1.0), 0.034, 0.033, 6, 'ac_scroll_cap');
  const sc2a = [0.245, -0.03, 0.515], sc2b = [0.288, -0.045, 0.665];
  limb(Parchment, sc2a, sc2b, 0.026, 0.026, 6, 'ac_scroll');
  limb(Brass, lerp3(sc2a, sc2b, 0.87), lerp3(sc2a, sc2b, 1.0), 0.03, 0.029, 6, 'ac_scroll_cap');
  limb(Violet, lerp3(sc2a, sc2b, 0.42), lerp3(sc2a, sc2b, 0.55), 0.03, 0.03, 6, 'ac_scroll_ribbon');

  // --- head: warm face, glowing eyes, violet parted hair, thick side braid, brass circlet ---
  limb(Skin, [0, 0, 0.85], [0, -0.005, 0.905], 0.036, 0.035, 6, 'ac_neck');
  ico(Skin, [0.097, 0.094, 0.103], [0, -0.035, 0.948], null, 2, 'ac_face');
  ico(Skin, [0.018, 0.02, 0.02], [0, -0.129, 0.94], null, 1, 'ac_nose');
  box(Leather, [0.03, 0.012, 0.011], [0, -0.124, 0.912], null, 0, 'ac_lip');
  for (const sx of [-1, 1]) {
    box(Leather, [0.044, 0.014, 0.024], [sx * 0.037, -0.12, 0.96], [0, 0, sx * 0.1], 0, 'ac_eye_socket');
    octa(Glow, [0.013, 0.008, 0.015], [sx * 0.037, -0.131, 0.961], null, 'ac_eye');
    box(Violet, [0.044, 0.016, 0.013], [sx * 0.038, -0.119, 0.987], [0, 0, -sx * 0.14], 0, 'ac_brow');
  }
  ico(Violet, [0.116, 0.112, 0.112], [0, 0.026, 0.958], null, 2, 'ac_hair');
  shape(Violet, [0.165, 0.052, 0.046], [0, -0.094, 1.012], [-0.18, 0, 0], null, 0.012, 'ac_fringe');
  // single visible side lock on +X (the braid hangs on -X)
  limb(Violet, [0.09, -0.055, 0.985], [0.106, -0.088, 0.855], 0.034, 0.022, 6, 'ac_lock');
  // thick three-segment braid swept outside the -X shoulder (clear of the tome)
  limb(Violet, [-0.10, -0.045, 0.925], [-0.15, -0.085, 0.855], 0.036, 0.03, 6, 'ac_braid');
  limb(Violet, [-0.15, -0.085, 0.855], [-0.172, -0.10, 0.785], 0.03, 0.026, 6, 'ac_braid');
  limb(Violet, [-0.172, -0.10, 0.785], [-0.18, -0.112, 0.72], 0.026, 0.018, 6, 'ac_braid');
  octa(Brass, [0.034, 0.03, 0.036], [-0.164, -0.095, 0.818], null, 'ac_braid_bead');
  octa(Brass, [0.028, 0.026, 0.032], [-0.178, -0.108, 0.75], null, 'ac_braid_bead');
  limb(Violet, [-0.18, -0.112, 0.72], [-0.185, -0.122, 0.665], 0.02, 0.0, 6, 'ac_braid_tip');
  // second braid hint at the rear +X for the rear view
  limb(Violet, [0.098, 0.03, 0.915], [0.13, 0.078, 0.785], 0.032, 0.02, 6, 'ac_braid_back');
  octa(Brass, [0.026, 0.024, 0.028], [0.128, 0.075, 0.795], null, 'ac_braid_bead');
  // brass circlet + glowing brow gem + studs + twin peak points
  arc(Brass, 5, 0.084, 0.018, 0.03, [0, -0.112, 0.958], 2 * Math.PI * (15 / 360), 2 * Math.PI * (165 / 360), 'ac_circlet', 0);
  octa(Glow, [0.022, 0.016, 0.034], [0, -0.134, 1.012], null, 'ac_circlet_gem');
  for (const sx of [-1, 1]) {
    octa(Brass, [0.02, 0.018, 0.026], [sx * 0.079, -0.122, 0.99], null, 'ac_circlet_stud');
    octa(Brass, [0.016, 0.014, 0.03], [sx * 0.028, -0.118, 1.043], [0, -sx * 0.3, 0], 'ac_circlet_peak');
  }
}

// ===========================================================================
// 2. mini_seren — definitive moonlit Nightwatch ranger lead
// ===========================================================================

function buildSeren() {
  const Navy = makeMat('SerenNavy', '#1a274e', 0.80, 0.0);
  const Violet = makeMat('SerenViolet', '#3f2a73', 0.72, 0.0);
  const Silver = makeMat('SerenSilver', '#d8e0f0', 0.30, 0.78);
  const Hair = makeMat('SerenHair', '#e4e7f0', 0.58, 0.0);
  const Skin = makeMat('SerenSkin', '#e8b99a', 0.66, 0.0);
  const Leather = makeMat('SerenLeather', '#4c3320', 0.84, 0.0);
  const Cyan = makeMat('SerenCyan', '#8cecff', 0.25, 0.0, '#78e4ff', 3.0);

  // --- boots, leggings, knee guards (Z = 0) ---
  for (const sx of [-1, 1]) {
    shape(Leather, [0.108, 0.215, 0.095], [sx * 0.10, -0.035, 0.0475], [0, 0, sx * 0.08], null, 0.022, 'sr_boot');
    shape(Silver, [0.095, 0.062, 0.05], [sx * 0.103, -0.142, 0.036], [0, 0, sx * 0.08], null, 0, 'sr_toecap');
    shape(Navy, [0.122, 0.15, 0.06], [sx * 0.098, -0.005, 0.128], [0, 0, sx * 0.08], null, 0, 'sr_boot_cuff');
    limb(Violet, [sx * 0.098, 0.0, 0.14], [sx * 0.088, 0.0, 0.375], 0.058, 0.074, 6, 'sr_leg');
    ico(Leather, [0.062, 0.058, 0.062], [sx * 0.088, -0.056, 0.39], null, 1, 'sr_knee');
    octa(Silver, [0.026, 0.014, 0.03], [sx * 0.088, -0.108, 0.39], null, 'sr_knee_stud');
  }

  // --- tunic skirt, layered hip tassets, violet tabard, belt + buckle ---
  ringLoft(Navy, [
    { z: 0.40, rx: 0.17, ry: 0.14 },
    { z: 0.50, rx: 0.16, ry: 0.13 },
    { z: 0.585, rx: 0.143, ry: 0.115 },
  ], 8, false, 'sr_skirt');
  for (const sx of [-1, 1]) {
    shape(Navy, [0.082, 0.185, 0.185], [sx * 0.205, -0.02, 0.455], [0, sx * 0.25, 0], null, 0, 'sr_tasset');
    box(Silver, [0.086, 0.19, 0.022], [sx * 0.223, -0.02, 0.366], [0, sx * 0.25, 0], 0, 'sr_tasset_trim');
    octa(Silver, [0.02, 0.014, 0.024], [sx * 0.208, -0.116, 0.466], [0, sx * 0.25, 0], 'sr_tasset_stud');
  }
  shape(Violet, [0.118, 0.032, 0.27], [0, -0.142, 0.455], [-0.10, 0, 0], dTaperBot(0.72, 1), 0.008, 'sr_tabard');
  box(Silver, [0.09, 0.034, 0.03], [0, -0.158, 0.338], [-0.10, 0, 0], 0, 'sr_tabard_trim');
  octa(Silver, [0.028, 0.016, 0.038], [0, -0.168, 0.42], [-0.10, 0, 0], 'sr_tabard_emblem');
  octa(Cyan, [0.013, 0.012, 0.018], [0, -0.180, 0.42], [-0.10, 0, 0], 'sr_tabard_gem');
  cone(Leather, 8, 0.154, 0.154, 0.05, [0, 0, 0.58], null, 'sr_belt', [1, 0.82, 1]);
  box(Silver, [0.062, 0.03, 0.056], [0, -0.134, 0.58], null, 0, 'sr_buckle');
  octa(Cyan, [0.016, 0.014, 0.02], [0, -0.155, 0.58], null, 'sr_buckle_gem');

  // --- torso, leather cuirass with silver trim + moon-and-star crest ---
  ringLoft(Navy, [
    { z: 0.585, rx: 0.142, ry: 0.113 },
    { z: 0.70, rx: 0.156, ry: 0.121 },
    { z: 0.83, rx: 0.10, ry: 0.085 },
  ], 8, false, 'sr_torso');
  shape(Leather, [0.275, 0.064, 0.20], [0, -0.108, 0.706], null, dTaperBot(0.78, 1), 0.024, 'sr_cuirass');
  box(Silver, [0.245, 0.03, 0.026], [0, -0.136, 0.782], [0.10, 0, 0], 0, 'sr_cuirass_trim');
  arc(Silver, 5, 0.04, 0.018, 0.026, [0, -0.148, 0.708], 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'sr_crest_crescent', 0);
  octa(Cyan, [0.022, 0.014, 0.026], [0, -0.16, 0.728], null, 'sr_crest_star');

  // --- violet scarf cowl + silver crescent pin with cyan star ---
  ringLoft(Violet, [
    { z: 0.795, rx: 0.19, ry: 0.148 },
    { z: 0.838, rx: 0.172, ry: 0.138 },
    { z: 0.872, rx: 0.115, ry: 0.10 },
    { z: 0.888, rx: 0.085, ry: 0.075 },
  ], 8, false, 'sr_scarf');
  arc(Silver, 5, 0.042, 0.02, 0.026, [0, -0.168, 0.802], 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'sr_crescent_pin', 0);
  octa(Cyan, [0.02, 0.016, 0.024], [-0.005, -0.182, 0.822], null, 'sr_pin_star');

  // --- navy shoulder capelet with violet under-trim ---
  ringLoft(Navy, [
    { z: 0.872, rx: 0.105, ry: 0.09 },
    { z: 0.832, rx: 0.19, ry: 0.14 },
    { z: 0.787, rx: 0.248, ry: 0.168 },
    { z: 0.757, rx: 0.27, ry: 0.178 },
  ], 10, false, 'sr_capelet');
  cone(Violet, 10, 0.273, 0.267, 0.026, [0, 0, 0.746], null, 'sr_capelet_trim', [1, 0.655, 1]);

  // --- flowing double-layer cape: navy outer panels + silver hem, violet inner layer ---
  shape(Navy, [0.46, 0.055, 0.28], [0.02, 0.172, 0.72], [0.12, 0, 0.05], dTaperTop(0.82, 1), 0, 'sr_cape_top');
  shape(Navy, [0.50, 0.06, 0.34], [0.062, 0.212, 0.52], [0.15, 0, 0.09], dTaperTop(0.9, 1), 0.014, 'sr_cape_mid');
  shape(Navy, [0.40, 0.055, 0.30], [0.15, 0.245, 0.34], [0.15, 0, 0.22], dTaperTop(0.92, 1), 0.012, 'sr_cape_low');
  box(Silver, [0.385, 0.058, 0.03], [0.144, 0.268, 0.192], [0.15, 0, 0.22], 0, 'sr_cape_hem');
  shape(Violet, [0.42, 0.05, 0.37], [0.03, 0.20, 0.305], [0.16, 0, 0.08], dTaperTop(0.9, 1), 0.012, 'sr_cape_inner');
  shape(Navy, [0.09, 0.06, 0.34], [-0.235, 0.16, 0.45], [0.14, 0, -0.14], dTaperTop(1, 0.8), 0.012, 'sr_cape_side');
  shape(Violet, [0.045, 0.05, 0.33], [-0.185, 0.185, 0.44], [0.14, 0, -0.20], dTaperTop(1, 0.8), 0, 'sr_cape_side_lining');
  box(Silver, [0.09, 0.06, 0.028], [-0.232, 0.184, 0.282], [0.14, 0, -0.14], 0, 'sr_cape_side_hem');
  for (const [tx, ty, tz, rz] of [[-0.045, 0.292, 0.17, 0.22], [0.075, 0.30, 0.155, 0.22], [0.20, 0.288, 0.175, 0.22], [0.305, 0.262, 0.22, 0.22]]) {
    cone(Navy, 4, 0.062, 0.0, 0.15, [tx, ty, tz], [Math.PI, 0, rz], 'sr_cape_tatter');
  }


  // --- back quiver with silver rim/band and cross-fletched arrows ---
  const qA = [0.135, 0.205, 0.42], qB = [0.262, 0.248, 0.79];
  limb(Leather, qA, qB, 0.052, 0.062, 8, 'sr_quiver');
  limb(Silver, lerp3(qA, qB, 0.935), lerp3(qA, qB, 1.03), 0.068, 0.068, 6, 'sr_quiver_rim');
  limb(Silver, lerp3(qA, qB, 0.40), lerp3(qA, qB, 0.50), 0.063, 0.065, 6, 'sr_quiver_band');
  const arrows = [
    { a: [0.262, 0.245, 0.80], b: [0.292, 0.272, 0.955], fins: 2 },
    { a: [0.225, 0.24, 0.805], b: [0.228, 0.253, 0.972], fins: 1 },
    { a: [0.285, 0.245, 0.785], b: [0.345, 0.262, 0.918], fins: 1 },
  ];
  for (const ar of arrows) {
    limb(Silver, ar.a, ar.b, 0.008, 0.008, 4, 'sr_arrow');
    const f0 = lerp3(ar.a, ar.b, 0.70), f1 = lerp3(ar.a, ar.b, 0.97);
    beam(Cyan, f0, f1, 0.04, 0.008, 0, 'sr_fletch', [1, 0, 0]);
    if (ar.fins > 1) beam(Cyan, f0, f1, 0.008, 0.04, 0, 'sr_fletch', [0, 1, 0]);
  }

  // --- layered pauldrons: navy caps + silver plates/lames + studs ---
  shape(Navy, [0.135, 0.17, 0.075], [-0.238, -0.005, 0.828], [0, -0.32, 0], dTaperBot(0.85, 0.9), 0.018, 'sr_guard_l');
  shape(Silver, [0.115, 0.15, 0.045], [-0.268, -0.005, 0.782], [0, -0.55, 0], null, 0.012, 'sr_guard_l_lame');
  octa(Silver, [0.03, 0.02, 0.03], [-0.247, -0.095, 0.848], null, 'sr_guard_stud');
  shape(Navy, [0.135, 0.17, 0.075], [0.235, 0.005, 0.826], [0, 0.32, 0], dTaperBot(0.85, 0.9), 0.018, 'sr_guard_r');
  shape(Silver, [0.105, 0.14, 0.04], [0.249, 0.005, 0.86], [0, 0.32, 0], null, 0.012, 'sr_guard_r_plate');
  octa(Silver, [0.03, 0.02, 0.03], [0.243, -0.085, 0.842], null, 'sr_guard_stud');

  // --- arms: -X extends the bow, +X draws the glowing string to cheek ---
  const shBow = [-0.19, 0.0, 0.785], elBow = [-0.245, -0.11, 0.71], handBow = [-0.232, -0.262, 0.672];
  limb(Navy, shBow, elBow, 0.062, 0.056, 6, 'sr_uarm_bow');
  limb(Leather, elBow, lerp3(elBow, handBow, 0.86), 0.056, 0.044, 6, 'sr_bracer_bow');
  limb(Silver, lerp3(elBow, handBow, 0.58), lerp3(elBow, handBow, 0.74), 0.059, 0.056, 6, 'sr_bracer_band_bow');
  octa(Silver, [0.026, 0.02, 0.028], [-0.236, -0.209, 0.742], [0.3, 0, 0.2], 'sr_bracer_stud_bow');
  ico(Leather, [0.046, 0.05, 0.052], handBow, null, 1, 'sr_hand_bow');
  const shDraw = [0.19, 0.0, 0.785], elDraw = [0.278, -0.115, 0.755], handDraw = [-0.028, -0.18, 0.703];
  limb(Navy, shDraw, elDraw, 0.064, 0.057, 6, 'sr_uarm_draw');
  limb(Leather, elDraw, lerp3(elDraw, handDraw, 0.88), 0.057, 0.044, 6, 'sr_bracer_draw');
  limb(Silver, lerp3(elDraw, handDraw, 0.60), lerp3(elDraw, handDraw, 0.76), 0.06, 0.057, 6, 'sr_bracer_band_draw');
  octa(Silver, [0.026, 0.02, 0.028], [0.070, -0.159, 0.772], [0, 0, 0.2], 'sr_bracer_stud_draw');
  ico(Leather, [0.046, 0.05, 0.052], handDraw, null, 1, 'sr_hand_draw');

  // --- recurve moon-bow: sculpted limbs, leather grip, silver collars, glow inlays, string + nocked arrow ---
  const bx = -0.238;
  const bowPts = [
    [bx, -0.105, 0.318], [bx, -0.155, 0.332], [bx, -0.212, 0.382], [bx, -0.256, 0.462],
    [bx, -0.278, 0.555], [bx, -0.286, 0.672], [bx, -0.278, 0.79], [bx, -0.256, 0.882],
    [bx, -0.212, 0.962], [bx, -0.155, 1.012], [bx, -0.105, 1.026],
  ];
  tubePolyline(Silver, bowPts, [0.011, 0.017, 0.021, 0.024, 0.028, 0.034, 0.028, 0.024, 0.021, 0.017, 0.011], 4, [1, 0, 0], 'sr_bow');
  limb(Leather, [bx, -0.292, 0.61], [bx, -0.292, 0.734], 0.032, 0.032, 6, 'sr_bow_grip');
  limb(Silver, [bx, -0.292, 0.594], [bx, -0.292, 0.616], 0.038, 0.038, 6, 'sr_bow_collar');
  limb(Silver, [bx, -0.292, 0.728], [bx, -0.292, 0.75], 0.038, 0.038, 6, 'sr_bow_collar');
  octa(Silver, [0.022, 0.03, 0.036], [bx, -0.094, 0.304], [0.4, 0, 0], 'sr_bow_tip');
  octa(Silver, [0.022, 0.03, 0.036], [bx, -0.094, 1.036], [-0.4, 0, 0], 'sr_bow_tip');
  octa(Cyan, [0.015, 0.022, 0.02], [bx, -0.274, 0.882], null, 'sr_bow_gem');
  octa(Cyan, [0.015, 0.022, 0.02], [bx, -0.274, 0.462], null, 'sr_bow_gem');
  const nock = [-0.036, -0.178, 0.706];
  limb(Cyan, [bx, -0.105, 1.02], nock, 0.007, 0.007, 4, 'sr_string');
  limb(Cyan, [bx, -0.105, 0.324], nock, 0.007, 0.007, 4, 'sr_string');
  const ad = [-0.80, -0.60, -0.02];
  const alen = Math.hypot(ad[0], ad[1], ad[2]);
  const ah = [ad[0] / alen, ad[1] / alen, ad[2] / alen];
  const ap = (t) => [nock[0] + ah[0] * t, nock[1] + ah[1] * t, nock[2] + ah[2] * t];
  limb(Silver, ap(0.015), ap(0.30), 0.008, 0.008, 4, 'sr_arrow_shaft');
  limb(Cyan, ap(0.292), ap(0.37), 0.027, 0.0, 4, 'sr_arrowhead');
  const angZ = Math.atan2(ah[1], ah[0]);
  const fl = ap(0.085);
  box(Cyan, [0.085, 0.014, 0.03], [fl[0], fl[1], fl[2]], [-0.05, 0, angZ], 0, 'sr_fletch');
  box(Cyan, [0.085, 0.03, 0.014], [fl[0], fl[1], fl[2]], [-0.05, 0, angZ], 0, 'sr_fletch');

  // --- star / moon charm dangling from the -X hip ---
  limb(Silver, [-0.14, -0.108, 0.572], [-0.168, -0.142, 0.528], 0.007, 0.007, 4, 'sr_charm_chain');
  arc(Silver, 4, 0.034, 0.015, 0.018, [-0.17, -0.144, 0.495], 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 'sr_charm_moon', 0);
  octa(Cyan, [0.02, 0.012, 0.022], [-0.17, -0.158, 0.516], null, 'sr_charm_star');

  // --- head: warm face, cyan eyes, silver-white hair + tiara, sculpted hood with violet lining ---
  limb(Skin, [0, 0, 0.825], [0, -0.005, 0.88], 0.038, 0.036, 6, 'sr_neck');
  ico(Skin, [0.096, 0.092, 0.104], [0, -0.05, 0.92], null, 2, 'sr_face');
  ico(Skin, [0.016, 0.02, 0.018], [0, -0.142, 0.912], null, 1, 'sr_nose');
  box(Violet, [0.03, 0.012, 0.011], [0, -0.136, 0.888], null, 0, 'sr_lip');
  for (const sx of [-1, 1]) {
    box(Navy, [0.042, 0.014, 0.022], [sx * 0.037, -0.132, 0.933], [0, 0, sx * 0.12], 0, 'sr_eye_socket');
    octa(Cyan, [0.014, 0.008, 0.015], [sx * 0.037, -0.141, 0.934], null, 'sr_eye');
    box(Silver, [0.046, 0.014, 0.011], [sx * 0.037, -0.129, 0.954], [0, 0, -sx * 0.18], 0, 'sr_brow');
  }
  ico(Hair, [0.108, 0.104, 0.10], [0, 0.012, 0.945], null, 2, 'sr_hair');
  shape(Hair, [0.16, 0.055, 0.048], [0, -0.105, 0.978], [-0.16, 0, 0], null, 0.014, 'sr_fringe');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.09, -0.068, 0.962], [sx * 0.106, -0.108, 0.862], 0.038, 0.028, 6, 'sr_lock');
    limb(Hair, [sx * 0.106, -0.108, 0.862], [sx * 0.098, -0.124, 0.768], 0.028, 0.012, 4, 'sr_lock');
  }
  octa(Silver, [0.026, 0.024, 0.022], [-0.106, -0.108, 0.862], null, 'sr_hair_tie');
  // sculpted hood + peak + rim + violet inner lining + temple studs
  ico(Navy, [0.148, 0.15, 0.138], [0, 0.028, 0.934], null, 2, 'sr_hood');
  cone(Navy, 5, 0.09, 0.0, 0.15, [0, 0.095, 1.005], [-0.85, 0, 0], 'sr_hood_peak');
  arc(Navy, 6, 0.122, 0.044, 0.085, [0, -0.042, 0.925], 2 * Math.PI * (18 / 360), 2 * Math.PI * (162 / 360), 'sr_hood_rim', 0);
  arc(Violet, 5, 0.104, 0.024, 0.06, [0, -0.075, 0.925], 2 * Math.PI * (20 / 360), 2 * Math.PI * (160 / 360), 'sr_hood_lining', 0);
  for (const sx of [-1, 1]) {
    octa(Silver, [0.026, 0.022, 0.026], [sx * 0.122, -0.082, 0.95], null, 'sr_hood_clasp');
  }
  // slim silver tiara with cyan brow gem
  arc(Silver, 5, 0.082, 0.016, 0.022, [0, -0.133, 0.962], 2 * Math.PI * (25 / 360), 2 * Math.PI * (155 / 360), 'sr_tiara', 0);
  octa(Cyan, [0.015, 0.014, 0.022], [0, -0.15, 1.006], null, 'sr_tiara_gem');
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
  armory_acolyte: { name: 'mini_armory_acolyte', height: [0.92, 1.08] },
  seren: { name: 'mini_seren', height: [0.92, 1.08] },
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
  const groups = Object.entries(groupTris).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k}:${v}`).join(' ');
  const problems = [];
  if (tris > 2800) problems.push(`over triangle budget (${tris} > 2800) [${groups}]`);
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
    groups,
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
  { key: 'armory_acolyte', fn: buildArmoryAcolyte },
  { key: 'seren', fn: buildSeren },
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
    groups: stats.groups,
    bounds: stats.bounds,
    height: +(stats.bounds.max[2] - stats.bounds.min[2]).toFixed(4),
    bytes: stats.export.bytes,
    glb_triangles: stats.export.glb_triangles,
    glb_materials: stats.export.glb_materials,
    glb_primitives: stats.export.glb_primitives,
    sheet: sheet.path,
    sheet_ms: sheet.elapsed_ms,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
