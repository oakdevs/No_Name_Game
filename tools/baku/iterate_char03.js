// Baku Psychoscript: Wave-2 detail/uniqueness iteration for group char03
//   assets/models/units/mini_archer_1.glb    (Border Marksman, infantry 0.92..1.08)
//   assets/models/units/mini_knight_boss.glb (Captain Vael, boss 1.10..1.22)
// plus 4-angle Cycles QA sheets /tmp/baku_qa/iterate_<key>.png.
//
// Run (must be wrapped in the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     session="ds-baku-iter-char03"
//     trap "$HOME/.local/bin/ba --session $session session.shutdown >/dev/null 2>&1 || true" EXIT
//     $HOME/.local/bin/ba --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_char03.js'
//
// Outputs: single joined multi-material mesh per GLB, <= 2800 tris, <= 7 mats,
// faces -Y, feet Z=0, footprint within +-0.42.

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

// Mirror helper for polygon points across local X.
const mirrorX = (pts) => pts.map((p) => [-p[0], p[1]]);
// Uniform scale of 2D polygon about a pivot.
const scalePoly = (pts, s, px, pz) => pts.map((p) => [px + (p[0] - px) * s, pz + (p[1] - pz) * s]);

// ===========================================================================
// 1. archer_1 — "Border Marksman": weathered border-watch ranger.
//    Deep-green hood + two-tone layered mantle/cape with sage trim, laced
//    leather jerkin, pouches + powder horn, copper hair/focused face, hood
//    arrow badge, wrapped yew longbow with brass nocks/string, leather quiver
//    with mixed fletching + brass spyglass.
// ===========================================================================

function buildArcher1() {
  const Green = makeMat('ArGreen', '#1f4e32', 0.82, 0.0);
  const Sage = makeMat('ArSage', '#6b8a4a', 0.78, 0.0);
  const Leather = makeMat('ArLeather', '#8b5c33', 0.72, 0.0);
  const Dark = makeMat('ArDark', '#2b2119', 0.86, 0.0);
  const Skin = makeMat('ArSkin', '#dfa982', 0.62, 0.0);
  const Hair = makeMat('ArHair', '#a4522b', 0.70, 0.0);
  const Brass = makeMat('ArBrass', '#cfa24b', 0.32, 0.78);

  // --- Boots & lean legs ---------------------------------------------------
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.125, 0.235, 0.092], [sx * 0.10, -0.045, 0.046], [0, 0, sx * 0.07], 0.024, 'b1_boot');
    icoAt(Leather, [0.058, 0.062, 0.046], [sx * 0.104, -0.139, 0.048], null, 1, 'b1_toecap');
    limb(Leather, [sx * 0.10, -0.005, 0.085], [sx * 0.10, 0.0, 0.30], 0.064, 0.076, 7, 'b1_bootshaft', { smooth: true });
    // folded cuff
    ringLoft(Dark, [
      { z: 0.282, rx: 0.094, ry: 0.092, cx: sx * 0.10 },
      { z: 0.318, rx: 0.099, ry: 0.097, cx: sx * 0.10 },
      { z: 0.345, rx: 0.082, ry: 0.080, cx: sx * 0.10 },
    ], 7, false, 'b1_bootcuff');
    limb(Green, [sx * 0.09, 0.005, 0.445], [sx * 0.10, 0.0, 0.315], 0.080, 0.068, 7, 'b1_thigh', { smooth: true });
    icoAt(Leather, [0.05, 0.032, 0.046], [sx * 0.10, -0.076, 0.338], null, 1, 'b1_kneepad');
  }

  // --- Tunic skirt / leather jerkin / belt ---------------------------------
  ringLoft(Green, [
    { z: 0.365, rx: 0.185, ry: 0.135 },
    { z: 0.43, rx: 0.17, ry: 0.122 },
    { z: 0.50, rx: 0.155, ry: 0.108 },
    { z: 0.54, rx: 0.15, ry: 0.105 },
  ], 10, false, 'b1_skirt');
  ringLoft(Sage, [
    { z: 0.352, rx: 0.19, ry: 0.14 },
    { z: 0.392, rx: 0.184, ry: 0.134 },
  ], 10, false, 'b1_skirt_hem');
  ringLoft(Leather, [
    { z: 0.51, rx: 0.152, ry: 0.11 },
    { z: 0.61, rx: 0.17, ry: 0.124 },
    { z: 0.715, rx: 0.185, ry: 0.133 },
    { z: 0.80, rx: 0.098, ry: 0.085 },
  ], 10, false, 'b1_jerkin');
  ringLoft(Dark, [
    { z: 0.52, rx: 0.158, ry: 0.115 },
    { z: 0.566, rx: 0.163, ry: 0.12 },
  ], 10, false, 'b1_belt');
  extrudePoly(Brass, [[-0.036, 0.03], [0.036, 0.03], [0.036, -0.028], [0, -0.042], [-0.036, -0.028]],
    0.026, TRS([0, -0.132, 0.543], null, null), 0, 'b1_buckle');
  // baldric + buckle
  beam(Dark, [0.128, -0.13, 0.765], [-0.138, -0.108, 0.53], 0.044, 0.024, 0, 'b1_baldric');
  icoAt(Brass, [0.024, 0.014, 0.024], [-0.02, -0.138, 0.64], null, 1, 'b1_baldric_buckle');
  // front tabard flap + sage trim + brass arrowhead badge
  boxAt(Green, [0.13, 0.026, 0.215], [0, -0.126, 0.432], [-0.12, 0, 0], 0.01, 'b1_frontflap');
  boxAt(Sage, [0.136, 0.026, 0.03], [0, -0.151, 0.343], [-0.12, 0, 0], 0, 'b1_flap_trim');
  const arrowBadge = [
    [0, 0.032], [0.024, -0.012], [0.008, -0.006], [0.008, -0.028], [-0.008, -0.028], [-0.008, -0.006], [-0.024, -0.012],
  ];
  extrudePoly(Brass, arrowBadge, 0.014, TRS([0, -0.156, 0.442], [-0.12, 0, 0], null), 0, 'b1_flap_badge');

  // --- Belt pouches + powder horn ------------------------------------------
  boxAt(Leather, [0.072, 0.06, 0.082], [-0.148, -0.082, 0.497], [0.04, 0.1, -0.38], 0.016, 'b1_pouch_r');
  boxAt(Dark, [0.076, 0.064, 0.03], [-0.148, -0.088, 0.53], [0.04, 0.1, -0.38], 0, 'b1_pouchflap_r');
  icoAt(Brass, [0.014, 0.011, 0.014], [-0.157, -0.121, 0.514], null, 1, 'b1_pouchstud_r');
  boxAt(Leather, [0.066, 0.055, 0.076], [0.152, -0.062, 0.497], [0, 0, 0.42], 0.014, 'b1_pouch_l');
  boxAt(Dark, [0.07, 0.06, 0.028], [0.152, -0.068, 0.528], [0, 0, 0.42], 0, 'b1_pouchflap_l');
  icoAt(Brass, [0.013, 0.011, 0.013], [0.176, -0.082, 0.512], null, 1, 'b1_pouchstud_l');
  // hunting horn at the right hip (curved, brass mouth rim)
  tubePolyline(Leather, [
    [-0.17, 0.04, 0.545], [-0.205, 0.035, 0.495], [-0.23, 0.05, 0.44], [-0.228, 0.082, 0.392],
  ], [0.02, 0.03, 0.042, 0.056], 6, [0, 1, 0], 'b1_horn', true);
  limb(Brass, [-0.228, 0.082, 0.392], [-0.226, 0.096, 0.371], 0.06, 0.064, 6, 'b1_horn_rim');

  // --- Two-tone layered cape + mantle --------------------------------------
  ribbon(Green, [
    [0.0, 0.105, 0.79],
    [0.012, 0.16, 0.67],
    [0.03, 0.215, 0.52],
    [0.05, 0.255, 0.37],
    [0.068, 0.275, 0.255],
    [0.075, 0.272, 0.165],
  ], [0.18, 0.215, 0.235, 0.24, 0.225, 0.205], 0.013, [1, 0, 0], 'b1_cloak');
  ribbon(Sage, [
    [0.0725, 0.274, 0.19],
    [0.0745, 0.2725, 0.166],
  ], [0.213, 0.209], 0.016, [1, 0, 0], 'b1_cloak_hem');
  ringLoft(Sage, [
    { z: 0.672, rx: 0.238, ry: 0.169 },
    { z: 0.71, rx: 0.243, ry: 0.172 },
    { z: 0.74, rx: 0.228, ry: 0.16 },
  ], 10, false, 'b1_capelet_sage');
  ringLoft(Green, [
    { z: 0.715, rx: 0.229, ry: 0.162 },
    { z: 0.768, rx: 0.208, ry: 0.149 },
    { z: 0.825, rx: 0.098, ry: 0.09 },
  ], 10, false, 'b1_mantle');
  icoAt(Brass, [0.036, 0.024, 0.036], [0, -0.153, 0.762], null, 1, 'b1_clasp');

  // --- Hood, face, copper hair, hood badge ---------------------------------
  limb(Skin, [0, 0, 0.79], [0, -0.015, 0.862], 0.05, 0.047, 7, 'b1_neck', { smooth: true });
  icoAt(Green, [0.15, 0.143, 0.152], [0, 0.038, 0.90], null, 2, 'b1_hood', true);
  limb(Green, [0, 0.12, 0.955], [0.02, 0.25, 0.905], 0.078, 0.008, 6, 'b1_hoodpeak', { smooth: true });
  boxAt(Green, [0.205, 0.058, 0.052], [0, -0.092, 0.968], [-0.34, 0, 0], 0.018, 'b1_hoodbrow');
  for (const sx of [-1, 1]) {
    boxAt(Green, [0.045, 0.058, 0.152], [sx * 0.104, -0.064, 0.876], [0.05, sx * 0.10, sx * 0.12], 0.016, 'b1_hoodcheek');
  }
  // Border Watch arrowhead badge pinned to the hood brow
  extrudePoly(Brass, arrowBadge.map((p) => [p[0] * 0.92, p[1] * 0.92]), 0.014, TRS([0, -0.13, 0.982], [-0.32, 0, 0], null), 0, 'b1_hood_badge');
  icoAt(Skin, [0.099, 0.097, 0.108], [0, -0.044, 0.873], null, 2, 'b1_face', true);
  icoAt(Skin, [0.019, 0.022, 0.024], [0, -0.142, 0.868], null, 1, 'b1_nose');
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.0145, 0.010, 0.018], [sx * 0.037, -0.131, 0.885], null, 1, 'b1_eye');
    boxAt(Dark, [0.049, 0.014, 0.012], [sx * 0.039, -0.142, 0.906], [0, -sx * 0.30, 0], 0, 'b1_brow');
  }
  boxAt(Dark, [0.034, 0.012, 0.008], [0, -0.134, 0.832], [0.18, 0, 0], 0, 'b1_mouth');
  // copper fringe strands under the hood
  limb(Hair, [-0.062, -0.102, 0.947], [-0.080, -0.132, 0.906], 0.032, 0.007, 5, 'b1_bang_1');
  limb(Hair, [-0.016, -0.108, 0.950], [-0.022, -0.138, 0.912], 0.032, 0.007, 5, 'b1_bang_2');
  limb(Hair, [0.036, -0.105, 0.948], [0.050, -0.136, 0.907], 0.032, 0.007, 5, 'b1_bang_3');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.102, -0.072, 0.888], [sx * 0.114, -0.064, 0.802], 0.026, 0.011, 5, 'b1_sidelock');
  }

  // --- Right arm (-X): drawing an arrow across the chest -------------------
  const rSh = [-0.205, 0.0, 0.752];
  const rEl = [-0.257, -0.05, 0.648];
  const rHand = [-0.147, -0.207, 0.64];
  limb(Green, rSh, rEl, 0.062, 0.052, 7, 'b1_uarm_r', { smooth: true });
  icoAt(Sage, [0.06, 0.058, 0.058], rSh, null, 1, 'b1_shoulder_r');
  icoAt(Leather, [0.05, 0.048, 0.05], rEl, null, 1, 'b1_elbow_r');
  limb(Leather, rEl, rHand, 0.055, 0.047, 7, 'b1_farm_r', { smooth: true });
  limb(Dark, lerp3(rEl, rHand, 0.56), lerp3(rEl, rHand, 0.86), 0.054, 0.05, 7, 'b1_bracer_r', { smooth: true });
  icoAt(Skin, [0.044, 0.046, 0.044], [rHand[0], rHand[1] - 0.01, rHand[2]], null, 1, 'b1_hand_r');
  const aNock = [-0.208, -0.128, 0.807];
  const aTip = [-0.086, -0.292, 0.482];
  limb(Leather, aNock, aTip, 0.010, 0.010, 5, 'b1_arrow_shaft');
  limb(Brass, lerp3(aNock, aTip, 0.87), lerp3(aNock, aTip, 1.09), 0.026, 0.003, 4, 'b1_arrowhead');
  beam(Sage, lerp3(aNock, aTip, 0.02), lerp3(aNock, aTip, 0.22), 0.062, 0.013, 0, 'b1_fletch_a', [1, 0, 0]);
  beam(Sage, lerp3(aNock, aTip, 0.02), lerp3(aNock, aTip, 0.22), 0.062, 0.013, 0, 'b1_fletch_b', [0, 0, 1]);
  limb(Dark, lerp3(aNock, aTip, 0.235), lerp3(aNock, aTip, 0.29), 0.014, 0.014, 4, 'b1_fletch_bind');

  // --- Left arm (+X): holding the longbow ----------------------------------
  const bx = 0.246, gy = -0.206;
  const lSh = [0.205, 0.0, 0.752];
  const lEl = [0.264, -0.065, 0.665];
  const lHand = [0.236, -0.208, 0.62];
  limb(Green, lSh, lEl, 0.062, 0.052, 7, 'b1_uarm_l', { smooth: true });
  icoAt(Sage, [0.06, 0.058, 0.058], lSh, null, 1, 'b1_shoulder_l');
  icoAt(Leather, [0.05, 0.048, 0.05], lEl, null, 1, 'b1_elbow_l');
  limb(Leather, lEl, lHand, 0.055, 0.047, 7, 'b1_farm_l', { smooth: true });
  limb(Dark, lerp3(lEl, lHand, 0.56), lerp3(lEl, lHand, 0.86), 0.054, 0.05, 7, 'b1_bracer_l', { smooth: true });
  icoAt(Skin, [0.044, 0.046, 0.044], [lHand[0], lHand[1] - 0.01, lHand[2]], null, 1, 'b1_hand_l');

  // --- Yew longbow: recurve limbs, brass nocks, grip wraps, tassel ---------
  const bowPts = [
    [bx, gy + 0.072, 0.135],
    [bx, gy + 0.030, 0.225],
    [bx, gy + 0.000, 0.365],
    [bx, gy - 0.016, 0.505],
    [bx, gy - 0.020, 0.625],
    [bx, gy - 0.016, 0.745],
    [bx, gy + 0.000, 0.875],
    [bx, gy + 0.030, 0.965],
    [bx, gy + 0.072, 1.028],
  ];
  tubePolyline(Leather, bowPts, [0.011, 0.017, 0.023, 0.027, 0.029, 0.027, 0.023, 0.017, 0.011],
    5, [1, 0, 0], 'b1_bow', true);
  limb(Brass, bowPts[0], [bx, gy + 0.082, 0.108], 0.015, 0.006, 5, 'b1_bow_nock_b');
  limb(Brass, bowPts[8], [bx, gy + 0.082, 1.052], 0.015, 0.006, 5, 'b1_bow_nock_t');
  beam(Sage, [bx, gy + 0.079, 1.040], [bx, gy + 0.079, 0.120], 0.007, 0.007, 0, 'b1_bowstring');
  // leather grip + brass ferrules
  limb(Dark, [bx, gy - 0.0195, 0.578], [bx, gy - 0.0195, 0.672], 0.0315, 0.0315, 6, 'b1_bow_grip');
  limb(Brass, [bx, gy - 0.018, 0.560], [bx, gy - 0.0185, 0.580], 0.033, 0.033, 5, 'b1_bow_ferrule_b');
  limb(Brass, [bx, gy - 0.0185, 0.670], [bx, gy - 0.018, 0.690], 0.033, 0.033, 5, 'b1_bow_ferrule_t');
  // limb wraps
  limb(Dark, [bx, gy + 0.0167, 0.287], [bx, gy + 0.0091, 0.325], 0.0225, 0.0225, 6, 'b1_bow_wrap_b');
  limb(Dark, [bx, gy + 0.0083, 0.900], [bx, gy + 0.0190, 0.932], 0.0235, 0.0235, 6, 'b1_bow_wrap_t');
  // brass limb stud + sage tassel
  icoAt(Brass, [0.022, 0.014, 0.030], [bx, gy - 0.033, 0.805], null, 1, 'b1_bow_stud');
  limb(Dark, [bx - 0.002, gy - 0.001, 0.862], [bx + 0.002, gy + 0.001, 0.877], 0.0265, 0.0265, 5, 'b1_bow_tieknot');
  boxAt(Sage, [0.024, 0.010, 0.09], [bx + 0.026, gy + 0.012, 0.812], [0.12, 0.25, 0.32], 0, 'b1_bow_tassel_a');
  boxAt(Green, [0.022, 0.010, 0.07], [bx + 0.038, gy + 0.022, 0.84], [0.10, 0.30, 0.50], 0, 'b1_bow_tassel_b');

  // --- Quiver on top of the cape, mixed arrows + brass spyglass ------------
  const qBot = [-0.09, 0.30, 0.50];
  const qTop = [-0.175, 0.215, 0.80];
  const qd = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const qp = (t) => lerp3(qBot, qTop, t);
  limb(Dark, qBot, qTop, 0.05, 0.06, 8, 'b1_quiver', { smooth: true });
  limb(Brass, qBot, [qBot[0] - qd.x * 0.04, qBot[1] - qd.y * 0.04, qBot[2] - qd.z * 0.04], 0.052, 0.04, 6, 'b1_quiver_tip');
  limb(Leather, qp(0.36), qp(0.46), 0.063, 0.064, 6, 'b1_quiver_band');
  limb(Sage, qp(0.105), qp(0.165), 0.0645, 0.0655, 6, 'b1_quiver_trim');
  limb(Brass, qp(-0.015), qp(0.055), 0.0655, 0.065, 6, 'b1_quiver_rim');
  const qOffs = [[-0.028, -0.008], [0.022, 0.012], [-0.004, -0.03], [0.03, -0.022]];
  const qCols = [Sage, Green, Sage, Green];
  for (let i = 0; i < qOffs.length; i++) {
    const off = qOffs[i];
    const base = [qTop[0] + off[0], qTop[1] + off[1], qTop[2]];
    const s = [base[0] - qd.x * 0.03, base[1] - qd.y * 0.03, base[2] - qd.z * 0.03];
    const e = [base[0] + qd.x * 0.165, base[1] + qd.y * 0.165, base[2] + qd.z * 0.165];
    const f = [base[0] + qd.x * 0.075, base[1] + qd.y * 0.075, base[2] + qd.z * 0.075];
    limb(Leather, s, e, 0.007, 0.007, 4, 'b1_qarrow');
    limb(qCols[i], f, e, 0.018, 0.021, 4, 'b1_qfletch');
  }
  // brass spyglass lashed to the quiver's outer flank
  limb(Brass, [-0.176, 0.330, 0.545], [-0.183, 0.320, 0.580], 0.032, 0.031, 6, 'b1_glass_eye');
  limb(Leather, [-0.183, 0.320, 0.574], [-0.205, 0.288, 0.662], 0.028, 0.027, 6, 'b1_glass_body');
  limb(Brass, [-0.205, 0.288, 0.658], [-0.222, 0.266, 0.752], 0.024, 0.026, 6, 'b1_glass_tube');
  limb(Brass, [-0.2195, 0.269, 0.734], [-0.2225, 0.264, 0.760], 0.030, 0.031, 6, 'b1_glass_rim');
}

// ===========================================================================
// 2. knight_boss — "Captain Vael": imposing boss commander.
//    Dark-steel / royal-blue plate with gold filigree, crimson layered mantle
//    + cape with gold hem, blue under-capelet, winged + crowned helm with
//    flowing two-tail crimson plume, crown-emblem tower shield, winged gold
//    collar heavy lance with blue/gold pennon, blue/gold side tassets.
// ===========================================================================

function buildKnightBoss() {
  const Steel = makeMat('VaelSteel', '#34435b', 0.38, 0.80);
  const SteelLt = makeMat('VaelSteelLt', '#a8b9cd', 0.27, 0.88);
  const Blue = makeMat('VaelBlue', '#1d3c7c', 0.62, 0.0);
  const Crimson = makeMat('VaelCrimson', '#a8202f', 0.62, 0.0);
  const Gold = makeMat('VaelGold', '#e2b24c', 0.30, 0.82);
  const Dark = makeMat('VaelDark', '#15181f', 0.60, 0.20);
  const Skin = makeMat('VaelSkin', '#cf946c', 0.62, 0.0);

  // --- Sabatons, greaves, blue-gem knees, cuisses --------------------------
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.18, 0.285, 0.13], [sx * 0.13, -0.05, 0.065], null, dTaperBot(0.9, 0.92), 0.03, 'kb_boot');
    shapeAt(SteelLt, [0.15, 0.10, 0.078], [sx * 0.133, -0.158, 0.056], null, dTaperTop(0.82, 0.85), 0.022, 'kb_toe');
    shapeAt(SteelLt, [0.152, 0.175, 0.255], [sx * 0.128, -0.004, 0.24], null, dTaperBot(0.84, 0.84), 0.028, 'kb_greave');
    icoAt(Gold, [0.088, 0.082, 0.08], [sx * 0.128, -0.072, 0.378], null, 1, 'kb_knee');
    icoAt(Blue, [0.05, 0.04, 0.05], [sx * 0.128, -0.14, 0.378], null, 1, 'kb_kneegem');
    limb(Steel, [sx * 0.126, 0.0, 0.62], [sx * 0.128, 0.0, 0.37], 0.098, 0.086, 6, 'kb_thigh', { smooth: true });
  }

  // --- Fauld, belt, buckle, front tabard with crown ------------------------
  ringLoft(Steel, [
    { z: 0.50, rx: 0.24, ry: 0.172 },
    { z: 0.57, rx: 0.232, ry: 0.168 },
    { z: 0.64, rx: 0.202, ry: 0.152 },
    { z: 0.68, rx: 0.18, ry: 0.14 },
  ], 10, false, 'kb_fauld');
  ringLoft(Dark, [
    { z: 0.628, rx: 0.208, ry: 0.168 },
    { z: 0.676, rx: 0.202, ry: 0.162 },
  ], 8, false, 'kb_belt');
  extrudePoly(Gold, [[-0.046, 0.042], [0.046, 0.042], [0.046, -0.022], [0, -0.052], [-0.046, -0.022]],
    0.03, TRS([0, -0.178, 0.65], null, null), 0, 'kb_buckle');
  icoAt(Crimson, [0.024, 0.016, 0.028], [0, -0.198, 0.652], null, 1, 'kb_buckle_gem');
  boxAt(Blue, [0.25, 0.036, 0.36], [0, -0.184, 0.472], [-0.05, 0, 0], 0.012, 'kb_tabard_f');
  boxAt(Gold, [0.256, 0.042, 0.03], [0, -0.198, 0.315], [-0.05, 0, 0], 0, 'kb_tabtrim_f');

  // --- Ornate blue/gold side tassets ---------------------------------------
  const tassetRim = [[-0.108, 0.115], [0.108, 0.115], [0.118, -0.005], [0, -0.14], [-0.118, -0.005]];
  const tassetDia = [[0, 0.06], [0.048, 0.0], [0, -0.062], [-0.048, 0.0]];
  for (const sx of [-1, 1]) {
    const Mt = TRS([sx * 0.238, -0.015, 0.468], [0, 0, sx * Math.PI / 2], null);
    extrudePoly(Gold, tassetRim, 0.032, Mt, 0, 'kb_tasset_rim');
    extrudePoly(Blue, scalePoly(tassetRim, 0.8, 0, 0.005), 0.024, Mt.matmul(TRS([0, -0.018, 0], null, null)), 0, 'kb_tasset_field');
    extrudePoly(Gold, tassetDia, 0.014, Mt.matmul(TRS([0, -0.034, 0.0], null, null)), 0, 'kb_tasset_dia');
  }

  // --- Layered cape: crimson cape + gold hem, blue under-capelet, crimson
  //     mantle with gold trim, diamond clasps + chain ------------------------
  ribbon(Crimson, [
    [0.0, 0.13, 0.94],
    [0.0, 0.20, 0.80],
    [0.012, 0.255, 0.62],
    [0.025, 0.288, 0.44],
    [0.04, 0.30, 0.29],
    [0.045, 0.295, 0.175],
  ], [0.20, 0.255, 0.28, 0.285, 0.265, 0.24], 0.015, [1, 0, 0], 'kb_cape');
  ribbon(Gold, [
    [0.0435, 0.299, 0.205],
    [0.045, 0.2945, 0.172],
  ], [0.256, 0.243], 0.018, [1, 0, 0], 'kb_cape_hem');
  ringLoft(Blue, [
    { z: 0.775, rx: 0.335, ry: 0.195, cy: -0.035 },
    { z: 0.856, rx: 0.30, ry: 0.178, cy: -0.03 },
  ], 10, false, 'kb_capelet_blue');
  ringLoft(Crimson, [
    { z: 0.85, rx: 0.325, ry: 0.225 },
    { z: 0.895, rx: 0.305, ry: 0.214 },
    { z: 0.928, rx: 0.232, ry: 0.18 },
    { z: 0.952, rx: 0.15, ry: 0.128 },
  ], 10, false, 'kb_mantle');
  ringLoft(Gold, [
    { z: 0.842, rx: 0.33, ry: 0.229 },
    { z: 0.868, rx: 0.322, ry: 0.223 },
  ], 8, false, 'kb_mantle_trim');
  const claspE = [[0, 0.04], [0.03, 0], [0, -0.04], [-0.03, 0]];
  for (const sx of [-1, 1]) {
    extrudePoly(Gold, claspE, 0.024, TRS([sx * 0.155, -0.2, 0.93], null, null), 0, 'kb_clasp');
  }
  beam(Gold, [-0.14, -0.222, 0.905], [0.14, -0.222, 0.905], 0.014, 0.014, 0, 'kb_chain');

  // --- Cuirass with chest plate, gold band, emblem + filigree, gorget ------
  ringLoft(Steel, [
    { z: 0.66, rx: 0.20, ry: 0.154 },
    { z: 0.75, rx: 0.242, ry: 0.182 },
    { z: 0.86, rx: 0.282, ry: 0.195 },
    { z: 0.935, rx: 0.24, ry: 0.174 },
    { z: 0.965, rx: 0.125, ry: 0.108 },
  ], 10, false, 'kb_cuirass');
  shapeAt(SteelLt, [0.27, 0.06, 0.185], [0, -0.18, 0.825], [0.10, 0, 0], dTaperBot(0.66, 1), 0.02, 'kb_chestplate');
  boxAt(Gold, [0.252, 0.036, 0.036], [0, -0.198, 0.732], [0.05, 0, 0], 0, 'kb_chestband');
  icoAt(Gold, [0.05, 0.028, 0.06], [0, -0.228, 0.818], null, 1, 'kb_emblem');
  icoAt(Crimson, [0.027, 0.018, 0.033], [0, -0.25, 0.818], null, 1, 'kb_emblem_gem');
  beam(Gold, [0.032, -0.228, 0.842], [0.116, -0.214, 0.882], 0.024, 0.018, 0, 'kb_filigree_l');
  beam(Gold, [-0.032, -0.228, 0.842], [-0.116, -0.214, 0.882], 0.024, 0.018, 0, 'kb_filigree_r');
  ringLoft(Gold, [
    { z: 0.955, rx: 0.152, ry: 0.13 },
    { z: 0.99, rx: 0.118, ry: 0.104 },
  ], 8, false, 'kb_gorget');

  // --- Ornate three-tier pauldrons -----------------------------------------
  const pdDia = [[0, 0.036], [0.03, 0], [0, -0.036], [-0.03, 0]];
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.238, 0.29, 0.17], [sx * 0.262, 0.0, 0.928], [0, sx * 0.16, 0], dTaperBot(0.80, 0.84), 0.04, 'kb_pauldron');
    shapeAt(SteelLt, [0.175, 0.255, 0.085], [sx * 0.298, 0.0, 1.0], [0, sx * 0.26, 0], dTaperBot(0.85, 0.9), 0.026, 'kb_pauldron_cap');
    shapeAt(Blue, [0.19, 0.255, 0.08], [sx * 0.297, 0.0, 0.845], [0, sx * 0.42, 0], dTaperBot(0.86, 0.88), 0.024, 'kb_pauldron_lame');
    beam(Gold, [sx * 0.281, -0.118, 0.808], [sx * 0.281, 0.118, 0.808], 0.028, 0.024, 0, 'kb_pauldron_rim');
    beam(Gold, [sx * 0.309, -0.115, 1.046], [sx * 0.309, 0.115, 1.046], 0.03, 0.028, 0, 'kb_pauldron_crest');
    extrudePoly(Gold, pdDia, 0.022, TRS([sx * 0.376, -0.01, 0.93], [0, 0, sx * Math.PI / 2], null), 0, 'kb_pauldron_dia');
  }

  // --- Left arm (+X) + tower shield ----------------------------------------
  limb(Steel, [0.255, 0, 0.86], [0.325, -0.05, 0.76], 0.10, 0.088, 8, 'kb_uarm_l', { smooth: true });
  icoAt(SteelLt, [0.066, 0.064, 0.066], [0.325, -0.05, 0.76], null, 1, 'kb_elbow_l');
  limb(SteelLt, [0.325, -0.05, 0.76], [0.262, -0.222, 0.752], 0.088, 0.076, 8, 'kb_vambrace_l', { smooth: true });
  boxAt(Steel, [0.085, 0.09, 0.088], [0.255, -0.225, 0.75], null, 0, 'kb_hand_l');

  const SM = TRS([0.244, -0.262, 0.728], [-0.05, 0, -0.07], null);
  const shLocal = (mat, pts, thick, y, bevel, name) =>
    extrudePoly(mat, pts, thick, SM.matmul(TRS([0, y, 0], null, null)), bevel, name);
  const towerPts = [
    [0.0, -0.35], [0.098, -0.285], [0.150, -0.18], [0.156, 0.175], [0.118, 0.30],
    [-0.118, 0.30], [-0.156, 0.175], [-0.150, -0.18], [-0.098, -0.285],
  ];
  shLocal(Gold, towerPts, 0.055, 0, 0, 'kb_sh_rim');
  shLocal(Blue, towerPts.map((p) => [p[0] * 0.80, p[1] * 0.82]), 0.03, -0.036, 0, 'kb_sh_field');
  // ornate 3-point crown with base band
  shLocal(Gold, [
    [-0.086, 0.13], [-0.088, 0.214], [-0.047, 0.186], [0, 0.242], [0.047, 0.186], [0.088, 0.214],
    [0.086, 0.13], [0.058, 0.113], [-0.058, 0.113],
  ], 0.02, -0.058, 0, 'kb_sh_crown');
  shLocal(Gold, [[0, 0.095], [0.055, 0.0], [0, -0.075], [-0.055, 0.0]], 0.018, -0.058, 0, 'kb_sh_diamond');
  icoAt(Crimson, [0.022, 0.014, 0.028], tf(SM, [0, -0.072, 0.008]), null, 1, 'kb_sh_gem');
  shLocal(Gold, [[-0.02, -0.085], [0.02, -0.085], [0.02, -0.20], [0, -0.25], [-0.02, -0.20]], 0.018, -0.058, 0, 'kb_sh_spine');
  const flourish = [[0.098, 0.118], [0.134, 0.082], [0.122, 0.042], [0.106, 0.072], [0.094, 0.094]];
  shLocal(Gold, flourish, 0.018, -0.058, 0, 'kb_sh_flourish_l');
  shLocal(Gold, mirrorX(flourish), 0.018, -0.058, 0, 'kb_sh_flourish_r');
  for (const rp of [[-0.098, 0.212], [0.098, 0.212]]) {
    icoAt(SteelLt, [0.018, 0.018, 0.018], tf(SM, [rp[0], -0.056, rp[1]]), null, 1, 'kb_sh_rivet');
  }

  // --- Right arm (-X) + ornate heavy lance ---------------------------------
  const lButt = [-0.305, -0.145, 0.085];
  const lTop = [-0.272, -0.145, 1.115];
  const lp = (t) => lerp3(lButt, lTop, t);
  const ldir = new Vector(lTop).sub(new Vector(lButt)).normalized();
  limb(Dark, lButt, lTop, 0.026, 0.023, 8, 'kb_lance_shaft', { smooth: true });
  limb(Gold, [lButt[0] - ldir.x * 0.042, lButt[1] - ldir.y * 0.042, lButt[2] - ldir.z * 0.042], lButt, 0.02, 0.036, 6, 'kb_lance_butt');
  limb(Gold, lp(0.47), lp(0.515), 0.031, 0.031, 6, 'kb_lance_band_m');
  limb(Gold, lp(0.755), lp(0.825), 0.034, 0.082, 6, 'kb_lance_vamplate');
  // winged gold collar under the head
  extrudePoly(Gold, [
    [-0.078, 0.026], [-0.04, 0.006], [-0.018, -0.02], [0, -0.052], [0.018, -0.02], [0.04, 0.006],
    [0.078, 0.026], [0.042, 0.03], [0, 0.014], [-0.042, 0.03],
  ], 0.032, TRS(lp(0.932), null, null), 0, 'kb_lance_collar');
  diamondBlade(SteelLt, [
    { z: 0, hw: 0.058, ht: 0.024 }, { z: 0.028, hw: 0.066, ht: 0.024 },
    { z: 0.060, hw: 0.030, ht: 0.016 }, { z: 0.097, hw: 0.004, ht: 0.004 },
  ], TRS(lTop, null, null), 'kb_lance_blade');
  // blue swallowtail pennon with gold border streaming outward (-X)
  const penPts = [[0.014, 1.072], [-0.06, 1.068], [-0.13, 1.04], [-0.095, 1.005], [-0.128, 0.962], [-0.05, 0.962], [0.014, 0.932]];
  extrudePoly(Gold, penPts, 0.01, TRS([lTop[0], -0.17, 0], null, null), 0, 'kb_pennon_rim');
  extrudePoly(Blue, scalePoly(penPts, 0.8, -0.03, 1.0), 0.008, TRS([lTop[0], -0.18, 0], null, null), 0, 'kb_pennon_field');
  const lAtHand = lp(0.685);
  limb(Steel, [-0.256, 0, 0.86], [-0.315, -0.045, 0.758], 0.10, 0.088, 8, 'kb_uarm_r', { smooth: true });
  icoAt(SteelLt, [0.066, 0.064, 0.066], [-0.315, -0.045, 0.758], null, 1, 'kb_elbow_r');
  limb(SteelLt, [-0.315, -0.045, 0.758], [lAtHand[0] + 0.01, lAtHand[1] + 0.05, lAtHand[2]], 0.088, 0.076, 8, 'kb_vambrace_r', { smooth: true });
  shapeAt(Steel, [0.09, 0.094, 0.09], [lAtHand[0], lAtHand[1], lAtHand[2]], null, null, 0.02, 'kb_hand_r');

  // --- Head: stern face, goatee, winged + crowned helm, two-tail plume ----
  icoAt(Skin, [0.11, 0.106, 0.112], [0, -0.046, 1.006], null, 2, 'kb_face', true);
  icoAt(Skin, [0.021, 0.025, 0.028], [0, -0.154, 1.004], null, 1, 'kb_nose');
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.017, 0.011, 0.0195], [sx * 0.043, -0.141, 1.024], null, 1, 'kb_eye');
    boxAt(Dark, [0.058, 0.015, 0.017], [sx * 0.045, -0.147, 1.043], [0, -sx * 0.28, 0], 0, 'kb_brow');
  }
  icoAt(Dark, [0.062, 0.03, 0.032], [0, -0.141, 0.958], null, 1, 'kb_beard');
  icoAt(Steel, [0.156, 0.162, 0.105], [0, 0.02, 1.064], null, 2, 'kb_helmdome', true);
  // angular steel cheek guards (extruded plates pulled back behind the face)
  const cheek = [[-0.038, 0.07], [0.05, 0.07], [0.056, 0.0], [0.02, -0.075], [-0.025, -0.075], [-0.044, -0.01]];
  for (const sx of [-1, 1]) {
    extrudePoly(Steel, cheek, 0.036, TRS([sx * 0.112, -0.07, 1.002], [0, 0, sx * Math.PI / 2], null), 0, 'kb_cheekguard');
  }
  ringLoft(Gold, [
    { z: 1.058, rx: 0.162, ry: 0.176, cy: 0.018 },
    { z: 1.085, rx: 0.159, ry: 0.172, cy: 0.018 },
  ], 10, false, 'kb_browband');
  // five-point crown circlet rising from the gold brow band
  for (const a of [-0.95, -0.475, 0, 0.475, 0.95]) {
    const cx = Math.sin(a) * 0.153;
    const cy = 0.018 - Math.cos(a) * 0.166;
    const h = 0.022 + 0.062 * Math.cos(a);
    limb(Gold, [cx, cy, 1.072], [cx * 1.12, cy - 0.018, 1.072 + h], 0.024, 0.004, 4, 'kb_crownspike');
  }
  // slender pointed nasal guard
  extrudePoly(SteelLt, [[-0.022, 0.014], [0.022, 0.014], [0.018, -0.04], [0, -0.062], [-0.018, -0.04]],
    0.028, TRS([0, -0.174, 1.048], null, null), 0, 'kb_nasal');
  // swept steel wings at the temples
  const wingPts = [
    [0.0, 0.0], [0.105, 0.082], [0.128, 0.066], [0.098, 0.034], [0.108, 0.010],
    [0.062, 0.0], [0.032, -0.020], [0.0, -0.040],
  ];
  for (const sx of [-1, 1]) {
    const pts = sx > 0 ? wingPts : mirrorX(wingPts);
    extrudePoly(SteelLt, pts, 0.026, TRS([sx * 0.136, 0.032, 1.086], [0, -sx * 0.32, 0], null), 0, 'kb_wing');
  }
  // flowing two-tail crimson plume
  tubePolyline(Crimson, [
    [0, 0.01, 1.148], [0, 0.062, 1.168], [0, 0.128, 1.165], [0, 0.195, 1.14], [0, 0.248, 1.095], [0, 0.278, 1.04],
  ], [0.028, 0.044, 0.046, 0.04, 0.03, 0.012], 6, [1, 0, 0], 'kb_plume', true);
  tubePolyline(Crimson, [
    [0, 0.085, 1.155], [0, 0.17, 1.15], [0, 0.24, 1.12], [0, 0.288, 1.07],
  ], [0.028, 0.03, 0.022, 0.008], 4, [1, 0, 0], 'kb_plume2', true);
  icoAt(Gold, [0.042, 0.046, 0.03], [0, 0.01, 1.155], null, 1, 'kb_plumeholder');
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
  scene.cycles.samples = 24;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 512;
  scene.render.resolution_y = 512;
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
  const breakdown = {};
  for (const p of parts) {
    p.data.calc_loop_triangles();
    const t = p.data.loop_triangles.length;
    breakdown[p.name] = (breakdown[p.name] || 0) + t;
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
    breakdown,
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
      glb_nodes: exp.gltf ? exp.gltf.nodes : null,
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
    cols: 2,
    title: `mini_${key} - Wave-2 Iteration QA`,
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
    materials: st.materials, height: st.height, bounds: st.bounds, breakdown: st.breakdown,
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
