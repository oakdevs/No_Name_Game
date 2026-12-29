// Baku Psychoscript: builds 5 unique roster/character tabletop miniatures
// (single joined multi-material GLB each, <=2800 tris, <=7 materials, faces -Y,
// feet at Z=0, footprint within +-0.42, infantry height 0.92-1.08) and renders
// a 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-citadel \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_citadel.js
//
// Outputs:
//   assets/models/units/mini_dune_duelist.glb
//   assets/models/units/mini_garrison_captain.glb
//   assets/models/units/mini_citadel_warden.glb
//   assets/models/units/mini_wall_archer.glb
//   assets/models/units/mini_trial_sentinel.glb
//   /tmp/baku_qa/sheet_mini_<key>.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Materials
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

function makeMat(name, hex, rough, metal, emitHex, emitStrength, track) {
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
  if (track !== false) miniMats.push(m);
  return m;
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
// halfThick: number, widthDirs: constant [x,y,z] or per-point array.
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

// Faced disc in a local frame M: circular slab along local +Y from y0 to y1.
function discLocal(mat, M, y0, y1, r, sides, name, r2) {
  return limb(mat, tf(M, 0, y0, 0), tf(M, 0, y1, 0), r, r2 ?? r, sides, name);
}

// ===========================================================================
// 1. mini_dune_duelist — swashbuckling desert duelist
//    sand/gold sash + turban, teal scarf, curved scimitar, parrying buckler
// ===========================================================================

function buildDuneDuelist() {
  const Sand = makeMat('DuneSandCloth', '#dcc59b', 0.74, 0.0);
  const Gold = makeMat('DuneGoldTrim', '#d9a03a', 0.30, 0.75);
  const Bronze = makeMat('DuneBronzeLeather', '#875633', 0.60, 0.30);
  const Teal = makeMat('DuneTealCloth', '#1f6a76', 0.72, 0.0);
  const Steel = makeMat('DuneScimitarSteel', '#d6dee9', 0.22, 0.88);
  const Skin = makeMat('DuneSkin', '#b97e58', 0.64, 0.0);
  const Dark = makeMat('DuneDark', '#33251e', 0.76, 0.0);

  // ---- legs: staggered fencing stance, baggy sand trousers ----
  // left (+X) forward
  boxAt(Bronze, [0.125, 0.205, 0.095], [0.118, -0.075, 0.0475], [0, 0, 0.10], 0.022, 'dd_boot_l');
  limb(Gold, [0.130, -0.160, 0.050], [0.150, -0.212, 0.090], 0.030, 0.006, 5, 'dd_toecurl_l');
  limb(Sand, [0.118, -0.058, 0.30], [0.118, -0.078, 0.085], 0.078, 0.052, 8, 'dd_shin_l');
  limb(Gold, [0.118, -0.072, 0.092], [0.118, -0.075, 0.122], 0.059, 0.059, 8, 'dd_ankle_l');
  limb(Sand, [0.098, 0.0, 0.50], [0.118, -0.058, 0.30], 0.102, 0.078, 8, 'dd_thigh_l');
  icoAt(Bronze, [0.058, 0.042, 0.052], [0.118, -0.128, 0.292], null, 1, 'dd_knee_l');
  // right (-X) trailing
  boxAt(Bronze, [0.125, 0.205, 0.095], [-0.135, 0.075, 0.0475], [0, 0, -0.22], 0.022, 'dd_boot_r');
  limb(Gold, [-0.172, -0.088, 0.050], [-0.196, -0.140, 0.090], 0.030, 0.006, 5, 'dd_toecurl_r');
  limb(Sand, [-0.132, 0.058, 0.30], [-0.135, 0.078, 0.085], 0.078, 0.052, 8, 'dd_shin_r');
  limb(Gold, [-0.133, 0.072, 0.092], [-0.134, 0.075, 0.122], 0.059, 0.059, 8, 'dd_ankle_r');
  limb(Sand, [-0.098, 0.0, 0.50], [-0.132, 0.058, 0.30], 0.102, 0.078, 8, 'dd_thigh_r');

  // ---- hips / teal tunic skirt ----
  ringLoft(Teal, [
    { z: 0.355, rx: 0.200, ry: 0.155, cy: 0.005 },
    { z: 0.450, rx: 0.172, ry: 0.132, cy: 0.005 },
    { z: 0.520, rx: 0.150, ry: 0.115, cy: 0.003 },
  ], 10, false, 'dd_tunic_skirt');
  boxAt(Gold, [0.112, 0.028, 0.032], [0, -0.146, 0.372], [-0.10, 0, 0.04], 0.008, 'dd_skirt_hem');

  // ---- torso: teal tunic + light bronze scale cuirass ----
  ringLoft(Teal, [
    { z: 0.515, rx: 0.145, ry: 0.112 },
    { z: 0.620, rx: 0.166, ry: 0.122 },
    { z: 0.710, rx: 0.178, ry: 0.126 },
    { z: 0.755, rx: 0.105, ry: 0.086 },
  ], 10, false, 'dd_torso');
  ringLoft(Bronze, [
    { z: 0.565, rx: 0.163, ry: 0.125 },
    { z: 0.635, rx: 0.184, ry: 0.136 },
    { z: 0.705, rx: 0.180, ry: 0.130 },
    { z: 0.745, rx: 0.112, ry: 0.092 },
  ], 10, false, 'dd_cuirass');
  ringLoft(Gold, [
    { z: 0.552, rx: 0.168, ry: 0.129 },
    { z: 0.582, rx: 0.174, ry: 0.133 },
  ], 10, false, 'dd_cuirass_band');
  icoAt(Gold, [0.032, 0.018, 0.042], [0, -0.142, 0.660], null, 1, 'dd_chest_gem');
  // sand/gold diagonal chest sash
  ribbon(Sand, [
    [-0.115, -0.095, 0.748], [-0.045, -0.142, 0.690],
    [0.035, -0.150, 0.624], [0.118, -0.122, 0.552],
  ], [0.042, 0.048, 0.048, 0.044], 0.012, [
    [0.66, 0.2, 0.72], [0.68, 0.2, 0.70], [0.68, 0.2, 0.70], [0.66, 0.25, 0.70],
  ], 'dd_chest_sash');

  // ---- waist sash + knot + flowing sand/gold sash tail ----
  ringLoft(Sand, [
    { z: 0.475, rx: 0.172, ry: 0.138 },
    { z: 0.538, rx: 0.168, ry: 0.134 },
  ], 10, false, 'dd_waist_sash');
  ringLoft(Gold, [
    { z: 0.512, rx: 0.175, ry: 0.140 },
    { z: 0.540, rx: 0.171, ry: 0.136 },
  ], 10, false, 'dd_sash_band');
  icoAt(Gold, [0.040, 0.032, 0.038], [0.152, -0.070, 0.510], null, 1, 'dd_sash_knot');
  ribbon(Sand, [
    [0.145, 0.060, 0.500], [0.212, 0.152, 0.452],
    [0.266, 0.242, 0.362], [0.292, 0.318, 0.248],
  ], [0.048, 0.068, 0.076, 0.060], 0.009, [0.78, -0.55, 0.22], 'dd_sash_tail');
  ribbon(Gold, [
    [0.288, 0.306, 0.270], [0.298, 0.342, 0.178],
  ], [0.070, 0.058], 0.011, [0.78, -0.55, 0.22], 'dd_sash_tip');

  // ---- neck scarf cowl + trailing teal scarf ----
  ringLoft(Sand, [
    { z: 0.735, rx: 0.134, ry: 0.110 },
    { z: 0.790, rx: 0.108, ry: 0.092 },
    { z: 0.812, rx: 0.078, ry: 0.070 },
  ], 10, false, 'dd_scarf_cowl');
  icoAt(Gold, [0.030, 0.022, 0.034], [0, -0.108, 0.772], null, 1, 'dd_scarf_clasp');
  ribbon(Teal, [
    [0.075, 0.070, 0.778], [0.145, 0.158, 0.730],
    [0.205, 0.248, 0.652], [0.242, 0.318, 0.560],
  ], [0.034, 0.052, 0.062, 0.050], 0.008, [
    [0.6, -0.5, 0.6], [0.55, -0.45, 0.7], [0.5, -0.4, 0.76], [0.45, -0.35, 0.82],
  ], 'dd_scarf_tail');

  // ---- right (-X) arm + curved scimitar ----
  limb(Teal, [-0.205, 0.0, 0.70], [-0.275, -0.050, 0.615], 0.062, 0.052, 8, 'dd_uarm_r');
  icoAt(Bronze, [0.088, 0.092, 0.072], [-0.235, 0.0, 0.735], null, 1, 'dd_pauldron_r');
  boxAt(Bronze, [0.130, 0.160, 0.060], [-0.262, -0.015, 0.688], [0, -0.45, 0], 0.015, 'dd_pauldron_lame_r');
  icoAt(Gold, [0.026, 0.026, 0.026], [-0.238, -0.012, 0.792], null, 1, 'dd_pauldron_stud_r');
  icoAt(Gold, [0.052, 0.052, 0.052], [-0.275, -0.050, 0.615], null, 1, 'dd_elbow_r');
  limb(Bronze, [-0.275, -0.050, 0.615], [-0.292, -0.168, 0.665], 0.056, 0.048, 8, 'dd_forearm_r');
  icoAt(Skin, [0.045, 0.045, 0.046], [-0.292, -0.176, 0.668], null, 1, 'dd_hand_r');

  const handR = [-0.292, -0.176, 0.668];
  const bDir = new Vector([-0.22, -0.48, 0.85]).normalized();
  const gp = new Vector(handR).add(bDir.mul(0.050));
  const SM = frameMatrix([gp.x, gp.y, gp.z], [bDir.x, bDir.y, bDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.018, cx: 0.000, hw: 0.030, ht: 0.012 },
    { z: 0.085, cx: 0.012, hw: 0.046, ht: 0.013 },
    { z: 0.185, cx: 0.045, hw: 0.050, ht: 0.011 },
    { z: 0.265, cx: 0.088, hw: 0.038, ht: 0.009 },
    { z: 0.320, cx: 0.130, hw: 0.018, ht: 0.006 },
    { z: 0.342, cx: 0.158, hw: 0.004, ht: 0.003 },
  ], SM, 'dd_scimitar');
  boxWithM(Gold, [0.155, 0.045, 0.032], SM, 0.008, 'dd_guard');
  boxWithM(Bronze, [0.036, 0.034, 0.095], SM.matmul(Matrix.Translation(Vector([0, 0, -0.045]))), 0.008, 'dd_grip');
  icoAt(Gold, [0.028, 0.027, 0.028], tf(SM, 0, 0, -0.102), null, 1, 'dd_pommel');

  // ---- left (+X) arm + round parrying buckler ----
  limb(Teal, [0.205, 0.0, 0.70], [0.275, -0.050, 0.615], 0.062, 0.052, 8, 'dd_uarm_l');
  limb(Sand, [0.168, 0.0, 0.738], [0.266, -0.012, 0.712], 0.080, 0.064, 8, 'dd_shoulder_wrap_l');
  limb(Sand, [0.275, -0.050, 0.615], [0.236, -0.172, 0.600], 0.056, 0.048, 8, 'dd_forearm_l');
  limb(Gold, [0.252, -0.128, 0.605], [0.238, -0.158, 0.601], 0.053, 0.053, 8, 'dd_wristband_l');
  icoAt(Skin, [0.043, 0.044, 0.044], [0.233, -0.184, 0.598], null, 1, 'dd_hand_l');

  const BM = TRS([0.225, -0.230, 0.598], [0, 0, 0.15], null);
  limb(Gold, tf(BM, 0, -0.042, 0), tf(BM, 0, 0.006, 0), 0.152, 0.152, 12, 'dd_buckler_rim');
  limb(Teal, tf(BM, 0, -0.062, 0), tf(BM, 0, -0.036, 0), 0.118, 0.118, 12, 'dd_buckler_face');
  icoWithM(Gold, [0.046, 0.030, 0.046], BM.matmul(Matrix.Translation(Vector([0, -0.068, 0]))), 1, 'dd_buckler_boss');
  for (const st of [[0.086, 0], [-0.086, 0], [0, 0.086], [0, -0.086]]) {
    icoWithM(Gold, [0.018, 0.014, 0.018], BM.matmul(Matrix.Translation(Vector([st[0], -0.062, st[1]]))), 1, 'dd_buckler_stud');
  }

  // ---- head: skin, goatee, sand turban + gold band + feathers ----
  limb(Skin, [0, -0.005, 0.755], [0, -0.012, 0.806], 0.052, 0.048, 8, 'dd_neck');
  icoAt(Skin, [0.108, 0.104, 0.114], [0, -0.012, 0.868], null, 2, 'dd_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.010, 0.020], [sx * 0.042, -0.107, 0.882], null, 1, 'dd_eye');
    boxAt(Dark, [0.050, 0.013, 0.015], [sx * 0.043, -0.113, 0.914], [0, -sx * 0.20, 0], 0, 'dd_brow');
  }
  icoAt(Skin, [0.021, 0.026, 0.024], [0, -0.121, 0.866], null, 1, 'dd_nose');
  icoAt(Dark, [0.026, 0.012, 0.010], [0, -0.114, 0.846], null, 1, 'dd_mustache');
  limb(Dark, [0, -0.106, 0.834], [0, -0.120, 0.784], 0.024, 0.005, 5, 'dd_goatee');

  icoAt(Sand, [0.136, 0.132, 0.102], [0, 0.012, 0.945], null, 2, 'dd_turban_dome', true);
  ringLoft(Sand, [
    { z: 0.895, rx: 0.132, ry: 0.128, cy: 0.008 },
    { z: 0.940, rx: 0.146, ry: 0.142, cy: 0.008 },
    { z: 0.985, rx: 0.122, ry: 0.118, cy: 0.008 },
  ], 10, false, 'dd_turban_wrap');
  ringLoft(Gold, [
    { z: 0.918, rx: 0.144, ry: 0.140, cy: 0.008 },
    { z: 0.942, rx: 0.147, ry: 0.143, cy: 0.008 },
  ], 10, false, 'dd_turban_band');
  icoAt(Teal, [0.026, 0.018, 0.032], [0, -0.133, 0.930], null, 1, 'dd_turban_jewel');
  icoAt(Gold, [0.030, 0.026, 0.030], [0.100, -0.080, 0.948], null, 1, 'dd_turban_brooch');
  limb(Sand, [0.100, -0.050, 0.970], [0.174, 0.074, 1.034], 0.030, 0.004, 6, 'dd_feather_main');
  limb(Gold, [0.078, -0.026, 0.982], [0.130, 0.100, 1.032], 0.022, 0.004, 5, 'dd_feather_gold');
}

// ===========================================================================
// 2. mini_garrison_captain — "Captain Halen", veteran citadel commander
//    heavy bronze/blue plate, crimson cape + helm plume, sun shield + sword
// ===========================================================================

function buildGarrisonCaptain() {
  const GSteel = makeMat('GarrisonBlueSteel', '#8294ad', 0.34, 0.82);
  const GSteelLt = makeMat('GarrisonLightSteel', '#c3cedd', 0.25, 0.88);
  const GBronze = makeMat('GarrisonBronze', '#c08a3e', 0.32, 0.78);
  const GBlue = makeMat('GarrisonRoyalBlue', '#29427c', 0.70, 0.0);
  const GCrimson = makeMat('GarrisonCrimson', '#a51f2e', 0.66, 0.05);
  const GSkin = makeMat('GarrisonSkin', '#d7a17a', 0.64, 0.0);
  const GHair = makeMat('GarrisonDarkLeather', '#4a3a32', 0.78, 0.0);

  // ---- legs / boots / greaves ----
  for (const sx of [-1, 1]) {
    boxAt(GHair, [0.135, 0.215, 0.100], [sx * 0.115, -0.035, 0.050], [0, 0, sx * 0.09], 0.022, 'gc_boot');
    boxAt(GSteelLt, [0.105, 0.072, 0.058], [sx * 0.115, -0.128, 0.052], [0, 0, sx * 0.09], 0.015, 'gc_toecap');
    limb(GSteel, [sx * 0.112, -0.004, 0.295], [sx * 0.112, -0.022, 0.095], 0.070, 0.056, 8, 'gc_greave');
    icoAt(GSteelLt, [0.068, 0.062, 0.056], [sx * 0.112, -0.050, 0.300], null, 1, 'gc_knee');
    icoAt(GBronze, [0.028, 0.030, 0.028], [sx * 0.112, -0.104, 0.300], null, 1, 'gc_knee_stud');
    limb(GBlue, [sx * 0.098, 0.010, 0.480], [sx * 0.112, 0.000, 0.295], 0.085, 0.066, 8, 'gc_thigh');
  }

  // ---- fauld / armored skirt + blue tabard ----
  ringLoft(GSteel, [
    { z: 0.435, rx: 0.202, ry: 0.158 },
    { z: 0.490, rx: 0.190, ry: 0.148 },
    { z: 0.555, rx: 0.172, ry: 0.134 },
  ], 10, false, 'gc_fauld');
  ringLoft(GBronze, [
    { z: 0.425, rx: 0.205, ry: 0.161 },
    { z: 0.456, rx: 0.202, ry: 0.158 },
  ], 10, false, 'gc_fauld_trim');
  boxAt(GBlue, [0.115, 0.030, 0.235], [0, -0.155, 0.350], [-0.10, 0, 0], 0.010, 'gc_tabard');
  boxAt(GBronze, [0.120, 0.032, 0.032], [0, -0.170, 0.240], [-0.10, 0, 0], 0.008, 'gc_tabard_trim');
  boxAt(GBronze, [0.045, 0.022, 0.045], [0, -0.170, 0.365], [-0.10, Math.PI / 4, 0], 0, 'gc_tabard_emblem');

  // ---- belt / breastplate / sun emblem ----
  ringLoft(GHair, [
    { z: 0.550, rx: 0.176, ry: 0.136 },
    { z: 0.596, rx: 0.180, ry: 0.139 },
  ], 10, false, 'gc_belt');
  boxAt(GBronze, [0.068, 0.030, 0.064], [0, -0.144, 0.573], null, 0.010, 'gc_buckle');
  ringLoft(GSteel, [
    { z: 0.560, rx: 0.172, ry: 0.130 },
    { z: 0.650, rx: 0.208, ry: 0.148 },
    { z: 0.748, rx: 0.218, ry: 0.150 },
    { z: 0.800, rx: 0.128, ry: 0.100 },
  ], 10, false, 'gc_breastplate');
  ringLoft(GBronze, [
    { z: 0.752, rx: 0.196, ry: 0.136 },
    { z: 0.772, rx: 0.188, ry: 0.130 },
  ], 10, false, 'gc_chest_band');
  icoAt(GBronze, [0.050, 0.026, 0.050], [0, -0.152, 0.682], null, 1, 'gc_sun_disc');
  icoAt(GBronze, [0.026, 0.016, 0.026], [0, -0.174, 0.682], null, 1, 'gc_sun_boss');
  boxAt(GSteelLt, [0.020, 0.026, 0.100], [0, -0.172, 0.682], null, 0, 'gc_crest_v');
  boxAt(GSteelLt, [0.110, 0.026, 0.020], [0, -0.172, 0.682], null, 0, 'gc_crest_h');

  // ---- crimson cape with clasps + high collar ----
  ribbon(GCrimson, [
    [0.0, 0.105, 0.775], [0.0, 0.185, 0.625],
    [0.0, 0.252, 0.430], [0.0, 0.292, 0.215],
  ], [0.185, 0.222, 0.250, 0.246], 0.014, [1, 0, 0], 'gc_cape');
  for (const sx of [-1, 1]) {
    icoAt(GBronze, [0.038, 0.028, 0.038], [sx * 0.135, -0.102, 0.788], null, 1, 'gc_clasp');
  }
  ringLoft(GCrimson, [
    { z: 0.775, rx: 0.134, ry: 0.108 },
    { z: 0.822, rx: 0.118, ry: 0.098 },
    { z: 0.845, rx: 0.090, ry: 0.080 },
  ], 10, false, 'gc_collar');
  ringLoft(GBronze, [
    { z: 0.806, rx: 0.112, ry: 0.092 },
    { z: 0.822, rx: 0.106, ry: 0.088 },
  ], 10, false, 'gc_collar_band');

  // ---- layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(GSteel, [0.108, 0.116, 0.088], [sx * 0.238, 0.0, 0.755], null, 1, 'gc_pauldron');
    boxAt(GSteel, [0.155, 0.198, 0.082], [sx * 0.270, 0.0, 0.700], [0, sx * 0.42, 0], 0.020, 'gc_pauldron_lame');
    boxAt(GBronze, [0.166, 0.208, 0.026], [sx * 0.286, 0.0, 0.653], [0, sx * 0.42, 0], 0.010, 'gc_pauldron_trim');
    icoAt(GBronze, [0.034, 0.038, 0.034], [sx * 0.238, 0.0, 0.822], null, 1, 'gc_pauldron_stud');
  }

  // ---- right (-X) arm + broadsword ----
  limb(GSteel, [-0.230, 0.0, 0.715], [-0.295, -0.040, 0.590], 0.064, 0.054, 8, 'gc_uarm_r');
  icoAt(GBronze, [0.062, 0.062, 0.062], [-0.295, -0.040, 0.590], null, 1, 'gc_elbow_r');
  limb(GSteelLt, [-0.295, -0.040, 0.590], [-0.300, -0.160, 0.650], 0.058, 0.050, 8, 'gc_forearm_r');
  icoAt(GHair, [0.047, 0.047, 0.048], [-0.300, -0.168, 0.656], null, 1, 'gc_hand_r');
  const handR = [-0.300, -0.168, 0.656];
  const sDir = new Vector([-0.12, -0.30, 0.946]).normalized();
  const gsp = new Vector(handR).add(sDir.mul(0.052));
  const SW = frameMatrix([gsp.x, gsp.y, gsp.z], [sDir.x, sDir.y, sDir.z], [1, 0, 0]);
  diamondBlade(GSteelLt, [
    { z: 0.015, hw: 0.046, ht: 0.016 },
    { z: 0.075, hw: 0.056, ht: 0.016 },
    { z: 0.235, hw: 0.048, ht: 0.012 },
    { z: 0.320, hw: 0.034, ht: 0.009 },
    { z: 0.365, hw: 0.004, ht: 0.003 },
  ], SW, 'gc_sword');
  boxWithM(GBronze, [0.190, 0.055, 0.036], SW, 0.010, 'gc_sword_guard');
  boxWithM(GHair, [0.040, 0.040, 0.100], SW.matmul(Matrix.Translation(Vector([0, 0, -0.050]))), 0.010, 'gc_sword_grip');
  icoAt(GBronze, [0.034, 0.032, 0.034], tf(SW, 0, 0, -0.108), null, 1, 'gc_sword_pommel');

  // ---- left (+X) arm + round sun shield ----
  limb(GSteel, [0.230, 0.0, 0.715], [0.272, -0.040, 0.600], 0.064, 0.054, 8, 'gc_uarm_l');
  icoAt(GBronze, [0.060, 0.060, 0.060], [0.272, -0.040, 0.600], null, 1, 'gc_elbow_l');
  limb(GSteelLt, [0.272, -0.040, 0.600], [0.230, -0.160, 0.598], 0.058, 0.050, 8, 'gc_forearm_l');
  icoAt(GHair, [0.045, 0.045, 0.046], [0.222, -0.170, 0.598], null, 1, 'gc_hand_l');

  const SHM = TRS([0.215, -0.214, 0.590], [0, 0, 0.13], null);
  discLocal(GSteelLt, SHM, -0.036, 0.026, 0.186, 14, 'gc_shield_rim');
  discLocal(GBronze, SHM, -0.052, -0.030, 0.168, 14, 'gc_shield_gold');
  discLocal(GBlue, SHM, -0.066, -0.046, 0.142, 14, 'gc_shield_face');
  icoWithM(GBronze, [0.054, 0.034, 0.054], SHM.matmul(Matrix.Translation(Vector([0, -0.074, 0]))), 1, 'gc_shield_boss');
  // sun-ray rays + studs around the boss
  for (let i = 0; i < 4; i++) {
    const a = i * Math.PI / 2 + Math.PI / 4;
    const rx = Math.cos(a) * 0.098, rz = Math.sin(a) * 0.098;
    boxWithM(GBronze, [0.028, 0.020, 0.086],
      SHM.matmul(TRS([rx, -0.066, rz], [0, Math.atan2(rx, rz), 0], null)), 0, 'gc_shield_ray');
  }
  for (const st of [[0.158, 0], [-0.158, 0], [0, 0.158], [0, -0.158]]) {
    icoWithM(GBronze, [0.018, 0.014, 0.018], SHM.matmul(Matrix.Translation(Vector([st[0], -0.056, st[1]]))), 1, 'gc_shield_stud');
  }

  // ---- head: veteran face, beard, open helm + bronze circlet + crimson plume ----
  limb(GSkin, [0, -0.005, 0.790], [0, -0.010, 0.846], 0.054, 0.050, 8, 'gc_neck');
  icoAt(GSkin, [0.112, 0.108, 0.118], [0, -0.010, 0.895], null, 2, 'gc_head', true);
  for (const sx of [-1, 1]) {
    icoAt(GBlue, [0.017, 0.010, 0.020], [sx * 0.042, -0.108, 0.905], null, 1, 'gc_eye');
    boxAt(GHair, [0.052, 0.014, 0.016], [sx * 0.043, -0.114, 0.937], [0, -sx * 0.20, 0], 0, 'gc_brow');
  }
  icoAt(GSkin, [0.022, 0.028, 0.026], [0, -0.122, 0.890], null, 1, 'gc_nose');
  // beard + mustache
  limb(GHair, [0, -0.096, 0.862], [0, -0.088, 0.800], 0.060, 0.036, 8, 'gc_beard');
  for (const sx of [-1, 1]) {
    boxAt(GHair, [0.056, 0.022, 0.020], [sx * 0.036, -0.114, 0.862], [0, -sx * 0.15, sx * 0.26], 0, 'gc_mustache');
    boxAt(GSteel, [0.028, 0.088, 0.100], [sx * 0.112, -0.028, 0.888], [0, 0, sx * 0.05], 0.010, 'gc_cheek_guard');
  }
  icoAt(GSteel, [0.128, 0.124, 0.096], [0, 0.014, 0.966], null, 2, 'gc_helm_dome', true);
  ringLoft(GBronze, [
    { z: 0.944, rx: 0.131, ry: 0.127, cy: 0.008 },
    { z: 0.974, rx: 0.133, ry: 0.129, cy: 0.008 },
  ], 10, false, 'gc_circlet');
  boxAt(GBronze, [0.030, 0.030, 0.080], [0, -0.122, 0.928], [0.10, 0, 0], 0.008, 'gc_nasal');
  icoAt(GCrimson, [0.026, 0.020, 0.032], [0, -0.130, 0.960], null, 1, 'gc_helm_gem');
  icoAt(GBronze, [0.044, 0.030, 0.048], [0, -0.120, 0.992], null, 1, 'gc_helm_crest');
  // sweeping crimson plume
  ribbon(GCrimson, [
    [0.0, -0.014, 1.012], [0.0, 0.064, 1.050],
    [0.0, 0.156, 1.022], [0.0, 0.236, 0.928],
  ], [0.040, 0.062, 0.070, 0.042], 0.016, [1, 0, 0], 'gc_plume');
}

// ===========================================================================
// 3. mini_citadel_warden — "Warden Dori", stout dwarf ironbreaker
//    stone-grey/bronze plate, braided ginger beard, crenellated tower shield,
//    massive war hammer, horned helm
// ===========================================================================

function buildCitadelWarden() {
  const WSteel = makeMat('WardenStoneSteel', '#6b7482', 0.42, 0.78);
  const WSteelLt = makeMat('WardenBrightSteel', '#b4bec9', 0.30, 0.86);
  const WBronze = makeMat('WardenBronze', '#bb883c', 0.36, 0.76);
  const WBeard = makeMat('WardenBraidedBeard', '#b5592a', 0.72, 0.0);
  const WSkin = makeMat('WardenSkin', '#d79f76', 0.66, 0.0);
  const WDark = makeMat('WardenDarkLeather', '#3a2d24', 0.82, 0.0);
  const WHorn = makeMat('WardenHorn', '#ddd2b8', 0.55, 0.05);

  // ---- heavy armored boots + short legs ----
  for (const sx of [-1, 1]) {
    boxAt(WSteel, [0.170, 0.235, 0.115], [sx * 0.135, -0.045, 0.0575], [0, 0, sx * 0.06], 0.028, 'wd_boot');
    boxAt(WSteelLt, [0.130, 0.075, 0.072], [sx * 0.135, -0.155, 0.058], null, 0.016, 'wd_toecap');
    limb(WSteelLt, [sx * 0.135, -0.010, 0.335], [sx * 0.135, -0.035, 0.105], 0.088, 0.078, 8, 'wd_greave');
    icoAt(WSteel, [0.085, 0.078, 0.066], [sx * 0.135, -0.062, 0.330], null, 1, 'wd_knee');
    icoAt(WBronze, [0.030, 0.022, 0.030], [sx * 0.135, -0.134, 0.330], null, 1, 'wd_knee_stud');
    limb(WDark, [sx * 0.110, 0.010, 0.500], [sx * 0.135, 0.0, 0.330], 0.100, 0.088, 8, 'wd_thigh');
  }

  // ---- wide armored fauld + belt + buckle ----
  ringLoft(WSteel, [
    { z: 0.350, rx: 0.240, ry: 0.185 },
    { z: 0.440, rx: 0.225, ry: 0.172 },
    { z: 0.520, rx: 0.200, ry: 0.158 },
    { z: 0.580, rx: 0.188, ry: 0.148 },
  ], 10, false, 'wd_fauld');
  ringLoft(WBronze, [
    { z: 0.342, rx: 0.245, ry: 0.190 },
    { z: 0.372, rx: 0.240, ry: 0.185 },
  ], 10, false, 'wd_fauld_trim');
  boxAt(WSteelLt, [0.135, 0.035, 0.155], [0, -0.174, 0.435], [-0.10, 0, 0], 0.012, 'wd_tasset_front');
  ringLoft(WDark, [
    { z: 0.555, rx: 0.198, ry: 0.156 },
    { z: 0.598, rx: 0.202, ry: 0.160 },
  ], 10, false, 'wd_belt');
  boxAt(WBronze, [0.085, 0.030, 0.075], [0, -0.163, 0.576], null, 0.010, 'wd_buckle');
  icoAt(WSteelLt, [0.024, 0.018, 0.024], [0, -0.182, 0.576], null, 1, 'wd_buckle_stud');

  // ---- barrel cuirass + chest plate + bronze band ----
  ringLoft(WSteel, [
    { z: 0.575, rx: 0.190, ry: 0.150 },
    { z: 0.645, rx: 0.238, ry: 0.172 },
    { z: 0.735, rx: 0.245, ry: 0.170 },
    { z: 0.790, rx: 0.155, ry: 0.118 },
  ], 10, false, 'wd_cuirass');
  ringLoft(WBronze, [
    { z: 0.585, rx: 0.200, ry: 0.158 },
    { z: 0.612, rx: 0.214, ry: 0.164 },
  ], 10, false, 'wd_chest_band');
  boxAt(WSteelLt, [0.200, 0.050, 0.150], [0, -0.158, 0.678], [0.12, 0, 0], 0.018, 'wd_chest_plate');
  for (const sx of [-1, 1]) {
    icoAt(WBronze, [0.022, 0.018, 0.022], [sx * 0.070, -0.196, 0.700], null, 1, 'wd_chest_rivet');
  }

  // ---- massive layered pauldrons ----
  for (const sx of [-1, 1]) {
    boxAt(WSteel, [0.185, 0.250, 0.115], [sx * 0.278, 0.0, 0.775], [0, sx * 0.30, 0], 0.032, 'wd_pauldron');
    boxAt(WSteelLt, [0.160, 0.220, 0.075], [sx * 0.308, 0.0, 0.705], [0, sx * 0.46, 0], 0.024, 'wd_pauldron_lame');
    boxAt(WBronze, [0.100, 0.150, 0.032], [sx * 0.270, 0.0, 0.840], [0, sx * 0.30, 0], 0.010, 'wd_pauldron_trim');
  }

  // ---- left (+X) arm + crenellated fortress tower shield ----
  limb(WSteel, [0.265, 0.0, 0.735], [0.325, -0.055, 0.630], 0.082, 0.070, 8, 'wd_uarm_l');
  icoAt(WBronze, [0.065, 0.060, 0.060], [0.325, -0.055, 0.630], null, 1, 'wd_elbow_l');
  limb(WSteelLt, [0.325, -0.055, 0.630], [0.245, -0.192, 0.625], 0.072, 0.060, 8, 'wd_forearm_l');
  icoAt(WBronze, [0.060, 0.058, 0.060], [0.240, -0.205, 0.623], null, 1, 'wd_gauntlet_l');

  const SH = TRS([0.235, -0.228, 0.575], [0, 0, 0.08], null);
  const sPts = [
    [-0.165, 0.235], [-0.165, 0.300], [-0.105, 0.300], [-0.105, 0.255],
    [-0.040, 0.255], [-0.040, 0.300], [0.040, 0.300], [0.040, 0.255],
    [0.105, 0.255], [0.105, 0.300], [0.165, 0.300], [0.165, 0.235],
    [0.152, -0.100], [0.0, -0.300], [-0.152, -0.100],
  ];
  extrudePoly(WBronze, sPts, 0.060, SH, 0, 'wd_shield_rim');
  const innerPts = sPts.map((p) => [p[0] * 0.840, p[1] * 0.840 + 0.012]);
  extrudePoly(WSteelLt, innerPts, 0.030,
    SH.matmul(Matrix.Translation(Vector([0, -0.034, 0]))), 0, 'wd_shield_face');
  const localSH = (loc, rot) => SH.matmul(TRS(loc, rot || null, null));
  boxWithM(WBronze, [0.048, 0.024, 0.300], localSH([0, -0.062, 0.010]), 0, 'wd_shield_bar_v');
  boxWithM(WBronze, [0.170, 0.024, 0.048], localSH([0, -0.062, 0.090]), 0, 'wd_shield_bar_h');
  icoWithM(WBronze, [0.058, 0.032, 0.058], localSH([0, -0.074, 0.090]), 1, 'wd_shield_tower');
  for (const st of [[0.112, 0.180], [-0.112, 0.180], [0.112, -0.060], [-0.112, -0.060]]) {
    icoWithM(WBronze, [0.019, 0.013, 0.019], localSH([st[0], -0.056, st[1]]), 1, 'wd_shield_rivet');
  }

  // ---- right (-X) arm + massive war hammer ----
  limb(WSteel, [-0.260, 0.0, 0.735], [-0.335, -0.045, 0.635], 0.082, 0.070, 8, 'wd_uarm_r');
  icoAt(WBronze, [0.065, 0.060, 0.060], [-0.335, -0.045, 0.635], null, 1, 'wd_elbow_r');
  limb(WSteelLt, [-0.335, -0.045, 0.635], [-0.295, -0.180, 0.600], 0.072, 0.060, 8, 'wd_forearm_r');
  icoAt(WBronze, [0.058, 0.058, 0.060], [-0.295, -0.185, 0.600], null, 1, 'wd_gauntlet_r');

  const hBot = [-0.305, -0.125, 0.030];
  const hTop = [-0.290, -0.210, 0.895];
  limb(WDark, hBot, hTop, 0.028, 0.030, 6, 'wd_haft');
  limb(WBronze, [-0.305, -0.127, 0.032], [-0.303, -0.140, 0.100], 0.035, 0.033, 6, 'wd_haft_cap');
  limb(WBronze, [-0.298, -0.181, 0.560], [-0.297, -0.186, 0.610], 0.036, 0.036, 6, 'wd_haft_ring');
  boxAt(WSteelLt, [0.185, 0.200, 0.165], [-0.290, -0.210, 0.845], null, 0.030, 'wd_hammer_head');
  boxAt(WBronze, [0.038, 0.216, 0.180], [-0.389, -0.210, 0.845], null, 0.012, 'wd_hammer_face_l');
  boxAt(WBronze, [0.038, 0.216, 0.180], [-0.191, -0.210, 0.845], null, 0.012, 'wd_hammer_face_r');
  boxAt(WBronze, [0.140, 0.160, 0.040], [-0.290, -0.210, 0.936], null, 0.010, 'wd_hammer_crest');
  limb(WSteelLt, [-0.290, -0.210, 0.952], [-0.290, -0.210, 0.992], 0.028, 0.004, 5, 'wd_hammer_spike');

  // ---- head: ruddy face, braided beard, horned helm ----
  limb(WSkin, [0, -0.015, 0.795], [0, -0.025, 0.848], 0.068, 0.062, 8, 'wd_neck');
  icoAt(WSkin, [0.118, 0.110, 0.116], [0, -0.030, 0.868], null, 2, 'wd_head', true);
  for (const sx of [-1, 1]) {
    icoAt(WDark, [0.018, 0.011, 0.020], [sx * 0.044, -0.126, 0.885], null, 1, 'wd_eye');
    boxAt(WBeard, [0.066, 0.022, 0.022], [sx * 0.046, -0.131, 0.910], [0, -sx * 0.22, 0], 0.006, 'wd_brow');
  }
  icoAt(WSkin, [0.034, 0.036, 0.032], [0, -0.142, 0.870], null, 1, 'wd_nose');
  // main beard + mustache
  limb(WBeard, [0, -0.098, 0.858], [0, -0.176, 0.762], 0.084, 0.060, 8, 'wd_beard');
  for (const sx of [-1, 1]) {
    limb(WBeard, [sx * 0.008, -0.136, 0.846], [sx * 0.090, -0.116, 0.818], 0.028, 0.012, 5, 'wd_mustache');
  }
  // twin thick braids draped over the chest with bronze rings
  for (const sx of [-1, 1]) {
    const bpts = [
      [sx * 0.070, -0.130, 0.822], [sx * 0.102, -0.206, 0.748],
      [sx * 0.100, -0.220, 0.676], [sx * 0.088, -0.208, 0.602],
      [sx * 0.080, -0.202, 0.552],
    ];
    tubePolyline(WBeard, bpts, [0.042, 0.048, 0.043, 0.034, 0.018], 6, [0, 1, 0], 'wd_braid');
    limb(WBronze, [sx * 0.100, -0.218, 0.700], [sx * 0.100, -0.218, 0.730], 0.058, 0.058, 8, 'wd_braid_ring_hi');
    limb(WBronze, [sx * 0.084, -0.206, 0.594], [sx * 0.085, -0.207, 0.620], 0.044, 0.044, 8, 'wd_braid_ring_lo');
  }
  // horned helm
  icoAt(WSteel, [0.134, 0.130, 0.078], [0, -0.012, 0.930], null, 2, 'wd_helm', true);
  ringLoft(WBronze, [
    { z: 0.922, rx: 0.136, ry: 0.130, cy: -0.006 },
    { z: 0.954, rx: 0.141, ry: 0.135, cy: -0.006 },
  ], 10, false, 'wd_helm_band');
  boxAt(WSteelLt, [0.030, 0.038, 0.086], [0, -0.148, 0.916], [0.08, 0, 0], 0.006, 'wd_nasal');
  icoAt(WBronze, [0.032, 0.022, 0.032], [0, -0.010, 1.004], null, 1, 'wd_helm_finial');
  for (const sx of [-1, 1]) {
    const hb = [sx * 0.118, -0.015, 0.938];
    const hm = [sx * 0.176, -0.015, 0.962];
    const ht = [sx * 0.166, -0.026, 1.010];
    limb(WHorn, hb, hm, 0.052, 0.036, 6, 'wd_horn_base');
    limb(WHorn, hm, ht, 0.036, 0.004, 6, 'wd_horn_tip');
  }
}

// ===========================================================================
// 4. mini_wall_archer — "Watchman Fenn", wall-watch archer
//    slate-blue hooded cloak, steel pauldron, longbow + quiver, hip lantern
//    and brass signal horn
// ===========================================================================

function buildWallArcher() {
  const Slate = makeMat('FennSlateHood', '#46566e', 0.78, 0.0);
  const Blue = makeMat('FennWatchBlue', '#2f6690', 0.74, 0.0);
  const Steel = makeMat('FennWatchSteel', '#b9c4d2', 0.32, 0.82);
  const Leather = makeMat('FennLeather', '#5d422d', 0.82, 0.0);
  const Skin = makeMat('FennSkin', '#dcae86', 0.64, 0.0);
  const Brass = makeMat('FennBrassHorn', '#c8963e', 0.34, 0.72);
  const Glow = makeMat('FennLanternGlow', '#ffb347', 0.30, 0.0, '#ffb347', 3.6);

  // ---- boots, greaves, blue trousers ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.130, 0.210, 0.100], [sx * 0.100, -0.035, 0.050], [0, 0, sx * 0.08], 0.022, 'wa_boot');
    boxAt(Steel, [0.100, 0.066, 0.054], [sx * 0.100, -0.124, 0.052], [0, 0, sx * 0.08], 0.012, 'wa_toecap');
    limb(Blue, [sx * 0.100, 0.0, 0.280], [sx * 0.100, -0.012, 0.090], 0.068, 0.055, 8, 'wa_greave');
    icoAt(Steel, [0.060, 0.055, 0.050], [sx * 0.100, -0.042, 0.288], null, 1, 'wa_knee');
    limb(Blue, [sx * 0.086, 0.010, 0.470], [sx * 0.100, 0.0, 0.285], 0.080, 0.064, 8, 'wa_thigh');
  }

  // ---- blue tunic skirt + steel front tasset + leather belt ----
  ringLoft(Blue, [
    { z: 0.355, rx: 0.190, ry: 0.148 },
    { z: 0.450, rx: 0.166, ry: 0.128 },
    { z: 0.515, rx: 0.152, ry: 0.116 },
  ], 10, false, 'wa_tunic_skirt');
  ringLoft(Brass, [
    { z: 0.350, rx: 0.193, ry: 0.151 },
    { z: 0.374, rx: 0.187, ry: 0.146 },
  ], 10, false, 'wa_skirt_trim');
  boxAt(Steel, [0.105, 0.028, 0.200], [0, -0.146, 0.395], [-0.12, 0, 0], 0.010, 'wa_front_tasset');
  boxAt(Brass, [0.110, 0.030, 0.028], [0, -0.158, 0.302], [-0.12, 0, 0], 0.006, 'wa_tasset_trim');
  ringLoft(Leather, [
    { z: 0.512, rx: 0.163, ry: 0.127 },
    { z: 0.556, rx: 0.167, ry: 0.130 },
  ], 10, false, 'wa_belt');
  boxAt(Brass, [0.060, 0.028, 0.056], [0, -0.134, 0.534], null, 0.008, 'wa_buckle');

  // ---- torso: blue tunic + leather jerkin + studs + quiver strap ----
  ringLoft(Blue, [
    { z: 0.525, rx: 0.152, ry: 0.118 },
    { z: 0.625, rx: 0.175, ry: 0.130 },
    { z: 0.715, rx: 0.180, ry: 0.130 },
    { z: 0.762, rx: 0.104, ry: 0.086 },
  ], 10, false, 'wa_torso');
  ringLoft(Leather, [
    { z: 0.560, rx: 0.166, ry: 0.128 },
    { z: 0.665, rx: 0.188, ry: 0.140 },
    { z: 0.735, rx: 0.170, ry: 0.125 },
  ], 10, false, 'wa_jerkin');
  for (const sz of [0.60, 0.66, 0.715]) {
    icoAt(Brass, [0.020, 0.014, 0.020], [0, -0.140 - (sz > 0.62 && sz < 0.70 ? 0.014 : 0.0), sz], null, 1, 'wa_stud');
  }
  beam(Leather, [0.112, -0.132, 0.720], [-0.132, -0.116, 0.535], 0.038, 0.026, 0.006, 'wa_strap');

  // ---- slate shoulder mantle + long back cloak ----
  ringLoft(Slate, [
    { z: 0.670, rx: 0.224, ry: 0.160 },
    { z: 0.716, rx: 0.216, ry: 0.150 },
    { z: 0.754, rx: 0.126, ry: 0.102 },
    { z: 0.778, rx: 0.086, ry: 0.076 },
  ], 10, false, 'wa_mantle');
  ribbon(Slate, [
    [0.0, 0.105, 0.768], [0.020, 0.176, 0.605],
    [0.044, 0.236, 0.425], [0.064, 0.268, 0.225],
  ], [0.178, 0.214, 0.236, 0.228], 0.014, [1, 0, 0], 'wa_cloak');
  boxAt(Blue, [0.190, 0.030, 0.032], [0.062, 0.262, 0.258], [0.05, 0, 0.02], 0.008, 'wa_cloak_hem');
  for (const sx of [-1, 1]) {
    icoAt(Brass, [0.034, 0.026, 0.036], [sx * 0.112, -0.118, 0.768], null, 1, 'wa_cloak_clasp');
  }
  // steel pauldron on bow arm (left, +X)
  icoAt(Steel, [0.098, 0.108, 0.078], [0.222, 0.0, 0.735], null, 1, 'wa_pauldron');
  boxAt(Steel, [0.130, 0.170, 0.060], [0.260, 0.0, 0.688], [0, 0.45, 0], 0.016, 'wa_pauldron_lame');
  icoAt(Brass, [0.024, 0.024, 0.024], [0.224, 0.0, 0.802], null, 1, 'wa_pauldron_stud');

  // ---- left (+X) arm holding planted longbow ----
  limb(Blue, [0.205, 0.0, 0.700], [0.266, -0.045, 0.620], 0.060, 0.050, 8, 'wa_uarm_l');
  limb(Leather, [0.266, -0.045, 0.620], [0.292, -0.172, 0.600], 0.055, 0.046, 8, 'wa_forearm_l');
  icoAt(Skin, [0.044, 0.045, 0.045], [0.296, -0.185, 0.600], null, 1, 'wa_hand_l');

  const bowPts = [
    [0.272, -0.186, 0.060], [0.312, -0.190, 0.160], [0.344, -0.195, 0.320],
    [0.354, -0.198, 0.500], [0.348, -0.198, 0.660], [0.328, -0.195, 0.820],
    [0.296, -0.188, 0.955], [0.268, -0.185, 1.020],
  ];
  tubePolyline(Leather, bowPts, [0.013, 0.021, 0.027, 0.029, 0.027, 0.023, 0.018, 0.011], 6, [0, 1, 0], 'wa_longbow');
  limb(Brass, [0.270, -0.186, 0.048], [0.268, -0.185, 0.086], 0.016, 0.012, 6, 'wa_bow_tip_l');
  limb(Brass, [0.269, -0.185, 1.000], [0.266, -0.185, 1.038], 0.013, 0.004, 5, 'wa_bow_tip_h');
  limb(Brass, [0.350, -0.198, 0.548], [0.356, -0.198, 0.652], 0.035, 0.035, 8, 'wa_bow_grip');
  limb(Steel, [0.272, -0.176, 0.080], [0.270, -0.176, 1.002], 0.005, 0.005, 4, 'wa_bowstring');

  // ---- right (-X) arm holding an arrow ----
  limb(Blue, [-0.205, 0.0, 0.700], [-0.270, -0.035, 0.602], 0.060, 0.050, 8, 'wa_uarm_r');
  limb(Leather, [-0.270, -0.035, 0.602], [-0.252, -0.140, 0.590], 0.055, 0.046, 8, 'wa_forearm_r');
  icoAt(Skin, [0.044, 0.045, 0.045], [-0.250, -0.152, 0.590], null, 1, 'wa_hand_r');
  const aHand = [-0.250, -0.152, 0.590];
  const aDir = new Vector([-0.18, -0.60, -0.78]).normalized();
  const aTail = new Vector(aHand).sub(aDir.mul(0.075));
  const aTip = new Vector(aHand).add(aDir.mul(0.215));
  limb(Leather, [aTail.x, aTail.y, aTail.z], [aTip.x, aTip.y, aTip.z], 0.009, 0.009, 5, 'wa_arrow_shaft');
  limb(Steel, [aTip.x - aDir.x * 0.045, aTip.y - aDir.y * 0.045, aTip.z - aDir.z * 0.045],
    [aTip.x + aDir.x * 0.032, aTip.y + aDir.y * 0.032, aTip.z + aDir.z * 0.032], 0.022, 0.002, 4, 'wa_arrow_head');
  boxAt(Blue, [0.012, 0.055, 0.042], [aTail.x + 0.008, aTail.y - 0.012, aTail.z + 0.005], [0.25, 0.2, 0.15], 0, 'wa_arrow_fletch_v');
  boxAt(Blue, [0.042, 0.055, 0.012], [aTail.x + 0.008, aTail.y - 0.012, aTail.z + 0.005], [0.25, 0.2, 0.15], 0, 'wa_arrow_fletch_h');

  // ---- back quiver + arrows ----
  const qBot = [-0.070, 0.150, 0.470];
  const qTop = [-0.200, 0.172, 0.790];
  limb(Leather, qBot, qTop, 0.052, 0.060, 8, 'wa_quiver');
  limb(Brass, [-0.191, 0.170, 0.762], [-0.203, 0.173, 0.802], 0.066, 0.066, 8, 'wa_quiver_rim');
  const qDir = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const qTopV = new Vector(qTop);
  const aOffs = [[0.030, -0.022, 0.0], [-0.030, 0.010, 0.0], [0.004, 0.032, 0.0]];
  for (const off of aOffs) {
    const o = new Vector(off);
    const s = qTopV.sub(qDir.mul(0.04)).add(o);
    const m = qTopV.add(qDir.mul(0.095)).add(o);
    const e = qTopV.add(qDir.mul(0.155)).add(o);
    limb(Leather, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.007, 0.007, 4, 'wa_quiver_arrow');
    limb(Steel, [m.x, m.y, m.z], [e.x, e.y, e.z], 0.012, 0.026, 4, 'wa_quiver_fletch');
  }

  // ---- belt lantern (front-left, +X) + brass signal horn (right hip) ----
  const lx = 0.168, ly = -0.150, lz = 0.438;
  limb(Brass, [0.105, -0.112, 0.518], [lx, ly, lz + 0.056], 0.008, 0.008, 4, 'wa_lantern_chain');
  limb(Brass, [lx, ly, lz + 0.036], [lx, ly, lz + 0.064], 0.032, 0.022, 6, 'wa_lantern_cap');
  icoAt(Glow, [0.034, 0.034, 0.042], [lx, ly, lz], null, 1, 'wa_lantern_glass');
  limb(Brass, [lx, ly, lz - 0.036], [lx, ly, lz - 0.060], 0.026, 0.038, 6, 'wa_lantern_base');
  tubePolyline(Brass, [
    [-0.150, -0.105, 0.518], [-0.238, -0.132, 0.474],
    [-0.300, -0.128, 0.512], [-0.326, -0.104, 0.590],
  ], [0.014, 0.026, 0.038, 0.054], 6, [0, 1, 0], 'wa_signal_horn');
  limb(Brass, [-0.325, -0.105, 0.582], [-0.334, -0.096, 0.630], 0.055, 0.076, 8, 'wa_horn_bell');
  limb(Leather, [-0.150, -0.105, 0.520], [-0.182, -0.122, 0.504], 0.020, 0.019, 6, 'wa_horn_mouthpiece');

  // ---- head: face, moustache/goatee, slate hood with peak ----
  limb(Skin, [0, 0.0, 0.752], [0, -0.012, 0.805], 0.050, 0.048, 8, 'wa_neck');
  icoAt(Slate, [0.148, 0.134, 0.152], [0, 0.035, 0.895], null, 2, 'wa_hood', true);
  limb(Slate, [0.0, 0.108, 0.950], [0.020, 0.236, 0.885], 0.070, 0.004, 6, 'wa_hood_peak');
  boxAt(Slate, [0.205, 0.058, 0.046], [0, -0.084, 0.972], [-0.25, 0, 0], 0.018, 'wa_cowl');
  icoAt(Brass, [0.026, 0.020, 0.030], [0, -0.114, 0.978], null, 1, 'wa_hood_clasp');
  icoAt(Skin, [0.104, 0.100, 0.112], [0, -0.032, 0.865], null, 2, 'wa_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Blue, [0.016, 0.010, 0.019], [sx * 0.039, -0.124, 0.878], null, 1, 'wa_eye');
    boxAt(Leather, [0.048, 0.014, 0.016], [sx * 0.040, -0.128, 0.907], [0, -sx * 0.20, 0], 0, 'wa_brow');
    boxAt(Leather, [0.050, 0.020, 0.018], [sx * 0.032, -0.127, 0.842], [0, sx * 0.10, sx * 0.26], 0, 'wa_mustache');
  }
  icoAt(Skin, [0.021, 0.026, 0.024], [0, -0.136, 0.862], null, 1, 'wa_nose');
  limb(Leather, [0, -0.116, 0.836], [0, -0.124, 0.786], 0.026, 0.005, 5, 'wa_goatee');
}

// ===========================================================================
// 5. mini_trial_sentinel — "Sentinel Kael", arena trial sentinel
//    gladiator bronze/steel armor, crested helm, bronze galerus pauldron,
//    crimson arena sash, sunburst round shield, tall spear
// ===========================================================================

function buildTrialSentinel() {
  const Bronze = makeMat('KaelGladiatorBronze', '#b97f3a', 0.34, 0.80);
  const Steel = makeMat('KaelBrightSteel', '#c2ccd8', 0.26, 0.88);
  const Dark = makeMat('KaelDarkIron', '#4d5563', 0.42, 0.80);
  const Crimson = makeMat('KaelArenaCrimson', '#a6212e', 0.68, 0.03);
  const Leather = makeMat('KaelLeather', '#5f3d27', 0.82, 0.0);
  const Skin = makeMat('KaelSkin', '#d9a17b', 0.64, 0.0);
  const Hair = makeMat('KaelHair', '#4a2f1d', 0.72, 0.0);

  // ---- sandals + stylized greaves ----
  boxAt(Leather, [0.125, 0.205, 0.080], [0.118, -0.075, 0.040], [0, 0, 0.10], 0.020, 'ts_sandal_l');
  boxAt(Dark, [0.128, 0.085, 0.050], [0.118, -0.145, 0.052], [0, 0, 0.10], 0.012, 'ts_toe_l');
  boxAt(Leather, [0.125, 0.205, 0.080], [-0.135, 0.070, 0.040], [0, 0, -0.20], 0.020, 'ts_sandal_r');
  boxAt(Dark, [0.128, 0.085, 0.050], [-0.170, -0.010, 0.052], [0, 0, -0.20], 0.012, 'ts_toe_r');
  limb(Steel, [0.118, -0.058, 0.310], [0.118, -0.076, 0.085], 0.070, 0.056, 8, 'ts_greave_l');
  limb(Bronze, [0.118, -0.070, 0.090], [0.118, -0.073, 0.118], 0.060, 0.060, 8, 'ts_greave_band_l');
  icoAt(Bronze, [0.062, 0.052, 0.054], [0.118, -0.108, 0.308], null, 1, 'ts_knee_l');
  limb(Bronze, [0.118, -0.134, 0.322], [0.118, -0.186, 0.352], 0.030, 0.004, 5, 'ts_knee_spike_l');
  limb(Steel, [-0.132, 0.054, 0.310], [-0.135, 0.072, 0.085], 0.070, 0.056, 8, 'ts_greave_r');
  limb(Bronze, [-0.133, 0.066, 0.090], [-0.134, 0.069, 0.118], 0.060, 0.060, 8, 'ts_greave_band_r');
  icoAt(Bronze, [0.062, 0.052, 0.054], [-0.135, 0.004, 0.308], null, 1, 'ts_knee_r');
  limb(Bronze, [-0.135, -0.022, 0.322], [-0.135, -0.074, 0.352], 0.030, 0.004, 5, 'ts_knee_spike_r');
  // bare gladiator thighs + right thigh strap
  limb(Skin, [0.100, 0.0, 0.490], [0.118, -0.056, 0.312], 0.090, 0.070, 8, 'ts_thigh_l');
  limb(Skin, [-0.098, 0.0, 0.490], [-0.132, 0.052, 0.312], 0.090, 0.070, 8, 'ts_thigh_r');
  limb(Leather, [-0.114, 0.026, 0.408], [-0.119, 0.034, 0.436], 0.082, 0.082, 8, 'ts_thigh_strap_r');

  // ---- gladiator kilt (pteruges) + bronze-tipped front tabs ----
  ringLoft(Leather, [
    { z: 0.365, rx: 0.196, ry: 0.152, cy: 0.008 },
    { z: 0.440, rx: 0.180, ry: 0.140, cy: 0.006 },
    { z: 0.495, rx: 0.160, ry: 0.124, cy: 0.004 },
  ], 10, false, 'ts_kilt');
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.070, 0.030, 0.140], [sx * 0.090, -0.150, 0.335], [-0.10, 0, sx * 0.10], 0.010, 'ts_kilt_tab');
    boxAt(Bronze, [0.072, 0.032, 0.030], [sx * 0.091, -0.158, 0.270], [-0.10, 0, sx * 0.10], 0.006, 'ts_kilt_tab_tip');
  }

  // ---- crimson arena sash + leather belt + hanging sash tail ----
  ringLoft(Crimson, [
    { z: 0.470, rx: 0.180, ry: 0.144 },
    { z: 0.535, rx: 0.172, ry: 0.138 },
  ], 10, false, 'ts_sash');
  ringLoft(Leather, [
    { z: 0.510, rx: 0.176, ry: 0.141 },
    { z: 0.548, rx: 0.172, ry: 0.138 },
  ], 10, false, 'ts_belt');
  boxAt(Bronze, [0.070, 0.030, 0.064], [0, -0.145, 0.528], null, 0.008, 'ts_buckle');
  boxAt(Crimson, [0.072, 0.022, 0.215], [0, -0.168, 0.385], [-0.10, 0, 0], 0.008, 'ts_sash_front');
  boxAt(Bronze, [0.076, 0.024, 0.030], [0, -0.180, 0.285], [-0.10, 0, 0], 0.006, 'ts_sash_front_tip');
  ribbon(Crimson, [
    [0.140, 0.080, 0.505], [0.205, 0.168, 0.452],
    [0.250, 0.252, 0.352], [0.262, 0.318, 0.228],
  ], [0.044, 0.060, 0.068, 0.054], 0.009, [0.78, -0.55, 0.22], 'ts_sash_tail');
  ribbon(Bronze, [
    [0.258, 0.300, 0.258], [0.264, 0.340, 0.160],
  ], [0.064, 0.050], 0.011, [0.78, -0.55, 0.22], 'ts_sash_tip');

  // ---- muscled steel/bronze gladiator cuirass ----
  ringLoft(Steel, [
    { z: 0.525, rx: 0.156, ry: 0.122 },
    { z: 0.610, rx: 0.186, ry: 0.140 },
  ], 10, false, 'ts_cuirass_low');
  ringLoft(Bronze, [
    { z: 0.595, rx: 0.190, ry: 0.144 },
    { z: 0.665, rx: 0.204, ry: 0.148 },
    { z: 0.735, rx: 0.200, ry: 0.142 },
    { z: 0.772, rx: 0.110, ry: 0.090 },
  ], 10, false, 'ts_cuirass_top');
  ringLoft(Dark, [
    { z: 0.572, rx: 0.192, ry: 0.146 },
    { z: 0.598, rx: 0.194, ry: 0.148 },
  ], 10, false, 'ts_cuirass_band');
  // crossed leather harness straps on the steel belly
  beam(Leather, [0.125, -0.130, 0.598], [-0.120, -0.122, 0.545], 0.036, 0.022, 0.004, 'ts_harness_a');
  beam(Leather, [-0.125, -0.130, 0.598], [0.120, -0.122, 0.545], 0.036, 0.022, 0.004, 'ts_harness_b');
  for (const sx of [-1, 1]) {
    icoAt(Bronze, [0.030, 0.020, 0.034], [sx * 0.088, -0.148, 0.690], null, 1, 'ts_pec_stud');
  }

  // ---- right (-X, spear arm) huge bronze galerus pauldron + spike ----
  icoAt(Bronze, [0.126, 0.132, 0.096], [-0.240, 0.0, 0.760], null, 1, 'ts_galerus_top');
  boxAt(Bronze, [0.175, 0.210, 0.090], [-0.272, 0.0, 0.700], [0, -0.42, 0], 0.020, 'ts_galerus_lame');
  boxAt(Steel, [0.150, 0.190, 0.070], [-0.300, 0.0, 0.638], [0, -0.50, 0], 0.018, 'ts_galerus_lame2');
  limb(Bronze, [-0.262, 0.0, 0.800], [-0.300, 0.0, 0.868], 0.034, 0.004, 5, 'ts_galerus_spike');
  // left (+X) light leather shoulder cap
  icoAt(Leather, [0.092, 0.102, 0.072], [0.218, 0.0, 0.735], null, 1, 'ts_shoulder_l');
  icoAt(Bronze, [0.026, 0.026, 0.026], [0.220, 0.0, 0.794], null, 1, 'ts_shoulder_stud_l');

  // ---- right (-X) arm + tall spear ----
  limb(Skin, [-0.225, 0.0, 0.720], [-0.298, -0.048, 0.625], 0.065, 0.055, 8, 'ts_uarm_r');
  icoAt(Bronze, [0.056, 0.056, 0.056], [-0.298, -0.048, 0.625], null, 1, 'ts_elbow_r');
  limb(Skin, [-0.298, -0.048, 0.625], [-0.298, -0.165, 0.660], 0.058, 0.050, 8, 'ts_forearm_r');
  limb(Leather, [-0.298, -0.085, 0.636], [-0.298, -0.112, 0.647], 0.062, 0.061, 8, 'ts_manica1');
  limb(Leather, [-0.298, -0.118, 0.649], [-0.298, -0.142, 0.657], 0.060, 0.059, 8, 'ts_manica2');
  icoAt(Leather, [0.048, 0.048, 0.050], [-0.298, -0.172, 0.681], null, 1, 'ts_hand_r');

  const spX = -0.300, spY = -0.176;
  limb(Leather, [spX, spY, 0.055], [spX, spY, 0.900], 0.022, 0.022, 6, 'ts_spear_shaft');
  limb(Bronze, [spX, spY, 0.040], [spX, spY, 0.115], 0.032, 0.026, 6, 'ts_spear_butt');
  limb(Dark, [spX, spY, 0.680], [spX, spY, 0.790], 0.027, 0.027, 6, 'ts_spear_grip');
  limb(Bronze, [spX, spY, 0.855], [spX, spY, 0.892], 0.040, 0.030, 8, 'ts_spear_collar');
  const SPM = frameMatrix([spX, spY, 0.888], [0, 0, 1], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.000, hw: 0.018, ht: 0.010 },
    { z: 0.045, hw: 0.062, ht: 0.018 },
    { z: 0.100, hw: 0.050, ht: 0.014 },
    { z: 0.157, hw: 0.004, ht: 0.003 },
  ], SPM, 'ts_spear_head');
  // small crimson arena pennon below the spearhead
  extrudePoly(Crimson, [
    [0.018, 0.862], [0.018, 0.790], [0.112, 0.756], [0.084, 0.812], [0.112, 0.850],
  ], 0.016, Matrix.Translation(Vector([spX, spY, 0.0])), 0, 'ts_spear_pennon');

  // ---- left (+X) arm + round sunburst crest shield ----
  limb(Skin, [0.210, 0.0, 0.710], [0.280, -0.045, 0.612], 0.063, 0.053, 8, 'ts_uarm_l');
  icoAt(Bronze, [0.054, 0.054, 0.054], [0.280, -0.045, 0.612], null, 1, 'ts_elbow_l');
  limb(Leather, [0.280, -0.045, 0.612], [0.236, -0.168, 0.600], 0.058, 0.049, 8, 'ts_bracer_l');
  icoAt(Skin, [0.043, 0.044, 0.044], [0.230, -0.182, 0.598], null, 1, 'ts_hand_l');

  const SH = TRS([0.222, -0.222, 0.588], [0.05, 0, 0.12], null);
  discLocal(Bronze, SH, -0.040, 0.028, 0.188, 14, 'ts_shield_rim');
  discLocal(Steel, SH, -0.054, -0.034, 0.166, 14, 'ts_shield_inner_rim');
  discLocal(Crimson, SH, -0.066, -0.048, 0.146, 14, 'ts_shield_face');
  icoWithM(Bronze, [0.056, 0.036, 0.056], SH.matmul(Matrix.Translation(Vector([0, -0.076, 0]))), 1, 'ts_shield_boss');
  for (let i = 0; i < 6; i++) {
    const a = i * Math.PI / 3;
    const rx = Math.cos(a) * 0.102, rz = Math.sin(a) * 0.102;
    boxWithM(Bronze, [0.030, 0.022, 0.078],
      SH.matmul(TRS([rx, -0.070, rz], [0, Math.atan2(rx, rz), 0], null)), 0, 'ts_shield_ray');
  }
  for (const st of [[0.164, 0], [-0.164, 0], [0, 0.164], [0, -0.164]]) {
    icoWithM(Steel, [0.017, 0.013, 0.017], SH.matmul(Matrix.Translation(Vector([st[0], -0.048, st[1]]))), 1, 'ts_shield_stud');
  }

  // ---- head: open-face crested gladiator helm ----
  limb(Skin, [0, -0.004, 0.758], [0, -0.010, 0.812], 0.052, 0.050, 8, 'ts_neck');
  icoAt(Skin, [0.106, 0.102, 0.114], [0, -0.026, 0.876], null, 2, 'ts_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Hair, [0.017, 0.010, 0.020], [sx * 0.040, -0.120, 0.888], null, 1, 'ts_eye');
    boxAt(Hair, [0.050, 0.014, 0.015], [sx * 0.041, -0.124, 0.917], [0, -sx * 0.20, 0], 0, 'ts_brow');
    boxAt(Steel, [0.030, 0.092, 0.105], [sx * 0.108, -0.030, 0.892], [0, 0, sx * 0.06], 0.010, 'ts_cheek_guard');
  }
  icoAt(Skin, [0.021, 0.026, 0.024], [0, -0.132, 0.872], null, 1, 'ts_nose');
  boxAt(Dark, [0.040, 0.008, 0.008], [0.008, -0.127, 0.845], null, 0, 'ts_smirk');
  // helm dome (ring loft), bronze brow + nasal
  ringLoft(Steel, [
    { z: 0.925, rx: 0.134, ry: 0.130, cy: 0.004 },
    { z: 0.978, rx: 0.118, ry: 0.114, cy: 0.004 },
    { z: 1.016, rx: 0.070, ry: 0.068, cy: 0.004 },
    { z: 1.032, rx: 0.024, ry: 0.024, cy: 0.004 },
  ], 10, false, 'ts_helm_dome');
  ringLoft(Bronze, [
    { z: 0.915, rx: 0.137, ry: 0.133, cy: 0.004 },
    { z: 0.946, rx: 0.138, ry: 0.134, cy: 0.004 },
  ], 10, false, 'ts_helm_brow');
  boxAt(Bronze, [0.028, 0.032, 0.082], [0, -0.130, 0.916], [0.08, 0, 0], 0.008, 'ts_nasal');
  // tall swept-back crimson crest fin (extruded in YZ plane)
  const crestPts = [
    [-0.122, 0.956], [-0.110, 1.008], [-0.048, 1.042], [0.032, 1.052],
    [0.110, 1.030], [0.174, 0.978], [0.208, 0.908], [0.150, 0.916],
    [0.086, 0.966], [0.020, 0.994], [-0.058, 0.982],
  ];
  extrudePoly(Crimson, crestPts, 0.060, TRS([0, 0, 0], [0, 0, Math.PI / 2], null), 0, 'ts_crest');
  // bronze crest spine clamp
  boxAt(Bronze, [0.078, 0.094, 0.036], [0, -0.076, 1.012], [-0.35, 0, 0], 0.008, 'ts_crest_clamp');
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
  const gm = makeMat('MiniQaGroundMat', '#2c3440', 0.92, 0.0, null, null, false);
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
  dune_duelist: { height: [0.92, 1.08] },
  garrison_captain: { height: [0.92, 1.08] },
  citadel_warden: { height: [0.92, 1.08] },
  wall_archer: { height: [0.92, 1.08] },
  trial_sentinel: { height: [0.92, 1.08] },
};

async function finalizeAndExport(key, name) {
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
    for (let k = 0; k < 3; k++) {
      const c = k === 0 ? v.co.x : k === 1 ? v.co.y : v.co.z;
      if (c < mn[k]) mn[k] = c;
      if (c > mx[k]) mx[k] = c;
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2]})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2]} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (${mn} .. ${mx})`);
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
    cells: sheet.cells,
    width: sheet.width,
    height: sheet.height,
    elapsed_ms: sheet.elapsed_ms,
    warnings: sheet.warnings || [],
  };
}

function cleanupMini(ob) {
  try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
  const meshes = Array.from(D.meshes);
  for (const m of meshes) {
    if (m.users === 0) {
      try { D.meshes.remove(m); } catch (e) {}
    }
  }
  for (const m of miniMats) {
    try { D.materials.remove(m); } catch (e) {}
  }
  miniMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'dune_duelist', name: 'mini_dune_duelist', fn: buildDuneDuelist },
  { key: 'garrison_captain', name: 'mini_garrison_captain', fn: buildGarrisonCaptain },
  { key: 'citadel_warden', name: 'mini_citadel_warden', fn: buildCitadelWarden },
  { key: 'wall_archer', name: 'mini_wall_archer', fn: buildWallArcher },
  { key: 'trial_sentinel', name: 'mini_trial_sentinel', fn: buildTrialSentinel },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  miniMats = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  const sheet = await renderSheet(b.key, stats.bounds.max[2]);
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
  cleanupMini(stats.ob);
}

return { minis: results };
