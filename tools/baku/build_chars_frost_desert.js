// Baku Psychoscript: builds 5 unique character-specific 3D tabletop miniatures
// for the Frostspire Campaign & Desert Frontier roster (single joined
// multi-material GLB each, <=2800 tris, <=7 materials) and renders a 4-angle
// Cycles QA contact sheet per miniature.
//
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-mini-chars-frost \
//     script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/build_chars_frost_desert.js
//
// Outputs:
//   assets/models/units/mini_eira.glb          (frost_warden, 0.92-1.08)
//   assets/models/units/mini_ice_king.glb      (frost_monarch boss, 1.12-1.22)
//   assets/models/units/mini_frost_caster.glb  (mage / Rime Acolyte, 0.92-1.08)
//   assets/models/units/mini_goblin_raider.glb (archer / Snaggletooth, 0.92-1.08)
//   assets/models/units/mini_orc_warlord.glb   (brigand / Grommash, 0.92-1.08)
//   /tmp/baku_qa/sheet_mini_<key>.png          (4-angle QA per key)

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let heroMats = [];
let parts = [];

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
  for (let i = 0; i < heroMats.length; i++) {
    try { D.materials.remove(heroMats[i]); } catch (e) {}
  }
  heroMats = [];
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
  heroMats.push(m);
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

// Tapered cylinder/cone from p1 (radius r1) to p2 (radius r2).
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

// Octahedron / double-pyramid shard: half-extents radii[0..2] around loc.
function octa(mat, radii, loc, rot, name) {
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const T = Matrix.Translation(Vector(loc));
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  const flip = Euler([Math.PI, 0, 0], 'XYZ').to_matrix().to_4x4();
  for (const sgn of [1, -1]) {
    bpy.ops.mesh.primitive_cone_add({ vertices: 4, radius1: 1, radius2: 0, depth: 1, end_fill_type: 'TRIFAN' });
    const ob = C.active_object;
    let m = T.matmul(R);
    if (sgn === 1) {
      m = m.matmul(Matrix.Translation(Vector([0, 0, radii[2] * 0.5]))).matmul(S);
    } else {
      m = m.matmul(Matrix.Translation(Vector([0, 0, -radii[2] * 0.5]))).matmul(flip).matmul(S);
    }
    ob.data.transform(m);
    ob.data.update();
    register(ob, mat, name);
  }
}

// ---------------------------------------------------------------------------
// 1. Eira — Frost Warden shield-maiden: silver/ice-blue armor, ice spear,
//    round frost shield, white-fur trimmed blue cloak, long silver hair.
// ---------------------------------------------------------------------------

function buildEira() {
  const Steel = makeMat('EiraSilverSteel', '#c9d6e6', 0.28, 0.82);
  const IceBlue = makeMat('EiraIceBlue', '#5b9bd6', 0.50, 0.20);
  const DeepBlue = makeMat('EiraDeepBlue', '#2c4f8c', 0.75, 0.0);
  const Fur = makeMat('EiraWhiteFur', '#eef3f9', 0.92, 0.0);
  const Hair = makeMat('EiraSilverHair', '#dde6f3', 0.52, 0.0);
  const Skin = makeMat('EiraSkin', '#f2c7ad', 0.60, 0.0);
  const IceGlow = makeMat('EiraIceGlow', '#7fdcff', 0.22, 0.0, '#58ccff', 2.2);

  // ---- armored legs / boots ----
  for (const sx of [-1, 1]) {
    boxAt(DeepBlue, [0.125, 0.205, 0.088], [sx * 0.10, -0.035, 0.044], [0, 0, sx * 0.08], 0.022, 'eira_boot');
    boxAt(Steel, [0.108, 0.085, 0.062], [sx * 0.10, -0.122, 0.046], [0, 0, sx * 0.08], 0.015, 'eira_toecap');
    limb(Steel, [sx * 0.10, -0.012, 0.275], [sx * 0.10, -0.030, 0.075], 0.064, 0.052, 8, 'eira_greave');
    icoAt(Steel, [0.062, 0.058, 0.050], [sx * 0.10, -0.038, 0.275], null, 1, 'eira_knee');
    icoAt(IceGlow, [0.020, 0.016, 0.020], [sx * 0.10, -0.092, 0.276], null, 1, 'eira_knee_gem');
    limb(DeepBlue, [sx * 0.088, 0.012, 0.47], [sx * 0.10, -0.008, 0.275], 0.078, 0.060, 8, 'eira_thigh');
  }

  // ---- ice-blue fauld skirt + silver trim + front tabard ----
  ringLoft(IceBlue, [
    { z: 0.355, rx: 0.215, ry: 0.168 },
    { z: 0.40, rx: 0.21, ry: 0.162 },
    { z: 0.47, rx: 0.178, ry: 0.138 },
    { z: 0.52, rx: 0.158, ry: 0.122 },
  ], 10, false, 'eira_fauld');
  ringLoft(Steel, [
    { z: 0.342, rx: 0.218, ry: 0.171 },
    { z: 0.368, rx: 0.221, ry: 0.174 },
  ], 10, false, 'eira_fauld_trim');
  boxAt(DeepBlue, [0.145, 0.030, 0.28], [0, -0.150, 0.335], [-0.12, 0, 0], 0.012, 'eira_tabard');
  boxAt(Fur, [0.152, 0.032, 0.028], [0, -0.166, 0.210], [-0.12, 0, 0], 0.008, 'eira_tabard_hem');
  icoAt(IceGlow, [0.024, 0.014, 0.034], [0, -0.176, 0.30], [-0.12, 0, 0], 1, 'eira_snow_gem');
  for (const sx of [-1, 1]) {
    boxAt(IceGlow, [0.020, 0.012, 0.020], [sx * 0.040, -0.172, 0.30], [-0.12, Math.PI / 4, 0], 0, 'eira_snow_flake');
  }

  // ---- silver breastplate + deep blue sash + gems ----
  ringLoft(Steel, [
    { z: 0.495, rx: 0.158, ry: 0.122 },
    { z: 0.56, rx: 0.176, ry: 0.132 },
    { z: 0.655, rx: 0.19, ry: 0.136 },
    { z: 0.73, rx: 0.166, ry: 0.116 },
    { z: 0.755, rx: 0.10, ry: 0.085 },
  ], 10, false, 'eira_breastplate');
  ringLoft(DeepBlue, [
    { z: 0.505, rx: 0.162, ry: 0.126 },
    { z: 0.545, rx: 0.170, ry: 0.130 },
  ], 10, false, 'eira_waist_sash');
  boxAt(Steel, [0.062, 0.028, 0.062], [0, -0.132, 0.525], [0, Math.PI / 4, 0], 0.008, 'eira_buckle');
  icoAt(IceGlow, [0.020, 0.014, 0.026], [0, -0.152, 0.525], null, 1, 'eira_buckle_gem');
  boxAt(IceBlue, [0.072, 0.022, 0.072], [0, -0.140, 0.645], [0, Math.PI / 4, 0], 0.008, 'eira_chest_emblem');
  icoAt(IceGlow, [0.022, 0.014, 0.022], [0, -0.158, 0.645], null, 1, 'eira_chest_gem');

  // ---- fluffy white fur mantle ----
  ringLoft(Fur, [
    { z: 0.695, rx: 0.205, ry: 0.152 },
    { z: 0.735, rx: 0.218, ry: 0.162 },
    { z: 0.775, rx: 0.160, ry: 0.126 },
    { z: 0.80, rx: 0.098, ry: 0.086 },
  ], 10, false, 'eira_fur_mantle');

  // ---- sweeping deep-blue cape with white-fur lower trim ----
  ribbon(DeepBlue, [
    [0.0, 0.115, 0.745],
    [0.018, 0.185, 0.62],
    [0.042, 0.25, 0.455],
    [0.062, 0.295, 0.29],
    [0.078, 0.32, 0.155],
  ], [0.165, 0.19, 0.212, 0.232, 0.228], 0.013, [1, 0, 0], 'eira_cape');
  // fluffy white fur hem puffs along the cape bottom edge
  for (let i = 0; i < 7; i++) {
    const fx = -0.135 + i * 0.07;
    const fz = 0.155 + 0.112 * (fx - 0.078) + (i % 2 ? 0.008 : -0.006);
    const fy = 0.320 - 0.021 * (fx - 0.078) + 0.010;
    icoAt(Fur, [0.050, 0.042, i % 2 ? 0.048 : 0.058], [fx, fy, fz], null, 1, 'eira_cape_fur_puff');
  }

  // ---- silver/ice-blue layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.105, 0.112, 0.082], [sx * 0.228, 0.0, 0.715], null, 2, 'eira_pauldron');
    boxAt(IceBlue, [0.142, 0.185, 0.072], [sx * 0.258, 0.0, 0.662], [0, sx * 0.42, 0], 0.020, 'eira_pauldron_lame');
    boxAt(Steel, [0.150, 0.194, 0.024], [sx * 0.272, 0.0, 0.622], [0, sx * 0.42, 0], 0.008, 'eira_pauldron_trim');
    icoAt(IceGlow, [0.026, 0.028, 0.026], [sx * 0.228, 0.0, 0.79], null, 1, 'eira_pauldron_stud');
  }

  // ---- left arm (+X) + tall crystalline ice spear ----
  limb(DeepBlue, [0.20, 0.0, 0.685], [0.272, -0.04, 0.595], 0.058, 0.048, 8, 'eira_uarm_l');
  limb(Steel, [0.272, -0.04, 0.595], [0.305, -0.11, 0.635], 0.054, 0.046, 8, 'eira_farm_l');
  icoAt(Skin, [0.042, 0.042, 0.044], [0.31, -0.125, 0.645], null, 1, 'eira_hand_l');
  limb(Steel, [0.31, -0.128, 0.018], [0.31, -0.128, 0.875], 0.017, 0.017, 6, 'eira_spear_shaft');
  limb(IceBlue, [0.31, -0.128, 0.585], [0.31, -0.128, 0.70], 0.026, 0.026, 6, 'eira_spear_grip');
  limb(Steel, [0.31, -0.128, 0.855], [0.31, -0.128, 0.885], 0.034, 0.026, 6, 'eira_spear_collar');
  const SP = TRS([0.31, -0.128, 0.872], null, null);
  diamondBlade(IceGlow, [
    { z: 0.0, hw: 0.026, ht: 0.020 },
    { z: 0.045, hw: 0.082, ht: 0.034 },
    { z: 0.105, hw: 0.070, ht: 0.028 },
    { z: 0.165, hw: 0.036, ht: 0.016 },
    { z: 0.205, hw: 0.004, ht: 0.003 },
  ], SP, 'eira_spear_blade');
  limb(IceGlow, [0.31, -0.128, 0.895], [0.382, -0.128, 0.925], 0.026, 0.004, 5, 'eira_spear_wing_r');
  limb(IceGlow, [0.31, -0.128, 0.895], [0.238, -0.128, 0.925], 0.026, 0.004, 5, 'eira_spear_wing_l');
  limb(DeepBlue, [0.31, -0.118, 0.868], [0.343, -0.100, 0.755], 0.018, 0.006, 4, 'eira_spear_tassel_a');
  limb(DeepBlue, [0.31, -0.118, 0.868], [0.290, -0.090, 0.775], 0.018, 0.006, 4, 'eira_spear_tassel_b');

  // ---- right arm (-X) + round frost shield ----
  limb(DeepBlue, [-0.20, 0.0, 0.685], [-0.275, -0.035, 0.60], 0.058, 0.048, 8, 'eira_uarm_r');
  limb(Steel, [-0.275, -0.035, 0.60], [-0.252, -0.128, 0.575], 0.054, 0.046, 8, 'eira_farm_r');
  icoAt(Skin, [0.042, 0.042, 0.044], [-0.25, -0.145, 0.572], null, 1, 'eira_hand_r');
  limb(Steel, [-0.252, -0.160, 0.572], [-0.252, -0.202, 0.572], 0.146, 0.138, 12, 'eira_shield_base');
  limb(IceBlue, [-0.252, -0.200, 0.572], [-0.252, -0.226, 0.572], 0.108, 0.088, 12, 'eira_shield_face');
  limb(Steel, [-0.252, -0.224, 0.572], [-0.252, -0.246, 0.572], 0.062, 0.048, 10, 'eira_shield_ring');
  icoAt(IceGlow, [0.032, 0.026, 0.036], [-0.252, -0.250, 0.572], null, 1, 'eira_shield_boss');
  for (const d of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    icoAt(IceGlow, [d[0] ? 0.024 : 0.014, 0.012, d[1] ? 0.024 : 0.014],
      [-0.252 + d[0] * 0.082, -0.237, 0.572 + d[1] * 0.082], null, 1, 'eira_shield_rune');
  }

  // ---- head / face / silver hair / ice circlet ----
  limb(Skin, [0, -0.004, 0.745], [0, -0.010, 0.80], 0.050, 0.048, 8, 'eira_neck');
  icoAt(Skin, [0.108, 0.103, 0.112], [0, -0.012, 0.865], null, 2, 'eira_head', true);
  for (const sx of [-1, 1]) {
    icoAt(IceBlue, [0.022, 0.012, 0.027], [sx * 0.042, -0.108, 0.872], null, 1, 'eira_eye');
    boxAt(Hair, [0.050, 0.014, 0.013], [sx * 0.043, -0.110, 0.905], [0, -sx * 0.16, 0], 0, 'eira_brow');
    limb(Hair, [sx * 0.052, -0.070, 0.955], [sx * 0.084, -0.104, 0.918], 0.030, 0.005, 5, 'eira_fringe');
    boxAt(DeepBlue, [0.022, 0.008, 0.006], [sx * 0.0, -0.112, 0.826], null, 0, 'eira_lip');
  }
  icoAt(Hair, [0.122, 0.116, 0.106], [0, 0.022, 0.905], null, 2, 'eira_hair_back');
  limb(Hair, [0, -0.075, 0.955], [0, -0.118, 0.930], 0.032, 0.005, 5, 'eira_fringe_c');
  limb(Hair, [0, 0.08, 0.88], [0, 0.115, 0.60], 0.062, 0.028, 6, 'eira_hair_tail');
  for (const sx of [-1, 1]) {
    tubePolyline(Hair, [
      [sx * 0.098, -0.040, 0.915],
      [sx * 0.122, -0.075, 0.82],
      [sx * 0.126, -0.098, 0.71],
      [sx * 0.112, -0.105, 0.635],
    ], [0.036, 0.040, 0.034, 0.014], 5, [0, 1, 0], 'eira_sidelock');
  }
  ringLoft(IceBlue, [
    { z: 0.928, rx: 0.120, ry: 0.114, cy: 0.004 },
    { z: 0.952, rx: 0.123, ry: 0.117, cy: 0.004 },
  ], 12, false, 'eira_circlet');
  icoAt(IceGlow, [0.022, 0.015, 0.030], [0, -0.122, 0.942], null, 1, 'eira_circlet_gem');
  for (const sx of [-1, 1]) {
    icoAt(IceGlow, [0.014, 0.012, 0.020], [sx * 0.072, -0.096, 0.944], null, 1, 'eira_circlet_gem_s');
  }
}

// ---------------------------------------------------------------------------
// 2. Ice King — towering frozen lich-king: dark royal-blue armor, asymmetric
//    jagged ice crown, long icicle beard, glowing chest core, huge frozen
//    greatsword planted point-down in front, ice-shard collar & aura crystals.
// ---------------------------------------------------------------------------

function buildIceKing() {
  const Royal = makeMat('IceKingDarkRoyal', '#22386e', 0.72, 0.05);
  const DarkSteel = makeMat('IceKingDarkSteel', '#3b4c6e', 0.36, 0.78);
  const Crystal = makeMat('IceKingCrystal', '#8ccbe8', 0.22, 0.10);
  const Glow = makeMat('IceKingGlow', '#7fe6ff', 0.22, 0.0, '#5ed9ff', 3.2);
  const Lich = makeMat('IceKingLichSkin', '#9db2cc', 0.58, 0.0);
  const Beard = makeMat('IceKingFrostBeard', '#e2ecf6', 0.55, 0.0);

  // ---- armoured legs & sabatons ----
  for (const sx of [-1, 1]) {
    boxAt(DarkSteel, [0.148, 0.23, 0.105], [sx * 0.115, -0.03, 0.0525], [0, 0, sx * 0.06], 0.024, 'ik_boot');
    boxAt(Royal, [0.122, 0.095, 0.072], [sx * 0.115, -0.118, 0.042], [0, 0, sx * 0.06], 0.016, 'ik_sabaton');
    limb(DarkSteel, [sx * 0.112, -0.006, 0.46], [sx * 0.115, -0.022, 0.085], 0.092, 0.074, 8, 'ik_greave');
    icoAt(DarkSteel, [0.084, 0.082, 0.078], [sx * 0.112, -0.040, 0.458], null, 1, 'ik_knee');
    limb(Crystal, [sx * 0.112, -0.070, 0.462], [sx * 0.112, -0.185, 0.505], 0.036, 0.004, 5, 'ik_knee_shard');
    limb(Royal, [sx * 0.098, 0.012, 0.63], [sx * 0.112, -0.008, 0.455], 0.102, 0.086, 8, 'ik_thigh');
  }

  // ---- royal fauld skirt + crystal hem + front tabard + side tassets ----
  ringLoft(Royal, [
    { z: 0.40, rx: 0.275, ry: 0.215 },
    { z: 0.475, rx: 0.24, ry: 0.19 },
    { z: 0.55, rx: 0.205, ry: 0.16 },
    { z: 0.62, rx: 0.178, ry: 0.138 },
  ], 10, false, 'ik_fauld');
  ringLoft(Crystal, [
    { z: 0.386, rx: 0.279, ry: 0.219 },
    { z: 0.412, rx: 0.283, ry: 0.223 },
  ], 10, false, 'ik_fauld_trim');
  boxAt(Royal, [0.155, 0.045, 0.33], [0, -0.20, 0.40], [-0.08, 0, 0], 0.014, 'ik_tabard');
  boxAt(Crystal, [0.160, 0.050, 0.028], [0, -0.218, 0.245], [-0.08, 0, 0], 0, 'ik_tabard_hem');
  icoAt(Glow, [0.026, 0.016, 0.040], [0, -0.234, 0.37], [-0.08, 0, 0], 1, 'ik_tabard_gem');
  for (const sx of [-1, 1]) {
    boxAt(DarkSteel, [0.07, 0.20, 0.24], [sx * 0.238, 0.0, 0.47], [0, sx * 0.14, 0], 0.014, 'ik_tasset');
  }

  // ---- dark royal cuirass, chestplate, glowing core, frost V trim, belt ----
  ringLoft(Royal, [
    { z: 0.60, rx: 0.172, ry: 0.136 },
    { z: 0.67, rx: 0.20, ry: 0.152 },
    { z: 0.79, rx: 0.232, ry: 0.168 },
    { z: 0.87, rx: 0.212, ry: 0.148 },
    { z: 0.905, rx: 0.128, ry: 0.106 },
  ], 10, false, 'ik_cuirass');
  boxAt(DarkSteel, [0.235, 0.06, 0.15], [0, -0.148, 0.768], null, 0.022, 'ik_chestplate');
  icoAt(Glow, [0.034, 0.022, 0.05], [0, -0.186, 0.765], null, 1, 'ik_core');
  limb(Crystal, [-0.145, -0.160, 0.845], [0, -0.192, 0.775], 0.024, 0.014, 4, 'ik_chest_trim_l');
  limb(Crystal, [0.145, -0.160, 0.845], [0, -0.192, 0.775], 0.024, 0.014, 4, 'ik_chest_trim_r');
  ringLoft(DarkSteel, [
    { z: 0.595, rx: 0.182, ry: 0.144 },
    { z: 0.64, rx: 0.188, ry: 0.148 },
  ], 10, false, 'ik_belt');
  ringLoft(DarkSteel, [
    { z: 0.885, rx: 0.165, ry: 0.132 },
    { z: 0.94, rx: 0.145, ry: 0.118 },
  ], 10, false, 'ik_gorget');

  // ---- jagged ice-shard collar rising behind the head ----
  limb(Crystal, [0.13, 0.10, 0.93], [0.225, 0.15, 1.10], 0.050, 0.005, 5, 'ik_collar_ice_r');
  limb(Crystal, [-0.13, 0.10, 0.93], [-0.225, 0.15, 1.10], 0.050, 0.005, 5, 'ik_collar_ice_l');
  limb(Crystal, [0.06, 0.13, 0.93], [0.09, 0.18, 1.07], 0.036, 0.004, 5, 'ik_collar_ice_r2');
  limb(Crystal, [-0.06, 0.13, 0.93], [-0.09, 0.18, 1.07], 0.036, 0.004, 5, 'ik_collar_ice_l2');

  // ---- layered royal pauldrons with crystal shards ----
  for (const sx of [-1, 1]) {
    icoAt(Royal, [0.132, 0.14, 0.10], [sx * 0.250, 0.0, 0.86], null, 2, 'ik_pauldron_top');
    boxAt(DarkSteel, [0.18, 0.24, 0.082], [sx * 0.290, 0.0, 0.802], [0, sx * 0.42, 0], 0.022, 'ik_pauldron_lame');
    boxAt(Crystal, [0.185, 0.246, 0.022], [sx * 0.315, 0.0, 0.762], [0, sx * 0.42, 0], 0.008, 'ik_pauldron_trim');
    limb(Crystal, [sx * 0.27, 0.02, 0.90], [sx * 0.338, 0.03, 1.03], 0.044, 0.005, 5, 'ik_shoulder_shard_a');
    limb(Crystal, [sx * 0.225, 0.05, 0.90], [sx * 0.255, 0.07, 1.01], 0.036, 0.004, 5, 'ik_shoulder_shard_b');
  }

  // ---- long royal cape with frost trim ----
  ribbon(Royal, [
    [0.0, 0.125, 0.86],
    [0.012, 0.20, 0.74],
    [0.026, 0.28, 0.57],
    [0.042, 0.335, 0.38],
    [0.055, 0.36, 0.215],
  ], [0.205, 0.245, 0.28, 0.30, 0.285], 0.016, [1, 0, 0], 'ik_cape');
  ribbon(Crystal, [
    [0.050, 0.346, 0.31],
    [0.055, 0.36, 0.215],
  ], [0.296, 0.288], 0.019, [1, 0, 0], 'ik_cape_frost_trim');

  // ---- lich head, glowing eyes, frost brows, icicle beard, white hair ----
  limb(Lich, [0, -0.004, 0.895], [0, -0.018, 0.965], 0.048, 0.046, 8, 'ik_neck');
  icoAt(Lich, [0.102, 0.098, 0.112], [0, -0.036, 1.005], null, 2, 'ik_head', true);
  icoAt(Beard, [0.118, 0.11, 0.10], [0, 0.03, 1.015], null, 2, 'ik_hair_back');
  for (const sx of [-1, 1]) {
    icoAt(DarkSteel, [0.036, 0.018, 0.028], [sx * 0.042, -0.122, 1.014], null, 1, 'ik_socket');
    icoAt(Glow, [0.017, 0.010, 0.012], [sx * 0.042, -0.136, 1.014], null, 1, 'ik_eye');
    limb(Beard, [sx * 0.095, -0.030, 1.035], [sx * 0.116, -0.072, 0.90], 0.036, 0.016, 6, 'ik_hair_lock');
    limb(Beard, [sx * 0.036, -0.125, 0.952], [sx * 0.062, -0.158, 0.868], 0.028, 0.004, 5, 'ik_mustache');
    limb(Beard, [sx * 0.048, -0.110, 0.945], [sx * 0.068, -0.155, 0.855], 0.030, 0.005, 5, 'ik_beard_side');
  }
  boxAt(Crystal, [0.118, 0.034, 0.026], [0, -0.118, 1.052], null, 0.008, 'ik_brow');
  icoAt(Crystal, [0.020, 0.020, 0.026], [0, -0.128, 1.038], null, 1, 'ik_brow_gem');
  limb(Lich, [0, -0.125, 1.00], [0, -0.154, 0.968], 0.020, 0.007, 4, 'ik_nose');
  boxAt(DarkSteel, [0.068, 0.016, 0.018], [0, -0.128, 0.952], null, 0, 'ik_mouth');
  limb(Beard, [0, -0.118, 0.948], [0, -0.190, 0.840], 0.062, 0.006, 6, 'ik_beard_c');

  // ---- dark steel crown band + asymmetric jagged ice crown + gem ----
  ringLoft(DarkSteel, [
    { z: 1.078, rx: 0.114, ry: 0.110 },
    { z: 1.112, rx: 0.108, ry: 0.104 },
  ], 10, false, 'ik_crown_band');
  icoAt(Glow, [0.026, 0.018, 0.032], [0, -0.108, 1.096], null, 1, 'ik_crown_gem');
  limb(Crystal, [0, -0.078, 1.10], [0, -0.088, 1.178], 0.040, 0.004, 4, 'ik_crown_spire_c');
  for (const sx of [-1, 1]) {
    limb(Crystal, [sx * 0.058, -0.062, 1.10], [sx * 0.072, -0.072, 1.158], 0.032, 0.004, 4, 'ik_crown_spire_f');
    limb(Crystal, [sx * 0.098, -0.012, 1.10], [sx * 0.128, -0.010, 1.148], 0.030, 0.004, 4, 'ik_crown_spire_s');
    limb(Crystal, [sx * 0.060, 0.070, 1.10], [sx * 0.076, 0.090, 1.142], 0.030, 0.004, 4, 'ik_crown_spire_b');
  }
  limb(Crystal, [0, 0.085, 1.10], [0, 0.108, 1.152], 0.034, 0.004, 4, 'ik_crown_spire_back');

  // ---- arms gripping the planted frozen greatsword ----
  const swX = -0.015, swY = -0.215;
  limb(Royal, [0.25, 0.0, 0.85], [0.315, -0.055, 0.745], 0.082, 0.066, 8, 'ik_uarm_l');
  limb(DarkSteel, [0.315, -0.055, 0.745], [0.070, -0.195, 0.858], 0.062, 0.050, 8, 'ik_farm_l');
  icoAt(DarkSteel, [0.058, 0.060, 0.060], [0.045, -0.212, 0.862], null, 1, 'ik_hand_l');
  limb(Royal, [-0.25, 0.0, 0.85], [-0.322, -0.05, 0.752], 0.082, 0.066, 8, 'ik_uarm_r');
  limb(DarkSteel, [-0.322, -0.05, 0.752], [-0.075, -0.195, 0.800], 0.062, 0.050, 8, 'ik_farm_r');
  icoAt(DarkSteel, [0.058, 0.060, 0.060], [-0.052, -0.212, 0.796], null, 1, 'ik_hand_r');

  // ---- frozen greatsword (point-down in front) ----
  diamondBlade(Crystal, [
    { z: 0.005, hw: 0.006, ht: 0.004 },
    { z: 0.135, hw: 0.075, ht: 0.028 },
    { z: 0.22, hw: 0.105, ht: 0.034 },
    { z: 0.46, hw: 0.092, ht: 0.030 },
    { z: 0.64, hw: 0.082, ht: 0.028 },
    { z: 0.675, hw: 0.060, ht: 0.026 },
  ], TRS([swX, swY, 0], null, null), 'ik_greatsword_blade');
  boxAt(Glow, [0.026, 0.074, 0.44], [swX, swY, 0.425], null, 0.008, 'ik_greatsword_full');
  limb(Crystal, [swX - 0.090, swY, 0.52], [swX - 0.145, swY, 0.585], 0.022, 0.004, 5, 'ik_greatsword_jag_l');
  limb(Crystal, [swX + 0.090, swY, 0.28], [swX + 0.140, swY, 0.345], 0.022, 0.004, 5, 'ik_greatsword_jag_r');
  boxAt(DarkSteel, [0.30, 0.075, 0.058], [swX, swY, 0.692], null, 0.016, 'ik_guard');
  limb(Crystal, [swX - 0.13, swY, 0.70], [swX - 0.185, swY, 0.765], 0.030, 0.004, 5, 'ik_guard_horn_l');
  limb(Crystal, [swX + 0.13, swY, 0.70], [swX + 0.185, swY, 0.765], 0.030, 0.004, 5, 'ik_guard_horn_r');
  limb(Royal, [swX, swY, 0.715], [swX, swY, 0.865], 0.028, 0.028, 8, 'ik_grip');
  icoAt(Glow, [0.046, 0.042, 0.058], [swX, swY, 0.89], null, 1, 'ik_pommel');

  // ---- floating frost shards + grounded base ice crystals ----
  octa(Crystal, [0.040, 0.034, 0.075], [0.315, 0.06, 1.00], [0.2, 0.3, -0.3], 'ik_frost_shard_l');
  octa(Crystal, [0.034, 0.030, 0.065], [-0.322, 0.04, 0.97], [-0.2, 0.2, 0.35], 'ik_frost_shard_r');
  octa(Glow, [0.022, 0.020, 0.042], [0.215, -0.06, 1.085], [0.1, 0.4, 0.2], 'ik_frost_shard_c');
  limb(Crystal, [0.285, 0.130, 0.0], [0.285, 0.130, 0.190], 0.056, 0.004, 5, 'ik_base_crystal_r');
  limb(Crystal, [0.242, 0.188, 0.0], [0.242, 0.188, 0.110], 0.034, 0.004, 5, 'ik_base_crystal_r2');
  limb(Crystal, [-0.285, 0.130, 0.0], [-0.285, 0.130, 0.178], 0.054, 0.004, 5, 'ik_base_crystal_l');
  limb(Crystal, [-0.242, 0.188, 0.0], [-0.242, 0.188, 0.105], 0.034, 0.004, 5, 'ik_base_crystal_l2');
}

// ---------------------------------------------------------------------------
// 3. Rime Acolyte — hooded frost acolyte: blue-white layered robes, white
//    cape, pointed frost-touched ears, tall silver staff crowned with a
//    crystal cluster, floating frost shard over open palm.
// ---------------------------------------------------------------------------

function buildFrostCaster() {
  const Robe = makeMat('AcolyteDeepBlue', '#2f5c9e', 0.74, 0.0);
  const White = makeMat('AcolyteIceWhite', '#e8eff7', 0.72, 0.0);
  const Pale = makeMat('AcolytePaleBlue', '#7fb2de', 0.68, 0.0);
  const Silver = makeMat('AcolyteSilver', '#c3cfdf', 0.38, 0.55);
  const Skin = makeMat('AcolyteSkin', '#cbd6c6', 0.62, 0.0);
  const Crystal = makeMat('AcolyteCrystal', '#8fd0ee', 0.22, 0.10);
  const Glow = makeMat('AcolyteGlow', '#6fdcff', 0.25, 0.0, '#4fd0ff', 3.0);

  // ---- shoes peeking under robe ----
  for (const sx of [-1, 1]) {
    boxAt(Robe, [0.115, 0.19, 0.085], [sx * 0.095, -0.075, 0.0425], [0, 0, sx * 0.08], 0.020, 'ac_shoe');
    boxAt(Pale, [0.065, 0.032, 0.030], [sx * 0.095, -0.152, 0.055], null, 0.006, 'ac_shoe_trim');
  }

  // ---- long blue A-line robe with white/pale hem ----
  ringLoft(Robe, [
    { z: 0.055, rx: 0.212, ry: 0.168 },
    { z: 0.16, rx: 0.205, ry: 0.160 },
    { z: 0.30, rx: 0.185, ry: 0.145 },
    { z: 0.46, rx: 0.160, ry: 0.125 },
    { z: 0.58, rx: 0.140, ry: 0.110 },
    { z: 0.665, rx: 0.120, ry: 0.098 },
  ], 10, false, 'ac_robe');
  ringLoft(White, [
    { z: 0.042, rx: 0.216, ry: 0.172 },
    { z: 0.085, rx: 0.220, ry: 0.175 },
    { z: 0.105, rx: 0.214, ry: 0.170 },
  ], 10, false, 'ac_robe_hem');
  ringLoft(Pale, [
    { z: 0.118, rx: 0.213, ry: 0.169 },
    { z: 0.138, rx: 0.210, ry: 0.166 },
  ], 10, false, 'ac_robe_hem_band');

  // ---- white front panel + pale stripe + glowing runes ----
  const PM = TRS([0, -0.143, 0.30], [-0.13, 0, 0], null);
  boxWithM(White, [0.105, 0.028, 0.42], PM, 0.010, 'ac_panel');
  boxWithM(Pale, [0.036, 0.030, 0.40], PM.matmul(Matrix.Translation(Vector([0, -0.004, 0]))), 0.006, 'ac_panel_stripe');
  boxWithM(Glow, [0.040, 0.014, 0.040], PM.matmul(TRS([0, -0.020, -0.090], [0, Math.PI / 4, 0], null)), 0, 'ac_rune_1');
  boxWithM(Glow, [0.034, 0.014, 0.034], PM.matmul(TRS([0, -0.020, 0.0], [0, Math.PI / 4, 0], null)), 0, 'ac_rune_2');
  boxWithM(Glow, [0.026, 0.014, 0.026], PM.matmul(TRS([0, -0.020, 0.075], [0, Math.PI / 4, 0], null)), 0, 'ac_rune_3');

  // ---- pale sash + silver diamond buckle ----
  ringLoft(Pale, [
    { z: 0.545, rx: 0.152, ry: 0.120 },
    { z: 0.585, rx: 0.156, ry: 0.123 },
  ], 10, false, 'ac_sash');
  boxAt(Silver, [0.070, 0.028, 0.066], [0, -0.126, 0.565], [0, Math.PI / 4, 0], 0.008, 'ac_buckle');
  icoAt(Glow, [0.020, 0.014, 0.024], [0, -0.146, 0.565], null, 1, 'ac_buckle_gem');

  // ---- white shoulder mantle with pale trim ----
  ringLoft(White, [
    { z: 0.615, rx: 0.198, ry: 0.152 },
    { z: 0.665, rx: 0.215, ry: 0.162 },
    { z: 0.72, rx: 0.155, ry: 0.122 },
    { z: 0.75, rx: 0.098, ry: 0.086 },
  ], 10, false, 'ac_mantle');
  ringLoft(Pale, [
    { z: 0.605, rx: 0.202, ry: 0.156 },
    { z: 0.63, rx: 0.211, ry: 0.160 },
  ], 10, false, 'ac_mantle_trim');

  // ---- white cape with pale hem ----
  ribbon(White, [
    [0.0, 0.115, 0.715],
    [0.015, 0.18, 0.60],
    [0.035, 0.245, 0.44],
    [0.055, 0.29, 0.28],
    [0.07, 0.315, 0.155],
  ], [0.148, 0.17, 0.19, 0.20, 0.185], 0.012, [1, 0, 0], 'ac_cape');
  ribbon(Pale, [
    [0.063, 0.303, 0.235],
    [0.07, 0.315, 0.155],
  ], [0.197, 0.188], 0.016, [1, 0, 0], 'ac_cape_trim');
  // pale frost rune emblem on the back of the white cape
  boxAt(Pale, [0.090, 0.022, 0.090], [0.043, 0.274, 0.385], [0.04, Math.PI / 4, 0], 0.008, 'ac_cape_rune_frame');
  icoAt(Glow, [0.026, 0.018, 0.032], [0.043, 0.292, 0.385], [0.04, 0, 0], 1, 'ac_cape_rune_gem');

  // ---- pointed deep-blue hood with white rim + goblin-ish pointed ears ----
  icoAt(Robe, [0.145, 0.138, 0.152], [0, 0.035, 0.875], null, 2, 'ac_hood', true);
  limb(Robe, [0, 0.10, 0.97], [0, 0.205, 1.005], 0.068, 0.008, 6, 'ac_hood_peak');
  for (const sx of [-1, 1]) {
    limb(Robe, [sx * 0.115, 0.0, 0.90], [sx * 0.125, -0.04, 0.77], 0.052, 0.030, 6, 'ac_hood_flap');
    limb(Skin, [sx * 0.095, -0.045, 0.875], [sx * 0.178, -0.028, 0.908], 0.024, 0.004, 5, 'ac_ear');
  }
  tubePolyline(White, [
    [-0.108, -0.070, 0.905],
    [-0.082, -0.100, 0.955],
    [0, -0.117, 0.975],
    [0.082, -0.100, 0.955],
    [0.108, -0.070, 0.905],
  ], [0.022, 0.026, 0.028, 0.026, 0.022], 5, [0, 1, 0], 'ac_hood_rim');
  icoAt(Silver, [0.024, 0.018, 0.026], [0, -0.118, 0.975], null, 1, 'ac_hood_clasp');

  // ---- face, glowing eyes, white fringe ----
  limb(Skin, [0, -0.005, 0.75], [0, -0.025, 0.82], 0.046, 0.044, 8, 'ac_neck');
  icoAt(Skin, [0.088, 0.084, 0.098], [0, -0.052, 0.872], null, 2, 'ac_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Glow, [0.023, 0.011, 0.015], [sx * 0.036, -0.130, 0.884], null, 1, 'ac_eye');
    boxAt(Pale, [0.046, 0.014, 0.012], [sx * 0.038, -0.130, 0.912], [0, -sx * 0.16, 0], 0, 'ac_brow');
    limb(White, [sx * 0.030, -0.085, 0.958], [sx * 0.068, -0.122, 0.925], 0.026, 0.005, 5, 'ac_fringe_side');
  }
  limb(White, [0, -0.090, 0.960], [0, -0.132, 0.930], 0.026, 0.005, 5, 'ac_fringe_c');
  boxAt(Robe, [0.026, 0.008, 0.007], [0, -0.133, 0.838], null, 0, 'ac_mouth');

  // ---- right arm (-X) + tall silver frost staff with crystal cluster ----
  limb(Robe, [-0.16, 0.0, 0.66], [-0.238, -0.035, 0.575], 0.060, 0.050, 8, 'ac_uarm_r');
  limb(Pale, [-0.238, -0.035, 0.575], [-0.282, -0.118, 0.635], 0.054, 0.074, 8, 'ac_farm_r');
  icoAt(Skin, [0.042, 0.042, 0.044], [-0.288, -0.134, 0.648], null, 1, 'ac_hand_r');
  limb(Silver, [-0.288, -0.145, 0.012], [-0.288, -0.145, 0.925], 0.017, 0.015, 6, 'ac_staff_shaft');
  limb(Pale, [-0.288, -0.145, 0.02], [-0.288, -0.145, 0.055], 0.024, 0.020, 6, 'ac_staff_ferrule');
  limb(Robe, [-0.288, -0.145, 0.60], [-0.288, -0.145, 0.695], 0.025, 0.025, 6, 'ac_staff_grip');
  limb(Silver, [-0.288, -0.145, 0.895], [-0.288, -0.145, 0.935], 0.034, 0.042, 6, 'ac_staff_cup');
  limb(Silver, [-0.288, -0.145, 0.92], [-0.352, -0.145, 0.995], 0.022, 0.005, 5, 'ac_prong_l');
  limb(Silver, [-0.288, -0.145, 0.92], [-0.224, -0.145, 0.995], 0.022, 0.005, 5, 'ac_prong_r');
  limb(Silver, [-0.288, -0.145, 0.92], [-0.288, -0.205, 0.985], 0.020, 0.005, 5, 'ac_prong_f');
  limb(Crystal, [-0.288, -0.145, 0.915], [-0.288, -0.145, 1.055], 0.048, 0.004, 5, 'ac_crystal_main');
  limb(Crystal, [-0.310, -0.140, 0.925], [-0.352, -0.135, 1.015], 0.026, 0.003, 5, 'ac_crystal_l');
  limb(Crystal, [-0.266, -0.140, 0.925], [-0.224, -0.135, 1.015], 0.026, 0.003, 5, 'ac_crystal_r');
  icoAt(Glow, [0.030, 0.030, 0.042], [-0.288, -0.168, 0.995], null, 1, 'ac_crystal_core');

  // ---- left arm (+X) open palm + floating frost shard ----
  limb(Robe, [0.16, 0.0, 0.66], [0.238, -0.045, 0.575], 0.060, 0.050, 8, 'ac_uarm_l');
  limb(Pale, [0.238, -0.045, 0.575], [0.205, -0.165, 0.645], 0.054, 0.070, 8, 'ac_farm_l');
  icoAt(Skin, [0.042, 0.042, 0.044], [0.198, -0.19, 0.655], null, 1, 'ac_hand_l');
  octa(Glow, [0.032, 0.028, 0.058], [0.20, -0.235, 0.76], [0.15, 0.25, 0.2], 'ac_frost_shard');
  icoAt(Crystal, [0.016, 0.016, 0.016], [0.135, -0.225, 0.70], null, 1, 'ac_frost_mote_1');
  icoAt(Crystal, [0.014, 0.014, 0.014], [0.262, -0.230, 0.80], null, 1, 'ac_frost_mote_2');
}

// ---------------------------------------------------------------------------
// 4. Snaggletooth — small wiry goblin raider: big pointed ears, long nose,
//    underbite fangs, brown sack cap, ragged orange desert scarf, patched
//    leather tunic, back quiver, crude shortbow with nocked arrow.
// ---------------------------------------------------------------------------

function buildGoblinRaider() {
  const Green = makeMat('GoblinGreen', '#7da64b', 0.62, 0.0);
  const Leather = makeMat('GoblinLeather', '#6a4526', 0.80, 0.0);
  const Sack = makeMat('GoblinSackCloth', '#a67c50', 0.86, 0.0);
  const Scarf = makeMat('GoblinScarfOrange', '#cc632e', 0.78, 0.0);
  const Wood = makeMat('GoblinBowWood', '#8a5a30', 0.68, 0.0);
  const Ivory = makeMat('GoblinBoneIvory', '#efe4c8', 0.55, 0.0);
  const Dark = makeMat('GoblinDark', '#2a1e17', 0.70, 0.0);

  // ---- thin green legs, wrapped ankles, leather feet ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.116, 0.19, 0.076], [sx * 0.095, -0.045, 0.038], [0, 0, sx * 0.10], 0.020, 'gb_foot');
    limb(Sack, [sx * 0.095, -0.020, 0.065], [sx * 0.095, -0.012, 0.135], 0.054, 0.050, 7, 'gb_ankle_wrap');
    limb(Sack, [sx * 0.094, -0.010, 0.125], [sx * 0.094, -0.006, 0.162], 0.055, 0.052, 7, 'gb_ankle_wrap2');
    limb(Green, [sx * 0.094, -0.006, 0.135], [sx * 0.098, 0.008, 0.272], 0.043, 0.050, 8, 'gb_shin');
    icoAt(Green, [0.052, 0.052, 0.046], [sx * 0.098, -0.004, 0.272], null, 1, 'gb_knee');
    limb(Green, [sx * 0.082, 0.020, 0.415], [sx * 0.096, 0.0, 0.272], 0.060, 0.045, 8, 'gb_thigh');
  }

  // ---- leather hips, orange tabard, tunic, belt, sack strap ----
  ringLoft(Leather, [
    { z: 0.385, rx: 0.148, ry: 0.108 },
    { z: 0.44, rx: 0.142, ry: 0.104 },
    { z: 0.495, rx: 0.128, ry: 0.095 },
  ], 8, false, 'gb_hips');
  boxAt(Scarf, [0.10, 0.026, 0.215], [0, -0.104, 0.325], [-0.07, 0, 0], 0.008, 'gb_tabard');
  boxAt(Dark, [0.036, 0.016, 0.03], [0, -0.118, 0.40], null, 0, 'gb_tabard_knot');
  ringLoft(Leather, [
    { z: 0.455, rx: 0.136, ry: 0.100 },
    { z: 0.545, rx: 0.150, ry: 0.106 },
    { z: 0.63, rx: 0.160, ry: 0.110 },
    { z: 0.685, rx: 0.120, ry: 0.090 },
    { z: 0.705, rx: 0.085, ry: 0.072 },
  ], 10, false, 'gb_tunic');
  ringLoft(Dark, [
    { z: 0.448, rx: 0.140, ry: 0.104 },
    { z: 0.478, rx: 0.145, ry: 0.107 },
  ], 10, false, 'gb_belt');
  boxAt(Ivory, [0.052, 0.022, 0.050], [0, -0.106, 0.463], [0, Math.PI / 4, 0], 0.006, 'gb_buckle');
  beam(Sack, [0.105, -0.114, 0.66], [-0.115, -0.105, 0.50], 0.038, 0.024, 0.006, 'gb_strap');

  // ---- ragged orange desert scarf + trailing tail ----
  ringLoft(Scarf, [
    { z: 0.665, rx: 0.150, ry: 0.106 },
    { z: 0.70, rx: 0.166, ry: 0.114 },
    { z: 0.73, rx: 0.118, ry: 0.090 },
  ], 10, false, 'gb_scarf');
  ribbon(Scarf, [
    [0.050, 0.080, 0.700],
    [0.110, 0.150, 0.665],
    [0.160, 0.208, 0.575],
    [0.190, 0.235, 0.470],
    [0.200, 0.238, 0.375],
  ], [0.045, 0.060, 0.066, 0.060, 0.040], 0.008, [0, 0, 1], 'gb_scarf_tail');
  ribbon(Scarf, [
    [0.025, 0.100, 0.675],
    [0.075, 0.160, 0.605],
    [0.100, 0.200, 0.505],
    [0.105, 0.215, 0.410],
  ], [0.035, 0.048, 0.046, 0.028], 0.007, [0, 0, 1], 'gb_scarf_tail2');

  // ---- back quiver with fletched arrows ----
  limb(Leather, [-0.070, 0.135, 0.41], [-0.165, 0.165, 0.70], 0.046, 0.056, 8, 'gb_quiver');
  limb(Sack, [-0.152, 0.162, 0.672], [-0.172, 0.168, 0.722], 0.060, 0.057, 8, 'gb_quiver_rim');
  const qTop = new Vector([-0.168, 0.166, 0.712]);
  const qDir = new Vector([-0.095, 0.03, 0.29]).normalized();
  for (let i = 0; i < 3; i++) {
    const off = new Vector([(i - 1) * 0.032, (i % 2) * 0.028 - 0.014, 0]);
    const s = qTop.sub(qDir.mul(0.05)).add(off);
    const e = qTop.add(qDir.mul(0.13)).add(off);
    const e2 = qTop.add(qDir.mul(0.075)).add(off);
    limb(Wood, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.007, 0.007, 4, 'gb_qarrow');
    limb(Ivory, [e2.x, e2.y, e2.z], [e.x, e.y, e.z], 0.010, 0.022, 4, 'gb_qfletch');
  }

  // ---- goblin head: long nose, huge ears, fangs, grin, sack cap + patch ----
  limb(Green, [0, -0.005, 0.69], [0, -0.02, 0.76], 0.048, 0.044, 8, 'gb_neck');
  icoAt(Green, [0.116, 0.108, 0.108], [0, -0.035, 0.815], null, 2, 'gb_head', true);
  limb(Green, [0, -0.132, 0.822], [0, -0.205, 0.792], 0.034, 0.008, 5, 'gb_nose');
  for (const sx of [-1, 1]) {
    limb(Green, [sx * 0.095, -0.015, 0.835], [sx * 0.262, 0.012, 0.888], 0.044, 0.004, 5, 'gb_ear');
    limb(Scarf, [sx * 0.155, -0.014, 0.848], [sx * 0.225, 0.000, 0.874], 0.016, 0.004, 4, 'gb_ear_inner');
  }
  for (const sx of [-1, 1]) {
    icoAt(Ivory, [0.031, 0.016, 0.024], [sx * 0.046, -0.133, 0.848], null, 1, 'gb_eye');
    icoAt(Dark, [0.014, 0.009, 0.016], [sx * 0.046, -0.147, 0.847], null, 1, 'gb_pupil');
    boxAt(Dark, [0.052, 0.018, 0.015], [sx * 0.048, -0.136, 0.886], [0, -sx * 0.22, 0], 0, 'gb_brow');
  }
  boxAt(Dark, [0.092, 0.020, 0.030], [0, -0.134, 0.768], null, 0.005, 'gb_mouth');
  for (const sx of [-1, 1]) {
    limb(Ivory, [sx * 0.036, -0.140, 0.760], [sx * 0.040, -0.154, 0.806], 0.012, 0.003, 4, 'gb_fang');
    boxAt(Ivory, [0.014, 0.012, 0.014], [sx * 0.008, -0.146, 0.782], null, 0, 'gb_tooth');
  }
  icoAt(Sack, [0.122, 0.115, 0.086], [0, 0.002, 0.885], null, 2, 'gb_cap');
  ringLoft(Sack, [
    { z: 0.858, rx: 0.124, ry: 0.116, cy: -0.006 },
    { z: 0.882, rx: 0.126, ry: 0.118, cy: -0.004 },
  ], 10, false, 'gb_cap_brim');
  boxAt(Scarf, [0.052, 0.018, 0.046], [0.040, -0.088, 0.928], [0.45, 0, 0.25], 0, 'gb_cap_patch');

  // ---- left arm (+X) holds crude shortbow ----
  limb(Green, [0.155, 0.0, 0.645], [0.205, -0.06, 0.585], 0.044, 0.036, 8, 'gb_uarm_l');
  limb(Green, [0.205, -0.06, 0.585], [0.152, -0.20, 0.602], 0.036, 0.032, 8, 'gb_farm_l');
  limb(Sack, [0.176, -0.146, 0.594], [0.158, -0.182, 0.599], 0.038, 0.036, 7, 'gb_wrist_wrap_l');
  icoAt(Green, [0.043, 0.043, 0.043], [0.142, -0.226, 0.608], null, 1, 'gb_hand_l');
  tubePolyline(Wood, [
    [0.040, -0.252, 0.275],
    [0.088, -0.252, 0.335],
    [0.125, -0.252, 0.445],
    [0.140, -0.252, 0.600],
    [0.128, -0.252, 0.750],
    [0.090, -0.252, 0.855],
    [0.042, -0.252, 0.925],
  ], [0.013, 0.019, 0.023, 0.025, 0.023, 0.019, 0.013], 5, [0, 1, 0], 'gb_bow');
  limb(Dark, [0.140, -0.252, 0.555], [0.140, -0.252, 0.655], 0.030, 0.030, 6, 'gb_bow_grip');
  limb(Sack, [0.040, -0.252, 0.268], [0.041, -0.252, 0.300], 0.020, 0.018, 6, 'gb_bow_tip_b');
  limb(Sack, [0.042, -0.252, 0.900], [0.043, -0.252, 0.932], 0.020, 0.018, 6, 'gb_bow_tip_t');
  limb(Dark, [0.040, -0.252, 0.275], [0.042, -0.252, 0.925], 0.0045, 0.0045, 4, 'gb_bowstring');
  // nocked arrow pointing forward (-Y)
  limb(Wood, [0.042, -0.258, 0.600], [0.042, -0.382, 0.600], 0.0075, 0.0075, 5, 'gb_arrow_shaft');
  limb(Ivory, [0.042, -0.372, 0.600], [0.042, -0.402, 0.600], 0.020, 0.003, 4, 'gb_arrowhead');
  boxAt(Scarf, [0.006, 0.050, 0.036], [0.042, -0.300, 0.600], null, 0, 'gb_fletch_v');
  boxAt(Scarf, [0.036, 0.050, 0.006], [0.042, -0.300, 0.600], null, 0, 'gb_fletch_h');

  // ---- right arm (-X) draws the string at the nock ----
  limb(Green, [-0.155, 0.0, 0.645], [-0.212, -0.085, 0.570], 0.044, 0.036, 8, 'gb_uarm_r');
  limb(Green, [-0.212, -0.085, 0.570], [0.020, -0.238, 0.598], 0.036, 0.031, 8, 'gb_farm_r');
  limb(Sack, [-0.075, -0.197, 0.594], [-0.030, -0.224, 0.597], 0.036, 0.034, 7, 'gb_wrist_wrap_r');
  icoAt(Green, [0.042, 0.042, 0.042], [0.030, -0.240, 0.600], null, 1, 'gb_hand_r');
}

// ---------------------------------------------------------------------------
// 5. Grommash the Confused — hulking orc warlord: massive horned iron
//    pauldron, topknot, red eyes, tusks, bone fang necklace, leather/fur
//    collar, desert wraps, tattered red cape, two-handed oversized notched
//    cleaver held diagonally across the front.
// ---------------------------------------------------------------------------

function buildOrcWarlord() {
  const OrcGreen = makeMat('OrcWarlordGreen', '#6f9a3f', 0.62, 0.0);
  const Iron = makeMat('OrcWarlordIron', '#7f8b9c', 0.34, 0.80);
  const DarkHorn = makeMat('OrcWarlordDarkHorn', '#33291f', 0.66, 0.0);
  const Leather = makeMat('OrcWarlordLeather', '#6b4426', 0.80, 0.0);
  const Bone = makeMat('OrcWarlordBone', '#e9dfc0', 0.52, 0.0);
  const RedCape = makeMat('OrcWarlordRedCape', '#9c2f26', 0.78, 0.0);
  const Wrap = makeMat('OrcWarlordDesertWrap', '#d9c7a3', 0.88, 0.0);

  // ---- thick legs, iron greaves & toe caps ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.158, 0.245, 0.112], [sx * 0.132, -0.028, 0.056], [0, 0, sx * 0.10], 0.026, 'ow_boot');
    boxAt(Iron, [0.132, 0.090, 0.068], [sx * 0.132, -0.128, 0.050], [0, 0, sx * 0.10], 0.016, 'ow_toecap');
    limb(Iron, [sx * 0.128, -0.008, 0.30], [sx * 0.132, -0.025, 0.105], 0.090, 0.074, 8, 'ow_greave');
    icoAt(Iron, [0.085, 0.082, 0.072], [sx * 0.128, -0.045, 0.30], null, 1, 'ow_knee');
    limb(Leather, [sx * 0.105, 0.012, 0.49], [sx * 0.128, -0.004, 0.295], 0.105, 0.082, 8, 'ow_thigh');
  }

  // ---- leather kilt, red loincloth with desert-wrap hem, belt, wrap sash ----
  ringLoft(Leather, [
    { z: 0.385, rx: 0.268, ry: 0.202 },
    { z: 0.46, rx: 0.238, ry: 0.178 },
    { z: 0.54, rx: 0.208, ry: 0.156 },
    { z: 0.575, rx: 0.195, ry: 0.147 },
  ], 10, false, 'ow_kilt');
  boxAt(RedCape, [0.165, 0.034, 0.30], [0, -0.19, 0.355], [-0.09, 0, 0], 0.012, 'ow_loincloth');
  boxAt(Wrap, [0.172, 0.036, 0.030], [0, -0.212, 0.218], [-0.09, 0, 0], 0.008, 'ow_loin_hem');
  ringLoft(DarkHorn, [
    { z: 0.525, rx: 0.212, ry: 0.160 },
    { z: 0.568, rx: 0.218, ry: 0.164 },
  ], 10, false, 'ow_belt');
  boxAt(Bone, [0.072, 0.030, 0.070], [0, -0.162, 0.545], [0, Math.PI / 4, 0], 0.008, 'ow_buckle');
  boxAt(Wrap, [0.072, 0.030, 0.25], [0.168, -0.165, 0.390], [-0.05, 0, 0.14], 0.010, 'ow_wrap_sash');
  boxAt(Wrap, [0.050, 0.028, 0.18], [0.218, -0.105, 0.435], [-0.03, 0, 0.22], 0.008, 'ow_wrap_sash2');

  // ---- huge green torso, belly wrap, crossed harness straps ----
  ringLoft(OrcGreen, [
    { z: 0.545, rx: 0.185, ry: 0.138 },
    { z: 0.62, rx: 0.228, ry: 0.162 },
    { z: 0.735, rx: 0.256, ry: 0.182 },
    { z: 0.835, rx: 0.245, ry: 0.176 },
    { z: 0.878, rx: 0.160, ry: 0.126 },
    { z: 0.895, rx: 0.100, ry: 0.086 },
  ], 10, false, 'ow_torso');
  ringLoft(Wrap, [
    { z: 0.585, rx: 0.235, ry: 0.168 },
    { z: 0.645, rx: 0.262, ry: 0.188 },
    { z: 0.67, rx: 0.252, ry: 0.180 },
  ], 10, false, 'ow_belly_wrap');
  beam(DarkHorn, [-0.175, -0.190, 0.845], [0.150, -0.180, 0.675], 0.060, 0.026, 0.006, 'ow_strap_l');
  beam(DarkHorn, [0.175, -0.190, 0.845], [-0.150, -0.180, 0.675], 0.060, 0.026, 0.006, 'ow_strap_r');

  // ---- brown fur collar ----
  ringLoft(Leather, [
    { z: 0.800, rx: 0.238, ry: 0.174 },
    { z: 0.845, rx: 0.272, ry: 0.196 },
    { z: 0.888, rx: 0.175, ry: 0.135 },
    { z: 0.905, rx: 0.108, ry: 0.092 },
  ], 10, false, 'ow_fur_collar');

  // ---- bone fang necklace over the chest ----
  beam(DarkHorn, [-0.135, -0.188, 0.805], [0, -0.198, 0.778], 0.014, 0.012, 0, 'ow_cord_l');
  beam(DarkHorn, [0.135, -0.188, 0.805], [0, -0.198, 0.778], 0.014, 0.012, 0, 'ow_cord_r');
  for (let i = -2; i <= 2; i++) {
    const tx = i * 0.052;
    const ty = -0.198 + Math.abs(i) * 0.008;
    limb(Bone, [tx, ty, 0.788 - Math.abs(i) * 0.012], [tx * 1.04, ty - 0.016, 0.742 - Math.abs(i) * 0.012], 0.017, 0.003, 4, 'ow_fang');
  }

  // ---- huge horned iron pauldron on weapon arm (-X), smaller iron pauldron (+X) ----
  icoAt(Iron, [0.132, 0.142, 0.098], [-0.270, 0.0, 0.865], null, 2, 'ow_pauldron_r_top');
  boxAt(Iron, [0.180, 0.235, 0.085], [-0.295, 0.0, 0.805], [0, -0.42, 0], 0.020, 'ow_pauldron_r_lame');
  boxAt(DarkHorn, [0.180, 0.240, 0.028], [-0.315, 0.0, 0.765], [0, -0.42, 0], 0.008, 'ow_pauldron_r_trim');
  limb(DarkHorn, [-0.30, -0.03, 0.93], [-0.355, -0.035, 1.015], 0.040, 0.028, 6, 'ow_horn_r_a');
  limb(DarkHorn, [-0.355, -0.035, 1.015], [-0.378, -0.040, 1.062], 0.028, 0.004, 6, 'ow_horn_r_b');
  limb(Bone, [-0.325, -0.095, 0.90], [-0.362, -0.125, 0.995], 0.030, 0.004, 5, 'ow_spike_r_front');
  icoAt(Bone, [0.028, 0.028, 0.028], [-0.312, -0.105, 0.855], null, 1, 'ow_rivet_r');
  icoAt(Leather, [0.108, 0.122, 0.086], [0.272, 0.0, 0.862], null, 1, 'ow_pauldron_l_pad');
  boxAt(Iron, [0.160, 0.200, 0.074], [0.295, 0.0, 0.855], [0, 0.42, 0], 0.018, 'ow_pauldron_l_plate');
  limb(Iron, [0.305, 0.0, 0.885], [0.370, 0.0, 0.965], 0.032, 0.004, 5, 'ow_spike_l');
  limb(Bone, [0.282, -0.080, 0.87], [0.322, -0.105, 0.945], 0.024, 0.004, 5, 'ow_spike_l_front');

  // ---- tattered red cape ----
  ribbon(RedCape, [
    [0.0, 0.14, 0.85],
    [0.015, 0.205, 0.725],
    [0.032, 0.268, 0.56],
    [0.050, 0.312, 0.385],
    [0.062, 0.335, 0.225],
  ], [0.19, 0.222, 0.25, 0.268, 0.255], 0.015, [1, 0, 0], 'ow_cape');
  for (const tx of [-0.130, 0.035, 0.200]) {
    limb(RedCape, [tx, 0.336, 0.235], [tx + 0.010, 0.342, 0.115], 0.050, 0.006, 4, 'ow_cape_tatter');
  }

  // ---- orc head: brow, red eyes, big nose, jaw, tusks, ears, topknot ----
  limb(OrcGreen, [0, -0.005, 0.865], [0, -0.025, 0.915], 0.068, 0.062, 8, 'ow_neck');
  icoAt(OrcGreen, [0.112, 0.102, 0.100], [0, -0.040, 0.945], null, 2, 'ow_head', true);
  boxAt(OrcGreen, [0.102, 0.075, 0.055], [0, -0.112, 0.898], [-0.05, 0, 0], 0.020, 'ow_jaw');
  for (const sx of [-1, 1]) {
    icoAt(RedCape, [0.021, 0.012, 0.014], [sx * 0.043, -0.138, 0.955], null, 1, 'ow_eye');
    boxAt(DarkHorn, [0.056, 0.022, 0.021], [sx * 0.044, -0.140, 0.977], [0, -sx * 0.26, 0], 0, 'ow_brow');
    limb(Bone, [sx * 0.048, -0.148, 0.900], [sx * 0.066, -0.166, 0.966], 0.020, 0.004, 5, 'ow_tusk');
    limb(OrcGreen, [sx * 0.104, 0.0, 0.952], [sx * 0.158, 0.008, 0.978], 0.028, 0.004, 5, 'ow_ear');
  }
  icoAt(OrcGreen, [0.034, 0.036, 0.032], [0, -0.144, 0.938], null, 1, 'ow_nose');
  boxAt(DarkHorn, [0.080, 0.018, 0.015], [0, -0.146, 0.912], null, 0, 'ow_mouth');
  limb(DarkHorn, [0, 0.012, 1.022], [0, 0.030, 1.042], 0.032, 0.020, 6, 'ow_topknot_tie');
  icoAt(DarkHorn, [0.036, 0.040, 0.026], [0, 0.045, 1.044], null, 1, 'ow_topknot');

  // ---- oversized notched cleaver held diagonally across the front ----
  const H = [0.085, -0.19, 0.82];
  const u = [0.45, 0, 0.893];
  const p = [0.893, 0, -0.45];
  const haftBot = [H[0] - u[0] * 0.72, H[1], H[2] - u[2] * 0.72];
  const haftTop = [H[0] + u[0] * 0.11, H[1], H[2] + u[2] * 0.11];
  limb(DarkHorn, haftBot, haftTop, 0.030, 0.030, 6, 'ow_haft');
  limb(Bone, haftBot, [haftBot[0] + u[0] * 0.045, haftBot[1], haftBot[2] + u[2] * 0.045], 0.036, 0.032, 6, 'ow_haft_cap');
  for (const t of [-0.64, -0.50, -0.24, 0.05]) {
    const a = [H[0] + u[0] * t, H[1], H[2] + u[2] * t];
    const b = [H[0] + u[0] * (t + 0.07), H[1], H[2] + u[2] * (t + 0.07)];
    limb(Wrap, a, b, 0.036, 0.036, 6, 'ow_haft_wrap');
  }
  limb(Iron, [H[0] - u[0] * 0.13, H[1], H[2] - u[2] * 0.13], [H[0] + u[0] * 0.09, H[1], H[2] + u[2] * 0.09], 0.052, 0.046, 6, 'ow_axe_socket');
  icoAt(Bone, [0.026, 0.020, 0.026], [H[0], H[1] - 0.052, H[2]], null, 1, 'ow_socket_rivet');
  const BM = Matrix([
    [p[0], 0, u[0], H[0]],
    [0, 1, 0, H[1]],
    [p[2], 0, u[2], H[2]],
    [0, 0, 0, 1],
  ]);
  const bladePts = [
    [0.015, -0.19], [0.115, -0.235], [0.21, -0.245], [0.272, -0.20],
    [0.242, -0.10], [0.278, -0.052], [0.278, 0.062], [0.255, 0.148],
    [0.172, 0.168], [0.06, 0.152], [0.015, 0.12],
  ];
  extrudePoly(Iron, bladePts, 0.052, BM, 0.012, 'ow_cleaver_blade');

  // ---- two-handed grip: right hand low, left hand high ----
  const gripR = [H[0] - u[0] * 0.39, -0.205, H[2] - u[2] * 0.39];
  const elR = [-0.325, -0.100, 0.650];
  limb(OrcGreen, [-0.25, 0.0, 0.82], elR, 0.098, 0.084, 8, 'ow_uarm_r');
  icoAt(OrcGreen, [0.088, 0.088, 0.086], [-0.292, -0.055, 0.735], null, 1, 'ow_bicep_r');
  limb(OrcGreen, elR, gripR, 0.080, 0.062, 8, 'ow_farm_r');
  icoAt(Iron, [0.062, 0.062, 0.060], elR, null, 1, 'ow_elbow_r');
  {
    const t1 = 0.30, t2 = 0.80;
    const a = [elR[0] + (gripR[0] - elR[0]) * t1, elR[1] + (gripR[1] - elR[1]) * t1, elR[2] + (gripR[2] - elR[2]) * t1];
    const b = [elR[0] + (gripR[0] - elR[0]) * t2, elR[1] + (gripR[1] - elR[1]) * t2, elR[2] + (gripR[2] - elR[2]) * t2];
    limb(Wrap, a, b, 0.080, 0.070, 7, 'ow_wrap_r');
  }
  icoAt(OrcGreen, [0.060, 0.062, 0.062], [gripR[0], gripR[1] - 0.008, gripR[2]], null, 1, 'ow_hand_r');

  const gripL = [H[0] - u[0] * 0.085, -0.205, H[2] - u[2] * 0.085];
  const elL = [0.325, -0.135, 0.685];
  limb(OrcGreen, [0.25, 0.0, 0.82], elL, 0.098, 0.084, 8, 'ow_uarm_l');
  icoAt(OrcGreen, [0.088, 0.088, 0.086], [0.292, -0.060, 0.750], null, 1, 'ow_bicep_l');
  limb(OrcGreen, elL, gripL, 0.080, 0.062, 8, 'ow_farm_l');
  icoAt(Iron, [0.062, 0.062, 0.060], elL, null, 1, 'ow_elbow_l');
  {
    const t1 = 0.30, t2 = 0.80;
    const a = [elL[0] + (gripL[0] - elL[0]) * t1, elL[1] + (gripL[1] - elL[1]) * t1, elL[2] + (gripL[2] - elL[2]) * t1];
    const b = [elL[0] + (gripL[0] - elL[0]) * t2, elL[1] + (gripL[1] - elL[1]) * t2, elL[2] + (gripL[2] - elL[2]) * t2];
    limb(Wrap, a, b, 0.080, 0.070, 7, 'ow_wrap_l');
  }
  icoAt(OrcGreen, [0.060, 0.062, 0.062], [gripL[0], gripL[1] - 0.008, gripL[2]], null, 1, 'ow_hand_l');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

let qaCam = null;
let qaGround = null;

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 24;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 3;
  scene.render.resolution_x = 512;
  scene.render.resolution_y = 512;
  scene.render.resolution_percentage = 100;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGB';
  scene.render.film_transparent = false;
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.018, 0.026, 0.042, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  qaGround = C.active_object;
  qaGround.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  qaGround.data.materials.append(gm);
  heroMats = [];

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.52], 190, [1.0, 0.86, 0.70], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.52], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.58], 160, [0.72, 0.84, 1.0], 1.6);

  const camData = D.cameras.new('QaCam');
  camData.lens = 55;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  qaCam = D.objects.new('QaCam', camData);
  scene.collection.objects.link(qaCam);
  scene.camera = qaCam;
  qaCam.location = [1.45, -2.0, 1.28];
  qaCam.rotation_euler = Vector([0, 0, 0.52]).sub(Vector(qaCam.location)).to_track_quat('-Z', 'Y').to_euler();
}

const SPECS = {
  eira: { height: [0.92, 1.08] },
  ice_king: { height: [1.12, 1.22] },
  frost_caster: { height: [0.92, 1.08] },
  goblin_raider: { height: [0.92, 1.08] },
  orc_warlord: { height: [0.92, 1.08] },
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
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) throw new Error(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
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
    height: +(mx[2] - mn[2]).toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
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
    { label: 'Hero 3/4', location: [1.38 * s, -1.98 * s, tz + 0.68 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.45 * s, tz + 0.24 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.30 * s, 2.25 * s, tz + 0.60 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0.82 * s, -1.42 * s, tz + 1.72 * s], target: [0, 0, tz * 0.92], lens: 55 },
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

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'eira', name: 'mini_eira', fn: buildEira },
  { key: 'ice_king', name: 'mini_ice_king', fn: buildIceKing },
  { key: 'frost_caster', name: 'mini_frost_caster', fn: buildFrostCaster },
  { key: 'goblin_raider', name: 'mini_goblin_raider', fn: buildGoblinRaider },
  { key: 'orc_warlord', name: 'mini_orc_warlord', fn: buildOrcWarlord },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  const sheet = await renderSheet(b.key, stats.bounds.max[2]);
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

return {
  minis: results,
  scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`),
};
