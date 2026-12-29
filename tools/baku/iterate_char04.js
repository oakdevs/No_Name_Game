// Baku Psychoscript: Wave-2 detail/uniqueness iteration for char04
//   assets/models/units/mini_wren.glb   (Wren, Grand Armory battle-mage)
//   assets/models/units/mini_cedric.glb (Cedric, Grand Armory vanguard)
//
// Run (under the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char04"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_char04.js
//   '
//
// Outputs (overwrite only owned GLBs; 1 joined mesh, <= 2800 tris, <= 7 mats,
//          faces -Y, grounded Z=0, footprint within +-0.42, height 0.92..1.08):
//   assets/models/units/mini_wren.glb
//   assets/models/units/mini_cedric.glb
//   /tmp/baku_qa/iterate_wren.png
//   /tmp/baku_qa/iterate_cedric.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;
const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim'];
let buildMats = [];
let parts = [];
let triLog = {};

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

function meshTris(me) {
  let t = 0;
  for (let i = 0; i < me.polygons.length; i++) t += me.polygons[i].loop_total - 2;
  return t;
}

function register(ob, mat, name, smooth) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  triLog[ob.name] = (triLog[ob.name] || 0) + meshTris(ob.data);
  parts.push(ob);
  return ob;
}

function triBreakdown(limit) {
  const arr = [];
  const keys = Object.keys(triLog);
  for (let i = 0; i < keys.length; i++) arr.push([keys[i], triLog[keys[i]]]);
  arr.sort((a, b) => b[1] - a[1]);
  const out = [];
  const n = Math.min(limit || 16, arr.length);
  for (let i = 0; i < n; i++) out.push(`${arr[i][0]}:${arr[i][1]}`);
  return out.join(', ');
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

// 8-triangle faceted octahedron gem / stud / diamond / sparkle.
function gemAt(mat, radii, loc, rot, name) {
  const v = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
  const f = [
    [0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4],
    [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5],
  ];
  const me = D.meshes.new(name);
  me.from_pydata(v, [], f);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  ob.data.transform(TRS(loc, rot, radii));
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

// Flat multi-point star in local XZ plane (rays start along +Z).
function flatStar(mat, points, rOut, rIn, thickness, M, name, phase) {
  const pts = [];
  for (let i = 0; i < points * 2; i++) {
    const a = Math.PI / 2 + (phase || 0) + (Math.PI * i) / points;
    const r = (i % 2 === 0) ? rOut : rIn;
    pts.push([Math.cos(a) * r, Math.sin(a) * r]);
  }
  return extrudePoly(mat, pts, thickness, M, 0, name, false);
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

// ===========================================================================
// 1. wren — Grand Armory scholarly battle-mage
//    Layered blue/cream/gold robes (cream mantle + puff sleeves, fitted sky
//    under-sleeves with flared cuffs, embroidered cream tabard apron, sky hip
//    sash, layered blue cape w/ sky lining + gold hem), wide-brimmed tilted
//    scholar hat (gold brim trim, cream band, gem brooch, long cream quill),
//    honey ponytail under the brim, crescent crystal staff with orbit halo,
//    prongs and floating rune orbit, ornate floating open tome (gold corners,
//    text lines, rune gems, bookmark, glyph tiles), hip satchel + scroll.
// ===========================================================================

function buildWren() {
  const Blue = makeMat('WrenBlue', '#294f9f', 0.68, 0.0);
  const Sky = makeMat('WrenSky', '#6aa6e0', 0.62, 0.0);
  const Cream = makeMat('WrenCream', '#efe0c3', 0.76, 0.0);
  const Gold = makeMat('WrenGold', '#dfa93f', 0.28, 0.82);
  const Skin = makeMat('WrenSkin', '#f0c19c', 0.60, 0.0);
  const Hair = makeMat('WrenHair', '#c98d44', 0.62, 0.0);
  const Gem = makeMat('WrenGem', '#59c8ff', 0.20, 0.0, '#3fb4ff', 2.2);

  // --- Boots, stockings ---
  for (const sx of [-1, 1]) {
    shapeAt(Blue, [0.115, 0.195, 0.085], [sx * 0.095, -0.035, 0.0425], [0, 0, sx * 0.06], null, 0.022, 'wr_boot');
    boxAt(Gold, [0.108, 0.065, 0.055], [sx * 0.097, -0.115, 0.038], [0, 0, sx * 0.06], 0, 'wr_toecap');
    limb(Cream, [sx * 0.095, 0.0, 0.085], [sx * 0.097, 0.0, 0.225], 0.056, 0.070, 6, 'wr_stocking', { smooth: true });
    limb(Gold, [sx * 0.096, 0.0, 0.200], [sx * 0.096, 0.0, 0.224], 0.074, 0.076, 6, 'wr_garter');
  }

  // --- Blue over-skirt + gold hem + sky stripe ---
  ringLoft(Blue, [
    { z: 0.155, rx: 0.235, ry: 0.170 },
    { z: 0.245, rx: 0.218, ry: 0.160 },
    { z: 0.380, rx: 0.190, ry: 0.143 },
    { z: 0.510, rx: 0.162, ry: 0.124 },
    { z: 0.600, rx: 0.143, ry: 0.112 },
  ], 10, false, 'wr_skirt');
  ringLoft(Gold, [
    { z: 0.140, rx: 0.240, ry: 0.175 },
    { z: 0.174, rx: 0.236, ry: 0.172 },
  ], 10, false, 'wr_hem');
  ringLoft(Sky, [
    { z: 0.188, rx: 0.233, ry: 0.170 },
    { z: 0.208, rx: 0.229, ry: 0.166 },
  ], 10, false, 'wr_hemstripe');

  // --- Cream embroidered tabard apron ---
  const AM = TRS([0, -0.150, 0.380], [-0.115, 0, 0], null);
  const am = (mat, size, loc, rot, bevel, name) => boxWithM(mat, size, AM.matmul(TRS(loc, rot || null, null)), bevel, name);
  boxWithM(Cream, [0.155, 0.030, 0.430], AM, 0.008, 'wr_apron');
  for (const sx of [-1, 1]) am(Gold, [0.020, 0.034, 0.430], [sx * 0.070, -0.004, 0], null, 0, 'wr_apronedge');
  am(Gold, [0.150, 0.030, 0.034], [0, -0.018, 0.198], null, 0, 'wr_aprontopband');
  am(Gold, [0.150, 0.030, 0.040], [0, -0.018, -0.195], null, 0, 'wr_apronhem');
  am(Blue, [0.058, 0.022, 0.058], [0, -0.024, 0.100], [0, Math.PI / 4, 0], 0, 'wr_apronemblem');
  am(Gold, [0.028, 0.020, 0.028], [0, -0.034, 0.100], [0, Math.PI / 4, 0], 0, 'wr_apronemblem_c');
  am(Sky, [0.078, 0.014, 0.018], [0, -0.022, 0.028], null, 0, 'wr_apronglyph1');
  am(Sky, [0.052, 0.014, 0.018], [0, -0.022, -0.010], null, 0, 'wr_apronglyph2');
  for (const sx of [-1, 1]) am(Sky, [0.024, 0.014, 0.024], [sx * 0.048, -0.022, -0.058], [0, Math.PI / 4, 0], 0, 'wr_apronglyphdot');

  // --- Sky hip sash (left, +X) + cream under-sash ---
  const SR = [-0.08, -0.16, 0];
  boxAt(Cream, [0.056, 0.026, 0.200], [0.196, 0.012, 0.462], [-0.06, -0.16, 0], 0, 'wr_sash_under');
  boxAt(Gold, [0.062, 0.030, 0.036], [0.210, -0.004, 0.374], [-0.06, -0.16, 0], 0, 'wr_sash_under_tip');
  boxAt(Sky, [0.076, 0.030, 0.260], [0.192, -0.030, 0.445], SR, 0, 'wr_sash');
  boxAt(Gold, [0.084, 0.034, 0.044], [0.207, -0.050, 0.325], SR, 0, 'wr_sash_tip');
  gemAt(Gold, [0.022, 0.020, 0.030], [0.194, -0.062, 0.405], null, 'wr_sash_stud');

  // --- Blue bodice, cream corset stole, gold belt + gem buckle ---
  ringLoft(Blue, [
    { z: 0.595, rx: 0.142, ry: 0.110 },
    { z: 0.660, rx: 0.158, ry: 0.118 },
    { z: 0.750, rx: 0.175, ry: 0.125 },
    { z: 0.845, rx: 0.162, ry: 0.118 },
    { z: 0.895, rx: 0.095, ry: 0.085 },
  ], 10, false, 'wr_bodice');
  boxAt(Cream, [0.092, 0.028, 0.240], [0, -0.130, 0.718], [0.02, 0, 0], 0, 'wr_stole');
  for (const sx of [-1, 1]) boxAt(Gold, [0.012, 0.032, 0.238], [sx * 0.046, -0.131, 0.718], [0.02, 0, 0], 0, 'wr_stoleedge');
  for (const bz of [0.638, 0.705, 0.772]) gemAt(Gold, [0.020, 0.018, 0.022], [0, -0.147, bz], null, 'wr_stolebutton');
  ringLoft(Gold, [
    { z: 0.588, rx: 0.152, ry: 0.118 },
    { z: 0.620, rx: 0.155, ry: 0.121 },
  ], 10, false, 'wr_belt');
  gemAt(Gold, [0.048, 0.022, 0.048], [0, -0.130, 0.604], null, 'wr_buckle');
  gemAt(Blue, [0.028, 0.018, 0.028], [0, -0.148, 0.604], null, 'wr_bucklegem');

  // --- Cream shoulder mantle w/ gold trim + gem brooch ---
  ringLoft(Cream, [
    { z: 0.800, rx: 0.215, ry: 0.155 },
    { z: 0.835, rx: 0.205, ry: 0.148 },
    { z: 0.880, rx: 0.150, ry: 0.120 },
    { z: 0.905, rx: 0.090, ry: 0.082 },
  ], 10, false, 'wr_mantle');
  ringLoft(Gold, [
    { z: 0.790, rx: 0.220, ry: 0.159 },
    { z: 0.816, rx: 0.214, ry: 0.155 },
  ], 10, false, 'wr_mantletrim');
  gemAt(Gold, [0.050, 0.026, 0.050], [0, -0.165, 0.812], null, 'wr_brooch');
  gemAt(Gem, [0.028, 0.018, 0.032], [0, -0.181, 0.812], null, 'wr_broochgem');

  // --- Layered flowing cape: blue outer, sky lining panel, gold hem ---
  ribbon(Blue, [
    [0.085, 0.100, 0.855],
    [0.125, 0.170, 0.760],
    [0.165, 0.225, 0.610],
    [0.200, 0.265, 0.455],
    [0.225, 0.285, 0.305],
    [0.235, 0.290, 0.185],
  ], [0.085, 0.120, 0.145, 0.155, 0.145, 0.120], 0.013, [1, 0, 0], 'wr_cape');
  ribbon(Sky, [
    [0.040, 0.086, 0.850],
    [0.068, 0.156, 0.735],
    [0.100, 0.210, 0.580],
    [0.130, 0.248, 0.425],
    [0.150, 0.266, 0.300],
  ], [0.060, 0.088, 0.102, 0.098, 0.072], 0.011, [1, 0, 0], 'wr_capelining');
  ribbon(Gold, [
    [0.227, 0.283, 0.300],
    [0.237, 0.288, 0.178],
  ], [0.150, 0.125], 0.016, [1, 0, 0], 'wr_capehem');

  // --- Right arm (-X) gripping crescent crystal staff ---
  const stx = -0.245, sty = -0.195;
  const handR = [-0.245, -0.182, 0.772];
  const srEl = [-0.272, -0.040, 0.742];
  icoAt(Cream, [0.080, 0.076, 0.076], [-0.212, -0.004, 0.812], [0, 0.35, 0], 1, 'wr_puff_r', true);
  limb(Gold, [-0.252, -0.028, 0.766], [-0.282, -0.046, 0.732], 0.050, 0.044, 6, 'wr_sleeveband_r');
  limb(Sky, srEl, lerp3(srEl, handR, 0.80), 0.046, 0.048, 6, 'wr_forearm_r', { smooth: true });
  limb(Cream, lerp3(srEl, handR, 0.58), lerp3(srEl, handR, 0.86), 0.050, 0.076, 6, 'wr_cuff_r');
  limb(Gold, lerp3(srEl, handR, 0.83), lerp3(srEl, handR, 0.90), 0.079, 0.072, 6, 'wr_cuffrim_r');
  icoAt(Skin, [0.044, 0.046, 0.046], handR, null, 1, 'wr_hand_r', true);

  // --- Crescent crystal staff with orbit halo + prongs ---
  limb(Gold, [stx, sty, 0.0], [stx, sty, 0.075], 0.032, 0.024, 6, 'wr_staff_ferrule');
  limb(Blue, [stx, sty, 0.060], [stx, sty, 0.905], 0.022, 0.019, 6, 'wr_staff_shaft');
  for (const bz of [0.275, 0.50, 0.90]) limb(Gold, [stx, sty, bz - 0.016], [stx, sty, bz + 0.016], 0.027, 0.027, 6, 'wr_staff_band');
  limb(Gold, [stx, sty, 0.935], [stx, sty, 0.962], 0.026, 0.046, 6, 'wr_staff_collar');
  gemAt(Gem, [0.022, 0.018, 0.026], [stx, sty - 0.036, 0.944], null, 'wr_staff_neckgem');
  const hornR = [
    [stx, sty - 0.004, 0.948],
    [stx + 0.042, sty - 0.006, 0.965],
    [stx + 0.078, sty - 0.006, 0.998],
    [stx + 0.082, sty - 0.004, 1.036],
    [stx + 0.056, sty - 0.002, 1.066],
  ];
  const hornRad = [0.025, 0.023, 0.019, 0.014, 0.005];
  tubePolyline(Gold, hornR, hornRad, 5, [0, 1, 0], 'wr_horn_r', true);
  tubePolyline(Gold, hornR.map((p) => [2 * stx - p[0], p[1], p[2]]), hornRad, 5, [0, 1, 0], 'wr_horn_l', true);
  for (const sx of [-1, 1]) {
    limb(Gold, [stx + sx * 0.024, sty - 0.004, 0.960], [stx + sx * 0.042, sty - 0.004, 1.026], 0.015, 0.005, 4, 'wr_prong');
  }
  const HMh = TRS([stx, sty - 0.004, 1.004], [0.72, 0.28, 0.12], null);
  const haloPts = [];
  for (let i = 0; i < 8; i++) {
    const a = -2.55 + (i * 5.1) / 7;
    haloPts.push(tf(HMh, [Math.cos(a) * 0.086, Math.sin(a) * 0.066, 0]));
  }
  tubePolyline(Gold, haloPts, 0.011, 4, [0, 0, 1], 'wr_halo', true);
  icoAt(Gem, [0.046, 0.040, 0.064], [stx, sty - 0.004, 1.006], null, 1, 'wr_crystal');
  gemAt(Gem, [0.016, 0.014, 0.022], [stx + 0.088, sty - 0.030, 1.052], null, 'wr_staff_spark_a');
  gemAt(Gem, [0.013, 0.012, 0.018], [stx - 0.062, sty - 0.058, 1.040], null, 'wr_staff_spark_b');
  gemAt(Gem, [0.012, 0.012, 0.016], [stx + 0.032, sty - 0.078, 0.982], null, 'wr_staff_spark_c');

  // --- Left arm (+X) supporting floating ornate tome ---
  const handL = [0.195, -0.250, 0.722];
  const slEl = [0.270, -0.050, 0.728];
  icoAt(Cream, [0.080, 0.076, 0.076], [0.212, -0.004, 0.812], [0, -0.35, 0], 1, 'wr_puff_l', true);
  limb(Gold, [0.252, -0.036, 0.748], [0.280, -0.056, 0.716], 0.050, 0.044, 6, 'wr_sleeveband_l');
  limb(Sky, slEl, lerp3(slEl, handL, 0.80), 0.046, 0.048, 6, 'wr_forearm_l', { smooth: true });
  limb(Cream, lerp3(slEl, handL, 0.58), lerp3(slEl, handL, 0.86), 0.050, 0.076, 6, 'wr_cuff_l');
  limb(Gold, lerp3(slEl, handL, 0.83), lerp3(slEl, handL, 0.90), 0.079, 0.072, 6, 'wr_cuffrim_l');
  icoAt(Skin, [0.050, 0.056, 0.034], handL, [0.25, 0, 0.1], 1, 'wr_hand_l', true);

  // --- Floating open tome ---
  const BM = TRS([0.192, -0.262, 0.786], [1.0, 0.0, 0.10], null);
  const bm = (mat, size, loc, rot, bevel, name) => boxWithM(mat, size, BM.matmul(TRS(loc, rot || null, null)), bevel, name);
  bm(Blue, [0.125, 0.166, 0.022], [-0.062, 0, 0.000], [0, 0.22, 0], 0, 'wr_cover_l');
  bm(Blue, [0.125, 0.166, 0.022], [0.062, 0, 0.000], [0, -0.22, 0], 0, 'wr_cover_r');
  bm(Cream, [0.110, 0.150, 0.034], [-0.060, 0, 0.022], [0, 0.22, 0], 0, 'wr_pages_l');
  bm(Cream, [0.110, 0.150, 0.034], [0.060, 0, 0.022], [0, -0.22, 0], 0, 'wr_pages_r');
  bm(Gold, [0.028, 0.178, 0.044], [0, 0, 0.006], null, 0, 'wr_spine');
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      bm(Gold, [0.036, 0.034, 0.030], [sx * 0.116, sy * 0.078, 0.006], [0, sx * 0.22, 0], 0, 'wr_bookcorner');
    }
  }
  for (const sx of [-1, 1]) {
    const ry = -sx * 0.22;
    bm(Sky, [0.072, 0.013, 0.010], [sx * 0.060, 0.042, 0.044], [0, ry, 0], 0, 'wr_pageline');
    bm(Sky, [0.058, 0.013, 0.010], [sx * 0.060, 0.012, 0.044], [0, ry, 0], 0, 'wr_pageline');
    gemAt(Gem, [0.018, 0.022, 0.010], tf(BM, [sx * 0.060, -0.030, 0.046]), [1.0, 0, 0.10], 'wr_pagerune');
  }
  bm(Gold, [0.026, 0.085, 0.010], [0.032, -0.118, 0.022], [0.22, 0, 0.08], 0, 'wr_bookmark');
  boxAt(Gem, [0.034, 0.010, 0.040], [0.262, -0.268, 0.882], [0.15, 0.25, -0.2], 0, 'wr_glyph_tile1');
  boxAt(Gem, [0.026, 0.010, 0.030], [0.310, -0.235, 0.818], [0.10, -0.3, 0.25], 0, 'wr_glyph_tile2');
  gemAt(Gem, [0.016, 0.016, 0.020], [0.318, -0.245, 0.928], null, 'wr_tome_spark_a');
  gemAt(Gem, [0.014, 0.014, 0.018], [0.055, -0.240, 0.680], null, 'wr_tome_spark_b');
  gemAt(Gem, [0.012, 0.012, 0.016], [0.246, -0.292, 0.952], null, 'wr_tome_spark_c');

  // --- Head, face ---
  limb(Skin, [0, 0, 0.875], [0, -0.008, 0.920], 0.046, 0.042, 6, 'wr_neck', { smooth: true });
  icoAt(Skin, [0.102, 0.096, 0.106], [0, -0.016, 0.940], null, 2, 'wr_face', true);
  icoAt(Skin, [0.015, 0.020, 0.018], [0, -0.116, 0.931], null, 1, 'wr_nose');
  for (const sx of [-1, 1]) {
    icoAt(Cream, [0.028, 0.012, 0.026], [sx * 0.040, -0.100, 0.946], [0, 0, sx * -0.12], 1, 'wr_eye_white');
    gemAt(Blue, [0.015, 0.008, 0.019], [sx * 0.040, -0.112, 0.945], null, 'wr_eye_iris');
    boxAt(Blue, [0.054, 0.010, 0.008], [sx * 0.042, -0.114, 0.967], [0, -sx * 0.16, 0], 0, 'wr_lash');
    boxAt(Hair, [0.046, 0.012, 0.012], [sx * 0.043, -0.112, 0.979], [0, -sx * 0.16, 0], 0, 'wr_brow');
  }
  boxAt(Hair, [0.034, 0.014, 0.009], [0, -0.112, 0.900], [0, 0.06, 0], 0, 'wr_mouth');

  // --- Honey hair, bangs, side locks, low ponytail under hat brim ---
  icoAt(Hair, [0.112, 0.104, 0.064], [0, 0.030, 0.940], null, 1, 'wr_haircap', true);
  icoAt(Hair, [0.070, 0.060, 0.050], [0.012, 0.096, 0.930], null, 1, 'wr_hairnape', true);
  limb(Hair, [-0.055, -0.072, 0.986], [-0.080, -0.108, 0.972], 0.028, 0.008, 5, 'wr_bang_a');
  limb(Hair, [-0.022, -0.082, 0.986], [-0.032, -0.114, 0.982], 0.026, 0.007, 5, 'wr_bang_b');
  limb(Hair, [0.016, -0.084, 0.986], [0.036, -0.114, 0.980], 0.028, 0.008, 5, 'wr_bang_c');
  limb(Hair, [0.058, -0.072, 0.986], [0.088, -0.104, 0.975], 0.028, 0.008, 5, 'wr_bang_d');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.098, -0.012, 0.968], [sx * 0.102, -0.038, 0.876], 0.032, 0.012, 5, 'wr_sidelock', { smooth: true });
  }
  limb(Gold, [0.026, 0.120, 0.930], [0.044, 0.164, 0.922], 0.052, 0.049, 6, 'wr_hairtie');
  limb(Hair, [0.010, 0.095, 0.938], [0.052, 0.168, 0.916], 0.046, 0.052, 7, 'wr_pony1', { smooth: true });
  limb(Hair, [0.052, 0.168, 0.916], [0.105, 0.245, 0.945], 0.050, 0.040, 7, 'wr_pony2', { smooth: true });
  limb(Hair, [0.105, 0.245, 0.945], [0.140, 0.296, 0.880], 0.036, 0.008, 6, 'wr_pony3', { smooth: true });

  // --- Wide-brimmed tilted scholar hat ---
  const HM = TRS([0.0, 0.022, 1.004], [-0.20, 0.0, 0.07], null);
  ringLoftWithM(Blue, [
    { z: 0.000, rx: 0.168, ry: 0.155 },
    { z: 0.010, rx: 0.166, ry: 0.153 },
    { z: 0.020, rx: 0.102, ry: 0.097 },
  ], 8, false, 'wr_hatbrim', HM, true);
  ringLoftWithM(Gold, [
    { z: -0.004, rx: 0.171, ry: 0.158 },
    { z: 0.016, rx: 0.169, ry: 0.156 },
  ], 8, false, 'wr_brimtrim', HM, true);
  ringLoftWithM(Blue, [
    { z: 0.014, rx: 0.104, ry: 0.099 },
    { z: 0.036, rx: 0.086, ry: 0.082 },
    { z: 0.052, rx: 0.050, ry: 0.048 },
  ], 8, false, 'wr_hatcrown', HM, true);
  ringLoftWithM(Cream, [
    { z: 0.020, rx: 0.108, ry: 0.103 },
    { z: 0.038, rx: 0.095, ry: 0.091 },
  ], 8, false, 'wr_hatband', HM, true);
  gemAt(Gold, [0.036, 0.019, 0.024], tf(HM, [0, -0.104, 0.026]), [-0.20, 0, 0.07], 'wr_hatbrooch');
  gemAt(Gem, [0.022, 0.016, 0.020], tf(HM, [0, -0.118, 0.026]), [-0.20, 0, 0.07], 'wr_hatbroochgem');
  tubePolyline(Gold, [[0.048, 0.028, 1.012], [0.085, 0.048, 1.028], [0.118, 0.070, 1.036]], [0.017, 0.014, 0.010], 4, [0, 0, 1], 'wr_quillbase');
  ribbon(Cream, [
    [0.050, 0.030, 1.018],
    [0.105, 0.060, 1.036],
    [0.160, 0.105, 1.034],
    [0.200, 0.160, 1.012],
    [0.215, 0.205, 0.972],
  ], [0.012, 0.028, 0.036, 0.028, 0.008], 0.008, [0, 0, 1], 'wr_feather');
  gemAt(Sky, [0.018, 0.014, 0.024], [0.191, 0.131, 1.024], null, 'wr_feathereye');

  // --- Right-hip satchel + scroll ---
  const SM = TRS([-0.196, -0.050, 0.492], [0, 0, -0.12], null);
  boxWithM(Hair, [0.100, 0.062, 0.105], SM, 0, 'wr_satchel');
  boxWithM(Gold, [0.104, 0.070, 0.016], SM.matmul(TRS([0, 0, 0.036], null, null)), 0, 'wr_satchel_trim');
  boxWithM(Hair, [0.092, 0.066, 0.040], SM.matmul(TRS([0, 0, 0.046], null, null)), 0, 'wr_satchel_flap');
  gemAt(Gold, [0.022, 0.018, 0.026], tf(SM, [0.004, -0.040, 0.026]), [0, 0, -0.12], 'wr_satchel_clasp');
  limb(Cream, [-0.176, -0.034, 0.548], [-0.166, -0.018, 0.626], 0.022, 0.022, 6, 'wr_scroll');
  limb(Gold, [-0.166, -0.018, 0.620], [-0.164, -0.014, 0.640], 0.025, 0.025, 6, 'wr_scroll_cap');
}

// ===========================================================================
// 2. cedric — Grand Armory vanguard champion
//    Ornate gold/steel plate: gold cuirass with tapered steel plastron, gold
//    chevron inlay + sun medallion, steel pauldron lames under big gold
//    pauldrons with swept crest fins and gem roundels, layered gold fauld over
//    steel lower tier, gold-framed navy tassets, two-tone olive/navy cape with
//    navy lining + gold hem, navy heraldic tabard (gold 8-point sun star,
//    gold borders/chevron, studs), gold-hilted broadsword (curved quillons,
//    gold diamond inlay + rune diamond, navy pommel gem), detailed sun shield
//    (steel rim, gold ring, navy field, 8-point gold sun star, gold boss +
//    navy gem, rivets), tan-skinned bearded champion face w/ dark topknot,
//    gold circlet, gold topknot ring.
// ===========================================================================

function buildCedric() {
  const Gold = makeMat('CedGold', '#d2a03d', 0.30, 0.80);
  const Steel = makeMat('CedSteel', '#b4c0cf', 0.28, 0.85);
  const Navy = makeMat('CedNavy', '#203565', 0.70, 0.0);
  const Olive = makeMat('CedOlive', '#5a6a3a', 0.78, 0.0);
  const Skin = makeMat('CedSkin', '#c98d62', 0.62, 0.0);
  const Hair = makeMat('CedHair', '#20264a', 0.55, 0.0);
  const Leather = makeMat('CedLeather', '#5d3b24', 0.82, 0.0);

  // --- Legs: steel sabatons + gold toecaps/heel wings, steel greaves + gold
  //     shin ridge & fan knee cops, steel cuisses + gold thigh bands ---
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.135, 0.225, 0.095], [sx * 0.105, -0.045, 0.0475], [0, 0, sx * 0.06], null, 0.026, 'cd_boot');
    shapeAt(Gold, [0.126, 0.085, 0.074], [sx * 0.109, -0.130, 0.044], [0, 0, sx * 0.06], null, 0, 'cd_toecap');
    shapeAt(Steel, [0.135, 0.150, 0.225], [sx * 0.105, -0.005, 0.225], null, dTaperBot(0.82, 0.82), 0.024, 'cd_greave');
    boxAt(Gold, [0.026, 0.024, 0.185], [sx * 0.105, -0.086, 0.220], null, 0, 'cd_shinridge');
    icoAt(Gold, [0.072, 0.066, 0.062], [sx * 0.105, -0.070, 0.355], null, 1, 'cd_knee');
    gemAt(Gold, [0.030, 0.022, 0.045], [sx * 0.105, -0.132, 0.362], null, 'cd_kneestud');
    limb(Steel, [sx * 0.105, 0.0, 0.500], [sx * 0.105, 0.0, 0.365], 0.090, 0.078, 6, 'cd_cuisse', { smooth: true });
  }

  // --- Navy skirt, layered fauld (gold upper, steel lower) ---
  ringLoft(Navy, [
    { z: 0.390, rx: 0.182, ry: 0.130 },
    { z: 0.490, rx: 0.170, ry: 0.122 },
    { z: 0.580, rx: 0.155, ry: 0.112 },
  ], 8, false, 'cd_skirt');
  ringLoft(Steel, [
    { z: 0.478, rx: 0.214, ry: 0.152 },
    { z: 0.540, rx: 0.202, ry: 0.146 },
  ], 10, false, 'cd_fauldlow');
  ringLoft(Gold, [
    { z: 0.545, rx: 0.205, ry: 0.148 },
    { z: 0.585, rx: 0.196, ry: 0.143 },
    { z: 0.615, rx: 0.176, ry: 0.130 },
  ], 10, false, 'cd_fauld');

  // --- Gold-framed navy tassets flanking the tabard ---
  for (const sx of [-1, 1]) {
    const MT = TRS([sx * 0.152, -0.108, 0.438], [-0.16, -sx * 0.22, 0], null);
    shapeAt(Gold, [0.105, 0.042, 0.165], [sx * 0.152, -0.108, 0.438], [-0.16, -sx * 0.22, 0], dTaperBot(0.86, 1), 0, 'cd_tasset');
    boxWithM(Navy, [0.068, 0.020, 0.098], MT.matmul(TRS([0, -0.024, -0.006], null, null)), 0, 'cd_tasset_inlay');
    gemAt(Gold, [0.026, 0.018, 0.032], tf(MT, [0, -0.040, 0.030]), [-0.16, -sx * 0.22, 0], 'cd_tasset_stud');
  }

  // --- Navy heraldic tabard (gold borders, 8-point sun star, studs) ---
  const TMT = TRS([-0.02, -0.156, 0.428], [-0.10, 0, 0.02], null);
  extrudePoly(Navy, [[-0.085, -0.112], [0.0, -0.178], [0.085, -0.112], [0.085, 0.162], [-0.085, 0.162]], 0.030, TMT, 0, 'cd_tabard');
  for (const sx of [-1, 1]) {
    boxWithM(Gold, [0.022, 0.036, 0.262], TMT.matmul(TRS([sx * 0.080, -0.006, 0.026], null, null)), 0, 'cd_tabedge');
    boxWithM(Gold, [0.022, 0.036, 0.112], TMT.matmul(TRS([sx * 0.043, -0.006, -0.145], [0, sx * 0.91, 0], null)), 0, 'cd_tabv');
  }
  boxWithM(Gold, [0.172, 0.036, 0.030], TMT.matmul(TRS([0, -0.006, 0.166], null, null)), 0, 'cd_tabtop');
  const TMS = TMT.matmul(TRS([0, -0.022, 0.030], null, null));
  flatStar(Gold, 8, 0.056, 0.026, 0.018, TMS, 'cd_heraldry');
  gemAt(Navy, [0.020, 0.016, 0.020], tf(TMT, [0, -0.044, 0.030]), [-0.10, 0, 0.02], 'cd_heraldrygem');
  for (const sx of [-1, 1]) gemAt(Gold, [0.014, 0.014, 0.020], tf(TMT, [sx * 0.050, -0.030, -0.050]), null, 'cd_tabstud');
  const TMB = TRS([0, 0.150, 0.425], [0.09, 0, 0], null);
  boxWithM(Navy, [0.165, 0.030, 0.270], TMB, 0, 'cd_tabard_b');
  boxWithM(Gold, [0.172, 0.034, 0.038], TMB.matmul(TRS([0, 0.003, -0.122], null, null)), 0, 'cd_tabtrim_b');

  // --- Leather belt, gold sun buckle + navy gem, hip pouch ---
  ringLoft(Leather, [
    { z: 0.606, rx: 0.176, ry: 0.129 },
    { z: 0.646, rx: 0.180, ry: 0.132 },
  ], 10, false, 'cd_belt');
  boxAt(Gold, [0.095, 0.036, 0.072], [-0.02, -0.137, 0.627], null, 0, 'cd_buckle');
  gemAt(Navy, [0.028, 0.020, 0.032], [-0.02, -0.160, 0.627], null, 'cd_bucklegem');
  shapeAt(Leather, [0.075, 0.060, 0.085], [-0.178, 0.042, 0.560], [0, 0, 0.10], null, 0, 'cd_pouch');
  gemAt(Gold, [0.018, 0.016, 0.020], [-0.204, 0.018, 0.582], [0, 0, 0.10], 'cd_pouchstud');

  // --- Gold cuirass + tapered steel plastron, gold chevron, sun medallion ---
  ringLoft(Gold, [
    { z: 0.640, rx: 0.168, ry: 0.124 },
    { z: 0.700, rx: 0.198, ry: 0.142 },
    { z: 0.780, rx: 0.228, ry: 0.158 },
    { z: 0.845, rx: 0.212, ry: 0.150 },
    { z: 0.885, rx: 0.125, ry: 0.105 },
  ], 10, false, 'cd_cuirass');
  shapeAt(Steel, [0.165, 0.055, 0.185], [0, -0.148, 0.745], [0.10, 0, 0], dTaperBot(0.62, 1), 0.020, 'cd_plastron');
  beam(Steel, [0, -0.181, 0.692], [0, -0.180, 0.822], 0.030, 0.026, 0, 'cd_plastron_ridge');
  for (const sx of [-1, 1]) {
    boxWithM(Gold, [0.022, 0.026, 0.115], TRS([sx * 0.038, -0.181, 0.746], [0.10, sx * 0.70, 0]), 0, 'cd_chest_chevron');
  }
  gemAt(Gold, [0.050, 0.028, 0.050], [0, -0.190, 0.805], null, 'cd_medal');
  gemAt(Navy, [0.026, 0.016, 0.026], [0, -0.210, 0.805], null, 'cd_medalgem');

  // --- Navy scarf/cowl + gold trim + gold gorget ---
  ringLoft(Navy, [
    { z: 0.858, rx: 0.182, ry: 0.146 },
    { z: 0.895, rx: 0.155, ry: 0.125 },
    { z: 0.925, rx: 0.100, ry: 0.090 },
  ], 8, false, 'cd_scarf');
  ringLoft(Gold, [
    { z: 0.870, rx: 0.186, ry: 0.150 },
    { z: 0.890, rx: 0.163, ry: 0.132 },
  ], 8, false, 'cd_scarftrim');
  ringLoft(Gold, [
    { z: 0.912, rx: 0.108, ry: 0.097 },
    { z: 0.936, rx: 0.100, ry: 0.091 },
  ], 8, false, 'cd_gorget');
  for (const sx of [-1, 1]) {
    gemAt(Gold, [0.042, 0.026, 0.042], [sx * 0.128, -0.134, 0.842], null, 'cd_clasp');
    gemAt(Navy, [0.020, 0.016, 0.020], [sx * 0.128, -0.152, 0.842], null, 'cd_claspgem');
  }

  // --- Two-tone olive/navy cape with gold hem ---
  ribbon(Olive, [
    [0.000, 0.118, 0.870],
    [0.018, 0.178, 0.755],
    [0.050, 0.232, 0.600],
    [0.078, 0.266, 0.435],
    [0.098, 0.282, 0.285],
    [0.108, 0.286, 0.170],
  ], [0.160, 0.190, 0.212, 0.218, 0.205, 0.180], 0.014, [1, 0, 0], 'cd_cape');
  ribbon(Navy, [
    [0.186, 0.168, 0.752],
    [0.240, 0.222, 0.600],
    [0.274, 0.256, 0.435],
    [0.282, 0.272, 0.285],
    [0.266, 0.276, 0.150],
  ], [0.036, 0.038, 0.038, 0.036, 0.034], 0.016, [1, 0, 0], 'cd_capetrim');
  ribbon(Gold, [
    [0.101, 0.283, 0.236],
    [0.109, 0.287, 0.166],
  ], [0.196, 0.184], 0.016, [1, 0, 0], 'cd_capehem');

  // --- Layered gold pauldrons: gold main + swept crest + steel lame + gold
  //     lower lame + gold roundel w/ navy gem ---
  for (const sx of [-1, 1]) {
    shapeAt(Gold, [0.225, 0.260, 0.150], [sx * 0.262, 0, 0.858], [0, sx * 0.22, 0], dTaperBot(0.80, 0.84), 0.036, 'cd_pauldron');
    shapeAt(Gold, [0.052, 0.225, 0.064], [sx * 0.264, 0.012, 0.928], [0.10, sx * 0.30, 0], dTaperTop(0.55, 0.72), 0, 'cd_pcrest');
    shapeAt(Steel, [0.185, 0.240, 0.085], [sx * 0.286, 0, 0.778], [0, sx * 0.44, 0], dTaperBot(0.86, 0.88), 0.022, 'cd_lame');
    shapeAt(Gold, [0.150, 0.205, 0.046], [sx * 0.305, 0, 0.735], [0, sx * 0.52, 0], dTaperBot(0.9, 0.9), 0, 'cd_lame_low');
    gemAt(Gold, [0.042, 0.026, 0.042], [sx * 0.268, -0.138, 0.855], null, 'cd_pstud');
    gemAt(Navy, [0.020, 0.016, 0.020], [sx * 0.268, -0.154, 0.855], null, 'cd_pstudgem');
  }

  // --- Right arm (-X) + raised gold-hilted broadsword ---
  const srS = [-0.258, -0.005, 0.800], srE = [-0.312, -0.050, 0.705], handR = [-0.290, -0.220, 0.798];
  limb(Steel, srS, srE, 0.070, 0.062, 6, 'cd_uarm_r', { smooth: true });
  icoAt(Gold, [0.060, 0.060, 0.058], srE, null, 1, 'cd_elbow_r');
  limb(Steel, srE, [-0.291, -0.185, 0.795], 0.062, 0.055, 6, 'cd_vambrace_r', { smooth: true });
  limb(Gold, [-0.292, -0.170, 0.791], [-0.291, -0.196, 0.797], 0.064, 0.072, 6, 'cd_cuff_r');
  icoAt(Leather, [0.052, 0.056, 0.052], handR, null, 1, 'cd_hand_r', true);

  const G = [-0.298, -0.262, 0.872];
  const dirV = new Vector([-0.02, -0.10, 0.18]).normalized();
  const dv = [dirV.x, dirV.y, dirV.z];
  const P = [G[0] - dv[0] * 0.145, G[1] - dv[1] * 0.145, G[2] - dv[2] * 0.145];
  const BMs = frameMatrix(G, dv, [1, 0, 0]);
  const eyv = dirV.cross(new Vector([1, 0, 0])).normalized();
  const exv = eyv.cross(dirV).normalized();
  limb(Leather, P, G, 0.024, 0.022, 6, 'cd_grip');
  limb(Gold, [G[0] - dv[0] * 0.070, G[1] - dv[1] * 0.070, G[2] - dv[2] * 0.070], [G[0] - dv[0] * 0.042, G[1] - dv[1] * 0.042, G[2] - dv[2] * 0.042], 0.028, 0.028, 6, 'cd_gripwrap');
  icoAt(Gold, [0.042, 0.042, 0.046], [P[0] - dv[0] * 0.020, P[1] - dv[1] * 0.020, P[2] - dv[2] * 0.020], null, 1, 'cd_pommel');
  gemAt(Navy, [0.018, 0.018, 0.022], [P[0] - dv[0] * 0.064, P[1] - dv[1] * 0.064, P[2] - dv[2] * 0.064], null, 'cd_pommelgem');
  boxWithM(Gold, [0.090, 0.062, 0.052], BMs, 0, 'cd_guard');
  for (const sx of [-1, 1]) {
    const q = [
      [G[0] + exv.x * sx * 0.030, G[1] + exv.y * sx * 0.030, G[2] + exv.z * sx * 0.030],
      [G[0] + exv.x * sx * 0.072 + dv[0] * 0.012, G[1] + exv.y * sx * 0.072 + dv[1] * 0.012, G[2] + exv.z * sx * 0.072 + dv[2] * 0.012],
      [G[0] + exv.x * sx * 0.100 + dv[0] * 0.052, G[1] + exv.y * sx * 0.100 + dv[1] * 0.052, G[2] + exv.z * sx * 0.100 + dv[2] * 0.052],
    ];
    tubePolyline(Gold, q, [0.024, 0.022, 0.008], 4, [0, 1, 0], 'cd_quillon', true);
  }
  gemAt(Navy, [0.024, 0.020, 0.028], [G[0], G[1] - 0.036, G[2] + 0.004], null, 'cd_guardgem');
  diamondBlade(Steel, [
    { z: -0.012, hw: 0.034, ht: 0.013 },
    { z: 0.032, hw: 0.070, ht: 0.019 },
    { z: 0.108, hw: 0.060, ht: 0.016 },
    { z: 0.170, hw: 0.052, ht: 0.013 },
    { z: 0.214, hw: 0.005, ht: 0.004 },
  ], BMs, 'cd_blade');
  diamondBlade(Gold, [
    { z: 0.038, hw: 0.018, ht: 0.022 },
    { z: 0.072, hw: 0.040, ht: 0.022 },
    { z: 0.108, hw: 0.020, ht: 0.021 },
    { z: 0.134, hw: 0.006, ht: 0.020 },
  ], BMs, 'cd_blade_inlay');
  diamondBlade(Gold, [
    { z: 0.146, hw: 0.004, ht: 0.017 },
    { z: 0.164, hw: 0.024, ht: 0.017 },
    { z: 0.184, hw: 0.004, ht: 0.017 },
  ], BMs, 'cd_blade_rune');

  // --- Left arm (+X) + detailed sun shield ---
  const slS = [0.258, -0.005, 0.800], slE = [0.312, -0.058, 0.712], handL = [0.225, -0.200, 0.698];
  limb(Steel, slS, slE, 0.070, 0.062, 6, 'cd_uarm_l', { smooth: true });
  icoAt(Gold, [0.060, 0.060, 0.058], slE, null, 1, 'cd_elbow_l');
  limb(Steel, slE, [0.236, -0.170, 0.700], 0.062, 0.055, 6, 'cd_vambrace_l', { smooth: true });
  limb(Gold, [0.248, -0.140, 0.702], [0.238, -0.168, 0.700], 0.064, 0.072, 6, 'cd_cuff_l');
  icoAt(Leather, [0.052, 0.055, 0.052], handL, null, 1, 'cd_hand_l', true);

  const SM = TRS([0.226, -0.228, 0.700], [-0.05, 0, -0.055], null);
  const sm = (mat, pts, thick, y, name) => extrudePoly(mat, pts, thick, SM.matmul(TRS([0, y, 0], null, null)), 0, name, false);
  const ngon = (r, n, off) => {
    const out = [];
    for (let i = 0; i < n; i++) {
      const a = (2 * Math.PI * i) / n + (off || 0);
      out.push([Math.cos(a) * r, Math.sin(a) * r]);
    }
    return out;
  };
  sm(Steel, ngon(0.180, 12, Math.PI / 12), 0.052, 0.000, 'cd_sh_rim');
  sm(Gold, ngon(0.158, 12, Math.PI / 12), 0.030, -0.020, 'cd_sh_ring');
  sm(Navy, ngon(0.132, 12, Math.PI / 12), 0.028, -0.040, 'cd_sh_field');
  const SMS = SM.matmul(TRS([0, -0.058, 0], null, null));
  flatStar(Gold, 8, 0.112, 0.050, 0.018, SMS, 'cd_sh_sun');
  icoAt(Gold, [0.056, 0.034, 0.056], tf(SM, [0, -0.070, 0]), null, 1, 'cd_sh_boss');
  gemAt(Navy, [0.030, 0.022, 0.030], tf(SM, [0, -0.096, 0]), [-0.05, 0, -0.055], 'cd_sh_gem');
  for (let k = 0; k < 4; k++) {
    const a = Math.PI / 4 + (k * Math.PI) / 2;
    gemAt(Gold, [0.017, 0.016, 0.017], tf(SM, [Math.cos(a) * 0.168, -0.030, Math.sin(a) * 0.168]), null, 'cd_sh_rivet');
  }

  // --- Head: tan champion face, dark indigo hair, topknot, beard, circlet ---
  limb(Skin, [0, 0, 0.885], [0, -0.006, 0.925], 0.048, 0.046, 6, 'cd_neck', { smooth: true });
  icoAt(Skin, [0.103, 0.098, 0.108], [0, -0.014, 0.942], null, 2, 'cd_face', true);
  icoAt(Skin, [0.019, 0.022, 0.024], [0, -0.114, 0.936], null, 1, 'cd_nose');
  for (const sx of [-1, 1]) {
    icoAt(Hair, [0.021, 0.012, 0.015], [sx * 0.041, -0.100, 0.948], null, 1, 'cd_eye');
    gemAt(Gold, [0.009, 0.007, 0.010], [sx * 0.041, -0.111, 0.949], null, 'cd_iris');
    boxAt(Hair, [0.054, 0.014, 0.013], [sx * 0.043, -0.112, 0.976], [0, -sx * 0.30, 0], 0, 'cd_brow');
  }
  icoAt(Hair, [0.056, 0.046, 0.038], [0, -0.102, 0.878], null, 1, 'cd_beard_chin', true);
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.090, -0.026, 0.925], [sx * 0.058, -0.086, 0.886], 0.018, 0.022, 5, 'cd_beard_jaw', { smooth: true });
    boxAt(Hair, [0.036, 0.016, 0.013], [sx * 0.022, -0.114, 0.908], [0, -sx * 0.30, 0], 0, 'cd_mustache');
  }
  icoAt(Hair, [0.120, 0.120, 0.100], [0, 0.010, 0.962], null, 1, 'cd_haircap', true);
  icoAt(Hair, [0.116, 0.112, 0.062], [0, -0.002, 1.004], null, 1, 'cd_hairtop', true);
  limb(Hair, [-0.060, -0.072, 1.004], [-0.088, -0.104, 0.982], 0.034, 0.010, 5, 'cd_bang_l');
  limb(Hair, [-0.012, -0.084, 1.008], [0.012, -0.114, 0.986], 0.038, 0.010, 5, 'cd_bang_c');
  limb(Hair, [0.042, -0.080, 1.006], [0.072, -0.112, 0.986], 0.034, 0.010, 5, 'cd_bang_r');
  limb(Hair, [0.018, -0.082, 1.010], [0.046, -0.110, 0.998], 0.028, 0.008, 5, 'cd_bang_sweep');
  for (const sx of [-1, 1]) {
    limb(Hair, [sx * 0.096, -0.018, 0.960], [sx * 0.092, -0.046, 0.898], 0.030, 0.020, 5, 'cd_sideburn', { smooth: true });
  }
  // topknot + gold ring + falling tail
  limb(Gold, [0.0, 0.072, 1.020], [0.0, 0.076, 1.040], 0.046, 0.044, 6, 'cd_topknotband');
  icoAt(Hair, [0.044, 0.050, 0.034], [0.002, 0.080, 1.038], null, 1, 'cd_topknot', true);
  limb(Hair, [0.006, 0.100, 1.040], [0.030, 0.178, 1.018], 0.032, 0.024, 6, 'cd_topknot_t1', { smooth: true });
  limb(Hair, [0.030, 0.178, 1.018], [0.046, 0.222, 0.964], 0.024, 0.007, 5, 'cd_topknot_t2', { smooth: true });
  // gold champion circlet + peak gem
  ringLoft(Gold, [
    { z: 0.987, rx: 0.128, ry: 0.128, cy: 0.008 },
    { z: 1.003, rx: 0.125, ry: 0.125, cy: 0.008 },
  ], 10, false, 'cd_circlet');
  gemAt(Gold, [0.034, 0.018, 0.042], [0, -0.114, 1.009], null, 'cd_circlet_peak');
  gemAt(Navy, [0.018, 0.014, 0.024], [0, -0.128, 1.009], null, 'cd_circlet_gem');
}

// ---------------------------------------------------------------------------
// Stage / validation / export / QA
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = 26;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 4;
  scene.render.resolution_x = 480;
  scene.render.resolution_y = 480;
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
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - Iteration 4-Angle QA (char04)`,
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
  { key: 'wren', name: 'mini_wren', fn: buildWren, hmin: 0.92, hmax: 1.08 },
  { key: 'cedric', name: 'mini_cedric', fn: buildCedric, hmin: 0.92, hmax: 1.08 },
];

await buildStage();

// Pass 1: build + validate every mini before spending any render time.
const preflight = [];
const preflightErrors = [];
for (const b of BUILDERS) {
  parts = [];
  triLog = {};
  try { b.fn(); } catch (e) { preflightErrors.push(`${b.name}: build error ${e}`); cleanupMini(); continue; }
  const brk = triBreakdown(18);
  const st = finalizeStats(b.name, b, preflightErrors);
  preflight.push({
    key: b.key, name: b.name, tris: st.tris, verts: st.verts,
    materials: st.materials, height: st.height, bounds: st.bounds, parts: brk,
  });
  D.objects.remove(st.ob, { do_unlink: true });
  cleanupMini();
}
if (preflightErrors.length) {
  throw new Error(`PREFLIGHT FAILED :: ${preflightErrors.join(' | ')} :: stats=${JSON.stringify(preflight)}`);
}

// Pass 2: rebuild, export, render QA sheets.
const results = [];
for (const b of BUILDERS) {
  parts = [];
  triLog = {};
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
