// Baku Psychoscript: CRITICAL-HIT 3D-rendered 2D flipbook strip for side-view
// CombatAnimationScreen — base style "heavy" (colossal greataxe crit smash).
//
// Same fighter / camera / anchor contract as tools/baku/render_combat_anim_beasts.js
// ("heavy" style), but a far more spectacular 8-frame critical sequence:
//   frame 0 (phase 0.000): charged ready stance — molten gold/crimson aura rings,
//                          rising aura flames, embers, glowing blade edge.
//   frame 1 (phase 0.143): max overhead windup — deep back-lean coil, axe pulled
//                          far back/up, layered aura rings + tall flames, charge
//                          streaks converging into the blade, blade flare.
//   frame 2 (phase 0.286): explosive launch — forward lunge, axe sweeping over the
//                          top; huge double-layer molten trail begins (outer gold +
//                          inner crimson + white-hot core), push-off dust/sparks,
//                          breaking aura arcs and trailing rim wisps.
//   frame 3 (phase 0.429): peak sweep — colossal crescent arc across the top/right,
//                          blade flash + velocity sparks, streaming embers.
//   frame 4 (phase 0.571): descending strike — full crescent from upper-left over
//                          the top down to lower-right, star flare at blade edge,
//                          pre-impact ground glow, falling embers.
//   frame 5 (phase 0.714): IMPACT — ground-shatter starburst, towering core column
//                          and vertical spike, triple shock rings, ground shock
//                          streaks/cracks, flying rocks + motion tails, dust puffs,
//                          radial sparks/embers, lingering trail arc.
//   frame 6 (phase 0.857): aftermath — heavy recovery, fading burst column, expanding
//                          shock arcs, settling dust, smoking embers, falling debris.
//   frame 7 (phase 1.000): clean ready recovery (near frame 0) with a few drifting
//                          embers and a faint blade ember glow.
//
// LOCKED ASSET CONTRACT:
//   - ONE horizontal RGBA PNG strip: 8 frames left-to-right, each cell 320x320 px
//     => strip 2560x320 px, transparent background (EEVEE film_transparent, 8-bit RGBA).
//   - Character faces screen-RIGHT (+X world). Fixed orthographic side camera:
//     location [0,-6,0.68], target [0,0,0.68], ortho_scale 1.7. Ground z=0 maps to
//     y ~= 288 px; x=0 maps to x ~= 160 px in every cell.
//   - Every cell has opaque content and >= 6 px transparent margin on all sides.
//
// OUTPUTS:
//   /tmp/baku_canim_crit_heavy/crit_heavy_0..7.png (raw 320x320 frames)
//   /tmp/baku_qa/sheet_anim_crit_heavy.png          (4x2 contact sheet)
//   assets/animations/combat/crit_heavy.png         (assembled by assembler script)
//   /tmp/baku_qa/preview_anim_crit_heavy.png        (dark-bg preview, assembler)
//
// RUN (via the machine-wide slot wrapper; session ds-baku-crit-heavy):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-crit-heavy"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     mkdir -p /tmp/baku_canim_crit_heavy
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/render_combat_anim_crit_heavy.js
//   '
//   bash tools/baku/assemble_combat_anim_crit_heavy.sh

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const FRAME_DIR = '/tmp/baku_canim_crit_heavy';
const QA_DIR = '/tmp/baku_qa';

const CAM_LOC = [0, -6, 0.68];
const CAM_TARGET = [0, 0, 0.68];
const ORTHO_SCALE = 1.7;

// Hard safety box for all content (world XZ). Cell margins need >= 6 px;
// 1 px = 1.7/320 = 0.0053125 world units, so +-0.79 gives >= 8 px side
// margins, z <= 1.46 gives >= 13 px top margin.
const BX = 0.775;
const BZ_TOP = 1.455;
const BZ_BOT = -0.085;

// ---------------------------------------------------------------------------
// Small math helpers
// ---------------------------------------------------------------------------

let parts = [];
let curJoint = null;
let vfxObjs = [];
let rig = null;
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
  rig = null;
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

function makeVfxMats() {
  // Molten gold + crimson critical palette, tuned for AgX Medium High Contrast
  // (emission kept <= ~1.45 so golds stay golden and crimsons stay red).
  V = {
    whiteHot: makeEmit('vWhiteHot', '#ffe6a2', 1.26),
    spark: makeEmit('vSpark', '#ffeaa0', 1.30),
    goldHot: makeEmit('vGoldHot', '#ffc244', 1.06),
    gold: makeEmit('vGold', '#ff960e', 0.98),
    amberHot: makeEmit('vAmberHot', '#ffb22c', 1.02),
    amber: makeEmit('vAmber', '#ff7a0a', 0.88),
    amberMid: makeEmit('vAmberMid', '#ff840c', 0.84),
    amberDark: makeEmit('vAmberDark', '#c8480a', 0.62),
    crimsonHot: makeEmit('vCrimsonHot', '#ff3a1c', 1.00),
    crimson: makeEmit('vCrimson', '#d21424', 0.94),
    crimsonDark: makeEmit('vCrimsonDark', '#8c0c1a', 0.74),
    ember: makeEmit('vEmber', '#ff8c2c', 1.00),
    dust: makeMat('vDust', '#8a6e54', 0.92, 0.0, '#ff7030', 0.07),
    dustDark: makeMat('vDustDark', '#65503f', 0.92, 0.0, '#c84a18', 0.04),
    debris: makeMat('vDebris', '#8d7761', 0.86, 0.0, '#ff5a1c', 0.14),
    debrisHot: makeMat('vDebrisHot', '#9a613e', 0.82, 0.0, '#ff7a24', 0.34),
    smoke: makeMat('vSmoke', '#553126', 0.95, 0.0, '#d84a1c', 0.22),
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
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name, smooth);
}

// ---------------------------------------------------------------------------
// Joint helpers
// ---------------------------------------------------------------------------

function addJoint(rigObj, name, parent, loc) {
  const e = D.objects.new(name, null);
  e.empty_display_size = 0.05;
  C.scene.collection.objects.link(e);
  if (parent) e.parent = parent;
  e.location = loc || [0, 0, 0];
  e.rotation_mode = 'XYZ';
  rigObj[name] = e;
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

function applyRig(rigObj, ev) {
  rigObj.root.location = [ev.rootX, 0, 0];
  rigObj.hips.location = [0, ev.hipY, ev.hipZ];
  rigObj.hips.rotation_euler = [ev.pelvis, 0, 0];
  rigObj.spine.rotation_euler = [ev.torso, 0, 0];
  rigObj.head.rotation_euler = [ev.head, 0, 0];
  rigObj.cape.rotation_euler = [ev.cape || 0, 0, 0];
  const sides = ['R', 'L'];
  for (let i = 0; i < 2; i++) {
    const s = sides[i];
    const leg = ev['leg' + s];
    rigObj['leg' + s].rotation_euler = [leg.a1, 0, 0];
    rigObj['knee' + s].rotation_euler = [leg.k, 0, 0];
    rigObj['ankle' + s].rotation_euler = [leg.ank, 0, 0];
    const arm = ev['arm' + s];
    rigObj['arm' + s].rotation_euler = [arm.sh, 0, 0];
    rigObj['elbow' + s].rotation_euler = [arm.el, 0, 0];
    rigObj['wrist' + s].rotation_euler = [arm.wr, 0, 0];
  }
  C.view_layer.update();
}

// ---------------------------------------------------------------------------
// Stage (camera / lights / EEVEE render settings) — identical to baseline strips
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
  makeVfxMats();
}

// ===========================================================================
// CRIT HEAVY — red/bronze brute, fur mantle, horned iron helm, molten greataxe
// (rig adapted from render_combat_anim_beasts.js "heavy"; blade edge + runes +
//  medallion + eyes upgraded to glowing crit materials)
// ===========================================================================

const HK = {
  rootX: [0.0, -0.075, 0.03, 0.045, 0.05, 0.035, 0.015, 0.0],
  hipY: [0.02, 0.10, -0.02, -0.03, -0.05, -0.075, -0.06, 0.02],
  hipZ: [0.415, 0.375, 0.42, 0.415, 0.385, 0.345, 0.375, 0.415],
  pelvis: [8, -10, 2, 10, 16, 20, 14, 8],
  torso: [12, -24, -4, 14, 18, 16, 14, 12],
  head: [-6, 14, 0, -8, -12, -16, -10, -6],
  cape: [12, 30, 26, 12, 4, -10, 2, 10],
  footRy: [0.14, 0.18, 0.20, 0.17, 0.15, 0.15, 0.16, 0.14],
  footRz: [0.05, 0.05, 0.075, 0.11, 0.12, 0.14, 0.10, 0.05],
  footRp: [0, 0, 0.55, 0.60, 0.60, 0.65, 0.45, 0.05],
  footLy: [-0.14, -0.14, -0.175, -0.19, -0.21, -0.225, -0.20, -0.14],
  footLz: [0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05],
  footLp: [0, 0, 0, 0, 0, 0, 0, 0],
  handY: [-0.225, 0.015, -0.04, -0.02, -0.10, -0.405, -0.31, -0.225],
  handZ: [0.615, 0.83, 0.77, 0.83, 0.79, 0.66, 0.68, 0.615],
  axeDeg: [15, -68, 38, 88, 124, 162, 150, 15],
  bendR: ['B', 'B', 'A', 'A', 'A', 'B', 'B', 'B'],
};

const H_ARM_L1 = 0.185;
const H_ARM_L2 = 0.185;
const H_LEG_L1 = 0.225;
const H_LEG_L2 = 0.185;
const H_SHOULDER = [0.0, 0.265]; // spine-local (y, z), x = +-0.255
const H_SPINE_OFF = [0.0, 0.05];

// Axe blade reference points in weapon-local (y,z) (handle along +Z):
const H_AXE_EDGE = [-0.370, 0.52];   // outer cutting edge (trail outer; matches edge flame)
const H_AXE_INNER = [-0.135, 0.195]; // inner trail anchor (toward the grip)
const H_AXE_RUNE = [-0.13, 0.53];    // near-flat rune cluster (flare anchor)

function evalHeavy(phase) {
  const f = clamp(phase, 0, 1);
  const k = (arr) => sInterp(arr, f);
  const kd = (arr) => rad(sInterp(arr, f));
  const rootX = k(HK.rootX);
  const hipY = k(HK.hipY), hipZ = k(HK.hipZ);
  const pelvis = kd(HK.pelvis), torso = kd(HK.torso), head = kd(HK.head), cape = kd(HK.cape);
  const spRot = pelvis + torso;

  const sp = xf2(pelvis, H_SPINE_OFF[0], H_SPINE_OFF[1]);
  const spineY = hipY + sp[0], spineZ = hipZ + sp[1];
  const shOff = xf2(spRot, H_SHOULDER[0], H_SHOULDER[1]);
  const Sy = spineY + shOff[0], Sz = spineZ + shOff[1];

  const hY = k(HK.handY), hZ = k(HK.handZ);
  const bendR = HK.bendR[Math.round(f * 7)];
  const rIK = ik2(H_ARM_L1, H_ARM_L2, Sy, Sz, hY, hZ, bendR);
  const axe = kd(HK.axeDeg);
  const handRy = rIK.handY, handRz = rIK.handZ;
  const dirY = -Math.sin(axe), dirZ = Math.cos(axe); // handle-up direction

  // Far hand grips the shaft near s = -0.20 (slide if out of reach).
  let sPick = -0.20;
  let found = false;
  for (let j = 0; j <= 26 && !found; j++) {
    const cands = j === 0 ? [-0.20] : [-0.20 + 0.015 * j, -0.20 - 0.015 * j];
    for (let c = 0; c < cands.length; c++) {
      const s = cands[c];
      const py = handRy + dirY * s, pz = handRz + dirZ * s;
      if (Math.hypot(py - Sy, pz - Sz) <= 0.362) { sPick = s; found = true; break; }
    }
  }
  const farTy = handRy + dirY * sPick, farTz = handRz + dirZ * sPick;
  const lIK = ik2(H_ARM_L1, H_ARM_L2, Sy, Sz, farTy, farTz, 'B');

  const legRk = ik2(H_LEG_L1, H_LEG_L2, hipY, hipZ, k(HK.footRy), k(HK.footRz), 'A');
  const legLk = ik2(H_LEG_L1, H_LEG_L2, hipY, hipZ, k(HK.footLy), k(HK.footLz), 'A');

  return {
    rootX, hipY, hipZ, pelvis, torso, head, cape,
    armR: { sh: rIK.a1 - spRot, el: rIK.a2 - rIK.a1, wr: axe - rIK.a2 },
    armL: { sh: lIK.a1 - spRot, el: lIK.a2 - lIK.a1, wr: axe - lIK.a2 },
    legR: { a1: legRk.a1 - pelvis, k: legRk.a2 - legRk.a1, ank: -legRk.a2 + k(HK.footRp) },
    legL: { a1: legLk.a1 - pelvis, k: legLk.a2 - legLk.a1, ank: -legLk.a2 + k(HK.footLp) },
    Sy, Sz, spineY, spineZ, handRy, handRz, axe, dirY, dirZ,
  };
}

// Weapon-local (yl, zl) -> world [x, z].
function hWeaponPoint(e, yl, zl) {
  const d = xf2(e.axe, yl, zl);
  return [e.rootX - (e.handRy + d[0]), e.handRz + d[1]];
}

function buildCritRig() {
  const rigObj = {};
  const M = {};
  M.skin = makeMat('hSkin', '#b5442c', 0.62, 0.0);
  M.skinDark = makeMat('hSkinDark', '#8f3323', 0.66, 0.0);
  M.fur = makeMat('hFur', '#4a2e1c', 0.9, 0.0);
  M.furHi = makeMat('hFurHi', '#7d4f2b', 0.86, 0.0);
  M.beard = makeMat('hBeard', '#5c2c18', 0.82, 0.0);
  M.iron = makeMat('hIron', '#5b626d', 0.42, 0.8);
  M.ironDark = makeMat('hIronDark', '#32373e', 0.5, 0.7);
  M.bronze = makeMat('hBronze', '#cc8d30', 0.32, 0.8);
  M.leather = makeMat('hLeather', '#402b1c', 0.82, 0.0);
  M.cloth = makeMat('hCloth', '#96201b', 0.8, 0.0);
  M.bone = makeMat('hBone', '#e6d5ad', 0.48, 0.0);
  M.wood = makeMat('hWood', '#4a3020', 0.72, 0.0);
  M.steel = makeMat('hSteel', '#cfd8e2', 0.22, 0.92);
  M.blade = makeMat('hBlade', '#737b86', 0.34, 0.86);
  M.grip = makeMat('hGrip', '#2a1c13', 0.86, 0.0);
  M.eye = makeEmit('hEye', '#ffcf5a', 1.75);
  M.rune = makeEmit('hRune', '#ffb132', 1.45);
  M.runeRed = makeEmit('hRuneRed', '#ff5a22', 1.35);
  M.edgeGlow = makeEmit('hEdgeGlow', '#ffb62a', 1.05);

  addJoint(rigObj, 'root', null, [0, 0, 0]);
  rigObj.root.rotation_euler = [0, 0, Math.PI / 2];

  addJoint(rigObj, 'hips', rigObj.root, [0, 0, 0.46]);
  curJoint = rigObj.hips;

  // pelvis / belt / kilt
  boxAt(M.leather, [0.325, 0.235, 0.15], [0, 0, 0.0], null, 0.03, 'h_pelvis');
  ringLoft(M.ironDark, [
    { z: 0.04, rx: 0.183, ry: 0.143 },
    { z: 0.092, rx: 0.19, ry: 0.15 },
  ], 10, false, 'h_belt');
  boxAt(M.bronze, [0.085, 0.03, 0.085], [0, -0.148, 0.065], [0, Math.PI / 4, 0], 0.012, 'h_buckle');
  icoAt(M.bone, [0.042, 0.026, 0.042], [0, -0.168, 0.065], null, 1, 'h_buckle_skull');
  // front loincloth + trim
  boxAt(M.cloth, [0.15, 0.035, 0.22], [0, -0.132, -0.09], [0.10, 0, 0], 0.015, 'h_loin_front');
  boxAt(M.bronze, [0.158, 0.03, 0.036], [0, -0.152, -0.2], [0.10, 0, 0], 0.01, 'h_loin_trim');
  // back cloth/pelt
  boxAt(M.cloth, [0.16, 0.035, 0.2], [0, 0.132, -0.08], [-0.10, 0, 0], 0.015, 'h_loin_back');
  // fur skirt tufts around hips
  const skirtDefs = [
    [-0.17, -0.05, -0.21, -0.23, 0.07], [-0.175, 0.03, -0.21, -0.225, 0.075], [-0.16, 0.11, -0.19, -0.21, 0.07],
    [0.17, -0.05, 0.21, -0.23, 0.07], [0.175, 0.03, 0.21, -0.225, 0.075], [0.16, 0.11, 0.19, -0.21, 0.07],
    [-0.08, 0.13, -0.10, -0.25, 0.075], [0.08, 0.13, 0.10, -0.25, 0.075],
  ];
  for (let i = 0; i < skirtDefs.length; i++) {
    const d = skirtDefs[i];
    limb(i % 2 ? M.furHi : M.fur, [d[0], d[1], -0.01], [d[2], d[1] + 0.02, d[3]], d[4], 0.014, 5, 'h_skirt');
  }

  // spine
  addJoint(rigObj, 'spine', rigObj.hips, [0, 0, 0.05]);
  curJoint = rigObj.spine;
  ringLoft(M.skin, [
    { z: 0.0, rx: 0.175, ry: 0.13, cy: 0.0 },
    { z: 0.07, rx: 0.215, ry: 0.155, cy: -0.012 },
    { z: 0.17, rx: 0.25, ry: 0.175, cy: -0.018 },
    { z: 0.255, rx: 0.235, ry: 0.165, cy: -0.005 },
    { z: 0.30, rx: 0.15, ry: 0.12, cy: 0.01 },
  ], 10, false, 'h_torso');
  // waist belt / abs band
  ringLoft(M.leather, [
    { z: 0.0, rx: 0.182, ry: 0.137 },
    { z: 0.05, rx: 0.2, ry: 0.148, cy: -0.006 },
  ], 10, false, 'h_waistbelt');
  // crossed chest harness (front and back)
  beam(M.leather, [0.155, -0.135, 0.275], [-0.14, -0.19, 0.04], 0.06, 0.035, 0.01, 'h_strap_a');
  beam(M.leather, [-0.155, -0.135, 0.275], [0.14, -0.185, 0.04], 0.06, 0.035, 0.01, 'h_strap_b');
  beam(M.leather, [0.15, 0.115, 0.27], [-0.13, 0.14, 0.05], 0.06, 0.035, 0.01, 'h_strap_ba');
  beam(M.leather, [-0.15, 0.115, 0.27], [0.13, 0.14, 0.05], 0.06, 0.035, 0.01, 'h_strap_bb');
  icoAt(M.bronze, [0.062, 0.03, 0.062], [0, -0.198, 0.16], null, 1, 'h_medallion');
  icoAt(M.runeRed, [0.034, 0.02, 0.034], [0, -0.222, 0.16], null, 1, 'h_medallion_rune');

  // fur mantle collar + tufts
  ringLoft(M.fur, [
    { z: 0.195, rx: 0.272, ry: 0.192, cy: 0.012 },
    { z: 0.255, rx: 0.315, ry: 0.22, cy: 0.018 },
    { z: 0.315, rx: 0.252, ry: 0.185, cy: 0.022 },
    { z: 0.345, rx: 0.138, ry: 0.118, cy: 0.016 },
  ], 12, false, 'h_fur_mantle');
  const furTufts = [
    [-0.27, -0.04, 0.25, -0.36, -0.06, 0.14, 0.07], [0.27, -0.04, 0.25, 0.36, -0.06, 0.14, 0.07],
    [-0.28, 0.07, 0.25, -0.37, 0.11, 0.15, 0.07], [0.28, 0.07, 0.25, 0.37, 0.11, 0.15, 0.07],
    [-0.15, 0.15, 0.26, -0.2, 0.28, 0.17, 0.07], [0.15, 0.15, 0.26, 0.2, 0.28, 0.17, 0.07],
    [0.0, 0.16, 0.27, 0.0, 0.31, 0.2, 0.08], [-0.2, 0.12, 0.29, -0.26, 0.21, 0.26, 0.06],
    [0.2, 0.12, 0.29, 0.26, 0.21, 0.26, 0.06],
  ];
  for (let i = 0; i < furTufts.length; i++) {
    const t = furTufts[i];
    limb(i % 2 ? M.furHi : M.fur, [t[0], t[1], t[2]], [t[3], t[4], t[5]], t[6], 0.012, 5, 'h_fur_tuft');
  }
  // pauldrons
  icoAt(M.iron, [0.142, 0.158, 0.122], [-0.28, 0.0, 0.29], null, 2, 'h_pauldronR');
  boxAt(M.bronze, [0.19, 0.19, 0.036], [-0.292, 0.0, 0.213], [0, 0.36, 0], 0.012, 'h_pauldron_rimR');
  limb(M.bone, [-0.32, 0.045, 0.335], [-0.405, 0.06, 0.48], 0.048, 0.004, 6, 'h_pauldron_spike_a');
  limb(M.bone, [-0.32, -0.05, 0.335], [-0.385, -0.085, 0.455], 0.042, 0.004, 6, 'h_pauldron_spike_b');
  icoAt(M.ironDark, [0.118, 0.132, 0.1], [0.272, 0.0, 0.282], null, 2, 'h_pauldronL');
  boxAt(M.bronze, [0.16, 0.17, 0.032], [0.282, 0.0, 0.218], [0, -0.36, 0], 0.01, 'h_pauldron_rimL');

  // fur pelt cape (articulated, hangs on the back)
  addJoint(rigObj, 'cape', rigObj.spine, [0, 0.15, 0.255]);
  curJoint = rigObj.cape;
  extrudeYZ(M.fur, [
    [-0.03, 0.03], [0.07, 0.015], [0.13, -0.08], [0.18, -0.2], [0.23, -0.33],
    [0.16, -0.31], [0.12, -0.41], [0.055, -0.335], [0.0, -0.42], [-0.045, -0.32],
    [-0.07, -0.2], [-0.06, -0.08],
  ], 0.32, null, 0.022, 'h_cape');
  extrudeYZ(M.cloth, [
    [-0.05, 0.0], [0.02, 0.0], [0.06, -0.1], [0.075, -0.24], [0.02, -0.3], [-0.05, -0.22], [-0.075, -0.1],
  ], 0.335, null, 0.008, 'h_cape_cloth');
  const capeTips = [[-0.12, 0.17, -0.3, -0.15, 0.20, -0.45], [-0.04, 0.165, -0.33, -0.05, 0.2, -0.49],
    [0.045, 0.16, -0.33, 0.055, 0.19, -0.48], [0.125, 0.15, -0.3, 0.15, 0.19, -0.44]];
  for (let i = 0; i < capeTips.length; i++) {
    const t = capeTips[i];
    limb(i % 2 ? M.furHi : M.fur, [t[0], t[1], t[2]], [t[3], t[4], t[5]], 0.06, 0.01, 5, 'h_cape_tip');
  }

  // head
  addJoint(rigObj, 'head', rigObj.spine, [0, -0.01, 0.335]);
  curJoint = rigObj.head;
  limb(M.skin, [0, 0.0, -0.035], [0, -0.005, 0.03], 0.078, 0.072, 8, 'h_neck');
  icoAt(M.skin, [0.125, 0.12, 0.125], [0, -0.01, 0.085], null, 2, 'h_head', true);
  // beard + braids
  icoAt(M.beard, [0.108, 0.09, 0.105], [0, -0.06, 0.015], null, 2, 'h_beard');
  limb(M.beard, [-0.055, -0.095, 0.0], [-0.062, -0.122, -0.155], 0.034, 0.02, 6, 'h_braidR');
  limb(M.beard, [0.055, -0.095, 0.0], [0.062, -0.122, -0.155], 0.034, 0.02, 6, 'h_braidL');
  limb(M.bronze, [-0.06, -0.115, -0.10], [-0.062, -0.12, -0.125], 0.038, 0.038, 8, 'h_braid_ringR');
  limb(M.bronze, [0.06, -0.115, -0.10], [0.062, -0.12, -0.125], 0.038, 0.038, 8, 'h_braid_ringL');
  // face
  boxAt(M.skinDark, [0.195, 0.05, 0.038], [0, -0.112, 0.128], null, 0.01, 'h_brow');
  icoAt(M.eye, [0.028, 0.016, 0.018], [-0.05, -0.12, 0.1], null, 1, 'h_eyeR');
  icoAt(M.eye, [0.028, 0.016, 0.018], [0.05, -0.12, 0.1], null, 1, 'h_eyeL');
  boxAt(M.skin, [0.058, 0.055, 0.055], [0, -0.132, 0.068], [0.22, 0, 0], 0.014, 'h_nose');
  // iron helm with bronze brow band and nose guard
  ringLoft(M.ironDark, [
    { z: 0.125, rx: 0.14, ry: 0.137, cy: -0.005 },
    { z: 0.175, rx: 0.135, ry: 0.132, cy: -0.005 },
    { z: 0.235, rx: 0.108, ry: 0.106, cy: 0.0 },
    { z: 0.272, rx: 0.052, ry: 0.052, cy: 0.008 },
  ], 10, false, 'h_helm');
  ringLoft(M.bronze, [
    { z: 0.122, rx: 0.145, ry: 0.142, cy: -0.005 },
    { z: 0.15, rx: 0.145, ry: 0.142, cy: -0.005 },
  ], 10, false, 'h_helm_band');
  boxAt(M.ironDark, [0.038, 0.036, 0.135], [0, -0.148, 0.065], [0.05, 0, 0], 0.01, 'h_noseguard');
  icoAt(M.bronze, [0.03, 0.03, 0.03], [0, -0.02, 0.285], null, 1, 'h_helm_knob');
  icoAt(M.runeRed, [0.02, 0.02, 0.02], [0, -0.036, 0.292], null, 1, 'h_helm_knob_gem');
  // big curved horns from helm sides
  for (const sx of [-1, 1]) {
    tubePolyline(M.bone, [
      [sx * 0.115, 0.01, 0.17],
      [sx * 0.182, -0.005, 0.198],
      [sx * 0.232, -0.045, 0.245],
      [sx * 0.246, -0.09, 0.30],
      [sx * 0.228, -0.122, 0.345],
    ], [0.052, 0.047, 0.038, 0.026, 0.005], 6, [0, 1, 0], 'h_horn');
    limb(M.ironDark, [sx * 0.108, 0.008, 0.168], [sx * 0.135, 0.004, 0.178], 0.058, 0.054, 8, 'h_horn_socket');
  }

  // ---- arm builder ----
  const buildArm = (side) => {
    const sx = side === 'R' ? -1 : 1;
    addJoint(rigObj, 'arm' + side, rigObj.spine, [sx * 0.255, 0.0, 0.265]);
    curJoint = rigObj['arm' + side];
    limb(M.skin, [0, 0, 0.012], [0, 0, -0.185], 0.084, 0.068, 8, 'h_uarm' + side);
    limb(M.ironDark, [0, 0, -0.07], [0, 0, -0.105], 0.086, 0.082, 8, 'h_uarm_band' + side);
    limb(M.furHi, [0, 0, -0.125], [0, 0, -0.175], 0.08, 0.076, 7, 'h_uarm_fur' + side);

    addJoint(rigObj, 'elbow' + side, rigObj['arm' + side], [0, 0, -0.185]);
    curJoint = rigObj['elbow' + side];
    icoAt(M.skinDark, [0.07, 0.07, 0.07], [0, 0, 0], null, 1, 'h_elbow' + side);
    limb(M.skin, [0, 0, 0.0], [0, 0, -0.185], 0.07, 0.058, 8, 'h_farm' + side);
    limb(M.iron, [0, 0, -0.05], [0, 0, -0.16], 0.08, 0.07, 8, 'h_bracer' + side);
    limb(M.bronze, [0, 0, -0.045], [0, 0, -0.066], 0.084, 0.084, 8, 'h_bracer_top' + side);
    limb(M.bronze, [0, 0, -0.145], [0, 0, -0.166], 0.074, 0.074, 8, 'h_bracer_bot' + side);
    limb(M.furHi, [0, 0.04, -0.02], [0, 0.12, -0.075], 0.045, 0.01, 5, 'h_elbow_tuft' + side);
    icoAt(M.bronze, [0.02, 0.02, 0.022], [-sx * 0.076, 0.0, -0.105], null, 1, 'h_bracer_stud' + side);

    addJoint(rigObj, 'wrist' + side, rigObj['elbow' + side], [0, 0, -0.185]);
    curJoint = rigObj['wrist' + side];
    icoAt(M.skin, [0.064, 0.074, 0.066], [0, 0, -0.005], null, 2, 'h_fist' + side);
    for (let k = 0; k < 4; k++) {
      boxAt(M.skinDark, [0.045, 0.105, 0.027], [-sx * 0.044, -0.004, -0.045 + k * 0.032], null, 0.008, 'h_finger' + side);
    }
  };
  buildArm('R');
  buildArm('L');

  // ---- weapon: massive two-handed greataxe on near wrist (wristR) ----
  curJoint = rigObj.wristR;
  limb(M.wood, [0, 0, -0.18], [0, 0, 0.675], 0.027, 0.031, 8, 'h_axe_shaft');
  limb(M.grip, [0, 0, -0.11], [0, 0, 0.10], 0.033, 0.033, 8, 'h_axe_grip');
  limb(M.bronze, [0, 0, -0.125], [0, 0, -0.10], 0.038, 0.038, 8, 'h_axe_grip_ring_a');
  limb(M.bronze, [0, 0, 0.085], [0, 0, 0.11], 0.039, 0.039, 8, 'h_axe_grip_ring_b');
  icoAt(M.bronze, [0.042, 0.042, 0.042], [0, 0, -0.195], null, 1, 'h_axe_pommel');
  boxAt(M.ironDark, [0.072, 0.1, 0.19], [0, 0, 0.555], null, 0.018, 'h_axe_socket');
  boxAt(M.bronze, [0.08, 0.108, 0.03], [0, 0, 0.47], null, 0.008, 'h_axe_socket_band_b');
  boxAt(M.bronze, [0.08, 0.108, 0.03], [0, 0, 0.64], null, 0.008, 'h_axe_socket_band_t');
  limb(M.iron, [0, 0, 0.655], [0, 0, 0.705], 0.034, 0.006, 6, 'h_axe_top_spike');
  // main bearded blade (extruded in sagittal plane, thickness along X)
  extrudeYZ(M.blade, [
    [-0.03, 0.64], [-0.14, 0.675], [-0.255, 0.695], [-0.315, 0.62], [-0.345, 0.52],
    [-0.315, 0.42], [-0.245, 0.345], [-0.13, 0.40], [-0.03, 0.46],
  ], 0.05, null, 0.008, 'h_axe_blade');
  // polished cutting edge strip
  extrudeYZ(M.steel, [
    [-0.255, 0.695], [-0.315, 0.62], [-0.345, 0.52], [-0.315, 0.42], [-0.245, 0.345],
    [-0.278, 0.39], [-0.318, 0.445], [-0.348, 0.52], [-0.318, 0.62], [-0.272, 0.668],
  ], 0.057, null, 0.005, 'h_axe_edge');
  // CRIT: molten gold cutting edge slightly proud of the steel strip
  extrudeYZ(M.edgeGlow, [
    [-0.250, 0.705], [-0.320, 0.630], [-0.357, 0.52], [-0.320, 0.408], [-0.240, 0.335],
    [-0.262, 0.375], [-0.305, 0.44], [-0.325, 0.52], [-0.305, 0.60], [-0.262, 0.665],
  ], 0.066, null, 0.004, 'h_axe_edge_glow');
  // back spike
  extrudeYZ(M.blade, [
    [0.02, 0.60], [0.14, 0.63], [0.075, 0.535], [0.02, 0.50],
  ], 0.045, null, 0.007, 'h_axe_backspike');
  // glowing amber runes on the near flat of the blade
  const runePos = [[-0.155, 0.60], [-0.18, 0.52], [-0.155, 0.445]];
  for (let i = 0; i < runePos.length; i++) {
    boxAt(M.rune, [0.02, 0.062, 0.062], [-0.036, runePos[i][0], runePos[i][1]], [Math.PI / 4, 0, 0], 0.004, 'h_axe_rune');
  }
  // CRIT: glowing ember rivets on socket (replaces plain bronze rivets)
  for (const rz of [0.50, 0.60]) {
    icoAt(M.rune, [0.02, 0.022, 0.022], [-0.04, 0.02, rz], null, 1, 'h_axe_rivet');
  }

  // ---- legs ----
  const buildLeg = (side) => {
    const sx = side === 'R' ? -1 : 1;
    addJoint(rigObj, 'leg' + side, rigObj.hips, [sx * 0.118, 0.0, 0.0]);
    curJoint = rigObj['leg' + side];
    limb(M.leather, [0, 0, 0.01], [0, 0, -0.225], 0.125, 0.096, 8, 'h_thigh' + side);
    limb(M.fur, [0, 0.03, -0.02], [0, 0.15, -0.15], 0.07, 0.016, 5, 'h_thigh_fur' + side);
    limb(M.furHi, [sx * 0.09, 0.03, -0.05], [sx * 0.15, 0.06, -0.19], 0.065, 0.014, 5, 'h_thigh_fur2' + side);

    addJoint(rigObj, 'knee' + side, rigObj['leg' + side], [0, 0, -0.225]);
    curJoint = rigObj['knee' + side];
    icoAt(M.skinDark, [0.088, 0.092, 0.085], [0, 0, 0], null, 1, 'h_knee' + side);
    icoAt(M.iron, [0.078, 0.07, 0.082], [0, -0.052, 0.0], null, 1, 'h_kneecap' + side);
    limb(M.leather, [0, 0, 0.0], [0, 0, -0.185], 0.098, 0.078, 8, 'h_shin' + side);
    limb(M.furHi, [0, 0, -0.12], [0, 0, -0.165], 0.092, 0.088, 8, 'h_shin_fur' + side);

    addJoint(rigObj, 'ankle' + side, rigObj['knee' + side], [0, 0, -0.185]);
    curJoint = rigObj['ankle' + side];
    boxAt(M.leather, [0.158, 0.235, 0.09], [0, -0.045, -0.005], null, 0.026, 'h_boot' + side);
    boxAt(M.iron, [0.164, 0.09, 0.072], [0, -0.135, -0.004], null, 0.02, 'h_toecap' + side);
    boxAt(M.bronze, [0.168, 0.03, 0.062], [0, -0.082, 0.012], null, 0.01, 'h_toe_strap' + side);
    limb(M.furHi, [0, 0, 0.04], [0, 0, 0.085], 0.088, 0.1, 8, 'h_ankle_fur' + side);
  };
  buildLeg('R');
  buildLeg('L');

  curJoint = null;
  return rigObj;
}

// ===========================================================================
// CRIT VFX primitives (all real 3D meshes built per frame from world coords)
// ===========================================================================

function vfxIco(mat, radii, loc, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, null, radii);
  ob.data.transform(M);
  ob.data.update();
  return registerVfx(ob, mat, name, smooth);
}

function vfxBlob(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, radii);
  ob.data.transform(M);
  ob.data.update();
  return registerVfx(ob, mat, name, smooth);
}

function vfxBox(mat, size, loc, rot, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, size);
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
    vertices: sides || 4,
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

// Tapered arc ribbon in the world XZ plane centred at (cx, cz), radius R.
// Angles in degrees: 0 = +x (right), 90 = +z (up).
function arcSlab(mat, cx, cz, R, a0, a1, halfW, halfY, yc, name, opts) {
  opts = opts || {};
  const N = opts.n || 22;
  const taper = opts.taper === undefined ? 0.34 : opts.taper;
  const A = [], B = [];
  for (let i = 0; i < N; i++) {
    const t = i / (N - 1);
    const a = rad(a0 + (a1 - a0) * t);
    let p = 1;
    if (taper > 0) {
      const e0 = clamp(t / taper, 0, 1), e1 = clamp((1 - t) / taper, 0, 1);
      p = Math.sin(e0 * Math.PI / 2) * Math.sin(e1 * Math.PI / 2);
    }
    const hw = Math.max(0.0012, halfW * p);
    const ux = Math.cos(a), uz = Math.sin(a);
    const px = cx + ux * R, pz = cz + uz * R;
    A.push([px - ux * hw, pz - uz * hw]);
    B.push([px + ux * hw, pz + uz * hw]);
  }
  return trailSlab(mat, A, B, halfY, yc, name);
}

// Curved tapered flame/energy wisp along a quadratic bezier in the XZ plane.
function wisp(mat, p0, pc, p1, hwMax, halfY, yc, name, opts) {
  opts = opts || {};
  const N = opts.n || 16;
  const centers = [];
  for (let i = 0; i < N; i++) {
    const t = i / (N - 1);
    const x = (1 - t) * (1 - t) * p0[0] + 2 * (1 - t) * t * pc[0] + t * t * p1[0];
    const z = (1 - t) * (1 - t) * p0[1] + 2 * (1 - t) * t * pc[1] + t * t * p1[1];
    centers.push([x, z]);
  }
  const A = [], B = [];
  for (let i = 0; i < N; i++) {
    const t = i / (N - 1);
    const c = centers[i];
    const pa = centers[Math.max(0, i - 1)], pb = centers[Math.min(N - 1, i + 1)];
    let tx = pb[0] - pa[0], tz = pb[1] - pa[1];
    const tl = Math.hypot(tx, tz) || 1;
    tx /= tl; tz /= tl;
    const nx = -tz, nz = tx;
    const prof = (0.35 + 0.65 * Math.sin(Math.PI * Math.min(t / 0.5, 1) * 0.5)) * Math.pow(1 - t, opts.taperPow === undefined ? 0.85 : opts.taperPow);
    const hw = Math.max(0.0012, hwMax * prof);
    A.push([c[0] - nx * hw, c[1] - nz * hw]);
    B.push([c[0] + nx * hw, c[1] + nz * hw]);
  }
  return trailSlab(mat, A, B, halfY, yc, name);
}

// 4-point + diagonal star flare built from 3D 4-sided spikes + hot core orbs.
function vfxSparkle(center, r, yc, mats, rotDeg, name, diag) {
  const cx = center[0], cz = center[1];
  const rot = rad(rotDeg || 0);
  for (let k = 0; k < 4; k++) {
    const a = rot + rad(90 * k);
    const rr = (k % 2 === 0 ? 1.0 : 0.90) * r;
    const yy = yc + (k % 2 ? 0.012 : -0.012);
    const tx = clamp(cx + Math.cos(a) * rr, -BX, BX);
    const tz = clamp(cz + Math.sin(a) * rr, BZ_BOT, BZ_TOP);
    vfxLimb(mats[0], [cx, yy, cz], [tx, yy, tz], r * 0.15, 0.0018, 4, name + '_ax');
  }
  if (diag !== false) {
    for (let k = 0; k < 4; k++) {
      const a = rot + rad(45 + 90 * k);
      const rr = 0.48 * r;
      const tx = clamp(cx + Math.cos(a) * rr, -BX, BX);
      const tz = clamp(cz + Math.sin(a) * rr, BZ_BOT, BZ_TOP);
      vfxLimb(mats[1], [cx, yc + 0.02, cz], [tx, yc + 0.02, tz], r * 0.10, 0.0018, 4, name + '_dg');
    }
  }
  vfxIco(mats[1], [r * 0.19, r * 0.12, r * 0.19], [cx, yc - 0.02, cz], 2, name + '_core');
  vfxIco(mats[2] || mats[0], [r * 0.10, r * 0.09, r * 0.10], [cx, yc - 0.05, cz], 1, name + '_core2');
}

// Deterministic ember/spark field (dots + tapered streak sparks).
function vfxSparkField(seed, n, x0, x1, z0, z1, smin, smax, yc, mats, streakFrac, name, upBias) {
  for (let i = 0; i < n; i++) {
    const x = x0 + (x1 - x0) * rnd(seed + i * 1.37);
    const z = z0 + (z1 - z0) * rnd(seed + 53.1 + i * 2.11);
    const s = smin + (smax - smin) * rnd(seed + 101.7 + i * 3.71);
    const mat = mats[Math.floor(rnd(seed + 151.3 + i * 5.31) * mats.length) % mats.length];
    const yy = yc + (rnd(seed + 177.7 + i * 2.9) - 0.5) * 0.10;
    if (rnd(seed + 203.9 + i * 7.9) < streakFrac) {
      const ang = rad(upBias + (-50 + 100 * rnd(seed + 251.1 + i * 1.9)));
      const len = s * (2.2 + 1.8 * rnd(seed + 307.3 + i));
      const tx = clamp(x + Math.cos(ang) * len, -BX + 0.015, BX - 0.015);
      const tz = clamp(z + Math.sin(ang) * len, -0.02, BZ_TOP - 0.01);
      vfxLimb(mat, [x, yy, z], [tx, yy, tz], s * 0.72, 0.0016, 4, name + '_s');
    } else {
      vfxIco(mat, [s, s * 0.7, s * (1.05 + 0.55 * rnd(seed + 401.9 + i))], [x, yy, z], 1, name + '_e');
    }
  }
}

// Small glowing diamond nodes riding on an aura ring.
function ringNodes(cx, cz, R, yc, angles, seed, scl) {
  for (let i = 0; i < angles.length; i++) {
    const a = rad(angles[i]);
    const r = (scl || 1) * (0.020 + 0.012 * rnd(seed + i * 1.7));
    const mat = i % 2 ? V.crimsonHot : V.goldHot;
    vfxBox(mat, [r * 1.25, r * 1.0, r * 1.25], [cx + Math.cos(a) * R, yc - 0.012, cz + Math.sin(a) * R], [Math.PI / 4, Math.PI / 4, 0.5], 'ring_node');
  }
}

// Ring made of several tapered arc segments: arcs = [[a0, a1, mat, widthK], ...]
function buildAuraRing(cx, cz, R, yc, arcs, halfW, halfY, name) {
  for (let i = 0; i < arcs.length; i++) {
    const wk = arcs[i][3] === undefined ? 1.0 : arcs[i][3];
    arcSlab(arcs[i][2], cx, cz, R, arcs[i][0], arcs[i][1], halfW * wk, halfY, yc, name + '_' + i, { taper: 0.38, n: 22 });
  }
}

// Molten flame hugging the current cutting edge (in front of the blade).
// lengthK scales how far the flame licks past the edge; crimson adds the outer
// red layer; hot selects the white-hot core colour.
function buildEdgeFlame(phase, lengthK, withCrimson, hot) {
  const e = evalHeavy(phase);
  const off = 0.050 * lengthK;
  const edge = [[-0.250, 0.700], [-0.316, 0.625], [-0.354, 0.52], [-0.316, 0.416], [-0.242, 0.340]];
  const nrm = [[-0.55, 0.83], [-0.93, 0.37], [-1.0, 0.0], [-0.93, -0.37], [-0.55, -0.83]];
  const build = (f0, f1, yc, halfY, mat, name) => {
    const A = [], B = [];
    for (let i = 0; i < edge.length; i++) {
      const p0 = hWeaponPoint(e, edge[i][0] + nrm[i][0] * off * f0, edge[i][1] + nrm[i][1] * off * f0 * 0.9);
      const p1 = hWeaponPoint(e, edge[i][0] + nrm[i][0] * off * f1, edge[i][1] + nrm[i][1] * off * f1 * 0.9);
      A.push([clamp(p0[0], -BX, BX), clamp(p0[1], BZ_BOT, BZ_TOP)]);
      B.push([clamp(p1[0], -BX, BX), clamp(p1[1], BZ_BOT, BZ_TOP)]);
    }
    trailSlab(mat, A, B, halfY, yc, name);
  };
  if (withCrimson) build(0.45, 1.70, -0.286, 0.016, V.crimson, 'edge_flame_red');
  build(0.02, 1.0, -0.300, 0.016, withCrimson ? V.goldHot : V.gold, 'edge_flame');
  build(0.02, 0.42, -0.326, 0.012, hot ? V.whiteHot : V.goldHot, 'edge_flame_core');
}

// ---------------------------------------------------------------------------
// CRIT double-layer molten trail (outer gold + inner crimson + white-hot core)
// ---------------------------------------------------------------------------

const CRIT_START = [0, 0, 0.155, 0.150, 0.150, 0.155, 0, 0];

function critTrail(phase, pStart) {
  if (phase - pStart < 0.035) return null;
  const N = 48;
  const samples = [];
  for (let i = 0; i < N; i++) {
    const u = i / (N - 1);
    const q = pStart + (phase - pStart) * u;
    const e = evalHeavy(q);
    const dO = xf2(e.axe, H_AXE_EDGE[0], H_AXE_EDGE[1]);
    const dI = xf2(e.axe, H_AXE_INNER[0], H_AXE_INNER[1]);
    const ox = e.rootX - (e.handRy + dO[0]), oz = e.handRz + dO[1];
    const ix = e.rootX - (e.handRy + dI[0]), iz = e.handRz + dI[1];
    const w = 0.040 + 0.960 * Math.pow(smoothstep(clamp(u / 0.84, 0, 1)), 1.15) * (0.56 + 0.44 * u);
    const dx = ix - ox, dz = iz - oz;
    samples.push({
      u,
      ox, oz,
      g1: [ox + dx * w * 0.22, oz + dz * w * 0.22],
      g2: [ox + dx * w * 0.58, oz + dz * w * 0.58],
      b: [ox + dx * w, oz + dz * w],
    });
  }
  const idx = (f) => Math.round(f * (N - 1));
  const stops = [0.0, 0.18, 0.40, 0.64, 0.86, 1.0];
  const seg = (field, i0, i1, halfY, yc, mat, name) => {
    if (i1 <= i0) return;
    const A = [], B = [];
    for (let i = i0; i <= i1; i++) {
      const s = samples[i];
      const ox = clamp(s.ox, -BX, BX), oz = clamp(s.oz, BZ_BOT, BZ_TOP);
      let p1, p2;
      if (field === 'gold') { p1 = [ox, oz]; p2 = s.g1; }
      else if (field === 'core') { p1 = s.g1; p2 = s.g2; }
      else { p1 = s.g2; p2 = s.b; }
      A.push([clamp(p1[0], -BX, BX), clamp(p1[1], BZ_BOT, BZ_TOP)]);
      B.push([clamp(p2[0], -BX, BX), clamp(p2[1], BZ_BOT, BZ_TOP)]);
    }
    trailSlab(mat, A, B, halfY, yc, name);
  };
  // 1) inner crimson band (widest): dark crimson -> crimson -> crimson-hot
  const crimMats = [V.crimsonDark, V.crimson, V.crimsonHot, V.crimsonHot, V.amberHot];
  for (let k = 0; k < 5; k++) seg('crim', idx(stops[k]), idx(stops[k + 1]), 0.011, -0.058, crimMats[k], 'tr_crim');
  // 2) outer gold rim: amber -> gold -> gold-hot
  const goldMats = [V.amberDark, V.amber, V.gold, V.goldHot, V.goldHot];
  for (let k = 0; k < 5; k++) seg('gold', idx(stops[k]), idx(stops[k + 1]), 0.012, -0.064, goldMats[k], 'tr_gold');
  // 3) white-hot core between gold rim and crimson band (amber tail -> white-hot head)
  const coreMats = [V.amber, V.gold, V.goldHot, V.whiteHot, V.whiteHot];
  for (let k = 1; k < 5; k++) seg('core', idx(stops[k]), idx(stops[k + 1]), 0.013, -0.072, coreMats[k], 'tr_core');
  return samples;
}

// Embers / sparks sprayed off the outside of the newest half of the trail.
function trailEmbers(samples, count, seed, yc) {
  const N = samples.length;
  for (let k = 0; k < count; k++) {
    const u = 0.42 + 0.58 * rnd(seed + k * 1.7);
    const fi = u * (N - 1);
    const i0 = Math.floor(fi), i1 = Math.min(N - 1, i0 + 1), ft = fi - i0;
    const s0 = samples[i0], s1 = samples[i1];
    const px = s0.ox + (s1.ox - s0.ox) * ft;
    const pz = s0.oz + (s1.oz - s0.oz) * ft;
    const tx = s1.ox - s0.ox, tz = s1.oz - s0.oz;
    const tl = Math.hypot(tx, tz) || 1;
    let nx = tz / tl, nz = -tx / tl;
    if ((px - 0.0) * nx + (pz - 0.56) * nz < 0) { nx = -nx; nz = -nz; }
    const off = 0.028 + 0.085 * rnd(seed + 40 + k * 2.3);
    const ex = clamp(px + nx * off + (rnd(seed + 80 + k) - 0.5) * 0.05, -BX + 0.02, BX - 0.03);
    const ez = clamp(pz + nz * off + (rnd(seed + 120 + k) - 0.5) * 0.05, 0.02, BZ_TOP - 0.015);
    const r = 0.010 + 0.014 * rnd(seed + 160 + k * 3.1);
    const mat = k % 3 === 0 ? V.whiteHot : (k % 3 === 1 ? V.goldHot : V.crimsonHot);
    if (k % 4 === 0) {
      const ang = Math.atan2(tz, tx) + (rnd(seed + 200 + k) - 0.5) * 0.9;
      const len = 0.045 + 0.055 * rnd(seed + 240 + k);
      const sx = clamp(ex + Math.cos(ang) * len, -BX, BX);
      const sz = clamp(ez + Math.sin(ang) * len, 0.02, BZ_TOP);
      vfxLimb(mat, [ex, yc - 0.02, ez], [sx, yc - 0.02, sz], r * 0.95, 0.0016, 4, 'tr_spark');
    } else {
      vfxIco(mat, [r, r * 0.7, r * 1.25], [ex, yc - 0.02, ez], 1, 'tr_ember');
    }
  }
}

// ---------------------------------------------------------------------------
// Per-frame CRIT VFX
// ---------------------------------------------------------------------------

// Frame 0 — charged ready stance: aura sigil rings + rising flames + embers.
function vfxFrame0() {
  buildAuraRing(-0.02, 0.56, 0.455, 0.30, [
    [-58, 8, V.gold, 1.0], [28, 96, V.crimson, 0.95], [118, 186, V.goldHot, 0.95], [208, 252, V.crimsonHot, 0.9],
  ], 0.015, 0.012, 'a0o');
  buildAuraRing(-0.01, 0.575, 0.345, 0.29, [
    [-34, 26, V.crimsonHot, 1.0], [52, 118, V.amber, 0.95], [142, 214, V.gold, 0.95], [238, 300, V.crimson, 0.9],
  ], 0.011, 0.012, 'a0i');
  ringNodes(-0.02, 0.56, 0.455, 0.27, [-26, 62, 152, 230], 11, 0.9);
  ringNodes(-0.01, 0.575, 0.345, 0.26, [-4, 86, 178, 270], 17, 0.75);
  // aura flames behind the fighter
  wisp(V.crimson, [-0.26, 0.42], [-0.42, 0.64], [-0.36, 0.94], 0.034, 0.012, 0.25, 'w0_c1');
  wisp(V.gold, [-0.29, 0.50], [-0.41, 0.68], [-0.45, 0.86], 0.020, 0.012, 0.24, 'w0_g1');
  wisp(V.crimsonHot, [-0.10, 0.92], [-0.19, 1.06], [-0.13, 1.26], 0.032, 0.012, 0.25, 'w0_c2');
  wisp(V.goldHot, [-0.10, 0.98], [-0.15, 1.08], [-0.09, 1.19], 0.016, 0.012, 0.24, 'w0_g2');
  wisp(V.gold, [0.05, 0.98], [0.13, 1.08], [0.08, 1.25], 0.024, 0.012, 0.25, 'w0_g3');
  wisp(V.crimson, [-0.34, 0.20], [-0.50, 0.34], [-0.53, 0.60], 0.030, 0.012, 0.25, 'w0_c3');
  wisp(V.gold, [-0.38, 0.26], [-0.49, 0.38], [-0.51, 0.53], 0.016, 0.012, 0.24, 'w0_g4');
  // embers & sparks
  vfxSparkField(3.7, 14, -0.58, 0.56, 0.14, 1.18, 0.010, 0.022, -0.20,
    [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.ember], 0.34, 'f0_em', 85);
  vfxSparkField(9.1, 5, -0.24, 0.28, 0.04, 0.16, 0.009, 0.016, -0.22, [V.goldHot, V.crimsonHot, V.amber], 0.2, 'f0_ge', 90);
  // weapon edge flame + rune flare
  buildEdgeFlame(0, 0.55, false, false);
  const e = evalHeavy(0);
  const rc = hWeaponPoint(e, H_AXE_RUNE[0], H_AXE_RUNE[1]);
  vfxSparkle(rc, 0.075, -0.335, [V.goldHot, V.whiteHot, V.goldHot], 12, 'f0_sp', true);
}

// Frame 1 — max overhead windup: layered aura rings, tall flames, converging charge streaks.
function vfxFrame1() {
  buildAuraRing(-0.04, 0.56, 0.485, 0.30, [
    [-72, -16, V.goldHot, 1.0], [-4, 56, V.crimson, 0.95], [70, 128, V.gold, 0.95],
    [142, 196, V.crimsonHot, 0.95], [210, 252, V.amber, 0.9], [266, 310, V.crimson, 0.9],
  ], 0.017, 0.012, 'a1o');
  buildAuraRing(-0.02, 0.57, 0.365, 0.29, [
    [-42, 18, V.crimsonHot, 1.0], [36, 106, V.gold, 0.95], [130, 200, V.crimson, 0.95], [224, 296, V.amber, 0.9],
  ], 0.013, 0.012, 'a1i');
  buildAuraRing(-0.04, 0.56, 0.545, 0.31, [
    [-8, 34, V.amber, 0.95], [72, 110, V.crimsonHot, 0.95], [158, 196, V.goldHot, 0.95], [248, 284, V.crimson, 0.9],
  ], 0.009, 0.010, 'a1d');
  ringNodes(-0.04, 0.56, 0.485, 0.27, [-44, 36, 84, 132, 184, 232, 290], 23, 0.95);
  ringNodes(-0.02, 0.57, 0.365, 0.26, [-12, 71, 165, 260], 31, 0.8);
  // tall layered aura flames
  wisp(V.crimson, [-0.24, 0.40], [-0.48, 0.60], [-0.40, 1.00], 0.042, 0.012, 0.25, 'w1_c1');
  wisp(V.gold, [-0.28, 0.48], [-0.46, 0.66], [-0.47, 0.90], 0.024, 0.012, 0.24, 'w1_g1');
  wisp(V.goldHot, [-0.33, 0.62], [-0.42, 0.74], [-0.39, 0.88], 0.014, 0.012, 0.235, 'w1_g1b');
  wisp(V.crimson, [-0.14, 0.88], [-0.27, 1.02], [-0.20, 1.30], 0.038, 0.012, 0.25, 'w1_c2');
  wisp(V.goldHot, [-0.16, 0.94], [-0.23, 1.04], [-0.15, 1.21], 0.022, 0.012, 0.24, 'w1_g2');
  wisp(V.gold, [0.02, 0.94], [0.11, 1.08], [0.04, 1.34], 0.034, 0.012, 0.25, 'w1_g3');
  wisp(V.crimsonHot, [0.06, 0.96], [0.11, 1.06], [0.11, 1.21], 0.018, 0.012, 0.24, 'w1_c3');
  wisp(V.crimson, [-0.38, 0.18], [-0.58, 0.36], [-0.60, 0.68], 0.040, 0.012, 0.25, 'w1_c4');
  wisp(V.gold, [-0.42, 0.26], [-0.56, 0.40], [-0.56, 0.60], 0.022, 0.012, 0.24, 'w1_g4');
  wisp(V.goldHot, [-0.20, 0.10], [-0.34, 0.04], [-0.50, 0.10], 0.024, 0.012, 0.245, 'w1_g5');
  wisp(V.crimson, [0.16, 0.10], [0.26, 0.04], [0.34, 0.08], 0.020, 0.010, 0.245, 'w1_c5');
  // thin charge streaks converging into the blade
  const phase = 1 / 7;
  const e = evalHeavy(phase);
  const bc = hWeaponPoint(e, -0.10, 0.55);
  const conv = [
    [18, 0.30, 0.019, 0], [58, 0.29, 0.017, 1], [100, 0.27, 0.019, 0], [142, 0.28, 0.016, 1],
    [186, 0.24, 0.017, 0], [232, 0.26, 0.016, 1], [282, 0.27, 0.018, 0], [-32, 0.27, 0.015, 1],
  ];
  for (let i = 0; i < conv.length; i++) {
    const a = rad(conv[i][0]);
    const r0 = conv[i][1];
    const ox = clamp(bc[0] + Math.cos(a) * r0, -BX + 0.02, BX - 0.02);
    const oz = clamp(bc[1] + Math.sin(a) * r0, 0.04, BZ_TOP - 0.025);
    const tx = bc[0] + Math.cos(a) * 0.085, tz = bc[1] + Math.sin(a) * 0.085;
    vfxLimb(conv[i][3] ? V.crimsonHot : V.goldHot, [ox, -0.32, oz], [tx, -0.32, tz], conv[i][2], 0.0018, 4, 'f1_conv');
  }
  vfxSparkle(bc, 0.105, -0.345, [V.goldHot, V.whiteHot, V.goldHot], 18, 'f1_sp', true);
  // embers swirling
  vfxSparkField(11.3, 20, -0.62, 0.60, 0.16, 1.30, 0.011, 0.024, -0.22,
    [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.whiteHot], 0.36, 'f1_em', 85);
  vfxSparkField(17.9, 6, -0.26, 0.30, 0.04, 0.18, 0.010, 0.017, -0.23, [V.goldHot, V.crimsonHot, V.amber], 0.25, 'f1_ge', 90);
  buildEdgeFlame(phase, 0.92, true, true);
}

// Frame 2 — explosive launch: trail begins, aura breaks apart, push-off dust.
function vfxFrame2() {
  const phase = 2 / 7;
  const samples = critTrail(phase, CRIT_START[2]);
  if (samples) trailEmbers(samples, 8, 41.3, -0.10);
  buildAuraRing(0.0, 0.55, 0.51, 0.30, [
    [-64, -30, V.crimsonDark, 1.0], [-14, 16, V.amberDark, 0.9], [48, 86, V.goldHot, 0.95],
    [100, 128, V.crimson, 0.9], [156, 182, V.amber, 0.85], [206, 236, V.crimsonHot, 0.9],
  ], 0.019, 0.010, 'a2');
  // trailing aura wisps behind the dash
  wisp(V.crimson, [-0.26, 0.30], [-0.52, 0.42], [-0.68, 0.60], 0.040, 0.012, 0.22, 'w2_c1');
  wisp(V.gold, [-0.28, 0.52], [-0.50, 0.64], [-0.64, 0.86], 0.030, 0.012, 0.22, 'w2_g1');
  wisp(V.crimsonHot, [-0.14, 0.80], [-0.34, 0.90], [-0.46, 1.10], 0.034, 0.012, 0.22, 'w2_c2');
  wisp(V.goldHot, [0.12, 0.86], [0.02, 0.98], [-0.10, 1.16], 0.026, 0.012, 0.22, 'w2_g2');
  // push-off dust, sparks and pebbles at the rear foot
  vfxBlob(V.dust, [0.085, 0.055, 0.060], [-0.27, -0.22, 0.050], [0, 0.3, 0.3], 1, 'f2_d1');
  vfxBlob(V.dust, [0.062, 0.045, 0.048], [-0.36, -0.18, 0.036], [0, 0.8, 0.2], 1, 'f2_d2');
  vfxBlob(V.dustDark, [0.052, 0.040, 0.042], [-0.17, -0.19, 0.040], [0, 1.2, 0.1], 1, 'f2_d3');
  const push = [[150, 0.19, 0.015, 0], [167, 0.24, 0.017, 1], [184, 0.21, 0.015, 0], [199, 0.16, 0.013, 1]];
  for (let i = 0; i < push.length; i++) {
    const a = rad(push[i][0]);
    vfxLimb(push[i][3] ? V.crimsonHot : V.amberHot, [-0.24, 0.07, 0.07],
      [clamp(-0.24 + Math.cos(a) * push[i][1], -BX, BX), 0.07, 0.07 + Math.sin(a) * push[i][1] * 0.85], push[i][2], 0.002, 4, 'f2_push');
  }
  const peb = [[-0.33, 0.14, 0.020], [-0.40, 0.22, 0.017], [-0.28, 0.26, 0.015]];
  for (let i = 0; i < peb.length; i++) {
    vfxBlob(V.debris, [peb[i][2] * 1.2, peb[i][2] * 0.9, peb[i][2]], [peb[i][0], -0.25, peb[i][1]], [rnd(i + 1.2) * 3, rnd(i + 4.5) * 3, 0], 1, 'f2_peb');
  }
  vfxSparkField(23.1, 12, -0.50, 0.55, 0.18, 1.25, 0.010, 0.022, -0.20, [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson], 0.40, 'f2_em', 80);
  buildEdgeFlame(phase, 1.0, true, true);
}

// Frame 3 — peak sweep: colossal crescent to upper-right, blade flash + sparks.
function vfxFrame3() {
  const phase = 3 / 7;
  const samples = critTrail(phase, CRIT_START[3]);
  if (samples) trailEmbers(samples, 12, 51.7, -0.10);
  wisp(V.crimson, [-0.10, 0.40], [-0.34, 0.50], [-0.50, 0.70], 0.032, 0.012, 0.22, 'w3_c1');
  wisp(V.goldHot, [-0.14, 0.58], [-0.32, 0.66], [-0.44, 0.82], 0.022, 0.012, 0.22, 'w3_g1');
  wisp(V.crimsonHot, [-0.06, 0.78], [-0.24, 0.86], [-0.36, 1.02], 0.026, 0.012, 0.22, 'w3_c2');
  const e = evalHeavy(phase);
  const edge = hWeaponPoint(e, H_AXE_EDGE[0], H_AXE_EDGE[1]);
  vfxSparkle(edge, 0.23, -0.36, [V.goldHot, V.whiteHot, V.gold], 8, 'f3_sp', true);
  const sp3 = [[-30, 0.16, 0.016, 0], [10, 0.20, 0.018, 1], [48, 0.17, 0.016, 0], [80, 0.15, 0.014, 1], [-70, 0.13, 0.014, 0]];
  for (let i = 0; i < sp3.length; i++) {
    const a = rad(sp3[i][0]);
    const tx = clamp(edge[0] + Math.cos(a) * sp3[i][1], -BX, BX);
    const tz = clamp(edge[1] + Math.sin(a) * sp3[i][1], 0.02, BZ_TOP);
    vfxLimb(sp3[i][3] ? V.crimsonHot : V.amberHot, [edge[0] + Math.cos(a) * 0.05, -0.36, edge[1] + Math.sin(a) * 0.05], [tx, -0.36, tz], sp3[i][2], 0.0018, 4, 'f3_ray');
  }
  vfxSparkField(33.3, 12, -0.30, 0.70, 0.20, 1.30, 0.010, 0.022, -0.20, [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.whiteHot], 0.45, 'f3_em', 70);
  buildEdgeFlame(phase, 1.0, true, true);
}

// Frame 4 — descending strike: full crescent, star flare, pre-impact ground glow.
function vfxFrame4() {
  const phase = 4 / 7;
  const samples = critTrail(phase, CRIT_START[4]);
  if (samples) trailEmbers(samples, 13, 61.9, -0.10);
  wisp(V.crimson, [-0.04, 0.40], [-0.28, 0.50], [-0.44, 0.68], 0.030, 0.012, 0.22, 'w4_c1');
  wisp(V.goldHot, [-0.08, 0.60], [-0.26, 0.68], [-0.38, 0.84], 0.022, 0.012, 0.22, 'w4_g1');
  const e = evalHeavy(phase);
  const edge = hWeaponPoint(e, H_AXE_EDGE[0], H_AXE_EDGE[1]);
  vfxSparkle(edge, 0.26, -0.36, [V.goldHot, V.whiteHot, V.gold], 14, 'f4_sp', true);
  // pre-impact ground glow under the incoming blade
  const gx = 0.43, gz = 0.035;
  vfxIco(V.amberHot, [0.075, 0.05, 0.030], [gx, -0.24, gz + 0.01], 1, 'f4_gc');
  vfxIco(V.whiteHot, [0.038, 0.035, 0.018], [gx, -0.27, gz + 0.01], 1, 'f4_gc2');
  for (let i = 0; i < 5; i++) {
    const a = rad(18 + i * 34);
    vfxLimb(i % 2 ? V.goldHot : V.crimsonHot, [gx + Math.cos(a) * 0.04, -0.31, gz + 0.02],
      [clamp(gx + Math.cos(a) * 0.16, 0.1, BX), -0.31, gz + 0.02 + Math.sin(a) * 0.15], 0.016, 0.002, 4, 'f4_gray');
  }
  const sp4 = [[20, 0.16, 0.016, 0], [55, 0.19, 0.018, 1], [90, 0.17, 0.016, 0], [135, 0.15, 0.014, 1], [165, 0.14, 0.014, 0]];
  for (let i = 0; i < sp4.length; i++) {
    const a = rad(sp4[i][0]);
    vfxLimb(sp4[i][3] ? V.crimsonHot : V.amberHot, [edge[0] + Math.cos(a) * 0.05, -0.36, edge[1] + Math.sin(a) * 0.05],
      [clamp(edge[0] + Math.cos(a) * sp4[i][1], -BX, BX), -0.36, clamp(edge[1] + Math.sin(a) * sp4[i][1], 0.02, BZ_TOP)], sp4[i][2], 0.0018, 4, 'f4_ray');
  }
  vfxSparkField(43.7, 14, -0.25, 0.70, 0.15, 1.25, 0.010, 0.022, -0.20, [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.whiteHot], 0.42, 'f4_em', 75);
  buildEdgeFlame(phase, 1.0, true, true);
}

// Frame 5 — IMPACT: ground-shatter starburst, leaning core blaze, shock rings, debris.
// Tall burst elements are kept right of the lunging fighter's head (x <= 0.52, z 0.62-0.98)
// so the face stays readable; ring arcs stay above the ground line and inside x <= 0.775.
function vfxFrame5() {
  const phase = 5 / 7;
  const samples = critTrail(phase, CRIT_START[5]);
  if (samples) trailEmbers(samples, 10, 71.3, -0.10);
  const cx = 0.40, cz = 0.04;

  // back layer of burst (behind the blade: y = -0.10)
  const back = [[102, 0.46, 0.034, V.amber], [70, 0.58, 0.036, V.crimson], [140, 0.38, 0.030, V.amberDark], [30, 0.30, 0.028, V.crimsonHot]];
  for (let i = 0; i < back.length; i++) {
    const a = rad(back[i][0]);
    vfxLimb(back[i][3], [cx, -0.10, cz + 0.02],
      [clamp(cx + Math.cos(a) * back[i][1], -BX, BX), -0.10, clamp(cz + 0.02 + Math.sin(a) * back[i][1], 0.0, BZ_TOP)], back[i][2], 0.002, 4, 'f5_back');
  }

  // main starburst (front layer: y ~ -0.30) — tall spikes fan up-right past the face
  const spikes = [
    [70, 0.86, 0.056, V.goldHot], [78, 0.70, 0.048, V.crimsonHot], [60, 0.60, 0.048, V.amberHot],
    [86, 0.54, 0.044, V.gold], [46, 0.44, 0.038, V.amber], [100, 0.50, 0.042, V.goldHot],
    [118, 0.52, 0.040, V.crimson], [138, 0.42, 0.036, V.goldHot], [162, 0.30, 0.030, V.crimsonHot],
    [14, 0.30, 0.030, V.amberHot], [2, 0.28, 0.026, V.gold],
  ];
  for (let i = 0; i < spikes.length; i++) {
    const sp = spikes[i];
    const a = rad(sp[0]);
    const yy = -0.30 + (i % 2 ? 0.022 : -0.018);
    vfxLimb(sp[3], [cx + Math.cos(a) * 0.03, yy, cz + 0.025 + Math.sin(a) * 0.03],
      [clamp(cx + Math.cos(a) * sp[1], -BX, BX), yy, clamp(cz + 0.02 + Math.sin(a) * sp[1], -0.02, BZ_TOP - 0.02)], sp[2], 0.002, 4, 'f5_spike');
  }
  const rays = [[36, 0.30, 0.016, 1], [65, 0.32, 0.016, 0], [74, 0.30, 0.015, 1], [82, 0.28, 0.015, 0], [93, 0.26, 0.016, 1],
    [110, 0.28, 0.016, 0], [127, 0.26, 0.015, 1], [150, 0.24, 0.015, 0], [172, 0.20, 0.014, 1], [8, 0.22, 0.014, 0]];
  for (let i = 0; i < rays.length; i++) {
    const a = rad(rays[i][0]);
    vfxLimb(rays[i][3] ? V.crimsonHot : V.amberHot, [cx + Math.cos(a) * 0.04, -0.325, cz + 0.03 + Math.sin(a) * 0.04],
      [clamp(cx + Math.cos(a) * rays[i][1], -BX, BX), -0.325, clamp(cz + 0.03 + Math.sin(a) * rays[i][1], 0.0, BZ_TOP - 0.02)], rays[i][2], 0.002, 4, 'f5_ray');
  }

  // leaning core blaze (crimson flanks + gold body + white-hot heart), kept below the chin
  vfxLimb(V.crimsonHot, [cx - 0.03, -0.07, 0.03], [cx + 0.02, -0.07, 0.58], 0.046, 0.002, 5, 'f5_colA');
  vfxLimb(V.crimsonHot, [cx + 0.02, -0.07, 0.03], [cx + 0.12, -0.07, 0.48], 0.042, 0.002, 5, 'f5_colB');
  vfxLimb(V.goldHot, [cx, -0.14, 0.035], [cx + 0.08, -0.14, 0.56], 0.078, 0.003, 6, 'f5_colG');
  vfxLimb(V.whiteHot, [cx, -0.19, 0.035], [cx + 0.05, -0.19, 0.42], 0.046, 0.002, 5, 'f5_colW');
  vfxBlob(V.crimsonHot, [0.155, 0.06, 0.130], [cx, -0.045, 0.12], null, 2, 'f5_coreR');
  vfxBlob(V.goldHot, [0.100, 0.08, 0.092], [cx + 0.005, -0.21, 0.115], null, 2, 'f5_coreG');
  vfxBlob(V.whiteHot, [0.052, 0.052, 0.050], [cx + 0.005, -0.265, 0.11], null, 2, 'f5_coreW');
  vfxSparkle([cx + 0.01, 0.135], 0.24, -0.39, [V.whiteHot, V.goldHot, V.spark], 0, 'f5_star', true);

  // shock rings in front of the burst (upper half only, stay above ground)
  buildAuraRing(cx - 0.01, 0.055, 0.250, -0.365, [
    [10, 60, V.goldHot, 1.0], [72, 128, V.gold, 0.95], [140, 186, V.crimsonHot, 0.95],
  ], 0.023, 0.010, 'f5_r1');
  buildAuraRing(0.385, 0.06, 0.365, -0.36, [
    [36, 74, V.crimsonHot, 0.95], [86, 128, V.goldHot, 1.0], [140, 180, V.crimson, 0.9],
  ], 0.017, 0.010, 'f5_r2');
  buildAuraRing(0.375, 0.065, 0.470, -0.355, [
    [52, 80, V.gold, 0.9], [92, 118, V.crimsonHot, 0.9],
  ], 0.012, 0.009, 'f5_r3');

  // ground shock streaks (front, y = -0.33)
  vfxLimb(V.goldHot, [cx + 0.02, -0.33, 0.055], [0.766, -0.33, 0.038], 0.040, 0.002, 4, 'f5_gr');
  vfxLimb(V.crimsonHot, [cx + 0.02, -0.335, 0.088], [0.735, -0.335, 0.098], 0.024, 0.002, 4, 'f5_gr2');
  vfxLimb(V.gold, [cx - 0.02, -0.33, 0.050], [0.045, -0.33, 0.028], 0.044, 0.002, 4, 'f5_gl');
  vfxLimb(V.crimson, [cx - 0.02, -0.338, 0.082], [0.11, -0.338, 0.082], 0.026, 0.002, 4, 'f5_gl2');
  // glowing ground fissures radiating from impact (front of the dust, y = -0.345)
  const cracks = [[0.11, 0.008, 0.020, 0], [0.71, 0.010, 0.018, 0], [0.24, 0.030, 0.014, 1], [0.60, 0.038, 0.015, 1], [0.05, 0.022, 0.013, 0], [0.735, 0.026, 0.012, 1]];
  for (let i = 0; i < cracks.length; i++) {
    vfxLimb(cracks[i][3] ? V.crimsonHot : V.amberHot, [cx + (cracks[i][0] - cx) * 0.10, -0.345, cz + cracks[i][1] * 0.5],
      [clamp(cracks[i][0], 0.03, 0.755), -0.345, Math.max(0.012, cz + cracks[i][1])], cracks[i][2], 0.002, 4, 'f5_crack');
  }

  // flying rocks / debris (kept below / beside the head)
  const rocks = [
    [0.17, 0.15, 0.052, 1], [0.08, 0.36, 0.038, 0], [0.23, 0.58, 0.040, 0], [0.08, 0.68, 0.028, 1],
    [0.62, 0.16, 0.044, 1], [0.71, 0.34, 0.038, 0], [0.735, 0.52, 0.030, 1], [0.63, 0.68, 0.026, 0],
    [0.21, 0.74, 0.026, 0], [0.70, 0.86, 0.024, 1], [0.19, 0.24, 0.030, 0], [0.73, 0.19, 0.024, 0],
    [0.12, 0.48, 0.026, 0], [0.50, 0.74, 0.022, 1],
  ];
  for (let i = 0; i < rocks.length; i++) {
    const rk = rocks[i];
    const yy = -0.22 + 0.30 * rnd(81.3 + i * 1.9);
    const s = rk[2];
    vfxBlob(rk[3] ? V.debrisHot : V.debris, [s * (0.9 + 0.35 * rnd(90 + i)), s * 0.8, s * (0.8 + 0.45 * rnd(110 + i))],
      [rk[0], yy, rk[1]], [rnd(i * 3.3 + 1) * 3.1, rnd(i * 5.1 + 2) * 3.1, rnd(i * 7.7 + 3) * 3.1], 1, 'f5_rock');
    if (i % 3 === 0) {
      const dx = cx - rk[0], dz = (cz + 0.04) - rk[1];
      const dl = Math.hypot(dx, dz) || 1;
      vfxLimb(V.amberDark, [rk[0] - dx / dl * 0.02, yy - 0.01, rk[1] - dz / dl * 0.02], [rk[0] + dx / dl * 0.10, yy - 0.01, rk[1] + dz / dl * 0.10], s * 0.40, 0.0018, 4, 'f5_rtail');
    }
  }
  // ground dust billows rolling out along the floor (front layer: y = -0.30)
  const puffs = [[-0.02, 0.046, 0.068, 0.030], [0.09, 0.050, 0.070, 0.032], [0.235, 0.060, 0.078, 0.036], [0.56, 0.056, 0.076, 0.034],
    [0.66, 0.046, 0.062, 0.030], [0.718, 0.028, 0.038, 0.024]];
  for (let i = 0; i < puffs.length; i++) {
    const pf = puffs[i];
    vfxBlob(i % 2 ? V.dust : V.dustDark, [pf[2] * 1.2, 0.05, pf[1]], [pf[0], -0.295, pf[3]], [0, 0.35 * i, 0], 1, 'f5_puff');
  }
  // radial embers & sparks
  vfxSparkField(83.1, 22, -0.14, 0.72, 0.12, 1.10, 0.010, 0.024, -0.30, [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.whiteHot, V.ember], 0.45, 'f5_em', 80);
  buildEdgeFlame(phase, 0.85, true, true);
}

// Frame 6 — aftermath: heavy recovery, fading burst, expanding rings, smoking embers.
function vfxFrame6() {
  const phase = 6 / 7;
  const cx = 0.42, cz = 0.04;
  const spikes = [[91, 0.42, 0.034, V.amberDark], [104, 0.36, 0.030, V.crimson], [76, 0.34, 0.030, V.amber], [126, 0.28, 0.026, V.amberDark],
    [58, 0.26, 0.026, V.crimsonHot], [144, 0.22, 0.022, V.crimson], [28, 0.18, 0.020, V.amberDark], [166, 0.18, 0.018, V.amberDark]];
  for (let i = 0; i < spikes.length; i++) {
    const sp = spikes[i];
    const a = rad(sp[0]);
    const yy = -0.28 + (i % 2 ? 0.02 : -0.015);
    vfxLimb(sp[3], [cx, yy, cz + 0.02], [clamp(cx + Math.cos(a) * sp[1], -BX, BX), yy, cz + 0.02 + Math.sin(a) * sp[1]], sp[2], 0.002, 4, 'f6_spike');
  }
  vfxLimb(V.amber, [cx, -0.13, 0.035], [cx, -0.13, 0.36], 0.045, 0.002, 5, 'f6_col');
  vfxLimb(V.crimson, [cx - 0.05, -0.08, 0.035], [cx - 0.08, -0.08, 0.28], 0.030, 0.002, 4, 'f6_colL');
  vfxBlob(V.crimsonHot, [0.10, 0.045, 0.085], [cx, -0.06, 0.09], null, 2, 'f6_coreR');
  vfxBlob(V.amberHot, [0.060, 0.05, 0.055], [cx, -0.20, 0.085], null, 2, 'f6_coreG');
  vfxBlob(V.goldHot, [0.030, 0.03, 0.032], [cx, -0.245, 0.08], null, 1, 'f6_coreW');
  // expanded fading shock arcs
  buildAuraRing(0.40, 0.075, 0.345, -0.27, [[66, 148, V.crimsonDark, 1.0], [160, 184, V.amberDark, 0.9]], 0.011, 0.009, 'f6_r1');
  buildAuraRing(0.40, 0.075, 0.455, -0.265, [[80, 112, V.amberDark, 0.95], [122, 152, V.crimson, 0.9]], 0.009, 0.009, 'f6_r2');
  buildAuraRing(0.40, 0.075, 0.245, -0.275, [[20, 60, V.amber, 0.9], [150, 180, V.amberDark, 0.9]], 0.010, 0.008, 'f6_r3');
  // ground glow streaks & cracks
  vfxLimb(V.amberDark, [cx - 0.02, -0.31, 0.04], [0.14, -0.31, 0.025], 0.028, 0.002, 4, 'f6_gl');
  vfxLimb(V.amberDark, [cx + 0.03, -0.31, 0.04], [0.70, -0.31, 0.028], 0.026, 0.002, 4, 'f6_gr');
  vfxLimb(V.crimsonDark, [cx, -0.305, 0.065], [0.20, -0.305, 0.06], 0.014, 0.002, 4, 'f6_gl2');
  // smoke / ember wisps rising from the crater
  wisp(V.smoke, [0.38, 0.10], [0.34, 0.38], [0.44, 0.64], 0.050, 0.014, 0.04, 'f6_s1');
  wisp(V.smoke, [0.50, 0.10], [0.60, 0.34], [0.56, 0.56], 0.042, 0.014, 0.03, 'f6_s2');
  wisp(V.crimsonDark, [0.30, 0.12], [0.22, 0.34], [0.28, 0.52], 0.032, 0.014, 0.05, 'f6_s3');
  wisp(V.crimson, [0.42, 0.12], [0.40, 0.40], [0.46, 0.70], 0.026, 0.012, 0.06, 'f6_s4');
  // falling / settled debris
  const rocks = [[0.19, 0.075, 0.040, 1], [0.33, 0.055, 0.034, 0], [0.56, 0.060, 0.036, 1], [0.67, 0.050, 0.028, 0],
    [0.13, 0.20, 0.026, 0], [0.66, 0.19, 0.026, 1], [0.28, 0.30, 0.024, 0], [0.72, 0.11, 0.022, 0], [0.47, 0.24, 0.022, 1]];
  for (let i = 0; i < rocks.length; i++) {
    const rk = rocks[i];
    const yy = -0.20 + 0.26 * rnd(121.7 + i * 2.3);
    const s = rk[2];
    vfxBlob(rk[3] ? V.debrisHot : V.debris, [s * (0.9 + 0.35 * rnd(130 + i)), s * 0.8, s * (0.8 + 0.45 * rnd(150 + i))],
      [rk[0], yy, rk[1]], [rnd(i * 4.1 + 5) * 3.1, rnd(i * 6.3 + 6) * 3.1, rnd(i * 8.9 + 7) * 3.1], 1, 'f6_rock');
  }
  // settling dust
  const puffs = [[0.09, 0.046, 0.060], [0.25, 0.040, 0.055], [0.40, 0.050, 0.062], [0.56, 0.042, 0.056], [0.66, 0.034, 0.044], [0.72, 0.024, 0.032]];
  for (let i = 0; i < puffs.length; i++) {
    const pf = puffs[i];
    vfxBlob(i % 2 ? V.dustDark : V.dust, [pf[2] * 1.25, pf[1], pf[2] * 0.9], [pf[0], -0.15, pf[1] * 0.5 + 0.012], [0, 0.4 * i, 0], 1, 'f6_puff');
  }
  // lingering embers
  vfxSparkField(93.7, 18, -0.25, 0.72, 0.14, 1.08, 0.009, 0.020, -0.22, [V.goldHot, V.gold, V.amber, V.crimsonHot, V.crimson, V.ember], 0.36, 'f6_em', 85);
  buildEdgeFlame(phase, 0.55, false, false);
}

// Frame 7 — clean recovery: near frame 0 pose, a few drifting embers only.
function vfxFrame7() {
  vfxSparkField(7.3, 7, -0.42, 0.36, 0.42, 1.20, 0.008, 0.015, -0.18, [V.gold, V.goldHot, V.amber, V.crimsonHot], 0.25, 'f7_em', 88);
  vfxSparkField(13.9, 3, -0.20, 0.30, 0.06, 0.20, 0.007, 0.012, -0.20, [V.amber, V.crimsonHot, V.gold], 0.15, 'f7_ge', 90);
  buildEdgeFlame(0, 0.30, false, false);
}

const VFX_FRAMES = [vfxFrame0, vfxFrame1, vfxFrame2, vfxFrame3, vfxFrame4, vfxFrame5, vfxFrame6, vfxFrame7];

// ===========================================================================
// Render driver
// ===========================================================================

async function renderCrit() {
  await resetScene();
  setupStage();
  rig = buildCritRig();
  const frames = [];
  for (let i = 0; i < 8; i++) {
    const phase = i / 7;
    const ev = evalHeavy(phase);
    applyRig(rig, ev);
    clearVfx();
    VFX_FRAMES[i]();
    C.view_layer.update();
    const path = `${FRAME_DIR}/crit_heavy_${i}.png`;
    await ba.render.frame({ path });
    frames.push(path);
  }
  return frames;
}

const critFrames = await renderCrit();
const critSheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_crit_heavy.png`,
  images: critFrames,
  cols: 4,
  tile_width: 320,
  tile_height: 320,
  label_position: 'none',
});

return {
  frames: critFrames,
  sheet: critSheet.path || `${QA_DIR}/sheet_anim_crit_heavy.png`,
  frames_dir: FRAME_DIR,
};
