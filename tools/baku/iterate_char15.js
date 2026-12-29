// Baku Psychoscript: Wave-2 detail/uniqueness iteration for group char15.
// Rebuilds two character-specific tabletop miniatures (single joined
// multi-material GLB each, <= 2800 tris, <= 7 materials, faces -Y, feet at
// Z=0, footprint within +-0.42, height 0.92..1.08) and renders a 4-angle QA
// contact sheet per miniature to /tmp/baku_qa/iterate_<key>.png.
//
// Run under the shared slot wrapper:
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     ba --session ds-baku-iter-char15 script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char15.js
//   '
//
// Outputs:
//   assets/models/units/mini_crag.glb           (scarred brute berserker)
//   assets/models/units/mini_dune_duelist.glb   (desert swashbuckler)
//   /tmp/baku_qa/iterate_crag.png
//   /tmp/baku_qa/iterate_dune_duelist.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Materials & scene helpers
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
  miniMats = [];
  parts = [];
}

function cleanupMini() {
  const arr = Array.from(D.objects);
  for (let i = 0; i < arr.length; i++) {
    const o = arr[i];
    if (o.name.indexOf('Qa') === 0) continue;
    try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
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

// ---------------------------------------------------------------------------
// Geometry helpers (all baked into world space, identity object transforms)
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

// Deformed unit cube stretched to size, rotated and positioned.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function boxAt(mat, size, loc, rot, bevel, name) {
  return shape(mat, size, loc, rot, null, bevel, name);
}

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Diagonal(size);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function Diagonal(size) {
  return Matrix.Diagonal([size[0], size[1], size[2], 1]);
}

// Strut from p1 to p2: length along axis, thickness d, height w (along upHint).
function strut(mat, p1, p2, w, d, bevel, name, upHint) {
  const a = new Vector(p1), b = new Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const ex = axis.div(len);
  let hint = Vector(upHint || [0, 0, 1]);
  if (Math.abs(ex.dot(hint)) > 0.95) hint = Vector([0, 1, 0]);
  let ez = hint.sub(ex.mul(hint.dot(ex)));
  if (ez.length < 1e-4) { hint = Vector([1, 0, 0]); ez = hint.sub(ex.mul(hint.dot(ex))); }
  ez = ez.div(ez.length);
  const ey = ez.cross(ex);
  ey.normalize();
  const mid = a.add(b).div(2);
  const M = Matrix([
    [ex.x, ey.x, ez.x, mid.x],
    [ex.y, ey.y, ez.y, mid.y],
    [ex.z, ey.z, ez.z, mid.z],
    [0, 0, 0, 1],
  ]);
  return boxWithM(mat, [len, d, w], M, bevel, name);
}

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

function limb(mat, sides, r1, r2, p1, p2, name, smooth) {
  const a = new Vector(p1), b = new Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: len, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const M = frameMatrix([mid.x, mid.y, mid.z], [axis.x, axis.y, axis.z], [1, 0, 0]);
  ob.data.transform(M);
  ob.data.update();
  return register(ob, mat, name, smooth);
}

function cone(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot, null));
  ob.data.update();
  return register(ob, mat, name);
}

// Faceted octahedron (8 tris) for studs, rivets, gems, scales & beads.
function octWithM(mat, radii, M, name) {
  const r = radii;
  const v = [[r[0], 0, 0], [-r[0], 0, 0], [0, r[1], 0], [0, -r[1], 0], [0, 0, r[2]], [0, 0, -r[2]]];
  const f = [[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]];
  const verts = v.map((q) => {
    const w = M.matmul(new Vector(q));
    return [w.x, w.y, w.z];
  });
  const me = D.meshes.new(name || 'oct');
  me.from_pydata(verts, [], f);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name || 'oct', me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name);
}

function oct(mat, radii, loc, rot, name) {
  return octWithM(mat, radii, TRS(loc, rot, null), name);
}

function ico(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot, radii));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

function icoWithM(mat, radii, M, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(M.matmul(Diagonal(radii)));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// rings: [{z, rx, ry, cx?, cy?, twist?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M) {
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
  if (M) {
    ob.data.transform(M);
    ob.data.update();
  }
  return register(ob, mat, name, smooth);
}

function ringLoft(mat, rings, sides, smooth, name) {
  return ringLoftWithM(mat, rings, sides, smooth, name, null);
}

// Extruded polygon plate from 3D polygon points + offset vector.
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

// Diamond cross-section blade along local +Z. stations: [{z, cx?, hw, ht}]
function diamondBlade(mat, stations, M, name) {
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
  return register(ob, mat, name);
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

// Hexagonal leaf/feather polygon from base to tip.
function leafPlate(mat, base, tip, sideHint, width, thick, name, widest) {
  const a = new Vector(base), b = new Vector(tip);
  const d = b.sub(a);
  const ez = d.normalized();
  let w = new Vector(sideHint);
  w = w.sub(ez.mul(w.dot(ez)));
  if (w.length < 1e-4) w = new Vector([1, 0, 0]).sub(ez.mul(ez.x));
  w.normalize();
  const n = ez.cross(w).normalized();
  const f = widest || 0.32;
  const P = (t, s) => {
    const p = a.add(d.mul(t)).add(w.mul(s * width));
    return [p.x, p.y, p.z];
  };
  const pts = [P(0, 0.0), P(f, 0.5), P(0.72, 0.34), P(1, 0), P(0.72, -0.34), P(f, -0.5)];
  const off = n.mul(thick);
  return plate(mat, pts, [off.x, off.y, off.z], 0, name);
}

// Dark scar line (flat strut on the XZ plane) with pale stitch bars across it.
function stitchedScar(scarMat, stitchMat, p1, p2, w, stitchTs, stitchLen, name) {
  strut(scarMat, p1, p2, w, 0.012, 0, `${name}_line`, [0, 0, 1]);
  const dx0 = p2[0] - p1[0], dz0 = p2[2] - p1[2];
  const dl = Math.hypot(dx0, dz0) || 1;
  const px = -dz0 / dl, pz = dx0 / dl;
  const th = Math.atan2(-pz, px);
  for (const t of stitchTs) {
    const c = [p1[0] + dx0 * t, p1[1] + (p2[1] - p1[1]) * t - 0.009, p1[2] + dz0 * t];
    boxAt(stitchMat, [stitchLen, 0.016, w * 0.62], c, [0, th, 0], 0, `${name}_stitch`);
  }
}

// ===========================================================================
// 1. CRAG — scarred human brute berserker (iterated)
//    Strong brow / squint-scarred eye / braided beard / tall topknot;
//    layered red war paint + stitched chest scar; asym fur pelt with tufts;
//    X leather harness, studded belt, layered kilt + red sash, bracers,
//    fang necklace + fang trinkets; huge notched double-lobed greataxe
//    (dark forged body, bright honed edge strips, iron bands, wrapped haft).
// ===========================================================================

function buildCrag() {
  const Skin = makeMat('CragSkin', '#b27a52', 0.60, 0.0);
  const Hair = makeMat('CragHair', '#2c1f19', 0.74, 0.0);
  const Leather = makeMat('CragLeather', '#74492a', 0.80, 0.0);
  const Fur = makeMat('CragFur', '#806f5c', 0.95, 0.0);
  const Steel = makeMat('CragSteel', '#e0e4e8', 0.24, 0.55);
  const Iron = makeMat('CragIron', '#4b515c', 0.42, 0.72);
  const Paint = makeMat('CragPaint', '#c22c25', 0.62, 0.0);

  // ---- heavy fur-cuffed boots, greaves, knees, thighs (grounded Z=0) ----
  const LEGS = [[0.14, -0.045, 0.14], [-0.15, 0.02, -0.20]];
  for (const [cx, cy, rz] of LEGS) {
    const fpt = (d, z) => [cx + Math.sin(rz) * d, cy - Math.cos(rz) * d, z];
    shape(Leather, [0.155, 0.245, 0.115], [cx, cy + 0.008, 0.0575], [0, 0, rz], null, 0.026, 'crag_boot');
    shape(Iron, [0.142, 0.092, 0.082], fpt(0.102, 0.042), [0, 0, rz], null, 0, 'crag_toecap');
    ico(Fur, [0.10, 0.108, 0.052], [cx, cy + 0.004, 0.142], [0, 0, rz], 1, 'crag_boot_fur');
    limb(Leather, 6, 0.08, 0.072, [cx * 0.93, cy + 0.022, 0.3], [cx, cy + 0.004, 0.11], 'crag_shin');
    const kp = fpt(0.082, 0.30);
    ico(Iron, [0.07, 0.056, 0.066], [kp[0], kp[1] + 0.012, 0.30], null, 1, 'crag_knee');
    limb(Hair, 6, 0.108, 0.088, [cx * 0.78, cy + 0.03, 0.495], [cx, cy + 0.012, 0.298], 'crag_thigh');
  }

  // ---- hips, heavy belt with iron buckle, layered kilt + red sash ----
  shape(Leather, [0.325, 0.24, 0.15], [0, 0.0, 0.515], null, (c) => {
    if (c.z < 0) c.x *= 1.06;
  }, 0, 'crag_hips');
  ringLoft(Leather, [
    { z: 0.578, rx: 0.20, ry: 0.157 },
    { z: 0.632, rx: 0.194, ry: 0.152 },
  ], 10, false, 'crag_belt');
  boxAt(Iron, [0.105, 0.032, 0.09], [0, -0.163, 0.605], null, 0, 'crag_buckle');
  oct(Paint, [0.03, 0.02, 0.034], [0, -0.181, 0.605], null, 'crag_buckle_gem');
  for (const sx of [-1, 1]) {
    boxAt(Iron, [0.03, 0.022, 0.036], [sx * 0.11, -0.132, 0.605], null, 0, 'crag_belt_stud');
  }
  // center dark tabard with red clan stripe
  shape(Hair, [0.135, 0.04, 0.31], [0, -0.155, 0.425], [-0.10, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.22;
  }, 0, 'crag_kilt_c');
  boxAt(Paint, [0.032, 0.02, 0.24], [0, -0.174, 0.418], [-0.10, 0, 0], 0, 'crag_kilt_stripe');
  // leather side-front kilt strips + side flaps
  for (const sx of [-1, 1]) {
    shape(Leather, [0.115, 0.04, 0.27], [sx * 0.128, -0.128, 0.448], [-0.09, -sx * 0.22, 0], (c) => {
      if (c.z < 0) c.x *= 1.18;
    }, 0, 'crag_kilt_s');
    shape(Leather, [0.05, 0.185, 0.25], [sx * 0.193, -0.004, 0.455], [-0.06, -sx * 0.16, 0], null, 0, 'crag_kilt_side');
  }
  shape(Hair, [0.26, 0.04, 0.27], [0, 0.152, 0.44], [0.10, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.15;
  }, 0, 'crag_kilt_back');
  // red war sash knotted at left hip with ragged tail
  oct(Paint, [0.046, 0.04, 0.048], [0.196, -0.062, 0.60], null, 'crag_sash_knot');
  shape(Paint, [0.085, 0.035, 0.3], [0.205, -0.068, 0.44], [-0.08, -0.30, 0.15], (c) => {
    if (c.z < 0) c.x *= 1.12;
  }, 0, 'crag_sash');
  cone(Paint, 4, 0.045, 0.0, 0.085, [0.252, -0.082, 0.275], [Math.PI, 0, 0], 'crag_sash_tatter');

  // ---- bare muscular torso, pecs, abs ----
  ringLoft(Skin, [
    { z: 0.575, rx: 0.185, ry: 0.135 },
    { z: 0.63, rx: 0.188, ry: 0.138 },
    { z: 0.70, rx: 0.222, ry: 0.15 },
    { z: 0.778, rx: 0.25, ry: 0.158 },
    { z: 0.835, rx: 0.226, ry: 0.145 },
    { z: 0.895, rx: 0.082, ry: 0.075 },
  ], 10, false, 'crag_torso');
  for (const sx of [-1, 1]) {
    ico(Skin, [0.102, 0.062, 0.068], [sx * 0.096, -0.122, 0.793], null, 1, 'crag_pec');
    ico(Skin, [0.054, 0.034, 0.05], [sx * 0.046, -0.141, 0.738], null, 1, 'crag_ab1');
    ico(Skin, [0.052, 0.032, 0.046], [sx * 0.046, -0.134, 0.684], null, 1, 'crag_ab2');
  }

  // ---- layered red war paint (chest slashes, rib bars, abs stripe) ----
  boxAt(Paint, [0.034, 0.02, 0.175], [0.10, -0.176, 0.79], [0, -0.5, 0.14], 0, 'crag_paint_slash1');
  boxAt(Paint, [0.028, 0.02, 0.15], [0.156, -0.173, 0.778], [0, -0.5, 0.14], 0, 'crag_paint_slash2');
  boxAt(Paint, [0.105, 0.02, 0.026], [-0.085, -0.172, 0.762], [0, 0, 0.08], 0, 'crag_paint_rib1');
  boxAt(Paint, [0.105, 0.02, 0.026], [-0.088, -0.158, 0.718], [0, 0, 0.08], 0, 'crag_paint_rib2');
  boxAt(Paint, [0.022, 0.018, 0.115], [0.047, -0.16, 0.69], [0.05, 0.12, 0], 0, 'crag_paint_abs');

  // ---- stitched scar across right pec ----
  stitchedScar(Hair, Skin, [-0.158, -0.168, 0.828], [-0.058, -0.183, 0.778], 0.016, [0.34, 0.68], 0.042, 'crag_chest_scar');

  // ---- X leather harness + iron studs/buckles + right shoulder pad ----
  strut(Leather, [0.172, -0.088, 0.884], [0.03, -0.169, 0.762], 0.078, 0.034, 0, 'crag_harness_a1', [0, 0, 1]);
  strut(Leather, [0.03, -0.169, 0.762], [-0.172, -0.14, 0.612], 0.078, 0.034, 0, 'crag_harness_a2', [0, 0, 1]);
  strut(Leather, [-0.172, -0.09, 0.884], [-0.012, -0.171, 0.752], 0.07, 0.032, 0, 'crag_harness_b1', [0, 0, 1]);
  strut(Leather, [-0.012, -0.171, 0.752], [0.14, -0.147, 0.655], 0.07, 0.032, 0, 'crag_harness_b2', [0, 0, 1]);
  strut(Leather, [0.172, 0.146, 0.884], [-0.17, 0.156, 0.612], 0.076, 0.034, 0, 'crag_harness_back', [0, 0, 1]);
  boxAt(Iron, [0.062, 0.032, 0.058], [0.03, -0.188, 0.762], [0, 0.55, 0], 0, 'crag_harness_buckle');
  boxAt(Iron, [0.032, 0.022, 0.032], [0.095, -0.172, 0.822], [0, 0.55, 0], 0, 'crag_harness_stud');
  // right shoulder strap pad
  shape(Leather, [0.105, 0.2, 0.05], [-0.212, -0.004, 0.874], [0, 0.42, 0], null, 0, 'crag_shoulder_pad');
  oct(Iron, [0.03, 0.024, 0.03], [-0.226, -0.008, 0.902], null, 'crag_pad_stud');

  // ---- asymmetrical fur pelt over left shoulder, sweeping across the back ----
  ico(Fur, [0.19, 0.17, 0.098], [0.225, 0.03, 0.875], null, 1, 'crag_fur_shoulder');
  ico(Fur, [0.10, 0.075, 0.085], [0.185, -0.115, 0.845], null, 1, 'crag_fur_front');
  ico(Fur, [0.25, 0.11, 0.10], [0.035, 0.14, 0.865], null, 1, 'crag_fur_back');
  ico(Fur, [0.145, 0.10, 0.088], [-0.165, 0.125, 0.84], null, 1, 'crag_fur_back2');
  shape(Fur, [0.20, 0.05, 0.40], [-0.135, 0.185, 0.665], [0.04, 0.10, 0.06], (c) => {
    if (c.z < 0) c.x *= 0.82;
  }, 0.014, 'crag_fur_tail');
  const TUFTS = [
    [[0.26, 0.02, 0.935], [0.348, 0.035, 0.965]],
    [[0.185, -0.15, 0.82], [0.155, -0.196, 0.762]],
    [[0.26, 0.09, 0.845], [0.342, 0.12, 0.812]],
    [[-0.135, 0.208, 0.49], [-0.152, 0.224, 0.408]],
  ];
  for (const [a, b] of TUFTS) limb(Fur, 4, 0.046, 0.004, a, b, 'crag_fur_tuft');
  // layered fur clump + ragged tufts on the back tail so it reads as pelt, not a board
  ico(Fur, [0.105, 0.055, 0.13], [-0.138, 0.204, 0.69], null, 1, 'crag_fur_backclump');
  limb(Fur, 4, 0.04, 0.004, [-0.188, 0.202, 0.5], [-0.205, 0.22, 0.42], 'crag_fur_tuft');
  limb(Fur, 4, 0.04, 0.004, [-0.088, 0.202, 0.5], [-0.076, 0.22, 0.43], 'crag_fur_tuft');
  // iron ring + fang clasp pinning the pelt
  oct(Iron, [0.042, 0.036, 0.042], [0.178, -0.15, 0.868], null, 'crag_pelt_clasp');
  limb(Steel, 4, 0.022, 0.004, [0.178, -0.162, 0.862], [0.166, -0.178, 0.798], 'crag_pelt_fang');

  // ---- fang/tusk necklace under the beard ----
  for (const sx of [-1, 1]) {
    limb(Leather, 4, 0.01, 0.01, [sx * 0.088, -0.07, 0.898], [sx * 0.098, -0.168, 0.792], 'crag_cord');
    limb(Leather, 4, 0.01, 0.01, [sx * 0.098, -0.168, 0.792], [sx * 0.03, -0.192, 0.748], 'crag_cord');
  }
  const FANGS = [
    [[0.094, -0.18, 0.786], [0.098, -0.186, 0.73]],
    [[0.062, -0.192, 0.764], [0.064, -0.2, 0.712]],
    [[-0.094, -0.18, 0.786], [-0.098, -0.186, 0.73]],
    [[-0.062, -0.192, 0.764], [-0.064, -0.2, 0.712]],
  ];
  for (const [a, b] of FANGS) limb(Steel, 4, 0.017, 0.003, a, b, 'crag_neck_fang');
  oct(Iron, [0.034, 0.024, 0.04], [0, -0.198, 0.734], null, 'crag_pendant');
  limb(Steel, 4, 0.026, 0.003, [0, -0.204, 0.724], [0.012, -0.208, 0.652], 'crag_pendant_tusk');

  // hip fang trinkets on right belt
  limb(Leather, 4, 0.008, 0.008, [-0.115, -0.142, 0.59], [-0.122, -0.15, 0.545], 'crag_hip_cord');
  limb(Steel, 4, 0.016, 0.003, [-0.122, -0.15, 0.548], [-0.132, -0.156, 0.492], 'crag_hip_fang');
  limb(Steel, 4, 0.014, 0.003, [-0.142, -0.14, 0.548], [-0.156, -0.144, 0.50], 'crag_hip_fang2');

  // ---- greataxe haft geometry (diagonal two-handed grip) ----
  const hB = [0.255, -0.17, 0.018];
  const hT = [-0.185, -0.215, 0.995];
  const hd = [hT[0] - hB[0], hT[1] - hB[1], hT[2] - hB[2]];
  const hlen = Math.hypot(hd[0], hd[1], hd[2]);
  const u = [hd[0] / hlen, hd[1] / hlen, hd[2] / hlen];
  const pos = (t) => [hB[0] + hd[0] * t, hB[1] + hd[1] * t, hB[2] + hd[2] * t];
  const handR = pos(0.70);
  const handL = pos(0.45);

  // ---- right arm (-X, upper grip) ----
  const shR = [-0.235, 0.0, 0.822], elR = [-0.30, -0.14, 0.715];
  ico(Skin, [0.10, 0.097, 0.094], [-0.238, 0.0, 0.842], null, 1, 'crag_deltoid_r');
  limb(Skin, 6, 0.088, 0.074, shR, elR, 'crag_uarm_r');
  ico(Skin, [0.082, 0.08, 0.08], [-0.268, -0.066, 0.786], null, 1, 'crag_bicep_r');
  limb(Paint, 6, 0.091, 0.087, lerp3(shR, elR, 0.28), lerp3(shR, elR, 0.44), 'crag_armband_r');
  ico(Skin, [0.068, 0.066, 0.066], elR, null, 1, 'crag_elbow_r');
  limb(Skin, 6, 0.07, 0.058, elR, handR, 'crag_farm_r');
  limb(Leather, 6, 0.078, 0.067, lerp3(elR, handR, 0.28), lerp3(elR, handR, 0.9), 'crag_bracer_r');
  limb(Iron, 4, 0.084, 0.082, lerp3(elR, handR, 0.3), lerp3(elR, handR, 0.42), 'crag_bracer_band_r');
  oct(Iron, [0.024, 0.02, 0.024], [lerp3(elR, handR, 0.64)[0], lerp3(elR, handR, 0.64)[1] - 0.07, lerp3(elR, handR, 0.64)[2]], null, 'crag_bracer_stud_r');
  ico(Skin, [0.06, 0.064, 0.058], [handR[0], handR[1] - 0.002, handR[2]], null, 1, 'crag_hand_r');
  for (const k of [-0.024, 0.024]) {
    boxAt(Skin, [0.048, 0.05, 0.046], [handR[0] + u[0] * k, handR[1] - 0.033, handR[2] + u[2] * k], [0, 0, 0], 0, 'crag_finger_r');
  }

  // ---- left arm (+X, lower grip; shoulder hidden under the pelt) ----
  const shL = [0.225, 0.0, 0.82], elL = [0.19, -0.15, 0.66];
  limb(Skin, 6, 0.088, 0.074, shL, elL, 'crag_uarm_l');
  ico(Skin, [0.066, 0.064, 0.064], elL, null, 1, 'crag_elbow_l');
  limb(Skin, 6, 0.068, 0.056, elL, handL, 'crag_farm_l');
  limb(Leather, 6, 0.077, 0.064, lerp3(elL, handL, 0.28), lerp3(elL, handL, 0.9), 'crag_bracer_l');
  limb(Iron, 4, 0.082, 0.08, lerp3(elL, handL, 0.3), lerp3(elL, handL, 0.42), 'crag_bracer_band_l');
  oct(Iron, [0.024, 0.02, 0.024], [lerp3(elL, handL, 0.64)[0], lerp3(elL, handL, 0.64)[1] - 0.068, lerp3(elL, handL, 0.64)[2]], null, 'crag_bracer_stud_l');
  ico(Skin, [0.058, 0.062, 0.056], [handL[0], handL[1] - 0.002, handL[2]], null, 1, 'crag_hand_l');
  boxAt(Skin, [0.048, 0.05, 0.046], [handL[0] + u[0] * -0.022, handL[1] - 0.032, handL[2] + u[2] * -0.022], [0, 0, 0], 0, 'crag_finger_l');

  // ---- greataxe haft, wraps, iron bands, butt cap, top spike ----
  limb(Leather, 6, 0.027, 0.025, hB, hT, 'crag_haft');
  limb(Iron, 6, 0.034, 0.031, hB, pos(0.055), 'crag_buttcap');
  limb(Hair, 6, 0.032, 0.032, pos(0.06), pos(0.2), 'crag_hafwrap1');
  limb(Iron, 6, 0.034, 0.034, pos(0.2), pos(0.235), 'crag_hafband1');
  limb(Iron, 6, 0.034, 0.034, pos(0.56), pos(0.595), 'crag_hafband2');
  limb(Hair, 6, 0.032, 0.032, pos(0.62), pos(0.79), 'crag_hafwrap2');
  limb(Iron, 4, 0.034, 0.004, hT, [hT[0] + u[0] * 0.075, hT[1] + u[1] * 0.075, hT[2] + u[2] * 0.075], 'crag_axe_topspike');

  // ---- huge notched double-lobed greataxe head ----
  const H = pos(0.80);
  const plen = Math.hypot(u[0], u[2]);
  const p = [-u[2] / plen, 0, u[0] / plen];
  const thetaH = Math.atan2(u[0], u[2]);
  const bladePt = (a, b, y) => [H[0] + p[0] * a + u[0] * b, y, H[2] + p[2] * a + u[2] * b];
  const BY = -0.216;
  shape(Iron, [0.105, 0.098, 0.225], [H[0], H[1] - 0.004, H[2]], [0, thetaH, 0], null, 0.014, 'crag_axe_socket');
  // dark forged iron blade body: two swept horns with a deep bright V notch + edge chip
  const OUT = [
    [0.025, -0.16], [0.10, -0.218], [0.19, -0.20], [0.236, -0.156], [0.216, -0.132],
    [0.256, -0.104], [0.27, -0.05], [0.165, -0.012], [0.268, 0.045], [0.256, 0.115],
    [0.19, 0.195], [0.095, 0.218], [0.025, 0.16], [0.06, 0.085], [0.06, -0.085],
  ];
  plate(Iron, OUT.map(([a, b]) => bladePt(a, b, BY - 0.027)), [0, 0.054, 0], 0, 'crag_axe_body');
  // bright honed steel edge strips that run into and out of the V notch
  const EDL = [
    [0.10, -0.218], [0.19, -0.20], [0.236, -0.156], [0.216, -0.132], [0.256, -0.104], [0.27, -0.05],
    [0.165, -0.012], [0.155, -0.058], [0.208, -0.085], [0.176, -0.102], [0.18, -0.124],
    [0.145, -0.155], [0.06, -0.165],
  ];
  const EDU = [
    [0.095, 0.218], [0.19, 0.195], [0.256, 0.115], [0.268, 0.045], [0.165, -0.012],
    [0.152, 0.028], [0.214, 0.05], [0.204, 0.102], [0.148, 0.155], [0.06, 0.165],
  ];
  plate(Steel, EDL.map(([a, b]) => bladePt(a, b, BY - 0.034)), [0, 0.068, 0], 0, 'crag_axe_edge_l');
  plate(Steel, EDU.map(([a, b]) => bladePt(a, b, BY - 0.034)), [0, 0.068, 0], 0, 'crag_axe_edge_u');
  // steel rivets at socket shoulders (front)
  for (const bb of [-0.062, 0.062]) {
    oct(Steel, [0.02, 0.014, 0.02], bladePt(0.02, bb, BY - 0.04), null, 'crag_axe_rivet');
  }
  // back poll spike and hanging fang charm from the socket
  limb(Iron, 4, 0.038, 0.005, [H[0] - p[0] * 0.075, H[1] - 0.004, H[2] - p[2] * 0.075],
    [H[0] - p[0] * 0.145, H[1] - 0.004, H[2] - p[2] * 0.145], 'crag_axe_poll');
  limb(Leather, 4, 0.009, 0.009, [H[0] - 0.012, H[1] - 0.058, H[2] - 0.05], [H[0] - 0.022, H[1] - 0.062, H[2] - 0.105], 'crag_axe_charm_cord');
  limb(Steel, 4, 0.018, 0.003, [H[0] - 0.022, H[1] - 0.062, H[2] - 0.1], [H[0] - 0.04, H[1] - 0.068, H[2] - 0.165], 'crag_axe_charm_fang');

  // ---- neck, head, strong brow, eyes, face scar, paint ----
  limb(Skin, 6, 0.08, 0.07, [0, 0.005, 0.855], [0, -0.008, 0.91], 'crag_neck');
  ico(Skin, [0.11, 0.106, 0.106], [0, -0.025, 0.938], null, 2, 'crag_head');
  shape(Skin, [0.148, 0.12, 0.082], [0, -0.062, 0.888], [0.07, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.85;
  }, 0.024, 'crag_jaw');
  shape(Skin, [0.044, 0.058, 0.062], [0, -0.128, 0.94], [0.15, 0, 0], null, 0, 'crag_nose');
  for (const sx of [-1, 1]) {
    boxAt(Hair, [0.074, 0.026, 0.025], [sx * 0.048, -0.123, 0.982], [0, -sx * 0.3, 0], 0, 'crag_brow');
    boxAt(Skin, [0.026, 0.042, 0.058], [sx * 0.11, -0.018, 0.942], [0, 0, -sx * 0.12], 0, 'crag_ear');
    boxAt(Hair, [0.022, 0.05, 0.075], [sx * 0.098, -0.065, 0.958], null, 0, 'crag_sideburn');
    boxAt(Hair, [0.056, 0.022, 0.02], [sx * 0.034, -0.13, 0.917], [0, sx * 0.35, 0], 0, 'crag_mustache');
    boxAt(Paint, [0.018, 0.018, 0.06], [sx > 0 ? 0.068 : 0.09, sx > 0 ? -0.114 : -0.094, sx > 0 ? 0.928 : 0.924], [0, 0.15, sx * 0.32], 0, 'crag_facepaint');
  }
  // left (+X) eye open under angled brow, right (-X) eye squinted under the scar
  boxAt(Hair, [0.044, 0.026, 0.018], [0.046, -0.126, 0.958], [0, -0.14, 0], 0, 'crag_eye_l');
  oct(Steel, [0.011, 0.008, 0.011], [0.043, -0.139, 0.958], null, 'crag_glint_l');
  boxAt(Hair, [0.044, 0.026, 0.011], [-0.046, -0.126, 0.956], [0, 0.18, 0], 0, 'crag_eye_r');
  oct(Steel, [0.009, 0.008, 0.007], [-0.044, -0.139, 0.957], null, 'crag_glint_r');
  strut(Hair, [-0.055, -0.106, 0.998], [-0.043, -0.123, 0.974], 0.014, 0.012, 0, 'crag_scar_a', [0, 0, 1]);
  strut(Hair, [-0.043, -0.123, 0.974], [-0.032, -0.133, 0.936], 0.013, 0.012, 0, 'crag_scar_b', [0, 0, 1]);
  boxAt(Skin, [0.036, 0.016, 0.01], [-0.049, -0.134, 0.986], [0, 0.82, 0], 0, 'crag_scar_st1');
  boxAt(Skin, [0.034, 0.016, 0.01], [-0.038, -0.145, 0.955], [0, 1.22, 0], 0, 'crag_scar_st2');
  oct(Iron, [0.022, 0.022, 0.024], [-0.121, -0.03, 0.912], null, 'crag_earring');

  // ---- wild layered beard: chin mass, long braided tip w/ red tie, side braids ----
  shape(Hair, [0.132, 0.064, 0.088], [0, -0.104, 0.9], [0.12, 0, 0], (c) => {
    if (c.z < 0) c.x *= 0.8;
  }, 0.018, 'crag_beard');
  const brA = [0, -0.124, 0.862], brB = [0, -0.17, 0.786];
  limb(Hair, 5, 0.032, 0.018, brA, brB, 'crag_beard_braid');
  limb(Paint, 4, 0.027, 0.025, lerp3(brA, brB, 0.28), lerp3(brA, brB, 0.46), 'crag_beard_tie');
  oct(Hair, [0.024, 0.026, 0.032], [0, -0.176, 0.778], null, 'crag_beard_tip');
  for (const sx of [-1, 1]) {
    const a = [sx * 0.09, -0.10, 0.92], c = [sx * 0.092, -0.168, 0.825];
    limb(Hair, 4, 0.027, 0.008, a, c, 'crag_sidebraid');
    oct(Paint, [0.026, 0.026, 0.026], lerp3(a, c, 0.5), null, 'crag_sidebraid_bead');
  }

  // ---- tall dark topknot with red tie and swept-back ponytail ----
  ico(Hair, [0.074, 0.074, 0.03], [0, 0.006, 1.02], null, 1, 'crag_hair_cap');
  limb(Paint, 4, 0.043, 0.039, [0, 0.006, 1.03], [0, 0.008, 1.042], 'crag_knot_tie');
  ico(Hair, [0.05, 0.05, 0.027], [0, 0.008, 1.051], null, 1, 'crag_knot');
  limb(Hair, 4, 0.032, 0.026, [0, 0.032, 1.026], [0.01, 0.125, 1.006], 'crag_pony1');
  limb(Hair, 4, 0.026, 0.007, [0.01, 0.125, 1.006], [0.036, 0.2, 0.922], 'crag_pony2');
}

function buildDuneDuelist() {
  const Sand = makeMat('DuneSandCloth', '#e2cfa6', 0.76, 0.0);
  const Gold = makeMat('DuneGoldTrim', '#dfa43c', 0.28, 0.78);
  const Bronze = makeMat('DuneBronzeLeather', '#8a5732', 0.58, 0.28);
  const Teal = makeMat('DuneTealCloth', '#1d7280', 0.70, 0.0);
  const Steel = makeMat('DuneScimitarSteel', '#dce4ef', 0.2, 0.88);
  const Skin = makeMat('DuneSkin', '#c0885c', 0.62, 0.0);
  const Dark = makeMat('DuneDark', '#30231c', 0.74, 0.0);

  // ---- legs: staggered fencing stance, baggy sand trousers, curled boots ----
  // left (+X) forward
  boxAt(Bronze, [0.125, 0.205, 0.095], [0.118, -0.075, 0.0475], [0, 0, 0.10], 0.022, 'dd_boot_l');
  limb(Gold, 4, 0.03, 0.006, [0.13, -0.16, 0.05], [0.15, -0.212, 0.09], 'dd_toecurl_l');
  limb(Sand, 6, 0.082, 0.054, [0.118, -0.058, 0.30], [0.118, -0.078, 0.085], 'dd_shin_l');
  limb(Gold, 4, 0.062, 0.062, [0.118, -0.072, 0.092], [0.118, -0.075, 0.118], 'dd_ankle_l');
  limb(Sand, 6, 0.106, 0.08, [0.098, 0.0, 0.50], [0.118, -0.058, 0.30], 'dd_thigh_l');
  ico(Bronze, [0.06, 0.044, 0.054], [0.118, -0.128, 0.292], null, 1, 'dd_knee_l');
  oct(Gold, [0.026, 0.02, 0.028], [0.118, -0.168, 0.292], null, 'dd_kneestud_l');
  // right (-X) trailing
  boxAt(Bronze, [0.125, 0.205, 0.095], [-0.135, 0.075, 0.0475], [0, 0, -0.22], 0.022, 'dd_boot_r');
  limb(Gold, 4, 0.03, 0.006, [-0.172, -0.088, 0.05], [-0.196, -0.14, 0.09], 'dd_toecurl_r');
  limb(Sand, 6, 0.082, 0.054, [-0.132, 0.058, 0.30], [-0.135, 0.078, 0.085], 'dd_shin_r');
  limb(Gold, 4, 0.064, 0.062, [-0.133, 0.072, 0.092], [-0.134, 0.075, 0.118], 'dd_ankle_r');
  limb(Sand, 6, 0.106, 0.08, [-0.098, 0.0, 0.50], [-0.132, 0.058, 0.30], 'dd_thigh_r');
  ico(Bronze, [0.06, 0.044, 0.054], [-0.142, 0.118, 0.292], null, 1, 'dd_knee_r');
  oct(Gold, [0.026, 0.02, 0.028], [-0.156, 0.155, 0.292], null, 'dd_kneestud_r');

  // ---- hips / teal tunic skirt + sand overskirt panels + back tail ----
  ringLoft(Teal, [
    { z: 0.345, rx: 0.205, ry: 0.16, cy: 0.005 },
    { z: 0.44, rx: 0.176, ry: 0.136, cy: 0.004 },
    { z: 0.515, rx: 0.152, ry: 0.116, cy: 0.002 },
  ], 8, false, 'dd_tunic_skirt');
  for (const sx of [-1, 1]) {
    shape(Sand, [0.125, 0.035, 0.20], [sx * 0.076, -0.14, 0.405], [-0.12, 0, 0], (c) => {
      if (c.z < 0) c.x *= 1.14; else c.x *= 0.84;
    }, 0, 'dd_overskirt');
    boxAt(Gold, [0.118, 0.03, 0.026], [sx * 0.078, -0.153, 0.314], [-0.12, 0, 0], 0, 'dd_overskirt_hem');
  }
  boxAt(Gold, [0.10, 0.026, 0.024], [0, -0.148, 0.348], [-0.10, 0, 0], 0, 'dd_skirt_hem');
  shape(Teal, [0.225, 0.035, 0.27], [0, 0.148, 0.385], [0.14, 0, 0], (c) => {
    if (c.z < 0) c.x *= 1.12; else c.x *= 0.88;
  }, 0, 'dd_back_skirt');
  boxAt(Gold, [0.218, 0.03, 0.028], [0, 0.17, 0.262], [0.14, 0, 0], 0, 'dd_back_skirt_hem');
  ribbon(Teal, [
    [-0.165, 0.01, 0.47], [-0.225, 0.075, 0.42], [-0.275, 0.14, 0.34], [-0.30, 0.19, 0.26],
  ], [0.045, 0.06, 0.065, 0.055], 0.008, [0.7, -0.5, 0.4], 'dd_hip_drape');

  // ---- torso: teal tunic + bronze cuirass + gold band + gold scales ----
  ringLoft(Teal, [
    { z: 0.505, rx: 0.146, ry: 0.113 },
    { z: 0.61, rx: 0.166, ry: 0.122 },
    { z: 0.70, rx: 0.178, ry: 0.126 },
    { z: 0.755, rx: 0.105, ry: 0.086 },
  ], 10, false, 'dd_torso');
  ringLoft(Bronze, [
    { z: 0.552, rx: 0.166, ry: 0.126 },
    { z: 0.62, rx: 0.186, ry: 0.138 },
    { z: 0.695, rx: 0.182, ry: 0.132 },
    { z: 0.742, rx: 0.114, ry: 0.094 },
  ], 10, false, 'dd_cuirass');
  ringLoft(Gold, [
    { z: 0.545, rx: 0.17, ry: 0.129 },
    { z: 0.575, rx: 0.176, ry: 0.132 },
  ], 10, false, 'dd_cuirass_band');
  // faceted gold scales in three rows on the cuirass front
  const ROWS = [
    { z: 0.697, rx: 0.182, ry: 0.132 },
    { z: 0.655, rx: 0.186, ry: 0.136 },
    { z: 0.613, rx: 0.184, ry: 0.135 },
  ];
  for (const row of ROWS) {
    for (const x of [-0.104, -0.036, 0.036, 0.104]) {
      const yy = -row.ry * Math.sqrt(Math.max(0.05, 1 - Math.pow(x / row.rx, 2))) - 0.004;
      oct(Gold, [0.03, 0.018, 0.033], [x, yy, row.z], null, 'dd_scale');
    }
  }
  // chest medallion with teal gem
  ico(Gold, [0.04, 0.022, 0.046], [0, -0.143, 0.665], null, 1, 'dd_medallion');
  oct(Teal, [0.024, 0.016, 0.03], [0, -0.16, 0.665], null, 'dd_medallion_gem');
  // sand chest sash with gold edge ribbon
  ribbon(Sand, [
    [-0.115, -0.095, 0.748], [-0.045, -0.14, 0.69], [0.035, -0.148, 0.624], [0.118, -0.12, 0.552],
  ], [0.042, 0.048, 0.048, 0.044], 0.012, [
    [0.66, 0.2, 0.72], [0.68, 0.2, 0.7], [0.68, 0.2, 0.7], [0.66, 0.25, 0.7],
  ], 'dd_chest_sash');
  ribbon(Gold, [
    [-0.12, -0.118, 0.728], [-0.052, -0.16, 0.668], [0.028, -0.166, 0.602], [0.11, -0.138, 0.533],
  ], [0.012, 0.013, 0.013, 0.012], 0.011, [
    [0.66, 0.2, 0.72], [0.68, 0.2, 0.7], [0.68, 0.2, 0.7], [0.66, 0.25, 0.7],
  ], 'dd_chest_sash_trim');
  // teal back sash
  ribbon(Teal, [
    [-0.105, 0.10, 0.742], [-0.02, 0.134, 0.672], [0.07, 0.132, 0.608], [0.132, 0.106, 0.555],
  ], [0.04, 0.046, 0.046, 0.04], 0.01, [
    [0.6, 0.2, -0.75], [0.6, 0.2, -0.75], [0.6, 0.2, -0.75], [0.6, 0.2, -0.75],
  ], 'dd_back_sash');

  // ---- layered waist sashes + knot + flowing sand/gold trailing tail ----
  ringLoft(Sand, [
    { z: 0.475, rx: 0.175, ry: 0.139 },
    { z: 0.538, rx: 0.17, ry: 0.135 },
  ], 10, false, 'dd_waist_sash');
  ringLoft(Gold, [
    { z: 0.506, rx: 0.178, ry: 0.142 },
    { z: 0.532, rx: 0.173, ry: 0.138 },
  ], 10, false, 'dd_sash_band');
  ico(Gold, [0.042, 0.034, 0.04], [0.156, -0.066, 0.508], null, 1, 'dd_sash_knot');
  ribbon(Sand, [
    [0.15, 0.045, 0.50], [0.215, 0.14, 0.455], [0.268, 0.228, 0.368], [0.292, 0.305, 0.262],
  ], [0.048, 0.068, 0.076, 0.06], 0.009, [0.78, -0.55, 0.22], 'dd_sash_tail');
  ribbon(Gold, [
    [0.288, 0.296, 0.285], [0.298, 0.33, 0.196],
  ], [0.068, 0.056], 0.011, [0.78, -0.55, 0.22], 'dd_sash_tip');

  // ---- neck scarf cowl, clasp, trailing teal scarf ----
  ringLoft(Sand, [
    { z: 0.738, rx: 0.136, ry: 0.112 },
    { z: 0.788, rx: 0.112, ry: 0.095 },
    { z: 0.815, rx: 0.08, ry: 0.072 },
  ], 10, false, 'dd_scarf_cowl');
  ico(Gold, [0.032, 0.024, 0.036], [0, -0.112, 0.774], null, 1, 'dd_scarf_clasp');
  oct(Teal, [0.018, 0.013, 0.022], [0, -0.129, 0.774], null, 'dd_scarf_gem');
  ribbon(Teal, [
    [0.072, 0.072, 0.78], [0.145, 0.158, 0.732], [0.208, 0.248, 0.654], [0.245, 0.318, 0.562],
  ], [0.034, 0.052, 0.062, 0.05], 0.008, [
    [0.6, -0.5, 0.6], [0.55, -0.45, 0.7], [0.5, -0.4, 0.76], [0.45, -0.35, 0.82],
  ], 'dd_scarf_tail');
  ribbon(Gold, [
    [0.242, 0.312, 0.578], [0.258, 0.338, 0.512],
  ], [0.058, 0.045], 0.01, [0.45, -0.35, 0.82], 'dd_scarf_tip');

  // ---- right (-X) arm: scaled pauldron, wraps, glove, ornate scimitar ----
  const handR = [-0.286, -0.176, 0.668];
  limb(Teal, 6, 0.064, 0.054, [-0.203, 0.0, 0.70], [-0.268, -0.05, 0.615], 'dd_uarm_r');
  ico(Bronze, [0.092, 0.096, 0.076], [-0.232, 0.0, 0.735], null, 1, 'dd_pauldron_r');
  shape(Bronze, [0.135, 0.168, 0.06], [-0.26, -0.016, 0.686], [0, -0.45, 0], null, 0, 'dd_pauldron_lame_r');
  oct(Gold, [0.036, 0.03, 0.036], [-0.236, -0.008, 0.792], null, 'dd_pauldron_stud_r');
  oct(Gold, [0.03, 0.018, 0.034], [-0.244, -0.06, 0.752], null, 'dd_pauldron_scale_a');
  oct(Gold, [0.03, 0.018, 0.034], [-0.268, -0.036, 0.728], null, 'dd_pauldron_scale_b');
  limb(Gold, 4, 0.02, 0.007, [-0.29, 0.0, 0.765], [-0.336, 0.0, 0.794], 'dd_pauldron_fin');
  ico(Bronze, [0.054, 0.054, 0.054], [-0.268, -0.05, 0.615], null, 1, 'dd_elbow_r');
  const shR2 = [-0.268, -0.05, 0.615];
  limb(Sand, 6, 0.058, 0.05, shR2, handR, 'dd_forearm_wrap_r');
  limb(Bronze, 5, 0.061, 0.06, lerp3(shR2, handR, 0.28), lerp3(shR2, handR, 0.42), 'dd_forearm_band_r');
  limb(Gold, 6, 0.054, 0.052, lerp3(shR2, handR, 0.8), lerp3(shR2, handR, 0.95), 'dd_cuff_r');
  ico(Bronze, [0.048, 0.05, 0.05], [handR[0], handR[1] - 0.004, handR[2]], null, 1, 'dd_glove_r');

  const bDir = new Vector([-0.20, -0.42, 0.885]).normalized();
  const gp = new Vector(handR).add(bDir.mul(0.052));
  const SM = frameMatrix([gp.x, gp.y, gp.z], [bDir.x, bDir.y, bDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.02, cx: 0.0, hw: 0.03, ht: 0.012 },
    { z: 0.07, cx: 0.01, hw: 0.045, ht: 0.013 },
    { z: 0.14, cx: 0.028, hw: 0.052, ht: 0.012 },
    { z: 0.21, cx: 0.055, hw: 0.056, ht: 0.011 },
    { z: 0.275, cx: 0.09, hw: 0.052, ht: 0.01 },
    { z: 0.325, cx: 0.135, hw: 0.04, ht: 0.008 },
    { z: 0.352, cx: 0.175, hw: 0.018, ht: 0.005 },
    { z: 0.36, cx: 0.196, hw: 0.003, ht: 0.0025 },
  ], SM, 'dd_scimitar');
  boxWithM(Gold, [0.168, 0.05, 0.032], SM, 0, 'dd_guard');
  limb(Gold, 4, 0.02, 0.005, tf(SM, 0.076, 0, 0), tf(SM, 0.096, 0, 0.036), 'dd_quillon_a');
  limb(Gold, 4, 0.02, 0.005, tf(SM, -0.076, 0, 0), tf(SM, -0.096, 0, 0.036), 'dd_quillon_b');
  icoWithM(Gold, [0.028, 0.014, 0.032], SM.matmul(Matrix.Translation(Vector([0, -0.022, 0.002]))), 1, 'dd_guard_setting');
  octWithM(Teal, [0.024, 0.016, 0.03], SM.matmul(Matrix.Translation(Vector([0, -0.034, 0.002]))), 'dd_guard_jewel');
  boxWithM(Bronze, [0.038, 0.036, 0.1], SM.matmul(Matrix.Translation(Vector([0, 0, -0.05]))), 0, 'dd_grip');
  limb(Gold, 4, 0.026, 0.026, tf(SM, 0, 0, -0.022), tf(SM, 0, 0, -0.012), 'dd_grip_band_a');
  limb(Gold, 4, 0.025, 0.025, tf(SM, 0, 0, -0.078), tf(SM, 0, 0, -0.068), 'dd_grip_band_b');
  icoWithM(Gold, [0.03, 0.03, 0.032], SM.matmul(Matrix.Translation(Vector([0, 0, -0.106]))), 1, 'dd_pommel');
  octWithM(Teal, [0.02, 0.02, 0.022], SM.matmul(Matrix.Translation(Vector([0, 0, -0.13]))), 'dd_pommel_jewel');

  // ---- left (+X) arm: puffed sleeve, wraps, glove, ornate buckler ----
  limb(Sand, 6, 0.068, 0.056, [0.205, 0.0, 0.70], [0.275, -0.05, 0.615], 'dd_uarm_l');
  limb(Sand, 6, 0.08, 0.064, [0.168, 0.0, 0.738], [0.266, -0.012, 0.712], 'dd_shoulder_wrap_l');
  const shL2 = [0.275, -0.05, 0.615], handL = [0.238, -0.172, 0.602];
  limb(Sand, 6, 0.058, 0.05, shL2, handL, 'dd_forearm_wrap_l');
  limb(Bronze, 5, 0.06, 0.059, lerp3(shL2, handL, 0.3), lerp3(shL2, handL, 0.46), 'dd_forearm_band_l');
  limb(Gold, 6, 0.054, 0.052, lerp3(shL2, handL, 0.76), lerp3(shL2, handL, 0.92), 'dd_wristband_l');
  ico(Bronze, [0.046, 0.048, 0.048], [0.234, -0.184, 0.598], null, 1, 'dd_glove_l');

  const BM = TRS([0.228, -0.236, 0.606], [0, 0, 0.14], null);
  const bmY = (v) => BM.matmul(Matrix.Translation(Vector([0, -v, 0])));
  const bmPt = (x, y, z) => BM.matmul(Matrix.Translation(Vector([x, -y, z])));
  limb(Gold, 10, 0.168, 0.168, tf(BM, 0, -0.045, 0), tf(BM, 0, 0.008, 0), 'dd_buckler_rim');
  limb(Teal, 10, 0.135, 0.135, tf(BM, 0, -0.068, 0), tf(BM, 0, -0.04, 0), 'dd_buckler_face');
  limb(Gold, 10, 0.094, 0.094, tf(BM, 0, -0.074, 0), tf(BM, 0, -0.064, 0), 'dd_buckler_ring');
  limb(Teal, 10, 0.068, 0.068, tf(BM, 0, -0.081, 0), tf(BM, 0, -0.07, 0), 'dd_buckler_inner');
  limb(Gold, 8, 0.04, 0.03, tf(BM, 0, -0.094, 0), tf(BM, 0, -0.078, 0), 'dd_buckler_boss');
  octWithM(Teal, [0.022, 0.015, 0.022], bmY(0.098), 'dd_buckler_gem');
  for (const [rx, rz] of [[0.152, 0], [-0.152, 0], [0, 0.152], [0, -0.152]]) {
    octWithM(Gold, [0.018, 0.014, 0.018], bmPt(rx, 0.056, rz), 'dd_buckler_rivet');
  }
  // gold diamond petals at the cardinal points of the inner ring
  octWithM(Gold, [0.026, 0.016, 0.042], bmPt(0, 0.078, 0.112), 'dd_buckler_petal');
  octWithM(Gold, [0.026, 0.016, 0.042], bmPt(0, 0.078, -0.112), 'dd_buckler_petal');
  octWithM(Gold, [0.042, 0.016, 0.026], bmPt(0.112, 0.078, 0), 'dd_buckler_petal');
  octWithM(Gold, [0.042, 0.016, 0.026], bmPt(-0.112, 0.078, 0), 'dd_buckler_petal');

  // ---- neck, expressive face, gold-ringed goatee ----
  limb(Skin, 6, 0.053, 0.048, [0, -0.005, 0.752], [0, -0.012, 0.806], 'dd_neck');
  ico(Skin, [0.108, 0.104, 0.114], [0, -0.014, 0.868], null, 2, 'dd_head', true);
  for (const sx of [-1, 1]) {
    boxAt(Skin, [0.024, 0.04, 0.05], [sx * 0.108, -0.008, 0.868], [0, 0, -sx * 0.12], 0, 'dd_ear');
    ico(Sand, [0.02, 0.01, 0.0135], [sx * 0.044, -0.107, 0.881], null, 1, 'dd_eye_white');
    oct(Dark, [0.012, 0.01, 0.014], [sx * 0.042, -0.115, 0.881], null, 'dd_iris');
    boxAt(Dark, [0.054, 0.014, 0.016], [sx * 0.044, -0.114, 0.912], [0, sx > 0 ? -0.26 : 0.08, 0], 0, 'dd_brow');
    boxAt(Dark, [0.034, 0.014, 0.013], [sx * 0.026, -0.116, 0.845], [0, sx * 0.35, 0], 0, 'dd_mustache');
  }
  ico(Skin, [0.024, 0.03, 0.03], [0, -0.122, 0.864], null, 1, 'dd_nose');
  limb(Dark, 5, 0.024, 0.004, [0, -0.108, 0.832], [0, -0.124, 0.786], 'dd_goatee');
  limb(Gold, 4, 0.017, 0.017, [0, -0.112, 0.822], [0, -0.114, 0.813], 'dd_goatee_ring');
  oct(Gold, [0.02, 0.02, 0.024], [0.12, -0.014, 0.838], null, 'dd_earring');

  // ---- layered desert turban: dome, wrap rolls, jeweled gold band ----
  ico(Sand, [0.14, 0.135, 0.10], [0, 0.012, 0.946], null, 2, 'dd_turban_dome', true);
  ringLoft(Sand, [
    { z: 0.9, rx: 0.136, ry: 0.132, cy: 0.008 },
    { z: 0.96, rx: 0.148, ry: 0.143, cy: 0.008 },
  ], 10, false, 'dd_turban_wrap');
  ringLoftWithM(Sand, [
    { z: -0.02, rx: 0.132, ry: 0.128 },
    { z: 0.0, rx: 0.152, ry: 0.147 },
    { z: 0.02, rx: 0.136, ry: 0.132 },
  ], 10, false, 'dd_turban_roll', TRS([0, 0.014, 0.968], [0.3, 0, -0.22]));
  ringLoft(Gold, [
    { z: 0.908, rx: 0.15, ry: 0.146, cy: 0.008 },
    { z: 0.934, rx: 0.153, ry: 0.148, cy: 0.008 },
  ], 10, false, 'dd_turban_band');
  ico(Gold, [0.042, 0.028, 0.05], [0, -0.132, 0.922], null, 1, 'dd_band_setting');
  oct(Teal, [0.03, 0.02, 0.038], [0, -0.148, 0.922], null, 'dd_band_jewel');
  ico(Gold, [0.03, 0.026, 0.034], [0.112, -0.078, 0.936], null, 1, 'dd_turban_brooch');
  oct(Teal, [0.02, 0.016, 0.022], [0.124, -0.092, 0.936], null, 'dd_brooch_gem');
  leafPlate(Sand, [0.07, -0.038, 0.966], [0.212, 0.08, 1.045], [1, 0, 0], 0.058, 0.009, 'dd_feather_main', 0.36);
  leafPlate(Teal, [0.058, -0.03, 0.976], [0.142, 0.135, 1.06], [1, 0, 0], 0.05, 0.008, 'dd_feather_teal', 0.36);
  leafPlate(Gold, [0.09, -0.022, 0.955], [0.232, 0.04, 0.998], [1, 0, 0], 0.04, 0.008, 'dd_feather_gold', 0.36);
  // twin trailing veils (side + back) with gold tips
  ribbon(Sand, [
    [0.128, 0.0, 0.915], [0.155, 0.032, 0.845], [0.168, 0.085, 0.74],
  ], [0.03, 0.038, 0.034], 0.007, [0.85, -0.4, 0.3], 'dd_veil_side');
  ribbon(Gold, [
    [0.166, 0.076, 0.762], [0.17, 0.095, 0.70],
  ], [0.036, 0.028], 0.009, [0.85, -0.4, 0.3], 'dd_veil_side_tip');
  ribbon(Sand, [
    [0, 0.118, 0.925], [-0.03, 0.185, 0.85], [-0.045, 0.22, 0.745],
  ], [0.042, 0.054, 0.044], 0.007, [1, 0, 0], 'dd_veil_back');
  ribbon(Gold, [
    [-0.045, 0.216, 0.757], [-0.047, 0.222, 0.70],
  ], [0.048, 0.036], 0.009, [1, 0, 0], 'dd_veil_back_tip');

  // ---- desert pouch, water flask & hanging coin trinkets ----
  shape(Bronze, [0.08, 0.058, 0.095], [-0.168, -0.07, 0.485], [0, 0.15, -0.55], null, 0.016, 'dd_pouch');
  boxAt(Gold, [0.075, 0.022, 0.032], [-0.18, -0.096, 0.515], [0, 0.15, -0.55], 0, 'dd_pouch_flap');
  oct(Gold, [0.018, 0.018, 0.018], [-0.186, -0.112, 0.5], null, 'dd_pouch_button');
  ico(Bronze, [0.046, 0.044, 0.058], [0.148, 0.135, 0.475], null, 1, 'dd_flask');
  limb(Gold, 4, 0.02, 0.014, [0.148, 0.135, 0.525], [0.148, 0.135, 0.552], 'dd_flask_neck');
  oct(Sand, [0.02, 0.02, 0.022], [0.148, 0.135, 0.558], null, 'dd_flask_cork');
  limb(Dark, 4, 0.006, 0.006, [0.112, -0.128, 0.50], [0.136, -0.125, 0.43], 'dd_coin_cord');
  oct(Gold, [0.02, 0.014, 0.026], [0.118, -0.132, 0.462], null, 'dd_coin_a');
  oct(Gold, [0.018, 0.013, 0.022], [0.136, -0.125, 0.428], null, 'dd_coin_b');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheet
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 20;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 480;
  scene.render.resolution_y = 480;
  scene.render.resolution_percentage = 100;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGB';
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0, null, null, false);
  ground.data.materials.append(gm);
  miniMats = [];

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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.52], 185, [1.0, 0.87, 0.72], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.8], [0, 0, 0.52], 58, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.4], [0, 0, 0.56], 155, [0.72, 0.84, 1.0], 1.6);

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

const SPECS = {
  crag: { zmin: 0.0, zmax: [0.92, 1.08] },
  dune_duelist: { zmin: 0.0, zmax: [0.92, 1.08] },
};

async function finalizeMini(key, name, doExport) {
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
  const errs = [];
  if (tris > 2800) errs.push(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) errs.push(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2] - spec.zmin) > 0.004) errs.push(`${name}: not grounded at Z=0 (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < spec.zmax[0] || mx[2] > spec.zmax[1]) errs.push(`${name}: height ${mx[2].toFixed(4)} outside ${spec.zmax[0]}-${spec.zmax[1]}`);
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) errs.push(`${name}: footprint ${fp.toFixed(4)} > 0.42 (min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))})`);
  if (!doExport) {
    cleanupMini();
    return { tris, materials: matList.length, bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) }, errs };
  }
  if (errs.length) throw new Error(errs.join(' | '));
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

async function renderSheet(key, zmin, zmax) {
  const s = Math.max(1.0, (zmax + (1 - zmin) * 0.4) / 1.02);
  const tz = 0.5 * (zmax + zmin) + 0.02;
  const views = [
    { label: 'Hero 3/4', location: [1.3 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.12 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} [iter] - 4-Angle Cycles QA`,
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
  { key: 'crag', name: 'mini_crag', fn: buildCrag },
  { key: 'dune_duelist', name: 'mini_dune_duelist', fn: buildDuneDuelist },
];

await buildStage();

// Pass 1: validate budgets/bounds for every miniature before exporting.
const pre = [];
const specErrors = [];
for (const b of BUILDERS) {
  parts = [];
  miniMats = [];
  b.fn();
  const bd = {};
  let grand = 0;
  for (const p of parts) {
    p.data.calc_loop_triangles();
    const n = p.data.loop_triangles.length;
    grand += n;
    const g = p.name.replace(/[0-9]+$/, '').replace(/_$/, '');
    bd[g] = (bd[g] || 0) + n;
  }
  const r = await finalizeMini(b.key, b.name, false);
  pre.push({ key: b.key, tris: r.tris, mats: r.materials, bounds: r.bounds, errs: r.errs, breakdown: bd });
  for (const e of r.errs) specErrors.push(e);
}
if (specErrors.length) {
  const slim = pre.map((p) => ({ key: p.key, tris: p.tris, bounds: p.bounds, breakdown: p.breakdown }));
  throw new Error(`VALIDATION FAILED :: ${specErrors.join(' | ')} :: stats :: ${JSON.stringify(slim)}`);
}

// Pass 2: build, export GLB, render 4-angle QA contact sheet.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  miniMats = [];
  b.fn();
  const stats = await finalizeMini(b.key, b.name, true);
  const sheet = await renderSheet(b.key, stats.bounds.min[2], stats.bounds.max[2]);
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
  cleanupMini();
}

return { minis: results };
