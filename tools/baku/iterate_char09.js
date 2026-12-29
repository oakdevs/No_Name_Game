// Baku Psychoscript: Wave 2 detail/uniqueness iteration pass for group char09
//   assets/models/units/mini_frost_caster.glb  (Rime Acolyte, mage, 0.92-1.08)
//   assets/models/units/mini_goblin_raider.glb (Snaggletooth, archer, 0.92-1.08)
// Single joined multi-material GLB each (<=2800 tris, <=7 Principled mats),
// plus 4-angle QA contact sheets at /tmp/baku_qa/iterate_<key>.png.
//
// Run (inside the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char09"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char09.js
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
// Geometry helpers (world-space baked parts, identity object transforms)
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
    end_fill_type: 'NGON',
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

function ringLoft(mat, rings, sides, smooth, name, cx, cy) {
  const rr = rings.map((r) => ({
    z: r.z, rx: r.rx, ry: r.ry ?? r.rx,
    cx: (r.cx ?? 0) + (cx || 0), cy: (r.cy ?? 0) + (cy || 0), twist: r.twist,
  }));
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rr.length; i++) {
    const r = rr[i];
    const start = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      verts.push([r.cx + Math.cos(a) * r.rx, r.cy + Math.sin(a) * r.ry, r.z]);
    }
    ringIdx.push(start);
  }
  const faces = [];
  for (let i = 0; i < rr.length - 1; i++) {
    const A = ringIdx[i], B = ringIdx[i + 1];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  const cap0 = [];
  for (let s = sides - 1; s >= 0; s--) cap0.push(ringIdx[0] + s);
  faces.push(cap0);
  const A = ringIdx[rr.length - 1];
  const capN = [];
  for (let s = 0; s < sides; s++) capN.push(A + s);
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

// Closed ribbon strip.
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
    bpy.ops.mesh.primitive_cone_add({ vertices: 4, radius1: 1, radius2: 0, depth: 1, end_fill_type: 'NGON' });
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

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

// Band (short limb) along a->b between fractions t0..t1 with radii interpolation.
function sleeveBand(mat, a, b, t0, t1, r0, r1, sides, name) {
  return limb(mat, lerp3(a, b, t0), lerp3(a, b, t1), r0, r1, sides || 8, name);
}

// ---------------------------------------------------------------------------
// 1. frost_caster — "Rime Acolyte": layered blue/white robes with white peplum
//    over-skirt, pointed hem panel with glowing rune column, rune-studded hem,
//    pointed floppy hood + white fringe + silver frost circlet, wide white cape
//    with pale hem and a 6-arm snowflake emblem, bell sleeves with white cuffs,
//    open casting palm with fingers + frost shard cluster, ornate silver clawed
//    staff cradling a 5-crystal cluster, hip tome + scroll tube.
// ---------------------------------------------------------------------------

function buildFrostCaster() {
  const Robe = makeMat('AcolyteDeepBlue', '#28528f', 0.74, 0.0);
  const White = makeMat('AcolyteIceWhite', '#e9eff7', 0.70, 0.0);
  const Pale = makeMat('AcolytePaleBlue', '#77aade', 0.64, 0.0);
  const Silver = makeMat('AcolyteSilver', '#c8d3e2', 0.32, 0.68);
  const Skin = makeMat('AcolyteSkin', '#d7dfe0', 0.62, 0.0);
  const Crystal = makeMat('AcolyteCrystal', '#84ccef', 0.20, 0.08);
  const Glow = makeMat('AcolyteGlow', '#6fdcff', 0.25, 0.0, '#4fd0ff', 2.6);

  // ---- shoes peeking under hem ----
  for (const sx of [-1, 1]) {
    boxAt(Robe, [0.115, 0.19, 0.085], [sx * 0.095, -0.085, 0.0425], [0, 0, sx * 0.08], 0.020, 'ac_shoe');
    boxAt(Pale, [0.070, 0.030, 0.032], [sx * 0.096, -0.176, 0.052], null, 0, 'ac_shoe_trim');
  }

  // ---- deep-blue A-line under-robe ----
  ringLoft(Robe, [
    { z: 0.050, rx: 0.215, ry: 0.172, cy: 0.012 },
    { z: 0.140, rx: 0.206, ry: 0.164, cy: 0.010 },
    { z: 0.280, rx: 0.186, ry: 0.147, cy: 0.006 },
    { z: 0.440, rx: 0.160, ry: 0.125, cy: 0.001 },
    { z: 0.570, rx: 0.140, ry: 0.110 },
    { z: 0.665, rx: 0.120, ry: 0.098 },
  ], 10, false, 'ac_robe');

  // ---- layered hem: white band, pale band, robe, pale rune band + glow studs ----
  ringLoft(White, [
    { z: 0.030, rx: 0.222, ry: 0.178, cy: 0.012 },
    { z: 0.072, rx: 0.220, ry: 0.176, cy: 0.012 },
    { z: 0.085, rx: 0.217, ry: 0.174, cy: 0.012 },
  ], 10, false, 'ac_hem_white');
  ringLoft(Pale, [
    { z: 0.085, rx: 0.216, ry: 0.173, cy: 0.012 },
    { z: 0.105, rx: 0.213, ry: 0.170, cy: 0.012 },
  ], 10, false, 'ac_hem_pale');
  ringLoft(Pale, [
    { z: 0.155, rx: 0.210, ry: 0.168, cy: 0.008 },
    { z: 0.174, rx: 0.207, ry: 0.165, cy: 0.008 },
  ], 10, false, 'ac_hem_rune_band');
  for (const da of [-0.56, 0, 0.56]) {
    const a = -Math.PI / 2 + da;
    const rx = 0.2105, ry = 0.1685, cy = 0.008;
    const px = Math.cos(a) * rx, py = cy + Math.sin(a) * ry;
    boxAt(Glow, [0.024, 0.016, 0.024], [px, py, 0.1645], [0, Math.PI / 4, a + Math.PI / 2], 0, 'ac_hem_rune');
  }

  // ---- white peplum over-skirt with pale trim ----
  ringLoft(Pale, [
    { z: 0.424, rx: 0.182, ry: 0.143, cy: 0.004 },
    { z: 0.452, rx: 0.181, ry: 0.142, cy: 0.004 },
  ], 10, false, 'ac_peplum_trim');
  ringLoft(White, [
    { z: 0.444, rx: 0.178, ry: 0.140, cy: 0.004 },
    { z: 0.505, rx: 0.169, ry: 0.132, cy: 0.003 },
    { z: 0.580, rx: 0.150, ry: 0.118, cy: 0.001 },
  ], 10, false, 'ac_peplum');

  // ---- pale sash + silver diamond buckle with glow gem ----
  ringLoft(Pale, [
    { z: 0.552, rx: 0.163, ry: 0.128, cy: 0.001 },
    { z: 0.572, rx: 0.166, ry: 0.130, cy: 0.001 },
    { z: 0.594, rx: 0.156, ry: 0.123, cy: 0.0 },
  ], 10, false, 'ac_sash');
  boxAt(Silver, [0.074, 0.030, 0.070], [0, -0.130, 0.572], [0, Math.PI / 4, 0], 0.008, 'ac_buckle');
  icoAt(Glow, [0.022, 0.015, 0.026], [0, -0.150, 0.572], null, 1, 'ac_buckle_gem');

  // ---- pointed white hem panel with pale stripe + glowing rune column ----
  const PM = TRS([0, -0.163, 0.3325], [-0.108, 0, 0], null);
  extrudePoly(White, [
    [-0.060, 0.2325], [0.060, 0.2325], [0.064, 0.10],
    [0.070, -0.16], [0.0, -0.2325], [-0.070, -0.16], [-0.064, 0.10],
  ], 0.030, PM, 0.008, 'ac_panel');
  boxWithM(Pale, [0.032, 0.016, 0.40], PM.matmul(TRS([0, -0.020, -0.005], null, null)), 0, 'ac_panel_stripe');
  const runes = [[-0.135, 0.046], [-0.040, 0.040], [0.055, 0.032]];
  for (let i = 0; i < runes.length; i++) {
    const rz = runes[i][0], rs = runes[i][1];
    boxWithM(Glow, [rs, 0.012, rs], PM.matmul(TRS([0, -0.030, rz], [0, Math.PI / 4, 0], null)), 0, 'ac_panel_rune');
  }

  // ---- white shoulder mantle, pale trim, glow studs, standing collar wings ----
  ringLoft(White, [
    { z: 0.606, rx: 0.200, ry: 0.156 },
    { z: 0.636, rx: 0.214, ry: 0.166 },
    { z: 0.705, rx: 0.168, ry: 0.136 },
    { z: 0.754, rx: 0.098, ry: 0.086 },
  ], 10, false, 'ac_mantle');
  ringLoft(Pale, [
    { z: 0.598, rx: 0.205, ry: 0.160 },
    { z: 0.628, rx: 0.217, ry: 0.168 },
  ], 10, false, 'ac_mantle_trim');
  for (const sx of [-1, 1]) {
    octa(Glow, [0.016, 0.014, 0.022], [sx * 0.101, -0.146, 0.654], [-0.25, 0, sx * 0.55], 'ac_mantle_stud');
    limb(White, [sx * 0.065, 0.055, 0.742], [sx * 0.106, 0.088, 0.832], 0.040, 0.016, 5, 'ac_collar_wing');
  }

  // ---- wide white cape with pale hem ----
  ribbon(White, [
    [0.0, 0.112, 0.716],
    [0.012, 0.175, 0.610],
    [0.030, 0.238, 0.470],
    [0.052, 0.292, 0.310],
    [0.072, 0.330, 0.150],
  ], [0.150, 0.178, 0.198, 0.212, 0.200], 0.012, [1, 0, 0], 'ac_cape');
  ribbon(Pale, [
    [0.055, 0.298, 0.280],
    [0.064, 0.316, 0.210],
    [0.072, 0.330, 0.148],
  ], [0.207, 0.206, 0.196], 0.016, [1, 0, 0], 'ac_cape_trim');
  // 6-arm snowflake emblem embroidered on the cape back
  const EM = TRS([0.046, 0.286, 0.405], [0.36, 0, 0], null);
  for (const ang of [0, Math.PI / 3, (2 * Math.PI) / 3]) {
    const armM = EM.matmul(TRS([0, 0, 0], [0, ang, 0], null));
    boxWithM(Pale, [0.150, 0.016, 0.018], armM, 0, 'ac_snow_arm');
    for (const sgn of [-1, 1]) {
      boxWithM(Pale, [0.042, 0.014, 0.014], armM.matmul(TRS([0.052, 0, 0], [0, sgn * Math.PI / 4, 0], null)), 0, 'ac_snow_branch');
    }
  }
  octa(Glow, [0.028, 0.020, 0.034], [0.046, 0.300, 0.405], [0.36, 0, 0], 'ac_snow_core');

  // ---- pointed deep-blue hood with floppy peak, flaps + trim ----
  icoAt(Robe, [0.147, 0.140, 0.150], [0, 0.035, 0.885], null, 2, 'ac_hood', true);
  limb(Robe, [0.0, 0.092, 0.985], [0.022, 0.186, 1.032], 0.072, 0.042, 6, 'ac_hood_peak1');
  limb(Robe, [0.022, 0.186, 1.032], [0.050, 0.262, 1.022], 0.040, 0.007, 6, 'ac_hood_peak2');
  for (const sx of [-1, 1]) {
    limb(Robe, [sx * 0.112, 0.005, 0.905], [sx * 0.128, -0.035, 0.768], 0.062, 0.036, 6, 'ac_hood_flap');
    limb(White, [sx * 0.128, -0.035, 0.772], [sx * 0.130, -0.040, 0.742], 0.039, 0.030, 6, 'ac_hood_flap_trim');
    limb(Skin, [sx * 0.092, -0.045, 0.878], [sx * 0.206, -0.020, 0.926], 0.028, 0.004, 5, 'ac_ear');
  }
  tubePolyline(White, [
    [-0.118, -0.045, 0.800],
    [-0.114, -0.078, 0.888],
    [-0.080, -0.108, 0.962],
    [0.0, -0.122, 0.986],
    [0.080, -0.108, 0.962],
    [0.114, -0.078, 0.888],
    [0.118, -0.045, 0.800],
  ], [0.020, 0.026, 0.028, 0.030, 0.028, 0.026, 0.020], 5, [0, 1, 0], 'ac_hood_rim');

  // ---- neck, face, glowing eyes, white fringe, silver frost circlet ----
  limb(Skin, [0, -0.005, 0.750], [0, -0.025, 0.820], 0.046, 0.044, 8, 'ac_neck');
  icoAt(Skin, [0.090, 0.086, 0.100], [0, -0.052, 0.875], null, 2, 'ac_head', true);
  limb(Skin, [0, -0.132, 0.870], [0, -0.152, 0.858], 0.013, 0.007, 5, 'ac_nose');
  boxAt(Robe, [0.026, 0.008, 0.007], [0, -0.136, 0.836], null, 0, 'ac_mouth');
  for (const sx of [-1, 1]) {
    icoAt(Glow, [0.026, 0.012, 0.016], [sx * 0.038, -0.133, 0.884], [0, sx * 0.15, 0], 1, 'ac_eye');
    boxAt(Robe, [0.052, 0.014, 0.011], [sx * 0.039, -0.134, 0.899], [0, -sx * 0.14, 0], 0, 'ac_lash');
    boxAt(Pale, [0.050, 0.016, 0.010], [sx * 0.040, -0.131, 0.911], [0, -sx * 0.22, 0], 0, 'ac_brow');
    limb(White, [sx * 0.060, -0.090, 0.962], [sx * 0.068, -0.126, 0.922], 0.020, 0.005, 4, 'ac_fringe_side');
    limb(White, [sx * 0.092, -0.068, 0.944], [sx * 0.100, -0.100, 0.798], 0.024, 0.008, 5, 'ac_fringe_lock');
  }
  limb(White, [0, -0.092, 0.964], [0, -0.134, 0.926], 0.024, 0.005, 4, 'ac_fringe_c');
  limb(White, [-0.032, -0.094, 0.962], [-0.034, -0.134, 0.930], 0.020, 0.005, 4, 'ac_fringe_l');
  limb(White, [0.032, -0.094, 0.962], [0.034, -0.134, 0.930], 0.020, 0.005, 4, 'ac_fringe_r');
  // silver circlet band across the brow + glow gem + side prongs
  tubePolyline(Silver, [
    [-0.088, -0.112, 0.936],
    [-0.046, -0.133, 0.950],
    [0.0, -0.139, 0.954],
    [0.046, -0.133, 0.950],
    [0.088, -0.112, 0.936],
  ], 0.011, 4, [0, 1, 0], 'ac_circlet');
  octa(Glow, [0.020, 0.015, 0.030], [0, -0.146, 0.955], null, 'ac_circlet_gem');
  for (const sx of [-1, 1]) {
    limb(Silver, [sx * 0.086, -0.108, 0.940], [sx * 0.100, -0.118, 0.988], 0.012, 0.004, 3, 'ac_circlet_prong');
  }

  // ---- right arm (-X): bell sleeve + white cuff, gripping the staff ----
  limb(Robe, [-0.155, 0.0, 0.665], [-0.238, -0.038, 0.585], 0.062, 0.052, 8, 'ac_uarm_r');
  limb(Pale, [-0.238, -0.038, 0.585], [-0.272, -0.100, 0.622], 0.054, 0.084, 8, 'ac_cuff_r');
  limb(White, [-0.272, -0.100, 0.622], [-0.278, -0.111, 0.629], 0.087, 0.078, 8, 'ac_cuff_rim_r');
  limb(Skin, [-0.276, -0.108, 0.628], [-0.289, -0.136, 0.652], 0.034, 0.032, 6, 'ac_wrist_r');
  icoAt(Skin, [0.042, 0.042, 0.046], [-0.289, -0.142, 0.660], null, 1, 'ac_hand_r');
  limb(Skin, [-0.268, -0.134, 0.676], [-0.280, -0.160, 0.682], 0.016, 0.010, 5, 'ac_thumb_r');

  // ---- ornate silver clawed staff with multi-crystal cluster ----
  const sx = -0.289, sy = -0.152;
  limb(Pale, [sx, sy, 0.000], [sx, sy, 0.034], 0.004, 0.020, 6, 'ac_staff_tip');
  limb(Silver, [sx, sy, 0.030], [sx, sy, 0.105], 0.020, 0.025, 6, 'ac_staff_ferrule');
  limb(Pale, [sx, sy, 0.100], [sx, sy, 0.128], 0.027, 0.027, 6, 'ac_staff_ferrule_band');
  limb(Silver, [sx, sy, 0.120], [sx, sy, 0.900], 0.016, 0.014, 6, 'ac_staff_shaft');
  for (const zz of [0.245, 0.365, 0.815]) {
    limb(Pale, [sx, sy, zz], [sx, sy, zz + 0.022], 0.021, 0.021, 5, 'ac_staff_wrap');
  }
  limb(Robe, [sx, sy, 0.596], [sx, sy, 0.702], 0.0245, 0.0245, 6, 'ac_staff_grip');
  limb(Pale, [sx, sy, 0.590], [sx, sy, 0.604], 0.028, 0.028, 6, 'ac_staff_grip_b0');
  limb(Pale, [sx, sy, 0.694], [sx, sy, 0.708], 0.028, 0.028, 6, 'ac_staff_grip_b1');
  limb(Silver, [sx, sy, 0.884], [sx, sy, 0.912], 0.022, 0.034, 6, 'ac_staff_collar');
  limb(Pale, [sx, sy, 0.906], [sx, sy, 0.918], 0.037, 0.037, 6, 'ac_staff_collar_ring');
  limb(Silver, [sx, sy, 0.912], [sx, sy, 0.940], 0.034, 0.060, 6, 'ac_staff_head');
  limb(Silver, [sx, sy, 0.938], [sx, sy, 0.956], 0.062, 0.050, 6, 'ac_staff_cup');
  limb(Silver, [sx, sy, 0.954], [sx, sy, 0.978], 0.044, 0.030, 6, 'ac_staff_core_seat');
  // four curved claw prongs
  tubePolyline(Silver, [[sx - 0.034, sy, 0.942], [sx - 0.066, sy, 0.976], [sx - 0.064, sy, 1.012], [sx - 0.034, sy, 1.032]],
    [0.022, 0.018, 0.013, 0.004], 3, [0, 1, 0], 'ac_prong_l');
  tubePolyline(Silver, [[sx + 0.034, sy, 0.942], [sx + 0.066, sy, 0.976], [sx + 0.064, sy, 1.012], [sx + 0.034, sy, 1.032]],
    [0.022, 0.018, 0.013, 0.004], 3, [0, 1, 0], 'ac_prong_r');
  tubePolyline(Silver, [[sx, sy - 0.034, 0.942], [sx, sy - 0.068, 0.976], [sx, sy - 0.066, 1.012], [sx, sy - 0.036, 1.032]],
    [0.022, 0.018, 0.013, 0.004], 3, [1, 0, 0], 'ac_prong_f');
  tubePolyline(Silver, [[sx, sy + 0.034, 0.942], [sx, sy + 0.068, 0.976], [sx, sy + 0.066, 1.012], [sx, sy + 0.036, 1.032]],
    [0.022, 0.018, 0.013, 0.004], 3, [1, 0, 0], 'ac_prong_b');
  // crystal cluster
  limb(Crystal, [sx, sy, 0.962], [sx, sy, 1.072], 0.046, 0.004, 5, 'ac_crystal_main');
  limb(Crystal, [sx - 0.020, sy, 0.972], [sx - 0.052, sy + 0.002, 1.042], 0.026, 0.003, 5, 'ac_crystal_l');
  limb(Crystal, [sx + 0.020, sy, 0.972], [sx + 0.052, sy + 0.002, 1.042], 0.026, 0.003, 5, 'ac_crystal_r');
  limb(Crystal, [sx, sy - 0.022, 0.972], [sx, sy - 0.052, 1.030], 0.021, 0.002, 5, 'ac_crystal_f');
  limb(Crystal, [sx, sy + 0.020, 0.970], [sx, sy + 0.046, 1.022], 0.019, 0.002, 5, 'ac_crystal_b');
  icoAt(Glow, [0.027, 0.027, 0.036], [sx, sy - 0.018, 0.998], null, 1, 'ac_crystal_core');

  // ---- left arm (+X): bell sleeve + open casting palm with fingers ----
  limb(Robe, [0.155, 0.0, 0.665], [0.228, -0.048, 0.592], 0.062, 0.052, 8, 'ac_uarm_l');
  limb(Pale, [0.228, -0.048, 0.592], [0.226, -0.128, 0.628], 0.052, 0.082, 8, 'ac_cuff_l');
  limb(White, [0.226, -0.128, 0.628], [0.224, -0.142, 0.636], 0.085, 0.076, 8, 'ac_cuff_rim_l');
  limb(Skin, [0.222, -0.140, 0.634], [0.204, -0.190, 0.664], 0.034, 0.032, 6, 'ac_wrist_l');
  icoAt(Skin, [0.044, 0.048, 0.021], [0.198, -0.214, 0.668], [0.52, 0, 0.18], 1, 'ac_palm_l', true);
  const fBase = [[0.170, -0.246, 0.674], [0.188, -0.250, 0.676], [0.208, -0.250, 0.676], [0.226, -0.246, 0.674]];
  const fTip = [[0.154, -0.284, 0.700], [0.180, -0.296, 0.710], [0.212, -0.296, 0.710], [0.246, -0.282, 0.698]];
  for (let i = 0; i < 4; i++) {
    limb(Skin, fBase[i], fTip[i], 0.0125, 0.007, 4, 'ac_finger');
  }
  limb(Skin, [0.164, -0.206, 0.672], [0.138, -0.240, 0.688], 0.013, 0.007, 4, 'ac_thumb_l');
  // floating frost shard cluster
  octa(Glow, [0.034, 0.030, 0.062], [0.202, -0.246, 0.800], [0.14, 0.22, 0.18], 'ac_frost_shard');
  octa(Crystal, [0.019, 0.018, 0.034], [0.150, -0.236, 0.756], [0.10, 0.35, 0.20], 'ac_frost_shard_l');
  octa(Crystal, [0.018, 0.017, 0.030], [0.256, -0.242, 0.764], [0.20, -0.30, 0.10], 'ac_frost_shard_r');
  octa(Crystal, [0.011, 0.011, 0.018], [0.180, -0.276, 0.718], [0.3, 0.2, 0.1], 'ac_frost_mote_1');
  octa(Glow, [0.010, 0.010, 0.016], [0.236, -0.222, 0.856], [0.2, -0.2, 0.3], 'ac_frost_mote_2');
  octa(Crystal, [0.011, 0.011, 0.017], [0.138, -0.206, 0.818], [0.5, 0.3, 0.0], 'ac_frost_mote_3');

  // ---- hip tome (+X) and scroll tube (-X) ----
  const BM = TRS([0.178, 0.012, 0.470], [0.06, 0.10, -0.22], null);
  boxWithM(Pale, [0.036, 0.110, 0.140], BM, 0.008, 'ac_tome_cover');
  boxWithM(White, [0.030, 0.100, 0.128], BM.matmul(TRS([0.008, 0, 0], null, null)), 0, 'ac_tome_pages');
  boxWithM(Silver, [0.012, 0.030, 0.052], BM.matmul(TRS([0.021, -0.026, 0], null, null)), 0, 'ac_tome_clasp');
  boxWithM(Glow, [0.010, 0.016, 0.018], BM.matmul(TRS([0.027, -0.026, 0], null, null)), 0, 'ac_tome_gem');
  limb(Pale, [0.148, 0.006, 0.556], [0.170, 0.010, 0.532], 0.013, 0.011, 5, 'ac_tome_strap');
  limb(White, [-0.158, 0.050, 0.420], [-0.150, 0.042, 0.575], 0.028, 0.028, 6, 'ac_scroll');
  limb(Pale, [-0.1598, 0.0508, 0.402], [-0.158, 0.050, 0.434], 0.034, 0.032, 4, 'ac_scroll_cap_b');
  limb(Pale, [-0.150, 0.042, 0.562], [-0.1478, 0.040, 0.594], 0.032, 0.034, 4, 'ac_scroll_cap_t');
  limb(Pale, [-0.1542, 0.0462, 0.486], [-0.1536, 0.0456, 0.510], 0.031, 0.031, 4, 'ac_scroll_band');
  limb(Pale, [-0.146, 0.030, 0.560], [-0.154, 0.047, 0.552], 0.012, 0.012, 4, 'ac_scroll_strap');
}

// ---------------------------------------------------------------------------
// 2. goblin_raider — "Snaggletooth": bigger expressive head (huge notched ears
//    with a bronze hoop earring, hooked drooping nose, heavy brow ridge,
//    jutting underbite jaw with big lower tusks + snaggle teeth, wide eyes),
//    slouchy patched sack cap with drooping tail and tucked feather, layered
//    ragged orange desert scarf with trailing tails, stitched tunic + ragged
//    tabard, belt pouches, dangling looted trinkets, wrapped forearms/shins,
//    bare three-toed clawed goblin feet, detailed recurve shortbow with
//    nocked arrow, back quiver with four varied-fletching arrows.
// ---------------------------------------------------------------------------

function buildGoblinRaider() {
  const Green = makeMat('GoblinGreen', '#7fa94a', 0.62, 0.0);
  const Leather = makeMat('GoblinLeather', '#6b4325', 0.78, 0.0);
  const Sack = makeMat('GoblinSackCloth', '#b28a5a', 0.86, 0.0);
  const Scarf = makeMat('GoblinScarfOrange', '#d0662f', 0.78, 0.0);
  const Wood = makeMat('GoblinBowWood', '#8a5a30', 0.68, 0.0);
  const Ivory = makeMat('GoblinBoneIvory', '#f0e5c9', 0.52, 0.0);
  const Dark = makeMat('GoblinDarkBronze', '#33251a', 0.48, 0.35);

  // ---- bare three-toed clawed goblin feet + wrapped ankles ----
  for (const sx of [-1, 1]) {
    icoAt(Green, [0.058, 0.088, 0.042], [sx * 0.103, -0.052, 0.042], [0, 0, sx * 0.12], 1, 'gb_foot', true);
    for (const k of [-1, 0, 1]) {
      const tx0 = sx * 0.103 + k * 0.034;
      const tx1 = sx * 0.103 + k * 0.054 + sx * 0.006;
      const ty0 = -0.116 - (k === 0 ? 0.010 : 0.0);
      const ty1 = ty0 - 0.050;
      limb(Green, [tx0, ty0, 0.033], [tx1, ty1, 0.023], 0.024, 0.017, 4, 'gb_toe');
      limb(Ivory, [tx1, ty1, 0.023], [tx1 + k * 0.006, ty1 - 0.030, 0.009], 0.014, 0.002, 3, 'gb_toe_claw');
    }
    limb(Sack, [sx * 0.103, -0.010, 0.068], [sx * 0.102, -0.008, 0.102], 0.053, 0.049, 5, 'gb_ankle_wrap1');
    limb(Sack, [sx * 0.102, -0.008, 0.104], [sx * 0.101, -0.006, 0.132], 0.050, 0.046, 5, 'gb_ankle_wrap2');
    limb(Scarf, [sx * 0.101, -0.006, 0.135], [sx * 0.100, -0.004, 0.147], 0.048, 0.046, 5, 'gb_ankle_cord');
    // wiry bent green legs
    limb(Green, [sx * 0.100, -0.005, 0.140], [sx * 0.108, -0.012, 0.285], 0.040, 0.047, 8, 'gb_shin');
    icoAt(Green, [0.049, 0.050, 0.045], [sx * 0.108, -0.012, 0.285], null, 1, 'gb_knee');
    limb(Green, [sx * 0.078, 0.020, 0.425], [sx * 0.108, -0.012, 0.285], 0.062, 0.046, 8, 'gb_thigh');
  }

  // ---- leather hips, tunic, ragged side flap, belt, tabard, pouch strap ----
  ringLoft(Leather, [
    { z: 0.385, rx: 0.144, ry: 0.106 },
    { z: 0.440, rx: 0.140, ry: 0.102 },
    { z: 0.500, rx: 0.126, ry: 0.094 },
  ], 8, false, 'gb_hips');
  ribbon(Leather, [
    [-0.128, -0.040, 0.462], [-0.150, -0.050, 0.400], [-0.158, -0.058, 0.335],
  ], [0.050, 0.055, 0.040], 0.008, [0, 1, 0], 'gb_hip_flap');
  ringLoft(Leather, [
    { z: 0.455, rx: 0.136, ry: 0.100 },
    { z: 0.545, rx: 0.150, ry: 0.107 },
    { z: 0.630, rx: 0.160, ry: 0.111 },
    { z: 0.685, rx: 0.124, ry: 0.091 },
    { z: 0.708, rx: 0.088, ry: 0.073 },
  ], 8, false, 'gb_tunic');
  ringLoft(Dark, [
    { z: 0.448, rx: 0.150, ry: 0.110 },
    { z: 0.481, rx: 0.148, ry: 0.108 },
  ], 8, false, 'gb_belt');
  boxAt(Ivory, [0.060, 0.022, 0.058], [0, -0.120, 0.465], [0, Math.PI / 4, 0], 0, 'gb_buckle');
  boxAt(Dark, [0.026, 0.022, 0.026], [0, -0.130, 0.465], [0, Math.PI / 4, 0], 0, 'gb_buckle_in');
  // ragged notched orange tabard
  extrudePoly(Scarf, [
    [-0.052, -0.005], [0.052, -0.005], [0.058, -0.180], [0.030, -0.232],
    [0.008, -0.196], [-0.020, -0.238], [-0.058, -0.180],
  ], 0.024, TRS([0, -0.118, 0.450], [-0.07, 0, 0], null), 0, 'gb_tabard');
  // sack-cloth shoulder strap + stitched chest patch
  beam(Sack, [0.110, -0.122, 0.682], [-0.115, -0.112, 0.502], 0.040, 0.026, 0, 'gb_strap');
  const PT = TRS([-0.076, -0.104, 0.604], [0.0, -0.12, 0.38], null);
  boxWithM(Sack, [0.052, 0.016, 0.048], PT, 0, 'gb_chest_patch');
  boxWithM(Dark, [0.014, 0.008, 0.006], PT.matmul(TRS([-0.018, -0.009, 0.020], null, null)), 0, 'gb_chest_stitch1');
  boxWithM(Dark, [0.014, 0.008, 0.006], PT.matmul(TRS([0.018, -0.009, -0.020], null, null)), 0, 'gb_chest_stitch2');

  // ---- belt pouches, back sack, dangling looted trinkets ----
  boxAt(Leather, [0.074, 0.056, 0.084], [-0.140, -0.060, 0.415], [0.05, 0.15, 0.45], 0.014, 'gb_pouch_r');
  boxAt(Sack, [0.078, 0.060, 0.026], [-0.142, -0.062, 0.452], [0.05, 0.15, 0.45], 0, 'gb_pouch_r_flap');
  octa(Ivory, [0.013, 0.010, 0.013], [-0.154, -0.090, 0.440], [0.4, 0, 0.45], 'gb_pouch_r_stud');
  boxAt(Sack, [0.060, 0.070, 0.076], [0.155, -0.028, 0.412], [0, 0.10, 0.25], 0.012, 'gb_pouch_l');
  boxAt(Leather, [0.064, 0.074, 0.026], [0.156, -0.029, 0.446], [0, 0.10, 0.25], 0, 'gb_pouch_l_flap');
  octa(Ivory, [0.012, 0.009, 0.012], [0.178, -0.052, 0.434], [0.1, 0, 0.25], 'gb_pouch_l_stud');
  icoAt(Sack, [0.058, 0.050, 0.066], [0.112, 0.112, 0.438], [0.1, 0, 0.2], 1, 'gb_back_sack', true);
  limb(Sack, [0.100, 0.100, 0.492], [0.096, 0.096, 0.516], 0.016, 0.020, 5, 'gb_back_sack_neck');
  limb(Scarf, [0.098, 0.098, 0.506], [0.097, 0.097, 0.514], 0.022, 0.022, 5, 'gb_back_sack_cord');
  // looted trinkets from belt: ivory coin, bronze trinket, bone fang
  limb(Dark, [0.070, -0.106, 0.454], [0.074, -0.128, 0.420], 0.006, 0.005, 4, 'gb_trinket_cord1');
  boxAt(Ivory, [0.030, 0.010, 0.030], [0.075, -0.132, 0.405], [0, Math.PI / 4, 0.1], 0, 'gb_coin');
  octa(Dark, [0.008, 0.005, 0.008], [0.075, -0.1385, 0.405], [0, 0, 0], 'gb_coin_hole');
  limb(Dark, [0.102, -0.096, 0.454], [0.112, -0.120, 0.412], 0.006, 0.005, 4, 'gb_trinket_cord2');
  octa(Dark, [0.022, 0.012, 0.027], [0.115, -0.124, 0.393], [0, 0, 0.2], 'gb_bronze_trinket');
  limb(Dark, [-0.072, -0.114, 0.452], [-0.078, -0.132, 0.418], 0.006, 0.005, 4, 'gb_trinket_cord3');
  limb(Ivory, [-0.078, -0.132, 0.416], [-0.082, -0.140, 0.374], 0.013, 0.003, 4, 'gb_bone_fang_trinket');

  // ---- layered ragged orange desert scarf + three trailing tails ----
  ringLoft(Scarf, [
    { z: 0.650, rx: 0.155, ry: 0.112, cy: -0.004 },
    { z: 0.668, rx: 0.159, ry: 0.116, cy: -0.002 },
  ], 8, false, 'gb_scarf_lower');
  ringLoft(Scarf, [
    { z: 0.662, rx: 0.150, ry: 0.108, cy: 0.004 },
    { z: 0.690, rx: 0.172, ry: 0.122, cy: 0.004 },
    { z: 0.724, rx: 0.152, ry: 0.110, cy: 0.006 },
    { z: 0.748, rx: 0.110, ry: 0.088, cy: 0.006 },
  ], 8, false, 'gb_scarf');
  ribbon(Scarf, [
    [0.045, 0.085, 0.705], [0.105, 0.155, 0.675], [0.160, 0.215, 0.590],
    [0.195, 0.250, 0.470], [0.215, 0.262, 0.355],
  ], [0.042, 0.058, 0.068, 0.062, 0.040], 0.008, [0, 0, 1], 'gb_scarf_tail1');
  ribbon(Scarf, [
    [0.020, 0.095, 0.688], [0.075, 0.160, 0.622], [0.110, 0.208, 0.520], [0.128, 0.230, 0.412],
  ], [0.032, 0.046, 0.046, 0.026], 0.007, [0, 0, 1], 'gb_scarf_tail2');
  ribbon(Scarf, [
    [0.080, -0.112, 0.700], [0.104, -0.128, 0.640], [0.096, -0.134, 0.575], [0.078, -0.130, 0.512],
  ], [0.030, 0.042, 0.040, 0.024], 0.008, [1, 0, 0], 'gb_scarf_front_tail');

  // ---- back quiver with wraps and four varied-fletching arrows ----
  limb(Leather, [-0.050, 0.135, 0.390], [-0.178, 0.182, 0.735], 0.046, 0.062, 8, 'gb_quiver');
  limb(Sack, [-0.062, 0.140, 0.425], [-0.085, 0.148, 0.480], 0.052, 0.055, 6, 'gb_quiver_wrap_b');
  limb(Scarf, [-0.118, 0.162, 0.585], [-0.132, 0.167, 0.615], 0.061, 0.063, 6, 'gb_quiver_wrap_m');
  limb(Sack, [-0.160, 0.176, 0.690], [-0.182, 0.183, 0.752], 0.068, 0.064, 8, 'gb_quiver_rim');
  const qTop = new Vector([-0.180, 0.183, 0.742]);
  const qDir = new Vector([-0.085, 0.025, 0.300]).normalized();
  const qOff = [[0.012, -0.014], [0.018, 0.012], [-0.012, 0.016], [-0.022, -0.008]];
  const qLen = [0.150, 0.122, 0.140, 0.158];
  const qFletch = [Ivory, Dark, Scarf, Ivory];
  for (let i = 0; i < 4; i++) {
    const off = new Vector([qOff[i][0], qOff[i][1], 0]);
    const s = qTop.sub(qDir.mul(0.04)).add(off);
    const e = qTop.add(qDir.mul(qLen[i])).add(off);
    limb(Wood, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.0065, 0.0065, 4, 'gb_qarrow');
    const tag = qTop.add(qDir.mul(qLen[i] - 0.042)).add(off);
    const F = frameMatrix([tag.x, tag.y, tag.z], [qDir.x, qDir.y, qDir.z], [1, 0, 0]);
    boxWithM(qFletch[i], [0.004, 0.042, 0.080], F, 0, 'gb_qfletch');
    boxWithM(qFletch[i], [0.042, 0.004, 0.080], F, 0, 'gb_qfletch2');
  }

  // ---- big expressive goblin head ----
  limb(Green, [0, -0.004, 0.700], [0, -0.030, 0.776], 0.050, 0.046, 8, 'gb_neck');
  icoAt(Green, [0.128, 0.118, 0.116], [0, -0.045, 0.846], null, 2, 'gb_head', true);
  // jutting underbite jaw + mouth + fangs + snaggle teeth
  icoAt(Green, [0.090, 0.070, 0.040], [0.004, -0.122, 0.790], null, 2, 'gb_jaw', true);
  boxAt(Dark, [0.096, 0.024, 0.016], [0, -0.155, 0.808], null, 0, 'gb_mouth');
  for (const sx of [-1, 1]) {
    limb(Ivory, [sx * 0.050, -0.166, 0.794], [sx * 0.060, -0.183, 0.854], 0.016, 0.003, 3, 'gb_fang');
    boxAt(Ivory, [0.016, 0.012, 0.020], [sx * 0.015, -0.173, 0.822], null, 0, 'gb_tooth_low');
    limb(Ivory, [sx * 0.080, -0.156, 0.833], [sx * 0.082, -0.165, 0.811], 0.011, 0.003, 3, 'gb_tooth_up');
  }
  // long hooked drooping nose
  limb(Green, [0, -0.130, 0.870], [0, -0.200, 0.852], 0.038, 0.026, 6, 'gb_nose1');
  limb(Green, [0, -0.200, 0.852], [0.006, -0.236, 0.828], 0.026, 0.011, 6, 'gb_nose2');
  icoAt(Green, [0.016, 0.016, 0.017], [0.007, -0.238, 0.824], null, 1, 'gb_nose_tip');
  // wide eyes, heavy dark brows + green brow ridge
  for (const sx of [-1, 1]) {
    icoAt(Ivory, [0.036, 0.018, 0.028], [sx * 0.052, -0.146, 0.876], [0, 0, sx * 0.15], 1, 'gb_eye');
    icoAt(Dark, [0.017, 0.010, 0.020], [sx * 0.047, -0.160, 0.873], null, 1, 'gb_pupil');
    boxAt(Dark, [0.064, 0.024, 0.018], [sx * 0.056, -0.146, 0.906], [0, -sx * 0.32, 0], 0, 'gb_brow');
    limb(Green, [sx * 0.018, -0.152, 0.914], [sx * 0.098, -0.124, 0.908], 0.018, 0.014, 4, 'gb_brow_ridge');
    // sideburn hair tufts
    limb(Dark, [sx * 0.088, -0.036, 0.940], [sx * 0.124, -0.030, 0.886], 0.020, 0.005, 4, 'gb_hair_tuft');
  }
  // huge pointed ears with orange inner ear + bronze hoop earring
  for (const sx of [-1, 1]) {
    limb(Green, [sx * 0.100, -0.020, 0.862], [sx * 0.216, 0.002, 0.896], 0.050, 0.030, 4, 'gb_ear1');
    limb(Green, [sx * 0.214, 0.002, 0.895], [sx * 0.302, 0.020, 0.936], 0.030, 0.003, 4, 'gb_ear2');
    limb(Scarf, [sx * 0.128, -0.040, 0.868], [sx * 0.205, -0.008, 0.892], 0.017, 0.004, 3, 'gb_ear_inner');
  }
  limb(Dark, [-0.232, 0.000, 0.900], [-0.232, 0.000, 0.862], 0.005, 0.005, 4, 'gb_earring_loop');
  octa(Dark, [0.022, 0.010, 0.026], [-0.232, -0.002, 0.852], null, 'gb_earring');

  // ---- slouchy patched sack cap with rolled brim, drooping tail, patches, feather ----
  icoAt(Sack, [0.136, 0.128, 0.086], [0.010, 0.004, 0.938], [0.03, 0.12, -0.12], 2, 'gb_cap', true);
  ringLoft(Sack, [
    { z: 0.886, rx: 0.130, ry: 0.124, cy: 0.000 },
    { z: 0.906, rx: 0.143, ry: 0.135, cy: 0.002 },
    { z: 0.938, rx: 0.128, ry: 0.122, cy: 0.002 },
  ], 10, false, 'gb_cap_brim');
  limb(Sack, [0.020, 0.060, 0.998], [0.092, 0.140, 1.012], 0.060, 0.036, 6, 'gb_cap_tail1');
  limb(Sack, [0.092, 0.140, 1.012], [0.150, 0.198, 0.948], 0.036, 0.010, 6, 'gb_cap_tail2');
  const CP = TRS([0.054, -0.090, 0.962], [0.38, -0.22, 0.28], null);
  boxWithM(Scarf, [0.060, 0.020, 0.054], CP, 0, 'gb_cap_patch');
  boxWithM(Dark, [0.018, 0.008, 0.007], CP.matmul(TRS([-0.018, -0.011, 0.020], null, null)), 0, 'gb_cap_stitch1');
  boxWithM(Dark, [0.018, 0.008, 0.007], CP.matmul(TRS([0.018, -0.011, -0.020], null, null)), 0, 'gb_cap_stitch2');
  const CP2 = TRS([-0.074, -0.064, 0.968], [0.42, 0.32, -0.30], null);
  boxWithM(Leather, [0.046, 0.018, 0.042], CP2, 0, 'gb_cap_patch2');
  boxWithM(Ivory, [0.014, 0.008, 0.006], CP2.matmul(TRS([0.014, -0.010, 0.014], null, null)), 0, 'gb_cap_stitch3');
  // feather tucked into the cap band
  limb(Scarf, [-0.118, -0.020, 0.930], [-0.162, 0.020, 0.990], 0.022, 0.014, 4, 'gb_feather1');
  limb(Scarf, [-0.162, 0.020, 0.990], [-0.196, 0.058, 1.036], 0.014, 0.004, 4, 'gb_feather2');
  limb(Ivory, [-0.190, 0.052, 1.030], [-0.204, 0.066, 1.046], 0.006, 0.002, 4, 'gb_feather_tip');

  // ---- left arm (+X): shoulder pad, wrapped forearm, hand on bow grip ----
  icoAt(Leather, [0.060, 0.058, 0.048], [0.162, -0.004, 0.682], null, 1, 'gb_pad_l', true);
  octa(Ivory, [0.013, 0.010, 0.014], [0.188, -0.022, 0.718], [0.5, 0.2, 0], 'gb_pad_l_stud');
  limb(Green, [0.162, -0.004, 0.650], [0.222, -0.050, 0.582], 0.046, 0.038, 8, 'gb_uarm_l');
  const lfA = [0.222, -0.050, 0.582], lfB = [0.210, -0.230, 0.600];
  limb(Green, lfA, lfB, 0.038, 0.032, 8, 'gb_farm_l');
  sleeveBand(Sack, lfA, lfB, 0.20, 0.34, 0.044, 0.042, 6, 'gb_farm_wrap_l1');
  sleeveBand(Sack, lfA, lfB, 0.63, 0.77, 0.040, 0.038, 6, 'gb_farm_wrap_l2');
  sleeveBand(Scarf, lfA, lfB, 0.86, 0.95, 0.036, 0.035, 5, 'gb_farm_cord_l');
  icoAt(Green, [0.043, 0.043, 0.043], [0.203, -0.252, 0.605], null, 1, 'gb_hand_l', true);

  // ---- crude detailed recurve shortbow (plane y=-0.268) with nocked arrow ----
  const BY = -0.268;
  tubePolyline(Wood, [
    [0.155, -0.284, 0.240], [0.113, -0.277, 0.288], [0.137, -0.273, 0.362], [0.181, -0.269, 0.465],
    [0.205, BY, 0.600], [0.214, -0.236, 0.735], [0.217, -0.190, 0.830], [0.220, -0.156, 0.895], [0.242, -0.130, 0.945],
  ], [0.010, 0.017, 0.021, 0.024, 0.025, 0.024, 0.021, 0.017, 0.010], 5, [0, 1, 0], 'gb_bow');
  limb(Dark, [0.205, BY, 0.556], [0.205, BY, 0.644], 0.030, 0.030, 6, 'gb_bow_grip');
  limb(Sack, [0.2045, BY, 0.546], [0.2045, BY, 0.562], 0.033, 0.033, 5, 'gb_bow_grip_wrap_b');
  limb(Sack, [0.205, BY, 0.638], [0.205, BY, 0.654], 0.033, 0.033, 5, 'gb_bow_grip_wrap_t');
  // drawn string: two segments pulled back to the hand at the nock
  limb(Dark, [0.155, -0.284, 0.246], [0.130, -0.266, 0.600], 0.0045, 0.0045, 4, 'gb_bowstring_lo');
  limb(Dark, [0.130, -0.266, 0.600], [0.242, -0.132, 0.940], 0.0045, 0.0045, 4, 'gb_bowstring_hi');
  // nocked arrow pointing forward (-Y)
  limb(Wood, [0.134, -0.262, 0.600], [0.134, -0.386, 0.600], 0.0075, 0.0075, 5, 'gb_arrow_shaft');
  limb(Ivory, [0.134, -0.272, 0.600], [0.134, -0.284, 0.600], 0.011, 0.011, 5, 'gb_arrow_nock');
  limb(Ivory, [0.134, -0.378, 0.600], [0.134, -0.412, 0.600], 0.022, 0.002, 4, 'gb_arrowhead');
  boxAt(Scarf, [0.004, 0.052, 0.036], [0.134, -0.300, 0.600], null, 0, 'gb_fletch_v');
  boxAt(Scarf, [0.038, 0.052, 0.004], [0.134, -0.300, 0.600], null, 0, 'gb_fletch_h');

  // ---- right arm (-X): shoulder pad, wrapped drawing arm + hand at nock ----
  icoAt(Leather, [0.058, 0.056, 0.046], [-0.162, -0.004, 0.682], null, 1, 'gb_pad_r', true);
  limb(Green, [-0.162, -0.004, 0.650], [-0.222, -0.082, 0.580], 0.046, 0.038, 8, 'gb_uarm_r');
  const rfA = [-0.222, -0.082, 0.580], rfB = [0.108, -0.230, 0.596];
  limb(Green, rfA, rfB, 0.038, 0.031, 8, 'gb_farm_r');
  sleeveBand(Sack, rfA, rfB, 0.18, 0.30, 0.044, 0.042, 6, 'gb_farm_wrap_r1');
  sleeveBand(Sack, rfA, rfB, 0.62, 0.74, 0.040, 0.038, 6, 'gb_farm_wrap_r2');
  sleeveBand(Scarf, rfA, rfB, 0.85, 0.94, 0.036, 0.034, 5, 'gb_farm_cord_r');
  icoAt(Green, [0.042, 0.042, 0.042], [0.120, -0.238, 0.600], null, 1, 'gb_hand_r', true);
  limb(Green, [0.100, -0.246, 0.600], [0.140, -0.272, 0.602], 0.016, 0.010, 5, 'gb_pinch_finger');
}

// ---------------------------------------------------------------------------
// QA stage, validation, export, contact sheets
// ---------------------------------------------------------------------------

let qaCam = null;

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 20;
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
  frost_caster: { height: [0.92, 1.08] },
  goblin_raider: { height: [0.92, 1.08] },
};

function partTriBreakdown() {
  const by = {};
  let total = 0;
  for (const ob of parts) {
    ob.data.calc_loop_triangles();
    const t = ob.data.loop_triangles.length;
    total += t;
    const k = ob.name.replace(/\.\d+$/, '');
    by[k] = (by[k] || 0) + t;
  }
  return { total, by };
}

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const pre = partTriBreakdown();
  const triDump = () => Object.entries(pre.by).sort((a, b) => b[1] - a[1]).map((e) => `${e[0]}:${e[1]}`).join(', ');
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
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris}) [pre=${pre.total}] ${triDump()}`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) throw new Error(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (mx[0] > 0.42 || mn[0] < -0.42 || mx[1] > 0.42 || mn[1] < -0.42) {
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
  { key: 'frost_caster', name: 'mini_frost_caster', fn: buildFrostCaster },
  { key: 'goblin_raider', name: 'mini_goblin_raider', fn: buildGoblinRaider },
];

await buildStage();
const built = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  const ob = D.objects.get(b.name);
  C.scene.collection.objects.unlink(ob);
  built.push({ b, stats, ob });
  // detach parts / material tracking; unique material names per mini
  parts = [];
  heroMats = [];
}

// Render QA sheets only after every mini passed validation + export.
const results = [];
for (const it of built) {
  C.scene.collection.objects.link(it.ob);
  const sheet = await renderSheet(it.b.key, it.stats.bounds.max[2]);
  C.scene.collection.objects.unlink(it.ob);
  results.push({
    key: it.b.key,
    name: it.b.name,
    tris: it.stats.tris,
    verts: it.stats.verts,
    materials: it.stats.materials,
    height: it.stats.height,
    bounds: it.stats.bounds,
    export: it.stats.export,
    sheet,
  });
}

return { minis: results };
