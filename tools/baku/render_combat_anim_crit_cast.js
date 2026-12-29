// Baku Psychoscript: side-view 3D-rendered flipbook strip for the specialized
// CRITICAL-HIT "cast" style (overcharged crit spell for the violet/cyan/gold mage).
//
// Outputs (assembled afterwards with tools/baku/assemble_combat_anim_crit_cast.sh):
//   /tmp/baku_canim_crit_cast/crit_cast_0..7.png   (320x320 RGBA each)
//   /tmp/baku_qa/sheet_anim_crit_cast.png          (4x2 QA contact sheet)
//   assets/animations/combat/crit_cast.png         (2560x320 RGBA strip)
//
// Locked camera / anchor contract (identical to the normal cast strip):
//   ortho camera at [0, -6, 0.68], target [0, 0, 0.68], ortho_scale 1.7
//   320x320 px, transparent film, character root at origin (front = +X world,
//   z = 0 feet), ground z=0 -> y~288 px, x=0 -> x~160 px.
//
// Exact run instructions (from repo root) — wrap in /tmp/opencode/baku_slot_run.sh:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   BA=~/.local/bin/ba
//   session="ds-baku-crit-cast"
//   $BA --session "$session" script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_combat_anim_crit_cast.js
//   $BA --session "$session" session.shutdown
//   bash tools/baku/assemble_combat_anim_crit_cast.sh
//
// Optional params for fast iteration (pass with --params '{"frames":[1,3,4]}'):
//   frames: [0..7] subset; sheet is only built when all 8 frames are rendered.
//   bloom: false to disable compositor glare.
//
// 8-frame crit timing (phase = idx / 7):
//   idx0: gather — staff raised, first golden/violet/cyan rune rings forming behind,
//         small 4-layer orb at the chest, orbiting sigils/motes + charge streaks,
//         crystal halo igniting.
//   idx1: full charge swell — deep coil, four spinning rune rings, big violet/cyan/
//         gold orb at staff/chest, converging streams, orbiting sigils, halo bright.
//   idx2: explosive release — deep forward lunge, launch starburst + 3 burst rings
//         at the cast hand, orb erupts forward trailing a thick violet/cyan/gold tail.
//   idx3: signature flight — orb right of centre in front of its long 4-layer comet
//         tail (violet rim, cyan band, gold band, pale core + flank strands + energy
//         rings), tall starburst, triple burst ring, orbiting sigils.
//   idx4: impact — orb far right inside its largest gold/violet/cyan starburst + rings.
//   idx5: aftermath — orb dissipating at far right, thin expanding rings, falling embers.
//   idx6: recovery — staff settling, scattered embers fading.
//   idx7: clean rest stance (matches normal cast rest pose).
//
// Tail layering note: the 4 tail cones are stacked in camera depth behind the orb
// (outer violet farthest, pale core nearest) so all colour bands stay visible while
// the orb face itself renders in front. Rune rings sit behind the mage; the orb,
// tail, bursts and motes render in front of the near arm (root-local -X = camera).

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const OUT_DIR = '/tmp/baku_canim_crit_cast';
const QA_DIR = '/tmp/baku_qa';
const RES = 320;
const N_FRAMES = 8;
const STYLE = 'crit_cast';
const P = (typeof params !== 'undefined' && params && typeof params === 'object') ? params : {};

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;

function hash01(n) {
  const x = Math.sin(n * 127.1 + 311.7) * 43758.5453123;
  return x - Math.floor(x);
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
  bs.inputs.get('Metallic').default_value = metal || 0;
  if (emitHex) {
    bs.inputs.get('Emission Color').default_value = [...lin(emitHex), 1];
    bs.inputs.get('Emission Strength').default_value = emitStrength || 1.0;
  }
  m.diffuse_color = [...lin(hex), 1];
  return m;
}

function setEmit(mat, strength) {
  const bs = mat.node_tree.nodes.get('Principled BSDF');
  if (bs) bs.inputs.get('Emission Strength').default_value = strength;
  try { mat.node_tree.update_tag(); } catch (e) {}
}

// ---------------------------------------------------------------------------
// Scene / stage (identical to the normal ranged/cast strip)
// ---------------------------------------------------------------------------
function clearScene() {
  for (const ob of [...D.objects]) D.objects.remove(ob, { do_unlink: true });
  for (const m of [...D.meshes]) { try { D.meshes.remove(m); } catch (e) {} }
  for (const m of [...D.materials]) { try { D.materials.remove(m); } catch (e) {} }
  for (const ng of [...D.node_groups]) { try { D.node_groups.remove(ng); } catch (e) {} }
  for (const l of [...D.lights]) { try { D.lights.remove(l); } catch (e) {} }
  for (const c of [...D.cameras]) { try { D.cameras.remove(c); } catch (e) {} }
  for (const w of [...D.worlds]) { try { D.worlds.remove(w); } catch (e) {} }
}

function addAreaLight(name, loc, target, energy, color, size) {
  bpy.ops.object.light_add({ type: 'AREA', location: loc });
  const l = C.active_object;
  l.name = name;
  l.data.energy = energy;
  l.data.color = color;
  l.data.size = size;
  l.rotation_euler = Vector(target).sub(Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
  return l;
}

function setupStage() {
  clearScene();
  const sc = C.scene;
  sc.render.engine = 'BLENDER_EEVEE';
  sc.eevee.taa_render_samples = 32;
  try { sc.eevee.use_shadows = true; } catch (e) {}
  try { sc.eevee.use_raytracing = false; } catch (e) {}
  sc.render.resolution_x = RES;
  sc.render.resolution_y = RES;
  sc.render.resolution_percentage = 100;
  sc.render.film_transparent = true;
  sc.render.image_settings.file_format = 'PNG';
  sc.render.image_settings.color_mode = 'RGBA';
  sc.render.image_settings.color_depth = '8';
  try { sc.render.image_settings.compression = 30; } catch (e) {}
  try { sc.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { sc.view_settings.look = 'AgX - Punchy'; } catch (e) {
    try { sc.view_settings.look = 'AgX - Medium High Contrast'; } catch (e2) {}
  }
  try { sc.view_settings.exposure = 0.20; } catch (e) {}

  // World: dark cool ambient only (film_transparent hides it from the image).
  const world = D.worlds.new('AnimWorld');
  sc.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.032, 0.040, 0.075, 1];
  bg.inputs.get('Strength').default_value = 0.65;

  // Locked orthographic side camera (faces +Y; character faces screen-right +X).
  const camData = D.cameras.new('SideCam');
  camData.type = 'ORTHO';
  camData.ortho_scale = 1.7;
  camData.clip_start = 0.1;
  camData.clip_end = 40;
  const cam = D.objects.new('SideCam', camData);
  sc.collection.objects.link(cam);
  cam.location = [0, -6, 0.68];
  cam.rotation_euler = Vector([0, 0, 0.68]).sub(Vector([0, -6, 0.68])).to_track_quat('-Z', 'Y').to_euler();
  sc.camera = cam;

  // Warm key (camera-left / above), cool fill (front-right), strong cool rim (back).
  addAreaLight('KeyWarm', [-2.0, -3.0, 2.5], [0.12, 0, 0.74], 300, [1.0, 0.80, 0.58], 2.4);
  addAreaLight('FillCool', [2.5, -2.6, 1.35], [0.15, 0, 0.72], 115, [0.55, 0.72, 1.0], 3.0);
  addAreaLight('RimCool', [0.8, 2.6, 2.2], [0.0, 0, 0.78], 210, [0.50, 0.70, 1.0], 1.6);
  addAreaLight('WarmBounce', [1.2, -2.0, 0.25], [0.1, 0, 0.55], 45, [1.0, 0.72, 0.48], 1.8);

  setupBloom();
}

function setupBloom() {
  if (P.bloom === false) return;
  try {
    const t = D.node_groups.new('AnimComp', 'CompositorNodeTree');
    t.interface.new_socket({ name: 'Image', in_out: 'OUTPUT', socket_type: 'NodeSocketColor' });
    const rl = t.nodes.new('CompositorNodeRLayers');
    const gl = t.nodes.new('CompositorNodeGlare');
    gl.inputs.get('Type').default_value = 'Bloom';
    try { gl.inputs.get('Quality').default_value = 'Medium'; } catch (e) {}
    gl.inputs.get('Threshold').default_value = 1.0;
    try { gl.inputs.get('Smoothness').default_value = 0.3; } catch (e) {}
    gl.inputs.get('Strength').default_value = 0.30;
    gl.inputs.get('Size').default_value = 0.30;
    try { gl.inputs.get('Saturation').default_value = 1.0; } catch (e) {}
    const out = t.nodes.new('NodeGroupOutput');
    t.links.new(rl.outputs.get('Image'), gl.inputs.get('Image'));
    t.links.new(gl.outputs.get('Image'), out.inputs.get('Image'));
    C.scene.compositing_node_group = t;
    C.scene.render.use_compositing = true;
  } catch (e) {
    try { C.scene.render.use_compositing = false; } catch (e2) {}
  }
}

// ---------------------------------------------------------------------------
// Primitive builders (geometry baked in parent-local coordinates)
// ---------------------------------------------------------------------------
function addBevel(ob, width) {
  const mod = ob.modifiers.new({ name: 'Bevel', type: 'BEVEL' });
  mod.width = width;
  mod.segments = 2;
  mod.limit_method = 'ANGLE';
  mod.angle_limit = 0.6;
}

function finish(ob, name, mat, parent, smooth, bevel) {
  ob.name = name;
  if (ob.data) {
    if (bevel) addBevel(ob, bevel);
    if (smooth) ob.data.shade_smooth();
    if (mat) ob.data.materials.append(mat);
    ob.data.update();
  }
  if (parent) ob.parent = parent;
  return ob;
}

function xformMesh(ob, size, loc, rot) {
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const M = Matrix.Translation(Vector(loc || [0, 0, 0])).matmul(e)
    .matmul(Matrix.Diagonal([size[0], size[1], size[2], 1]));
  ob.data.transform(M);
  return ob;
}

function meshBox(name, mat, size, loc, rot, parent, bevel, deform) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  xformMesh(ob, size, loc, rot);
  return finish(ob, name, mat, parent, false, bevel);
}

function meshSphere(name, mat, radii, loc, parent, opts) {
  const o = opts || {};
  bpy.ops.mesh.primitive_uv_sphere_add({ segments: o.seg || 18, ring_count: o.ring || 10, radius: 1 });
  const ob = C.active_object;
  xformMesh(ob, radii, loc, o.rot);
  return finish(ob, name, mat, parent, true, 0);
}

function meshIco(name, mat, radii, loc, parent, rot, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: 1, radius: 1 });
  const ob = C.active_object;
  xformMesh(ob, radii, loc, rot);
  return finish(ob, name, mat, parent, !!smooth, 0);
}

function meshTorus(name, mat, major, minor, loc, rot, parent, scale, smooth) {
  bpy.ops.mesh.primitive_torus_add({
    major_segments: 28, minor_segments: 8, major_radius: major, minor_radius: minor,
  });
  const ob = C.active_object;
  xformMesh(ob, scale || [1, 1, 1], loc, rot);
  return finish(ob, name, mat, parent, smooth !== false, 0);
}

function meshCone(name, mat, sides, r1, r2, depth, loc, rot, parent, smooth, scl) {
  bpy.ops.mesh.primitive_cone_add({ vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN' });
  const ob = C.active_object;
  xformMesh(ob, scl || [1, 1, 1], loc, rot);
  return finish(ob, name, mat, parent, !!smooth, 0);
}

function meshCylBetween(name, mat, sides, r1, r2, p1, p2, parent, smooth) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({ vertices: sides, radius1: r1, radius2: r2, depth: len, end_fill_type: 'TRIFAN' });
  const ob = C.active_object;
  const q = axis.div(len).to_track_quat('Z', 'Y').to_matrix().to_4x4();
  ob.data.transform(Matrix.Translation(mid).matmul(q));
  return finish(ob, name, mat, parent, !!smooth, 0);
}

function meshStrut(name, mat, p1, p2, w, d, parent, bevel, upHint) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const a = Vector(p1), b = Vector(p2);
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
    [ex.x * len, ey.x * d, ez.x * w, mid.x],
    [ex.y * len, ey.y * d, ez.y * w, mid.y],
    [ex.z * len, ey.z * d, ez.z * w, mid.z],
    [0, 0, 0, 1],
  ]);
  ob.data.transform(M);
  return finish(ob, name, mat, parent, false, bevel);
}

function meshPlate(name, mat, pts, offset, parent, bevel) {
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
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return finish(ob, name, mat, parent, false, bevel);
}

function makeEmpty(name, parent, loc, rot) {
  const e = D.objects.new(name, null);
  e.empty_display_size = 0.04;
  C.scene.collection.objects.link(e);
  if (parent) e.parent = parent;
  e.location = loc || [0, 0, 0];
  if (rot) e.rotation_euler = rot;
  return e;
}

// Tapered cone along +Y: base radius rBase at y=0, tip radius rTip at y=1.
// Scale object as [w, length, w].
function coneAlongY(name, mat, rBase, rTip, sides, parent) {
  bpy.ops.mesh.primitive_cone_add({ vertices: sides || 10, radius1: rBase, radius2: rTip, depth: 1, end_fill_type: 'TRIFAN' });
  const ob = C.active_object;
  ob.name = name;
  const M = Euler([-Math.PI / 2, 0, 0], 'XYZ').to_matrix().to_4x4().matmul(Matrix.Translation(Vector([0, 0, 0.5])));
  ob.data.transform(M);
  if (mat) ob.data.materials.append(mat);
  if (parent) ob.parent = parent;
  ob.data.update();
  return ob;
}

function setVisible(objs, on) {
  for (const ob of objs) ob.hide_render = !on;
}

function buildBurst(name, mat, count, len, rad, parent, phase) {
  const pivot = makeEmpty(name, parent, [0, 0, 0]);
  const meshes = [];
  for (let i = 0; i < count; i++) {
    const a = (i / count) * Math.PI * 2 + (phase || 0.35);
    const long = (i % 2 === 0) ? 1.0 : 0.64;
    const Li = len * long;
    const off = 0.05;
    const loc = [((i % 3) - 1) * 0.012, -Math.sin(a) * (off + Li * 0.5), Math.cos(a) * (off + Li * 0.5)];
    const ob = meshCone(`${name}_ray${i}`, mat, 6, rad, 0.002, Li, loc, [a, 0, 0], pivot, false);
    meshes.push(ob);
  }
  const core = meshIco(`${name}_core`, mat, [rad * 1.9, rad * 1.9, rad * 1.9], [0, 0, 0], pivot, null, true);
  meshes.push(core);
  return { pivot, meshes, mat };
}

// Emissive rune ring lying in the screen plane (root-local Y-Z), with rune
// glyphs (radial ticks, diamonds, outward spikes) that spin with the pivot.
function buildRuneRing(name, mat, R, minor, glyphCount, parent, phase) {
  const pivot = makeEmpty(name, parent, [0, 0, 0]);
  const torus = meshTorus(`${name}_ring`, mat, R, minor, [0, 0, 0], [0, Math.PI / 2, 0], pivot);
  const parts = [torus];
  const gRad = R * 0.135, gWide = R * 0.042, gDepth = R * 0.060;
  for (let i = 0; i < glyphCount; i++) {
    const a = (i / glyphCount) * Math.PI * 2 + (phase || 0);
    const kind = i % 3;
    let g;
    if (kind === 0) {
      g = meshBox(`${name}_g${i}`, mat, [gDepth, gRad, gWide],
        [0, Math.cos(a) * R, Math.sin(a) * R], [a, 0, 0], pivot, gWide * 0.24);
    } else if (kind === 1) {
      const d = gWide * 2.15;
      g = meshBox(`${name}_g${i}`, mat, [gDepth, d, d],
        [0, Math.cos(a) * R, Math.sin(a) * R], [a + Math.PI / 4, 0, 0], pivot, gWide * 0.24);
    } else {
      const rr = R * 1.050;
      g = meshCone(`${name}_g${i}`, mat, 4, gWide * 0.72, 0.0015, gRad * 0.55,
        [0, Math.cos(a) * rr, Math.sin(a) * rr], [a - Math.PI / 2, 0, 0], pivot, false);
    }
    parts.push(g);
  }
  return { pivot, parts, R, mat, name };
}

// ---------------------------------------------------------------------------
// IK / pose helpers
// ---------------------------------------------------------------------------
function rootToPelvis(pt, pelvisLoc, lean) {
  const x = pt[0] - pelvisLoc[0];
  const y = pt[1] - pelvisLoc[1];
  const z = pt[2] - pelvisLoc[2];
  const c = Math.cos(lean), s = Math.sin(lean);
  return new Vector([x, y * c + z * s, -y * s + z * c]);
}

function solveArmIK(shoulder, elbow, L1, L2, target, pole) {
  const S = Vector(shoulder.location);
  const T = Vector(target);
  let d = T.sub(S);
  let L = d.length;
  const maxLen = L1 + L2 - 0.003;
  const minLen = Math.abs(L1 - L2) + 0.02;
  if (L > maxLen) { d = d.mul(maxLen / L); L = maxLen; }
  if (L < minLen) { d = d.mul(minLen / Math.max(L, 1e-5)); L = minLen; }
  const dir = d.div(L);
  const Tc = S.add(d);
  const a = (L1 * L1 - L2 * L2 + L * L) / (2 * L);
  const h = Math.sqrt(Math.max(0, L1 * L1 - a * a));
  let pv = Vector(pole);
  pv = pv.sub(dir.mul(pv.dot(dir)));
  if (pv.length < 1e-5) pv = Vector([0, 0, -1]).sub(dir.mul(Vector([0, 0, -1]).dot(dir)));
  pv = pv.div(Math.max(pv.length, 1e-5));
  const E = S.add(dir.mul(a)).add(pv.mul(h));
  const n1 = E.sub(S).div(L1);
  const n2 = Tc.sub(E).div(L2);
  const q1 = n1.to_track_quat('-Z', 'Y');
  shoulder.rotation_euler = q1.to_euler('XYZ');
  const n2Local = q1.to_matrix().inverted().matmul(n2);
  const q2 = n2Local.to_track_quat('-Z', 'Y');
  elbow.rotation_euler = q2.to_euler('XYZ');
  return { T: Tc, E };
}

// ===========================================================================
// CRIT "cast" — overcharged crit mage rig (same body as normal cast)
// ===========================================================================
const M_ARM_L1 = 0.195;
const M_ARM_L2 = 0.185;

function buildCritMage() {
  const M = {};
  // ---- character materials (same palette as normal cast) ----
  M.violet = makeMat('m_violet', '#4a31b8', 0.66, 0.0);
  M.violetLt = makeMat('m_violetLt', '#6c50e0', 0.60, 0.0);
  M.indigo = makeMat('m_indigo', '#231a6c', 0.72, 0.0);
  M.gold = makeMat('m_gold', '#e2a83c', 0.30, 0.75);
  M.skin = makeMat('m_skin', '#deaa82', 0.58, 0.0);
  M.hair = makeMat('m_hair', '#bfb0ea', 0.50, 0.0);
  M.eye = makeMat('m_eye', '#151238', 0.25, 0.0);
  M.eyeGlint = makeMat('m_eyeGlint', '#6feaff', 0.25, 0.0, '#6feaff', 1.5);
  M.wood = makeMat('m_wood', '#3f2a3e', 0.60, 0.0);
  M.leather = makeMat('m_leather', '#30202f', 0.75, 0.0);
  M.skirtLining = makeMat('m_lining', '#2a2278', 0.75, 0.0);
  M.crystal = makeMat('m_crystal', '#1fb8e8', 0.20, 0.0, '#12c4ff', 1.3);
  M.crystalCore = makeMat('m_crystalCore', '#d0ffff', 0.20, 0.0, '#c8fbff', 1.8);

  // ---- crit VFX materials: dark diffuse bases + deep saturated emission
  //      colours; moderate strengths keep rich violet / cyan / gold under AgX ----
  M.haloGold = makeMat('c_haloGold', '#5c3c00', 0.35, 0.0, '#ffb000', 1.0);
  M.haloCyan = makeMat('c_haloCyan', '#04407a', 0.35, 0.0, '#00aaff', 1.0);
  // layered orb: violet shell + cyan near bulge + pale core + gold hot spot
  M.orbMain = makeMat('c_orbMain', '#200674', 0.28, 0.0, '#8a20ff', 1.0);
  M.orbCyan = makeMat('c_orbCyan', '#04407a', 0.25, 0.0, '#00a0ff', 1.0);
  M.orbGold = makeMat('c_orbGold', '#704000', 0.25, 0.0, '#ff9800', 1.0);
  M.orbCore = makeMat('c_orbCore', '#5aa4bc', 0.20, 0.0, '#c0f4ff', 1.0);
  M.orbRingGold = makeMat('c_orbRingGold', '#6a4400', 0.30, 0.0, '#ffb000', 1.0);
  M.orbRingCyan = makeMat('c_orbRingCyan', '#04487e', 0.30, 0.0, '#00aaff', 1.0);
  M.orbRingViolet = makeMat('c_orbRingViolet', '#300a94', 0.30, 0.0, '#861cff', 1.0);
  M.satGold = makeMat('c_satGold', '#7a4c00', 0.25, 0.0, '#ffb400', 1.0);
  M.satViolet = makeMat('c_satViolet', '#3c0a9c', 0.25, 0.0, '#9620ff', 1.0);
  M.satCyan = makeMat('c_satCyan', '#085288', 0.25, 0.0, '#00b4ff', 1.0);
  M.satWhite = makeMat('c_satWhite', '#7eb0c4', 0.25, 0.0, '#d0f6ff', 1.0);
  // 4-layer comet tail: violet outer, cyan mid, gold inner, pale core
  M.tailOuter = makeMat('c_tailOuter', '#1e0674', 0.40, 0.0, '#7618ff', 1.0);
  M.tailMid = makeMat('c_tailMid', '#04487e', 0.40, 0.0, '#00a2ff', 1.0);
  M.tailGold = makeMat('c_tailGold', '#704000', 0.40, 0.0, '#ff9c00', 1.0);
  M.tailCore = makeMat('c_tailCore', '#5aacbe', 0.40, 0.0, '#c4f4ff', 1.0);
  M.tailRingGold = makeMat('c_tailRingGold', '#764800', 0.35, 0.0, '#ffb200', 1.0);
  M.tailRingCyan = makeMat('c_tailRingCyan', '#044c82', 0.35, 0.0, '#00b2ff', 1.0);
  // bursts
  M.burstGold = makeMat('c_burstGold', '#744000', 0.40, 0.0, '#ff9800', 1.0);
  M.burstViolet = makeMat('c_burstViolet', '#340a98', 0.40, 0.0, '#8a1cff', 1.0);
  M.burstCyan = makeMat('c_burstCyan', '#04508a', 0.40, 0.0, '#00aaff', 1.0);
  M.burstRingGold = makeMat('c_bringGold', '#744600', 0.35, 0.0, '#ffb000', 1.0);
  M.burstRingViolet = makeMat('c_bringViolet', '#340a98', 0.35, 0.0, '#8a1cff', 1.0);
  M.burstRingCyan = makeMat('c_bringCyan', '#04548c', 0.35, 0.0, '#00b0ff', 1.0);
  // rune rings
  M.runeGoldA = makeMat('c_runeGoldA', '#6c4400', 0.35, 0.0, '#ffb000', 1.0);
  M.runeVioletA = makeMat('c_runeVioletA', '#340898', 0.35, 0.0, '#8a1cff', 1.0);
  M.runeCyanA = makeMat('c_runeCyanA', '#044a80', 0.35, 0.0, '#00a8ff', 1.0);
  M.runeGoldB = makeMat('c_runeGoldB', '#684000', 0.35, 0.0, '#ffb400', 1.0);
  // charge streaks
  M.streakGold = makeMat('c_streakGold', '#744600', 0.40, 0.0, '#ffb400', 1.0);
  M.streakViolet = makeMat('c_streakViolet', '#340a98', 0.40, 0.0, '#8a1cff', 1.0);
  M.streakCyan = makeMat('c_streakCyan', '#04508a', 0.40, 0.0, '#00b0ff', 1.0);
  // motes / embers
  M.moteGold = makeMat('c_moteGold', '#a06c00', 0.35, 0.0, '#ffb400', 1.0);
  M.moteViolet = makeMat('c_moteViolet', '#5410b4', 0.35, 0.0, '#9224ff', 1.0);
  M.moteCyan = makeMat('c_moteCyan', '#0866a4', 0.35, 0.0, '#00b0ff', 1.0);
  M.moteWhite = makeMat('c_moteWhite', '#7eb4c6', 0.35, 0.0, '#d0f6ff', 1.0);
  M.moteEmber = makeMat('c_moteEmber', '#a4400a', 0.35, 0.0, '#ff6a10', 1.0);

  const root = makeEmpty('m_root', null, [0, 0, 0], [0, 0, Math.PI / 2]);
  const pelvis = makeEmpty('m_pelvis', root, [0, 0, 0.44]);

  // ---- feet peeking under robe hem (root-local, static on ground) ----
  for (const sx of [-1, 1]) {
    meshBox(`m_shoe${sx}`, M.leather, [0.115, 0.19, 0.075], [sx * 0.085, -0.075, 0.0375], null, root, 0.024);
    meshBox(`m_shoe_toe${sx}`, M.gold, [0.10, 0.06, 0.045], [sx * 0.085, -0.145, 0.030], null, root, 0.014);
  }

  // ---- robe skirt (articulated pivot for sway; slimmed in camera depth X) ----
  const skirt = makeEmpty('m_skirt', pelvis, [0, 0, 0.03]);
  meshCone('m_skirt_cone', M.violet, 16, 0.245, 0.135, 0.43, [0, 0, -0.175], null, skirt, true, [0.86, 1, 1]);
  meshCone('m_hem', M.gold, 16, 0.252, 0.244, 0.05, [0, 0, -0.365], null, skirt, true, [0.86, 1, 1]);
  meshBox('m_skirt_front', M.violetLt, [0.15, 0.035, 0.36], [0, -0.15, -0.185], [0.20, 0, 0], skirt, 0.02);
  meshBox('m_skirt_front_trim', M.gold, [0.158, 0.042, 0.035], [0, -0.193, -0.345], [0.20, 0, 0], skirt, 0.012);
  meshBox('m_skirt_back', M.violetLt, [0.16, 0.035, 0.37], [0, 0.15, -0.185], [-0.20, 0, 0], skirt, 0.02);
  meshBox('m_skirt_side', M.indigo, [0.04, 0.185, 0.34], [-0.165, 0.0, -0.18], [-0.22, 0, -0.06], skirt, 0.018);
  for (let i = 0; i < 3; i++) {
    meshBox(`m_skirt_rune${i}`, M.gold, [0.03, 0.045, 0.045], [-0.192 - i * 0.004, 0.01 - i * 0.006, -0.10 - i * 0.085],
      [0.21, 0.02, Math.PI / 4], skirt, 0.008);
  }

  // ---- waist sash + torso ----
  meshBox('m_sash', M.indigo, [0.25, 0.23, 0.07], [0, 0, 0.058], null, pelvis, 0.02);
  meshBox('m_sash_gold', M.gold, [0.26, 0.238, 0.022], [0, 0, 0.088], null, pelvis, 0.008);
  meshIco('m_sash_gem', M.crystal, [0.036, 0.026, 0.036], [0, -0.122, 0.06], pelvis, [0, Math.PI / 4, 0]);
  meshBox('m_torso', M.violet, [0.27, 0.228, 0.25], [0, 0, 0.205], null, pelvis, 0.042,
    (c) => { if (c.z < 0) { c.x *= 0.88; c.y *= 0.9; } if (c.z > 0) { c.x *= 1.04; } });
  meshBox('m_stole', M.violetLt, [0.14, 0.045, 0.23], [0, -0.108, 0.205], [0.05, 0, 0], pelvis, 0.02);
  meshBox('m_stole_trimL', M.gold, [0.022, 0.05, 0.235], [-0.075, -0.112, 0.205], [0.05, 0, 0], pelvis, 0.008);
  meshBox('m_stole_trimR', M.gold, [0.022, 0.05, 0.235], [0.075, -0.112, 0.205], [0.05, 0, 0], pelvis, 0.008);
  meshIco('m_chest_gem', M.crystal, [0.034, 0.026, 0.042], [0, -0.137, 0.255], pelvis, [0, Math.PI / 4, 0]);
  meshBox('m_torso_side_panel', M.indigo, [0.045, 0.17, 0.19], [-0.132, 0.0, 0.20], null, pelvis, 0.02);
  meshBox('m_torso_rune', M.gold, [0.03, 0.06, 0.06], [-0.152, 0.01, 0.22], [0, Math.PI / 4, 0], pelvis, 0.01);
  meshCone('m_mantle', M.violetLt, 14, 0.19, 0.112, 0.10, [0, 0.005, 0.338], null, pelvis, true, [0.85, 1, 1]);
  meshTorus('m_mantle_trim', M.gold, 0.182, 0.012, [0, 0.005, 0.298], null, pelvis, [0.85, 0.86, 1]);

  // short indigo back cape with gold edge band
  const cape = makeEmpty('m_cape', pelvis, [0, 0.10, 0.34]);
  const mCapeWorld = [
    [0, 0.06, 0.36], [0, 0.16, 0.33], [0, 0.24, 0.13], [0, 0.26, -0.08],
    [0, 0.175, -0.05], [0, 0.105, 0.14],
  ];
  const capePts = mCapeWorld.map((p) => [p[0] - 0.05, p[1] - 0.10, p[2] - 0.34]);
  meshPlate('m_cape_cloth', M.indigo, capePts, [0.25, 0, 0], cape, 0.02);
  const mCapeTrim = [[0, 0.245, 0.12], [0, 0.266, -0.08], [0, 0.236, -0.075], [0, 0.215, 0.115]]
    .map((p) => [p[0] - 0.045, p[1] - 0.10, p[2] - 0.34]);
  meshPlate('m_cape_trim', M.gold, mCapeTrim, [0.24, 0, 0], cape, 0.008);

  // ---- head: hood, gold circlet, silver fringe, big magic eyes ----
  const head = makeEmpty('m_head', pelvis, [0, -0.005, 0.36]);
  meshCylBetween('m_neck', M.skin, 10, 0.055, 0.06, [0, 0, -0.03], [0, 0, 0.05], head, true);
  meshSphere('m_face', M.skin, [0.128, 0.148, 0.132], [0, -0.075, 0.108], head);
  meshSphere('m_hood', M.violet, [0.13, 0.176, 0.162], [0, 0.04, 0.135], head);
  meshTorus('m_hood_rim', M.violetLt, 0.13, 0.026, [0, -0.088, 0.112], [Math.PI / 2, 0, 0], head);
  meshCone('m_hood_peak', M.violet, 10, 0.082, 0.012, 0.20, [0, 0.098, 0.25], [-0.98, 0, 0], head, true);
  meshIco('m_hood_tipgem', M.gold, [0.026, 0.026, 0.026], [0.0, 0.20, 0.305], head);
  meshTorus('m_circlet', M.gold, 1.0, 0.095, [0, -0.01, 0.168], [0.08, 0, 0], head, [0.136, 0.196, 0.15], true);
  meshIco('m_circlet_gem', M.crystal, [0.036, 0.022, 0.044], [0, -0.214, 0.152], head, [0, Math.PI / 4, 0]);
  meshSphere('m_fringe', M.hair, [0.080, 0.036, 0.028], [0, -0.184, 0.205], head, { seg: 14, ring: 8 });
  meshSphere('m_lock_near', M.hair, [0.028, 0.038, 0.068], [-0.103, -0.115, 0.07], head, { seg: 12, ring: 8, rot: [0, 0.15, 0.1] });
  meshSphere('m_lock_far', M.hair, [0.028, 0.038, 0.068], [0.103, -0.115, 0.07], head, { seg: 12, ring: 8, rot: [0, -0.15, -0.1] });
  meshSphere('m_eye_near', M.eye, [0.032, 0.024, 0.043], [-0.057, -0.211, 0.102], head, { seg: 12, ring: 8 });
  meshSphere('m_eye_far', M.eye, [0.032, 0.024, 0.043], [0.057, -0.211, 0.102], head, { seg: 12, ring: 8 });
  meshSphere('m_glint_n', M.eyeGlint, [0.013, 0.011, 0.015], [-0.048, -0.233, 0.117], head, { seg: 8, ring: 6 });
  meshSphere('m_glint_f', M.eyeGlint, [0.013, 0.011, 0.015], [0.048, -0.233, 0.117], head, { seg: 8, ring: 6 });
  meshBox('m_brow_n', M.hair, [0.054, 0.018, 0.014], [-0.057, -0.206, 0.152], [0, 0.18, 0.0], head, 0.004);
  meshBox('m_brow_f', M.hair, [0.054, 0.018, 0.014], [0.057, -0.206, 0.152], [0, -0.18, 0.0], head, 0.004);
  meshSphere('m_nose', M.skin, [0.022, 0.026, 0.02], [0, -0.22, 0.078], head, { seg: 10, ring: 6 });
  meshBox('m_mouth', M.violet, [0.04, 0.016, 0.010], [0, -0.205, 0.045], null, head, 0.004);

  // ---- arms (wide wizard sleeves, open near hand with fingers) ----
  function buildArm(side, shX) {
    const shoulder = makeEmpty(`m_shoulder${side}`, pelvis, [shX, -0.005, 0.315]);
    meshSphere(`m_shoulderpad${side}`, M.violet, [0.074, 0.084, 0.076], [0, 0, 0], shoulder, { seg: 14, ring: 8 });
    meshTorus(`m_shoulderpad_trim${side}`, M.gold, 0.062, 0.009, [0, 0, -0.048], null, shoulder, [0.9, 1.05, 1]);
    meshCylBetween(`m_uparm${side}`, M.violet, 10, 0.062, 0.058, [0, 0, 0.0], [0, 0, -M_ARM_L1 - 0.01], shoulder, true);
    const elbow = makeEmpty(`m_elbow${side}`, shoulder, [0, 0, -M_ARM_L1]);
    meshSphere(`m_elbow_mesh${side}`, M.indigo, [0.06, 0.062, 0.06], [0, 0, 0], elbow, { seg: 12, ring: 8 });
    meshCylBetween(`m_sleeve${side}`, M.violet, 12, 0.064, 0.098, [0, 0, 0.015], [0, 0, -M_ARM_L2 + 0.015], elbow, true);
    meshTorus(`m_sleeve_trim${side}`, M.gold, 0.095, 0.014, [0, 0, -M_ARM_L2 + 0.02], null, elbow);
    meshTorus(`m_sleeve_stripe${side}`, M.violetLt, 0.082, 0.011, [0, 0, -M_ARM_L2 + 0.075], null, elbow);
    meshSphere(`m_palm${side}`, M.skin, [0.046, 0.05, 0.052], [0, 0, -M_ARM_L2 - 0.012], elbow, { seg: 12, ring: 8 });
    if (side === 'R') {
      for (let i = 0; i < 3; i++) {
        const fx = (i - 1) * 0.028;
        meshCylBetween(`m_finger${side}${i}`, M.skin, 8, 0.017, 0.014,
          [fx, -0.012 + i * 0.004, -M_ARM_L2 - 0.045], [fx * 1.25, -0.03 + i * 0.008, -M_ARM_L2 - 0.10 - (i === 1 ? 0.012 : 0)], elbow, true);
      }
      meshCylBetween(`m_thumb${side}`, M.skin, 8, 0.017, 0.013,
        [-0.042, -0.02, -M_ARM_L2 - 0.02], [-0.062, -0.055, -M_ARM_L2 - 0.065], elbow, true);
    }
    return { shoulder, elbow };
  }
  const armL = buildArm('L', 0.17);
  const armR = buildArm('R', -0.17);

  // ---- staff (root-local pivot at grip; shaft along local Z, crystal on top) ----
  const staffPivot = makeEmpty('m_staff', root, [0.05, -0.155, 0.65]);
  meshCylBetween('m_staff_shaft', M.wood, 10, 0.021, 0.021, [0, 0, -0.56], [0, 0, 0.46], staffPivot, true);
  meshCylBetween('m_staff_grip', M.leather, 10, 0.027, 0.027, [0, 0, -0.075], [0, 0, 0.075], staffPivot, true);
  for (const zz of [-0.075, 0.075]) meshTorus(`m_staff_ring${zz}`, M.gold, 0.029, 0.009, [0, 0, zz], null, staffPivot);
  meshTorus('m_staff_band1', M.gold, 0.024, 0.008, [0, 0, -0.32], null, staffPivot);
  meshTorus('m_staff_band2', M.gold, 0.024, 0.008, [0, 0, 0.22], null, staffPivot);
  meshCone('m_staff_cup', M.gold, 10, 0.028, 0.07, 0.10, [0, 0, 0.495], null, staffPivot, true);
  for (const sy of [-1, 1]) {
    meshStrut(`m_prong_a${sy}`, M.gold, [0, sy * 0.05, 0.52], [0, sy * 0.095, 0.60], 0.022, 0.03, staffPivot, 0.007, [1, 0, 0]);
    meshStrut(`m_prong_b${sy}`, M.gold, [0, sy * 0.095, 0.60], [0, sy * 0.062, 0.685], 0.02, 0.028, staffPivot, 0.007, [1, 0, 0]);
  }
  // crystal head pivot at [0,0,0.612] so the crystal + halos can pulse in place.
  const staffHead = makeEmpty('m_staff_head', staffPivot, [0, 0, 0.612]);
  const staffCrystal = meshSphere('m_staff_crystal', M.crystal, [0.068, 0.068, 0.082], [0, 0, 0], staffHead, { seg: 16, ring: 10 });
  const staffCore = meshSphere('m_staff_core', M.crystalCore, [0.036, 0.036, 0.048], [-0.03, 0, 0], staffHead, { seg: 12, ring: 8 });
  const staffHaloPivot = makeEmpty('m_staff_halo', staffHead, [0, 0, 0]);
  const staffHaloGold = meshTorus('m_staff_halo_gold', M.haloGold, 0.098, 0.010, [0, 0, 0], [0.35, Math.PI / 2, 0.25], staffHaloPivot);
  const staffHaloCyan = meshTorus('m_staff_halo_cyan', M.haloCyan, 0.124, 0.007, [0, 0, 0], [-0.30, Math.PI / 2 + 0.35, 0.50], staffHaloPivot);
  const staffHaloParts = [staffHaloGold, staffHaloCyan];

  // ---- rune rings (behind the mage; root-local X is camera depth) ----
  const runeRings = [
    buildRuneRing('c_rune1', M.runeGoldA, 0.475, 0.011, 12, root, 0.10),
    buildRuneRing('c_rune2', M.runeVioletA, 0.405, 0.013, 9, root, 0.34),
    buildRuneRing('c_rune3', M.runeCyanA, 0.335, 0.011, 9, root, 0.58),
    buildRuneRing('c_rune4', M.runeGoldB, 0.270, 0.008, 6, root, 0.22),
  ];
  for (const rr of runeRings) setVisible(rr.parts, false);

  // ---- layered orb (violet shell + cyan bulge + pale core + gold hot spot) ----
  const orbPivot = makeEmpty('m_orb', root, [0, -0.4, 0.85]);
  const orbMain = meshSphere('c_orb_main', M.orbMain, [1, 1, 1], [0, 0, 0], orbPivot, { seg: 22, ring: 14 });
  const orbCyan = meshSphere('c_orb_cyan', M.orbCyan, [1, 1, 1], [0, 0, 0], orbPivot, { seg: 20, ring: 12 });
  const orbCore = meshSphere('c_orb_core', M.orbCore, [1, 1, 1], [0, 0, 0], orbPivot, { seg: 16, ring: 10 });
  const orbGold = meshSphere('c_orb_gold', M.orbGold, [1, 1, 1], [0, 0, 0], orbPivot, { seg: 14, ring: 8 });
  const orbRingGold = meshTorus('c_orb_ringGold', M.orbRingGold, 1.0, 0.065, [0, 0, 0], [0, 0, 0], orbPivot);
  const orbRingCyan = meshTorus('c_orb_ringCyan', M.orbRingCyan, 1.0, 0.050, [0, 0, 0], [0, 0, 0], orbPivot);
  const orbRingViolet = meshTorus('c_orb_ringViolet', M.orbRingViolet, 1.0, 0.040, [0, 0, 0], [0, 0, 0], orbPivot);
  const orbParts = [orbMain, orbCyan, orbCore, orbGold, orbRingGold, orbRingCyan, orbRingViolet];

  // orbiting sigils / motes around the orb
  const satGold = meshBox('c_sat_gold', M.satGold, [0.70, 1.0, 1.0], [0, 0, 0], [Math.PI / 4, 0, 0], orbPivot, 0.10);
  const satViolet = meshBox('c_sat_violet', M.satViolet, [0.66, 1.0, 1.0], [0, 0, 0], [Math.PI / 4, 0, 0], orbPivot, 0.10);
  const satCyan = meshIco('c_sat_cyan', M.satCyan, [1, 1, 1], [0, 0, 0], orbPivot, null, true);
  const satWhite = meshIco('c_sat_white', M.satWhite, [1, 1, 1], [0, 0, 0], orbPivot, null, true);
  const sats = [satGold, satViolet, satCyan, satWhite];
  orbParts.push(satGold, satViolet, satCyan, satWhite);

  // ---- comet tail: 4 tapered layers + 2 converging flank strands + energy rings ----
  const tailPivot = makeEmpty('c_tail', root, [0, -0.4, 0.85]);
  const tailOuter = coneAlongY('c_tail_outer', M.tailOuter, 0.160, 0.002, 12, tailPivot);
  const tailMid = coneAlongY('c_tail_mid', M.tailMid, 0.108, 0.0015, 10, tailPivot);
  const tailGold = coneAlongY('c_tail_gold', M.tailGold, 0.064, 0.001, 10, tailPivot);
  const tailCore = coneAlongY('c_tail_core', M.tailCore, 0.032, 0.0008, 8, tailPivot);
  const tailStrandTop = coneAlongY('c_tail_top', M.tailGold, 0.040, 0.001, 8, tailPivot);
  const tailStrandBot = coneAlongY('c_tail_bot', M.tailMid, 0.040, 0.001, 8, tailPivot);
  const tailRingA = meshTorus('c_tail_ringA', M.tailRingGold, 1.0, 0.050, [0, 0, 0], [Math.PI / 2, 0, 0], tailPivot);
  const tailRingB = meshTorus('c_tail_ringB', M.tailRingCyan, 1.0, 0.050, [0, 0, 0], [Math.PI / 2, 0, 0], tailPivot);
  const tailParts = [tailOuter, tailMid, tailGold, tailCore, tailStrandTop, tailStrandBot, tailRingA, tailRingB];
  setVisible(tailParts, false);

  // ---- bursts (star rays) ----
  const burstGold = buildBurst('c_burst_gold', M.burstGold, 14, 0.235, 0.040, root, 0.24);
  burstGold.gain = 1.28;
  const burstViolet = buildBurst('c_burst_violet', M.burstViolet, 12, 0.190, 0.028, root, 0.58);
  burstViolet.gain = 1.22;
  const burstCyan = buildBurst('c_burst_cyan', M.burstCyan, 10, 0.140, 0.022, root, 0.94);
  burstCyan.gain = 1.22;
  const bursts = { gold: burstGold, violet: burstViolet, cyan: burstCyan };
  for (const k of ['gold', 'violet', 'cyan']) {
    bursts[k].pivot.rotation_euler = [0, 0, 0];
    setVisible(bursts[k].meshes, false);
  }

  // ---- burst rings (expanding shock rings at launch / impact) ----
  const burstRings = {};
  const brSpecs = [['gold', M.burstRingGold, 1.15], ['violet', M.burstRingViolet, 1.10], ['cyan', M.burstRingCyan, 1.15]];
  for (const sp of brSpecs) {
    const ob = meshTorus(`c_bring_${sp[0]}`, sp[1], 1.0, 0.034, [0, 0, 0], [0, Math.PI / 2, 0], root);
    ob.hide_render = true;
    burstRings[sp[0]] = { ob, mat: sp[1], gain: sp[2] };
  }

  // ---- converging charge streaks (cyls with base at outer end, tip toward orb) ----
  const streakMats = [M.streakGold, M.streakViolet, M.streakGold, M.streakCyan, M.streakViolet, M.streakGold, M.streakCyan, M.streakViolet, M.streakGold, M.streakCyan];
  const streaks = [];
  for (let i = 0; i < 10; i++) {
    const ob = coneAlongY(`c_streak${i}`, streakMats[i], 0.16, 0.0, 8, root);
    ob.hide_render = true;
    streaks.push(ob);
  }

  // ---- motes / embers pool (mats cycle 0 gold, 1 violet, 2 cyan, 3 white, 4 ember) ----
  const moteMats = [M.moteGold, M.moteViolet, M.moteCyan, M.moteWhite, M.moteEmber];
  const motes = [];
  for (let i = 0; i < 30; i++) {
    const ob = meshIco(`c_mote${i}`, moteMats[i % 5], [1, 1, 1], [0, 0, 0], root);
    ob.hide_render = true;
    motes.push(ob);
  }

  // ---- dynamic spell light (makes the crit energy glow on the mage) ----
  bpy.ops.object.light_add({ type: 'POINT', location: [0, -0.3, 0.86] });
  const spellLight = C.active_object;
  spellLight.name = 'c_spell_light';
  spellLight.parent = root;
  spellLight.location = [0, -0.3, 0.86];
  spellLight.data.energy = 0.0;
  spellLight.data.color = [1.0, 0.78, 0.5];
  try { spellLight.data.shadow_soft_size = 0.10; } catch (e) {}

  return {
    root, pelvis, head, skirt, cape, armL, armR,
    staffPivot, staffHead, staffCrystal, staffCore, staffHaloPivot, staffHaloGold, staffHaloCyan, staffHaloParts,
    runeRings,
    orbPivot, orbMain, orbCyan, orbCore, orbGold, orbRingGold, orbRingCyan, orbRingViolet, orbParts, sats,
    tailPivot, tailOuter, tailMid, tailGold, tailCore, tailStrandTop, tailStrandBot, tailRingA, tailRingB, tailParts,
    bursts, burstRings, streaks, motes, spellLight, M,
  };
}

// ---------------------------------------------------------------------------
// Embers / motes per frame. Pool index mod 5 sets the material:
//   0 gold, 1 violet, 2 cyan, 3 white, 4 ember.
// Local coords: [depth, -screenX, z] (screenX = -localY).
// ---------------------------------------------------------------------------
function critMotes(idx) {
  const out = [];
  const add = (mat, x, z, depth, s) => out.push({ mat, pos: [depth, -x, z], s });
  if (idx === 0) {
    const mats = [0, 1, 2, 3, 0, 1, 2];
    for (let j = 0; j < 7; j++) {
      const a = j * (Math.PI * 2 / 7) + 0.45;
      const rad = 0.115 + 0.055 * hash01(j * 3.3 + 1.1);
      add(mats[j], 0.285 + Math.cos(a) * rad, 0.858 + Math.sin(a) * rad, -0.06 + 0.05 * (hash01(j * 2.1) - 0.5), 0.017 + 0.008 * hash01(j * 5.7));
    }
    const ex = [-0.30, -0.13, 0.07, 0.24, 0.40];
    const ez = [0.11, 0.23, 0.10, 0.19, 0.30];
    for (let j = 0; j < ex.length; j++) add(j % 2 === 0 ? 4 : 0, ex[j], ez[j], 0.02 - 0.05 * hash01(j * 3.1 + 0.4), 0.015 + 0.008 * hash01(j * 4.3 + 2.0));
  } else if (idx === 1) {
    for (let j = 0; j < 10; j++) {
      const a = j * 0.628 + 0.30 + 0.12 * (hash01(j * 4.1) - 0.5);
      const rad = 0.255 + 0.085 * hash01(j * 2.7 + 0.9);
      add([0, 1, 2, 3][j % 4], 0.305 + Math.cos(a) * rad, 0.872 + Math.sin(a) * rad * 1.06, -0.07 + 0.06 * (hash01(j * 6.1) - 0.5), 0.020 + 0.010 * hash01(j * 3.9 + 1.7));
    }
    const ex = [-0.38, -0.24, -0.08, 0.08, 0.22, 0.36, 0.50, 0.56];
    const ez = [0.10, 0.24, 0.14, 0.30, 0.16, 0.36, 0.24, 0.46];
    for (let j = 0; j < ex.length; j++) add(j % 3 === 0 ? 0 : 4, ex[j], ez[j], -0.02 - 0.04 * hash01(j * 2.9 + 0.2), 0.016 + 0.010 * hash01(j * 4.7 + 2.2));
  } else if (idx === 2) {
    for (let j = 0; j < 13; j++) {
      const t = j / 12;
      const x = 0.20 + 0.55 * t + 0.03 * (hash01(j * 2.3 + 0.5) - 0.5);
      const z = 0.875 + (hash01(j * 3.7 + idx) - 0.5) * (0.18 + 0.22 * t);
      add([0, 2, 1, 0, 3][j % 5], x, z, -0.07 + 0.10 * (hash01(j * 5.3 + 0.1) - 0.5), 0.029 - 0.010 * t);
    }
    for (let j = 0; j < 4; j++) {
      add(j % 2 === 0 ? 0 : 1, 0.30 + 0.08 * hash01(j * 3.3 + 2), 0.69 + 0.34 * hash01(j * 2.1 + 1.4), -0.02, 0.018);
    }
  } else if (idx === 3) {
    for (let j = 0; j < 15; j++) {
      const t = j / 14;
      const x = 0.12 + 0.63 * t + 0.03 * (hash01(j * 2.9 + 0.8) - 0.5);
      const z = 0.885 + (hash01(j * 4.3 + 2.0) - 0.5) * (0.30 + 0.10 * t);
      add([0, 2, 1, 3, 0][j % 5], x, z, -0.07 + 0.12 * (hash01(j * 6.1 + 0.3) - 0.5), 0.028 - 0.011 * t);
    }
    add(4, 0.20, 0.62, 0.0, 0.014);
    add(0, 0.72, 1.12, -0.02, 0.016);
  } else if (idx === 4) {
    for (let j = 0; j < 16; j++) {
      const a = j * 0.3927 + 0.22 + 0.10 * (hash01(j * 2.2 + 0.6) - 0.5);
      const rad = 0.19 + 0.11 * hash01(j * 3.1 + 1.3);
      const x = 0.592 + Math.cos(a) * rad * 0.62;
      const z = 0.90 + Math.sin(a) * rad;
      add([0, 2, 1, 0, 3][j % 5], x, z, -0.06 + 0.14 * (hash01(j * 5.9 + 0.7) - 0.5), 0.026 - 0.008 * hash01(j * 4.1 + 0.4));
    }
    for (let j = 0; j < 6; j++) {
      add(j % 3 === 0 ? 0 : 4, 0.30 + 0.42 * hash01(j * 3.7 + 1.1), 0.34 + 0.30 * hash01(j * 2.3 + 0.5), -0.02, 0.015 + 0.008 * hash01(j * 5.1));
    }
  } else if (idx === 5) {
    for (let j = 0; j < 16; j++) {
      const x = 0.30 + 0.46 * hash01(j * 3.3 + 1.9);
      const z = 0.34 + 0.68 * hash01(j * 2.7 + 0.4);
      add([4, 0, 4, 1, 2][j % 5], x, z, -0.05 + 0.10 * (hash01(j * 5.3) - 0.5), 0.024 - 0.010 * (j / 15));
    }
  } else if (idx === 6) {
    const xs = [0.30, 0.42, 0.55, 0.66, 0.36, 0.60, 0.48];
    const zs = [0.72, 0.52, 0.40, 0.34, 0.36, 0.62, 0.28];
    const ms = [1, 4, 0, 4, 0, 1, 4];
    for (let j = 0; j < 7; j++) add(ms[j], xs[j], zs[j], -0.02 + 0.04 * (hash01(j * 3.1) - 0.5), 0.013 + 0.006 * hash01(j * 4.7 + 1.0));
  }
  return out;
}

const RUNE_OFF = [{ on: false }, { on: false }, { on: false }, { on: false }];

function critPoses() {
  return [
    // idx0 — GATHER: staff raised, rune rings igniting behind, orb forming at chest.
    {
      lean: -0.060, py: 0.016, pz: 0.422, head: 0.030, sway: 0.035, cape: -0.060,
      G: [0.035, -0.150, 0.695], tilt: 0.100, staffGlow: 1.55,
      staffHalo: { s: 0.95, emit: 0.95, spin: 0.35 },
      rHand: [-0.060, -0.262, 0.842], rPole: [0.20, 0.82, -0.52], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.30, -0.282, 0.858], r: 0.075, emit: 0.95, rings: 0.95, tailLen: 0, tailW: 0, tailEmit: 0, satOrbit: 1.42, satEmit: 0.9, light: { e: 2.0, c: [1.0, 0.74, 0.48] } },
      runeRings: [
        { on: true, pos: [0.30, 0.040, 0.80], R: 0.390, spin: 0.20, tiltY: 0.12, tiltZ: 0.0, emit: 0.92 },
        { on: true, pos: [0.31, 0.035, 0.80], R: 0.330, spin: -0.35, tiltY: 0.0, tiltZ: 0.16, emit: 0.84 },
        { on: true, pos: [0.30, 0.045, 0.80], R: 0.275, spin: 0.50, tiltY: -0.10, tiltZ: 0.0, emit: 0.76 },
        { on: true, pos: [0.31, 0.035, 0.80], R: 0.228, spin: -0.20, tiltY: 0.0, tiltZ: -0.12, emit: 0.64 },
      ],
      streakN: 5, streakLen: 0.072, streakW: 0.135, streakR: 1.95, streakPhase: 0.25, streakEmit: 0.95,
      bursts: {}, burstRings: {},
    },
    // idx1 — FULL CHARGE SWELL: deep coil, 4 spinning rune rings, big orb, converging streams.
    {
      lean: -0.100, py: 0.022, pz: 0.403, head: 0.0, sway: 0.065, cape: -0.105,
      G: [0.020, -0.150, 0.692], tilt: 0.170, staffGlow: 2.00,
      staffHalo: { s: 1.15, emit: 1.60, spin: 0.80 },
      rHand: [-0.055, -0.268, 0.858], rPole: [0.22, 0.84, -0.50], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.30, -0.300, 0.870], r: 0.150, emit: 1.22, rings: 1.0, tailLen: 0, tailW: 0, tailEmit: 0, satOrbit: 1.40, satEmit: 1.0, light: { e: 4.0, c: [1.0, 0.76, 0.52] } },
      runeRings: [
        { on: true, pos: [0.30, 0.040, 0.80], R: 0.460, spin: 0.65, tiltY: 0.14, tiltZ: 0.0, emit: 1.24 },
        { on: true, pos: [0.32, 0.035, 0.80], R: 0.395, spin: -0.75, tiltY: 0.0, tiltZ: 0.20, emit: 1.14 },
        { on: true, pos: [0.31, 0.040, 0.80], R: 0.330, spin: 0.95, tiltY: -0.16, tiltZ: 0.0, emit: 1.04 },
        { on: true, pos: [0.33, 0.035, 0.80], R: 0.265, spin: -1.10, tiltY: 0.0, tiltZ: -0.10, emit: 0.94 },
      ],
      streakN: 8, streakLen: 0.130, streakW: 0.190, streakR: 1.85, streakPhase: 0.16, streakEmit: 1.05,
      bursts: {}, burstRings: {},
    },
    // idx2 — RELEASE: deep forward lunge, launch burst + rings at the hand, orb erupting forward.
    {
      lean: 0.130, py: -0.038, pz: 0.405, head: -0.04, sway: 0.175, cape: 0.20,
      G: [0.040, -0.185, 0.665], tilt: 0.05, staffGlow: 1.65,
      staffHalo: { s: 1.10, emit: 1.10, spin: 1.20 },
      rHand: [-0.050, -0.400, 0.862], rPole: [0.15, 0.42, -0.88], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.60, -0.520, 0.872], r: 0.145, emit: 1.22, rings: 0.74, tailLen: 0.36, tailW: 0.95, tailEmit: 1.05, tailTilt: -0.03, satOrbit: 1.36, satEmit: 1.0, light: { e: 4.4, c: [0.95, 0.78, 0.60] } },
      runeRings: [
        { on: true, pos: [0.32, 0.060, 0.82], R: 0.520, spin: 1.10, tiltY: 0.20, tiltZ: 0.0, emit: 0.82 },
        { on: true, pos: [0.33, 0.050, 0.82], R: 0.455, spin: -1.20, tiltY: 0.0, tiltZ: 0.28, emit: 0.74 },
        { on: true, pos: [0.32, 0.060, 0.82], R: 0.390, spin: 1.40, tiltY: -0.22, tiltZ: 0.0, emit: 0.64 },
        { on: true, pos: [0.34, 0.050, 0.82], R: 0.325, spin: -1.50, tiltY: 0.0, tiltZ: -0.18, emit: 0.56 },
      ],
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {
        gold: { pos: [-0.540, -0.345, 0.868], scale: [0.96, 0.76, 1.14], emit: 1.50 },
        violet: { pos: [-0.530, -0.355, 0.868], scale: [0.84, 0.68, 0.96], emit: 1.38, spin: 0.26 },
        cyan: { pos: [-0.545, -0.335, 0.868], scale: [0.68, 0.54, 0.78], emit: 1.32, spin: -0.18 },
      },
      burstRings: {
        gold: { pos: [-0.535, -0.342, 0.868], R: 0.192, emit: 1.18 },
        violet: { pos: [-0.528, -0.336, 0.868], R: 0.156, emit: 1.12 },
        cyan: { pos: [-0.540, -0.346, 0.868], R: 0.118, emit: 1.12 },
      },
    },
    // idx3 — SIGNATURE FLIGHT: orb right of centre, long 4-layer comet tail, tall starburst.
    {
      lean: 0.075, py: -0.022, pz: 0.420, head: -0.01, sway: 0.110, cape: 0.115,
      G: [0.040, -0.170, 0.658], tilt: 0.03, staffGlow: 1.45,
      staffHalo: { s: 0.95, emit: 0.90, spin: 1.60 },
      rHand: [-0.058, -0.350, 0.840], rPole: [0.15, 0.42, -0.88], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.60, -0.562, 0.888], r: 0.140, emit: 1.22, rings: 0.92, tailLen: 0.470, tailW: 0.98, tailEmit: 1.05, tailTilt: -0.075, satOrbit: 1.36, satEmit: 1.0, light: { e: 3.8, c: [0.72, 0.84, 1.0] } },
      runeRings: RUNE_OFF,
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {
        gold: { pos: [-0.545, -0.562, 0.888], scale: [0.98, 0.80, 1.34], emit: 1.50 },
        violet: { pos: [-0.535, -0.562, 0.888], scale: [0.88, 0.70, 1.18], emit: 1.38, spin: 0.26 },
        cyan: { pos: [-0.550, -0.562, 0.888], scale: [0.76, 0.58, 0.94], emit: 1.32, spin: -0.18 },
      },
      burstRings: {
        gold: { pos: [-0.540, -0.562, 0.888], R: 0.186, emit: 1.18 },
        violet: { pos: [-0.530, -0.562, 0.888], R: 0.152, emit: 1.10 },
        cyan: { pos: [-0.545, -0.562, 0.888], R: 0.214, emit: 1.14 },
      },
    },
    // idx4 — IMPACT: orb far right inside the largest gold/violet/cyan starburst + rings.
    {
      lean: 0.022, py: -0.006, pz: 0.427, head: 0.005, sway: 0.040, cape: 0.035,
      G: [0.042, -0.165, 0.654], tilt: 0.03, staffGlow: 1.35,
      staffHalo: { s: 0.82, emit: 0.70, spin: 2.0 },
      rHand: [-0.095, -0.285, 0.780], rPole: [0.15, 0.50, -0.82], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.60, -0.592, 0.900], r: 0.122, emit: 1.14, rings: 0.92, tailLen: 0.36, tailW: 0.88, tailEmit: 0.95, tailTilt: -0.05, satOrbit: 1.38, satEmit: 0.95, light: { e: 4.2, c: [1.0, 0.80, 0.55] } },
      runeRings: RUNE_OFF,
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {
        gold: { pos: [-0.545, -0.592, 0.900], scale: [1.08, 0.70, 1.72], emit: 1.55 },
        violet: { pos: [-0.535, -0.592, 0.900], scale: [0.98, 0.64, 1.50], emit: 1.38, spin: 0.26 },
        cyan: { pos: [-0.550, -0.592, 0.900], scale: [0.86, 0.56, 1.30], emit: 1.32, spin: -0.18 },
      },
      burstRings: {
        gold: { pos: [-0.540, -0.592, 0.900], R: 0.190, emit: 1.22 },
        violet: { pos: [-0.530, -0.592, 0.900], R: 0.160, emit: 1.14 },
        cyan: { pos: [-0.545, -0.592, 0.900], R: 0.130, emit: 1.16 },
      },
    },
    // idx5 — AFTERMATH: orb dissipating far right, thin expanding rings, falling embers.
    {
      lean: 0.004, py: 0.0, pz: 0.431, head: 0.012, sway: 0.015, cape: 0.008,
      G: [0.046, -0.155, 0.652], tilt: 0.02, staffGlow: 1.15,
      staffHalo: { s: 0.58, emit: 0.46, spin: 2.30 },
      rHand: [-0.135, -0.225, 0.735], rPole: [0.15, 0.58, -0.78], lPole: [0.15, 0.55, -0.80],
      orb: { on: true, pos: [-0.60, -0.652, 0.905], r: 0.070, emit: 0.72, rings: 0.98, tailLen: 0.22, tailW: 0.62, tailEmit: 0.55, tailTilt: -0.02, satOrbit: 1.40, satEmit: 0.55, light: { e: 1.8, c: [0.9, 0.82, 0.75] } },
      runeRings: RUNE_OFF,
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {
        gold: { pos: [-0.545, -0.652, 0.905], scale: [0.58, 0.50, 0.72], emit: 0.85 },
        violet: { pos: [-0.535, -0.652, 0.905], scale: [0.48, 0.42, 0.58], emit: 0.60, spin: 0.26 },
      },
      burstRings: {
        gold: { pos: [-0.535, -0.652, 0.905], R: 0.132, emit: 0.88 },
        violet: { pos: [-0.530, -0.652, 0.905], R: 0.112, emit: 0.65 },
        cyan: { pos: [-0.540, -0.652, 0.905], R: 0.098, emit: 0.78 },
      },
    },
    // idx6 — RECOVERY: staff settling upright, arm lowering, scattered embers fading.
    {
      lean: -0.006, py: 0.004, pz: 0.430, head: 0.020, sway: -0.015, cape: 0.0,
      G: [0.050, -0.155, 0.652], tilt: 0.0, staffGlow: 1.06,
      staffHalo: { s: 0.42, emit: 0.28, spin: 2.60 },
      rHand: [-0.160, -0.135, 0.632], rPole: [0.15, 0.50, -0.84], lPole: [0.15, 0.55, -0.80],
      orb: { on: false }, runeRings: RUNE_OFF,
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {}, burstRings: {},
    },
    // idx7 — REST: clean ready stance (same as normal cast rest frame).
    {
      lean: 0.0, py: 0.0, pz: 0.430, head: 0.0, sway: 0.0, cape: 0.0,
      G: [0.050, -0.150, 0.650], tilt: -0.04, staffGlow: 1.0,
      staffHalo: null,
      rHand: [-0.175, -0.070, 0.575], rPole: [0.10, 0.45, -0.90], lPole: [0.15, 0.55, -0.80],
      orb: { on: false }, runeRings: RUNE_OFF,
      streakN: 0, streakLen: 0, streakW: 0, streakR: 2, streakPhase: 0, streakEmit: 0,
      bursts: {}, burstRings: {},
    },
  ];
}

function applyCritPose(rig, idx) {
  const p = critPoses()[idx];
  const M = rig.M;
  const pelvisLoc = [0, p.py, p.pz];
  rig.pelvis.location = pelvisLoc;
  rig.pelvis.rotation_euler = [p.lean, 0, 0];
  rig.head.rotation_euler = [p.head - p.lean * 0.45, 0, 0];
  rig.skirt.rotation_euler = [p.sway, 0, 0];
  rig.cape.rotation_euler = [p.cape, 0, 0];

  // ---- staff + crystal glow / halo ----
  rig.staffPivot.location = p.G;
  rig.staffPivot.rotation_euler = [p.tilt, 0, 0];
  setEmit(M.crystal, 1.3 * Math.min(p.staffGlow, 1.75));
  setEmit(M.crystalCore, 1.8 * Math.min(p.staffGlow, 1.45));
  const cs = 0.72 + 0.28 * p.staffGlow;
  rig.staffHead.scale = [cs, cs, cs];
  if (p.staffHalo) {
    setVisible(rig.staffHaloParts, true);
    rig.staffHaloPivot.rotation_euler = [p.staffHalo.spin, 0, 0];
    rig.staffHaloPivot.scale = [p.staffHalo.s, p.staffHalo.s, p.staffHalo.s];
    setEmit(M.haloGold, 1.15 * p.staffHalo.emit);
    setEmit(M.haloCyan, 1.05 * p.staffHalo.emit);
  } else {
    setVisible(rig.staffHaloParts, false);
  }

  // ---- arms (left grips staff, right follows explicit target) ----
  const lTp = rootToPelvis([p.G[0], p.G[1] + 0.005, p.G[2]], pelvisLoc, p.lean);
  const lPoleV = Vector(p.lPole || [0.15, 0.55, -0.8]);
  solveArmIK(rig.armL.shoulder, rig.armL.elbow, M_ARM_L1, M_ARM_L2, lTp,
    new Vector([lPoleV.x, lPoleV.y * Math.cos(p.lean) + lPoleV.z * Math.sin(p.lean), -lPoleV.y * Math.sin(p.lean) + lPoleV.z * Math.cos(p.lean)]));
  const rTp = rootToPelvis(p.rHand, pelvisLoc, p.lean);
  const rPoleV = Vector(p.rPole || [0.15, 0.55, -0.8]);
  solveArmIK(rig.armR.shoulder, rig.armR.elbow, M_ARM_L1, M_ARM_L2, rTp,
    new Vector([rPoleV.x, rPoleV.y * Math.cos(p.lean) + rPoleV.z * Math.sin(p.lean), -rPoleV.y * Math.sin(p.lean) + rPoleV.z * Math.cos(p.lean)]));

  // ---- rune rings behind the mage ----
  for (let i = 0; i < rig.runeRings.length; i++) {
    const rr = rig.runeRings[i];
    const spec = p.runeRings && p.runeRings[i];
    if (spec && spec.on) {
      setVisible(rr.parts, true);
      const s = spec.R / rr.R;
      rr.pivot.location = spec.pos;
      rr.pivot.rotation_euler = [spec.spin || 0, spec.tiltY || 0, spec.tiltZ || 0];
      rr.pivot.scale = [s, s, s];
      setEmit(rr.mat, spec.emit);
    } else {
      setVisible(rr.parts, false);
    }
  }

  // ---- orb + rings + satellites + comet tail ----
  const o = p.orb;
  if (o && o.on) {
    const r = o.r;
    rig.orbPivot.location = o.pos;
    rig.orbMain.scale = [r, r, r];
    rig.orbCyan.location = [-0.34 * r, -0.16 * r, 0.07 * r];
    rig.orbCyan.scale = [0.76 * r, 0.76 * r, 0.76 * r];
    rig.orbCore.location = [-0.78 * r, -0.34 * r, 0.17 * r];
    rig.orbCore.scale = [0.42 * r, 0.42 * r, 0.42 * r];
    rig.orbGold.location = [-0.84 * r, -0.54 * r, -0.20 * r];
    rig.orbGold.scale = [0.31 * r, 0.31 * r, 0.31 * r];

    const rs = r * o.rings;
    rig.orbRingGold.scale = [rs * 1.30, rs * 1.30, rs * 1.30];
    rig.orbRingGold.rotation_euler = [0.30 + 0.28 * idx, Math.PI / 2 + 0.20 * idx, 0.30 + 0.18 * idx];
    rig.orbRingCyan.scale = [rs * 1.46, rs * 1.46, rs * 1.46];
    rig.orbRingCyan.rotation_euler = [-0.35 - 0.15 * idx, Math.PI / 2 + 0.52, 0.55 - 0.20 * idx];
    rig.orbRingViolet.scale = [rs * 1.18, rs * 1.18, rs * 1.18];
    rig.orbRingViolet.rotation_euler = [0.55, Math.PI / 2 - 0.42, -0.35 + 0.16 * idx];

    // orbiting sigils
    const orbitR = r * (o.satOrbit || 1.42);
    const satSizes = [0.20, 0.165, 0.135, 0.105];
    for (let j = 0; j < rig.sats.length; j++) {
      const ang = idx * 0.95 + j * Math.PI / 2 + 0.25;
      const rr = orbitR * (j % 2 === 0 ? 1.0 : 0.94);
      rig.sats[j].hide_render = false;
      rig.sats[j].location = [(j % 2 === 0 ? -0.02 : 0.03), -Math.cos(ang) * rr, Math.sin(ang) * rr];
      const ss = r * satSizes[j];
      rig.sats[j].scale = [ss, ss, ss];
      rig.sats[j].rotation_euler = [ang + 0.5 * idx, 0, 0];
    }
    setVisible(rig.orbParts, true);
    setEmit(M.orbMain, 1.08 * o.emit);
    setEmit(M.orbCyan, 1.10 * o.emit);
    setEmit(M.orbCore, 1.85 * o.emit);
    setEmit(M.orbGold, 1.25 * o.emit);
    const ringE = Math.min(1.20, o.emit);
    setEmit(M.orbRingGold, 1.15 * ringE);
    setEmit(M.orbRingCyan, 1.18 * ringE);
    setEmit(M.orbRingViolet, 1.08 * ringE);
    setEmit(M.satGold, 1.30 * o.emit);
    setEmit(M.satViolet, 1.22 * o.emit);
    setEmit(M.satCyan, 1.25 * o.emit);
    setEmit(M.satWhite, 1.55 * o.emit);

    // layered comet tail: each inner layer is nudged toward the camera (root-local
    // -X) just enough to sit in front of the wider outer cone, so the violet rim,
    // cyan band, gold band and pale core all read as concentric 3D layers.
    rig.tailPivot.location = o.pos;
    if (o.tailLen > 0.005) {
      const w = o.tailW, L = o.tailLen;
      rig.tailPivot.rotation_euler = [o.tailTilt || 0, 0, 0];
      rig.tailOuter.location = [0.30 * w, 0, 0];
      rig.tailOuter.scale = [w, L, w];
      rig.tailMid.location = [0.17 * w, 0, 0];
      rig.tailMid.scale = [w, L * 0.86, w];
      rig.tailGold.location = [0.08 * w, 0, 0];
      rig.tailGold.scale = [w, L * 0.68, w];
      rig.tailCore.location = [0.02 * w, 0, 0];
      rig.tailCore.scale = [w, L * 0.52, w];
      rig.tailStrandTop.location = [0.24 * w, 0, 0.130 * w];
      rig.tailStrandTop.rotation_euler = [-Math.atan2(0.130 * w, L * 1.04), 0, 0];
      rig.tailStrandTop.scale = [w, L * 1.04, w];
      rig.tailStrandBot.location = [0.24 * w, 0, -0.138 * w];
      rig.tailStrandBot.rotation_euler = [Math.atan2(0.138 * w, L * 1.0), 0, 0];
      rig.tailStrandBot.scale = [w, L * 1.0, w];
      const rA = 0.74 * 0.160 * w * 1.12;
      rig.tailRingA.location = [0.27 * w, 0.28 * L, 0];
      rig.tailRingA.scale = [rA, rA, rA];
      const rB = 0.45 * 0.160 * w * 1.15;
      rig.tailRingB.location = [0.27 * w, 0.57 * L, 0];
      rig.tailRingB.scale = [rB, rB, rB];
      setVisible(rig.tailParts, true);
      setEmit(M.tailOuter, 0.98 * o.tailEmit);
      setEmit(M.tailMid, 1.08 * o.tailEmit);
      setEmit(M.tailGold, 1.22 * o.tailEmit);
      setEmit(M.tailCore, 1.85 * o.tailEmit);
      setEmit(M.tailRingGold, 1.25 * o.tailEmit);
      setEmit(M.tailRingCyan, 1.22 * o.tailEmit);
    } else {
      setVisible(rig.tailParts, false);
    }

    // dynamic spell light on the mage
    rig.spellLight.hide_render = false;
    rig.spellLight.location = [o.pos[0] - 0.10, o.pos[1] + 0.06, o.pos[2]];
    rig.spellLight.data.energy = o.light ? o.light.e : 2.5;
    if (o.light) rig.spellLight.data.color = o.light.c;
  } else {
    setVisible(rig.orbParts, false);
    setVisible(rig.tailParts, false);
    rig.spellLight.hide_render = true;
    rig.spellLight.data.energy = 0.0;
  }

  // ---- star bursts ----
  for (const k of ['gold', 'violet', 'cyan']) {
    const b = rig.bursts[k];
    const spec = p.bursts ? p.bursts[k] : null;
    if (spec) {
      b.pivot.location = spec.pos;
      b.pivot.scale = spec.scale || [spec.s, spec.s, spec.s];
      b.pivot.rotation_euler = [spec.spin || 0, 0, 0];
      setVisible(b.meshes, true);
      setEmit(b.mat, b.gain * (spec.emit || 1));
    } else {
      setVisible(b.meshes, false);
    }
  }

  // ---- expanding burst rings ----
  for (const k of ['gold', 'violet', 'cyan']) {
    const br = rig.burstRings[k];
    const spec = p.burstRings ? p.burstRings[k] : null;
    if (spec) {
      br.ob.hide_render = false;
      br.ob.location = spec.pos;
      br.ob.scale = [spec.R, spec.R, spec.R];
      setEmit(br.mat, br.gain * (spec.emit || 1));
    } else {
      br.ob.hide_render = true;
    }
  }

  // ---- converging charge streaks toward the orb ----
  const orbPos = (o && o.on) ? o.pos : [0, -0.3, 0.86];
  const nSt = p.streakN || 0;
  for (let i = 0; i < rig.streaks.length; i++) {
    const ob = rig.streaks[i];
    if (i < nSt) {
      const a = (i / nSt) * Math.PI * 2 + (p.streakPhase || 0);
      const rStart = (o && o.on ? o.r : 0.10) * p.streakR;
      const len = p.streakLen * (0.75 + 0.5 * hash01(i * 3.7 + idx * 1.3));
      const w = p.streakW * (0.75 + 0.5 * hash01(i * 5.1 + idx * 2.1));
      const dep = (hash01(i * 2.3 + idx * 0.7) - 0.5) * 0.05;
      ob.hide_render = false;
      ob.location = [orbPos[0] + dep + 0.02, orbPos[1] - Math.cos(a) * rStart, orbPos[2] + Math.sin(a) * rStart];
      const inward = Vector([0, Math.cos(a), -Math.sin(a)]);
      ob.rotation_euler = inward.to_track_quat('Y', 'Z').to_euler();
      ob.scale = [w, len, w];
    } else {
      ob.hide_render = true;
    }
  }
  const stE = p.streakEmit || 0;
  setEmit(M.streakGold, 1.20 * stE);
  setEmit(M.streakViolet, 1.15 * stE);
  setEmit(M.streakCyan, 1.15 * stE);

  // ---- motes / embers ----
  const me = [1.15, 1.32, 1.38, 1.32, 1.38, 1.05, 0.82, 0.0][idx];
  setEmit(M.moteGold, 1.15 * me);
  setEmit(M.moteViolet, 1.05 * me);
  setEmit(M.moteCyan, 1.10 * me);
  setEmit(M.moteWhite, 1.30 * me);
  setEmit(M.moteEmber, 1.15 * me);
  const specMotes = critMotes(idx);
  for (let i = 0; i < rig.motes.length; i++) {
    const m = specMotes[i];
    if (m) {
      rig.motes[i].hide_render = false;
      rig.motes[i].location = m.pos;
      rig.motes[i].scale = [m.s, m.s, m.s];
      rig.motes[i].rotation_euler = [idx * 0.6 + i, idx * 0.5 + i * 1.1, 0];
    } else {
      rig.motes[i].hide_render = true;
    }
  }
}

// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------
async function main() {
  setupStage();
  const rig = buildCritMage();

  const want = Array.isArray(P.frames) ? P.frames.map((n) => Number(n)) : [0, 1, 2, 3, 4, 5, 6, 7];
  const rendered = [];
  const meta = [];
  for (const idx of want) {
    applyCritPose(rig, idx);
    C.view_layer.update();
    const path = `${OUT_DIR}/${STYLE}_${idx}.png`;
    const res = await ba.render.frame({ path });
    rendered.push(path);
    meta.push({ idx, path, width: res.width, height: res.height, render_ms: res.render_ms });
  }

  let sheet = null;
  if (want.length === N_FRAMES) {
    const images = [];
    for (let i = 0; i < N_FRAMES; i++) images.push(`${OUT_DIR}/${STYLE}_${i}.png`);
    sheet = await ba.render.contact_sheet({
      path: `${QA_DIR}/sheet_anim_${STYLE}.png`,
      images,
      cols: 4,
      tile_width: RES,
    });
  }

  return {
    style: STYLE,
    root_rotation_z_deg: 90,
    rig_anchor: 'origin',
    frames: rendered,
    frame_meta: meta,
    sheet: sheet ? { path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height } : null,
    strips_expected: { crit_cast: `${ROOT}/assets/animations/combat/crit_cast.png` },
    layout: { cell: RES, frames: N_FRAMES, strip: [RES * N_FRAMES, RES] },
    camera: { ortho_scale: 1.7, location: [0, -6, 0.68], target: [0, 0, 0.68] },
    note: 'Run tools/baku/assemble_combat_anim_crit_cast.sh to +append the strip and build the dark preview.',
  };
}

await ba.session.reset({});
return await main();
