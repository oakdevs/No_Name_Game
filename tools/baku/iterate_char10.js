// Baku Psychoscript: Wave-2 detail/uniqueness iteration for 2 character minis.
// Group char10: orc_warlord ("Grommash the Confused") and thrain (Ironbreaker).
// Single joined multi-material GLB each, <=2800 tris, <=7 materials,
// faces Blender -Y, grounded Z=0, footprint <= +-0.42, infantry 0.92..1.08.
//
// Run (via machine-wide slot wrapper):
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-iter-char10 \
//     script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/iterate_char10.js
//
// Optional fast geometry/validation pass (skips QA renders):
//   ... script --params '{"fast":true}' ...
// Optional single key: --params '{"only":["thrain"]}'
//
// Outputs:
//   assets/models/units/mini_orc_warlord.glb
//   assets/models/units/mini_thrain.glb
//   /tmp/baku_qa/iterate_orc_warlord.png
//   /tmp/baku_qa/iterate_thrain.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const P = (typeof params !== 'undefined' && params) ? params : {};
const FAST = !!P.fast;
const ONLY = Array.isArray(P.only) ? P.only : null;

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let curMats = [];
let parts = [];
let partTris = [];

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
  for (let i = 0; i < curMats.length; i++) {
    try { D.materials.remove(curMats[i]); } catch (e) {}
  }
  curMats = [];
  parts = [];
  partTris = [];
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
  curMats.push(m);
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

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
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
  try {
    const me = ob.data;
    me.calc_loop_triangles();
    const entry = { name: ob.name, tris: me.loop_triangles.length };
    if (P.probe) {
      let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity, z0 = Infinity, z1 = -Infinity;
      for (const v of me.vertices) {
        const c = ob.matrix_world.matmul(new Vector([v.co.x, v.co.y, v.co.z]));
        x0 = Math.min(x0, c.x); x1 = Math.max(x1, c.x);
        y0 = Math.min(y0, c.y); y1 = Math.max(y1, c.y);
        z0 = Math.min(z0, c.z); z1 = Math.max(z1, c.z);
      }
      entry.bb = [x0, x1, y0, y1, z0, z1].map((v) => +v.toFixed(3));
      entry.mat = mat.name;
    }
    partTris.push(entry);
  } catch (e) {}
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

function coneAt(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot || [0, 0, 0], null));
  ob.data.update();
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
// 1. ORC WARLORD - "Grommash the Confused"
//    Massive layered green torso with pec/ab muscle planes, dark brow + red
//    eyes and red cheek war paint, fur pelt mantle, huge horned/spiked iron
//    pauldron + layered left pauldron, bone fang necklace, desert wraps/sash
//    with bone buckle, topknot with bone ring and ponytail, enormous notched
//    two-handed cleaver with bright edge strips, socket and rivets.
// ---------------------------------------------------------------------------

function buildOrcWarlord() {
  const Green = makeMat('OrcGreen', '#6f9a3c', 0.60, 0.0);
  const Iron = makeMat('OrcIron', '#8b98aa', 0.32, 0.82);
  const Dark = makeMat('OrcDark', '#32281e', 0.70, 0.04);
  const Fur = makeMat('OrcFur', '#7b5634', 0.94, 0.0);
  const Bone = makeMat('OrcBone', '#ecdfbd', 0.48, 0.0);
  const Red = makeMat('OrcRed', '#b2322a', 0.74, 0.0);
  const Wrap = makeMat('OrcWrap', '#d9c69f', 0.90, 0.0);

  // ---- thick legs, iron greaves, toecaps, knee spikes ----
  for (const sx of [-1, 1]) {
    box(Dark, [0.156, 0.240, 0.112], [sx * 0.132, -0.028, 0.056], [0, 0, sx * 0.10], 0.022, 'leg_boot');
    box(Iron, [0.132, 0.088, 0.066], [sx * 0.134, -0.126, 0.048], [0, 0, sx * 0.10], 0, 'leg_toecap');
    limb(Iron, [sx * 0.128, -0.010, 0.300], [sx * 0.132, -0.026, 0.100], 0.088, 0.072, 5, 'leg_greave');
    icoAt(Iron, [0.084, 0.080, 0.072], [sx * 0.128, -0.048, 0.305], null, 1, 'leg_knee');
    limb(Bone, [sx * 0.128, -0.106, 0.312], [sx * 0.128, -0.154, 0.334], 0.026, 0.004, 3, 'leg_kneespike');
    limb(Dark, [sx * 0.105, 0.012, 0.500], [sx * 0.128, -0.004, 0.300], 0.104, 0.082, 5, 'leg_thigh');
  }

  // ---- leather kilt, iron hip plates, red loincloth, bone buckle, wraps ----
  ringLoft(Dark, [
    { z: 0.385, rx: 0.268, ry: 0.202 },
    { z: 0.470, rx: 0.238, ry: 0.178 },
    { z: 0.575, rx: 0.196, ry: 0.148 },
  ], 10, false, 'kilt_kilt');
  for (const sx of [-1, 1]) {
    box(Iron, [0.062, 0.160, 0.170], [sx * 0.262, -0.005, 0.452], [0, sx * 0.10, 0], 0, 'kilt_hip');
    octa(Bone, [0.016, 0.020, 0.018], [sx * 0.294, -0.005, 0.452], null, 'kilt_hipstud');
  }
  box(Red, [0.168, 0.030, 0.300], [0, -0.196, 0.352], [-0.10, 0, 0], 0, 'kilt_loin');
  box(Wrap, [0.176, 0.036, 0.032], [0, -0.214, 0.206], [-0.10, 0, 0], 0, 'kilt_loinhem');
  octa(Bone, [0.030, 0.014, 0.040], [0, -0.212, 0.400], null, 'kilt_loinrune');
  ringLoft(Dark, [
    { z: 0.522, rx: 0.214, ry: 0.162 },
    { z: 0.566, rx: 0.220, ry: 0.166 },
  ], 8, false, 'kilt_belt');
  octa(Bone, [0.056, 0.028, 0.064], [0, -0.176, 0.545], null, 'kilt_buckle');
  beam(Wrap, [0.132, -0.140, 0.515], [0.136, -0.186, 0.300], 0.070, 0.026, 0, 'kilt_sashA');
  beam(Wrap, [0.148, -0.150, 0.502], [0.176, -0.166, 0.340], 0.046, 0.024, 0, 'kilt_sashB');

  // ---- huge green torso with belly wrap and muscle planes ----
  ringLoft(Green, [
    { z: 0.545, rx: 0.192, ry: 0.142 },
    { z: 0.615, rx: 0.242, ry: 0.172 },
    { z: 0.700, rx: 0.272, ry: 0.192 },
    { z: 0.790, rx: 0.276, ry: 0.190 },
    { z: 0.862, rx: 0.252, ry: 0.176 },
    { z: 0.905, rx: 0.118, ry: 0.098 },
  ], 12, false, 'torso_body');
  for (const sx of [-1, 1]) {
    icoAt(Green, [0.106, 0.050, 0.064], [sx * 0.098, -0.162, 0.812], null, 1, 'torso_pec');
    icoAt(Green, [0.052, 0.030, 0.042], [sx * 0.052, -0.186, 0.706], null, 1, 'torso_ab');
  }
  ringLoft(Wrap, [
    { z: 0.566, rx: 0.228, ry: 0.162 },
    { z: 0.602, rx: 0.264, ry: 0.190 },
    { z: 0.636, rx: 0.260, ry: 0.188 },
  ], 10, false, 'torso_bellywrap');
  // crossed dark harness straps with bone ring + studs
  beam(Dark, [-0.192, -0.128, 0.878], [-0.020, -0.200, 0.748], 0.050, 0.020, 0, 'torso_strapL');
  beam(Dark, [-0.020, -0.200, 0.748], [0.128, -0.160, 0.622], 0.050, 0.020, 0, 'torso_strapL');
  beam(Dark, [0.192, -0.128, 0.878], [0.020, -0.200, 0.748], 0.050, 0.020, 0, 'torso_strapR');
  beam(Dark, [0.020, -0.200, 0.748], [-0.128, -0.160, 0.622], 0.050, 0.020, 0, 'torso_strapR');
  octa(Bone, [0.036, 0.020, 0.040], [0, -0.211, 0.748], null, 'torso_strapring');
  // red war paint across chest and ribs
  beam(Red, [-0.190, -0.142, 0.705], [-0.120, -0.180, 0.790], 0.046, 0.020, 0, 'warp_chestA');
  beam(Red, [-0.120, -0.180, 0.790], [-0.050, -0.184, 0.858], 0.046, 0.020, 0, 'warp_chestB');
  beam(Red, [0.060, -0.190, 0.752], [0.140, -0.170, 0.725], 0.040, 0.020, 0, 'warp_ribsA');
  beam(Red, [0.140, -0.170, 0.725], [0.215, -0.132, 0.700], 0.040, 0.020, 0, 'warp_ribsB');

  // ---- brown fur pelt mantle: collar, chunky tufts, hanging chest tufts ----
  ringLoft(Fur, [
    { z: 0.836, rx: 0.236, ry: 0.172 },
    { z: 0.878, rx: 0.292, ry: 0.206 },
    { z: 0.934, rx: 0.128, ry: 0.106 },
  ], 10, false, 'fur_collar');
  for (const deg of [-150, -35, 35, 90, 150]) {
    const a = deg * Math.PI / 180;
    icoAt(Fur, [0.080, 0.072, 0.064], [Math.cos(a) * 0.278, Math.sin(a) * 0.196, 0.884], [0, 0, a], 1, 'fur_tuft', true);
  }
  for (const sx of [-1, 1]) {
    icoAt(Fur, [0.066, 0.050, 0.092], [sx * 0.205, -0.162, 0.800], null, 1, 'fur_tuft', true);
  }

  // ---- bone fang necklace ----
  beam(Dark, [-0.150, -0.152, 0.868], [0, -0.224, 0.797], 0.016, 0.014, 0, 'neck_cordL');
  beam(Dark, [0.150, -0.152, 0.868], [0, -0.224, 0.797], 0.016, 0.014, 0, 'neck_cordR');
  const fangs = [[-0.10, -0.176, 0.843, 0.046, 0.014], [-0.05, -0.200, 0.818, 0.054, 0.016], [0, -0.224, 0.797, 0.048, 0.021], [0.05, -0.200, 0.818, 0.054, 0.016], [0.10, -0.176, 0.843, 0.046, 0.014]];
  for (const f of fangs) {
    limb(Bone, [f[0], f[1], f[2]], [f[0] * 1.05, f[1] - 0.010, f[2] - f[3]], f[4], 0.003, 3, 'neck_fang');
  }

  // ---- MASSIVE horned iron pauldron on weapon arm (-X) ----
  icoAt(Fur, [0.118, 0.135, 0.095], [-0.258, 0.0, 0.895], null, 1, 'pauldR_pad', true);
  icoAt(Iron, [0.126, 0.142, 0.098], [-0.282, 0.0, 0.935], null, 2, 'pauldR_dome');
  box(Iron, [0.165, 0.235, 0.072], [-0.318, 0.0, 0.874], [0, -0.44, 0], 0.016, 'pauldR_lame1');
  box(Iron, [0.150, 0.215, 0.060], [-0.326, 0.0, 0.816], [0, -0.50, 0], 0, 'pauldR_lame2');
  box(Dark, [0.150, 0.224, 0.024], [-0.342, 0.0, 0.784], [0, -0.50, 0], 0, 'pauldR_trim');
  limb(Iron, [-0.292, 0.0, 0.985], [-0.332, 0.0, 1.052], 0.032, 0.004, 4, 'pauldR_spike');
  for (const sy of [-1, 1]) {
    limb(Dark, [-0.292, sy * 0.085, 0.965], [-0.345, sy * 0.106, 1.022], 0.040, 0.028, 5, 'pauldR_hornA');
    limb(Dark, [-0.345, sy * 0.106, 1.022], [-0.382, sy * 0.108, 1.068], 0.028, 0.004, 5, 'pauldR_hornB');
    limb(Bone, [-0.270, sy * 0.116, 0.872], [-0.282, sy * 0.170, 0.908], 0.028, 0.004, 4, 'pauldR_fang');
  }
  limb(Bone, [-0.345, -0.108, 0.814], [-0.358, -0.158, 0.850], 0.024, 0.004, 4, 'pauldR_fang2');
  octa(Bone, [0.018, 0.012, 0.018], [-0.277, -0.121, 0.893], null, 'pauldR_rivet');
  octa(Bone, [0.018, 0.012, 0.018], [-0.359, -0.121, 0.855], null, 'pauldR_rivet');
  octa(Red, [0.026, 0.020, 0.034], [-0.351, -0.078, 0.997], [0.5, -0.5, 0], 'pauldR_paint');

  // ---- layered iron pauldron on off arm (+X) ----
  icoAt(Fur, [0.104, 0.122, 0.086], [0.258, 0.0, 0.892], null, 1, 'pauldL_pad', true);
  icoAt(Iron, [0.110, 0.126, 0.090], [0.272, 0.0, 0.905], null, 2, 'pauldL_dome');
  box(Iron, [0.148, 0.205, 0.066], [0.306, 0.0, 0.858], [0, 0.44, 0], 0.014, 'pauldL_lame1');
  box(Dark, [0.152, 0.212, 0.024], [0.324, 0.0, 0.828], [0, 0.44, 0], 0, 'pauldL_trim');
  limb(Iron, [0.290, 0.0, 0.965], [0.340, 0.0, 1.030], 0.030, 0.004, 4, 'pauldL_spike');
  limb(Bone, [0.270, -0.090, 0.905], [0.302, -0.140, 0.955], 0.026, 0.004, 4, 'pauldL_fang');
  octa(Bone, [0.018, 0.012, 0.018], [0.330, -0.106, 0.858], null, 'pauldL_stud');

  // ---- tattered red cape with folded upper layer + tatters ----
  ribbon(Red, [
    [0.0, 0.145, 0.860],
    [0.012, 0.205, 0.730],
    [0.030, 0.262, 0.570],
    [0.050, 0.302, 0.400],
    [0.065, 0.333, 0.200],
  ], [0.185, 0.215, 0.245, 0.262, 0.248], 0.015, [1, 0, 0], 'cape_main');
  ribbon(Red, [
    [0.005, 0.174, 0.860],
    [0.026, 0.240, 0.690],
    [0.044, 0.298, 0.500],
  ], [0.140, 0.180, 0.196], 0.013, [1, 0, 0], 'cape_fold');
  for (const tx of [-0.140, 0.000, 0.155]) {
    limb(Red, [tx + 0.06, 0.332, 0.190], [tx + 0.070, 0.336, 0.098], 0.052, 0.005, 3, 'cape_tatter');
  }

  // ---- orc head: heavy dark brows, red eyes, tusks, ears, warpaint, topknot ----
  limb(Green, [0, 0.0, 0.882], [0, -0.028, 0.932], 0.072, 0.062, 6, 'head_neck');
  icoAt(Green, [0.114, 0.105, 0.103], [0, -0.042, 0.951], null, 2, 'head_skull', true);
  box(Green, [0.116, 0.088, 0.062], [0, -0.118, 0.902], [-0.06, 0, 0], 0, 'head_jaw');
  icoAt(Green, [0.034, 0.036, 0.030], [0, -0.148, 0.942], null, 1, 'head_nose');
  box(Dark, [0.084, 0.014, 0.014], [0, -0.163, 0.916], null, 0, 'head_mouth');
  for (const sx of [-1, 1]) {
    box(Dark, [0.062, 0.024, 0.024], [sx * 0.046, -0.138, 0.974], [0, -sx * 0.32, 0], 0, 'head_brow');
    octa(Red, [0.022, 0.014, 0.016], [sx * 0.044, -0.140, 0.955], null, 'head_eye');
    limb(Bone, [sx * 0.050, -0.152, 0.905], [sx * 0.064, -0.170, 0.948], 0.021, 0.016, 4, 'head_tuskA');
    limb(Bone, [sx * 0.064, -0.170, 0.948], [sx * 0.070, -0.164, 0.986], 0.016, 0.004, 4, 'head_tuskB');
    limb(Green, [sx * 0.102, -0.008, 0.950], [sx * 0.168, 0.012, 0.988], 0.030, 0.004, 3, 'head_ear');
    limb(Bone, [sx * 0.018, -0.164, 0.913], [sx * 0.020, -0.168, 0.935], 0.012, 0.003, 3, 'head_tooth');
  }
  box(Red, [0.024, 0.012, 0.070], [0.064, -0.130, 0.933], [0, 0, 0.42], 0, 'warp_cheekL');
  box(Red, [0.020, 0.012, 0.056], [-0.070, -0.126, 0.930], [0, 0, -0.45], 0, 'warp_cheekR');
  limb(Dark, [0, 0.010, 1.026], [0, 0.044, 1.054], 0.042, 0.028, 6, 'head_knotbase');
  limb(Bone, [0, 0.006, 1.022], [0, 0.022, 1.038], 0.050, 0.045, 5, 'head_knotring');
  icoAt(Dark, [0.050, 0.056, 0.035], [0, 0.070, 1.041], null, 1, 'head_knot');
  limb(Dark, [0, 0.086, 1.036], [0.030, 0.166, 0.992], 0.034, 0.005, 5, 'head_tail');

  // ---- oversized notched two-handed cleaver ----
  const H = [0.030, -0.335, 0.770];
  const u = [0.42, 0, 0.9075];
  const p = [0.9075, 0, -0.42];
  const onHaft = (t, dy) => [H[0] + u[0] * t, H[1] + (dy || 0), H[2] + u[2] * t];
  limb(Dark, onHaft(-0.74), onHaft(0.13), 0.030, 0.029, 6, 'cleaver_haft');
  limb(Bone, onHaft(-0.74), onHaft(-0.69), 0.037, 0.033, 6, 'cleaver_pommel');
  for (const t of [-0.61, -0.27]) {
    limb(Wrap, onHaft(t), onHaft(t + 0.07), 0.036, 0.036, 5, 'cleaver_wrap');
  }
  limb(Iron, onHaft(-0.13), onHaft(0.10), 0.056, 0.048, 6, 'cleaver_socket');
  octa(Bone, [0.022, 0.020, 0.022], onHaft(0.0, -0.056), null, 'cleaver_rivet');
  octa(Bone, [0.022, 0.020, 0.022], onHaft(0.07, -0.052), null, 'cleaver_rivet');
  const BM = Matrix([
    [p[0], 0, u[0], H[0]],
    [0, 1, 0, H[1]],
    [p[2], 0, u[2], H[2]],
    [0, 0, 0, 1],
  ]);
  const bladePts = [
    [0.010, -0.170],
    [0.070, -0.232],
    [0.160, -0.248],
    [0.232, -0.228],
    [0.198, -0.160],
    [0.252, -0.128],
    [0.296, -0.060],
    [0.322, 0.030],
    [0.306, 0.108],
    [0.262, 0.086],
    [0.284, 0.158],
    [0.238, 0.196],
    [0.105, 0.186],
    [0.010, 0.148],
  ];
  extrudePoly(Iron, bladePts, 0.050, BM, 0, 'cleaver_blade');
  // bright honed edge strips along the cutting edge
  extrudePoly(Bone, [
    [0.070, -0.232], [0.160, -0.248], [0.232, -0.228],
    [0.213, -0.204], [0.158, -0.222], [0.086, -0.208],
  ], 0.058, BM, 0, 'cleaver_edge');
  extrudePoly(Bone, [
    [0.252, -0.128], [0.296, -0.060], [0.322, 0.030], [0.306, 0.108],
    [0.281, 0.094], [0.296, 0.028], [0.272, -0.058], [0.232, -0.115],
  ], 0.058, BM, 0, 'cleaver_edge');
  extrudePoly(Bone, [
    [0.284, 0.158], [0.238, 0.196], [0.105, 0.186],
    [0.105, 0.164], [0.228, 0.173], [0.264, 0.142],
  ], 0.058, BM, 0, 'cleaver_edge');

  // ---- two-handed grip: right hand low, left hand at the socket ----
  const gripR = onHaft(-0.40, -0.004);
  const elbowR = [-0.335, -0.130, 0.630];
  limb(Green, [-0.252, 0.0, 0.830], elbowR, 0.098, 0.082, 6, 'armR_upper');
  icoAt(Green, [0.088, 0.088, 0.084], [-0.288, -0.072, 0.745], null, 1, 'armR_bicep');
  icoAt(Iron, [0.064, 0.064, 0.062], elbowR, null, 1, 'armR_elbow');
  limb(Green, elbowR, gripR, 0.080, 0.062, 6, 'armR_fore');
  limb(Iron, lerp3(elbowR, gripR, 0.30), lerp3(elbowR, gripR, 0.86), 0.088, 0.076, 6, 'armR_bracer');
  limb(Dark, lerp3(elbowR, gripR, 0.24), lerp3(elbowR, gripR, 0.31), 0.090, 0.089, 5, 'armR_band');
  icoAt(Green, [0.060, 0.064, 0.064], gripR, null, 1, 'armR_hand');

  const gripL = onHaft(-0.085, -0.006);
  const elbowL = [0.315, -0.155, 0.660];
  limb(Green, [0.252, 0.0, 0.830], elbowL, 0.098, 0.082, 6, 'armL_upper');
  icoAt(Green, [0.088, 0.088, 0.084], [0.290, -0.072, 0.755], null, 1, 'armL_bicep');
  icoAt(Iron, [0.064, 0.064, 0.062], elbowL, null, 1, 'armL_elbow');
  limb(Green, elbowL, gripL, 0.078, 0.060, 6, 'armL_fore');
  limb(Wrap, lerp3(elbowL, gripL, 0.28), lerp3(elbowL, gripL, 0.80), 0.086, 0.070, 6, 'armL_wrap');
  icoAt(Green, [0.060, 0.064, 0.064], gripL, null, 1, 'armL_hand');
}

// ---------------------------------------------------------------------------
// 2. THRAIN - Ironbreaker dwarf fortress-knight
//    Layered blue-steel plate with bronze/gold trim, sculpted double-lame
//    pauldrons with bronze ridge & finials, horned crested helm with cheek
//    guards and nasal, big red-bronze braided beard with bronze rings,
//    runed great war-hammer, detailed red round shield with boss/rim/rivets/
//    spoke emblem, red tabard + bronze-trimmed back cape.
// ---------------------------------------------------------------------------

function buildThrain() {
  const Steel = makeMat('ThrainBlueSteel', '#8ba3c2', 0.30, 0.85);
  const Dark = makeMat('ThrainDarkSteel', '#3c4656', 0.46, 0.70);
  const Bronze = makeMat('ThrainBronze', '#d9a03f', 0.32, 0.82);
  const Beard = makeMat('ThrainBeard', '#c8481d', 0.70, 0.0);
  const Horn = makeMat('ThrainHorn', '#e9dcbd', 0.55, 0.0);
  const Red = makeMat('ThrainRed', '#9e2c25', 0.74, 0.0);
  const Skin = makeMat('ThrainSkin', '#e3a678', 0.62, 0.0);

  // ---- stout armored legs / boots ----
  for (const sx of [-1, 1]) {
    box(Dark, [0.158, 0.245, 0.118], [sx * 0.138, -0.040, 0.059], [0, 0, sx * 0.08], 0.022, 'thleg_boot');
    box(Steel, [0.134, 0.095, 0.072], [sx * 0.138, -0.145, 0.054], [0, 0, sx * 0.08], 0, 'thleg_toecap');
    limb(Steel, [sx * 0.138, -0.014, 0.310], [sx * 0.138, -0.030, 0.110], 0.084, 0.074, 5, 'thleg_greave');
    icoAt(Steel, [0.076, 0.072, 0.062], [sx * 0.138, -0.042, 0.318], null, 1, 'thleg_knee');
    octa(Bronze, [0.030, 0.026, 0.032], [sx * 0.138, -0.106, 0.318], null, 'thleg_kneestud');
    limb(Dark, [sx * 0.118, 0.0, 0.480], [sx * 0.138, -0.012, 0.310], 0.094, 0.078, 6, 'thleg_thigh');
  }

  // ---- faulds / armored skirt with bronze hem, tassets, tabard, back cape ----
  ringLoft(Steel, [
    { z: 0.335, rx: 0.228, ry: 0.178, cy: 0.006 },
    { z: 0.415, rx: 0.216, ry: 0.170, cy: 0.006 },
    { z: 0.490, rx: 0.200, ry: 0.158, cy: 0.006 },
  ], 10, false, 'thskirt_faulds');
  ringLoft(Bronze, [
    { z: 0.320, rx: 0.232, ry: 0.182, cy: 0.006 },
    { z: 0.354, rx: 0.230, ry: 0.180, cy: 0.006 },
  ], 10, false, 'thskirt_hem');
  for (const sx of [-1, 1]) {
    box(Steel, [0.086, 0.030, 0.155], [sx * 0.180, -0.135, 0.330], [-0.04, 0, sx * 0.55], 0, 'thskirt_tasset');
    box(Bronze, [0.092, 0.032, 0.030], [sx * 0.190, -0.151, 0.260], [-0.04, 0, sx * 0.55], 0, 'thskirt_tassettrim');
  }
  box(Red, [0.150, 0.030, 0.270], [0, -0.170, 0.315], [0.07, 0, 0], 0, 'thskirt_tabard');
  box(Bronze, [0.158, 0.032, 0.030], [0, -0.182, 0.188], [0.07, 0, 0], 0, 'thskirt_tabtrim');
  octa(Bronze, [0.036, 0.018, 0.048], [0, -0.190, 0.305], null, 'thskirt_tabemblem');
  ribbon(Red, [
    [0, 0.196, 0.720],
    [0, 0.236, 0.580],
    [0.006, 0.272, 0.420],
    [0.010, 0.298, 0.260],
    [0.012, 0.310, 0.120],
  ], [0.150, 0.190, 0.215, 0.228, 0.215], 0.014, [1, 0, 0], 'thskirt_cape');
  ribbon(Bronze, [
    [0.011, 0.306, 0.152],
    [0.012, 0.311, 0.115],
  ], [0.222, 0.218], 0.018, [1, 0, 0], 'thskirt_capetrim');
  octa(Bronze, [0.052, 0.020, 0.070], [0.008, 0.276, 0.520], null, 'thskirt_capeemblem');

  // ---- barrel breastplate, bronze belt/buckle, gorget, bronze chest trim ----
  ringLoft(Steel, [
    { z: 0.450, rx: 0.200, ry: 0.160, cy: 0.004 },
    { z: 0.540, rx: 0.246, ry: 0.189 },
    { z: 0.640, rx: 0.256, ry: 0.195 },
    { z: 0.730, rx: 0.224, ry: 0.168 },
    { z: 0.782, rx: 0.135, ry: 0.112 },
  ], 12, false, 'thtorso_plate');
  ringLoft(Bronze, [
    { z: 0.450, rx: 0.207, ry: 0.167, cy: 0.004 },
    { z: 0.492, rx: 0.217, ry: 0.173, cy: 0.004 },
  ], 12, false, 'thtorso_belt');
  octa(Bronze, [0.054, 0.028, 0.060], [0, -0.170, 0.471], null, 'thtorso_buckle');
  octa(Dark, [0.024, 0.026, 0.028], [0, -0.187, 0.471], null, 'thtorso_buckleinlay');
  ringLoft(Dark, [
    { z: 0.768, rx: 0.108, ry: 0.098 },
    { z: 0.806, rx: 0.092, ry: 0.086 },
  ], 6, false, 'thtorso_collar');
  ringLoft(Bronze, [
    { z: 0.774, rx: 0.118, ry: 0.106 },
    { z: 0.794, rx: 0.108, ry: 0.098 },
  ], 8, false, 'thtorso_gorget');
  for (const sx of [-1, 1]) {
    octa(Bronze, [0.026, 0.016, 0.026], [sx * 0.190, -0.116, 0.690], null, 'thtorso_rivet');
  }

  // ---- huge layered sculpted pauldrons (dome + 2 lames + bronze trims/ridge) ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.125, 0.148, 0.108], [sx * 0.262, 0.0, 0.772], null, 2, 'thpauld_dome');
    box(Steel, [0.155, 0.215, 0.078], [sx * 0.305, 0.0, 0.708], [0, sx * 0.46, 0], 0, 'thpauld_lame1');
    box(Bronze, [0.158, 0.220, 0.026], [sx * 0.322, 0.0, 0.668], [0, sx * 0.46, 0], 0, 'thpauld_lame1trim');
    box(Steel, [0.145, 0.195, 0.062], [sx * 0.330, 0.0, 0.652], [0, sx * 0.52, 0], 0, 'thpauld_lame2');
    box(Bronze, [0.150, 0.200, 0.026], [sx * 0.340, 0.0, 0.630], [0, sx * 0.52, 0], 0, 'thpauld_lame2trim');
    box(Bronze, [0.026, 0.130, 0.024], [sx * 0.262, 0.0, 0.868], null, 0, 'thpauld_ridge');
    octa(Bronze, [0.040, 0.046, 0.044], [sx * 0.262, 0.0, 0.886], null, 'thpauld_finial');
    octa(Bronze, [0.018, 0.012, 0.018], [sx * 0.292, -0.110, 0.706], null, 'thpauld_rivet');
  }

  // ---- arms with bronze elbow cops, cuffs, gauntlets ----
  const elbowR = [-0.310, -0.040, 0.612];
  const handR = [-0.296, -0.150, 0.538];
  limb(Steel, [-0.250, 0.0, 0.718], elbowR, 0.074, 0.062, 6, 'tharmR_upper');
  limb(Steel, elbowR, handR, 0.066, 0.058, 6, 'tharmR_fore');
  icoAt(Bronze, [0.075, 0.073, 0.073], elbowR, null, 1, 'tharmR_elbow');
  limb(Bronze, lerp3(elbowR, handR, 0.72), lerp3(elbowR, handR, 0.92), 0.070, 0.066, 5, 'tharmR_cuff');
  box(Dark, [0.092, 0.096, 0.092], handR, null, 0, 'tharmR_gaunt');

  const elbowL = [0.315, -0.030, 0.612];
  const handL = [0.272, -0.128, 0.556];
  limb(Steel, [0.250, 0.0, 0.718], elbowL, 0.074, 0.062, 6, 'tharmL_upper');
  limb(Steel, elbowL, handL, 0.066, 0.058, 6, 'tharmL_fore');
  icoAt(Bronze, [0.075, 0.073, 0.073], elbowL, null, 1, 'tharmL_elbow');
  limb(Bronze, lerp3(elbowL, handL, 0.72), lerp3(elbowL, handL, 0.92), 0.070, 0.066, 5, 'tharmL_cuff');
  box(Dark, [0.090, 0.092, 0.090], handL, null, 0, 'tharmL_gaunt');

  // ---- runed great war-hammer (right hand, butt spike near ground) ----
  const hx = -0.278, hy = -0.155;
  limb(Dark, [hx, hy + 0.012, 0.080], [hx, hy, 0.880], 0.027, 0.025, 6, 'hammer_haft');
  limb(Bronze, [hx, hy + 0.012, 0.090], [hx, hy + 0.010, 0.006], 0.040, 0.008, 4, 'hammer_butt');
  limb(Red, [hx, hy + 0.002, 0.400], [hx, hy - 0.002, 0.590], 0.032, 0.032, 5, 'hammer_grip');
  limb(Bronze, [hx, hy + 0.003, 0.382], [hx, hy + 0.003, 0.402], 0.037, 0.037, 5, 'hammer_band');
  limb(Bronze, [hx, hy, 0.800], [hx, hy, 0.835], 0.038, 0.036, 5, 'hammer_collar');
  box(Steel, [0.185, 0.140, 0.150], [hx, hy, 0.895], null, 0.020, 'hammer_head');
  for (const sx of [-1, 1]) {
    box(Bronze, [0.030, 0.152, 0.164], [hx + sx * 0.099, hy, 0.895], null, 0, 'hammer_cap');
  }
  for (const sy of [-1, 1]) {
    box(Bronze, [0.088, 0.022, 0.074], [hx, hy + sy * 0.076, 0.895], null, 0, 'hammer_runeplate');
    octa(Dark, [0.024, 0.014, 0.036], [hx, hy + sy * 0.092, 0.895], null, 'hammer_rune');
  }
  limb(Bronze, [hx, hy, 0.968], [hx, hy, 1.048], 0.040, 0.004, 4, 'hammer_spike');
  limb(Steel, [hx, hy + 0.066, 0.895], [hx, hy + 0.128, 0.895], 0.046, 0.010, 4, 'hammer_peen');

  // ---- detailed round shield on left arm: bronze outer rim, steel rim,
  //      red face, 4-spoke emblem, bronze boss, 6 rivets ----
  const yaw = 0.30;
  const nx = Math.sin(yaw), ny = -Math.cos(yaw);
  const ux = Math.cos(yaw), uy = Math.sin(yaw);
  const sc = [0.236, -0.200, 0.545];
  const srot = [Math.PI / 2, 0, yaw];
  const shp = (k) => [sc[0] + nx * k, sc[1] + ny * k, sc[2]];
  coneAt(Bronze, 10, 0.186, 0.186, 0.016, shp(0.004), srot, 'shield_backrim');
  coneAt(Steel, 10, 0.176, 0.176, 0.036, shp(0.008), srot, 'shield_rim');
  coneAt(Red, 10, 0.148, 0.148, 0.020, shp(0.024), srot, 'shield_face');
  {
    const nAxis = [nx, ny, 0];
    for (let i = 0; i < 4; i++) {
      const a = Math.PI / 4 + i * Math.PI / 2;
      const d = [ux * Math.cos(a), uy * Math.cos(a), Math.sin(a)];
      const p = [sc[0] + nx * 0.034 + d[0] * 0.088, sc[1] + ny * 0.034 + d[1] * 0.088, sc[2] + d[2] * 0.088];
      boxWithM(Bronze, [0.086, 0.024, 0.018], frameMatrix(p, nAxis, d), 0, 'shield_spoke');
    }
  }
  icoAt(Bronze, [0.054, 0.054, 0.042], shp(0.044), srot, 1, 'shield_boss', true);
  for (let i = 0; i < 6; i++) {
    const a = (i * Math.PI) / 3 + 0.30;
    const rr2 = 0.122;
    const px = sc[0] + nx * 0.036 + ux * rr2 * Math.cos(a);
    const py = sc[1] + ny * 0.036 + uy * rr2 * Math.cos(a);
    const pz = sc[2] + rr2 * Math.sin(a);
    octa(Bronze, [0.019, 0.019, 0.017], [px, py, pz], srot, 'shield_rivet');
  }

  // ---- dwarf head: warm skin, nose, dark eyes, red-bronze brows ----
  limb(Skin, [0, -0.005, 0.765], [0, -0.020, 0.805], 0.064, 0.058, 6, 'thhead_neck');
  icoAt(Skin, [0.110, 0.104, 0.108], [0, -0.028, 0.855], null, 2, 'thhead_skull', true);
  icoAt(Skin, [0.034, 0.040, 0.030], [0, -0.150, 0.856], null, 1, 'thhead_nose');
  for (const sx of [-1, 1]) {
    octa(Dark, [0.022, 0.014, 0.024], [sx * 0.045, -0.122, 0.874], null, 'thhead_eye');
    box(Beard, [0.058, 0.022, 0.018], [sx * 0.048, -0.124, 0.895], [0, -sx * 0.26, 0], 0, 'thhead_brow');
  }

  // ---- horned crested helm: dome, bronze band, brow gem, nasal, cheek
  //      guards, jagged red crest, big curled cream horns with socket rings ----
  icoAt(Steel, [0.126, 0.124, 0.100], [0, -0.006, 0.908], null, 2, 'thhelm_dome');
  ringLoft(Bronze, [
    { z: 0.902, rx: 0.131, ry: 0.129, cy: -0.004 },
    { z: 0.938, rx: 0.128, ry: 0.126, cy: -0.004 },
  ], 8, false, 'thhelm_band');
  octa(Bronze, [0.030, 0.018, 0.040], [0, -0.139, 0.908], null, 'thhelm_gem');
  octa(Dark, [0.015, 0.016, 0.022], [0, -0.153, 0.908], null, 'thhelm_gemstone');
  box(Steel, [0.030, 0.026, 0.074], [0, -0.137, 0.860], [-0.10, 0, 0], 0, 'thhelm_nasal');
  for (const sx of [-1, 1]) {
    box(Steel, [0.030, 0.084, 0.096], [sx * 0.110, -0.032, 0.860], [0, 0, -sx * 0.14], 0, 'thhelm_cheek');
    limb(Horn, [sx * 0.098, -0.020, 0.905], [sx * 0.172, -0.032, 0.928], 0.044, 0.036, 5, 'thhelm_hornA');
    limb(Horn, [sx * 0.172, -0.032, 0.928], [sx * 0.214, -0.062, 0.998], 0.036, 0.020, 5, 'thhelm_hornB');
    limb(Horn, [sx * 0.214, -0.062, 0.998], [sx * 0.200, -0.094, 1.060], 0.020, 0.004, 4, 'thhelm_hornC');
    limb(Bronze, [sx * 0.088, -0.019, 0.903], [sx * 0.118, -0.022, 0.909], 0.051, 0.047, 5, 'thhelm_hornring');
  }
  extrudePoly(Red, [
    [-0.075, 0.958], [-0.015, 1.004], [0.030, 1.036], [0.070, 1.012],
    [0.088, 1.046], [0.120, 0.988], [0.152, 0.946], [0.115, 0.916],
    [0.060, 0.972], [0.000, 0.952],
  ], 0.040, TRS([0, 0, 0], [0, 0, Math.PI / 2], null), 0, 'thhelm_crest');

  // ---- huge red-bronze braided beard: centre braid, side braids, bronze rings ----
  for (const sx of [-1, 1]) {
    limb(Beard, [sx * 0.012, -0.136, 0.830], [sx * 0.090, -0.128, 0.800], 0.032, 0.026, 4, 'thbeard_stacheA');
    limb(Beard, [sx * 0.090, -0.128, 0.800], [sx * 0.128, -0.108, 0.756], 0.026, 0.006, 4, 'thbeard_stacheB');
  }
  limb(Beard, [0, -0.120, 0.790], [0, -0.176, 0.720], 0.080, 0.070, 6, 'thbeard_midA');
  icoAt(Beard, [0.070, 0.066, 0.052], [0, -0.186, 0.688], null, 1, 'thbeard_bulge');
  limb(Beard, [0, -0.186, 0.688], [0, -0.200, 0.615], 0.068, 0.052, 5, 'thbeard_midB');
  icoAt(Beard, [0.054, 0.052, 0.040], [0, -0.204, 0.590], null, 1, 'thbeard_bulge');
  limb(Beard, [0, -0.204, 0.590], [0, -0.206, 0.512], 0.048, 0.014, 5, 'thbeard_midC');
  limb(Bronze, [0, -0.160, 0.744], [0, -0.177, 0.716], 0.081, 0.079, 5, 'thbeard_ring');
  limb(Bronze, [0, -0.196, 0.640], [0, -0.203, 0.614], 0.063, 0.061, 5, 'thbeard_ring');
  for (const sx of [-1, 1]) {
    limb(Beard, [sx * 0.070, -0.112, 0.802], [sx * 0.106, -0.174, 0.700], 0.050, 0.040, 4, 'thbeard_sideA');
    icoAt(Beard, [0.044, 0.042, 0.034], [sx * 0.109, -0.182, 0.676], null, 1, 'thbeard_sidebulge');
    limb(Beard, [sx * 0.109, -0.182, 0.676], [sx * 0.104, -0.196, 0.604], 0.036, 0.010, 4, 'thbeard_sideB');
    limb(Bronze, [sx * 0.108, -0.176, 0.712], [sx * 0.109, -0.182, 0.692], 0.049, 0.047, 5, 'thbeard_sidring');
  }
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
  qaGround = C.active_object;
  qaGround.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
  qaGround.data.materials.append(gm);
  curMats = [];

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
  orc_warlord: { height: [0.92, 1.08] },
  thrain: { height: [0.92, 1.08] },
};

function summarizeTris() {
  const m = {};
  for (const p of partTris) {
    const k = p.name.split('_')[0];
    m[k] = (m[k] || 0) + p.tris;
  }
  return m;
}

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
  const violations = [];
  if (tris > 2800) violations.push(`over triangle budget (${tris})`);
  if (matList.length > 7) violations.push(`over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) violations.push(`not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    violations.push(`height ${mx[2].toFixed(4)} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    violations.push(`footprint exceeds +-0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
  }
  if (violations.length && !FAST) throw new Error(`${name}: ${violations.join('; ')}`);
  if (violations.length && FAST) {
    return {
      ob, tris, verts: mesh.vertices.length, materials: matList,
      height: +(mx[2] - mn[2]).toFixed(3),
      bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
      triGroups: summarizeTris(), violations, export: null,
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
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    height: +(mx[2] - mn[2]).toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
    triGroups: summarizeTris(),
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
    title: `mini_${key} - Wave2 iterate QA`,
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
  { key: 'orc_warlord', name: 'mini_orc_warlord', fn: buildOrcWarlord },
  { key: 'thrain', name: 'mini_thrain', fn: buildThrain },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && ONLY.indexOf(b.key) === -1) continue;
  parts = [];
  partTris = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  let sheet = null;
  if (!FAST) sheet = await renderSheet(b.key, stats.bounds.max[2]);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    height: stats.height,
    bounds: stats.bounds,
    triGroups: stats.triGroups,
    parts: P.probe ? partTris : undefined,
    violations: stats.violations || [],
    export: stats.export,
    sheet,
  });
  cleanupMini();
}

return {
  fast: FAST,
  minis: results,
  scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`),
};
