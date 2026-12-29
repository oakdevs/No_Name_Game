// Baku Psychoscript: builds 5 UNIQUE named-character tabletop miniatures for
// the base roster (single joined multi-material GLB each, <=2800 tris,
// <=7 Principled BSDF materials), validates budgets/bounds, then renders a
// 4-angle Cycles QA contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-mini-chars-base \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/build_chars_base.js
//
// Outputs:
//   assets/models/units/mini_rowan.glb       (heroic vanguard swordsman)
//   assets/models/units/mini_lyra.glb        (teal ranger archer, auburn braid)
//   assets/models/units/mini_maren.glb       (violet arcane mage, staff + tome)
//   assets/models/units/mini_brigand_1.glb   (River Raider orc axeman, teal bandana)
//   assets/models/units/mini_cavalier_1.glb  (mounted Outrider, grey horse, red cloak)
//   /tmp/baku_qa/sheet_mini_<key>.png        (4-angle Cycles QA sheets)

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
let miniMats = [];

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
  for (let i = 0; i < miniMats.length; i++) {
    try { D.materials.remove(miniMats[i]); } catch (e) {}
  }
  miniMats = [];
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
  miniMats.push(m);
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers (baked world-space geometry, identity object transforms)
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

// Box with local-coordinate deform (e.g. taper) before placing/beveling.
function shapeAt(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

const dTaperBottom = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };
const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };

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

// rings: [{z, rx, ry, cx?, cy?}] ascending; closed solid with caps.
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

function ringLoft(mat, rings, sides, smooth, name) {
  return ringLoftWithM(mat, rings, sides, smooth, name, null, true);
}

// Profile [[z, r], ...] revolved around local Z, optionally placed via M.
function latheWithM(mat, profile, sides, M, smooth, name) {
  const rings = profile.map((p) => ({ z: p[0], rx: Math.max(p[1], 1e-4), ry: Math.max(p[1], 1e-4) }));
  return ringLoftWithM(mat, rings, sides, smooth, name, M, true);
}

// Extrude 2D polygon in local XZ plane along local Y (front face at -Y).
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

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...], widthDirs [x,y,z].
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
// 1. mini_rowan — heroic Vanguard swordsman (cobalt/gold, auburn hair +
//    circlet, ponytail, sweeping blue cape, ornate sun-kite shield)
// ===========================================================================

function buildRowan() {
  const Steel = makeMat('RowanSteel', '#bcc8d8', 0.28, 0.86);
  const Gold = makeMat('RowanGold', '#e6b342', 0.28, 0.80);
  const Blue = makeMat('RowanBlue', '#2a5fc8', 0.68, 0.0);
  const Leather = makeMat('RowanLeather', '#5e3f29', 0.82, 0.0);
  const Skin = makeMat('RowanSkin', '#ecb890', 0.62, 0.0);
  const Hair = makeMat('RowanAuburn', '#a44a1e', 0.68, 0.0);

  // ---- legs / boots / greaves ----
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.135, 0.21, 0.10], [sx * 0.108, -0.040, 0.05], [0, 0, sx * 0.10], 0.022, 'rv_boot');
    boxAt(Gold, [0.14, 0.05, 0.03], [sx * 0.108, -0.095, 0.088], [0, 0, sx * 0.10], 0, 'rv_boot_band');
    boxAt(Steel, [0.104, 0.078, 0.058], [sx * 0.108, -0.120, 0.054], [0, 0, sx * 0.10], 0.015, 'rv_toecap');
    limb(Steel, [sx * 0.105, -0.010, 0.265], [sx * 0.106, -0.030, 0.085], 0.068, 0.055, 8, 'rv_greave');
    icoAt(Steel, [0.066, 0.062, 0.054], [sx * 0.105, -0.040, 0.266], null, 1, 'rv_knee');
    icoAt(Gold, [0.028, 0.024, 0.028], [sx * 0.105, -0.098, 0.266], null, 1, 'rv_knee_stud');
    limb(Blue, [sx * 0.090, 0.018, 0.445], [sx * 0.105, -0.004, 0.255], 0.084, 0.064, 8, 'rv_thigh');
  }

  // ---- tunic skirt / tabard / belt ----
  boxAt(Blue, [0.265, 0.195, 0.145], [0, 0.005, 0.465], null, 0.028, 'rv_pelvis');
  ringLoft(Blue, [
    { z: 0.295, rx: 0.182, ry: 0.138, cy: 0.008 },
    { z: 0.390, rx: 0.166, ry: 0.128, cy: 0.006 },
    { z: 0.490, rx: 0.148, ry: 0.118, cy: 0.004 },
  ], 8, false, 'rv_skirt');
  // steel fauld side plates
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.05, 0.16, 0.13], [sx * 0.158, 0.0, 0.425], [0, 0, sx * 0.12], 0.014, 'rv_fauld');
  }
  boxAt(Blue, [0.15, 0.028, 0.26], [0, -0.146, 0.312], [0.05, 0, 0], 0.012, 'rv_tabard');
  boxAt(Gold, [0.155, 0.024, 0.034], [0, -0.160, 0.196], [0.05, 0, 0], 0.008, 'rv_tabard_trim');
  boxAt(Gold, [0.060, 0.020, 0.060], [0, -0.160, 0.318], [0.05, Math.PI / 4, 0], 0.006, 'rv_tabard_emblem');
  ringLoft(Leather, [
    { z: 0.450, rx: 0.170, ry: 0.130 },
    { z: 0.486, rx: 0.175, ry: 0.134 },
  ], 8, false, 'rv_belt');
  boxAt(Gold, [0.062, 0.028, 0.066], [0, -0.138, 0.468], null, 0.008, 'rv_buckle');
  icoAt(Gold, [0.024, 0.016, 0.024], [0, -0.154, 0.468], null, 1, 'rv_buckle_gem');

  // ---- breastplate ----
  ringLoft(Steel, [
    { z: 0.472, rx: 0.164, ry: 0.124 },
    { z: 0.552, rx: 0.190, ry: 0.140 },
    { z: 0.655, rx: 0.207, ry: 0.147 },
    { z: 0.738, rx: 0.184, ry: 0.126 },
    { z: 0.768, rx: 0.112, ry: 0.092 },
  ], 8, false, 'rv_breastplate');
  ringLoft(Gold, [
    { z: 0.466, rx: 0.174, ry: 0.132 },
    { z: 0.494, rx: 0.178, ry: 0.135 },
  ], 8, false, 'rv_waist_gold');
  // gold sun-crest emblem on chest
  icoAt(Gold, [0.046, 0.022, 0.046], [0, -0.146, 0.640], null, 1, 'rv_chest_sun');
  boxAt(Gold, [0.018, 0.018, 0.13], [0, -0.148, 0.640], [0, 0, 0], 0, 'rv_chest_ray_v');
  boxAt(Gold, [0.13, 0.018, 0.018], [0, -0.148, 0.640], null, 0, 'rv_chest_ray_h');
  ringLoft(Blue, [
    { z: 0.758, rx: 0.092, ry: 0.084 },
    { z: 0.795, rx: 0.074, ry: 0.070 },
  ], 8, false, 'rv_collar');
  ringLoft(Gold, [
    { z: 0.758, rx: 0.100, ry: 0.092 },
    { z: 0.774, rx: 0.096, ry: 0.088 },
  ], 8, false, 'rv_collar_trim');

  // ---- ornate layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.118, 0.122, 0.094], [sx * 0.240, 0.0, 0.742], null, 2, 'rv_pauldron_top');
    boxAt(Steel, [0.165, 0.20, 0.09], [sx * 0.272, 0.0, 0.680], [0, sx * 0.42, 0], 0.022, 'rv_pauldron_low');
    boxAt(Gold, [0.175, 0.21, 0.028], [sx * 0.288, 0.0, 0.632], [0, sx * 0.42, 0], 0.010, 'rv_pauldron_trim');
    icoAt(Gold, [0.036, 0.04, 0.038], [sx * 0.240, 0.0, 0.812], null, 1, 'rv_pauldron_stud');
  }

  // ---- sweeping royal-blue cape with gold hem ----
  ribbon(Blue, [
    [0.0, 0.105, 0.752],
    [0.015, 0.185, 0.630],
    [0.045, 0.262, 0.470],
    [0.080, 0.316, 0.300],
    [0.105, 0.336, 0.150],
  ], [0.185, 0.215, 0.240, 0.258, 0.250], 0.015, [1, 0, 0], 'rv_cape');
  ribbon(Gold, [
    [0.112, 0.339, 0.162],
    [0.122, 0.342, 0.122],
  ], [0.247, 0.242], 0.018, [1, 0, 0], 'rv_cape_hem');
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.040, 0.030, 0.040], [sx * 0.122, -0.112, 0.742], null, 1, 'rv_cape_clasp');
    icoAt(Gold, [0.020, 0.016, 0.020], [sx * 0.122, -0.130, 0.742], null, 1, 'rv_clasp_gem');
  }

  // ---- right arm (-X) + longsword in diagonal guard ----
  const handR = [-0.275, -0.130, 0.540];
  limb(Blue, [-0.215, 0.0, 0.688], [-0.258, -0.022, 0.574], 0.064, 0.054, 8, 'rv_uarm_r');
  icoAt(Gold, [0.060, 0.060, 0.054], [-0.262, -0.026, 0.564], null, 1, 'rv_elbow_r');
  limb(Steel, [-0.258, -0.026, 0.564], handR, 0.058, 0.050, 8, 'rv_farm_r');
  icoAt(Skin, [0.047, 0.050, 0.050], handR, null, 1, 'rv_hand_r');

  const bladeDir = new Vector([-0.16, -0.22, 0.955]).normalized();
  const guardPos = new Vector(handR).add(bladeDir.mul(0.064));
  const SM = frameMatrix([guardPos.x, guardPos.y, guardPos.z], [bladeDir.x, bladeDir.y, bladeDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.012, hw: 0.042, ht: 0.015 },
    { z: 0.075, hw: 0.048, ht: 0.014 },
    { z: 0.230, hw: 0.042, ht: 0.011 },
    { z: 0.315, hw: 0.032, ht: 0.009 },
    { z: 0.360, hw: 0.004, ht: 0.003 },
  ], SM, 'rv_blade');
  boxWithM(Gold, [0.180, 0.050, 0.040], SM, 0.010, 'rv_guard');
  for (const qx of [-0.086, 0.086]) {
    icoWithM(Gold, [0.023, 0.026, 0.028], SM.matmul(Matrix.Translation(Vector([qx, 0, 0]))), 1, 'rv_quillon');
  }
  boxWithM(Leather, [0.040, 0.040, 0.10], SM.matmul(Matrix.Translation(Vector([0, 0, -0.052]))), 0.010, 'rv_grip');
  icoWithM(Gold, [0.034, 0.032, 0.034], SM.matmul(Matrix.Translation(Vector([0, 0, -0.110]))), 1, 'rv_pommel');

  // ---- left arm (+X) + ornate sun-kite shield ----
  limb(Blue, [0.215, 0.0, 0.688], [0.278, -0.010, 0.572], 0.064, 0.054, 8, 'rv_uarm_l');
  icoAt(Gold, [0.060, 0.060, 0.054], [0.282, -0.012, 0.560], null, 1, 'rv_elbow_l');
  limb(Steel, [0.278, -0.012, 0.560], [0.246, -0.108, 0.572], 0.058, 0.050, 8, 'rv_farm_l');
  icoAt(Skin, [0.045, 0.048, 0.048], [0.244, -0.122, 0.572], null, 1, 'rv_hand_l');

  const shieldM = TRS([0.238, -0.188, 0.562], [0.02, 0, 0.22], null);
  const outerPts = [
    [0, -0.240], [0.128, -0.075], [0.158, 0.150], [0.102, 0.210], [-0.102, 0.210], [-0.158, 0.150], [-0.128, -0.075],
  ];
  extrudePoly(Gold, outerPts, 0.048, shieldM, 0.010, 'rv_shield_rim');
  const innerPts = outerPts.map((p) => [p[0] * 0.80, (p[1] - 0.012) * 0.80 + 0.004]);
  extrudePoly(Blue, innerPts, 0.020,
    shieldM.matmul(Matrix.Translation(Vector([0, -0.030, 0]))), 0.006, 'rv_shield_face');
  // gold sun-cross bands + center boss
  boxWithM(Gold, [0.040, 0.022, 0.290], shieldM.matmul(Matrix.Translation(Vector([0, -0.046, 0.010]))), 0.006, 'rv_shield_band_v');
  boxWithM(Gold, [0.205, 0.022, 0.040], shieldM.matmul(Matrix.Translation(Vector([0, -0.046, 0.070]))), 0.006, 'rv_shield_band_h');
  icoWithM(Gold, [0.052, 0.028, 0.052],
    shieldM.matmul(Matrix.Translation(Vector([0, -0.060, 0.070]))), 1, 'rv_shield_sun');

  // ---- head: warm face, auburn swept hair, ponytail, gold circlet ----
  limb(Skin, [0, -0.005, 0.752], [0, -0.008, 0.812], 0.055, 0.052, 8, 'rv_neck');
  icoAt(Skin, [0.113, 0.108, 0.118], [0, -0.008, 0.875], null, 2, 'rv_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Blue, [0.018, 0.010, 0.024], [sx * 0.042, -0.110, 0.888], null, 1, 'rv_eye');
    boxAt(Hair, [0.052, 0.014, 0.016], [sx * 0.043, -0.116, 0.922], [0, -sx * 0.22, 0], 0, 'rv_brow');
    // sideburn locks
    limb(Hair, [sx * 0.100, -0.028, 0.915], [sx * 0.112, -0.052, 0.805], 0.036, 0.016, 5, 'rv_sidelock');
    icoAt(Skin, [0.022, 0.018, 0.030], [sx * 0.108, -0.012, 0.876], null, 1, 'rv_ear');
  }
  // hair cap + swept fringe (auburn, wind-swept)
  icoAt(Hair, [0.126, 0.122, 0.108], [0, 0.022, 0.930], null, 2, 'rv_hair_cap');
  limb(Hair, [0.038, -0.052, 0.982], [-0.082, -0.110, 0.930], 0.050, 0.010, 5, 'rv_fringe_a');
  limb(Hair, [-0.036, -0.060, 0.984], [-0.108, -0.082, 0.940], 0.042, 0.008, 5, 'rv_fringe_b');
  limb(Hair, [0.075, -0.038, 0.966], [0.104, -0.088, 0.905], 0.040, 0.012, 5, 'rv_fringe_c');
  // ponytail sweeping behind (+X side)
  tubePolyline(Hair, [
    [0.030, 0.118, 0.940],
    [0.072, 0.168, 0.910],
    [0.108, 0.210, 0.836],
    [0.128, 0.232, 0.752],
    [0.130, 0.228, 0.700],
  ], [0.046, 0.058, 0.050, 0.034, 0.012], 6, [0, 1, 0], 'rv_ponytail');
  // gold ponytail tie
  limb(Gold, [0.044, 0.146, 0.930], [0.056, 0.156, 0.918], 0.052, 0.052, 6, 'rv_pony_tie');
  // thin gold circlet around brow
  ringLoftWithM(Gold, [
    { z: 0.892, rx: 0.124, ry: 0.122 },
    { z: 0.910, rx: 0.123, ry: 0.121 },
  ], 12, false, 'rv_circlet', Matrix.Translation(Vector([0, 0.010, 0])));
  icoAt(Gold, [0.022, 0.014, 0.026], [0, -0.116, 0.902], null, 1, 'rv_circlet_gem');
}

// ===========================================================================
// 2. mini_lyra — teal/green ranger archer, auburn braid, recurve bow + quiver
// ===========================================================================

function buildLyra() {
  const Teal = makeMat('LyraTeal', '#1c8a78', 0.72, 0.0);
  const Green = makeMat('LyraGreen', '#2f6b3d', 0.76, 0.0);
  const Leather = makeMat('LyraLeather', '#80512d', 0.80, 0.0);
  const Dark = makeMat('LyraDark', '#3a2516', 0.84, 0.0);
  const Gold = makeMat('LyraGold', '#e0b04a', 0.30, 0.75);
  const Skin = makeMat('LyraSkin', '#f1bf98', 0.62, 0.0);
  const Hair = makeMat('LyraAuburn', '#b8481c', 0.66, 0.0);

  // ---- tall laced boots ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.132, 0.215, 0.030], [sx * 0.098, -0.038, 0.015], [0, 0, sx * 0.08], 0.008, 'ly_sole');
    boxAt(Leather, [0.118, 0.190, 0.082], [sx * 0.098, -0.036, 0.062], [0, 0, sx * 0.08], 0.022, 'ly_boot');
    limb(Leather, [sx * 0.098, -0.004, 0.105], [sx * 0.100, -0.002, 0.340], 0.056, 0.074, 8, 'ly_bootshaft');
    ringLoft(Dark, [
      { z: 0.318, rx: 0.082, ry: 0.082, cx: sx * 0.100, cy: -0.002 },
      { z: 0.354, rx: 0.086, ry: 0.086, cx: sx * 0.100, cy: -0.002 },
    ], 8, false, 'ly_bootcuff');
    boxAt(Gold, [0.046, 0.022, 0.034], [sx * 0.100, -0.086, 0.338], null, 0.006, 'ly_bootbuckle');
    limb(Green, [sx * 0.086, 0.012, 0.452], [sx * 0.100, 0.0, 0.330], 0.080, 0.064, 8, 'ly_thigh');
    icoAt(Leather, [0.064, 0.060, 0.054], [sx * 0.100, -0.042, 0.318], null, 1, 'ly_knee');
  }

  // ---- hips / green tunic skirt / leather cuirass ----
  boxAt(Dark, [0.250, 0.182, 0.13], [0, 0.005, 0.462], null, 0.026, 'ly_pelvis');
  ringLoft(Green, [
    { z: 0.325, rx: 0.190, ry: 0.142, cy: 0.010 },
    { z: 0.400, rx: 0.166, ry: 0.126, cy: 0.006 },
    { z: 0.475, rx: 0.148, ry: 0.114, cy: 0.004 },
  ], 8, false, 'ly_tunic_skirt');
  // asymmetric teal hip drape (left side +X)
  boxAt(Teal, [0.10, 0.035, 0.24], [0.125, -0.112, 0.325], [0.05, 0, 0.16], 0.012, 'ly_hip_drape');
  boxAt(Gold, [0.104, 0.026, 0.028], [0.140, -0.128, 0.212], [0.05, 0, 0.16], 0, 'ly_drape_trim');
  ringLoft(Leather, [
    { z: 0.492, rx: 0.148, ry: 0.110 },
    { z: 0.560, rx: 0.160, ry: 0.117 },
    { z: 0.660, rx: 0.176, ry: 0.124 },
    { z: 0.738, rx: 0.155, ry: 0.110 },
    { z: 0.762, rx: 0.086, ry: 0.076 },
  ], 10, false, 'ly_cuirass');
  // green side lacing panel + gold studs on front
  boxAt(Green, [0.070, 0.022, 0.20], [0, -0.124, 0.622], [0.06, 0, 0], 0.008, 'ly_chest_panel');
  for (const sz of [0.555, 0.620, 0.685]) {
    icoAt(Gold, [0.017, 0.014, 0.017], [0, -0.140 + (sz < 0.6 ? 0.004 : 0), sz], null, 1, 'ly_stud');
  }
  ringLoft(Dark, [
    { z: 0.478, rx: 0.154, ry: 0.116 },
    { z: 0.514, rx: 0.160, ry: 0.120 },
  ], 10, false, 'ly_belt');
  boxAt(Gold, [0.058, 0.024, 0.060], [0, -0.126, 0.496], null, 0.008, 'ly_buckle');
  // diagonal quiver strap
  beam(Dark, [0.112, -0.118, 0.725], [-0.140, -0.092, 0.502], 0.038, 0.024, 0.006, 'ly_strap');
  // small leather pouch on right hip
  boxAt(Leather, [0.085, 0.065, 0.095], [-0.158, -0.045, 0.425], [0, 0, -0.20], 0.018, 'ly_pouch');

  // ---- teal shoulder mantle + long cloak ----
  ringLoft(Teal, [
    { z: 0.642, rx: 0.224, ry: 0.164 },
    { z: 0.682, rx: 0.214, ry: 0.152 },
    { z: 0.714, rx: 0.125, ry: 0.102 },
    { z: 0.736, rx: 0.082, ry: 0.076 },
  ], 10, false, 'ly_mantle');
  ribbon(Teal, [
    [0.0, 0.098, 0.738],
    [0.020, 0.165, 0.602],
    [0.050, 0.215, 0.442],
    [0.082, 0.246, 0.286],
    [0.102, 0.256, 0.155],
  ], [0.168, 0.192, 0.208, 0.214, 0.204], 0.014, [1, 0, 0], 'ly_cloak');
  // gold cloak clasp + chain across chest
  for (const sx of [-1, 1]) {
    icoAt(Gold, [0.034, 0.028, 0.034], [sx * 0.108, -0.114, 0.706], null, 1, 'ly_clasp');
  }
  beam(Gold, [-0.098, -0.122, 0.700], [0.098, -0.122, 0.700], 0.018, 0.014, 0, 'ly_clasp_chain');

  // ---- arms ----
  // left arm (+X) extends to hold recurve bow at left side
  limb(Teal, [0.192, 0.0, 0.698], [0.292, -0.050, 0.612], 0.062, 0.050, 8, 'ly_uarm_l');
  limb(Leather, [0.292, -0.050, 0.612], [0.326, -0.150, 0.606], 0.054, 0.046, 8, 'ly_farm_l');
  icoAt(Gold, [0.050, 0.050, 0.048], [0.294, -0.054, 0.606], null, 1, 'ly_elbow_l');
  icoAt(Skin, [0.044, 0.048, 0.046], [0.334, -0.170, 0.602], null, 1, 'ly_hand_l');

  // right arm (-X): bent, hand holding a spare arrow at her hip
  limb(Teal, [-0.192, 0.0, 0.698], [-0.272, -0.028, 0.600], 0.062, 0.050, 8, 'ly_uarm_r');
  limb(Leather, [-0.272, -0.028, 0.600], [-0.262, -0.120, 0.545], 0.054, 0.046, 8, 'ly_farm_r');
  icoAt(Gold, [0.050, 0.050, 0.048], [-0.274, -0.032, 0.594], null, 1, 'ly_elbow_r');
  icoAt(Skin, [0.044, 0.046, 0.046], [-0.260, -0.138, 0.535], null, 1, 'ly_hand_r');
  // spare arrow in right hand pointing down-forward (bold, readable)
  const aTop = [-0.232, -0.094, 0.650];
  const aLow = [-0.320, -0.200, 0.318];
  limb(Gold, aTop, aLow, 0.013, 0.012, 5, 'ly_spare_shaft');
  limb(Gold, aLow, [-0.336, -0.220, 0.246], 0.034, 0.002, 4, 'ly_spare_head');
  const sDir = new Vector(aLow).sub(new Vector(aTop)).normalized();
  const fM = frameMatrix([-0.262, -0.130, 0.556], [sDir.x, sDir.y, sDir.z], [1, 0, 0]);
  boxWithM(Teal, [0.014, 0.082, 0.105], fM, 0, 'ly_spare_fletch_v');
  boxWithM(Teal, [0.082, 0.014, 0.105], fM, 0, 'ly_spare_fletch_h');

  // ---- tall recurve bow in XZ plane (belly bulges +X), gold tips + teal grip ----
  const bowPts = [
    [0.138, -0.168, 0.972],
    [0.188, -0.172, 0.952],
    [0.252, -0.178, 0.862],
    [0.310, -0.184, 0.730],
    [0.338, -0.186, 0.612],
    [0.310, -0.184, 0.494],
    [0.252, -0.178, 0.382],
    [0.188, -0.172, 0.292],
    [0.138, -0.168, 0.272],
  ];
  tubePolyline(Gold, bowPts, [0.014, 0.022, 0.028, 0.026, 0.032, 0.026, 0.028, 0.022, 0.014], 5, [0, 1, 0], 'ly_bow');
  // teal-wrapped grip + gold collar wraps
  limb(Teal, [0.336, -0.186, 0.560], [0.340, -0.186, 0.664], 0.036, 0.036, 8, 'ly_bow_grip');
  // bowstring
  limb(Dark, [0.138, -0.168, 0.972], [0.138, -0.168, 0.272], 0.005, 0.005, 4, 'ly_bowstring');
  // small teal tassel/feather charm at upper limb
  icoAt(Teal, [0.030, 0.030, 0.036], [0.238, -0.196, 0.842], null, 1, 'ly_bow_charm');
  limb(Teal, [0.238, -0.196, 0.826], [0.232, -0.200, 0.752], 0.024, 0.004, 5, 'ly_bow_tassel');

  // ---- back quiver (over cloak) with 4 teal-fletched arrows ----
  const qBot = [0.095, 0.190, 0.500];
  const qTop = [-0.125, 0.238, 0.815];
  limb(Dark, qBot, qTop, 0.050, 0.060, 8, 'ly_quiver');
  const qDir = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const qTopV = new Vector(qTop);
  const rimA = qTopV.sub(qDir.mul(0.020));
  const rimB = qTopV.add(qDir.mul(0.014));
  limb(Gold, [rimA.x, rimA.y, rimA.z], [rimB.x, rimB.y, rimB.z], 0.066, 0.066, 8, 'ly_quiver_rim');
  limb(Leather, [qBot[0], qBot[1], qBot[2]], [qBot[0] + qDir.x * 0.07, qBot[1] + qDir.y * 0.07, qBot[2] + qDir.z * 0.07], 0.058, 0.054, 8, 'ly_quiver_base');
  const arrowOffs = [[0.030, -0.022], [-0.032, -0.006], [0.000, 0.030], [0.004, -0.004]];
  for (let i = 0; i < arrowOffs.length; i++) {
    const off = new Vector([arrowOffs[i][0], arrowOffs[i][1], 0]);
    const s = qTopV.sub(qDir.mul(0.035)).add(off);
    const e = qTopV.add(qDir.mul(0.180)).add(off);
    const e2 = qTopV.add(qDir.mul(0.100)).add(off);
    limb(Gold, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.009, 0.009, 4, 'ly_q_arrow');
    limb(Teal, [e2.x, e2.y, e2.z], [e.x, e.y, e.z], 0.013, 0.032, 4, 'ly_q_fletch');
  }

  // ---- head: warm face, auburn hair, long braid over left shoulder ----
  limb(Skin, [0, 0.0, 0.752], [0, -0.015, 0.818], 0.052, 0.048, 8, 'ly_neck');
  icoAt(Skin, [0.104, 0.100, 0.112], [0, -0.035, 0.866], null, 2, 'ly_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.010, 0.022], [sx * 0.038, -0.126, 0.876], null, 1, 'ly_eye');
    boxAt(Hair, [0.046, 0.012, 0.014], [sx * 0.039, -0.131, 0.906], [0, -sx * 0.18, 0], 0, 'ly_brow');
    // cheek-framing side locks
    limb(Hair, [sx * 0.090, -0.052, 0.905], [sx * 0.104, -0.076, 0.812], 0.032, 0.012, 5, 'ly_sidelock');
  }
  icoAt(Skin, [0.015, 0.018, 0.018], [0, -0.134, 0.858], null, 1, 'ly_nose');
  // hair cap + center-parted swept bangs
  icoAt(Hair, [0.118, 0.118, 0.110], [0, 0.014, 0.912], null, 2, 'ly_hair_cap');
  icoAt(Hair, [0.096, 0.070, 0.108], [0, 0.080, 0.862], null, 1, 'ly_hair_back');
  limb(Hair, [0.0, -0.062, 0.972], [-0.086, -0.110, 0.916], 0.042, 0.010, 5, 'ly_bang_l');
  limb(Hair, [0.0, -0.062, 0.972], [0.086, -0.110, 0.916], 0.042, 0.010, 5, 'ly_bang_r');
  limb(Hair, [0.010, -0.070, 0.958], [0.020, -0.122, 0.922], 0.030, 0.008, 5, 'ly_bang_c');
  // gold hair ring + long braid draping over left shoulder (+X)
  tubePolyline(Hair, [
    [0.076, -0.040, 0.892],
    [0.104, -0.088, 0.822],
    [0.120, -0.130, 0.726],
    [0.108, -0.152, 0.630],
    [0.092, -0.160, 0.540],
    [0.082, -0.162, 0.486],
  ], [0.026, 0.034, 0.032, 0.028, 0.020, 0.009], 6, [0, 1, 0], 'ly_braid');
  // braid band + tuft tie (gold + teal)
  limb(Gold, [0.099, -0.157, 0.566], [0.096, -0.159, 0.550], 0.032, 0.032, 6, 'ly_braid_band');
  limb(Teal, [0.086, -0.161, 0.508], [0.084, -0.162, 0.492], 0.026, 0.024, 6, 'ly_braid_tie');
  // small teal hood cowl folded behind neck
  icoAt(Teal, [0.105, 0.070, 0.070], [0, 0.082, 0.800], null, 1, 'ly_hood_roll');
}

// ===========================================================================
// 3. mini_maren — violet/indigo arcane mage, wide wizard hat, glowing crystal
//    staff + open tome with cyan arcane motes
// ===========================================================================

function buildMaren() {
  const Violet = makeMat('MarenViolet', '#5f3bb2', 0.72, 0.0);
  const Indigo = makeMat('MarenIndigo', '#2b2a78', 0.76, 0.0);
  const Silver = makeMat('MarenSilver', '#d4dcec', 0.32, 0.55);
  const Dark = makeMat('MarenDark', '#2d2238', 0.82, 0.0);
  const Skin = makeMat('MarenSkin', '#f2c4a2', 0.62, 0.0);
  const Hair = makeMat('MarenHair', '#8248d6', 0.66, 0.0);
  const Glow = makeMat('MarenGlow', '#4fd2ff', 0.35, 0.0, '#2fb8ff', 2.0);

  // ---- boots ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.125, 0.195, 0.090], [sx * 0.100, -0.068, 0.045], [0, 0, sx * 0.10], 0.022, 'mr_boot');
    boxAt(Silver, [0.070, 0.032, 0.030], [sx * 0.100, -0.150, 0.058], null, 0.008, 'mr_toe_trim');
    icoAt(Silver, [0.026, 0.020, 0.026], [sx * 0.100, -0.142, 0.088], null, 1, 'mr_boot_gem');
  }

  // ---- long violet robe with silver hem + indigo front panel ----
  ringLoft(Violet, [
    { z: 0.062, rx: 0.212, ry: 0.162 },
    { z: 0.200, rx: 0.198, ry: 0.150 },
    { z: 0.360, rx: 0.176, ry: 0.136 },
    { z: 0.500, rx: 0.156, ry: 0.120 },
    { z: 0.620, rx: 0.144, ry: 0.110 },
    { z: 0.690, rx: 0.120, ry: 0.096 },
  ], 10, false, 'mr_robe');
  ringLoft(Silver, [
    { z: 0.050, rx: 0.214, ry: 0.164 },
    { z: 0.080, rx: 0.218, ry: 0.167 },
    { z: 0.104, rx: 0.212, ry: 0.162 },
  ], 10, false, 'mr_hem');
  // indigo front placket with glowing rune diamonds
  beam(Indigo, [0, -0.160, 0.112], [0, -0.124, 0.496], 0.086, 0.024, 0.006, 'mr_placket');
  for (const rz of [0.175, 0.290, 0.405]) {
    const py = -0.160 + (rz - 0.112) * (0.036 / 0.384) - 0.014;
    boxAt(Glow, [0.038, 0.016, 0.038], [0, py, rz], [0, Math.PI / 4, 0], 0, 'mr_rune');
  }
  for (const sx of [-1, 1]) {
    boxAt(Silver, [0.030, 0.016, 0.044], [sx * 0.095, -0.148, 0.150], [0, Math.PI / 4, 0], 0.004, 'mr_hem_star');
    boxAt(Silver, [0.026, 0.016, 0.038], [sx * 0.156, -0.090, 0.150], [0, Math.PI / 4, sx * 0.55], 0.004, 'mr_hem_star_s');
  }

  // ---- indigo shoulder mantle + flowing back half-cape ----
  ringLoft(Indigo, [
    { z: 0.628, rx: 0.196, ry: 0.150 },
    { z: 0.682, rx: 0.208, ry: 0.158 },
    { z: 0.728, rx: 0.132, ry: 0.108 },
    { z: 0.762, rx: 0.086, ry: 0.080 },
  ], 10, false, 'mr_mantle');
  ribbon(Indigo, [
    [0.0, 0.100, 0.708],
    [0.015, 0.165, 0.560],
    [0.040, 0.208, 0.385],
    [0.065, 0.226, 0.215],
  ], [0.172, 0.196, 0.208, 0.186], 0.013, [1, 0, 0], 'mr_backcape');
  // silver shoulder clasps + chain
  for (const sx of [-1, 1]) {
    icoAt(Silver, [0.030, 0.026, 0.030], [sx * 0.122, -0.114, 0.712], null, 1, 'mr_clasp');
  }
  // silver rope belt with glowing gem
  ringLoft(Silver, [
    { z: 0.508, rx: 0.160, ry: 0.124 },
    { z: 0.534, rx: 0.164, ry: 0.127 },
  ], 10, false, 'mr_belt');
  icoAt(Glow, [0.028, 0.018, 0.032], [0, -0.132, 0.521], null, 1, 'mr_belt_gem');
  boxAt(Indigo, [0.050, 0.016, 0.18], [0.0, -0.140, 0.420], [0.05, 0, 0], 0.004, 'mr_sash_drop');

  // ---- arms: left (+X) holds open glowing tome; right (-X) holds crystal staff ----
  limb(Violet, [0.155, 0.0, 0.660], [0.215, -0.055, 0.572], 0.068, 0.060, 8, 'mr_uarm_l');
  limb(Violet, [0.215, -0.055, 0.572], [0.162, -0.190, 0.598], 0.060, 0.092, 8, 'mr_farm_l');
  icoAt(Skin, [0.042, 0.046, 0.042], [0.142, -0.212, 0.592], null, 1, 'mr_hand_l');

  limb(Violet, [-0.155, 0.0, 0.660], [-0.238, -0.040, 0.588], 0.068, 0.060, 8, 'mr_uarm_r');
  limb(Violet, [-0.238, -0.040, 0.588], [-0.268, -0.128, 0.668], 0.060, 0.086, 8, 'mr_farm_r');
  icoAt(Skin, [0.042, 0.046, 0.044], [-0.270, -0.148, 0.688], null, 1, 'mr_hand_r');

  // ---- open tome (dark covers, silver-pale pages, glowing glyphs) ----
  const BM = TRS([0.090, -0.258, 0.628], [0.98, 0, 0.10], null);
  const lm = (loc, rot) => BM.matmul(TRS(loc, rot || null, null));
  boxWithM(Dark, [0.120, 0.160, 0.020], lm([-0.062, 0, 0.006], [0, 0.20, 0]), 0.005, 'mr_cover_l');
  boxWithM(Dark, [0.120, 0.160, 0.020], lm([0.062, 0, 0.006], [0, -0.20, 0]), 0.005, 'mr_cover_r');
  boxWithM(Silver, [0.106, 0.146, 0.026], lm([-0.057, 0, 0.026], [0, 0.20, 0]), 0.004, 'mr_pages_l');
  boxWithM(Silver, [0.106, 0.146, 0.026], lm([0.057, 0, 0.026], [0, -0.20, 0]), 0.004, 'mr_pages_r');
  boxWithM(Silver, [0.026, 0.164, 0.038], lm([0, 0, 0.010]), 0.005, 'mr_spine');
  boxWithM(Glow, [0.030, 0.050, 0.008], lm([-0.054, 0.006, 0.044], [0, 0.20, 0]), 0, 'mr_glyph_l');
  boxWithM(Glow, [0.030, 0.050, 0.008], lm([0.054, 0.006, 0.044], [0, -0.20, 0]), 0, 'mr_glyph_r');
  // glowing arcane sigil floating above the pages
  icoAt(Glow, [0.040, 0.036, 0.050], [0.090, -0.268, 0.742], null, 2, 'mr_sigil_core', true);
  for (const [dx, dz, r] of [[0.062, 0.020, 0.016], [-0.055, 0.048, 0.014], [0.036, 0.088, 0.012], [-0.030, -0.012, 0.010], [0.075, 0.070, 0.010]]) {
    icoAt(Glow, [r, r, r * 1.15], [0.090 + dx, -0.268, 0.742 + dz], null, 1, 'mr_mote');
  }

  // ---- tall silver-banded crystal staff (right hand) ----
  const staffBot = [-0.300, -0.172, 0.030];
  const staffTop = [-0.286, -0.176, 0.910];
  limb(Dark, staffBot, staffTop, 0.026, 0.021, 6, 'mr_staff');
  for (const t of [0.06, 0.46, 0.80]) {
    const p = new Vector(staffBot).add(new Vector(staffTop).sub(new Vector(staffBot)).mul(t));
    const q1 = p.add(new Vector([0.004, 0, 0.014]));
    const q2 = p.add(new Vector([0.004, 0, -0.014]));
    limb(Silver, [q1.x, q1.y, q1.z], [q2.x, q2.y, q2.z], 0.034, 0.034, 6, 'mr_staff_band');
  }
  // silver crescent cradle + glowing crystal orb
  const orbC = [-0.282, -0.178, 0.965];
  icoAt(Glow, [0.055, 0.055, 0.062], orbC, null, 2, 'mr_orb', true);
  icoAt(Silver, [0.070, 0.060, 0.030], [orbC[0], orbC[1], orbC[2] - 0.070], null, 1, 'mr_orb_cradle');
  // crescent prongs hugging orb
  tubePolyline(Silver, [
    [-0.294, -0.178, 0.905],
    [-0.338, -0.178, 0.938],
    [-0.352, -0.178, 0.988],
    [-0.336, -0.178, 1.032],
  ], [0.022, 0.020, 0.015, 0.004], 5, [0, 1, 0], 'mr_prong_l');
  tubePolyline(Silver, [
    [-0.270, -0.178, 0.905],
    [-0.226, -0.178, 0.938],
    [-0.212, -0.178, 0.988],
    [-0.228, -0.178, 1.032],
  ], [0.022, 0.020, 0.015, 0.004], 5, [0, 1, 0], 'mr_prong_r');
  // orbiting glow motes near orb
  icoAt(Glow, [0.014, 0.014, 0.014], [-0.350, -0.182, 0.955], null, 1, 'mr_orb_mote1');
  icoAt(Glow, [0.011, 0.011, 0.011], [-0.216, -0.172, 0.995], null, 1, 'mr_orb_mote2');

  // ---- head: warm face, long violet hair, silver circlet, big crooked hat ----
  limb(Skin, [0, 0.0, 0.700], [0, -0.006, 0.760], 0.050, 0.046, 8, 'mr_neck');
  icoAt(Skin, [0.105, 0.102, 0.112], [0, -0.012, 0.856], null, 2, 'mr_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Indigo, [0.017, 0.010, 0.023], [sx * 0.040, -0.104, 0.860], null, 1, 'mr_eye');
    boxAt(Hair, [0.046, 0.012, 0.014], [sx * 0.041, -0.109, 0.890], [0, -sx * 0.16, 0], 0, 'mr_brow');
  }
  icoAt(Skin, [0.014, 0.017, 0.017], [0, -0.110, 0.845], null, 1, 'mr_nose');
  // violet hair cap + parted bangs + long side locks
  icoAt(Hair, [0.120, 0.120, 0.112], [0, 0.018, 0.905], null, 2, 'mr_hair_cap');
  limb(Hair, [0.0, -0.052, 0.960], [-0.080, -0.104, 0.902], 0.040, 0.010, 5, 'mr_bang_l');
  limb(Hair, [0.0, -0.052, 0.960], [0.080, -0.104, 0.902], 0.040, 0.010, 5, 'mr_bang_r');
  for (const sx of [-1, 1]) {
    tubePolyline(Hair, [
      [sx * 0.086, -0.040, 0.900],
      [sx * 0.118, -0.058, 0.810],
      [sx * 0.128, -0.062, 0.700],
      [sx * 0.122, -0.066, 0.600],
      [sx * 0.108, -0.076, 0.545],
    ], [0.034, 0.040, 0.040, 0.032, 0.012], 6, [0, 1, 0], 'mr_hair_lock');
  }
  // long back hair mass
  ribbon(Hair, [
    [0.0, 0.095, 0.905],
    [0.0, 0.122, 0.790],
    [0.0, 0.130, 0.660],
    [0.0, 0.126, 0.560],
  ], [0.100, 0.116, 0.112, 0.080], 0.026, [1, 0, 0], 'mr_hair_back');
  // silver circlet with glowing brow gem
  ringLoftWithM(Silver, [
    { z: 0.884, rx: 0.122, ry: 0.120 },
    { z: 0.902, rx: 0.121, ry: 0.119 },
  ], 12, false, 'mr_circlet', Matrix.Translation(Vector([0, 0.008, 0])));
  icoAt(Glow, [0.022, 0.014, 0.028], [0, -0.113, 0.893], null, 1, 'mr_circlet_gem');

  // wide-brimmed crooked violet witch hat with silver band + gem
  // (tilted back so the brim frames her face instead of shadowing it)
  const H = TRS([0, 0.014, 0.892], [-0.13, 0.08, 0], null);
  latheWithM(Violet, [
    [-0.024, 0.134], [-0.014, 0.238], [0.010, 0.246], [0.034, 0.136],
  ], 12, H.matmul(TRS([0, 0, 0], null, [1, 0.94, 1])), false, 'mr_hat_brim');
  ringLoftWithM(Violet, [
    { z: 0.020, rx: 0.146, ry: 0.146, cx: 0.0, cy: 0.0 },
    { z: 0.062, rx: 0.110, ry: 0.110, cx: 0.004, cy: 0.0 },
    { z: 0.098, rx: 0.078, ry: 0.078, cx: 0.018, cy: 0.004 },
    { z: 0.130, rx: 0.050, ry: 0.050, cx: 0.046, cy: 0.010 },
    { z: 0.152, rx: 0.028, ry: 0.028, cx: 0.078, cy: 0.016 },
    { z: 0.158, rx: 0.004, ry: 0.004, cx: 0.108, cy: 0.020 },
  ], 10, false, 'mr_hat_crown', H, true);
  latheWithM(Silver, [
    [0.020, 0.152], [0.046, 0.130], [0.070, 0.108],
  ], 10, H, false, 'mr_hat_band');
  icoWithM(Glow, [0.030, 0.020, 0.036], H.matmul(TRS([0, -0.132, 0.046], null, null)), 1, 'mr_hat_gem');
  // small silver star ornaments on the brim sides
  for (const sx of [-1, 1]) {
    icoWithM(Silver, [0.022, 0.018, 0.022], H.matmul(TRS([sx * 0.188, -0.070, 0.020], null, null)), 1, 'mr_brim_star');
  }
}

// ===========================================================================
// 4. mini_brigand_1 — "River Raider": green-skinned orc axeman, teal bandana
//    with trailing tails, topknot, fur mantle, spiked pauldron, big bearded axe
// ===========================================================================

function buildBrigand1() {
  const Skin = makeMat('RaiderGreen', '#6aa04a', 0.66, 0.0);
  const Fur = makeMat('RaiderFur', '#5a4430', 0.92, 0.0);
  const Leather = makeMat('RaiderLeather', '#8a5a30', 0.80, 0.0);
  const Dark = makeMat('RaiderDark', '#33241a', 0.86, 0.0);
  const Steel = makeMat('RaiderSteel', '#a3adb8', 0.32, 0.86);
  const Teal = makeMat('RaiderTeal', '#1f9a96', 0.66, 0.0);
  const Ivory = makeMat('RaiderIvory', '#efe6cc', 0.55, 0.0);

  // ---- heavy boots / legs ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.170, 0.255, 0.125], [sx * 0.132, -0.032, 0.0625], [0, 0, sx * 0.08], 0.028, 'rr_boot');
    boxAt(Leather, [0.182, 0.192, 0.078], [sx * 0.132, -0.006, 0.155], null, 0.020, 'rr_boot_cuff');
    boxAt(Steel, [0.180, 0.040, 0.034], [sx * 0.132, -0.030, 0.115], null, 0.008, 'rr_boot_band');
    limb(Leather, [sx * 0.128, 0.006, 0.445], [sx * 0.132, -0.006, 0.185], 0.098, 0.080, 8, 'rr_leg');
    boxAt(Dark, [0.140, 0.150, 0.048], [sx * 0.132, -0.022, 0.262], null, 0.010, 'rr_knee_wrap');
    // teal leg wrap on left (+X) shin
    if (sx === 1) {
      boxAt(Teal, [0.155, 0.045, 0.11], [0.132, -0.106, 0.34], [0.05, 0, 0], 0.010, 'rr_shin_wrap');
    }
  }

  // ---- hips / kilt / belt / teal sash ----
  ringLoft(Leather, [
    { z: 0.335, rx: 0.205, ry: 0.148, cy: 0.008 },
    { z: 0.410, rx: 0.180, ry: 0.132, cy: 0.004 },
    { z: 0.468, rx: 0.166, ry: 0.122 },
  ], 8, false, 'rr_kilt');
  ringLoft(Dark, [
    { z: 0.446, rx: 0.178, ry: 0.132 },
    { z: 0.490, rx: 0.184, ry: 0.136 },
  ], 10, false, 'rr_belt');
  boxAt(Steel, [0.085, 0.036, 0.078], [0, -0.138, 0.468], null, 0.012, 'rr_buckle');
  icoAt(Steel, [0.024, 0.018, 0.024], [0, -0.158, 0.468], null, 1, 'rr_buckle_boss');
  // teal sash: waist band + knot + two hanging tails on left hip (+X)
  ringLoft(Teal, [
    { z: 0.418, rx: 0.186, ry: 0.140 },
    { z: 0.446, rx: 0.190, ry: 0.143 },
  ], 10, false, 'rr_sash_band');
  icoAt(Teal, [0.052, 0.048, 0.050], [0.112, -0.136, 0.424], null, 1, 'rr_sash_knot');
  boxAt(Teal, [0.070, 0.040, 0.200], [0.105, -0.156, 0.322], [0.08, 0, 0.12], 0.012, 'rr_sash_tail1');
  boxAt(Teal, [0.058, 0.036, 0.160], [0.178, -0.120, 0.342], [0.04, 0, -0.14], 0.010, 'rr_sash_tail2');
  // leather pouch right hip
  boxAt(Dark, [0.095, 0.075, 0.105], [-0.165, -0.075, 0.40], [0, 0, -0.25], 0.020, 'rr_pouch');

  // ---- broad bare green torso ----
  ringLoft(Skin, [
    { z: 0.470, rx: 0.168, ry: 0.126 },
    { z: 0.560, rx: 0.210, ry: 0.150 },
    { z: 0.665, rx: 0.238, ry: 0.162 },
    { z: 0.740, rx: 0.205, ry: 0.142 },
    { z: 0.772, rx: 0.112, ry: 0.100 },
  ], 10, true, 'rr_torso');
  // pectoral bulges
  icoAt(Skin, [0.092, 0.050, 0.072], [-0.088, -0.144, 0.672], null, 1, 'rr_pec_l');
  icoAt(Skin, [0.092, 0.050, 0.072], [0.088, -0.144, 0.672], null, 1, 'rr_pec_r');
  // chest harness strap + steel ring
  beam(Dark, [0.172, -0.142, 0.740], [-0.150, -0.124, 0.505], 0.070, 0.030, 0.008, 'rr_harness');
  icoAt(Steel, [0.040, 0.022, 0.040], [0.030, -0.166, 0.652], null, 1, 'rr_harness_ring');

  // ---- shaggy fur mantle around shoulders ----
  icoAt(Fur, [0.295, 0.125, 0.100], [0, 0.090, 0.800], null, 1, 'rr_fur_back');
  icoAt(Fur, [0.162, 0.172, 0.118], [0.228, 0.012, 0.798], null, 1, 'rr_fur_l');
  icoAt(Fur, [0.162, 0.172, 0.118], [-0.228, 0.012, 0.798], null, 1, 'rr_fur_r');
  icoAt(Fur, [0.130, 0.088, 0.088], [0.142, -0.108, 0.778], null, 1, 'rr_fur_fl');
  icoAt(Fur, [0.130, 0.088, 0.088], [-0.142, -0.108, 0.778], null, 1, 'rr_fur_fr');
  icoAt(Fur, [0.150, 0.110, 0.090], [0.115, 0.150, 0.770], null, 1, 'rr_fur_bl');
  icoAt(Fur, [0.150, 0.110, 0.090], [-0.115, 0.150, 0.770], null, 1, 'rr_fur_br');
  icoAt(Fur, [0.115, 0.090, 0.080], [0.0, 0.130, 0.735], null, 1, 'rr_fur_low');

  // ---- big spiked pauldron on left shoulder (+X) ----
  boxAt(Leather, [0.220, 0.262, 0.118], [0.280, 0.012, 0.835], [0, 0.28, 0], 0.036, 'rr_pauldron');
  boxAt(Dark, [0.184, 0.232, 0.086], [0.308, 0.012, 0.752], [0, 0.46, 0], 0.026, 'rr_pauldron_lame');
  for (const dy of [-0.085, 0.008, 0.100]) {
    limb(Steel, [0.284, dy, 0.886], [0.330, dy, 0.974], 0.030, 0.004, 4, 'rr_spike');
    icoAt(Steel, [0.024, 0.024, 0.024], [0.330, dy, 0.800], null, 1, 'rr_rivet');
  }

  // ---- right arm (-X) gripping the axe haft; left arm (+X) fist on hip ----
  // axe haft geometry (slightly leaning outward)
  const haftBot = [-0.196, -0.206, 0.250];
  const haftTop = [-0.245, -0.196, 0.940];
  const hAxis = new Vector(haftTop).sub(new Vector(haftBot));
  const hLen = hAxis.length;
  const hDir = hAxis.div(hLen);

  limb(Leather, haftBot, haftTop, 0.028, 0.026, 6, 'rr_haft');
  // teal grip wraps + dark butt cap
  const onHaft = (t) => {
    const p = new Vector(haftBot).add(hDir.mul(hLen * t));
    return [p.x, p.y, p.z];
  };
  limb(Teal, onHaft(0.515), onHaft(0.60), 0.034, 0.034, 6, 'rr_haft_wrap_a');
  limb(Teal, onHaft(0.30), onHaft(0.35), 0.034, 0.033, 6, 'rr_haft_wrap_b');
  limb(Dark, onHaft(0.0), onHaft(0.045), 0.034, 0.034, 6, 'rr_haft_cap');

  const gripR = onHaft(0.555);
  const shR = [-0.252, 0.002, 0.730];
  const elR = [-0.330, -0.075, 0.630];
  limb(Skin, shR, elR, 0.082, 0.064, 8, 'rr_uarm_r');
  icoAt(Skin, [0.076, 0.074, 0.074], [0.5 * (shR[0] + elR[0]), 0.5 * (shR[1] + elR[1]) - 0.020, 0.678], null, 1, 'rr_bicep_r');
  limb(Skin, elR, gripR, 0.068, 0.056, 8, 'rr_farm_r');
  const br1 = [0.55 * elR[0] + 0.45 * gripR[0], 0.55 * elR[1] + 0.45 * gripR[1], 0.55 * elR[2] + 0.45 * gripR[2]];
  limb(Dark, br1, gripR, 0.072, 0.064, 8, 'rr_bracer_r');
  icoAt(Skin, [0.064, 0.068, 0.066], gripR, null, 1, 'rr_hand_r');

  const shL = [0.268, 0.002, 0.730];
  const elL = [0.345, -0.035, 0.612];
  const handL = [0.262, -0.122, 0.500];
  limb(Skin, shL, elL, 0.082, 0.064, 8, 'rr_uarm_l');
  icoAt(Skin, [0.078, 0.076, 0.076], [0.310, -0.030, 0.672], null, 1, 'rr_bicep_l');
  limb(Skin, elL, handL, 0.068, 0.058, 8, 'rr_farm_l');
  const bl1 = [0.58 * elL[0] + 0.42 * handL[0], 0.58 * elL[1] + 0.42 * handL[1], 0.58 * elL[2] + 0.42 * handL[2]];
  limb(Dark, bl1, handL, 0.074, 0.064, 8, 'rr_bracer_l');
  limb(Teal, [0.44 * elL[0] + 0.56 * handL[0], 0.44 * elL[1] + 0.56 * handL[1], 0.44 * elL[2] + 0.56 * handL[2]], handL, 0.076, 0.068, 8, 'rr_wrist_wrap');
  icoAt(Skin, [0.066, 0.068, 0.066], handL, null, 1, 'rr_hand_l');

  // ---- oversized bearded river axe head (sweeping -X, top near z=1.0) ----
  const socketC = [haftTop[0] + 0.006, haftTop[1], 0.868];
  shapeAt(Steel, [0.115, 0.092, 0.165], socketC, [0, -0.07, 0], null, 0.022, 'rr_socket');
  // top spike
  limb(Steel, [haftTop[0] - 0.008, haftTop[1], 0.936], [haftTop[0] - 0.016, haftTop[1], 1.026], 0.034, 0.004, 4, 'rr_axe_top_spike');
  // bearded crescent blade in XZ plane, slightly angled with haft
  const axeM = TRS([0.012, -0.196, 0.0], [0, -0.07, 0], null);
  const bladePts = [
    [-0.205, 0.792], [-0.272, 0.742], [-0.326, 0.690], [-0.334, 0.772],
    [-0.337, 0.866], [-0.322, 0.960], [-0.268, 1.000], [-0.207, 0.936],
  ];
  extrudePoly(Steel, bladePts, 0.046, axeM, 0.010, 'rr_axe_blade');
  // teal-painted band on blade cheek near the cutting edge
  extrudePoly(Teal, [
    [-0.286, 0.812], [-0.320, 0.790], [-0.326, 0.900], [-0.290, 0.918],
  ], 0.056, axeM, 0.006, 'rr_blade_paint');
  // back poll counterweight
  shapeAt(Dark, [0.085, 0.085, 0.085], [-0.168, -0.196, 0.868], [0, -0.07, 0], null, 0.018, 'rr_axe_poll');
  const pollTip = [-0.124, -0.196, 0.892];
  limb(Steel, [-0.152, -0.196, 0.872], pollTip, 0.030, 0.006, 4, 'rr_axe_poll_spike');

  // ---- head: green orc face, tusks, pointed ears, teal bandana + topknot ----
  limb(Skin, [0, 0.0, 0.752], [0, -0.010, 0.820], 0.068, 0.064, 8, 'rr_neck');
  icoAt(Skin, [0.120, 0.114, 0.122], [0, -0.018, 0.906], null, 2, 'rr_head', true);
  // heavy jaw / underbite
  shapeAt(Skin, [0.118, 0.070, 0.055], [0, -0.098, 0.862], null, null, 0.020, 'rr_jaw');
  // tusks (ivory) pointing up from lower jaw
  for (const sx of [-1, 1]) {
    limb(Ivory, [sx * 0.048, -0.130, 0.862], [sx * 0.055, -0.136, 0.922], 0.021, 0.003, 5, 'rr_tusk');
    // pointed ears
    limb(Skin, [sx * 0.108, -0.010, 0.908], [sx * 0.172, 0.006, 0.948], 0.038, 0.004, 4, 'rr_ear');
    // eyes + heavy brows (kept clear of the bandana line)
    icoAt(Dark, [0.022, 0.012, 0.022], [sx * 0.046, -0.120, 0.926], null, 1, 'rr_eye');
    boxAt(Dark, [0.062, 0.020, 0.016], [sx * 0.048, -0.122, 0.950], [0, -sx * 0.22, 0], 0, 'rr_brow');
  }
  icoAt(Skin, [0.020, 0.024, 0.022], [0, -0.134, 0.906], null, 1, 'rr_nose');
  // teal bandana wrapped across upper forehead (above brows)
  ringLoftWithM(Teal, [
    { z: 0.940, rx: 0.130, ry: 0.128 },
    { z: 0.972, rx: 0.132, ry: 0.130 },
    { z: 0.990, rx: 0.126, ry: 0.124 },
  ], 10, false, 'rr_bandana', Matrix.Translation(Vector([0, -0.006, 0])));
  // bandana knot + two trailing tails at back-left (+X)
  icoAt(Teal, [0.044, 0.044, 0.042], [0.078, 0.104, 0.966], null, 1, 'rr_bandana_knot');
  tubePolyline(Teal, [
    [0.082, 0.112, 0.960],
    [0.128, 0.152, 0.925],
    [0.158, 0.190, 0.870],
    [0.168, 0.214, 0.812],
  ], [0.030, 0.034, 0.028, 0.010], 4, [1, 0, 0], 'rr_bandana_tail_a');
  tubePolyline(Teal, [
    [0.062, 0.116, 0.960],
    [0.090, 0.166, 0.920],
    [0.098, 0.208, 0.865],
    [0.092, 0.234, 0.810],
  ], [0.026, 0.030, 0.024, 0.008], 4, [1, 0, 0], 'rr_bandana_tail_b');
  // dark topknot above bandana
  icoAt(Dark, [0.060, 0.064, 0.048], [0, 0.026, 0.996], null, 1, 'rr_topknot_base');
  limb(Dark, [0.0, 0.028, 1.006], [0.020, 0.062, 1.054], 0.040, 0.006, 5, 'rr_topknot_tuft_a');
  limb(Dark, [-0.030, 0.040, 1.000], [-0.064, 0.086, 1.038], 0.032, 0.006, 5, 'rr_topknot_tuft_b');
}

// ===========================================================================
// 5. mini_cavalier_1 — "Outrider": mounted rider on slate-grey warhorse with
//    crimson caparison, steel peytral, bedroll + saddlebag, open helm with red
//    plume, billowing red travel cloak, long couched lance
// ===========================================================================

function buildCavalier1() {
  const Horse = makeMat('OutriderHorse', '#3b3f4a', 0.58, 0.12);
  const Dark = makeMat('OutriderDark', '#2c2620', 0.84, 0.0);
  const Steel = makeMat('OutriderSteel', '#aab5c4', 0.30, 0.86);
  const Red = makeMat('OutriderRed', '#b62a2e', 0.68, 0.0);
  const Gold = makeMat('OutriderGold', '#e2b246', 0.30, 0.78);
  const Leather = makeMat('OutriderLeather', '#6c4a2d', 0.82, 0.0);
  const Skin = makeMat('OutriderSkin', '#ecb690', 0.62, 0.0);

  // ---- dark charcoal-slate horse body (contrasts with bright steel rider + red cloth) ----
  icoAt(Horse, [0.142, 0.270, 0.155], [0, 0.020, 0.600], null, 2, 'oc_barrel');
  shapeAt(Horse, [0.230, 0.160, 0.240], [0, -0.195, 0.600], null, null, 0.040, 'oc_chest');
  shapeAt(Horse, [0.255, 0.200, 0.260], [0, 0.235, 0.610], null, dTaperTop(0.92, 0.9), 0.050, 'oc_rump');
  beam(Horse, [0, -0.205, 0.665], [0, -0.312, 0.898], 0.195, 0.160, 0.035, 'oc_neck');
  beam(Horse, [0, -0.316, 0.905], [0, -0.372, 0.800], 0.146, 0.122, 0.030, 'oc_head');
  shapeAt(Horse, [0.104, 0.046, 0.078], [0, -0.360, 0.806], [0.80, 0, 0], null, 0, 'oc_muzzle');
  for (const sx of [-1, 1]) {
    limb(Horse, [sx * 0.056, -0.286, 0.938], [sx * 0.072, -0.268, 1.016], 0.038, 0.004, 4, 'oc_ear');
    icoAt(Dark, [0.020, 0.014, 0.020], [sx * 0.070, -0.346, 0.892], null, 1, 'oc_eye');
  }
  // dark mane along neck
  shapeAt(Dark, [0.064, 0.110, 0.135], [0, -0.222, 0.952], [0.42, 0, 0], null, 0.020, 'oc_mane1');
  shapeAt(Dark, [0.070, 0.118, 0.135], [0, -0.166, 0.862], [0.44, 0, 0], null, 0.020, 'oc_mane2');
  shapeAt(Dark, [0.070, 0.108, 0.115], [0, -0.110, 0.770], [0.58, 0, 0], null, 0, 'oc_mane3');
  shapeAt(Dark, [0.064, 0.088, 0.066], [0, -0.296, 0.970], [0.80, 0, 0], null, 0, 'oc_forelock');

  // flowing dark tail (kept inside +0.40 Y)
  tubePolyline(Dark, [
    [0, 0.318, 0.740],
    [0.010, 0.342, 0.640],
    [0.016, 0.350, 0.530],
    [0.010, 0.336, 0.420],
    [0.0, 0.314, 0.360],
  ], [0.050, 0.056, 0.052, 0.040, 0.016], 5, [1, 0, 0], 'oc_tail');

  // ---- four planted legs with staggered walking stance + hooves at Z=0 ----
  for (const sx of [-1, 1]) {
    const fy = -0.196 + sx * 0.026;
    limb(Horse, [sx * 0.105, -0.170, 0.562], [sx * 0.105, fy - 0.006, 0.375], 0.070, 0.054, 6, 'oc_fleg_up', { smooth: false, xHint: [1, 0, 0] });
    limb(Horse, [sx * 0.105, fy - 0.004, 0.368], [sx * 0.105, fy, 0.100], 0.056, 0.044, 6, 'oc_fleg_lo');
    shapeAt(Dark, [0.118, 0.134, 0.100], [sx * 0.105, fy - 0.010, 0.050], null, null, 0, 'oc_fhoof');
    const hy = 0.245 - sx * 0.024;
    limb(Horse, [sx * 0.108, 0.220, 0.566], [sx * 0.112, hy + 0.016, 0.380], 0.082, 0.060, 6, 'oc_hleg_up');
    limb(Horse, [sx * 0.112, hy + 0.012, 0.372], [sx * 0.110, hy, 0.100], 0.058, 0.044, 6, 'oc_hleg_lo');
    shapeAt(Dark, [0.118, 0.134, 0.100], [sx * 0.110, hy - 0.006, 0.050], null, null, 0, 'oc_hhoof');
  }

  // ---- crimson caparison with gold trim + steel peytral ----
  for (const sx of [-1, 1]) {
    boxAt(Red, [0.032, 0.340, 0.275], [sx * 0.152, 0.015, 0.600], null, 0, 'oc_caparison');
    boxAt(Gold, [0.038, 0.312, 0.032], [sx * 0.154, 0.015, 0.466], null, 0, 'oc_caparison_hem');
    boxAt(Gold, [0.032, 0.078, 0.078], [sx * 0.172, 0.020, 0.615], [Math.PI / 4, 0, 0], 0, 'oc_caparison_emblem');
  }
  boxAt(Red, [0.252, 0.036, 0.160], [0, -0.291, 0.560], null, 0, 'oc_chestcloth');
  boxAt(Gold, [0.238, 0.040, 0.030], [0, -0.293, 0.482], null, 0, 'oc_chestcloth_hem');
  boxAt(Red, [0.272, 0.036, 0.150], [0, 0.322, 0.608], null, 0, 'oc_rumpcloth');
  boxAt(Gold, [0.258, 0.040, 0.028], [0, 0.324, 0.536], null, 0, 'oc_rumpcloth_hem');
  // steel peytral chest plate + gold trim
  shapeAt(Steel, [0.256, 0.078, 0.165], [0, -0.272, 0.690], null, dTaperBottom(0.86, 1), 0.028, 'oc_peytral');
  boxAt(Gold, [0.230, 0.032, 0.034], [0, -0.310, 0.736], null, 0, 'oc_peytral_trim');
  // steel chamfron + gold noseband on the horse's face
  shapeAt(Steel, [0.146, 0.120, 0.044], [0, -0.330, 0.930], [0.72, 0, 0], null, 0.014, 'oc_chamfron');
  boxAt(Gold, [0.146, 0.032, 0.080], [0, -0.350, 0.846], [0.86, 0, 0], 0, 'oc_noseband');

  // ---- saddle + travel bedroll + saddlebag (rider sits slightly back) ----
  boxAt(Leather, [0.290, 0.270, 0.050], [0, 0.045, 0.770], null, 0, 'oc_saddlepad');
  shapeAt(Dark, [0.240, 0.235, 0.072], [0, 0.045, 0.806], null, dTaperBottom(0.95, 0.9), 0.022, 'oc_saddle');
  boxAt(Dark, [0.100, 0.052, 0.090], [0, -0.073, 0.856], [0.25, 0, 0], 0, 'oc_pommel');
  boxAt(Dark, [0.120, 0.052, 0.100], [0, 0.161, 0.862], [-0.30, 0, 0], 0, 'oc_cantle');
  // bedroll behind saddle (horizontal roll across the rump)
  limb(Red, [-0.172, 0.198, 0.878], [0.172, 0.198, 0.878], 0.050, 0.050, 8, 'oc_bedroll', { smooth: false, xHint: [0, 1, 0] });
  limb(Gold, [-0.168, 0.198, 0.878], [-0.142, 0.198, 0.878], 0.055, 0.055, 8, 'oc_bedroll_strap_a');
  limb(Gold, [0.142, 0.198, 0.878], [0.168, 0.198, 0.878], 0.055, 0.055, 8, 'oc_bedroll_strap_b');
  // leather saddlebag on left flank (+X, visible from hero 3/4)
  boxAt(Leather, [0.082, 0.165, 0.140], [0.186, 0.120, 0.672], [0, 0.10, 0], 0.020, 'oc_saddlebag');
  boxAt(Leather, [0.090, 0.170, 0.056], [0.186, 0.115, 0.726], [0.10, 0.10, 0], 0, 'oc_saddlebag_flap');
  boxAt(Gold, [0.030, 0.040, 0.036], [0.232, 0.099, 0.690], [0, 0.10, 0], 0.006, 'oc_saddlebag_clasp');
  // stirrup straps
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.022, 0.030, 0.155], [sx * 0.160, 0.065, 0.700], null, 0, 'oc_strap');
  }

  // ---- rider legs / torso ----
  shapeAt(Steel, [0.215, 0.170, 0.130], [0, 0.045, 0.880], null, null, 0.030, 'oc_pelvis');
  for (const sx of [-1, 1]) {
    limb(Steel, [sx * 0.105, 0.045, 0.878], [sx * 0.205, -0.025, 0.798], 0.062, 0.052, 6, 'oc_thigh');
    icoAt(Gold, [0.048, 0.048, 0.042], [sx * 0.205, -0.028, 0.795], null, 1, 'oc_knee');
    limb(Steel, [sx * 0.205, -0.025, 0.790], [sx * 0.218, 0.000, 0.640], 0.054, 0.046, 6, 'oc_shin');
    shapeAt(Leather, [0.086, 0.145, 0.088], [sx * 0.218, -0.020, 0.596], null, null, 0, 'oc_boot');
  }
  ringLoft(Steel, [
    { z: 0.838, rx: 0.128, ry: 0.102, cy: 0.038 },
    { z: 0.900, rx: 0.148, ry: 0.112, cy: 0.038 },
    { z: 0.985, rx: 0.152, ry: 0.112, cy: 0.038 },
    { z: 1.045, rx: 0.130, ry: 0.098, cy: 0.038 },
    { z: 1.072, rx: 0.078, ry: 0.070, cy: 0.038 },
  ], 8, false, 'oc_breastplate');
  // crimson surcoat + tabard + gold trim
  boxAt(Red, [0.128, 0.026, 0.225], [0, -0.078, 0.925], [0.05, 0, 0], 0, 'oc_surcoat');
  boxAt(Gold, [0.132, 0.030, 0.030], [0, -0.090, 0.820], [0.05, 0, 0], 0, 'oc_surcoat_trim');
  boxAt(Gold, [0.062, 0.024, 0.062], [0, -0.072, 1.008], [0.08, Math.PI / 4, 0], 0, 'oc_surcoat_badge');
  // gold collarpiece
  ringLoft(Gold, [
    { z: 1.060, rx: 0.098, ry: 0.088, cy: 0.038 },
    { z: 1.086, rx: 0.088, ry: 0.080, cy: 0.038 },
  ], 6, false, 'oc_gorget');
  // layered pauldrons
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.100, 0.105, 0.082], [sx * 0.195, 0.037, 1.055], null, 1, 'oc_pauldron_top');
    boxAt(Steel, [0.140, 0.172, 0.080], [sx * 0.225, 0.037, 1.002], [0, sx * 0.40, 0], 0.020, 'oc_pauldron_low');
    boxAt(Gold, [0.148, 0.178, 0.026], [sx * 0.240, 0.037, 0.960], [0, sx * 0.40, 0], 0.008, 'oc_pauldron_trim');
  }

  // ---- arms: right hand grips the angled lance, left hand holds the reins ----
  const handR = [-0.296, -0.160, 1.042];
  limb(Steel, [-0.185, 0.039, 1.040], [-0.250, -0.028, 0.962], 0.058, 0.048, 6, 'oc_uarm_r');
  icoAt(Gold, [0.048, 0.048, 0.044], [-0.252, -0.032, 0.956], null, 1, 'oc_elbow_r');
  limb(Steel, [-0.250, -0.028, 0.956], handR, 0.050, 0.042, 6, 'oc_farm_r');
  icoAt(Dark, [0.050, 0.052, 0.052], handR, null, 1, 'oc_hand_r');

  const handL = [0.128, -0.161, 0.990];
  limb(Steel, [0.185, 0.039, 1.040], [0.222, -0.033, 0.956], 0.058, 0.048, 6, 'oc_uarm_l');
  icoAt(Gold, [0.048, 0.048, 0.044], [0.224, -0.037, 0.950], null, 1, 'oc_elbow_l');
  limb(Steel, [0.224, -0.037, 0.950], handL, 0.050, 0.042, 6, 'oc_farm_l');
  icoAt(Dark, [0.050, 0.052, 0.052], handL, null, 1, 'oc_hand_l');
  // reins from left hand to bit
  limb(Dark, [0.124, -0.165, 0.986], [0.020, -0.360, 0.848], 0.011, 0.011, 4, 'oc_rein');

  // ---- head: open-faced steel helm, warm face, swept crimson plume ----
  limb(Skin, [0, 0.035, 1.062], [0, 0.030, 1.092], 0.050, 0.048, 8, 'oc_neck');
  icoAt(Skin, [0.100, 0.098, 0.106], [0, 0.031, 1.108], null, 2, 'oc_face', true);
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.010, 0.020], [sx * 0.036, -0.063, 1.116], null, 1, 'oc_eye');
    boxAt(Steel, [0.030, 0.100, 0.085], [sx * 0.072, 0.023, 1.104], null, 0.010, 'oc_cheek');
  }
  boxAt(Steel, [0.028, 0.032, 0.085], [0, -0.063, 1.118], null, 0, 'oc_nasal');
  // helm bowl + gold brow rim
  shapeAt(Steel, [0.156, 0.170, 0.090], [0, 0.039, 1.168], null, dTaperTop(0.80, 0.84), 0.028, 'oc_helm');
  ringLoft(Gold, [
    { z: 1.132, rx: 0.086, ry: 0.092, cy: 0.039 },
    { z: 1.150, rx: 0.084, ry: 0.090, cy: 0.039 },
  ], 10, false, 'oc_helm_band');
  // swept crimson plume
  shapeAt(Red, [0.052, 0.115, 0.062], [0, 0.080, 1.150], [-0.70, 0, 0], null, 0.014, 'oc_plume1');
  shapeAt(Red, [0.052, 0.130, 0.060], [0, 0.155, 1.132], [-1.00, 0, 0], null, 0.014, 'oc_plume2');
  shapeAt(Red, [0.046, 0.130, 0.056], [0, 0.221, 1.096], [-1.20, 0, 0], null, 0.012, 'oc_plume3');
  icoAt(Gold, [0.028, 0.026, 0.028], [0, 0.023, 1.156], null, 1, 'oc_plume_clasp');

  // ---- billowing crimson travel cloak + red shoulder cowl ----
  ringLoft(Red, [
    { z: 1.040, rx: 0.136, ry: 0.116, cy: 0.038 },
    { z: 1.066, rx: 0.122, ry: 0.104, cy: 0.040 },
    { z: 1.086, rx: 0.088, ry: 0.082, cy: 0.040 },
  ], 8, false, 'oc_mantle');
  ribbon(Red, [
    [0.0, 0.147, 1.050],
    [0.030, 0.225, 0.982],
    [0.080, 0.295, 0.880],
    [0.130, 0.338, 0.760],
    [0.165, 0.352, 0.672],
  ], [0.190, 0.222, 0.244, 0.246, 0.212], 0.014, [1, 0, 0], 'oc_cloak');

  // ---- long couched lance angled up-and-out to the right (-X) with pennon ----
  const lButt = [-0.200, 0.150, 0.860];
  const lBase = [-0.345, -0.320, 1.135];
  const lTip = [-0.376, -0.396, 1.192];
  limb(Steel, lButt, lBase, 0.019, 0.017, 6, 'oc_lance_shaft');
  limb(Steel, lBase, lTip, 0.044, 0.004, 6, 'oc_lance_tip');
  const lv = Vector(lBase).sub(Vector(lButt));
  const lLen = lv.length;
  const la = lv.div(lLen);
  const lAt = (t) => {
    const p = new Vector(lButt).add(la.mul(lLen * t));
    return [p.x, p.y, p.z];
  };
  // gold vamplate guard disc just ahead of the grip
  limb(Gold, lAt(0.705), lAt(0.705 + 0.030 / lLen), 0.060, 0.044, 8, 'oc_lance_vamplate');
  // leather grip wrap through the right hand
  limb(Dark, lAt(0.605), lAt(0.700), 0.024, 0.024, 6, 'oc_lance_grip');
  // gold butt cap
  limb(Gold, lAt(0.0), lAt(0.040), 0.028, 0.022, 6, 'oc_lance_butt');
  // gold collar before the pennon
  limb(Gold, lAt(0.775), lAt(0.805), 0.026, 0.026, 6, 'oc_lance_collar');
  // bold crimson pennon hanging back-and-out from just behind the lancehead
  const p1 = lAt(0.735);
  const p2 = lAt(0.865);
  plate3(Red, [
    [p1[0], p1[1], p1[2]],
    [p2[0], p2[1], p2[2]],
    [p2[0] - 0.068, p2[1] + 0.092, p2[2] - 0.120],
    [p1[0] - 0.056, p1[1] + 0.048, p1[2] - 0.072],
  ], 0.014, 'oc_lance_pennon');
}

// Simple triangular/quad plate helper: polygon in 3D extruded along +X by thickness.
function plate3(mat, pts, thick, name) {
  const n = pts.length;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([pts[i][0], pts[i][1], pts[i][2]]);
  for (let i = 0; i < n; i++) verts.push([pts[i][0] + thick, pts[i][1], pts[i][2]]);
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
  return register(ob, mat, name, false);
}

// ---------------------------------------------------------------------------
// QA stage, export with validation, contact sheets
// ---------------------------------------------------------------------------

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

  const world = D.worlds.new('QaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.001] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  // ground material is stage-owned; remove it from miniMats so cleanup keeps it
  miniMats.pop();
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
  addArea('QaKey', [1.8, -2.4, 2.6], [0, 0, 0.55], 170, [1.0, 0.86, 0.70], 2.2);
  addArea('QaFill', [-2.3, -1.4, 1.6], [0, 0, 0.55], 65, [0.66, 0.78, 1.0], 2.8);
  addArea('QaRim', [-1.5, 2.4, 2.2], [0, 0, 0.60], 150, [0.72, 0.84, 1.0], 1.5);
}

async function finalizeAndExport(name, rules, doExport) {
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
  const height = mx[2] - mn[2];
  // ---- contract validation (throws -> Baku rolls scene edits back) ----
  const violations = [];
  if (tris > 2800) violations.push(`over triangle budget (${tris})`);
  if (matList.length > 7) violations.push(`over material budget (${matList.length}: ${matList.join(',')})`);
  if (Math.abs(mn[2]) > 0.006) violations.push(`not grounded (minZ=${mn[2].toFixed(4)})`);
  if (height < rules.zmin[0] || height > rules.zmin[1]) {
    violations.push(`height out of range ${height.toFixed(4)} (want ${rules.zmin[0]}..${rules.zmin[1]})`);
  }
  const lim = 0.42;
  if (mn[0] < -lim || mx[0] > lim || mn[1] < -lim || mx[1] > lim) {
    violations.push(`footprint exceeds +-${lim} min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  if (violations.length && !RELAX) throw new Error(`${name}: ${violations.join('; ')}`);
  if (doExport) {
    await ba.asset.export({
      path: `${MODEL_DIR}/${name}.glb`,
      format: 'GLB',
      objects: [ob.name],
      apply_modifiers: true,
    });
  }
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
    violations,
  };
}

async function renderSheet(key, zmax) {
  const tz = 0.50 * zmax + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.42, -2.02, 1.04 + 0.36 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Front', location: [0, -2.62, 0.58 + 0.30 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Rear', location: [-1.28, 2.34, 0.96 + 0.30 * zmax], target: [0, 0, tz], lens: 56 },
    { label: 'Tactical Top', location: [0.80, -1.42, 2.30 + 0.35 * zmax], target: [0, 0, 0.45 * zmax], lens: 56 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_${key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
    cols: 2,
    title: `${key} - 4-Angle Cycles QA`,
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
  { key: 'mini_rowan', fn: buildRowan, zmin: [0.92, 1.08] },
  { key: 'mini_lyra', fn: buildLyra, zmin: [0.92, 1.08] },
  { key: 'mini_maren', fn: buildMaren, zmin: [0.92, 1.08] },
  { key: 'mini_brigand_1', fn: buildBrigand1, zmin: [0.92, 1.08] },
  { key: 'mini_cavalier_1', fn: buildCavalier1, zmin: [1.10, 1.22] },
];

const P = (typeof params !== 'undefined' && params) ? params : {};
const FAST = !!P.fast;
const ONLY = P.only ? String(P.only) : null;
const RELAX = !!P.relax && FAST;

await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && b.key !== ONLY) continue;
  parts = [];
  b.fn();
  const partDbg = [];
  if (P.debugParts) {
    for (const p of parts) {
      const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
      for (const v of p.data.vertices) {
        const c = [v.co.x, v.co.y, v.co.z];
        for (let k = 0; k < 3; k++) { if (c[k] < lo[k]) lo[k] = c[k]; if (c[k] > hi[k]) hi[k] = c[k]; }
      }
      if (String(p.name).indexOf(String(P.debugParts)) !== -1) {
        partDbg.push(`${p.name} lo=${lo.map((v) => v.toFixed(3)).join(',')} hi=${hi.map((v) => v.toFixed(3)).join(',')}`);
      }
    }
  }
  const stats = await finalizeAndExport(b.key, b, !FAST);
  let sheet = { skipped: true };
  if (!FAST) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.key,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    violations: stats.violations,
    partDbg: partDbg.length ? partDbg : undefined,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
  cleanupMini();
}

return { fast: FAST, minis: results };
