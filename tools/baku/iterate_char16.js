// Baku Psychoscript (Wave 2 detail/uniqueness pass, group char16):
//   mini_garrison_captain.glb — "Captain Halen", veteran citadel commander
//   mini_citadel_warden.glb   — "Warden Dori", grand dwarf fortress warden
//
// Single joined multi-material GLB each (<=2800 tris, <=7 Principled BSDF mats,
// faces -Y, feet at Z=0, footprint within +-0.42, infantry height 0.92-1.08).
// Exports only the two owned GLBs and renders 4-angle QA sheets to
// /tmp/baku_qa/iterate_<key>.png. Throws (rolling back the scene) on any
// contract violation.
//
// Run (wrapped in the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-char16"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_char16.js
//   '
//
// Outputs:
//   assets/models/units/mini_garrison_captain.glb
//   assets/models/units/mini_citadel_warden.glb
//   /tmp/baku_qa/iterate_garrison_captain.png
//   /tmp/baku_qa/iterate_citadel_warden.png

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

let miniMats = [];
let parts = [];
let cpBase = 0;
let cpLog = [];

// ---------------------------------------------------------------------------
// Materials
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

// ---------------------------------------------------------------------------
// Geometry helpers — every part is baked into world space with an identity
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

function lerp3(a, b, t) {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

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

// Deformed unit cube stretched to `size`, rotated and positioned.
function shapeAt(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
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

// Faced disc in a local frame M: circular slab along local +Y from y0 to y1.
function discLocal(mat, M, y0, y1, r, sides, name, r2) {
  return limb(mat, tf(M, 0, y0, 0), tf(M, 0, y1, 0), r, r2 ?? r, sides, name);
}

// Regular polygon in local XZ plane (rx, rz radii).
function polyPts(n, rx, rz, rot) {
  const out = [];
  for (let i = 0; i < n; i++) {
    const a = (2 * Math.PI * i) / n + (rot || 0);
    out.push([Math.cos(a) * rx, Math.sin(a) * rz]);
  }
  return out;
}

// Star polygon in local XZ plane with `points` tips.
function starPts(points, rOut, rIn, rot) {
  const out = [];
  for (let i = 0; i < points * 2; i++) {
    const a = (Math.PI * i) / points + (rot || 0);
    const r = i % 2 === 0 ? rOut : rIn;
    out.push([Math.cos(a) * r, Math.sin(a) * r]);
  }
  return out;
}

// Thick cloth shell from a (u,v) -> [x,y,z] surface, u in [-1,1], v in [0,1].
// Winding: outer surface faces +Y (character's back), inner faces the body.
function capeShell(mat, opts, name) {
  const nu = opts.nu, nv = opts.nv, ht = opts.halfThick;
  const cols = nu + 1, rows = nv + 1;
  const P = [];
  for (let j = 0; j < rows; j++) {
    for (let i = 0; i < cols; i++) {
      P.push(opts.point(-1 + (2 * i) / nu, j / nv));
    }
  }
  const idx = (i, j) => j * cols + i;
  const verts = [];
  for (let j = 0; j < rows; j++) {
    for (let i = 0; i < cols; i++) {
      const p = P[idx(i, j)];
      const pu = P[idx(Math.min(cols - 1, i + 1), j)];
      const um = P[idx(Math.max(0, i - 1), j)];
      const pv = P[idx(i, Math.min(rows - 1, j + 1))];
      const vm = P[idx(i, Math.max(0, j - 1))];
      const du = [pu[0] - um[0], pu[1] - um[1], pu[2] - um[2]];
      const dv = [pv[0] - vm[0], pv[1] - vm[1], pv[2] - vm[2]];
      let n = [du[1] * dv[2] - du[2] * dv[1], du[2] * dv[0] - du[0] * dv[2], du[0] * dv[1] - du[1] * dv[0]];
      const nl = Math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]) || 1;
      n = [n[0] / nl, n[1] / nl, n[2] / nl];
      // outer normal points toward +Y (outside of the back cape)
      if (n[1] < 0) n = [-n[0], -n[1], -n[2]];
      verts.push([p[0] + n[0] * ht, p[1] + n[1] * ht, p[2] + n[2] * ht]);
      verts.push([p[0] - n[0] * ht, p[1] - n[1] * ht, p[2] - n[2] * ht]);
    }
  }
  const o = (i, j) => idx(i, j) * 2;
  const q = (i, j) => idx(i, j) * 2 + 1;
  const faces = [];
  for (let j = 0; j < nv; j++) {
    for (let i = 0; i < nu; i++) {
      faces.push([o(i, j), o(i + 1, j), o(i + 1, j + 1), o(i, j + 1)]);
      faces.push([q(i, j), q(i, j + 1), q(i + 1, j + 1), q(i + 1, j)]);
    }
  }
  for (let i = 0; i < nu; i++) {
    // top edge (j=0) faces +Z ; bottom edge (j=nv) faces -Z
    faces.push([o(i, 0), q(i, 0), q(i + 1, 0), o(i + 1, 0)]);
    faces.push([o(i, nv), o(i + 1, nv), q(i + 1, nv), q(i, nv)]);
  }
  for (let j = 0; j < nv; j++) {
    // left edge (i=0) faces -X ; right edge (i=nu) faces +X
    faces.push([o(0, j), o(0, j + 1), q(0, j + 1), q(0, j)]);
    faces.push([o(nu, j), q(nu, j), q(nu, j + 1), o(nu, j + 1)]);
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
// Triangle accounting checkpoints (diagnostics only)
// ---------------------------------------------------------------------------

function runningTris() {
  let t = 0;
  for (const p of parts) {
    p.data.calc_loop_triangles();
    t += p.data.loop_triangles.length;
  }
  return t;
}

function checkpoint(label) {
  const t = runningTris();
  cpLog.push({ label, total: t, delta: t - cpBase });
  cpBase = t;
}

// ===========================================================================
// 1. mini_garrison_captain — "Captain Halen", veteran citadel commander
//    Layered blue-steel/bronze plate (plastron, gorget, tassets, engraved
//    bronze trim & rivets), fur-mantled sweeping crimson cape with folds,
//    crested open helm + sweeping plume + grey-bearded face, ornate
//    broadsword, blue/bronze sunburst round shield.
// ===========================================================================

function buildGarrisonCaptain() {
  cpBase = 0; cpLog = [];
  const Steel = makeMat('HalenBlueSteel', '#5878a8', 0.34, 0.80);
  const SteelLt = makeMat('HalenBurnishedSteel', '#ccd7e3', 0.24, 0.88);
  const Bronze = makeMat('HalenBronzeTrim', '#c9933f', 0.30, 0.80);
  const Blue = makeMat('HalenRoyalBlue', '#26417f', 0.70, 0.0);
  const Crimson = makeMat('HalenCrimson', '#a8202e', 0.66, 0.03);
  const Skin = makeMat('HalenSkin', '#d9a27a', 0.64, 0.0);
  const Fur = makeMat('HalenSilverFur', '#b3a592', 0.86, 0.0);

  // ---- legs: armored sabatons, greaves, knee cops, blue cuisses ----
  const legs = [
    { sx: 1, x: 0.124, y: -0.072, yaw: 0.10 },
    { sx: -1, x: -0.130, y: -0.008, yaw: -0.16 },
  ];
  for (const L of legs) {
    const sx = L.sx;
    shapeAt(Steel, [0.148, 0.235, 0.110], [L.x, L.y, 0.055], [0, 0, L.yaw], dTaperBot(0.88, 0.90), 0.024, 'hc_boot');
    shapeAt(SteelLt, [0.130, 0.095, 0.078], [L.x + sx * 0.010, L.y - 0.118, 0.044], [-0.10, 0, L.yaw], dTaperBot(0.86, 0.80), 0.0, 'hc_toecap');
    limb(Steel, [L.x, L.y + 0.014, 0.300], [L.x, L.y + 0.006, 0.100], 0.072, 0.058, 8, 'hc_greave');
    icoAt(SteelLt, [0.070, 0.064, 0.060], [L.x, L.y - 0.052, 0.305], null, 1, 'hc_knee');
    limb(Bronze, [L.x, L.y - 0.098, 0.305], [L.x, L.y - 0.132, 0.305], 0.032, 0.008, 4, 'hc_knee_stud');
    limb(Blue, [L.x - sx * 0.010, -0.005, 0.490], [L.x, L.y + 0.020, 0.305], 0.088, 0.070, 8, 'hc_thigh');
  }
  checkpoint('legs');

  // ---- fauld, layered tassets, royal-blue tabard, crimson sash + sun buckle ----
  ringLoft(Steel, [
    { z: 0.430, rx: 0.212, ry: 0.165 },
    { z: 0.492, rx: 0.200, ry: 0.154 },
    { z: 0.556, rx: 0.180, ry: 0.138 },
  ], 10, false, 'hc_fauld');
  ringLoft(Bronze, [
    { z: 0.418, rx: 0.216, ry: 0.169 },
    { z: 0.452, rx: 0.211, ry: 0.164 },
  ], 10, false, 'hc_fauld_hem');
  for (const sx of [-1, 1]) {
    // front tasset (pointed plate with bronze edge trim)
    const TM = TRS([sx * 0.118, -0.150, 0.462], [-0.16, 0, -sx * 0.20], null);
    extrudePoly(Steel, [[-0.056, 0.070], [0.056, 0.070], [0.048, -0.045], [0.0, -0.090], [-0.048, -0.045]], 0.030, TM, 0, 'hc_tasset_front');
    extrudePoly(Bronze, [[-0.054, -0.034], [0.0, -0.082], [0.054, -0.034], [0.0, -0.050]], 0.022,
      TM.matmul(Matrix.Translation(Vector([0, -0.014, 0]))), 0, 'hc_tasset_edge');
    // side tasset
    const SMt = TRS([sx * 0.208, 0.0, 0.468], [0, 0, sx * (Math.PI / 2 - 0.15)], null);
    extrudePoly(Steel, [[-0.064, 0.072], [0.064, 0.072], [0.054, -0.045], [0.0, -0.088], [-0.054, -0.045]], 0.028, SMt, 0, 'hc_tasset_side');
    extrudePoly(Bronze, [[-0.058, -0.034], [0.0, -0.080], [0.058, -0.034], [0.0, -0.050]], 0.020,
      SMt.matmul(Matrix.Translation(Vector([0, -0.012, 0]))), 0, 'hc_tasset_side_edge');
  }
  // royal-blue front tabard with bronze chevron hem + sun diamond
  const tabM = TRS([0, -0.184, 0.440], [-0.13, 0, 0], null);
  extrudePoly(Blue, [[-0.060, 0.090], [0.060, 0.090], [0.068, -0.060], [0.0, -0.104], [-0.068, -0.060]], 0.024, tabM, 0, 'hc_tabard');
  extrudePoly(Bronze, [[-0.058, -0.062], [0.0, -0.100], [0.058, -0.062], [0.0, -0.080]], 0.018,
    tabM.matmul(Matrix.Translation(Vector([0, -0.016, 0]))), 0, 'hc_tabard_trim');
  boxAt(Bronze, [0.040, 0.016, 0.040], tf(tabM, [0, -0.015, 0.022]), [-0.13, Math.PI / 4, 0], 0.0, 'hc_tabard_sun');
  // crimson waist sash + sunburst buckle
  ringLoft(Crimson, [
    { z: 0.548, rx: 0.187, ry: 0.145 },
    { z: 0.600, rx: 0.187, ry: 0.145 },
  ], 10, false, 'hc_sash');
  extrudePoly(Bronze, starPts(4, 0.066, 0.030, Math.PI / 4), 0.032, TRS([0, -0.152, 0.575], null, null), 0, 'hc_buckle');
  checkpoint('fauld_tassets_tabard');

  // ---- cuirass + layered chevron plastron + sunburst medallion + gorget ----
  ringLoft(Steel, [
    { z: 0.575, rx: 0.180, ry: 0.135 },
    { z: 0.660, rx: 0.214, ry: 0.152 },
    { z: 0.748, rx: 0.226, ry: 0.154 },
    { z: 0.806, rx: 0.134, ry: 0.104 },
  ], 10, false, 'hc_cuirass');
  const pecM = TRS([0, -0.160, 0.700], [0.10, 0, 0], null);
  extrudePoly(SteelLt, [[-0.118, 0.085], [0.0, 0.105], [0.118, 0.085], [0.108, -0.010], [0.0, -0.078], [-0.108, -0.010]], 0.036, pecM, 0, 'hc_plastron');
  extrudePoly(Bronze, [[-0.100, -0.022], [0.0, -0.084], [0.100, -0.022], [0.086, -0.014], [0.0, -0.064], [-0.086, -0.014]], 0.022,
    pecM.matmul(Matrix.Translation(Vector([0, -0.014, 0]))), 0, 'hc_plastron_trim');
  // sunburst medallion on the plastron
  const medM = TRS([0, -0.190, 0.704], [0.10, 0, 0], null);
  extrudePoly(Bronze, starPts(8, 0.068, 0.030, 0), 0.024, medM, 0, 'hc_sun');
  icoAt(SteelLt, [0.030, 0.020, 0.030], tf(medM, [0, -0.016, 0]), null, 1, 'hc_sun_boss');
  icoAt(Crimson, [0.015, 0.012, 0.016], tf(medM, [0, -0.032, 0]), null, 1, 'hc_sun_gem');
  // layered gorget (bright plate over bronze collar trim) + front clasp
  ringLoft(SteelLt, [
    { z: 0.792, rx: 0.138, ry: 0.112 },
    { z: 0.826, rx: 0.124, ry: 0.102 },
    { z: 0.856, rx: 0.102, ry: 0.088 },
  ], 10, false, 'hc_gorget');
  ringLoft(Bronze, [
    { z: 0.778, rx: 0.148, ry: 0.121 },
    { z: 0.806, rx: 0.141, ry: 0.115 },
  ], 8, false, 'hc_gorget_trim');
  checkpoint('cuirass_gorget');

  // ---- fur mantle collar over the shoulders + bronze cape clasps ----
  ringLoft(Fur, [
    { z: 0.742, rx: 0.248, ry: 0.134, cy: 0.020 },
    { z: 0.790, rx: 0.234, ry: 0.126, cy: 0.018 },
    { z: 0.838, rx: 0.124, ry: 0.092, cy: 0.008 },
  ], 10, false, 'hc_fur_mantle');
  for (const sx of [-1, 1]) {
    icoAt(Bronze, [0.038, 0.028, 0.038], [sx * 0.150, -0.094, 0.795], null, 1, 'hc_clasp');
  }
  checkpoint('fur_mantle');

  // ---- layered blue-steel / bronze pauldrons (3 tiers) ----
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.205, 0.235, 0.135], [sx * 0.246, 0.0, 0.788], [0, sx * 0.24, 0], dTaperBot(0.82, 0.88), 0.034, 'hc_pauldron');
    boxAt(Bronze, [0.044, 0.228, 0.046], [sx * 0.252, 0.0, 0.854], [0, sx * 0.24, 0], 0.0, 'hc_pauldron_crest');
    shapeAt(SteelLt, [0.180, 0.226, 0.085], [sx * 0.300, 0.0, 0.722], [0, sx * 0.44, 0], dTaperBot(0.86, 0.90), 0.024, 'hc_pauldron_lame1');
    shapeAt(Steel, [0.150, 0.196, 0.068], [sx * 0.322, 0.0, 0.666], [0, sx * 0.50, 0], dTaperBot(0.88, 0.92), 0.0, 'hc_pauldron_lame2');
    boxAt(Bronze, [0.154, 0.200, 0.022], [sx * 0.324, 0.0, 0.640], [0, sx * 0.50, 0], 0.0, 'hc_pauldron_lame_trim');
    icoAt(Bronze, [0.028, 0.022, 0.028], [sx * 0.248, -0.100, 0.808], null, 1, 'hc_pauldron_stud');
  }
  checkpoint('pauldrons');

  // ---- right (-X) arm + ornate broadsword ----
  const Rsh = [-0.232, 0.0, 0.722];
  const Rel = [-0.272, -0.045, 0.600];
  const Rwr = [-0.262, -0.165, 0.625];
  limb(Steel, Rsh, Rel, 0.066, 0.054, 8, 'hc_uarm_r');
  icoAt(Bronze, [0.060, 0.060, 0.062], Rel, null, 1, 'hc_elbow_r');
  limb(SteelLt, Rel, Rwr, 0.058, 0.050, 8, 'hc_vambrace_r');
  limb(Bronze, [-0.265, -0.138, 0.619], [-0.263, -0.156, 0.623], 0.060, 0.058, 6, 'hc_cuff_r');
  icoAt(Steel, [0.052, 0.052, 0.054], [-0.262, -0.180, 0.640], null, 1, 'hc_hand_r');

  const handR = [-0.262, -0.184, 0.646];
  const sDir = new Vector([-0.10, -0.30, 0.95]).normalized();
  const gp = new Vector(handR[0], handR[1], handR[2]).add(sDir.mul(0.052));
  const SW = frameMatrix([gp.x, gp.y, gp.z], [sDir.x, sDir.y, sDir.z], [1, 0, 0]);
  // broadsword blade: flared ricasso, broad belly, strong taper to a long point
  diamondBlade(SteelLt, [
    { z: 0.016, hw: 0.048, ht: 0.016 },
    { z: 0.058, hw: 0.065, ht: 0.018 },
    { z: 0.105, hw: 0.060, ht: 0.015 },
    { z: 0.235, hw: 0.053, ht: 0.012 },
    { z: 0.320, hw: 0.038, ht: 0.009 },
    { z: 0.372, hw: 0.005, ht: 0.003 },
  ], SW, 'hc_blade');
  // ornate guard: bronze crossbar, upswept quillons, gem socket, wrap grip, ferrules, pommel
  boxWithM(Bronze, [0.196, 0.060, 0.044], SW, 0.0, 'hc_guard');
  for (const sx of [-1, 1]) {
    limb(Bronze, tf(SW, [sx * 0.094, 0, -0.002]), tf(SW, [sx * 0.126, 0, 0.040]), 0.026, 0.010, 6, 'hc_quillon');
  }
  icoWithM(Bronze, [0.042, 0.026, 0.048], SW.matmul(Matrix.Translation(Vector([0, -0.026, 0.0]))), 1, 'hc_guard_socket');
  icoWithM(Crimson, [0.020, 0.014, 0.024], SW.matmul(Matrix.Translation(Vector([0, -0.044, 0.0]))), 1, 'hc_guard_gem');
  limb(Crimson, tf(SW, [0, 0, -0.022]), tf(SW, [0, 0, -0.112]), 0.026, 0.024, 6, 'hc_grip');
  limb(Bronze, tf(SW, [0, 0, -0.030]), tf(SW, [0, 0, -0.050]), 0.031, 0.031, 6, 'hc_ferrule');
  icoWithM(Bronze, [0.040, 0.038, 0.048], SW.matmul(Matrix.Translation(Vector([0, 0, -0.130]))), 1, 'hc_pommel');
  checkpoint('sword_arm');

  // ---- left (+X) arm + sunburst round shield ----
  const Lsh = [0.232, 0.0, 0.722];
  const Lel = [0.285, -0.045, 0.605];
  const Lwr = [0.236, -0.162, 0.600];
  limb(Steel, Lsh, Lel, 0.066, 0.054, 8, 'hc_uarm_l');
  icoAt(Bronze, [0.060, 0.060, 0.062], Lel, null, 1, 'hc_elbow_l');
  limb(SteelLt, Lel, Lwr, 0.058, 0.050, 8, 'hc_vambrace_l');
  limb(Bronze, [0.256, -0.132, 0.602], [0.244, -0.150, 0.600], 0.060, 0.058, 6, 'hc_cuff_l');
  icoAt(Steel, [0.048, 0.048, 0.050], [0.228, -0.176, 0.598], null, 1, 'hc_hand_l');

  const SHM = TRS([0.214, -0.228, 0.590], [0.05, 0, 0.14], null);
  const localSH = (loc) => SHM.matmul(Matrix.Translation(Vector(loc)));
  discLocal(Bronze, SHM, -0.030, 0.026, 0.196, 10, 'hc_shield_rim');
  discLocal(SteelLt, SHM, -0.040, -0.018, 0.170, 10, 'hc_shield_ring');
  discLocal(Blue, SHM, -0.048, -0.030, 0.152, 10, 'hc_shield_face');
  // raised bronze sunburst + layered boss + crimson gem
  extrudePoly(Bronze, starPts(8, 0.130, 0.054, 0), 0.022, localSH([0, -0.060, 0]), 0, 'hc_shield_sun');
  icoWithM(Bronze, [0.052, 0.034, 0.052], localSH([0, -0.072, 0]), 1, 'hc_shield_boss');
  icoWithM(Crimson, [0.022, 0.016, 0.022], localSH([0, -0.100, 0]), 1, 'hc_shield_gem');
  // bright pyramid studs ringing the bronze rim
  for (let i = 0; i < 4; i++) {
    const a = (Math.PI * 2 * i) / 4 + Math.PI / 4;
    const cx = Math.cos(a) * 0.180, cz = Math.sin(a) * 0.180;
    limb(SteelLt, tf(SHM, [cx, -0.028, cz]), tf(SHM, [cx, -0.052, cz]), 0.021, 0.007, 4, 'hc_shield_stud');
  }
  checkpoint('shield_arm');

  // ---- sweeping crimson cape with folds + bronze hem trim ----
  const capPoint = (u, v) => {
    const hw = 0.188 + 0.118 * Math.pow(v, 0.85);
    const x = 0.012 + 0.050 * v * v + 0.020 * u * v + u * hw;
    let y = 0.098 + 0.212 * Math.pow(v, 1.12);
    y += 0.034 * Math.sin(u * Math.PI * 2.5 + 0.4) * Math.pow(v, 0.62);
    y += 0.016 * Math.cos(u * Math.PI * 1.5) * v;
    let z = 0.808 - 0.665 * Math.pow(v, 0.96);
    z += 0.030 * Math.cos(u * Math.PI * 3.0) * v;
    z -= 0.040 * u * v;
    return [x, y, z];
  };
  capeShell(Crimson, { nu: 6, nv: 4, halfThick: 0.013, point: capPoint }, 'hc_cape');
  const hemU = [-1.0, -0.62, -0.22, 0.18, 0.58, 1.0];
  const hemC = hemU.map((u) => {
    const p = capPoint(u, 1.0);
    return [p[0], p[1] + 0.010, p[2]];
  });
  ribbon(Bronze, hemC, hemU.map(() => 0.022), 0.010, [0, 0, 1], 'hc_cape_hem');
  checkpoint('cape');

  // ---- head: grey-bearded veteran face, crested open helm + sweeping plume ----
  limb(Skin, [0, -0.004, 0.800], [0, -0.012, 0.860], 0.055, 0.050, 6, 'hc_neck');
  icoAt(Skin, [0.110, 0.106, 0.116], [0, -0.014, 0.900], null, 2, 'hc_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Blue, [0.017, 0.012, 0.020], [sx * 0.043, -0.112, 0.910], null, 1, 'hc_eye');
    boxAt(Fur, [0.058, 0.020, 0.021], [sx * 0.045, -0.115, 0.930], [0, -sx * 0.22, sx * 0.06], 0.0, 'hc_brow');
  }
  icoAt(Skin, [0.023, 0.029, 0.027], [0, -0.124, 0.894], null, 1, 'hc_nose');
  for (const sx of [-1, 1]) {
    boxAt(Fur, [0.066, 0.026, 0.024], [sx * 0.036, -0.114, 0.872], [0, sx * 0.22, sx * 0.24], 0.0, 'hc_mustache');
    icoAt(Fur, [0.030, 0.036, 0.052], [sx * 0.082, -0.078, 0.866], null, 1, 'hc_beard_jaw');
  }
  limb(Fur, [0, -0.090, 0.862], [0, -0.112, 0.788], 0.070, 0.022, 6, 'hc_beard');
  limb(Bronze, [0, -0.102, 0.814], [0, -0.105, 0.828], 0.040, 0.040, 6, 'hc_beard_ring');
  // helm dome + engraved bronze brow band (octagonal facets)
  ringLoft(Steel, [
    { z: 0.944, rx: 0.136, ry: 0.132, cy: 0.006 },
    { z: 0.986, rx: 0.125, ry: 0.121, cy: 0.006 },
    { z: 1.014, rx: 0.082, ry: 0.079, cy: 0.006 },
    { z: 1.028, rx: 0.030, ry: 0.030, cy: 0.006 },
  ], 8, false, 'hc_helm_dome');
  ringLoft(Bronze, [
    { z: 0.932, rx: 0.141, ry: 0.138, cy: 0.006 },
    { z: 0.962, rx: 0.142, ry: 0.139, cy: 0.006 },
  ], 8, false, 'hc_helm_band');
  for (const sx of [-1, 1]) {
    shapeAt(Steel, [0.034, 0.110, 0.122], [sx * 0.120, -0.036, 0.898], [0.04, -sx * 0.06, sx * 0.05], dTaperBot(0.9, 0.82), 0.0, 'hc_cheek_guard');
  }
  boxAt(Bronze, [0.026, 0.030, 0.082], [0, -0.134, 0.922], [0.10, 0, 0], 0.0, 'hc_nasal');
  icoAt(Crimson, [0.024, 0.018, 0.030], [0, -0.136, 0.966], null, 1, 'hc_helm_gem');
  // raised bronze crest fin running front-to-back over the dome
  const crestPts = [
    [-0.100, 1.000], [-0.072, 1.040], [-0.020, 1.050], [0.045, 1.044],
    [0.100, 1.020], [0.140, 0.985], [0.100, 0.998], [0.050, 1.014],
    [-0.010, 1.018], [-0.060, 1.006],
  ];
  extrudePoly(Bronze, crestPts, 0.034, TRS([0, 0, 0], [0, 0, Math.PI / 2], null), 0, 'hc_crest');
  // sweeping crimson plume
  ribbon(Crimson, [
    [0, -0.010, 1.030], [0, 0.055, 1.044], [0, 0.130, 1.012],
    [0, 0.205, 0.945], [0, 0.275, 0.845],
  ], [0.040, 0.058, 0.070, 0.064, 0.038], 0.015, [1, 0, 0], 'hc_plume');
  checkpoint('head_helm');
}

// ===========================================================================
// 2. mini_citadel_warden — "Warden Dori", grand dwarf fortress warden
//    Stocky layered stone-grey/bronze plate (banded fauld, side tassets,
//    layered pauldrons), dark short cape + front tabard with bronze trim,
//    horned helm with engraved band, twin braided ginger beard with bronze
//    rings/beads, intricate crenellated tower shield (bronze cross + tower +
//    rivets), massive bronze-capped rune war hammer.
// ===========================================================================

function buildCitadelWarden() {
  cpBase = 0; cpLog = [];
  const Stone = makeMat('DoriStoneSteel', '#68727f', 0.46, 0.72);
  const Bright = makeMat('DoriBrightSteel', '#b8c3cf', 0.30, 0.86);
  const Bronze = makeMat('DoriBronze', '#c18b3b', 0.34, 0.78);
  const Ginger = makeMat('DoriGingerBeard', '#aa4c24', 0.72, 0.0);
  const Skin = makeMat('DoriRuddySkin', '#e2ad86', 0.66, 0.0);
  const Dark = makeMat('DoriDarkIronCloth', '#3b2f2a', 0.80, 0.05);
  const Horn = makeMat('DoriHorn', '#d9cdb2', 0.55, 0.05);

  // ---- heavy sabatons, bright greaves, knee cops, short dark legs ----
  for (const sx of [-1, 1]) {
    shapeAt(Stone, [0.188, 0.255, 0.125], [sx * 0.142, -0.040, 0.0625], [0, 0, sx * 0.06], dTaperBot(0.90, 0.92), 0.030, 'dw_boot');
    shapeAt(Bright, [0.152, 0.092, 0.086], [sx * 0.142, -0.140, 0.046], [-0.06, 0, sx * 0.06], dTaperBot(0.86, 0.82), 0.0, 'dw_toe');
    limb(Bright, [sx * 0.138, -0.005, 0.335], [sx * 0.140, -0.032, 0.110], 0.090, 0.078, 8, 'dw_greave');
    icoAt(Stone, [0.086, 0.080, 0.068], [sx * 0.138, -0.068, 0.335], null, 1, 'dw_knee');
    limb(Bronze, [sx * 0.138, -0.132, 0.335], [sx * 0.138, -0.166, 0.335], 0.032, 0.008, 4, 'dw_knee_stud');
    limb(Dark, [sx * 0.112, 0.010, 0.500], [sx * 0.138, 0.0, 0.335], 0.102, 0.090, 6, 'dw_thigh');
  }
  checkpoint('legs');

  // ---- wide banded fauld + hem + front tabard + side tassets + belt/buckle ----
  ringLoft(Stone, [
    { z: 0.315, rx: 0.252, ry: 0.194 },
    { z: 0.405, rx: 0.236, ry: 0.180 },
    { z: 0.560, rx: 0.194, ry: 0.150 },
  ], 10, false, 'dw_fauld');
  ringLoft(Bronze, [
    { z: 0.302, rx: 0.258, ry: 0.200 },
    { z: 0.340, rx: 0.251, ry: 0.193 },
  ], 10, false, 'dw_fauld_hem');
  // dark front tabard with bronze chevron trim, stripe and boss
  const tabM = TRS([0, -0.190, 0.445], [-0.10, 0, 0], null);
  extrudePoly(Dark, [[-0.064, 0.095], [0.064, 0.095], [0.072, -0.070], [0.0, -0.125], [-0.072, -0.070]], 0.022, tabM, 0, 'dw_tabard');
  extrudePoly(Bronze, [[-0.060, -0.070], [0.0, -0.118], [0.060, -0.070], [0.0, -0.092]], 0.016,
    tabM.matmul(Matrix.Translation(Vector([0, -0.014, 0]))), 0, 'dw_tabard_trim');
  icoWithM(Bronze, [0.036, 0.020, 0.042], tabM.matmul(Matrix.Translation(Vector([0, -0.016, 0.022]))), 1, 'dw_tabard_boss');
  // bright side tassets with bronze edges
  for (const sx of [-1, 1]) {
    const TM = TRS([sx * 0.236, 0.0, 0.455], [0, 0, sx * (Math.PI / 2 - 0.10)], null);
    extrudePoly(Bright, [[-0.080, 0.075], [0.080, 0.075], [0.066, -0.050], [0.0, -0.098], [-0.066, -0.050]], 0.028, TM, 0, 'dw_tasset_side');
    extrudePoly(Bronze, [[-0.070, -0.040], [0.0, -0.090], [0.070, -0.040], [0.048, -0.034], [0.0, -0.070], [-0.048, -0.034]], 0.020,
      TM.matmul(Matrix.Translation(Vector([0, -0.012, 0]))), 0, 'dw_tasset_edge');
  }
  // dark belt + octagonal bronze buckle + bright stud
  ringLoft(Dark, [
    { z: 0.552, rx: 0.200, ry: 0.156 },
    { z: 0.602, rx: 0.202, ry: 0.158 },
  ], 8, false, 'dw_belt');
  extrudePoly(Bronze, polyPts(8, 0.058, 0.050, Math.PI / 8), 0.030, TRS([0, -0.156, 0.577], null, null), 0, 'dw_buckle');
  limb(Bright, [0, -0.170, 0.577], [0, -0.198, 0.577], 0.028, 0.006, 4, 'dw_buckle_stud');
  checkpoint('fauld_tabard_belt');

  // ---- barrel cuirass + bronze waist band + layered tower chest plate ----
  ringLoft(Stone, [
    { z: 0.580, rx: 0.196, ry: 0.152 },
    { z: 0.680, rx: 0.250, ry: 0.178 },
    { z: 0.800, rx: 0.158, ry: 0.120 },
  ], 10, false, 'dw_cuirass');
  ringLoft(Bronze, [
    { z: 0.598, rx: 0.217, ry: 0.164 },
    { z: 0.632, rx: 0.236, ry: 0.175 },
  ], 10, false, 'dw_waist_band');
  const chestM = TRS([0, -0.165, 0.712], [0.10, 0, 0], null);
  extrudePoly(Bright, [[-0.128, 0.070], [-0.070, 0.098], [0.070, 0.098], [0.128, 0.070], [0.108, -0.020], [0.0, -0.082], [-0.108, -0.020]], 0.040, chestM, 0, 'dw_chest_plate');
  // mini bronze keep emblem + rivets on chest plate
  extrudePoly(Bronze, [
    [-0.036, -0.034], [0.036, -0.034], [0.040, 0.026], [0.040, 0.060],
    [0.014, 0.060], [0.014, 0.038], [-0.014, 0.038], [-0.014, 0.060],
    [-0.040, 0.060], [-0.040, 0.026],
  ], 0.018, chestM.matmul(Matrix.Translation(Vector([0, -0.028, 0.0]))), 0, 'dw_chest_keep');
  // layered gorget
  ringLoft(Bronze, [
    { z: 0.790, rx: 0.154, ry: 0.126 },
    { z: 0.850, rx: 0.110, ry: 0.094 },
  ], 10, false, 'dw_gorget');
  checkpoint('cuirass_gorget');

  // ---- short dark cape with folds + bronze hem trim ----
  const capPoint = (u, v) => {
    const hw = 0.215 + 0.095 * Math.pow(v, 0.85);
    const x = 0.010 * v + u * hw + 0.015 * u * v;
    let y = 0.108 + 0.128 * Math.pow(v, 1.10);
    y += 0.026 * Math.sin(u * Math.PI * 2.0 + 0.3) * Math.pow(v, 0.60);
    let z = 0.792 - 0.395 * v;
    z += 0.022 * Math.cos(u * Math.PI * 2.0) * v;
    return [x, y, z];
  };
  capeShell(Dark, { nu: 5, nv: 3, halfThick: 0.012, point: capPoint }, 'dw_cape');
  const hemU = [-1.0, -0.52, 0.0, 0.52, 1.0];
  const hemC = hemU.map((u) => {
    const p = capPoint(u, 1.0);
    return [p[0], p[1] + 0.010, p[2]];
  });
  ribbon(Bronze, hemC, hemU.map(() => 0.021), 0.009, [0, 0, 1], 'dw_cape_hem');
  checkpoint('cape');

  // ---- massive layered stone-grey / bright / bronze pauldrons ----
  for (const sx of [-1, 1]) {
    shapeAt(Stone, [0.200, 0.270, 0.135], [sx * 0.280, 0.0, 0.782], [0, sx * 0.28, 0], dTaperBot(0.84, 0.88), 0.034, 'dw_pauldron');
    boxAt(Bronze, [0.108, 0.170, 0.036], [sx * 0.272, 0.0, 0.850], [0, sx * 0.28, 0], 0.0, 'dw_pauldron_crest');
    shapeAt(Bright, [0.172, 0.234, 0.085], [sx * 0.312, 0.0, 0.712], [0, sx * 0.46, 0], dTaperBot(0.86, 0.90), 0.024, 'dw_pauldron_lame1');
    shapeAt(Stone, [0.138, 0.200, 0.068], [sx * 0.326, 0.0, 0.650], [0, sx * 0.52, 0], dTaperBot(0.88, 0.92), 0.0, 'dw_pauldron_lame2');
    boxAt(Bronze, [0.146, 0.206, 0.022], [sx * 0.328, 0.0, 0.622], [0, sx * 0.52, 0], 0.0, 'dw_pauldron_lame_trim');
    limb(Bronze, [sx * 0.284, -0.122, 0.790], [sx * 0.284, -0.156, 0.790], 0.030, 0.008, 4, 'dw_pauldron_stud');
  }
  checkpoint('pauldrons');

  // ---- left (+X) arm + intricate crenellated tower shield ----
  const Lsh = [0.292, 0.0, 0.742];
  const Lel = [0.338, -0.052, 0.638];
  limb(Stone, Lsh, Lel, 0.086, 0.074, 8, 'dw_uarm_l');
  icoAt(Bronze, [0.066, 0.062, 0.062], Lel, null, 1, 'dw_elbow_l');
  const Lwr = [0.262, -0.190, 0.628];
  limb(Bright, Lel, Lwr, 0.076, 0.062, 8, 'dw_vambrace_l');
  icoAt(Bronze, [0.064, 0.062, 0.064], [0.252, -0.205, 0.625], null, 1, 'dw_gauntlet_l');

  const SH = TRS([0.240, -0.232, 0.550], [0, 0, 0.10], null);
  const shLocal = (loc) => SH.matmul(TRS(loc, null, null));
  const framePts = [
    [-0.166, 0.235], [-0.166, 0.312], [-0.098, 0.312], [-0.098, 0.262],
    [-0.035, 0.262], [-0.035, 0.312], [0.035, 0.312], [0.035, 0.262],
    [0.098, 0.262], [0.098, 0.312], [0.166, 0.312], [0.166, 0.235],
    [0.155, -0.110], [0.0, -0.318], [-0.155, -0.110],
  ];
  extrudePoly(Bronze, framePts, 0.062, SH, 0, 'dw_shield_frame');
  // stone heater field seated inside the bronze battlements
  extrudePoly(Stone, [[-0.138, 0.230], [0.138, 0.230], [0.130, -0.088], [0.0, -0.272], [-0.130, -0.088]], 0.032, shLocal([0, -0.036, 0]), 0, 'dw_shield_field');
  extrudePoly(Bright, [[-0.109, 0.190], [0.109, 0.190], [0.101, -0.056], [0.0, -0.232], [-0.101, -0.056]], 0.020, shLocal([0, -0.062, 0]), 0, 'dw_shield_inner');
  // bronze cross bars
  boxWithM(Bronze, [0.046, 0.030, 0.300], shLocal([0, -0.078, 0.018]), 0, 'dw_shield_cross_v');
  boxWithM(Bronze, [0.180, 0.030, 0.046], shLocal([0, -0.078, 0.094]), 0, 'dw_shield_cross_h');
  // raised crenellated tower emblem with bright gate
  extrudePoly(Bronze, [
    [-0.052, -0.092], [0.052, -0.092], [0.060, 0.036], [0.060, 0.092],
    [0.020, 0.092], [0.020, 0.048], [-0.020, 0.048], [-0.020, 0.092],
    [-0.060, 0.092], [-0.060, 0.036],
  ], 0.024, shLocal([0, -0.094, 0.030]), 0, 'dw_shield_tower');
  boxWithM(Bright, [0.022, 0.016, 0.040], shLocal([0, -0.108, 0.000]), 0, 'dw_shield_gate');
  // raised pyramid rivets on the stone field
  for (const st of [[-0.122, 0.196], [0.122, 0.196], [-0.118, -0.030], [0.118, -0.030]]) {
    limb(Bronze, tf(SH, [st[0], -0.050, st[1]]), tf(SH, [st[0], -0.076, st[1]]), 0.021, 0.007, 4, 'dw_shield_rivet');
  }
  checkpoint('shield_arm');

  // ---- right (-X) arm + massive bronze-capped rune war hammer ----
  const Rsh = [-0.292, 0.0, 0.742];
  const Rel = [-0.340, -0.050, 0.640];
  limb(Stone, Rsh, Rel, 0.086, 0.074, 8, 'dw_uarm_r');
  icoAt(Bronze, [0.066, 0.062, 0.062], Rel, null, 1, 'dw_elbow_r');
  const Rwr = [-0.292, -0.200, 0.614];
  limb(Bright, Rel, Rwr, 0.076, 0.062, 8, 'dw_vambrace_r');
  icoAt(Bronze, [0.064, 0.062, 0.064], [-0.276, -0.220, 0.606], null, 1, 'dw_gauntlet_r');

  const hB = [-0.290, -0.138, 0.026];
  const hT = [-0.268, -0.250, 0.805];
  limb(Dark, hB, hT, 0.026, 0.030, 6, 'dw_haft');
  // bronze butt cap + haft bands
  limb(Bronze, lerp3(hB, hT, 0.0), lerp3(hB, hT, 0.105), 0.040, 0.036, 6, 'dw_butt_cap');
  limb(Bronze, lerp3(hB, hT, 0.275), lerp3(hB, hT, 0.315), 0.038, 0.038, 6, 'dw_band_lo');
  limb(Bronze, lerp3(hB, hT, 0.895), lerp3(hB, hT, 0.945), 0.043, 0.043, 6, 'dw_band_hi');
  // hammer head: bright core + flared bronze end caps + crest + top spike
  const H = [-0.264, -0.262, 0.858];
  shapeAt(Bright, [0.196, 0.200, 0.186], H, null, null, 0.0, 'dw_hammer_core');
  shapeAt(Bronze, [0.058, 0.246, 0.244], [H[0] - 0.113, H[1], H[2]], null, dTaperBot(0.94, 0.94), 0.020, 'dw_hammer_cap_l');
  shapeAt(Bronze, [0.058, 0.246, 0.244], [H[0] + 0.113, H[1], H[2]], null, dTaperTop(0.94, 0.94), 0.020, 'dw_hammer_cap_r');
  boxAt(Bronze, [0.078, 0.152, 0.046], [H[0], H[1], H[2] + 0.118], null, 0.0, 'dw_hammer_crest');
  limb(Bright, [H[0], H[1], 0.984], [H[0], H[1], 1.032], 0.028, 0.004, 5, 'dw_hammer_spike');
  // dark rune plaque + bronze rune strokes on the front face
  boxAt(Dark, [0.126, 0.024, 0.118], [H[0], H[1] - 0.104, H[2]], null, 0.0, 'dw_rune_plaque');
  boxAt(Bronze, [0.018, 0.018, 0.084], [H[0] - 0.028, H[1] - 0.118, H[2]], null, 0.0, 'dw_rune_1');
  boxAt(Bronze, [0.018, 0.018, 0.058], [H[0] + 0.018, H[1] - 0.118, H[2] + 0.020], [0, 0.62, 0], 0.0, 'dw_rune_2');
  boxAt(Bronze, [0.018, 0.018, 0.058], [H[0] + 0.020, H[1] - 0.118, H[2] - 0.018], [0, -0.62, 0], 0.0, 'dw_rune_3');
  checkpoint('hammer_arm');

  // ---- head: ruddy dwarf face, huge nose, twin braided ginger beard ----
  icoAt(Skin, [0.122, 0.114, 0.120], [0, -0.028, 0.878], null, 2, 'dw_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Dark, [0.022, 0.014, 0.024], [sx * 0.048, -0.131, 0.900], null, 1, 'dw_eye');
    boxAt(Ginger, [0.066, 0.024, 0.024], [sx * 0.049, -0.131, 0.920], [0, -sx * 0.24, sx * 0.12], 0.0, 'dw_brow');
  }
  icoAt(Skin, [0.028, 0.032, 0.027], [0, -0.146, 0.888], null, 1, 'dw_nose');
  for (const sx of [-1, 1]) {
    boxAt(Ginger, [0.080, 0.032, 0.026], [sx * 0.048, -0.146, 0.842], [0, sx * 0.38, sx * 0.20], 0.0, 'dw_mustache');
  }
  // jaw-hugging main beard mass + pointed centre (starts below the cheeks)
  limb(Ginger, [0, -0.074, 0.806], [0, -0.150, 0.752], 0.080, 0.066, 6, 'dw_beard');
  limb(Ginger, [0, -0.150, 0.756], [0, -0.136, 0.696], 0.056, 0.018, 5, 'dw_beard_tip');
  // twin braids with bronze rings + end beads
  for (const sx of [-1, 1]) {
    const bp = [
      [sx * 0.074, -0.114, 0.838], [sx * 0.090, -0.192, 0.780],
      [sx * 0.084, -0.226, 0.702], [sx * 0.076, -0.224, 0.618],
      [sx * 0.074, -0.204, 0.512],
    ];
    const br = [0.040, 0.054, 0.038, 0.048, 0.014];
    tubePolyline(Ginger, bp, br, 5, [0, 1, 0], 'dw_braid');
    // bronze ring 1 (between bulge 2 and 3)
    let d = new Vector(bp[2]).sub(new Vector(bp[1])).normalized();
    let c = lerp3(bp[1], bp[2], 0.38);
    limb(Bronze, [c[0] - d.x * 0.013, c[1] - d.y * 0.013, c[2] - d.z * 0.013], [c[0] + d.x * 0.013, c[1] + d.y * 0.013, c[2] + d.z * 0.013], 0.050, 0.050, 5, 'dw_braid_ring_hi');
    // bronze ring 2 (between bulge 4 and 5)
    d = new Vector(bp[4]).sub(new Vector(bp[3])).normalized();
    c = lerp3(bp[3], bp[4], 0.26);
    limb(Bronze, [c[0] - d.x * 0.012, c[1] - d.y * 0.012, c[2] - d.z * 0.012], [c[0] + d.x * 0.012, c[1] + d.y * 0.012, c[2] + d.z * 0.012], 0.043, 0.043, 5, 'dw_braid_ring_lo');
    // bronze end bead
    icoAt(Bronze, [0.028, 0.028, 0.032], [sx * 0.073, -0.201, 0.492], null, 1, 'dw_braid_bead');
  }
  checkpoint('head_beard');

  // ---- horned helm with engraved bronze band, nasal, crest & curled horns ----
  // stone aventail/neck guard closing the back and sides of the helm over the neck
  shapeAt(Stone, [0.200, 0.084, 0.170], [0, 0.082, 0.880], [-0.06, 0, 0], dTaperBot(0.86, 0.92), 0.0, 'dw_neck_guard');
  for (const sx of [-1, 1]) {
    shapeAt(Stone, [0.048, 0.135, 0.152], [sx * 0.102, 0.034, 0.880], [0, 0, -sx * 0.58], dTaperBot(0.9, 0.88), 0.0, 'dw_neck_flap');
  }
  ringLoft(Stone, [
    { z: 0.944, rx: 0.142, ry: 0.138, cy: -0.006 },
    { z: 0.988, rx: 0.112, ry: 0.108, cy: -0.006 },
    { z: 1.024, rx: 0.030, ry: 0.030, cy: -0.006 },
  ], 10, false, 'dw_helm_dome');
  ringLoft(Bronze, [
    { z: 0.930, rx: 0.148, ry: 0.143, cy: -0.006 },
    { z: 0.966, rx: 0.149, ry: 0.144, cy: -0.006 },
  ], 10, false, 'dw_helm_band');
  // engraved bright tiles around the band front
  for (const phi of [-0.92, -0.34, 0.34, 0.92]) {
    boxAt(Bright, [0.020, 0.018, 0.028], [0.149 * Math.sin(phi), -0.006 - 0.144 * Math.cos(phi), 0.948], [0, 0, phi], 0.0, 'dw_band_tile');
  }
  icoAt(Bronze, [0.034, 0.022, 0.040], [0, -0.150, 0.952], null, 1, 'dw_helm_keystone');
  boxAt(Bright, [0.028, 0.030, 0.052], [0, -0.161, 0.926], [0.10, 0, 0], 0.0, 'dw_nasal');
  for (const sx of [-1, 1]) {
    shapeAt(Stone, [0.030, 0.105, 0.105], [sx * 0.128, -0.042, 0.898], [0.04, 0, -sx * 0.05], dTaperBot(0.9, 0.8), 0.0, 'dw_cheek');
  }
  icoAt(Bronze, [0.036, 0.036, 0.030], [0, -0.006, 1.028], null, 1, 'dw_helm_finial');
  for (const sx of [-1, 1]) {
    const h0 = [sx * 0.132, -0.012, 0.948];
    const h1 = [sx * 0.198, -0.016, 0.950];
    const h2 = [sx * 0.228, -0.022, 0.996];
    const h3 = [sx * 0.190, -0.030, 1.042];
    limb(Horn, h0, h1, 0.056, 0.044, 6, 'dw_horn_a');
    limb(Horn, h1, h2, 0.044, 0.030, 6, 'dw_horn_b');
    limb(Horn, h2, h3, 0.030, 0.004, 6, 'dw_horn_c');
    limb(Bronze, [sx * 0.150, -0.013, 0.948], [sx * 0.168, -0.014, 0.948], 0.060, 0.058, 5, 'dw_horn_ring');
  }
  checkpoint('helm');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 24;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 500;
  C.scene.render.resolution_y = 500;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('MiniQaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'MiniQaGround';
  const gm = makeMat('MiniQaGroundMat', '#2c3440', 0.92, 0.0, null, null, false);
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
  addArea('MiniQaKey', [1.9, -2.5, 2.9], [0, 0, 0.5], 190, [1.0, 0.87, 0.72], 2.4);
  addArea('MiniQaFill', [-2.4, -1.4, 1.8], [0, 0, 0.5], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('MiniQaRim', [-1.5, 2.5, 2.4], [0, 0, 0.55], 150, [0.72, 0.84, 1.0], 1.6);
}

const SPECS = {
  garrison_captain: { height: [0.92, 1.08] },
  citadel_warden: { height: [0.92, 1.08] },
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
    for (let k = 0; k < 3; k++) {
      const c = k === 0 ? v.co.x : k === 1 ? v.co.y : v.co.z;
      if (c < mn[k]) mn[k] = c;
      if (c > mx[k]) mx[k] = c;
    }
  }
  const spec = SPECS[key];
  if (tris > 2800) {
    throw new Error(`${name}: over triangle budget (${tris}) parts: ${cpLog.map((c) => `${c.label}=${c.delta}`).join(', ')}`);
  }
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2]})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2]} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (${mn} .. ${mx})`);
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

async function renderSheet(key, zmax) {
  const s = zmax / 1.02;
  const tz = zmax * 0.5;
  const views = [
    { label: 'Hero 3/4', location: [1.04 * s, -2.04 * s, tz + 0.50 * s], target: [0, -0.02, tz], lens: 55 },
    { label: 'Front', location: [0, -2.28 * s, tz + 0.10 * s], target: [0, -0.02, tz], lens: 55 },
    { label: 'Rear', location: [-1.02 * s, 2.18 * s, tz + 0.44 * s], target: [0, 0.02, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.10 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `iterate ${key} - 4-Angle Cycles QA`,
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

function cleanupMini(ob) {
  try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
  const meshes = Array.from(D.meshes);
  for (const m of meshes) {
    if (m.users === 0) {
      try { D.meshes.remove(m); } catch (e) {}
    }
  }
  for (const m of miniMats) {
    try { D.materials.remove(m); } catch (e) {}
  }
  miniMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'garrison_captain', name: 'mini_garrison_captain', fn: buildGarrisonCaptain },
  { key: 'citadel_warden', name: 'mini_citadel_warden', fn: buildCitadelWarden },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  miniMats = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    bounds: stats.bounds,
    export: stats.export,
    checkpoints: cpLog,
    ob: stats.ob,
  });
  const sheet = await renderSheet(b.key, stats.bounds.max[2]);
  cleanupMini(stats.ob);
  results[results.length - 1].sheet = sheet;
  delete results[results.length - 1].ob;
}

return { minis: results };
