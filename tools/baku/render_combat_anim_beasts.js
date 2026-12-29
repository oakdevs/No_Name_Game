// Baku Psychoscript: 3D-rendered 2D flipbook combat animation strips for the
// side-view CombatAnimationScreen. Owns two styles:
//   - "heavy": big red/bronze barbarian brute with fur mantle, horned iron helm
//              and a massive two-handed greataxe (slow overhead smash + gold/amber
//              impact arc and ground flare).
//   - "claw":  lean green/amber werewolf-like beast-warrior (hunched, fur/leather,
//              clawed gauntlets, bushy tail) doing a crouched pounce/rend with four
//              parallel glowing amber-green claw trails and landing recovery.
//
// LOCKED ASSET CONTRACT (each output strip):
//   - ONE horizontal RGBA PNG strip, 8 frames left-to-right, each cell 320x320 px
//     => strip 2560x320 px, transparent background (EEVEE film_transparent, RGBA 8-bit).
//   - Character faces screen-RIGHT (+X world). Fixed orthographic side camera for
//     every frame/style: location [0,-6,0.68], target [0,0,0.68], ortho_scale 1.7.
//     Ground z=0 maps to y=288 px, x=0 maps to x=160 px (identical anchor everywhere).
//   - 8 frames cover phase 0.0 -> 1.0 (phase = frameIdx / 7):
//       frames 0-1 (1-2): anticipation / windup
//       frames 2-5 (3-6): active strike with 3D emissive trail / VFX meshes
//       frames 6-7 (7-8): recovery
//   - Full body + weapon + VFX stay inside 320x320 with >= 4 px transparent margin.
//
// ANCHOR / SCALE / TIMING NOTES:
//   - Frame i (0..7) is rendered at phase = i / 7.  Keys are interpolated with
//     smoothstep between the 8 per-frame values, and weapon/claw trails are sampled
//     from that same pose function so they always match the rendered motion.
//   - Both rigs keep their root at world origin (feet on z = 0 -> y = 288 px); style
//     "claw" applies a uniform 1.10 scale on the root empty about z = 0 (feet stay on
//     the ground line, ready-pose body height ~196 px).
//   - Root X translation stays small so the cell anchor never drifts far: heavy
//     stays within [-0.06, +0.02] world units (~11 px); claw within [-0.05, +0.085]
//     world units (~16 px) and returns to ~0 on the final recovery frame.
//
// RUN (render both styles, 8 frames each + QA sheets):
//   mkdir -p /tmp/baku_canim_beasts /tmp/baku_qa
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-canim-beasts script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_combat_anim_beasts.js
//
// ASSEMBLE (ImageMagick: appends frames into the strips + dark-bg QA preview):
//   tools/baku/assemble_combat_anim_beasts.sh
//   (equivalent manual commands:)
//   magick /tmp/baku_canim_beasts/heavy_0.png /tmp/baku_canim_beasts/heavy_1.png \
//     /tmp/baku_canim_beasts/heavy_2.png /tmp/baku_canim_beasts/heavy_3.png \
//     /tmp/baku_canim_beasts/heavy_4.png /tmp/baku_canim_beasts/heavy_5.png \
//     /tmp/baku_canim_beasts/heavy_6.png /tmp/baku_canim_beasts/heavy_7.png \
//     +append assets/animations/combat/heavy.png
//   magick /tmp/baku_canim_beasts/claw_0.png /tmp/baku_canim_beasts/claw_1.png \
//     /tmp/baku_canim_beasts/claw_2.png /tmp/baku_canim_beasts/claw_3.png \
//     /tmp/baku_canim_beasts/claw_4.png /tmp/baku_canim_beasts/claw_5.png \
//     /tmp/baku_canim_beasts/claw_6.png /tmp/baku_canim_beasts/claw_7.png \
//     +append assets/animations/combat/claw.png
//
// OUTPUTS:
//   assets/animations/combat/heavy.png  (2560x320 RGBA)
//   assets/animations/combat/claw.png   (2560x320 RGBA)
//   /tmp/baku_qa/sheet_anim_heavy.png   (4x2 contact sheet of heavy frames)
//   /tmp/baku_qa/sheet_anim_claw.png    (4x2 contact sheet of claw frames)
//   /tmp/baku_qa/preview_anim_beasts.png (dark-backdrop preview, from the assemble script)
//   /tmp/baku_canim_beasts/<style>_<0..7>.png (individual 320x320 frames)
//
// Renderer: EEVEE, 32 TAA samples, transparent film, 320x320, AgX + Medium High
// Contrast, warm key + cool rim + cool fill + subtle warm front bounce, no ground
// plane.  All trails / impact spikes / dust are real low-poly 3D meshes built per
// frame from primitives and swept ribs in world space (no 2D overlays/imports).

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const FRAME_DIR = '/tmp/baku_canim_beasts';
const QA_DIR = '/tmp/baku_qa';

const CAM_LOC = [0, -6, 0.68];
const CAM_TARGET = [0, 0, 0.68];
const ORTHO_SCALE = 1.7;

// ---------------------------------------------------------------------------
// Small math helpers
// ---------------------------------------------------------------------------

let parts = [];
let curJoint = null;
let vfxObjs = [];
let rigHeavy = null;
let rigClaw = null;
let V = null;

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const rad = (d) => (d * Math.PI) / 180;
const smoothstep = (t) => t * t * (3 - 2 * t);
const rnd = (seed) => {
  const t = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return t - Math.floor(t);
};

// 2D rotation in sagittal (y,z): y = forward-negative(right on screen), z = up.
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
// bend 'A': first joint rotated by -alpha, second by +beta.
// bend 'B': first joint rotated by +alpha, second by -beta.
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
  rigHeavy = null;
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

function makeVfxMats() {
  // Tuned for AgX Medium High Contrast (higher strengths desaturate to pale peach).
  V = {
    goldHot: makeEmit('vGoldHot', '#ffe27a', 1.25),
    gold: makeEmit('vGold', '#ffb21a', 0.92),
    amber: makeEmit('vAmber', '#ff7f10', 0.78),
    amberDark: makeEmit('vAmberDark', '#df5608', 0.60),
    amberHot: makeEmit('vAmberHot', '#ffdc5e', 1.28),
    amberMid: makeEmit('vAmberMid', '#ff8c0e', 0.80),
    limeHot: makeEmit('vLimeHot', '#d2ff66', 1.28),
    lime: makeEmit('vLime', '#72ff2e', 0.78),
    limeDark: makeEmit('vLimeDark', '#3f9a20', 0.55),
    spark: makeEmit('vSpark', '#fff2a8', 1.45),
    dust: makeMat('vDust', '#7a6248', 0.92, 0.0, '#3a2410', 0.12),
    debris: makeMat('vDebris', '#4a3a2c', 0.88, 0.0),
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

// Closed ribbon strip. centers: [[x,y,z]...], halfWidths: [...], widthDirs const or array.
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

// Generic skeleton applier. ev.armX.sh / ev.legX.a1 are stored already relative
// to their parent chain; see eval functions.
function applyRig(rig, ev) {
  rig.root.location = [ev.rootX, 0, 0];
  rig.hips.location = [0, ev.hipY, ev.hipZ];
  rig.hips.rotation_euler = [ev.pelvis, 0, 0];
  rig.spine.rotation_euler = [ev.torso, 0, 0];
  rig.head.rotation_euler = [ev.head, 0, 0];
  if (rig.jaw) rig.jaw.rotation_euler = [ev.jaw || 0, 0, 0];
  if (rig.cape) rig.cape.rotation_euler = [ev.cape || 0, 0, 0];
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
// Stage (camera / lights / EEVEE render settings)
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
// STYLE 1: HEAVY — red/bronze brute, fur mantle, horned iron helm, greataxe
// ===========================================================================

const HK = {
  rootX: [0.0, -0.03, -0.02, -0.05, -0.06, 0.005, 0.0, 0.005],
  hipY: [0.015, 0.07, 0.0, -0.01, -0.02, -0.07, -0.06, 0.0],
  hipZ: [0.425, 0.395, 0.43, 0.42, 0.415, 0.37, 0.385, 0.43],
  pelvis: [6, -6, 2, 6, 8, 10, 9, 6],
  torso: [10, -18, 2, 14, 14, 10, 11, 10],
  head: [-5, 8, 2, -4, -8, -10, -8, -5],
  cape: [10, 22, 16, 10, 6, -6, -2, 8],
  footRy: [0.13, 0.16, 0.14, 0.15, 0.14, 0.15, 0.15, 0.13],
  footRz: [0.05, 0.05, 0.085, 0.12, 0.125, 0.135, 0.12, 0.055],
  footRp: [0, 0, 0.25, 0.5, 0.55, 0.62, 0.5, 0.05],
  footLy: [-0.13, -0.14, -0.15, -0.16, -0.18, -0.21, -0.20, -0.14],
  footLz: [0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05],
  footLp: [0, 0, 0, 0, 0, 0, 0, 0],
  handY: [-0.25, 0.05, -0.08, -0.08, -0.18, -0.41, -0.40, -0.24],
  handZ: [0.62, 0.84, 0.90, 0.88, 0.82, 0.69, 0.69, 0.66],
  axeDeg: [18, -60, 46, 82, 118, 157, 153, 22],
  bendR: ['B', 'B', 'A', 'A', 'A', 'B', 'B', 'B'],
};

const H_ARM_L1 = 0.185;
const H_ARM_L2 = 0.185;
const H_LEG_L1 = 0.225;
const H_LEG_L2 = 0.185;
const H_SHOULDER = [0.0, 0.265]; // spine-local (y, z), x = +-0.255
const H_SPINE_OFF = [0.0, 0.05];

// Axe blade reference points in weapon-local (y,z) (handle along +Z):
const H_AXE_EDGE = [-0.345, 0.52];   // middle of the cutting edge (trail outer)
const H_AXE_INNER = [-0.20, 0.28];   // inner trail anchor (near grip side)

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

function hWeaponPoint(e, yl, zl) {
  const d = xf2(e.axe, yl, zl);
  return [e.rootX - (e.handRy + d[0]), e.handRz + d[1]];
}

function buildHeavyRig() {
  const rig = {};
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
  M.cloth = makeMat('hCloth', '#8e211c', 0.8, 0.0);
  M.bone = makeMat('hBone', '#e6d5ad', 0.48, 0.0);
  M.wood = makeMat('hWood', '#4a3020', 0.72, 0.0);
  M.steel = makeMat('hSteel', '#cfd8e2', 0.22, 0.92);
  M.blade = makeMat('hBlade', '#737b86', 0.34, 0.86);
  M.grip = makeMat('hGrip', '#2a1c13', 0.86, 0.0);
  M.eye = makeEmit('hEye', '#ffbe3a', 1.5);
  M.rune = makeEmit('hRune', '#ff9a28', 1.25);

  addJoint(rig, 'root', null, [0, 0, 0]);
  rig.root.rotation_euler = [0, 0, Math.PI / 2];

  addJoint(rig, 'hips', rig.root, [0, 0, 0.46]);
  curJoint = rig.hips;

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
  addJoint(rig, 'spine', rig.hips, [0, 0, 0.05]);
  curJoint = rig.spine;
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
  icoAt(M.rune, [0.03, 0.02, 0.03], [0, -0.22, 0.16], null, 1, 'h_medallion_rune');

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
  addJoint(rig, 'cape', rig.spine, [0, 0.15, 0.255]);
  curJoint = rig.cape;
  // chunky fur pelt slab hanging down the back, visible in side silhouette (sagittal polygon, depth along X)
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
  addJoint(rig, 'head', rig.spine, [0, -0.01, 0.335]);
  curJoint = rig.head;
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
  icoAt(M.eye, [0.026, 0.015, 0.017], [-0.05, -0.12, 0.1], null, 1, 'h_eyeR');
  icoAt(M.eye, [0.026, 0.015, 0.017], [0.05, -0.12, 0.1], null, 1, 'h_eyeL');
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
    addJoint(rig, 'arm' + side, rig.spine, [sx * 0.255, 0.0, 0.265]);
    curJoint = rig['arm' + side];
    limb(M.skin, [0, 0, 0.012], [0, 0, -0.185], 0.084, 0.068, 8, 'h_uarm' + side);
    limb(M.ironDark, [0, 0, -0.07], [0, 0, -0.105], 0.086, 0.082, 8, 'h_uarm_band' + side);
    limb(M.furHi, [0, 0, -0.125], [0, 0, -0.175], 0.08, 0.076, 7, 'h_uarm_fur' + side);

    addJoint(rig, 'elbow' + side, rig['arm' + side], [0, 0, -0.185]);
    curJoint = rig['elbow' + side];
    icoAt(M.skinDark, [0.07, 0.07, 0.07], [0, 0, 0], null, 1, 'h_elbow' + side);
    limb(M.skin, [0, 0, 0.0], [0, 0, -0.185], 0.07, 0.058, 8, 'h_farm' + side);
    limb(M.iron, [0, 0, -0.05], [0, 0, -0.16], 0.08, 0.07, 8, 'h_bracer' + side);
    limb(M.bronze, [0, 0, -0.045], [0, 0, -0.066], 0.084, 0.084, 8, 'h_bracer_top' + side);
    limb(M.bronze, [0, 0, -0.145], [0, 0, -0.166], 0.074, 0.074, 8, 'h_bracer_bot' + side);
    limb(M.furHi, [0, 0.04, -0.02], [0, 0.12, -0.075], 0.045, 0.01, 5, 'h_elbow_tuft' + side);
    icoAt(M.bronze, [0.02, 0.02, 0.022], [-sx * 0.076, 0.0, -0.105], null, 1, 'h_bracer_stud' + side);

    addJoint(rig, 'wrist' + side, rig['elbow' + side], [0, 0, -0.185]);
    curJoint = rig['wrist' + side];
    icoAt(M.skin, [0.064, 0.074, 0.066], [0, 0, -0.005], null, 2, 'h_fist' + side);
    for (let k = 0; k < 4; k++) {
      boxAt(M.skinDark, [0.045, 0.105, 0.027], [-sx * 0.044, -0.004, -0.045 + k * 0.032], null, 0.008, 'h_finger' + side);
    }
  };
  buildArm('R');
  buildArm('L');

  // ---- weapon: massive two-handed greataxe on near wrist (wristR) ----
  curJoint = rig.wristR;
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
  // back spike
  extrudeYZ(M.blade, [
    [0.02, 0.60], [0.14, 0.63], [0.075, 0.535], [0.02, 0.50],
  ], 0.045, null, 0.007, 'h_axe_backspike');
  // glowing amber runes on the near flat of the blade
  const runePos = [[-0.155, 0.60], [-0.18, 0.52], [-0.155, 0.445]];
  for (let i = 0; i < runePos.length; i++) {
    boxAt(M.rune, [0.02, 0.062, 0.062], [-0.036, runePos[i][0], runePos[i][1]], [Math.PI / 4, 0, 0], 0.004, 'h_axe_rune');
  }
  // bronze rivets on socket
  for (const rz of [0.5, 0.6]) {
    icoAt(M.bronze, [0.02, 0.022, 0.022], [-0.04, 0.02, rz], null, 1, 'h_axe_rivet');
  }

  // ---- legs ----
  const buildLeg = (side) => {
    const sx = side === 'R' ? -1 : 1;
    addJoint(rig, 'leg' + side, rig.hips, [sx * 0.118, 0.0, 0.0]);
    curJoint = rig['leg' + side];
    limb(M.leather, [0, 0, 0.01], [0, 0, -0.225], 0.125, 0.096, 8, 'h_thigh' + side);
    limb(M.fur, [0, 0.03, -0.02], [0, 0.15, -0.15], 0.07, 0.016, 5, 'h_thigh_fur' + side);
    limb(M.furHi, [sx * 0.09, 0.03, -0.05], [sx * 0.15, 0.06, -0.19], 0.065, 0.014, 5, 'h_thigh_fur2' + side);

    addJoint(rig, 'knee' + side, rig['leg' + side], [0, 0, -0.225]);
    curJoint = rig['knee' + side];
    icoAt(M.skinDark, [0.088, 0.092, 0.085], [0, 0, 0], null, 1, 'h_knee' + side);
    icoAt(M.iron, [0.078, 0.07, 0.082], [0, -0.052, 0.0], null, 1, 'h_kneecap' + side);
    limb(M.leather, [0, 0, 0.0], [0, 0, -0.185], 0.098, 0.078, 8, 'h_shin' + side);
    limb(M.furHi, [0, 0, -0.12], [0, 0, -0.165], 0.092, 0.088, 8, 'h_shin_fur' + side);

    addJoint(rig, 'ankle' + side, rig['knee' + side], [0, 0, -0.185]);
    curJoint = rig['ankle' + side];
    boxAt(M.leather, [0.158, 0.235, 0.09], [0, -0.045, -0.005], null, 0.026, 'h_boot' + side);
    boxAt(M.iron, [0.164, 0.09, 0.072], [0, -0.135, -0.004], null, 0.02, 'h_toecap' + side);
    boxAt(M.bronze, [0.168, 0.03, 0.062], [0, -0.082, 0.012], null, 0.01, 'h_toe_strap' + side);
    limb(M.furHi, [0, 0, 0.04], [0, 0, 0.085], 0.088, 0.1, 8, 'h_ankle_fur' + side);
  };
  buildLeg('R');
  buildLeg('L');

  curJoint = null;
  return rig;
}

// ---- heavy VFX: trails, embers, impact starburst ----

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

function buildHeavyTrail(phase, pStart) {
  if (phase - pStart < 0.03) return;
  const N = 22;
  const yc = -0.055;
  const samples = [];
  for (let i = 0; i < N; i++) {
    const u = i / (N - 1);
    const q = pStart + (phase - pStart) * u;
    const e = evalHeavy(q);
    const dO = xf2(e.axe, H_AXE_EDGE[0], H_AXE_EDGE[1]);
    const dI = xf2(e.axe, H_AXE_INNER[0], H_AXE_INNER[1]);
    const ox = e.rootX - (e.handRy + dO[0]), oz = e.handRz + dO[1];
    const ix = e.rootX - (e.handRy + dI[0]), iz = e.handRz + dI[1];
    const w = 0.06 + 0.94 * Math.pow(smoothstep(clamp(u / 0.85, 0, 1)), 1.25) * (0.72 + 0.28 * u);
    samples.push({
      u,
      outer: [ox, oz],
      inner: [ox + (ix - ox) * w, oz + (iz - oz) * w],
    });
  }
  const seg = (i0, i1, mat, thick, name) => {
    if (i1 <= i0) return;
    const A = [], B = [];
    for (let i = i0; i <= i1; i++) { A.push(samples[i].outer); B.push(samples[i].inner); }
    trailSlab(mat, A, B, thick, yc, name);
  };
  const i1 = Math.round(0.40 * (N - 1));
  const i2 = Math.round(0.72 * (N - 1));
  const iCore = Math.round(0.26 * (N - 1));
  seg(0, i1, V.amberDark, 0.012, 'h_trail_dark');
  seg(i1, i2, V.amber, 0.014, 'h_trail_amber');
  seg(i2, N - 1, V.gold, 0.016, 'h_trail_gold');
  // hot cutting-edge core ribbon along outer curve
  const cA = [], cB = [];
  for (let i = iCore; i < N; i++) {
    const s = samples[i];
    cA.push(s.outer);
    cB.push([s.outer[0] + (s.inner[0] - s.outer[0]) * 0.24, s.outer[1] + (s.inner[1] - s.outer[1]) * 0.24]);
  }
  trailSlab(V.goldHot, cA, cB, 0.022, yc - 0.002, 'h_trail_core');
  // trailing embers near the newest end
  for (let k = 0; k < 5; k++) {
    const idx = Math.min(N - 1, N - 1 - Math.floor(rnd(phase * 13.7 + k) * 6));
    const s = samples[idx];
    const wx = clamp(s.outer[0] + (rnd(phase * 7.1 + k) - 0.5) * 0.14, -0.74, 0.77);
    const wz = clamp(s.outer[1] + (rnd(phase * 5.3 + k) - 0.5) * 0.14, 0.05, 1.43);
    const r = 0.012 + rnd(k * 3.3 + phase) * 0.016;
    vfxIco(k % 2 ? V.goldHot : V.amber, [r, r, r * 1.3], [wx, -0.08, wz], 1, 'h_trail_ember');
  }
}

function buildHeavyMotes(phase, count, seedBase) {
  const e = evalHeavy(phase);
  for (let i = 0; i < count; i++) {
    const yl = -0.1 - rnd(seedBase + i) * 0.28;
    const zl = 0.42 + rnd(seedBase + 20 + i) * 0.26;
    const p = hWeaponPoint(e, yl, zl);
    const px = clamp(p[0] + (rnd(seedBase + 40 + i) - 0.5) * 0.12, -0.74, 0.77);
    const pz = clamp(p[1] + (rnd(seedBase + 60 + i) - 0.5) * 0.12, 0.1, 1.43);
    const r = 0.012 + rnd(seedBase + 80 + i) * 0.018;
    vfxIco(i % 2 ? V.goldHot : V.gold, [r, r, r * 1.2], [px, -0.1, pz], 1, 'h_mote');
  }
}

function buildHeavyImpact(scale, seedBase, withDust) {
  // Drawn in front of the character/axe (y = -0.30) so the burst reads clearly.
  const cx = 0.40, cz = 0.02, yc = -0.135;
  const smats = [V.gold, V.goldHot, V.amber, V.amberHot, V.amberDark];
  const spikes = [
    [2, 0.32, 0.045, 1],
    [24, 0.33, 0.052, 0],
    [48, 0.36, 0.056, 2],
    [74, 0.46, 0.062, 1],
    [92, 0.42, 0.058, 3],
    [112, 0.36, 0.055, 0],
    [134, 0.30, 0.048, 2],
    [156, 0.24, 0.042, 0],
    [176, 0.18, 0.036, 4],
    [-20, 0.20, 0.036, 2],
  ];
  for (let i = 0; i < spikes.length; i++) {
    const sp = spikes[i];
    const a = rad(sp[0]);
    const len = sp[1] * scale * (0.93 + 0.14 * rnd(seedBase + i));
    const yy = yc + (i % 2 ? 0.025 : -0.025);
    const base = [cx + Math.cos(a) * 0.03, yy, cz + 0.012];
    const tip = [Math.min(0.755, cx + Math.cos(a) * len), yy, Math.max(cz - 0.01, cz + Math.sin(a) * len * 0.95 + 0.02)];
    vfxLimb(smats[sp[3]], base, tip, sp[2] * scale, 0.002, 4, 'h_spike');
  }
  // secondary short hot rays between the main spikes
  for (let i = 0; i < 5; i++) {
    const a = rad(14 + i * 34 + (rnd(seedBase + 40 + i) - 0.5) * 12);
    const len = (0.16 + 0.08 * rnd(seedBase + 50 + i)) * scale;
    vfxLimb(i % 2 ? V.amberHot : V.amberMid, [cx + Math.cos(a) * 0.05, yc - 0.04, cz + 0.03],
      [Math.min(0.755, cx + Math.cos(a) * len), yc - 0.04, cz + 0.03 + Math.sin(a) * len], 0.02 * scale, 0.002, 4, 'h_ray2');
  }
  // central flame column + hot core
  vfxLimb(V.goldHot, [cx, yc + 0.02, 0.025], [cx, yc + 0.02, 0.03 + 0.46 * scale], 0.07 * scale, 0.002, 6, 'h_pillar');
  vfxLimb(V.spark, [cx, yc - 0.015, 0.03], [cx, yc - 0.015, 0.03 + 0.30 * scale], 0.038 * scale, 0.002, 5, 'h_pillar_hot');
  vfxIco(V.goldHot, [0.10 * scale, 0.065 * scale, 0.095 * scale], [cx, yc - 0.03, cz + 0.09], 2, 'h_core');
  vfxIco(V.spark, [0.05 * scale, 0.045, 0.05 * scale], [cx, yc - 0.07, cz + 0.09], 1, 'h_core_hot');
  // horizontal ground shock streaks (drawn in front of everything at y=-0.33)
  const yf = -0.33;
  vfxLimb(V.goldHot, [cx - 0.30 * scale, yf, cz + 0.022], [Math.max(0.10, cx - 0.36 * scale), yf, cz + 0.022], 0.036 * scale, 0.002, 4, 'h_shock_l');
  vfxLimb(V.gold, [cx + 0.02, yf, cz + 0.02], [Math.min(0.755, cx + 0.36 * scale), yf, cz + 0.024], 0.042 * scale, 0.002, 4, 'h_shock_r');
  vfxLimb(V.amberHot, [cx, yf - 0.005, cz + 0.012], [Math.min(0.755, cx + 0.31 * scale), yf - 0.005, cz + 0.014], 0.024 * scale, 0.002, 4, 'h_shock_r2');
  // a few bright front sparks bursting past the axe head
  for (let i = 0; i < 4; i++) {
    const ang = rad(22 + i * 26);
    const len = (0.14 + 0.07 * rnd(seedBase + 15 + i)) * scale;
    vfxLimb(i % 2 ? V.spark : V.amberHot, [cx + 0.05, yf + 0.01, 0.05],
      [Math.min(0.755, cx + 0.05 + Math.cos(ang) * len), yf + 0.01, 0.05 + Math.sin(ang) * len], 0.018 * scale, 0.002, 4, 'h_front_spark');
  }
  // debris & embers
  const nDeb = withDust ? 7 : 4;
  for (let i = 0; i < nDeb; i++) {
    const r1 = rnd(seedBase + 100 + i), r2 = rnd(seedBase + 200 + i), r3 = rnd(seedBase + 300 + i);
    const px = clamp(cx + (r1 - 0.3) * 0.5 * scale + 0.08, 0.12, 0.70);
    const pz = 0.07 + (0.10 + r2 * 0.32) * (withDust ? 1.0 : 0.72);
    const s = (0.018 + r3 * 0.028) * (withDust ? 1 : 0.8);
    vfxIco(i % 3 === 0 ? V.dust : V.debris, [s, s * 0.9, s * 0.8], [px, -0.24 + r2 * 0.2, pz], 1, 'h_debris');
  }
  const nEmb = withDust ? 9 : 5;
  for (let i = 0; i < nEmb; i++) {
    const r1 = rnd(seedBase + 400 + i), r2 = rnd(seedBase + 500 + i), r3 = rnd(seedBase + 600 + i);
    const px = clamp(cx + (r1 - 0.35) * 0.54 * scale, 0.14, 0.72);
    const pz = 0.09 + r2 * 0.44 * scale;
    const s = (0.011 + r3 * 0.018) * (withDust ? 1 : 0.85);
    vfxIco(i % 2 ? V.goldHot : V.amber, [s, s, s * 1.25], [px, -0.27, pz], 1, 'h_ember');
  }
  if (withDust) {
    const puffs = [[0.10, 0.06, 0.085], [0.23, 0.055, 0.075], [0.56, 0.06, 0.085], [0.66, 0.05, 0.068], [0.72, 0.035, 0.045]];
    for (let i = 0; i < puffs.length; i++) {
      const pf = puffs[i];
      vfxIco(V.dust, [pf[2] * 1.15, pf[1], pf[2]], [pf[0], -0.06, pf[1] + 0.01], 1, 'h_puff');
    }
  }
}

const HEAVY_TRAIL_START = [0, 0, 0.135, 0.145, 0.155, 0.175, 0.60, 0];

function buildHeavyVfx(frameIdx) {
  const phase = frameIdx / 7;
  if (frameIdx === 0) return;
  if (frameIdx === 1) {
    buildHeavyMotes(phase, 5, 11);
    return;
  }
  if (frameIdx >= 2 && frameIdx <= 6) {
    buildHeavyTrail(phase, HEAVY_TRAIL_START[frameIdx]);
  }
  if (frameIdx === 5) buildHeavyImpact(1.0, 3.1, true);
  if (frameIdx === 6) buildHeavyImpact(0.52, 9.7, false);
  if (frameIdx === 6) {
    // lingering dust puffs
    const puffs = [[0.14, 0.05, 0.07], [0.30, 0.045, 0.06], [0.60, 0.045, 0.062], [0.69, 0.035, 0.045]];
    for (let i = 0; i < puffs.length; i++) {
      const pf = puffs[i];
      vfxIco(V.dust, [pf[2] * 1.25, pf[1], pf[2]], [pf[0], -0.02, pf[1] + 0.01], 1, 'h_puff_fade');
    }
  }
  if (frameIdx === 7) buildHeavyMotes(phase, 3, 31);
}

// ===========================================================================
// STYLE 2: CLAW — lean green/amber beast-warrior, clawed gauntlets, pounce/rend
// ===========================================================================

const CK = {
  rootX: [0.0, -0.05, 0.01, 0.05, 0.085, 0.08, 0.07, 0.01],
  hipY: [0.02, 0.05, -0.05, -0.07, -0.08, -0.05, -0.03, 0.01],
  hipZ: [0.405, 0.32, 0.44, 0.50, 0.47, 0.345, 0.36, 0.40],
  pelvis: [14, 22, 10, 14, 16, 18, 16, 14],
  torso: [22, 30, 12, 16, 20, 22, 22, 23],
  head: [-18, -30, -14, -16, -14, -24, -18, -19],
  jaw: [6, 16, 20, 18, 14, 22, 10, 6],
  tail1: [40, 55, 24, 28, 40, 36, 30, 42],
  tail2: [25, 35, 25, 35, 40, 35, 25, 28],
  tail3: [20, 25, 30, 35, 30, 22, 18, 22],
  footRy: [0.10, 0.11, 0.12, 0.16, 0.15, 0.16, 0.14, 0.09],
  footRz: [0.05, 0.05, 0.08, 0.17, 0.20, 0.05, 0.05, 0.05],
  footRp: [0, 0, 0.6, 0.7, 0.8, 0, 0, 0],
  footLy: [-0.12, -0.11, -0.10, -0.04, -0.10, -0.16, -0.14, -0.11],
  footLz: [0.05, 0.06, 0.17, 0.20, 0.16, 0.05, 0.05, 0.05],
  footLp: [0, 0.15, 0.4, 0.5, 0.3, 0, 0, 0],
  handRy: [-0.34, 0.02, -0.28, -0.34, -0.40, -0.44, -0.34, -0.33],
  handRz: [0.50, 0.68, 0.95, 0.86, 0.56, 0.30, 0.42, 0.50],
  handRa: [-35, 130, -105, -40, 12, 30, 14, -22],
  bendR: ['B', 'A', 'A', 'A', 'B', 'B', 'B', 'B'],
  handLy: [-0.30, 0.06, -0.18, -0.24, -0.31, -0.30, -0.24, -0.27],
  handLz: [0.56, 0.72, 0.86, 0.88, 0.62, 0.40, 0.48, 0.56],
  handLa: [-25, 120, -90, -60, 22, 40, 22, -10],
  bendL: ['B', 'A', 'A', 'A', 'B', 'B', 'B', 'B'],
};

const CLAW_SCALE = 1.10;
const C_ARM_L1 = 0.20;
const C_ARM_L2 = 0.21;
const C_LEG_L1 = 0.23;
const C_LEG_L2 = 0.19;
const C_SHOULDER = [0.02, 0.25];
const C_SPINE_OFF = [-0.01, 0.05];
const C_CLAW_TIP = [-0.15, -0.17]; // wrist-local main claw tip

function evalClaw(phase) {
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

function clawTipWorld(e, yl, zl) {
  const d = xf2(e.aHR, yl, zl);
  return [e.rootX - CLAW_SCALE * (e.handRy + d[0]), CLAW_SCALE * (e.handRz + d[1])];
}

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

// ---- claw VFX: four parallel amber-green claw trails + landing dust/flare ----

function buildClawTrails(phase, pStart) {
  const offs = [-0.088, -0.030, 0.030, 0.088];
  const shifts = [0.025, 0.0, 0.0, 0.025];
  const mats = [[V.amberMid, V.amberHot], [V.lime, V.limeHot], [V.amberMid, V.amberHot], [V.lime, V.limeHot]];
  const yc = -0.055;
  for (let t = 0; t < 4; t++) {
    const ps = Math.max(0.01, pStart + shifts[t]);
    const pe = phase;
    if (pe - ps < 0.03) continue;
    const N = 22;
    const pts = [];
    for (let i = 0; i < N; i++) {
      const u = i / (N - 1);
      const q = ps + (pe - ps) * u;
      const e = evalClaw(q);
      const tip = clawTipWorld(e, C_CLAW_TIP[0], C_CLAW_TIP[1]);
      pts.push({ x: tip[0], z: tip[1], u });
    }
    // append a rounded/tapered head cap just past the newest sample
    const last = pts[N - 1], prev = pts[N - 2];
    let ltx = last.x - prev.x, ltz = last.z - prev.z;
    const ltl = Math.hypot(ltx, ltz) || 1;
    ltx /= ltl; ltz /= ltl;
    pts.push({ x: last.x + ltx * 0.016, z: last.z + ltz * 0.016, u: 1.0, cap: 0.58 });
    pts.push({ x: last.x + ltx * 0.030, z: last.z + ltz * 0.030, u: 1.0, cap: 0.10 });

    const M = pts.length;
    const A = [], B = [], Ac = [], Bc = [];
    const iCore = Math.max(2, Math.round(0.20 * (N - 1)));
    for (let i = 0; i < M; i++) {
      const p = pts[i];
      const pm = pts[Math.max(0, i - 1)], pn = pts[Math.min(M - 1, i + 1)];
      let tx = pn.x - pm.x, tz = pn.z - pm.z;
      const tl = Math.hypot(tx, tz) || 1;
      tx /= tl; tz /= tl;
      const nx = -tz, nz = tx;
      let hw = 0.034 * Math.pow(p.u, 0.80);
      if (p.cap) hw *= p.cap;
      if (hw < 0.0018) hw = 0.0018;
      const cx = p.x + nx * offs[t];
      const cz = p.z + nz * offs[t] + 0.012 * (1 - p.u);
      A.push([cx + nx * hw, cz + nz * hw]);
      B.push([cx - nx * hw, cz - nz * hw]);
      if (i >= iCore) {
        const chw = hw * 0.30;
        Ac.push([cx + nx * chw, cz + nz * chw]);
        Bc.push([cx - nx * chw, cz - nz * chw]);
      }
    }
    trailSlab(mats[t][0], A, B, 0.012, yc, 'c_trail_' + t);
    trailSlab(mats[t][1], Ac, Bc, 0.016, yc - 0.002, 'c_trail_core_' + t);
  }
}

function buildClawMotes(phase, count, seedBase) {
  const e = evalClaw(phase);
  const tip = clawTipWorld(e, C_CLAW_TIP[0], C_CLAW_TIP[1]);
  for (let i = 0; i < count; i++) {
    const ang = rnd(seedBase + i) * Math.PI * 2;
    const rr = 0.05 + rnd(seedBase + 10 + i) * 0.12;
    const px = clamp(tip[0] + Math.cos(ang) * rr - 0.05, -0.72, 0.77);
    const pz = clamp(tip[1] + Math.sin(ang) * rr + 0.03, 0.06, 1.4);
    const r = 0.011 + rnd(seedBase + 20 + i) * 0.017;
    vfxIco(i % 2 ? V.limeHot : V.amberHot, [r, r, r * 1.25], [px, -0.09, pz], 1, 'c_mote');
  }
}

function buildClawLanding(scale, seedBase, withDust) {
  // Spark fan in front of the character (y=-0.30), dust around the feet.
  const cx = 0.60, cz = 0.085, yc = -0.30;
  const rays = [[8, 0.16], [32, 0.18], [58, 0.18], [92, 0.16], [132, 0.13], [-14, 0.14]];
  for (let i = 0; i < rays.length; i++) {
    const a = rad(rays[i][0]);
    const len = rays[i][1] * scale;
    const yy = yc + (i % 2 ? 0.025 : -0.025);
    vfxLimb(i % 2 ? V.lime : V.amberMid,
      [cx, yy, cz],
      [Math.min(0.77, cx + Math.cos(a) * len), yy, cz + Math.sin(a) * len + 0.01],
      0.028 * scale, 0.002, 4, 'c_ray');
  }
  vfxLimb(V.limeHot, [cx, yc + 0.02, cz - 0.02], [cx, yc + 0.02, cz + 0.24 * scale], 0.045 * scale, 0.002, 5, 'c_pillar');
  vfxIco(V.limeHot, [0.06 * scale, 0.048, 0.055 * scale], [cx, yc - 0.03, cz + 0.02], 1, 'c_core');
  vfxIco(V.amberHot, [0.036 * scale, 0.036, 0.036 * scale], [cx, yc - 0.06, cz + 0.025], 1, 'c_core_hot');
  // parallel ground slash marks where the claws rake the earth
  for (let k = 0; k < 4; k++) {
    const oz = 0.018 + k * 0.011;
    const yy = yc - 0.03 - 0.006 * k;
    vfxLimb(k % 2 ? V.limeHot : V.amberHot,
      [cx - 0.15 * scale, yy, cz - 0.045 + oz],
      [cx + 0.03 * scale, yy, cz - 0.045 + oz + 0.035 * scale],
      0.019 * scale, 0.002, 4, 'c_slashes');
  }
  // dust puffs around landing feet
  const puffScale = withDust ? 1.0 : 0.55;
  const puffs = [
    [-0.16, 0.055, 0.08], [-0.05, 0.06, 0.095], [0.10, 0.05, 0.075],
    [0.40, 0.05, 0.07], [0.52, 0.06, 0.085], [0.66, 0.045, 0.06],
  ];
  for (let i = 0; i < puffs.length; i++) {
    const pf = puffs[i];
    const r = pf[2] * puffScale * (0.9 + 0.2 * rnd(seedBase + i));
    vfxIco(V.dust, [r * 1.3, r * 0.7, r], [pf[0] + (rnd(seedBase + 50 + i) - 0.5) * 0.03, -0.26, 0.025 + r * 0.6], 1, 'c_puff');
  }
  // pebbles
  for (let i = 0; i < 6; i++) {
    const r1 = rnd(seedBase + 70 + i), r2 = rnd(seedBase + 80 + i);
    const s = (0.012 + r1 * 0.016) * (withDust ? 1 : 0.7);
    vfxIco(V.debris, [s, s, s * 0.85], [-0.02 + r2 * 0.66, -0.26, 0.07 + r1 * 0.24 * (withDust ? 1 : 0.6)], 1, 'c_pebble');
  }
  // warm-green embers
  const nEmb = withDust ? 8 : 4;
  for (let i = 0; i < nEmb; i++) {
    const r1 = rnd(seedBase + 90 + i), r2 = rnd(seedBase + 110 + i);
    const px = clamp(0.06 + r1 * 0.64, 0.04, 0.77);
    const pz = 0.09 + r2 * 0.38 * scale;
    const s = (0.011 + rnd(seedBase + 130 + i) * 0.016) * (withDust ? 1 : 0.85);
    vfxIco(i % 2 ? V.limeHot : V.amberHot, [s, s, s * 1.2], [px, -0.28, pz], 1, 'c_ember');
  }
}

const CLAW_TRAIL_START = [0, 0, 0.19, 0.24, 0.27, 0.40, 0.64, 0];

function buildClawVfx(frameIdx) {
  const phase = frameIdx / 7;
  if (frameIdx === 0) return;
  if (frameIdx === 1) return;
  if (frameIdx >= 2 && frameIdx <= 6) {
    buildClawTrails(phase, CLAW_TRAIL_START[frameIdx]);
  }
  if (frameIdx === 5) buildClawLanding(1.0, 2.3, true);
  if (frameIdx === 6) buildClawLanding(0.55, 7.9, false);
  if (frameIdx === 7) buildClawMotes(phase, 2, 17);
}

// ===========================================================================
// Render driver
// ===========================================================================

async function renderStyle(key) {
  await resetScene();
  setupStage();
  if (key === 'heavy') {
    rigHeavy = buildHeavyRig();
    var applyFn = (phase) => {
      const ev = evalHeavy(phase);
      applyRig(rigHeavy, ev);
      return ev;
    };
    var vfxFn = buildHeavyVfx;
  } else {
    rigClaw = buildClawRig();
    var applyFn = (phase) => {
      const ev = evalClaw(phase);
      applyRig(rigClaw, ev);
      return ev;
    };
    var vfxFn = buildClawVfx;
  }
  const frames = [];
  for (let i = 0; i < 8; i++) {
    const phase = i / 7;
    applyFn(phase);
    clearVfx();
    vfxFn(i);
    C.view_layer.update();
    const path = `${FRAME_DIR}/${key}_${i}.png`;
    await ba.render.frame({ path });
    frames.push(path);
  }
  return frames;
}

const heavyFrames = await renderStyle('heavy');
const heavySheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_heavy.png`,
  images: heavyFrames,
  cols: 4,
  tile_width: 320,
  tile_height: 320,
  label_position: 'none',
});

const clawFrames = await renderStyle('claw');
const clawSheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_claw.png`,
  images: clawFrames,
  cols: 4,
  tile_width: 320,
  tile_height: 320,
  label_position: 'none',
});

return {
  heavy: { frames: heavyFrames, sheet: heavySheet.path || `${QA_DIR}/sheet_anim_heavy.png` },
  claw: { frames: clawFrames, sheet: clawSheet.path || `${QA_DIR}/sheet_anim_claw.png` },
  frames_dir: FRAME_DIR,
};
