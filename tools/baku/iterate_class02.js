// Baku Psychoscript: Wave-2 detail/uniqueness pass for two generic class
// miniatures (group: class02). Overwrites ONLY:
//   assets/models/units/mini_archer.glb
//   assets/models/units/mini_mage.glb
// and renders 4-angle QA contact sheets to /tmp/baku_qa/iterate_<key>.png.
//
// Design:
//   archer - hooded/feathered forest scout: olive cloak w/ real cloth folds
//            (rust lining) + cream arrow sigil, rust scarf, tan leather
//            cuirass/bracers, bronze leaf chest badge, asymmetric pauldron,
//            hood feather plumes, tall recurve bow w/ bronze tips, drawn
//            string + nocked arrow, back quiver w/ fletched arrows.
//   mage   - arcane scholar: deep navy pleated over-robe + teal under-robe &
//            stole w/ silver stars, pleated teal shoulder mantle w/ silver
//            hem + star trim, navy/teal folded back cape, pointed lined hood
//            + silver circlet w/ crystal, short beard, floating open tome
//            over raised palm, tall staff w/ crescent cradle, faceted crystal
//            and two tilted silver armillary rings, orbiting shards.
//
// Run (inside the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-class02"
//     trap "$BA --session $session session.shutdown >/dev/null 2>&1 || true" EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/iterate_class02.js'

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const QA_TILE = 480;
const QA_SAMPLES = 16;

const STAGE_NAMES = ['QaGround', 'QaKey', 'QaFill', 'QaRim', 'QaCam'];
let curMats = [];
let allMats = [];
let parts = [];

// Remove every non-stage object except keepObj; reset bookkeeping (materials
// are tracked in allMats and removed only at the very end).
function cleanupAfterBuild(keepNames) {
  const keep = keepNames || [];
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    const o = objs[i];
    if (STAGE_NAMES.indexOf(o.name) === -1 && keep.indexOf(o.name) === -1) {
      try { D.objects.remove(o, { do_unlink: true }); } catch (e) {}
    }
  }
  const meshes = Array.from(D.meshes);
  for (let i = 0; i < meshes.length; i++) {
    if (meshes[i].users === 0) { try { D.meshes.remove(meshes[i]); } catch (e) {} }
  }
  curMats = [];
  parts = [];
}

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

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
  allMats.push(m);
  return m;
}

// ---------------------------------------------------------------------------
// Transform / primitive helpers (every part is baked into world space)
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

function registerMulti(ob, mats, name, smooth) {
  ob.name = name || mats[0].name;
  for (let i = 0; i < mats.length; i++) ob.data.materials.append(mats[i]);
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

function icoWithM(mat, radii, M, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

// rings: [{z, rx, ry, cx?, cy?, phase?, fold?}] ascending; closed solid with caps.
function ringLoftWithM(mat, rings, sides, smooth, name, M, caps) {
  const useCaps = caps !== false;
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides + (r.phase || 0);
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
    cx: (r.cx ?? 0) + (cx || 0), cy: (r.cy ?? 0) + (cy || 0),
    phase: r.phase,
  }));
  return ringLoftWithM(mat, rr, sides, smooth, name, null, true);
}

// Pleated ring loft: radial size modulated by (1 + fold*cos(folds*a)), optional
// vertical hem wave via zwave. Gives real cloth pleats / scalloped capes.
function pleatLoft(mat, rings, sides, folds, smooth, name, opts) {
  opts = opts || {};
  const verts = [];
  const ringIdx = [];
  for (let i = 0; i < rings.length; i++) {
    const r = rings[i];
    const start = verts.length;
    const ph = r.phase || 0;
    const fold = r.fold || 0;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides + ph;
      const k = 1 + fold * Math.cos(folds * a);
      const zw = (r.zwave || 0) * Math.cos(folds * a + (r.zphase || 0));
      verts.push([(r.cx || 0) + Math.cos(a) * r.rx * k, (r.cy || 0) + Math.sin(a) * r.ry * k, r.z + zw]);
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
  // top cap (hidden under collar/torso) only; leave the pleated hem open only if asked
  if (opts.capTop !== false) {
    const A = ringIdx[rings.length - 1];
    const rN = rings[rings.length - 1];
    const cN = verts.length;
    verts.push([rN.cx || 0, rN.cy || 0, rN.z]);
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A + s, A + s2, cN]);
    }
  }
  if (opts.capBottom) {
    const r0 = rings[0];
    const c0 = verts.length;
    verts.push([r0.cx || 0, r0.cy || 0, r0.z]);
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([ringIdx[0] + s2, ringIdx[0] + s, c0]);
    }
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  // Our winding is chosen so outward normals come out right for ascending rings.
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

// Diamond cross-section blade/gem along local +Z. stations: [{z, cx?, hw, ht}]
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
    let t = next.sub(prev);
    if (t.length < 1e-6) t = new Vector([0, 0, 1]);
    t.normalize();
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
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  ensureOutward(me);
  return register(ob, mat, name, smooth);
}

// Closed ribbon strip (rectangular cross-section).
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

// Feathered/leaf blade: diamond cross-section along a curved polyline.
// halfThick: number or array matching centers. widthDirs: constant or per-point.
function featherBlade(mat, centers, halfWidths, halfThick, widthDirs, name) {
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
    const ht = Array.isArray(halfThick) ? halfThick[i] : halfThick;
    const l = c.sub(w.mul(hw)), r = c.add(w.mul(hw)), up = c.add(nn.mul(ht)), dn = c.sub(nn.mul(ht));
    verts.push([l.x, l.y, l.z], [up.x, up.y, up.z], [r.x, r.y, r.z], [dn.x, dn.y, dn.z]);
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

// Cloth panel with real folds: two-material closed shell (outer / inner lining).
// rows: top -> bottom, each row is an array of [x,y,z] across the width.
// hint: approximate outward direction of the outer surface.
function clothPanel(matOuter, matInner, rowsIn, thick, hint, name) {
  const hv = new Vector(hint || [0, 1, 0]);
  let rows = rowsIn;
  // Make column direction match (rowDir x colDir) . hint > 0 by reversing columns
  const c0 = new Vector(rows[0][0]), c1 = new Vector(rows[0][rows[0].length - 1]);
  const r0 = new Vector(rows[0][0]), r1 = new Vector(rows[rows.length - 1][0]);
  const nrm = c1.sub(c0).cross(r1.sub(r0));
  if (nrm.dot(hv) < 0) rows = rows.map((row) => row.slice().reverse());
  const R = rows.length, Cn = rows[0].length;
  const P = (i, j) => new Vector(rows[i][j]);
  const normals = [];
  for (let i = 0; i < R; i++) {
    for (let j = 0; j < Cn; j++) {
      const jp = Math.min(Cn - 1, j + 1), jm = Math.max(0, j - 1);
      const ip = Math.min(R - 1, i + 1), im = Math.max(0, i - 1);
      const dc = P(i, jp).sub(P(i, jm));
      const dr = P(ip, j).sub(P(im, j));
      let n = dc.cross(dr);
      if (n.length < 1e-6) n = hv;
      n.normalize();
      if (n.dot(hv) < 0) n = n.mul(-1);
      normals.push(n);
    }
  }
  const verts = [];
  for (let i = 0; i < R; i++) for (let j = 0; j < Cn; j++) { const p = P(i, j); verts.push([p.x, p.y, p.z]); }
  const off = R * Cn;
  for (let i = 0; i < R; i++) for (let j = 0; j < Cn; j++) {
    const p = P(i, j).sub(normals[i * Cn + j].mul(thick));
    verts.push([p.x, p.y, p.z]);
  }
  const o = (i, j) => i * Cn + j;
  const q = (i, j) => off + i * Cn + j;
  const faces = [];
  const matIdx = [];
  for (let i = 0; i < R - 1; i++) for (let j = 0; j < Cn - 1; j++) {
    faces.push([o(i, j), o(i, j + 1), o(i + 1, j + 1), o(i + 1, j)]); matIdx.push(0);
  }
  for (let i = 0; i < R - 1; i++) for (let j = 0; j < Cn - 1; j++) {
    faces.push([q(i, j), q(i + 1, j), q(i + 1, j + 1), q(i, j + 1)]); matIdx.push(1);
  }
  // rim
  for (let j = 0; j < Cn - 1; j++) {
    faces.push([o(0, j + 1), o(0, j), q(0, j), q(0, j + 1)]); matIdx.push(0);
    faces.push([o(R - 1, j), o(R - 1, j + 1), q(R - 1, j + 1), q(R - 1, j)]); matIdx.push(0);
  }
  for (let i = 0; i < R - 1; i++) {
    faces.push([o(i, 0), o(i + 1, 0), q(i + 1, 0), q(i, 0)]); matIdx.push(0);
    faces.push([o(i + 1, Cn - 1), o(i, Cn - 1), q(i, Cn - 1), q(i + 1, Cn - 1)]); matIdx.push(0);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  for (let k = 0; k < matIdx.length; k++) me.polygons[k].material_index = matIdx[k];
  me.update();
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return registerMulti(ob, [matOuter, matInner], name, false);
}

// 4-point star burst (CCW in local XZ, extruded along local Y, faces -Y)
function starPoly(r, innerRatio) {
  const pts = [];
  const ir = innerRatio || 0.36;
  for (let i = 0; i < 8; i++) {
    const a = Math.PI / 2 + i * Math.PI / 4;
    const rr = (i % 2 === 0) ? r : r * ir;
    pts.push([Math.cos(a) * rr, Math.sin(a) * rr]);
  }
  return pts;
}

function starBurst(mat, r, loc, rot, thick, name, innerRatio) {
  return extrudePoly(mat, starPoly(r, innerRatio), thick, TRS(loc, rot || null, null), 0, name, false);
}

function starBurstWithM(mat, r, M, thick, name, innerRatio) {
  return extrudePoly(mat, starPoly(r, innerRatio), thick, M, 0, name, false);
}

// Closed circular ring (torus) from a tube; rot = Euler applied to XY-plane circle.
function torus(mat, radius, tube, center, rot, npts, sides, name, scale) {
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix();
  const pts = [];
  for (let i = 0; i < npts; i++) {
    const a = (2 * Math.PI * i) / npts;
    const p = new Vector([Math.cos(a) * radius, Math.sin(a) * radius, 0]);
    if (scale) { p.x *= scale[0]; p.y *= scale[1]; p.z *= scale[2]; }
    const q = R.matmul(p);
    pts.push([center[0] + q.x, center[1] + q.y, center[2] + q.z]);
  }
  pts.push([pts[0][0], pts[0][1], pts[0][2]]);
  return tubePolyline(mat, pts, tube, sides, null, name, false);
}

// ===========================================================================
// 1. ARCHER - hooded, feathered forest scout (olive / umber / bronze)
// ===========================================================================

function buildArcher() {
  const Olive = makeMat('ArcherOlive', '#5e6a2b', 0.82, 0.0);
  const Umber = makeMat('ArcherUmber', '#4a2f1c', 0.72, 0.0);
  const Tan = makeMat('ArcherTan', '#a8743f', 0.68, 0.0);
  const Bronze = makeMat('ArcherBronze', '#cc8f3c', 0.32, 0.78);
  const Cream = makeMat('ArcherCream', '#e3d4ad', 0.78, 0.0);
  const Rust = makeMat('ArcherRust', '#a44d26', 0.74, 0.0);
  const Skin = makeMat('ArcherSkin', '#e7b389', 0.62, 0.0);

  // ---- legs: umber boots w/ tan cuffs & toe caps, olive breeches ----
  for (const sx of [-1, 1]) {
    const fx = sx * 0.112, fy = sx === 1 ? -0.030 : 0.012;
    const T = TRS([fx, fy, 0], [0, 0, sx * 0.13], null);
    const L = (loc) => T.matmul(TRS(loc, null, null));
    boxWithM(Umber, [0.128, 0.216, 0.028], L([0, -0.034, 0.014]), 0, 'ar_sole');
    boxWithM(Umber, [0.116, 0.186, 0.078], L([0, -0.030, 0.061]), 0.020, 'ar_boot');
    boxWithM(Tan, [0.106, 0.066, 0.060], L([0, -0.106, 0.058]), 0, 'ar_toecap');
    icoWithM(Bronze, [0.020, 0.016, 0.016], L([0, -0.140, 0.064]), 1, 'ar_toestud');
    limb(Umber, tf(T, 0, 0.010, 0.082), tf(T, 0, 0.004, 0.300), 0.060, 0.072, 6, 'ar_bootshaft');
    ringLoft(Tan, [
      { z: 0.288, rx: 0.086, ry: 0.088, cx: fx, cy: fy },
      { z: 0.332, rx: 0.097, ry: 0.098, cx: fx, cy: fy },
    ], 8, false, 'ar_cuff');
    boxWithM(Bronze, [0.048, 0.024, 0.030], L([0, -0.095, 0.312]), 0, 'ar_bootbuckle');
    boxWithM(Bronze, [0.082, 0.016, 0.012], L([0, -0.068, 0.178]), 0, 'ar_lace1');
    icoAt(Umber, [0.070, 0.066, 0.058], tf(T, 0, -0.012, 0.354), null, 1, 'ar_knee');
    icoAt(Bronze, [0.022, 0.020, 0.022], tf(T, 0, -0.072, 0.356), null, 1, 'ar_kneestud');
    limb(Olive, [sx * 0.096, fy + 0.026, 0.478], tf(T, 0, 0.006, 0.346), 0.086, 0.066, 6, 'ar_thigh');
  }

  // ---- tunic skirt, leather tasset, belt, hip pouch ----
  ringLoft(Olive, [
    { z: 0.430, rx: 0.190, ry: 0.142 },
    { z: 0.495, rx: 0.172, ry: 0.132 },
    { z: 0.565, rx: 0.152, ry: 0.118 },
  ], 8, false, 'ar_skirt');
  boxAt(Tan, [0.096, 0.028, 0.150], [0, -0.146, 0.475], [-0.16, 0, 0], 0, 'ar_tasset');
  icoAt(Bronze, [0.019, 0.016, 0.019], [0, -0.166, 0.414], null, 1, 'ar_tasset_stud');
  ringLoft(Umber, [
    { z: 0.530, rx: 0.160, ry: 0.125 },
    { z: 0.568, rx: 0.158, ry: 0.123 },
  ], 10, false, 'ar_belt');
  boxAt(Bronze, [0.062, 0.026, 0.062], [0, -0.131, 0.550], [0, Math.PI / 4, 0], 0, 'ar_buckle');
  boxAt(Tan, [0.088, 0.118, 0.108], [0.170, -0.025, 0.490], [0, 0.10, 0.10], 0.018, 'ar_pouch');
  boxAt(Umber, [0.094, 0.070, 0.048], [0.172, -0.040, 0.524], [0, 0.10, 0.10], 0, 'ar_pouch_flap');
  icoAt(Bronze, [0.016, 0.014, 0.016], [0.174, -0.086, 0.510], null, 1, 'ar_pouch_stud');

  // ---- torso: olive tunic, tan leather cuirass w/ lacing & arrow-leaf badge ----
  ringLoft(Olive, [
    { z: 0.545, rx: 0.150, ry: 0.116 },
    { z: 0.615, rx: 0.168, ry: 0.126 },
    { z: 0.690, rx: 0.180, ry: 0.132 },
    { z: 0.755, rx: 0.122, ry: 0.100 },
  ], 10, false, 'ar_tunic');
  ringLoft(Tan, [
    { z: 0.568, rx: 0.158, ry: 0.124 },
    { z: 0.630, rx: 0.176, ry: 0.133 },
    { z: 0.700, rx: 0.186, ry: 0.137 },
    { z: 0.746, rx: 0.150, ry: 0.114 },
  ], 10, false, 'ar_vest');
  ringLoft(Umber, [
    { z: 0.560, rx: 0.162, ry: 0.128 },
    { z: 0.582, rx: 0.167, ry: 0.132 },
  ], 10, false, 'ar_vest_trim');
  for (const sz of [0.612, 0.700]) {
    icoAt(Bronze, [0.018, 0.015, 0.018], [0, -0.139, sz], null, 1, 'ar_vest_stud');
  }
  limb(Umber, [-0.034, -0.137, 0.624], [0.034, -0.140, 0.654], 0.012, 0.012, 4, 'ar_lace_a');
  limb(Umber, [0.034, -0.139, 0.676], [-0.034, -0.139, 0.706], 0.012, 0.012, 4, 'ar_lace_b');
  // bronze arrow-leaf chest badge (+X breast)
  extrudePoly(Bronze, [
    [0, 0.052], [0.026, 0.010], [0.010, -0.004], [0, -0.044], [-0.010, -0.004], [-0.026, 0.010],
  ], 0.024, TRS([0.088, -0.123, 0.686], [0, 0, -0.20], null), 0, 'ar_chest_badge');
  // diagonal quiver strap + bronze buckle
  ribbon(Umber, [
    [-0.132, -0.088, 0.744], [-0.070, -0.128, 0.700], [0.010, -0.143, 0.640],
    [0.085, -0.136, 0.585], [0.152, -0.100, 0.530],
  ], [0.023, 0.023, 0.023, 0.023, 0.023], 0.010, [0.8, 0, 0.6], 'ar_strap');
  boxAt(Bronze, [0.052, 0.022, 0.036], [-0.036, -0.145, 0.682], [0, -0.64, 0], 0, 'ar_strap_buckle');

  // ---- scalloped olive shoulder mantle + rust scarf w/ draped tail ----
  pleatLoft(Olive, [
    { z: 0.694, rx: 0.232, ry: 0.170, fold: 0.085 },
    { z: 0.742, rx: 0.212, ry: 0.152, fold: 0.030 },
    { z: 0.775, rx: 0.132, ry: 0.112, fold: 0.0 },
    { z: 0.795, rx: 0.098, ry: 0.090, fold: 0.0 },
  ], 10, 5, false, 'ar_mantle', { capTop: true, capBottom: false });
  ringLoft(Rust, [
    { z: 0.768, rx: 0.112, ry: 0.108, cy: -0.004 },
    { z: 0.798, rx: 0.126, ry: 0.118, cy: -0.012 },
    { z: 0.826, rx: 0.108, ry: 0.104, cy: -0.020 },
  ], 8, false, 'ar_scarf');
  ribbon(Rust, [
    [0.070, -0.112, 0.792], [0.096, -0.148, 0.724], [0.108, -0.160, 0.650],
    [0.094, -0.154, 0.580], [0.082, -0.142, 0.522],
  ], [0.034, 0.040, 0.040, 0.034, 0.024], 0.008, [1, 0, 0], 'ar_scarf_tail');
  boxAt(Bronze, [0.056, 0.024, 0.056], [0, -0.140, 0.788], [0, Math.PI / 4, 0], 0, 'ar_clasp');

  // ---- folded back cloak (olive outside, rust lining) + cream arrow sigil ----
  const cloakParams = [
    { z: 0.775, y: 0.090, hw: 0.150, wrap: 0.030, fold: 0.000, cx: 0.000 },
    { z: 0.682, y: 0.146, hw: 0.186, wrap: 0.055, fold: 0.004, cx: 0.004 },
    { z: 0.568, y: 0.198, hw: 0.218, wrap: 0.075, fold: 0.008, cx: 0.010 },
    { z: 0.446, y: 0.244, hw: 0.240, wrap: 0.088, fold: 0.012, cx: 0.018 },
    { z: 0.320, y: 0.278, hw: 0.254, wrap: 0.094, fold: 0.016, cx: 0.026 },
    { z: 0.188, y: 0.298, hw: 0.262, wrap: 0.096, fold: 0.020, cx: 0.034 },
  ];
  const cloakRows = [];
  for (let i = 0; i < cloakParams.length; i++) {
    const rp = cloakParams[i];
    const row = [];
    for (let j = 0; j < 9; j++) {
      const u = (j / 8) * 2 - 1;
      const fold = Math.cos(u * Math.PI * 3.5) * rp.fold;
      const x = rp.cx + rp.hw * u;
      const y = rp.y - rp.wrap * u * u + fold;
      let z = rp.z;
      if (i === cloakParams.length - 1) z += 0.012 * Math.cos(u * Math.PI * 3.5);
      row.push([x, y, z]);
    }
    cloakRows.push(row);
  }
  clothPanel(Olive, Rust, cloakRows, 0.010, [0, 1, 0], 'ar_cloak');
  // cream arrow sigil on the cloak back (bold arrowhead w/ flared tail)
  extrudePoly(Cream, [
    [0, -0.088], [0.044, -0.026], [0.020, 0.030], [0.038, 0.072],
    [0, 0.050], [-0.038, 0.072], [-0.020, 0.030], [-0.044, -0.026],
  ], 0.026, TRS([0.018, 0.218, 0.520], [-2.79, 0, 0], null), 0, 'ar_cloak_sigil');

  // ---- arms: tan bracers w/ umber bands ----
  // left (+X) bow arm
  limb(Olive, [0.192, 0.0, 0.700], [0.250, -0.056, 0.612], 0.063, 0.054, 8, 'ar_uarm_l');
  limb(Tan, [0.250, -0.056, 0.612], [0.212, -0.192, 0.618], 0.058, 0.048, 8, 'ar_bracer_l');
  limb(Umber, [0.220, -0.170, 0.617], [0.214, -0.188, 0.618], 0.055, 0.053, 8, 'ar_bband_l');
  icoAt(Skin, [0.045, 0.047, 0.046], [0.197, -0.220, 0.616], null, 1, 'ar_hand_l');
  // right (-X) draw arm crossing to the nock
  limb(Olive, [-0.192, 0.0, 0.700], [0.000, -0.150, 0.568], 0.063, 0.054, 8, 'ar_uarm_r');
  limb(Tan, [0.000, -0.150, 0.568], [0.194, -0.122, 0.636], 0.057, 0.046, 8, 'ar_bracer_r');
  limb(Umber, [0.152, -0.131, 0.618], [0.176, -0.126, 0.628], 0.054, 0.050, 8, 'ar_bband_r');
  icoAt(Skin, [0.041, 0.043, 0.042], [0.212, -0.112, 0.650], null, 1, 'ar_hand_r');
  // asymmetric tan leather pauldron on draw shoulder
  icoAt(Tan, [0.072, 0.094, 0.064], [-0.236, -0.004, 0.736], [0, 0.35, 0], 1, 'ar_pauldron');
  icoAt(Bronze, [0.024, 0.026, 0.022], [-0.250, -0.004, 0.782], null, 1, 'ar_pauldron_stud');

  // ---- recurve bow (tan limbs, umber grip, bronze tips) + drawn string + nocked arrow ----
  const gp = [0.195, -0.230, 0.612];
  const yaw = -0.70, cs = Math.cos(yaw), sn = Math.sin(yaw);
  const bp = (dx, dy, dz) => [gp[0] + dx * cs - dy * sn, gp[1] + dx * sn + dy * cs, gp[2] + dz];
  const prof = [
    [-0.345, 0.052, 0.012], [-0.300, 0.094, 0.021], [-0.225, 0.118, 0.026],
    [-0.130, 0.100, 0.028], [-0.050, 0.042, 0.030], [0.000, 0.000, 0.031],
    [0.050, 0.042, 0.030], [0.130, 0.100, 0.028], [0.225, 0.118, 0.026],
    [0.300, 0.094, 0.021], [0.345, 0.052, 0.012],
  ];
  tubePolyline(Tan, prof.map((p) => bp(0, p[1], p[0])), prof.map((p) => p[2]), 5, [cs, sn, 0], 'ar_bow', false);
  limb(Umber, bp(0, 0.000, -0.056), bp(0, 0.000, 0.056), 0.036, 0.036, 6, 'ar_bow_grip', { xHint: [cs, sn, 0] });
  limb(Bronze, bp(0, 0.094, 0.296), bp(0, 0.044, 0.362), 0.024, 0.007, 4, 'ar_bowtip_t');
  limb(Bronze, bp(0, 0.094, -0.296), bp(0, 0.044, -0.362), 0.024, 0.007, 4, 'ar_bowtip_b');
  limb(Bronze, bp(0, 0.114, 0.214), bp(0, 0.118, 0.240), 0.030, 0.029, 4, 'ar_bowband_t');
  limb(Bronze, bp(0, 0.114, -0.214), bp(0, 0.118, -0.240), 0.030, 0.029, 4, 'ar_bowband_b');
  // arrow rests beside the bow hand, pale shaft + rust fletching + broad bronze head
  const ax = -0.070, az = 0.040;
  const nockL = [ax, 0.108, az];
  limb(Cream, bp(0, 0.052, -0.345), bp(nockL[0], nockL[1], nockL[2]), 0.005, 0.005, 4, 'ar_string_b');
  limb(Cream, bp(nockL[0], nockL[1], nockL[2]), bp(0, 0.052, 0.345), 0.005, 0.005, 4, 'ar_string_t');
  limb(Cream, bp(ax, 0.108, az), bp(ax, -0.150, az), 0.011, 0.011, 5, 'ar_arrow_shaft');
  limb(Bronze, bp(ax, -0.138, az), bp(ax, -0.206, az), 0.032, 0.002, 4, 'ar_arrowhead');
  icoAt(Bronze, [0.017, 0.017, 0.017], bp(ax, 0.110, az), null, 1, 'ar_arrow_nock');
  featherBlade(Rust, [bp(ax, 0.030, az + 0.028), bp(ax, -0.005, az + 0.033), bp(ax, -0.040, az + 0.028)],
    [0.016, 0.042, 0.024], 0.004, [0, 0, 1], 'ar_fletch_v');
  featherBlade(Rust, [bp(ax + 0.028, 0.030, az), bp(ax + 0.033, -0.005, az), bp(ax + 0.028, -0.040, az)],
    [0.016, 0.042, 0.024], 0.004, [cs, sn, 0], 'ar_fletch_h');

  // ---- back quiver w/ 3 fletched arrows ----
  const qBot = [-0.086, 0.282, 0.450], qTop = [-0.214, 0.222, 0.775];
  limb(Umber, qBot, qTop, 0.050, 0.060, 8, 'ar_quiver');
  const qTopV = new Vector(qTop), qBotV = new Vector(qBot);
  const qDir = qTopV.sub(qBotV).normalized();
  const rimA = qTopV.sub(qDir.mul(0.048)), rimB = qTopV.add(qDir.mul(0.008));
  limb(Bronze, [rimA.x, rimA.y, rimA.z], [rimB.x, rimB.y, rimB.z], 0.066, 0.068, 8, 'ar_quiver_rim');
  const bdA = qTopV.sub(qDir.mul(0.170)), bdB = qTopV.sub(qDir.mul(0.148));
  limb(Tan, [bdA.x, bdA.y, bdA.z], [bdB.x, bdB.y, bdB.z], 0.062, 0.064, 6, 'ar_quiver_band');
  const e1 = new Vector([1, 0, 0]).sub(qDir.mul(qDir.x)).normalized();
  const e2 = qDir.cross(e1).normalized();
  const qArrows = [[0.024, 0.014], [-0.026, 0.008]];
  for (let i = 0; i < qArrows.length; i++) {
    const ad = qArrows[i];
    const base = qTopV.sub(qDir.mul(0.030)).add(e1.mul(ad[0])).add(e2.mul(ad[1]));
    const tip = base.add(qDir.mul(0.175));
    limb(Tan, [base.x, base.y, base.z], [tip.x, tip.y, tip.z], 0.0075, 0.0075, 5, 'ar_q_arrow');
    const f0 = base.add(qDir.mul(0.066)), f1 = base.add(qDir.mul(0.120)), f2 = base.add(qDir.mul(0.174));
    const v1 = [f0.add(e2.mul(0.012)), f1.add(e2.mul(0.018)), f2.add(e2.mul(0.012))];
    const v2 = [f0.add(e1.mul(0.012)), f1.add(e1.mul(0.018)), f2.add(e1.mul(0.012))];
    featherBlade(Cream, v1.map((v) => [v.x, v.y, v.z]), [0.016, 0.030, 0.008], 0.004, [e2.x, e2.y, e2.z], 'ar_q_fletch_a');
    featherBlade(Rust, v2.map((v) => [v.x, v.y, v.z]), [0.016, 0.030, 0.008], 0.004, [e1.x, e1.y, e1.z], 'ar_q_fletch_b');
  }

  // ---- head, hair fringe, hood w/ rolled rim, rust scarf collar, feathers ----
  limb(Skin, [0, 0.0, 0.745], [0, -0.014, 0.822], 0.054, 0.050, 6, 'ar_neck');
  icoAt(Skin, [0.104, 0.099, 0.112], [0, -0.032, 0.874], null, 2, 'ar_head', true);
  icoAt(Skin, [0.023, 0.028, 0.022], [0, -0.130, 0.866], null, 1, 'ar_nose');
  for (const sx of [-1, 1]) {
    icoAt(Umber, [0.018, 0.010, 0.025], [sx * 0.041, -0.119, 0.883], null, 1, 'ar_eye');
    boxAt(Umber, [0.052, 0.015, 0.016], [sx * 0.043, -0.123, 0.915], [0, -sx * 0.20, 0], 0, 'ar_brow');
    limb(Umber, [sx * 0.052, -0.082, 0.956], [sx * 0.076, -0.119, 0.916], 0.032, 0.006, 5, 'ar_bang');
    limb(Umber, [sx * 0.090, -0.050, 0.925], [sx * 0.098, -0.062, 0.842], 0.024, 0.010, 5, 'ar_sidelock');
  }
  limb(Umber, [0, -0.088, 0.962], [0.012, -0.127, 0.922], 0.032, 0.006, 5, 'ar_bang_c');
  icoAt(Olive, [0.142, 0.138, 0.142], [0, 0.040, 0.888], null, 2, 'ar_hood', true);
  limb(Olive, [0, 0.102, 1.002], [-0.020, 0.262, 0.920], 0.064, 0.006, 6, 'ar_hood_peak');
  tubePolyline(Olive, [
    [-0.120, -0.048, 0.826], [-0.116, -0.076, 0.900], [-0.072, -0.094, 0.960],
    [0, -0.100, 0.982], [0.072, -0.094, 0.960], [0.116, -0.076, 0.900], [0.120, -0.048, 0.826],
  ], [0.024, 0.030, 0.032, 0.030, 0.032, 0.030, 0.024], 5, [0, 1, 0], 'ar_hood_rim');
  // hood feathers (+X side): large cream plume + smaller rust plume in bronze socket
  limb(Bronze, [0.104, 0.026, 0.940], [0.118, 0.044, 0.972], 0.020, 0.016, 4, 'ar_feather_socket');
  featherBlade(Cream, [
    [0.114, 0.036, 0.962], [0.140, 0.074, 1.008], [0.162, 0.126, 1.042], [0.178, 0.186, 1.058],
  ], [0.014, 0.040, 0.034, 0.004], [0.006, 0.008, 0.007, 0.003], [0.9, -0.4, 0.1], 'ar_feather_main');
  featherBlade(Rust, [
    [0.118, 0.040, 0.942], [0.164, 0.076, 0.968], [0.204, 0.120, 0.985], [0.232, 0.172, 0.992],
  ], [0.010, 0.030, 0.025, 0.003], 0.005, [0.7, -0.5, 0.5], 'ar_feather_sec');
}

// ===========================================================================
// 2. MAGE - arcane scholar (deep blue / teal / silver)
// ===========================================================================

function buildMage() {
  const Navy = makeMat('MageNavy', '#22386e', 0.78, 0.0);
  const Teal = makeMat('MageTeal', '#1f7f88', 0.66, 0.0);
  const Silver = makeMat('MageSilver', '#cfd8e3', 0.26, 0.85);
  const Crystal = makeMat('MageCrystal', '#3cc6e0', 0.18, 0.0, '#1a9cc0', 1.35);
  const Parch = makeMat('MageParchment', '#e7dcc0', 0.86, 0.0);
  const Ink = makeMat('MageInk', '#262d47', 0.60, 0.0);
  const Skin = makeMat('MageSkin', '#eab78e', 0.62, 0.0);

  // ---- boots w/ silver toe caps ----
  for (const sx of [-1, 1]) {
    const T = TRS([sx * 0.100, -0.082, 0], [0, 0, sx * 0.10], null);
    boxWithM(Ink, [0.118, 0.190, 0.085], T.matmul(TRS([0, 0, 0.0425], null, null)), 0.020, 'mg_boot');
    boxWithM(Silver, [0.094, 0.052, 0.040], T.matmul(TRS([0, -0.092, 0.040], null, null)), 0, 'mg_toecap');
  }

  // ---- layered robes: teal under-robe + pleated navy over-robe + silver hem ----
  ringLoft(Teal, [
    { z: 0.022, rx: 0.204, ry: 0.150 },
    { z: 0.130, rx: 0.190, ry: 0.142 },
  ], 12, false, 'mg_underrobe');
  pleatLoft(Navy, [
    { z: 0.112, rx: 0.198, ry: 0.150, fold: 0.060 },
    { z: 0.230, rx: 0.186, ry: 0.143, fold: 0.050 },
    { z: 0.370, rx: 0.168, ry: 0.133, fold: 0.036 },
    { z: 0.490, rx: 0.150, ry: 0.119, fold: 0.020 },
    { z: 0.585, rx: 0.140, ry: 0.112, fold: 0.008 },
  ], 16, 8, false, 'mg_robe', { capTop: true });
  pleatLoft(Silver, [
    { z: 0.106, rx: 0.2030, ry: 0.1538, fold: 0.060 },
    { z: 0.142, rx: 0.2030, ry: 0.1538, fold: 0.055 },
  ], 16, 8, false, 'mg_hem', { capTop: true });

  // ---- torso, teal sash w/ silver star clasp, teal star-trimmed stole ----
  ringLoft(Navy, [
    { z: 0.560, rx: 0.140, ry: 0.111 },
    { z: 0.635, rx: 0.158, ry: 0.121 },
    { z: 0.712, rx: 0.172, ry: 0.127 },
    { z: 0.768, rx: 0.118, ry: 0.096 },
  ], 8, false, 'mg_torso');
  ringLoft(Teal, [
    { z: 0.545, rx: 0.153, ry: 0.122 },
    { z: 0.600, rx: 0.150, ry: 0.119 },
  ], 10, false, 'mg_sash');
  starBurst(Silver, 0.034, [0, -0.131, 0.572], [0, 0, 0], 0.020, 'mg_sash_star');
  icoAt(Crystal, [0.015, 0.012, 0.015], [0, -0.143, 0.572], null, 1, 'mg_sash_gem');
  ribbon(Teal, [
    [0, -0.107, 0.745], [0, -0.122, 0.675], [0, -0.115, 0.595], [0, -0.117, 0.500],
    [0, -0.131, 0.380], [0, -0.144, 0.250], [0, -0.153, 0.118],
  ], [0.044, 0.052, 0.056, 0.060, 0.066, 0.072, 0.078], 0.016, [1, 0, 0], 'mg_stole');
  boxAt(Silver, [0.160, 0.040, 0.026], [0, -0.153, 0.124], null, 0, 'mg_stole_hem');
  starBurst(Silver, 0.024, [0, -0.136, 0.475], [0, 0, 0], 0.016, 'mg_stole_star1');
  starBurst(Silver, 0.029, [0, -0.153, 0.350], [0, 0, 0], 0.016, 'mg_stole_star2');
  starBurst(Silver, 0.033, [0, -0.166, 0.222], [0, 0, 0], 0.016, 'mg_stole_star3');

  // ---- pleated teal shoulder mantle, silver hem + star trim, crystal crest ----
  pleatLoft(Teal, [
    { z: 0.640, rx: 0.258, ry: 0.196, fold: 0.065 },
    { z: 0.720, rx: 0.222, ry: 0.170, fold: 0.045 },
    { z: 0.770, rx: 0.150, ry: 0.126, fold: 0.020 },
    { z: 0.795, rx: 0.094, ry: 0.088, fold: 0.0 },
  ], 16, 8, false, 'mg_mantle', { capTop: true });
  pleatLoft(Silver, [
    { z: 0.632, rx: 0.262, ry: 0.199, fold: 0.065 },
    { z: 0.666, rx: 0.254, ry: 0.193, fold: 0.060 },
  ], 16, 8, false, 'mg_mantle_hem', { capTop: true });
  // big silver star crest w/ crystal heart on mantle front
  starBurst(Silver, 0.046, [0, -0.190, 0.694], [0, 0, 0], 0.020, 'mg_crest_star');
  icoAt(Crystal, [0.018, 0.013, 0.018], [0, -0.202, 0.694], null, 1, 'mg_crest_gem');
  // small silver stars on the mantle flanks (front + back), aligned to fold peaks
  for (const sx of [-1, 1]) {
    starBurst(Silver, 0.024, [sx * 0.187, -0.150, 0.678], [0, 0, sx * 0.785], 0.018, 'mg_mantle_star_f');
    starBurst(Silver, 0.023, [sx * 0.148, 0.118, 0.736], [0, 0, sx * 2.356], 0.018, 'mg_mantle_star_b');
  }

  // ---- folded back cape (navy outside, teal lining) w/ silver hem + star ----
  const capeParams = [
    { z: 0.786, y: 0.080, hw: 0.132, wrap: 0.030, fold: 0.000, cx: 0.000 },
    { z: 0.650, y: 0.166, hw: 0.180, wrap: 0.058, fold: 0.006, cx: 0.006 },
    { z: 0.500, y: 0.216, hw: 0.208, wrap: 0.078, fold: 0.011, cx: 0.014 },
    { z: 0.340, y: 0.258, hw: 0.228, wrap: 0.088, fold: 0.015, cx: 0.024 },
    { z: 0.178, y: 0.283, hw: 0.236, wrap: 0.090, fold: 0.018, cx: 0.030 },
  ];
  const capeSurf = (z, u) => {
    let i = 0;
    while (i < capeParams.length - 2 && z < capeParams[i + 1].z) i++;
    const a = capeParams[i], b = capeParams[i + 1];
    const t = (a.z - z) / (a.z - b.z);
    const lerp = (k) => a[k] + (b[k] - a[k]) * t;
    return lerp('y') - lerp('wrap') * u * u + Math.cos(u * Math.PI * 3) * lerp('fold');
  };
  const capeRows = [];
  for (let i = 0; i < capeParams.length; i++) {
    const rp = capeParams[i];
    const row = [];
    for (let j = 0; j < 7; j++) {
      const u = (j / 6) * 2 - 1;
      const fold = Math.cos(u * Math.PI * 3) * rp.fold;
      const x = rp.cx + rp.hw * u;
      const y = rp.y - rp.wrap * u * u + fold;
      let z = rp.z;
      if (i === capeParams.length - 1) z += 0.008 * Math.cos(u * Math.PI * 3);
      row.push([x, y, z]);
    }
    capeRows.push(row);
  }
  clothPanel(Navy, Teal, capeRows, 0.010, [0, 1, 0], 'mg_cape');
  // silver hem ribbon along cape bottom
  const hemCenters = [];
  const lastRow = capeRows[capeRows.length - 1];
  for (let j = 0; j < 7; j++) {
    const p = lastRow[j];
    hemCenters.push([p[0], p[1] + 0.010, p[2] + 0.002]);
  }
  ribbon(Silver, hemCenters, [0.014, 0.016, 0.017, 0.018, 0.017, 0.016, 0.014], 0.009, [0, 0.16, 1], 'mg_cape_hem');
  // silver star trim on cape back
  starBurst(Silver, 0.042, [0.014, capeSurf(0.500, 0.0) + 0.006, 0.500], [-2.77, 0, 0], 0.022, 'mg_cape_star');

  // ---- arms w/ teal-lined bell cuffs ----
  // right (-X) holds the staff
  limb(Navy, [-0.178, 0.0, 0.705], [-0.262, -0.030, 0.598], 0.063, 0.055, 8, 'mg_uarm_r');
  limb(Navy, [-0.262, -0.030, 0.598], [-0.256, -0.128, 0.648], 0.060, 0.078, 8, 'mg_farm_r');
  limb(Teal, [-0.2582, -0.089, 0.628], [-0.2556, -0.132, 0.650], 0.074, 0.083, 8, 'mg_cuff_r');
  icoAt(Skin, [0.042, 0.045, 0.044], [-0.256, -0.148, 0.652], null, 1, 'mg_hand_r');
  // left (+X) raised, palm up under the floating tome
  limb(Navy, [0.178, 0.0, 0.705], [0.256, -0.042, 0.588], 0.063, 0.055, 8, 'mg_uarm_l');
  limb(Navy, [0.256, -0.042, 0.588], [0.250, -0.156, 0.602], 0.060, 0.078, 8, 'mg_farm_l');
  limb(Teal, [0.256, -0.119, 0.595], [0.249, -0.160, 0.603], 0.074, 0.083, 8, 'mg_cuff_l');
  icoAt(Skin, [0.050, 0.054, 0.034], [0.240, -0.180, 0.608], [0, 0.10, 0], 1, 'mg_hand_l');

  // ---- floating open tome (ink covers, parchment pages, silver fittings, crystal glyphs) ----
  const BM = TRS([0.236, -0.262, 0.736], [0.98, 0, -0.10], null);
  const localM = (loc, rot) => BM.matmul(TRS(loc, rot || null, null));
  boxWithM(Ink, [0.112, 0.152, 0.016], localM([-0.058, 0, 0.006], [0, 0.22, 0]), 0, 'mg_cover_l');
  boxWithM(Ink, [0.112, 0.152, 0.016], localM([0.058, 0, 0.006], [0, -0.22, 0]), 0, 'mg_cover_r');
  boxWithM(Parch, [0.098, 0.138, 0.022], localM([-0.055, 0, 0.024], [0, 0.22, 0]), 0, 'mg_pages_l');
  boxWithM(Parch, [0.098, 0.138, 0.022], localM([0.055, 0, 0.024], [0, -0.22, 0]), 0, 'mg_pages_r');
  boxWithM(Ink, [0.026, 0.158, 0.040], localM([0, 0, 0.010]), 0, 'mg_spine');
  boxWithM(Silver, [0.032, 0.020, 0.046], localM([0, 0.056, 0.010]), 0, 'mg_spine_band_t');
  boxWithM(Silver, [0.032, 0.020, 0.046], localM([0, -0.056, 0.010]), 0, 'mg_spine_band_b');
  for (const sx of [-1, 1]) {
    boxWithM(Silver, [0.026, 0.026, 0.024], localM([sx * 0.108, -0.064, 0.004]), 0, 'mg_book_corner');
  }
  // crystal glyphs on pages (star flat faces along page normal +Z of book)
  starBurstWithM(Crystal, 0.031, localM([-0.052, 0.004, 0.038], [-Math.PI / 2, 0.22, 0]), 0.008, 'mg_glyph_l');
  starBurstWithM(Crystal, 0.024, localM([0.060, -0.032, 0.038], [-Math.PI / 2, -0.22, 0]), 0.008, 'mg_glyph_r');
  // silver script line
  boxWithM(Silver, [0.058, 0.008, 0.006], localM([0.056, 0.044, 0.030], [0, -0.22, 0]), 0, 'mg_script_r1');
  // levitating crystal star above the pages + motes
  starBurst(Crystal, 0.040, [0.240, -0.242, 0.884], [0, 0, 0.12], 0.014, 'mg_float_star');
  icoAt(Crystal, [0.017, 0.014, 0.017], [0.240, -0.252, 0.884], null, 1, 'mg_float_core');
  icoAt(Crystal, [0.013, 0.011, 0.016], [0.168, -0.246, 0.842], null, 1, 'mg_shard_a');
  icoAt(Crystal, [0.015, 0.015, 0.018], [0.228, -0.196, 0.660], null, 1, 'mg_palm_mote');

  // ---- staff: ink shaft, silver ferrule/bands/collar/crescent, crystal, armillary rings ----
  const sx0 = -0.262, sy0 = -0.145, cz = 0.978;
  limb(Silver, [sx0, sy0, 0.0], [sx0, sy0, 0.066], 0.025, 0.019, 8, 'mg_staff_ferrule');
  limb(Ink, [sx0, sy0, 0.055], [sx0, sy0, 0.872], 0.019, 0.019, 8, 'mg_staff_shaft');
  limb(Silver, [sx0, sy0, 0.432], [sx0, sy0, 0.458], 0.026, 0.026, 8, 'mg_staff_band2');
  limb(Silver, [sx0, sy0, 0.732], [sx0, sy0, 0.764], 0.026, 0.026, 8, 'mg_staff_band3');
  limb(Ink, [sx0, sy0, 0.612], [sx0, sy0, 0.700], 0.026, 0.026, 8, 'mg_staff_grip');
  limb(Silver, [sx0, sy0, 0.852], [sx0, sy0, 0.898], 0.026, 0.046, 8, 'mg_staff_collar');
  icoAt(Crystal, [0.016, 0.012, 0.018], [sx0, sy0 - 0.040, 0.880], null, 1, 'mg_staff_gem');
  // crescent cradle cupping the crystal
  const cresPts = [], cresRad = [];
  const cresAngles = [140, 180, 220, 260, 300, 340, 380];
  const cresR = [0.008, 0.013, 0.016, 0.018, 0.016, 0.013, 0.008];
  for (let i = 0; i < cresAngles.length; i++) {
    const a = cresAngles[i] * Math.PI / 180;
    cresPts.push([sx0 + Math.cos(a) * 0.080, sy0, cz + Math.sin(a) * 0.080]);
    cresRad.push(cresR[i]);
  }
  tubePolyline(Silver, cresPts, cresRad, 5, [0, 1, 0], 'mg_staff_crescent');
  // faceted floating crystal
  diamondBlade(Crystal, [
    { z: -0.072, hw: 0.004, ht: 0.004 }, { z: -0.026, hw: 0.040, ht: 0.034 },
    { z: 0.022, hw: 0.044, ht: 0.038 }, { z: 0.084, hw: 0.004, ht: 0.004 },
  ], TRS([sx0, sy0, cz], [0, 0, 0.35], null), 'mg_crystal');
  // two tilted silver armillary rings
  torus(Silver, 0.088, 0.0075, [sx0, sy0, cz + 0.012], [0.42, 0.0, 0.15], 8, 4, 'mg_ring_a');
  torus(Silver, 0.074, 0.0065, [sx0, sy0, cz], [0.25, 1.25, 0.0], 8, 4, 'mg_ring_b');
  icoAt(Crystal, [0.013, 0.012, 0.019], [sx0 + 0.078, sy0 - 0.030, 0.928], null, 1, 'mg_staff_shard_a');

  // ---- head, dark hair/beard, pointed lined hood, silver circlet ----
  limb(Skin, [0, 0.0, 0.745], [0, -0.012, 0.820], 0.054, 0.050, 6, 'mg_neck');
  icoAt(Skin, [0.108, 0.102, 0.114], [0, -0.022, 0.864], null, 2, 'mg_head', true);
  icoAt(Skin, [0.023, 0.028, 0.022], [0, -0.122, 0.860], null, 1, 'mg_nose');
  for (const sx of [-1, 1]) {
    icoAt(Ink, [0.018, 0.010, 0.025], [sx * 0.042, -0.113, 0.879], null, 1, 'mg_eye');
    boxAt(Ink, [0.052, 0.015, 0.016], [sx * 0.044, -0.114, 0.909], [0, -sx * 0.16, 0], 0, 'mg_brow');
    limb(Ink, [sx * 0.055, -0.074, 0.952], [sx * 0.078, -0.106, 0.916], 0.030, 0.007, 5, 'mg_bang');
    limb(Ink, [sx * 0.038, -0.104, 0.826], [sx * 0.064, -0.100, 0.806], 0.017, 0.006, 5, 'mg_stache');
  }
  limb(Ink, [0, -0.078, 0.802], [0, -0.116, 0.714], 0.046, 0.008, 6, 'mg_beard');
  limb(Ink, [0, -0.082, 0.960], [0.010, -0.122, 0.922], 0.032, 0.006, 5, 'mg_bang_c');
  icoAt(Navy, [0.146, 0.140, 0.150], [0, 0.040, 0.892], null, 2, 'mg_hood', true);
  limb(Navy, [0, 0.100, 1.002], [-0.058, 0.256, 0.922], 0.064, 0.006, 6, 'mg_hood_tip');
  tubePolyline(Teal, [
    [-0.124, -0.040, 0.815], [-0.118, -0.068, 0.900], [-0.074, -0.088, 0.958],
    [0, -0.094, 0.980], [0.074, -0.088, 0.958], [0.118, -0.068, 0.900], [0.124, -0.040, 0.815],
  ], [0.024, 0.030, 0.032, 0.030, 0.032, 0.030, 0.024], 5, [0, 1, 0], 'mg_hood_rim');
  // silver circlet across the hood brow w/ crystal gem
  tubePolyline(Silver, [
    [-0.106, -0.078, 0.930], [-0.060, -0.110, 0.946], [0, -0.124, 0.952],
    [0.060, -0.110, 0.946], [0.106, -0.078, 0.930],
  ], [0.012, 0.015, 0.016, 0.015, 0.012], 5, [0, 1, 0], 'mg_circlet');
  starBurst(Silver, 0.032, [0, -0.136, 0.952], [0, 0, 0], 0.016, 'mg_circlet_star');
  icoAt(Crystal, [0.013, 0.011, 0.013], [0, -0.148, 0.952], null, 1, 'mg_circlet_gem');
}

// ---------------------------------------------------------------------------
// Stage, export, validation, QA sheets
// ---------------------------------------------------------------------------

const STAGE_TAG = ['QaKey', 'QaFill', 'QaRim', 'QaGround', 'QaCam'];

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.device = 'CPU';
  scene.cycles.samples = QA_SAMPLES;
  scene.cycles.use_denoising = true;
  scene.cycles.max_bounces = 3;
  scene.render.resolution_x = QA_TILE;
  scene.render.resolution_y = QA_TILE;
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
  curMats = []; // ground material persists across minis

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
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.52], 58, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.58], 165, [0.72, 0.84, 1.0], 1.6);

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

function partBreakdown() {
  const rows = [];
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i];
    p.data.calc_loop_triangles();
    rows.push({ n: p.name, t: p.data.loop_triangles.length });
  }
  const byName = {};
  for (const r of rows) {
    const key = r.n.replace(/_\d+$/, '').replace(/\.\d+$/, '');
    byName[key] = (byName[key] || 0) + r.t;
  }
  const agg = Object.keys(byName).map((k) => ({ k, t: byName[k] })).sort((a, b) => b.t - a.t);
  return { byName: agg, topParts: rows.sort((a, b) => b.t - a.t).slice(0, 25) };
}

function finalizeStats(name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const breakdown = partBreakdown();
  const root = D.objects.new(name, D.meshes.new(name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(name);
  if (!ob) throw new Error(`${name}: joined object missing`);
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
  const violations = [];
  if (tris > 2800) violations.push(`over triangle budget (${tris})`);
  if (matList.length > 7) violations.push(`over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.004) violations.push(`feet not grounded (minZ=${mn[2].toFixed(4)})`);
  if (mx[2] < 0.92 || mx[2] > 1.08) violations.push(`height out of range [0.92, 1.08] (maxZ=${mx[2].toFixed(4)})`);
  const lim = 0.42 + 1e-4;
  if (Math.abs(mn[0]) > lim || Math.abs(mx[0]) > lim || Math.abs(mn[1]) > lim || Math.abs(mx[1]) > lim) {
    violations.push(`footprint out of bounds min=${mn.map((v) => v.toFixed(3))} max=${mx.map((v) => v.toFixed(3))}`);
  }
  return {
    ob, tris, verts: mesh.vertices.length, materials: matList, height: +height.toFixed(3),
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
    violations, breakdown,
  };
}

async function exportMini(name, ob) {
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  const glbTris = exp.gltf ? exp.gltf.triangles : null;
  const glbMats = exp.gltf ? exp.gltf.materials : null;
  if (glbTris !== null && glbTris !== undefined && glbTris > 2800) throw new Error(`${name}: exported tris over budget (${glbTris})`);
  if (glbMats !== null && glbMats !== undefined && glbMats > 7) throw new Error(`${name}: exported materials over budget (${glbMats})`);
  return {
    path: exp.path, bytes: exp.bytes,
    glb_triangles: glbTris, glb_materials: glbMats,
    glb_primitives: exp.gltf ? exp.gltf.primitives : null,
    glb_meshes: exp.gltf ? exp.gltf.meshes : null,
    glb_nodes: exp.gltf ? exp.gltf.nodes : null,
  };
}

async function renderSheet(key) {
  const views = [
    { label: 'Hero 3/4', location: [1.40, -2.00, 1.26], target: [0, 0, 0.52], lens: 55 },
    { label: 'Front', location: [0, -2.55, 0.82], target: [0, 0, 0.52], lens: 55 },
    { label: 'Rear', location: [-1.32, 2.28, 1.18], target: [0, 0, 0.52], lens: 55 },
    { label: 'Tactical Top', location: [0.85, -1.45, 2.25], target: [0, 0, 0.46], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: QA_TILE,
    tile_height: QA_TILE,
    cols: 2,
    title: `${key} - Wave 2 Iteration QA`,
    views,
  });
  return { path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height, elapsed_ms: sheet.elapsed_ms, warnings: sheet.warnings || [] };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'archer', name: 'mini_archer', fn: buildArcher },
  { key: 'mage', name: 'mini_mage', fn: buildMage },
];

await buildStage();
const built = [];
const keptNames = [];
let report = '';
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = finalizeStats(b.name);
  built.push({ b, stats });
  keptNames.push(stats.ob.name);
  const bd = stats.breakdown.byName.map((r) => `${r.k}:${r.t}`).join(' ');
  report += `${b.name}: tris=${stats.tris} mats=${stats.materials.length} height=${stats.height} bounds=${JSON.stringify(stats.bounds)} violations=[${stats.violations.join('; ')}]\n  parts: ${bd}\n  top: ${stats.breakdown.topParts.map((r) => `${r.n}:${r.t}`).join(' ')}\n`;
  cleanupAfterBuild(keptNames);
}
if (built.some((e) => e.stats.violations.length)) {
  throw new Error('VALIDATION FAILED\n' + report);
}
const results = [];
for (const e of built) {
  for (const o of D.objects) {
    if (o.type === 'MESH' && o.name !== 'QaGround') o.hide_render = (o.name !== e.b.name);
  }
  const exp = await exportMini(e.b.name, D.objects.get(e.b.name));
  const sheet = await renderSheet(e.b.key);
  results.push({
    key: e.b.key, name: e.b.name, tris: e.stats.tris, verts: e.stats.verts,
    materials: e.stats.materials, height: e.stats.height, bounds: e.stats.bounds,
    export: exp, sheet,
  });
  const doneOb = D.objects.get(e.b.name);
  if (doneOb) { try { D.objects.remove(doneOb, { do_unlink: true }); } catch (err) {} }
}
// final cleanup: drop all mini materials and orphan meshes, keep stage only
cleanupAfterBuild([]);
for (let i = 0; i < allMats.length; i++) { try { D.materials.remove(allMats[i]); } catch (err) {} }
allMats = [];

return {
  results,
  scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`),
};
