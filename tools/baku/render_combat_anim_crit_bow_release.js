// Baku Psychoscript: CRITICAL-HIT flipbook strip for the "bow_release" style
// (hooded green ranger firing a charged golden-crimson power shot).
//
// Outputs (assembled afterwards with tools/baku/assemble_combat_anim_crit_bow_release.sh):
//   /tmp/baku_canim_crit_bow/crit_bow_release_0..7.png  (320x320 RGBA each)
//   /tmp/baku_qa/sheet_anim_crit_bow_release.png        (4x2 QA contact sheet)
//   assets/animations/combat/crit_bow_release.png       (2560x320 RGBA strip)
//   /tmp/baku_qa/preview_anim_crit_bow_release.png      (dark-bg preview)
//
// Locked camera / anchor contract (identical to normal ranged strip):
//   ortho camera at [0, -6, 0.68], target [0, 0, 0.68], ortho_scale 1.7
//   320x320 px, transparent film, character root at origin (front = +X world,
//   z = 0 feet), ground z=0 -> y~288 px, x=0 -> x~160 px.
//
// 8-frame timing (phase = idx / 7):
//   idx0: ready coil, golden charge begins (aura ring + orb at arrowhead + sparks)
//   idx1: deep charged draw, blazing orb, large rotating aura sigil ring, gathering motes
//   idx2: CRIT LOOSE - explosive lunge, release starburst + shock rings, arrow streaks out
//   idx3: peak flight - huge layered gold/white/crimson streak + split fins + helix
//         ribbons, blazing arrow star reaching far right, draw arm flung back
//   idx4: far-right impact burst (tall layered starburst + shock rings), energy beam from
//         the bow into the burst, body recoil
//   idx5: aftermath - dissipating burst/ring/ghost streak, falling embers, bow lowering
//   idx6: recovery - embers fading, bow nearly at rest
//   idx7: clean ready stance (near idx0) for loopability
//
// Exact run instructions (from repo root, wrapped in the slot helper):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     session="ds-baku-crit-bow"
//     trap "$HOME/.local/bin/ba --session \"$session\" session.shutdown >/dev/null 2>&1 || true" EXIT
//     mkdir -p /tmp/baku_canim_crit_bow
//     $HOME/.local/bin/ba --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/render_combat_anim_crit_bow_release.js
//   '
//   bash tools/baku/assemble_combat_anim_crit_bow_release.sh
//
// Optional params (pass with --params '{"frames":[2,3]}'):
//   frames: [0..7] subset (skips QA sheet unless all 8)
//   bloom: false to disable compositor glare.

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const OUT_DIR = '/tmp/baku_canim_crit_bow';
const QA_DIR = '/tmp/baku_qa';
const STYLE = 'crit_bow_release';
const RES = 320;
const N_FRAMES = 8;
const P = (typeof params !== 'undefined' && params && typeof params === 'object') ? params : {};

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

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
  if (!bs) return;
  bs.inputs.get('Emission Strength').default_value = strength;
  try { mat.node_tree.update_tag(); } catch (e) {}
  try { mat.update_tag(); } catch (e) {}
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
  const world = D.worlds.new('CritAnimWorld');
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
    const t = D.node_groups.new('CritAnimComp', 'CompositorNodeTree');
    t.interface.new_socket({ name: 'Image', in_out: 'OUTPUT', socket_type: 'NodeSocketColor' });
    const rl = t.nodes.new('CompositorNodeRLayers');
    const gl = t.nodes.new('CompositorNodeGlare');
    gl.inputs.get('Type').default_value = 'Bloom';
    try { gl.inputs.get('Quality').default_value = 'Medium'; } catch (e) {}
    gl.inputs.get('Threshold').default_value = 1.0;
    try { gl.inputs.get('Smoothness').default_value = 0.3; } catch (e) {}
    gl.inputs.get('Strength').default_value = 0.24;
    gl.inputs.get('Size').default_value = 0.30;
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

// Unit ring baked in the parent's YZ plane (faces the side camera); scale object
// uniformly by the desired radius.
function makeUnitRing(name, mat, parent, minorFrac) {
  return meshTorus(name, mat, 1.0, minorFrac, [0, 0, 0], [0, Math.PI / 2, 0], parent, [1, 1, 1], true);
}

// Starburst in the parent's YZ plane (faces the side camera).
function buildBurst(name, mat, count, len, rad, parent, phase, coreMult) {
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
  const cm = coreMult === undefined ? 2.1 : coreMult;
  const core = meshIco(`${name}_core`, mat, [rad * cm, rad * cm, rad * cm], [0, 0, 0], pivot, null, true);
  meshes.push(core);
  return { pivot, meshes };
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
  const a1 = phi - B;
  const ky = Math.sin(a1) * L1, kz = -Math.cos(a1) * L1;
  const a2 = Math.atan2(y - ky, -(z - kz));
  thigh.rotation_euler = [a1, 0, 0];
  knee.rotation_euler = [a2 - a1, 0, 0];
  ankle.rotation_euler = [-(lean + a2), 0, 0];
  return { a1, a2 };
}

// ===========================================================================
// CRIT "bow_release" — hooded green ranger, charged golden-crimson power shot
// ===========================================================================
const R_ARM_L1 = 0.195;
const R_ARM_L2 = 0.185;
const R_LEG_L1 = 0.205;
const R_LEG_L2 = 0.205;
const R_ANKLE_Z = 0.042;
const R_ARROW_L = 0.28;
const R_ARROW_XOFF = -0.29;

function buildCritRanger() {
  const M = {};
  M.green = makeMat('r_green', '#256b42', 0.72, 0.0);
  M.greenDk = makeMat('r_greenDk', '#164a2f', 0.76, 0.0);
  M.greenLt = makeMat('r_greenLt', '#3c8f5c', 0.68, 0.0);
  M.leather = makeMat('r_leather', '#6c4728', 0.74, 0.0);
  M.leatherDk = makeMat('r_leatherDk', '#38261a', 0.80, 0.0);
  M.leatherLt = makeMat('r_leatherLt', '#94683a', 0.70, 0.0);
  M.gold = makeMat('r_gold', '#d9a23c', 0.32, 0.75, '#ff9a1c', 0.0);
  M.skin = makeMat('r_skin', '#d99a6c', 0.58, 0.0);
  M.dark = makeMat('r_dark', '#1b1512', 0.55, 0.0);
  M.pants = makeMat('r_pants', '#473d31', 0.84, 0.0);
  M.wood = makeMat('r_wood', '#7f5027', 0.52, 0.0);
  M.woodLt = makeMat('r_woodLt', '#b47e40', 0.45, 0.05);
  M.string = makeMat('r_string', '#ffe2a8', 0.4, 0.0, '#ffdf9a', 1.0);
  M.arrowShaft = makeMat('r_arrowShaft', '#d99a36', 0.35, 0.0, '#ff9a1e', 0.75);
  M.arrowHead = makeMat('r_arrowHead', '#ffe2a0', 0.25, 0.0, '#ffd47a', 1.5);
  M.fletch = makeMat('r_fletch', '#c07a1e', 0.5, 0.0, '#ff9214', 0.25);
  M.eyeGlint = makeMat('r_eyeGlint', '#fff0c8', 0.3, 0.0, '#ffe9b0', 1.3);

  // ---- CRIT VFX materials (separate per effect group so brightness is independent) ----
  // Near-black base colours + deep saturated emission colours: brightness is driven
  // by Emission Strength, so per-frame fades work and AgX keeps gold/crimson rich.
  M.sCrim = makeMat('c_sCrim', '#200306', 0.45, 0, '#d8081a', 0.92);
  M.sGold = makeMat('c_sGold', '#341802', 0.45, 0, '#ff8e08', 1.12);
  M.sCore = makeMat('c_sCore', '#4a3a1a', 0.45, 0, '#ffe096', 1.32);
  M.fCrim = makeMat('c_fCrim', '#260508', 0.45, 0, '#dc0a1c', 1.08);
  M.fGold = makeMat('c_fGold', '#341802', 0.45, 0, '#ff9408', 1.32);
  M.fCore = makeMat('c_fCore', '#4c3c1c', 0.45, 0, '#ffe29a', 1.68);
  M.fRingGold = makeMat('c_fRingGold', '#341802', 0.45, 0, '#ff8a0a', 1.05);
  M.fRingCrim = makeMat('c_fRingCrim', '#260508', 0.45, 0, '#d8081a', 1.02);
  M.bCrim = makeMat('c_bCrim', '#260508', 0.45, 0, '#dc0a1c', 1.08);
  M.bGold = makeMat('c_bGold', '#341802', 0.45, 0, '#ff9608', 1.32);
  M.bCore = makeMat('c_bCore', '#4c3c1c', 0.45, 0, '#ffe29a', 1.72);
  M.bRingGold = makeMat('c_bRingGold', '#341802', 0.45, 0, '#ff8a0a', 1.10);
  M.bRingCrim = makeMat('c_bRingCrim', '#260508', 0.45, 0, '#d8081a', 1.02);
  M.aGold = makeMat('c_aGold', '#341802', 0.45, 0, '#ff9608', 1.36);
  M.aCrim = makeMat('c_aCrim', '#260508', 0.45, 0, '#dc0a1c', 1.12);
  M.aCore = makeMat('c_aCore', '#4c3c1c', 0.45, 0, '#ffe29a', 1.66);
  M.orbGold = makeMat('c_orbGold', '#341802', 0.45, 0, '#ff960c', 1.22);
  M.orbCrim = makeMat('c_orbCrim', '#260508', 0.45, 0, '#dc0a1c', 1.06);
  M.orbCore = makeMat('c_orbCore', '#4c3c1c', 0.45, 0, '#ffe29a', 1.62);
  M.auraGold = makeMat('c_auraGold', '#221203', 0.5, 0, '#ff8a08', 1.00);
  M.auraCrim = makeMat('c_auraCrim', '#1e0409', 0.5, 0, '#d80a1e', 0.92);
  M.auraWhite = makeMat('c_auraWhite', '#33280f', 0.5, 0, '#ffcc70', 1.05);
  M.emberGold = makeMat('c_emberGold', '#341802', 0.5, 0, '#ff9810', 1.42);
  M.emberCrim = makeMat('c_emberCrim', '#260508', 0.5, 0, '#e00c1c', 1.22);
  M.emberWhite = makeMat('c_emberWhite', '#4a3a1a', 0.5, 0, '#ffd884', 1.55);

  const root = makeEmpty('r_root', null, [0, 0, 0], [0, 0, Math.PI / 2]);
  const pelvis = makeEmpty('r_pelvis', root, [0, 0, 0.42]);

  // ---- torso / hips (identical to the normal ranger rig) ----
  meshBox('r_hips', M.leather, [0.25, 0.215, 0.15], [0, 0, 0.03], null, pelvis,
    0.03, (c) => { if (c.z < 0) { c.x *= 1.06; c.y *= 1.06; } });
  meshBox('r_hem_front', M.green, [0.15, 0.035, 0.17], [0, -0.105, -0.045], [0.12, 0, 0], pelvis, 0.02);
  meshBox('r_hem_back', M.green, [0.20, 0.035, 0.19], [0, 0.108, -0.045], [-0.14, 0, 0], pelvis, 0.02);
  for (const sx of [-1, 1]) {
    meshBox('r_hem_side', M.greenDk, [0.035, 0.17, 0.18], [sx * 0.118, 0.0, -0.045], [0, 0, sx * 0.10], pelvis, 0.02);
  }
  meshBox('r_belt', M.leatherDk, [0.27, 0.238, 0.055], [0, 0, 0.108], null, pelvis, 0.014);
  meshBox('r_buckle', M.gold, [0.07, 0.028, 0.058], [0, -0.125, 0.108], null, pelvis, 0.01);
  meshBox('r_pouch', M.leatherLt, [0.055, 0.105, 0.105], [-0.145, 0.03, 0.062], [0, 0, 0.06], pelvis, 0.018);
  meshBox('r_pouch_flap', M.leather, [0.062, 0.108, 0.04], [-0.147, 0.03, 0.10], [0, 0, 0.06], pelvis, 0.012);
  meshIco('r_pouch_stud', M.gold, [0.016, 0.016, 0.016], [-0.176, 0.03, 0.085], pelvis);
  meshBox('r_torso', M.green, [0.285, 0.24, 0.255], [0, 0, 0.24], null, pelvis, 0.042,
    (c) => { if (c.z < 0) { c.x *= 0.86; c.y *= 0.90; } if (c.z > 0) { c.x *= 1.04; c.y *= 1.0; } });
  meshBox('r_chest_guard', M.leather, [0.24, 0.06, 0.19], [0, -0.10, 0.25], [0.06, 0, 0], pelvis, 0.02);
  meshBox('r_chest_back', M.leatherDk, [0.23, 0.05, 0.17], [0, 0.105, 0.25], [-0.05, 0, 0], pelvis, 0.02);
  meshStrut('r_strap', M.leatherDk, [-0.125, -0.135, 0.345], [0.11, -0.135, 0.165], 0.036, 0.018, pelvis, 0.006, [0, -1, 0]);
  meshBox('r_strap_buckle', M.gold, [0.048, 0.024, 0.048], [0.012, -0.148, 0.262], [0, Math.PI / 4, 0], pelvis, 0.008);
  meshBox('r_side_pouch', M.leatherLt, [0.05, 0.095, 0.09], [-0.138, 0.035, 0.20], [0, 0, 0.05], pelvis, 0.016);
  meshBox('r_side_pouch_flap', M.leather, [0.056, 0.10, 0.036], [-0.141, 0.035, 0.235], [0, 0, 0.05], pelvis, 0.012);
  meshCone('r_collar', M.greenDk, 12, 0.185, 0.115, 0.10, [0, 0.005, 0.355], null, pelvis, true, [0.85, 1, 1]);
  meshTorus('r_collar_trim', M.gold, 0.176, 0.011, [0, 0.005, 0.318], null, pelvis, [0.85, 0.86, 1]);

  // ---- head ----
  const head = makeEmpty('r_head', pelvis, [0, -0.005, 0.375]);
  meshCylBetween('r_neck', M.skin, 10, 0.055, 0.06, [0, 0, -0.03], [0, 0, 0.05], head, true);
  meshSphere('r_face', M.skin, [0.13, 0.15, 0.135], [0, -0.075, 0.108], head);
  meshSphere('r_hood', M.green, [0.128, 0.172, 0.162], [0, 0.04, 0.135], head);
  meshTorus('r_hood_rim', M.greenLt, 0.13, 0.026, [0, -0.088, 0.112], [Math.PI / 2, 0, 0], head);
  meshCone('r_hood_tip', M.greenDk, 10, 0.082, 0.012, 0.19, [0, 0.105, 0.25], [-0.92, 0, 0], head, true);
  meshBox('r_feather', M.leatherLt, [0.02, 0.048, 0.125], [0.0, 0.172, 0.305], [-0.68, 0, 0], head, 0.008,
    (c) => { if (c.z > 0) c.y *= 0.55; });
  meshBox('r_feather_tip', M.gold, [0.022, 0.032, 0.03], [0.0, 0.208, 0.35], [-0.68, 0, 0], head, 0.006);
  meshSphere('r_eye_near', M.dark, [0.027, 0.022, 0.035], [-0.058, -0.212, 0.112], head, { seg: 12, ring: 8 });
  meshSphere('r_eye_far', M.dark, [0.027, 0.022, 0.035], [0.058, -0.212, 0.112], head, { seg: 12, ring: 8 });
  meshSphere('r_eye_glint_n', M.eyeGlint, [0.009, 0.008, 0.010], [-0.050, -0.236, 0.126], head, { seg: 8, ring: 6 });
  meshSphere('r_eye_glint_f', M.eyeGlint, [0.009, 0.008, 0.010], [0.050, -0.236, 0.126], head, { seg: 8, ring: 6 });
  meshBox('r_brow_near', M.greenDk, [0.052, 0.018, 0.015], [-0.058, -0.206, 0.160], [0, 0.14, 0.0], head, 0.004);
  meshBox('r_brow_far', M.greenDk, [0.052, 0.018, 0.015], [0.058, -0.206, 0.160], [0, -0.14, 0.0], head, 0.004);
  meshSphere('r_nose', M.skin, [0.024, 0.028, 0.021], [0, -0.222, 0.082], head, { seg: 10, ring: 6 });
  meshBox('r_mouth', M.leather, [0.045, 0.018, 0.011], [0, -0.206, 0.045], null, head, 0.004);
  meshIco('r_clasp', M.gold, [0.026, 0.018, 0.026], [0, -0.165, 0.005], head);

  // ---- cape ----
  const cape = makeEmpty('r_cape', pelvis, [0, 0.105, 0.345]);
  const capeWorldPts = [
    [0, 0.075, 0.36], [0, 0.175, 0.335], [0, 0.265, 0.15], [0, 0.33, -0.05],
    [0, 0.33, -0.17], [0, 0.235, -0.13], [0, 0.155, 0.02], [0, 0.09, 0.22],
  ];
  const capePts = capeWorldPts.map((p) => [p[0] - 0.06, p[1] - 0.105, p[2] - 0.345]);
  meshPlate('r_cape_cloth', M.green, capePts, [0.25, 0, 0], cape, 0.022);
  const capeTrim = [[0, 0.272, 0.13], [0, 0.335, -0.05], [0, 0.335, -0.168], [0, 0.30, -0.15], [0, 0.305, -0.04], [0, 0.245, 0.125]]
    .map((p) => [p[0] - 0.055, p[1] - 0.105, p[2] - 0.345]);
  meshPlate('r_cape_trim', M.greenLt, capeTrim, [0.235, 0, 0], cape, 0.008);

  // ---- quiver + spare arrows ----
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

  // ---- legs ----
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

  // ---- arms ----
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

  // ---- bow ----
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
    const tip = q[4], prev = q[3];
    const tipEnd = [0, tip[1] - 0.005, tip[2] + (upper ? 0.03 : -0.03)];
    meshStrut(`${upper ? 'r_tipU' : 'r_tipD'}`, M.gold, tip, tipEnd, thicks[4], widths[4], pivot, 0.006, [1, 0, 0]);
    return pivot;
  }
  const bowLimbU = buildLimb('L');
  const bowLimbD = buildLimb('D');
  const stringU = unitCylinder('r_stringU', M.string, bowPivot, 8);
  const stringD = unitCylinder('r_stringD', M.string, bowPivot, 8);

  // ---- arrow (points along local -Y; origin at nock) ----
  const arrowPivot = makeEmpty('r_arrow', root, [0.02, -0.30, 0.85]);
  const arrowParts = [];
  arrowParts.push(meshCylBetween('r_arrow_shaft', M.arrowShaft, 8, 0.014, 0.014, [0, 0.0, 0], [0, -R_ARROW_L + 0.07, 0], arrowPivot, true));
  arrowParts.push(meshCylBetween('r_arrow_head', M.arrowHead, 8, 0.040, 0.001, [0, -R_ARROW_L + 0.085, 0], [0, -R_ARROW_L, 0], arrowPivot, true));
  arrowParts.push(meshCylBetween('r_arrow_collar', M.gold, 8, 0.018, 0.018, [0, -R_ARROW_L + 0.078, 0], [0, -R_ARROW_L + 0.095, 0], arrowPivot, true));
  arrowParts.push(meshSphere('r_arrow_nock', M.gold, [0.016, 0.020, 0.016], [0, 0.008, 0], arrowPivot, { seg: 10, ring: 6 }));
  for (let i = 0; i < 3; i++) {
    const ang = i * (Math.PI * 2 / 3) + 0.4;
    const rad = 0.028;
    const vane = meshBox(`r_arrow_vane${i}`, M.fletch, [0.007, 0.068, 0.036],
      [Math.cos(ang) * rad, -0.050, Math.sin(ang) * rad], [0, -ang + Math.PI / 2, 0], arrowPivot, 0.004);
    arrowParts.push(vane);
  }

  // =========================================================================
  // CRIT VFX GEOMETRY (all 3D, all parented into the same root-local frame)
  // =========================================================================

  // ---- 1. Charged aura sigil ring behind the archer (faces camera in YZ plane) ----
  // root-local +X = away from camera; placed behind the ranger's back plane.
  const AURA_R = 0.46;
  const auraUnit = makeEmpty('c_auraUnit', root, [0.34, 0.02, 0.62]);
  const auraMeshes = [];
  const auraOuter = makeUnitRing('c_auraRingOuter', M.auraGold, auraUnit, 0.040);
  auraOuter.scale = [AURA_R, AURA_R, AURA_R];
  const auraMid = makeUnitRing('c_auraRingMid', M.auraCrim, auraUnit, 0.032);
  auraMid.scale = [AURA_R * 0.74, AURA_R * 0.74, AURA_R * 0.74];
  const auraInner = makeUnitRing('c_auraRingInner', M.auraWhite, auraUnit, 0.022);
  auraInner.scale = [AURA_R * 0.46, AURA_R * 0.46, AURA_R * 0.46];
  auraMeshes.push(auraOuter, auraMid, auraInner);
  // 12 short tapered ticks + 4 long cardinal sun spikes around the outer ring
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2 + 0.13;
    const long = (i % 2 === 0);
    const r0 = AURA_R * 0.995, r1 = AURA_R * (long ? 1.085 : 1.050);
    const sp = meshCylBetween(`c_auraSpoke${i}`, long ? M.auraGold : M.auraCrim, 6,
      long ? 0.026 : 0.020, 0.003,
      [0, Math.cos(a) * r0, Math.sin(a) * r0], [0, Math.cos(a) * r1, Math.sin(a) * r1], auraUnit, false);
    auraMeshes.push(sp);
  }
  for (let i = 0; i < 4; i++) {
    const a = (i / 4) * Math.PI * 2;
    const r0 = AURA_R * 1.03, r1 = AURA_R * (i % 2 === 0 ? 1.22 : 1.19);
    const ray = meshCylBetween(`c_auraRay${i}`, M.auraGold, 6, 0.036, 0.002,
      [0, Math.cos(a) * r0, Math.sin(a) * r0], [0, Math.cos(a) * r1, Math.sin(a) * r1], auraUnit, false);
    auraMeshes.push(ray);
  }
  for (let i = 0; i < 6; i++) {
    const a = (i / 6) * Math.PI * 2 + 0.39;
    const big = (i % 2 === 0);
    const d = big ? 0.040 : 0.028;
    const rr = AURA_R * 0.74;
    const rune = meshBox(`c_auraRune${i}`, big ? M.auraWhite : M.auraGold, [0.030, d, d],
      [0, Math.cos(a) * rr, Math.sin(a) * rr], [Math.PI / 4, 0, 0], auraUnit, 0.005);
    auraMeshes.push(rune);
  }

  // ---- 2. Charge orb / star gathered at the arrowhead ----
  const orbPivot = makeEmpty('c_orbPivot', root, [-0.12, 0.0, 0.80]);
  const orbCore = meshIco('c_orbCore', M.orbCore, [0.034, 0.034, 0.034], [0, 0, 0], orbPivot, null, true);
  const orbGold = buildBurst('c_orbG', M.orbGold, 8, 0.105, 0.018, orbPivot, 0.25, 0.6);
  const orbCrim = buildBurst('c_orbC', M.orbCrim, 6, 0.135, 0.012, orbPivot, 0.65, 0.5);
  const orbRing1 = makeUnitRing('c_orbRing1', M.orbGold, orbPivot, 0.10);
  const orbRing2 = makeUnitRing('c_orbRing2', M.orbCrim, orbPivot, 0.085);
  const orbMeshes = [orbCore, ...orbGold.meshes, ...orbCrim.meshes, orbRing1, orbRing2];

  // ---- 3. Blazing star at the arrowhead (child of arrow pivot) ----
  const arrowStarPivot = makeEmpty('c_arrowStar', arrowPivot, [0, -R_ARROW_L + 0.012, 0]);
  const aStarGold = buildBurst('c_astarG', M.aGold, 8, 0.060, 0.024, arrowStarPivot, 0.15, 0.6);
  const aStarCrim = buildBurst('c_astarC', M.aCrim, 8, 0.095, 0.016, arrowStarPivot, 0.54, 0.5);
  const aStarCore = meshIco('c_astarCore', M.aCore, [0.025, 0.025, 0.025], [0, 0, 0], arrowStarPivot, null, true);
  const arrowStarMeshes = [aStarCore, ...aStarGold.meshes, ...aStarCrim.meshes];

  // ---- 4. Layered crit streak (pivot at nock, trailing cones point +Y = backward) ----
  // Layers are stacked slightly toward the camera (negative local X) so the gold mid
  // layer and white-hot core read in front of the crimson outer cone instead of being
  // hidden inside it.
  const streakPivot = makeEmpty('c_streak', root, [0, 0, 0]);
  const streakOuter = coneAlongY('c_streak_outer', M.sCrim, 0.150, 0.002, 14, streakPivot);
  streakOuter.location = [0.032, 0, 0];
  const streakGold = coneAlongY('c_streak_gold', M.sGold, 0.106, 0.0015, 14, streakPivot);
  streakGold.location = [-0.022, 0, 0];
  const streakCore = coneAlongY('c_streak_core', M.sCore, 0.050, 0.001, 10, streakPivot);
  streakCore.location = [-0.060, 0, 0];
  const streakFins = [];
  function addFin(name, mat, angle, rBase, radOff, baseLen, xDepth) {
    const pv = makeEmpty(name + '_pv', streakPivot, [xDepth, 0.0, radOff], [angle, 0, 0]);
    const ob = coneAlongY(name, mat, rBase, 0.001, 8, pv);
    streakFins.push({ pv, ob, baseLen });
    return ob;
  }
  // split secondary streaks fanning up/down off the main shaft
  addFin('c_finTG', M.sGold, 0.11, 0.032, 0.070, 0.88, -0.036);
  addFin('c_finBG', M.sGold, -0.11, 0.032, -0.070, 0.88, -0.036);
  addFin('c_finTC', M.sCrim, 0.21, 0.026, 0.086, 0.78, 0.016);
  addFin('c_finBC', M.sCrim, -0.21, 0.026, -0.086, 0.78, 0.016);
  addFin('c_finTW', M.sGold, 0.31, 0.015, 0.058, 0.66, -0.016);
  addFin('c_finBW', M.sGold, -0.31, 0.015, -0.058, 0.66, -0.016);
  // Helix ribbons (unit length along local Y, scaled per frame via helixPivot).
  const helixPivot = makeEmpty('c_helix', streakPivot, [-0.088, 0, 0]);
  function buildHelixStrand(name, mat, phase, turns, amp, rStart, rEnd, n) {
    const pts = [];
    for (let i = 0; i < n; i++) {
      const t = i / (n - 1);
      const a = phase + turns * Math.PI * 2 * t;
      pts.push([amp * Math.sin(a), 0.01 + t * 0.99, amp * Math.cos(a)]);
    }
    const out = [];
    for (let i = 0; i < n - 1; i++) {
      const t = (i + 0.5) / (n - 1);
      const rad = rStart + (rEnd - rStart) * t;
      const ob = unitCylinder(`${name}_${i}`, mat, helixPivot, 6);
      aimUnitCyl(ob, pts[i], pts[i + 1], rad);
      out.push(ob);
    }
    return out;
  }
  const helixMeshes = buildHelixStrand('c_helixG', M.sGold, 0.0, 0.95, 0.185, 0.028, 0.007, 24)
    .concat(buildHelixStrand('c_helixC', M.sCrim, Math.PI, 0.95, 0.212, 0.024, 0.006, 24));
  const streakMeshes = [streakOuter, streakGold, streakCore, ...streakFins.map((f) => f.ob), ...helixMeshes];

  // ---- 5. Release flash (explosive starburst + shock rings at the bow muzzle) ----
  const flashPivot = makeEmpty('c_flash', root, [-0.105, -0.345, 0.812]);
  const flashCrim = buildBurst('c_flashC', M.fCrim, 12, 0.300, 0.026, flashPivot, 0.20, 0.8);
  const flashGold = buildBurst('c_flashG', M.fGold, 12, 0.235, 0.040, flashPivot, 0.50, 0.7);
  const flashCore = buildBurst('c_flashW', M.fCore, 8, 0.145, 0.036, flashPivot, 0.10, 1.2);
  const flashRing1 = makeUnitRing('c_flashRing1', M.fRingGold, root, 0.05);
  const flashRing2 = makeUnitRing('c_flashRing2', M.fRingCrim, root, 0.045);
  const flashMeshes = [...flashCrim.meshes, ...flashGold.meshes, ...flashCore.meshes];

  // ---- 6. Far-right impact burst (starburst + shock rings) ----
  const burstPivot = makeEmpty('c_burst', root, [-0.12, -0.57, 0.80]);
  const burstCrim = buildBurst('c_burstC', M.bCrim, 14, 0.190, 0.030, burstPivot, 0.26, 0.8);
  const burstGold = buildBurst('c_burstG', M.bGold, 14, 0.150, 0.046, burstPivot, 0.0, 0.75);
  const burstCore = buildBurst('c_burstW', M.bCore, 8, 0.092, 0.042, burstPivot, 0.13, 1.15);
  const burstLong = buildBurst('c_burstL', M.bCrim, 10, 0.300, 0.028, burstPivot, 0.10, 0.5);
  const burstNeedle = buildBurst('c_burstN', M.bGold, 12, 0.235, 0.020, burstPivot, 0.38, 0.3);
  const burstRing1 = makeUnitRing('c_burstRing1', M.bRingGold, root, 0.05);
  const burstRing2 = makeUnitRing('c_burstRing2', M.bRingCrim, root, 0.045);
  const burstMeshes = [...burstCrim.meshes, ...burstGold.meshes, ...burstCore.meshes, ...burstLong.meshes, ...burstNeedle.meshes];

  // ---- 7. Embers / sparks / gathering motes ----
  const emberMats = [M.emberGold, M.emberCrim, M.emberWhite];
  const embers = [];
  for (let i = 0; i < 34; i++) {
    const ob = meshIco(`c_ember${i}`, emberMats[i % 3], [1, 1, 1], [0, 0, -5], root, null, true);
    ob.hide_render = true;
    embers.push(ob);
  }
  const gatherMotes = [];
  for (let i = 0; i < 16; i++) {
    const ob = meshIco(`c_gmote${i}`, [M.emberGold, M.emberWhite, M.emberCrim][i % 3], [1, 1, 1], [0, 0, -5], root, null, true);
    ob.hide_render = true;
    gatherMotes.push(ob);
  }

  // ---- 8. FX point light (lights the ranger from the glowing charge / burst) ----
  const fxData = D.lights.new('c_fxLight', 'POINT');
  fxData.energy = 0;
  fxData.color = [1.0, 0.72, 0.36];
  fxData.shadow_soft_size = 0.12;
  const fxLight = D.objects.new('c_fxLight', fxData);
  C.scene.collection.objects.link(fxLight);
  fxLight.parent = root;
  fxLight.location = [-0.15, -0.35, 0.8];

  return {
    root, pelvis, head, cape, legL, legR, armL, armR,
    bowPivot, bowLimbU, bowLimbD, stringU, stringD,
    arrowPivot, arrowParts, arrowStarPivot, arrowStarMeshes, aStarGold, aStarCrim,
    auraUnit, auraMeshes,
    orbPivot, orbMeshes, orbGold, orbCrim, orbRing1, orbRing2,
    streakPivot, streakOuter, streakGold, streakCore, streakFins, helixPivot, streakMeshes,
    flashPivot, flashCrim, flashGold, flashCore, flashRing1, flashRing2, flashMeshes,
    burstPivot, burstCrim, burstGold, burstCore, burstLong, burstNeedle, burstRing1, burstRing2, burstMeshes,
    embers, gatherMotes, fxLight, M,
  };
}

// ---------------------------------------------------------------------------
// Ember layout helpers (root-local coords: x = depth, y = -world X, z = up)
// ---------------------------------------------------------------------------
function radEmbers(cx, cz, n, rMin, rMax, sMin, sMax, seed, depthX) {
  const out = [];
  const dx0 = depthX === undefined ? -0.16 : depthX;
  for (let i = 0; i < n; i++) {
    const a = i * 2.39996 + seed * 1.93;
    const h1 = hash01(seed * 11.3 + i * 3.7 + 0.5);
    const h2 = hash01(seed * 5.9 + i * 8.1 + 2.1);
    const h3 = hash01(seed * 3.1 + i * 5.3 + 4.7);
    const d = rMin + (rMax - rMin) * (0.25 + 0.75 * h1);
    const s = sMin + (sMax - sMin) * h2;
    const wx = cx + Math.cos(a) * d;
    const wz = cz + Math.sin(a) * d * 0.95;
    const dx = dx0 + (h3 - 0.5) * 0.16;
    out.push([dx, -wx, wz, s, 0, 1.0 + 1.6 * h1, a, 0]);
  }
  return out;
}

function streakEmbers(x0, x1, z, n, spread, sMin, sMax, seed) {
  const out = [];
  for (let i = 0; i < n; i++) {
    const h1 = hash01(seed * 3.3 + i * 4.1 + 0.3);
    const h2 = hash01(seed * 7.7 + i * 2.9 + 1.9);
    const h3 = hash01(seed * 1.9 + i * 6.3 + 3.1);
    const wx = x0 + (x1 - x0) * ((i + 0.5 + (h1 - 0.5) * 0.6) / n);
    const wz = z + (h2 - 0.5) * 2 * spread;
    const s = sMin + (sMax - sMin) * h3;
    out.push([-0.17 + (h3 - 0.5) * 0.10, -wx, wz, s, 0, 1.6 + 1.8 * h1, 0.0, 0]);
  }
  return out;
}

function scatEmbers(seed, n, x0, x1, z0, z1, sMin, sMax) {
  const out = [];
  for (let i = 0; i < n; i++) {
    const h1 = hash01(seed * 3.3 + i * 4.1 + 0.3);
    const h2 = hash01(seed * 7.7 + i * 2.9 + 1.9);
    const h3 = hash01(seed * 1.9 + i * 6.3 + 3.1);
    const wx = x0 + (x1 - x0) * ((i + 0.5 + (h1 - 0.5) * 0.7) / n);
    const wz = z0 + (z1 - z0) * h2;
    const s = sMin + (sMax - sMin) * h3;
    out.push([-0.16 + (h3 - 0.5) * 0.22, -wx, wz, s, 0, 1.0 + 0.5 * h1, 0.6 + 2.2 * h3, 0.3]);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Crit pose table
// ---------------------------------------------------------------------------
function critPoses() {
  const poses = [];

  // idx0: ready coil — deeper athletic stance, charge begins
  poses.push({
    lean: -0.055, py: 0.014, pz: 0.392, head: -0.05, cape: -0.06,
    footL: [0.085, 0.125], footR: [-0.085, -0.135],
    G: [-0.035, -0.245, 0.735], bowTilt: 0.09, flex: 0.02, draw: 0.085,
    arrow: { mode: 'nocked', emit: 1.15, scale: 1.02 },
    rPole: [0.0, 1.0, 0.35], lPole: [0.25, 0.5, -0.85],
    aura: { s: 0.78, gold: 0.66, crimson: 0.56, rune: 0.70, roll: 0.12 },
    orb: { s: 0.42, emit: 0.9 },
    gather: { r: 0.155, s: 0.013, phase: 0.4, arms: 1, n: 6 },
    star: { s: 0.26, emit: 0.9, roll: 0.2 },
    stringEmit: 0.25, goldEmit: 0.18, emberEmit: 0.85,
    embers: radEmbers(0.43, 0.74, 5, 0.06, 0.14, 0.008, 0.016, 0.7),
    fxLight: { pos: [-0.12, -0.42, 0.78], energy: 2.2, color: [1.0, 0.72, 0.36] },
  });

  // idx1: full charged draw — deep coil, blazing orb, big rotating aura sigil
  poses.push({
    lean: -0.11, py: 0.03, pz: 0.368, head: -0.09, cape: -0.17,
    footL: [0.085, 0.12], footR: [-0.085, -0.155],
    G: [-0.035, -0.258, 0.795], bowTilt: -0.085, flex: 0.13, draw: 0.215,
    arrow: { mode: 'nocked', emit: 1.55, scale: 1.05 },
    rPole: [0.0, 1.0, 0.55], lPole: [0.25, 0.5, -0.85],
    aura: { s: 1.0, gold: 1.0, crimson: 0.9, rune: 1.0, roll: 0.32 },
    orb: { s: 1.0, emit: 1.0 },
    gather: { r: 0.21, s: 0.016, phase: 1.6, arms: 2, n: 12 },
    star: { s: 0.62, emit: 1.0, roll: 0.5 },
    stringEmit: 0.9, goldEmit: 0.55, emberEmit: 1.0,
    embers: radEmbers(0.316, 0.772, 10, 0.10, 0.30, 0.009, 0.020, 1.4).concat(
      scatEmbers(1.9, 4, -0.42, -0.18, 0.55, 1.08, 0.008, 0.016)),
    fxLight: { pos: [-0.12, -0.32, 0.79], energy: 7.0, color: [1.0, 0.70, 0.32] },
  });

  // idx2: CRIT LOOSE — explosive forward lunge, starburst + shock rings, arrow streaks out
  poses.push({
    lean: 0.155, py: -0.032, pz: 0.385, head: 0.05, cape: 0.22,
    footL: [0.085, 0.135], footR: [-0.085, -0.16],
    G: [-0.035, -0.305, 0.805], bowTilt: -0.035, flex: -0.085, draw: 0,
    arrow: { mode: 'fly', tipX: 0.64, z: 0.815, emit: 1.3, scale: 1.12 },
    rHand: [-0.14, 0.195, 0.875], rPole: [0.0, 1.0, 0.45], lPole: [0.25, 0.45, -0.85],
    aura: { s: 1.26, gold: 0.85, crimson: 0.78, rune: 0.85, roll: 0.55 },
    flash: { pos: [-0.16, -0.35, 0.812], s: 0.92, emit: 1.0, roll: 0.10,
      r1: { r: 0.155, e: 1.0 }, r2: { r: 0.10, e: 0.85 } },
    star: { s: 0.55, emit: 1.0, roll: 0.35 },
    streak: { len: 0.40, w: 1.02, emit: 1.0, helix: 0.86, helixRad: 0.80 },
    stringEmit: 0.8, goldEmit: 0.9, emberEmit: 1.0,
    embers: radEmbers(0.36, 0.812, 12, 0.08, 0.24, 0.010, 0.022, 2.1).concat(
      streakEmbers(0.16, 0.56, 0.815, 5, 0.10, 0.009, 0.018, 2.7)),
    fxLight: { pos: [-0.14, -0.36, 0.81], energy: 10.0, color: [1.0, 0.72, 0.36] },
  });

  // idx3: peak flight — huge layered streak + split fins + helix ribbons, arrow star at right
  poses.push({
    lean: 0.13, py: -0.03, pz: 0.382, head: 0.02, cape: 0.18,
    footL: [0.085, 0.13], footR: [-0.085, -0.155],
    G: [-0.035, -0.295, 0.80], bowTilt: -0.05, flex: -0.05, draw: 0,
    arrow: { mode: 'fly', tipX: 0.71, z: 0.812, emit: 1.45, scale: 1.12 },
    rHand: [-0.14, 0.22, 0.90], rPole: [0.0, 1.0, 0.5], lPole: [0.25, 0.45, -0.85],
    star: { s: 0.22, emit: 1.0, roll: 0.8 },
    streak: { len: 0.44, w: 1.04, emit: 1.0, helix: 1.0, helixRad: 1.02 },
    stringEmit: 0.5, goldEmit: 0.7, emberEmit: 1.0,
    embers: radEmbers(0.61, 0.81, 10, 0.06, 0.11, 0.008, 0.016, 3.3).concat(
      streakEmbers(0.10, 0.52, 0.812, 6, 0.185, 0.009, 0.020, 3.9)),
    fxLight: { pos: [-0.14, -0.56, 0.80], energy: 8.0, color: [1.0, 0.72, 0.38] },
  });

  // idx4: far-right impact burst — arrow buried in the burst, streak still burning, body recoil
  poses.push({
    lean: 0.04, py: -0.02, pz: 0.39, head: 0.0, cape: 0.06,
    footL: [0.085, 0.128], footR: [-0.085, -0.15],
    G: [-0.035, -0.288, 0.79], bowTilt: -0.07, flex: -0.03, draw: 0,
    arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
    rHand: [-0.15, 0.17, 0.80], rPole: [0.0, 1.0, 0.3], lPole: [0.25, 0.45, -0.85],
    streak: { root: [-0.21, -0.325, 0.812], len: 0.40, w: 1.04, emit: 0.95, helix: 0.96, helixRad: 0.98 },
    burst: { pos: [-0.18, -0.505, 0.805], s: 0.88, sy: 0.78, sz: 1.52, emit: 1.0, roll: 0.42,
      r1: { r: 0.196, e: 1.0 }, r2: { r: 0.125, e: 0.9 } },
    stringEmit: 0.25, goldEmit: 0.6, emberEmit: 1.0,
    embers: radEmbers(0.50, 0.805, 24, 0.06, 0.185, 0.012, 0.030, 4.2).concat(
      streakEmbers(0.06, 0.30, 0.81, 4, 0.18, 0.012, 0.022, 4.6)),
    fxLight: { pos: [-0.18, -0.52, 0.80], energy: 10.0, color: [1.0, 0.68, 0.34] },
  });

  // idx5: aftermath — burst/ring/ghost streak dissipating, embers falling, bow lowering
  poses.push({
    lean: 0.0, py: -0.006, pz: 0.398, head: 0.02, cape: 0.02,
    footL: [0.085, 0.128], footR: [-0.085, -0.148],
    G: [-0.033, -0.265, 0.765], bowTilt: -0.01, flex: 0.005, draw: 0,
    arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
    rHand: [-0.175, -0.10, 0.67], rPole: [0.05, 0.9, -0.2], lPole: [0.25, 0.45, -0.85],
    streak: { root: [-0.21, -0.50, 0.808], len: 0.40, w: 0.58, emit: 0.32, helix: 0.9, helixRad: 0.82 },
    burst: { pos: [-0.18, -0.475, 0.805], s: 0.96, sy: 0.80, sz: 1.55, emit: 0.32, roll: 0.7,
      r1: { r: 0.232, e: 0.40 }, r2: { r: 0.152, e: 0.28 } },
    stringEmit: 0.05, goldEmit: 0.25, emberEmit: 0.85,
    embers: scatEmbers(5.5, 16, 0.12, 0.73, 0.35, 1.05, 0.010, 0.024),
    fxLight: { pos: [-0.12, -0.45, 0.78], energy: 3.0, color: [1.0, 0.68, 0.36] },
  });

  // idx6: recovery — embers fading, bow nearly at rest
  poses.push({
    lean: -0.025, py: 0.008, pz: 0.402, head: 0.0, cape: -0.02,
    footL: [0.085, 0.126], footR: [-0.085, -0.14],
    G: [-0.03, -0.225, 0.71], bowTilt: 0.13, flex: 0.012, draw: 0,
    arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
    rHand: [-0.185, -0.02, 0.58], rPole: [0.1, 0.7, -0.45], lPole: [0.25, 0.5, -0.85],
    burst: { pos: [-0.18, -0.385, 0.80], s: 0.44, sy: 0.85, sz: 1.3, emit: 0.08, roll: 1.0,
      r1: { r: 0.225, e: 0.07 }, r2: null },
    stringEmit: 0.05, goldEmit: 0.1, emberEmit: 0.7,
    embers: scatEmbers(6.6, 11, 0.0, 0.64, 0.22, 0.95, 0.008, 0.018),
    fxLight: { pos: [-0.12, -0.40, 0.76], energy: 0.8, color: [1.0, 0.68, 0.36] },
  });

  // idx7: clean ready stance near idx0 (loopable), arrow gone, faint embers only
  poses.push({
    lean: -0.055, py: 0.014, pz: 0.392, head: -0.05, cape: -0.06,
    footL: [0.085, 0.125], footR: [-0.085, -0.135],
    G: [-0.035, -0.245, 0.735], bowTilt: 0.09, flex: 0.02, draw: 0,
    arrow: { mode: 'hidden', emit: 0, scale: 1.0 },
    rHand: [-0.185, -0.06, 0.56], rPole: [0.1, 0.8, -0.3], lPole: [0.25, 0.5, -0.85],
    stringEmit: 0.05, goldEmit: 0.05, emberEmit: 0.40,
    embers: scatEmbers(7.7, 3, 0.18, 0.52, 0.2, 0.5, 0.007, 0.012),
  });

  return poses;
}

let CRIT_POSES = null;

function applyCritPose(rig, idx) {
  const p = CRIT_POSES[idx];
  const M = rig.M;
  const pelvisLoc = [0, p.py, p.pz];
  rig.pelvis.location = pelvisLoc;
  rig.pelvis.rotation_euler = [p.lean, 0, 0];
  rig.head.rotation_euler = [p.head - p.lean * 0.45, 0, 0];
  rig.cape.rotation_euler = [p.cape, 0, 0];

  // Legs planted at root-local targets.
  for (const [leg, foot] of [[rig.legL, p.footL], [rig.legR, p.footR]]) {
    const targetRoot = [leg.hipX, foot[1], R_ANKLE_Z];
    const tp = rootToPelvis(targetRoot, pelvisLoc, p.lean);
    solveLegIK(leg.thigh, leg.knee, leg.ankle, R_LEG_L1, R_LEG_L2, tp, p.lean);
  }

  // Bow / string geometry.
  rig.bowPivot.location = p.G;
  rig.bowPivot.rotation_euler = [p.bowTilt, 0, 0];
  rig.bowLimbU.rotation_euler = [-p.flex, 0, 0];
  rig.bowLimbD.rotation_euler = [p.flex, 0, 0];
  const sf = Math.sin(p.flex), cf = Math.cos(p.flex);
  const tipY = -0.02 * cf + 0.32 * sf;
  const tipZ = 0.085 + 0.02 * sf + 0.32 * cf;
  const nockY = tipY + p.draw;
  aimUnitCyl(rig.stringU, [0, tipY, tipZ], [0, nockY, 0], 0.0085);
  aimUnitCyl(rig.stringD, [0, tipY, -tipZ], [0, nockY, 0], 0.0085);
  const tc = Math.cos(p.bowTilt), ts = Math.sin(p.bowTilt);
  const nockRoot = [p.G[0], p.G[1] + nockY * tc, p.G[2] + nockY * ts];

  // Arrow placement + arrowhead position in root-local coords.
  const am = p.arrow.mode;
  let arrowRoot = null;
  let arrowHeadPos = null;
  if (am === 'nocked') {
    arrowRoot = [p.G[0] + R_ARROW_XOFF, nockRoot[1], nockRoot[2]];
    rig.arrowPivot.location = arrowRoot;
    rig.arrowPivot.rotation_euler = [0, 0, 0];
    rig.arrowPivot.scale = [p.arrow.scale, p.arrow.scale, p.arrow.scale];
    setVisible(rig.arrowParts, true);
    arrowHeadPos = [arrowRoot[0], arrowRoot[1] - (R_ARROW_L - 0.02) * p.arrow.scale, arrowRoot[2]];
  } else if (am === 'fly') {
    const sc = p.arrow.scale;
    const nockWorldX = p.arrow.tipX - R_ARROW_L * sc;
    arrowRoot = [R_ARROW_XOFF, -nockWorldX, p.arrow.z];
    rig.arrowPivot.location = arrowRoot;
    rig.arrowPivot.rotation_euler = [0, 0, 0];
    rig.arrowPivot.scale = [sc, sc, sc];
    setVisible(rig.arrowParts, true);
    arrowHeadPos = [arrowRoot[0], -p.arrow.tipX + 0.02 * sc, p.arrow.z];
  } else {
    setVisible(rig.arrowParts, false);
  }
  const ae = p.arrow.emit || 0;
  setEmit(M.arrowShaft, 0.75 * ae);
  setEmit(M.arrowHead, 1.5 * ae);
  setEmit(M.fletch, 0.30 * ae);
  setEmit(M.gold, p.goldEmit || 0);
  setEmit(M.string, 0.85 + 0.8 * (p.stringEmit || 0));

  // Hands: left on bow grip; right on nock or explicit target.
  const lTarget = [p.G[0], p.G[1] + 0.005, p.G[2]];
  const lTp = rootToPelvis(lTarget, pelvisLoc, p.lean);
  const lPoleV = Vector(p.lPole || [0.25, 0.5, -0.85]);
  solveArmIK(rig.armL.shoulder, rig.armL.elbow, R_ARM_L1, R_ARM_L2, lTp,
    new Vector([lPoleV.x, lPoleV.y * Math.cos(p.lean) + lPoleV.z * Math.sin(p.lean), -lPoleV.y * Math.sin(p.lean) + lPoleV.z * Math.cos(p.lean)]));

  let rTarget;
  if (p.rHand) rTarget = p.rHand;
  else rTarget = [p.G[0] + R_ARROW_XOFF - 0.005, nockRoot[1] + 0.016, nockRoot[2] + 0.008];
  const rTp = rootToPelvis(rTarget, pelvisLoc, p.lean);
  const rPoleV = Vector(p.rPole || [0.0, 1.0, 0.35]);
  solveArmIK(rig.armR.shoulder, rig.armR.elbow, R_ARM_L1, R_ARM_L2, rTp,
    new Vector([rPoleV.x, rPoleV.y * Math.cos(p.lean) + rPoleV.z * Math.sin(p.lean), -rPoleV.y * Math.sin(p.lean) + rPoleV.z * Math.cos(p.lean)]));

  // ---- Aura sigil ring ----
  if (p.aura) {
    rig.auraUnit.scale = [p.aura.s, p.aura.s, p.aura.s];
    rig.auraUnit.rotation_euler = [p.aura.roll, 0.14, 0];
    setVisible(rig.auraMeshes, true);
    setEmit(M.auraGold, 1.00 * p.aura.gold);
    setEmit(M.auraCrim, 0.92 * p.aura.crimson);
    setEmit(M.auraWhite, 1.05 * p.aura.rune);
  } else {
    setVisible(rig.auraMeshes, false);
  }

  // ---- Charge orb at arrowhead ----
  if (p.orb && arrowHeadPos) {
    rig.orbPivot.location = [arrowHeadPos[0], arrowHeadPos[1] + 0.035, arrowHeadPos[2]];
    rig.orbPivot.scale = [p.orb.s, p.orb.s, p.orb.s];
    rig.orbGold.pivot.rotation_euler = [0, idx * 0.35, 0];
    rig.orbCrim.pivot.rotation_euler = [0, idx * 0.35 + 0.4, 0];
    rig.orbRing1.rotation_euler = [idx * 0.5, 0.55, 0];
    rig.orbRing2.rotation_euler = [idx * 0.5 + 1.1, -0.45, 0];
    rig.orbRing1.scale = [0.100, 0.100, 0.100];
    rig.orbRing2.scale = [0.078, 0.078, 0.078];
    setVisible(rig.orbMeshes, true);
    setEmit(M.orbCore, 1.62 * p.orb.emit);
    setEmit(M.orbGold, 1.22 * p.orb.emit);
    setEmit(M.orbCrim, 1.06 * p.orb.emit);
  } else {
    setVisible(rig.orbMeshes, false);
  }

  // ---- Gathering motes spiralling around the orb ----
  let gm = 0;
  if (p.gather && arrowHeadPos) {
    const g = p.gather;
    for (let i = 0; i < g.n && gm < rig.gatherMotes.length; i++) {
      const arm = i % g.arms;
      const ang = g.phase + arm * (Math.PI * 2 / g.arms) + Math.floor(i / g.arms) * 0.85;
      const rr = g.r * (0.58 + 0.5 * hash01(i * 3.1 + idx * 7.7));
      const yOff = rr * 0.92 * Math.cos(ang);
      const zOff = rr * 0.92 * Math.sin(ang);
      const xOff = 0.07 * Math.sin(ang * 2.0 + i);
      const s = g.s * (0.55 + 0.75 * hash01(i * 5.3 + 1.1));
      const ob = rig.gatherMotes[gm++];
      ob.hide_render = false;
      ob.location = [arrowHeadPos[0] + xOff, arrowHeadPos[1] + 0.02 + yOff, arrowHeadPos[2] + zOff];
      ob.scale = [s, s * 1.9, s];
      ob.rotation_euler = [ang, 0, 0];
    }
  }
  for (; gm < rig.gatherMotes.length; gm++) rig.gatherMotes[gm].hide_render = true;

  // ---- Arrowhead star ----
  if (p.star && am !== 'hidden') {
    setVisible(rig.arrowStarMeshes, true);
    rig.arrowStarPivot.scale = [p.star.s, p.star.s, p.star.s];
    rig.aStarCrim.pivot.rotation_euler = [0, p.star.roll || 0, 0];
    rig.aStarGold.pivot.rotation_euler = [0, (p.star.roll || 0) + 0.2, 0];
    setEmit(M.aGold, 1.36 * p.star.emit);
    setEmit(M.aCrim, 1.12 * p.star.emit);
    setEmit(M.aCore, 1.66 * p.star.emit);
  } else {
    setVisible(rig.arrowStarMeshes, false);
  }

  // ---- Crit streak (arrow-bound or ghost root) ----
  if (p.streak && (am === 'fly' || p.streak.root)) {
    const sk = p.streak;
    let sRoot;
    if (sk.root) {
      sRoot = sk.root;
    } else {
      const sc = p.arrow.scale;
      sRoot = [R_ARROW_XOFF + 0.08, -(p.arrow.tipX - R_ARROW_L * sc), p.arrow.z];
    }
    rig.streakPivot.location = sRoot;
    rig.streakPivot.rotation_euler = [0, 0, 0];
    const w = sk.w, len = sk.len;
    rig.streakOuter.scale = [w, len, w];
    rig.streakGold.scale = [w * 0.96, len * 0.94, w * 0.96];
    rig.streakCore.scale = [w * 0.94, len * 0.99, w * 0.94];
    for (const f of rig.streakFins) {
      f.ob.scale = [w * 0.95, len * f.baseLen, w * 0.95];
    }
    rig.helixPivot.scale = [sk.helixRad || 1, len * (sk.helix || 0.95), sk.helixRad || 1];
    setVisible(rig.streakMeshes, true);
    setEmit(M.sCrim, 0.92 * sk.emit);
    setEmit(M.sGold, 1.12 * sk.emit);
    setEmit(M.sCore, 1.32 * sk.emit);
  } else {
    setVisible(rig.streakMeshes, false);
  }

  // ---- Release flash ----
  if (p.flash) {
    const fl = p.flash;
    rig.flashPivot.location = fl.pos;
    rig.flashPivot.scale = [fl.s, fl.s, fl.s];
    rig.flashCrim.pivot.rotation_euler = [0, fl.roll || 0, 0];
    rig.flashGold.pivot.rotation_euler = [0, (fl.roll || 0) + 0.31, 0];
    rig.flashCore.pivot.rotation_euler = [0, (fl.roll || 0) * 0.6, 0];
    setVisible(rig.flashMeshes, true);
    setEmit(M.fCrim, 1.08 * fl.emit);
    setEmit(M.fGold, 1.32 * fl.emit);
    setEmit(M.fCore, 1.68 * fl.emit);
    for (const [ring, mat, rs, peak] of [[rig.flashRing1, M.fRingGold, fl.r1, 1.05], [rig.flashRing2, M.fRingCrim, fl.r2, 1.02]]) {
      if (rs && rs.r > 0.001) {
        ring.hide_render = false;
        ring.location = fl.pos;
        ring.scale = [rs.r, rs.r, rs.r];
        ring.rotation_euler = [fl.roll || 0, 0.10, 0];
        setEmit(mat, peak * (rs.e || 0));
      } else {
        ring.hide_render = true;
      }
    }
  } else {
    setVisible(rig.flashMeshes, false);
    rig.flashRing1.hide_render = true;
    rig.flashRing2.hide_render = true;
  }

  // ---- Far-right impact burst ----
  if (p.burst) {
    const bp = p.burst;
    const bsy = bp.sy === undefined ? 1.0 : bp.sy;
    const bsz = bp.sz === undefined ? 1.0 : bp.sz;
    rig.burstPivot.location = bp.pos;
    rig.burstPivot.scale = [bp.s, bp.s * bsy, bp.s * bsz];
    rig.burstCrim.pivot.rotation_euler = [0, bp.roll || 0, 0];
    rig.burstGold.pivot.rotation_euler = [0, (bp.roll || 0) + 0.26, 0];
    rig.burstCore.pivot.rotation_euler = [0, (bp.roll || 0) * 0.5, 0];
    rig.burstLong.pivot.rotation_euler = [0, bp.roll || 0, 0];
    rig.burstNeedle.pivot.rotation_euler = [0, (bp.roll || 0) + 0.55, 0];
    setVisible(rig.burstMeshes, true);
    setEmit(M.bCrim, 1.08 * bp.emit);
    setEmit(M.bGold, 1.32 * bp.emit);
    setEmit(M.bCore, 1.72 * bp.emit);
    for (const [ring, mat, rs, peak] of [[rig.burstRing1, M.bRingGold, bp.r1, 1.10], [rig.burstRing2, M.bRingCrim, bp.r2, 1.02]]) {
      if (rs && rs.r > 0.001) {
        ring.hide_render = false;
        ring.location = bp.pos;
        ring.scale = [rs.r, rs.r, rs.r];
        ring.rotation_euler = [bp.roll || 0, 0.12, 0];
        setEmit(mat, peak * (rs.e || 0));
      } else {
        ring.hide_render = true;
      }
    }
  } else {
    setVisible(rig.burstMeshes, false);
    rig.burstRing1.hide_render = true;
    rig.burstRing2.hide_render = true;
  }

  // ---- Embers / sparks ----
  const ee = p.emberEmit || 1.0;
  setEmit(M.emberGold, 1.42 * ee);
  setEmit(M.emberCrim, 1.22 * ee);
  setEmit(M.emberWhite, 1.55 * ee);
  for (let i = 0; i < rig.embers.length; i++) {
    const e = (p.embers || [])[i];
    if (e) {
      const ob = rig.embers[i];
      ob.hide_render = false;
      ob.location = [e[0], e[1], e[2]];
      const el = e[5] || 1;
      ob.scale = [e[3], e[3] * el, e[3]];
      ob.rotation_euler = [e[6] || 0, 0, e[7] || 0];
    } else {
      rig.embers[i].hide_render = true;
    }
  }

  // ---- FX point light ----
  if (p.fxLight) {
    rig.fxLight.location = p.fxLight.pos;
    rig.fxLight.data.energy = p.fxLight.energy;
    rig.fxLight.data.color = p.fxLight.color;
  } else {
    rig.fxLight.data.energy = 0;
  }
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------
async function renderCrit() {
  setupStage();
  const rig = buildCritRanger();
  CRIT_POSES = critPoses();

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
      path: `${QA_DIR}/sheet_anim_crit_bow_release.png`,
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
  };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------
await ba.session.reset({});
const result = await renderCrit();
return {
  outputs: [result],
  strip_expected: `${ROOT}/assets/animations/combat/${STYLE}.png`,
  layout: { cell: RES, frames: N_FRAMES, strip: [RES * N_FRAMES, RES] },
  camera: { ortho_scale: 1.7, location: [0, -6, 0.68], target: [0, 0, 0.68] },
  note: 'Run tools/baku/assemble_combat_anim_crit_bow_release.sh to +append strip and build dark preview.',
};
