// Baku Psychoscript: side-view 3D-rendered flipbook strips for the ranged
// CombatAnimationScreen styles: "bow_release" (hooded green ranger) and
// "cast" (violet/blue robed mage).
//
// Outputs (assembled afterwards with tools/baku/assemble_combat_anim_ranged.sh):
//   /tmp/baku_canim_ranged/bow_release_0..7.png   (320x320 RGBA each)
//   /tmp/baku_canim_ranged/cast_0..7.png          (320x320 RGBA each)
//   /tmp/baku_qa/sheet_anim_bow_release.png       (4x2 QA contact sheet)
//   /tmp/baku_qa/sheet_anim_cast.png              (4x2 QA contact sheet)
//   assets/animations/combat/bow_release.png      (2560x320 RGBA strip)
//   assets/animations/combat/cast.png             (2560x320 RGBA strip)
//
// Locked camera / anchor contract (identical for all frames & both styles):
//   ortho camera at [0, -6, 0.68], target [0, 0, 0.68], ortho_scale 1.7
//   320x320 px, transparent film, character root at origin (front = +X world,
//   z = 0 feet), ground z=0 -> y~288 px, x=0 -> x~160 px.
//
// Exact run instructions (from repo root):
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   mkdir -p /tmp/baku_canim_ranged /tmp/baku_qa assets/animations/combat
//   ~/.local/bin/ba --session ds-baku-canim-ranged script \
//     --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_combat_anim_ranged.js
//   bash tools/baku/assemble_combat_anim_ranged.sh
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba \
//     --session ds-baku-canim-ranged session.shutdown
//
// Optional params for fast iteration (pass with --params '{"only":"cast","frames":[2,3]}'):
//   only: "bow_release" | "cast"   frames: [0..7] subset (skips strip sheet unless all 8)
//   bloom: false to disable compositor glare.
//
// 8-frame timing (phase = idx / 7):
//   bow_release: idx0-1 raise & draw, idx2 string snap + arrow leaves bow,
//                idx3-4 arrow streaking right, idx5 arrow fading at right edge,
//                idx6-7 lower bow & recover.
//   cast:        idx0-1 gather / swell charge orb, idx2 thrust + orb launches,
//                idx3-5 orb flying right with comet tail + burst/particles,
//                idx6-7 arm lowers, staff returns to rest.

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const OUT_DIR = '/tmp/baku_canim_ranged';
const QA_DIR = '/tmp/baku_qa';
const RES = 320;
const N_FRAMES = 8;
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
// Scene / stage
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
    gl.inputs.get('Strength').default_value = 0.38;
    gl.inputs.get('Size').default_value = 0.34;
    try { gl.inputs.get('Saturation').default_value = 1.0; } catch (e) {}
    const out = t.nodes.new('NodeGroupOutput');
    t.links.new(rl.outputs.get('Image'), gl.inputs.get('Image'));
    t.links.new(gl.outputs.get('Image'), out.inputs.get('Image'));
    C.scene.compositing_node_group = t;
    C.scene.render.use_compositing = true;
  } catch (e) {
    // Bloom is a nicety; emissive VFX still read without it.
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
    major_segments: 26, minor_segments: 8, major_radius: major, minor_radius: minor,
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

// Tapered cylinder/cone from p1 (radius r1) to p2 (radius r2) in parent-local coords.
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

// Oriented beveled box strut from p1 to p2; w along ez (hint), d along ey.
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

// Extruded polygon plate (pts in parent-local coordinates, extruded by offset).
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

// Unit cylinder (radius 1, depth 1 along Z) for dynamic string / beam segments.
function unitCylinder(name, mat, parent, sides) {
  bpy.ops.mesh.primitive_cylinder_add({ vertices: sides || 8, radius: 1, depth: 1, end_fill_type: 'TRIFAN' });
  const ob = C.active_object;
  ob.name = name;
  if (mat) ob.data.materials.append(mat);
  if (parent) ob.parent = parent;
  return ob;
}

function aimUnitCyl(ob, p1, p2, radius) {
  const a = Vector(p1), b = Vector(p2);
  const d = b.sub(a);
  const len = Math.max(1e-5, d.length);
  ob.location = [(a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2];
  ob.rotation_euler = d.div(len).to_track_quat('Z', 'Y').to_euler();
  ob.scale = [radius, radius, len];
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
    const long = (i % 2 === 0) ? 1.0 : 0.62;
    const Li = len * long;
    const off = 0.05;
    const loc = [((i % 3) - 1) * 0.012, -Math.sin(a) * (off + Li * 0.5), Math.cos(a) * (off + Li * 0.5)];
    const ob = meshCone(`${name}_ray${i}`, mat, 6, rad, 0.002, Li, loc, [a, 0, 0], pivot, false);
    meshes.push(ob);
  }
  const core = meshIco(`${name}_core`, mat, [rad * 2.1, rad * 2.1, rad * 2.1], [0, 0, 0], pivot, null, true);
  meshes.push(core);
  return { pivot, meshes };
}

// ---------------------------------------------------------------------------
// IK / pose helpers
// ---------------------------------------------------------------------------
// Convert root-local point to pelvis-local space (pelvis only rotates about X).
function rootToPelvis(pt, pelvisLoc, lean) {
  const x = pt[0] - pelvisLoc[0];
  const y = pt[1] - pelvisLoc[1];
  const z = pt[2] - pelvisLoc[2];
  const c = Math.cos(lean), s = Math.sin(lean);
  return new Vector([x, y * c + z * s, -y * s + z * c]);
}

// 3D two-bone IK: shoulder/elbow are empties parented to pelvis; lengths L1/L2.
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

// 2D (Y-Z) two-bone leg IK keeping knee forward (-Y). Targets are pelvis-local.
function solveLegIK(thigh, knee, ankle, L1, L2, target, lean) {
  const ty = target.y, tz = target.z;
  let d = Math.hypot(ty, tz);
  let y = ty, z = tz;
  const maxLen = L1 + L2 - 0.002;
  if (d > maxLen) { const k = maxLen / d; y *= k; z *= k; d = maxLen; }
  const minLen = Math.abs(L1 - L2) + 0.01;
  if (d < minLen) { const k = minLen / Math.max(d, 1e-5); y *= k; z *= k; d = minLen; }
  const phi = Math.atan2(y, -z);
  const cosB = clamp((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d), -1, 1);
  const B = Math.acos(cosB);
  const a1 = phi - B;                         // thigh angle (knee forward)
  const ky = Math.sin(a1) * L1, kz = -Math.cos(a1) * L1;
  const a2 = Math.atan2(y - ky, -(z - kz));   // shin angle
  thigh.rotation_euler = [a1, 0, 0];
  knee.rotation_euler = [a2 - a1, 0, 0];
  ankle.rotation_euler = [-(lean + a2), 0, 0];
  return { a1, a2 };
}

// ===========================================================================
// STYLE 1: "bow_release" — hooded green ranger
// ===========================================================================
const R_ARM_L1 = 0.195;
const R_ARM_L2 = 0.185;
const R_LEG_L1 = 0.205;
const R_LEG_L2 = 0.205;
const R_ANKLE_Z = 0.042;
const R_ARROW_L = 0.28;
const R_ARROW_XOFF = -0.12;

function buildRanger() {
  const M = {};
  M.green = makeMat('r_green', '#256b42', 0.72, 0.0);
  M.greenDk = makeMat('r_greenDk', '#164a2f', 0.76, 0.0);
  M.greenLt = makeMat('r_greenLt', '#3c8f5c', 0.68, 0.0);
  M.leather = makeMat('r_leather', '#6c4728', 0.74, 0.0);
  M.leatherDk = makeMat('r_leatherDk', '#38261a', 0.80, 0.0);
  M.leatherLt = makeMat('r_leatherLt', '#94683a', 0.70, 0.0);
  M.gold = makeMat('r_gold', '#d9a23c', 0.32, 0.75);
  M.skin = makeMat('r_skin', '#d99a6c', 0.58, 0.0);
  M.dark = makeMat('r_dark', '#1b1512', 0.55, 0.0);
  M.pants = makeMat('r_pants', '#473d31', 0.84, 0.0);
  M.wood = makeMat('r_wood', '#7f5027', 0.52, 0.0);
  M.woodLt = makeMat('r_woodLt', '#b47e40', 0.45, 0.05);
  M.string = makeMat('r_string', '#ffe9b8', 0.4, 0.0, '#ffe9b8', 1.2);
  M.arrowShaft = makeMat('r_arrowShaft', '#e8b85c', 0.35, 0.0, '#ffcc66', 0.9);
  M.arrowHead = makeMat('r_arrowHead', '#fff0c4', 0.25, 0.0, '#ffe29a', 2.2);
  M.fletch = makeMat('r_fletch', '#ffe8b8', 0.5, 0.0, '#ffdf9a', 0.55);
  M.streakOuter = makeMat('r_streakOuter', '#ff9f3a', 0.5, 0.0, '#ff9a30', 1.35);
  M.streakInner = makeMat('r_streakInner', '#ffe0a0', 0.5, 0.0, '#ffdf98', 1.8);
  M.flash = makeMat('r_flash', '#ffe0a0', 0.5, 0.0, '#ffc860', 1.8);
  M.sparkA = makeMat('r_sparkA', '#ffe2a0', 0.5, 0.0, '#ffd070', 1.8);
  M.sparkB = makeMat('r_sparkB', '#ffbe5c', 0.5, 0.0, '#ff9e3a', 1.5);
  M.mote = makeMat('r_mote', '#ffe1a0', 0.5, 0.0, '#ffdc8a', 1.6);

  const root = makeEmpty('r_root', null, [0, 0, 0], [0, 0, Math.PI / 2]);
  const pelvis = makeEmpty('r_pelvis', root, [0, 0, 0.42]);

  // ---- torso / hips (pelvis-local; X is camera depth and kept slim so the
  //      near-side drawing arm is never occluded by torso/hood/cape) ----
  meshBox('r_hips', M.leather, [0.25, 0.215, 0.15], [0, 0, 0.03], null, pelvis,
    0.03, (c) => { if (c.z < 0) { c.x *= 1.06; c.y *= 1.06; } });
  // green tunic hem flaps
  meshBox('r_hem_front', M.green, [0.15, 0.035, 0.17], [0, -0.105, -0.045], [0.12, 0, 0], pelvis, 0.02);
  meshBox('r_hem_back', M.green, [0.20, 0.035, 0.19], [0, 0.108, -0.045], [-0.14, 0, 0], pelvis, 0.02);
  for (const sx of [-1, 1]) {
    meshBox('r_hem_side', M.greenDk, [0.035, 0.17, 0.18], [sx * 0.118, 0.0, -0.045], [0, 0, sx * 0.10], pelvis, 0.02);
  }
  // belt + buckle + belt pouch (near camera side = -X local)
  meshBox('r_belt', M.leatherDk, [0.27, 0.238, 0.055], [0, 0, 0.108], null, pelvis, 0.014);
  meshBox('r_buckle', M.gold, [0.07, 0.028, 0.058], [0, -0.125, 0.108], null, pelvis, 0.01);
  meshBox('r_pouch', M.leatherLt, [0.055, 0.105, 0.105], [-0.145, 0.03, 0.062], [0, 0, 0.06], pelvis, 0.018);
  meshBox('r_pouch_flap', M.leather, [0.062, 0.108, 0.04], [-0.147, 0.03, 0.10], [0, 0, 0.06], pelvis, 0.012);
  meshIco('r_pouch_stud', M.gold, [0.016, 0.016, 0.016], [-0.176, 0.03, 0.085], pelvis);

  // torso (green tunic with leather chest guard)
  meshBox('r_torso', M.green, [0.285, 0.24, 0.255], [0, 0, 0.24], null, pelvis, 0.042,
    (c) => { if (c.z < 0) { c.x *= 0.86; c.y *= 0.90; } if (c.z > 0) { c.x *= 1.04; c.y *= 1.0; } });
  meshBox('r_chest_guard', M.leather, [0.24, 0.06, 0.19], [0, -0.10, 0.25], [0.06, 0, 0], pelvis, 0.02);
  meshBox('r_chest_back', M.leatherDk, [0.23, 0.05, 0.17], [0, 0.105, 0.25], [-0.05, 0, 0], pelvis, 0.02);
  // diagonal chest strap + buckle
  meshStrut('r_strap', M.leatherDk, [-0.125, -0.135, 0.345], [0.11, -0.135, 0.165], 0.036, 0.018, pelvis, 0.006, [0, -1, 0]);
  meshBox('r_strap_buckle', M.gold, [0.048, 0.024, 0.048], [0.012, -0.148, 0.262], [0, Math.PI / 4, 0], pelvis, 0.008);
  // side satchel on near side of torso
  meshBox('r_side_pouch', M.leatherLt, [0.05, 0.095, 0.09], [-0.138, 0.035, 0.20], [0, 0, 0.05], pelvis, 0.016);
  meshBox('r_side_pouch_flap', M.leather, [0.056, 0.10, 0.036], [-0.141, 0.035, 0.235], [0, 0, 0.05], pelvis, 0.012);
  // collar / shoulder mantle
  meshCone('r_collar', M.greenDk, 12, 0.185, 0.115, 0.10, [0, 0.005, 0.355], null, pelvis, true, [0.85, 1, 1]);
  meshTorus('r_collar_trim', M.gold, 0.176, 0.011, [0, 0.005, 0.318], null, pelvis, [0.85, 0.86, 1]);

  // ---- head (child of pelvis) ----
  const head = makeEmpty('r_head', pelvis, [0, -0.005, 0.375]);
  meshCylBetween('r_neck', M.skin, 10, 0.055, 0.06, [0, 0, -0.03], [0, 0, 0.05], head, true);
  meshSphere('r_face', M.skin, [0.13, 0.15, 0.135], [0, -0.075, 0.108], head);
  meshSphere('r_hood', M.green, [0.128, 0.172, 0.162], [0, 0.04, 0.135], head);
  meshTorus('r_hood_rim', M.greenLt, 0.13, 0.026, [0, -0.088, 0.112], [Math.PI / 2, 0, 0], head);
  meshCone('r_hood_tip', M.greenDk, 10, 0.082, 0.012, 0.19, [0, 0.105, 0.25], [-0.92, 0, 0], head, true);
  // feather on hood tip
  meshBox('r_feather', M.leatherLt, [0.02, 0.048, 0.125], [0.0, 0.172, 0.305], [-0.68, 0, 0], head, 0.008,
    (c) => { if (c.z > 0) c.y *= 0.55; });
  meshBox('r_feather_tip', M.gold, [0.022, 0.032, 0.03], [0.0, 0.208, 0.35], [-0.68, 0, 0], head, 0.006);
  // big chibi dark eyes + brows + nose
  meshSphere('r_eye_near', M.dark, [0.027, 0.022, 0.035], [-0.058, -0.212, 0.112], head, { seg: 12, ring: 8 });
  meshSphere('r_eye_far', M.dark, [0.027, 0.022, 0.035], [0.058, -0.212, 0.112], head, { seg: 12, ring: 8 });
  meshSphere('r_eye_glint_n', M.fletch, [0.009, 0.008, 0.010], [-0.050, -0.236, 0.126], head, { seg: 8, ring: 6 });
  meshSphere('r_eye_glint_f', M.fletch, [0.009, 0.008, 0.010], [0.050, -0.236, 0.126], head, { seg: 8, ring: 6 });
  meshBox('r_brow_near', M.greenDk, [0.052, 0.018, 0.015], [-0.058, -0.206, 0.160], [0, 0.14, 0.0], head, 0.004);
  meshBox('r_brow_far', M.greenDk, [0.052, 0.018, 0.015], [0.058, -0.206, 0.160], [0, -0.14, 0.0], head, 0.004);
  meshSphere('r_nose', M.skin, [0.024, 0.028, 0.021], [0, -0.222, 0.082], head, { seg: 10, ring: 6 });
  // mouth hint
  meshBox('r_mouth', M.leather, [0.045, 0.018, 0.011], [0, -0.206, 0.045], null, head, 0.004);
  // hood clasp below chin
  meshIco('r_clasp', M.gold, [0.026, 0.018, 0.026], [0, -0.165, 0.005], head);

  // ---- cape (articulated pivot; slim in X, sits behind torso on far side) ----
  const cape = makeEmpty('r_cape', pelvis, [0, 0.105, 0.345]);
  const capeWorldPts = [
    [0, 0.075, 0.36], [0, 0.175, 0.335], [0, 0.265, 0.15], [0, 0.33, -0.05],
    [0, 0.33, -0.17], [0, 0.235, -0.13], [0, 0.155, 0.02], [0, 0.09, 0.22],
  ];
  const capePts = capeWorldPts.map((p) => [p[0] - 0.06, p[1] - 0.105, p[2] - 0.345]);
  meshPlate('r_cape_cloth', M.green, capePts, [0.25, 0, 0], cape, 0.022);
  // lighter green trim band along the trailing edge (thin plate)
  const capeTrim = [[0, 0.272, 0.13], [0, 0.335, -0.05], [0, 0.335, -0.168], [0, 0.30, -0.15], [0, 0.305, -0.04], [0, 0.245, 0.125]]
    .map((p) => [p[0] - 0.055, p[1] - 0.105, p[2] - 0.345]);
  meshPlate('r_cape_trim', M.greenLt, capeTrim, [0.235, 0, 0], cape, 0.008);

  // ---- quiver + spare arrows on back (attached to pelvis, behind torso) ----
  const qTail = [0.06, 0.215, 0.03], qMouth = [-0.05, 0.25, 0.37];
  meshCylBetween('r_quiver', M.leatherDk, 10, 0.048, 0.056, qTail, qMouth, pelvis, true);
  const qDir = Vector(qMouth).sub(Vector(qTail)).div(Vector(qMouth).sub(Vector(qTail)).length);
  meshCylBetween('r_quiver_rim', M.gold, 10, 0.062, 0.062,
    Vector(qMouth).sub(qDir.mul(0.03)).toArray(), Vector(qMouth).add(qDir.mul(0.005)).toArray(), pelvis, true);
  for (let i = 0; i < 3; i++) {
    const off = [(i - 1) * 0.034, -0.012 * (i % 2), 0.0];
    const base = Vector(qMouth).add(Vector(off)).sub(qDir.mul(0.05));
    const tip = base.add(qDir.mul(0.22 + 0.03 * i));
    meshCylBetween(`r_qarrow_shaft${i}`, M.woodLt, 6, 0.008, 0.008, base.toArray(), tip.toArray(), pelvis, true);
    for (const sgn of [-1, 1]) {
      meshStrut(`r_qarrow_fletch${i}_${sgn}`, i === 1 ? M.gold : M.fletch,
        tip.toArray(), tip.add(qDir.mul(-0.075)).toArray(), 0.012, 0.048, pelvis, 0.004, [sgn, 0.2, 0]);
    }
  }

  // ---- legs (hip -> thigh -> knee -> ankle) ----
  function buildLeg(side, hipX) {
    const hip = makeEmpty(`r_hip${side}`, pelvis, [hipX, 0, 0]);
    const thigh = makeEmpty(`r_thigh${side}`, hip, [0, 0, 0]);
    meshCylBetween(`r_thigh_mesh${side}`, M.pants, 10, 0.086, 0.074, [0, 0, 0.02], [0, 0, -R_LEG_L1 - 0.01], thigh, true);
    const knee = makeEmpty(`r_knee${side}`, thigh, [0, 0, -R_LEG_L1]);
    meshSphere(`r_knee_mesh${side}`, M.leatherLt, [0.068, 0.07, 0.068], [0, -0.02, 0.0], knee, { seg: 12, ring: 8 });
    meshCylBetween(`r_shin${side}`, M.leatherDk, 10, 0.078, 0.066, [0, 0, 0.03], [0, 0, -R_LEG_L2 + 0.02], knee, true);
    meshCone(`r_bootcuff${side}`, M.leatherLt, 10, 0.088, 0.078, 0.055, [0, 0, -0.035], null, knee, true);
    meshBox(`r_bootlace${side}`, M.gold, [0.03, 0.06, 0.016], [-0.068, -0.02, -0.10], null, knee, 0.005);
    const ankle = makeEmpty(`r_ankle${side}`, knee, [0, 0, -R_LEG_L2]);
    meshBox(`r_boot${side}`, M.leatherDk, [0.122, 0.205, 0.086], [0, -0.042, 0.002], null, ankle, 0.024);
    meshBox(`r_toe${side}`, M.leatherLt, [0.116, 0.075, 0.062], [0, -0.118, 0.0], null, ankle, 0.018);
    meshBox(`r_sole${side}`, M.dark, [0.128, 0.218, 0.022], [0, -0.044, -0.029], null, ankle, 0.008);
    return { hip, thigh, knee, ankle, hipX };
  }
  const legL = buildLeg('L', 0.085);
  const legR = buildLeg('R', -0.085);

  // ---- arms (near/draw arm at x=-0.185 stays in front of torso & cape) ----
  function buildArm(side, shX, sleeveMat, bracerMat, handMat) {
    const shoulder = makeEmpty(`r_shoulder${side}`, pelvis, [shX, -0.005, 0.335]);
    meshSphere(`r_shoulderpad${side}`, M.green, [0.074, 0.084, 0.078], [0, 0, 0.0], shoulder, { seg: 14, ring: 8 });
    meshTorus(`r_shoulderpad_rim${side}`, M.gold, 0.062, 0.009, [0, 0, -0.048], null, shoulder, [0.9, 1.05, 1]);
    meshCylBetween(`r_uparm${side}`, sleeveMat, 10, 0.060, 0.050, [0, 0, 0.0], [0, 0, -R_ARM_L1 - 0.01], shoulder, true);
    const elbow = makeEmpty(`r_elbow${side}`, shoulder, [0, 0, -R_ARM_L1]);
    meshSphere(`r_elbow_mesh${side}`, bracerMat, [0.050, 0.054, 0.050], [0, 0, 0], elbow, { seg: 12, ring: 8 });
    meshCylBetween(`r_forearm${side}`, bracerMat, 10, 0.054, 0.045, [0, 0, 0.01], [0, 0, -R_ARM_L2 + 0.01], elbow, true);
    meshCone(`r_glove_cuff${side}`, M.leatherLt, 10, 0.056, 0.047, 0.045, [0, 0, -R_ARM_L2 + 0.065], null, elbow, true);
    meshSphere(`r_hand${side}`, handMat, [0.048, 0.05, 0.054], [0, 0, -R_ARM_L2 - 0.012], elbow, { seg: 12, ring: 8 });
    return { shoulder, elbow };
  }
  const armL = buildArm('L', 0.17, M.green, M.leatherLt, M.leatherDk);
  const armR = buildArm('R', -0.185, M.green, M.leatherLt, M.leatherDk);

  // ---- bow (root-local; grip at origin, limbs in local Y-Z plane, bulge toward -Y) ----
  const bowPivot = makeEmpty('r_bow', root, [-0.035, -0.28, 0.80]);
  meshCylBetween('r_bow_grip', M.leatherDk, 10, 0.031, 0.031, [0, 0, -0.085], [0, 0, 0.085], bowPivot, true);
  meshTorus('r_bow_grip_ring_u', M.gold, 0.033, 0.010, [0, 0, 0.082], null, bowPivot);
  meshTorus('r_bow_grip_ring_d', M.gold, 0.033, 0.010, [0, 0, -0.082], null, bowPivot);
  function buildLimb(side) {
    const upper = side === 'L';
    const pivot = makeEmpty(upper ? 'r_bow_limbU' : 'r_bow_limbD', bowPivot, [0, 0, upper ? 0.085 : -0.085]);
    const q = upper
      ? [[0, 0, 0], [0, -0.04, 0.06], [0, -0.07, 0.15], [0, -0.06, 0.24], [0, -0.02, 0.32]]
      : [[0, 0, 0], [0, -0.04, -0.06], [0, -0.07, -0.15], [0, -0.06, -0.24], [0, -0.02, -0.32]];
    const widths = [0.048, 0.044, 0.038, 0.032, 0.024];
    const thicks = [0.036, 0.033, 0.029, 0.025, 0.019];
    for (let i = 0; i < 4; i++) {
      meshStrut(`${upper ? 'r_limbU' : 'r_limbD'}_${i}`, i < 2 ? M.wood : M.woodLt,
        q[i], q[i + 1], thicks[i], widths[i], pivot, 0.008, [1, 0, 0]);
    }
    // gold recurve tip cap
    const tip = q[4], prev = q[3];
    const tipEnd = [0, tip[1] - 0.005, tip[2] + (upper ? 0.03 : -0.03)];
    meshStrut(`${upper ? 'r_tipU' : 'r_tipD'}`, M.gold, tip, tipEnd, thicks[4], widths[4], pivot, 0.006, [1, 0, 0]);
    return pivot;
  }
  const bowLimbU = buildLimb('L');
  const bowLimbD = buildLimb('D');

  // dynamic bow string (two unit cylinders in bow-local space)
  const stringU = unitCylinder('r_stringU', M.string, bowPivot, 8);
  const stringD = unitCylinder('r_stringD', M.string, bowPivot, 8);

  // ---- arrow (points along local -Y; origin at nock) ----
  const arrowPivot = makeEmpty('r_arrow', root, [0.02, -0.30, 0.85]);
  const arrowParts = [];
  arrowParts.push(meshCylBetween('r_arrow_shaft', M.arrowShaft, 8, 0.010, 0.010, [0, 0.0, 0], [0, -R_ARROW_L + 0.07, 0], arrowPivot, true));
  arrowParts.push(meshCylBetween('r_arrow_head', M.arrowHead, 8, 0.031, 0.001, [0, -R_ARROW_L + 0.08, 0], [0, -R_ARROW_L, 0], arrowPivot, true));
  arrowParts.push(meshCylBetween('r_arrow_collar', M.gold, 8, 0.016, 0.016, [0, -R_ARROW_L + 0.075, 0], [0, -R_ARROW_L + 0.09, 0], arrowPivot, true));
  arrowParts.push(meshSphere('r_arrow_nock', M.gold, [0.015, 0.019, 0.015], [0, 0.008, 0], arrowPivot, { seg: 10, ring: 6 }));
  for (let i = 0; i < 3; i++) {
    const ang = i * (Math.PI * 2 / 3) + 0.4;
    const rad = 0.030;
    const vane = meshBox(`r_arrow_vane${i}`, M.fletch, [0.007, 0.075, 0.040],
      [Math.cos(ang) * rad, -0.052, Math.sin(ang) * rad], [0, -ang + Math.PI / 2, 0], arrowPivot, 0.004);
    arrowParts.push(vane);
  }

  // ---- VFX: streak (pivot at nock; cones trail +Y backwards), release flash, sparks ----
  const streakPivot = makeEmpty('r_streak', root, [0, 0, 0]);
  const streakOuter = coneAlongY('r_streak_outer', M.streakOuter, 0.060, 0.002, 10, streakPivot);
  const streakInner = coneAlongY('r_streak_inner', M.streakInner, 0.032, 0.001, 8, streakPivot);
  const streakTop = coneAlongY('r_streak_top', M.streakOuter, 0.024, 0.001, 8, streakPivot);
  const streakBot = coneAlongY('r_streak_bot', M.streakOuter, 0.024, 0.001, 8, streakPivot);
  const streakParts = [streakOuter, streakInner, streakTop, streakBot];
  const flash = buildBurst('r_flash', M.flash, 9, 0.185, 0.024, root, 0.3);
  const sparks = [];
  for (let i = 0; i < 12; i++) {
    const ob = meshIco(`r_spark${i}`, i % 2 === 0 ? M.sparkA : M.sparkB, [1, 1, 1], [0, 0, -4], root);
    ob.hide_render = true;
    sparks.push(ob);
  }
  // small nocked-arrow glint at bow (shows anticipation energy)
  const chargeGlint = meshIco('r_glint', M.mote, [1, 1, 1], [0, 0, -4], root, null, true);
  chargeGlint.hide_render = true;

  return {
    root, pelvis, head, cape, legL, legR, armL, armR,
    bowPivot, bowLimbU, bowLimbD, stringU, stringD,
    arrowPivot, arrowParts, streakPivot, streakParts, streakOuter, streakInner, streakTop, streakBot,
    flash, sparks, chargeGlint, M,
  };
}

function rangerSparks(idx) {
  const spec = {
    2: { xs: [0.34, 0.39, 0.44, 0.48, 0.53, 0.58], z: 0.805, spread: 0.20, s: 0.030 },
    3: { xs: [0.27, 0.33, 0.39, 0.45, 0.51, 0.56, 0.61, 0.67], z: 0.808, spread: 0.26, s: 0.024 },
    4: { xs: [0.34, 0.41, 0.48, 0.55, 0.61, 0.68, 0.74], z: 0.812, spread: 0.24, s: 0.017 },
    5: { xs: [0.46, 0.57, 0.67, 0.75], z: 0.815, spread: 0.18, s: 0.011 },
    6: { xs: [0.58, 0.68], z: 0.81, spread: 0.10, s: 0.008 },
    7: { xs: [0.64], z: 0.81, spread: 0.06, s: 0.006 },
  }[idx];
  if (!spec) return [];
  const out = [];
  for (let j = 0; j < spec.xs.length; j++) {
    const r1 = hash01(idx * 17.3 + j * 3.7 + 0.2);
    const r2 = hash01(idx * 5.1 + j * 9.2 + 1.3);
    const r3 = hash01(idx * 2.9 + j * 5.5 + 4.1);
    out.push({
      pos: [-0.055 + r1 * 0.09, -spec.xs[j], spec.z + (r2 - 0.5) * spec.spread],
      s: spec.s * (0.55 + 0.7 * r3),
    });
  }
  return out;
}

function rangerPoses() {
  return [
    // idx0: raise bow, start drawing arrow (lighter anticipation than idx1)
    {
      lean: -0.035, py: 0.008, pz: 0.405, head: -0.04, cape: -0.04,
      footL: [0.085, 0.095], footR: [-0.085, -0.09],
      G: [-0.035, -0.258, 0.772], bowTilt: -0.055, flex: 0.02, draw: 0.04,
      arrow: { mode: 'nocked', emit: 0.9, scale: 1.0 },
      rPole: [0.0, 1.0, 0.3], lPole: [0.25, 0.5, -0.85],
      flash: null, streak: null, sparks: rangerSparks(0), glint: { pos: [-0.10, -0.33, 0.80], s: 0.016 },
    },
    // idx1: full draw (max anticipation / coiled silhouette, elbow high behind)
    {
      lean: -0.095, py: 0.028, pz: 0.385, head: -0.08, cape: -0.12,
      footL: [0.085, 0.10], footR: [-0.085, -0.10],
      G: [-0.035, -0.262, 0.805], bowTilt: -0.085, flex: 0.108, draw: 0.175,
      arrow: { mode: 'nocked', emit: 1.05, scale: 1.0 },
      rPole: [0.0, 1.0, 0.3], lPole: [0.25, 0.5, -0.85],
      flash: null, streak: null, sparks: rangerSparks(1), glint: { pos: [-0.10, -0.322, 0.82], s: 0.030 },
    },
    // idx2: loose! string snaps forward, arrow leaves bow, release flash
    {
      lean: 0.07, py: -0.022, pz: 0.398, head: 0.02, cape: 0.17,
      footL: [0.085, 0.11], footR: [-0.085, -0.10],
      G: [-0.035, -0.295, 0.81], bowTilt: -0.05, flex: -0.07, draw: 0,
      arrow: { mode: 'fly', tipX: 0.640, z: 0.806, emit: 1.0, scale: 1.0 },
      rHand: [-0.12, 0.075, 0.86], rPole: [0.0, 1.0, 0.55], lPole: [0.25, 0.45, -0.85],
      flash: { pos: [-0.10, -0.345, 0.808], scale: 0.86, emit: 1.0 },
      streak: { len: 0.26, w: 1.0, emit: 1.0 },
      sparks: rangerSparks(2), glint: null,
    },
    // idx3: arrow streaking right, long bright speed streak
    {
      lean: 0.035, py: -0.012, pz: 0.402, head: 0.0, cape: 0.09,
      footL: [0.085, 0.105], footR: [-0.085, -0.096],
      G: [-0.035, -0.288, 0.80], bowTilt: -0.06, flex: -0.045, draw: 0,
      arrow: { mode: 'fly', tipX: 0.722, z: 0.808, emit: 0.95, scale: 1.0 },
      rHand: [-0.13, 0.06, 0.83], rPole: [0.0, 1.0, 0.5], lPole: [0.25, 0.45, -0.85],
      flash: { pos: [-0.10, -0.345, 0.806], scale: 0.42, emit: 0.55 },
      streak: { len: 0.38, w: 1.05, emit: 1.0 },
      sparks: rangerSparks(3), glint: null,
    },
    // idx4: arrow reaches far right, streak thinning
    {
      lean: 0.015, py: -0.004, pz: 0.405, head: 0.0, cape: 0.04,
      footL: [0.085, 0.10], footR: [-0.085, -0.092],
      G: [-0.035, -0.272, 0.785], bowTilt: -0.08, flex: -0.02, draw: 0,
      arrow: { mode: 'fly', tipX: 0.786, z: 0.812, emit: 0.8, scale: 0.95 },
      rHand: [-0.15, 0.035, 0.77], rPole: [0.05, 0.9, 0.2], lPole: [0.25, 0.45, -0.85],
      flash: null, streak: { len: 0.34, w: 0.85, emit: 0.78 },
      sparks: rangerSparks(4), glint: null,
    },
    // idx5: arrow fading at right edge, draw arm dropping
    {
      lean: 0.005, py: 0.0, pz: 0.41, head: 0.02, cape: 0.015,
      footL: [0.085, 0.098], footR: [-0.085, -0.09],
      G: [-0.03, -0.245, 0.74], bowTilt: 0.0, flex: 0.0, draw: 0,
      arrow: { mode: 'fly', tipX: 0.802, z: 0.815, emit: 0.46, scale: 0.82 },
      rHand: [-0.17, 0.015, 0.69], rPole: [0.1, 0.6, -0.5], lPole: [0.25, 0.5, -0.85],
      flash: null, streak: { len: 0.24, w: 0.58, emit: 0.46 },
      sparks: rangerSparks(5), glint: null,
    },
    // idx6: lowering bow, body relaxing
    {
      lean: 0.0, py: 0.0, pz: 0.416, head: 0.03, cape: 0.0,
      footL: [0.085, 0.095], footR: [-0.085, -0.088],
      G: [-0.025, -0.195, 0.665], bowTilt: 0.18, flex: 0.01, draw: 0,
      arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
      rHand: [-0.18, 0.0, 0.58], rPole: [0.15, 0.5, -0.8], lPole: [0.25, 0.5, -0.85],
      flash: null, streak: null, sparks: rangerSparks(6), glint: null,
    },
    // idx7: recovered rest stance, bow down at side
    {
      lean: 0.0, py: 0.0, pz: 0.42, head: 0.0, cape: 0.0,
      footL: [0.085, 0.095], footR: [-0.085, -0.088],
      G: [-0.02, -0.165, 0.60], bowTilt: 0.32, flex: 0.0, draw: 0,
      arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
      rHand: [-0.185, -0.012, 0.52], rPole: [0.15, 0.45, -0.85], lPole: [0.25, 0.5, -0.85],
      flash: null, streak: null, sparks: rangerSparks(7), glint: null,
    },
  ];
}

function applyRangerPose(rig, idx) {
  const p = RANGER_POSES[idx];
  const M = rig.M;
  const pelvisLoc = [0, p.py, p.pz];
  rig.pelvis.location = pelvisLoc;
  rig.pelvis.rotation_euler = [p.lean, 0, 0];
  rig.head.rotation_euler = [p.head - p.lean * 0.45, 0, 0];
  rig.cape.rotation_euler = [p.cape, 0, 0];

  // Legs: feet planted at root-local targets; convert to pelvis-local.
  for (const [leg, foot] of [[rig.legL, p.footL], [rig.legR, p.footR]]) {
    const targetRoot = [leg.hipX, foot[1], R_ANKLE_Z];
    const tp = rootToPelvis(targetRoot, pelvisLoc, p.lean);
    solveLegIK(leg.thigh, leg.knee, leg.ankle, R_LEG_L1, R_LEG_L2, tp, p.lean);
  }

  // Bow / string geometry (bow-local).
  rig.bowPivot.location = p.G;
  rig.bowPivot.rotation_euler = [p.bowTilt, 0, 0];
  rig.bowLimbU.rotation_euler = [-p.flex, 0, 0];
  rig.bowLimbD.rotation_euler = [p.flex, 0, 0];
  const sf = Math.sin(p.flex), cf = Math.cos(p.flex);
  const tipY = -0.02 * cf + 0.32 * sf;
  const tipZ = 0.085 + 0.02 * sf + 0.32 * cf;
  const nockY = tipY + p.draw;
  aimUnitCyl(rig.stringU, [0, tipY, tipZ], [0, nockY, 0], 0.0075);
  aimUnitCyl(rig.stringD, [0, tipY, -tipZ], [0, nockY, 0], 0.0075);
  const tc = Math.cos(p.bowTilt), ts = Math.sin(p.bowTilt);
  const nockRoot = [p.G[0], p.G[1] + nockY * tc, p.G[2] + nockY * ts];

  // Arrow placement.
  const am = p.arrow.mode;
  let arrowRoot = null;
  if (am === 'nocked') {
    arrowRoot = [p.G[0] + R_ARROW_XOFF, nockRoot[1], nockRoot[2]];
    rig.arrowPivot.location = arrowRoot;
    rig.arrowPivot.rotation_euler = [0, 0, 0];
    rig.arrowPivot.scale = [p.arrow.scale, p.arrow.scale, p.arrow.scale];
    setVisible(rig.arrowParts, true);
  } else if (am === 'fly') {
    const sc = p.arrow.scale;
    const nockWorldX = p.arrow.tipX - R_ARROW_L * sc;
    arrowRoot = [R_ARROW_XOFF, -nockWorldX, p.arrow.z];
    rig.arrowPivot.location = arrowRoot;
    rig.arrowPivot.rotation_euler = [0, 0, 0];
    rig.arrowPivot.scale = [sc, sc, sc];
    setVisible(rig.arrowParts, true);
  } else {
    setVisible(rig.arrowParts, false);
  }
  setEmit(M.arrowShaft, 0.9 * (p.arrow.emit || 0));
  setEmit(M.arrowHead, 2.2 * (p.arrow.emit || 0));
  setEmit(M.fletch, 0.55 * (p.arrow.emit || 0));

  // Hands: left hand on bow grip; right hand on arrow nock or explicit target.
  const lTarget = [p.G[0], p.G[1] + 0.005, p.G[2]];
  const lTp = rootToPelvis(lTarget, pelvisLoc, p.lean);
  const lPoleV = Vector(p.lPole || [0.2, 0.5, -0.85]);
  solveArmIK(rig.armL.shoulder, rig.armL.elbow, R_ARM_L1, R_ARM_L2, lTp,
    new Vector([lPoleV.x, lPoleV.y * Math.cos(p.lean) + lPoleV.z * Math.sin(p.lean), -lPoleV.y * Math.sin(p.lean) + lPoleV.z * Math.cos(p.lean)]));

  let rTarget;
  if (p.rHand) rTarget = p.rHand;
  else rTarget = [p.G[0] + R_ARROW_XOFF - 0.005, nockRoot[1] + 0.016, nockRoot[2] + 0.008];
  const rTp = rootToPelvis(rTarget, pelvisLoc, p.lean);
  const rPoleV = Vector(p.rPole || [0.05, 0.9, 0.5]);
  solveArmIK(rig.armR.shoulder, rig.armR.elbow, R_ARM_L1, R_ARM_L2, rTp,
    new Vector([rPoleV.x, rPoleV.y * Math.cos(p.lean) + rPoleV.z * Math.sin(p.lean), -rPoleV.y * Math.sin(p.lean) + rPoleV.z * Math.cos(p.lean)]));

  // VFX: speed streak trailing behind arrow nock (+Y = backward).
  if (p.streak && am === 'fly') {
    rig.streakPivot.location = arrowRoot;
    rig.streakPivot.rotation_euler = [0, 0, 0];
    rig.streakPivot.scale = [1, 1, 1];
    const w = p.streak.w, len = p.streak.len;
    rig.streakOuter.scale = [w, len, w];
    rig.streakOuter.location = [0, 0, 0];
    rig.streakInner.scale = [w, len * 0.78, w];
    rig.streakInner.location = [0, 0, 0];
    rig.streakTop.scale = [w * 0.9, len * 0.62, w * 0.9];
    rig.streakTop.location = [0, 0, 0.03 * w];
    rig.streakBot.scale = [w * 0.9, len * 0.62, w * 0.9];
    rig.streakBot.location = [0, 0, -0.03 * w];
    setVisible(rig.streakParts, true);
    setEmit(M.streakOuter, 1.35 * p.streak.emit);
    setEmit(M.streakInner, 1.8 * p.streak.emit);
  } else {
    setVisible(rig.streakParts, false);
  }

  // Release flash burst at bow.
  if (p.flash) {
    rig.flash.pivot.location = p.flash.pos;
    rig.flash.pivot.scale = [p.flash.scale, p.flash.scale, p.flash.scale];
    rig.flash.pivot.rotation_euler = [0, 0.18 * idx, 0];
    setVisible(rig.flash.meshes, true);
    setEmit(M.flash, 1.8 * p.flash.emit);
  } else {
    setVisible(rig.flash.meshes, false);
  }

  // Spark / particle field.
  for (let i = 0; i < rig.sparks.length; i++) {
    const sp = p.sparks[i];
    if (sp) {
      rig.sparks[i].hide_render = false;
      rig.sparks[i].location = sp.pos;
      rig.sparks[i].scale = [sp.s, sp.s, sp.s];
      rig.sparks[i].rotation_euler = [idx * 0.7 + i, idx * 0.4 + i * 1.3, 0];
    } else {
      rig.sparks[i].hide_render = true;
    }
  }
  // Charge glint at bow (anticipation shimmer).
  if (p.glint) {
    rig.chargeGlint.hide_render = false;
    rig.chargeGlint.location = p.glint.pos;
    rig.chargeGlint.scale = [p.glint.s, p.glint.s, p.glint.s];
  } else {
    rig.chargeGlint.hide_render = true;
  }
}

// ===========================================================================
// STYLE 2: "cast" — violet/blue robed mage with hood, circlet and staff
// ===========================================================================
const M_ARM_L1 = 0.195;
const M_ARM_L2 = 0.185;

function buildMage() {
  const M = {};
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
  M.orbMain = makeMat('m_orbMain', '#0a5c96', 0.25, 0.0, '#00b4ff', 1.25);
  M.orbCore = makeMat('m_orbCore', '#d0ffff', 0.25, 0.0, '#bff8ff', 2.0);
  M.ringViolet = makeMat('m_ringViolet', '#6a3ce0', 0.3, 0.0, '#8a55ff', 1.25);
  M.ringCyan = makeMat('m_ringCyan', '#22c8ee', 0.3, 0.0, '#00d0ff', 1.2);
  M.tailOuter = makeMat('m_tailOuter', '#4b22d8', 0.4, 0.0, '#6a35ff', 1.25);
  M.tailInner = makeMat('m_tailInner', '#18b8ee', 0.4, 0.0, '#00c4ff', 1.6);
  M.tailCore = makeMat('m_tailCore', '#d0ffff', 0.4, 0.0, '#c8fbff', 2.1);
  M.burst = makeMat('m_burst', '#5fd0f0', 0.4, 0.0, '#3fcfff', 1.6);
  M.moteCyan = makeMat('m_moteCyan', '#3fdcff', 0.3, 0.0, '#3fdcff', 1.6);
  M.moteViolet = makeMat('m_moteViolet', '#9a68ff', 0.3, 0.0, '#9a68ff', 1.5);
  M.moteWhite = makeMat('m_moteWhite', '#e0ffff', 0.3, 0.0, '#e0ffff', 1.9);
  M.mote = makeMat('m_mote', '#3fdcff', 0.3, 0.0, '#3fdcff', 1.6);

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
  // gold rune diamonds on skirt side (near camera side)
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
  // front robe stole panel with gold edging + cyan gem
  meshBox('m_stole', M.violetLt, [0.14, 0.045, 0.23], [0, -0.108, 0.205], [0.05, 0, 0], pelvis, 0.02);
  meshBox('m_stole_trimL', M.gold, [0.022, 0.05, 0.235], [-0.075, -0.112, 0.205], [0.05, 0, 0], pelvis, 0.008);
  meshBox('m_stole_trimR', M.gold, [0.022, 0.05, 0.235], [0.075, -0.112, 0.205], [0.05, 0, 0], pelvis, 0.008);
  meshIco('m_chest_gem', M.crystal, [0.034, 0.026, 0.042], [0, -0.137, 0.255], pelvis, [0, Math.PI / 4, 0]);
  meshBox('m_torso_side_panel', M.indigo, [0.045, 0.17, 0.19], [-0.132, 0.0, 0.20], null, pelvis, 0.02);
  // gold side rune on torso
  meshBox('m_torso_rune', M.gold, [0.03, 0.06, 0.06], [-0.152, 0.01, 0.22], [0, Math.PI / 4, 0], pelvis, 0.01);
  // shoulder mantle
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
  // gold circlet band wrapped around the forehead/hood + cyan gem
  meshTorus('m_circlet', M.gold, 1.0, 0.095, [0, -0.01, 0.168], [0.08, 0, 0], head, [0.136, 0.196, 0.15], true);
  meshIco('m_circlet_gem', M.crystal, [0.036, 0.022, 0.044], [0, -0.214, 0.152], head, [0, Math.PI / 4, 0]);
  // silver hair fringe puff above circlet + cheek side locks
  meshSphere('m_fringe', M.hair, [0.080, 0.036, 0.028], [0, -0.184, 0.205], head, { seg: 14, ring: 8 });
  meshSphere('m_lock_near', M.hair, [0.028, 0.038, 0.068], [-0.103, -0.115, 0.07], head, { seg: 12, ring: 8, rot: [0, 0.15, 0.1] });
  meshSphere('m_lock_far', M.hair, [0.028, 0.038, 0.068], [0.103, -0.115, 0.07], head, { seg: 12, ring: 8, rot: [0, -0.15, -0.1] });
  // big eyes with glowing cyan glints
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
    // bell sleeve opening toward wrist
    meshCylBetween(`m_sleeve${side}`, M.violet, 12, 0.064, 0.098, [0, 0, 0.015], [0, 0, -M_ARM_L2 + 0.015], elbow, true);
    meshTorus(`m_sleeve_trim${side}`, M.gold, 0.095, 0.014, [0, 0, -M_ARM_L2 + 0.02], null, elbow);
    meshTorus(`m_sleeve_stripe${side}`, M.violetLt, 0.082, 0.011, [0, 0, -M_ARM_L2 + 0.075], null, elbow);
    // hand: palm + fingers (open, splayed along -Z)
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
  // crescent claw prongs in local Y-Z plane
  for (const sy of [-1, 1]) {
    meshStrut(`m_prong_a${sy}`, M.gold, [0, sy * 0.05, 0.52], [0, sy * 0.095, 0.60], 0.022, 0.03, staffPivot, 0.007, [1, 0, 0]);
    meshStrut(`m_prong_b${sy}`, M.gold, [0, sy * 0.095, 0.60], [0, sy * 0.062, 0.685], 0.02, 0.028, staffPivot, 0.007, [1, 0, 0]);
  }
  const staffCrystal = meshSphere('m_staff_crystal', M.crystal, [0.068, 0.068, 0.082], [0, 0, 0.612], staffPivot, { seg: 16, ring: 10 });
  const staffCore = meshSphere('m_staff_core', M.crystalCore, [0.036, 0.036, 0.048], [-0.03, 0, 0.612], staffPivot, { seg: 12, ring: 8 });
  const staffHalo = meshTorus('m_staff_halo', M.ringViolet, 0.095, 0.010, [0, 0, 0.612], [0.35, Math.PI / 2, 0.2], staffPivot);

  // ---- VFX: orb, rings, satellites, comet tail, release burst, motes ----
  const orbPivot = makeEmpty('m_orb', root, [0, -0.4, 0.85]);
  const orbMain = meshSphere('m_orb_main', M.orbMain, [1, 1, 1], [0, 0, 0], orbPivot, { seg: 20, ring: 12 });
  const orbCore = meshSphere('m_orb_core', M.orbCore, [1, 1, 1], [-0.55, 0, 0.06], orbPivot, { seg: 14, ring: 8 });
  const orbRingA = meshTorus('m_orb_ringA', M.ringViolet, 1.0, 0.07, [0, 0, 0], [0.25, Math.PI / 2, 0.3], orbPivot);
  const orbRingB = meshTorus('m_orb_ringB', M.ringCyan, 1.0, 0.055, [0, 0, 0], [-0.35, Math.PI / 2 + 0.45, 0.55], orbPivot);
  const orbSatA = meshIco('m_orb_satA', M.moteWhite, [1, 1, 1], [0, 0, 0], orbPivot, null, true);
  const orbSatB = meshIco('m_orb_satB', M.moteViolet, [1, 1, 1], [0, 0, 0], orbPivot, null, true);
  const orbParts = [orbMain, orbCore, orbRingA, orbRingB, orbSatA, orbSatB];

  const tailPivot = makeEmpty('m_tail', root, [0, -0.4, 0.85]);
  const tailOuter = coneAlongY('m_tail_outer', M.tailOuter, 0.12, 0.002, 10, tailPivot);
  const tailInner = coneAlongY('m_tail_inner', M.tailInner, 0.080, 0.0015, 8, tailPivot);
  const tailCore = coneAlongY('m_tail_core', M.tailCore, 0.042, 0.001, 8, tailPivot);
  const tailParts = [tailOuter, tailInner, tailCore];

  const burst = buildBurst('m_burst', M.burst, 10, 0.20, 0.028, root, 0.2);

  const motes = [];
  const moteMats = [M.moteCyan, M.moteViolet, M.moteWhite];
  for (let i = 0; i < 14; i++) {
    const ob = meshIco(`m_mote${i}`, moteMats[i % 3], [1, 1, 1], [0, 0, -4], root);
    ob.hide_render = true;
    motes.push(ob);
  }

  return {
    root, pelvis, head, skirt, cape, armL, armR, staffPivot, staffCrystal, staffCore, staffHalo,
    orbPivot, orbMain, orbCore, orbRingA, orbRingB, orbSatA, orbSatB, orbParts,
    tailPivot, tailOuter, tailInner, tailCore, tailParts, burst, motes, M,
  };
}

function mageMotes(idx) {
  // Charge-orbit motes (idx 0,1) and flight-path sparkles (idx 2..7) in root-local coords.
  const out = [];
  if (idx === 0 || idx === 1) {
    const orb = idx === 0 ? { pos: [-0.04, -0.255, 0.815], r: 0.052 } : { pos: [-0.02, -0.28, 0.81], r: 0.11 };
    const n = idx === 0 ? 6 : 8;
    for (let j = 0; j < n; j++) {
      const ang = j * (Math.PI * 2 / n) + idx * 0.55 + 0.3;
      const rad = orb.r * (1.75 + 0.55 * hash01(j * 3.1 + idx));
      out.push({
        pos: [orb.pos[0] - 0.02 + (hash01(j + 2.2) - 0.5) * 0.14, orb.pos[1] + Math.cos(ang) * rad, orb.pos[2] + Math.sin(ang) * rad],
        s: (idx === 0 ? 0.016 : 0.021) * (0.65 + 0.6 * hash01(j * 5.3 + 1.1)),
      });
    }
    return out;
  }
  const spec = {
    2: { n: 9, x0: 0.34, x1: 0.60, z: 0.85, spread: 0.26, s: 0.024 },
    3: { n: 11, x0: 0.36, x1: 0.68, z: 0.855, spread: 0.30, s: 0.021 },
    4: { n: 9, x0: 0.40, x1: 0.70, z: 0.86, spread: 0.28, s: 0.016 },
    5: { n: 7, x0: 0.46, x1: 0.70, z: 0.865, spread: 0.22, s: 0.012 },
    6: { n: 5, x0: 0.50, x1: 0.66, z: 0.83, spread: 0.16, s: 0.008 },
    7: { n: 2, x0: 0.56, x1: 0.62, z: 0.82, spread: 0.08, s: 0.006 },
  }[idx];
  if (!spec) return out;
  for (let j = 0; j < spec.n; j++) {
    const t = (j + 0.5) / spec.n;
    const r1 = hash01(idx * 11.7 + j * 4.3 + 0.7);
    const r2 = hash01(idx * 7.1 + j * 8.3 + 2.2);
    const r3 = hash01(idx * 3.3 + j * 6.1 + 5.5);
    out.push({
      pos: [-0.035 + (r1 - 0.5) * 0.12, -(spec.x0 + (spec.x1 - spec.x0) * t + (r2 - 0.5) * 0.05), spec.z + (r3 - 0.5) * spec.spread],
      s: spec.s * (0.55 + 0.7 * hash01(idx * 4.9 + j * 2.7)),
    });
  }
  return out;
}

function magePoses() {
  return [
    // idx0: gather small orb near chest, staff glowing
    {
      lean: -0.045, py: 0.012, pz: 0.43, head: 0.02, sway: 0.02, cape: -0.04,
      G: [0.05, -0.155, 0.65], tilt: -0.04, staffGlow: 1.3,
      rHand: [-0.055, -0.21, 0.795], rPole: [0.15, 0.75, -0.6], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.04, -0.255, 0.815], r: 0.052, emit: 0.78, rings: 0.80, tailLen: 0, tailW: 0, tailEmit: 0 },
      burst: null, motes: mageMotes(0), glint: null,
    },
    // idx1: full charge swell — big orb cupped at chest, motes orbit, coil back
    {
      lean: -0.09, py: 0.022, pz: 0.415, head: 0.0, sway: 0.05, cape: -0.08,
      G: [0.05, -0.165, 0.67], tilt: -0.02, staffGlow: 1.85,
      rHand: [-0.03, -0.225, 0.79], rPole: [0.2, 0.8, -0.55], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.02, -0.28, 0.81], r: 0.11, emit: 1.2, rings: 1.08, tailLen: 0, tailW: 0, tailEmit: 0 },
      burst: null, motes: mageMotes(1), glint: { pos: [-0.08, -0.175, 0.67], s: 0.05 },
    },
    // idx2: thrust hand forward & release luminous orb with tail + burst
    {
      lean: 0.08, py: -0.03, pz: 0.425, head: -0.02, sway: 0.13, cape: 0.13,
      G: [0.05, -0.20, 0.64], tilt: -0.10, staffGlow: 1.5,
      rHand: [-0.05, -0.345, 0.835], rPole: [0.15, 0.45, -0.85], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.03, -0.475, 0.845], r: 0.108, emit: 1.15, rings: 1.04, tailLen: 0.34, tailW: 1.1, tailEmit: 1.0 },
      burst: { pos: [-0.03, -0.345, 0.845], scale: 0.9, emit: 1.0 },
      motes: mageMotes(2), glint: null,
    },
    // idx3: orb flying right mid-screen, long comet tail
    {
      lean: 0.05, py: -0.02, pz: 0.428, head: -0.01, sway: 0.08, cape: 0.07,
      G: [0.05, -0.185, 0.645], tilt: -0.08, staffGlow: 1.3,
      rHand: [-0.055, -0.33, 0.815], rPole: [0.15, 0.45, -0.85], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.03, -0.56, 0.855], r: 0.11, emit: 1.1, rings: 1.06, tailLen: 0.46, tailW: 1.25, tailEmit: 1.0 },
      burst: { pos: [-0.03, -0.56, 0.855], scale: 0.5, emit: 0.65 },
      motes: mageMotes(3), glint: null,
    },
    // idx4: orb far right, tail thinning, hand relaxing
    {
      lean: 0.03, py: -0.01, pz: 0.43, head: 0.0, sway: 0.04, cape: 0.03,
      G: [0.05, -0.17, 0.652], tilt: -0.05, staffGlow: 1.2,
      rHand: [-0.08, -0.28, 0.785], rPole: [0.15, 0.5, -0.8], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.03, -0.585, 0.86], r: 0.104, emit: 0.95, rings: 1.03, tailLen: 0.40, tailW: 1.05, tailEmit: 0.85 },
      burst: null, motes: mageMotes(4), glint: null,
    },
    // idx5: orb dissipating at right edge with expanding burst
    {
      lean: 0.015, py: 0.0, pz: 0.43, head: 0.01, sway: 0.015, cape: 0.01,
      G: [0.05, -0.16, 0.66], tilt: -0.03, staffGlow: 1.08,
      rHand: [-0.12, -0.22, 0.73], rPole: [0.15, 0.6, -0.75], lPole: [0.15, 0.55, -0.8],
      orb: { on: true, pos: [-0.03, -0.615, 0.865], r: 0.09, emit: 0.68, rings: 0.93, tailLen: 0.25, tailW: 0.78, tailEmit: 0.55 },
      burst: { pos: [-0.03, -0.615, 0.865], scale: 0.66, emit: 0.75 },
      motes: mageMotes(5), glint: null,
    },
    // idx6: recovery — arm lowers, staff settles upright, embers fade
    {
      lean: 0.0, py: 0.005, pz: 0.432, head: 0.02, sway: -0.01, cape: 0.0,
      G: [0.05, -0.155, 0.655], tilt: -0.03, staffGlow: 1.02,
      rHand: [-0.155, -0.12, 0.64], rPole: [0.15, 0.5, -0.85], lPole: [0.15, 0.55, -0.8],
      orb: { on: false }, burst: null, motes: mageMotes(6), glint: null,
    },
    // idx7: rest stance
    {
      lean: 0.0, py: 0.0, pz: 0.43, head: 0.0, sway: 0.0, cape: 0.0,
      G: [0.05, -0.15, 0.65], tilt: -0.04, staffGlow: 1.0,
      rHand: [-0.175, -0.07, 0.575], rPole: [0.1, 0.45, -0.9], lPole: [0.15, 0.55, -0.8],
      orb: { on: false }, burst: null, motes: mageMotes(7), glint: null,
    },
  ];
}

function applyMagePose(rig, idx) {
  const p = MAGE_POSES[idx];
  const M = rig.M;
  const pelvisLoc = [0, p.py, p.pz];
  rig.pelvis.location = pelvisLoc;
  rig.pelvis.rotation_euler = [p.lean, 0, 0];
  rig.head.rotation_euler = [p.head - p.lean * 0.45, 0, 0];
  rig.skirt.rotation_euler = [p.sway, 0, 0];
  rig.cape.rotation_euler = [p.cape, 0, 0];

  // Staff + glow.
  rig.staffPivot.location = p.G;
  rig.staffPivot.rotation_euler = [p.tilt, 0, 0];
  rig.staffHalo.rotation_euler = [0.35 + 0.25 * idx, Math.PI / 2, 0.2 + 0.3 * idx];
  setEmit(M.crystal, 1.3 * p.staffGlow);
  setEmit(M.crystalCore, 1.8 * p.staffGlow);

  // Left hand grips staff; right hand follows explicit target.
  const lTp = rootToPelvis([p.G[0], p.G[1] + 0.005, p.G[2]], pelvisLoc, p.lean);
  const lPoleV = Vector(p.lPole || [0.15, 0.55, -0.8]);
  solveArmIK(rig.armL.shoulder, rig.armL.elbow, M_ARM_L1, M_ARM_L2, lTp,
    new Vector([lPoleV.x, lPoleV.y * Math.cos(p.lean) + lPoleV.z * Math.sin(p.lean), -lPoleV.y * Math.sin(p.lean) + lPoleV.z * Math.cos(p.lean)]));
  const rTp = rootToPelvis(p.rHand, pelvisLoc, p.lean);
  const rPoleV = Vector(p.rPole || [0.15, 0.55, -0.8]);
  solveArmIK(rig.armR.shoulder, rig.armR.elbow, M_ARM_L1, M_ARM_L2, rTp,
    new Vector([rPoleV.x, rPoleV.y * Math.cos(p.lean) + rPoleV.z * Math.sin(p.lean), -rPoleV.y * Math.sin(p.lean) + rPoleV.z * Math.cos(p.lean)]));

  // Orb + rings + satellites + comet tail.
  const o = p.orb;
  if (o.on) {
    rig.orbPivot.location = o.pos;
    const r = o.r;
    rig.orbMain.scale = [r, r, r];
    rig.orbCore.location = [-0.45 * r, 0.12 * r, 0.38 * r];
    rig.orbCore.scale = [0.42 * r, 0.42 * r, 0.42 * r];
    const rs = r * o.rings;
    rig.orbRingA.scale = [rs * 1.24, rs * 1.24, rs * 1.24];
    rig.orbRingA.rotation_euler = [0.25 + 0.22 * idx, Math.PI / 2 + 0.18 * idx, 0.30 + 0.15 * idx];
    rig.orbRingB.scale = [rs * 1.40, rs * 1.40, rs * 1.40];
    rig.orbRingB.rotation_euler = [-0.35, Math.PI / 2 + 0.45, 0.55 - 0.22 * idx];
    const ang = idx * 1.15;
    rig.orbSatA.location = [0.0, Math.cos(ang) * rs * 1.60, Math.sin(ang) * rs * 1.60];
    rig.orbSatA.scale = [rs * 0.16, rs * 0.16, rs * 0.16];
    rig.orbSatB.location = [0.0, -Math.cos(ang + 0.9) * rs * 1.72, -Math.sin(ang + 0.9) * rs * 1.72];
    rig.orbSatB.scale = [rs * 0.12, rs * 0.12, rs * 0.12];
    setVisible(rig.orbParts, true);
    setEmit(M.orbMain, 1.2 * o.emit);
    setEmit(M.orbCore, 1.9 * o.emit);
    setEmit(M.ringViolet, 1.15 * Math.min(1.15, o.emit));
    setEmit(M.ringCyan, 1.2 * Math.min(1.15, o.emit));

    rig.tailPivot.location = o.pos;
    if (o.tailLen > 0.005) {
      rig.tailPivot.rotation_euler = [0, 0, 0];
      rig.tailOuter.scale = [o.tailW, o.tailLen, o.tailW];
      rig.tailInner.scale = [o.tailW, o.tailLen * 0.82, o.tailW];
      rig.tailCore.scale = [o.tailW, o.tailLen * 0.62, o.tailW];
      setVisible(rig.tailParts, true);
      setEmit(M.tailOuter, 1.15 * o.tailEmit);
      setEmit(M.tailInner, 1.9 * o.tailEmit);
      setEmit(M.tailCore, 2.4 * o.tailEmit);
    } else {
      setVisible(rig.tailParts, false);
    }
  } else {
    setVisible(rig.orbParts, false);
    setVisible(rig.tailParts, false);
  }

  // Release burst rays.
  if (p.burst) {
    rig.burst.pivot.location = p.burst.pos;
    rig.burst.pivot.scale = [p.burst.scale, p.burst.scale, p.burst.scale];
    rig.burst.pivot.rotation_euler = [0, 0.15 * idx, 0];
    setVisible(rig.burst.meshes, true);
    setEmit(M.burst, 1.6 * p.burst.emit);
  } else {
    setVisible(rig.burst.meshes, false);
  }

  // Motes / particles.
  for (let i = 0; i < rig.motes.length; i++) {
    const m = p.motes[i];
    if (m) {
      rig.motes[i].hide_render = false;
      rig.motes[i].location = m.pos;
      rig.motes[i].scale = [m.s, m.s, m.s];
      rig.motes[i].rotation_euler = [idx * 0.6 + i, idx * 0.5 + i * 1.1, 0];
    } else {
      rig.motes[i].hide_render = true;
    }
  }

  // Small staff-crystal glint mote near the grip during charge.
  if (p.glint) {
    rig.motes[13].hide_render = false;
    rig.motes[13].location = p.glint.pos;
    rig.motes[13].scale = [p.glint.s, p.glint.s, p.glint.s];
  }
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------
let RANGER_POSES = null;
let MAGE_POSES = null;

async function renderStyle(style) {
  setupStage();
  let rig, apply;
  if (style === 'bow_release') {
    rig = buildRanger();
    RANGER_POSES = rangerPoses();
    apply = applyRangerPose;
  } else {
    rig = buildMage();
    MAGE_POSES = magePoses();
    apply = applyMagePose;
  }

  const want = Array.isArray(P.frames) ? P.frames.map((n) => Number(n)) : [0, 1, 2, 3, 4, 5, 6, 7];
  const rendered = [];
  const meta = [];
  for (const idx of want) {
    apply(rig, idx);
    C.view_layer.update();
    const path = `${OUT_DIR}/${style}_${idx}.png`;
    const res = await ba.render.frame({ path });
    rendered.push(path);
    meta.push({ idx, path, width: res.width, height: res.height, render_ms: res.render_ms });
  }

  let sheet = null;
  if (want.length === N_FRAMES) {
    const images = [];
    for (let i = 0; i < N_FRAMES; i++) images.push(`${OUT_DIR}/${style}_${i}.png`);
    sheet = await ba.render.contact_sheet({
      path: `${QA_DIR}/sheet_anim_${style}.png`,
      images,
      cols: 4,
      tile_width: RES,
    });
  }

  return {
    style,
    root_rotation_z_deg: 90,
    rig_anchor: 'origin',
    frames: rendered,
    frame_meta: meta,
    sheet: sheet ? { path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height } : null,
  };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------
await ba.session.reset({});
const styles = [];
if (!P.only || P.only === 'bow_release') styles.push('bow_release');
if (!P.only || P.only === 'cast') styles.push('cast');

const results = [];
for (const style of styles) {
  results.push(await renderStyle(style));
}
return {
  outputs: results,
  strips_expected: {
    bow_release: `${ROOT}/assets/animations/combat/bow_release.png`,
    cast: `${ROOT}/assets/animations/combat/cast.png`,
  },
  layout: { cell: RES, frames: N_FRAMES, strip: [RES * N_FRAMES, RES] },
  camera: { ortho_scale: 1.7, location: [0, -6, 0.68], target: [0, 0, 0.68] },
  note: 'Run tools/baku/assemble_combat_anim_ranged.sh to +append strips and build dark preview.',
};
