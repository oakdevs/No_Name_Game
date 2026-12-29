// Baku Psychoscript: Wave-2 detail/uniqueness iteration for group char07.
//
// Run (wrapped in the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char07"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_char07.js
//   '
//
// Outputs (single joined multi-material GLB each, <= 2800 tris / <= 7 mats):
//   assets/models/units/mini_draven.glb      (Nightwatch lantern warden, h 0.92..1.08)
//   assets/models/units/mini_veil_queen.glb  (Nightwatch final boss,      h 1.10..1.22)
// QA sheets:
//   /tmp/baku_qa/iterate_draven.png
//   /tmp/baku_qa/iterate_veil_queen.png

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
let triLog = {};

function resetParts() { parts = []; triLog = {}; }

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
  try {
    const me = ob.data;
    me.calc_loop_triangles();
    const n = me.loop_triangles.length;
    const key = (name || mat.name).split('_').slice(0, 2).join('_');
    triLog[key] = (triLog[key] || 0) + n;
  } catch (e) {}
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

function finishMesh(me, verts, faces, name) {
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return ob;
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
  const ob = finishMesh(me, verts, faces, name || 'octa');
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
  const ob = finishMesh(me, verts, faces, name || 'plate');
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
  const ob = finishMesh(me, verts, faces, name);
  return register(ob, mat, name);
}

// Rotate a point around `c`: tilt about X first, then yaw about Z.
function xformAround(p, c, yaw, tiltX) {
  let x = p[0] - c[0], y = p[1] - c[1], z = p[2] - c[2];
  if (tiltX) {
    const ct = Math.cos(tiltX), st = Math.sin(tiltX);
    const y2 = y * ct - z * st;
    const z2 = y * st + z * ct;
    y = y2; z = z2;
  }
  if (yaw) {
    const cy = Math.cos(yaw), sy = Math.sin(yaw);
    const x2 = x * cy - y * sy;
    const y2 = x * sy + y * cy;
    x = x2; y = y2;
  }
  return [c[0] + x, c[1] + y, c[2] + z];
}

// Tapered-horn crescent prism lying in the XZ plane (horns at a0 and a1,
// thickest in the middle), extruded `depth` along Y. 8*segs + 4 tris.
function crescent(mat, center, R, thick, a0, a1, segs, depth, name, opts) {
  const o = opts || {};
  const taper = o.taper ?? 0.65;
  const yaw = o.yaw || 0, tiltX = o.tiltX || 0;
  const verts = [];
  const idx = [];
  for (let i = 0; i <= segs; i++) {
    const t = i / segs;
    const a = a0 + (a1 - a0) * t;
    const th = Math.max(0.008, thick * Math.pow(Math.max(0, Math.sin(Math.PI * t)), taper));
    const rin = R - th;
    const ca = Math.cos(a), sa = Math.sin(a);
    const base = verts.length;
    const mk = (rad, dy) => xformAround([center[0] + rad * ca, center[1] + dy, center[2] + rad * sa], center, yaw, tiltX);
    verts.push(mk(R, -depth / 2));   // outer front
    verts.push(mk(rin, -depth / 2)); // inner front
    verts.push(mk(R, depth / 2));    // outer back
    verts.push(mk(rin, depth / 2));  // inner back
    idx.push(base);
  }
  const faces = [];
  for (let i = 0; i < segs; i++) {
    const A = idx[i], B = idx[i + 1];
    faces.push([A + 0, B + 0, B + 1, A + 1]);
    faces.push([A + 2, A + 3, B + 3, B + 2]);
    faces.push([A + 0, A + 2, B + 2, B + 0]);
    faces.push([A + 1, B + 1, B + 3, A + 3]);
  }
  const S = idx[0], E = idx[segs];
  faces.push([S + 0, S + 1, S + 3, S + 2]);
  faces.push([E + 0, E + 2, E + 3, E + 1]);
  const me = D.meshes.new(name || 'crescent');
  const ob = finishMesh(me, verts, faces, name || 'crescent');
  return register(ob, mat, name);
}

// Closed annulus ring in the XZ plane, extruded `depth` along Y. 8*segs tris.
function ringBand(mat, center, rOut, rIn, depth, segs, name, opts) {
  const o = opts || {};
  const yaw = o.yaw || 0, tiltX = o.tiltX || 0;
  const verts = [];
  const idx = [];
  for (let i = 0; i < segs; i++) {
    const a = (2 * Math.PI * i) / segs;
    const ca = Math.cos(a), sa = Math.sin(a);
    const base = verts.length;
    const mk = (rad, dy) => xformAround([center[0] + rad * ca, center[1] + dy, center[2] + rad * sa], center, yaw, tiltX);
    verts.push(mk(rOut, -depth / 2));
    verts.push(mk(rIn, -depth / 2));
    verts.push(mk(rOut, depth / 2));
    verts.push(mk(rIn, depth / 2));
    idx.push(base);
  }
  const faces = [];
  for (let i = 0; i < segs; i++) {
    const A = idx[i], B = idx[(i + 1) % segs];
    faces.push([A + 0, B + 0, B + 1, A + 1]);
    faces.push([A + 2, A + 3, B + 3, B + 2]);
    faces.push([A + 0, A + 2, B + 2, B + 0]);
    faces.push([A + 1, B + 1, B + 3, A + 3]);
  }
  const me = D.meshes.new(name || 'ringband');
  const ob = finishMesh(me, verts, faces, name || 'ringband');
  return register(ob, mat, name);
}

// 4-point star prism in the XZ plane: 32 tris.
function star4(mat, r, rIn, depth, loc, rot, name) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = (2 * Math.PI * i) / 8;
    const rr = i % 2 === 0 ? r : rIn;
    pts.push([rr * Math.cos(a), rr * Math.sin(a)]);
  }
  const verts = [];
  for (const [x, z] of pts) verts.push([x, -depth / 2, z]);
  for (const [x, z] of pts) verts.push([x, depth / 2, z]);
  verts.push([0, -depth / 2, 0]);
  verts.push([0, depth / 2, 0]);
  const faces = [];
  for (let i = 0; i < 8; i++) {
    const j = (i + 1) % 8;
    faces.push([16, i, j]);
    faces.push([17, 8 + j, 8 + i]);
    faces.push([i, 8 + i, 8 + j, j]);
  }
  const me = D.meshes.new(name || 'star');
  const ob = finishMesh(me, verts, faces, name || 'star');
  ob.data.transform(TRS(loc, rot, [1, 1, 1]));
  ob.data.update();
  return register(ob, mat, name);
}

// ===========================================================================
// 1. mini_draven — Nightwatch lantern warden (lead): heavier, more ornate
//    dark-teal + slate plate with brass trim and amber inlays. Layered
//    mantle + hooded cloak with brass hem, crested layered pauldrons, a
//    round lantern-boss shield with radial brass ribs and amber studs, and a
//    tall lantern-halberd with leaf spearhead, bearded axe blade, back fluke,
//    smooth brass crook, caged amber lantern and twin teal tassels.
// ===========================================================================

function buildDraven() {
  const Teal = makeMat('DravenTeal', '#1f5560', 0.76, 0.0);
  const Slate = makeMat('DravenSlate', '#3f5365', 0.45, 0.62);
  const Steel = makeMat('DravenSteel', '#b0bdcb', 0.27, 0.88);
  const Brass = makeMat('DravenBrass', '#cd9a40', 0.34, 0.82);
  const Leather = makeMat('DravenLeather', '#55371f', 0.86, 0.0);
  const Amber = makeMat('DravenAmber', '#e5952a', 0.30, 0.0, '#ff7d12', 1.0);
  const Skin = makeMat('DravenSkin', '#cf9568', 0.68, 0.0);

  // --- boots, greaves, kite shin plates, knee cops (grounded Z=0) ---
  for (const sx of [-1, 1]) {
    shape(Slate, [0.15, 0.25, 0.12], [sx * 0.12, -0.035, 0.06], [0, 0, sx * 0.05], null, 0.026, 'dr_boot');
    box(Steel, [0.115, 0.065, 0.055], [sx * 0.12, -0.15, 0.05], [0, 0, sx * 0.05], 0, 'dr_toecap');
    limb(Slate, [sx * 0.12, -0.005, 0.12], [sx * 0.112, 0.0, 0.42], 0.085, 0.098, 6, 'dr_greave');
    plate(Steel, [
      [sx * 0.112, -0.105, 0.445], [sx * 0.156, -0.094, 0.355],
      [sx * 0.112, -0.104, 0.205], [sx * 0.068, -0.094, 0.355],
    ], [0, 0.032, 0], 0, 'dr_shin_plate');
    ico(Steel, [0.082, 0.078, 0.072], [sx * 0.112, -0.068, 0.435], null, 1, 'dr_knee');
    octa(Brass, [0.026, 0.022, 0.028], [sx * 0.112, -0.146, 0.435], null, 'dr_knee_stud');
  }

  // --- faulds, front teal tabard with brass hem + amber emblem, layered tassets, belt ---
  ringLoft(Slate, [
    { z: 0.385, rx: 0.238, ry: 0.186 },
    { z: 0.44, rx: 0.228, ry: 0.18 },
    { z: 0.495, rx: 0.20, ry: 0.158 },
    { z: 0.53, rx: 0.19, ry: 0.15 },
  ], 8, false, 'dr_faulds');
  shape(Teal, [0.16, 0.04, 0.38], [0, -0.195, 0.355], [-0.11, 0, 0], dTaperBot(0.78, 1), 0, 'dr_tabard');
  box(Brass, [0.132, 0.046, 0.032], [0, -0.228, 0.183], [-0.11, 0, 0], 0, 'dr_tabard_hem');
  box(Brass, [0.082, 0.024, 0.082], [0, -0.216, 0.468], [-0.11, Math.PI / 4, 0], 0, 'dr_tabard_emblem');
  octa(Amber, [0.026, 0.02, 0.032], [0, -0.232, 0.468], null, 'dr_tabard_gem');
  octa(Brass, [0.022, 0.014, 0.034], [0, -0.23, 0.405], null, 'dr_tabard_chevron');
  for (const sx of [-1, 1]) {
    shape(Slate, [0.08, 0.205, 0.165], [sx * 0.238, -0.005, 0.43], [0, sx * 0.22, 0], dTaperBot(0.82, 0.9), 0.018, 'dr_tasset');
    shape(Steel, [0.072, 0.18, 0.095], [sx * 0.252, -0.005, 0.345], [0, sx * 0.24, 0], null, 0, 'dr_tasset_lame');
    octa(Brass, [0.026, 0.022, 0.028], [sx * 0.262, -0.108, 0.452], null, 'dr_tasset_stud');
  }
  cone(Leather, 8, 0.20, 0.20, 0.055, [0, 0, 0.552], null, 'dr_belt', [1, 0.82, 1]);
  box(Brass, [0.085, 0.03, 0.068], [0, -0.172, 0.552], null, 0, 'dr_buckle');
  octa(Amber, [0.026, 0.018, 0.03], [0, -0.191, 0.552], null, 'dr_buckle_gem');
  box(Leather, [0.09, 0.075, 0.105], [-0.17, -0.105, 0.487], [0, 0, -0.3], 0, 'dr_pouch');
  octa(Brass, [0.018, 0.014, 0.02], [-0.184, -0.147, 0.515], [0, 0, -0.3], 'dr_pouch_clasp');

  // --- cuirass, ornate steel breastplate with brass trim, ridge, amber inlays & gorget ---
  ringLoft(Slate, [
    { z: 0.57, rx: 0.19, ry: 0.15 },
    { z: 0.66, rx: 0.21, ry: 0.16 },
    { z: 0.765, rx: 0.238, ry: 0.172 },
    { z: 0.835, rx: 0.185, ry: 0.142 },
    { z: 0.875, rx: 0.12, ry: 0.105 },
  ], 8, false, 'dr_cuirass');
  shape(Steel, [0.30, 0.065, 0.205], [0, -0.158, 0.715], null, dTaperBot(0.76, 1), 0.022, 'dr_breastplate');
  box(Brass, [0.22, 0.032, 0.03], [0, -0.183, 0.8], [0.12, 0, 0], 0, 'dr_collar_trim');
  box(Brass, [0.022, 0.03, 0.168], [0, -0.196, 0.70], null, 0, 'dr_plate_ridge');
  box(Brass, [0.19, 0.03, 0.026], [0, -0.191, 0.622], null, 0, 'dr_plate_band');
  box(Brass, [0.086, 0.024, 0.086], [0, -0.204, 0.73], [0, Math.PI / 4, 0], 0, 'dr_chest_emblem');
  octa(Amber, [0.028, 0.022, 0.034], [0, -0.218, 0.73], null, 'dr_chest_gem');
  for (const sx of [-1, 1]) {
    octa(Amber, [0.014, 0.013, 0.026], [sx * 0.098, -0.198, 0.745], null, 'dr_chest_inlay');
  }

  // --- layered teal mantle (long scalloped layer + short collar cape + clasp) ---
  ringLoft(Teal, [
    { z: 0.895, rx: 0.095, ry: 0.085 },
    { z: 0.862, rx: 0.17, ry: 0.13 },
    { z: 0.815, rx: 0.235, ry: 0.168 },
    { z: 0.772, rx: 0.27, ry: 0.188 },
  ], 8, false, 'dr_mantle');
  cone(Brass, 8, 0.273, 0.268, 0.024, [0, 0, 0.765], null, 'dr_mantle_trim', [1, 0.70, 1]);
  // scalloped hanging mantle points around the hem
  const mpts = [[0, -0.196, 0.69], [0.15, -0.162, 0.728], [-0.15, -0.162, 0.728]];
  for (const p of mpts) octa(Teal, [0.05, 0.03, 0.068], p, null, 'dr_mantle_point');
  ringLoft(Teal, [
    { z: 0.905, rx: 0.085, ry: 0.08 },
    { z: 0.878, rx: 0.15, ry: 0.118 },
    { z: 0.846, rx: 0.195, ry: 0.146 },
  ], 8, false, 'dr_mantle_upper');
  ico(Brass, [0.036, 0.026, 0.038], [0, -0.166, 0.785], null, 1, 'dr_mantle_clasp');
  octa(Amber, [0.02, 0.014, 0.024], [0, -0.194, 0.785], null, 'dr_mantle_gem');

  // --- crested layered pauldrons with brass edge trim and amber-diamond bosses ---
  for (const sx of [-1, 1]) {
    shape(Slate, [0.23, 0.275, 0.13], [sx * 0.268, 0.0, 0.878], [0, sx * 0.30, 0], dTaperBot(0.85, 0.9), 0.036, 'dr_pauldron');
    plate(Steel, [
      [sx * 0.19, -0.031, 0.93], [sx * 0.315, -0.031, 1.005], [sx * 0.385, -0.031, 0.94],
      [sx * 0.355, -0.031, 0.875], [sx * 0.25, -0.031, 0.90],
    ], [0, 0.062, 0], 0, 'dr_pauldron_crest');
    beam(Brass, [sx * 0.203, 0.0, 0.936], [sx * 0.315, 0.0, 1.004], 0.07, 0.02, 0, 'dr_crest_trim', [0, 1, 0]);
    shape(Steel, [0.19, 0.245, 0.085], [sx * 0.305, 0.0, 0.808], [0, sx * 0.50, 0], null, 0, 'dr_pauldron_lame');
    box(Brass, [0.052, 0.022, 0.052], [sx * 0.264, -0.14, 0.878], [0, sx * 0.30 + Math.PI / 4, 0], 0, 'dr_pauldron_plate');
    octa(Amber, [0.024, 0.018, 0.026], [sx * 0.264, -0.16, 0.878], null, 'dr_pauldron_gem');
  }

  // --- hooded layered teal cloak with slate lining, brass hem and tattered points ---
  shape(Teal, [0.23, 0.095, 0.17], [0, 0.15, 0.85], [0.35, 0, 0], dTaperTop(0.55, 0.7), 0, 'dr_hood');
  shape(Teal, [0.50, 0.065, 0.36], [0, 0.20, 0.70], [0.13, 0, 0], dTaperTop(0.80, 1), 0, 'dr_cloak_1');
  shape(Teal, [0.54, 0.065, 0.37], [0.02, 0.255, 0.47], [0.16, 0, 0.04], dTaperTop(0.88, 1), 0, 'dr_cloak_2');
  shape(Teal, [0.51, 0.06, 0.27], [0.055, 0.282, 0.262], [0.16, 0, 0.07], null, 0, 'dr_cloak_3');
  shape(Slate, [0.43, 0.045, 0.15], [0.06, 0.292, 0.155], [0.16, 0, 0.07], dTaperTop(0.96, 1), 0, 'dr_cloak_lining');
  box(Brass, [0.515, 0.068, 0.032], [0.07, 0.323, 0.142], [0.16, 0, 0.07], 0, 'dr_cloak_hem');
  // raised fold ridges + brass lantern-diamond heraldry on the cloak back
  box(Teal, [0.04, 0.05, 0.30], [-0.155, 0.292, 0.50], [0.16, 0, 0.04], 0, 'dr_cloak_fold');
  box(Teal, [0.04, 0.05, 0.30], [0.195, 0.292, 0.50], [0.16, 0, 0.04], 0, 'dr_cloak_fold');
  box(Brass, [0.095, 0.024, 0.095], [0.025, 0.278, 0.57], [0.14, Math.PI / 4, 0.04], 0, 'dr_cloak_emblem');
  octa(Amber, [0.026, 0.016, 0.032], [0.026, 0.296, 0.568], null, 'dr_cloak_gem');
  for (const p of [[-0.155, 0.33, 0.10], [-0.03, 0.34, 0.103], [0.10, 0.345, 0.105], [0.215, 0.335, 0.098]]) {
    octa(Teal, [0.06, 0.032, 0.092], p, [0, 0, 0.07], 'dr_tatter');
  }

  // --- arms: plate vambraces, steel couters & gauntlets ---
  const handH = [0.315, -0.168, 0.635];
  const elH = [0.345, -0.06, 0.705];
  limb(Slate, [0.255, 0.0, 0.80], elH, 0.082, 0.07, 6, 'dr_uarm_r');
  ico(Steel, [0.064, 0.064, 0.064], elH, null, 1, 'dr_elbow_r');
  limb(Slate, elH, handH, 0.068, 0.056, 6, 'dr_farm_r');
  limb(Steel, [elH[0] + (handH[0] - elH[0]) * 0.42, elH[1] + (handH[1] - elH[1]) * 0.42, elH[2] + (handH[2] - elH[2]) * 0.42],
    [elH[0] + (handH[0] - elH[0]) * 0.86, elH[1] + (handH[1] - elH[1]) * 0.86, elH[2] + (handH[2] - elH[2]) * 0.86],
    0.075, 0.065, 6, 'dr_vambrace_r');
  ico(Steel, [0.06, 0.062, 0.066], handH, null, 1, 'dr_gauntlet_r');

  const handS = [-0.265, -0.19, 0.64];
  const elS = [-0.32, -0.055, 0.705];
  limb(Slate, [-0.255, 0.0, 0.80], elS, 0.082, 0.07, 6, 'dr_uarm_l');
  ico(Steel, [0.064, 0.064, 0.064], elS, null, 1, 'dr_elbow_l');
  limb(Slate, elS, handS, 0.068, 0.056, 6, 'dr_farm_l');
  limb(Steel, [elS[0] + (handS[0] - elS[0]) * 0.42, elS[1] + (handS[1] - elS[1]) * 0.42, elS[2] + (handS[2] - elS[2]) * 0.42],
    [elS[0] + (handS[0] - elS[0]) * 0.86, elS[1] + (handS[1] - elS[1]) * 0.86, elS[2] + (handS[2] - elS[2]) * 0.86],
    0.075, 0.065, 6, 'dr_vambrace_l');
  ico(Steel, [0.06, 0.062, 0.066], handS, null, 1, 'dr_gauntlet_l');

  // --- round lantern-boss shield: layered discs, brass ring, radial ribs, amber studs ---
  const SC = [-0.25, -0.215, 0.64];
  const SR = [Math.PI / 2, 0, 0.10];
  const sn = [Math.sin(0.10), -Math.cos(0.10), 0];
  const sW = (p) => localToWorld(SC, SR, p);
  cone(Steel, 12, 0.164, 0.158, 0.04, SC, SR, 'dr_shield_rim');
  cone(Teal, 12, 0.139, 0.133, 0.04, sW([0, 0, 0.022]), SR, 'dr_shield_face');
  cone(Brass, 10, 0.088, 0.082, 0.03, sW([0, 0, 0.05]), SR, 'dr_shield_ring');
  octa(Amber, [0.036, 0.036, 0.024], sW([0, 0, 0.076]), SR, 'dr_shield_boss');
  for (let i = 0; i < 4; i++) {
    const a = (Math.PI / 2) * i;
    const ca = Math.cos(a), sa = Math.sin(a);
    beam(Brass, sW([0.064 * ca, 0.064 * sa, 0.05]), sW([0.142 * ca, 0.142 * sa, 0.05]), 0.026, 0.028, 0, 'dr_shield_rib', sn);
    octa(Amber, [0.018, 0.018, 0.012], sW([0.124 * ca, 0.124 * sa, 0.062]), SR, 'dr_shield_stud');
  }
  for (let i = 0; i < 4; i++) {
    const a = (Math.PI / 2) * i + Math.PI / 4;
    octa(Brass, [0.022, 0.022, 0.016], sW([0.152 * Math.cos(a), 0.152 * Math.sin(a), 0.036]), SR, 'dr_shield_rim_stud');
  }
  octa(Brass, [0.026, 0.026, 0.05], sW([0, 0.185, 0.0]), [0, 0, 0.10], 'dr_shield_finial');

  // --- head (shifted up to clear the mantle): face, steel-sclera eyes, full beard, brass headband ---
  limb(Skin, [0, 0.005, 0.85], [0, -0.008, 0.915], 0.06, 0.056, 6, 'dr_neck');
  ico(Skin, [0.10, 0.097, 0.108], [0, -0.045, 0.957], null, 2, 'dr_face');
  for (const sx of [-1, 1]) {
    box(Steel, [0.046, 0.015, 0.028], [sx * 0.044, -0.134, 0.968], [0, 0, sx * 0.08], 0, 'dr_eye');
    box(Leather, [0.022, 0.017, 0.026], [sx * 0.042, -0.14, 0.967], [0, 0, sx * 0.08], 0, 'dr_pupil');
    box(Leather, [0.056, 0.018, 0.015], [sx * 0.045, -0.134, 0.994], [0, -sx * 0.22, 0], 0, 'dr_brow');
    octa(Skin, [0.018, 0.02, 0.03], [sx * 0.098, -0.04, 0.957], null, 'dr_ear');
  }
  ico(Skin, [0.024, 0.026, 0.026], [0, -0.14, 0.942], null, 1, 'dr_nose');
  shape(Leather, [0.21, 0.20, 0.092], [0, 0.006, 1.006], [-0.10, 0, 0], null, 0.026, 'dr_hair_top');
  box(Leather, [0.175, 0.08, 0.13], [0, 0.068, 0.957], [-0.05, 0, 0], 0, 'dr_hair_back');
  for (const sx of [-1, 1]) {
    box(Leather, [0.082, 0.055, 0.05], [sx * 0.057, -0.112, 1.022], [0.22, 0, sx * 0.2], 0, 'dr_fringe');
    box(Leather, [0.024, 0.04, 0.08], [sx * 0.092, -0.062, 0.958], null, 0, 'dr_sideburn');
  }
  shape(Leather, [0.14, 0.072, 0.10], [0, -0.104, 0.90], [0.14, 0, 0], dTaperBot(0.6, 0.85), 0.022, 'dr_beard');
  for (const sx of [-1, 1]) {
    box(Leather, [0.068, 0.026, 0.024], [sx * 0.036, -0.14, 0.928], [0, sx * 0.38, sx * 0.25], 0, 'dr_mustache');
  }
  cone(Leather, 4, 0.036, 0.0, 0.082, [0, -0.122, 0.84], [Math.PI, 0, 0], 'dr_chin_tuft');
  cone(Brass, 10, 0.124, 0.112, 0.032, [0, -0.02, 1.004], null, 'dr_headband', [1, 0.95, 1]);
  box(Brass, [0.056, 0.024, 0.056], [0, -0.134, 1.004], [0, Math.PI / 4, 0], 0, 'dr_brow_plate');
  octa(Amber, [0.022, 0.028, 0.018], [0, -0.151, 1.004], null, 'dr_brow_gem');
  for (const sx of [-1, 1]) {
    octa(Brass, [0.022, 0.018, 0.026], [sx * 0.108, -0.06, 1.004], null, 'dr_temple_stud');
  }

  // --- tall lantern-halberd: leaf spearhead, bearded axe blade, back fluke, crook, caged lantern, tassels ---
  const P0 = [0.345, -0.15, 0.0025], P1 = [0.288, -0.172, 1.005];
  const HP = (t) => [P0[0] + (P1[0] - P0[0]) * t, P0[1] + (P1[1] - P0[1]) * t, P0[2] + (P1[2] - P0[2]) * t];
  limb(Leather, HP(0.0), HP(0.965), 0.027, 0.024, 6, 'dr_haft');
  limb(Steel, HP(0.0), HP(0.09), 0.04, 0.03, 6, 'dr_ferrule');
  cone(Brass, 6, 0.033, 0.033, 0.03, HP(0.22), null, 'dr_band');
  cone(Brass, 6, 0.033, 0.033, 0.03, HP(0.84), null, 'dr_band');
  limb(Steel, HP(0.955), HP(1.03), 0.038, 0.028, 6, 'dr_socket');
  // leaf spearhead (6-pt plate) with brass midrib
  plate(Steel, [
    [0.283, -0.192, 1.07], [0.314, -0.192, 1.02], [0.303, -0.192, 0.982],
    [0.285, -0.192, 0.957], [0.267, -0.192, 0.982], [0.255, -0.192, 1.02],
  ], [0, 0.038, 0], 0, 'dr_spear_leaf');
  octa(Brass, [0.009, 0.024, 0.052], [0.284, -0.194, 1.012], null, 'dr_spear_rib');
  // bearded axe blade + brass spine, rivets and amber inlay
  plate(Steel, [
    [0.30, -0.205, 1.005], [0.378, -0.205, 1.036], [0.408, -0.205, 0.985],
    [0.412, -0.205, 0.905], [0.396, -0.205, 0.80], [0.35, -0.205, 0.835], [0.304, -0.205, 0.87],
  ], [0, 0.05, 0], 0, 'dr_axe_blade');
  beam(Brass, [0.31, -0.205, 1.011], [0.38, -0.205, 1.037], 0.058, 0.02, 0, 'dr_axe_spine', [0, 1, 0]);
  octa(Brass, [0.02, 0.015, 0.02], [0.35, -0.21, 0.955], null, 'dr_axe_rivet');
  octa(Brass, [0.02, 0.015, 0.02], [0.362, -0.21, 0.885], null, 'dr_axe_rivet');
  octa(Amber, [0.015, 0.013, 0.026], [0.376, -0.21, 0.925], null, 'dr_axe_inlay');
  // back fluke / crow-beak
  plate(Steel, [
    [0.282, -0.205, 1.005], [0.228, -0.205, 1.008], [0.198, -0.205, 0.955],
    [0.226, -0.205, 0.905], [0.282, -0.205, 0.875],
  ], [0, 0.05, 0], 0, 'dr_axe_fluke');
  octa(Brass, [0.02, 0.015, 0.02], [0.246, -0.21, 0.955], null, 'dr_fluke_rivet');
  // smooth brass crook arcing from the socket over the lantern
  crescent(Brass, [0.25, -0.172, 0.905], 0.078, 0.026, 2 * Math.PI * (-18 / 360), 2 * Math.PI * (198 / 360), 5, 0.032, 'dr_crook', { taper: 0.55 });
  limb(Brass, [0.18, -0.172, 0.881], [0.196, -0.214, 0.845], 0.007, 0.007, 4, 'dr_lantern_chain');
  // caged hexagonal amber lantern hanging beside the hip (clear of the chest emblem)
  const LX = 0.198, LY = -0.214;
  cone(Brass, 6, 0.058, 0.022, 0.048, [LX, LY, 0.838], null, 'dr_lantern_roof');
  octa(Brass, [0.015, 0.015, 0.018], [LX, LY, 0.864], null, 'dr_lantern_ring');
  cone(Amber, 6, 0.038, 0.045, 0.082, [LX, LY, 0.782], null, 'dr_lantern_glass');
  cone(Brass, 6, 0.05, 0.032, 0.034, [LX, LY, 0.73], null, 'dr_lantern_base');
  octa(Brass, [0.013, 0.013, 0.02], [LX, LY, 0.704], null, 'dr_lantern_finial');
  for (const adeg of [30, 150, 210, 330]) {
    const a = (adeg * Math.PI) / 180;
    box(Brass, [0.011, 0.011, 0.088], [LX + 0.048 * Math.cos(a), LY + 0.048 * Math.sin(a), 0.782], [0, 0, a], 0, 'dr_lantern_bar');
  }
  // twin teal tassels with brass cords hanging beneath the axe blade beard
  for (const [tx, ty, tz] of [[0.382, -0.203, 0.825], [0.345, -0.2, 0.855]]) {
    box(Brass, [0.013, 0.013, 0.044], [tx, ty, tz - 0.02], null, 0, 'dr_tassel');
    cone(Teal, 4, 0.008, 0.028, 0.085, [tx, ty, tz - 0.082], null, 'dr_tassel');
  }
}

// ===========================================================================
// 2. mini_veil_queen — Nightwatch final boss: richer midnight gown with
//    silver embroidery, scalloped violet overskirt with pointed fins and
//    split front peplum drapes, gold belt + silver crescent buckle, split
//    two-peaked violet collar wings with lilac feather + silver trim, gold
//    epaulettes with moon gems and drops, flowing starry tattered cape with
//    side train fins, lilac hair, refined face (lashes, lips, beauty mark,
//    moon-drop lock ornaments), intricate gold/silver double-crescent crown,
//    and an ornate double-crescent moon staff with halo ring + prongs plus a
//    second conjured moon orb with gold orbit ring, crescent cradle, shards
//    and star motes.
// ===========================================================================

function buildVeilQueen() {
  const Midnight = makeMat('VeilMidnight', '#1a1336', 0.80, 0.0);
  const Violet = makeMat('VeilViolet', '#4a2a8a', 0.72, 0.0);
  const Lilac = makeMat('VeilLilac', '#8b74cf', 0.62, 0.0);
  const Silver = makeMat('VeilSilver', '#bcc8e6', 0.32, 0.78);
  const Gold = makeMat('VeilGold', '#d3a044', 0.34, 0.82);
  const Skin = makeMat('VeilSkin', '#e0b2b4', 0.65, 0.0);
  const Moon = makeMat('VeilMoon', '#b4d8ff', 0.25, 0.0, '#7fb6ff', 2.2);

  // --- sweeping midnight gown base + silver hem (rests at Z=0) ---
  ringLoft(Midnight, [
    { z: 0.0, rx: 0.335, ry: 0.27, cy: 0.01 },
    { z: 0.07, rx: 0.322, ry: 0.26, cy: 0.01 },
    { z: 0.22, rx: 0.262, ry: 0.212, cy: 0.008 },
    { z: 0.40, rx: 0.20, ry: 0.162, cy: 0.005 },
    { z: 0.58, rx: 0.152, ry: 0.124, cy: 0.002 },
  ], 12, false, 'vq_gown');
  ringLoft(Silver, [
    { z: 0.0, rx: 0.347, ry: 0.282, cy: 0.01 },
    { z: 0.04, rx: 0.338, ry: 0.274, cy: 0.01 },
  ], 12, false, 'vq_hem');
  octa(Gold, [0.028, 0.016, 0.034], [0, -0.272, 0.052], null, 'vq_hem_gem');

  // --- front midnight panel with silver piping, diamond embroidery & moon gem ---
  const PL = [0, -0.20, 0.365], PR = [-0.30, 0, 0];
  shape(Midnight, [0.13, 0.04, 0.44], PL, PR, dTaperBot(0.55, 1), 0, 'vq_front_panel');
  for (const sx of [-1, 1]) {
    shape(Silver, [0.02, 0.046, 0.44], [sx * 0.058, -0.20, 0.365], PR, dTaperBot(0.55, 1), 0, 'vq_panel_trim');
  }
  for (const zl of [0.09, -0.01, -0.11]) {
    const p = localToWorld(PL, PR, [0, -0.03, zl]);
    octa(Silver, [0.028, 0.016, 0.04], [p[0], p[1] - 0.008, p[2]], null, 'vq_panel_diamond');
  }
  for (const zl of [0.045, -0.06]) {
    const p = localToWorld(PL, PR, [0, -0.026, zl]);
    box(Silver, [0.082, 0.02, 0.011], p, PR, 0, 'vq_panel_bar');
  }
  const pg = localToWorld(PL, PR, [0, -0.028, 0.165]);
  octa(Moon, [0.019, 0.016, 0.024], [pg[0], pg[1] - 0.01, pg[2]], null, 'vq_panel_gem');

  // --- violet overskirt with silver scalloped hem, pointed fins & gold tips ---
  ringLoft(Violet, [
    { z: 0.648, rx: 0.155, ry: 0.125 },
    { z: 0.52, rx: 0.235, ry: 0.183 },
    { z: 0.36, rx: 0.30, ry: 0.238, cy: 0.005 },
  ], 10, false, 'vq_overskirt');
  ringLoft(Silver, [
    { z: 0.372, rx: 0.307, ry: 0.245, cy: 0.005 },
    { z: 0.342, rx: 0.30, ry: 0.238, cy: 0.005 },
  ], 10, false, 'vq_overskirt_trim');
  for (let i = 0; i < 6; i++) {
    const a = (2 * Math.PI * i) / 6;
    const px = 0.292 * Math.cos(a), py = 0.005 + 0.233 * Math.sin(a);
    octa(Midnight, [0.058, 0.03, 0.105], [px, py, 0.305], [0, 0, a + Math.PI / 2], 'vq_skirt_fin');
  }
  for (const sx of [-1, 1]) {
    octa(Gold, [0.02, 0.018, 0.032], [sx * 0.302, 0.005, 0.35], null, 'vq_skirt_goldtip');
    // silver diamond embroidery resting on the lower gown skirt
    octa(Silver, [0.024, 0.014, 0.036], [sx * 0.15, -0.196, 0.15], [0, 0, sx * 0.5], 'vq_skirt_embroidery');
    octa(Silver, [0.02, 0.013, 0.03], [sx * 0.086, -0.242, 0.088], [0, 0, sx * 0.25], 'vq_skirt_embroidery');
  }
  // split front peplum drapes over the overskirt with silver edge trim
  for (const sx of [-1, 1]) {
    plate(Violet, [
      [sx * 0.085, -0.132, 0.645], [sx * 0.18, -0.112, 0.625], [sx * 0.295, -0.135, 0.415],
      [sx * 0.262, -0.175, 0.30], [sx * 0.125, -0.185, 0.44],
    ], [0, 0.045, 0], 0, 'vq_peplum');
    beam(Silver, [sx * 0.291, -0.13, 0.412], [sx * 0.26, -0.172, 0.302], 0.056, 0.02, 0, 'vq_peplum_trim', [0, 1, 0]);
  }

  // --- hourglass bodice, corset stays, gold buttons, brooch, necklace ---
  ringLoft(Violet, [
    { z: 0.60, rx: 0.148, ry: 0.118 },
    { z: 0.68, rx: 0.128, ry: 0.104 },
    { z: 0.77, rx: 0.152, ry: 0.118 },
    { z: 0.845, rx: 0.188, ry: 0.134 },
    { z: 0.908, rx: 0.10, ry: 0.082 },
  ], 10, false, 'vq_bodice');
  for (const sx of [-1, 1]) {
    box(Silver, [0.02, 0.022, 0.175], [sx * 0.048, -0.118, 0.762], [0.06, sx * 0.18, 0], 0, 'vq_corset_stay');
  }
  for (const [by, bz] of [[-0.123, 0.70], [-0.118, 0.745]]) {
    octa(Gold, [0.014, 0.012, 0.016], [0, by, bz], null, 'vq_gold_button');
  }
  ico(Silver, [0.042, 0.024, 0.046], [0, -0.138, 0.815], null, 1, 'vq_brooch');
  octa(Moon, [0.02, 0.016, 0.024], [0, -0.16, 0.815], null, 'vq_brooch_gem');
  cone(Silver, 6, 0.088, 0.076, 0.032, [0, -0.008, 0.905], null, 'vq_necklace', [1, 0.85, 1]);
  octa(Moon, [0.015, 0.014, 0.019], [0, -0.094, 0.889], null, 'vq_necklace_gem');
  // gold belt + silver crescent buckle with moon gem and gold side studs
  cone(Gold, 8, 0.155, 0.151, 0.048, [0, 0, 0.648], null, 'vq_belt', [1, 0.82, 1]);
  crescent(Silver, [0, -0.137, 0.648], 0.043, 0.02, 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 4, 0.03, 'vq_buckle', { taper: 0.6 });
  octa(Moon, [0.018, 0.015, 0.022], [0, -0.158, 0.652], null, 'vq_buckle_gem');
  for (const sx of [-1, 1]) {
    octa(Gold, [0.016, 0.014, 0.018], [sx * 0.108, -0.102, 0.648], null, 'vq_belt_stud');
  }

  // --- split two-peaked violet collar wings (lilac inner feather, silver rim, gold joint) ---
  for (const sx of [-1, 1]) {
    plate(Violet, [
      [sx * 0.085, 0.075, 0.935], [sx * 0.15, 0.075, 1.15], [sx * 0.205, 0.075, 1.075],
      [sx * 0.285, 0.075, 1.135], [sx * 0.325, 0.075, 0.995], [sx * 0.19, 0.075, 0.915],
    ], [0, 0.045, 0], 0, 'vq_wing');
    plate(Lilac, [
      [sx * 0.112, 0.066, 0.955], [sx * 0.15, 0.066, 1.115],
      [sx * 0.186, 0.066, 1.035], [sx * 0.155, 0.066, 0.95],
    ], [0, 0.022, 0], 0, 'vq_wing_feather');
    beam(Silver, [sx * 0.288, 0.0975, 1.133], [sx * 0.323, 0.0975, 1.0], 0.054, 0.02, 0, 'vq_wing_trim', [0, 1, 0]);
    octa(Gold, [0.03, 0.024, 0.03], [sx * 0.168, 0.068, 0.955], null, 'vq_wing_joint');
    octa(Moon, [0.017, 0.014, 0.019], [sx * 0.168, 0.042, 0.955], null, 'vq_wing_gem');
  }

  // --- shoulders: violet puffs + gold epaulettes, moon gems, hanging gold drops ---
  for (const sx of [-1, 1]) {
    ico(Violet, [0.095, 0.10, 0.085], [sx * 0.198, 0.005, 0.868], null, 1, 'vq_sleeve_puff');
    octa(Gold, [0.062, 0.055, 0.03], [sx * 0.205, -0.055, 0.925], null, 'vq_epaulette');
    octa(Moon, [0.016, 0.014, 0.018], [sx * 0.208, -0.108, 0.922], null, 'vq_epaulette_gem');
    octa(Gold, [0.014, 0.014, 0.04], [sx * 0.285, -0.045, 0.845], [0, 0, sx * 0.3], 'vq_epaulette_drop');
  }

  // --- +X arm holding the tall moon staff (bell sleeve drape) ---
  const shSt = [0.195, 0.0, 0.865], elSt = [0.27, -0.05, 0.77], wrSt = [0.295, -0.135, 0.745];
  limb(Violet, shSt, elSt, 0.05, 0.044, 6, 'vq_uarm_staff');
  limb(Violet, elSt, wrSt, 0.044, 0.074, 6, 'vq_farm_staff');
  limb(Silver, [elSt[0] + (wrSt[0] - elSt[0]) * 0.80, elSt[1] + (wrSt[1] - elSt[1]) * 0.80, elSt[2] + (wrSt[2] - elSt[2]) * 0.80],
    [elSt[0] + (wrSt[0] - elSt[0]) * 0.96, elSt[1] + (wrSt[1] - elSt[1]) * 0.96, elSt[2] + (wrSt[2] - elSt[2]) * 0.96], 0.079, 0.076, 6, 'vq_cuff_staff');
  ico(Skin, [0.03, 0.03, 0.034], [0.297, -0.15, 0.742], null, 1, 'vq_hand_staff');
  plate(Violet, [
    [0.272, -0.098, 0.79], [0.335, -0.10, 0.775], [0.352, -0.115, 0.62],
    [0.318, -0.122, 0.555], [0.272, -0.112, 0.66],
  ], [0, 0.06, 0], 0, 'vq_sleeve_drape');
  beam(Silver, [0.272, -0.116, 0.662], [0.318, -0.126, 0.557], 0.066, 0.02, 0, 'vq_drape_trim', [0, 1, 0]);

  // --- -X arm raised open-palmed, conjuring the second moon orb ---
  const shOr = [-0.195, 0.0, 0.865], elOr = [-0.27, -0.04, 0.79], wrOr = [-0.305, -0.13, 0.885];
  limb(Violet, shOr, elOr, 0.05, 0.044, 6, 'vq_uarm_orb');
  limb(Violet, elOr, wrOr, 0.044, 0.074, 6, 'vq_farm_orb');
  limb(Silver, [elOr[0] + (wrOr[0] - elOr[0]) * 0.80, elOr[1] + (wrOr[1] - elOr[1]) * 0.80, elOr[2] + (wrOr[2] - elOr[2]) * 0.80],
    [elOr[0] + (wrOr[0] - elOr[0]) * 0.96, elOr[1] + (wrOr[1] - elOr[1]) * 0.96, elOr[2] + (wrOr[2] - elOr[2]) * 0.96], 0.079, 0.076, 6, 'vq_cuff_orb');
  ico(Skin, [0.032, 0.034, 0.034], [-0.308, -0.148, 0.898], null, 1, 'vq_hand_orb');
  plate(Violet, [
    [-0.262, -0.085, 0.80], [-0.325, -0.085, 0.80], [-0.345, -0.10, 0.665],
    [-0.31, -0.108, 0.60], [-0.262, -0.098, 0.70],
  ], [0, 0.06, 0], 0, 'vq_sleeve_drape');
  beam(Silver, [-0.262, -0.102, 0.702], [-0.31, -0.112, 0.602], 0.066, 0.02, 0, 'vq_drape_trim', [0, 1, 0]);

  // --- conjured moon orb cluster: orb, silver crescent cradle, gold orbit ring, shards, motes ---
  const FO = [-0.30, -0.175, 1.0];
  ico(Moon, [0.046, 0.046, 0.046], FO, null, 2, 'vq_palm_orb');
  crescent(Silver, FO, 0.068, 0.026, 2 * Math.PI * (200 / 360), 2 * Math.PI * (340 / 360), 4, 0.03, 'vq_palm_cradle', { taper: 0.6 });
  ringBand(Gold, FO, 0.085, 0.074, 0.018, 8, 'vq_palm_orbit', { tiltX: 1.05, yaw: 0.25 });
  octa(Moon, [0.014, 0.012, 0.026], [-0.372, -0.175, 1.028], [0, 0.4, 0.3], 'vq_orb_shard');
  octa(Moon, [0.014, 0.012, 0.026], [-0.232, -0.185, 1.046], [0, -0.4, 0.2], 'vq_orb_shard');
  octa(Moon, [0.013, 0.012, 0.026], [-0.322, -0.212, 0.952], [0.3, 0.2, 0.2], 'vq_orb_shard');
  octa(Moon, [0.013, 0.013, 0.018], [-0.238, -0.168, 0.972], null, 'vq_orb_mote');
  octa(Moon, [0.012, 0.012, 0.018], [-0.374, -0.16, 0.958], null, 'vq_orb_mote');
  octa(Moon, [0.013, 0.013, 0.018], [-0.30, -0.17, 1.088], null, 'vq_orb_mote');
  octa(Gold, [0.011, 0.011, 0.016], [-0.395, -0.165, 0.99], null, 'vq_orb_mote');

  // --- ornate moon staff: gold shaft, silver ferrule/bands/scroll collar, double crescent + halo ring + orb ---
  const stX = 0.302, stY = -0.145;
  limb(Gold, [stX, stY, 0.0], [stX, stY, 1.03], 0.021, 0.018, 6, 'vq_staff_shaft');
  limb(Silver, [stX, stY, 0.0], [stX, stY, 0.075], 0.034, 0.026, 6, 'vq_staff_ferrule');
  cone(Silver, 6, 0.03, 0.03, 0.03, [stX, stY, 0.30], null, 'vq_staff_band');
  cone(Silver, 6, 0.03, 0.03, 0.03, [stX, stY, 0.90], null, 'vq_staff_band');
  cone(Silver, 6, 0.031, 0.031, 0.12, [stX, stY, 0.745], null, 'vq_staff_grip');
  cone(Silver, 8, 0.042, 0.032, 0.06, [stX, stY, 1.048], null, 'vq_staff_collar');
  const SFC = [stX, stY, 1.102];
  crescent(Silver, SFC, 0.10, 0.04, 2 * Math.PI * (195 / 360), 2 * Math.PI * (345 / 360), 6, 0.038, 'vq_staff_crescent', { taper: 0.6 });
  crescent(Gold, [stX, stY - 0.022, 1.110], 0.076, 0.028, 2 * Math.PI * (205 / 360), 2 * Math.PI * (335 / 360), 5, 0.03, 'vq_staff_crescent_in', { taper: 0.6 });
  const SO = [stX, stY - 0.005, 1.106];
  ico(Moon, [0.052, 0.052, 0.052], SO, null, 2, 'vq_staff_orb');
  ringBand(Silver, [stX, stY - 0.003, 1.106], 0.088, 0.075, 0.022, 8, 'vq_staff_halo', { tiltX: -0.32 });
  octa(Gold, [0.015, 0.015, 0.045], [stX - 0.085, stY, 1.086], [0, -0.46, 0], 'vq_staff_prong');
  octa(Gold, [0.015, 0.015, 0.045], [stX + 0.085, stY, 1.086], [0, 0.46, 0], 'vq_staff_prong');
  octa(Moon, [0.015, 0.014, 0.018], [stX, stY + 0.045, 1.19], null, 'vq_staff_star');

  // --- flowing starry tattered cape with side train fins ---
  shape(Midnight, [0.47, 0.055, 0.36], [0, 0.195, 0.74], [0.12, 0, 0], dTaperTop(0.82, 1), 0, 'vq_cape_1');
  shape(Violet, [0.52, 0.06, 0.36], [0, 0.25, 0.45], [0.15, 0, 0], dTaperTop(0.9, 1), 0, 'vq_cape_2');
  shape(Midnight, [0.56, 0.055, 0.20], [0, 0.302, 0.23], [0.12, 0, 0], dTaperTop(0.94, 1), 0, 'vq_cape_3');
  box(Silver, [0.565, 0.06, 0.028], [0, 0.314, 0.133], [0.12, 0, 0], 0, 'vq_cape_hem');
  for (const [tx, tz] of [[-0.20, 0.104], [-0.10, 0.10], [0.01, 0.098], [0.12, 0.102], [0.235, 0.106]]) {
    octa(Midnight, [0.055, 0.032, 0.092], [tx, 0.322, tz], null, 'vq_cape_tatter');
  }
  // star motifs: one large 4-point star + moon & gold sparkles
  star4(Silver, 0.058, 0.022, 0.03, [0.0, 0.264, 0.60], null, 'vq_cape_bigstar');
  octa(Moon, [0.018, 0.016, 0.026], [-0.14, 0.268, 0.545], [0, 0.4, 0], 'vq_cape_star');
  octa(Moon, [0.018, 0.016, 0.026], [0.155, 0.288, 0.47], [0, -0.4, 0], 'vq_cape_star');
  octa(Moon, [0.016, 0.015, 0.024], [-0.07, 0.334, 0.285], [0, 0.3, 0], 'vq_cape_star');
  octa(Gold, [0.015, 0.014, 0.022], [0.105, 0.276, 0.54], [0, 0.3, 0], 'vq_cape_star');
  octa(Gold, [0.015, 0.014, 0.022], [-0.19, 0.295, 0.40], [0, -0.3, 0], 'vq_cape_star');
  // extra sparkles across the upper midnight cape
  octa(Moon, [0.016, 0.014, 0.022], [-0.105, 0.232, 0.72], [0, 0.4, 0], 'vq_cape_star');
  octa(Gold, [0.014, 0.013, 0.02], [0.12, 0.234, 0.705], [0, -0.3, 0], 'vq_cape_star');
  octa(Moon, [0.014, 0.013, 0.02], [0.0, 0.225, 0.775], [0, 0.2, 0], 'vq_cape_star');
  // side train fins (main violet fin + upper midnight fin + silver edge)
  for (const sx of [-1, 1]) {
    plate(Violet, [
      [sx * 0.24, 0.16, 0.66], [sx * 0.355, 0.16, 0.58], [sx * 0.345, 0.16, 0.33],
      [sx * 0.285, 0.16, 0.20], [sx * 0.225, 0.16, 0.42],
    ], [0, 0.06, 0], 0, 'vq_side_fin');
    beam(Silver, [sx * 0.352, 0.19, 0.578], [sx * 0.343, 0.19, 0.335], 0.064, 0.02, 0, 'vq_side_fin_trim', [0, 1, 0]);
    plate(Midnight, [
      [sx * 0.20, 0.155, 0.78], [sx * 0.35, 0.155, 0.72],
      [sx * 0.385, 0.155, 0.60], [sx * 0.26, 0.155, 0.62],
    ], [0, 0.04, 0], 0, 'vq_side_fin_mid');
  }

  // --- head: refined face, glowing eyes, lips, beauty mark, lilac hair, moon-drop lock gems ---
  limb(Skin, [0, 0, 0.885], [0, -0.005, 0.945], 0.034, 0.03, 6, 'vq_neck');
  ico(Skin, [0.09, 0.087, 0.10], [0, -0.042, 0.99], null, 2, 'vq_face');
  ico(Skin, [0.014, 0.018, 0.02], [0, -0.127, 0.982], null, 1, 'vq_nose');
  box(Violet, [0.034, 0.012, 0.011], [0, -0.124, 0.955], null, 0, 'vq_lip');
  box(Violet, [0.024, 0.012, 0.009], [0, -0.123, 0.946], null, 0, 'vq_lip');
  for (const sx of [-1, 1]) {
    box(Midnight, [0.05, 0.012, 0.017], [sx * 0.037, -0.118, 1.003], [0, 0, sx * 0.14], 0, 'vq_eye_liner');
    octa(Moon, [0.019, 0.011, 0.014], [sx * 0.037, -0.127, 1.003], null, 'vq_eye');
    box(Midnight, [0.008, 0.012, 0.012], [sx * 0.035, -0.136, 1.003], null, 0, 'vq_pupil');
    box(Lilac, [0.044, 0.012, 0.011], [sx * 0.037, -0.118, 1.028], [0, -sx * 0.18, 0], 0, 'vq_brow');
  }
  octa(Midnight, [0.006, 0.006, 0.006], [0.044, -0.119, 0.967], null, 'vq_beauty_mark');
  ico(Lilac, [0.108, 0.105, 0.098], [0, 0.024, 1.008], null, 2, 'vq_hair_top');
  // center-parted lilac bangs under the crown
  for (const sx of [-1, 1]) {
    box(Lilac, [0.09, 0.058, 0.044], [sx * 0.048, -0.098, 1.054], [-0.22, 0, sx * 0.26], 0, 'vq_hair_fringe');
    limb(Lilac, [sx * 0.088, -0.028, 1.007], [sx * 0.125, -0.098, 0.802], 0.046, 0.024, 6, 'vq_hair_lock');
    octa(Moon, [0.011, 0.012, 0.026], [sx * 0.104, -0.098, 0.915], null, 'vq_lock_gem');
  }
  limb(Lilac, [0, 0.07, 0.975], [0.012, 0.14, 0.785], 0.072, 0.04, 6, 'vq_hair_fall');

  // --- intricate gold/silver double-crescent crown with moon gem, prongs, beads, star finial ---
  cone(Gold, 10, 0.114, 0.104, 0.042, [0, -0.002, 1.09], null, 'vq_crown_band', [1, 0.96, 1]);
  crescent(Silver, [0, -0.082, 1.17], 0.10, 0.034, 2 * Math.PI * (205 / 360), 2 * Math.PI * (335 / 360), 5, 0.038, 'vq_crown_crescent', { taper: 0.6 });
  crescent(Gold, [0, -0.098, 1.18], 0.068, 0.024, 2 * Math.PI * (202 / 360), 2 * Math.PI * (338 / 360), 4, 0.03, 'vq_crown_crescent_in', { taper: 0.6 });
  octa(Moon, [0.024, 0.02, 0.03], [0, -0.112, 1.115], null, 'vq_crown_gem');
  octa(Gold, [0.014, 0.012, 0.022], [0, -0.098, 1.168], null, 'vq_crown_star');
  for (const sx of [-1, 1]) {
    octa(Gold, [0.018, 0.016, 0.046], [sx * 0.098, -0.045, 1.122], [0, sx * 0.42, 0], 'vq_crown_prong');
    octa(Silver, [0.016, 0.016, 0.02], [sx * 0.108, -0.025, 1.112], null, 'vq_crown_bead');
  }
}

// ---------------------------------------------------------------------------
// QA stage, budget pruning, export, contact sheets
// ---------------------------------------------------------------------------

const SPECS = {
  draven: { name: 'mini_draven', height: [0.92, 1.08], budget: 2790 },
  veil_queen: { name: 'mini_veil_queen', height: [1.10, 1.22], budget: 2790 },
};

// Symmetric / standalone embellishments that may be pruned (by exact part name)
// only if a build lands over budget. Pruning is logged and validated.
const DROP_IF_OVER = {
  draven: ['dr_mantle_point', 'dr_shield_rim_stud', 'dr_pauldron_gem', 'dr_pauldron_plate', 'dr_shin_plate', 'dr_tatter', 'dr_sideburn', 'dr_ear', 'dr_tassel', 'dr_band', 'dr_pouch'],
  veil_queen: ['vq_skirt_embroidery', 'vq_panel_bar', 'vq_gold_button', 'vq_side_fin_mid', 'vq_cape_tatter', 'vq_belt_stud', 'vq_hair_fringe', 'vq_corset_stay', 'vq_peplum_trim', 'vq_wing_feather'],
};

function partsTris() {
  let t = 0;
  for (const p of parts) {
    const me = p.data;
    me.calc_loop_triangles();
    t += me.loop_triangles.length;
  }
  return t;
}

function pruneToBudget(key) {
  const limit = SPECS[key].budget;
  const dropped = [];
  for (const nm of DROP_IF_OVER[key] || []) {
    if (partsTris() <= limit) break;
    const removed = parts.filter((p) => p.name === nm);
    if (!removed.length) continue;
    for (const p of removed) D.objects.remove(p, { do_unlink: true });
    parts = parts.filter((p) => p.name !== nm);
    dropped.push(`${nm} x${removed.length}`);
  }
  return dropped;
}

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

async function finalizeAndExport(key) {
  const spec = SPECS[key];
  const name = spec.name;
  if (!parts.length) throw new Error(`${name}: no parts`);
  const log = { ...triLog };
  const dropped = pruneToBudget(key);
  const preJoinTris = partsTris();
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
  if (preJoinTris !== tris) problems.push(`pre-join tri mismatch (${preJoinTris} vs ${tris})`);
  if (matList.length > 7) problems.push(`over material budget (${matList.length} > 7)`);
  if (Math.abs(mn[2]) > 0.004) problems.push(`not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    problems.push(`height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) problems.push(`footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  if (problems.length) {
    throw new Error(`${name}: VALIDATION FAILED: ${problems.join('; ')} | tris=${tris} mats=${matList.length} min=${mn.map((v) => v.toFixed(4))} max=${mx.map((v) => v.toFixed(4))} breakdown=${JSON.stringify(log)} dropped=${JSON.stringify(dropped)}`);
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
    dropped,
    breakdown: log,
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
    title: `iterate mini_${key} - 4-Angle QA`,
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
    glb_materials: stats.export.glb_materials,
    glb_primitives: stats.export.glb_primitives,
    dropped: stats.dropped,
    breakdown: stats.breakdown,
    sheet: sheet.path,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
