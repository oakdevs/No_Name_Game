// Baku Psychoscript: builds 5 unique named/roster character miniatures
// (chars_leads group) as single joined multi-material GLB files plus a
// 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-leads \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_leads.js
//
// Outputs (all <= 2800 tris, <= 7 materials, single mesh, faces -Y, feet Z=0):
//   assets/models/units/mini_archer_1.glb    (Border Marksman, infantry 0.92..1.08)
//   assets/models/units/mini_knight_boss.glb (Captain Vael, boss 1.10..1.22)
//   assets/models/units/mini_wren.glb        (Wren, Grand Armory mage 0.92..1.08)
//   assets/models/units/mini_cedric.glb      (Cedric, Grand Armory vanguard 0.92..1.08)
//   assets/models/units/mini_faye.glb        (Faye, Grand Armory archer 0.92..1.08)
//   /tmp/baku_qa/sheet_mini_<key>.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let buildMats = [];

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
}

function cleanupMini() {
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    const o = objs[i];
    if (STAGE_NAMES.indexOf(o.name) === -1) {
      try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
    }
  }
  const meshes = Array.from(D.meshes);
  for (let i = 0; i < meshes.length; i++) {
    if (meshes[i].users === 0) {
      try { D.meshes.remove(meshes[i]); } catch (e) {}
    }
  }
  for (let i = 0; i < buildMats.length; i++) {
    try { D.materials.remove(buildMats[i]); } catch (e) {}
  }
  buildMats = [];
  parts = [];
}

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
  buildMats.push(m);
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers: every part is baked into world space with an identity
// object transform so joining into the root mesh stays clean.
// ---------------------------------------------------------------------------

let parts = [];

function TRS(loc, rot, scale) {
  const T = Matrix.Translation(Vector(loc || [0, 0, 0]));
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sx = scale ? scale[0] : 1, sy = scale ? scale[1] : 1, sz = scale ? scale[2] : 1;
  const S = Matrix.Diagonal([sx, sy, sz, 1]);
  return T.matmul(R).matmul(S);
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

function tf(M, a, b, c) {
  const p = (b === undefined && Array.isArray(a)) ? a : [a, b, c];
  const v = M.matmul(new Vector(p));
  return [v.x, v.y, v.z];
}

const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };
const dTaperBot = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };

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

function register(ob, mat, name, smooth) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  parts.push(ob);
  return ob;
}

function boxAt(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, [size[0], size[1], size[2]]);
  ob.data.transform(M);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([size[0], size[1], size[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Deformed unit cube stretched to `size`, rotated and positioned.
// `deform(co)` receives local coords in [-0.5, 0.5]^3 before scaling.
function shapeAt(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  const M = TRS(loc, rot, size);
  ob.data.transform(M);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function beam(mat, p1, p2, w, h, bevel, name, xHint) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const mid = a.add(b).div(2);
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], xHint || [1, 0, 0]);
  return boxWithM(mat, [w, h, d.length], M, bevel, name);
}

function limb(mat, p1, p2, r1, r2, sides, name, opts) {
  opts = opts || {};
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides || 8,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], opts.xHint || [1, 0, 0]);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, opts.smooth);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, radii);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// rings: [{z, rx, ry, cx?, cy?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M, caps) {
  const useCaps = caps !== false;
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
  if (useCaps) {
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
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  return register(ob, mat, name, smooth);
}

function ringLoft(mat, rings, sides, smooth, name) {
  return ringLoftWithM(mat, rings, sides, smooth, name, null, true);
}

// Extrude 2D polygon in local XZ plane (CCW viewed from -Y) along local Y.
function extrudePoly(mat, pts, thickness, M, bevel, name, smooth) {
  const n = pts.length;
  const hy = thickness / 2;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([pts[i][0], -hy, pts[i][1]]);
  for (let i = 0; i < n; i++) verts.push([pts[i][0], hy, pts[i][1]]);
  const faces = [];
  const front = [];
  for (let i = 0; i < n; i++) front.push(i);
  faces.push(front);
  const back = [];
  for (let i = n - 1; i >= 0; i--) back.push(n + i);
  faces.push(back);
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    faces.push([i, n + i, n + j, j]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  bevelize(ob, bevel);
  return register(ob, mat, name, smooth);
}

// Diamond cross-section blade along local +Z. stations: [{z, cx?, hw, ht}]
function diamondBlade(mat, stations, M, name, smooth) {
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < stations.length; i++) {
    const st = stations[i];
    const cx = st.cx || 0;
    const base = verts.length;
    verts.push([cx - st.hw, 0, st.z]);
    verts.push([cx, -st.ht, st.z]);
    verts.push([cx + st.hw, 0, st.z]);
    verts.push([cx, st.ht, st.z]);
    ringIdx.push(base);
  }
  const faces = [];
  for (let i = 0; i < stations.length - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  const A0 = ringIdx[0];
  faces.push([A0 + 3, A0 + 2, A0 + 1, A0]);
  const AN = ringIdx[stations.length - 1];
  faces.push([AN, AN + 1, AN + 2, AN + 3]);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  return register(ob, mat, name, smooth);
}

// Tube along a polyline. radii can be number or array.
function tubePolyline(mat, pts, radii, sides, refVec, name, smooth) {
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
  return register(ob, mat, name, smooth);
}

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...],
// halfThick: number, widthDirs: constant [x,y,z].
function ribbon(mat, centers, halfWidths, halfThick, widthDirs, name) {
  const n = centers.length;
  const verts = [];
  for (let i = 0; i < n; i++) {
    const c = new Vector(centers[i]);
    const prev = new Vector(centers[Math.max(0, i - 1)]);
    const next = new Vector(centers[Math.min(n - 1, i + 1)]);
    let t = next.sub(prev);
    if (t.length < 1e-5) t = new Vector([0, 0, 1]);
    t.normalize();
    const wd = Array.isArray(widthDirs[0]) ? widthDirs[i] : widthDirs;
    let w = new Vector(wd);
    w = w.sub(t.mul(w.dot(t)));
    if (w.length < 1e-4) w = t.cross(new Vector([0, 0, 1]));
    if (w.length < 1e-4) w = new Vector([1, 0, 0]);
    w.normalize();
    const nn = t.cross(w).normalized();
    const hw = halfWidths[i];
    const c1 = c.sub(w.mul(hw)).sub(nn.mul(halfThick));
    const c2 = c.add(w.mul(hw)).sub(nn.mul(halfThick));
    const c3 = c.add(w.mul(hw)).add(nn.mul(halfThick));
    const c4 = c.sub(w.mul(hw)).add(nn.mul(halfThick));
    verts.push([c1.x, c1.y, c1.z], [c2.x, c2.y, c2.z], [c3.x, c3.y, c3.z], [c4.x, c4.y, c4.z]);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const A = i * 4, B = (i + 1) * 4;
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const B0 = (n - 1) * 4;
  faces.push([B0, B0 + 1, B0 + 2, B0 + 3]);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, false);
}

// ===========================================================================
// 1. archer_1 — Border Marksman: lean watch archer, deep-green hooded cloak,
//    leather jerkin, longbow in left hand, drawing an arrow, back quiver.
// ===========================================================================

function buildArcher1() {
  const Green = makeMat('BdrGreen', '#2c5536', 0.80, 0.0);
  const Leather = makeMat('BdrLeather', '#74502e', 0.82, 0.0);
  const Dark = makeMat('BdrDark', '#33251a', 0.86, 0.0);
  const Skin = makeMat('BdrSkin', '#dba983', 0.64, 0.0);
  const Hair = makeMat('BdrHair', '#7a4226', 0.72, 0.0);
  const Wood = makeMat('BdrWood', '#b07c42', 0.64, 0.0);
  const Brass = makeMat('BdrBrass', '#c79b46', 0.34, 0.74);

  // Boots & lean legs
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.125, 0.225, 0.095], [sx * 0.10, -0.04, 0.0475], [0, 0, sx * 0.06], 0.026, 'b1_boot');
    limb(Leather, [sx * 0.10, -0.005, 0.09], [sx * 0.10, 0.0, 0.295], 0.066, 0.078, 7, 'b1_bootshaft', { smooth: true });
    ringLoft(Leather, [
      { z: 0.285, rx: 0.092, ry: 0.09, cx: sx * 0.10 },
      { z: 0.325, rx: 0.096, ry: 0.094, cx: sx * 0.10 },
      { z: 0.345, rx: 0.082, ry: 0.08, cx: sx * 0.10 },
    ], 8, false, 'b1_bootcuff');
    boxAt(Brass, [0.05, 0.022, 0.036], [sx * 0.10, -0.088, 0.318], null, 0.006, 'b1_bootbuckle');
    limb(Green, [sx * 0.09, 0.005, 0.44], [sx * 0.10, 0.0, 0.315], 0.082, 0.07, 7, 'b1_thigh', { smooth: true });
    boxAt(Leather, [0.085, 0.04, 0.06], [sx * 0.10, -0.07, 0.335], [0.1, 0, 0], 0.012, 'b1_kneepad');
  }

  // Tunic skirt / leather jerkin / belt
  ringLoft(Green, [
    { z: 0.38, rx: 0.175, ry: 0.125 },
    { z: 0.45, rx: 0.162, ry: 0.115 },
    { z: 0.54, rx: 0.15, ry: 0.105 },
  ], 10, false, 'b1_skirt');
  ringLoft(Leather, [
    { z: 0.515, rx: 0.155, ry: 0.112 },
    { z: 0.60, rx: 0.168, ry: 0.122 },
    { z: 0.70, rx: 0.182, ry: 0.13 },
    { z: 0.775, rx: 0.155, ry: 0.115 },
    { z: 0.80, rx: 0.098, ry: 0.085 },
  ], 10, false, 'b1_jerkin');
  ringLoft(Dark, [
    { z: 0.522, rx: 0.16, ry: 0.116 },
    { z: 0.566, rx: 0.164, ry: 0.12 },
  ], 10, false, 'b1_belt');
  boxAt(Brass, [0.06, 0.026, 0.056], [0, -0.128, 0.544], null, 0.01, 'b1_buckle');
  beam(Dark, [0.12, -0.125, 0.765], [-0.13, -0.105, 0.535], 0.042, 0.022, 0.006, 'b1_baldric');
  boxAt(Green, [0.125, 0.026, 0.21], [0, -0.123, 0.43], [-0.12, 0, 0], 0.01, 'b1_frontflap');
  boxAt(Brass, [0.045, 0.02, 0.045], [0, -0.143, 0.36], [-0.12, Math.PI / 4, 0], 0, 'b1_flapstud');

  // Long hooded cloak + shoulder mantle + brass clasp
  ribbon(Green, [
    [0.0, 0.10, 0.785],
    [0.015, 0.165, 0.64],
    [0.04, 0.225, 0.46],
    [0.065, 0.26, 0.28],
    [0.075, 0.265, 0.175],
  ], [0.175, 0.21, 0.225, 0.215, 0.195], 0.013, [1, 0, 0], 'b1_cloak');
  ringLoft(Green, [
    { z: 0.71, rx: 0.225, ry: 0.16 },
    { z: 0.755, rx: 0.215, ry: 0.152 },
    { z: 0.795, rx: 0.135, ry: 0.115 },
    { z: 0.82, rx: 0.095, ry: 0.088 },
  ], 10, false, 'b1_mantle');
  icoAt(Brass, [0.034, 0.022, 0.034], [0, -0.148, 0.762], null, 1, 'b1_clasp');

  // Hood, face, fringe
  limb(Skin, [0, 0, 0.795], [0, -0.015, 0.85], 0.05, 0.047, 7, 'b1_neck', { smooth: true });
  icoAt(Green, [0.148, 0.14, 0.15], [0, 0.035, 0.895], null, 2, 'b1_hood', true);
  limb(Green, [0, 0.115, 0.95], [0.015, 0.245, 0.925], 0.075, 0.008, 6, 'b1_hoodpeak', { smooth: true });
  boxAt(Green, [0.20, 0.055, 0.05], [0, -0.09, 0.965], [-0.32, 0, 0], 0.018, 'b1_hoodbrow');
  for (const sx of [-1, 1]) {
    boxAt(Green, [0.045, 0.055, 0.15], [sx * 0.102, -0.062, 0.875], [0.05, sx * 0.10, sx * 0.12], 0.016, 'b1_hoodcheek');
  }
  icoAt(Skin, [0.098, 0.096, 0.108], [0, -0.042, 0.872], null, 2, 'b1_face', true);
  icoAt(Skin, [0.018, 0.02, 0.022], [0, -0.138, 0.868], null, 1, 'b1_nose');
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.015, 0.010, 0.019], [sx * 0.036, -0.128, 0.884], null, 1, 'b1_eye');
    boxAt(Dark, [0.046, 0.012, 0.013], [sx * 0.038, -0.131, 0.913], [0, -sx * 0.16, 0], 0, 'b1_brow');
  }
  limb(Hair, [-0.055, -0.10, 0.945], [-0.072, -0.126, 0.908], 0.032, 0.008, 5, 'b1_bang_l');
  limb(Hair, [0.02, -0.105, 0.948], [0.035, -0.132, 0.912], 0.032, 0.008, 5, 'b1_bang_c');
  limb(Hair, [0.07, -0.09, 0.94], [0.088, -0.118, 0.898], 0.03, 0.008, 5, 'b1_bang_r');
  boxAt(Hair, [0.03, 0.026, 0.06], [0.108, -0.06, 0.845], [0, 0, 0.1], 0, 'b1_sidelock');

  // Right arm (-X) drawing an arrow across the chest
  const rSh = [-0.205, 0.0, 0.75];
  const rEl = [-0.255, -0.05, 0.65];
  const rHand = [-0.147, -0.205, 0.642];
  limb(Green, rSh, rEl, 0.062, 0.052, 7, 'b1_uarm_r', { smooth: true });
  icoAt(Leather, [0.052, 0.05, 0.052], rEl, null, 1, 'b1_elbow_r');
  limb(Leather, rEl, rHand, 0.055, 0.047, 7, 'b1_farm_r', { smooth: true });
  const rF1 = lerp3(rEl, rHand, 0.58);
  const rF2 = lerp3(rEl, rHand, 0.84);
  limb(Dark, rF1, rF2, 0.053, 0.05, 7, 'b1_bracer_r', { smooth: true });
  icoAt(Skin, [0.045, 0.048, 0.045], [rHand[0], rHand[1] - 0.012, rHand[2]], null, 1, 'b1_hand_r');
  // held arrow
  const aNock = [-0.20, -0.13, 0.80];
  const aTip = [-0.09, -0.285, 0.49];
  limb(Wood, aNock, aTip, 0.010, 0.010, 5, 'b1_arrow_shaft');
  limb(Brass, lerp3(aNock, aTip, 0.88), lerp3(aNock, aTip, 1.10), 0.024, 0.003, 4, 'b1_arrowhead');
  beam(Green, lerp3(aNock, aTip, 0.02), lerp3(aNock, aTip, 0.22), 0.065, 0.014, 0, 'b1_fletch_a', [1, 0, 0]);
  beam(Green, lerp3(aNock, aTip, 0.02), lerp3(aNock, aTip, 0.22), 0.065, 0.014, 0, 'b1_fletch_b', [0, 0, 1]);

  // Left arm (+X) holding longbow
  const bx = 0.238, gy = -0.20;
  const lSh = [0.205, 0.0, 0.75];
  const lEl = [0.262, -0.065, 0.665];
  const lHand = [bx - 0.006, gy - 0.008, 0.62];
  limb(Green, lSh, lEl, 0.062, 0.052, 7, 'b1_uarm_l', { smooth: true });
  icoAt(Leather, [0.052, 0.05, 0.052], lEl, null, 1, 'b1_elbow_l');
  limb(Leather, lEl, lHand, 0.055, 0.047, 7, 'b1_farm_l', { smooth: true });
  limb(Dark, lerp3(lEl, lHand, 0.58), lerp3(lEl, lHand, 0.84), 0.053, 0.05, 7, 'b1_bracer_l', { smooth: true });
  icoAt(Skin, [0.045, 0.048, 0.045], [lHand[0], lHand[1] - 0.012, lHand[2]], null, 1, 'b1_hand_l');
  const bowPts = [
    [bx, gy + 0.055, 0.215],
    [bx, gy + 0.012, 0.30],
    [bx, gy - 0.008, 0.44],
    [bx, gy - 0.015, 0.60],
    [bx, gy - 0.008, 0.76],
    [bx, gy + 0.012, 0.90],
    [bx, gy + 0.055, 0.985],
  ];
  tubePolyline(Wood, bowPts, [0.011, 0.018, 0.024, 0.028, 0.024, 0.018, 0.011], 5, [1, 0, 0], 'b1_bow', true);
  limb(Brass, [bx, gy + 0.055, 0.215], [bx, gy + 0.075, 0.185], 0.015, 0.004, 5, 'b1_bowtip_b');
  limb(Brass, [bx, gy + 0.055, 0.985], [bx, gy + 0.075, 1.015], 0.015, 0.004, 5, 'b1_bowtip_t');
  limb(Brass, [bx, gy - 0.015, 0.555], [bx, gy - 0.015, 0.645], 0.032, 0.032, 6, 'b1_bowgrip');
  beam(Brass, [bx, gy + 0.055, 0.985], [bx, gy + 0.055, 0.215], 0.006, 0.006, 0, 'b1_bowstring');
  icoAt(Brass, [0.028, 0.022, 0.036], [bx, gy - 0.012, 0.46], null, 1, 'b1_bowstud');

  // Back quiver with green-fletched arrows
  const qBot = [-0.075, 0.165, 0.50];
  const qTop = [-0.165, 0.185, 0.83];
  limb(Dark, qBot, qTop, 0.050, 0.060, 8, 'b1_quiver', { smooth: true });
  limb(Leather, lerp3(qTop, qBot, 0.08), lerp3(qTop, qBot, 0.26), 0.062, 0.064, 8, 'b1_quiverband');
  limb(Brass, lerp3(qTop, qBot, -0.03), lerp3(qTop, qBot, 0.05), 0.064, 0.064, 8, 'b1_quiverrim');
  const qd = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const qOffs = [[-0.022, -0.006], [0.02, 0.012], [0.0, -0.028]];
  for (const off of qOffs) {
    const s = [qTop[0] + off[0] - qd.x * 0.03, qTop[1] + off[1] - qd.y * 0.03, qTop[2] - qd.z * 0.03];
    const e = [qTop[0] + off[0] + qd.x * 0.145, qTop[1] + off[1] + qd.y * 0.145, qTop[2] + qd.z * 0.145];
    const f = [qTop[0] + off[0] + qd.x * 0.09, qTop[1] + off[1] + qd.y * 0.09, qTop[2] + qd.z * 0.09];
    limb(Wood, s, e, 0.007, 0.007, 4, 'b1_qarrow');
    limb(Green, f, e, 0.017, 0.02, 4, 'b1_qfletch');
  }
}

// ===========================================================================
// 2. knight_boss — Captain Vael: imposing dark-steel / deep-blue knight
//    captain, crimson plume & long cape, gold-trimmed tower shield + lance.
// ===========================================================================

function buildKnightBoss() {
  const Steel = makeMat('VaelSteel', '#3d4a5e', 0.40, 0.78);
  const SteelLt = makeMat('VaelSteelLt', '#9aa9bd', 0.30, 0.86);
  const Blue = makeMat('VaelBlue', '#24417a', 0.68, 0.0);
  const Crimson = makeMat('VaelCrimson', '#a1222f', 0.64, 0.0);
  const Gold = makeMat('VaelGold', '#d8a83f', 0.32, 0.78);
  const Dark = makeMat('VaelDark', '#181b22', 0.58, 0.25);
  const Skin = makeMat('VaelSkin', '#c98d68', 0.64, 0.0);

  // Sabatons, greaves, knees, thighs
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.175, 0.275, 0.125], [sx * 0.13, -0.045, 0.0625], null, dTaperBot(0.9, 0.92), 0.03, 'kb_boot');
    boxAt(SteelLt, [0.14, 0.07, 0.075], [sx * 0.13, -0.155, 0.062], null, 0.016, 'kb_toe');
    boxAt(Gold, [0.145, 0.045, 0.032], [sx * 0.13, -0.10, 0.118], null, 0.006, 'kb_toetrim');
    shapeAt(SteelLt, [0.155, 0.17, 0.25], [sx * 0.125, -0.005, 0.235], null, dTaperBot(0.86, 0.86), 0.03, 'kb_greave');
    icoAt(Gold, [0.086, 0.08, 0.078], [sx * 0.125, -0.075, 0.365], null, 1, 'kb_knee');
    icoAt(SteelLt, [0.048, 0.042, 0.048], [sx * 0.125, -0.14, 0.365], null, 1, 'kb_kneeboss');
    shapeAt(Steel, [0.18, 0.195, 0.2], [sx * 0.125, 0.0, 0.47], null, dTaperTop(1.04, 1.04), 0.032, 'kb_thigh');
  }

  // Fauld, long blue tabard, belt
  ringLoft(Steel, [
    { z: 0.50, rx: 0.235, ry: 0.17 },
    { z: 0.58, rx: 0.225, ry: 0.165 },
    { z: 0.66, rx: 0.195, ry: 0.15 },
    { z: 0.70, rx: 0.175, ry: 0.14 },
  ], 10, false, 'kb_fauld');
  boxAt(Blue, [0.255, 0.035, 0.37], [0, -0.195, 0.475], [-0.05, 0, 0], 0.01, 'kb_tabard_f');
  boxAt(Gold, [0.24, 0.04, 0.036], [0, -0.197, 0.318], [-0.05, 0, 0], 0.006, 'kb_tabtrim_f');
  boxAt(Gold, [0.075, 0.032, 0.075], [0, -0.215, 0.50], [-0.05, Math.PI / 4, 0], 0, 'kb_tabemblem');
  boxAt(Blue, [0.265, 0.035, 0.33], [0, 0.19, 0.48], [0.05, 0, 0], 0.01, 'kb_tabard_b');
  boxAt(Gold, [0.25, 0.04, 0.036], [0, 0.198, 0.335], [0.05, 0, 0], 0.006, 'kb_tabtrim_b');
  ringLoft(Dark, [
    { z: 0.612, rx: 0.205, ry: 0.172 },
    { z: 0.665, rx: 0.208, ry: 0.175 },
  ], 10, false, 'kb_belt');
  boxAt(Gold, [0.075, 0.03, 0.065], [0, -0.208, 0.638], null, 0.01, 'kb_buckle');

  // Cuirass, chest ridge, band, emblem
  ringLoft(Steel, [
    { z: 0.65, rx: 0.195, ry: 0.15 },
    { z: 0.74, rx: 0.235, ry: 0.178 },
    { z: 0.85, rx: 0.275, ry: 0.19 },
    { z: 0.925, rx: 0.235, ry: 0.17 },
    { z: 0.955, rx: 0.12, ry: 0.105 },
  ], 10, false, 'kb_cuirass');
  shapeAt(SteelLt, [0.26, 0.055, 0.17], [0, -0.175, 0.815], [0.10, 0, 0], dTaperBot(0.72, 1), 0.02, 'kb_chestplate');
  boxAt(Gold, [0.235, 0.034, 0.038], [0, -0.192, 0.728], [0.05, 0, 0], 0.008, 'kb_chestband');
  boxAt(Gold, [0.065, 0.03, 0.065], [0, -0.222, 0.80], [0.10, Math.PI / 4, 0], 0, 'kb_chestgem');

  // Gorget + crimson shoulder mantle + flowing crimson cape
  ringLoft(Gold, [
    { z: 0.93, rx: 0.155, ry: 0.135 },
    { z: 0.955, rx: 0.148, ry: 0.13 },
    { z: 0.975, rx: 0.112, ry: 0.102 },
  ], 8, false, 'kb_gorget');
  ringLoft(Crimson, [
    { z: 0.885, rx: 0.305, ry: 0.21 },
    { z: 0.925, rx: 0.285, ry: 0.20 },
    { z: 0.965, rx: 0.17, ry: 0.145 },
  ], 10, false, 'kb_mantle');
  ribbon(Crimson, [
    [0, 0.125, 0.93],
    [0.0, 0.20, 0.80],
    [0.015, 0.255, 0.60],
    [0.03, 0.285, 0.38],
    [0.04, 0.29, 0.19],
  ], [0.20, 0.25, 0.27, 0.26, 0.235], 0.015, [1, 0, 0], 'kb_cape');
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.036, 0.028, 0.036], [sx * 0.155, -0.186, 0.915], null, 1, 'kb_clasp');
  }

  // Huge layered pauldrons
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.245, 0.285, 0.165], [sx * 0.27, 0.0, 0.93], [0, sx * 0.18, 0], dTaperBot(0.82, 0.86), 0.04, 'kb_pauldron');
    shapeAt(SteelLt, [0.195, 0.26, 0.095], [sx * 0.305, 0.0, 0.842], [0, sx * 0.40, 0], dTaperBot(0.85, 0.9), 0.028, 'kb_pauldron_lame');
    shapeAt(Gold, [0.04, 0.24, 0.045], [sx * 0.275, 0.0, 1.005], [0, sx * 0.18, 0], null, 0.012, 'kb_pauldroncrest');
    icoAt(Gold, [0.038, 0.028, 0.038], [sx * 0.29, -0.152, 0.90], null, 1, 'kb_pauldronstud');
  }

  // Left arm (+X) + tower shield
  limb(Steel, [0.255, 0, 0.86], [0.325, -0.05, 0.76], 0.10, 0.088, 8, 'kb_uarm_l', { smooth: true });
  icoAt(SteelLt, [0.064, 0.062, 0.064], [0.325, -0.05, 0.76], null, 1, 'kb_elbow_l');
  limb(SteelLt, [0.325, -0.05, 0.76], [0.262, -0.215, 0.75], 0.088, 0.076, 8, 'kb_vambrace_l', { smooth: true });
  boxAt(Steel, [0.085, 0.09, 0.085], [0.255, -0.225, 0.75], null, 0.02, 'kb_hand_l');

  const SM = TRS([0.235, -0.255, 0.76], [-0.05, 0, -0.07], null);
  const shLocal = (mat, pts, thick, y, bevel, name) =>
    extrudePoly(mat, pts, thick, SM.matmul(TRS([0, y, 0], null, null)), bevel, name);
  const towerPts = [
    [0.0, -0.335], [0.095, -0.265], [0.145, -0.17], [0.155, 0.20], [0.125, 0.30],
    [-0.125, 0.30], [-0.155, 0.20], [-0.145, -0.17], [-0.095, -0.265],
  ];
  shLocal(Gold, towerPts, 0.055, 0, 0, 'kb_sh_rim');
  shLocal(Blue, towerPts.map((p) => [p[0] * 0.79, p[1] * 0.82]), 0.03, -0.036, 0, 'kb_sh_field');
  // gold crown emblem
  shLocal(Gold, [
    [-0.082, 0.165], [-0.082, 0.225], [-0.041, 0.196], [0.0, 0.245],
    [0.041, 0.196], [0.082, 0.225], [0.082, 0.165],
  ], 0.02, -0.058, 0, 'kb_sh_crown');
  shLocal(Gold, [[0, 0.125], [0.05, 0.03], [0, -0.06], [-0.05, 0.03]], 0.02, -0.058, 0, 'kb_sh_diamond');
  shLocal(Gold, [[-0.02, -0.075], [0.02, -0.075], [0.02, -0.20], [0, -0.245], [-0.02, -0.20]], 0.02, -0.058, 0, 'kb_sh_spine');
  for (const rp of [[-0.10, 0.22], [0.10, 0.22], [-0.10, -0.12], [0.10, -0.12]]) {
    icoAt(SteelLt, [0.018, 0.018, 0.018], tf(SM, [rp[0], -0.054, rp[1]]), null, 1, 'kb_sh_rivet');
  }

  // Right arm (-X) + heavy lance
  const lButt = [-0.305, -0.13, 0.10];
  const lTop = [-0.268, -0.13, 1.125];
  const lTip = [-0.262, -0.13, 1.205];
  limb(Dark, lButt, lTop, 0.024, 0.021, 6, 'kb_lance_shaft');
  limb(SteelLt, lTop, lTip, 0.056, 0.004, 4, 'kb_lance_tip');
  limb(Gold, lerp3(lButt, lTop, 0.86), lerp3(lButt, lTop, 0.905), 0.036, 0.036, 8, 'kb_lance_collar');
  limb(Gold, lerp3(lButt, lTop, 0.0), lerp3(lButt, lTop, 0.045), 0.034, 0.034, 8, 'kb_lance_butt');
  limb(Gold, lerp3(lButt, lTop, 0.47), lerp3(lButt, lTop, 0.5), 0.031, 0.031, 8, 'kb_lance_band');
  // crimson pennon
  extrudePoly(Crimson, [[0.0, 0.93], [0.12, 0.90], [0.16, 0.945], [0.10, 0.975], [0.155, 1.02], [0.0, 1.055]],
    0.012, TRS([-0.272, -0.145, 0], null, null), 0, 'kb_pennon');
  const lAtHand = lerp3(lButt, lTop, 0.685);
  limb(Steel, [-0.258, 0, 0.86], [-0.315, -0.045, 0.755], 0.10, 0.088, 8, 'kb_uarm_r', { smooth: true });
  icoAt(SteelLt, [0.062, 0.06, 0.062], [-0.315, -0.045, 0.755], null, 1, 'kb_elbow_r');
  limb(SteelLt, [-0.315, -0.045, 0.755], [lAtHand[0] + 0.01, lAtHand[1] + 0.05, lAtHand[2]], 0.088, 0.076, 8, 'kb_vambrace_r', { smooth: true });
  boxAt(Steel, [0.088, 0.09, 0.088], [lAtHand[0], lAtHand[1], lAtHand[2]], null, 0.02, 'kb_hand_r');

  // Head: stern face + crested barbute helm + gold brow + swept crimson plume
  icoAt(Skin, [0.11, 0.105, 0.115], [0, -0.03, 1.0], null, 2, 'kb_face', true);
  icoAt(Skin, [0.02, 0.024, 0.028], [0, -0.14, 1.0], null, 1, 'kb_nose');
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.010, 0.019], [sx * 0.04, -0.125, 1.018], null, 1, 'kb_eye');
    boxAt(Dark, [0.052, 0.014, 0.016], [sx * 0.042, -0.13, 1.046], [0, -sx * 0.18, 0], 0, 'kb_brow');
  }
  icoAt(Dark, [0.066, 0.045, 0.05], [0, -0.10, 0.928], null, 1, 'kb_beard');
  icoAt(Steel, [0.15, 0.16, 0.10], [0, 0.015, 1.06], null, 2, 'kb_helmdome', true);
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.04, 0.11, 0.14], [sx * 0.098, -0.07, 1.0], [0.05, 0, sx * 0.06], 0.012, 'kb_cheekguard');
  }
  ringLoft(Gold, [
    { z: 1.045, rx: 0.149, ry: 0.159, cy: 0.015 },
    { z: 1.07, rx: 0.146, ry: 0.156, cy: 0.015 },
  ], 10, false, 'kb_browband');
  boxAt(SteelLt, [0.032, 0.045, 0.105], [0, -0.148, 1.04], null, 0.008, 'kb_nasal');
  shapeAt(SteelLt, [0.04, 0.23, 0.05], [0, 0.01, 1.146], null, null, 0.012, 'kb_helmcrest');
  // swept crimson plume
  const pl = [
    [0, 0.0, 1.13], [0, 0.045, 1.155], [0, 0.11, 1.15], [0, 0.18, 1.115], [0, 0.24, 1.065],
  ];
  const plR = [0.028, 0.042, 0.045, 0.038, 0.016];
  for (let i = 0; i < pl.length - 1; i++) {
    limb(Crimson, pl[i], pl[i + 1], plR[i], plR[i + 1], 6, 'kb_plume', { smooth: true });
  }
  icoAt(Gold, [0.04, 0.042, 0.03], [0, 0.0, 1.155], null, 1, 'kb_plumeholder');
}

// ===========================================================================
// 3. wren — Grand Armory acolyte battle-mage: cream/blue/gold robes,
//    honey hair ponytail + gold circlet, crescent staff + floating tome.
// ===========================================================================

function buildWren() {
  const Blue = makeMat('WrenBlue', '#2c55a3', 0.70, 0.0);
  const BlueLt = makeMat('WrenBlueLt', '#5c93cf', 0.66, 0.0);
  const Cream = makeMat('WrenCream', '#eadcc0', 0.74, 0.0);
  const Gold = makeMat('WrenGold', '#d9a941', 0.30, 0.78);
  const Skin = makeMat('WrenSkin', '#efc19d', 0.62, 0.0);
  const Hair = makeMat('WrenHair', '#cf9248', 0.66, 0.0);
  const Gem = makeMat('WrenGem', '#3aa9ff', 0.25, 0.0, '#2f9cff', 2.0);

  // Boots & cream leggings
  for (const sx of [-1, 1]) {
    boxAt(Blue, [0.118, 0.20, 0.085], [sx * 0.095, -0.04, 0.0425], [0, 0, sx * 0.06], 0.024, 'wr_boot');
    boxAt(Gold, [0.124, 0.035, 0.036], [sx * 0.095, -0.132, 0.05], [0, 0, sx * 0.06], 0.008, 'wr_toetrim');
    limb(Cream, [sx * 0.095, 0.0, 0.085], [sx * 0.098, 0.0, 0.235], 0.058, 0.07, 8, 'wr_leg', { smooth: true });
    ringLoft(Gold, [
      { z: 0.205, rx: 0.074, ry: 0.074, cx: sx * 0.097 },
      { z: 0.238, rx: 0.078, ry: 0.078, cx: sx * 0.097 },
    ], 8, false, 'wr_garter');
  }

  // Blue robe skirt + gold hem + cream front apron
  ringLoft(Blue, [
    { z: 0.175, rx: 0.225, ry: 0.165 },
    { z: 0.26, rx: 0.21, ry: 0.155 },
    { z: 0.40, rx: 0.185, ry: 0.14 },
    { z: 0.53, rx: 0.158, ry: 0.122 },
    { z: 0.62, rx: 0.142, ry: 0.112 },
  ], 10, false, 'wr_skirt');
  ringLoft(Gold, [
    { z: 0.163, rx: 0.229, ry: 0.169 },
    { z: 0.198, rx: 0.225, ry: 0.166 },
  ], 10, false, 'wr_hem');
  boxAt(Cream, [0.16, 0.036, 0.40], [0, -0.147, 0.36], [-0.115, 0, 0], 0.01, 'wr_apron');
  boxAt(Gold, [0.15, 0.028, 0.042], [0, -0.181, 0.178], [-0.115, 0, 0], 0.006, 'wr_aprontrim');
  boxAt(Gold, [0.055, 0.022, 0.055], [0, -0.162, 0.345], [-0.115, Math.PI / 4, 0], 0, 'wr_apronemblem');
  boxAt(BlueLt, [0.125, 0.036, 0.03], [0, -0.171, 0.215], [-0.115, 0, 0], 0.006, 'wr_apronstripe');

  // Belt, bodice, stole, capelet, medallion
  ringLoft(Gold, [
    { z: 0.59, rx: 0.150, ry: 0.118 },
    { z: 0.625, rx: 0.154, ry: 0.121 },
  ], 10, false, 'wr_belt');
  icoAt(Blue, [0.042, 0.024, 0.042], [0, -0.13, 0.607], null, 1, 'wr_beltgem');
  icoAt(Gold, [0.026, 0.018, 0.026], [0, -0.145, 0.607], null, 1, 'wr_beltgem2');
  ringLoft(Blue, [
    { z: 0.60, rx: 0.145, ry: 0.112 },
    { z: 0.68, rx: 0.168, ry: 0.122 },
    { z: 0.78, rx: 0.182, ry: 0.128 },
    { z: 0.855, rx: 0.155, ry: 0.118 },
    { z: 0.885, rx: 0.092, ry: 0.082 },
  ], 10, false, 'wr_bodice');
  boxAt(Cream, [0.085, 0.03, 0.26], [0, -0.128, 0.715], [0.07, 0, 0], 0.008, 'wr_stole');
  ringLoft(BlueLt, [
    { z: 0.79, rx: 0.21, ry: 0.155 },
    { z: 0.84, rx: 0.185, ry: 0.142 },
    { z: 0.885, rx: 0.115, ry: 0.10 },
    { z: 0.905, rx: 0.082, ry: 0.078 },
  ], 10, false, 'wr_capelet');
  ringLoft(Gold, [
    { z: 0.80, rx: 0.213, ry: 0.158 },
    { z: 0.818, rx: 0.209, ry: 0.155 },
  ], 10, false, 'wr_capelettrim');
  icoAt(Gold, [0.048, 0.024, 0.048], [0, -0.168, 0.80], null, 1, 'wr_medal');
  icoAt(Gem, [0.028, 0.018, 0.028], [0, -0.186, 0.80], null, 1, 'wr_medalgem');

  // Flowing blue side cape
  ribbon(Blue, [
    [0.13, 0.09, 0.84],
    [0.16, 0.18, 0.68],
    [0.20, 0.24, 0.49],
    [0.225, 0.27, 0.30],
  ], [0.10, 0.135, 0.15, 0.135], 0.012, [1, 0, 0], 'wr_sidecape');

  // Right arm (-X) + crescent staff
  const srSh = [-0.19, 0, 0.81], srEl = [-0.25, -0.05, 0.72], srHand = [-0.232, -0.188, 0.742];
  limb(Blue, srSh, srEl, 0.062, 0.055, 8, 'wr_uarm_r', { smooth: true });
  icoAt(BlueLt, [0.056, 0.054, 0.056], srEl, null, 1, 'wr_sleeve_r');
  limb(Cream, srEl, lerp3(srEl, srHand, 0.84), 0.055, 0.088, 8, 'wr_farm_r', { smooth: true });
  icoAt(Skin, [0.042, 0.044, 0.042], srHand, null, 1, 'wr_hand_r');
  // staff
  const stx = -0.236, sty = -0.205;
  limb(Gold, [stx, sty, 0.008], [stx, sty, 0.062], 0.026, 0.03, 6, 'wr_staff_ferrule');
  limb(Blue, [stx, sty, 0.055], [stx, sty, 0.93], 0.021, 0.019, 6, 'wr_staff_shaft');
  for (const bz of [0.30, 0.56, 0.78]) {
    limb(Gold, [stx, sty, bz - 0.016], [stx, sty, bz + 0.016], 0.029, 0.029, 6, 'wr_staff_band');
  }
  limb(Gold, [stx, sty, 0.915], [stx, sty, 0.955], 0.028, 0.062, 8, 'wr_staff_cup');
  tubePolyline(Gold, [
    [stx, sty - 0.004, 0.955], [stx + 0.026, sty - 0.006, 0.99], [stx + 0.072, sty - 0.006, 1.012],
    [stx + 0.086, sty - 0.004, 1.0], [stx + 0.07, sty - 0.004, 0.965],
  ], [0.022, 0.024, 0.018, 0.012, 0.005], 5, [0, 1, 0], 'wr_horn_r', true);
  tubePolyline(Gold, [
    [stx, sty - 0.004, 0.955], [stx - 0.026, sty - 0.006, 0.99], [stx - 0.072, sty - 0.006, 1.012],
    [stx - 0.086, sty - 0.004, 1.0], [stx - 0.07, sty - 0.004, 0.965],
  ], [0.022, 0.024, 0.018, 0.012, 0.005], 5, [0, 1, 0], 'wr_horn_l', true);
  icoAt(Gem, [0.05, 0.042, 0.058], [stx, sty - 0.008, 1.0], null, 2, 'wr_staffgem', true);

  // Left arm (+X) + floating open tome
  const slSh = [0.19, 0, 0.81], slEl = [0.265, -0.055, 0.72], slHand = [0.175, -0.218, 0.737];
  limb(Blue, slSh, slEl, 0.062, 0.055, 8, 'wr_uarm_l', { smooth: true });
  icoAt(BlueLt, [0.056, 0.054, 0.056], slEl, null, 1, 'wr_sleeve_l');
  limb(Cream, slEl, lerp3(slEl, slHand, 0.84), 0.055, 0.088, 8, 'wr_farm_l', { smooth: true });
  icoAt(Skin, [0.042, 0.044, 0.042], slHand, null, 1, 'wr_hand_l');
  const BM = TRS([0.148, -0.268, 0.756], [0.95, 0.0, 0.10], null);
  const localM = (loc, rot) => BM.matmul(TRS(loc, rot || null, null));
  boxWithM(Blue, [0.115, 0.155, 0.02], localM([-0.058, 0, 0.004], [0, 0.22, 0]), 0.006, 'wr_cover_l');
  boxWithM(Blue, [0.115, 0.155, 0.02], localM([0.058, 0, 0.004], [0, -0.22, 0]), 0.006, 'wr_cover_r');
  boxWithM(Cream, [0.102, 0.142, 0.026], localM([-0.054, 0, 0.024], [0, 0.22, 0]), 0.004, 'wr_pages_l');
  boxWithM(Cream, [0.102, 0.142, 0.026], localM([0.054, 0, 0.024], [0, -0.22, 0]), 0.004, 'wr_pages_r');
  boxWithM(Gold, [0.022, 0.16, 0.036], localM([0, 0, 0.01]), 0.005, 'wr_spine');
  boxWithM(Gem, [0.03, 0.05, 0.008], localM([-0.052, 0.004, 0.041], [0, 0.22, 0]), 0, 'wr_glyph_l');
  boxWithM(Gem, [0.03, 0.05, 0.008], localM([0.052, 0.004, 0.041], [0, -0.22, 0]), 0, 'wr_glyph_r');
  icoAt(Gem, [0.013, 0.013, 0.013], [0.095, -0.255, 0.888], null, 1, 'wr_spark1');
  icoAt(Gem, [0.010, 0.010, 0.010], [0.205, -0.24, 0.858], null, 1, 'wr_spark2');

  // Head, face, hair, ponytail, circlet
  limb(Skin, [0, 0, 0.875], [0, -0.01, 0.915], 0.046, 0.044, 8, 'wr_neck', { smooth: true });
  icoAt(Skin, [0.10, 0.098, 0.108], [0, -0.018, 0.94], null, 2, 'wr_face', true);
  icoAt(Skin, [0.015, 0.018, 0.02], [0, -0.12, 0.94], null, 1, 'wr_nose');
  for (const sx of [-1, 1]) {
    icoAt(Blue, [0.017, 0.011, 0.022], [sx * 0.038, -0.102, 0.946], null, 1, 'wr_eye');
    boxAt(Hair, [0.046, 0.012, 0.014], [sx * 0.04, -0.106, 0.974], [0, -sx * 0.12, 0], 0, 'wr_brow');
  }
  icoAt(Hair, [0.118, 0.112, 0.095], [0, 0.03, 0.958], null, 2, 'wr_haircap', true);
  limb(Hair, [-0.062, -0.07, 1.008], [-0.086, -0.104, 0.986], 0.036, 0.010, 5, 'wr_bang_l');
  limb(Hair, [0.0, -0.082, 1.012], [0.012, -0.112, 0.99], 0.038, 0.010, 5, 'wr_bang_c');
  limb(Hair, [0.062, -0.07, 1.008], [0.086, -0.104, 0.986], 0.036, 0.010, 5, 'wr_bang_r');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.094, -0.015, 0.96], [sx * 0.096, -0.04, 0.878], 0.03, 0.012, 5, 'wr_sidelock');
  }
  // high ponytail
  limb(Hair, [0.008, 0.085, 1.018], [0.032, 0.185, 1.008], 0.052, 0.046, 7, 'wr_pony1', { smooth: true });
  limb(Hair, [0.032, 0.185, 1.008], [0.055, 0.262, 0.928], 0.044, 0.01, 6, 'wr_pony2', { smooth: true });
  icoAt(Gold, [0.042, 0.036, 0.036], [0.024, 0.16, 1.006], null, 1, 'wr_hairtie');
  // gold circlet + gem + points
  ringLoft(Gold, [
    { z: 0.985, rx: 0.122, ry: 0.118, cy: 0.012 },
    { z: 1.006, rx: 0.120, ry: 0.116, cy: 0.012 },
  ], 10, false, 'wr_circlet');
  boxAt(Gem, [0.04, 0.024, 0.04], [0, -0.105, 0.996], [0, Math.PI / 4, 0], 0.004, 'wr_circletgem');
  for (const dx of [-0.045, 0.045]) {
    limb(Gold, [dx, -0.096, 1.002], [dx * 1.12, -0.082, 1.042], 0.017, 0.003, 4, 'wr_circletpoint');
  }
  limb(Gold, [0, -0.098, 1.004], [0, -0.084, 1.048], 0.018, 0.003, 4, 'wr_circletpoint_c');
}

// ===========================================================================
// 4. cedric — Grand Armory champion: ornate gold/steel plate, olive-green
//    cape, navy under-tunic, dark topknot, gold-hilted broadsword + round shield.
// ===========================================================================

function buildCedric() {
  const Gold = makeMat('CedGold', '#c99b42', 0.34, 0.80);
  const Steel = makeMat('CedSteel', '#a9b6c7', 0.30, 0.86);
  const Navy = makeMat('CedNavy', '#233762', 0.70, 0.0);
  const Green = makeMat('CedGreen', '#4d5c36', 0.78, 0.0);
  const Skin = makeMat('CedSkin', '#c88c61', 0.64, 0.0);
  const Hair = makeMat('CedHair', '#232848', 0.60, 0.0);
  const Leather = makeMat('CedLeather', '#5b3a24', 0.82, 0.0);

  // Sabatons, greaves, knees, thighs
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.14, 0.235, 0.10], [sx * 0.105, -0.04, 0.05], [0, 0, sx * 0.06], 0.028, 'cd_boot');
    boxAt(Gold, [0.132, 0.05, 0.062], [sx * 0.105, -0.14, 0.052], [0, 0, sx * 0.06], 0.012, 'cd_toecap');
    shapeAt(Gold, [0.15, 0.165, 0.235], [sx * 0.105, -0.005, 0.225], null, dTaperBot(0.84, 0.84), 0.028, 'cd_greave');
    icoAt(Steel, [0.082, 0.078, 0.075], [sx * 0.105, -0.072, 0.345], null, 1, 'cd_knee');
    icoAt(Gold, [0.045, 0.04, 0.045], [sx * 0.105, -0.135, 0.345], null, 1, 'cd_kneeboss');
    limb(Navy, [sx * 0.10, 0.0, 0.485], [sx * 0.105, 0.0, 0.33], 0.088, 0.076, 7, 'cd_thigh', { smooth: true });
    boxAt(Gold, [0.105, 0.04, 0.045], [sx * 0.105, -0.075, 0.305], null, 0.01, 'cd_thighband');
  }

  // Navy skirt, gold fauld, tabards, belt
  ringLoft(Navy, [
    { z: 0.40, rx: 0.185, ry: 0.13 },
    { z: 0.49, rx: 0.17, ry: 0.122 },
    { z: 0.58, rx: 0.155, ry: 0.112 },
  ], 10, false, 'cd_skirt');
  ringLoft(Gold, [
    { z: 0.50, rx: 0.205, ry: 0.148 },
    { z: 0.555, rx: 0.196, ry: 0.143 },
    { z: 0.605, rx: 0.176, ry: 0.13 },
    { z: 0.632, rx: 0.16, ry: 0.123 },
  ], 10, false, 'cd_fauld');
  boxAt(Navy, [0.17, 0.032, 0.30], [0, -0.148, 0.42], [-0.07, 0, 0], 0.01, 'cd_tabard');
  boxAt(Gold, [0.162, 0.036, 0.035], [0, -0.158, 0.287], [-0.07, 0, 0], 0.006, 'cd_tabtrim');
  boxAt(Gold, [0.055, 0.026, 0.055], [0, -0.172, 0.36], [-0.07, Math.PI / 4, 0], 0, 'cd_tabemblem');
  boxAt(Navy, [0.17, 0.03, 0.26], [0, 0.14, 0.43], [0.07, 0, 0], 0.01, 'cd_tabard_b');
  boxAt(Gold, [0.16, 0.036, 0.035], [0, 0.15, 0.31], [0.07, 0, 0], 0.006, 'cd_tabtrim_b');
  ringLoft(Leather, [
    { z: 0.62, rx: 0.176, ry: 0.13 },
    { z: 0.662, rx: 0.18, ry: 0.133 },
  ], 10, false, 'cd_belt');
  boxAt(Gold, [0.07, 0.03, 0.062], [0, -0.14, 0.641], null, 0.01, 'cd_buckle');

  // Gold cuirass, steel chest ridge, navy scarf, medallion
  ringLoft(Gold, [
    { z: 0.635, rx: 0.17, ry: 0.125 },
    { z: 0.71, rx: 0.21, ry: 0.15 },
    { z: 0.80, rx: 0.235, ry: 0.16 },
    { z: 0.875, rx: 0.19, ry: 0.14 },
    { z: 0.905, rx: 0.105, ry: 0.095 },
  ], 10, false, 'cd_cuirass');
  shapeAt(Steel, [0.215, 0.05, 0.14], [0, -0.15, 0.765], [0.10, 0, 0], dTaperBot(0.7, 1), 0.02, 'cd_chestridge');
  boxAt(Steel, [0.20, 0.03, 0.032], [0, -0.163, 0.69], [0.04, 0, 0], 0.008, 'cd_chestband');
  ringLoft(Navy, [
    { z: 0.86, rx: 0.175, ry: 0.14 },
    { z: 0.895, rx: 0.145, ry: 0.12 },
    { z: 0.92, rx: 0.105, ry: 0.095 },
  ], 10, false, 'cd_scarf');
  ringLoft(Gold, [
    { z: 0.895, rx: 0.15, ry: 0.125 },
    { z: 0.915, rx: 0.128, ry: 0.11 },
  ], 8, false, 'cd_scarftrim');
  icoAt(Gold, [0.046, 0.026, 0.046], [0, -0.172, 0.775], null, 1, 'cd_medal');
  icoAt(Navy, [0.028, 0.018, 0.028], [0, -0.19, 0.775], null, 1, 'cd_medalgem');

  // Olive-green cape + clasps + gold pauldron studs
  ribbon(Green, [
    [0.0, 0.11, 0.875],
    [0.015, 0.18, 0.735],
    [0.04, 0.235, 0.55],
    [0.06, 0.27, 0.36],
    [0.07, 0.28, 0.20],
  ], [0.18, 0.215, 0.235, 0.225, 0.205], 0.013, [1, 0, 0], 'cd_cape');
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.03, 0.022, 0.03], [sx * 0.12, -0.152, 0.862], null, 1, 'cd_clasp');
  }

  // Ornate gold pauldrons with steel lames
  for (const sx of [-1, 1]) {
    shapeAt(Gold, [0.24, 0.27, 0.155], [sx * 0.265, 0, 0.865], [0, sx * 0.20, 0], dTaperBot(0.82, 0.86), 0.04, 'cd_pauldron');
    shapeAt(Steel, [0.19, 0.25, 0.09], [sx * 0.305, 0, 0.785], [0, sx * 0.42, 0], dTaperBot(0.85, 0.88), 0.028, 'cd_lame');
    icoAt(Steel, [0.036, 0.028, 0.036], [sx * 0.278, -0.142, 0.855], null, 1, 'cd_pstud');
    shapeAt(Gold, [0.036, 0.22, 0.04], [sx * 0.265, 0, 0.935], [0, sx * 0.20, 0], null, 0.01, 'cd_pcrest');
  }

  // Right arm (-X) + raised gold-hilted broadsword
  const P = [-0.283, -0.15, 0.705];
  const G = [-0.295, -0.255, 0.855];
  const T = [-0.312, -0.36, 1.06];
  const handR = [-0.29, -0.212, 0.79];
  limb(Gold, [-0.245, 0, 0.80], [-0.305, -0.045, 0.705], 0.075, 0.068, 8, 'cd_uarm_r', { smooth: true });
  icoAt(Steel, [0.056, 0.054, 0.056], [-0.305, -0.045, 0.705], null, 1, 'cd_elbow_r');
  limb(Steel, [-0.305, -0.045, 0.705], handR, 0.066, 0.058, 8, 'cd_vambrace_r', { smooth: true });
  icoAt(Leather, [0.05, 0.052, 0.05], handR, null, 1, 'cd_hand_r');
  limb(Leather, P, G, 0.022, 0.022, 6, 'cd_grip');
  icoAt(Gold, [0.036, 0.036, 0.04], P, null, 1, 'cd_pommel');
  beam(Gold, [G[0] - 0.086, G[1], G[2] - 0.008], [G[0] + 0.086, G[1], G[2] + 0.008], 0.046, 0.05, 0.01, 'cd_guard');
  icoAt(Gold, [0.03, 0.03, 0.03], [G[0] - 0.086, G[1], G[2] - 0.008], null, 1, 'cd_guardtip_l');
  icoAt(Gold, [0.03, 0.03, 0.03], [G[0] + 0.086, G[1], G[2] + 0.008], null, 1, 'cd_guardtip_r');
  const bladeDir = new Vector(T).sub(new Vector(G));
  const BMsw = frameMatrix(G, [bladeDir.x, bladeDir.y, bladeDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: -0.012, hw: 0.034, ht: 0.014 },
    { z: 0.025, hw: 0.057, ht: 0.017 },
    { z: 0.19, hw: 0.048, ht: 0.015 },
    { z: 0.232, hw: 0.004, ht: 0.004 },
  ], BMsw, 'cd_blade');
  diamondBlade(Gold, [
    { z: 0.03, hw: 0.006, ht: 0.021 },
    { z: 0.068, hw: 0.032, ht: 0.021 },
    { z: 0.108, hw: 0.006, ht: 0.021 },
  ], BMsw, 'cd_blade_diamond');

  // Left arm (+X) + round sun shield
  limb(Gold, [0.245, 0, 0.80], [0.30, -0.05, 0.72], 0.074, 0.068, 8, 'cd_uarm_l', { smooth: true });
  icoAt(Steel, [0.056, 0.054, 0.056], [0.30, -0.05, 0.72], null, 1, 'cd_elbow_l');
  limb(Steel, [0.30, -0.05, 0.72], [0.23, -0.19, 0.70], 0.066, 0.058, 8, 'cd_vambrace_l', { smooth: true });
  icoAt(Leather, [0.05, 0.052, 0.05], [0.228, -0.195, 0.70], null, 1, 'cd_hand_l');
  const SM = TRS([0.228, -0.215, 0.69], [-0.06, 0, -0.08], null);
  const shLocal = (mat, pts, thick, y, bevel, name) =>
    extrudePoly(mat, pts, thick, SM.matmul(TRS([0, y, 0], null, null)), bevel, name);
  const ngon = (r, n, off) => {
    const out = [];
    for (let i = 0; i < n; i++) {
      const a = (2 * Math.PI * i) / n + (off || 0);
      out.push([Math.cos(a) * r, Math.sin(a) * r]);
    }
    return out;
  };
  shLocal(Steel, ngon(0.176, 12, Math.PI / 12), 0.05, 0, 0, 'cd_sh_rim');
  shLocal(Navy, ngon(0.138, 12, Math.PI / 12), 0.026, -0.034, 0, 'cd_sh_field');
  // 8-point gold sun star
  for (let k = 0; k < 4; k++) {
    const ang = (k * Math.PI) / 4;
    const Ms = SM.matmul(TRS([0, -0.056, 0], [0, ang, 0], null));
    extrudePoly(Gold, [[-0.038, 0], [0, 0.108], [0.038, 0], [0, -0.108]], 0.02, Ms, 0, 'cd_sh_ray');
  }
  icoAt(Gold, [0.062, 0.036, 0.062], tf(SM, [0, -0.058, 0]), null, 1, 'cd_sh_boss');
  icoAt(Navy, [0.03, 0.022, 0.03], tf(SM, [0, -0.082, 0]), null, 1, 'cd_sh_bossgem');
  for (const rp of [[0, 0.158], [0, -0.158], [0.158, 0], [-0.158, 0]]) {
    icoAt(Gold, [0.018, 0.018, 0.018], tf(SM, [rp[0], -0.052, rp[1]]), null, 1, 'cd_sh_rivet');
  }

  // Head: face, dark indigo hair + topknot
  limb(Skin, [0, 0, 0.885], [0, -0.005, 0.92], 0.047, 0.045, 8, 'cd_neck', { smooth: true });
  icoAt(Skin, [0.102, 0.10, 0.108], [0, -0.012, 0.935], null, 2, 'cd_face', true);
  icoAt(Skin, [0.016, 0.02, 0.022], [0, -0.118, 0.93], null, 1, 'cd_nose');
  for (const sx of [-1, 1]) {
    icoAt(Hair, [0.017, 0.011, 0.021], [sx * 0.038, -0.10, 0.944], null, 1, 'cd_eye');
    boxAt(Hair, [0.044, 0.012, 0.013], [sx * 0.04, -0.103, 0.968], [0, -sx * 0.16, 0], 0, 'cd_brow');
  }
  icoAt(Hair, [0.116, 0.112, 0.095], [0, 0.03, 0.955], null, 2, 'cd_haircap', true);
  limb(Hair, [-0.065, -0.07, 1.004], [-0.088, -0.102, 0.984], 0.036, 0.010, 5, 'cd_bang_l');
  limb(Hair, [-0.01, -0.082, 1.008], [-0.024, -0.112, 0.988], 0.038, 0.010, 5, 'cd_bang_c');
  limb(Hair, [0.06, -0.07, 1.004], [0.088, -0.102, 0.984], 0.035, 0.010, 5, 'cd_bang_r');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.094, -0.01, 0.955], [sx * 0.098, -0.035, 0.885], 0.028, 0.012, 5, 'cd_sidelock');
  }
  // topknot
  ringLoft(Gold, [
    { z: 1.028, rx: 0.042, ry: 0.042, cy: 0.062 },
    { z: 1.05, rx: 0.04, ry: 0.04, cy: 0.062 },
  ], 8, false, 'cd_topknotband');
  icoAt(Hair, [0.04, 0.046, 0.032], [0.004, 0.07, 1.04], null, 1, 'cd_topknot');
  limb(Hair, [0.008, 0.095, 1.035], [0.028, 0.20, 0.985], 0.026, 0.008, 6, 'cd_topknot_tail', { smooth: true });
}

// ===========================================================================
// 5. faye — Grand Armory nimble archer: teal tunic, cream shawl/cape with
//    rose trim, gold headband, afro puffs + feathers, ornate bow + quiver.
// ===========================================================================

function buildFaye() {
  const Teal = makeMat('FayeTeal', '#2f8a88', 0.72, 0.0);
  const Cream = makeMat('FayeCream', '#ecdcbb', 0.75, 0.0);
  const Rose = makeMat('FayeRose', '#cc6f62', 0.66, 0.0);
  const Gold = makeMat('FayeGold', '#d9a742', 0.30, 0.78);
  const Skin = makeMat('FayeSkin', '#a96b45', 0.64, 0.0);
  const Hair = makeMat('FayeHair', '#261b1a', 0.70, 0.0);
  const Wood = makeMat('FayeWood', '#8a5b36', 0.70, 0.0);

  // Ankle boots, cuffs, legs
  for (const sx of [-1, 1]) {
    boxAt(Teal, [0.115, 0.20, 0.085], [sx * 0.09, -0.035, 0.0425], [0, 0, sx * 0.07], 0.024, 'fy_boot');
    boxAt(Gold, [0.12, 0.05, 0.036], [sx * 0.09, -0.125, 0.045], [0, 0, sx * 0.07], 0.008, 'fy_toetrim');
    ringLoft(Cream, [
      { z: 0.085, rx: 0.072, ry: 0.078, cx: sx * 0.09 },
      { z: 0.125, rx: 0.068, ry: 0.074, cx: sx * 0.09 },
    ], 8, false, 'fy_cuff');
    limb(Teal, [sx * 0.088, 0.0, 0.125], [sx * 0.092, 0.0, 0.36], 0.06, 0.072, 7, 'fy_leg', { smooth: true });
    boxAt(Gold, [0.075, 0.03, 0.03], [sx * 0.09, -0.062, 0.255], null, 0.006, 'fy_legband');
  }

  // Teal tunic, rose hem, rose sash, belt
  ringLoft(Teal, [
    { z: 0.375, rx: 0.18, ry: 0.13 },
    { z: 0.45, rx: 0.165, ry: 0.12 },
    { z: 0.55, rx: 0.148, ry: 0.108 },
  ], 10, false, 'fy_tunic');
  ringLoft(Rose, [
    { z: 0.362, rx: 0.185, ry: 0.134 },
    { z: 0.402, rx: 0.182, ry: 0.132 },
  ], 10, false, 'fy_hem');
  boxAt(Rose, [0.085, 0.03, 0.24], [0.085, -0.118, 0.40], [-0.08, 0, 0.10], 0.008, 'fy_sash');
  boxAt(Gold, [0.092, 0.034, 0.032], [0.093, -0.13, 0.282], [-0.08, 0, 0.10], 0.006, 'fy_sashtrim');
  ringLoft(Gold, [
    { z: 0.55, rx: 0.154, ry: 0.114 },
    { z: 0.59, rx: 0.159, ry: 0.118 },
  ], 10, false, 'fy_belt');
  icoAt(Teal, [0.042, 0.024, 0.042], [0, -0.126, 0.57], null, 1, 'fy_beltgem');
  icoAt(Cream, [0.026, 0.018, 0.026], [0, -0.141, 0.57], null, 1, 'fy_beltpearl');

  // Bodice, gold torc, pendant
  ringLoft(Teal, [
    { z: 0.565, rx: 0.148, ry: 0.108 },
    { z: 0.65, rx: 0.165, ry: 0.118 },
    { z: 0.74, rx: 0.178, ry: 0.124 },
    { z: 0.81, rx: 0.145, ry: 0.108 },
    { z: 0.838, rx: 0.09, ry: 0.08 },
  ], 10, false, 'fy_bodice');
  ringLoft(Gold, [
    { z: 0.795, rx: 0.172, ry: 0.132 },
    { z: 0.825, rx: 0.148, ry: 0.116 },
    { z: 0.85, rx: 0.10, ry: 0.09 },
  ], 10, false, 'fy_torc');
  icoAt(Cream, [0.04, 0.022, 0.04], [0, -0.14, 0.752], null, 1, 'fy_medal');
  icoAt(Gold, [0.024, 0.018, 0.024], [0, -0.158, 0.752], null, 1, 'fy_medalgem');

  // Cream shawl/capelet with rose trim, cream back cape with rose hem
  ringLoft(Rose, [
    { z: 0.742, rx: 0.209, ry: 0.153 },
    { z: 0.765, rx: 0.203, ry: 0.149 },
  ], 10, false, 'fy_shawltrim');
  ringLoft(Cream, [
    { z: 0.755, rx: 0.20, ry: 0.147 },
    { z: 0.80, rx: 0.19, ry: 0.14 },
    { z: 0.84, rx: 0.15, ry: 0.118 },
    { z: 0.865, rx: 0.092, ry: 0.082 },
  ], 10, false, 'fy_shawl');
  ribbon(Cream, [
    [0.0, 0.10, 0.815],
    [0.015, 0.17, 0.67],
    [0.04, 0.23, 0.49],
    [0.06, 0.26, 0.33],
  ], [0.155, 0.185, 0.195, 0.175], 0.011, [1, 0, 0], 'fy_cape');
  boxAt(Rose, [0.345, 0.036, 0.035], [0.06, 0.257, 0.333], [-0.22, 0, 0], 0.008, 'fy_capehem');

  // Right arm (-X) + ornate teal/gold bow
  const srSh = [-0.185, 0, 0.795], srEl = [-0.272, -0.035, 0.705], srHand = [-0.312, -0.16, 0.62];
  limb(Teal, srSh, srEl, 0.058, 0.05, 8, 'fy_uarm_r', { smooth: true });
  icoAt(Cream, [0.052, 0.05, 0.052], srEl, null, 1, 'fy_sleeve_r');
  limb(Cream, srEl, lerp3(srEl, srHand, 0.8), 0.05, 0.062, 8, 'fy_farm_r', { smooth: true });
  limb(Gold, lerp3(srEl, srHand, 0.62), lerp3(srEl, srHand, 0.72), 0.06, 0.06, 8, 'fy_bangle_r');
  icoAt(Skin, [0.043, 0.046, 0.043], srHand, null, 1, 'fy_hand_r');
  const bowPts = [
    [-0.225, -0.16, 0.285],
    [-0.265, -0.165, 0.335],
    [-0.30, -0.165, 0.45],
    [-0.315, -0.16, 0.62],
    [-0.30, -0.165, 0.79],
    [-0.265, -0.165, 0.875],
    [-0.225, -0.16, 0.925],
  ];
  tubePolyline(Teal, bowPts, [0.011, 0.018, 0.025, 0.03, 0.025, 0.018, 0.011], 5, [0, 1, 0], 'fy_bow', true);
  limb(Gold, [-0.225, -0.16, 0.925], [-0.212, -0.16, 0.955], 0.018, 0.004, 5, 'fy_bowtip_t');
  limb(Gold, [-0.225, -0.16, 0.285], [-0.212, -0.16, 0.255], 0.018, 0.004, 5, 'fy_bowtip_b');
  limb(Gold, [-0.315, -0.16, 0.555], [-0.315, -0.16, 0.59], 0.034, 0.034, 6, 'fy_bowgrip_b');
  limb(Gold, [-0.315, -0.16, 0.655], [-0.315, -0.16, 0.69], 0.034, 0.034, 6, 'fy_bowgrip_t');
  beam(Cream, [-0.225, -0.16, 0.925], [-0.225, -0.16, 0.285], 0.006, 0.006, 0, 'fy_bowstring');
  icoAt(Gold, [0.028, 0.022, 0.038], [-0.30, -0.168, 0.45], null, 1, 'fy_bowstud_b');
  icoAt(Gold, [0.028, 0.022, 0.038], [-0.30, -0.168, 0.79], null, 1, 'fy_bowstud_t');
  limb(Rose, [-0.268, -0.176, 0.862], [-0.243, -0.188, 0.768], 0.018, 0.007, 5, 'fy_bowtassel');

  // Left arm (+X) hand on hip
  const slSh = [0.185, 0, 0.795], slEl = [0.285, -0.025, 0.69], slHand = [0.185, -0.098, 0.585];
  limb(Teal, slSh, slEl, 0.058, 0.05, 8, 'fy_uarm_l', { smooth: true });
  icoAt(Cream, [0.052, 0.05, 0.052], slEl, null, 1, 'fy_sleeve_l');
  limb(Cream, slEl, lerp3(slEl, slHand, 0.8), 0.05, 0.06, 8, 'fy_farm_l', { smooth: true });
  limb(Gold, lerp3(slEl, slHand, 0.62), lerp3(slEl, slHand, 0.72), 0.058, 0.058, 8, 'fy_bangle_l');
  icoAt(Skin, [0.043, 0.045, 0.043], [0.182, -0.10, 0.58], null, 1, 'fy_hand_l');

  // Head: warm deep skin, afro puffs, baby hairs, gold headband, feathers, earrings
  limb(Skin, [0, 0, 0.84], [0, -0.01, 0.87], 0.044, 0.042, 8, 'fy_neck', { smooth: true });
  icoAt(Skin, [0.10, 0.098, 0.106], [0, -0.018, 0.905], null, 2, 'fy_face', true);
  icoAt(Skin, [0.015, 0.018, 0.02], [0, -0.122, 0.902], null, 1, 'fy_nose');
  for (const sx of [-1, 1]) {
    icoAt(Cream, [0.025, 0.010, 0.017], [sx * 0.038, -0.108, 0.914], null, 1, 'fy_eyewhite');
    icoAt(Hair, [0.012, 0.010, 0.014], [sx * 0.038, -0.112, 0.914], null, 1, 'fy_eye');
    boxAt(Hair, [0.046, 0.012, 0.013], [sx * 0.04, -0.108, 0.941], [0, -sx * 0.12, 0], 0, 'fy_brow');
    icoAt(Gold, [0.022, 0.016, 0.03], [sx * 0.102, -0.02, 0.875], null, 1, 'fy_earring');
  }
  icoAt(Hair, [0.118, 0.112, 0.098], [0, 0.025, 0.94], null, 2, 'fy_haircap', true);
  icoAt(Hair, [0.075, 0.072, 0.074], [-0.112, 0.02, 0.985], null, 2, 'fy_puff_l', true);
  icoAt(Hair, [0.075, 0.072, 0.074], [0.112, 0.02, 0.985], null, 2, 'fy_puff_r', true);
  for (const fx of [-0.06, 0.0, 0.06]) {
    icoAt(Hair, [0.028, 0.024, 0.026], [fx, -0.092, 0.958], null, 1, 'fy_fringe');
  }
  // gold headband + diamond stud
  ringLoft(Gold, [
    { z: 0.948, rx: 0.108, ry: 0.112, cy: 0.005 },
    { z: 0.97, rx: 0.106, ry: 0.11, cy: 0.005 },
  ], 10, false, 'fy_headband');
  boxAt(Gold, [0.036, 0.022, 0.036], [0, -0.112, 0.959], [0, Math.PI / 4, 0], 0.004, 'fy_bandstud');
  // feathers
  limb(Teal, [0.085, -0.06, 0.965], [0.118, -0.018, 1.062], 0.026, 0.005, 5, 'fy_feather_teal');
  limb(Gold, [0.088, -0.058, 0.962], [0.118, -0.016, 1.045], 0.008, 0.004, 4, 'fy_feather_quill');
  limb(Rose, [0.07, -0.072, 0.965], [0.052, -0.038, 1.04], 0.018, 0.004, 5, 'fy_feather_rose');

  // Back quiver with teal/rose/cream-fletched arrows
  const qBot = [0.11, 0.19, 0.47];
  const qTop = [0.19, 0.215, 0.80];
  limb(Wood, qBot, qTop, 0.05, 0.058, 8, 'fy_quiver', { smooth: true });
  limb(Gold, lerp3(qTop, qBot, 0.02), lerp3(qTop, qBot, 0.12), 0.063, 0.064, 8, 'fy_quiverrim');
  limb(Rose, lerp3(qTop, qBot, 0.38), lerp3(qTop, qBot, 0.5), 0.059, 0.061, 8, 'fy_quiverband');
  const qd = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const fCols = [Teal, Rose, Cream];
  const qOffs = [[-0.024, -0.006], [0.022, 0.01], [0.0, -0.028]];
  for (let i = 0; i < 3; i++) {
    const off = qOffs[i];
    const s = [qTop[0] + off[0] - qd.x * 0.03, qTop[1] + off[1] - qd.y * 0.03, qTop[2] - qd.z * 0.03];
    const e = [qTop[0] + off[0] + qd.x * 0.15, qTop[1] + off[1] + qd.y * 0.15, qTop[2] + qd.z * 0.15];
    const f = [qTop[0] + off[0] + qd.x * 0.09, qTop[1] + off[1] + qd.y * 0.09, qTop[2] + qd.z * 0.09];
    limb(Wood, s, e, 0.007, 0.007, 4, 'fy_qarrow');
    limb(fCols[i], f, e, 0.018, 0.021, 4, 'fy_qfletch');
    icoAt(Gold, [0.011, 0.011, 0.014], e, null, 1, 'fy_qnock');
  }
}

// ---------------------------------------------------------------------------
// QA stage, validation, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 28;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 540;
  scene.render.resolution_y = 540;
  scene.render.resolution_percentage = 100;
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.018, 0.026, 0.042, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.001] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);
  buildMats = []; // ground material persists across minis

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 185, [1.0, 0.86, 0.70], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.55], 55, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.60], 155, [0.72, 0.84, 1.0], 1.6);
}

function finalizeStats(name, cfg, softErrors) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const fail = (msg) => {
    if (softErrors) softErrors.push(msg);
    else throw new Error(msg);
  };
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
  const height = mx[2] - mn[2];
  if (tris > 2800) fail(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) fail(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) fail(`${name}: feet not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < cfg.hmin || mx[2] > cfg.hmax) {
    fail(`${name}: height out of range [${cfg.hmin}, ${cfg.hmax}] (maxZ=${mx[2].toFixed(4)})`);
  }
  const lim = 0.42 + 1e-4;
  if (Math.abs(mn[0]) > lim || Math.abs(mx[0]) > lim || Math.abs(mn[1]) > lim || Math.abs(mx[1]) > lim) {
    fail(`${name}: footprint out of bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  return {
    ob, tris, verts: mesh.vertices.length, materials: matList, height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
  };
}

async function exportMini(name, cfg) {
  const st = finalizeStats(name, cfg);
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [st.ob.name],
    apply_modifiers: true,
  });
  return {
    ...st,
    export: {
      path: exp.path,
      bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
      glb_meshes: exp.gltf ? exp.gltf.meshes : null,
    },
  };
}

async function renderSheet(key, zmax) {
  const tz = 0.50 * zmax + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.38, -2.0, 1.02 + 0.36 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Front', location: [0, -2.6, 0.55 + 0.32 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Rear', location: [-1.3, 2.32, 0.95 + 0.32 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Tactical Top', location: [0.85, -1.45, 2.25 + 0.25 * zmax], target: [0, 0, 0.45 * zmax], lens: 56 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_mini_${key}.png`,
    preset: 'scene',
    tile_width: 540,
    tile_height: 540,
    cols: 2,
    title: `mini_${key} - 4-Angle Cycles QA`,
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
  { key: 'archer_1', name: 'mini_archer_1', fn: buildArcher1, hmin: 0.92, hmax: 1.08 },
  { key: 'knight_boss', name: 'mini_knight_boss', fn: buildKnightBoss, hmin: 1.10, hmax: 1.22 },
  { key: 'wren', name: 'mini_wren', fn: buildWren, hmin: 0.92, hmax: 1.08 },
  { key: 'cedric', name: 'mini_cedric', fn: buildCedric, hmin: 0.92, hmax: 1.08 },
  { key: 'faye', name: 'mini_faye', fn: buildFaye, hmin: 0.92, hmax: 1.08 },
];

await buildStage();

// Pass 1: build + validate every mini before spending any render time.
const preflight = [];
const preflightErrors = [];
for (const b of BUILDERS) {
  parts = [];
  try { b.fn(); } catch (e) { preflightErrors.push(`${b.name}: build error ${e}`); cleanupMini(); continue; }
  const st = finalizeStats(b.name, b, preflightErrors);
  preflight.push({
    key: b.key, name: b.name, tris: st.tris, verts: st.verts,
    materials: st.materials, height: st.height, bounds: st.bounds,
  });
  D.objects.remove(st.ob, { do_unlink: true });
  cleanupMini();
}
if (preflightErrors.length) {
  throw new Error(`PREFLIGHT FAILED :: ${preflightErrors.join(' | ')} :: stats=${JSON.stringify(preflight)}`);
}

// Pass 2: rebuild, export, and render QA sheets.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await exportMini(b.name, b);
  let sheet = { skipped: true };
  try {
    sheet = await renderSheet(b.key, stats.bounds.max[2]);
  } catch (e) {
    sheet = { error: String(e) };
  }
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return { preflight, minis: results };
