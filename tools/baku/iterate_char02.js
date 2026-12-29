// Baku Psychoscript (Wave 2 detail/uniqueness pass): rebuilds 2 named-character
// tabletop miniatures as single joined multi-material GLBs (<=2800 tris,
// <=7 Principled BSDF materials), validates budgets/bounds/grounding, exports,
// and renders a 4-angle Cycles QA contact sheet per miniature.
//
// Run (always wrap the full session lifecycle in the slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char02"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char02.js
//   '
//
// Outputs (owned):
//   assets/models/units/mini_brigand_1.glb   (River Raider: layered fur/leather/iron
//       scrap, patched teal bandana+sash, fang necklace, cheek war paint + scar,
//       river-net coil with glass floats, horned driftwood totem, big bearded axe)
//   assets/models/units/mini_cavalier_1.glb  (Outrider: midnight-slate horse with
//       pleated caparison, peytral, chamfron+rondels, beribboned tail, bedroll,
//       saddlebags, canteen, pleated billowing cloak, layered rider armor/cowl,
//       couched travel lance with swallowtail pennon)
//   /tmp/baku_qa/iterate_<key>.png           (4-angle QA contact sheets)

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

const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

function boxAt(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, [size[0], size[1], size[2]]);
  ob.data.transform(M);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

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

// Closed tube loop through pts (first point repeated implicitly).
function loopTube(mat, pts, tubeR, sides, refVec, name) {
  const closed = pts.slice();
  closed.push(pts[0]);
  return tubePolyline(mat, closed, tubeR, sides, refVec, name, false);
}

function ellipsePts(center, r, plane, n, phase) {
  const out = [];
  for (let i = 0; i < n; i++) {
    const a = (2 * Math.PI * i) / n + (phase || 0);
    if (plane === 'yz') out.push([center[0], center[1] + r[1] * Math.cos(a), center[2] + r[2] * Math.sin(a)]);
    else if (plane === 'xy') out.push([center[0] + r[0] * Math.cos(a), center[1] + r[1] * Math.sin(a), center[2]]);
    else out.push([center[0] + r[0] * Math.cos(a), center[1], center[2] + r[2] * Math.sin(a)]);
  }
  return out;
}

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...], widthDirs [x,y,z] or per-point.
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

// Billowing pleated cloth panel with thickness. rows (top -> bottom):
// { C:[x,y,z], W:[x,y,z] width dir, hw half-width, A pleat amplitude, B billow, hemDrop }
function clothPanel(mat, rows, cols, thick, name) {
  const grid = [];
  for (let i = 0; i < rows.length; i++) {
    const r = rows[i];
    const Cc = new Vector(r.C);
    const W = new Vector(r.W).normalized();
    const prev = new Vector(rows[Math.max(0, i - 1)].C);
    const next = new Vector(rows[Math.min(rows.length - 1, i + 1)].C);
    const T = next.sub(prev).normalized();
    let N = W.cross(T);
    if (N.length < 1e-5) N = new Vector([0, 1, 0]);
    N.normalize();
    if (N.y < 0) N = N.mul(-1);
    const rowPts = [];
    for (let j = 0; j < cols; j++) {
      const u = -1 + (2 * j) / (cols - 1);
      const off = r.A * Math.sin(2 * Math.PI * u) + r.B * Math.cos((u * Math.PI) / 2);
      const p = Cc.add(W.mul(u * r.hw)).add(N.mul(off));
      if (r.hemDrop) p.z += r.hemDrop * u * u;
      rowPts.push({ p, N });
    }
    grid.push(rowPts);
  }
  const h = thick / 2;
  const verts = [];
  const idxOut = [], idxIn = [];
  for (let i = 0; i < rows.length; i++) {
    const io = [], ii = [];
    for (let j = 0; j < cols; j++) {
      const g = grid[i][j];
      const po = g.p.add(g.N.mul(h));
      const pi = g.p.sub(g.N.mul(h));
      io.push(verts.length); verts.push([po.x, po.y, po.z]);
      ii.push(verts.length); verts.push([pi.x, pi.y, pi.z]);
    }
    idxOut.push(io); idxIn.push(ii);
  }
  const R = rows.length - 1, Cn = cols - 1;
  const faces = [];
  for (let i = 0; i < R; i++) {
    for (let j = 0; j < Cn; j++) {
      faces.push([idxOut[i][j], idxOut[i][j + 1], idxOut[i + 1][j + 1], idxOut[i + 1][j]]);
      faces.push([idxIn[i][j], idxIn[i + 1][j], idxIn[i + 1][j + 1], idxIn[i][j + 1]]);
    }
  }
  for (let j = 0; j < Cn; j++) {
    faces.push([idxOut[0][j], idxIn[0][j], idxIn[0][j + 1], idxOut[0][j + 1]]);
    faces.push([idxOut[R][j], idxOut[R][j + 1], idxIn[R][j + 1], idxIn[R][j]]);
  }
  for (let i = 0; i < R; i++) {
    faces.push([idxOut[i][0], idxOut[i + 1][0], idxIn[i + 1][0], idxIn[i][0]]);
    faces.push([idxOut[i][Cn], idxIn[i][Cn], idxIn[i + 1][Cn], idxOut[i + 1][Cn]]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, false);
}

// ===========================================================================
// 1. mini_brigand_1 — "River Raider": green river-orc raider
// ===========================================================================
function buildBrigand1() {
  const Skin = makeMat('RaiderGreen', '#6c9f48', 0.64, 0.0);
  const Fur = makeMat('RaiderFur', '#5c4530', 0.92, 0.0);
  const Leather = makeMat('RaiderLeather', '#8b5a30', 0.78, 0.0);
  const Dark = makeMat('RaiderDark', '#30231a', 0.86, 0.0);
  const Steel = makeMat('RaiderSteel', '#a7b1bc', 0.32, 0.85);
  const Teal = makeMat('RaiderTeal', '#1f9c98', 0.62, 0.0);
  const Ivory = makeMat('RaiderIvory', '#ece2c6', 0.52, 0.0);

  // ---- iron-shod river boots + mismatched wraps ----
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.175, 0.265, 0.120], [sx * 0.145, -0.040, 0.060], [0, 0, sx * 0.10], 0.028, 'rr_boot');
    icoAt(Steel, [0.072, 0.060, 0.050], [sx * 0.153, -0.152, 0.060], null, 1, 'rr_toecap');
    limb(Leather, [sx * 0.138, 0.006, 0.445], [sx * 0.145, -0.002, 0.175], 0.098, 0.083, 6, 'rr_leg');
  }
  icoAt(Fur, [0.118, 0.128, 0.058], [-0.145, 0.000, 0.168], null, 1, 'rr_fur_cuff');
  boxAt(Leather, [0.186, 0.195, 0.075], [0.145, -0.006, 0.160], null, 0, 'rr_boot_cuff');
  // left (+X) shin: teal wrap + strap, scrap steel knee cop
  boxAt(Teal, [0.150, 0.055, 0.105], [0.145, -0.100, 0.345], [0.04, 0, 0], 0, 'rr_shin_wrap');
  boxAt(Dark, [0.166, 0.062, 0.026], [0.145, -0.100, 0.400], [0.04, 0, 0], 0, 'rr_shin_strap');
  icoAt(Steel, [0.066, 0.052, 0.062], [0.145, -0.088, 0.262], null, 1, 'rr_knee_cop');
  // right (-X) knee wrap + dark shin guard with rivet
  boxAt(Dark, [0.196, 0.195, 0.050], [-0.145, -0.004, 0.258], [0.05, 0, 0], 0, 'rr_knee_wrap');
  boxAt(Dark, [0.118, 0.052, 0.150], [-0.145, -0.100, 0.330], [0.04, 0, 0], 0, 'rr_shin_guard');

  // ---- hips: kilt, jagged teal tabard, hide tassets, belts, patched sash, river-net coil ----
  ringLoft(Leather, [
    { z: 0.325, rx: 0.215, ry: 0.156, cy: 0.008 },
    { z: 0.400, rx: 0.190, ry: 0.138, cy: 0.004 },
    { z: 0.468, rx: 0.170, ry: 0.125 },
  ], 8, false, 'rr_kilt');
  extrudePoly(Teal, [
    [-0.060, 0.452], [0.052, 0.452], [0.060, 0.335], [0.040, 0.262], [0.020, 0.300],
    [0.000, 0.250], [-0.020, 0.296], [-0.042, 0.264], [-0.064, 0.340],
  ], 0.030, TRS([0.0, -0.150, 0.0], null, null), 0, 'rr_tabard');
  boxAt(Ivory, [0.040, 0.014, 0.042], [0.020, -0.167, 0.382], [0, 0, 0.18], 0, 'rr_tabard_patch');
  // jagged hide tassets
  extrudePoly(Leather, [
    [-0.085, 0.445], [0.095, 0.445], [0.105, 0.330], [0.060, 0.268], [0.010, 0.300], [-0.095, 0.275],
  ], 0.038, TRS([0.196, 0.010, 0.0], [0, 0, Math.PI / 2], null), 0, 'rr_tasset_l');
  extrudePoly(Dark, [
    [0.090, 0.445], [-0.090, 0.445], [-0.100, 0.320], [-0.055, 0.272], [-0.010, 0.306], [0.090, 0.282],
  ], 0.036, TRS([-0.196, 0.006, 0.0], [0, 0, -Math.PI / 2], null), 0, 'rr_tasset_r');
  boxAt(Leather, [0.050, 0.042, 0.150], [-0.205, -0.030, 0.362], [0.04, 0, 0.06], 0, 'rr_tasset_strap');
  // dark belt, teal sash band, steel buckle + boss
  ringLoft(Dark, [{ z: 0.446, rx: 0.180, ry: 0.134 }, { z: 0.492, rx: 0.187, ry: 0.139 }], 8, false, 'rr_belt');
  ringLoft(Teal, [{ z: 0.402, rx: 0.190, ry: 0.142 }, { z: 0.438, rx: 0.194, ry: 0.145 }], 8, false, 'rr_sash_band');
  boxAt(Steel, [0.092, 0.036, 0.084], [0, -0.142, 0.468], null, 0, 'rr_buckle');
  icoAt(Steel, [0.028, 0.022, 0.028], [0, -0.160, 0.468], null, 1, 'rr_buckle_boss');
  // sash knot + two tails (tail A carries a sewn pale patch)
  icoAt(Teal, [0.056, 0.050, 0.054], [0.128, -0.128, 0.414], null, 1, 'rr_sash_knot');
  ribbon(Teal, [
    [0.118, -0.156, 0.404], [0.108, -0.170, 0.352], [0.096, -0.170, 0.300], [0.082, -0.160, 0.246],
  ], [0.034, 0.040, 0.036, 0.022], 0.012, [1, 0, 0], 'rr_sash_tail_a');
  ribbon(Teal, [
    [0.155, -0.112, 0.408], [0.186, -0.104, 0.360], [0.212, -0.088, 0.296],
  ], [0.030, 0.034, 0.020], 0.011, [1, 0, 0], 'rr_sash_tail_b');
  boxAt(Ivory, [0.042, 0.014, 0.040], [0.104, -0.180, 0.318], [0, 0, 0.22], 0, 'rr_tail_patch');
  // belt pouch moved to rear-right hip
  boxAt(Dark, [0.105, 0.082, 0.115], [-0.165, 0.088, 0.395], [0, 0, 0.28], 0, 'rr_pouch');
  boxAt(Dark, [0.110, 0.090, 0.045], [-0.168, 0.090, 0.442], [0.15, 0, 0.28], 0, 'rr_pouch_flap');
  boxAt(Steel, [0.030, 0.026, 0.034], [-0.208, 0.108, 0.404], [0, 0, 0.28], 0, 'rr_pouch_clasp');
  // river-net coil hanging at right hip: dark bundle, ivory rope loops, glass floats
  icoAt(Dark, [0.055, 0.078, 0.088], [-0.196, -0.060, 0.356], [0, 0.10, 0.18], 1, 'rr_net_bundle');
  loopTube(Ivory, ellipsePts([-0.226, -0.060, 0.356], [0.0, 0.072, 0.082], 'yz', 4, 0.35), 0.008, 4, [1, 0, 0], 'rr_net_rope');
  icoAt(Teal, [0.029, 0.029, 0.029], [-0.244, -0.092, 0.394], null, 1, 'rr_net_float_a');
  icoAt(Teal, [0.026, 0.026, 0.026], [-0.246, -0.040, 0.310], null, 1, 'rr_net_float_b');

  // ---- bare green torso + harness + fang necklace + pelt tail ----
  ringLoft(Skin, [
    { z: 0.468, rx: 0.172, ry: 0.128 },
    { z: 0.555, rx: 0.214, ry: 0.151 },
    { z: 0.660, rx: 0.244, ry: 0.165 },
    { z: 0.740, rx: 0.210, ry: 0.146 },
    { z: 0.776, rx: 0.115, ry: 0.100 },
  ], 8, true, 'rr_torso');
  icoAt(Skin, [0.094, 0.052, 0.074], [-0.090, -0.146, 0.676], null, 1, 'rr_pec_l');
  icoAt(Skin, [0.094, 0.052, 0.074], [0.090, -0.146, 0.676], null, 1, 'rr_pec_r');
  beam(Dark, [0.165, -0.148, 0.742], [-0.158, -0.122, 0.500], 0.072, 0.030, 0.008, 'rr_harness');
  icoAt(Steel, [0.042, 0.024, 0.042], [0.030, -0.170, 0.652], null, 1, 'rr_harness_ring');
  // tooth necklace (portrait tie-in)
  tubePolyline(Dark, [
    [-0.100, -0.150, 0.756], [-0.055, -0.172, 0.726], [0.0, -0.180, 0.712], [0.055, -0.172, 0.726], [0.100, -0.150, 0.756],
  ], 0.009, 4, [0, -1, 0], 'rr_necklace_cord');
  const fangs = [
    [[-0.060, -0.168, 0.732], [-0.068, -0.178, 0.686], 0.017],
    [[-0.022, -0.180, 0.716], [-0.026, -0.190, 0.668], 0.018],
    [[0.022, -0.180, 0.716], [0.026, -0.190, 0.668], 0.018],
    [[0.060, -0.168, 0.732], [0.068, -0.178, 0.686], 0.017],
  ];
  for (const f of fangs) limb(Ivory, f[0], f[1], f[2], 0.003, 4, 'rr_fang');
  // shaggy pelt tail hanging over right chest
  ribbon(Fur, [
    [-0.118, -0.152, 0.768], [-0.136, -0.176, 0.712], [-0.150, -0.176, 0.652], [-0.162, -0.170, 0.600],
  ], [0.052, 0.058, 0.050, 0.030], 0.016, [1, 0, 0], 'rr_pelt_tail');
  boxAt(Dark, [0.108, 0.038, 0.036], [-0.130, -0.172, 0.724], [0.2, 0, 0.15], 0, 'rr_pelt_binding');

  // ---- shaggy fur mantle + tufts ----
  icoAt(Fur, [0.300, 0.128, 0.105], [0, 0.098, 0.808], null, 1, 'rr_fur_back');
  icoAt(Fur, [0.165, 0.170, 0.118], [0.232, 0.014, 0.802], null, 1, 'rr_fur_l');
  icoAt(Fur, [0.165, 0.170, 0.118], [-0.232, 0.014, 0.802], null, 1, 'rr_fur_r');
  icoAt(Fur, [0.132, 0.090, 0.090], [0.148, -0.108, 0.782], null, 1, 'rr_fur_fl');
  const tufts = [
    [[-0.235, 0.150, 0.772], [-0.272, 0.205, 0.702], 0.045],
    [[0.000, 0.205, 0.760], [0.000, 0.252, 0.688], 0.050],
    [[0.240, 0.150, 0.772], [0.274, 0.200, 0.706], 0.045],
  ];
  for (const t of tufts) limb(Fur, t[0], t[1], t[2], 0.008, 4, 'rr_fur_tuft');

  // ---- left (+X) layered pauldron: leather + beaten iron scrap + dark lame ----
  boxAt(Leather, [0.225, 0.262, 0.112], [0.278, 0.012, 0.842], [0, 0.28, 0], 0.034, 'rr_pauldron');
  shapeAt(Steel, [0.198, 0.224, 0.048], [0.286, 0.012, 0.898], [0, 0.30, 0], dTaperTop(0.80, 0.82), 0.016, 'rr_pauldron_scrap');
  boxAt(Dark, [0.186, 0.234, 0.082], [0.298, 0.012, 0.762], [0, 0.46, 0], 0.024, 'rr_pauldron_lame');
  for (const dy of [-0.085, 0.010, 0.102]) {
    limb(Steel, [0.288, 0.012 + dy, 0.906], [0.334, 0.012 + dy, 0.990], 0.030, 0.004, 4, 'rr_spike');
  }
  icoAt(Steel, [0.020, 0.020, 0.020], [0.246, -0.098, 0.862], null, 1, 'rr_rivet');
  ribbon(Teal, [
    [0.286, 0.092, 0.882], [0.298, 0.158, 0.856], [0.290, 0.208, 0.802], [0.276, 0.242, 0.744],
  ], [0.024, 0.032, 0.028, 0.014], 0.010, [1, 0, 0], 'rr_pauldron_cloth');

  // ---- axe haft (driftwood-brown with teal wraps) ----
  const haftBot = [-0.175, -0.204, 0.212];
  const haftTop = [-0.250, -0.192, 0.986];
  const hB = new Vector(haftBot), hA = new Vector(haftTop);
  const hAxis = hA.sub(hB);
  const hLen = hAxis.length;
  const hDir = hAxis.div(hLen);
  const onHaft = (t) => { const p = hB.add(hDir.mul(hLen * t)); return [p.x, p.y, p.z]; };
  limb(Leather, haftBot, haftTop, 0.033, 0.031, 6, 'rr_haft');
  limb(Dark, onHaft(0.0), onHaft(0.055), 0.039, 0.038, 6, 'rr_haft_butt');
  limb(Teal, onHaft(0.50), onHaft(0.585), 0.038, 0.037, 6, 'rr_haft_wrap_a');
  // axe head in the XZ plane at y=-0.192
  const axeM = TRS([0.0, -0.192, 0.0], null, null);
  extrudePoly(Steel, [
    [-0.262, 0.996], [-0.312, 1.030], [-0.360, 1.048], [-0.388, 0.985], [-0.400, 0.920],
    [-0.396, 0.850], [-0.376, 0.786], [-0.344, 0.735], [-0.314, 0.706], [-0.302, 0.748],
    [-0.272, 0.790], [-0.244, 0.812],
  ], 0.050, axeM, 0, 'rr_axe_blade');
  extrudePoly(Dark, [
    [-0.260, 0.990], [-0.302, 1.008], [-0.332, 0.982], [-0.340, 0.920], [-0.336, 0.852],
    [-0.318, 0.802], [-0.296, 0.782], [-0.266, 0.800], [-0.246, 0.822],
  ], 0.064, axeM, 0, 'rr_axe_cheek');
  extrudePoly(Teal, [[-0.322, 0.978], [-0.336, 0.970], [-0.340, 0.886], [-0.327, 0.892]], 0.076, axeM, 0, 'rr_axe_paint1');
  extrudePoly(Teal, [[-0.300, 0.982], [-0.311, 0.976], [-0.317, 0.902], [-0.306, 0.907]], 0.076, axeM, 0, 'rr_axe_paint2');
  icoAt(Steel, [0.022, 0.044, 0.022], [-0.274, -0.192, 0.952], null, 1, 'rr_axe_rivet');
  shapeAt(Dark, [0.096, 0.098, 0.178], [-0.240, -0.192, 0.890], [0, -0.09, 0], dTaperBottom(0.92, 0.90), 0.020, 'rr_socket');
  boxAt(Steel, [0.102, 0.104, 0.028], [-0.246, -0.192, 0.958], [0, -0.09, 0], 0, 'rr_socket_band_top');
  boxAt(Steel, [0.100, 0.102, 0.028], [-0.234, -0.192, 0.820], [0, -0.09, 0], 0, 'rr_socket_band_bot');
  limb(Steel, [-0.252, -0.192, 0.960], [-0.262, -0.192, 1.022], 0.034, 0.004, 4, 'rr_axe_topspike');
  extrudePoly(Steel, [
    [-0.208, 0.986], [-0.148, 1.014], [-0.158, 0.972], [-0.190, 0.902], [-0.232, 0.860], [-0.238, 0.925],
  ], 0.044, axeM, 0, 'rr_axe_backhook');
  // ivory fang charm dangling under the head + teal cloth strip
  limb(Dark, [-0.232, -0.198, 0.812], [-0.242, -0.206, 0.752], 0.008, 0.008, 4, 'rr_charm_cord');
  limb(Ivory, [-0.242, -0.206, 0.756], [-0.254, -0.214, 0.692], 0.019, 0.003, 4, 'rr_charm_fang');
  ribbon(Teal, [
    [-0.196, -0.158, 0.960], [-0.182, -0.106, 0.936], [-0.176, -0.056, 0.886], [-0.184, -0.020, 0.828],
  ], [0.022, 0.030, 0.026, 0.012], 0.010, [1, 0, 0], 'rr_axe_cloth');

  // ---- arms ----
  const gripR = onHaft(0.625);
  const shR = [-0.258, 0.004, 0.738];
  const elR = [-0.334, -0.082, 0.630];
  limb(Skin, shR, elR, 0.088, 0.070, 6, 'rr_uarm_r');
  limb(Teal, lerp3(shR, elR, 0.46), lerp3(shR, elR, 0.66), 0.083, 0.079, 6, 'rr_arm_paint');
  limb(Skin, elR, gripR, 0.072, 0.058, 6, 'rr_farm_r');
  const brStartR = lerp3(elR, gripR, 0.45);
  limb(Dark, brStartR, gripR, 0.080, 0.068, 6, 'rr_bracer_r');
  limb(Teal, lerp3(elR, gripR, 0.80), lerp3(elR, gripR, 0.94), 0.072, 0.068, 6, 'rr_wrist_wrap_r');
  const studR = lerp3(brStartR, gripR, 0.52);
  icoAt(Steel, [0.022, 0.022, 0.022], [studR[0] - 0.070, studR[1], studR[2] + 0.012], null, 1, 'rr_bracer_stud_r');
  icoAt(Skin, [0.068, 0.072, 0.070], gripR, null, 1, 'rr_hand_r');

  const shL = [0.272, 0.006, 0.738];
  const elL = [0.336, -0.036, 0.614];
  const handL = [0.252, -0.126, 0.492];
  limb(Skin, shL, elL, 0.088, 0.070, 6, 'rr_uarm_l');
  icoAt(Steel, [0.054, 0.058, 0.056], [0.336, -0.040, 0.616], null, 1, 'rr_elbow_cop_l');
  limb(Skin, elL, handL, 0.072, 0.060, 6, 'rr_farm_l');
  const brStartL = lerp3(elL, handL, 0.48);
  limb(Leather, brStartL, handL, 0.080, 0.070, 6, 'rr_bracer_l');
  icoAt(Skin, [0.068, 0.072, 0.068], handL, null, 1, 'rr_hand_l');

  // ---- head: scarred river-orc, tusks, cheek paint, patched teal bandana, topknot ----
  limb(Skin, [0, 0.0, 0.750], [0, -0.012, 0.832], 0.076, 0.070, 6, 'rr_neck');
  icoAt(Skin, [0.123, 0.117, 0.124], [0, -0.018, 0.910], null, 2, 'rr_head', true);
  icoAt(Skin, [0.084, 0.058, 0.050], [0, -0.096, 0.864], null, 1, 'rr_jaw');
  boxAt(Dark, [0.082, 0.016, 0.016], [0, -0.146, 0.890], [0.08, 0, 0], 0, 'rr_mouth');
  for (const sx of [-1, 1]) {
    tubePolyline(Ivory, [
      [sx * 0.046, -0.128, 0.868], [sx * 0.056, -0.146, 0.898], [sx * 0.064, -0.150, 0.945],
    ], [0.025, 0.020, 0.004], 4, [0, 1, 0], 'rr_tusk');
    limb(Skin, [sx * 0.106, -0.008, 0.912], [sx * 0.184, 0.008, 0.962], 0.040, 0.005, 4, 'rr_ear');
    boxAt(Dark, [0.062, 0.022, 0.020], [sx * 0.048, -0.120, 0.952], [0, -sx * 0.26, 0], 0, 'rr_brow');
    icoAt(Ivory, [0.013, 0.010, 0.013], [sx * 0.047, -0.127, 0.930], null, 1, 'rr_eye');
  }
  icoAt(Steel, [0.020, 0.020, 0.026], [0.162, 0.002, 0.908], null, 1, 'rr_earring');
  icoAt(Skin, [0.024, 0.028, 0.024], [0, -0.136, 0.906], null, 1, 'rr_nose');
  beam(Dark, [-0.050, -0.130, 0.922], [-0.086, -0.100, 0.870], 0.011, 0.012, 0, 'rr_scar');
  beam(Teal, [0.044, -0.130, 0.906], [0.104, -0.086, 0.900], 0.020, 0.014, 0, 'rr_cheek_paint');
  // bandana with pale stitched patch
  ringLoftWithM(Teal, [
    { z: 0.950, rx: 0.132, ry: 0.130 },
    { z: 0.978, rx: 0.134, ry: 0.132 },
    { z: 1.002, rx: 0.124, ry: 0.122 },
  ], 8, false, 'rr_bandana', Matrix.Translation(Vector([0, -0.006, 0])));
  boxAt(Ivory, [0.058, 0.018, 0.044], [0.072, -0.122, 0.975], [0, 0, 0.54], 0, 'rr_bandana_patch');
  boxAt(Dark, [0.050, 0.010, 0.006], [0.076, -0.132, 0.985], [0, 0, 0.54], 0, 'rr_bandana_stitch');
  icoAt(Teal, [0.046, 0.046, 0.044], [0.080, 0.108, 0.976], null, 1, 'rr_bandana_knot');
  tubePolyline(Teal, [
    [0.084, 0.116, 0.970], [0.130, 0.158, 0.938], [0.166, 0.200, 0.882], [0.178, 0.244, 0.790],
  ], [0.030, 0.036, 0.032, 0.014], 4, [1, 0, 0], 'rr_bandana_tail_a');
  tubePolyline(Teal, [
    [0.062, 0.118, 0.970], [0.094, 0.168, 0.930], [0.106, 0.214, 0.874], [0.090, 0.254, 0.790],
  ], [0.026, 0.032, 0.028, 0.012], 4, [1, 0, 0], 'rr_bandana_tail_b');
  icoAt(Ivory, [0.019, 0.019, 0.022], [0.178, 0.244, 0.780], null, 1, 'rr_tail_bead');
  limb(Teal, [0, 0.024, 1.006], [0.004, 0.032, 1.026], 0.050, 0.042, 4, 'rr_topknot_tie');
  tubePolyline(Dark, [
    [0.002, 0.028, 1.018], [0.014, 0.050, 1.044], [0.036, 0.084, 1.060],
  ], [0.040, 0.030, 0.006], 4, [0, 1, 0], 'rr_topknot_tuft');

  // ---- horned driftwood spirit totem lashed across the back ----
  tubePolyline(Leather, [
    [-0.070, 0.146, 0.505], [-0.028, 0.192, 0.625], [0.038, 0.230, 0.770], [0.104, 0.228, 0.905], [0.148, 0.206, 1.012],
  ], [0.024, 0.032, 0.030, 0.026, 0.020], 4, [1, 0, 0], 'rr_totem_spar');
  icoAt(Leather, [0.050, 0.056, 0.058], [0.158, 0.206, 1.016], null, 1, 'rr_totem_head');
  boxAt(Teal, [0.022, 0.024, 0.022], [0.142, 0.254, 1.024], [0, 0, 0.35], 0, 'rr_totem_eye_a');
  boxAt(Teal, [0.022, 0.024, 0.022], [0.174, 0.252, 1.024], [0, 0, -0.35], 0, 'rr_totem_eye_b');
  limb(Ivory, [0.128, 0.204, 1.032], [0.088, 0.198, 1.062], 0.018, 0.004, 4, 'rr_totem_horn_a');
  limb(Ivory, [0.190, 0.206, 1.032], [0.230, 0.204, 1.060], 0.018, 0.004, 4, 'rr_totem_horn_b');
  ribbon(Teal, [
    [0.132, 0.228, 0.984], [0.122, 0.262, 0.942], [0.104, 0.280, 0.892], [0.090, 0.286, 0.836],
  ], [0.020, 0.028, 0.024, 0.011], 0.009, [1, 0, 0], 'rr_totem_ribbon_a');
  ribbon(Teal, [
    [0.160, 0.230, 0.984], [0.170, 0.262, 0.946], [0.184, 0.274, 0.880],
  ], [0.018, 0.024, 0.011], 0.009, [1, 0, 0], 'rr_totem_ribbon_b');
}

// ===========================================================================
// 2. mini_cavalier_1 — "Outrider": mounted ranger-knight, midnight-slate horse
// ===========================================================================
function buildCavalier1() {
  const Horse = makeMat('OutriderHorse', '#343c4e', 0.55, 0.12);
  const Dark = makeMat('OutriderDark', '#261f1a', 0.86, 0.0);
  const Steel = makeMat('OutriderSteel', '#b0bccb', 0.30, 0.86);
  const Red = makeMat('OutriderRed', '#b32a30', 0.68, 0.0);
  const Gold = makeMat('OutriderGold', '#e2b246', 0.30, 0.78);
  const Leather = makeMat('OutriderLeather', '#6e4a2c', 0.80, 0.0);
  const Skin = makeMat('OutriderSkin', '#eab48e', 0.62, 0.0);

  // ---- midnight-slate horse body ----
  icoAt(Horse, [0.156, 0.282, 0.166], [0, 0.025, 0.605], null, 1, 'oc_barrel');
  shapeAt(Horse, [0.236, 0.165, 0.245], [0, -0.185, 0.600], null, null, 0.045, 'oc_chest');
  shapeAt(Horse, [0.262, 0.205, 0.265], [0, 0.235, 0.612], null, dTaperTop(0.90, 0.88), 0.050, 'oc_rump');
  beam(Horse, [0, -0.185, 0.660], [0, -0.300, 0.912], 0.200, 0.170, 0.038, 'oc_neck');
  beam(Horse, [0, -0.300, 0.918], [0, -0.362, 0.812], 0.150, 0.135, 0.032, 'oc_head');
  shapeAt(Horse, [0.106, 0.060, 0.096], [0, -0.352, 0.802], [-0.70, 0, 0], dTaperBottom(0.88, 0.90), 0.024, 'oc_muzzle');
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.020, 0.016, 0.014], [sx * 0.033, -0.377, 0.752], [-0.70, 0, 0], 0, 'oc_nostril');
    limb(Horse, [sx * 0.050, -0.296, 0.932], [sx * 0.079, sx > 0 ? -0.280 : -0.262, sx > 0 ? 1.038 : 1.028], 0.040, 0.004, 4, 'oc_ear');
    icoAt(Gold, [0.019, 0.014, 0.021], [sx * 0.078, -0.338, 0.906], null, 1, 'oc_eye');
    boxAt(Dark, [0.052, 0.026, 0.020], [sx * 0.076, -0.336, 0.923], [0, -sx * 0.25, sx * 0.15], 0, 'oc_brow');
  }
  boxAt(Dark, [0.094, 0.016, 0.010], [0, -0.392, 0.797], [-0.70, 0, 0], 0, 'oc_mouth');

  // layered dark mane
  boxAt(Dark, [0.064, 0.120, 0.135], [0, -0.246, 0.958], [0.44, 0, 0], 0, 'oc_mane1');
  boxAt(Dark, [0.068, 0.125, 0.130], [0, -0.188, 0.868], [0.46, 0, 0], 0, 'oc_mane2');

  // flowing tail swept to the left (-X) with a crimson ribbon tie
  tubePolyline(Dark, [
    [0.000, 0.288, 0.745], [-0.014, 0.318, 0.668], [-0.034, 0.334, 0.580], [-0.048, 0.338, 0.492], [-0.046, 0.324, 0.420],
  ], [0.046, 0.058, 0.056, 0.046, 0.024], 5, [1, 0, 0], 'oc_tail');
  limb(Red, [-0.005, 0.300, 0.722], [-0.009, 0.310, 0.694], 0.080, 0.076, 4, 'oc_tail_tie');
  ribbon(Red, [
    [-0.020, 0.330, 0.715], [-0.070, 0.346, 0.672], [-0.112, 0.348, 0.606],
  ], [0.022, 0.030, 0.014], 0.010, [0.15, 0.95, 0], 'oc_tail_ribbon');

  // ---- four planted legs with fetlock feathers, steel front greaves, hooves at Z=0 ----
  for (const sx of [-1, 1]) {
    const fy = -0.192 + sx * 0.028;
    limb(Horse, [sx * 0.105, -0.168, 0.560], [sx * 0.106, fy - 0.004, 0.372], 0.072, 0.055, 6, 'oc_fleg_up', { xHint: [1, 0, 0] });
    boxAt(Steel, [0.058, 0.040, 0.170], [sx * 0.142, fy - 0.020, 0.270], [0.05, 0, 0], 0, 'oc_fgreave');
    limb(Horse, [sx * 0.106, fy - 0.004, 0.368], [sx * 0.105, fy, 0.100], 0.057, 0.045, 6, 'oc_fleg_lo');
    shapeAt(Dark, [0.120, 0.136, 0.100], [sx * 0.105, fy - 0.010, 0.050], null, null, 0, 'oc_fhoof');
    const hy = 0.240 - sx * 0.026;
    limb(Horse, [sx * 0.108, 0.218, 0.566], [sx * 0.112, hy + 0.016, 0.378], 0.084, 0.062, 6, 'oc_hleg_up');
    limb(Horse, [sx * 0.112, hy + 0.012, 0.370], [sx * 0.110, hy, 0.100], 0.059, 0.046, 6, 'oc_hleg_lo');
    shapeAt(Dark, [0.120, 0.136, 0.100], [sx * 0.110, hy - 0.008, 0.050], null, null, 0, 'oc_hhoof');
  }

  // ---- crimson caparison with scalloped hem, gold band and diamond emblem ----
  for (const sx of [-1, 1]) {
    const yy = (v) => (sx > 0 ? v : -v);
    extrudePoly(Red, [
      [yy(-0.165), 0.745], [yy(0.205), 0.745], [yy(0.232), 0.600], [yy(0.205), 0.450],
      [yy(0.120), 0.415], [yy(0.040), 0.470], [yy(-0.040), 0.420], [yy(-0.125), 0.468], [yy(-0.178), 0.440],
    ], 0.032, TRS([sx * 0.156, 0.0, 0.0], [0, 0, sx * Math.PI / 2], null), 0, 'oc_caparison');
    boxAt(Gold, [0.038, 0.270, 0.024], [sx * 0.157, 0.022, 0.500], null, 0, 'oc_caparison_band');
    if (sx > 0) boxAt(Gold, [0.036, 0.068, 0.068], [sx * 0.166, 0.045, 0.612], [Math.PI / 4, 0, 0], 0, 'oc_caparison_gem');
  }
  // chest cloth + rump cloth
  extrudePoly(Red, [[-0.125, 0.625], [0.125, 0.625], [0.125, 0.530], [0.0, 0.438], [-0.125, 0.530]], 0.034, TRS([0, -0.296, 0.0], null, null), 0, 'oc_chestcloth');
  boxAt(Gold, [0.062, 0.022, 0.062], [0, -0.319, 0.548], [0, Math.PI / 4, 0], 0, 'oc_chest_gem');
  // steel peytral with gold trim + boss
  shapeAt(Steel, [0.262, 0.086, 0.180], [0, -0.268, 0.695], null, dTaperBottom(0.84, 1), 0.026, 'oc_peytral');
  boxAt(Gold, [0.236, 0.036, 0.032], [0, -0.314, 0.752], null, 0, 'oc_peytral_trim');
  icoAt(Gold, [0.038, 0.026, 0.044], [0, -0.312, 0.690], null, 1, 'oc_peytral_boss');
  // crimson neck sash + gold pin
  boxAt(Red, [0.214, 0.178, 0.060], [0, -0.232, 0.762], [0.428, 0, 0], 0, 'oc_neck_sash');
  boxAt(Gold, [0.040, 0.026, 0.036], [0, -0.322, 0.800], [0.428, 0, 0], 0, 'oc_neck_pin');

  // ---- armored chamfron: shaped face plate, gold ridge/browband/noseband, cheek rondels, finial ----
  const dPlate = (c) => { if (c.y < 0) c.x *= 0.78; else c.x *= 0.88; };
  shapeAt(Steel, [0.152, 0.128, 0.048], [0, -0.326, 0.928], [0.72, 0, 0], dPlate, 0.016, 'oc_chamfron');
  beam(Gold, [0, -0.300, 0.974], [0, -0.366, 0.884], 0.034, 0.030, 0, 'oc_chamfron_ridge');
  ringLoftWithM(Gold, [
    { z: -0.010, rx: 0.084, ry: 0.078 },
    { z: 0.014, rx: 0.087, ry: 0.081 },
  ], 6, false, 'oc_browband', frameMatrix([0, -0.312, 0.898], [0, -0.062, -0.106], [1, 0, 0]));
  ringLoftWithM(Gold, [
    { z: -0.016, rx: 0.064, ry: 0.045 },
    { z: 0.008, rx: 0.066, ry: 0.047 },
  ], 6, false, 'oc_noseband', TRS([0, -0.352, 0.802], [-0.70, 0, 0], null));
  for (const sx of [-1, 1]) {
      limb(Steel, [sx * 0.062, -0.344, 0.848], [sx * 0.092, -0.344, 0.848], 0.048, 0.034, 6, 'oc_rondel');
  }

  // ---- saddle, stirrup leathers, bedroll, saddlebags, steel canteen ----
  boxAt(Leather, [0.300, 0.280, 0.050], [0, 0.040, 0.772], null, 0, 'oc_saddlepad');
  shapeAt(Dark, [0.244, 0.240, 0.075], [0, 0.040, 0.808], null, dTaperBottom(0.95, 0.9), 0, 'oc_saddle');
  boxAt(Dark, [0.104, 0.056, 0.096], [0, -0.078, 0.862], [0.28, 0, 0], 0, 'oc_pommel');
  boxAt(Dark, [0.128, 0.054, 0.108], [0, 0.160, 0.870], [-0.30, 0, 0], 0, 'oc_cantle');
  for (const sx of [-1, 1]) {
    boxAt(Dark, [0.024, 0.032, 0.165], [sx * 0.166, 0.055, 0.690], null, 0, 'oc_stirrup_leather');
  }
  limb(Leather, [-0.186, 0.176, 0.902], [0.186, 0.176, 0.902], 0.050, 0.050, 6, 'oc_bedroll');
  limb(Dark, [-0.150, 0.176, 0.902], [-0.134, 0.176, 0.902], 0.057, 0.057, 6, 'oc_bedroll_strap_a');
  limb(Dark, [0.134, 0.176, 0.902], [0.150, 0.176, 0.902], 0.057, 0.057, 6, 'oc_bedroll_strap_b');
  // hero flank (+X) saddlebag with flap + gold clasp
  shapeAt(Leather, [0.090, 0.180, 0.150], [0.192, 0.110, 0.670], [0, 0.10, 0], dTaperBottom(0.94, 0.90), 0.016, 'oc_saddlebag_l');
  boxAt(Leather, [0.096, 0.186, 0.056], [0.194, 0.106, 0.722], [0.10, 0.10, 0], 0, 'oc_saddlebag_flap');
  boxAt(Gold, [0.032, 0.046, 0.038], [0.242, 0.098, 0.688], [0, 0.10, 0], 0, 'oc_saddlebag_clasp');
  // off flank (-X) saddlebag
  shapeAt(Leather, [0.084, 0.170, 0.135], [-0.190, 0.108, 0.672], [0, -0.10, 0], null, 0, 'oc_saddlebag_r');
  // steel canteen with gold stopper behind left saddlebag
  icoAt(Steel, [0.040, 0.032, 0.054], [0.206, 0.220, 0.640], null, 1, 'oc_canteen');
  boxAt(Gold, [0.026, 0.026, 0.030], [0.206, 0.220, 0.702], null, 0, 'oc_canteen_stopper');

  // ---- rider legs / pelvis / tassets ----
  shapeAt(Steel, [0.215, 0.170, 0.125], [0, 0.038, 0.882], null, null, 0, 'oc_pelvis');
  for (const sx of [-1, 1]) {
    boxAt(Steel, [0.105, 0.130, 0.090], [sx * 0.148, 0.020, 0.852], [0, sx * 0.35, 0], 0, 'oc_tasset');
    limb(Steel, [sx * 0.100, 0.040, 0.878], [sx * 0.206, -0.028, 0.800], 0.064, 0.054, 6, 'oc_thigh');
    icoAt(Gold, [0.048, 0.048, 0.044], [sx * 0.206, -0.030, 0.797], null, 1, 'oc_knee');
    limb(Steel, [sx * 0.206, -0.028, 0.790], [sx * 0.219, -0.004, 0.642], 0.056, 0.048, 6, 'oc_shin');
    shapeAt(Leather, [0.090, 0.150, 0.086], [sx * 0.222, -0.024, 0.601], null, null, 0, 'oc_boot');
  }

  // ---- rider torso: breastplate, gold waist belt, crimson chest surcoat + crest, tabard ----
  ringLoft(Steel, [
    { z: 0.845, rx: 0.130, ry: 0.104, cy: 0.036 },
    { z: 0.905, rx: 0.151, ry: 0.115, cy: 0.036 },
    { z: 0.990, rx: 0.154, ry: 0.114, cy: 0.036 },
    { z: 1.066, rx: 0.084, ry: 0.074, cy: 0.036 },
  ], 6, false, 'oc_breastplate');
  ringLoft(Gold, [
    { z: 0.900, rx: 0.160, ry: 0.123, cy: 0.036 },
    { z: 0.926, rx: 0.159, ry: 0.122, cy: 0.036 },
  ], 6, false, 'oc_waist_belt');
  extrudePoly(Red, [[-0.062, 1.022], [0.062, 1.022], [0.076, 0.938], [0.0, 0.892], [-0.076, 0.938]], 0.028, TRS([0, -0.070, 0.0], null, null), 0, 'oc_chest_surcoat');
  boxAt(Gold, [0.062, 0.022, 0.062], [0, -0.090, 0.972], [0, Math.PI / 4, 0], 0, 'oc_surcoat_gem');
  extrudePoly(Red, [
    [-0.070, 0.0], [0.070, 0.0], [0.088, -0.085], [0.055, -0.140], [0.0, -0.168], [-0.055, -0.140], [-0.088, -0.085],
  ], 0.026, TRS([0, -0.078, 0.906], [-0.22, 0, 0], null), 0, 'oc_tabard');
  boxAt(Gold, [0.150, 0.030, 0.026], [0, -0.100, 0.810], [-0.22, 0, 0], 0, 'oc_tabard_trim');

  // ---- layered crimson cowl + folded hood + gold pin ----
  ringLoft(Red, [
    { z: 1.026, rx: 0.152, ry: 0.124, cy: 0.040 },
    { z: 1.052, rx: 0.134, ry: 0.112, cy: 0.040 },
    { z: 1.074, rx: 0.100, ry: 0.090, cy: 0.040 },
  ], 8, false, 'oc_cowl');
  // ---- layered pauldrons ----
  for (const sx of [-1, 1]) {
    icoAt(Steel, [0.096, 0.102, 0.082], [sx * 0.195, 0.037, 1.055], null, 1, 'oc_pauldron_top');
    boxAt(Steel, [0.138, 0.168, 0.076], [sx * 0.228, 0.037, 1.004], [0, sx * 0.42, 0], 0, 'oc_pauldron_low');
    boxAt(Gold, [0.142, 0.172, 0.022], [sx * 0.240, 0.037, 0.972], [0, sx * 0.42, 0], 0, 'oc_pauldron_trim');
  }

  // ---- arms: right couches the lance, left holds the reins ----
  const lButt = [-0.172, 0.166, 0.848];
  const lBase = [-0.346, -0.295, 1.128];
  const lTip = [-0.381, -0.389, 1.185];
  const lAt = (t) => lerp3(lButt, lBase, t);
  const lLen = new Vector(lBase).sub(new Vector(lButt)).length;

  const handR = lAt(0.66);
  limb(Steel, [-0.185, 0.038, 1.040], [-0.250, -0.030, 0.958], 0.060, 0.048, 6, 'oc_uarm_r');
  icoAt(Gold, [0.048, 0.050, 0.044], [-0.252, -0.034, 0.952], null, 1, 'oc_elbow_r');
  limb(Steel, [-0.250, -0.030, 0.956], handR, 0.050, 0.040, 6, 'oc_farm_r');
  icoAt(Dark, [0.052, 0.054, 0.054], handR, null, 1, 'oc_hand_r');

  const handL = [0.122, -0.170, 0.995];
  limb(Steel, [0.185, 0.038, 1.040], [0.224, -0.034, 0.952], 0.060, 0.048, 6, 'oc_uarm_l');
  icoAt(Gold, [0.048, 0.050, 0.044], [0.226, -0.038, 0.948], null, 1, 'oc_elbow_l');
  limb(Steel, [0.224, -0.034, 0.950], handL, 0.050, 0.040, 6, 'oc_farm_l');
  icoAt(Dark, [0.050, 0.052, 0.052], handL, null, 1, 'oc_hand_l');

  // reins + cheek straps + gold bit rings
  tubePolyline(Dark, [
    [0.118, -0.172, 0.992], [0.112, -0.262, 0.932], [0.068, -0.376, 0.822],
  ], 0.010, 4, [0, 0, 1], 'oc_rein');
  beam(Dark, [0.060, -0.384, 0.816], [0.082, -0.322, 0.900], 0.016, 0.012, 0, 'oc_cheek_strap_l');
  icoAt(Gold, [0.018, 0.018, 0.020], [0.060, -0.384, 0.816], null, 1, 'oc_bit_l');

  // ---- rider head: open-faced helm with gold band, cheek guards, nasal, swept crimson plume ----
  limb(Skin, [0, 0.036, 1.050], [0, 0.032, 1.086], 0.052, 0.050, 6, 'oc_neck');
  icoAt(Skin, [0.100, 0.098, 0.106], [0, 0.031, 1.108], null, 2, 'oc_face', true);
  // dark hair / mail coif covering the back and sides of the head under the helm
  icoAt(Dark, [0.092, 0.088, 0.090], [0, 0.058, 1.108], null, 1, 'oc_coif');
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.016, 0.011, 0.020], [sx * 0.036, -0.063, 1.116], null, 1, 'oc_eye');
    boxAt(Dark, [0.042, 0.020, 0.012], [sx * 0.038, -0.068, 1.139], [0, -sx * 0.22, 0], 0, 'oc_brow');
    boxAt(Steel, [0.030, 0.100, 0.084], [sx * 0.076, 0.026, 1.104], null, 0, 'oc_cheek');
  }
  // windswept dark hair fringe under helm rim + mouth line
  boxAt(Dark, [0.080, 0.028, 0.036], [0.016, -0.064, 1.146], [0.12, 0, 0.22], 0, 'oc_fringe');
  boxAt(Dark, [0.030, 0.016, 0.009], [0.004, -0.064, 1.070], [0.20, 0.10, 0], 0, 'oc_mouth');
  boxAt(Steel, [0.028, 0.034, 0.090], [0, -0.064, 1.140], null, 0, 'oc_nasal');
  shapeAt(Steel, [0.158, 0.172, 0.092], [0, 0.038, 1.167], null, dTaperTop(0.78, 0.82), 0.026, 'oc_helm');
  ringLoft(Gold, [
    { z: 1.132, rx: 0.087, ry: 0.094, cy: 0.038 },
    { z: 1.151, rx: 0.085, ry: 0.092, cy: 0.038 },
  ], 6, false, 'oc_helm_band');
  shapeAt(Red, [0.056, 0.120, 0.066], [0, 0.070, 1.142], [-0.64, 0, 0], null, 0, 'oc_plume1');
  shapeAt(Red, [0.054, 0.130, 0.060], [0, 0.148, 1.132], [-1.00, 0, 0], null, 0, 'oc_plume2');
  shapeAt(Red, [0.048, 0.130, 0.056], [0, 0.214, 1.098], [-1.20, 0, 0], null, 0, 'oc_plume3');
  boxAt(Gold, [0.036, 0.036, 0.022], [0, 0.030, 1.198], null, 0, 'oc_plume_clasp');

  // ---- billowing pleated travel cloak ----
  clothPanel(Red, [
    { C: [0.000, 0.150, 1.048], W: [1.00, 0.00, 0], hw: 0.170, A: 0.008, B: 0.004 },
    { C: [0.020, 0.205, 0.998], W: [0.99, -0.10, 0], hw: 0.195, A: 0.028, B: 0.012 },
    { C: [0.062, 0.254, 0.910], W: [0.96, -0.22, 0], hw: 0.222, A: 0.042, B: 0.016 },
    { C: [0.126, 0.310, 0.700], W: [0.92, -0.29, 0], hw: 0.236, A: 0.050, B: 0.018, hemDrop: -0.040 },
  ], 6, 0.016, 'oc_cloak');

  // ---- couched travel lance: wooden shaft, steel head, gold vamplate/collars, swallowtail pennon ----
  limb(Leather, lButt, lBase, 0.020, 0.018, 6, 'oc_lance_shaft');
  limb(Steel, lBase, lTip, 0.046, 0.004, 6, 'oc_lance_tip');
  limb(Dark, lAt(0.595), lAt(0.735), 0.025, 0.025, 4, 'oc_lance_grip');
  limb(Gold, lAt(0.745), lAt(0.745 + 0.034 / lLen), 0.062, 0.040, 8, 'oc_lance_vamplate');
  limb(Gold, lAt(0.830), lAt(0.830 + 0.024 / lLen), 0.028, 0.026, 4, 'oc_lance_collar');
  limb(Gold, lAt(0.0), lAt(0.045 / lLen), 0.028, 0.022, 4, 'oc_lance_butt');
  const pA = lAt(0.85);
  ribbon(Red, [
    pA, [pA[0] - 0.020, pA[1] + 0.070, pA[2] + 0.000], [pA[0] - 0.030, pA[1] + 0.130, pA[2] - 0.060], [pA[0] - 0.022, pA[1] + 0.165, pA[2] - 0.135],
  ], [0.026, 0.048, 0.042, 0.016], 0.010, [0.85, 0.45, 0.25], 'oc_pennon_a');
  ribbon(Red, [
    pA, [pA[0] - 0.012, pA[1] + 0.050, pA[2] - 0.050], [pA[0] - 0.016, pA[1] + 0.085, pA[2] - 0.135],
  ], [0.024, 0.042, 0.014], 0.009, [0.85, 0.45, 0.25], 'oc_pennon_b');
}

// ---------------------------------------------------------------------------
// QA stage, export with validation, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 24;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 480;
  C.scene.render.resolution_y = 480;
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
  const triByMat = {};
  for (const lt of mesh.loop_triangles) {
    const mn = matList[lt.material_index] || '?';
    triByMat[mn] = (triByMat[mn] || 0) + 1;
  }
  const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
  for (const v of mesh.vertices) {
    const c = [v.co.x, v.co.y, v.co.z];
    for (let k = 0; k < 3; k++) {
      if (c[k] < mn[k]) mn[k] = c[k];
      if (c[k] > mx[k]) mx[k] = c[k];
    }
  }
  const height = mx[2] - mn[2];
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
  if (violations.length) {
    const dbg = `tris=${tris} byMat=${JSON.stringify(triByMat)} bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`;
    throw new Error(`${name}: ${violations.join('; ')} | ${dbg}`);
  }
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
    triByMat,
    height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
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
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `mini_${key} - Iteration QA (Wave 2)`,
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
  { key: 'brigand_1', name: 'mini_brigand_1', fn: buildBrigand1, zmin: [0.92, 1.08] },
  { key: 'cavalier_1', name: 'mini_cavalier_1', fn: buildCavalier1, zmin: [1.10, 1.22] },
];

const P = (typeof params !== 'undefined' && params) ? params : {};
const FAST = !!P.fast;
const ONLY = P.only ? String(P.only) : null;

if (P.primTest) {
  await ba.session.reset({});
  const m = D.materials.new('T');
  m.use_nodes = true;
  const res = {};
  const measure = (label, fn) => {
    parts = [];
    fn();
    const ob = parts[parts.length - 1];
    ob.data.calc_loop_triangles();
    res[label] = ob.data.loop_triangles.length;
    for (const p of parts) D.objects.remove(p, { do_unlink: true });
    parts = [];
  };
  measure('box0', () => boxAt(m, [1, 1, 1], [0, 0, 0], null, 0, 'a'));
  measure('boxBevel', () => boxAt(m, [1, 1, 1], [0, 0, 0], null, 0.02, 'a'));
  measure('shapeBevel', () => shapeAt(m, [1, 1, 1], [0, 0, 0], null, dTaperTop(0.8, 0.8), 0.02, 'a'));
  measure('ico1', () => icoAt(m, [1, 1, 1], [0, 0, 0], null, 1, 'a'));
  measure('ico2', () => icoAt(m, [1, 1, 1], [0, 0, 0], null, 2, 'a'));
  measure('limb4', () => limb(m, [0, 0, 0], [0, 0, 1], 0.5, 0.1, 4, 'a'));
  measure('limb5', () => limb(m, [0, 0, 0], [0, 0, 1], 0.5, 0.1, 5, 'a'));
  measure('limb6', () => limb(m, [0, 0, 0], [0, 0, 1], 0.5, 0.1, 6, 'a'));
  measure('limb8', () => limb(m, [0, 0, 0], [0, 0, 1], 0.5, 0.1, 8, 'a'));
  measure('ring8x3', () => ringLoft(m, [{ z: 0, rx: 1, ry: 1 }, { z: 1, rx: 1, ry: 1 }, { z: 2, rx: 1, ry: 1 }], 8, false, 'a'));
  measure('ring8x5', () => ringLoft(m, [{ z: 0, rx: 1, ry: 1 }, { z: 1, rx: 1, ry: 1 }, { z: 2, rx: 1, ry: 1 }, { z: 3, rx: 1, ry: 1 }, { z: 4, rx: 1, ry: 1 }], 8, false, 'a'));
  measure('extrude9b0', () => extrudePoly(m, [[0, 0], [1, 0], [1.1, 1], [0.5, 1.5], [-0.2, 1.2]], 0.2, null, 0, 'a'));
  measure('extrude9bevel', () => extrudePoly(m, [[0, 0], [1, 0], [1.1, 1], [0.5, 1.5], [-0.2, 1.2]], 0.2, null, 0.01, 'a'));
  measure('extrude12bevel', () => extrudePoly(m, [[0, 0], [0.4, 0], [0.8, 0.1], [1.0, 0.4], [1.0, 0.7], [0.9, 1.0], [0.7, 1.3], [0.4, 1.5], [0.1, 1.45], [0.05, 1.2], [0.2, 0.9], [0.1, 0.5]], 0.2, null, 0.008, 'a'));
  measure('tube3x4', () => tubePolyline(m, [[0, 0, 0], [0, 0, 1], [0.2, 0, 2]], 0.1, 4, [0, 1, 0], 'a'));
  measure('tube4x4', () => tubePolyline(m, [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0.1, 0, 3]], 0.1, 4, [0, 1, 0], 'a'));
  measure('tube5x5', () => tubePolyline(m, [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0.1, 0, 3], [0.2, 0, 4]], 0.1, 5, [0, 1, 0], 'a'));
  measure('ribbon4', () => ribbon(m, [[0, 0, 0], [0, 0.2, -0.3], [0, 0.3, -0.6], [0, 0.3, -0.9]], [0.1, 0.1, 0.1, 0.1], 0.02, [1, 0, 0], 'a'));
  measure('cloth4x7', () => clothPanel(m, [
    { C: [0, 0, 1], W: [1, 0, 0], hw: 0.2, A: 0.01, B: 0.0 },
    { C: [0, 0.1, 0.8], W: [1, 0, 0], hw: 0.2, A: 0.02, B: 0.01 },
    { C: [0, 0.15, 0.5], W: [1, 0, 0], hw: 0.22, A: 0.03, B: 0.01 },
    { C: [0, 0.2, 0.2], W: [1, 0, 0], hw: 0.24, A: 0.04, B: 0.01 },
  ], 7, 0.02, 'a'));
  return res;
}

await buildStage();
const results = [];
for (const b of BUILDERS) {
  if (ONLY && b.key !== ONLY) continue;
  parts = [];
  b.fn();
  const partCount = parts.length;
  const stats = await finalizeAndExport(b.name, b, !FAST);
  let sheet = { skipped: true };
  if (!FAST && !P.noRender) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.name,
    parts: partCount,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    triByMat: stats.triByMat,
    height: stats.height,
    bounds: stats.bounds,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
  cleanupMini();
}

return { fast: FAST, minis: results };
