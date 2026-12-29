// Baku Psychoscript (iterate wave 2, group char11): rebuilds two character
// miniatures with richer, more specific detail while keeping the hard contract:
// single joined multi-material GLB each, <= 2800 tris, <= 7 materials,
// footprint within +-0.42, facing Blender -Y, grounded at Z = 0.
//
//   aldric  (Ser Aldric, mounted paladin, height band 1.10..1.22)
//   krex    (Krex, lizardman vanguard, height band 0.92..1.08)
//
// Run (under the machine-wide slot wrapper):
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-iter-char11 \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/iterate_char11.js
//
// Optional geometry-only pass (no export / no render): append --params '{"dry":true}'
// Optional subset: --params '{"only":["aldric"]}'
//
// Outputs (owned):
//   assets/models/units/mini_aldric.glb
//   assets/models/units/mini_krex.glb
//   /tmp/baku_qa/iterate_aldric.png  (4-angle QA sheet)
//   /tmp/baku_qa/iterate_krex.png    (4-angle QA sheet)

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const P = (typeof params !== 'undefined' && params) ? params : {};
const DRY = !!P.dry;
const ONLY = Array.isArray(P.only) ? P.only : null;

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let curMats = [];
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
  curMats.push(m);
  return m;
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
  for (let i = 0; i < curMats.length; i++) {
    try { D.materials.remove(curMats[i]); } catch (e) {}
  }
  curMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Geometry helpers: every part is baked into world space with an identity
// object transform so joining into the root mesh stays clean.
// ---------------------------------------------------------------------------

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

// Deformed unit cube stretched to `size`, rotated and positioned.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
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

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([size[0], size[1], size[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function coneAt(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot || [0, 0, 0], null));
  ob.data.update();
  return register(ob, mat, name);
}

// Limb / cylinder from p1 (radius r1) to p2 (radius r2).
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

// Strut from p1 to p2: length along axis, thickness `d` (local Y), width `w` (local Z).
function strut(mat, p1, p2, w, d, bevel, name, upHint) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const ex = axis.div(len);
  let hint = Vector(upHint || [0, 0, 1]);
  if (Math.abs(ex.dot(hint)) > 0.95) hint = Vector([0, 1, 0]);
  let ez = hint.sub(ex.mul(hint.dot(ex)));
  if (ez.length < 1e-4) { hint = new Vector([1, 0, 0]); ez = hint.sub(ex.mul(hint.dot(ex))); }
  ez = ez.div(ez.length);
  const ey = ez.cross(ex);
  ey.normalize();
  const mid = a.add(b).div(2);
  const M = Matrix([
    [ex.x * len, ey.x * d, ez.x * w, mid.x],
    [ex.y * len, ey.y * d, ez.y * w, mid.y],
    [ex.z * len, ey.z * d, ez.z * w, mid.z],
    [0, 0, 0, 1],
  ]);
  return boxWithM(mat, [1, 1, 1], M, bevel, name);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot || [0, 0, 0], radii));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

function icoWithM(mat, radii, M, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// rings: [{z, rx, ry, cx?, cy?, twist?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M, caps) {
  const useCaps = caps !== false;
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    const tw = r.twist || 0;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides + tw;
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

function ringLoft(mat, rings, sides, smooth, name, cx, cy) {
  const rr = rings.map((r) => ({
    z: r.z, rx: r.rx, ry: r.ry ?? r.rx,
    cx: (r.cx ?? 0) + (cx || 0), cy: (r.cy ?? 0) + (cy || 0), twist: r.twist,
  }));
  return ringLoftWithM(mat, rr, sides, smooth, name, null, true);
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

// Sagittal fin: polygon in world YZ plane at world X = x, extruded along X.
function finYZ(mat, x, ptsYZ, thickness, bevel, name) {
  return extrudePoly(mat, ptsYZ, thickness, TRS([x, 0, 0], [0, 0, Math.PI / 2], null), bevel || 0, name);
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

// Tube along a polyline with triangulated fan caps. radii: number or array.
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
  const c0 = verts.length;
  verts.push(pts[0].slice());
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([ringIdx[0] + s2, ringIdx[0] + s, c0]);
  }
  const cN = verts.length;
  verts.push(pts[n - 1].slice());
  const AN = ringIdx[n - 1];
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
    let w = new Vector(widthDirs);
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

// Sun / star polygon in local XZ plane (n rays, alternating outer/inner radius).
function starPts(rOut, rIn, nRays, rot) {
  const pts = [];
  const n = nRays || 4;
  for (let k = 0; k < n * 2; k++) {
    const a = (rot || 0) + (k * Math.PI) / n;
    const r = (k % 2 === 0) ? rOut : rIn;
    pts.push([Math.cos(a) * r, Math.sin(a) * r]);
  }
  return pts;
}

// Gold sun emblem as a single extruded 4-ray star (cheap, crisp heraldry).
function sunStar(mat, rOut, rIn, thickness, M, name, rot) {
  return extrudePoly(mat, starPts(rOut, rIn, 4, rot || 0), thickness, M, 0, name);
}

// ---------------------------------------------------------------------------
// 1. ALDRIC — Ser Aldric, mounted paladin on an armored white/silver destrier.
//    Ornate gilded chamfron + noseband + brow sun, silver peytral with gold
//    ridge/sun, crinet lames, blue/gold caparison with sun-star emblems and
//    tassels, saddle/blanket/cantle/pommel/stirrups, bridle + reins, braided
//    silver tail. Rider in layered gilded plate with sun tabard, winged helm
//    with gold circlet, brow gem and sweeping blue plume, sun-cross kite
//    shield, ornate lance with vamplate, cross-guard, leaf blade, pennon.
// ---------------------------------------------------------------------------

function buildAldric() {
  const Silver = makeMat('AldricSilver', '#cdd3dc', 0.26, 0.88);
  const Gold = makeMat('AldricGold', '#e3b448', 0.30, 0.82);
  const Blue = makeMat('AldricBlue', '#2749a0', 0.62, 0.0);
  const White = makeMat('AldricWhite', '#efeae0', 0.55, 0.0);
  const Skin = makeMat('AldricSkin', '#eec0a0', 0.60, 0.0);
  const Hair = makeMat('AldricHair', '#e0bd63', 0.55, 0.0);
  const Dark = makeMat('AldricDark', '#4a3828', 0.72, 0.05);

  // ======================= MOUNT =======================
  // ---- destrier body (arched neck, lowered noble head) ----
  shape(White, [0.295, 0.40, 0.30], [0, 0.03, 0.605], null, null, 0.05, 'al_barrel');             // 44
  shape(White, [0.26, 0.21, 0.265], [0, 0.215, 0.61], null, dTaperTop(0.92, 0.9), 0.045, 'al_rump'); // 44
  strut(White, [0, -0.18, 0.675], [0, -0.285, 0.895], 0.19, 0.155, 0.035, 'al_neck', [0, 1, 0]);     // 44
  strut(White, [0, -0.29, 0.892], [0, -0.36, 0.772], 0.13, 0.12, 0.026, 'al_head', [0, 0, 1]);      // 44
  box(Dark, [0.088, 0.07, 0.066], [0, -0.36, 0.762], [0.85, 0, 0], 0, 'al_muzzle');                  // 12
  for (const sx of [-1, 1]) {
    coneAt(White, 4, 0.03, 0.004, 0.08, [sx * 0.05, -0.258, 0.922], [-0.25, 0, sx * 0.22], 'al_ear'); // 16 x2
    box(Dark, [0.018, 0.028, 0.028], [sx * 0.065, -0.33, 0.858], null, 0, 'al_eye');                  // 12 x2
  }

  // ---- ornate gilded chamfron + bridle + reins ----
  icoAt(Silver, [0.064, 0.095, 0.056], [0, -0.312, 0.899], [0.72, 0, 0], 1, 'al_chamfron');           // 20
  icoAt(Gold, [0.034, 0.026, 0.034], [0, -0.344, 0.914], [0.72, 0, 0], 1, 'al_brow_sun');             // 20
  box(Gold, [0.128, 0.036, 0.10], [0, -0.357, 0.802], [0.9, 0, 0], 0, 'al_noseband');                 // 12
  for (const sx of [-1, 1]) {
    box(Gold, [0.024, 0.085, 0.044], [sx * 0.063, -0.322, 0.792], [0.85, 0, 0], 0, 'al_cheek_plate');  // 12 x2
    strut(Dark, [sx * 0.062, -0.332, 0.84], [sx * 0.054, -0.388, 0.756], 0.02, 0.02, 0, 'al_cheek_strap'); // 12 x2
  }
  box(Blue, [0.048, 0.072, 0.044], [0, -0.292, 0.945], [1.15, 0, 0], 0, 'al_forelock');               // 12
  box(Dark, [0.098, 0.026, 0.026], [0, -0.384, 0.779], [0.85, 0, 0], 0, 'al_bridle_nose');            // 12
  for (const sx of [-1, 1]) {
    tubePolyline(Dark, [
      [sx * 0.058, -0.388, 0.754], [sx * 0.094, -0.25, 0.796], [sx * 0.04, -0.085, 0.862],
    ], 0.011, 4, [0, 0, 1], 'al_rein', false);                                                         // 24 x2
  }

  // ---- gilded crinet lames down the crest of the neck ----
  box(Gold, [0.20, 0.055, 0.04], [0, -0.108, 0.757], [0.444, 0, 0], 0, 'al_crinet1');                 // 12
  box(Silver, [0.18, 0.055, 0.042], [0, -0.128, 0.798], [0.444, 0, 0], 0, 'al_crinet2');              // 12
  box(Gold, [0.16, 0.052, 0.04], [0, -0.148, 0.838], [0.444, 0, 0], 0, 'al_crinet3');                 // 12

  // ---- silver peytral with gold ridge, hem and raised sun star ----
  shape(Silver, [0.245, 0.06, 0.225], [0, -0.252, 0.60], [0.06, 0, 0], dTaperBot(0.78, 1), 0.02, 'al_peytral'); // 44
  box(Gold, [0.205, 0.05, 0.03], [0, -0.262, 0.497], [0.06, 0, 0], 0, 'al_peytral_hem');             // 12
  box(Gold, [0.032, 0.034, 0.225], [0, -0.288, 0.60], [0.06, 0, 0], 0, 'al_peytral_ridge');          // 12
  sunStar(Gold, 0.09, 0.03, 0.022, TRS([0, -0.294, 0.632], [0.06, 0, 0], null), 'al_peytral_sun');   // 28

  // ---- blue chest cloth under the peytral, gold trim, three tassels ----
  shape(Blue, [0.232, 0.03, 0.115], [0, -0.243, 0.452], null, dTaperBot(0.9, 1), 0, 'al_chest_cloth'); // 12
  box(Gold, [0.218, 0.032, 0.024], [0, -0.245, 0.402], null, 0, 'al_chest_trim');                     // 12
  for (const tx of [-0.085, 0, 0.085]) {
    coneAt(Gold, 3, 0.006, 0.022, 0.06, [tx, -0.246, 0.368], null, 'al_chest_tassel');                // 12 x3
  }

  // ---- blue & gold caparison flanks: sun-star emblems, bands, tassels ----
  for (const sx of [-1, 1]) {
    shape(Blue, [0.03, 0.35, 0.31], [sx * 0.157, 0.03, 0.60], null, (c) => {
      if (c.z < 0) c.y *= 0.90;
    }, 0, 'al_flank_cloth');                                                                          // 12
    box(Gold, [0.036, 0.325, 0.032], [sx * 0.158, 0.03, 0.458], null, 0, 'al_flank_hem');             // 12
    box(Gold, [0.036, 0.028, 0.285], [sx * 0.158, -0.128, 0.605], null, 0, 'al_flank_band_f');        // 12
    sunStar(Gold, 0.105, 0.034, 0.022, TRS([sx * 0.176, 0.03, 0.615], [0, 0, Math.PI / 2], null), 'al_flank_sun'); // 28
    for (const ty of [-0.055, 0.115]) {
      coneAt(Gold, 3, 0.006, 0.022, 0.062, [sx * 0.158, ty, 0.414], null, 'al_flank_tassel');         // 12 x2
    }
  }

  // ---- blue rump cloth with gold hem and sun star ----
  shape(Blue, [0.265, 0.032, 0.19], [0, 0.335, 0.625], null, dTaperBot(0.88, 1), 0, 'al_rump_cloth'); // 12
  box(Gold, [0.25, 0.034, 0.028], [0, 0.337, 0.542], null, 0, 'al_rump_hem');                         // 12
  sunStar(Gold, 0.08, 0.028, 0.022, TRS([0, 0.353, 0.638], null, null), 'al_rump_sun');              // 28

  // ---- saddle: blue blanket, leather saddle, gold cantle/pommel, stirrups ----
  box(Blue, [0.295, 0.31, 0.04], [0, 0.03, 0.775], null, 0, 'al_blanket');                            // 12
  box(Dark, [0.235, 0.235, 0.07], [0, 0.03, 0.805], null, 0, 'al_saddle');                            // 12
  box(Gold, [0.125, 0.05, 0.085], [0, 0.145, 0.855], [-0.3, 0, 0], 0, 'al_cantle');                   // 12
  box(Gold, [0.10, 0.05, 0.075], [0, -0.075, 0.852], [0.25, 0, 0], 0, 'al_pommel');                   // 12
  for (const sx of [-1, 1]) {
    box(Dark, [0.022, 0.04, 0.155], [sx * 0.178, 0.02, 0.70], null, 0, 'al_girth_strap');            // 12 x2
  }

  // ---- braided silver tail with gold band ----
  tubePolyline(Silver, [
    [0, 0.285, 0.745], [-0.035, 0.342, 0.668], [-0.092, 0.36, 0.582], [-0.158, 0.335, 0.495], [-0.195, 0.292, 0.43],
  ], [0.044, 0.055, 0.048, 0.034, 0.013], 6, [1, 0, 0], 'al_tail', true);                            // 60

  // ---- legs & hooves (front-left raised in a proud pawing pose) ----
  // front right (-X) planted
  limb(White, [-0.105, -0.14, 0.575], [-0.105, -0.178, 0.39], 0.064, 0.052, 6, 'al_fleg_r_up', { smooth: true }); // 24
  icoAt(White, [0.062, 0.062, 0.056], [-0.105, -0.18, 0.372], null, 1, 'al_fknee_r');                 // 20
  icoAt(Gold, [0.036, 0.03, 0.036], [-0.105, -0.236, 0.376], null, 1, 'al_fknee_boss_r');            // 20
  strut(White, [-0.105, -0.178, 0.36], [-0.105, -0.168, 0.10], 0.085, 0.072, 0, 'al_fleg_r_lo');      // 12
  box(Silver, [0.104, 0.092, 0.075], [-0.105, -0.165, 0.108], null, 0, 'al_ffetlock_r');              // 12
  shape(Dark, [0.118, 0.132, 0.10], [-0.105, -0.178, 0.05], null, null, 0, 'al_fhoof_r');             // 12
  // front left (+X) raised
  limb(White, [0.105, -0.14, 0.575], [0.118, -0.22, 0.425], 0.064, 0.05, 6, 'al_fleg_l_up', { smooth: true }); // 24
  icoAt(White, [0.06, 0.06, 0.055], [0.118, -0.224, 0.408], null, 1, 'al_fknee_l');                   // 20
  icoAt(Gold, [0.035, 0.029, 0.035], [0.118, -0.278, 0.412], null, 1, 'al_fknee_boss_l');             // 20
  strut(White, [0.12, -0.235, 0.392], [0.12, -0.292, 0.248], 0.082, 0.07, 0, 'al_fleg_l_lo');         // 12
  box(Silver, [0.10, 0.088, 0.072], [0.12, -0.292, 0.252], [0.5, 0, 0], 0, 'al_ffetlock_l');          // 12
  shape(Dark, [0.112, 0.125, 0.095], [0.12, -0.308, 0.214], [0.55, 0, 0], null, 0, 'al_fhoof_l');     // 12
  // hind legs
  for (const sx of [-1, 1]) {
    limb(White, [sx * 0.105, 0.205, 0.57], [sx * 0.112, 0.245, 0.385], 0.075, 0.056, 6, 'al_hleg_up', { smooth: true }); // 24
    icoAt(White, [0.064, 0.064, 0.057], [sx * 0.112, 0.245, 0.368], null, 1, 'al_hknee');             // 20
    strut(White, [sx * 0.112, 0.238, 0.355], [sx * 0.112, 0.228, 0.095], 0.084, 0.072, 0, 'al_hleg_lo'); // 12
    shape(Dark, [0.116, 0.13, 0.098], [sx * 0.112, 0.218, 0.049], null, null, 0, 'al_hhoof');         // 12
  }

  // ======================= RIDER =======================
  // ---- pelvis, legs, gold knees, boots ----
  box(Silver, [0.21, 0.17, 0.125], [0, 0.03, 0.868], null, 0, 'al_pelvis');                           // 12
  for (const sx of [-1, 1]) {
    strut(Silver, [sx * 0.10, 0.03, 0.875], [sx * 0.195, -0.03, 0.795], 0.10, 0.105, 0, 'al_thigh'); // 12 x2
    icoAt(Gold, [0.05, 0.05, 0.046], [sx * 0.198, -0.036, 0.79], null, 1, 'al_knee');                 // 20 x2
    strut(Silver, [sx * 0.198, -0.036, 0.78], [sx * 0.212, -0.005, 0.63], 0.082, 0.088, 0, 'al_shin'); // 12 x2
    box(Dark, [0.084, 0.145, 0.08], [sx * 0.212, -0.03, 0.593], null, 0, 'al_boot');                  // 12 x2
  }

  // ---- sculpted cuirass, gold belt + diamond buckle, gorget ----
  ringLoft(Silver, [
    { z: 0.90, rx: 0.185, ry: 0.148, cy: 0.025 },
    { z: 0.955, rx: 0.225, ry: 0.17, cy: 0.018 },
    { z: 1.02, rx: 0.238, ry: 0.175, cy: 0.01 },
    { z: 1.075, rx: 0.21, ry: 0.155, cy: 0.006 },
    { z: 1.105, rx: 0.12, ry: 0.10, cy: 0.006 },
  ], 8, false, 'al_cuirass');                                                                          // 80
  ringLoft(Gold, [
    { z: 0.892, rx: 0.195, ry: 0.155, cy: 0.022 },
    { z: 0.93, rx: 0.205, ry: 0.163, cy: 0.02 },
  ], 8, false, 'al_belt');                                                                            // 32
  box(Gold, [0.065, 0.028, 0.065], [0, -0.152, 0.912], [0, 0.785, 0], 0, 'al_buckle');                // 12
  ringLoft(Gold, [
    { z: 1.095, rx: 0.118, ry: 0.102, cy: 0.008 },
    { z: 1.128, rx: 0.10, ry: 0.09, cy: 0.004 },
  ], 6, false, 'al_gorget');                                                                          // 24

  // ---- white sun tabard with blue stripes, gold hem and raised sun star ----
  shape(White, [0.128, 0.03, 0.245], [0, -0.172, 0.94], [0.05, 0, 0], dTaperBot(1.12, 1), 0, 'al_tabard'); // 12
  for (const sx of [-1, 1]) {
    box(Blue, [0.026, 0.024, 0.228], [sx * 0.052, -0.186, 0.94], [0.05, 0, 0], 0, 'al_tabard_stripe'); // 12 x2
  }
  box(Gold, [0.138, 0.026, 0.028], [0, -0.192, 0.828], [0.05, 0, 0], 0, 'al_tabard_hem');              // 12
  sunStar(Gold, 0.058, 0.021, 0.02, TRS([0, -0.202, 1.0], [0.05, 0, 0], null), 'al_tabard_sun');      // 28

  // ---- layered gilded pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Silver, [0.10, 0.12, 0.07], [sx * 0.225, 0.015, 1.068], null, 1, 'al_pauldron_cap');        // 20 x2
    box(Silver, [0.14, 0.185, 0.11], [sx * 0.205, 0.015, 1.05], [0, sx * 0.2, 0], 0, 'al_pauldron');  // 12 x2
    box(Gold, [0.148, 0.193, 0.026], [sx * 0.219, 0.015, 1.0], [0, sx * 0.2, 0], 0, 'al_pauldron_trim'); // 12 x2
    box(Silver, [0.10, 0.165, 0.065], [sx * 0.262, 0.015, 0.985], [0, sx * 0.5, 0], 0, 'al_pauldron_lame'); // 12 x2
    box(Gold, [0.108, 0.173, 0.024], [sx * 0.283, 0.015, 0.95], [0, sx * 0.5, 0], 0, 'al_pauldron_hem'); // 12 x2
    box(Gold, [0.03, 0.03, 0.03], [sx * 0.208, -0.078, 1.086], [0.785, 0, 0.4], 0, 'al_pauldron_rosette'); // 12 x2
  }

  // ---- arms: right raised to the lance, left to the shield ----
  strut(Silver, [-0.20, 0.02, 1.03], [-0.25, -0.052, 0.95], 0.082, 0.086, 0, 'al_uarm_r');            // 12
  icoAt(Gold, [0.044, 0.044, 0.044], [-0.252, -0.055, 0.947], null, 1, 'al_elbow_r');                 // 20
  strut(Silver, [-0.252, -0.055, 0.945], [-0.285, -0.125, 1.0], 0.075, 0.08, 0, 'al_farm_r');         // 12
  box(Silver, [0.078, 0.085, 0.08], [-0.29, -0.135, 1.005], [0.3, 0, 0.1], 0, 'al_hand_r');           // 12
  strut(Silver, [0.20, 0.02, 1.03], [0.25, -0.048, 0.948], 0.082, 0.086, 0, 'al_uarm_l');             // 12
  icoAt(Gold, [0.044, 0.044, 0.044], [0.252, -0.05, 0.945], null, 1, 'al_elbow_l');                   // 20
  strut(Silver, [0.252, -0.05, 0.943], [0.278, -0.12, 0.89], 0.075, 0.08, 0, 'al_farm_l');            // 12
  box(Silver, [0.078, 0.085, 0.082], [0.283, -0.132, 0.882], [0.3, 0, 0], 0, 'al_hand_l');            // 12

  // ---- head: face, blue eyes, blonde hair, winged helm, gem, plume ----
  limb(Skin, [0, 0.02, 1.055], [0, -0.005, 1.102], 0.05, 0.046, 6, 'al_neck');                        // 24
  icoAt(Skin, [0.095, 0.09, 0.098], [0, -0.02, 1.11], null, 2, 'al_face', true);                      // 80
  box(Skin, [0.03, 0.044, 0.038], [0, -0.108, 1.1], [0.2, 0, 0], 0, 'al_nose');                        // 12
  for (const sx of [-1, 1]) {
    box(Blue, [0.03, 0.012, 0.02], [sx * 0.037, -0.098, 1.12], null, 0, 'al_eye');                    // 12 x2
    box(Dark, [0.011, 0.012, 0.015], [sx * 0.037, -0.104, 1.12], null, 0, 'al_pupil');                // 12 x2
    box(Hair, [0.044, 0.014, 0.013], [sx * 0.038, -0.097, 1.143], [0, -sx * 0.16, 0], 0, 'al_brow');  // 12 x2
  }
  icoAt(Hair, [0.104, 0.098, 0.095], [0, 0.03, 1.112], null, 1, 'al_hair');                           // 20
  box(Hair, [0.06, 0.03, 0.072], [-0.036, -0.078, 1.152], [0.1, 0.22, 0.22], 0, 'al_bang_l');         // 12
  box(Hair, [0.048, 0.03, 0.064], [0.04, -0.082, 1.156], [0.1, -0.28, -0.18], 0, 'al_bang_r');        // 12
  for (const sx of [-1, 1]) {
    box(Hair, [0.036, 0.05, 0.11], [sx * 0.092, -0.035, 1.06], [0.12, sx * 0.15, 0], 0, 'al_sidelock'); // 12 x2
  }
  shape(Silver, [0.165, 0.18, 0.068], [0, 0.012, 1.168], null, dTaperTop(0.6, 0.6), 0.022, 'al_helm_dome'); // 44
  coneAt(Gold, 6, 0.116, 0.11, 0.03, [0, 0.008, 1.158], null, 'al_circlet');                          // 24
  box(Gold, [0.048, 0.03, 0.05], [0, -0.102, 1.174], [0, 0.785, 0], 0, 'al_brow_plate');              // 12
  icoAt(Blue, [0.016, 0.012, 0.02], [0, -0.12, 1.18], null, 1, 'al_brow_gem');                         // 20
  box(Gold, [0.02, 0.028, 0.058], [0, -0.104, 1.128], null, 0, 'al_nasal');                           // 12
  for (const sx of [-1, 1]) {
    box(Gold, [0.026, 0.08, 0.074], [sx * 0.086, -0.02, 1.102], [0, 0, sx * 0.06], 0, 'al_cheek');    // 12 x2
    // three layered gold wing feathers sweeping back from each temple
    strut(Gold, [sx * 0.098, 0.025, 1.178], [sx * 0.196, 0.085, 1.184], 0.06, 0.018, 0, 'al_wing_up'); // 12 x2
    strut(Gold, [sx * 0.098, 0.034, 1.158], [sx * 0.215, 0.1, 1.152], 0.052, 0.018, 0, 'al_wing_mid'); // 12 x2
    strut(Gold, [sx * 0.098, 0.042, 1.134], [sx * 0.196, 0.108, 1.108], 0.046, 0.018, 0, 'al_wing_low'); // 12 x2
  }
  // sweeping blue plume
  box(Blue, [0.052, 0.115, 0.05], [0, 0.082, 1.148], [-1.0, 0, 0], 0, 'al_plume1');                   // 12
  box(Blue, [0.046, 0.115, 0.046], [0, 0.15, 1.115], [-1.25, 0, 0], 0, 'al_plume2');                  // 12
  box(Blue, [0.04, 0.10, 0.04], [0, 0.205, 1.062], [-1.45, 0, 0], 0, 'al_plume3');                    // 12

  // ---- short flowing blue cape with gold sun star ----
  ribbon(Blue, [
    [0, 0.17, 1.02], [0, 0.235, 0.945], [0, 0.295, 0.85], [0.01, 0.325, 0.755],
  ], [0.155, 0.18, 0.185, 0.125], 0.015, [1, 0, 0], 'al_cape');                                      // 28
  box(Gold, [0.26, 0.03, 0.03], [0.01, 0.328, 0.756], [-1.267, 0, 0], 0, 'al_cape_hem');              // 12
  sunStar(Gold, 0.075, 0.024, 0.022, TRS([0.004, 0.295, 0.896], [0.563, 0, 0], null), 'al_cape_sun'); // 28

  // ---- gilded kite shield on left arm: raised sun cross + diagonal rays ----
  const shM = TRS([0.283, -0.165, 0.862], [0, 0, 0.38], null);
  const sl = (loc, rot) => shM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  const outer = [
    [0, -0.27], [0.10, -0.08], [0.124, 0.09], [0.102, 0.18],
    [0, 0.208], [-0.102, 0.18], [-0.124, 0.09], [-0.10, -0.08],
  ];
  extrudePoly(Gold, outer, 0.06, shM, 0, 'al_shield_rim');                                             // 28
  const inner = [
    [0, -0.232], [0.08, -0.066], [0.099, 0.078], [0.08, 0.152],
    [0, 0.176], [-0.08, 0.152], [-0.099, 0.078], [-0.08, -0.066],
  ];
  extrudePoly(Blue, inner, 0.024, sl([0, -0.034, 0]), 0, 'al_shield_face');                           // 28
  boxWithM(Gold, [0.026, 0.022, 0.265], sl([0, -0.052, -0.03]), 0, 'al_shield_bar_v');                // 12
  boxWithM(Gold, [0.15, 0.022, 0.026], sl([0, -0.052, 0.005]), 0, 'al_shield_bar_h');                 // 12
  extrudePoly(Gold, starPts(0.078, 0.02, 4, Math.PI / 4), 0.02, sl([0, -0.054, 0.005]), 0, 'al_shield_star'); // 28
  icoWithM(Gold, [0.036, 0.022, 0.036], sl([0, -0.058, 0.005]), 1, 'al_shield_disc');                  // 20
  icoWithM(Blue, [0.017, 0.014, 0.017], sl([0, -0.072, 0.005]), 1, 'al_shield_gem');                    // 20

  // ---- ornate lance: shaft, butt, grip, vamplate, cross-guard, leaf blade, pennon ----
  const lx = -0.29, ly = -0.135;
  limb(Silver, [lx, ly, 0.16], [lx, ly, 1.078], 0.017, 0.017, 4, 'al_lance_shaft');                    // 16
  coneAt(Gold, 4, 0.008, 0.026, 0.07, [lx, ly, 0.15], null, 'al_lance_butt');                         // 16
  limb(Dark, [lx, ly, 0.945], [lx, ly, 1.045], 0.023, 0.023, 4, 'al_lance_grip');                      // 16
  coneAt(Gold, 6, 0.06, 0.017, 0.075, [lx, ly, 1.058], null, 'al_vamplate');                          // 24
  box(Gold, [0.184, 0.032, 0.03], [lx, ly, 1.112], null, 0, 'al_lance_guard');                         // 12
  for (const sx of [-1, 1]) {
    box(Gold, [0.04, 0.036, 0.04], [lx + sx * 0.09, ly, 1.112], [0, 0.785, 0], 0, 'al_guard_finial'); // 12 x2
  }
  extrudePoly(Silver, [
    [0, 0], [0.042, 0.022], [0.028, 0.058], [0, 0.095], [-0.028, 0.058], [-0.042, 0.022],
  ], 0.024, TRS([lx, ly, 1.12], null, null), 0, 'al_lance_blade');                                    // 20
  ribbon(Blue, [
    [lx, ly + 0.025, 1.074], [lx - 0.028, ly + 0.088, 1.062], [lx - 0.066, ly + 0.15, 1.032],
    [lx - 0.108, ly + 0.192, 0.986],
  ], [0.032, 0.046, 0.048, 0.026], 0.008, [0, 0, 1], 'al_pennon');                                    // 28
}

// ---------------------------------------------------------------------------
// 2. KREX — lizardman vanguard: stronger sculpted snout/jaw with rows of
//    teeth + fangs, amber slit eyes, layered horns (main + secondary + nose),
//    tall orange crest fins, cheek frills, throat scutes, dorsal fins, thick
//    curling spiked tail, digitigrade clawed legs with thigh scale plates,
//    crossed leather harness with steel clasp/studs, fang charms, steel hip
//    tassets, big spiked steel pauldron and bracers, jagged cleaver with
//    three spine teeth, detailed round buckler with radial steel spokes.
// ---------------------------------------------------------------------------

function buildKrex() {
  const Scale = makeMat('KrexScale', '#3a8f7d', 0.52, 0.0);
  const Belly = makeMat('KrexBelly', '#cfd9a6', 0.60, 0.0);
  const Crest = makeMat('KrexCrest', '#dc5528', 0.62, 0.0);
  const Horn = makeMat('KrexHorn', '#eadfc4', 0.50, 0.0);
  const Steel = makeMat('KrexSteel', '#b6c2d0', 0.30, 0.85);
  const Leather = makeMat('KrexLeather', '#6a4426', 0.78, 0.0);
  const Eye = makeMat('KrexEye', '#ffcf33', 0.30, 0.0, '#ffb81a', 1.8);

  // ---- digitigrade legs with clawed toes ----
  for (const sx of [-1, 1]) {
    limb(Scale, [sx * 0.10, 0.025, 0.51], [sx * 0.15, -0.105, 0.355], 0.092, 0.068, 8, 'kr_thigh', { smooth: true }); // 32
    icoAt(Scale, [0.068, 0.072, 0.064], [sx * 0.152, -0.108, 0.352], null, 1, 'kr_knee');             // 20
    limb(Scale, [sx * 0.152, -0.10, 0.345], [sx * 0.155, 0.06, 0.175], 0.062, 0.044, 8, 'kr_shin', { smooth: true }); // 32
    icoAt(Scale, [0.046, 0.048, 0.05], [sx * 0.155, 0.066, 0.17], null, 1, 'kr_hock');                // 20
    limb(Scale, [sx * 0.155, 0.062, 0.168], [sx * 0.155, -0.07, 0.048], 0.044, 0.046, 6, 'kr_foot', { smooth: true }); // 24
    const offs = [-0.05, 0, 0.05];
    for (let i = 0; i < 3; i++) {
      const dx = offs[i];
      limb(Scale, [sx * 0.155 + dx * 0.5, -0.062, 0.031], [sx * 0.155 + dx * 1.1, -0.16, 0.027], 0.03, 0.023, 5, 'kr_toe'); // 20
      limb(Horn, [sx * 0.155 + dx * 1.1, -0.158, 0.024], [sx * 0.155 + dx * 1.3, -0.218, 0.008], 0.022, 0.002, 4, 'kr_claw'); // 16
    }
    // ankle wrap + raised thigh scale plates
    limb(Leather, [sx * 0.155, 0.046, 0.178], [sx * 0.155, 0.014, 0.142], 0.051, 0.051, 6, 'kr_ankle_wrap'); // 24
    box(Scale, [0.03, 0.092, 0.068], [sx * 0.198, -0.022, 0.46], [0.32, 0, sx * 0.1], 0, 'kr_thigh_plate_a'); // 12
    box(Scale, [0.028, 0.078, 0.058], [sx * 0.21, -0.084, 0.398], [0.5, 0, sx * 0.12], 0, 'kr_thigh_plate_b'); // 12
  }

  // ---- thick curling spiked tail ----
  tubePolyline(Scale, [
    [0, 0.10, 0.50], [0.012, 0.20, 0.452], [0.045, 0.285, 0.372], [0.105, 0.335, 0.268],
    [0.185, 0.34, 0.178], [0.265, 0.30, 0.122], [0.325, 0.232, 0.128], [0.342, 0.168, 0.185],
  ], [0.095, 0.092, 0.082, 0.068, 0.055, 0.042, 0.03, 0.014], 6, [0, 0, 1], 'kr_tail', true);       // 96
  limb(Crest, [0.048, 0.285, 0.436], [0.062, 0.305, 0.53], 0.03, 0.003, 4, 'kr_tail_spike_a');        // 16
  limb(Crest, [0.108, 0.33, 0.328], [0.132, 0.352, 0.418], 0.028, 0.003, 4, 'kr_tail_spike_b');       // 16
  limb(Crest, [0.186, 0.335, 0.228], [0.214, 0.352, 0.31], 0.026, 0.003, 4, 'kr_tail_spike_c');       // 16
  limb(Crest, [0.264, 0.296, 0.16], [0.296, 0.305, 0.232], 0.023, 0.003, 4, 'kr_tail_spike_d');       // 16
  limb(Crest, [0.322, 0.232, 0.148], [0.352, 0.222, 0.212], 0.02, 0.003, 4, 'kr_tail_spike_e');       // 16

  // ---- hips, belt, buckle, cloth, tassets, fang charms ----
  shape(Scale, [0.235, 0.18, 0.17], [0, 0.03, 0.525], null, null, 0.035, 'kr_hips');                  // 44
  ringLoft(Leather, [
    { z: 0.548, rx: 0.132, ry: 0.116, cy: 0.02 },
    { z: 0.592, rx: 0.138, ry: 0.12, cy: 0.018 },
  ], 8, false, 'kr_belt');                                                                             // 32
  box(Steel, [0.056, 0.028, 0.056], [0, -0.102, 0.57], [0, 0.785, 0], 0, 'kr_buckle');                 // 12
  box(Leather, [0.095, 0.026, 0.22], [0, -0.108, 0.42], [0.10, 0, 0], 0, 'kr_cloth_c');                // 12
  box(Crest, [0.046, 0.03, 0.20], [0, -0.122, 0.428], [0.10, 0, 0], 0, 'kr_sash');                     // 12
  for (const sx of [-1, 1]) {
    box(Leather, [0.06, 0.024, 0.16], [sx * 0.085, -0.09, 0.45], [0.10, 0, sx * 0.18], 0, 'kr_cloth_s'); // 12 x2
    box(Steel, [0.03, 0.115, 0.135], [sx * 0.148, 0.005, 0.47], [0, sx * 0.14, 0], 0, 'kr_tasset');     // 12 x2
    limb(Horn, [sx * 0.07, -0.114, 0.535], [sx * 0.075, -0.122, 0.478], 0.02, 0.003, 4, 'kr_fang_charm'); // 16 x2
  }
  box(Leather, [0.10, 0.026, 0.17], [0, 0.108, 0.44], [-0.08, 0, 0], 0, 'kr_cloth_back');              // 12

  // ---- hunched torso + layered belly plates ----
  ringLoft(Scale, [
    { z: 0.56, rx: 0.138, ry: 0.115, cy: 0.022 },
    { z: 0.625, rx: 0.15, ry: 0.118, cy: 0.012 },
    { z: 0.695, rx: 0.176, ry: 0.128, cy: -0.002 },
    { z: 0.765, rx: 0.198, ry: 0.138, cy: -0.016 },
    { z: 0.80, rx: 0.188, ry: 0.132, cy: -0.026 },
    { z: 0.838, rx: 0.108, ry: 0.098, cy: -0.04 },
  ], 8, false, 'kr_torso');                                                                            // 96
  box(Belly, [0.12, 0.028, 0.05], [0, -0.104, 0.60], [-0.06, 0, 0], 0, 'kr_belly0');                   // 12
  box(Belly, [0.132, 0.028, 0.052], [0, -0.118, 0.652], [0.02, 0, 0], 0, 'kr_belly1');                 // 12
  box(Belly, [0.146, 0.03, 0.054], [0, -0.136, 0.706], [0.10, 0, 0], 0, 'kr_belly2');                  // 12
  box(Belly, [0.158, 0.03, 0.054], [0, -0.155, 0.76], [0.14, 0, 0], 0, 'kr_belly3');                   // 12
  box(Belly, [0.128, 0.028, 0.05], [0, -0.168, 0.806], [0.26, 0, 0], 0, 'kr_belly4');                  // 12
  // throat scutes under the jaw
  box(Belly, [0.075, 0.03, 0.04], [0, -0.066, 0.858], [0.5, 0, 0], 0, 'kr_throat1');                   // 12
  box(Belly, [0.085, 0.03, 0.036], [0, -0.085, 0.826], [0.35, 0, 0], 0, 'kr_throat2');                 // 12

  // ---- crossed leather harness with steel clasp and studs ----
  strut(Leather, [0.15, -0.148, 0.795], [-0.118, -0.105, 0.60], 0.028, 0.048, 0, 'kr_strap_a', [0, 1, 0]); // 12
  strut(Leather, [-0.15, -0.148, 0.795], [0.118, -0.105, 0.60], 0.028, 0.048, 0, 'kr_strap_b', [0, 1, 0]); // 12
  icoAt(Steel, [0.048, 0.026, 0.048], [0, -0.148, 0.70], null, 1, 'kr_clasp');                         // 20
  for (const sx of [-1, 1]) {
    box(Steel, [0.024, 0.022, 0.024], [sx * 0.108, -0.143, 0.768], [0, 0.785, 0], 0, 'kr_strap_stud_hi'); // 12 x2
  }

  // ---- shoulders: spiked steel pauldron (+X) and crest-spined pad (-X) ----
  box(Leather, [0.175, 0.205, 0.085], [0.225, -0.01, 0.80], [0, 0.38, 0], 0, 'kr_pauldron_pad');      // 12
  box(Steel, [0.155, 0.18, 0.045], [0.245, -0.015, 0.845], [0, 0.44, 0], 0, 'kr_pauldron_plate');      // 12
  box(Steel, [0.11, 0.14, 0.036], [0.235, -0.015, 0.886], [0, 0.44, 0], 0, 'kr_pauldron_top');         // 12
  limb(Steel, [0.25, -0.015, 0.878], [0.30, -0.015, 0.985], 0.03, 0.003, 5, 'kr_spike_a');            // 20
  limb(Steel, [0.285, 0.03, 0.865], [0.366, 0.045, 0.93], 0.026, 0.003, 5, 'kr_spike_b');             // 20
  limb(Steel, [0.285, -0.06, 0.865], [0.36, -0.085, 0.92], 0.024, 0.003, 5, 'kr_spike_c');            // 20
  box(Steel, [0.026, 0.026, 0.026], [0.303, 0.005, 0.822], [0, 0.785, 0], 0, 'kr_pauldron_rivet_a');   // 12
  box(Steel, [0.026, 0.026, 0.026], [0.268, -0.02, 0.826], [0, 0.785, 0], 0, 'kr_pauldron_rivet_b');  // 12
  box(Leather, [0.115, 0.175, 0.07], [-0.215, -0.005, 0.792], [0, -0.35, 0], 0, 'kr_pad_r');          // 12
  box(Steel, [0.09, 0.13, 0.036], [-0.225, -0.008, 0.825], [0, -0.35, 0], 0, 'kr_pad_cap_r');         // 12
  limb(Crest, [-0.215, 0.02, 0.835], [-0.272, 0.055, 0.925], 0.03, 0.003, 4, 'kr_sh_spine_a');        // 16
  limb(Crest, [-0.235, 0.05, 0.82], [-0.298, 0.095, 0.892], 0.026, 0.003, 4, 'kr_sh_spine_b');        // 16

  // ---- right arm with spiked bracer + jagged cleaver ----
  limb(Scale, [-0.195, -0.02, 0.78], [-0.268, -0.075, 0.652], 0.064, 0.05, 6, 'kr_uarm_r', { smooth: true }); // 24
  icoAt(Scale, [0.052, 0.052, 0.052], [-0.268, -0.078, 0.65], null, 1, 'kr_elbow_r');                 // 20
  limb(Scale, [-0.268, -0.078, 0.65], [-0.275, -0.172, 0.705], 0.05, 0.042, 6, 'kr_farm_r', { smooth: true }); // 24
  limb(Steel, [-0.271, -0.101, 0.665], [-0.274, -0.158, 0.696], 0.054, 0.048, 6, 'kr_bracer_r');      // 24
  limb(Steel, [-0.27, -0.135, 0.698], [-0.325, -0.155, 0.772], 0.02, 0.002, 4, 'kr_bracer_spike_ra'); // 16
  limb(Steel, [-0.292, -0.115, 0.673], [-0.345, -0.125, 0.696], 0.018, 0.002, 4, 'kr_bracer_spike_rb'); // 16
  icoAt(Scale, [0.05, 0.05, 0.054], [-0.276, -0.185, 0.712], null, 1, 'kr_hand_r');                   // 20
  const ezR = new Vector([-0.18, -0.16, 0.97]).normalized();
  const gPos = new Vector([-0.276, -0.185, 0.712]).add(ezR.mul(0.05));
  const SM = frameMatrix([gPos.x, gPos.y, gPos.z], [ezR.x, ezR.y, ezR.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.005, cx: 0.0, hw: 0.052, ht: 0.014 },
    { z: 0.07, cx: 0.01, hw: 0.078, ht: 0.015 },
    { z: 0.105, cx: -0.03, hw: 0.055, ht: 0.013 },
    { z: 0.155, cx: 0.015, hw: 0.088, ht: 0.015 },
    { z: 0.195, cx: 0.0, hw: 0.06, ht: 0.012 },
    { z: 0.255, cx: 0.035, hw: 0.062, ht: 0.011 },
    { z: 0.31, cx: 0.085, hw: 0.008, ht: 0.004 },
  ], SM, 'kr_cleaver');                                                                               // 52
  boxWithM(Steel, [0.16, 0.045, 0.034], SM, 0, 'kr_guard');                                           // 12
  boxWithM(Leather, [0.038, 0.036, 0.10], SM.matmul(Matrix.Translation(Vector([0, 0, -0.04]))), 0, 'kr_grip'); // 12
  icoAt(Steel, [0.034, 0.03, 0.034], tf(SM, 0, 0, -0.10), null, 1, 'kr_pommel');                      // 20
  limb(Steel, tf(SM, 0.078, 0, 0.06), tf(SM, 0.138, 0, 0.095), 0.02, 0.002, 4, 'kr_blade_tooth_a');   // 16
  limb(Steel, tf(SM, 0.07, 0, 0.135), tf(SM, 0.145, 0, 0.18), 0.02, 0.002, 4, 'kr_blade_tooth_b');    // 16
  limb(Steel, tf(SM, 0.04, 0, 0.215), tf(SM, 0.115, 0, 0.27), 0.018, 0.002, 4, 'kr_blade_tooth_c');   // 16

  // ---- left arm with spiked bracer + detailed round buckler ----
  limb(Scale, [0.195, -0.02, 0.78], [0.268, -0.055, 0.662], 0.064, 0.05, 6, 'kr_uarm_l', { smooth: true }); // 24
  icoAt(Scale, [0.052, 0.052, 0.052], [0.27, -0.058, 0.66], null, 1, 'kr_elbow_l');                   // 20
  limb(Scale, [0.27, -0.058, 0.66], [0.248, -0.16, 0.64], 0.05, 0.042, 6, 'kr_farm_l', { smooth: true }); // 24
  limb(Steel, [0.264, -0.096, 0.653], [0.254, -0.14, 0.644], 0.054, 0.048, 6, 'kr_bracer_l');         // 24
  limb(Steel, [0.268, -0.12, 0.68], [0.285, -0.14, 0.762], 0.02, 0.002, 4, 'kr_bracer_spike_la');     // 16
  limb(Steel, [0.285, -0.112, 0.655], [0.345, -0.12, 0.678], 0.018, 0.002, 4, 'kr_bracer_spike_lb');  // 16
  icoAt(Scale, [0.048, 0.048, 0.052], [0.244, -0.175, 0.636], null, 1, 'kr_hand_l');                  // 20
  const syaw = 0.26;
  const snx = Math.sin(syaw), sny = -Math.cos(syaw);
  const sux = Math.cos(syaw), suy = Math.sin(syaw);
  const shc = [0.238, -0.198, 0.648];
  coneAt(Steel, 10, 0.152, 0.152, 0.036, shc, [Math.PI / 2, 0, syaw], 'kr_shield_rim');               // 40
  const fc = [shc[0] + snx * 0.022, shc[1] + sny * 0.022, shc[2]];
  coneAt(Leather, 8, 0.122, 0.122, 0.022, fc, [Math.PI / 2, 0, syaw], 'kr_shield_face');              // 32
  const fcc = [shc[0] + snx * 0.036, shc[1] + sny * 0.036, shc[2]];
  icoAt(Steel, [0.05, 0.05, 0.03], fcc, [Math.PI / 2, 0, syaw], 1, 'kr_shield_boss');                 // 20
  for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + i * Math.PI / 2;
    const dx = sux * Math.cos(a), dy = suy * Math.cos(a), dz = Math.sin(a);
    // radial steel spoke from boss to rim
    strut(Steel, [shc[0] + snx * 0.036 + dx * 0.05, shc[1] + sny * 0.036 + dy * 0.05, shc[2] + dz * 0.05],
      [shc[0] + snx * 0.034 + dx * 0.128, shc[1] + sny * 0.034 + dy * 0.128, shc[2] + dz * 0.128],
      0.022, 0.02, 0, 'kr_shield_spoke');                                                             // 12 x4
    // steel rim stud
    box(Steel, [0.028, 0.03, 0.028], [shc[0] + snx * 0.03 + dx * 0.128, shc[1] + sny * 0.03 + dy * 0.128, shc[2] + dz * 0.128],
      [0, 0, syaw], 0, 'kr_shield_stud');                                                             // 12 x4
  }

  // ---- neck / lizard head: sculpted snout, jaw, teeth, amber eyes, horns ----
  limb(Scale, [0, -0.035, 0.83], [0, -0.105, 0.885], 0.08, 0.074, 8, 'kr_neck', { smooth: true });    // 32
  icoAt(Scale, [0.105, 0.112, 0.088], [0, -0.118, 0.89], null, 2, 'kr_skull', true);                  // 80
  shape(Scale, [0.115, 0.195, 0.072], [0, -0.238, 0.872], [0.05, 0, 0], (c) => {
    if (c.z > 0) c.x *= 0.85;
    if (c.z < 0) c.x *= 0.94;
  }, 0.018, 'kr_snout');                                                                              // 44
  box(Scale, [0.06, 0.12, 0.03], [0, -0.238, 0.912], [0.12, 0, 0], 0, 'kr_nose_ridge');               // 12
  limb(Horn, [0, -0.272, 0.92], [0, -0.30, 0.958], 0.024, 0.003, 4, 'kr_nose_horn');                  // 16
  shape(Belly, [0.105, 0.185, 0.042], [0, -0.228, 0.806], [0.10, 0, 0], null, 0.012, 'kr_jaw');       // 44
  box(Scale, [0.07, 0.06, 0.03], [0, -0.272, 0.79], [0.1, 0, 0], 0, 'kr_chin');                       // 12
  box(Leather, [0.102, 0.16, 0.024], [0, -0.232, 0.838], [0.07, 0, 0], 0, 'kr_mouth');                // 12
  // teeth: upper row (3-sided), big upper fangs, lower row
  const upperY = [-0.168, -0.205, -0.242, -0.276];
  for (let i = 0; i < upperY.length; i++) {
    for (const sx of [-1, 1]) {
      limb(Horn, [sx * 0.05, upperY[i], 0.842], [sx * 0.049, upperY[i] - 0.004, 0.81], 0.015, 0.001, 3, 'kr_tooth_u'); // 12
    }
  }
  for (const sx of [-1, 1]) {
    limb(Horn, [sx * 0.04, -0.298, 0.842], [sx * 0.04, -0.302, 0.788], 0.019, 0.001, 4, 'kr_fang_u'); // 16 x2
    limb(Horn, [sx * 0.038, -0.225, 0.826], [sx * 0.038, -0.225, 0.854], 0.014, 0.001, 3, 'kr_tooth_l'); // 12 x2
    limb(Horn, [sx * 0.038, -0.27, 0.826], [sx * 0.038, -0.27, 0.852], 0.014, 0.001, 3, 'kr_tooth_l2'); // 12 x2
  }
  // nostrils, amber eyes with slit pupils, brow ridges
  for (const sx of [-1, 1]) {
    box(Leather, [0.02, 0.016, 0.014], [sx * 0.03, -0.318, 0.898], [0.2, 0, sx * 0.25], 0, 'kr_nostril'); // 12 x2
    icoAt(Eye, [0.027, 0.022, 0.021], [sx * 0.077, -0.18, 0.912], null, 1, 'kr_eye');                 // 20 x2
    box(Leather, [0.008, 0.016, 0.028], [sx * 0.086, -0.197, 0.912], null, 0, 'kr_pupil');            // 12 x2
    box(Scale, [0.07, 0.062, 0.03], [sx * 0.072, -0.158, 0.936], [0.1, 0, -sx * 0.35], 0, 'kr_brow'); // 12 x2
  }
  // layered horns: main pair (two segments), secondary swept pair
  for (const sx of [-1, 1]) {
    limb(Horn, [sx * 0.068, -0.075, 0.942], [sx * 0.115, -0.015, 0.982], 0.036, 0.026, 6, 'kr_horn_a'); // 24 x2
    limb(Horn, [sx * 0.115, -0.015, 0.982], [sx * 0.152, 0.05, 1.012], 0.026, 0.004, 6, 'kr_horn_b'); // 24 x2
    limb(Horn, [sx * 0.085, -0.06, 0.90], [sx * 0.158, 0.035, 0.905], 0.028, 0.003, 5, 'kr_horn_low'); // 20 x2
  }
  // tall orange-red crest fins over the skull
  finYZ(Crest, 0, [[-0.17, 0.938], [-0.142, 1.022], [-0.098, 0.958]], 0.028, 0, 'kr_fin_a');          // 8
  finYZ(Crest, 0, [[-0.108, 0.962], [-0.06, 1.056], [-0.016, 0.955]], 0.028, 0, 'kr_fin_b');         // 8
  finYZ(Crest, 0, [[-0.03, 0.955], [0.02, 1.042], [0.062, 0.925]], 0.028, 0, 'kr_fin_c');            // 8
  finYZ(Crest, 0, [[0.045, 0.932], [0.092, 1.0], [0.102, 0.9]], 0.026, 0, 'kr_fin_d');               // 8
  // cheek frills: triangular fins + flared spikes
  for (const sx of [-1, 1]) {
    finYZ(Crest, sx * 0.098, [[-0.155, 0.918], [-0.012, 0.936], [-0.095, 0.838]], 0.022, 0, 'kr_frill'); // 8 x2
    limb(Crest, [sx * 0.098, -0.07, 0.862], [sx * 0.162, 0.0, 0.836], 0.03, 0.003, 4, 'kr_frill_spike'); // 16 x2
  }

  // ---- dorsal fin spines down the back ----
  finYZ(Crest, 0, [[0.09, 0.80], [0.192, 0.878], [0.162, 0.772]], 0.03, 0, 'kr_spine_a');             // 8
  finYZ(Crest, 0, [[0.112, 0.766], [0.212, 0.824], [0.162, 0.722]], 0.03, 0, 'kr_spine_b');           // 8
  finYZ(Crest, 0, [[0.114, 0.71], [0.206, 0.748], [0.156, 0.656]], 0.03, 0, 'kr_spine_c');            // 8
  finYZ(Crest, 0, [[0.114, 0.645], [0.19, 0.668], [0.15, 0.59]], 0.03, 0, 'kr_spine_d');              // 8
}

// ---------------------------------------------------------------------------
// QA stage, validation, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 20;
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

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = D.materials.new('QaGroundMat');
  gm.use_nodes = true;
  const gbs = gm.node_tree.nodes.get('Principled BSDF');
  gbs.inputs.get('Base Color').default_value = [...lin('#2c3440'), 1];
  gbs.inputs.get('Roughness').default_value = 0.92;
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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.55], 175, [1.0, 0.87, 0.72], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.55], 58, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.60], 150, [0.72, 0.84, 1.0], 1.6);
}

const SPECS = {
  aldric: { name: 'mini_aldric', height: [1.10, 1.22], framing: 1.18 },
  krex: { name: 'mini_krex', height: [0.92, 1.08], framing: 1.04 },
};

function measureParts() {
  let tris = 0, verts = 0;
  const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
  const perPart = [];
  const ext = {
    maxZ: ['', -Infinity], minZ: ['', Infinity], minX: ['', Infinity], maxX: ['', -Infinity],
    minY: ['', Infinity], maxY: ['', -Infinity],
  };
  for (const p of parts) {
    const me = p.data;
    me.calc_loop_triangles();
    const t = me.loop_triangles.length;
    tris += t;
    verts += me.vertices.length;
    perPart.push([p.name, t]);
    for (const v of me.vertices) {
      const c = [v.co.x, v.co.y, v.co.z];
      for (let k = 0; k < 3; k++) {
        if (c[k] < mn[k]) mn[k] = c[k];
        if (c[k] > mx[k]) mx[k] = c[k];
      }
      if (c[2] > ext.maxZ[1]) ext.maxZ = [p.name, +c[2].toFixed(4)];
      if (c[2] < ext.minZ[1]) ext.minZ = [p.name, +c[2].toFixed(4)];
      if (c[0] < ext.minX[1]) ext.minX = [p.name, +c[0].toFixed(4)];
      if (c[0] > ext.maxX[1]) ext.maxX = [p.name, +c[0].toFixed(4)];
      if (c[1] < ext.minY[1]) ext.minY = [p.name, +c[1].toFixed(4)];
      if (c[1] > ext.maxY[1]) ext.maxY = [p.name, +c[1].toFixed(4)];
    }
  }
  perPart.sort((a, c) => c[1] - a[1]);
  const mats = Array.from(new Set(parts.map((p) => p.data.materials[0].name)));
  return { tris, verts, mats, mn, mx, perPart, nParts: parts.length, ext };
}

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
  for (let i = 0; i < mesh.vertices.length; i++) {
    const v = mesh.vertices[i];
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const errs = [];
  if (tris > 2800) errs.push(`tris ${tris} > 2800`);
  if (matList.length > 7) errs.push(`materials ${matList.length} > 7`);
  if (Math.abs(mn[2]) > 0.004) errs.push(`not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    errs.push(`height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const foot = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (foot > 0.42) {
    errs.push(`footprint ${foot.toFixed(4)} > 0.42 (min ${mn.map((v) => v.toFixed(3))} max ${mx.map((v) => v.toFixed(3))})`);
  }
  if (errs.length) {
    throw new Error(`${name} validation failed: ${errs.join('; ')} | tris=${tris} mats=${matList.length} bounds=${JSON.stringify({ min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) })}`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    ob,
    failed: false,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +(mx[2] - mn[2]).toFixed(4),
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

async function renderSheet(key, zmax, framing) {
  const s = (zmax / 1.02) * (framing || 1.0);
  const tz = zmax * 0.49;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - Iterate QA`,
    views,
  });
  return { path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height, warnings: sheet.warnings || [] };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'aldric', fn: buildAldric },
  { key: 'krex', fn: buildKrex },
];

if (!DRY) await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && ONLY.indexOf(b.key) === -1) continue;
  parts = [];
  curMats = [];
  b.fn();
  const spec = SPECS[b.key];
  if (DRY) {
    const m = measureParts();
    const foot = Math.max(Math.abs(m.mn[0]), Math.abs(m.mx[0]), Math.abs(m.mn[1]), Math.abs(m.mx[1]));
    results.push({
      key: b.key, dry: true, tris: m.tris, verts: m.verts, nParts: m.nParts, materials: m.mats,
      bounds: { min: m.mn.map((v) => +v.toFixed(4)), max: m.mx.map((v) => +v.toFixed(4)) },
      footprint: +foot.toFixed(4),
      heightOk: m.mx[2] >= spec.height[0] && m.mx[2] <= spec.height[1],
      trisOk: m.tris <= 2800, matsOk: m.mats.length <= 7, footOk: foot <= 0.42,
      extremes: m.ext,
      topParts: m.perPart.slice(0, 40),
    });
    for (const p of parts) { try { D.objects.remove(p, { do_unlink: true }); } catch (e) {} }
    for (const mt of curMats) { try { D.materials.remove(mt); } catch (e) {} }
    curMats = [];
    parts = [];
    continue;
  }
  const stats = await finalizeAndExport(b.key);
  const sheet = await renderSheet(b.key, stats.bounds.max[2], spec.framing);
  results.push({
    key: b.key, name: stats.name, tris: stats.tris, verts: stats.verts, materials: stats.materials,
    height: stats.height, bounds: stats.bounds, export: stats.export, sheet,
  });
  cleanupMini();
}

return { minis: results };
