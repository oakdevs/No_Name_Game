// Baku Psychoscript: 3D-rendered SPECIALIZED CRIT flipbook for the "claw" style
// (assets/animations/combat/crit_claw.png), played by CombatAnimationScreen on
// critical hits instead of the normal claw.png strip.
//
// Style: feral crit pounce of the lean green/amber beast-warrior (same rig,
// camera, anchor and scale as tools/baku/render_combat_anim_beasts.js "claw"):
//   f0     ready crouch (clean, near f7 for loopability) + faint claw glow
//   f1     DEEP charge coil: crouched low, claws pulled back, glowing gold/lime
//          claws, big crimson+gold aura ring/sigil behind the body, gathering
//          embers, ground charge streaks
//   f2     explosive LAUNCH: higher/faster leap, broken burst aura ring, wake
//          streaks, launch dust kick, first rake trails forming
//   f3     airborne APEX coil: 6 broad layered rake trails rising overhead,
//          head flare, fading aura arcs + wake streaks
//   f4     SIGNATURE RAKE: full 6 broad parallel claw trails (crimson halo +
//          gold/lime main + hot core), impact starburst + shock ring at the
//          claw hit point, shard/fur/ember scatter
//   f5     LANDING SHOCK: deep crouch, huge landing flare (starburst, pillar,
//          shock rings, ground streaks + 6 claw gouges), dust puffs, fur tufts,
//          shards, embers, dimmed fading trails
//   f6     recovery crouch: dissipating broken aura arcs, lingering embers,
//          low dust, residual ground glow
//   f7     clean ready (near f0) + 2-3 tiny embers
//
// LOCKED ASSET CONTRACT:
//   - ONE horizontal RGBA PNG strip, 8 frames left-to-right, each cell 320x320 px
//     => strip 2560x320 px, transparent background (EEVEE film_transparent, RGBA 8-bit).
//   - Character faces screen-RIGHT (+X world). Fixed orthographic side camera:
//     location [0,-6,0.68], target [0,0,0.68], ortho_scale 1.7, 320x320, 100%.
//     Ground z=0 maps to y=288 px, x=0 maps to x=160 px.
//   - Frame i (0..7) rendered at phase = i / 7. Keys are smoothstep-interpolated
//     across the 8 per-frame values; claw trails are sampled from that same pose
//     function so they always match the rendered motion.
//   - Root empty carries a uniform 1.10 scale about z=0 (feet stay on ground
//     line). Root X stays within [-0.055, +0.085] world (~16 px): a short forward
//     dash for the leap, returning to ~0 on the final recovery frame.
//   - All VFX are real 3D meshes (tubes, swept slabs, cones, icos) clamped inside
//     x in [-0.79, 0.78], z in [-0.055, 1.42] world so every cell keeps >= 6 px
//     transparent margin on all four sides.
//
// RUN (render 8 frames + QA contact sheet):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-crit-claw"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     mkdir -p /tmp/baku_canim_crit_claw
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/render_combat_anim_crit_claw.js
//   '
//
// ASSEMBLE (strip + dark-bg QA preview):
//   bash tools/baku/assemble_combat_anim_crit_claw.sh
//
// OUTPUTS:
//   /tmp/baku_canim_crit_claw/crit_claw_0..7.png   (individual 320x320 frames)
//   /tmp/baku_qa/sheet_anim_crit_claw.png          (4x2 contact sheet)
//   assets/animations/combat/crit_claw.png         (2560x320 strip, from assembler)
//   /tmp/baku_qa/preview_anim_crit_claw.png        (dark-bg preview, from assembler)
//
// Renderer: EEVEE, 32 TAA samples, transparent film, 320x320, AgX + Medium High
// Contrast, warm key + cool fill + cool rim + warm front bounce, no ground plane.

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const FRAME_DIR = '/tmp/baku_canim_crit_claw';
const QA_DIR = '/tmp/baku_qa';
const STYLE = 'crit_claw';

const CAM_LOC = [0, -6, 0.68];
const CAM_TARGET = [0, 0, 0.68];
const ORTHO_SCALE = 1.7;

// Safe VFX bounds in world units (>= ~8 px transparent margin inside a 320 cell).
const BX0 = -0.79, BX1 = 0.78, BZ0 = -0.055, BZ1 = 1.42;

// ---------------------------------------------------------------------------
// Small math helpers
// ---------------------------------------------------------------------------

let parts = [];
let curJoint = null;
let vfxObjs = [];
let rigClaw = null;
let V = null;

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const rad = (d) => (d * Math.PI) / 180;
const smoothstep = (t) => t * t * (3 - 2 * t);
const rnd = (seed) => {
  const t = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return t - Math.floor(t);
};

// 2D rotation in sagittal (y,z): y = forward-negative (right on screen), z = up.
function xf2(angle, y, z) {
  const c = Math.cos(angle), s = Math.sin(angle);
  return [y * c - z * s, y * s + z * c];
}

// Smooth (smoothstep) interpolation of 8 per-frame keys at phase 0..1.
function sInterp(arr, phase) {
  const f = clamp(phase, 0, 1) * 7;
  const i = Math.min(6, Math.floor(f));
  const s = f - i;
  const u = s * s * (3 - 2 * s);
  return arr[i] + (arr[i + 1] - arr[i]) * u;
}

// Planar 2-bone IK. Angles measured from straight-down, positive = swing toward +Y (back).
function ik2(L1, L2, Sy, Sz, Ty, Tz, bend) {
  let dy = Ty - Sy, dz = Tz - Sz;
  let d = Math.hypot(dy, dz);
  const dmin = Math.abs(L1 - L2) + 1e-4;
  const dmax = L1 + L2 - 1e-4;
  if (d < 1e-6) { dy = 0; dz = -1; d = 1; }
  const dc = clamp(d, dmin, dmax);
  const uy = dy / d, uz = dz / d;
  const ty = Sy + uy * dc, tz = Sz + uz * dc;
  const aDir = Math.atan2(ty - Sy, -(tz - Sz));
  const cosA = clamp((L1 * L1 + dc * dc - L2 * L2) / (2 * L1 * dc), -1, 1);
  const cosB = clamp((L2 * L2 + dc * dc - L1 * L1) / (2 * L2 * dc), -1, 1);
  const A = Math.acos(cosA), B = Math.acos(cosB);
  let a1, a2;
  if (bend === 'A') { a1 = aDir - A; a2 = aDir + B; }
  else { a1 = aDir + A; a2 = aDir - B; }
  return { a1, a2, handY: ty, handZ: tz };
}

// ---------------------------------------------------------------------------
// Scene / material helpers
// ---------------------------------------------------------------------------

async function resetScene() {
  await ba.session.reset({});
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
  parts = [];
  curJoint = null;
  vfxObjs = [];
  rigClaw = null;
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
  return m;
}

function makeEmit(name, hex, strength) {
  const m = D.materials.new(name);
  m.use_nodes = true;
  const bs = m.node_tree.nodes.get('Principled BSDF');
  const c = lin(hex);
  // near-black base so scene lights add almost no diffuse on top of the emission
  bs.inputs.get('Base Color').default_value = [c[0] * 0.03, c[1] * 0.03, c[2] * 0.03, 1];
  bs.inputs.get('Roughness').default_value = 0.45;
  bs.inputs.get('Metallic').default_value = 0.0;
  bs.inputs.get('Emission Color').default_value = [...c, 1];
  bs.inputs.get('Emission Strength').default_value = strength;
  m.diffuse_color = [...c, 1];
  return m;
}

function makeCritVfxMats() {
  // Tuned for AgX Medium High Contrast: saturated deep bases, controlled strengths
  // so hot cores read bright gold/lime/red without clipping to flat white.
  V = {
    goldHot: makeEmit('vGoldHot', '#ffb814', 1.08),
    gold: makeEmit('vGold', '#ffa010', 0.94),
    amber: makeEmit('vAmber', '#ff7a08', 0.84),
    amberDark: makeEmit('vAmberDark', '#c9520a', 0.62),
    crimsonHot: makeEmit('vCrimsonHot', '#ff4a14', 0.96),
    crimson: makeEmit('vCrimson', '#ff2a12', 0.84),
    crimsonDark: makeEmit('vCrimsonDark', '#b01a10', 0.62),
    limeHot: makeEmit('vLimeHot', '#aaff28', 1.10),
    lime: makeEmit('vLime', '#5cf222', 0.86),
    limeDark: makeEmit('vLimeDark', '#3d9a1e', 0.58),
    spark: makeEmit('vSpark', '#ffe27a', 1.22),
    clawGold: makeEmit('vClawGold', '#ffb422', 1.14),
    clawLime: makeEmit('vClawLime', '#a2ff30', 1.10),
    dust: makeMat('vDust', '#7a6248', 0.92, 0.0, '#3a2410', 0.12),
    debris: makeMat('vDebris', '#4a3a2c', 0.88, 0.0),
    furDeb: makeMat('vFurDeb', '#8a5a2b', 0.86, 0.0, '#3a2008', 0.10),
    furDark: makeMat('vFurDark', '#4a3d22', 0.90, 0.0),
    shard: makeMat('vShard', '#d9e6c4', 0.32, 0.0, '#ffe9a0', 0.55),
  };
}

// ---------------------------------------------------------------------------
// Geometry helpers (baked into joint-local space; object transform = identity)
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
  if (curJoint) ob.parent = curJoint;
  parts.push(ob);
  return ob;
}

function registerVfx(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  vfxObjs.push(ob);
  return ob;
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

function boxAt(mat, size, loc, rot, bevel, name) {
  return boxWithM(mat, size, TRS(loc, rot, null), bevel, name);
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
  if (len < 1e-5) return null;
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

function icoWithM(mat, radii, M, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  ob.data.transform(M.matmul(S));
  ob.data.update();
  return register(ob, mat, name, smooth);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  return icoWithM(mat, radii, TRS(loc, rot, null), subdiv, name, smooth);
}

// rings: [{z, rx, ry, cy?, cx?, twist?}] ascending; closed solid with caps.
function ringLoft(mat, rings, sides, smooth, name) {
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
  return register(ob, mat, name, smooth);
}

// Extrude 2D polygon given in sagittal (y,z) plane along X by thickX.
function extrudeYZ(mat, pts, thickX, M, bevel, name) {
  const n = pts.length;
  const hx = thickX / 2;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([-hx, pts[i][0], pts[i][1]]);
  for (let i = 0; i < n; i++) verts.push([hx, pts[i][0], pts[i][1]]);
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
  return register(ob, mat, name, false);
}

// Open tube along a polyline (a ring when the polyline is a closed loop).
function buildTubeMesh(pts, radii, sides, refVec) {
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
    const rad0 = Array.isArray(radii) ? radii[i] : radii;
    const base = verts.length;
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      const q = p.add(u.mul(Math.cos(a) * rad0)).add(v.mul(Math.sin(a) * rad0));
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
  const me = D.meshes.new('tube');
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new('tube', me);
  C.scene.collection.objects.link(ob);
  return ob;
}

function tubePolyline(mat, pts, radii, sides, refVec, name, smooth) {
  const ob = buildTubeMesh(pts, radii, sides, refVec);
  return register(ob, mat, name, smooth);
}

// ---------------------------------------------------------------------------
// Joint helpers
// ---------------------------------------------------------------------------

function addJoint(rig, name, parent, loc) {
  const e = D.objects.new(name, null);
  e.empty_display_size = 0.05;
  C.scene.collection.objects.link(e);
  if (parent) e.parent = parent;
  e.location = loc || [0, 0, 0];
  e.rotation_mode = 'XYZ';
  rig[name] = e;
  return e;
}

function purgeOrphanMeshes() {
  const meshes = Array.from(D.meshes);
  for (let i = 0; i < meshes.length; i++) {
    if (meshes[i].users === 0) {
      try { D.meshes.remove(meshes[i]); } catch (e) {}
    }
  }
}

function clearVfx() {
  for (let i = 0; i < vfxObjs.length; i++) {
    try { D.objects.remove(vfxObjs[i], { do_unlink: true }); } catch (e) {}
  }
  vfxObjs = [];
  purgeOrphanMeshes();
}

function applyRig(rig, ev) {
  rig.root.location = [ev.rootX, 0, 0];
  rig.hips.location = [0, ev.hipY, ev.hipZ];
  rig.hips.rotation_euler = [ev.pelvis, 0, 0];
  rig.spine.rotation_euler = [ev.torso, 0, 0];
  rig.head.rotation_euler = [ev.head, 0, 0];
  if (rig.jaw) rig.jaw.rotation_euler = [ev.jaw || 0, 0, 0];
  if (rig.tail1) {
    rig.tail1.rotation_euler = [ev.tail1 || 0, 0, 0];
    rig.tail2.rotation_euler = [ev.tail2 || 0, 0, 0];
    rig.tail3.rotation_euler = [ev.tail3 || 0, 0, 0];
  }
  const sides = ['R', 'L'];
  for (let i = 0; i < 2; i++) {
    const s = sides[i];
    const leg = ev['leg' + s];
    rig['leg' + s].rotation_euler = [leg.a1, 0, 0];
    rig['knee' + s].rotation_euler = [leg.k, 0, 0];
    rig['ankle' + s].rotation_euler = [leg.ank, 0, 0];
    const arm = ev['arm' + s];
    rig['arm' + s].rotation_euler = [arm.sh, 0, 0];
    rig['elbow' + s].rotation_euler = [arm.el, 0, 0];
    rig['wrist' + s].rotation_euler = [arm.wr, 0, 0];
  }
  C.view_layer.update();
}

// ---------------------------------------------------------------------------
// Stage (camera / lights / EEVEE render settings) — identical to normal strips
// ---------------------------------------------------------------------------

function setupStage() {
  const scene = C.scene;
  scene.render.engine = 'BLENDER_EEVEE';
  scene.eevee.taa_render_samples = 32;
  scene.render.resolution_x = 320;
  scene.render.resolution_y = 320;
  scene.render.resolution_percentage = 100;
  scene.render.film_transparent = true;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGBA';
  scene.render.image_settings.color_depth = '8';
  scene.render.image_settings.compression = 15;
  try {
    scene.view_settings.view_transform = 'AgX';
    scene.view_settings.look = 'AgX - Medium High Contrast';
  } catch (e) {}
  scene.view_settings.exposure = 0.0;

  const world = D.worlds.new('AnimWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.045, 0.055, 0.085, 1];
  bg.inputs.get('Strength').default_value = 0.55;

  const camData = D.cameras.new('AnimCam');
  camData.type = 'ORTHO';
  camData.ortho_scale = ORTHO_SCALE;
  camData.clip_start = 0.05;
  camData.clip_end = 50;
  const cam = D.objects.new('AnimCam', camData);
  scene.collection.objects.link(cam);
  scene.camera = cam;
  cam.location = CAM_LOC;
  cam.rotation_euler = new Vector(CAM_TARGET).sub(new Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler();

  const addArea = (name, loc, target, energy, color, size) => {
    const ld = D.lights.new(name, 'AREA');
    ld.energy = energy;
    ld.color = color;
    ld.shape = 'DISK';
    ld.size = size;
    const ob = D.objects.new(name, ld);
    scene.collection.objects.link(ob);
    ob.location = loc;
    ob.rotation_euler = new Vector(target).sub(new Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return ob;
  };
  // Character faces +X; camera sits on -Y.
  addArea('KeyWarm', [2.8, -3.4, 3.0], [0.05, 0, 0.62], 560, [1.0, 0.82, 0.64], 2.4);
  addArea('FillCool', [-2.6, -2.4, 1.6], [0, 0, 0.55], 160, [0.55, 0.72, 1.0], 3.0);
  addArea('RimCool', [-2.6, 2.4, 2.6], [0, 0, 0.72], 520, [0.5, 0.78, 1.0], 1.8);
  addArea('FrontWarm', [3.4, -1.8, 0.9], [0.1, 0, 0.5], 110, [1.0, 0.72, 0.5], 2.0);
  makeCritVfxMats();
}

// ===========================================================================
// CRIT CLAW — pose keys (feral critical pounce)
// ===========================================================================
// Frames: 0 ready | 1 deep coil (charge) | 2 launch | 3 apex coil | 4 rake strike
//         5 landing crouch (shock) | 6 recovery | 7 ready (loop back to 0)

const CK = {
  rootX:  [0.0, -0.055, 0.02, 0.07, 0.085, 0.08, 0.05, 0.005],
  hipY:   [0.02, 0.075, -0.06, -0.07, -0.075, -0.035, -0.01, 0.02],
  hipZ:   [0.39, 0.275, 0.55, 0.60, 0.45, 0.305, 0.35, 0.395],
  pelvis: [15, 27, 6, 8, 20, 23, 18, 15],
  torso:  [24, 37, 6, 14, 31, 33, 26, 24],
  head:   [-21, -37, -6, -14, -27, -27, -22, -20],
  jaw:    [8, 20, 28, 24, 30, 24, 12, 8],
  tail1:  [42, 60, 16, 34, 44, 30, 36, 42],
  tail2:  [26, 38, 24, 30, 38, 24, 28, 26],
  tail3:  [22, 28, 30, 26, 30, 20, 22, 21],
  footRy: [0.10, 0.13, 0.17, 0.11, 0.16, 0.17, 0.14, 0.10],
  footRz: [0.05, 0.05, 0.07, 0.36, 0.13, 0.05, 0.05, 0.05],
  footRp: [0, 0, 0.75, 1.05, 0.3, 0, 0, 0],
  footLy: [-0.13, -0.11, -0.05, -0.17, -0.15, -0.15, -0.14, -0.13],
  footLz: [0.05, 0.05, 0.14, 0.32, 0.24, 0.05, 0.05, 0.05],
  footLp: [0, 0.1, 0.5, 0.8, 0.45, 0, 0, 0],
  handRy: [-0.33, 0.09, -0.25, -0.14, -0.31, -0.35, -0.33, -0.33],
  handRz: [0.48, 0.44, 0.86, 0.87, 0.45, 0.28, 0.40, 0.48],
  handRa: [-32, 122, -96, -124, 22, 32, 16, -28],
  bendR:  ['B', 'A', 'A', 'A', 'B', 'B', 'B', 'B'],
  handLy: [-0.29, 0.12, -0.19, -0.10, -0.27, -0.29, -0.29, -0.29],
  handLz: [0.54, 0.49, 0.84, 0.85, 0.51, 0.35, 0.46, 0.54],
  handLa: [-22, 112, -86, -112, 18, 34, 20, -22],
  bendL:  ['B', 'A', 'A', 'A', 'B', 'B', 'B', 'B'],
};

const CLAW_SCALE = 1.10;
const C_ARM_L1 = 0.20;
const C_ARM_L2 = 0.21;
const C_LEG_L1 = 0.23;
const C_LEG_L2 = 0.19;
const C_SHOULDER = [0.02, 0.25];
const C_SPINE_OFF = [-0.01, 0.05];
const C_CLAW_TIP = [-0.15, -0.17]; // wrist-local main claw tip

function evalClawCrit(phase) {
  const f = clamp(phase, 0, 1);
  const k = (arr) => sInterp(arr, f);
  const kd = (arr) => rad(sInterp(arr, f));
  const rootX = k(CK.rootX);
  const hipY = k(CK.hipY), hipZ = k(CK.hipZ);
  const pelvis = kd(CK.pelvis), torso = kd(CK.torso), head = kd(CK.head), jaw = kd(CK.jaw);
  const spRot = pelvis + torso;

  const sp = xf2(pelvis, C_SPINE_OFF[0], C_SPINE_OFF[1]);
  const spineY = hipY + sp[0], spineZ = hipZ + sp[1];
  const shOff = xf2(spRot, C_SHOULDER[0], C_SHOULDER[1]);
  const Sy = spineY + shOff[0], Sz = spineZ + shOff[1];

  const bi = Math.round(f * 7);
  const hRy = k(CK.handRy), hRz = k(CK.handRz);
  const rIK = ik2(C_ARM_L1, C_ARM_L2, Sy, Sz, hRy, hRz, CK.bendR[bi]);
  const aHR = kd(CK.handRa);
  const hLy = k(CK.handLy), hLz = k(CK.handLz);
  const lIK = ik2(C_ARM_L1, C_ARM_L2, Sy, Sz, hLy, hLz, CK.bendL[bi]);
  const aHL = kd(CK.handLa);

  const legRk = ik2(C_LEG_L1, C_LEG_L2, hipY, hipZ, k(CK.footRy), k(CK.footRz), 'A');
  const legLk = ik2(C_LEG_L1, C_LEG_L2, hipY, hipZ, k(CK.footLy), k(CK.footLz), 'A');

  return {
    rootX, hipY, hipZ, pelvis, torso, head, jaw,
    tail1: kd(CK.tail1), tail2: kd(CK.tail2), tail3: kd(CK.tail3),
    armR: { sh: rIK.a1 - spRot, el: rIK.a2 - rIK.a1, wr: aHR - rIK.a2 },
    armL: { sh: lIK.a1 - spRot, el: lIK.a2 - lIK.a1, wr: aHL - lIK.a2 },
    legR: { a1: legRk.a1 - pelvis, k: legRk.a2 - legRk.a1, ank: -legRk.a2 + k(CK.footRp) },
    legL: { a1: legLk.a1 - pelvis, k: legLk.a2 - legLk.a1, ank: -legLk.a2 + k(CK.footLp) },
    Sy, Sz, spineY, spineZ, handRy: rIK.handY, handRz: rIK.handZ, aHR,
    handLy: lIK.handY, handLz: lIK.handZ, aHL,
  };
}

function clawTipWorldCrit(e, side, yl, zl) {
  const hy = side === 'R' ? e.handRy : e.handLy;
  const hz = side === 'R' ? e.handRz : e.handLz;
  const a = side === 'R' ? e.aHR : e.aHL;
  const d = xf2(a, yl, zl);
  return [e.rootX - CLAW_SCALE * (hy + d[0]), CLAW_SCALE * (hz + d[1])];
}

// ---------------------------------------------------------------------------
// Rig (same beast-warrior as the normal "claw" strip)
// ---------------------------------------------------------------------------

function buildClawRig() {
  const rig = {};
  const M = {};
  M.skin = makeMat('cSkin', '#6d9a44', 0.62, 0.0);
  M.skinDark = makeMat('cSkinDark', '#456d32', 0.68, 0.0);
  M.belly = makeMat('cBelly', '#c9964c', 0.65, 0.0);
  M.fur = makeMat('cFur', '#4a3d22', 0.9, 0.0);
  M.furHi = makeMat('cFurHi', '#8a5a2b', 0.85, 0.0);
  M.leather = makeMat('cLeather', '#4e3420', 0.8, 0.0);
  M.cloth = makeMat('cCloth', '#5a3a24', 0.84, 0.0);
  M.iron = makeMat('cIron', '#6a6f75', 0.4, 0.75);
  M.bone = makeMat('cBone', '#e8d9ae', 0.4, 0.0);
  M.claw = makeMat('cClaw', '#efe2b8', 0.34, 0.0, '#ffd27a', 0.35);
  M.nose = makeMat('cNose', '#22201c', 0.4, 0.0);
  M.eye = makeEmit('cEye', '#c8ff3a', 1.6);
  M.ember = makeEmit('cEmber', '#ffb43c', 1.25);

  addJoint(rig, 'root', null, [0, 0, 0]);
  rig.root.rotation_euler = [0, 0, Math.PI / 2];
  rig.root.scale = [CLAW_SCALE, CLAW_SCALE, CLAW_SCALE];

  addJoint(rig, 'hips', rig.root, [0, 0, 0.42]);
  curJoint = rig.hips;

  // pelvis / belt / ragged kilt
  boxAt(M.skinDark, [0.255, 0.19, 0.135], [0, 0, 0.0], null, 0.03, 'c_pelvis');
  ringLoft(M.leather, [
    { z: 0.028, rx: 0.152, ry: 0.118 },
    { z: 0.078, rx: 0.158, ry: 0.122 },
  ], 10, false, 'c_belt');
  boxAt(M.iron, [0.07, 0.03, 0.058], [0, -0.126, 0.052], null, 0.01, 'c_buckle');
  icoAt(M.ember, [0.02, 0.016, 0.02], [0, -0.146, 0.052], null, 1, 'c_buckle_gem');
  boxAt(M.cloth, [0.105, 0.032, 0.185], [0, -0.108, -0.075], [0.12, 0, 0.05], 0.012, 'c_loin_front');
  boxAt(M.furHi, [0.115, 0.036, 0.10], [0, -0.118, -0.19], [0.10, 0, 0], 0.01, 'c_loin_tuft');
  const hipTufts = [
    [-0.125, -0.02, 0.0, -0.165, 0.0, -0.17, 0.055], [-0.125, 0.07, 0.0, -0.16, 0.10, -0.16, 0.06],
    [0.125, -0.02, 0.0, 0.165, 0.0, -0.17, 0.055], [0.125, 0.07, 0.0, 0.16, 0.10, -0.16, 0.06],
    [-0.06, 0.11, 0.0, -0.075, 0.15, -0.17, 0.06], [0.06, 0.11, 0.0, 0.075, 0.15, -0.17, 0.06],
  ];
  for (let i = 0; i < hipTufts.length; i++) {
    const t = hipTufts[i];
    limb(i % 2 ? M.furHi : M.fur, [t[0], t[1], t[2]], [t[3], t[4], t[5]], t[6], 0.012, 5, 'c_hip_tuft');
  }

  // tail chain
  addJoint(rig, 'tail1', rig.hips, [0, 0.12, 0.012]);
  curJoint = rig.tail1;
  limb(M.fur, [0, -0.02, 0], [0, 0.15, 0], 0.065, 0.05, 7, 'c_tail1');
  limb(M.furHi, [0, 0.03, 0.03], [0, 0.10, 0.09], 0.045, 0.01, 5, 'c_tail1_tuft');
  addJoint(rig, 'tail2', rig.tail1, [0, 0.15, 0]);
  curJoint = rig.tail2;
  limb(M.fur, [0, -0.015, 0], [0, 0.14, 0], 0.052, 0.04, 7, 'c_tail2');
  limb(M.furHi, [0, 0.04, 0.02], [0, 0.09, 0.085], 0.04, 0.01, 5, 'c_tail2_tuft');
  addJoint(rig, 'tail3', rig.tail2, [0, 0.14, 0]);
  curJoint = rig.tail3;
  limb(M.fur, [0, -0.015, 0], [0, 0.1, 0], 0.044, 0.034, 7, 'c_tail3');
  limb(M.furHi, [0, 0.06, 0.0], [0, 0.24, 0.015], 0.058, 0.007, 6, 'c_tail_tip');
  limb(M.furHi, [0, 0.10, 0.02], [0, 0.20, 0.10], 0.038, 0.006, 5, 'c_tail_tip_b');
  limb(M.fur, [0, 0.10, -0.02], [0, 0.19, -0.075], 0.035, 0.006, 5, 'c_tail_tip_c');

  // spine / torso
  addJoint(rig, 'spine', rig.hips, [-0.0, -0.01, 0.05]);
  curJoint = rig.spine;
  ringLoft(M.skin, [
    { z: 0.0, rx: 0.145, ry: 0.11, cy: 0.0 },
    { z: 0.07, rx: 0.178, ry: 0.128, cy: -0.01 },
    { z: 0.15, rx: 0.208, ry: 0.142, cy: -0.02 },
    { z: 0.225, rx: 0.2, ry: 0.14, cy: -0.014 },
    { z: 0.285, rx: 0.135, ry: 0.112, cy: 0.0 },
  ], 10, false, 'c_torso');
  icoAt(M.belly, [0.088, 0.03, 0.128], [0, -0.148, 0.105], [0.1, 0, 0], 1, 'c_belly');
  // harness straps + chest ring + glowing bead
  beam(M.leather, [0.155, -0.085, 0.245], [-0.12, -0.15, 0.05], 0.048, 0.03, 0.006, 'c_strap_a');
  beam(M.leather, [-0.155, -0.085, 0.245], [0.12, -0.148, 0.05], 0.048, 0.03, 0.006, 'c_strap_b');
  beam(M.leather, [0.15, 0.115, 0.23], [-0.12, 0.128, 0.04], 0.05, 0.03, 0.006, 'c_strap_ba');
  icoAt(M.iron, [0.038, 0.02, 0.038], [0, -0.168, 0.148], null, 1, 'c_chest_ring');
  icoAt(M.ember, [0.022, 0.018, 0.022], [0, -0.184, 0.148], null, 1, 'c_chest_gem');

  // shaggy fur mantle / hunched shoulders
  ringLoft(M.fur, [
    { z: 0.175, rx: 0.238, ry: 0.165, cy: 0.015 },
    { z: 0.232, rx: 0.268, ry: 0.186, cy: 0.026 },
    { z: 0.29, rx: 0.205, ry: 0.148, cy: 0.036 },
    { z: 0.325, rx: 0.108, ry: 0.088, cy: 0.032 },
  ], 12, false, 'c_mantle');
  const furTufts = [
    [-0.22, 0.0, 0.25, -0.31, 0.05, 0.2, 0.062], [0.22, 0.0, 0.25, 0.31, 0.05, 0.2, 0.062],
    [-0.2, 0.09, 0.24, -0.27, 0.2, 0.17, 0.062], [0.2, 0.09, 0.24, 0.27, 0.2, 0.17, 0.062],
    [0.0, 0.13, 0.25, 0.0, 0.28, 0.2, 0.07], [-0.08, 0.12, 0.25, -0.12, 0.27, 0.18, 0.064],
    [0.08, 0.12, 0.25, 0.12, 0.27, 0.18, 0.064],
    [-0.04, 0.1, 0.29, -0.05, 0.17, 0.42, 0.05], [0.02, 0.11, 0.3, 0.03, 0.2, 0.45, 0.052],
    [0.075, 0.1, 0.28, 0.105, 0.175, 0.4, 0.046], [-0.075, 0.1, 0.28, -0.105, 0.175, 0.39, 0.046],
    [0.0, -0.13, 0.2, 0.0, -0.185, 0.105, 0.052],
  ];
  for (let i = 0; i < furTufts.length; i++) {
    const t = furTufts[i];
    limb(i % 2 ? M.furHi : M.fur, [t[0], t[1], t[2]], [t[3], t[4], t[5]], t[6], 0.011, 5, 'c_fur_tuft');
  }
  // near pauldron (leather + iron plate + bone trophy spikes), far smaller
  icoAt(M.leather, [0.12, 0.13, 0.088], [-0.255, 0.0, 0.245], null, 2, 'c_pauldronR');
  boxAt(M.iron, [0.15, 0.17, 0.03], [-0.278, 0.0, 0.198], [0, 0.42, 0], 0.008, 'c_pauldron_plateR');
  limb(M.bone, [-0.295, 0.04, 0.29], [-0.375, 0.07, 0.405], 0.035, 0.004, 6, 'c_pauldron_spike_a');
  limb(M.bone, [-0.295, -0.045, 0.285], [-0.36, -0.08, 0.375], 0.03, 0.004, 6, 'c_pauldron_spike_b');
  icoAt(M.leather, [0.098, 0.112, 0.072], [0.245, 0.0, 0.238], null, 2, 'c_pauldronL');

  // head (wolf)
  addJoint(rig, 'head', rig.spine, [0, -0.07, 0.30]);
  curJoint = rig.head;
  limb(M.furHi, [0, 0.02, -0.07], [0, 0.0, 0.01], 0.095, 0.082, 8, 'c_neck_ruff');
  icoAt(M.skin, [0.097, 0.106, 0.094], [0, -0.005, 0.035], null, 2, 'c_skull', true);
  // cheek fur
  for (const sx of [-1, 1]) {
    limb(M.furHi, [sx * 0.068, 0.045, 0.02], [sx * 0.118, 0.125, -0.015], 0.036, 0.009, 5, 'c_cheek_fur');
    limb(M.fur, [sx * 0.07, 0.06, 0.06], [sx * 0.11, 0.135, 0.045], 0.032, 0.008, 5, 'c_cheek_fur2');
  }
  limb(M.furHi, [0, 0.07, 0.065], [0, 0.17, 0.105], 0.048, 0.009, 5, 'c_head_fur');
  // muzzle
  limb(M.skin, [0, -0.055, 0.03], [0, -0.20, 0.012], 0.064, 0.044, 8, 'c_snout', { smooth: true });
  icoAt(M.nose, [0.034, 0.03, 0.028], [0, -0.208, 0.018], null, 1, 'c_nose');
  // brows + glowing eyes
  for (const sx of [-1, 1]) {
    icoAt(M.eye, [0.024, 0.052, 0.025], [sx * 0.094, -0.062, 0.078], [0.45, 0, 0], 1, 'c_eye');
    boxAt(M.fur, [0.034, 0.062, 0.02], [sx * 0.09, -0.05, 0.116], [0.36, 0, 0], 0.006, 'c_brow');
    // upper fangs
    limb(M.claw, [sx * 0.03, -0.168, 0.0], [sx * 0.032, -0.176, -0.052], 0.013, 0.002, 5, 'c_fang_up');
  }
  // ears
  for (const sx of [-1, 1]) {
    limb(M.skin, [sx * 0.068, 0.02, 0.095], [sx * 0.09, 0.045, 0.225], 0.046, 0.004, 5, 'c_ear');
    limb(M.skinDark, [sx * 0.066, -0.006, 0.112], [sx * 0.084, 0.02, 0.195], 0.022, 0.003, 4, 'c_ear_inner');
    limb(M.furHi, [sx * 0.075, 0.06, 0.12], [sx * 0.10, 0.12, 0.17], 0.028, 0.006, 5, 'c_ear_tuft');
  }
  // jaw
  addJoint(rig, 'jaw', rig.head, [0, -0.035, -0.03]);
  curJoint = rig.jaw;
  limb(M.skinDark, [0, 0.0, 0.0], [0, -0.15, -0.012], 0.038, 0.026, 7, 'c_jaw');
  for (const sx of [-1, 1]) {
    limb(M.claw, [sx * 0.028, -0.125, -0.006], [sx * 0.03, -0.13, 0.045], 0.013, 0.002, 5, 'c_fang_lo');
  }
  limb(M.furHi, [0, -0.06, -0.02], [0, -0.085, -0.075], 0.032, 0.006, 5, 'c_chin_fur');

  // ---- arms ----
  const buildArm = (side) => {
    const sx = side === 'R' ? -1 : 1;
    addJoint(rig, 'arm' + side, rig.spine, [sx * 0.24, C_SHOULDER[0], C_SHOULDER[1]]);
    curJoint = rig['arm' + side];
    limb(M.skin, [0, 0, 0.012], [0, 0, -0.20], 0.072, 0.056, 8, 'c_uarm' + side);
    limb(M.furHi, [0, 0.025, 0.02], [0, 0.105, -0.05], 0.056, 0.012, 5, 'c_uarm_tuft' + side);
    limb(M.leather, [0, 0, -0.14], [0, 0, -0.182], 0.064, 0.06, 8, 'c_uarm_band' + side);
    limb(M.bone, [-sx * 0.05, 0.03, -0.12], [-sx * 0.085, 0.06, -0.185], 0.022, 0.003, 5, 'c_uarm_spur' + side);

    addJoint(rig, 'elbow' + side, rig['arm' + side], [0, 0, -0.20]);
    curJoint = rig['elbow' + side];
    icoAt(M.skinDark, [0.058, 0.058, 0.058], [0, 0, 0], null, 1, 'c_elbow' + side);
    limb(M.skin, [0, 0, 0.0], [0, 0, -0.21], 0.058, 0.046, 8, 'c_farm' + side);
    limb(M.leather, [0, 0, -0.085], [0, 0, -0.20], 0.065, 0.07, 8, 'c_bracer' + side);
    limb(M.iron, [0, 0, -0.095], [0, 0, -0.118], 0.069, 0.069, 8, 'c_bracer_band_a' + side);
    limb(M.iron, [0, 0, -0.168], [0, 0, -0.19], 0.072, 0.072, 8, 'c_bracer_band_b' + side);
    limb(M.furHi, [0, 0.035, -0.075], [0, 0.115, -0.135], 0.045, 0.01, 5, 'c_elbow_tuft' + side);
    icoAt(M.ember, [0.018, 0.022, 0.022], [-sx * 0.07, -0.015, -0.142], null, 1, 'c_bracer_gem' + side);

    addJoint(rig, 'wrist' + side, rig['elbow' + side], [0, 0, -0.21]);
    curJoint = rig['wrist' + side];
    icoAt(M.skinDark, [0.062, 0.072, 0.056], [0, -0.005, -0.015], null, 1, 'c_palm' + side);
    boxAt(M.leather, [0.13, 0.062, 0.036], [0, -0.01, -0.038], null, 0.01, 'c_knuckle_guard' + side);
    // 3 big curved claws + thumb claw
    const clawXs = [-0.043, 0.0, 0.043];
    for (let ci = 0; ci < clawXs.length; ci++) {
      const cx = clawXs[ci];
      const k = ci === 1 ? 1.06 : 0.96;
      tubePolyline(M.claw, [
        [cx, -0.03, -0.045],
        [cx, -0.062, -0.095 * k],
        [cx, -0.108, -0.145 * k],
        [cx, -0.158, -0.172 * k],
      ], [0.023, 0.02, 0.014, 0.0035], 5, [1, 0, 0], 'c_claw' + side);
    }
    tubePolyline(M.claw, [
      [-sx * 0.058, 0.035, -0.02],
      [-sx * 0.072, 0.03, -0.07],
      [-sx * 0.07, 0.0, -0.12],
    ], [0.019, 0.014, 0.003], 5, [1, 0, 0], 'c_thumb_claw' + side);
  };
  buildArm('R');
  buildArm('L');

  // ---- legs ----
  const buildLeg = (side) => {
    const sx = side === 'R' ? -1 : 1;
    addJoint(rig, 'leg' + side, rig.hips, [sx * 0.105, 0.0, 0.0]);
    curJoint = rig['leg' + side];
    limb(M.skin, [0, 0, 0.012], [0, 0, -0.23], 0.096, 0.072, 8, 'c_thigh' + side);
    limb(M.furHi, [0, 0.035, 0.0], [0, 0.12, -0.12], 0.052, 0.012, 5, 'c_thigh_tuft' + side);
    limb(M.fur, [sx * 0.075, 0.03, -0.06], [sx * 0.135, 0.07, -0.2], 0.052, 0.012, 5, 'c_thigh_tuft2' + side);

    addJoint(rig, 'knee' + side, rig['leg' + side], [0, 0, -0.23]);
    curJoint = rig['knee' + side];
    icoAt(M.skinDark, [0.066, 0.066, 0.062], [0, -0.01, 0], null, 1, 'c_knee' + side);
    limb(M.furHi, [0, 0.04, 0.0], [0, 0.115, -0.04], 0.036, 0.008, 5, 'c_knee_tuft' + side);
    limb(M.skin, [0, 0, 0.0], [0, 0, -0.19], 0.064, 0.048, 8, 'c_shin' + side);
    limb(M.leather, [0, 0, -0.07], [0, 0, -0.15], 0.059, 0.053, 8, 'c_shin_wrap' + side);
    limb(M.furHi, [0, 0.04, -0.145], [0, 0.11, -0.17], 0.035, 0.008, 5, 'c_fetlock' + side);

    addJoint(rig, 'ankle' + side, rig['knee' + side], [0, 0, -0.19]);
    curJoint = rig['ankle' + side];
    boxAt(M.skinDark, [0.115, 0.185, 0.075], [0, -0.035, -0.0125], null, 0.024, 'c_paw' + side);
    limb(M.furHi, [0, 0, 0.01], [0, 0, 0.06], 0.062, 0.076, 8, 'c_ankle_fur' + side);
    const toeXs = [-0.038, 0.0, 0.038];
    for (let ti = 0; ti < toeXs.length; ti++) {
      const tx = toeXs[ti];
      tubePolyline(M.claw, [
        [tx, -0.10, 0.005],
        [tx, -0.165, -0.002],
        [tx, -0.205, -0.03],
      ], [0.022, 0.017, 0.0035], 5, [1, 0, 0], 'c_toe_claw' + side);
    }
  };
  buildLeg('R');
  buildLeg('L');

  curJoint = null;
  return rig;
}

// ---- low-level VFX primitives (all real 3D meshes, clamped to cell-safe bounds)

function vfxIco(mat, radii, loc, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, null, radii);
  ob.data.transform(M);
  ob.data.update();
  return registerVfx(ob, mat, name);
}

function vfxLimb(mat, p1, p2, r1, r2, sides, name) {
  const a = new Vector(p1), b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  if (len < 1e-5) return null;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides || 5,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const M = frameMatrix([mid.x, mid.y, mid.z], [d.x, d.y, d.z], [1, 0, 0]);
  ob.data.transform(M);
  ob.data.update();
  return registerVfx(ob, mat, name);
}

function vfxTube(mat, pts, radii, sides, refVec, name, smooth) {
  const ob = buildTubeMesh(pts, radii, sides, refVec);
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  vfxObjs.push(ob);
  return ob;
}

// Closed slab between two curves A[i], B[i] in the world XZ plane at depth yc.
function trailSlab(mat, A, B, halfY, yc, name) {
  const n = A.length;
  if (n < 2) return null;
  const verts = [];
  for (let i = 0; i < n; i++) {
    verts.push([A[i][0], yc - halfY, A[i][1]]);
    verts.push([B[i][0], yc - halfY, B[i][1]]);
    verts.push([B[i][0], yc + halfY, B[i][1]]);
    verts.push([A[i][0], yc + halfY, A[i][1]]);
  }
  const faces = [];
  for (let i = 0; i < n - 1; i++) {
    const a = i * 4, b = (i + 1) * 4;
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([a + s, a + s2, b + s2, b + s]);
    }
  }
  faces.push([0, 1, 2, 3]);
  const e = (n - 1) * 4;
  faces.push([e, e + 3, e + 2, e + 1]);
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return registerVfx(ob, mat, name);
}

// Camera-facing ring / ring arc in the XZ plane at depth y, tapered ends.
function vfxRingArc(mat, cx, cz, rx, rz, a0, a1, tube, y, segs, name, ySquash) {
  const pts = [], radii = [];
  const n = Math.max(2, segs);
  const a0r = rad(a0), a1r = rad(a1);
  const full = Math.abs(a1 - a0) >= 359.5;
  for (let i = 0; i <= n; i++) {
    const u = i / n;
    const a = a0r + (a1r - a0r) * u;
    const taper = full ? 1 : (0.22 + 0.78 * Math.pow(Math.sin(Math.PI * u), 0.42));
    pts.push([clamp(cx + Math.cos(a) * rx, BX0, BX1), y, clamp(cz + Math.sin(a) * rz, BZ0, BZ1)]);
    radii.push(tube * taper);
  }
  return vfxTube(mat, pts, radii, 6, [0, 1, 0], name, true);
}

function vfxEmber(mat, x, z, y, r, name) {
  return vfxIco(mat, [r, r, r * 1.3], [clamp(x, BX0, BX1), y, clamp(z, BZ0, BZ1)], 1, name || 'crit_ember');
}

// Scatter of small icos (embers / shards / pebbles).
function vfxScatter(seedBase, n, x0, x1, z0, z1, yMin, yMax, rMin, rMax, mats, name, elongate) {
  for (let i = 0; i < n; i++) {
    const r1 = rnd(seedBase + i * 1.31), r2 = rnd(seedBase + 30 + i * 2.17);
    const r3 = rnd(seedBase + 60 + i * 0.77), r4 = rnd(seedBase + 90 + i * 1.91);
    const px = clamp(x0 + r1 * (x1 - x0), BX0 + 0.02, BX1 - 0.02);
    const pz = clamp(z0 + r2 * (z1 - z0), BZ0 + 0.02, BZ1 - 0.06);
    const pyy = yMin + r3 * (yMax - yMin);
    const s = rMin + r4 * (rMax - rMin);
    const m = mats[i % mats.length];
    vfxIco(m, elongate ? [s, s, s * 1.35] : [s * 1.15, s * 0.95, s * 0.9], [px, pyy, pz], 1, name);
  }
}

// Flying fur tufts (little cones tumbling in the XZ plane).
function vfxTufts(seedBase, n, x0, x1, z0, z1, lenMin, lenMax, mats, name) {
  for (let i = 0; i < n; i++) {
    const r1 = rnd(seedBase + i * 1.7), r2 = rnd(seedBase + 20 + i * 2.3);
    const r3 = rnd(seedBase + 40 + i * 0.9), r4 = rnd(seedBase + 60 + i * 1.3);
    const px = clamp(x0 + r1 * (x1 - x0), BX0 + 0.08, BX1 - 0.08);
    const pz = clamp(z0 + r2 * (z1 - z0), 0.05, BZ1 - 0.12);
    const ang = rad(20 + r3 * 320);
    const len = lenMin + r4 * (lenMax - lenMin);
    const dx = Math.cos(ang) * len * 0.5, dz = Math.sin(ang) * len * 0.5;
    const pyy = -0.31 + r1 * 0.14;
    vfxLimb(mats[i % mats.length], [px - dx, pyy, pz - dz], [px + dx, pyy, pz + dz],
      0.020 + r2 * 0.012, 0.004, 5, name);
  }
}

// Stylised dust puffs hugging the ground line.
function vfxPuffs(list, seedBase, y, puffScale) {
  for (let i = 0; i < list.length; i++) {
    const pf = list[i];
    const r = pf[2] * puffScale * (0.9 + 0.2 * rnd(seedBase + i));
    const rx = clamp(pf[0] + (rnd(seedBase + 50 + i) - 0.5) * 0.04, BX0 + 0.08, BX1 - 0.08);
    vfxIco(V.dust, [r * 1.35, r * 0.72, r], [rx, y + (i % 2 ? 0.03 : 0), 0.022 + r * 0.62], 1, 'crit_puff');
  }
}

// Radial burst of 3D spikes in the XZ plane.
function vfxBurst(cx, cz, yc, scale, spikes, mats, seedBase) {
  for (let i = 0; i < spikes.length; i++) {
    const sp = spikes[i];
    const a = rad(sp[0]);
    const len = sp[1] * scale * (0.93 + 0.14 * rnd(seedBase + i * 1.7));
    const yy = yc + (i % 2 ? 0.028 : -0.026);
    const bx = cx + Math.cos(a) * 0.026 * scale, bz = cz + Math.sin(a) * 0.026 * scale;
    const tx = clamp(cx + Math.cos(a) * len, BX0 + 0.01, BX1 - 0.01);
    const tz = clamp(cz + Math.sin(a) * len, BZ0 + 0.01, BZ1 - 0.02);
    vfxLimb(mats[sp[3] % mats.length], [clamp(bx, BX0, BX1), yy, clamp(bz, BZ0, BZ1)], [tx, yy, tz],
      sp[2] * scale, 0.0022, 4, 'crit_spike');
  }
}

// ---------------------------------------------------------------------------
// Crit claw-face glow overlays (parented to the wrist joints, wrist-local coords)
// ---------------------------------------------------------------------------

function addClawGlow(side, mat, factor, withOrb) {
  const sx = side === 'R' ? -1 : 1;
  const j = rigClaw['wrist' + side];
  const cxArr = [-0.043, 0.0, 0.043];
  for (let ci = 0; ci < 3; ci++) {
    const cx = cxArr[ci];
    const k = ci === 1 ? 1.06 : 0.96;
    const ob = vfxTube(mat, [
      [cx, -0.026, -0.038],
      [cx, -0.062, -0.094 * k],
      [cx, -0.112, -0.148 * k],
      [cx, -0.170, -0.181 * k],
      [cx, -0.198, -0.192 * k],
    ], [0.029 * factor, 0.026 * factor, 0.018 * factor, 0.009 * factor, 0.002], 5, [1, 0, 0], 'glow_claw');
    ob.parent = j;
  }
  const tb = vfxTube(mat, [
    [-sx * 0.058, 0.035, -0.02],
    [-sx * 0.076, 0.03, -0.076],
    [-sx * 0.075, -0.002, -0.134],
  ], [0.023 * factor, 0.018 * factor, 0.003], 5, [1, 0, 0], 'glow_thumb');
  tb.parent = j;
  if (withOrb) {
    const orb = vfxIco(mat, [0.040 * factor, 0.036 * factor, 0.030 * factor], [0, -0.078, -0.052], 1, 'glow_orb');
    orb.parent = j;
  }
}

// ---------------------------------------------------------------------------
// Crit claw trails: 6 broad parallel rakes with crimson halo / gold-lime main /
// hot core layers, sampled from the evaluated pose.
// ---------------------------------------------------------------------------

function buildCritTrails(phase, pStart, fade) {
  const offs = [-0.148, -0.089, -0.030, 0.030, 0.089, 0.148];
  const shifts = [0.044, 0.022, 0.0, 0.0, 0.022, 0.044];
  const yc = -0.070;
  const heads = [null, null, null, null, null, null];
  const wMul = fade ? 0.80 : 1.0;
  for (let t = 0; t < 6; t++) {
    const ps = pStart + shifts[t];
    const pe = phase;
    if (pe - ps < 0.03) continue;
    const N = 30;
    const pts = [];
    for (let i = 0; i < N; i++) {
      const u = i / (N - 1);
      const q = ps + (pe - ps) * u;
      const e = evalClawCrit(q);
      const tip = clawTipWorldCrit(e, 'R', C_CLAW_TIP[0], C_CLAW_TIP[1]);
      pts.push({ x: tip[0], z: tip[1], u });
    }
    // rounded/tapered head cap just past the newest sample
    const last = pts[N - 1], prev = pts[N - 2];
    let ltx = last.x - prev.x, ltz = last.z - prev.z;
    const ltl = Math.hypot(ltx, ltz) || 1;
    ltx /= ltl; ltz /= ltl;
    pts.push({ x: last.x + ltx * 0.018, z: last.z + ltz * 0.018, u: 1.0, cap: 0.62 });
    pts.push({ x: last.x + ltx * 0.036, z: last.z + ltz * 0.036, u: 1.0, cap: 0.12 });

    const M = pts.length;
    const A = [], B = [], Ah = [], Bh = [], Ac = [], Bc = [];
    const iCore = Math.max(2, Math.round(0.15 * (N - 1)));
    const iHalo = 1;
    let headC = null;
    for (let i = 0; i < M; i++) {
      const p = pts[i];
      const pm = pts[Math.max(0, i - 1)], pn = pts[Math.min(M - 1, i + 1)];
      let tx = pn.x - pm.x, tz = pn.z - pm.z;
      const tl = Math.hypot(tx, tz) || 1;
      tx /= tl; tz /= tl;
      const nx = -tz, nz = tx;
      let hw = 0.043 * wMul * Math.pow(p.u, 0.72);
      if (p.cap) hw *= p.cap;
      if (hw < 0.0020) hw = 0.0020;
      const cxp = p.x + nx * offs[t];
      const czp = p.z + nz * offs[t] + 0.010 * (1 - p.u);
      const capF = p.cap ? Math.max(0.2, p.cap) : 1;
      const hwh = hw + 0.019 * wMul * (0.35 + 0.65 * Math.pow(p.u, 0.6)) * capF;
      A.push([clamp(cxp + nx * hw, BX0, BX1), clamp(czp + nz * hw, BZ0, BZ1)]);
      B.push([clamp(cxp - nx * hw, BX0, BX1), clamp(czp - nz * hw, BZ0, BZ1)]);
      if (i >= iHalo) {
        Ah.push([clamp(cxp + nx * hwh, BX0, BX1), clamp(czp + nz * hwh, BZ0, BZ1)]);
        Bh.push([clamp(cxp - nx * hwh, BX0, BX1), clamp(czp - nz * hwh, BZ0, BZ1)]);
      }
      if (i >= iCore) {
        const chw = hw * 0.34;
        Ac.push([clamp(cxp + nx * chw, BX0, BX1), clamp(czp + nz * chw, BZ0, BZ1)]);
        Bc.push([clamp(cxp - nx * chw, BX0, BX1), clamp(czp - nz * chw, BZ0, BZ1)]);
      }
      if (i === M - 3) headC = [clamp(cxp, BX0, BX1), clamp(czp, BZ0, BZ1)];
    }
    const even = t % 2 === 0;
    const mainMat = fade ? (even ? V.amber : V.limeDark) : (even ? V.gold : V.lime);
    const haloMat = fade ? V.crimsonDark : (even ? V.crimson : V.crimsonHot);
    const coreMat = fade ? (even ? V.gold : V.lime) : (even ? V.goldHot : V.limeHot);
    trailSlab(haloMat, Ah, Bh, 0.010, yc + 0.010, 'crit_trail_halo_' + t);
    trailSlab(mainMat, A, B, 0.012, yc, 'crit_trail_main_' + t);
    trailSlab(coreMat, Ac, Bc, 0.014, yc - 0.009, 'crit_trail_core_' + t);
    heads[t] = headC;
    // embers shed along the newest part of each trail
    for (let k = 0; k < 2; k++) {
      const idx = Math.min(N - 1, N - 1 - Math.floor(rnd(phase * 17.3 + t * 3.1 + k * 7.7) * 8));
      const pp = pts[idx];
      const ex = pp.x + offs[t] * 0.55 + (rnd(phase * 9.1 + k + t) - 0.5) * 0.16;
      const ez = pp.z + (rnd(phase * 5.7 + k * 2 + t) - 0.5) * 0.16;
      const rr = 0.010 + rnd(t * 3.3 + k + phase) * 0.014;
      vfxEmber(k === 0 ? coreMat : haloMat, ex, ez, -0.090 - 0.004 * th(t, k), rr, 'crit_trail_ember');
    }
  }
  return heads;
}

function th(a, b) {
  return (a + b) % 2;
}

// Small star flare at the newest claw-tip position (frames 3/4).
const HEAD_SPIKES = [
  [10, 0.105, 0.022, 0], [40, 0.095, 0.020, 2], [72, 0.115, 0.024, 0], [104, 0.100, 0.020, 1],
  [136, 0.110, 0.022, 2], [168, 0.085, 0.018, 0], [204, 0.090, 0.020, 4], [240, 0.080, 0.018, 1],
  [276, 0.095, 0.020, 0], [312, 0.090, 0.020, 2], [340, 0.100, 0.022, 4],
];

function buildHeadFlare(head, scale, seedBase) {
  if (!head) return;
  const mats = [V.goldHot, V.gold, V.crimsonHot, V.crimson, V.limeHot];
  vfxBurst(head[0], head[1], -0.21, scale, HEAD_SPIKES, mats, seedBase);
  vfxIco(V.goldHot, [0.042 * scale, 0.036, 0.042 * scale], [head[0], -0.225, head[1]], 1, 'head_core');
  vfxIco(V.spark, [0.022 * scale, 0.022, 0.022 * scale], [head[0], -0.245, head[1]], 1, 'head_core_hot');
}

// ---------------------------------------------------------------------------
// Crit impact starburst (frame 4 rake hit)
// ---------------------------------------------------------------------------

const HIT_SPIKES = [
  [12, 0.220, 0.038, 0], [38, 0.200, 0.032, 2], [64, 0.240, 0.040, 0], [90, 0.205, 0.034, 1],
  [114, 0.250, 0.040, 2], [140, 0.205, 0.034, 1], [166, 0.225, 0.036, 3], [192, 0.170, 0.030, 0],
  [218, 0.195, 0.034, 4], [244, 0.165, 0.028, 0], [270, 0.185, 0.032, 2], [296, 0.195, 0.032, 1],
  [322, 0.175, 0.030, 0], [346, 0.195, 0.034, 4],
  [24, 0.118, 0.024, 4], [52, 0.108, 0.022, 1], [78, 0.126, 0.024, 3], [102, 0.106, 0.022, 0],
  [128, 0.122, 0.024, 4], [154, 0.100, 0.020, 0], [180, 0.110, 0.022, 2], [256, 0.096, 0.020, 1],
  [283, 0.100, 0.020, 4], [309, 0.110, 0.022, 2], [334, 0.102, 0.020, 1],
];

function buildHitImpact(hx, hz) {
  hx = clamp(hx + 0.04, 0.42, 0.63);
  hz = clamp(hz + 0.03, 0.22, 0.36);
  const scale = 1.08;
  const mats = [V.goldHot, V.gold, V.crimsonHot, V.crimson, V.limeHot];
  // shock rings (behind spikes)
  vfxRingArc(V.crimson, hx, hz, 0.182, 0.188, -28, 68, 0.017, -0.172, 14, 'hit_ring_a');
  vfxRingArc(V.crimsonHot, hx, hz, 0.182, 0.188, 82, 172, 0.017, -0.172, 12, 'hit_ring_b');
  vfxRingArc(V.crimsonHot, hx, hz, 0.182, 0.188, 186, 262, 0.017, -0.172, 10, 'hit_ring_c');
  vfxRingArc(V.crimson, hx, hz, 0.182, 0.188, 278, 328, 0.017, -0.172, 8, 'hit_ring_d');
  vfxRingArc(V.gold, hx, hz, 0.108, 0.112, 8, 152, 0.013, -0.184, 14, 'hit_ring_in_a');
  vfxRingArc(V.gold, hx, hz, 0.108, 0.112, 190, 330, 0.013, -0.184, 12, 'hit_ring_in_b');
  vfxRingArc(V.goldHot, hx, hz, 0.208, 0.214, 96, 150, 0.011, -0.196, 8, 'hit_ring_hi_a');
  vfxRingArc(V.limeHot, hx, hz, 0.208, 0.214, 300, 346, 0.011, -0.196, 8, 'hit_ring_hi_b');
  // starburst + core
  vfxBurst(hx, hz, -0.205, scale, HIT_SPIKES, mats, 4.7);
  vfxIco(V.goldHot, [0.078 * scale, 0.058, 0.076 * scale], [hx, -0.235, hz], 2, 'hit_core');
  vfxIco(V.spark, [0.038 * scale, 0.038, 0.038 * scale], [hx, -0.262, hz], 1, 'hit_core_hot');
  vfxIco(V.crimsonHot, [0.056 * scale, 0.04, 0.024], [hx, -0.20, hz], 1, 'hit_core_ring');
  // shard / fur / ember scatter around the hit
  vfxScatter(41.3, 6, hx - 0.24, BX1 - 0.06, hz - 0.14, hz + 0.46, -0.26, -0.02, 0.016, 0.032,
    [V.shard, V.shard, V.debris, V.limeHot, V.goldHot], 'hit_shard', false);
  vfxTufts(47.9, 4, hx - 0.22, BX1 - 0.08, hz - 0.06, hz + 0.42, 0.06, 0.10,
    [V.furDeb, V.furDark], 'hit_fur');
  vfxScatter(53.1, 11, hx - 0.26, BX1 - 0.04, hz - 0.15, hz + 0.52, -0.27, -0.10, 0.011, 0.026,
    [V.goldHot, V.gold, V.crimsonHot, V.limeHot, V.crimson], 'hit_ember', true);
}

// ---------------------------------------------------------------------------
// Crit landing shock flare (frame 5, fading remnants reused on frame 6)
// ---------------------------------------------------------------------------

const LAND_CX = 0.53;
const LAND_CZ = 0.135;

const LAND_SPIKES = [
  [4, 0.195, 0.040, 0], [26, 0.230, 0.044, 2], [50, 0.275, 0.048, 0], [74, 0.335, 0.052, 1],
  [96, 0.355, 0.052, 0], [118, 0.310, 0.046, 2], [142, 0.255, 0.042, 1], [166, 0.270, 0.044, 3],
  [190, 0.180, 0.038, 0], [214, 0.150, 0.034, 2], [242, 0.170, 0.030, 4], [270, 0.095, 0.028, 0],
  [298, 0.155, 0.030, 1], [330, 0.185, 0.034, 4],
  [16, 0.135, 0.026, 4], [38, 0.125, 0.024, 1], [62, 0.155, 0.026, 3], [85, 0.150, 0.024, 0],
  [107, 0.150, 0.024, 4], [130, 0.130, 0.022, 0], [154, 0.130, 0.024, 2], [178, 0.115, 0.022, 4],
  [202, 0.105, 0.022, 1], [226, 0.095, 0.020, 0], [256, 0.080, 0.020, 2], [314, 0.100, 0.020, 0],
  [342, 0.120, 0.022, 1],
];

function buildLandingShock() {
  const cx = LAND_CX, cz = LAND_CZ;
  const mats = [V.goldHot, V.gold, V.crimsonHot, V.crimson, V.limeHot];
  const yf = -0.34;
  // shock rings around the impact (broad crimson, inner gold, hot highlights)
  vfxRingArc(V.crimson, cx, 0.170, 0.235, 0.196, -78, 12, 0.018, -0.292, 12, 'land_ring_a');
  vfxRingArc(V.crimsonHot, cx, 0.170, 0.235, 0.196, 22, 100, 0.018, -0.292, 12, 'land_ring_b');
  vfxRingArc(V.crimson, cx, 0.170, 0.235, 0.196, 112, 186, 0.018, -0.292, 12, 'land_ring_c');
  vfxRingArc(V.crimsonHot, cx, 0.170, 0.235, 0.196, 198, 268, 0.018, -0.292, 10, 'land_ring_d');
  vfxRingArc(V.gold, cx, 0.170, 0.142, 0.120, 14, 166, 0.014, -0.338, 16, 'land_ring_in_a');
  vfxRingArc(V.goldHot, cx, 0.170, 0.142, 0.120, 194, 346, 0.014, -0.338, 16, 'land_ring_in_b');
  vfxRingArc(V.goldHot, cx, 0.170, 0.254, 0.214, 62, 118, 0.012, -0.302, 10, 'land_ring_hi_a');
  vfxRingArc(V.limeHot, cx, 0.170, 0.254, 0.214, 300, 350, 0.012, -0.302, 10, 'land_ring_hi_b');
  // starburst
  vfxBurst(cx, cz, -0.325, 1.08, LAND_SPIKES, mats, 8.3);
  // hot core + rising pillar
  vfxLimb(V.goldHot, [cx, -0.300, 0.028], [cx, -0.300, 0.028 + 0.50], 0.064, 0.002, 6, 'land_pillar');
  vfxLimb(V.spark, [cx, -0.320, 0.030], [cx, -0.320, 0.030 + 0.33], 0.034, 0.002, 5, 'land_pillar_hot');
  vfxLimb(V.crimsonHot, [cx - 0.04, -0.280, 0.035], [cx - 0.075, -0.280, 0.035 + 0.40], 0.038, 0.002, 5, 'land_pillar_l');
  vfxLimb(V.crimsonHot, [cx + 0.04, -0.280, 0.035], [cx + 0.075, -0.280, 0.035 + 0.38], 0.038, 0.002, 5, 'land_pillar_r');
  vfxIco(V.goldHot, [0.094, 0.070, 0.088], [cx, -0.355, 0.168], 2, 'land_core');
  vfxIco(V.spark, [0.046, 0.046, 0.046], [cx, -0.392, 0.172], 1, 'land_core_hot');
  // ground shock streaks (front layer)
  vfxLimb(V.goldHot, [cx - 0.03, yf, 0.036], [-0.02, yf, 0.032], 0.034, 0.002, 4, 'land_streak_l');
  vfxLimb(V.crimsonHot, [cx - 0.04, yf - 0.008, 0.068], [0.14, yf - 0.008, 0.060], 0.022, 0.002, 4, 'land_streak_l2');
  vfxLimb(V.goldHot, [cx + 0.03, yf, 0.036], [BX1 - 0.012, yf, 0.034], 0.038, 0.002, 4, 'land_streak_r');
  vfxLimb(V.gold, [cx + 0.02, yf - 0.008, 0.070], [BX1 - 0.05, yf - 0.008, 0.062], 0.024, 0.002, 4, 'land_streak_r2');
  vfxLimb(V.limeHot, [cx - 0.06, yf - 0.014, 0.022], [0.10, yf - 0.014, 0.020], 0.016, 0.002, 4, 'land_streak_l3');
  // 6 parallel claw gouges raked across the ground in front
  for (let k = 0; k < 6; k++) {
    const oz = 0.022 + k * 0.011;
    const yy = yf - 0.026 - 0.005 * k;
    const gx0 = 0.345 + 0.006 * k, gx1 = 0.60 + 0.018 * k;
    vfxLimb(k % 2 ? V.limeHot : V.goldHot,
      [gx0, yy, 0.034 + oz - 0.012], [Math.min(BX1 - 0.015, gx1), yy, 0.034 + oz + 0.016],
      0.018, 0.002, 4, 'land_gouge');
  }
  // front sparks fanning past the impact
  for (let i = 0; i < 5; i++) {
    const ang = rad(18 + i * 24);
    const len = 0.13 + 0.07 * rnd(8.9 + i * 1.9);
    vfxLimb(i % 2 ? V.spark : V.goldHot, [cx + 0.04, yf + 0.012, 0.06],
      [clamp(cx + 0.04 + Math.cos(ang) * len, BX0, BX1 - 0.01), yf + 0.012, clamp(0.06 + Math.sin(ang) * len, BZ0, BZ1)],
      0.017, 0.002, 4, 'land_spark');
  }
  // dust puffs hugging the ground (front + behind the feet)
  const puffsFront = [
    [-0.28, 0.06, 0.078], [-0.12, 0.06, 0.092], [0.05, 0.05, 0.072], [0.22, 0.06, 0.082],
    [0.40, 0.05, 0.070], [0.56, 0.06, 0.076], [0.69, 0.05, 0.068], [0.78, 0.04, 0.050],
  ];
  vfxPuffs(puffsFront, 13.7, -0.255, 1.0);
  const puffsBack = [[-0.34, 0.05, 0.072], [-0.02, 0.05, 0.066], [0.20, 0.045, 0.060]];
  vfxPuffs(puffsBack, 17.3, 0.06, 0.95);
  // fur tufts + shards + pebbles + embers
  vfxTufts(23.1, 8, -0.02, BX1 - 0.06, 0.12, 0.62, 0.065, 0.110, [V.furDeb, V.furDark, V.furDeb, V.furDark], 'land_fur');
  vfxScatter(29.7, 7, -0.02, BX1 - 0.05, 0.10, 0.50, -0.30, -0.12, 0.016, 0.034,
    [V.shard, V.shard, V.debris, V.limeHot, V.shard, V.goldHot], 'land_shard', false);
  vfxScatter(31.9, 5, -0.10, BX1 - 0.06, 0.02, 0.10, -0.30, -0.20, 0.014, 0.024,
    [V.debris, V.debris, V.furDark], 'land_pebble', false);
  vfxScatter(37.1, 15, -0.10, BX1 - 0.04, 0.10, 0.82, -0.30, -0.10, 0.011, 0.027,
    [V.goldHot, V.gold, V.crimsonHot, V.limeHot, V.crimson, V.goldHot], 'land_ember', true);
}

// ---------------------------------------------------------------------------
// Aura rings / sigils behind the fighter
// ---------------------------------------------------------------------------

function buildAuraRingFull(cx, cz, y, grow) {
  // f1: deep-charge sigil ring behind the coiled beast
  const rx = 0.40 * grow, rz = 0.42 * grow;
  vfxRingArc(V.crimson, cx, cz, rx, rz, 0, 360, 0.020, y, 46, 'aura_ring_red');
  vfxRingArc(V.crimsonHot, cx, cz, rx, rz, 18, 72, 0.010, y - 0.012, 10, 'aura_ring_red_hi1');
  vfxRingArc(V.crimsonHot, cx, cz, rx, rz, 198, 252, 0.010, y - 0.012, 10, 'aura_ring_red_hi2');
  vfxRingArc(V.goldHot, cx, cz, rx, rz, 108, 132, 0.010, y - 0.012, 6, 'aura_ring_red_hi3');
  // gold inner ring broken into four arcs
  for (let k = 0; k < 4; k++) {
    vfxRingArc(V.gold, cx, cz, 0.295 * grow, 0.31 * grow, k * 90 + 10, k * 90 + 78, 0.012, y - 0.010, 12, 'aura_ring_gold');
  }
  // outer thin arcs
  for (let k = 0; k < 3; k++) {
    vfxRingArc(k % 2 ? V.goldHot : V.crimson, cx, cz, 0.495 * grow, 0.515 * grow, k * 120 + 18, k * 120 + 102, 0.009, y - 0.004, 18, 'aura_ring_outer');
  }
  // rune diamonds sitting on the main ring
  for (let k = 0; k < 8; k++) {
    const a = rad(k * 45 + 22.5);
    const px = clamp(cx + Math.cos(a) * rx, BX0, BX1);
    const pz = clamp(cz + Math.sin(a) * rz, BZ0, BZ1);
    vfxIco(k % 2 ? V.goldHot : V.crimsonHot, [0.020, 0.016, 0.036], [px, y - 0.022, pz], 1, 'aura_rune');
  }
  // inward-pointing charge ticks outside the ring
  for (let k = 0; k < 6; k++) {
    const a = rad(k * 60 + 35);
    const r0 = 0.575 * grow, r1 = 0.455 * grow;
    const p0 = [clamp(cx + Math.cos(a) * r0 * 0.97, BX0, BX1), y - 0.012, clamp(cz + Math.sin(a) * r0 * 1.04, BZ0, BZ1)];
    const p1 = [clamp(cx + Math.cos(a) * r1, BX0, BX1), y - 0.012, clamp(cz + Math.sin(a) * r1 * 1.05, BZ0, BZ1)];
    vfxLimb(k % 2 ? V.goldHot : V.crimsonHot, p0, p1, 0.018, 0.003, 4, 'aura_tick');
  }
}

function buildAuraRingBroken(cx, cz, y, grow, dim) {
  // f2: bursting broken ring
  const red = dim ? V.crimsonDark : V.crimson;
  const redHi = dim ? V.crimson : V.crimsonHot;
  const gold = dim ? V.amberDark : V.gold;
  const rx = 0.42 * grow, rz = 0.455 * grow;
  vfxRingArc(red, cx, cz, rx, rz, -6, 86, 0.022, y, 14, 'aura_b_red_a');
  vfxRingArc(redHi, cx, cz, rx, rz, 102, 198, 0.022, y, 14, 'aura_b_red_b');
  vfxRingArc(red, cx, cz, rx, rz, 214, 300, 0.022, y, 12, 'aura_b_red_c');
  vfxRingArc(redHi, cx, cz, rx, rz, 314, 350, 0.020, y, 8, 'aura_b_red_d');
  for (let k = 0; k < 4; k++) {
    vfxRingArc(gold, cx, cz, 0.31 * grow, 0.335 * grow, k * 90 + 26, k * 90 + 82, 0.012, y - 0.010, 10, 'aura_b_gold');
  }
  vfxRingArc(gold, cx, cz, 0.505 * grow, 0.53 * grow, 96, 160, 0.010, y - 0.004, 12, 'aura_b_outer_a');
  vfxRingArc(dim ? V.crimson : V.goldHot, cx, cz, 0.505 * grow, 0.53 * grow, 290, 348, 0.010, y - 0.004, 10, 'aura_b_outer_b');
  if (!dim) {
    // burst spikes pushing outward through the ring gaps
    const angs = [16, 66, 132, 188, 248, 330];
    for (let k = 0; k < angs.length; k++) {
      const a = rad(angs[k]);
      const p0 = [clamp(cx + Math.cos(a) * 0.44 * grow, BX0, BX1), y - 0.006, clamp(cz + Math.sin(a) * 0.46 * grow, BZ0, BZ1)];
      const p1 = [clamp(cx + Math.cos(a) * 0.60 * grow, BX0, BX1), y - 0.006, clamp(cz + Math.sin(a) * 0.63 * grow, BZ0, BZ1)];
      vfxLimb(k % 2 ? V.goldHot : V.crimsonHot, p0, p1, 0.022, 0.002, 4, 'aura_b_spike');
    }
  }
}

function buildAuraArcs(cx, cz, y, grow, segs, dim) {
  // dissipating arcs (f3/f5/f6)
  for (let k = 0; k < segs.length; k++) {
    const s = segs[k];
    const mat = dim ? (s[4] === 0 ? V.crimsonDark : (s[4] === 1 ? V.amberDark : V.amber)) : (s[4] === 0 ? V.crimson : (s[4] === 1 ? V.gold : V.crimsonHot));
    vfxRingArc(mat, cx, cz, s[0] * grow, s[1] * grow, s[2], s[3], s[5], y + k * 0.004, 12, 'aura_arc');
  }
}

// ---------------------------------------------------------------------------
// Per-frame crit VFX composition
// ---------------------------------------------------------------------------

const TRAIL_START = [0, 0, 0.185, 0.205, 0.215, 0.455, 0, 0];

function buildCritVfx(frameIdx) {
  const phase = frameIdx / 7;

  // glowing claw overlays on both wrists every frame (gold near hand, lime far hand)
  const glowF = [0.86, 1.04, 1.12, 1.12, 1.14, 1.02, 0.92, 0.84][frameIdx];
  const withOrb = frameIdx >= 1 && frameIdx <= 5;
  addClawGlow('R', V.clawGold, glowF, withOrb);
  addClawGlow('L', V.clawLime, glowF, withOrb);

  if (frameIdx === 0 || frameIdx === 7) {
    // clean ready stance: faint ground glow + a couple of drifting embers
    const e = evalClawCrit(phase);
    const gx = e.rootX;
    vfxLimb(V.gold, [gx - 0.16, -0.31, 0.020], [gx + 0.26, -0.31, 0.020], 0.013, 0.002, 4, 'ready_glow_r');
    vfxLimb(V.crimsonDark, [gx - 0.30, -0.31, 0.018], [gx - 0.06, -0.31, 0.018], 0.011, 0.002, 4, 'ready_glow_l');
    if (frameIdx === 0) {
      vfxEmber(V.goldHot, 0.40, 0.56, -0.24, 0.016, 'ready_ember');
      vfxEmber(V.crimsonHot, -0.30, 0.64, -0.10, 0.014, 'ready_ember');
      vfxEmber(V.limeHot, 0.30, 0.88, 0.10, 0.012, 'ready_ember');
      vfxEmber(V.gold, 0.16, 0.12, -0.26, 0.013, 'ready_ember');
    } else {
      vfxEmber(V.goldHot, 0.42, 0.62, -0.20, 0.013, 'ready_ember');
      vfxEmber(V.gold, 0.36, 0.84, 0.08, 0.010, 'ready_ember');
      vfxEmber(V.crimsonHot, -0.24, 0.70, -0.10, 0.010, 'ready_ember');
    }
    return;
  }

  if (frameIdx === 1) {
    // ---- DEEP CHARGE: aura sigil ring, gathering embers, ground charge streaks
    buildAuraRingFull(-0.06, 0.57, 0.36, 1.0);
    // gathering motes spiralling in around the ring
    for (let i = 0; i < 16; i++) {
      const arm = i % 2;
      const a = rad(i * 47 + 12 + arm * 28);
      const rr = 0.30 + rnd(i * 3.7 + 1.3) * 0.28;
      const px = -0.06 + Math.cos(a) * rr;
      const pz = 0.57 + Math.sin(a) * rr * 1.05;
      const s = 0.013 + rnd(i * 5.1 + 2.2) * 0.017;
      const mat = i % 3 === 0 ? V.goldHot : (i % 3 === 1 ? V.crimsonHot : V.limeHot);
      vfxIco(mat, [s, s, s * 1.35], [clamp(px, BX0, BX1), -0.24 + rnd(i + 9.4) * 0.56, clamp(pz, BZ0, BZ1)], 1, 'aura_mote');
    }
    // ground charge streaks flanking the planted feet + heel dust
    vfxLimb(V.goldHot, [-0.44, -0.31, 0.022], [-0.24, -0.31, 0.022], 0.020, 0.002, 4, 'charge_ground_l');
    vfxLimb(V.crimsonHot, [-0.36, -0.32, 0.050], [-0.20, -0.32, 0.050], 0.013, 0.002, 4, 'charge_ground_l2');
    vfxLimb(V.goldHot, [0.02, -0.31, 0.022], [0.26, -0.31, 0.022], 0.020, 0.002, 4, 'charge_ground_r');
    vfxLimb(V.limeHot, [0.12, -0.32, 0.050], [0.30, -0.32, 0.050], 0.012, 0.002, 4, 'charge_ground_r2');
    vfxPuffs([[-0.36, 0.04, 0.050], [-0.22, 0.035, 0.042]], 3.1, -0.05, 0.9);
    // charge sparks at both fists
    vfxScatter(5.3, 7, -0.30, 0.32, 0.22, 0.86, -0.28, -0.12, 0.012, 0.024,
      [V.goldHot, V.crimsonHot, V.limeHot, V.gold], 'charge_spark', true);
    return;
  }

  if (frameIdx === 2) {
    // ---- EXPLOSIVE LAUNCH: broken burst ring, wake streaks, dust kick, first trails
    buildAuraRingBroken(0.0, 0.62, 0.30, 1.0, false);
    // wake / speed streaks trailing down-left behind the leaping body
    vfxLimb(V.crimson, [-0.06, 0.10, 0.46], [-0.54, 0.10, 0.13], 0.030, 0.002, 4, 'wake_a');
    vfxLimb(V.goldHot, [-0.14, 0.12, 0.61], [-0.65, 0.12, 0.23], 0.026, 0.002, 4, 'wake_b');
    vfxLimb(V.gold, [-0.02, 0.08, 0.34], [-0.43, 0.08, 0.075], 0.028, 0.002, 4, 'wake_c');
    vfxLimb(V.crimsonHot, [-0.21, 0.14, 0.76], [-0.69, 0.14, 0.37], 0.024, 0.002, 4, 'wake_d');
    vfxLimb(V.limeHot, [-0.12, 0.06, 0.23], [-0.38, 0.06, 0.05], 0.021, 0.002, 4, 'wake_e');
    // ground speed lines kicked up at the launch point (front layer)
    const yf = -0.345;
    vfxLimb(V.goldHot, [0.10, yf, 0.034], [-0.58, yf, 0.030], 0.026, 0.002, 4, 'launch_line_a');
    vfxLimb(V.crimsonHot, [0.02, yf - 0.008, 0.060], [-0.42, yf - 0.008, 0.054], 0.019, 0.002, 4, 'launch_line_b');
    vfxLimb(V.limeHot, [0.18, yf + 0.008, 0.020], [-0.30, yf + 0.008, 0.018], 0.016, 0.002, 4, 'launch_line_c');
    // dust kick at the push-off point + a few flying pebbles/fur
    vfxPuffs([[-0.26, 0.055, 0.072], [-0.12, 0.05, 0.066], [0.04, 0.045, 0.060], [0.20, 0.04, 0.052]], 6.7, -0.26, 1.0);
    vfxScatter(7.1, 5, -0.34, 0.10, 0.10, 0.32, -0.30, -0.18, 0.014, 0.024,
      [V.debris, V.shard, V.debris, V.furDark], 'launch_pebble', false);
    vfxScatter(8.9, 10, -0.42, 0.24, 0.14, 0.74, -0.28, -0.02, 0.011, 0.024,
      [V.goldHot, V.crimsonHot, V.gold, V.limeHot, V.crimson], 'launch_ember', true);
    // first short rake trails forming
    const heads = buildCritTrails(phase, TRAIL_START[2], false);
    const hc = heads[2] || heads[3] || heads[1] || heads[4];
    buildHeadFlare(hc, 0.80, 2.3);
    return;
  }

  if (frameIdx === 3) {
    // ---- AIRBORNE APEX: trails rising overhead + fading arcs + wake
    buildAuraArcs(0.03, 0.82, 0.32, 1.0, [
      [0.40, 0.43, 38, 112, 0, 0.014], [0.40, 0.43, 168, 232, 1, 0.012],
      [0.40, 0.43, 286, 342, 0, 0.014], [0.47, 0.50, 98, 158, 1, 0.010],
    ], true);
    vfxLimb(V.gold, [-0.10, 0.12, 0.52], [-0.56, 0.12, 0.20], 0.024, 0.002, 4, 'apex_wake_a');
    vfxLimb(V.crimsonHot, [-0.01, 0.10, 0.40], [-0.42, 0.10, 0.12], 0.022, 0.002, 4, 'apex_wake_b');
    vfxLimb(V.goldHot, [0.06, 0.14, 0.66], [-0.38, 0.14, 0.38], 0.020, 0.002, 4, 'apex_wake_c');
    vfxScatter(11.3, 8, -0.50, 0.20, 0.18, 0.72, -0.02, 0.20, 0.010, 0.022,
      [V.goldHot, V.crimsonHot, V.gold, V.limeHot], 'apex_ember', true);
    const heads = buildCritTrails(phase, TRAIL_START[3], false);
    const hc = heads[2] || heads[3] || heads[1] || heads[4];
    buildHeadFlare(hc, 0.92, 3.7);
    return;
  }

  if (frameIdx === 4) {
    // ---- SIGNATURE RAKE: full 6 trails + impact starburst/ring + scatter
    const heads = buildCritTrails(phase, TRAIL_START[4], false);
    const h2 = heads[2] || heads[3];
    const h3 = heads[3] || heads[2];
    let hx = 0.55, hz = 0.26;
    if (h2 && h3) {
      hx = clamp((h2[0] + h3[0]) * 0.5, 0.44, 0.60);
      hz = clamp((h2[1] + h3[1]) * 0.5, 0.21, 0.34);
    }
    buildHitImpact(hx, hz);
    return;
  }

  if (frameIdx === 5) {
    // ---- LANDING SHOCK: deep crouch + huge landing flare + dimmed fading trails
    buildAuraArcs(0.05, 0.50, 0.34, 1.0, [
      [0.40, 0.42, 34, 88, 0, 0.012], [0.40, 0.42, 150, 204, 1, 0.010], [0.40, 0.42, 262, 322, 0, 0.012],
    ], true);
    buildCritTrails(phase, TRAIL_START[5], true);
    buildLandingShock();
    return;
  }

  if (frameIdx === 6) {
    // ---- RECOVERY: dissipating aura arcs, lingering embers, low dust, residual glow
    buildAuraArcs(0.04, 0.50, 0.34, 1.0, [
      [0.40, 0.42, 30, 86, 0, 0.013], [0.40, 0.42, 140, 198, 2, 0.011],
      [0.40, 0.42, 252, 312, 0, 0.013], [0.295, 0.31, 58, 112, 1, 0.011],
      [0.295, 0.31, 208, 268, 1, 0.010],
    ], true);
    for (let k = 0; k < 4; k++) {
      const a = rad(k * 90 + 32);
      const px = clamp(0.04 + Math.cos(a) * 0.40, BX0, BX1);
      const pz = clamp(0.50 + Math.sin(a) * 0.42, BZ0, BZ1);
      vfxIco(k % 2 ? V.gold : V.crimsonHot, [0.014, 0.012, 0.026], [px, 0.318, pz], 1, 'aura_rune_fade');
    }
    vfxPuffs([[-0.26, 0.045, 0.062], [-0.08, 0.04, 0.052], [0.12, 0.045, 0.056],
      [0.32, 0.04, 0.050], [0.54, 0.045, 0.056], [0.72, 0.04, 0.046]], 19.3, -0.24, 0.92);
    vfxPuffs([[-0.30, 0.035, 0.050], [0.04, 0.035, 0.046]], 21.7, 0.05, 0.85);
    vfxLimb(V.gold, [0.26, -0.31, 0.022], [0.64, -0.31, 0.022], 0.018, 0.002, 4, 'fade_ground_a');
    vfxLimb(V.crimsonDark, [0.42, -0.32, 0.048], [0.72, -0.32, 0.048], 0.014, 0.002, 4, 'fade_ground_b');
    vfxLimb(V.amberDark, [-0.34, -0.31, 0.020], [-0.08, -0.31, 0.020], 0.014, 0.002, 4, 'fade_ground_c');
    vfxEmber(V.goldHot, 0.52, 0.10, -0.30, 0.020, 'fade_ember');
    vfxEmber(V.goldHot, 0.34, 0.20, -0.28, 0.016, 'fade_ember');
    vfxScatter(43.7, 10, -0.20, BX1 - 0.06, 0.16, 0.96, -0.24, 0.10, 0.010, 0.024,
      [V.goldHot, V.gold, V.crimsonHot, V.limeHot, V.gold, V.crimson], 'fade_ember', true);
    vfxScatter(47.3, 3, 0.02, 0.74, 0.03, 0.10, -0.30, -0.22, 0.014, 0.024,
      [V.debris, V.shard, V.debris], 'fade_pebble', false);
    vfxTufts(49.1, 3, 0.06, 0.70, 0.07, 0.22, 0.055, 0.085, [V.furDeb, V.furDark], 'fade_fur');
    return;
  }
}

// ===========================================================================
// Render driver
// ===========================================================================

await resetScene();
setupStage();
rigClaw = buildClawRig();

const frames = [];
for (let i = 0; i < 8; i++) {
  const phase = i / 7;
  const ev = evalClawCrit(phase);
  applyRig(rigClaw, ev);
  clearVfx();
  buildCritVfx(i);
  C.view_layer.update();
  const path = `${FRAME_DIR}/${STYLE}_${i}.png`;
  await ba.render.frame({ path });
  frames.push(path);
}

const sheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_crit_claw.png`,
  images: frames,
  cols: 4,
  tile_width: 320,
  tile_height: 320,
  label_position: 'none',
});

return {
  style: STYLE,
  frames,
  sheet: sheet.path || `${QA_DIR}/sheet_anim_crit_claw.png`,
  frames_dir: FRAME_DIR,
};
