// Baku Psychoscript: Wave 2 detail/uniqueness iteration pass for group char12.
// Overwrites ONLY:
//   assets/models/units/mini_rattlebones.glb  (expressive classic skeleton soldier, infantry 0.92..1.08)
//   assets/models/units/mini_boneguard.glb    (elite skeletal knight, infantry 0.92..1.08)
// QA outputs:
//   /tmp/baku_qa/iterate_rattlebones.png
//   /tmp/baku_qa/iterate_boneguard.png
//
// Run (inside machine-wide Baku slot wrapper):
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-iter-char12 \
//     script --timeout_ms 600000 --root <repo> tools/baku/iterate_char12.js
// Optional geometry-only validation pass (no export / no renders):
//   ... script --params '{"fast":true}' ... tools/baku/iterate_char12.js

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const P = (typeof params !== 'undefined' && params) ? params : {};
const FAST = !!P.fast;
const ONLY = Array.isArray(P.only) ? P.only : null;

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let curMats = [];
let parts = [];

// ---------------------------------------------------------------------------
// Material + geometry helpers (same conventions as build_chars_bestiary_a.js)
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

function coneWithM(mat, sides, r1, r2, depth, M, name, smooth) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// Tapered limb from p1 (radius r1) to p2 (radius r2). 4*sides triangles.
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

// Extrude a 2D polygon in local XZ plane (CCW viewed from -Y) along local Y.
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
    for (let sx = 0; sx < sides; sx++) {
      const a = (2 * Math.PI * sx) / sides;
      const q = p.add(u.mul(Math.cos(a) * rad)).add(v.mul(Math.sin(a) * rad));
      verts.push([q.x, q.y, q.z]);
    }
    ringIdx.push(base);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let sx = 0; sx < sides; sx++) {
      const s2 = (sx + 1) % sides;
      faces.push([A + sx, A + s2, B + s2, B + sx]);
    }
  }
  const c0 = verts.length;
  verts.push(pts[0].slice());
  for (let sx = 0; sx < sides; sx++) {
    const s2 = (sx + 1) % sides;
    faces.push([ringIdx[0] + s2, ringIdx[0] + sx, c0]);
  }
  const cN = verts.length;
  verts.push(pts[n - 1].slice());
  const AN = ringIdx[n - 1];
  for (let sx = 0; sx < sides; sx++) {
    const s2 = (sx + 1) % sides;
    faces.push([AN + sx, AN + s2, cN]);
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
    for (let sx = 0; sx < 4; sx++) {
      const s2 = (sx + 1) % 4;
      faces.push([A + sx, A + s2, B + s2, B + sx]);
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

// Closed annulus ring around local Z (M places + orients it).
function annulus(mat, sides, rOut, rIn, depth, M, name) {
  const h = depth / 2;
  const verts = [];
  for (let s = 0; s < sides; s++) {
    const a = (2 * Math.PI * s) / sides;
    const c = Math.cos(a), sn = Math.sin(a);
    verts.push([c * rOut, sn * rOut, h]);
    verts.push([c * rOut, sn * rOut, -h]);
    verts.push([c * rIn, sn * rIn, h]);
    verts.push([c * rIn, sn * rIn, -h]);
  }
  const faces = [];
  for (let s = 0; s < sides; s++) {
    const a = s * 4, b = ((s + 1) % sides) * 4;
    faces.push([a, b, b + 1, a + 1]);
    faces.push([a + 2, a + 3, b + 3, b + 2]);
    faces.push([a + 2, b + 2, b, a]);
    faces.push([a + 1, b + 1, b + 3, a + 3]);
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
  return register(ob, mat, name, false);
}

function interpDesc(zs, vs, z) {
  for (let i = 0; i < zs.length - 1; i++) {
    if (z <= zs[i] && z >= zs[i + 1]) {
      const t = (z - zs[i]) / (zs[i + 1] - zs[i]);
      return vs[i] + (vs[i + 1] - vs[i]) * t;
    }
  }
  return z > zs[0] ? vs[0] : vs[vs.length - 1];
}

// ---------------------------------------------------------------------------
// 1. RATTLEBONES — expressive classic skeleton soldier
//    detailed cracked skull (orange glowing eye sockets, dropped jaw + teeth),
//    curved ribcage/spine/pelvis/limb bones, tilted battered rusty kettle helm,
//    ragged crimson cowl/mantle + tattered cloak with folds & holes,
//    notched rusty sword with wrapped grip, round plank shield w/ iron rim/bands/boss
// ---------------------------------------------------------------------------

function buildRattlebones() {
  const Bone = makeMat('RattleBone', '#e6dab9', 0.72, 0.0);
  const Socket = makeMat('RattleSocket', '#17131c', 0.90, 0.0);
  const Rust = makeMat('RattleRust', '#925b3a', 0.56, 0.55);
  const Wood = makeMat('RattleWood', '#8c6238', 0.85, 0.0);
  const Cloth = makeMat('RattleCloth', '#a52b37', 0.82, 0.0);
  const ClothD = makeMat('RattleClothDark', '#5e1a26', 0.86, 0.0);
  const Glow = makeMat('RattleGlow', '#ff9a2a', 0.30, 0.0, '#ff7810', 2.8);

  // ---- lanky legs: forward left / braced right, femur-knee-tibia-fibula-ankle-foot-toes ----
  const legDef = [
    { sx: 1, hip: [0.10, 0.012, 0.505], knee: [0.128, -0.052, 0.285], ankle: [0.136, -0.02, 0.072], yaw: 0.16 },
    { sx: -1, hip: [-0.10, 0.018, 0.505], knee: [-0.138, -0.012, 0.285], ankle: [-0.146, 0.038, 0.072], yaw: -0.24 },
  ];
  for (const L of legDef) {
    const sx = L.sx;
    limb(Bone, L.hip, L.knee, 0.034, 0.042, 6, 'rb_femur');
    icoAt(Bone, [0.052, 0.056, 0.054], L.knee, null, 1, 'rb_knee');
    limb(Bone, L.knee, [L.ankle[0], L.ankle[1], 0.038], 0.036, 0.03, 6, 'rb_tibia');
    limb(Bone, [L.knee[0] + sx * 0.026, L.knee[1] + 0.012, L.knee[2] - 0.01],
      [L.ankle[0] + sx * 0.02, L.ankle[1] + 0.008, 0.052], 0.015, 0.013, 5, 'rb_fibula');
    const yaw = L.yaw;
    const c = Math.cos(yaw), s = Math.sin(yaw);
    const fw = (lx, ly) => [L.ankle[0] + lx * c - ly * s, L.ankle[1] + lx * s + ly * c];
    const fc = fw(0, -0.045);
    box(Bone, [0.082, 0.115, 0.042], [fc[0], fc[1], 0.021], [0, 0, yaw], 0, 'rb_foot');
    for (const k of [-1, 1]) {
      const td = fw(k * 0.026, -0.116 - (k < 0 ? 0.008 : 0));
      box(Bone, [0.032, 0.062, 0.026], [td[0], td[1], 0.013], [0, 0, yaw + k * 0.16], 0, 'rb_toe');
    }
  }

  // ---- pelvis + rusty belt + tattered crimson waist cloth ----
  shape(Bone, [0.07, 0.085, 0.09], [0, 0.022, 0.522], null, null, 0, 'rb_sacrum');
  for (const sx of [-1, 1]) {
    shape(Bone, [0.085, 0.098, 0.105], [sx * 0.10, 0.012, 0.532], [0, sx * 0.28, sx * 0.06], dTaperTop(1.22, 1.0), 0, 'rb_ilium');
  }
  box(Bone, [0.062, 0.03, 0.034], [0, -0.04, 0.492], null, 0, 'rb_pubis');
  ringLoft(Rust, [
    { z: 0.548, rx: 0.126, ry: 0.097, cy: 0.004 },
    { z: 0.586, rx: 0.13, ry: 0.10, cy: 0.004 },
  ], 8, false, 'rb_belt');
  box(Rust, [0.058, 0.024, 0.058], [0, -0.098, 0.568], [0, 0.785, 0], 0, 'rb_buckle');
  box(Socket, [0.03, 0.03, 0.03], [0, -0.103, 0.568], [0, 0.785, 0], 0, 'rb_buckle_in');
  box(Bone, [0.016, 0.034, 0.016], [0, -0.106, 0.568], [0, 0.785, 0], 0, 'rb_buckle_pin');
  box(ClothD, [0.034, 0.02, 0.105], [0.078, -0.078, 0.498], [-0.1, 0.08, 0.16], 0, 'rb_belt_tail');
  // ragged front tabard with fold ridge + tattered side / back rags
  extrudePoly(Cloth, [
    [-0.082, 0.552], [0.082, 0.552], [0.092, 0.462], [0.072, 0.365], [0.046, 0.415],
    [0.016, 0.322], [-0.012, 0.39], [-0.05, 0.342], [-0.074, 0.41], [-0.094, 0.468],
  ], 0.024, TRS([0.0, -0.102, 0.0], [-0.05, 0, 0.02], null), 0, 'rb_tabard');
  box(ClothD, [0.016, 0.014, 0.165], [-0.028, -0.1, 0.462], [-0.05, 0, 0.03], 0, 'rb_tabard_fold');
  for (const sx of [-1, 1]) {
    extrudePoly(sx > 0 ? ClothD : Cloth, [
      [-0.075, 0.552], [0.062, 0.552], [0.07, 0.448], [0.038, 0.385], [0.012, 0.438],
      [-0.018, 0.372], [-0.044, 0.435], [-0.072, 0.402],
    ], 0.024, TRS([sx * 0.136, 0.0, 0.0], [0, 0, Math.PI / 2], null), 0, 'rb_rag_side');
  }
  // ---- spine + curved ribcage + sternum + clavicles ----
  limb(Bone, [0, 0.034, 0.548], [0, 0.02, 0.825], 0.03, 0.028, 6, 'rb_spine');
  for (const z of [0.615, 0.675, 0.735]) {
    icoAt(Bone, [0.038, 0.034, 0.026], [0, 0.05 - (z - 0.6) * 0.04, z], null, 1, 'rb_vertebra');
  }
  icoAt(Socket, [0.095, 0.076, 0.122], [0, 0.0, 0.7], null, 1, 'rb_cavity');
  box(Bone, [0.036, 0.028, 0.18], [0, -0.084, 0.698], null, 0, 'rb_sternum');
  box(Bone, [0.06, 0.03, 0.046], [0, -0.082, 0.795], [0.16, 0, 0], 0, 'rb_manubrium');
  const ribLoops = [0.628, 0.686, 0.743, 0.797];
  for (const z of ribLoops) {
    for (const sx of [-1, 1]) {
      tubePolyline(Bone, [
        [sx * 0.028, 0.042, z + 0.008],
        [sx * 0.128, 0.004, z - 0.002],
        [sx * 0.084, -0.078, z - 0.012],
        [sx * 0.02, -0.09, z - 0.012],
      ], 0.0145, 4, [0, 0, 1], 'rb_rib');
    }
  }
  for (const sx of [-1, 1]) {
    limb(Bone, [sx * 0.02, -0.066, 0.815], [sx * 0.166, 0.0, 0.806], 0.021, 0.024, 6, 'rb_clavicle');
    icoAt(Bone, [0.044, 0.044, 0.044], [sx * 0.175, 0.0, 0.803], null, 1, 'rb_shoulder');
  }
  limb(Bone, [0, 0.012, 0.822], [0, -0.012, 0.868], 0.03, 0.028, 6, 'rb_neck');

  // ---- expressive skull: cranium, scowling brows, sockets + orange glow eyes,
  //      nose cavity, cheekbones, upper teeth, dropped askew jaw + lower teeth, cracks ----
  const CR = [0.114, 0.106, 0.114];
  const CC = [0, -0.022, 0.932];
  icoAt(Bone, CR, CC, null, 2, 'rb_cranium', true);
  const surfY = (x, z) => {
    const q = 1 - Math.pow(x / CR[0], 2) - Math.pow((z - CC[2]) / CR[2], 2);
    return CC[1] - CR[1] * Math.sqrt(Math.max(0.02, q));
  };
  for (const sx of [-1, 1]) {
    shape(Bone, [0.074, 0.034, 0.027], [sx * 0.05, -0.1, 0.971], [0.18, -sx * 0.30, 0], null, 0, 'rb_brow');
    box(Bone, [0.03, 0.055, 0.03], [sx * 0.094, -0.07, 0.905], [0, 0, sx * 0.25], 0, 'rb_cheek');
    icoAt(Socket, [0.042, 0.03, 0.043], [sx * 0.049, -0.1, 0.941], null, 1, 'rb_socket');
    icoAt(Glow, [0.023, 0.017, 0.021], [sx * 0.049, -0.121, 0.94], [0, -sx * 0.42, 0], 1, 'rb_eye');
  }
  icoAt(Socket, [0.02, 0.016, 0.03], [0, -0.119, 0.897], [0.1, 0.785, 0], 1, 'rb_nose');
  shape(Bone, [0.09, 0.065, 0.055], [0, -0.086, 0.868], [0.06, 0, 0], dTaperBot(0.86, 0.95), 0.012, 'rb_maxilla');
  box(Socket, [0.08, 0.03, 0.04], [0, -0.096, 0.822], [0.1, 0, 0], 0, 'rb_mouth');
  for (let i = 0; i < 4; i++) {
    box(Bone, [0.015, 0.018, 0.028], [-0.027 + i * 0.018, -0.114, 0.837], [0, 0, 0], 0, 'rb_tooth_up');
  }
  shape(Bone, [0.086, 0.056, 0.03], [0, -0.084, 0.8], [0.24, 0, 0.05], null, 0.008, 'rb_jaw');
  for (const sx of [-1, 1]) {
    box(Bone, [0.022, 0.042, 0.072], [sx * 0.061, -0.046, 0.84], [0.12, 0, sx * 0.08], 0, 'rb_jaw_ramus');
  }
  for (const tx of [-0.018, 0.0, 0.018]) {
    box(Bone, [0.015, 0.016, 0.022], [tx, -0.108 + Math.abs(tx) * 0.06, 0.806], [0.24, 0, 0.05], 0, 'rb_tooth_low');
  }
  // jagged dark skull cracks running down the right forehead
  const crackPts = [[0.018, 0.972], [0.038, 0.992], [0.03, 1.011]];
  for (let i = 0; i < crackPts.length - 1; i++) {
    const a = crackPts[i], b = crackPts[i + 1];
    const dx = b[0] - a[0], dz = b[1] - a[1];
    const len = Math.sqrt(dx * dx + dz * dz);
    const mx = (a[0] + b[0]) / 2, mz = (a[1] + b[1]) / 2;
    const ang = Math.atan2(dx, dz);
    boxWithM(Socket, [0.009, 0.022, len + 0.005], TRS([mx, surfY(mx, mz) - 0.001, mz], [0, ang, 0], null), 0, 'rb_crack');
  }

  // ---- battered tilted rusty kettle helm (tilted back/left so the scowl reads) ----
  const HM = TRS([-0.008, 0.03, 0.962], [-0.16, 0.20, 0.0], null);
  const hl = (loc, rot) => HM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  coneWithM(Rust, 11, 0.196, 0.176, 0.024, hl([0, 0, 0.005]), 'rb_helm_brim');
  icoWithM(Rust, [0.128, 0.122, 0.076], hl([0, 0, 0.034]), 2, 'rb_helm_dome');
  boxWithM(Socket, [0.036, 0.03, 0.022], hl([0.112, -0.148, 0.008]), 0, 'rb_helm_notch');
  for (let i = 0; i < 3; i++) {
    const a = -Math.PI / 2 + (i - 1) * 1.05;
    const M = hl([Math.cos(a) * 0.14, Math.sin(a) * 0.136, 0.03], [Math.PI / 2, 0, 0]);
    coneWithM(Rust, 4, 0.018, 0.007, 0.016, M, 'rb_helm_rivet');
  }

  // ---- ragged crimson cowl + drooping hood + shoulder mantle + tattered cloak ----
  ringLoft(Cloth, [
    { z: 0.818, rx: 0.164, ry: 0.102, cy: 0.048 },
    { z: 0.87, rx: 0.136, ry: 0.086, cy: 0.056 },
  ], 8, false, 'rb_cowl');
  tubePolyline(Cloth, [
    [0, 0.108, 0.978], [0.008, 0.16, 0.935], [0.028, 0.196, 0.862], [0.046, 0.214, 0.795],
  ], [0.074, 0.062, 0.044, 0.014], 5, [1, 0, 0], 'rb_hood_peak');
  shape(Cloth, [0.31, 0.11, 0.06], [0, 0.095, 0.835], [0.30, 0, 0], null, 0, 'rb_mantle_back');
  shape(Cloth, [0.148, 0.178, 0.05], [-0.158, 0.015, 0.822], [0.22, -0.30, 0], null, 0, 'rb_mantle_r');
  coneAt(ClothD, 4, 0.036, 0.0, 0.085, [-0.216, -0.03, 0.762], [Math.PI, 0, 0.785], 'rb_mantle_tatter_a');
  coneAt(Cloth, 4, 0.034, 0.0, 0.08, [-0.202, 0.05, 0.765], [Math.PI, 0, 0.785], 'rb_mantle_tatter_b');

  const capeZ = [0.845, 0.745, 0.60, 0.445, 0.295];
  const capeY = [0.108, 0.152, 0.195, 0.234, 0.256];
  const capeX = [0.0, -0.008, -0.022, -0.042, -0.056];
  const capeW = [0.165, 0.195, 0.215, 0.225, 0.208];
  ribbon(Cloth, capeZ.map((z, i) => [capeX[i], capeY[i], z]), capeW, 0.014, [1, 0, 0], 'rb_cloak');
  for (const dx of [-0.105, 0.088]) {
    const zs = [0.80, 0.58, 0.36];
    tubePolyline(Cloth, zs.map((z) => [
      interpDesc(capeZ, capeX, z) + dx, interpDesc(capeZ, capeY, z) + 0.018, z,
    ]), [0.022, 0.03, 0.024], 4, [1, 0, 0], 'rb_cloak_fold');
  }
  const tat = [
    { dx: -0.158, len: 0.11, r: 0.047, mat: ClothD },
    { dx: -0.05, len: 0.135, r: 0.052, mat: Cloth },
    { dx: 0.06, len: 0.115, r: 0.05, mat: ClothD },
    { dx: 0.14, len: 0.09, r: 0.04, mat: Cloth },
  ];
  for (const T of tat) {
    coneAt(T.mat, 4, T.r, 0.0, T.len, [-0.056 + T.dx, 0.264, 0.295 - T.len / 2 + 0.014], [Math.PI, 0, 0.785], 'rb_cloak_tatter');
  }
  icoAt(Socket, [0.028, 0.014, 0.034], [-0.106, 0.225, 0.52], [0.30, 0, 0.2], 1, 'rb_cloak_hole');
  icoAt(Socket, [0.024, 0.014, 0.03], [0.05, 0.251, 0.408], [0.30, 0, -0.25], 1, 'rb_cloak_hole');

  // ---- left (+X) shoulder: layered riveted rusty spaulder ----
  shape(Rust, [0.14, 0.172, 0.062], [0.19, 0.0, 0.842], [0, 0.36, 0], dTaperTop(0.78, 0.85), 0.018, 'rb_spaulder_top');
  shape(Rust, [0.115, 0.15, 0.05], [0.232, 0.0, 0.786], [0, 0.66, 0], dTaperTop(0.85, 0.9), 0, 'rb_spaulder_low');
  boxWithM(Socket, [0.022, 0.022, 0.03], TRS([0.224, -0.052, 0.838], [0, 0.4, 0.5], null), 0, 'rb_spaulder_rivet');
  boxWithM(Socket, [0.022, 0.022, 0.03], TRS([0.224, 0.052, 0.838], [0, 0.4, 0.5], null), 0, 'rb_spaulder_rivet');

  // ---- right (-X) arm + notched rusty sword with wrapped grip ----
  limb(Bone, [-0.175, 0.0, 0.80], [-0.254, -0.046, 0.71], 0.026, 0.032, 6, 'rb_uarm_r');
  icoAt(Bone, [0.039, 0.039, 0.039], [-0.257, -0.048, 0.707], null, 1, 'rb_elbow_r');
  const H = [-0.292, -0.155, 0.745];
  limb(Bone, [-0.257, -0.048, 0.707], H, 0.03, 0.022, 6, 'rb_farm_r');
  icoAt(Bone, [0.038, 0.04, 0.042], H, null, 1, 'rb_hand_r');
  const sdir = new Vector([-0.30, -0.22, 0.93]).normalized();
  const SM = frameMatrix(H, [sdir.x, sdir.y, sdir.z], [1, 0, 0]);
  const sm = (loc, rot) => SM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  diamondBlade(Rust, [
    { z: 0.04, cx: 0.0, hw: 0.04, ht: 0.013 },
    { z: 0.062, cx: -0.004, hw: 0.05, ht: 0.014 },
    { z: 0.10, cx: -0.002, hw: 0.043, ht: 0.012 },
    { z: 0.116, cx: 0.013, hw: 0.024, ht: 0.009 },
    { z: 0.136, cx: -0.002, hw: 0.044, ht: 0.012 },
    { z: 0.175, cx: 0.0, hw: 0.04, ht: 0.011 },
    { z: 0.192, cx: -0.015, hw: 0.022, ht: 0.008 },
    { z: 0.21, cx: 0.002, hw: 0.042, ht: 0.011 },
    { z: 0.255, cx: 0.006, hw: 0.036, ht: 0.01 },
    { z: 0.295, cx: 0.013, hw: 0.028, ht: 0.008 },
    { z: 0.335, cx: 0.024, hw: 0.004, ht: 0.003 },
  ], SM, 'rb_sword_blade');
  boxWithM(Rust, [0.16, 0.05, 0.03], sm([0, 0, 0.028], [0, 0.1, 0]), 0.007, 'rb_guard');
  boxWithM(Rust, [0.03, 0.05, 0.056], sm([0.076, 0, 0.024], [0, 0, 0.3]), 0, 'rb_quillon');
  boxWithM(Rust, [0.03, 0.05, 0.056], sm([-0.076, 0, 0.024], [0, 0, -0.3]), 0, 'rb_quillon');
  coneWithM(Wood, 5, 0.021, 0.021, 0.118, sm([0, 0, -0.04]), 'rb_grip');
  coneWithM(ClothD, 5, 0.026, 0.026, 0.014, sm([0, 0, -0.076]), 'rb_grip_wrap');
  coneWithM(ClothD, 5, 0.026, 0.026, 0.014, sm([0, 0, -0.04]), 'rb_grip_wrap');
  icoWithM(Rust, [0.031, 0.029, 0.035], sm([0, 0, -0.112]), 1, 'rb_pommel');
  for (const fz of [-0.078, -0.057, -0.036]) {
    boxWithM(Bone, [0.058, 0.022, 0.018], sm([0.0, -0.028, fz]), 0, 'rb_finger');
  }

  // ---- left (+X) arm + round plank shield with iron rim, cross bands and boss ----
  limb(Bone, [0.175, 0.0, 0.80], [0.252, -0.04, 0.705], 0.026, 0.032, 6, 'rb_uarm_l');
  icoAt(Bone, [0.039, 0.039, 0.039], [0.255, -0.043, 0.702], null, 1, 'rb_elbow_l');
  limb(Bone, [0.255, -0.043, 0.702], [0.228, -0.13, 0.665], 0.03, 0.024, 6, 'rb_farm_l');
  icoAt(Bone, [0.04, 0.042, 0.042], [0.222, -0.148, 0.66], null, 1, 'rb_hand_l');
  const yaw = 0.26;
  const sn = [Math.sin(yaw), -Math.cos(yaw), 0];
  const sr = [Math.cos(yaw), Math.sin(yaw), 0];
  const RM = frameMatrix([0.222, -0.182, 0.668], sn, sr);
  const rm = (loc, rot) => RM.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  coneWithM(Wood, 10, 0.15, 0.141, 0.028, rm([0, 0, -0.004]), 'rb_sh_wood');
  annulus(Rust, 10, 0.174, 0.136, 0.042, rm([0, 0, 0.004]), 'rb_sh_rim');
  // plank seams
  for (const gx of [-0.094, -0.044, 0.044, 0.094]) {
    const half = Math.sqrt(Math.max(0.001, 0.133 * 0.133 - gx * gx)) - 0.004;
    boxWithM(Socket, [0.007, half * 2, 0.012], rm([gx, 0, 0.0115]), 0, 'rb_sh_gap');
  }
  // iron cross bands
  boxWithM(Rust, [0.034, 0.284, 0.014], rm([0, 0, 0.016]), 0, 'rb_sh_band_v');
  boxWithM(Rust, [0.284, 0.034, 0.014], rm([0, 0, 0.016]), 0, 'rb_sh_band_h');
  coneWithM(Rust, 8, 0.068, 0.026, 0.056, rm([0, 0, 0.032]), 'rb_sh_boss', true);
  for (let i = 0; i < 6; i++) {
    const a = Math.PI / 6 + i * Math.PI / 3;
    coneWithM(Rust, 4, 0.017, 0.007, 0.014, rm([Math.cos(a) * 0.155, Math.sin(a) * 0.155, 0.03], [0, 0, 0]), 'rb_sh_rivet');
  }
  // back grip bar + skeletal fingers curling around the rim edge
  boxWithM(Wood, [0.034, 0.15, 0.03], rm([0, 0, -0.03]), 0, 'rb_sh_grip');
  for (const fy of [-0.042, 0.0, 0.042]) {
    boxWithM(Bone, [0.04, 0.027, 0.028], rm([0.15, fy, 0.025], [0, -0.12, 0]), 0, 'rb_sh_finger');
  }
}

// ---------------------------------------------------------------------------
// 2. BONEGUARD — elite skeletal knight
//    aged bone + dark gunmetal plate w/ verdigris-teal trim, layered spiked
//    pauldrons, rune-etched cuirass, teal glowing eyes, high-collared tattered
//    crimson cloak w/ teal emblem, crested open-face helm, ornate heavy halberd
//    (crescent blade, fluke, top spike, pennon), teal-rimmed tower shield w/ skull
// ---------------------------------------------------------------------------

function buildBoneguard() {
  const Bone = makeMat('BgBone', '#c9bda1', 0.70, 0.0);
  const Iron = makeMat('BgIron', '#414e5b', 0.42, 0.70);
  const Teal = makeMat('BgTeal', '#4f9f97', 0.38, 0.55);
  const Steel = makeMat('BgSteel', '#a9b7c3', 0.28, 0.86);
  const Cloak = makeMat('BgCloak', '#7e2331', 0.82, 0.0);
  const Socket = makeMat('BgSocket', '#0d0f16', 0.90, 0.0);
  const Glow = makeMat('BgGlow', '#63f4ea', 0.25, 0.0, '#46eadc', 4.2);

  // ---- heavy armored legs: sabaton + teal toecap, greave + trim, poleyn + spike, cuisse ----
  for (const sx of [-1, 1]) {
    shape(Iron, [0.126, 0.215, 0.086], [sx * 0.112, -0.045, 0.043], [0, 0, sx * 0.05], dTaperTop(0.84, 0.82), 0, 'bg_boot');
    box(Teal, [0.10, 0.066, 0.052], [sx * 0.112, -0.136, 0.03], [0, 0, sx * 0.05], 0, 'bg_toecap');
    limb(Iron, [sx * 0.112, -0.036, 0.078], [sx * 0.112, -0.026, 0.302], 0.06, 0.072, 6, 'bg_greave');
    limb(Teal, [sx * 0.112, -0.027, 0.268], [sx * 0.112, -0.027, 0.294], 0.076, 0.076, 5, 'bg_greave_band');
    icoAt(Iron, [0.066, 0.07, 0.062], [sx * 0.112, -0.038, 0.315], null, 1, 'bg_knee');
    coneAt(Teal, 4, 0.03, 0.006, 0.022, [sx * 0.112, -0.104, 0.315], [Math.PI / 2, 0, 0], 'bg_knee_stud');
    limb(Steel, [sx * 0.142, -0.045, 0.32], [sx * 0.202, -0.075, 0.366], 0.026, 0.003, 5, 'bg_knee_spike');
    limb(Iron, [sx * 0.112, -0.012, 0.33], [sx * 0.10, 0.005, 0.525], 0.062, 0.08, 6, 'bg_cuisse');
  }

  // ---- faulds + teal rim, layered tassets, teal belt, diamond buckle, crimson hip sash ----
  ringLoft(Iron, [
    { z: 0.445, rx: 0.225, ry: 0.172, cy: 0.012 },
    { z: 0.5, rx: 0.208, ry: 0.16, cy: 0.01 },
    { z: 0.558, rx: 0.19, ry: 0.146, cy: 0.008 },
  ], 8, false, 'bg_faulds');
  ringLoft(Teal, [
    { z: 0.43, rx: 0.229, ry: 0.176, cy: 0.012 },
    { z: 0.462, rx: 0.222, ry: 0.17, cy: 0.012 },
  ], 8, false, 'bg_fauld_rim');
  const tassetM = TRS([0, -0.168, 0.43], [-0.10, 0, 0], null);
  extrudePoly(Iron, [
    [-0.085, 0.09], [0.085, 0.09], [0.096, -0.01], [0.062, -0.105], [0.0, -0.158], [-0.062, -0.105], [-0.096, -0.01],
  ], 0.03, tassetM, 0, 'bg_tasset_f');
  const tm2 = (loc, rot) => tassetM.matmul(TRS(loc, rot || null, null));
  boxWithM(Teal, [0.062, 0.024, 0.02], tm2([-0.034, -0.018, -0.094], [0, 0.68, 0]), 0, 'bg_tasset_vl');
  boxWithM(Teal, [0.062, 0.024, 0.02], tm2([0.034, -0.018, -0.094], [0, -0.68, 0]), 0, 'bg_tasset_vr');
  coneWithM(Steel, 4, 0.024, 0.006, 0.024, tm2([0, -0.03, 0.01], [Math.PI / 2, 0, 0]), 'bg_tasset_stud');
  for (const sx of [-1, 1]) {
    shape(Iron, [0.055, 0.175, 0.225], [sx * 0.213, 0.008, 0.405], [0, sx * 0.17, 0], dTaperBot(1, 0.72), 0, 'bg_tasset_s');
    box(Teal, [0.06, 0.142, 0.03], [sx * 0.231, 0.008, 0.31], [0, sx * 0.17, 0], 0, 'bg_tasset_s_trim');
  }
  ringLoft(Teal, [
    { z: 0.552, rx: 0.194, ry: 0.152, cy: 0.008 },
    { z: 0.59, rx: 0.198, ry: 0.156, cy: 0.008 },
  ], 8, false, 'bg_belt');
  box(Steel, [0.072, 0.03, 0.072], [0, -0.146, 0.571], [0, 0.785, 0], 0, 'bg_buckle');
  icoAt(Teal, [0.027, 0.022, 0.027], [0, -0.166, 0.571], null, 1, 'bg_buckle_gem');
  extrudePoly(Cloak, [
    [-0.042, 0.56], [0.042, 0.56], [0.05, 0.46], [0.028, 0.36], [0.008, 0.405], [-0.012, 0.335], [-0.034, 0.39], [-0.05, 0.455],
  ], 0.022, TRS([-0.112, -0.248, 0.0], [-0.18, 0, -0.16], null), 0, 'bg_hip_sash');

  // ---- layered rune-etched cuirass with plackart, teal gorget, glowing emblem ----
  ringLoft(Iron, [
    { z: 0.565, rx: 0.182, ry: 0.142, cy: 0.008 },
    { z: 0.628, rx: 0.208, ry: 0.156, cy: 0.005 },
    { z: 0.70, rx: 0.236, ry: 0.172, cy: 0.0 },
    { z: 0.768, rx: 0.226, ry: 0.16, cy: 0.0 },
    { z: 0.832, rx: 0.132, ry: 0.108, cy: 0.0 },
  ], 8, false, 'bg_cuirass');
  ringLoft(Iron, [
    { z: 0.572, rx: 0.19, ry: 0.148, cy: 0.008 },
    { z: 0.615, rx: 0.212, ry: 0.16, cy: 0.006 },
    { z: 0.652, rx: 0.222, ry: 0.164, cy: 0.004 },
  ], 8, false, 'bg_plackart');
  box(Steel, [0.022, 0.032, 0.2], [0, -0.166, 0.705], null, 0, 'bg_chest_ridge');
  box(Teal, [0.085, 0.03, 0.085], [0, -0.176, 0.725], [0, 0.785, 0], 0, 'bg_emblem');
  icoAt(Glow, [0.026, 0.02, 0.034], [0, -0.196, 0.725], null, 1, 'bg_emblem_glow');
  // engraved teal runes on the breastplate
  box(Teal, [0.014, 0.022, 0.062], [0.105, -0.158, 0.75], [0, 0.1, 0], 0, 'bg_rune');
  box(Teal, [0.038, 0.022, 0.014], [0.122, -0.156, 0.765], [0, 0.55, 0], 0, 'bg_rune');
  box(Teal, [0.014, 0.022, 0.052], [-0.105, -0.158, 0.748], [0, -0.1, 0], 0, 'bg_rune');
  box(Teal, [0.034, 0.022, 0.014], [-0.12, -0.156, 0.735], [0, -0.55, 0], 0, 'bg_rune');
  ringLoft(Teal, [
    { z: 0.822, rx: 0.14, ry: 0.122 },
    { z: 0.862, rx: 0.106, ry: 0.096 },
  ], 6, false, 'bg_gorget');

  // ---- huge layered spiked pauldrons ----
  for (const sx of [-1, 1]) {
    shape(Iron, [0.215, 0.255, 0.1], [sx * 0.255, 0.0, 0.852], [0, sx * 0.30, 0], dTaperBot(0.86, 0.9), 0.026, 'bg_pauldron_top');
    box(Teal, [0.03, 0.22, 0.032], [sx * 0.258, 0.0, 0.902], [0, sx * 0.30, 0], 0, 'bg_pauldron_ridge');
    shape(Iron, [0.185, 0.232, 0.078], [sx * 0.305, 0.0, 0.782], [0, sx * 0.52, 0], null, 0, 'bg_pauldron_mid');
    box(Teal, [0.024, 0.218, 0.03], [sx * 0.352, 0.0, 0.752], [0, sx * 0.52, 0], 0, 'bg_pauldron_mid_trim');
    shape(Iron, [0.16, 0.2, 0.065], [sx * 0.335, 0.0, 0.722], [0, sx * 0.70, 0], null, 0, 'bg_pauldron_low');
    box(Teal, [0.022, 0.185, 0.028], [sx * 0.37, 0.0, 0.698], [0, sx * 0.70, 0], 0, 'bg_pauldron_low_trim');
    limb(Teal, [sx * 0.262, 0.005, 0.895], [sx * 0.296, 0.015, 0.995], 0.038, 0.004, 5, 'bg_spike_a');
    limb(Teal, [sx * 0.342, 0.02, 0.79], [sx * 0.386, 0.045, 0.855], 0.028, 0.003, 5, 'bg_spike_b');
    limb(Steel, [sx * 0.275, -0.1, 0.83], [sx * 0.302, -0.168, 0.882], 0.024, 0.003, 4, 'bg_spike_c');
  }

  // ---- high-collared tattered crimson cloak with folds, holes and teal emblem ----
  // jagged twin standing-collar wings flaring up behind the helm
  for (const sx of [-1, 1]) {
    extrudePoly(Cloak, [
      [-0.078, 0.0], [0.078, 0.0], [0.088, 0.105], [0.058, 0.192], [0.022, 0.142], [-0.022, 0.188], [-0.078, 0.118],
    ], 0.04, TRS([sx * 0.088, 0.122, 0.845], [-0.30, sx * 0.55, 0], null), 0, 'bg_collar_wing');
  }
  shape(Cloak, [0.36, 0.15, 0.085], [0, 0.085, 0.852], [0.24, 0, 0], null, 0, 'bg_mantle');
  const capeZ = [0.85, 0.72, 0.55, 0.38, 0.24];
  const capeY = [0.118, 0.185, 0.243, 0.285, 0.305];
  const capeX = [0.0, 0.006, 0.02, 0.035, 0.04];
  const capeW = [0.2, 0.238, 0.258, 0.252, 0.235];
  ribbon(Cloak, capeZ.map((z, i) => [capeX[i], capeY[i], z]), capeW, 0.016, [1, 0, 0], 'bg_cloak');
  for (const dx of [-0.115, 0.1]) {
    const zs = [0.8, 0.6, 0.38];
    tubePolyline(Cloak, zs.map((z) => [
      interpDesc(capeZ, capeX, z) + dx, interpDesc(capeZ, capeY, z) + 0.021, z,
    ]), [0.024, 0.03, 0.026], 4, [1, 0, 0], 'bg_cloak_fold');
  }
  const gTat = [
    { dx: -0.19, len: 0.13, r: 0.055 },
    { dx: -0.08, len: 0.155, r: 0.06 },
    { dx: 0.055, len: 0.13, r: 0.062 },
  ];
  for (const T of gTat) {
    coneAt(Cloak, 4, T.r, 0.0, T.len, [0.04 + T.dx, 0.312, 0.24 - T.len / 2 + 0.016], [Math.PI, 0, 0.785], 'bg_tatter');
  }
  icoAt(Socket, [0.03, 0.015, 0.036], [-0.072, 0.281, 0.47], [0.30, 0, 0.2], 1, 'bg_cloak_hole');
  icoAt(Socket, [0.03, 0.015, 0.034], [0.142, 0.196, 0.73], [0.30, 0, -0.25], 1, 'bg_cloak_hole');
  // teal heraldic emblem on the back of the cloak
  const E = TRS([0.016, 0.248, 0.606], [0.30, 0, 0], null);
  const em = (loc, rot) => E.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  boxWithM(Teal, [0.105, 0.022, 0.105], em([0, 0, 0], [0, 0.785, 0]), 0, 'bg_cloak_emblem');
  boxWithM(Socket, [0.062, 0.024, 0.062], em([0, 0.006, 0], [0, 0.785, 0]), 0, 'bg_cloak_emblem_in');
  icoWithM(Glow, [0.021, 0.014, 0.028], em([0, 0.02, 0]), 1, 'bg_cloak_emblem_glow');
  boxWithM(Teal, [0.075, 0.02, 0.02], em([0, 0.002, 0.094]), 0, 'bg_cloak_emblem_bar');
  boxWithM(Teal, [0.075, 0.02, 0.02], em([0, 0.002, -0.094]), 0, 'bg_cloak_emblem_bar');

  // ---- aged skull + glowing teal eyes + open-face crested helm ----
  limb(Bone, [0, 0.012, 0.82], [0, -0.008, 0.872], 0.032, 0.03, 6, 'bg_neck');
  icoAt(Bone, [0.11, 0.102, 0.108], [0, -0.028, 0.905], null, 2, 'bg_cranium', true);
  for (const sx of [-1, 1]) {
    box(Bone, [0.03, 0.055, 0.03], [sx * 0.092, -0.072, 0.878], [0, 0, sx * 0.25], 0, 'bg_cheek');
    icoAt(Socket, [0.041, 0.03, 0.043], [sx * 0.047, -0.102, 0.923], null, 1, 'bg_socket');
    icoAt(Glow, [0.023, 0.017, 0.027], [sx * 0.047, -0.122, 0.923], [0, -sx * 0.28, 0], 1, 'bg_eye');
    box(Bone, [0.022, 0.042, 0.07], [sx * 0.05, -0.036, 0.824], [0.12, 0, sx * 0.08], 0, 'bg_jaw_ramus');
  }
  box(Socket, [0.01, 0.022, 0.034], [0.094, -0.078, 0.94], [0.1, 0, 0.32], 0, 'bg_skull_crack');
  icoAt(Socket, [0.02, 0.016, 0.03], [0, -0.121, 0.882], [0.1, 0.785, 0], 1, 'bg_nose');
  shape(Bone, [0.086, 0.06, 0.05], [0, -0.085, 0.853], [0.05, 0, 0], dTaperBot(0.88, 0.92), 0, 'bg_maxilla');
  box(Socket, [0.076, 0.03, 0.034], [0, -0.096, 0.812], [0.1, 0, 0], 0, 'bg_mouth');
  for (const tx of [-0.028, -0.009, 0.011, 0.029]) {
    box(Bone, [0.0145, 0.016, 0.027], [tx, -0.112, 0.825], [0, 0, 0], 0, 'bg_tooth_up');
  }
  shape(Bone, [0.082, 0.056, 0.03], [0, -0.08, 0.791], [0.18, 0, 0.04], null, 0, 'bg_jaw');
  for (const tx of [-0.013, 0.013]) {
    box(Bone, [0.015, 0.014, 0.02], [tx, -0.106, 0.802], [0.18, 0, 0.04], 0, 'bg_tooth_low');
  }
  // helm: gunmetal dome, teal brow band + steel nasal diamond w/ glow gem, cheek guards, neck guard
  icoAt(Iron, [0.126, 0.12, 0.078], [0, 0.0, 0.975], null, 2, 'bg_helm_dome');
  box(Teal, [0.212, 0.044, 0.042], [0, -0.098, 0.969], [-0.12, 0, 0], 0, 'bg_brow_band');
  box(Steel, [0.052, 0.036, 0.088], [0, -0.116, 0.972], [-0.1, 0.785, 0], 0, 'bg_nasal_plate');
  icoAt(Teal, [0.018, 0.016, 0.022], [0, -0.142, 0.986], null, 1, 'bg_brow_gem');
  for (const sx of [-1, 1]) {
    shape(Iron, [0.036, 0.088, 0.115], [sx * 0.102, -0.045, 0.892], [0, 0, -sx * 0.08], dTaperBot(1, 0.68), 0, 'bg_cheek_guard');
    limb(Teal, [sx * 0.105, 0.005, 1.0], [sx * 0.168, 0.045, 1.04], 0.028, 0.003, 5, 'bg_helm_horn');
  }
  shape(Iron, [0.19, 0.048, 0.09], [0, 0.108, 0.922], [0.3, 0, 0], null, 0, 'bg_neckguard');
  // tall swept teal crest fin
  finYZ(Teal, 0.0, [
    [-0.108, 0.985], [-0.098, 1.025], [-0.055, 1.052], [0.005, 1.07], [0.04, 1.048],
    [0.075, 1.06], [0.1, 1.022], [0.135, 1.03], [0.155, 0.985], [0.165, 0.945],
    [0.105, 0.965], [0.03, 0.978], [-0.045, 0.982], [-0.09, 0.972],
  ], 0.038, 0, 'bg_crest');
  // steel comb base strip hugging the dome crown
  box(Steel, [0.05, 0.15, 0.026], [0, 0.02, 1.036], [0.06, 0, 0], 0, 'bg_crest_comb');

  // ---- right (-X) arm + ornate heavy halberd (held out clear of the pauldron) ----
  limb(Iron, [-0.235, 0.0, 0.8], [-0.292, -0.04, 0.70], 0.062, 0.052, 6, 'bg_uarm_r');
  icoAt(Iron, [0.058, 0.058, 0.056], [-0.294, -0.042, 0.698], null, 1, 'bg_elbow_r');
  const px = -0.326, py = -0.188;
  limb(Iron, [-0.292, -0.043, 0.698], [-0.318, -0.152, 0.735], 0.052, 0.045, 6, 'bg_farm_r');
  icoAt(Iron, [0.05, 0.056, 0.054], [-0.322, -0.172, 0.742], null, 1, 'bg_hand_r');

  limb(Iron, [px, py, 0.018], [px, py, 0.975], 0.024, 0.024, 6, 'bg_hal_shaft');
  limb(Steel, [px, py, 0.03], [px, py, 0.0], 0.03, 0.005, 4, 'bg_hal_butt');
  limb(Teal, [px, py, 0.25], [px, py, 0.276], 0.031, 0.031, 5, 'bg_hal_band');
  limb(Teal, [px, py, 0.545], [px, py, 0.571], 0.031, 0.031, 5, 'bg_hal_band');
  limb(Iron, [px, py, 0.885], [px, py, 0.995], 0.044, 0.034, 6, 'bg_hal_socket');
  limb(Teal, [px, py, 0.858], [px, py, 0.884], 0.037, 0.037, 6, 'bg_hal_collar');
  // large bearded crescent axe blade (-X side) with teal rune inlay
  const halM = TRS([px, py, 0.0], null, null);
  extrudePoly(Steel, [
    [-0.012, 0.985], [-0.052, 1.012], [-0.088, 1.036], [-0.078, 0.996], [-0.09, 0.964],
    [-0.076, 0.932], [-0.086, 0.898], [-0.076, 0.862], [-0.046, 0.838], [-0.028, 0.872],
    [-0.01, 0.888],
  ], 0.04, halM, 0, 'bg_hal_blade');
  // hooked fluke (+X side)
  extrudePoly(Steel, [
    [0.01, 0.972], [0.055, 0.982], [0.082, 0.957], [0.108, 0.92], [0.09, 0.91],
    [0.06, 0.932], [0.012, 0.905],
  ], 0.03, halM, 0, 'bg_hal_fluke');
  // top spike
  limb(Steel, [px, py, 0.982], [px, py, 1.076], 0.038, 0.004, 4, 'bg_hal_tip', { xHint: [0.707, 0.707, 0] });
  // teal rune inlay on blade faces
  box(Teal, [0.014, 0.046, 0.062], [px - 0.044, py, 0.954], null, 0, 'bg_hal_rune');
  box(Teal, [0.038, 0.046, 0.013], [px - 0.034, py, 0.98], null, 0, 'bg_hal_rune');
  // tattered crimson pennon hanging in front of the shaft with teal diamond
  extrudePoly(Cloak, [
    [-0.01, 0.902], [-0.046, 0.892], [-0.08, 0.854], [-0.088, 0.79], [-0.06, 0.816],
    [-0.06, 0.75], [-0.034, 0.8], [-0.02, 0.762], [-0.008, 0.86],
  ], 0.016, TRS([px, py - 0.026, 0.0], null, null), 0, 'bg_hal_pennon');
  box(Teal, [0.03, 0.024, 0.03], [px - 0.044, py - 0.026, 0.842], [0, 0.785, 0], 0, 'bg_hal_pennon_gem');

  // ---- left (+X) arm + teal-rimmed tower shield with skull & runes ----
  limb(Iron, [0.235, 0.0, 0.8], [0.30, -0.032, 0.70], 0.062, 0.052, 6, 'bg_uarm_l');
  icoAt(Iron, [0.058, 0.058, 0.056], [0.302, -0.034, 0.698], null, 1, 'bg_elbow_l');
  limb(Iron, [0.302, -0.035, 0.698], [0.286, -0.132, 0.668], 0.052, 0.046, 6, 'bg_farm_l');
  icoAt(Iron, [0.048, 0.054, 0.052], [0.278, -0.15, 0.662], null, 1, 'bg_hand_l');

  const S = TRS([0.24, -0.172, 0.63], [0, 0, 0.22], null);
  const sl = (loc, rot) => S.matmul(TRS(loc || [0, 0, 0], rot || null, null));
  const outer = [
    [-0.135, 0.215], [-0.15, 0.165], [-0.156, 0.02], [-0.132, -0.125], [-0.075, -0.225],
    [0.0, -0.285], [0.075, -0.225], [0.132, -0.125], [0.156, 0.02], [0.15, 0.165], [0.135, 0.215],
  ];
  extrudePoly(Teal, outer, 0.046, S, 0, 'bg_shield_rim');
  const inner = outer.map((p) => [p[0] * 0.79, p[1] * 0.84 - 0.008]);
  extrudePoly(Iron, inner, 0.026, sl([0, -0.024, 0]), 0, 'bg_shield_face');
  boxWithM(Teal, [0.03, 0.024, 0.29], sl([0, -0.038, -0.02]), 0, 'bg_shield_rib_v');
  boxWithM(Teal, [0.18, 0.024, 0.03], sl([0, -0.038, 0.1]), 0, 'bg_shield_rib_h');
  // embossed skull badge
  icoWithM(Bone, [0.05, 0.026, 0.054], sl([0, -0.05, 0.108]), 1, 'bg_sh_skull');
  boxWithM(Bone, [0.044, 0.024, 0.032], sl([0, -0.052, 0.048]), 0, 'bg_sh_skull_jaw');
  boxWithM(Socket, [0.017, 0.02, 0.02], sl([-0.02, -0.07, 0.11]), 0, 'bg_sh_skull_eye');
  boxWithM(Socket, [0.017, 0.02, 0.02], sl([0.02, -0.07, 0.11]), 0, 'bg_sh_skull_eye');
  // lower runes + steel studs
  boxWithM(Teal, [0.014, 0.022, 0.072], sl([-0.032, -0.036, -0.1]), 0, 'bg_sh_rune');
  boxWithM(Teal, [0.034, 0.022, 0.014], sl([-0.02, -0.036, -0.068], [0, 0.6, 0]), 0, 'bg_sh_rune');
  boxWithM(Teal, [0.014, 0.022, 0.072], sl([0.032, -0.036, -0.1]), 0, 'bg_sh_rune');
  for (const sx of [-1, 1]) {
    coneWithM(Steel, 4, 0.02, 0.006, 0.022, sl([sx * 0.095, -0.042, 0.165], [Math.PI / 2, 0, 0]), 'bg_sh_stud');
    coneWithM(Steel, 4, 0.018, 0.006, 0.02, sl([sx * 0.085, -0.042, -0.13], [Math.PI / 2, 0, 0]), 'bg_sh_stud');
  }
  boxWithM(Iron, [0.036, 0.03, 0.15], sl([0, 0.03, -0.01]), 0, 'bg_shield_grip');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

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

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);
  curMats = [];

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
  rattlebones: { name: 'mini_rattlebones', height: [0.92, 1.08] },
  boneguard: { name: 'mini_boneguard', height: [0.92, 1.08] },
};

function measureParts() {
  let tris = 0, verts = 0;
  const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
  const byMat = {};
  const pt = [];
  for (const p of parts) {
    const me = p.data;
    me.calc_loop_triangles();
    const t = me.loop_triangles.length;
    tris += t;
    verts += me.vertices.length;
    const mname = me.materials[0] ? me.materials[0].name : 'none';
    byMat[mname] = (byMat[mname] || 0) + t;
    if (t >= 24) pt.push([p.name, t]);
    for (const v of me.vertices) {
      const c = [v.co.x, v.co.y, v.co.z];
      for (let k = 0; k < 3; k++) {
        if (c[k] < mn[k]) mn[k] = c[k];
        if (c[k] > mx[k]) mx[k] = c[k];
      }
    }
  }
  pt.sort((a, c) => c[1] - a[1]);
  return { tris, verts, mn, mx, byMat, topParts: pt.slice(0, 220) };
}

function validate(spec, m) {
  const errs = [];
  if (m.tris > 2800) errs.push(`tris ${m.tris} > 2800`);
  const matCount = Object.keys(m.byMat).length;
  if (matCount > 7) errs.push(`materials ${matCount} > 7`);
  if (Math.abs(m.mn[2]) > 0.004) errs.push(`not grounded (minZ=${m.mn[2].toFixed(4)})`);
  if (m.mx[2] < spec.height[0] || m.mx[2] > spec.height[1]) {
    errs.push(`height ${m.mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const foot = Math.max(Math.abs(m.mn[0]), Math.abs(m.mx[0]), Math.abs(m.mn[1]), Math.abs(m.mx[1]));
  if (foot > 0.42) {
    errs.push(`footprint ${foot.toFixed(4)} > 0.42 (min ${m.mn.map((v) => v.toFixed(3))} max ${m.mx.map((v) => v.toFixed(3))})`);
  }
  return errs;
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
  const m = { tris, verts: mesh.vertices.length, mn, mx, byMat: {} };
  for (const n of matList) m.byMat[n] = 1;
  const errs = validate(spec, m);
  if (matList.length > 7) errs.push(`material slots ${matList.length} > 7`);
  if (errs.length) {
    return {
      failed: true, key, name, tris, verts: m.verts, materials: matList,
      bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) }, errs,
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
    failed: false,
    tris,
    verts: m.verts,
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
    title: `mini_${key} - Wave 2 Iteration QA`,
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
  { key: 'rattlebones', fn: buildRattlebones, framing: 1.04 },
  { key: 'boneguard', fn: buildBoneguard, framing: 1.04 },
];

if (!FAST) await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && ONLY.indexOf(b.key) === -1) continue;
  cleanupMini();
  parts = [];
  b.fn();
  if (FAST) {
    const m = measureParts();
    const spec = SPECS[b.key];
    results.push({
      key: b.key, fast: true, tris: m.tris, verts: m.verts, byMat: m.byMat,
      bounds: { min: m.mn.map((v) => +v.toFixed(4)), max: m.mx.map((v) => +v.toFixed(4)) },
      errs: validate(spec, m),
      topParts: m.topParts,
      nParts: parts.length,
    });
    continue;
  }
  const stats = await finalizeAndExport(b.key);
  if (stats.failed) {
    throw new Error(`${stats.name} validation failed: ${stats.errs.join('; ')} | bounds ${JSON.stringify(stats.bounds)}`);
  }
  const sheet = await renderSheet(b.key, stats.bounds.max[2], b.framing);
  results.push({
    key: b.key,
    name: stats.name,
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

return { minis: results };
