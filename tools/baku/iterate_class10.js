// Baku Psychoscript: Wave-2 detail/uniqueness iteration for class mini
//   mini_lantern_warden.glb  (class10 / generic lantern warden guardian)
//
// Run (under the machine-wide Baku slot wrapper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-iter-class10"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class10.js
//   '
//
// Design: veteran dusk-watch guardian, clearly distinct from Draven (teal cloak,
// bare brown-haired head, round teal/amber shield, amber lantern-halberd):
//   - weathered olive hooded/layered cloak + two-tier shoulder mantle, bronze
//     hems, fold ridges, tattered hem and a big glowing lantern sigil on the back
//   - aged bronze/gold plate over slate-iron mail (cuirass, layered pauldrons,
//     tassets, greaves, knee cops, sabaton caps, brow-banded kettle helm w/ crest)
//   - grey-bearded weathered face under a bronze kettle helm with nasal guard
//   - compact heater buckler (bronze border, iron face, glowing lantern sigil)
//     instead of Draven's round shield
//   - halberd pole-lantern with axe + fluke blade and a caged hexagonal
//     pale-blue glowing lantern hung from a curved bronze hook arm
//   - gilded hip tome + twin belt pouches + harness straps w/ buckles
//
// Output: assets/models/units/mini_lantern_warden.glb (overwrite, owned)
// QA:     /tmp/baku_qa/iterate_lantern_warden.png (4-angle Cycles sheet)
// Contract: 1 joined mesh, <= 2800 tris, <= 7 Principled materials, faces -Y,
//           grounded Z=0, height 0.92..1.08, footprint within +-0.42.

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------------------
// Materials + geometry helpers (world-space baked parts, own copy)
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
  return m;
}

let parts = [];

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

function register(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  parts.push(ob);
  return ob;
}

function TRS(loc, rot, scale) {
  const T = Matrix.Translation(Vector(loc || [0, 0, 0]));
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sx = scale ? scale[0] : 1, sy = scale ? scale[1] : 1, sz = scale ? scale[2] : 1;
  return T.matmul(R).matmul(Matrix.Diagonal([sx, sy, sz, 1]));
}

function localToWorld(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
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
  if (vol < 0) { try { me.flip_normals(); } catch (e) {} }
}

const dTaperTop = (tx, ty) => (c) => { if (c.z > 0) { c.x *= tx; c.y *= ty; } };
const dTaperBot = (tx, ty) => (c) => { if (c.z < 0) { c.x *= tx; c.y *= ty; } };

function box(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Deformed unit cube stretched to `size`; deform(co) edits local [-0.5, 0.5]^3.
function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  ob.data.transform(TRS(loc, rot, size));
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Tapered limb: radius r1 at p1, r2 at p2.
function limb(mat, p1, p2, r1, r2, sides, name) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).mul(0.5);
  const q = d.normalized().to_track_quat('Z', 'Y');
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides || 6,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const m = Matrix.Translation(mid).matmul(q.to_matrix().to_4x4());
  ob.data.transform(m);
  ob.data.update();
  return register(ob, mat, name);
}

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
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

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  ob.data.transform(TRS(loc, rot, radii));
  ob.data.update();
  return register(ob, mat, name);
}

// Octahedron / diamond shard: 6 verts, 8 tris.
function octa(mat, radii, loc, rot, name) {
  const [rx, ry, rz] = radii;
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

// Extruded polygon plate from 3D polygon points `pts` + `offset` vector.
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

// Closed lofted solid from rings [{z, rx, ry, cx?, cy?}].
function ringLoft(mat, rings, sides, smooth, name) {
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
  const AN = ringIdx[rings.length - 1];
  const cN = verts.length;
  verts.push([rN.cx || 0, rN.cy || 0, rN.z]);
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([AN + s, AN + s2, cN]);
  }
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name);
}

// Tube along a 3D polyline.
function tubePolyline(mat, pts, radii, sides, refVec, name) {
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
  return register(ob, mat, name);
}

// ---------------------------------------------------------------------------
// mini_lantern_warden — weathered olive & aged-bronze dusk-watch guardian
// ---------------------------------------------------------------------------

function buildLanternWarden() {
  const Olive = makeMat('WardenOlive', '#65713a', 0.88, 0.0);
  const Bronze = makeMat('WardenBronze', '#bd9147', 0.38, 0.82);
  const Iron = makeMat('WardenIron', '#434b55', 0.50, 0.60);
  const Leather = makeMat('WardenLeather', '#603f29', 0.82, 0.0);
  const Skin = makeMat('WardenSkin', '#d59c73', 0.68, 0.0);
  const Grey = makeMat('WardenGrey', '#c8c2b4', 0.86, 0.0);
  const Glow = makeMat('WardenGlow', '#8fcbff', 0.25, 0.0, '#69b4ff', 2.0);

  // --- legs: heavy iron boots, bronze toe caps, greaves + knee cops ---
  for (const sx of [-1, 1]) {
    shape(Iron, [0.15, 0.24, 0.115], [sx * 0.115, -0.03, 0.0575], [0, 0, sx * 0.06], null, 0.024, 'lw_boot');
    box(Bronze, [0.118, 0.072, 0.055], [sx * 0.122, -0.132, 0.05], [0, 0, sx * 0.06], 0, 'lw_toecap');
    limb(Iron, [sx * 0.114, 0.0, 0.11], [sx * 0.106, 0.0, 0.40], 0.082, 0.094, 6, 'lw_leg');
    shape(Bronze, [0.10, 0.05, 0.225], [sx * 0.113, -0.083, 0.265], [-0.04, 0, 0], null, 0.016, 'lw_greave_plate');
    ico(Bronze, [0.072, 0.068, 0.07], [sx * 0.108, -0.072, 0.405], null, 1, 'lw_knee');
    octa(Iron, [0.022, 0.018, 0.026], [sx * 0.108, -0.138, 0.405], null, 'lw_knee_stud');
  }

  // --- faulds, olive tabard w/ lantern sigil, belt + buckle, pouches, gilded tome ---
  ringLoft(Iron, [
    { z: 0.395, rx: 0.228, ry: 0.178 },
    { z: 0.455, rx: 0.214, ry: 0.166 },
    { z: 0.52, rx: 0.188, ry: 0.150 },
  ], 8, false, 'lw_faulds');
  const tabC = [0, -0.160, 0.365];
  const tabR = [-0.10, 0, 0];
  shape(Olive, [0.16, 0.04, 0.34], tabC, tabR, dTaperBot(0.72, 1), 0.01, 'lw_tabard');
  box(Bronze, [0.118, 0.048, 0.03], localToWorld(tabC, tabR, [0, -0.004, -0.152]), tabR, 0, 'lw_tabard_trim');
  box(Bronze, [0.082, 0.026, 0.082], localToWorld(tabC, tabR, [0, -0.026, 0.095]), [-0.10, Math.PI / 4, 0], 0, 'lw_tabard_sigil_frame');
  octa(Glow, [0.024, 0.016, 0.032], localToWorld(tabC, tabR, [0, -0.046, 0.095]), null, 'lw_tabard_sigil_glow');
  for (const sx of [-1, 1]) {
    shape(Bronze, [0.085, 0.205, 0.20], [sx * 0.236, 0.0, 0.388], [0, sx * 0.18, 0], dTaperBot(0.8, 0.95), 0.018, 'lw_tasset');
  }
  cone(Leather, 8, 0.202, 0.202, 0.06, [0, 0, 0.548], null, 'lw_belt', [1, 0.86, 1]);
  shape(Bronze, [0.09, 0.032, 0.075], [0, -0.180, 0.548], null, null, 0.01, 'lw_buckle');
  octa(Glow, [0.02, 0.014, 0.026], [0, -0.206, 0.548], null, 'lw_buckle_gem');
  // gilded hip tome at -X front hip
  const tC = [-0.155, -0.145, 0.465];
  const tR = [0, 0, -0.25];
  shape(Iron, [0.085, 0.05, 0.12], tC, tR, null, 0.008, 'lw_tome');
  box(Bronze, [0.07, 0.046, 0.02], localToWorld(tC, tR, [0, 0.002, -0.052]), tR, 0, 'lw_tome_pages');
  octa(Glow, [0.014, 0.014, 0.026], localToWorld(tC, tR, [0, -0.03, 0.01]), null, 'lw_tome_clasp');
  // leather belt pouch at +X front hip
  const pC = [0.168, -0.135, 0.49];
  const pR = [0, 0, 0.28];
  shape(Leather, [0.08, 0.075, 0.105], pC, pR, dTaperTop(0.86, 1), 0.014, 'lw_pouch');
  octa(Bronze, [0.018, 0.014, 0.022], localToWorld(pC, pR, [0, -0.045, 0.025]), null, 'lw_pouch_clasp');
  // small second pouch at +X side hip (plain bevel-less box keeps tri budget)
  const p2C = [0.212, -0.012, 0.498];
  const p2R = [0, 0, 0.85];
  box(Leather, [0.07, 0.065, 0.09], p2C, p2R, 0, 'lw_pouch_side');
  octa(Bronze, [0.016, 0.014, 0.02], localToWorld(p2C, p2R, [0, -0.04, 0.02]), null, 'lw_pouch_side_clasp');

  // --- slate-iron cuirass, bronze breastplate, gorget, chest sigil, harness straps ---
  ringLoft(Iron, [
    { z: 0.555, rx: 0.185, ry: 0.148 },
    { z: 0.65, rx: 0.207, ry: 0.160 },
    { z: 0.76, rx: 0.233, ry: 0.176 },
    { z: 0.835, rx: 0.188, ry: 0.145 },
    { z: 0.875, rx: 0.12, ry: 0.10 },
  ], 8, false, 'lw_cuirass');
  shape(Bronze, [0.31, 0.07, 0.22], [0, -0.148, 0.705], null, dTaperBot(0.76, 1), 0.022, 'lw_breastplate');
  cone(Bronze, 8, 0.138, 0.105, 0.06, [0, 0.0, 0.862], null, 'lw_gorget', [1, 0.84, 1]);
  cone(Iron, 8, 0.146, 0.143, 0.026, [0, 0.0, 0.834], null, 'lw_gorget_ring', [1, 0.84, 1]);
  // bronze-framed glowing lantern sigil on the breastplate
  box(Bronze, [0.088, 0.028, 0.088], [0, -0.19, 0.722], [0, Math.PI / 4, 0], 0, 'lw_chest_sigil_frame');
  octa(Glow, [0.028, 0.02, 0.042], [0, -0.208, 0.722], null, 'lw_chest_sigil_glow');
  for (const sx of [-1, 1]) {
    octa(Glow, [0.015, 0.012, 0.02], [sx * 0.106, -0.19, 0.778], null, 'lw_rune_stud');
    box(Leather, [0.038, 0.03, 0.165], [sx * 0.13, -0.176, 0.675], [0, 0, 0], 0, 'lw_harness_strap');
    octa(Bronze, [0.022, 0.014, 0.022], [sx * 0.13, -0.198, 0.70], null, 'lw_harness_buckle');
  }

  // --- olive shoulder mantle w/ bronze hem ---
  ringLoft(Olive, [
    { z: 0.882, rx: 0.10, ry: 0.09 },
    { z: 0.852, rx: 0.16, ry: 0.125 },
    { z: 0.812, rx: 0.235, ry: 0.17 },
    { z: 0.778, rx: 0.268, ry: 0.19 },
  ], 8, false, 'lw_mantle');
  cone(Bronze, 8, 0.271, 0.265, 0.022, [0, 0, 0.770], null, 'lw_mantle_trim', [1, 0.712, 1]);

  // --- layered bronze pauldrons over iron lames ---
  for (const sx of [-1, 1]) {
    shape(Bronze, [0.215, 0.265, 0.125], [sx * 0.262, 0.0, 0.862], [0, sx * 0.30, 0], dTaperBot(0.86, 0.92), 0.034, 'lw_pauldron');
    shape(Iron, [0.17, 0.225, 0.072], [sx * 0.292, 0.0, 0.795], [0, sx * 0.50, 0], null, 0.022, 'lw_pauldron_lame');
    octa(Bronze, [0.028, 0.02, 0.028], [sx * 0.258, -0.137, 0.862], null, 'lw_pauldron_stud');
  }

  // --- long olive cloak: 3 overlapping tapered panels, bronze hem, folds, tatters, back sigil ---
  const c1C = [0, 0.19, 0.70], c1R = [0.12, 0, 0];
  shape(Olive, [0.50, 0.065, 0.36], c1C, c1R, dTaperTop(0.82, 1), 0.016, 'lw_cloak_upper');
  const c2C = [0.015, 0.245, 0.47], c2R = [0.15, 0, 0.04];
  shape(Olive, [0.55, 0.065, 0.38], c2C, c2R, dTaperTop(0.88, 1), 0.016, 'lw_cloak_mid');
  const c3C = [0.045, 0.275, 0.255], c3R = [0.16, 0, 0.07];
  shape(Olive, [0.52, 0.06, 0.27], c3C, c3R, dTaperTop(0.93, 1), 0.012, 'lw_cloak_low');
  box(Bronze, [0.525, 0.066, 0.032], localToWorld(c3C, c3R, [0, 0.004, -0.122]), c3R, 0, 'lw_cloak_hem');
  for (const tx of [-0.16, 0.0, 0.16]) {
    cone(Olive, 4, 0.06, 0.0, 0.14, [0.045 + tx, 0.30, 0.105], [Math.PI, 0, 0.07], 'lw_cloak_tatter');
  }
  for (const dx of [-0.145, 0.145]) {
    shape(Olive, [0.055, 0.032, 0.44], [0.015 + dx, 0.29, 0.42], [0.155, 0, 0.035], null, 0.012, 'lw_cloak_fold');
  }
  // big glowing lantern sigil with bronze frame/cap/drop on the cloak back
  const sigZ = 0.078;
  const sigC = localToWorld(c2C, c2R, [0, 0.036, sigZ]);
  box(Bronze, [0.135, 0.032, 0.135], sigC, [0.15, Math.PI / 4, 0.04], 0, 'lw_cloak_sigil_frame');
  octa(Glow, [0.038, 0.026, 0.052], localToWorld(c2C, c2R, [0, 0.058, sigZ]), [0.15, 0, 0.04], 'lw_cloak_sigil_glow');
  box(Bronze, [0.06, 0.03, 0.022], localToWorld(c2C, c2R, [0, 0.04, sigZ + 0.11]), [0.15, 0, 0.04], 0, 'lw_cloak_sigil_cap');
  octa(Bronze, [0.02, 0.022, 0.034], localToWorld(c2C, c2R, [0, 0.04, sigZ - 0.105]), null, 'lw_cloak_sigil_drop');

  // --- arms: bronze vambraces/couters/gauntlets over iron sleeves ---
  const handR = [0.300, -0.172, 0.625];
  limb(Iron, [0.25, 0.0, 0.795], [0.332, -0.058, 0.69], 0.08, 0.068, 6, 'lw_uarm_r');
  ico(Bronze, [0.064, 0.064, 0.064], [0.332, -0.058, 0.69], null, 1, 'lw_couter_r');
  limb(Iron, [0.332, -0.058, 0.69], handR, 0.068, 0.056, 6, 'lw_farm_r');
  limb(Bronze, [0.324, -0.087, 0.674], [0.305, -0.155, 0.635], 0.075, 0.065, 6, 'lw_vambrace_r');
  ico(Bronze, [0.06, 0.062, 0.064], handR, null, 1, 'lw_gauntlet_r');

  const handL = [-0.262, -0.180, 0.625];
  limb(Iron, [-0.25, 0.0, 0.795], [-0.315, -0.052, 0.69], 0.08, 0.068, 6, 'lw_uarm_l');
  ico(Bronze, [0.064, 0.064, 0.064], [-0.315, -0.052, 0.69], null, 1, 'lw_couter_l');
  limb(Iron, [-0.315, -0.052, 0.69], handL, 0.068, 0.056, 6, 'lw_farm_l');
  limb(Bronze, [-0.307, -0.081, 0.674], [-0.270, -0.161, 0.635], 0.075, 0.065, 6, 'lw_vambrace_l');
  ico(Bronze, [0.058, 0.06, 0.062], handL, null, 1, 'lw_gauntlet_l');

  // --- compact heater buckler on -X forearm: bronze border, iron face, glow sigil ---
  plate(Bronze, [
    [-0.388, -0.262, 0.742], [-0.156, -0.262, 0.742], [-0.145, -0.262, 0.692],
    [-0.180, -0.262, 0.565], [-0.272, -0.262, 0.468], [-0.364, -0.262, 0.565], [-0.399, -0.262, 0.692],
  ], [0, 0.045, 0], 0, 'lw_buckler_rim');
  plate(Iron, [
    [-0.356, -0.276, 0.722], [-0.188, -0.276, 0.722], [-0.178, -0.276, 0.686],
    [-0.203, -0.276, 0.582], [-0.272, -0.276, 0.498], [-0.341, -0.276, 0.582], [-0.366, -0.276, 0.686],
  ], [0, 0.03, 0], 0, 'lw_buckler_face');
  box(Bronze, [0.082, 0.024, 0.082], [-0.272, -0.284, 0.63], [0, Math.PI / 4, 0], 0, 'lw_buckler_sigil_frame');
  octa(Glow, [0.024, 0.016, 0.036], [-0.272, -0.298, 0.63], null, 'lw_buckler_sigil_glow');
  for (const sx of [-1, 1]) {
    octa(Bronze, [0.017, 0.014, 0.017], [-0.272 + sx * 0.07, -0.285, 0.698], null, 'lw_buckler_stud');
  }

  // --- head: grey-bearded veteran under a bronze kettle helm w/ crest + nasal ---
  limb(Skin, [0, 0, 0.845], [0, -0.01, 0.90], 0.058, 0.056, 6, 'lw_neck');
  cone(Iron, 8, 0.142, 0.118, 0.11, [0, 0.014, 0.90], null, 'lw_mail_coif', [1, 0.88, 1]);
  ico(Skin, [0.098, 0.095, 0.104], [0, -0.045, 0.935], null, 2, 'lw_face');
  shape(Grey, [0.15, 0.075, 0.125], [0, -0.095, 0.872], [0.14, 0, 0], dTaperBot(0.5, 0.85), 0.022, 'lw_beard');
  cone(Grey, 4, 0.04, 0.0, 0.07, [0, -0.118, 0.822], [Math.PI, 0, 0], 'lw_beard_tuft');
  for (const sx of [-1, 1]) {
    box(Grey, [0.06, 0.028, 0.024], [sx * 0.044, -0.143, 0.90], [0, sx * 0.28, 0], 0, 'lw_moustache');
    box(Iron, [0.034, 0.018, 0.018], [sx * 0.041, -0.132, 0.94], [0, 0, 0], 0, 'lw_eye');
    box(Grey, [0.054, 0.02, 0.02], [sx * 0.043, -0.135, 0.961], [0, -sx * 0.22, 0], 0, 'lw_brow');
  }
  ico(Bronze, [0.122, 0.12, 0.075], [0, -0.015, 0.992], null, 2, 'lw_helm_dome');
  cone(Bronze, 8, 0.195, 0.178, 0.026, [0, -0.015, 0.991], null, 'lw_helm_brim');
  shape(Bronze, [0.026, 0.20, 0.052], [0, -0.005, 1.048], null, dTaperTop(0.8, 0.78), 0.008, 'lw_helm_crest');
  shape(Bronze, [0.034, 0.034, 0.105], [0, -0.148, 0.946], [0.05, 0, 0], null, 0.008, 'lw_nasal');
  octa(Glow, [0.015, 0.012, 0.02], [0, -0.132, 1.022], null, 'lw_helm_rune');
  // bunched olive cowl/hood roll draped behind the helm, between brim and cloak
  cone(Olive, 8, 0.155, 0.11, 0.09, [0, 0.10, 0.93], [0.35, 0, 0], 'lw_hood_roll', [1, 0.85, 1]);

  // --- tall pole-lantern halberd: axe + fluke + spearhead + hooked caged lantern ---
  const PB = [0.318, -0.155, 0.0], PT = [0.292, -0.168, 0.905];
  const along = (t) => [PB[0] + (PT[0] - PB[0]) * t, PB[1] + (PT[1] - PB[1]) * t, PB[2] + (PT[2] - PB[2]) * t];
  limb(Leather, PB, PT, 0.026, 0.024, 6, 'lw_haft');
  cone(Iron, 6, 0.038, 0.03, 0.085, [PB[0] - 0.001, PB[1] - 0.0004, 0.0425], null, 'lw_ferrule');
  for (const t of [0.18, 0.82]) {
    const p = along(t);
    cone(Bronze, 6, 0.032, 0.032, 0.034, p, null, 'lw_haft_band');
  }
  cone(Iron, 6, 0.04, 0.03, 0.075, [0.29, -0.169, 0.915], null, 'lw_socket');
  octa(Iron, [0.052, 0.024, 0.085], [0.288, -0.17, 0.988], null, 'lw_spearhead');
  plate(Iron, [
    [0.292, -0.176, 0.952], [0.352, -0.176, 0.972], [0.398, -0.176, 0.922],
    [0.397, -0.176, 0.842], [0.356, -0.176, 0.798], [0.300, -0.176, 0.832],
  ], [0, 0.042, 0], 0, 'lw_axe_blade');
  plate(Iron, [
    [0.292, -0.176, 0.948], [0.248, -0.176, 0.963], [0.224, -0.176, 0.93],
    [0.256, -0.176, 0.904], [0.29, -0.176, 0.902],
  ], [0, 0.036, 0], 0, 'lw_axe_fluke');
  box(Bronze, [0.055, 0.062, 0.11], [0.29, -0.155, 0.888], [0, 0, 0], 0, 'lw_axe_collar');
  octa(Bronze, [0.02, 0.012, 0.02], [0.345, -0.182, 0.93], null, 'lw_blade_rivet_a');
  octa(Bronze, [0.02, 0.012, 0.02], [0.35, -0.182, 0.86], null, 'lw_blade_rivet_b');
  // curved bronze hook arm reaching in front of the chest
  tubePolyline(Bronze, [
    [0.298, -0.166, 0.848], [0.262, -0.176, 0.884], [0.216, -0.196, 0.898],
    [0.180, -0.216, 0.888], [0.166, -0.226, 0.862],
  ], [0.017, 0.016, 0.014, 0.012, 0.01], 4, [0, 1, 0], 'lw_lantern_arm');
  limb(Bronze, [0.166, -0.226, 0.866], [0.165, -0.228, 0.846], 0.008, 0.008, 4, 'lw_lantern_link');
  // caged hexagonal pale-blue lantern (roof, glowing glass, base, finial, 4 bars)
  const Lx = 0.165, Ly = -0.228;
  cone(Bronze, 6, 0.064, 0.026, 0.052, [Lx, Ly, 0.832], null, 'lw_lantern_roof');
  octa(Bronze, [0.016, 0.016, 0.018], [Lx, Ly, 0.866], null, 'lw_lantern_ring');
  cone(Glow, 6, 0.042, 0.048, 0.092, [Lx, Ly, 0.760], null, 'lw_lantern_glass');
  cone(Bronze, 6, 0.03, 0.05, 0.03, [Lx, Ly, 0.702], null, 'lw_lantern_base');
  octa(Bronze, [0.018, 0.018, 0.028], [Lx, Ly, 0.674], null, 'lw_lantern_finial');
  for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + (i * Math.PI) / 2;
    const bx = Lx + Math.cos(a) * 0.052, by = Ly + Math.sin(a) * 0.052;
    limb(Bronze, [bx, by, 0.712], [bx, by, 0.808], 0.008, 0.008, 4, 'lw_lantern_bar');
  }
}

// ---------------------------------------------------------------------------
// QA stage, validation, export, contact sheet
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 32;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 512;
  C.scene.render.resolution_y = 512;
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
  const gm = makeMat('MiniQaGroundMat', '#2c3440', 0.92, 0.0);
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

const KEY = 'lantern_warden';
const NAME = 'mini_lantern_warden';
const HEIGHT_BAND = [0.92, 1.08];

async function finalizeAndExport() {
  if (!parts.length) throw new Error(`${NAME}: no parts`);
  const root = D.objects.new(NAME, D.meshes.new(NAME));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(NAME);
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
  const problems = [];
  if (tris > 2800) problems.push(`over triangle budget (${tris} > 2800)`);
  if (matList.length > 7) problems.push(`over material budget (${matList.length} > 7)`);
  if (Math.abs(mn[2]) > 0.003) problems.push(`not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < HEIGHT_BAND[0] || mx[2] > HEIGHT_BAND[1]) {
    problems.push(`height ${mx[2].toFixed(4)} outside ${HEIGHT_BAND[0]}-${HEIGHT_BAND[1]}`);
  }
  const fp = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (fp > 0.42) problems.push(`footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  if (problems.length) {
    throw new Error(`${NAME}: VALIDATION FAILED: ${problems.join('; ')} | tris=${tris} mats=${matList.length} min=${mn.map((v) => v.toFixed(4))} max=${mx.map((v) => v.toFixed(4))}`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${NAME}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  return {
    tris,
    verts: mesh.vertices.length,
    materialCount: matList.length,
    materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    glb: {
      path: exp.path,
      bytes: exp.bytes,
      triangles: exp.gltf ? exp.gltf.triangles : null,
      materials: exp.gltf ? exp.gltf.materials : null,
      primitives: exp.gltf ? exp.gltf.primitives : null,
    },
  };
}

async function renderSheet(zmax) {
  const s = zmax / 1.02;
  const tz = zmax * 0.5;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${KEY}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${KEY} - Iteration Pass (class10)`,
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

await buildStage();
parts = [];
buildLanternWarden();
const stats = await finalizeAndExport();
const sheet = await renderSheet(stats.bounds.max[2]);
return { key: KEY, name: NAME, stats, sheet };
