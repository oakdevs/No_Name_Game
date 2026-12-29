// Baku Psychoscript: Wave-2 detail/uniqueness iteration for class minis
//   assets/models/units/mini_cleric.glb
//   assets/models/units/mini_dancer.glb
// QA contact sheets: /tmp/baku_qa/iterate_<key>.png
//
// Run (under the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     ~/.local/bin/ba --session ds-baku-iter-class04 \
//       script --timeout_ms 600000 --root <repo> tools/baku/iterate_class04.js
//   '

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let ownedMats = [];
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
  for (let i = 0; i < ownedMats.length; i++) {
    try { D.materials.remove(ownedMats[i]); } catch (e) {}
  }
  ownedMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Materials & transforms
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
  ownedMats.push(m);
  return m;
}

function TRS(loc, rot, scale) {
  const T = Matrix.Translation(Vector(loc || [0, 0, 0]));
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sx = scale ? scale[0] : 1, sy = scale ? scale[1] : 1, sz = scale ? scale[2] : 1;
  const S = Matrix.Diagonal([sx, sy, sz, 1]);
  return T.matmul(R).matmul(S);
}

function place(M, loc, rot) {
  return M.matmul(TRS(loc, rot, [1, 1, 1]));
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

// rings: [{z, rx, ry, cx?, cy?, twist?}] ascending; closed solid with caps.
function ringLoft(mat, rings, sides, smooth, name) {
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
    const hw = Array.isArray(halfWidths) ? halfWidths[i] : halfWidths;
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

// Bipyramid gem/crystal along local Z (equator ring in local XY).
function crystal(mat, radii, loc, rot, sides, name, smooth) {
  const s = sides || 6;
  const verts = [[0, 0, radii[2]]];
  for (let i = 0; i < s; i++) {
    const a = (2 * Math.PI * i) / s;
    verts.push([Math.cos(a) * radii[0], Math.sin(a) * radii[1], 0]);
  }
  verts.push([0, 0, -radii[2]]);
  const faces = [];
  const top = 0, bot = s + 1;
  for (let i = 0; i < s; i++) {
    const j = (i + 1) % s;
    faces.push([top, 1 + i, 1 + j]);
    faces.push([bot, 1 + j, 1 + i]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  ob.data.transform(TRS(loc || [0, 0, 0], rot || [0, 0, 0], [1, 1, 1]));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// Torus (closed) or arc torus around `axis` centered at c.
function torus(mat, c, R, r, axis, seg, sides, name, smooth, arc, start) {
  const a = new Vector(axis || [0, 0, 1]).normalized();
  const h = Math.abs(a.z) < 0.9 ? new Vector([0, 0, 1]) : new Vector([1, 0, 0]);
  const u = a.cross(h).normalized();
  const v = a.cross(u).normalized();
  const full = (arc === undefined || arc === null || Math.abs(arc - 2 * Math.PI) < 1e-6);
  const n = full ? seg : seg + 1;
  const sa = start || 0;
  const verts = [];
  const ridx = [];
  for (let i = 0; i < n; i++) {
    const ang = sa + (full ? (2 * Math.PI * i) / seg : (arc * i) / seg);
    const dx = u.x * Math.cos(ang) + v.x * Math.sin(ang);
    const dy = u.y * Math.cos(ang) + v.y * Math.sin(ang);
    const dz = u.z * Math.cos(ang) + v.z * Math.sin(ang);
    const px = c[0] + dx * R, py = c[1] + dy * R, pz = c[2] + dz * R;
    ridx.push(verts.length);
    for (let s = 0; s < sides; s++) {
      const b = (2 * Math.PI * s) / sides;
      const cb = Math.cos(b) * r, sb = Math.sin(b) * r;
      verts.push([px + dx * cb + a.x * sb, py + dy * cb + a.y * sb, pz + dz * cb + a.z * sb]);
    }
  }
  const faces = [];
  const spans = full ? n : n - 1;
  for (let i = 0; i < spans; i++) {
    const A = ridx[i], B = ridx[(i + 1) % n];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  if (!full) {
    const A0 = ridx[0];
    const cap0 = [];
    for (let s = sides - 1; s >= 0; s--) cap0.push(A0 + s);
    faces.push(cap0);
    const AN = ridx[n - 1];
    const capN = [];
    for (let s = 0; s < sides; s++) capN.push(AN + s);
    faces.push(capN);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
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
  ob.data.transform(M);
  ob.data.update();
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

// ===========================================================================
// 1. CLERIC — sun-priestess in cream/sky vestments, halo sun-staff, prayer book
// ===========================================================================

function buildCleric() {
  const Cream = makeMat('ClCream', '#e7dcc4', 0.72, 0.0);
  const Sky = makeMat('ClSky', '#5fa3de', 0.55, 0.0);
  const Deep = makeMat('ClDeep', '#2f5c9c', 0.62, 0.0);
  const Gold = makeMat('ClGold', '#ddb14a', 0.26, 0.80);
  const Skin = makeMat('ClSkin', '#f0c09a', 0.58, 0.0);
  const Auburn = makeMat('ClAuburn', '#7c3d26', 0.66, 0.0);
  const Light = makeMat('ClLight', '#ffc24f', 0.28, 0.0, '#ff901f', 2.3);

  // ---- shoes ----
  for (const sx of [-1, 1]) {
    boxAt(Auburn, [0.105, 0.185, 0.070], [sx * 0.088, -0.075, 0.035], [0, 0, sx * 0.10], 0.018, 'cl_shoe');
  }

  // ---- deep-blue under-robe hem ----
  ringLoft(Deep, [
    { z: 0.000, rx: 0.222, ry: 0.180, cy: 0.006 },
    { z: 0.050, rx: 0.228, ry: 0.186, cy: 0.006 },
    { z: 0.115, rx: 0.218, ry: 0.176, cy: 0.004 },
  ], 10, false, 'cl_underrobe');

  // ---- cream A-line robe ----
  ringLoft(Cream, [
    { z: 0.075, rx: 0.232, ry: 0.190, cy: 0.004 },
    { z: 0.165, rx: 0.219, ry: 0.178, cy: 0.003 },
    { z: 0.300, rx: 0.194, ry: 0.156, cy: 0.002 },
    { z: 0.440, rx: 0.168, ry: 0.134, cy: 0.000 },
    { z: 0.560, rx: 0.147, ry: 0.117, cy: 0.000 },
    { z: 0.665, rx: 0.130, ry: 0.103, cy: 0.000 },
  ], 10, false, 'cl_robe');

  // ---- gold hem band + sky-blue upper stripe ----
  ringLoft(Gold, [
    { z: 0.056, rx: 0.238, ry: 0.196, cy: 0.004 },
    { z: 0.112, rx: 0.236, ry: 0.194, cy: 0.004 },
  ], 10, false, 'cl_hem');
  ringLoft(Sky, [
    { z: 0.118, rx: 0.233, ry: 0.191, cy: 0.004 },
    { z: 0.152, rx: 0.228, ry: 0.186, cy: 0.003 },
  ], 10, false, 'cl_hem_sky');

  // ---- paired sky-blue stoles with gold borders, emblems & tassels ----
  const stoleZ = [0.665, 0.560, 0.440, 0.320, 0.200, 0.105];
  const stoleY = [-0.112, -0.128, -0.145, -0.163, -0.183, -0.198];
  const stoleX = [0.046, 0.054, 0.062, 0.070, 0.078, 0.086];
  const stoleHW = [0.030, 0.032, 0.034, 0.036, 0.038, 0.040];
  for (const sx of [-1, 1]) {
    const cs = [];
    for (let i = 0; i < stoleZ.length; i++) cs.push([sx * stoleX[i], stoleY[i], stoleZ[i]]);
    ribbon(Sky, cs, stoleHW, 0.006, [1, 0, 0], 'cl_stole');
    // gold borders (4 stations each)
    for (const edge of [-1, 1]) {
      const ce = [], hwe = [];
      for (const zt of [0.665, 0.450, 0.250, 0.110]) {
        const f = (0.665 - zt) / (0.665 - 0.105);
        const cxp = 0.046 + (0.086 - 0.046) * f;
        const cyp = -0.112 + (-0.198 + 0.112) * f;
        const hw = 0.030 + (0.040 - 0.030) * f;
        ce.push([sx * (cxp + edge * (hw + 0.004)), cyp - 0.004, zt]);
        hwe.push(0.0085);
      }
      ribbon(Gold, ce, hwe, 0.007, [1, 0, 0], 'cl_stole_edge');
    }
    // emblem diamond + tassels at the tail
    crystal(Gold, [0.022, 0.024, 0.009], [sx * 0.070, -0.172, 0.330], [Math.PI / 2, 0, 0], 4, 'cl_stole_emblem');
    crystal(Light, [0.009, 0.010, 0.007], [sx * 0.070, -0.181, 0.330], [Math.PI / 2, 0, 0], 4, 'cl_stole_gem');
    for (const off of [-0.022, 0.022]) {
      crystal(Gold, [0.012, 0.012, 0.028], [sx * 0.086 + off, -0.205, 0.080], null, 4, 'cl_stole_tassel');
    }
  }

  // ---- waist sash ----
  ringLoft(Sky, [
    { z: 0.566, rx: 0.158, ry: 0.128, cy: 0.000 },
    { z: 0.600, rx: 0.164, ry: 0.133, cy: 0.000 },
    { z: 0.634, rx: 0.162, ry: 0.131, cy: 0.000 },
  ], 10, false, 'cl_sash');
  // sash tails on the +X hip
  ribbon(Sky, [
    [0.128, -0.076, 0.600], [0.168, -0.091, 0.512], [0.194, -0.098, 0.405],
    [0.204, -0.102, 0.292],
  ], [0.030, 0.038, 0.042, 0.034], 0.005, [1, 0.25, 0], 'cl_sash_tail');
  ribbon(Deep, [
    [0.140, -0.028, 0.600], [0.180, -0.036, 0.498], [0.208, -0.040, 0.388],
    [0.212, -0.042, 0.278],
  ], [0.026, 0.034, 0.036, 0.028], 0.005, [1, 0.25, 0], 'cl_sash_tail2');
  crystal(Gold, [0.026, 0.014, 0.030], [0.204, -0.103, 0.276], null, 4, 'cl_sash_tip');
  crystal(Gold, [0.022, 0.012, 0.026], [0.212, -0.043, 0.262], null, 4, 'cl_sash_tip2');

  // ---- gold-rimmed cream cape down the back ----
  ribbon(Cream, [
    [0.000, 0.150, 0.700], [0.000, 0.200, 0.600], [0.000, 0.232, 0.460],
    [0.000, 0.252, 0.310], [0.000, 0.262, 0.165],
  ], [0.155, 0.190, 0.215, 0.235, 0.248], 0.008, [1, 0, 0], 'cl_cape');
  ribbon(Gold, [
    [-0.232, 0.271, 0.188], [-0.080, 0.278, 0.170], [0.080, 0.278, 0.170],
    [0.232, 0.271, 0.188],
  ], 0.024, 0.006, [0, 0, 1], 'cl_cape_hem');
  for (const sx of [-1, 1]) {
    ribbon(Sky, [
      [sx * 0.150, 0.162, 0.690], [sx * 0.192, 0.216, 0.565], [sx * 0.214, 0.250, 0.420],
      [sx * 0.230, 0.270, 0.185],
    ], 0.018, 0.007, [1, 0, 0], 'cl_cape_edge');
  }
  // sun heraldry on the back of the cape
  crystal(Gold, [0.070, 0.070, 0.016], [0.000, 0.246, 0.470], [Math.PI / 2, 0, 0], 6, 'cl_cape_sun');
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4 + Math.PI / 8;
    const r1 = 0.078, r2 = (i % 2 === 0) ? 0.118 : 0.100;
    limb(Gold, [Math.cos(a) * r1, 0.250, 0.470 + Math.sin(a) * r1],
      [Math.cos(a) * r2, 0.250, 0.470 + Math.sin(a) * r2], 0.014, 0, 4, 'cl_cape_ray');
  }
  icoAt(Light, [0.028, 0.022, 0.028], [0.000, 0.264, 0.470], null, 1, 'cl_cape_jewel');

  // ---- sky-blue shoulder mantle with gold trim ----
  ringLoft(Sky, [
    { z: 0.620, rx: 0.216, ry: 0.170, cy: 0.000 },
    { z: 0.660, rx: 0.226, ry: 0.177, cy: 0.000 },
    { z: 0.712, rx: 0.212, ry: 0.166, cy: 0.003 },
    { z: 0.762, rx: 0.156, ry: 0.126, cy: 0.005 },
    { z: 0.812, rx: 0.094, ry: 0.084, cy: 0.006 },
  ], 10, false, 'cl_mantle');
  ringLoft(Gold, [
    { z: 0.606, rx: 0.220, ry: 0.174, cy: 0.000 },
    { z: 0.648, rx: 0.230, ry: 0.181, cy: 0.000 },
  ], 10, false, 'cl_mantle_trim');
  // sunburst clasp brooch at the throat of the mantle
  crystal(Gold, [0.050, 0.050, 0.016], [0.000, -0.176, 0.684], [Math.PI / 2, 0, 0], 6, 'cl_clasp');
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4;
    const r2 = (i % 2 === 0) ? 0.074 : 0.064;
    limb(Gold, [Math.cos(a) * 0.052, -0.172, 0.684 + Math.sin(a) * 0.052],
      [Math.cos(a) * r2, -0.172, 0.684 + Math.sin(a) * r2], 0.013, 0, 4, 'cl_clasp_ray');
  }
  icoAt(Light, [0.024, 0.020, 0.024], [0.000, -0.194, 0.684], null, 1, 'cl_clasp_jewel');

  // ---- sleeves & hands ----
  // right arm (-X) grips the staff
  limb(Cream, [-0.180, 0.000, 0.740], [-0.272, -0.030, 0.640], 0.064, 0.056, 6, 'cl_uarm_r');
  limb(Cream, [-0.272, -0.030, 0.640], [-0.262, -0.118, 0.676], 0.056, 0.084, 8, 'cl_farm_r');
  limb(Sky, [-0.263, -0.100, 0.667], [-0.262, -0.128, 0.681], 0.080, 0.088, 8, 'cl_cuff_r');
  limb(Gold, [-0.263, -0.088, 0.661], [-0.263, -0.098, 0.666], 0.079, 0.082, 8, 'cl_cuffline_r');
  icoAt(Skin, [0.046, 0.046, 0.050], [-0.262, -0.144, 0.686], null, 1, 'cl_hand_r');
  // left arm (+X) cradles the prayer book
  limb(Cream, [0.180, 0.000, 0.740], [0.262, -0.045, 0.645], 0.064, 0.056, 6, 'cl_uarm_l');
  limb(Cream, [0.262, -0.045, 0.645], [0.140, -0.162, 0.670], 0.056, 0.082, 8, 'cl_farm_l');
  limb(Sky, [0.162, -0.143, 0.665], [0.141, -0.164, 0.670], 0.078, 0.086, 8, 'cl_cuff_l');
  limb(Gold, [0.171, -0.133, 0.662], [0.162, -0.143, 0.665], 0.077, 0.080, 8, 'cl_cuffline_l');
  icoAt(Skin, [0.044, 0.046, 0.050], [0.118, -0.186, 0.676], null, 1, 'cl_hand_l');

  // ---- illuminated prayer book held at the left breast ----
  const Bk = TRS([0.148, -0.226, 0.684], [0.08, 0.10, -0.24]);
  boxWithM(Cream, [0.124, 0.040, 0.164], Bk, 0, 'cl_book_pages');
  boxWithM(Deep, [0.142, 0.010, 0.180], place(Bk, [0, -0.024, 0]), 0, 'cl_book_cover_f');
  boxWithM(Gold, [0.016, 0.060, 0.186], place(Bk, [-0.068, 0, 0]), 0, 'cl_book_spine');
  crystal(Gold, [0.036, 0.036, 0.008], tf(Bk, 0.004, -0.032, 0.012), [Math.PI / 2, 0.10, -0.24], 6, 'cl_book_sun');
  icoAt(Light, [0.015, 0.012, 0.015], tf(Bk, 0.004, -0.041, 0.012), null, 1, 'cl_book_jewel');

  // ---- ornate sun-staff (right hand) ----
  const sx0 = -0.268, sy0 = -0.144;
  limb(Gold, [sx0, sy0, 0.040], [sx0, sy0, 0.858], 0.020, 0.017, 8, 'cl_staff_shaft');
  crystal(Gold, [0.028, 0.028, 0.045], [sx0, sy0, 0.045], null, 6, 'cl_staff_finial');
  limb(Gold, [sx0, sy0, 0.090], [sx0, sy0, 0.132], 0.034, 0.023, 6, 'cl_staff_collar_b');
  limb(Auburn, [sx0, sy0, 0.628], [sx0, sy0, 0.748], 0.025, 0.025, 8, 'cl_staff_grip');
  limb(Gold, [sx0, sy0, 0.762], [sx0, sy0, 0.792], 0.034, 0.031, 6, 'cl_staff_collar_t');
  limb(Gold, [sx0, sy0, 0.812], [sx0, sy0, 0.862], 0.036, 0.052, 8, 'cl_staff_cup');
  const cz = 0.930;
  torus(Gold, [sx0, sy0, cz], 0.078, 0.013, [0, 1, 0], 10, 4, 'cl_halo', false);
  crystal(Gold, [0.052, 0.052, 0.016], [sx0, sy0, cz], [Math.PI / 2, 0, 0], 6, 'cl_sun_disc');
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4;
    const r2 = (i % 2 === 0) ? 0.120 : 0.106;
    limb(Gold, [sx0 + Math.cos(a) * 0.088, sy0, cz + Math.sin(a) * 0.088],
      [sx0 + Math.cos(a) * r2, sy0, cz + Math.sin(a) * r2], 0.016, 0, 4, 'cl_sun_ray');
  }
  crystal(Light, [0.034, 0.028, 0.066], [sx0, sy0 - 0.024, cz + 0.002], null, 6, 'cl_staff_crystal');
  crystal(Light, [0.015, 0.013, 0.027], [sx0 - 0.064, sy0 - 0.030, cz + 0.030], [0, 0, 0.5], 5, 'cl_staff_shard_l');
  crystal(Light, [0.013, 0.012, 0.024], [sx0 + 0.062, sy0 - 0.030, cz - 0.026], [0, 0, -0.4], 5, 'cl_staff_shard_r');
  // sky-blue ribbon knotted below the halo
  icoAt(Sky, [0.024, 0.020, 0.022], [sx0 + 0.026, sy0 - 0.004, 0.850], null, 1, 'cl_staff_knot');
  ribbon(Sky, [
    [sx0 + 0.034, sy0 - 0.010, 0.848], [sx0 + 0.082, sy0 + 0.020, 0.806],
    [sx0 + 0.106, sy0 + 0.078, 0.722], [sx0 + 0.084, sy0 + 0.126, 0.606],
  ], [0.016, 0.024, 0.028, 0.020], 0.004, [
    [-0.80, 0.10, -0.60], [-0.85, 0.05, -0.50], [-0.80, 0.00, -0.55],
    [-0.68, -0.05, -0.72],
  ], 'cl_staff_ribbon');
  crystal(Gold, [0.012, 0.012, 0.020], [sx0 + 0.080, sy0 + 0.128, 0.584], null, 4, 'cl_staff_ribbon_tip');

  // ---- neck, head, face ----
  limb(Skin, [0.000, -0.002, 0.772], [0.000, -0.008, 0.828], 0.050, 0.048, 8, 'cl_neck');
  icoAt(Skin, [0.106, 0.102, 0.112], [0.000, -0.010, 0.895], null, 2, 'cl_head', true);
  icoAt(Skin, [0.013, 0.014, 0.013], [0.000, -0.114, 0.880], null, 1, 'cl_nose');
  for (const sx of [-1, 1]) {
    icoAt(Auburn, [0.014, 0.010, 0.020], [sx * 0.040, -0.106, 0.898], null, 1, 'cl_eye');
    boxAt(Auburn, [0.040, 0.010, 0.010], [sx * 0.041, -0.108, 0.928], [0, -sx * 0.14, 0], 0, 'cl_brow');
  }
  boxAt(Auburn, [0.024, 0.008, 0.006], [0.000, -0.107, 0.856], null, 0, 'cl_smile');

  // ---- chestnut hair: cap, parted bangs, side braid ----
  icoAt(Auburn, [0.117, 0.112, 0.106], [0.000, 0.020, 0.920], null, 2, 'cl_hair', true);
  limb(Auburn, [0.020, -0.070, 0.985], [0.074, -0.094, 0.936], 0.036, 0.008, 6, 'cl_bang_l');
  limb(Auburn, [-0.020, -0.070, 0.985], [-0.074, -0.094, 0.936], 0.036, 0.008, 6, 'cl_bang_r');
  limb(Auburn, [0.000, -0.078, 0.996], [0.004, -0.102, 0.960], 0.026, 0.006, 5, 'cl_bang_c');
  limb(Auburn, [0.098, -0.045, 0.905], [0.112, -0.072, 0.800], 0.030, 0.014, 6, 'cl_lock_r');
  tubePolyline(Auburn, [
    [-0.100, -0.035, 0.900], [-0.138, -0.078, 0.845], [-0.162, -0.112, 0.788],
    [-0.160, -0.136, 0.730], [-0.142, -0.146, 0.684],
  ], [0.032, 0.035, 0.032, 0.026, 0.012], 6, [0, 1, 0], 'cl_braid');
  limb(Gold, [-0.163, -0.120, 0.762], [-0.160, -0.132, 0.742], 0.036, 0.034, 6, 'cl_braid_tie');
  crystal(Gold, [0.016, 0.016, 0.022], [-0.142, -0.146, 0.666], null, 5, 'cl_braid_bead');

  // ---- sky-blue hood/veil framing the face, with gold rim ----
  ringLoft(Sky, [
    { z: 0.715, rx: 0.172, ry: 0.142, cy: 0.042 },
    { z: 0.860, rx: 0.152, ry: 0.132, cy: 0.046 },
    { z: 0.950, rx: 0.138, ry: 0.122, cy: 0.044 },
    { z: 1.002, rx: 0.102, ry: 0.096, cy: 0.044 },
    { z: 1.028, rx: 0.052, ry: 0.050, cy: 0.050 },
  ], 12, false, 'cl_hood');
  tubePolyline(Gold, [
    [-0.150, -0.020, 0.735], [-0.126, -0.027, 0.862], [-0.085, -0.044, 0.970],
    [-0.045, -0.031, 1.006], [0.000, 0.002, 1.028], [0.045, -0.031, 1.006],
    [0.085, -0.044, 0.970], [0.126, -0.027, 0.862], [0.150, -0.020, 0.735],
  ], 0.011, 4, [0, 1, 0], 'cl_hood_rim');
  // gold seam running down the back of the veil
  ribbon(Gold, [
    [0.000, 0.104, 1.024], [0.000, 0.146, 1.002], [0.000, 0.172, 0.950],
    [0.000, 0.184, 0.862], [0.000, 0.190, 0.745],
  ], [0.018, 0.022, 0.024, 0.024, 0.020], 0.006, [1, 0, 0], 'cl_hood_seam');

  // ---- golden sun circlet with crest and gem ----
  ringLoft(Gold, [
    { z: 0.948, rx: 0.112, ry: 0.106, cy: 0.012 },
    { z: 0.972, rx: 0.115, ry: 0.108, cy: 0.012 },
  ], 10, false, 'cl_circlet');
  crystal(Gold, [0.022, 0.012, 0.036], [0.000, -0.090, 0.998], null, 4, 'cl_circlet_crest');
  icoAt(Light, [0.016, 0.012, 0.020], [0.000, -0.104, 0.962], null, 1, 'cl_circlet_gem');
  for (const sx of [-1, 1]) {
    limb(Gold, [sx * 0.062, -0.084, 0.972], [sx * 0.076, -0.080, 1.000], 0.015, 0, 4, 'cl_circlet_point');
  }
}

// ===========================================================================
// 2. DANCER — crimson/teal/gold silk layers, fan, curved ribbon-scimitar, veil
// ===========================================================================

function buildDancer() {
  const Crimson = makeMat('DnCrimson', '#c0203f', 0.52, 0.0);
  const Wine = makeMat('DnWine', '#8a1c38', 0.60, 0.0);
  const Teal = makeMat('DnTeal', '#1c9a98', 0.48, 0.0);
  const Gold = makeMat('DnGold', '#e6b84e', 0.26, 0.80);
  const Skin = makeMat('DnSkin', '#efbc94', 0.55, 0.0);
  const Hair = makeMat('DnHair', '#2a2033', 0.50, 0.0);
  const Blade = makeMat('DnBlade', '#e4ebf4', 0.20, 0.85);

  // ---- legs: +X supports, -X extended en pointe ----
  limb(Skin, [0.062, 0.000, 0.310], [0.070, -0.008, 0.095], 0.056, 0.036, 8, 'dn_calf_l');
  limb(Gold, [0.0695, -0.0075, 0.082], [0.069, -0.006, 0.112], 0.047, 0.045, 6, 'dn_anklet_l');
  limb(Gold, [0.0665, -0.004, 0.200], [0.0665, -0.004, 0.222], 0.051, 0.052, 6, 'dn_calfband_l');
  boxAt(Crimson, [0.088, 0.175, 0.062], [0.070, -0.050, 0.031], [0, 0, 0.10], 0.020, 'dn_slipper_l');
  crystal(Gold, [0.022, 0.022, 0.020], [0.079, -0.130, 0.036], null, 6, 'dn_toe_l');
  limb(Skin, [-0.100, -0.012, 0.330], [-0.238, -0.078, 0.152], 0.054, 0.033, 8, 'dn_calf_r');
  limb(Gold, [-0.229, -0.0740, 0.167], [-0.236, -0.0775, 0.148], 0.043, 0.041, 6, 'dn_anklet_r');
  limb(Crimson, [-0.238, -0.078, 0.146], [-0.266, -0.114, 0.022], 0.042, 0.013, 6, 'dn_slipper_r');
  crystal(Gold, [0.018, 0.018, 0.022], [-0.266, -0.114, 0.024], null, 6, 'dn_toe_r');

  // ---- layered silk skirts ----
  // wine under-skirt + gold hem
  ringLoft(Wine, [
    { z: 0.440, rx: 0.188, ry: 0.154, cx: 0.004, cy: 0.008 },
    { z: 0.260, rx: 0.222, ry: 0.188, cx: 0.012, cy: 0.020 },
    { z: 0.125, rx: 0.236, ry: 0.200, cx: 0.018, cy: 0.028 },
  ], 12, false, 'dn_skirt_under');
  ringLoft(Gold, [
    { z: 0.105, rx: 0.239, ry: 0.203, cx: 0.019, cy: 0.028 },
    { z: 0.140, rx: 0.234, ry: 0.198, cx: 0.017, cy: 0.028 },
  ], 12, false, 'dn_skirt_under_trim');
  // crimson over-skirt + gold trim
  const overRings = [
    { z: 0.640, rx: 0.136, ry: 0.108, cx: 0.004, cy: 0.000 },
    { z: 0.530, rx: 0.166, ry: 0.134, cx: 0.010, cy: 0.003 },
    { z: 0.410, rx: 0.198, ry: 0.164, cx: 0.018, cy: 0.012 },
    { z: 0.275, rx: 0.226, ry: 0.194, cx: 0.026, cy: 0.022 },
  ];
  ringLoft(Crimson, overRings, 12, false, 'dn_skirt_over');
  ringLoft(Gold, [
    { z: 0.262, rx: 0.230, ry: 0.198, cx: 0.027, cy: 0.022 },
    { z: 0.292, rx: 0.225, ry: 0.193, cx: 0.025, cy: 0.022 },
  ], 12, false, 'dn_skirt_over_trim');

  // teal silk petals layered over the crimson skirt
  function overAt(z) {
    for (let i = 0; i < overRings.length - 1; i++) {
      const a = overRings[i], b = overRings[i + 1];
      if (z <= a.z && z >= b.z) {
        const f = (a.z - z) / (a.z - b.z);
        return {
          rx: a.rx + (b.rx - a.rx) * f, ry: a.ry + (b.ry - a.ry) * f,
          cx: a.cx + (b.cx - a.cx) * f, cy: a.cy + (b.cy - a.cy) * f,
        };
      }
    }
    const last = overRings[overRings.length - 1];
    const drop = Math.max(0, last.z - z);
    return { rx: last.rx + drop * 0.20, ry: last.ry + drop * 0.20, cx: last.cx, cy: last.cy };
  }
  const petalDefs = [
    { th: -21, z: [0.622, 0.515, 0.395, 0.275, 0.180], hw: [0.030, 0.042, 0.050, 0.046, 0.015] },
    { th: 21, z: [0.622, 0.515, 0.395, 0.275, 0.180], hw: [0.030, 0.042, 0.050, 0.046, 0.015] },
    { th: -70, z: [0.622, 0.512, 0.388, 0.252, 0.150], hw: [0.035, 0.048, 0.056, 0.050, 0.016] },
    { th: 70, z: [0.622, 0.512, 0.388, 0.252, 0.150], hw: [0.035, 0.048, 0.056, 0.050, 0.016] },
    { th: -114, z: [0.622, 0.512, 0.388, 0.270, 0.180], hw: [0.030, 0.042, 0.048, 0.042, 0.014] },
    { th: 114, z: [0.622, 0.512, 0.388, 0.270, 0.180], hw: [0.030, 0.042, 0.048, 0.042, 0.014] },
  ];
  for (const pd of petalDefs) {
    const th = (pd.th * Math.PI) / 180;
    const cs = [];
    for (let i = 0; i < pd.z.length; i++) {
      const z = pd.z[i];
      const s = overAt(z);
      const off = 0.016;
      cs.push([s.cx + (s.rx + off) * Math.cos(th), s.cy + (s.ry + off) * Math.sin(th), z]);
    }
    const wd = [-Math.sin(th), Math.cos(th), 0.12];
    ribbon(Teal, cs, pd.hw, 0.005, wd, 'dn_petal');
    const tip = cs[cs.length - 1];
    crystal(Gold, [0.013, 0.013, 0.022], [tip[0] + Math.cos(th) * 0.010, tip[1] + Math.sin(th) * 0.010, tip[2] - 0.012], null, 4, 'dn_petal_tip');
  }
  // flowing crimson back train panel
  ribbon(Crimson, [
    [0.000, 0.118, 0.616], [0.004, 0.195, 0.500], [0.008, 0.262, 0.370],
    [0.010, 0.305, 0.240], [0.010, 0.325, 0.130],
  ], [0.055, 0.080, 0.094, 0.086, 0.050], 0.006, [1, 0, 0.1], 'dn_train');
  crystal(Gold, [0.020, 0.016, 0.028], [0.010, 0.327, 0.110], null, 5, 'dn_train_tip');

  // ---- bodice, teal stomacher, collar, jeweled belt & coins ----
  ringLoft(Crimson, [
    { z: 0.605, rx: 0.126, ry: 0.102, cx: 0.004 },
    { z: 0.665, rx: 0.134, ry: 0.104, cx: 0.007 },
    { z: 0.745, rx: 0.158, ry: 0.120, cx: 0.016 },
    { z: 0.805, rx: 0.156, ry: 0.112, cx: 0.018 },
    { z: 0.842, rx: 0.096, ry: 0.080, cx: 0.016 },
  ], 12, false, 'dn_bodice');
  ribbon(Teal, [
    [0.016, -0.086, 0.842], [0.015, -0.122, 0.790], [0.012, -0.126, 0.735],
    [0.007, -0.110, 0.665], [0.004, -0.108, 0.612],
  ], [0.030, 0.036, 0.040, 0.042, 0.040], 0.006, [1, 0, 0], 'dn_stomacher');
  ringLoft(Teal, [
    { z: 0.800, rx: 0.160, ry: 0.119, cx: 0.018 },
    { z: 0.826, rx: 0.128, ry: 0.098, cx: 0.018 },
  ], 12, false, 'dn_collar');
  icoAt(Teal, [0.016, 0.013, 0.022], [0.016, -0.122, 0.782], null, 1, 'dn_pendant');
  ringLoft(Gold, [
    { z: 0.598, rx: 0.138, ry: 0.112, cx: 0.004 },
    { z: 0.632, rx: 0.144, ry: 0.116, cx: 0.005 },
    { z: 0.662, rx: 0.140, ry: 0.111, cx: 0.007 },
  ], 10, false, 'dn_belt');
  crystal(Gold, [0.034, 0.036, 0.010], [0.006, -0.120, 0.632], [Math.PI / 2, 0, 0], 6, 'dn_belt_bezel');
  crystal(Teal, [0.022, 0.024, 0.010], [0.006, -0.130, 0.632], [Math.PI / 2, 0, 0], 6, 'dn_belt_gem');
  for (const ang of [-62, -31, 0, 31, 62]) {
    const a = (ang * Math.PI) / 180;
    const cxp = 0.005 + Math.sin(a) * 0.142;
    const cyp = -Math.cos(a) * 0.116 - 0.004;
    crystal(Gold, [0.019, 0.024, 0.010], [cxp, cyp, 0.578], [Math.PI / 2, 0, 0], 4, 'dn_coin');
  }

  // ---- puff sleeves ----
  for (const sx of [-1, 1]) {
    icoAt(Crimson, [0.062, 0.058, 0.056], [0.016 + sx * 0.162, -0.004, 0.802], null, 1, 'dn_puff');
  }

  // ---- right arm (-X): curved ribbon-scimitar ----
  limb(Skin, [-0.146, -0.005, 0.802], [-0.244, -0.020, 0.704], 0.050, 0.042, 8, 'dn_uarm_r');
  limb(Skin, [-0.244, -0.020, 0.704], [-0.282, -0.098, 0.715], 0.041, 0.033, 8, 'dn_farm_r');
  icoAt(Skin, [0.044, 0.044, 0.046], [-0.288, -0.112, 0.717], null, 1, 'dn_hand_r');
  limb(Gold, [-0.184, -0.011, 0.764], [-0.200, -0.014, 0.748], 0.054, 0.052, 6, 'dn_armlet_r');
  limb(Gold, [-0.258, -0.058, 0.706], [-0.266, -0.069, 0.708], 0.044, 0.044, 6, 'dn_bangle_r1');
  limb(Gold, [-0.270, -0.079, 0.710], [-0.277, -0.089, 0.712], 0.042, 0.042, 6, 'dn_bangle_r2');

  const handR = [-0.288, -0.112, 0.717];
  const ez = new Vector([-0.30, -0.10, 0.95]).normalized();
  const gpos = new Vector(handR).add(ez.mul(0.052));
  const FM = frameMatrix([gpos.x, gpos.y, gpos.z], [ez.x, ez.y, ez.z], [1, 0, 0]);
  crystal(Blade, [0.030, 0.013, 0.014], tf(FM, 0, 0, 0.004), null, 4, 'dn_blade_root');
  diamondBlade(Blade, [
    { z: 0.012, cx: 0.000, hw: 0.024, ht: 0.011 },
    { z: 0.062, cx: 0.004, hw: 0.042, ht: 0.012 },
    { z: 0.125, cx: 0.014, hw: 0.048, ht: 0.011 },
    { z: 0.185, cx: 0.036, hw: 0.042, ht: 0.010 },
    { z: 0.232, cx: 0.070, hw: 0.028, ht: 0.008 },
    { z: 0.262, cx: 0.100, hw: 0.013, ht: 0.005 },
    { z: 0.274, cx: 0.120, hw: 0.003, ht: 0.002 },
  ], FM, 'dn_scimitar');
  boxWithM(Gold, [0.140, 0.042, 0.032], place(FM, [0, 0, -0.004]), 0.008, 'dn_guard');
  limb(Gold, tf(FM, -0.070, 0, -0.002), tf(FM, -0.094, 0, 0.030), 0.017, 0, 4, 'dn_quillon_a');
  limb(Gold, tf(FM, 0.070, 0, -0.002), tf(FM, 0.094, 0, 0.030), 0.017, 0, 4, 'dn_quillon_b');
  limb(Wine, tf(FM, 0, 0, -0.010), tf(FM, 0, 0, -0.102), 0.021, 0.018, 6, 'dn_grip');
  const pommel = tf(FM, 0, 0, -0.114);
  icoAt(Gold, [0.026, 0.026, 0.028], pommel, null, 1, 'dn_pommel');
  // teal ribbon tied to the pommel, trailing down
  ribbon(Teal, [
    [pommel[0], pommel[1] + 0.004, pommel[2] - 0.010], [-0.300, -0.080, 0.582],
    [-0.326, -0.040, 0.500], [-0.338, 0.008, 0.412], [-0.330, 0.046, 0.330],
  ], [0.016, 0.026, 0.032, 0.030, 0.020], 0.004, [-0.9, 0, 0.25], 'dn_blade_ribbon');

  // ---- left arm (+X): raised, holding an open war-fan ----
  limb(Skin, [0.190, -0.004, 0.802], [0.264, -0.010, 0.848], 0.050, 0.042, 8, 'dn_uarm_l');
  limb(Skin, [0.264, -0.010, 0.848], [0.282, -0.058, 0.912], 0.040, 0.032, 8, 'dn_farm_l');
  icoAt(Skin, [0.040, 0.040, 0.044], [0.286, -0.070, 0.922], null, 1, 'dn_hand_l');
  limb(Gold, [0.222, -0.007, 0.824], [0.236, -0.008, 0.835], 0.053, 0.051, 6, 'dn_armlet_l');
  limb(Gold, [0.274, -0.036, 0.876], [0.278, -0.045, 0.887], 0.043, 0.043, 6, 'dn_bangle_l1');
  limb(Gold, [0.279, -0.050, 0.894], [0.282, -0.056, 0.903], 0.041, 0.041, 6, 'dn_bangle_l2');

  // war-fan (teal leaf, crimson band, gold ribs & studs)
  const fanRot = [-0.10, 0.50, 0.08];
  const Ff = TRS([0.288, -0.078, 0.936], fanRot);
  const FR = Euler(fanRot, 'XYZ').to_matrix().to_4x4();
  const fanR = 0.126, fanHalf = (48 * Math.PI) / 180;
  // teal leaf
  const leafPts = [[0, 0]];
  for (let i = 0; i <= 8; i++) {
    const a = -fanHalf + (2 * fanHalf * i) / 8;
    leafPts.push([Math.sin(a) * fanR, Math.cos(a) * fanR]);
  }
  extrudePoly(Teal, leafPts, 0.008, Ff, 0, 'dn_fan_leaf');
  // crimson inner band
  const bandPts = [];
  for (let i = 0; i <= 6; i++) {
    const a = -fanHalf * 0.94 + (2 * fanHalf * 0.94 * i) / 6;
    bandPts.push([Math.sin(a) * (fanR * 0.74), Math.cos(a) * (fanR * 0.74)]);
  }
  for (let i = 6; i >= 0; i--) {
    const a = -fanHalf * 0.94 + (2 * fanHalf * 0.94 * i) / 6;
    bandPts.push([Math.sin(a) * (fanR * 0.40), Math.cos(a) * (fanR * 0.40)]);
  }
  extrudePoly(Crimson, bandPts, 0.012, Ff, 0, 'dn_fan_band');
  // gold ribs and studs
  for (const ang of [-46, -23, 0, 23, 46]) {
    const a = (ang * Math.PI) / 180;
    boxWithM(Gold, [0.011, 0.022, fanR * 1.02], Ff.matmul(TRS([Math.sin(a) * fanR * 0.5, 0, Math.cos(a) * fanR * 0.5], [0, a, 0], [1, 1, 1])), 0, 'dn_fan_rib');
    const sp = Ff.matmul(new Vector([Math.sin(a) * fanR * 0.93, -0.012, Math.cos(a) * fanR * 0.93]));
    crystal(Gold, [0.012, 0.012, 0.016], [sp.x, sp.y, sp.z], [Math.PI / 2, 0, 0], 4, 'dn_fan_stud');
  }
  crystal(Gold, [0.022, 0.022, 0.018], tf(Ff, 0, -0.010, 0), [Math.PI / 2, 0, 0], 6, 'dn_fan_rivet');

  // ---- flowing veils / sash ribbons ----
  ribbon(Teal, [
    [0.035, 0.100, 0.988], [0.105, 0.182, 0.982], [0.190, 0.252, 0.922],
    [0.255, 0.298, 0.818], [0.285, 0.318, 0.680], [0.270, 0.324, 0.530],
    [0.225, 0.320, 0.400],
  ], [0.028, 0.050, 0.070, 0.084, 0.086, 0.074, 0.050], 0.005, [
    [0.75, -0.55, 0.35], [0.90, -0.35, 0.25], [0.98, -0.05, 0.15], [0.95, 0.20, 0.20],
    [0.90, 0.35, 0.25], [0.90, 0.30, 0.30], [0.92, 0.25, 0.30],
  ], 'dn_veil_teal');
  ribbon(Wine, [
    [-0.030, 0.104, 0.984], [-0.085, 0.182, 0.940], [-0.140, 0.252, 0.850],
    [-0.175, 0.298, 0.730], [-0.180, 0.318, 0.600], [-0.160, 0.324, 0.470],
    [-0.120, 0.318, 0.360],
  ], [0.026, 0.046, 0.062, 0.074, 0.072, 0.060, 0.040], 0.005, [
    [-0.80, -0.40, 0.40], [-0.92, -0.20, 0.30], [-0.98, 0.05, 0.15], [-0.95, 0.20, 0.20],
    [-0.90, 0.30, 0.25], [-0.90, 0.30, 0.30], [-0.90, 0.25, 0.30],
  ], 'dn_veil_wine');
  // hip sash trailing on the +X/back side
  ribbon(Teal, [
    [0.110, 0.060, 0.630], [0.180, 0.112, 0.600], [0.238, 0.175, 0.532],
    [0.268, 0.232, 0.436], [0.272, 0.272, 0.326], [0.248, 0.288, 0.238],
  ], [0.028, 0.040, 0.050, 0.054, 0.048, 0.032], 0.005, [
    [0.75, -0.55, 0.35], [0.85, -0.45, 0.25], [0.92, -0.30, 0.22], [0.92, -0.15, 0.35],
    [0.92, 0.05, 0.38], [0.94, 0.10, 0.32],
  ], 'dn_hip_sash');
  crystal(Gold, [0.018, 0.014, 0.026], [0.248, 0.290, 0.222], null, 5, 'dn_hip_sash_tip');

  // ---- head, face, hair, tiara ----
  limb(Skin, [0.016, -0.005, 0.815], [0.016, -0.008, 0.868], 0.042, 0.040, 8, 'dn_neck');
  icoAt(Skin, [0.104, 0.100, 0.108], [0.016, -0.008, 0.912], null, 2, 'dn_head', true);
  icoAt(Skin, [0.012, 0.014, 0.012], [0.016, -0.108, 0.896], null, 1, 'dn_nose');
  for (const sx of [-1, 1]) {
    icoAt(Hair, [0.015, 0.010, 0.021], [0.016 + sx * 0.038, -0.098, 0.916], null, 1, 'dn_eye');
    boxAt(Hair, [0.040, 0.010, 0.009], [0.016 + sx * 0.039, -0.100, 0.946], [0, -sx * 0.16, 0], 0, 'dn_brow');
    // gold earrings with teal drops
    crystal(Gold, [0.015, 0.015, 0.017], [0.016 + sx * 0.105, -0.012, 0.898], null, 6, 'dn_earring');
    crystal(Teal, [0.012, 0.012, 0.020], [0.016 + sx * 0.107, -0.012, 0.874], null, 5, 'dn_earring_drop');
  }
  boxAt(Crimson, [0.030, 0.008, 0.009], [0.016, -0.104, 0.873], null, 0, 'dn_lips');

  // hair cap, bangs, side locks, high ponytail
  icoAt(Hair, [0.116, 0.110, 0.098], [0.012, 0.022, 0.940], null, 2, 'dn_hair', true);
  limb(Hair, [0.040, -0.058, 0.986], [0.090, -0.084, 0.940], 0.036, 0.007, 6, 'dn_bang_r');
  limb(Hair, [-0.006, -0.062, 0.990], [-0.056, -0.090, 0.944], 0.034, 0.007, 6, 'dn_bang_l');
  limb(Hair, [0.022, -0.070, 0.994], [0.036, -0.092, 0.966], 0.026, 0.006, 5, 'dn_bang_c');
  limb(Hair, [-0.086, -0.040, 0.945], [-0.104, -0.056, 0.800], 0.030, 0.010, 6, 'dn_sidelock_l');
  limb(Hair, [0.094, -0.040, 0.945], [0.114, -0.050, 0.825], 0.028, 0.010, 6, 'dn_sidelock_r');
  limb(Gold, [0.012, 0.082, 1.024], [0.014, 0.112, 1.020], 0.036, 0.032, 6, 'dn_hair_tie');
  tubePolyline(Hair, [
    [0.014, 0.116, 1.018], [0.060, 0.212, 0.995], [0.104, 0.288, 0.900], [0.118, 0.328, 0.770],
  ], [0.040, 0.044, 0.034, 0.010], 5, [0, 0, 1], 'dn_tail_a');
  tubePolyline(Hair, [
    [0.004, 0.116, 1.016], [-0.022, 0.222, 0.980], [-0.062, 0.302, 0.880], [-0.086, 0.332, 0.760],
  ], [0.036, 0.040, 0.030, 0.010], 5, [0, 0, 1], 'dn_tail_b');
  tubePolyline(Hair, [
    [0.010, 0.120, 1.012], [0.024, 0.222, 0.954], [0.034, 0.306, 0.850], [0.030, 0.346, 0.740],
  ], [0.038, 0.038, 0.028, 0.008], 5, [0, 0, 1], 'dn_tail_c');

  // golden tiara with crest, teal gems and forehead drop
  ringLoft(Gold, [
    { z: 0.952, rx: 0.114, ry: 0.108, cx: 0.012, cy: 0.012 },
    { z: 0.972, rx: 0.116, ry: 0.110, cx: 0.012, cy: 0.012 },
  ], 10, false, 'dn_tiara');
  crystal(Gold, [0.022, 0.012, 0.040], [0.016, -0.094, 0.992], null, 4, 'dn_tiara_crest');
  crystal(Teal, [0.015, 0.019, 0.010], [0.016, -0.107, 0.968], [Math.PI / 2, 0, 0], 6, 'dn_tiara_gem');
  crystal(Teal, [0.009, 0.009, 0.014], [0.016, -0.108, 0.946], null, 5, 'dn_tiara_drop');
  for (const sx of [-1, 1]) {
    limb(Gold, [0.016 + sx * 0.062, -0.085, 0.972], [0.016 + sx * 0.078, -0.081, 0.998], 0.015, 0, 4, 'dn_tiara_point');
    crystal(Teal, [0.009, 0.013, 0.008], [0.016 + sx * 0.062, -0.092, 0.961], [Math.PI / 2, 0, 0], 4, 'dn_tiara_sidegem');
  }
}

// ---------------------------------------------------------------------------
// Stage, validation, export, QA contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 16;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 3;
  scene.render.resolution_x = 480;
  scene.render.resolution_y = 480;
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
  const qaGround = C.active_object;
  qaGround.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  qaGround.data.materials.append(gm);
  ownedMats = [];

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
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.52], 55, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.58], 160, [0.72, 0.84, 1.0], 1.6);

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

async function finalizeAndExport(name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  // pre-join triangle breakdown by material for tuning feedback
  const breakdown = {};
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i];
    p.data.calc_loop_triangles();
    const k = p.data.materials[0] ? p.data.materials[0].name : 'none';
    breakdown[k] = (breakdown[k] || 0) + p.data.loop_triangles.length;
  }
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
  const height = mx[2] - mn[2];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris}) :: ${JSON.stringify(breakdown)}`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) throw new Error(`${name}: feet not grounded (minZ=${mn[2].toFixed(4)})`);
  if (height < 0.92 || height > 1.08) throw new Error(`${name}: height out of range (${height.toFixed(4)})`);
  if (mx[2] < 0.92 || mx[2] > 1.08) throw new Error(`${name}: top out of range (maxZ=${mx[2].toFixed(4)})`);
  const lim = 0.418;
  if (Math.abs(mn[0]) > lim || Math.abs(mx[0]) > lim || Math.abs(mn[1]) > lim || Math.abs(mx[1]) > lim) {
    throw new Error(`${name}: footprint out of bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    triangle_breakdown: breakdown,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +height.toFixed(3),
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

async function renderSheet(key) {
  const views = [
    { label: 'Hero 3/4', location: [1.45, -2.06, 1.30], target: [0, 0, 0.54], lens: 55 },
    { label: 'Front', location: [0, -2.62, 0.85], target: [0, 0, 0.54], lens: 55 },
    { label: 'Rear', location: [-1.36, 2.34, 1.20], target: [0, 0, 0.54], lens: 55 },
    { label: 'Tactical Top', location: [0.86, -1.48, 2.28], target: [0, 0, 0.48], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `${key} - Wave-2 Iteration QA`,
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

const BUILDERS = [
  { key: 'cleric', name: 'mini_cleric', fn: buildCleric },
  { key: 'dancer', name: 'mini_dancer', fn: buildDancer },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.name);
  const sheet = await renderSheet(b.key);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    breakdown: stats.triangle_breakdown,
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return { minis: results, scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`) };
