// Baku Psychoscript: Wave-2 detail/uniqueness iteration for char05 group.
// Rebuilds and overwrites ONLY:
//   assets/models/units/mini_faye.glb          (Grand Armory archer, h 0.92..1.08)
//   assets/models/units/mini_armory_reaver.glb (Grand Armory brute, h 0.92..1.08)
// QA sheets: /tmp/baku_qa/iterate_faye.png, /tmp/baku_qa/iterate_armory_reaver.png
//
// Run (wrapped in the machine-wide slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session=ds-baku-iter-char05
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char05.js
//   '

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
let parts = [];
let costLog = [];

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
  costLog = [];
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
// Geometry helpers: every part is baked into world space with identity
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
  try {
    ob.data.calc_loop_triangles();
    costLog.push([ob.name, ob.data.loop_triangles.length]);
  } catch (e) {}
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

// Deformed unit cube stretched to `size`, rotated and positioned.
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
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  ob.data.transform(M.matmul(Matrix.Diagonal([w, h, d.length, 1])));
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

function coneAt(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides,
    radius1: r1,
    radius2: r2,
    depth: depth,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const sc = scale || [1, 1, 1];
  ob.data.transform(TRS(loc, rot, sc));
  ob.data.update();
  return register(ob, mat, name);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, radii);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// Octahedron / diamond shard: 6 verts, 8 tris.
function octaAt(mat, radii, loc, rot, name) {
  const rx = radii[0], ry = radii[1], rz = radii[2];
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

// Extruded 3D polygon plate from polygon points `pts` + `offset` vector.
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
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name || 'plate', me);
  C.scene.collection.objects.link(ob);
  bevelize(ob, bevel);
  return register(ob, mat, name);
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
// 1. FAYE — Grand Armory archer (iteration)
//    Cream/rose/teal layered outfit: rose-trimmed cream shawl with draped V
//    lapels + gem brooch, cream apron + rose sash panels, teal/cream/gold
//    bracers and wraps, two-tier cape with teal lining + rose border.
//    Gold headband with jewel studs, coiled afro puffs, 3-feather spray,
//    hoop+drop earrings, expressive amber eyes. Ornate teal-gold recurve bow
//    with scroll curl, leaf studs, jewels, grip wraps and tassel. Quiver
//    with chest strap, 3-colour fletched arrows and emblem.
// ===========================================================================

function buildFaye() {
  const Teal = makeMat('FayeTeal', '#27817c', 0.70, 0.0);
  const Cream = makeMat('FayeCream', '#ecdcbb', 0.76, 0.0);
  const Rose = makeMat('FayeRose', '#c96a5f', 0.66, 0.0);
  const Gold = makeMat('FayeGold', '#dca63f', 0.30, 0.80);
  const Skin = makeMat('FayeSkin', '#ab6a43', 0.64, 0.0);
  const Hair = makeMat('FayeHair', '#241a19', 0.72, 0.0);
  const Wood = makeMat('FayeWood', '#7d5232', 0.72, 0.0);

  // --- boots, cuffs, leggings ---
  for (const sx of [-1, 1]) {
    const bx = sx * 0.088;
    shapeAt(Teal, [0.106, 0.195, 0.085], [bx, -0.032, 0.0425], [0, 0, sx * 0.06], dTaperTop(0.9, 0.82), 0.022, 'fy_boot');
    boxAt(Gold, [0.112, 0.05, 0.036], [bx, -0.118, 0.036], [0, 0, sx * 0.06], 0, 'fy_toecap');
    ringLoft(Cream, [
      { z: 0.105, rx: 0.068, ry: 0.078, cx: bx, cy: -0.012 },
      { z: 0.155, rx: 0.074, ry: 0.084, cx: bx, cy: -0.006 },
    ], 8, false, 'fy_bootcuff');
    limb(Teal, [bx, -0.002, 0.15], [sx * 0.09, 0.0, 0.375], 0.054, 0.070, 6, 'fy_leg', { smooth: true });
    ringLoft(Cream, [
      { z: 0.292, rx: 0.068, ry: 0.072, cx: sx * 0.09, cy: 0.0 },
      { z: 0.322, rx: 0.071, ry: 0.075, cx: sx * 0.09, cy: 0.0 },
    ], 6, false, 'fy_kneeband');
    octaAt(Gold, [0.022, 0.014, 0.028], [sx * 0.09, -0.074, 0.307], null, 'fy_kneegem');
    boxAt(Rose, [0.028, 0.018, 0.08], [sx * 0.09, -0.067, 0.245], null, 0, 'fy_legribbon');
  }

  // --- layered skirt: teal tunic, rose hem, sash + apron panels ---
  ringLoft(Teal, [
    { z: 0.382, rx: 0.178, ry: 0.130 },
    { z: 0.445, rx: 0.166, ry: 0.121 },
    { z: 0.525, rx: 0.150, ry: 0.110 },
    { z: 0.590, rx: 0.140, ry: 0.105 },
  ], 10, false, 'fy_skirt');
  ringLoft(Rose, [
    { z: 0.362, rx: 0.186, ry: 0.137 },
    { z: 0.396, rx: 0.181, ry: 0.133 },
  ], 10, false, 'fy_hem');
  octaAt(Gold, [0.022, 0.012, 0.028], [0.128, -0.097, 0.379], null, 'fy_hemstud');
  octaAt(Gold, [0.022, 0.012, 0.028], [-0.128, -0.097, 0.379], null, 'fy_hemstud');
  shapeAt(Rose, [0.095, 0.032, 0.265], [0.072, -0.118, 0.435], [-0.06, 0, 0.07], dTaperBot(0.78, 1), 0.008, 'fy_sash');
  boxAt(Gold, [0.086, 0.036, 0.03], [0.081, -0.134, 0.318], [-0.06, 0, 0.07], 0, 'fy_sashtrim');
  octaAt(Gold, [0.022, 0.012, 0.028], [0.070, -0.140, 0.432], null, 'fy_sashgem');
  octaAt(Cream, [0.012, 0.010, 0.016], [0.070, -0.149, 0.432], null, 'fy_sashpearl');
  shapeAt(Cream, [0.082, 0.026, 0.205], [-0.082, -0.112, 0.455], [-0.05, 0, -0.09], dTaperBot(0.8, 1), 0.007, 'fy_apron');
  boxAt(Rose, [0.072, 0.03, 0.024], [-0.090, -0.126, 0.360], [-0.05, 0, -0.09], 0, 'fy_apronhem');

  // --- belt, gem buckle ---
  ringLoft(Wood, [
    { z: 0.565, rx: 0.150, ry: 0.112 },
    { z: 0.605, rx: 0.145, ry: 0.108 },
  ], 10, false, 'fy_belt');
  boxAt(Gold, [0.088, 0.03, 0.064], [0, -0.118, 0.586], null, 0.01, 'fy_buckle');
  octaAt(Teal, [0.028, 0.020, 0.032], [0, -0.132, 0.586], null, 'fy_beltgem');
  octaAt(Cream, [0.010, 0.008, 0.011], [0, -0.150, 0.590], null, 'fy_beltpearl');

  // --- bodice, gold torc, pendant, cream stomacher ---
  ringLoft(Teal, [
    { z: 0.595, rx: 0.140, ry: 0.104 },
    { z: 0.665, rx: 0.158, ry: 0.116 },
    { z: 0.735, rx: 0.174, ry: 0.123 },
    { z: 0.800, rx: 0.150, ry: 0.109 },
    { z: 0.838, rx: 0.098, ry: 0.084 },
  ], 8, false, 'fy_bodice');
  boxAt(Cream, [0.058, 0.022, 0.132], [0, -0.121, 0.664], [-0.08, 0, 0], 0, 'fy_placket');
  octaAt(Gold, [0.017, 0.012, 0.020], [0, -0.135, 0.628], null, 'fy_lace');
  octaAt(Gold, [0.017, 0.012, 0.020], [0, -0.142, 0.690], null, 'fy_lace');
  ringLoft(Gold, [
    { z: 0.795, rx: 0.172, ry: 0.132 },
    { z: 0.826, rx: 0.146, ry: 0.115 },
    { z: 0.852, rx: 0.100, ry: 0.088 },
  ], 8, false, 'fy_torc');
  octaAt(Gold, [0.040, 0.020, 0.048], [0, -0.133, 0.778], null, 'fy_medal');
  octaAt(Teal, [0.024, 0.018, 0.032], [0, -0.148, 0.778], null, 'fy_medalgem');

  // --- cream shawl with rose trim, V lapels, gem brooch ---
  ringLoft(Rose, [
    { z: 0.740, rx: 0.214, ry: 0.157 },
    { z: 0.766, rx: 0.206, ry: 0.150 },
  ], 8, false, 'fy_shawltrim');
  ringLoft(Cream, [
    { z: 0.758, rx: 0.206, ry: 0.149 },
    { z: 0.800, rx: 0.194, ry: 0.141 },
    { z: 0.840, rx: 0.154, ry: 0.120 },
    { z: 0.868, rx: 0.092, ry: 0.082 },
  ], 10, false, 'fy_shawl');
  for (const sx of [-1, 1]) {
    ribbon(Cream, [
      [sx * 0.108, -0.124, 0.812],
      [sx * 0.082, -0.139, 0.752],
      [sx * 0.050, -0.136, 0.690],
    ], [0.048, 0.038, 0.016], 0.011, [1, 0, 0], 'fy_lapel');
    octaAt(Rose, [0.020, 0.014, 0.026], [sx * 0.042, -0.144, 0.680], null, 'fy_lapeltip');
  }
  octaAt(Gold, [0.036, 0.018, 0.042], [0, -0.144, 0.780], null, 'fy_brooch');
  octaAt(Teal, [0.020, 0.014, 0.028], [0, -0.158, 0.780], null, 'fy_broochgem');

  // --- layered back cape: cream body, upper fold tier, rose borders ---
  ribbon(Cream, [
    [0.0, 0.104, 0.822],
    [0.010, 0.170, 0.660],
    [0.028, 0.220, 0.490],
    [0.042, 0.248, 0.338],
  ], [0.150, 0.178, 0.186, 0.170], 0.011, [1, 0, 0], 'fy_cape');
  ribbon(Cream, [
    [0.0, 0.112, 0.818],
    [0.008, 0.186, 0.705],
    [0.018, 0.224, 0.598],
  ], [0.152, 0.180, 0.160], 0.013, [1, 0, 0], 'fy_cape_fold');
  ribbon(Rose, [
    [0.150, 0.108, 0.822],
    [0.188, 0.174, 0.660],
    [0.212, 0.250, 0.345],
  ], [0.013, 0.015, 0.016], 0.014, [1, 0, 0], 'fy_cape_edge');
  ribbon(Rose, [
    [-0.150, 0.108, 0.822],
    [-0.168, 0.174, 0.660],
    [-0.128, 0.250, 0.345],
  ], [0.013, 0.015, 0.016], 0.014, [1, 0, 0], 'fy_cape_edge');
  boxAt(Rose, [0.330, 0.040, 0.034], [0.018, 0.220, 0.598], [0.34, 0, 0], 0, 'fy_cape_foldtrim');
  boxAt(Rose, [0.352, 0.042, 0.036], [0.042, 0.248, 0.337], [0.18, 0, 0], 0, 'fy_capehem');

  // --- right arm (-X): bow arm with layered sleeve, gold bracer, rose wrap ---
  const srSh = [-0.185, 0.0, 0.795], srEl = [-0.268, -0.035, 0.708], srHand = [-0.312, -0.162, 0.622];
  limb(Teal, srSh, srEl, 0.060, 0.052, 6, 'fy_uarm_r', { smooth: true });
  icoAt(Cream, [0.064, 0.062, 0.062], srEl, null, 1, 'fy_puff_r', true);
  limb(Cream, srEl, lerp3(srEl, srHand, 0.80), 0.048, 0.056, 6, 'fy_farm_r', { smooth: true });
  limb(Gold, lerp3(srEl, srHand, 0.52), lerp3(srEl, srHand, 0.82), 0.058, 0.061, 6, 'fy_bracer_r');
  limb(Rose, lerp3(srEl, srHand, 0.46), lerp3(srEl, srHand, 0.56), 0.061, 0.060, 6, 'fy_wrap_r');
  octaAt(Teal, [0.016, 0.014, 0.022], [-0.296, -0.116, 0.658], null, 'fy_bracergem_r');
  icoAt(Skin, [0.044, 0.048, 0.044], srHand, null, 1, 'fy_hand_r');

  // --- left arm (+X): hand on hip, cream/gold sleeve + bracer ---
  const slSh = [0.185, 0.0, 0.795], slEl = [0.282, -0.025, 0.692], slHand = [0.185, -0.102, 0.588];
  limb(Teal, slSh, slEl, 0.060, 0.052, 6, 'fy_uarm_l', { smooth: true });
  icoAt(Cream, [0.064, 0.062, 0.062], slEl, null, 1, 'fy_puff_l', true);
  limb(Cream, slEl, lerp3(slEl, slHand, 0.80), 0.048, 0.056, 6, 'fy_farm_l', { smooth: true });
  limb(Gold, lerp3(slEl, slHand, 0.52), lerp3(slEl, slHand, 0.82), 0.058, 0.061, 6, 'fy_bracer_l');
  limb(Rose, lerp3(slEl, slHand, 0.46), lerp3(slEl, slHand, 0.56), 0.061, 0.060, 6, 'fy_wrap_l');
  icoAt(Skin, [0.044, 0.046, 0.044], [0.182, -0.104, 0.582], null, 1, 'fy_hand_l');

  // --- ornate teal-gold recurve bow ---
  const by = -0.168;
  const bowPts = [
    [-0.214, by, 0.274],
    [-0.272, by, 0.385],
    [-0.306, by, 0.535],
    [-0.312, by, 0.622],
    [-0.306, by, 0.710],
    [-0.272, by, 0.855],
    [-0.214, by, 0.962],
  ];
  tubePolyline(Teal, bowPts, [0.010, 0.020, 0.027, 0.029, 0.027, 0.020, 0.010], 5, [0, 1, 0], 'fy_bow', true);
  limb(Gold, [-0.214, by, 0.962], [-0.190, by, 0.992], 0.019, 0.007, 4, 'fy_bowtip_t');
  limb(Gold, [-0.214, by, 0.274], [-0.190, by, 0.244], 0.019, 0.007, 4, 'fy_bowtip_b');
  octaAt(Gold, [0.016, 0.013, 0.018], [-0.184, by, 0.997], null, 'fy_bowcurl_t');
  octaAt(Gold, [0.016, 0.013, 0.018], [-0.184, by, 0.239], null, 'fy_bowcurl_b');
  tubePolyline(Gold, [
    [-0.252, by - 0.004, 0.886],
    [-0.228, by - 0.004, 0.862],
    [-0.244, by - 0.004, 0.838],
  ], [0.008, 0.009, 0.005], 4, [0, 1, 0], 'fy_bowscroll', true);
  octaAt(Gold, [0.020, 0.014, 0.038], [-0.286, by - 0.016, 0.800], null, 'fy_bowleaf_t');
  octaAt(Gold, [0.020, 0.014, 0.038], [-0.286, by - 0.016, 0.445], null, 'fy_bowleaf_b');
  octaAt(Rose, [0.014, 0.012, 0.020], [-0.286, by - 0.032, 0.800], null, 'fy_bowjewel_t');
  octaAt(Rose, [0.014, 0.012, 0.020], [-0.286, by - 0.032, 0.445], null, 'fy_bowjewel_b');
  limb(Gold, [-0.312, by, 0.556], [-0.312, by, 0.688], 0.030, 0.030, 6, 'fy_bowgrip');
  limb(Cream, [-0.312, by, 0.560], [-0.312, by, 0.578], 0.034, 0.034, 6, 'fy_bowwrap_b');
  limb(Rose, [-0.312, by, 0.666], [-0.312, by, 0.684], 0.034, 0.034, 6, 'fy_bowwrap_t');
  icoAt(Gold, [0.026, 0.018, 0.032], [-0.307, by - 0.026, 0.722], null, 1, 'fy_bowgemrim');
  octaAt(Teal, [0.016, 0.013, 0.024], [-0.307, by - 0.043, 0.722], null, 'fy_bowgem');
  limb(Rose, [-0.276, by - 0.016, 0.882], [-0.248, by - 0.030, 0.762], 0.016, 0.006, 5, 'fy_bowtassel');
  octaAt(Gold, [0.026, 0.020, 0.028], [-0.248, by - 0.030, 0.760], null, 'fy_bowtassel_bead');
  beam(Cream, [-0.187, by, 0.988], [-0.187, by, 0.248], 0.005, 0.005, 0, 'fy_bowstring');

  // --- head: expressive face, coiled afro puffs, gold headband, feather spray ---
  limb(Skin, [0, 0.0, 0.838], [0, -0.008, 0.874], 0.045, 0.043, 6, 'fy_neck', { smooth: true });
  icoAt(Skin, [0.102, 0.098, 0.108], [0, -0.018, 0.905], null, 2, 'fy_face', true);
  icoAt(Skin, [0.015, 0.018, 0.018], [0, -0.121, 0.897], null, 1, 'fy_nose');
  for (const sx of [-1, 1]) {
    icoAt(Cream, [0.027, 0.012, 0.021], [sx * 0.041, -0.103, 0.913], [0, 0, sx * 0.12], 1, 'fy_eyewhite');
    octaAt(Gold, [0.016, 0.012, 0.019], [sx * 0.040, -0.111, 0.912], null, 'fy_iris');
    octaAt(Hair, [0.008, 0.008, 0.011], [sx * 0.039, -0.118, 0.912], null, 'fy_pupil');
    octaAt(Cream, [0.0045, 0.004, 0.0055], [sx * 0.034, -0.123, 0.918], null, 'fy_glint');
    boxAt(Hair, [0.058, 0.014, 0.011], [sx * 0.043, -0.106, 0.931], [0.05, -sx * 0.16, 0], 0, 'fy_lash');
    boxAt(Hair, [0.052, 0.013, 0.013], [sx * 0.043, -0.105, 0.947], [0.10, -sx * 0.22, 0], 0, 'fy_brow');
    icoAt(Skin, [0.017, 0.022, 0.026], [sx * 0.100, -0.012, 0.897], null, 1, 'fy_ear');
    octaAt(Gold, [0.017, 0.014, 0.020], [sx * 0.109, -0.018, 0.866], null, 'fy_earring');
    octaAt(Teal, [0.013, 0.012, 0.020], [sx * 0.110, -0.020, 0.840], null, 'fy_eardrop');
  }
  boxAt(Rose, [0.048, 0.012, 0.011], [0, -0.109, 0.864], [0.05, 0, 0], 0, 'fy_lips');
  boxAt(Hair, [0.030, 0.010, 0.0055], [0, -0.114, 0.8685], [0.05, 0, 0], 0, 'fy_mouthline');
  icoAt(Hair, [0.118, 0.112, 0.100], [0, 0.024, 0.940], null, 2, 'fy_haircap', true);
  for (const sx of [-1, 1]) {
    const pc = [sx * 0.115, 0.018, 0.982];
    icoAt(Hair, [0.074, 0.070, 0.074], pc, null, 1, 'fy_puff', true);
    const bumps = [
      [sx * 0.050, -0.015, 0.040, 0.028],
      [sx * 0.074, 0.008, 0.000, 0.028],
      [-sx * 0.040, -0.012, 0.046, 0.025],
    ];
    for (const b of bumps) {
      icoAt(Hair, [b[3], b[3] * 0.94, b[3]], [pc[0] + b[0], pc[1] + b[1], pc[2] + b[2]], null, 1, 'fy_puffbump', true);
    }
  }
  for (const f of [[-0.050, -0.094, 0.950, 0.026], [0.050, -0.094, 0.950, 0.026]]) {
    icoAt(Hair, [f[3], 0.022, 0.020], [f[0], f[1], f[2]], null, 1, 'fy_fringe', true);
  }
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.093, -0.052, 0.955], [sx * 0.102, -0.056, 0.895], 0.018, 0.008, 4, 'fy_tendril', { smooth: true });
  }
  ringLoft(Gold, [
    { z: 0.953, rx: 0.110, ry: 0.112, cy: 0.004 },
    { z: 0.984, rx: 0.108, ry: 0.110, cy: 0.004 },
  ], 10, false, 'fy_headband');
  octaAt(Teal, [0.022, 0.013, 0.028], [0, -0.114, 0.969], null, 'fy_bandgem');
  octaAt(Rose, [0.016, 0.011, 0.022], [0.058, -0.098, 0.969], null, 'fy_bandstud');
  octaAt(Rose, [0.016, 0.011, 0.022], [-0.058, -0.098, 0.969], null, 'fy_bandstud');
  // feather spray on her right (-X) side
  icoAt(Teal, [0.030, 0.014, 0.062], [-0.116, -0.048, 1.003], [0.06, -0.62, 0.10], 1, 'fy_feather_teal', true);
  icoAt(Teal, [0.023, 0.012, 0.050], [-0.074, -0.058, 1.014], [0.04, -0.32, 0.05], 1, 'fy_feather_teal2', true);
  icoAt(Rose, [0.020, 0.011, 0.044], [-0.040, -0.066, 0.998], [0.03, -0.16, 0.0], 1, 'fy_feather_rose', true);
  limb(Gold, [-0.076, -0.074, 0.968], [-0.148, -0.036, 1.048], 0.009, 0.004, 4, 'fy_feather_quill');

  // --- back quiver, chest strap, 3-colour arrows, emblem ---
  const qBot = [0.148, 0.165, 0.400];
  const qTop = [0.208, 0.186, 0.782];
  limb(Wood, qBot, qTop, 0.050, 0.058, 6, 'fy_quiver', { smooth: true });
  limb(Gold, lerp3(qTop, qBot, 0.015), lerp3(qTop, qBot, 0.11), 0.063, 0.064, 6, 'fy_quiverrim');
  limb(Rose, lerp3(qTop, qBot, 0.36), lerp3(qTop, qBot, 0.48), 0.060, 0.062, 6, 'fy_quiverband');
  octaAt(Gold, [0.040, 0.040, 0.034], [qBot[0] + 0.002, qBot[1] - 0.004, qBot[2] - 0.038], null, 'fy_quivercap');
  octaAt(Teal, [0.022, 0.014, 0.030], [0.190, 0.228, 0.610], null, 'fy_quiveremblem');
  const qd = new Vector(qTop).sub(new Vector(qBot)).normalized();
  const fCols = [Teal, Rose, Cream];
  const qOffs = [[-0.028, -0.008], [0.026, 0.012], [0.002, -0.032]];
  for (let i = 0; i < 3; i++) {
    const off = qOffs[i];
    const ext = 0.148 + (i % 2) * 0.02;
    const s = [qTop[0] + off[0] - qd.x * 0.04, qTop[1] + off[1] - qd.y * 0.04, qTop[2] - qd.z * 0.04];
    const e = [qTop[0] + off[0] + qd.x * ext, qTop[1] + off[1] + qd.y * ext, qTop[2] + qd.z * ext];
    const f = [qTop[0] + off[0] + qd.x * 0.085, qTop[1] + off[1] + qd.y * 0.085, qTop[2] + qd.z * 0.085];
    limb(Wood, s, e, 0.0065, 0.0065, 4, 'fy_qshaft');
    limb(fCols[i], f, e, 0.017, 0.021, 4, 'fy_qfletch');
    octaAt(Gold, [0.011, 0.011, 0.013], e, null, 'fy_qnock');
  }
  beam(Wood, [-0.068, -0.126, 0.748], [0.134, -0.112, 0.602], 0.034, 0.020, 0, 'fy_strap', [0, 0, 1]);
  octaAt(Gold, [0.026, 0.016, 0.030], [0.063, -0.131, 0.654], null, 'fy_strapbuckle');
}

// ===========================================================================
// 2. ARMORY REAVER — Grand Armory brute (iteration)
//    Brutal forge-scrap juggernaut: greener orc with heavy brow, scarred
//    cheek/pec/bicep, intact + broken tusk; riveted forge helm with steel
//    visor, rust cheek icos and a patched red crest (steel + ivory patches).
//    Layered scrap armor: 3-lame spiked pauldron with horned skull boss +
//    asymmetric steel/rust scrap pauldron, rust breastplate with steel trim
//    & rivets, back plate, shaggy fur mantle with tufts, patched red tabard,
//    chain + tassets + pouch. Looted executioner axe: steel crescent with
//    notched edge, rust overlay spine + rivets, rusty back fluke, socket
//    collars, cloth strip, wrapped haft, steel ferrule + top spike. Left
//    hand holds a hooked, notched cleaver with rust spine + rivets.
// ===========================================================================

function buildArmoryReaver() {
  const Skin = makeMat('ReaverSkin', '#709647', 0.68, 0.0);
  const Rust = makeMat('ReaverRust', '#9e4d28', 0.56, 0.45);
  const Steel = makeMat('ReaverSteel', '#b9c2cd', 0.27, 0.88);
  const Leather = makeMat('ReaverLeather', '#3a281c', 0.88, 0.0);
  const Red = makeMat('ReaverRed', '#a82c25', 0.74, 0.0);
  const Fur = makeMat('ReaverFur', '#9c876d', 0.95, 0.0);
  const Ivory = makeMat('ReaverIvory', '#e6d9bb', 0.55, 0.0);

  // --- legs: heavy boots with steel toe caps, red wraps, rust greaves, spiked knees ---
  for (const sx of [-1, 1]) {
    const bx = sx * 0.14;
    shapeAt(Leather, [0.172, 0.26, 0.128], [bx, -0.032, 0.064], [0, 0, sx * 0.07], dTaperTop(0.88, 0.8), 0.026, 'rv_boot');
    shapeAt(Steel, [0.146, 0.100, 0.082], [bx, -0.122, 0.049], [0.16, 0, sx * 0.07], dTaperTop(0.80, 0.60), 0, 'rv_toecap');
    limb(Leather, [bx, -0.006, 0.13], [sx * 0.128, 0.0, 0.405], 0.086, 0.100, 6, 'rv_leg');
    shapeAt(Rust, [0.128, 0.062, 0.215], [sx * 0.133, -0.100, 0.245], [-0.05, 0, 0], dTaperBot(0.86, 1), 0.018, 'rv_shinplate');
    octaAt(Steel, [0.018, 0.012, 0.020], [sx * 0.133, -0.139, 0.308], null, 'rv_shinrivet');
    icoAt(Steel, [0.070, 0.062, 0.072], [sx * 0.126, -0.085, 0.408], null, 1, 'rv_knee');
    coneAt(Rust, 4, 0.030, 0.0, 0.09, [sx * 0.126, -0.150, 0.412], [1.40, 0, 0], 'rv_kneespike');
  }

  // --- kilt, patched red tabard, belt with forged buckle, tassets, pouch, chain ---
  ringLoft(Leather, [
    { z: 0.365, rx: 0.200, ry: 0.155 },
    { z: 0.435, rx: 0.214, ry: 0.163 },
    { z: 0.490, rx: 0.190, ry: 0.148 },
  ], 8, false, 'rv_kilt');
  const MT = TRS([0.020, -0.170, 0.342], [-0.07, 0, 0.05], [1, 1, 1]);
  shapeAt(Red, [0.165, 0.038, 0.325], [0.020, -0.170, 0.342], [-0.07, 0, 0.05], dTaperBot(0.82, 1), 0.008, 'rv_tabard');
  boxAt(Ivory, [0.126, 0.032, 0.022], [0.029, -0.203, 0.192], [-0.07, 0, 0.05], 0, 'rv_tabard_trim');
  const ptc = tf(MT, [0.038, -0.024, -0.050]);
  boxAt(Ivory, [0.070, 0.012, 0.062], ptc, [-0.07, 0, 0.05], 0, 'rv_tabard_patch');
  const stc = tf(MT, [0.038, -0.032, -0.050]);
  boxAt(Leather, [0.048, 0.012, 0.010], stc, [-0.07, 0, 0.05], 0, 'rv_tabard_stitch');
  octaAt(Steel, [0.036, 0.018, 0.046], [0.004, -0.190, 0.408], null, 'rv_tabard_emblem');
  octaAt(Rust, [0.020, 0.014, 0.026], [0.004, -0.204, 0.408], null, 'rv_tabard_emblem2');
  coneAt(Leather, 8, 0.198, 0.198, 0.062, [0, 0, 0.498], null, 'rv_belt', [1, 0.82, 1]);
  boxAt(Steel, [0.105, 0.040, 0.088], [0, -0.166, 0.498], null, 0.014, 'rv_buckle');
  boxAt(Rust, [0.060, 0.036, 0.050], [0, -0.176, 0.498], null, 0, 'rv_buckle_inner');
  octaAt(Ivory, [0.022, 0.014, 0.026], [0, -0.195, 0.498], null, 'rv_buckle_boss');
  // hip tassets
  const MR = TRS([0.212, -0.050, 0.405], [0, 0.24, 0.30], [1, 1, 1]);
  shapeAt(Rust, [0.132, 0.070, 0.195], [0.212, -0.050, 0.405], [0, 0.24, 0.30], dTaperBot(0.78, 0.85), 0.02, 'rv_tasset_r');
  octaAt(Steel, [0.018, 0.012, 0.020], tf(MR, [0.018, -0.040, 0.012]), null, 'rv_tasset_rivet_r');
  octaAt(Steel, [0.015, 0.012, 0.017], tf(MR, [0.034, -0.040, -0.034]), null, 'rv_tasset_rivet_r2');
  const ML = TRS([-0.212, -0.050, 0.415], [0, -0.24, -0.30], [1, 1, 1]);
  shapeAt(Steel, [0.118, 0.062, 0.165], [-0.212, -0.050, 0.415], [0, -0.24, -0.30], dTaperBot(0.78, 0.85), 0.018, 'rv_tasset_l');
  octaAt(Rust, [0.018, 0.012, 0.020], tf(ML, [0.0, -0.036, 0.040]), null, 'rv_tasset_rivet_l');
  // hip pouch
  const MPo = TRS([-0.180, -0.086, 0.428], [0, 0, -0.35], [1, 1, 1]);
  boxAt(Leather, [0.078, 0.064, 0.086], [-0.180, -0.086, 0.428], [0, 0, -0.35], 0, 'rv_pouch');
  octaAt(Steel, [0.016, 0.012, 0.018], tf(MPo, [0, -0.036, 0.018]), null, 'rv_pouchclasp');
  // hip chain links
  for (let i = 0; i < 5; i++) {
    const t = i / 4;
    const cx = 0.105 + 0.095 * t;
    const cy = -0.160 + 0.085 * t * t + 0.022 * Math.sin(Math.PI * t);
    const cz = 0.466 - 0.030 * Math.sin(Math.PI * t) + 0.012 * t;
    octaAt(Steel, [0.016, 0.020, 0.030], [cx, cy, cz], [0, 0.5, (i % 2) * 1.2], 'rv_chain');
  }

  // --- torso: broad bare green chest, pecs, scars, harness, fang necklace ---
  shapeAt(Skin, [0.475, 0.280, 0.335], [0, 0.0, 0.675], null, (c) => {
    if (c.z < 0) { c.x *= 0.68; c.y *= 0.84; } else { c.x *= 1.04; c.y *= 1.0; }
  }, 0.05, 'rv_torso');
  for (const sx of [-1, 1]) {
    icoAt(Skin, [0.112, 0.064, 0.082], [sx * 0.105, -0.136, 0.735], null, 1, 'rv_pec');
  }
  // scars on bare +X pec
  beam(Ivory, [0.075, -0.197, 0.762], [0.125, -0.190, 0.722], 0.010, 0.010, 0, 'rv_scar_pec', [0, 0, 1]);
  beam(Ivory, [0.085, -0.191, 0.738], [0.135, -0.180, 0.700], 0.010, 0.010, 0, 'rv_scar_pec', [0, 0, 1]);
  // layered rust breastplate over -X pec with steel trim/ridge + rivets
  shapeAt(Rust, [0.235, 0.070, 0.195], [-0.092, -0.140, 0.748], [0.10, 0.10, 0.14], dTaperBot(0.82, 0.9), 0.02, 'rv_chestplate');
  shapeAt(Steel, [0.205, 0.076, 0.032], [-0.098, -0.146, 0.655], [0.10, 0.10, 0.14], null, 0, 'rv_chest_trim');
  boxAt(Steel, [0.026, 0.080, 0.165], [-0.088, -0.172, 0.748], [0.10, 0.10, 0.14], 0, 'rv_chest_ridge');
  const MC = TRS([-0.092, -0.140, 0.748], [0.10, 0.10, 0.14], [1, 1, 1]);
  octaAt(Steel, [0.016, 0.012, 0.018], tf(MC, [-0.085, -0.042, 0.058]), null, 'rv_chest_rivet');
  octaAt(Steel, [0.016, 0.012, 0.018], tf(MC, [0.085, -0.042, 0.058]), null, 'rv_chest_rivet');
  octaAt(Ivory, [0.018, 0.012, 0.020], tf(MC, [-0.084, -0.042, -0.050]), null, 'rv_chest_rivet2');
  // crossing leather harness with forged octa buckle
  beam(Leather, [0.185, -0.140, 0.810], [0.020, -0.168, 0.685], 0.060, 0.030, 0, 'rv_strap', [0, 0, 1]);
  beam(Leather, [0.020, -0.168, 0.685], [-0.155, -0.150, 0.565], 0.060, 0.030, 0, 'rv_strap', [0, 0, 1]);
  octaAt(Steel, [0.034, 0.016, 0.040], [0.020, -0.186, 0.685], null, 'rv_strap_buckle');
  // fang necklace across bare side
  beam(Leather, [0.190, -0.148, 0.818], [0.018, -0.170, 0.752], 0.018, 0.014, 0, 'rv_neckcord', [0, 0, 1]);
  coneAt(Ivory, 4, 0.024, 0.002, 0.068, [0.022, -0.180, 0.735], [Math.PI, 0, 0], 'rv_fang');
  coneAt(Ivory, 4, 0.018, 0.004, 0.036, [-0.028, -0.178, 0.742], [Math.PI, 0, 0], 'rv_fang');
  // rust back plate + lower back harness strap
  shapeAt(Rust, [0.30, 0.070, 0.215], [0.02, 0.138, 0.715], [-0.05, 0, -0.04], dTaperBot(0.85, 0.9), 0.02, 'rv_backplate');
  beam(Leather, [-0.135, 0.108, 0.618], [0.155, 0.100, 0.604], 0.050, 0.026, 0, 'rv_backstrap', [0, 0, 1]);

  // --- shaggy fur mantle with tufts ---
  icoAt(Fur, [0.300, 0.140, 0.112], [0, 0.070, 0.862], null, 1, 'rv_fur_back', true);
  for (const sx of [-1, 1]) {
    icoAt(Fur, [0.160, 0.170, 0.112], [sx * 0.225, 0.020, 0.858], null, 1, 'rv_fur_shoulder', true);
    icoAt(Fur, [0.108, 0.074, 0.078], [sx * 0.168, -0.100, 0.818], null, 1, 'rv_fur_lapel', true);
  }
  const tufts = [
    [-0.150, 0.178, 0.776, 0.062, 0.056, 0.084],
    [0.0, 0.200, 0.762, 0.066, 0.056, 0.090],
    [0.150, 0.178, 0.776, 0.062, 0.056, 0.084],
  ];
  for (const t of tufts) icoAt(Fur, [t[3], t[4], t[5]], [t[0], t[1], t[2]], null, 1, 'rv_fur_tuft', true);

  // --- huge spiked rust pauldron on -X: 3 lames, steel rim, 3 spikes, horned skull boss ---
  const MP1 = TRS([-0.270, 0.0, 0.902], [0, -0.30, 0], [1, 1, 1]);
  shapeAt(Rust, [0.240, 0.290, 0.130], [-0.270, 0.0, 0.902], [0, -0.30, 0], dTaperBot(0.84, 0.90), 0.036, 'rv_pauldron_top');
  shapeAt(Steel, [0.205, 0.262, 0.080], [-0.308, 0.0, 0.812], [0, -0.52, 0], dTaperBot(0.84, 0.90), 0.024, 'rv_pauldron_lame1');
  shapeAt(Rust, [0.170, 0.228, 0.070], [-0.332, 0.0, 0.728], [0, -0.68, 0], dTaperBot(0.84, 0.90), 0.020, 'rv_pauldron_lame2');
  boxAt(Steel, [0.232, 0.046, 0.032], [-0.266, -0.134, 0.888], [0, -0.30, 0], 0, 'rv_pauldron_rim');
  coneAt(Steel, 4, 0.042, 0.0, 0.145, [-0.300, 0.0, 0.990], [0, -0.78, 0], 'rv_spike_top');
  coneAt(Steel, 4, 0.036, 0.0, 0.120, [-0.312, -0.088, 0.955], [0.35, -0.75, 0], 'rv_spike_front');
  coneAt(Steel, 4, 0.036, 0.0, 0.120, [-0.312, 0.088, 0.955], [-0.35, -0.75, 0], 'rv_spike_back');
  octaAt(Steel, [0.017, 0.012, 0.019], tf(MP1, [-0.086, -0.140, -0.022]), null, 'rv_pauldron_rivet');
  octaAt(Steel, [0.017, 0.012, 0.019], tf(MP1, [0.080, -0.140, -0.022]), null, 'rv_pauldron_rivet');
  // horned skull boss on the pauldron front
  octaAt(Ivory, [0.036, 0.018, 0.042], [-0.270, -0.166, 0.900], null, 'rv_skull_boss');
  octaAt(Rust, [0.016, 0.014, 0.016], [-0.270, -0.181, 0.896], null, 'rv_skull_eye_l');
  octaAt(Rust, [0.016, 0.014, 0.016], [-0.270, -0.181, 0.908], null, 'rv_skull_eye_r');
  coneAt(Ivory, 4, 0.014, 0.0, 0.055, [-0.296, -0.160, 0.936], [0.1, -0.55, 0], 'rv_skull_horn_l');
  coneAt(Ivory, 4, 0.014, 0.0, 0.055, [-0.244, -0.160, 0.936], [0.1, 0.55, 0], 'rv_skull_horn_r');

  // --- asymmetric scrap pauldron on +X: steel cap, rust lames, upward spike ---
  const MP2 = TRS([0.270, 0.0, 0.876], [0, 0.36, 0], [1, 1, 1]);
  shapeAt(Steel, [0.190, 0.240, 0.078], [0.270, 0.0, 0.876], [0, 0.36, 0], dTaperBot(0.85, 0.90), 0.026, 'rv_pauldron_r_top');
  shapeAt(Rust, [0.176, 0.226, 0.086], [0.296, 0.0, 0.810], [0, 0.55, 0], dTaperBot(0.85, 0.90), 0.022, 'rv_pauldron_r_lame1');
  coneAt(Steel, 4, 0.032, 0.0, 0.115, [0.290, 0.035, 0.952], [0, 0.55, 0], 'rv_spike_r');
  octaAt(Ivory, [0.017, 0.012, 0.019], tf(MP2, [0.0, -0.122, -0.012]), null, 'rv_pauldron_r_rivet');
  octaAt(Steel, [0.018, 0.012, 0.020], tf(MP2, [-0.058, -0.122, 0.006]), null, 'rv_pauldron_r_boss');

  // --- head: greener orc, heavy brow, scars, big tusk + broken tusk, forge helm + patched crest ---
  limb(Skin, [0, 0.0, 0.83], [0, -0.02, 0.90], 0.066, 0.060, 6, 'rv_neck');
  icoAt(Skin, [0.126, 0.116, 0.126], [0, -0.035, 0.936], null, 2, 'rv_head', true);
  shapeAt(Skin, [0.182, 0.112, 0.100], [0, -0.085, 0.886], null, dTaperBot(0.86, 0.92), 0.026, 'rv_jaw');
  icoAt(Skin, [0.034, 0.030, 0.028], [0, -0.152, 0.922], null, 1, 'rv_nose');
  shapeAt(Skin, [0.178, 0.070, 0.040], [0, -0.120, 0.970], [0.14, 0, 0], dTaperBot(0.90, 0.50), 0, 'rv_browridge');
  for (const sx of [-1, 1]) {
    octaAt(Ivory, [0.035, 0.013, 0.019], [sx * 0.058, -0.143, 0.946], null, 'rv_eye');
    octaAt(Leather, [0.011, 0.010, 0.015], [sx * 0.054, -0.153, 0.946], null, 'rv_pupil');
    boxAt(Leather, [0.070, 0.020, 0.018], [sx * 0.058, -0.152, 0.968], [0.10, -sx * 0.32, 0], 0, 'rv_brow');
    coneAt(Skin, 4, 0.040, 0.0, 0.115, [sx * 0.158, -0.018, 0.950], [0, sx * 1.22, 0], 'rv_ear');
  }
  // tusks (intact + snapped) and small lower teeth
  coneAt(Ivory, 4, 0.033, 0.004, 0.125, [0.078, -0.136, 0.918], [0.22, 0.26, 0], 'rv_tusk_big');
  coneAt(Ivory, 4, 0.029, 0.010, 0.058, [-0.078, -0.138, 0.900], [0.18, -0.24, 0], 'rv_tusk_broken');
  coneAt(Ivory, 4, 0.014, 0.0, 0.034, [0.026, -0.148, 0.878], [0.10, 0, 0], 'rv_tooth');
  coneAt(Ivory, 4, 0.014, 0.0, 0.034, [-0.026, -0.148, 0.878], [0.10, 0, 0], 'rv_tooth');
  // cheek scars on -X
  beam(Ivory, [-0.088, -0.127, 0.945], [-0.060, -0.142, 0.900], 0.011, 0.011, 0, 'rv_scar_face', [0, 0, 1]);
  beam(Ivory, [-0.068, -0.134, 0.950], [-0.040, -0.146, 0.908], 0.010, 0.010, 0, 'rv_scar_face', [0, 0, 1]);
  // steel ear ring
  octaAt(Steel, [0.016, 0.014, 0.020], [0.172, -0.040, 0.916], null, 'rv_earring');
  // forge helm: rust band + dome, steel visor, rust cheek icos, patched red crest
  coneAt(Rust, 8, 0.140, 0.135, 0.052, [0, -0.028, 1.004], null, 'rv_helm_band', [1, 0.94, 1]);
  shapeAt(Steel, [0.205, 0.060, 0.050], [0, -0.150, 1.010], [0.10, 0, 0], null, 0.014, 'rv_helm_visor');
  octaAt(Steel, [0.018, 0.014, 0.018], [0.080, -0.185, 1.008], null, 'rv_visor_rivet');
  octaAt(Steel, [0.018, 0.014, 0.018], [-0.080, -0.185, 1.008], null, 'rv_visor_rivet');
  icoAt(Rust, [0.136, 0.126, 0.058], [0, -0.020, 1.012], null, 1, 'rv_helm_dome', true);
  // wide patched red crest arcing back over the helm
  shapeAt(Red, [0.084, 0.155, 0.098], [0, 0.010, 0.996], [-0.45, 0, 0], dTaperTop(0.70, 1.0), 0, 'rv_crest1');
  shapeAt(Red, [0.076, 0.155, 0.090], [0, 0.100, 0.980], [-0.92, 0, 0], dTaperTop(0.66, 1.0), 0, 'rv_crest2');
  shapeAt(Red, [0.066, 0.145, 0.080], [0, 0.182, 0.934], [-1.30, 0, 0], dTaperTop(0.60, 1.0), 0, 'rv_crest3');
  // patched crest: riveted steel plate + stitched ivory patch
  const M2 = TRS([0, 0.100, 0.980], [-0.92, 0, 0], [1, 1, 1]);
  boxAt(Steel, [0.082, 0.070, 0.016], tf(M2, [0, 0, 0.050]), [-0.92, 0, 0], 0, 'rv_crest_plate');
  const M3 = TRS([0, 0.182, 0.934], [-1.30, 0, 0], [1, 1, 1]);
  boxAt(Ivory, [0.052, 0.056, 0.014], tf(M3, [0.010, 0, 0.045]), [-1.30, 0, 0], 0, 'rv_crest_patch');
  boxAt(Leather, [0.008, 0.045, 0.014], tf(M3, [0.010, 0, 0.050]), [-1.30, 0, 0], 0, 'rv_crest_stitch');
  octaAt(Steel, [0.018, 0.014, 0.018], tf(M2, [-0.024, 0.020, 0.061]), null, 'rv_crest_rivet');

  // --- +X arm gripping the planted executioner axe ---
  const shR = [0.245, 0.0, 0.795], elR = [0.322, -0.085, 0.705], handR = [0.268, -0.194, 0.612];
  limb(Skin, shR, elR, 0.090, 0.074, 6, 'rv_uparm_l');
  limb(Skin, elR, handR, 0.074, 0.056, 6, 'rv_forearm_l');
  limb(Leather, lerp3(elR, handR, 0.42), lerp3(elR, handR, 0.90), 0.080, 0.070, 6, 'rv_bracer_l');
  limb(Steel, lerp3(elR, handR, 0.40), lerp3(elR, handR, 0.50), 0.085, 0.082, 6, 'rv_bracer_cuff_l');
  const studR = lerp3(elR, handR, 0.60);
  octaAt(Steel, [0.020, 0.014, 0.022], [studR[0] - 0.020, studR[1] - 0.078, studR[2] + 0.010], null, 'rv_bracer_stud_l');
  icoAt(Skin, [0.064, 0.064, 0.070], handR, null, 1, 'rv_hand_l');
  // bicep scar on +X arm
  beam(Ivory, [0.278, -0.128, 0.800], [0.312, -0.135, 0.760], 0.011, 0.011, 0, 'rv_scar_arm', [0, 0, 1]);

  // --- -X arm raising the looted hooked cleaver ---
  const shL = [-0.245, 0.0, 0.795], elL = [-0.312, -0.058, 0.678], handL = [-0.332, -0.160, 0.552];
  limb(Skin, shL, elL, 0.090, 0.074, 6, 'rv_uparm_r');
  limb(Skin, elL, handL, 0.074, 0.056, 6, 'rv_forearm_r');
  limb(Rust, lerp3(elL, handL, 0.42), lerp3(elL, handL, 0.90), 0.082, 0.072, 6, 'rv_vambrace_r');
  limb(Steel, lerp3(elL, handL, 0.40), lerp3(elL, handL, 0.50), 0.087, 0.084, 6, 'rv_vambrace_cuff_r');
  icoAt(Skin, [0.060, 0.060, 0.066], handL, null, 1, 'rv_hand_r');

  // --- planted looted executioner axe (+X) ---
  const hBot = [0.274, -0.182, 0.0], hTop = [0.254, -0.200, 0.955];
  limb(Leather, hBot, hTop, 0.030, 0.028, 6, 'rv_haft');
  limb(Steel, [0.274, -0.182, 0.0], [0.272, -0.184, 0.105], 0.038, 0.031, 6, 'rv_ferrule');
  limb(Ivory, [0.265, -0.188, 0.508], [0.264, -0.189, 0.542], 0.033, 0.033, 6, 'rv_wrap1');
  limb(Ivory, [0.258, -0.193, 0.668], [0.257, -0.194, 0.702], 0.033, 0.033, 6, 'rv_wrap2');
  coneAt(Steel, 4, 0.046, 0.0, 0.105, [0.253, -0.201, 1.000], [0, -0.045, 0], 'rv_haft_spike');
  const H = [0.262, -0.204, 0.872];
  const ax = (dx, dz) => [H[0] + dx, H[1] - 0.028, H[2] + dz];
  // huge notched steel crescent blade
  const bladePts = [
    [0.010, 0.105], [0.060, 0.150], [0.112, 0.162], [0.138, 0.120],
    [0.128, 0.092], [0.150, 0.052], [0.146, -0.020], [0.122, -0.088],
    [0.088, -0.148], [0.058, -0.138], [0.030, -0.112], [0.010, -0.110],
  ].map(([dx, dz]) => ax(dx, dz));
  plate(Steel, bladePts, [0, 0.056, 0], 0, 'rv_axe_blade');
  // layered rust overlay spine with rivets on the blade face
  const overlayPts = [
    [0.020, 0.092], [0.066, 0.128], [0.106, 0.134], [0.112, 0.070],
    [0.090, 0.000], [0.072, -0.058], [0.040, -0.088], [0.020, -0.070],
  ].map(([dx, dz]) => [H[0] + dx, H[1] - 0.056, H[2] + dz]);
  plate(Rust, overlayPts, [0, 0.018, 0], 0, 'rv_axe_overlay');
  octaAt(Steel, [0.017, 0.012, 0.018], [H[0] + 0.048, H[1] - 0.079, H[2] + 0.088], null, 'rv_axe_rivet');
  octaAt(Steel, [0.017, 0.012, 0.018], [H[0] + 0.082, H[1] - 0.079, H[2] + 0.028], null, 'rv_axe_rivet');
  // rusty back fluke (layered rust) + socket block with steel collars + skull rivet
  const flukePts = [
    [-0.008, 0.082], [-0.058, 0.120], [-0.090, 0.064], [-0.098, -0.010],
    [-0.070, -0.070], [-0.022, -0.092], [-0.008, -0.060],
  ].map(([dx, dz]) => [H[0] + dx, H[1] - 0.018, H[2] + dz]);
  plate(Rust, flukePts, [0, 0.046, 0], 0, 'rv_axe_fluke');
  shapeAt(Rust, [0.140, 0.086, 0.175], H, [0, -0.04, 0], null, 0.022, 'rv_axe_socket');
  boxAt(Steel, [0.148, 0.092, 0.026], [H[0], H[1], H[2] + 0.040], [0, -0.04, 0], 0, 'rv_axe_collar');
  octaAt(Ivory, [0.030, 0.016, 0.038], [H[0], H[1] - 0.068, H[2] - 0.012], null, 'rv_axe_boss');
  // red cloth strip + tooth charm under the socket
  shapeAt(Red, [0.042, 0.022, 0.112], [H[0] - 0.030, H[1] - 0.012, H[2] - 0.150], [0.06, 0.10, 0.05], dTaperBot(0.7, 1), 0, 'rv_axe_cloth');
  octaAt(Ivory, [0.016, 0.012, 0.020], [H[0] - 0.030, H[1] - 0.028, H[2] - 0.098], null, 'rv_axe_charm');

  // --- looted hooked cleaver (-X hand) with rust spine + rivets ---
  const clC = [-0.330, -0.170, 0.505];
  const clU = [0.030, -0.448, -0.893];
  const clPt = (dx, s) => [clC[0] + dx, clC[1] + clU[1] * s, clC[2] + clU[2] * s];
  limb(Leather, [-0.330, -0.150, 0.600], [clC[0], clC[1] + 0.004, clC[2] + 0.014], 0.028, 0.030, 6, 'rv_cleaver_grip');
  octaAt(Steel, [0.024, 0.024, 0.026], [-0.330, -0.146, 0.616], null, 'rv_cleaver_pommel');
  beam(Rust, [clC[0] - 0.070, clC[1] - 0.006, clC[2] + 0.012], [clC[0] + 0.070, clC[1] - 0.006, clC[2] + 0.012], 0.032, 0.040, 0, 'rv_cleaver_guard', [1, 0, 0]);
  const cleaverPts = [
    [-0.070, 0.020], [-0.080, 0.110], [-0.074, 0.250], [-0.040, 0.345], [0.010, 0.390],
    [0.056, 0.345], [0.072, 0.250], [0.060, 0.150], [0.078, 0.095], [0.066, 0.060], [0.056, 0.020],
  ].map(([dx, s]) => clPt(dx, s));
  plate(Steel, cleaverPts, [0, 0.036, 0], 0, 'rv_cleaver_blade');
  const spinePts = [
    [-0.070, 0.035], [-0.078, 0.115], [-0.070, 0.245], [-0.042, 0.325], [-0.012, 0.300],
    [-0.030, 0.180], [-0.036, 0.080], [-0.034, 0.035],
  ].map(([dx, s]) => { const p = clPt(dx, s); return [p[0], p[1] - 0.022, p[2]]; });
  plate(Rust, spinePts, [0, 0.014, 0], 0, 'rv_cleaver_spine');
  const cr1 = clPt(-0.050, 0.300);
  octaAt(Steel, [0.014, 0.012, 0.016], [cr1[0], cr1[1] - 0.026, cr1[2]], null, 'rv_cleaver_rivet');
  const cr2 = clPt(-0.052, 0.190);
  octaAt(Steel, [0.014, 0.012, 0.016], [cr2[0], cr2[1] - 0.026, cr2[2]], null, 'rv_cleaver_rivet');
  const cr3 = clPt(-0.050, 0.085);
  octaAt(Ivory, [0.016, 0.012, 0.018], [cr3[0], cr3[1] - 0.026, cr3[2]], null, 'rv_cleaver_rivet');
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
  scene.render.resolution_x = 500;
  scene.render.resolution_y = 500;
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

function costBreakdown() {
  const agg = {};
  for (let i = 0; i < costLog.length; i++) {
    const n = costLog[i][0].replace(/\.\d+$/, '');
    agg[n] = (agg[n] || 0) + costLog[i][1];
  }
  const arr = Object.keys(agg).map((k) => [k, agg[k]]);
  arr.sort((a, b) => b[1] - a[1]);
  return arr.map((p) => `${p[0]}=${p[1]}`).join(', ');
}

let validationErrors = [];

function finalizeStats(name, cfg) {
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
  const problems = [];
  if (tris > 2800) problems.push(`over triangle budget (${tris} > 2800)`);
  if (matList.length > 7) problems.push(`over material budget (${matList.length} > 7)`);
  if (Math.abs(mn[2]) > 0.004) problems.push(`feet not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < cfg.hmin || mx[2] > cfg.hmax) {
    problems.push(`height out of range [${cfg.hmin}, ${cfg.hmax}] (maxZ=${mx[2].toFixed(4)})`);
  }
  const lim = 0.42 + 1e-4;
  if (Math.abs(mn[0]) > lim || Math.abs(mx[0]) > lim || Math.abs(mn[1]) > lim || Math.abs(mx[1]) > lim) {
    problems.push(`footprint out of bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  if (problems.length) {
    validationErrors.push(`${name}: VALIDATION FAILED :: ${problems.join(' | ')} :: tris=${tris} mats=${matList.length} :: COSTS[${costBreakdown()}]`);
    D.objects.remove(ob, { do_unlink: true });
    return null;
  }
  return {
    ob, tris, verts: mesh.vertices.length, materials: matList, height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
  };
}

async function exportMini(name, cfg) {
  const st = finalizeStats(name, cfg);
  if (!st) return null; // validation failed; collected for end-of-preflight throw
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - Iteration QA (char05)`,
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
  { key: 'faye', name: 'mini_faye', fn: buildFaye, hmin: 0.92, hmax: 1.08 },
  { key: 'armory_reaver', name: 'mini_armory_reaver', fn: buildArmoryReaver, hmin: 0.92, hmax: 1.08 },
];

await buildStage();

// Pass 1: build + validate both minis; throw before any export/render on violations.
for (const b of BUILDERS) {
  parts = [];
  costLog = [];
  b.fn();
  finalizeStats(b.name, b);
  cleanupMini();
}
if (validationErrors.length) {
  throw new Error(`PREFLIGHT FAILED :: ${validationErrors.join(' || ')}`);
}

// Pass 2: rebuild, export and render QA.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  costLog = [];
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

if (validationErrors.length) {
  throw new Error(`PREFLIGHT FAILED :: ${validationErrors.join(' || ')}`);
}
return { minis: results };
