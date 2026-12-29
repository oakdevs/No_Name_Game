// Baku Psychoscript: Wave-2 detail/uniqueness iteration for 2 character minis:
//   - mini_wall_archer   ("Watchman Fenn")   -> assets/models/units/mini_wall_archer.glb
//   - mini_trial_sentinel ("Sentinel Kael")  -> assets/models/units/mini_trial_sentinel.glb
// Single joined multi-material GLB each, <=2800 tris, <=7 Principled materials,
// faces Blender -Y, feet at Z=0, footprint within +-0.42, height 0.92-1.08.
// QA: /tmp/baku_qa/iterate_<key>.png (4-angle contact sheet, 480px tiles).
//
// Run (wrapped in the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku; BA=~/.local/bin/ba;
//     trap "$BA --session ds-baku-iter-char17 session.shutdown >/dev/null 2>&1 || true" EXIT;
//     $BA --session ds-baku-iter-char17 script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_char17.js'

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';
const DO_RENDER = !((typeof params !== 'undefined') && params && params.render === false);

// ---------------------------------------------------------------------------
// Materials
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

// ---------------------------------------------------------------------------
// Geometry helpers (parts are baked into world space, identity transforms)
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

function lerp3(A, B, t) {
  return [A[0] + (B[0] - A[0]) * t, A[1] + (B[1] - A[1]) * t, A[2] + (B[2] - A[2]) * t];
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

// Band between two points along A->B (t1..t2), radii taper r1->r2.
function bandOn(mat, A, B, t1, t2, r1, r2, sides, name, opts) {
  return limb(mat, lerp3(A, B, t1), lerp3(A, B, t2), r1, r2, sides, name, opts);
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

// Cheap octahedron (8 tris) for studs/rivets/gems.
function octaWithM(mat, radii, M, name) {
  const rx = radii[0], ry = radii[1], rz = radii[2];
  const hex = [[-rx, 0, 0], [rx, 0, 0], [0, -ry, 0], [0, ry, 0], [0, 0, -rz], [0, 0, rz]];
  const v = hex.map((p) => tf(M, p));
  const faces = [];
  for (const sx of [0, 1]) for (const sy of [2, 3]) for (const sz of [4, 5]) faces.push([sx, sy, sz]);
  const me = D.meshes.new(name);
  me.from_pydata(v, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, false);
}

function octaAt(mat, radii, loc, rot, name) {
  return octaWithM(mat, radii, TRS(loc, rot, null), name);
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

// Closed thick sheet from a rows x cols grid of [x,y,z] points; thickness
// offset +-thick/2 along world Y (outer surface is +Y side).
function sheetSolid(mat, grid, thick, name, smooth) {
  const R = grid.length, Cn = grid[0].length;
  const h = thick / 2;
  const verts = [];
  for (let r = 0; r < R; r++) {
    for (let c = 0; c < Cn; c++) {
      const p = grid[r][c];
      verts.push([p[0], p[1] + h, p[2]]);
    }
  }
  for (let r = 0; r < R; r++) {
    for (let c = 0; c < Cn; c++) {
      const p = grid[r][c];
      verts.push([p[0], p[1] - h, p[2]]);
    }
  }
  const N = R * Cn;
  const ix = (r, c) => r * Cn + c;
  const faces = [];
  for (let r = 0; r < R - 1; r++) {
    for (let c = 0; c < Cn - 1; c++) {
      const a = ix(r, c), b = ix(r, c + 1), d = ix(r + 1, c + 1), e = ix(r + 1, c);
      faces.push([a, e, d, b]);
      faces.push([N + a, N + b, N + d, N + e]);
    }
  }
  for (let c = 0; c < Cn - 1; c++) {
    let a = ix(0, c), b = ix(0, c + 1);
    faces.push([a, b, N + b, N + a]);
    a = ix(R - 1, c); b = ix(R - 1, c + 1);
    faces.push([a, N + a, N + b, b]);
  }
  for (let r = 0; r < R - 1; r++) {
    let a = ix(r, 0), b = ix(r + 1, 0);
    faces.push([a, N + a, N + b, b]);
    a = ix(r, Cn - 1); b = ix(r + 1, Cn - 1);
    faces.push([a, b, N + b, N + a]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
}

// ===========================================================================
// 1. mini_wall_archer — "Watchman Fenn"
//    Citadel wall-watch archer: layered slate hood/cowl + folded long cloak,
//    steel pauldron, leather jerkin/straps/pouches, full beard, recurve
//    longbow with string + held arrow, quiver with varied fletching, brass
//    signal horn and glowing belt lantern.
// ===========================================================================

function buildWallArcher() {
  const Slate = makeMat('FennSlateHood', '#465873', 0.82, 0.0);
  const Blue = makeMat('FennWatchBlue', '#2b6c9b', 0.70, 0.0);
  const Steel = makeMat('FennWatchSteel', '#c2ccd8', 0.28, 0.86);
  const Leather = makeMat('FennLeather', '#5e3f27', 0.82, 0.0);
  const Skin = makeMat('FennSkin', '#dcab82', 0.62, 0.0);
  const Brass = makeMat('FennBrassHorn', '#cf9a3e', 0.34, 0.76);
  const Glow = makeMat('FennLanternGlow', '#ffb347', 0.30, 0.0, '#ffb347', 3.4);

  // ---- boots (cuffed + steel toe caps), greaves, blue trousers ----
  // left (+X) foot planted forward; right (-X) foot back
  boxAt(Leather, [0.132, 0.215, 0.098], [0.106, -0.052, 0.049], [0, 0, 0.10], 0.020, 'wa_boot_l');
  boxAt(Steel, [0.110, 0.072, 0.054], [0.116, -0.147, 0.052], [0, 0, 0.10], 0, 'wa_toecap_l');
  boxAt(Slate, [0.142, 0.150, 0.042], [0.104, -0.020, 0.116], [0, 0, 0.10], 0, 'wa_bootcuff_l');
  boxAt(Leather, [0.132, 0.215, 0.098], [-0.108, 0.020, 0.049], [0, 0, -0.14], 0.020, 'wa_boot_r');
  boxAt(Steel, [0.110, 0.072, 0.054], [-0.121, -0.075, 0.052], [0, 0, -0.14], 0, 'wa_toecap_r');
  boxAt(Slate, [0.142, 0.150, 0.042], [-0.112, 0.050, 0.116], [0, 0, -0.14], 0, 'wa_bootcuff_r');

  limb(Blue, [0.104, -0.020, 0.310], [0.104, -0.030, 0.112], 0.070, 0.058, 8, 'wa_shin_l');
  boxAt(Steel, [0.078, 0.034, 0.150], [0.104, -0.086, 0.214], [-0.05, 0, 0], 0, 'wa_greave_l');
  boxAt(Brass, [0.016, 0.016, 0.128], [0.104, -0.107, 0.214], [-0.05, 0, 0], 0, 'wa_greave_ridge_l');
  icoAt(Steel, [0.062, 0.054, 0.058], [0.104, -0.076, 0.310], null, 1, 'wa_knee_l');
  octaAt(Brass, [0.020, 0.016, 0.020], [0.104, -0.124, 0.310], null, 'wa_knee_stud_l');
  limb(Blue, [-0.100, 0.038, 0.310], [-0.110, 0.030, 0.112], 0.070, 0.058, 8, 'wa_shin_r');
  boxAt(Steel, [0.078, 0.034, 0.150], [-0.106, -0.036, 0.214], [-0.04, 0, -0.06], 0, 'wa_greave_r');
  boxAt(Brass, [0.016, 0.016, 0.128], [-0.111, -0.057, 0.214], [-0.04, 0, -0.06], 0, 'wa_greave_ridge_r');
  icoAt(Steel, [0.062, 0.054, 0.058], [-0.100, -0.018, 0.310], null, 1, 'wa_knee_r');
  octaAt(Brass, [0.020, 0.016, 0.020], [-0.104, -0.066, 0.310], null, 'wa_knee_stud_r');
  // ---- blue tunic skirt + brass hem + steel front tasset + hip flaps ----
  ringLoft(Blue, [
    { z: 0.342, rx: 0.200, ry: 0.158 },
    { z: 0.445, rx: 0.172, ry: 0.134 },
    { z: 0.522, rx: 0.154, ry: 0.118 },
  ], 8, false, 'wa_tunic_skirt');
  ringLoft(Brass, [
    { z: 0.334, rx: 0.204, ry: 0.162 },
    { z: 0.364, rx: 0.196, ry: 0.155 },
  ], 8, false, 'wa_skirt_trim');
  extrudePoly(Steel, [
    [-0.060, 0.0], [0.060, 0.0], [0.058, -0.138], [0.0, -0.206], [-0.058, -0.138],
  ], 0.028, TRS([0, -0.150, 0.488], [-0.10, 0, 0], null), 0, 'wa_front_tasset');
  boxAt(Brass, [0.132, 0.034, 0.026], [0, -0.160, 0.482], [-0.10, 0, 0], 0, 'wa_tasset_top');
  boxAt(Blue, [0.036, 0.014, 0.050], [0, -0.176, 0.414], [-0.10, 0, 0], 0, 'wa_tasset_emblem');
  octaAt(Brass, [0.024, 0.016, 0.030], [0, -0.194, 0.292], [-0.10, 0, 0], 'wa_tasset_tip');
  for (const sx of [-1, 1]) {
    boxAt(Leather, [0.032, 0.130, 0.190], [sx * 0.180, -0.012, 0.412], [-0.06, 0, sx * 0.14], 0, 'wa_hip_flap');
    boxAt(Brass, [0.036, 0.134, 0.028], [sx * 0.190, -0.026, 0.322], [-0.06, 0, sx * 0.14], 0, 'wa_hip_flap_tip');
  }

  // ---- leather belt + buckle + pouches ----
  ringLoft(Leather, [
    { z: 0.512, rx: 0.165, ry: 0.129 },
    { z: 0.558, rx: 0.170, ry: 0.132 },
  ], 8, false, 'wa_belt');
  boxAt(Brass, [0.064, 0.032, 0.060], [0, -0.138, 0.535], null, 0.010, 'wa_buckle');
  boxAt(Blue, [0.028, 0.012, 0.026], [0, -0.158, 0.535], null, 0, 'wa_buckle_gem');
  // front-right cartridge pouch (beveled) + back-left pouch (plain)
  boxAt(Leather, [0.076, 0.052, 0.080], [-0.106, -0.108, 0.490], [0, 0, -0.45], 0.014, 'wa_pouch_a');
  boxAt(Leather, [0.084, 0.058, 0.028], [-0.106, -0.108, 0.524], [0, 0, -0.45], 0, 'wa_pouch_a_flap');
  octaAt(Brass, [0.013, 0.011, 0.013], [-0.124, -0.140, 0.508], null, 'wa_pouch_a_clasp');
  boxAt(Leather, [0.066, 0.048, 0.072], [0.152, 0.092, 0.486], [0, 0, 2.43], 0, 'wa_pouch_b');
  boxAt(Leather, [0.072, 0.054, 0.026], [0.153, 0.093, 0.518], [0, 0, 2.43], 0, 'wa_pouch_b_flap');
  octaAt(Brass, [0.012, 0.010, 0.012], [0.171, 0.114, 0.504], null, 'wa_pouch_b_clasp');

  // ---- leather jerkin + blue V-neck + lacing (tunic blue shows at V/sleeves/skirt) ----
  ringLoft(Leather, [
    { z: 0.548, rx: 0.168, ry: 0.130 },
    { z: 0.640, rx: 0.188, ry: 0.142 },
    { z: 0.716, rx: 0.186, ry: 0.138 },
    { z: 0.752, rx: 0.142, ry: 0.110 },
  ], 8, false, 'wa_jerkin');
  extrudePoly(Blue, [[-0.056, 0.0], [0.056, 0.0], [0.0, -0.114]],
    0.024, TRS([0, -0.134, 0.754], [-0.11, 0, 0], null), 0, 'wa_vneck');
  boxAt(Brass, [0.062, 0.012, 0.010], [0, -0.152, 0.724], [-0.11, 0, 0], 0, 'wa_lace_1');
  boxAt(Brass, [0.046, 0.012, 0.010], [0, -0.155, 0.700], [-0.11, 0, 0], 0, 'wa_lace_2');
  for (const sx of [-1, 1]) {
    octaAt(Brass, [0.019, 0.010, 0.019], [sx * 0.072, -0.130, 0.606], null, 'wa_jerkin_stud');
    octaAt(Brass, [0.019, 0.010, 0.019], [sx * 0.082, -0.130, 0.662], null, 'wa_jerkin_stud');
  }
  // leather quiver baldric across the chest + brass clasp
  beam(Leather, [0.128, -0.112, 0.744], [0.010, -0.160, 0.662], 0.042, 0.024, 0, 'wa_baldric_a');
  beam(Leather, [0.010, -0.160, 0.662], [-0.142, -0.106, 0.552], 0.042, 0.024, 0, 'wa_baldric_b');
  octaAt(Brass, [0.026, 0.016, 0.026], [0.010, -0.170, 0.662], null, 'wa_baldric_buckle');
  // citadel watch badge on the +X chest
  boxAt(Brass, [0.046, 0.018, 0.052], [0.114, -0.112, 0.680], [0, 0, 0.35], 0, 'wa_badge');
  boxAt(Blue, [0.022, 0.014, 0.026], [0.124, -0.122, 0.680], [0, 0, 0.35], 0, 'wa_badge_inlay');

  // ---- slate shoulder mantle (blue trim) + long folded cloak ----
  ringLoft(Slate, [
    { z: 0.668, rx: 0.232, ry: 0.164 },
    { z: 0.710, rx: 0.228, ry: 0.160 },
    { z: 0.750, rx: 0.152, ry: 0.120 },
    { z: 0.780, rx: 0.100, ry: 0.086 },
  ], 8, false, 'wa_mantle');
  ringLoft(Blue, [
    { z: 0.660, rx: 0.236, ry: 0.168 },
    { z: 0.682, rx: 0.234, ry: 0.166 },
  ], 8, false, 'wa_mantle_trim');

  // folded cloak: rows of (z, halfWidth, cx, yBase, foldAmp, wrap)
  const cloakRows = [
    { z: 0.770, hw: 0.128, cx: 0.000, y: 0.100, amp: 0.006, wrap: 0.085 },
    { z: 0.640, hw: 0.188, cx: 0.014, y: 0.182, amp: 0.017, wrap: 0.058 },
    { z: 0.430, hw: 0.238, cx: 0.034, y: 0.242, amp: 0.028, wrap: 0.034 },
    { z: 0.215, hw: 0.262, cx: 0.056, y: 0.274, amp: 0.038, wrap: 0.018 },
    { z: 0.080, hw: 0.252, cx: 0.068, y: 0.284, amp: 0.040, wrap: 0.012 },
  ];
  const NC = 7;
  const zig = [0.000, -0.020, 0.006, -0.024, 0.004, -0.018, 0.002];
  const cloakY = (row, t) => row.y + row.amp * Math.cos(t * 2.4 * Math.PI + 0.3) - row.wrap * t * t;
  const cloakGrid = cloakRows.map((row, r) => {
    const pts = [];
    for (let c = 0; c < NC; c++) {
      const t = -1 + (2 * c) / (NC - 1);
      const x = row.cx + t * row.hw;
      const y = cloakY(row, t);
      const z = row.z + (r === cloakRows.length - 1 ? zig[c] : 0);
      pts.push([x, y, z]);
    }
    return pts;
  });
  sheetSolid(Slate, cloakGrid, 0.016, 'wa_cloak', false);
  // blue hem trim following the bottom fold row (slightly proud of the cloak)
  const hemTop = [], hemBot = [];
  const rA = cloakRows[3], rB = cloakRows[4];
  for (let c = 0; c < NC; c++) {
    const t = -1 + (2 * c) / (NC - 1);
    const x = rA.cx + (rB.cx - rA.cx) * 0.55 + t * (rA.hw + (rB.hw - rA.hw) * 0.55);
    const yA = cloakY(rA, t), yB = cloakY(rB, t);
    hemTop.push([x, yA + (yB - yA) * 0.55 + 0.011, rA.z + (rB.z - rA.z) * 0.55]);
    hemBot.push([x, yB + 0.011, rB.z + zig[c] + 0.006]);
  }
  sheetSolid(Blue, [hemTop, hemBot], 0.010, 'wa_cloak_hem', false);

  // cloak brooch + shoulder clasps
  octaAt(Brass, [0.040, 0.026, 0.042], [0, -0.136, 0.768], null, 'wa_brooch');
  octaAt(Blue, [0.019, 0.014, 0.021], [0, -0.160, 0.768], null, 'wa_brooch_gem');
  for (const sx of [-1, 1]) {
    octaAt(Brass, [0.028, 0.020, 0.030], [sx * 0.108, -0.128, 0.748], null, 'wa_cloak_clasp');
  }

  // ---- left (+X, bow arm): steel pauldron, sleeve, bracer, glove, recurve bow ----
  limb(Blue, [0.205, 0.0, 0.705], [0.268, -0.040, 0.630], 0.062, 0.052, 6, 'wa_uarm_l');
  icoAt(Steel, [0.100, 0.110, 0.082], [0.224, -0.004, 0.738], null, 1, 'wa_pauldron');
  boxAt(Steel, [0.150, 0.185, 0.052], [0.258, -0.008, 0.698], [0, 0.42, 0], 0.014, 'wa_pauldron_lame1');
  boxAt(Steel, [0.126, 0.165, 0.044], [0.286, -0.012, 0.662], [0, 0.54, 0], 0.012, 'wa_pauldron_lame2');
  boxAt(Brass, [0.022, 0.190, 0.026], [0.238, -0.004, 0.786], [0, 0.25, 0], 0, 'wa_pauldron_ridge');
  const L_ELB = [0.268, -0.040, 0.630], L_WR = [0.300, -0.176, 0.600];
  limb(Leather, L_ELB, L_WR, 0.056, 0.047, 6, 'wa_bracer_l');
  bandOn(Brass, L_ELB, L_WR, 0.42, 0.62, 0.059, 0.055, 6, 'wa_bracer_band_l');
  icoAt(Leather, [0.046, 0.048, 0.048], [0.302, -0.186, 0.598], null, 1, 'wa_glove_l');
  boxAt(Leather, [0.060, 0.044, 0.090], [0.330, -0.204, 0.600], [0, 0, 0.2], 0, 'wa_fingers_l');

  const bowY = -0.205;
  const bowPts = [
    [0.302, 0.018], [0.283, 0.110], [0.300, 0.250], [0.326, 0.400],
    [0.340, 0.520], [0.342, 0.560], [0.342, 0.660], [0.336, 0.740],
    [0.320, 0.850], [0.288, 0.945], [0.272, 0.985], [0.290, 1.032],
  ].map((p) => [p[0], bowY, p[1]]);
  tubePolyline(Leather, bowPts,
    [0.010, 0.016, 0.022, 0.026, 0.028, 0.028, 0.028, 0.026, 0.022, 0.016, 0.013, 0.009],
    5, [0, 1, 0], 'wa_recurve_bow');
  limb(Brass, [0.303, bowY, 0.004], [0.286, bowY, 0.070], 0.013, 0.018, 6, 'wa_bow_tip_low');
  limb(Brass, [0.286, bowY, 0.996], [0.290, bowY, 1.044], 0.016, 0.005, 6, 'wa_bow_tip_high');
  limb(Blue, [0.342, bowY, 0.584], [0.342, bowY, 0.652], 0.033, 0.033, 6, 'wa_bow_grip');
  limb(Brass, [0.340, bowY, 0.556], [0.342, bowY, 0.584], 0.034, 0.034, 6, 'wa_bow_collar_lo');
  limb(Steel, [0.298, bowY + 0.014, 0.030], [0.287, bowY + 0.014, 1.012], 0.0045, 0.0045, 4, 'wa_bowstring');
  // blue watch-ribbon tassels tied to the upper limb
  ribbon(Blue, [
    [0.332, bowY + 0.012, 0.778], [0.352, -0.196, 0.730], [0.360, -0.188, 0.684], [0.356, -0.180, 0.658],
  ], [0.010, 0.019, 0.018, 0.010], 0.004, [1, 0, 0], 'wa_bow_ribbon_a');

  // ---- right (-X, arrow arm): sleeve, bracer, glove, held broadhead arrow ----
  limb(Blue, [-0.205, 0.0, 0.705], [-0.270, -0.030, 0.614], 0.062, 0.052, 6, 'wa_uarm_r');
  const R_ELB = [-0.270, -0.030, 0.614], R_WR = [-0.254, -0.148, 0.592];
  limb(Leather, R_ELB, R_WR, 0.056, 0.047, 6, 'wa_bracer_r');
  bandOn(Brass, R_ELB, R_WR, 0.42, 0.62, 0.059, 0.055, 6, 'wa_bracer_band_r');
  icoAt(Leather, [0.046, 0.048, 0.048], [-0.254, -0.158, 0.590], null, 1, 'wa_glove_r');
  const aHand = new Vector([-0.254, -0.158, 0.590]);
  const aDir = new Vector([-0.24, -0.50, -0.83]).normalized();
  const aTail = aHand.sub(aDir.mul(0.105));
  const aTip = aHand.add(aDir.mul(0.245));
  limb(Leather, [aTail.x, aTail.y, aTail.z], [aTip.x, aTip.y, aTip.z], 0.0095, 0.0095, 4, 'wa_arrow_shaft');
  octaAt(Brass, [0.013, 0.013, 0.013], [aTail.x, aTail.y, aTail.z], null, 'wa_arrow_nock');
  const headBase = aTip.sub(aDir.mul(0.036));
  const AHM = frameMatrix([headBase.x, headBase.y, headBase.z], [aDir.x, aDir.y, aDir.z], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.0, hw: 0.005, ht: 0.004 },
    { z: 0.030, hw: 0.028, ht: 0.011 },
    { z: 0.074, hw: 0.003, ht: 0.002 },
  ], AHM, 'wa_arrow_head');
  const flA = aTail.add(aDir.mul(0.024));
  const flB = aTail.add(aDir.mul(0.102));
  beam(Blue, [flA.x, flA.y, flA.z], [flB.x, flB.y, flB.z], 0.014, 0.056, 0, 'wa_arrow_fletch_v');
  beam(Blue, [flA.x, flA.y, flA.z], [flB.x, flB.y, flB.z], 0.056, 0.014, 0, 'wa_arrow_fletch_h');

  // ---- back quiver (worn over the cloak) + 4 arrows with varied fletching ----
  const qBot = [-0.070, 0.222, 0.445];
  const qTop = [-0.212, 0.226, 0.796];
  const qDir = new Vector(qTop).sub(new Vector(qBot));
  qDir.normalize();
  const qTopV = new Vector(qTop);
  limb(Leather, qBot, qTop, 0.050, 0.062, 6, 'wa_quiver');
  bandOn(Brass, qBot, qTop, 0.46, 0.58, 0.061, 0.066, 6, 'wa_quiver_band');
  bandOn(Brass, qBot, qTop, 0.88, 1.00, 0.067, 0.070, 6, 'wa_quiver_rim');
  const arrowDefs = [
    { off: [0.026, -0.030, 0.0], extra: 0.060, longMat: Blue },
    { off: [-0.034, -0.008, 0.0], extra: 0.022, longMat: Slate },
    { off: [-0.004, 0.034, 0.0], extra: 0.094, longMat: Blue },
    { off: [-0.022, -0.036, 0.0], extra: 0.004, longMat: Slate },
  ];
  for (let i = 0; i < arrowDefs.length; i++) {
    const d = arrowDefs[i];
    const o = new Vector(d.off);
    const s = qTopV.sub(qDir.mul(0.045)).add(o);
    const e = qTopV.add(qDir.mul(0.105 + d.extra)).add(o);
    limb(Leather, [s.x, s.y, s.z], [e.x, e.y, e.z], 0.0068, 0.0068, 4, 'wa_qarrow_shaft');
    const fA = qTopV.add(qDir.mul(0.070 + d.extra)).add(o);
    const fB = e.sub(qDir.mul(0.004));
    beam(d.longMat, [fA.x, fA.y, fA.z], [fB.x, fB.y, fB.z], 0.012, 0.042, 0, 'wa_qarrow_fletch_v');
    beam(d.longMat, [fA.x, fA.y, fA.z], [fB.x, fB.y, fB.z], 0.042, 0.012, 0, 'wa_qarrow_fletch_h');
  }

  // ---- glowing belt lantern (front-left, +X) ----
  const lx = 0.182, ly = -0.132;
  beam(Leather, [0.126, -0.100, 0.520], [0.178, -0.128, 0.488], 0.022, 0.014, 0, 'wa_lantern_strap');
  octaAt(Brass, [0.020, 0.020, 0.020], [lx, ly - 0.004, 0.482], null, 'wa_lantern_ring');
  limb(Brass, [lx, ly, 0.442], [lx, ly, 0.470], 0.042, 0.014, 6, 'wa_lantern_roof');
  octaAt(Brass, [0.013, 0.013, 0.015], [lx, ly, 0.476], null, 'wa_lantern_finial');
  limb(Glow, [lx, ly, 0.412], [lx, ly, 0.444], 0.033, 0.033, 6, 'wa_lantern_glass');
  for (const px of [-1, 1]) {
    boxAt(Brass, [0.009, 0.009, 0.068], [lx + px * 0.032, ly - 0.010, 0.428], null, 0, 'wa_lantern_post');
  }
  limb(Brass, [lx, ly, 0.394], [lx, ly, 0.410], 0.042, 0.036, 6, 'wa_lantern_base');
  octaAt(Brass, [0.014, 0.014, 0.016], [lx, ly, 0.388], null, 'wa_lantern_drop');

  // ---- brass signal horn slung on the right hip (-X) ----
  limb(Leather, [-0.150, -0.094, 0.522], [-0.184, -0.110, 0.506], 0.019, 0.017, 5, 'wa_horn_mouthpiece');
  tubePolyline(Brass, [
    [-0.180, -0.108, 0.507], [-0.232, -0.122, 0.482], [-0.278, -0.120, 0.506],
    [-0.300, -0.112, 0.556], [-0.310, -0.106, 0.606],
  ], [0.018, 0.026, 0.034, 0.045, 0.054], 5, [0, 1, 0], 'wa_signal_horn');
  limb(Brass, [-0.309, -0.107, 0.592], [-0.322, -0.098, 0.648], 0.055, 0.078, 6, 'wa_horn_bell');
  ribbon(Blue, [
    [-0.256, -0.132, 0.492], [-0.262, -0.146, 0.452], [-0.252, -0.150, 0.414],
  ], [0.010, 0.016, 0.008], 0.004, [1, 0, 0], 'wa_horn_tassel');

  // ---- head: hood, rolled rim, cowl, weather-beaten face + full beard ----
  ringLoft(Slate, [
    { z: 0.746, rx: 0.172, ry: 0.142, cy: 0.010 },
    { z: 0.776, rx: 0.160, ry: 0.131, cy: 0.012 },
    { z: 0.806, rx: 0.126, ry: 0.108, cy: 0.016 },
  ], 10, false, 'wa_cowl_roll');
  icoAt(Slate, [0.150, 0.138, 0.154], [0, 0.030, 0.900], null, 2, 'wa_hood', true);
  tubePolyline(Slate, [
    [0.0, 0.120, 0.955], [0.010, 0.190, 0.936], [0.020, 0.246, 0.878], [0.032, 0.264, 0.820],
  ], [0.064, 0.050, 0.032, 0.009], 4, [0, 0, 1], 'wa_hood_peak');
  tubePolyline(Slate, [
    [-0.128, -0.078, 0.842], [-0.120, -0.094, 0.926],
    [0.0, -0.102, 0.972], [0.120, -0.094, 0.926], [0.128, -0.078, 0.842],
  ], 0.021, 4, [0, 1, 0], 'wa_hood_rim');

  icoAt(Skin, [0.104, 0.100, 0.112], [0, -0.030, 0.868], null, 2, 'wa_head', true);
  for (const sx of [-1, 1]) {
    // eyes: blue iris + dark pupil, bushy brows, drooping moustache, beard along jaw
    icoAt(Blue, [0.017, 0.010, 0.019], [sx * 0.040, -0.122, 0.884], null, 1, 'wa_eye');
    octaAt(Leather, [0.0075, 0.007, 0.0095], [sx * 0.039, -0.131, 0.884], null, 'wa_pupil');
    boxAt(Leather, [0.052, 0.020, 0.020], [sx * 0.042, -0.121, 0.912], [0.12, -sx * 0.24, 0], 0, 'wa_brow');
    boxAt(Leather, [0.054, 0.022, 0.020], [sx * 0.034, -0.126, 0.842], [0, sx * 0.20, sx * 0.22], 0, 'wa_moustache');
    boxAt(Leather, [0.026, 0.044, 0.070], [sx * 0.086, -0.064, 0.840], [0.10, 0, sx * 0.22], 0, 'wa_jaw_beard');
  }
  icoAt(Skin, [0.024, 0.030, 0.027], [0, -0.134, 0.862], null, 1, 'wa_nose');
  // chin beard: full ico + braided goatee with brass beard ring
  icoAt(Leather, [0.064, 0.042, 0.058], [0, -0.104, 0.818], null, 1, 'wa_chin_beard');
  limb(Leather, [0, -0.130, 0.812], [0.006, -0.120, 0.752], 0.032, 0.010, 5, 'wa_goatee_braid');
  limb(Brass, [0, -0.130, 0.801], [0.001, -0.128, 0.787], 0.032, 0.032, 5, 'wa_beard_ring');
}

// ===========================================================================
// 2. mini_trial_sentinel — "Sentinel Kael"
//    Arena champion: crested steel gladiator helm with tall crimson fin +
//    plume tail, oversized bronze galerus pauldron with spike, muscled
//    bronze/steel cuirass, crossed harness, layered manica, pteruges kilt,
//    trimmed crimson sash with fluttering tails, sunburst round shield,
//    tall leaf-bladed spear with winged guard and forked pennon.
// ===========================================================================

function kiltTab(mat, tipMat, studMat, x, y, zTop, len, w, rotZ, rotX, name, withTip, withStud) {
  const M = TRS([x, y, zTop], [rotX, 0, rotZ], null);
  boxWithM(mat, [w, 0.026, len], M.matmul(Matrix.Translation(Vector([0, 0, -len / 2]))), 0, name);
  if (withTip !== false) {
    boxWithM(tipMat, [w + 0.006, 0.032, 0.028], M.matmul(Matrix.Translation(Vector([0, 0, -len - 0.004]))), 0, name + '_tip');
  }
  if (withStud !== false) {
    octaWithM(studMat, [0.014, 0.011, 0.014], M.matmul(Matrix.Translation(Vector([0, -0.016, -len * 0.36]))), name + '_stud');
  }
}

function buildTrialSentinel() {
  const Bronze = makeMat('KaelGladiatorBronze', '#b97f3a', 0.34, 0.82);
  const Steel = makeMat('KaelBrightSteel', '#c6d0dc', 0.26, 0.88);
  const Dark = makeMat('KaelDarkIron', '#4b5362', 0.40, 0.78);
  const Crimson = makeMat('KaelArenaCrimson', '#a8202e', 0.66, 0.03);
  const Leather = makeMat('KaelLeather', '#5f3d27', 0.82, 0.0);
  const Skin = makeMat('KaelSkin', '#d9a17b', 0.62, 0.0);
  const Hair = makeMat('KaelHair', '#3d2718', 0.72, 0.0);

  // ---- sandals with steel toe caps + strapped greaves + knee spikes ----
  boxAt(Leather, [0.130, 0.215, 0.078], [0.118, -0.078, 0.039], [0, 0, 0.12], 0.020, 'ts_sandal_l');
  boxAt(Steel, [0.116, 0.078, 0.056], [0.130, -0.177, 0.050], [0, 0, 0.12], 0, 'ts_toe_l');
  boxAt(Leather, [0.136, 0.028, 0.066], [0.120, -0.112, 0.064], [0, 0, 0.12], 0, 'ts_instep_strap_l');
  octaAt(Bronze, [0.016, 0.014, 0.016], [0.121, -0.130, 0.074], null, 'ts_instep_stud_l');
  boxAt(Leather, [0.130, 0.215, 0.078], [-0.142, 0.070, 0.039], [0, 0, -0.22], 0.020, 'ts_sandal_r');
  boxAt(Steel, [0.116, 0.078, 0.056], [-0.164, -0.028, 0.050], [0, 0, -0.22], 0, 'ts_toe_r');
  boxAt(Leather, [0.136, 0.028, 0.066], [-0.149, 0.036, 0.064], [0, 0, -0.22], 0, 'ts_instep_strap_r');
  octaAt(Bronze, [0.016, 0.014, 0.016], [-0.153, 0.018, 0.074], null, 'ts_instep_stud_r');

  limb(Steel, [0.118, -0.060, 0.315], [0.118, -0.078, 0.082], 0.072, 0.058, 8, 'ts_greave_l');
  limb(Bronze, [0.118, -0.075, 0.096], [0.118, -0.077, 0.126], 0.063, 0.064, 6, 'ts_greave_band_l');
  boxAt(Bronze, [0.018, 0.020, 0.150], [0.118, -0.138, 0.205], [0.055, 0, 0], 0, 'ts_greave_ridge_l');
  icoAt(Bronze, [0.064, 0.056, 0.058], [0.118, -0.112, 0.312], null, 1, 'ts_knee_l');
  limb(Bronze, [0.118, -0.138, 0.320], [0.118, -0.200, 0.362], 0.030, 0.004, 5, 'ts_knee_spike_l');

  limb(Steel, [-0.132, 0.048, 0.315], [-0.140, 0.062, 0.082], 0.072, 0.058, 8, 'ts_greave_r');
  limb(Bronze, [-0.138, 0.060, 0.096], [-0.139, 0.062, 0.126], 0.063, 0.064, 6, 'ts_greave_band_r');
  boxAt(Bronze, [0.018, 0.020, 0.150], [-0.137, -0.022, 0.205], [-0.045, 0, -0.05], 0, 'ts_greave_ridge_r');
  icoAt(Bronze, [0.064, 0.056, 0.058], [-0.134, 0.002, 0.312], null, 1, 'ts_knee_r');
  limb(Bronze, [-0.134, -0.024, 0.320], [-0.134, -0.086, 0.362], 0.030, 0.004, 5, 'ts_knee_spike_r');

  // bare gladiator thighs
  limb(Skin, [0.102, 0.0, 0.495], [0.118, -0.060, 0.318], 0.092, 0.074, 8, 'ts_thigh_l');
  limb(Skin, [-0.098, 0.0, 0.495], [-0.132, 0.050, 0.318], 0.092, 0.074, 8, 'ts_thigh_r');

  // ---- crimson under-skirt + layered leather pteruges with bronze tips ----
  ringLoft(Crimson, [
    { z: 0.378, rx: 0.194, ry: 0.152, cy: 0.006 },
    { z: 0.472, rx: 0.172, ry: 0.134, cy: 0.004 },
  ], 8, false, 'ts_underskirt');
  // front tabs (bronze tip + stud)
  kiltTab(Leather, Bronze, Bronze, 0.066, -0.138, 0.494, 0.150, 0.062, 0.29, -0.11, 'ts_tab_fr', true, true);
  kiltTab(Leather, Bronze, Bronze, -0.066, -0.138, 0.494, 0.150, 0.062, -0.29, -0.11, 'ts_tab_fl', true, true);
  kiltTab(Leather, Bronze, Bronze, 0.128, -0.110, 0.492, 0.138, 0.058, 0.62, -0.10, 'ts_tab_or', true, true);
  kiltTab(Leather, Bronze, Bronze, -0.128, -0.110, 0.492, 0.138, 0.058, -0.62, -0.10, 'ts_tab_ol', true, true);
  // side tabs (bronze tip)
  kiltTab(Leather, Bronze, Bronze, 0.190, 0.004, 0.490, 0.132, 0.060, 1.50, -0.06, 'ts_tab_sr', true, false);
  kiltTab(Leather, Bronze, Bronze, -0.190, 0.004, 0.490, 0.132, 0.060, -1.50, -0.06, 'ts_tab_sl', true, false);
  // back tabs (plain)
  kiltTab(Leather, Bronze, Bronze, 0.070, 0.130, 0.492, 0.142, 0.060, 2.82, 0.10, 'ts_tab_br', false, false);
  kiltTab(Leather, Bronze, Bronze, -0.070, 0.130, 0.492, 0.142, 0.060, -2.82, 0.10, 'ts_tab_bl', false, false);

  // ---- crimson sash (bronze trim top/bottom) + buckle + hanging arena tab ----
  ringLoft(Crimson, [
    { z: 0.468, rx: 0.184, ry: 0.146 },
    { z: 0.520, rx: 0.180, ry: 0.143 },
    { z: 0.556, rx: 0.174, ry: 0.139 },
  ], 8, false, 'ts_sash');
  ringLoft(Bronze, [
    { z: 0.458, rx: 0.188, ry: 0.150 },
    { z: 0.476, rx: 0.187, ry: 0.149 },
  ], 8, false, 'ts_sash_trim_lo');
  ringLoft(Bronze, [
    { z: 0.544, rx: 0.181, ry: 0.144 },
    { z: 0.562, rx: 0.175, ry: 0.140 },
  ], 8, false, 'ts_sash_trim_hi');
  boxAt(Bronze, [0.078, 0.032, 0.070], [0, -0.162, 0.518], null, 0, 'ts_buckle');
  octaAt(Steel, [0.024, 0.014, 0.024], [0, -0.182, 0.518], null, 'ts_buckle_inlay');
  // front crimson arena tab with bronze tip + sun medallion
  boxAt(Crimson, [0.078, 0.024, 0.230], [0, -0.176, 0.388], [-0.10, 0, 0], 0, 'ts_sash_front');
  boxAt(Bronze, [0.084, 0.028, 0.032], [0, -0.188, 0.282], [-0.10, 0, 0], 0, 'ts_sash_front_tip');
  octaAt(Bronze, [0.026, 0.015, 0.026], [0, -0.190, 0.372], [-0.10, 0, 0], 'ts_sash_medallion');

  // sash knot + two fluttering tails at the back-left (+X)
  icoAt(Crimson, [0.050, 0.046, 0.048], [0.158, 0.082, 0.505], null, 1, 'ts_sash_knot');
  ribbon(Crimson, [
    [0.176, 0.104, 0.500], [0.224, 0.180, 0.462], [0.262, 0.258, 0.392],
    [0.286, 0.312, 0.300], [0.300, 0.348, 0.170],
  ], [0.036, 0.058, 0.070, 0.066, 0.050], 0.009, [0.72, -0.62, 0.30], 'ts_sash_tail_long');
  ribbon(Bronze, [
    [0.299, 0.344, 0.196], [0.303, 0.358, 0.118],
  ], [0.056, 0.044], 0.011, [0.72, -0.62, 0.30], 'ts_sash_tail_long_tip');
  ribbon(Crimson, [
    [0.164, 0.094, 0.492], [0.204, 0.168, 0.432], [0.236, 0.244, 0.304],
  ], [0.030, 0.050, 0.046], 0.008, [0.80, -0.52, 0.26], 'ts_sash_tail_short');
  ribbon(Bronze, [
    [0.235, 0.240, 0.322], [0.238, 0.254, 0.272],
  ], [0.048, 0.038], 0.010, [0.80, -0.52, 0.26], 'ts_sash_tail_short_tip');

  // ---- muscled steel belly + bronze chest cuirass + abs + harness ----
  ringLoft(Steel, [
    { z: 0.522, rx: 0.156, ry: 0.122 },
    { z: 0.572, rx: 0.180, ry: 0.136 },
    { z: 0.630, rx: 0.192, ry: 0.144 },
  ], 8, false, 'ts_cuirass_belly');
  ringLoft(Bronze, [
    { z: 0.612, rx: 0.196, ry: 0.148 },
    { z: 0.720, rx: 0.202, ry: 0.144 },
    { z: 0.788, rx: 0.090, ry: 0.080 },
  ], 10, false, 'ts_cuirass_chest');
  // sculpted pecs + sternum ridge + embossed ab studs
  for (const sx of [-1, 1]) {
    icoAt(Bronze, [0.082, 0.034, 0.064], [sx * 0.086, -0.130, 0.688], null, 1, 'ts_pec');
    octaAt(Bronze, [0.042, 0.022, 0.028], [sx * 0.046, -0.128, 0.606], null, 'ts_ab_hi');
    octaAt(Bronze, [0.038, 0.022, 0.026], [sx * 0.040, -0.132, 0.578], null, 'ts_ab_lo');
  }
  // crossed leather harness draped over the pecs + bronze ring medallion
  beam(Leather, [0.132, -0.104, 0.726], [0.088, -0.158, 0.706], 0.042, 0.026, 0, 'ts_harness_ar1');
  beam(Leather, [0.088, -0.158, 0.706], [0.000, -0.180, 0.684], 0.042, 0.026, 0, 'ts_harness_ar2');
  beam(Leather, [-0.132, -0.104, 0.726], [-0.088, -0.158, 0.706], 0.042, 0.026, 0, 'ts_harness_al1');
  beam(Leather, [-0.088, -0.158, 0.706], [0.000, -0.180, 0.684], 0.042, 0.026, 0, 'ts_harness_al2');
  beam(Leather, [0.000, -0.180, 0.684], [-0.110, -0.140, 0.628], 0.042, 0.026, 0, 'ts_harness_bl');
  beam(Leather, [0.000, -0.180, 0.684], [0.110, -0.140, 0.628], 0.042, 0.026, 0, 'ts_harness_br');
  octaAt(Bronze, [0.048, 0.026, 0.048], [0, -0.186, 0.684], null, 'ts_harness_ring');
  octaAt(Dark, [0.022, 0.015, 0.022], [0, -0.208, 0.684], null, 'ts_harness_gem');
  for (const sx of [-1, 1]) {
    octaAt(Bronze, [0.018, 0.015, 0.018], [sx * 0.126, -0.112, 0.728], null, 'ts_harness_rivet');
  }

  // ---- oversize bronze galerus pauldron (spear arm, -X) with spike ----
  icoAt(Bronze, [0.132, 0.140, 0.100], [-0.244, 0.0, 0.766], null, 1, 'ts_galerus_dome');
  boxAt(Bronze, [0.185, 0.225, 0.075], [-0.272, 0.0, 0.712], [0, -0.40, 0], 0.020, 'ts_galerus_lame1');
  boxAt(Steel, [0.160, 0.205, 0.062], [-0.304, 0.0, 0.652], [0, -0.52, 0], 0.016, 'ts_galerus_lame2');
  boxAt(Bronze, [0.130, 0.180, 0.050], [-0.322, 0.0, 0.600], [0, -0.62, 0], 0, 'ts_galerus_lame3');
  boxAt(Bronze, [0.060, 0.170, 0.042], [-0.254, 0.0, 0.822], [0, -0.22, 0], 0, 'ts_galerus_flange');
  limb(Bronze, [-0.272, 0.0, 0.838], [-0.330, 0.0, 0.928], 0.036, 0.004, 6, 'ts_galerus_spike');
  octaAt(Bronze, [0.018, 0.013, 0.018], [-0.232, -0.132, 0.762], null, 'ts_galerus_rivet_a');
  octaAt(Bronze, [0.018, 0.013, 0.018], [-0.232, 0.132, 0.762], null, 'ts_galerus_rivet_b');
  octaAt(Bronze, [0.017, 0.017, 0.017], [-0.300, -0.100, 0.672], null, 'ts_galerus_rivet_c');

  // left (+X, shield arm) layered bronze/leather shoulder cap
  icoAt(Bronze, [0.098, 0.112, 0.078], [0.224, 0.0, 0.748], null, 1, 'ts_shoulder_l');
  boxAt(Leather, [0.110, 0.150, 0.058], [0.262, 0.0, 0.696], [0, 0.50, 0], 0, 'ts_shoulder_leather_l');
  octaAt(Bronze, [0.032, 0.022, 0.032], [0.226, -0.102, 0.750], null, 'ts_shoulder_sun_l');
  octaAt(Bronze, [0.028, 0.020, 0.028], [0.226, 0.102, 0.750], null, 'ts_shoulder_sun_lb');

  // ---- right (-X) arm: manica bands, elbow cop, glove, tall spear ----
  const R_SH = [-0.232, 0.0, 0.725], R_ELB = [-0.302, -0.048, 0.634], R_WR = [-0.300, -0.172, 0.672];
  limb(Skin, R_SH, R_ELB, 0.066, 0.056, 6, 'ts_uarm_r');
  bandOn(Leather, R_SH, R_ELB, 0.50, 0.68, 0.071, 0.069, 5, 'ts_manica_ru1');
  bandOn(Leather, R_SH, R_ELB, 0.66, 0.84, 0.069, 0.066, 5, 'ts_manica_ru2');
  icoAt(Bronze, [0.060, 0.060, 0.058], R_ELB, null, 1, 'ts_elbow_r');
  limb(Skin, R_ELB, R_WR, 0.056, 0.048, 6, 'ts_forearm_r');
  bandOn(Leather, R_ELB, R_WR, 0.08, 0.34, 0.063, 0.062, 5, 'ts_manica_rf1');
  bandOn(Leather, R_ELB, R_WR, 0.40, 0.64, 0.061, 0.059, 5, 'ts_manica_rf2');
  bandOn(Leather, R_ELB, R_WR, 0.62, 0.84, 0.058, 0.056, 5, 'ts_manica_rf3');
  bandOn(Bronze, R_ELB, R_WR, 0.84, 0.98, 0.055, 0.053, 5, 'ts_bracer_cuff_r');
  icoAt(Leather, [0.050, 0.052, 0.054], [-0.300, -0.180, 0.692], null, 1, 'ts_glove_r');

  const spX = -0.300, spY = -0.178;
  limb(Leather, [spX, spY, 0.050], [spX, spY, 0.900], 0.021, 0.021, 6, 'ts_spear_shaft');
  limb(Bronze, [spX, spY, 0.016], [spX, spY, 0.106], 0.036, 0.024, 6, 'ts_spear_butt');
  limb(Dark, [spX, spY, 0.648], [spX, spY, 0.792], 0.0265, 0.0265, 6, 'ts_spear_grip');
  limb(Bronze, [spX, spY, 0.790], [spX, spY, 0.812], 0.033, 0.036, 5, 'ts_spear_gripring_hi');
  limb(Bronze, [spX, spY, 0.838], [spX, spY, 0.888], 0.041, 0.030, 6, 'ts_spear_collar');
  // winged guard
  limb(Bronze, [spX, spY, 0.856], [spX - 0.082, spY, 0.888], 0.028, 0.007, 6, 'ts_spear_wing_a');
  limb(Bronze, [spX, spY, 0.856], [spX + 0.082, spY, 0.888], 0.028, 0.007, 6, 'ts_spear_wing_b');
  icoAt(Bronze, [0.030, 0.026, 0.022], [spX, spY, 0.868], null, 1, 'ts_spear_guard_boss');
  // leaf blade
  const SPM = frameMatrix([spX, spY, 0.884], [0, 0, 1], [1, 0, 0]);
  diamondBlade(Steel, [
    { z: 0.000, hw: 0.016, ht: 0.010 },
    { z: 0.028, hw: 0.038, ht: 0.016 },
    { z: 0.072, hw: 0.074, ht: 0.025 },
    { z: 0.112, hw: 0.058, ht: 0.017 },
    { z: 0.152, hw: 0.028, ht: 0.009 },
    { z: 0.186, hw: 0.003, ht: 0.002 },
  ], SPM, 'ts_spear_blade');
  // forked crimson pennon under the guard
  extrudePoly(Crimson, [
    [0.018, 0.856], [0.018, 0.772], [0.058, 0.752], [0.050, 0.800],
    [0.090, 0.782], [0.112, 0.838], [0.076, 0.846], [0.052, 0.826],
  ], 0.016, Matrix.Translation(Vector([spX, spY, 0.0])), 0, 'ts_spear_pennon');

  // ---- left (+X) arm: manica + bracer + sunburst shield ----
  const L_SH = [0.214, 0.0, 0.715], L_ELB = [0.284, -0.046, 0.618], L_WR = [0.236, -0.170, 0.604];
  limb(Skin, L_SH, L_ELB, 0.064, 0.054, 6, 'ts_uarm_l');
  bandOn(Leather, L_SH, L_ELB, 0.46, 0.72, 0.069, 0.066, 5, 'ts_manica_lu1');
  icoAt(Bronze, [0.056, 0.056, 0.056], L_ELB, null, 1, 'ts_elbow_l');
  limb(Leather, L_ELB, L_WR, 0.057, 0.049, 6, 'ts_bracer_l');
  bandOn(Bronze, L_ELB, L_WR, 0.18, 0.34, 0.061, 0.060, 5, 'ts_bracer_band_l1');
  bandOn(Bronze, L_ELB, L_WR, 0.60, 0.78, 0.056, 0.054, 5, 'ts_bracer_band_l2');

  const SH = TRS([0.212, -0.228, 0.600], [0.06, 0, 0.14], null);
  discLocal(Bronze, SH, -0.040, 0.030, 0.198, 12, 'ts_shield_rim');
  discLocal(Steel, SH, -0.050, -0.036, 0.180, 10, 'ts_shield_ring');
  discLocal(Crimson, SH, -0.062, -0.050, 0.156, 10, 'ts_shield_face');
  // 8 sunburst rays: 4 long cardinal + 4 short diagonal
  for (let i = 0; i < 8; i++) {
    const a = i * Math.PI / 4;
    const even = i % 2 === 0;
    const rr = even ? 0.088 : 0.078;
    const len = even ? 0.100 : 0.066;
    const w = even ? 0.032 : 0.022;
    const rx = Math.cos(a) * rr, rz = Math.sin(a) * rr;
    boxWithM(Bronze, [w, 0.020, len],
      SH.matmul(TRS([rx, -0.068, rz], [0, Math.atan2(rx, rz), 0], null)), 0, 'ts_shield_ray');
  }
  icoWithM(Bronze, [0.062, 0.040, 0.062], SH.matmul(Matrix.Translation(Vector([0, -0.074, 0]))), 1, 'ts_shield_boss');
  icoWithM(Steel, [0.028, 0.022, 0.028], SH.matmul(Matrix.Translation(Vector([0, -0.106, 0]))), 1, 'ts_shield_sun_jewel');
  for (let i = 0; i < 4; i++) {
    const a = i * Math.PI / 2 + Math.PI / 4;
    const st = [Math.cos(a) * 0.176, Math.sin(a) * 0.176];
    octaWithM(Steel, [0.020, 0.014, 0.020], SH.matmul(Matrix.Translation(Vector([st[0], -0.050, st[1]]))), 'ts_shield_stud');
  }

  // ---- head: open-face gladiator helm, tall crimson crest + plume tail ----
  icoAt(Skin, [0.106, 0.102, 0.114], [0, -0.028, 0.878], null, 2, 'ts_head', true);
  for (const sx of [-1, 1]) {
    icoAt(Hair, [0.015, 0.009, 0.018], [sx * 0.041, -0.122, 0.888], null, 1, 'ts_eye');
    octaAt(Steel, [0.006, 0.007, 0.007], [sx * 0.036, -0.131, 0.892], null, 'ts_eye_glint');
    boxAt(Hair, [0.052, 0.016, 0.018], [sx * 0.042, -0.123, 0.919], [0.10, -sx * 0.24, 0], 0, 'ts_brow');
    // cheek guards + bronze hinge studs
    boxAt(Steel, [0.032, 0.094, 0.098], [sx * 0.109, -0.030, 0.890], [0, 0, sx * 0.06], 0, 'ts_cheek_guard');
    octaAt(Bronze, [0.021, 0.019, 0.021], [sx * 0.126, -0.040, 0.934], null, 'ts_cheek_hinge');
  }
  icoAt(Skin, [0.022, 0.028, 0.025], [0, -0.134, 0.874], null, 1, 'ts_nose');
  boxAt(Dark, [0.042, 0.008, 0.008], [0.008, -0.128, 0.846], [0, 0, 0.10], 0, 'ts_smirk');
  // steel dome
  ringLoft(Steel, [
    { z: 0.922, rx: 0.136, ry: 0.132, cy: 0.004 },
    { z: 0.998, rx: 0.106, ry: 0.102, cy: 0.004 },
    { z: 1.022, rx: 0.036, ry: 0.034, cy: 0.004 },
  ], 10, false, 'ts_helm_dome');
  ringLoft(Bronze, [
    { z: 0.908, rx: 0.140, ry: 0.136, cy: 0.004 },
    { z: 0.944, rx: 0.141, ry: 0.137, cy: 0.004 },
  ], 8, false, 'ts_helm_brow');
  // jutting brow visor + nasal guard
  boxAt(Bronze, [0.124, 0.080, 0.022], [0, -0.128, 0.944], [0.25, 0, 0], 0, 'ts_helm_visor');
  boxAt(Bronze, [0.030, 0.034, 0.088], [0, -0.138, 0.916], [0.06, 0, 0], 0, 'ts_nasal');
  // flared neck guard at the back
  boxAt(Steel, [0.190, 0.072, 0.040], [0, 0.118, 0.902], [-0.35, 0, 0], 0, 'ts_neck_guard');
  // tall swept-back crimson crest fin (scalloped) + fluttering plume tail
  const crestPts = [
    [-0.134, 0.950], [-0.124, 1.012], [-0.044, 1.056], [0.040, 1.066],
    [0.120, 1.030], [0.196, 0.968], [0.250, 0.894], [0.210, 0.882],
    [0.144, 0.934], [0.062, 0.972], [-0.030, 0.978], [-0.096, 0.948],
  ];
  extrudePoly(Crimson, crestPts, 0.064, TRS([0, 0, 0], [0, 0, Math.PI / 2], null), 0, 'ts_crest');
  ribbon(Crimson, [
    [0, 0.236, 0.900], [0, 0.272, 0.842], [0, 0.260, 0.768],
  ], [0.018, 0.028, 0.012], 0.008, [1, 0, 0], 'ts_plume_tail');
  boxAt(Bronze, [0.078, 0.064, 0.036], [0, 0.092, 1.044], [0.30, 0, 0], 0, 'ts_crest_clamp_back');
  // dark iron spine plate on the back of the cuirass
  boxAt(Dark, [0.026, 0.024, 0.132], [0, 0.146, 0.690], [0.04, 0, 0], 0, 'ts_back_spine');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 28;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 480;
  C.scene.render.resolution_y = 480;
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
  wall_archer: { height: [0.92, 1.08] },
  trial_sentinel: { height: [0.92, 1.08] },
};

// Per-part triangle counts (debug aid to tune the 2800 budget).
function partTriCounts() {
  const out = [];
  for (const p of parts) {
    const me = p.data;
    me.calc_loop_triangles();
    out.push({ name: p.name, tris: me.loop_triangles.length });
  }
  out.sort((a, b) => b.tris - a.tris);
  return out;
}

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const triByPart = partTriCounts();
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
    throw new Error(`${name}: over triangle budget (${tris}); top parts: ` +
      triByPart.slice(0, 80).map((p) => `${p.name}:${p.tris}`).join(', '));
  }
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2]})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2]} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  const maxAbs = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (maxAbs > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (${mn} .. ${mx})`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  if (exp.gltf && exp.gltf.triangles > 2800) throw new Error(`${name}: exported glb over triangle budget (${exp.gltf.triangles})`);
  if (exp.gltf && exp.gltf.materials > 7) throw new Error(`${name}: exported glb over material budget (${exp.gltf.materials})`);
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    topParts: triByPart.slice(0, 12),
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
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 480,
    tile_height: 480,
    cols: 2,
    title: `iterate_${key} - 4-Angle Cycles QA`,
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

function cleanupMini(ob, mats) {
  try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
  const meshes = Array.from(D.meshes);
  for (const m of meshes) {
    if (m.users === 0) {
      try { D.meshes.remove(m); } catch (e) {}
    }
  }
  for (const m of (mats || [])) {
    try { D.materials.remove(m); } catch (e) {}
  }
  miniMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Main: build + export + QA sheet per mini (sheet is rendered while the
// joined mesh is still live in the scene, then everything is cleaned up).
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'wall_archer', name: 'mini_wall_archer', fn: buildWallArcher },
  { key: 'trial_sentinel', name: 'mini_trial_sentinel', fn: buildTrialSentinel },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  miniMats = [];
  b.fn();
  const mats = miniMats.slice();
  const stats = await finalizeAndExport(b.key, b.name);
  let sheet = { skipped: true };
  if (DO_RENDER) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    bounds: stats.bounds,
    topParts: stats.topParts,
    export: stats.export,
    sheet,
  });
  cleanupMini(stats.ob, mats);
}

return { minis: results };
