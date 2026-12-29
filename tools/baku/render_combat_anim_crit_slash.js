// Baku Psychoscript: specialized CRITICAL-HIT flipbook for the "slash" style
// (golden-crimson heroic sword dash), used by CombatAnimationScreen on crits.
//
// Self-contained: builds the same articulated chibi swordsman as the normal
// slash strip, poses it through 8 dramatic beats (charge -> coil -> launch ->
// wide golden crescent -> crimson cross slash + starburst -> aftermath ->
// recovery), layers golden/crimson 3D emissive VFX (aura rings, sparks, dash
// streaks, multi-layer crescents, starburst flares, embers, shock arcs), renders
// 320x320 RGBA EEVEE frames with transparent film + compositor bloom, and
// builds a 4x2 QA contact sheet. Strip assembly is done by
// tools/baku/assemble_combat_anim_crit_slash.sh (ImageMagick `magick`).
//
// Run inside the machine-wide slot wrapper (see CRIT brief):
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     set -uo pipefail
//     export BAKU_RUNTIME_DIR=/tmp/baku
//     BA=~/.local/bin/ba
//     session="ds-baku-crit-slash"
//     cleanup() { $BA --session "$session" session.shutdown >/dev/null 2>&1 || true; }
//     trap cleanup EXIT
//     mkdir -p /tmp/baku_canim_crit_slash
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> \
//       tools/baku/render_combat_anim_crit_slash.js
//   '
//
// Assemble + verify (after the frames are rendered):
//   bash tools/baku/assemble_combat_anim_crit_slash.sh
//
// Outputs:
//   /tmp/baku_canim_crit_slash/crit_slash_0..7.png  (320x320 RGBA frames)
//   /tmp/baku_qa/sheet_anim_crit_slash.png          (4x2 QA contact sheet)
//   assets/animations/combat/crit_slash.png         (2560x320 RGBA strip)
//   /tmp/baku_qa/preview_anim_crit_slash.png        (dark-bg preview, assembler)
//
// LOCKED ANCHOR / CAMERA CONTRACT (identical every frame & style):
//   - Ortho camera at [0, -6, 0.68] looking +Y, target [0, 0, 0.68],
//     ortho_scale 1.7 => 320 px / 1.7 world units = 188.235 px per unit.
//   - World x=0 -> pixel x=160. Ground z=0 -> pixel y=288.
//   - Character faces +X (authored directly in +X-forward action space), root
//     near world origin, boot soles resting on z=0 on grounded frames.
//   - Frame i (0..7) is rendered at phase = i/7:
//       i0 ready/charge start | i1 deep coil + charge peak | i2 explosive dash
//       launch | i3 wide golden crescent + tip starburst | i4 crimson cross
//       slash + cross-point starburst | i5 follow-through aftermath |
//       i6 recovery rising | i7 clean ready (matches i0 pose for loop).
//   - Root motion: dash is small (pelvis x -0.085 .. +0.09 world units,
//     ~ -16..+17 px) and returns to x=0 on frames 6-7.
//   - Character height ~1.05 world units in ready pose (~198 px, ~62% of cell).

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const FRAME_DIR = '/tmp/baku_canim_crit_slash';
const QA_DIR = '/tmp/baku_qa';

const RES = 320;
const ORTHO_SCALE = 1.7;
const CAM_Z = 0.68;
const STYLE = 'crit_slash';

// ===========================================================================
// Scene / material helpers
// ===========================================================================

function clearAll() {
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    try { D.objects.remove(objs[i], { do_unlink: true }); } catch (e) {}
  }
  const groups = ['meshes', 'materials', 'lights', 'cameras', 'curves', 'worlds', 'images'];
  for (let g = 0; g < groups.length; g++) {
    const coll = D[groups[g]];
    if (!coll) continue;
    const arr = Array.from(coll);
    for (let i = 0; i < arr.length; i++) {
      try { coll.remove(arr[i]); } catch (e) {}
    }
  }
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

// ===========================================================================
// Geometry helpers (objects keep identity transforms; geometry is authored in
// each rigid part's local joint frame, then posed via obj.matrix_world)
// ===========================================================================

let bucket = [];

function reg(ob, mat, name, smooth) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  bucket.push(ob);
  return ob;
}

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

function tfV(M, p) {
  const v = M.matmul(new Vector(p));
  return new Vector([v.x, v.y, v.z]);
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

function boxAt(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, [size[0], size[1], size[2]]);
  ob.data.transform(M);
  ob.data.update();
  bevelize(ob, bevel);
  return reg(ob, mat, name);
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
  return reg(ob, mat, name, opts.smooth);
}

function icoAt(mat, radii, loc, rot, subdiv, name, smooth) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const M = TRS(loc, rot, radii);
  ob.data.transform(M);
  ob.data.update();
  return reg(ob, mat, name, smooth);
}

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
  return reg(ob, mat, name, smooth);
}

function ringLoft(mat, rings, sides, smooth, name) {
  return ringLoftWithM(mat, rings, sides, smooth, name, null, true);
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
  return reg(ob, mat, name, smooth);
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
  return reg(ob, mat, name, smooth);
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
  return reg(ob, mat, name, smooth);
}

function rawMesh(name, verts, faces, mat, smooth) {
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  ensureOutward(me);
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  return reg(ob, mat, name, smooth);
}

// Flowing cape sheet authored in cape-local frame (origin at upper-back attach).
function sail(mat, name, opts) {
  const nu = opts.nu || 7, nv = opts.nv || 4;
  const len = opts.len, drop = opts.drop, w0 = opts.w0, w1 = opts.w1;
  const ax = -0.52, ay = 0.82, az = 0.04;
  const verts = [];
  for (let i = 0; i < nu; i++) {
    const u = i / (nu - 1);
    const w = w0 + (w1 - w0) * u;
    const cx = -0.012 - len * Math.pow(u, 1.08);
    const cz = 0.012 - drop * Math.pow(u, 1.22);
    const cy = 0.04 + 0.05 * u;
    for (let j = 0; j < nv; j++) {
      const v = (j / (nv - 1)) * 2 - 1;
      const wave = 0.022 * Math.sin(u * 4.4 + v * 1.7) * u;
      verts.push([
        cx + v * w * ax + wave * 0.4,
        cy + v * w * ay,
        cz + v * w * az + wave,
      ]);
    }
  }
  const faces = [];
  for (let i = 0; i < nu - 1; i++) {
    for (let j = 0; j < nv - 1; j++) {
      const a = i * nv + j, b = (i + 1) * nv + j;
      faces.push([a, b, b + 1, a + 1]);
    }
  }
  return rawMesh(name, verts, faces, mat, true);
}

// ===========================================================================
// Stage (camera, lights, world, EEVEE render settings, compositor bloom)
// ===========================================================================

let stageCam = null;

function setupBloom() {
  try {
    const t = D.node_groups.new('CritAnimComp', 'CompositorNodeTree');
    t.interface.new_socket({ name: 'Image', in_out: 'OUTPUT', socket_type: 'NodeSocketColor' });
    const rl = t.nodes.new('CompositorNodeRLayers');
    const gl = t.nodes.new('CompositorNodeGlare');
    gl.inputs.get('Type').default_value = 'Bloom';
    try { gl.inputs.get('Quality').default_value = 'Medium'; } catch (e) {}
    gl.inputs.get('Threshold').default_value = 0.95;
    try { gl.inputs.get('Smoothness').default_value = 0.30; } catch (e) {}
    gl.inputs.get('Strength').default_value = 0.24;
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

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  const scene = C.scene;
  scene.render.engine = 'BLENDER_EEVEE';
  try { scene.eevee.taa_render_samples = 32; } catch (e) {}
  scene.render.resolution_x = RES;
  scene.render.resolution_y = RES;
  scene.render.resolution_percentage = 100;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGBA';
  scene.render.image_settings.color_depth = '8';
  scene.render.image_settings.compression = 30;
  scene.render.film_transparent = true;
  try { scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}
  try { scene.view_settings.exposure = 0.0; } catch (e) {}

  const world = D.worlds.new('AnimWorld');
  scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.022, 0.032, 0.058, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  const addArea = (name, loc, target, energy, color, size) => {
    bpy.ops.object.light_add({ type: 'AREA', location: loc });
    const l = C.active_object;
    l.name = name;
    l.data.energy = energy;
    l.data.color = color;
    l.data.size = size;
    l.data.shape = 'DISK';
    l.rotation_euler = new Vector(target).sub(new Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return l;
  };
  // Same stage lighting as the normal slash strip so the knight reads as the
  // same character (per-frame crit point lights add the golden/crimson glow).
  addArea('KeyWarm', [2.1, -2.9, 2.9], [0.05, 0, 0.56], 250, [1.0, 0.86, 0.70], 2.6);
  addArea('FillCool', [-2.2, -2.3, 1.5], [0.0, 0, 0.55], 75, [0.62, 0.76, 1.0], 3.0);
  addArea('RimCool', [-1.4, 2.7, 2.6], [0.0, 0, 0.62], 420, [0.66, 0.83, 1.0], 1.8);
  addArea('BounceLow', [0.6, -2.6, 0.15], [0.0, 0, 0.35], 28, [0.70, 0.80, 1.0], 2.4);

  const camData = D.cameras.new('AnimCam');
  camData.type = 'ORTHO';
  camData.ortho_scale = ORTHO_SCALE;
  camData.clip_start = 0.1;
  camData.clip_end = 30;
  stageCam = D.objects.new('AnimCam', camData);
  scene.collection.objects.link(stageCam);
  scene.camera = stageCam;
  stageCam.location = [0, -6, CAM_Z];
  stageCam.rotation_euler = new Vector([0, 0, CAM_Z]).sub(new Vector(stageCam.location)).to_track_quat('-Z', 'Y').to_euler();
  C.view_layer.update();
  setupBloom();
}

function buildMaterials() {
  const M = { knight: {}, fx: {} };
  // --- heroic swordsman (same knight as the normal slash strip) ---
  M.knight = {
    steel: makeMat('SlSteel', '#b9c4d4', 0.28, 0.85),
    steelDark: makeMat('SlSteelDark', '#66758c', 0.36, 0.80),
    gold: makeMat('SlGold', '#e3b24c', 0.27, 0.82),
    blue: makeMat('SlBlue', '#2f58bf', 0.60, 0.06),
    blueDark: makeMat('SlBlueDark', '#22386c', 0.74, 0.0),
    navy: makeMat('SlNavy', '#1c2a52', 0.76, 0.0),
    cape: makeMat('SlCape', '#152f7a', 0.66, 0.0),
    capeTrim: makeMat('SlCapeTrim', '#1f4298', 0.66, 0.0),
    leather: makeMat('SlLeather', '#5a3c28', 0.80, 0.0),
    skin: makeMat('SlSkin', '#ecb890', 0.60, 0.0),
    auburn: makeMat('SlAuburn', '#b5501f', 0.62, 0.0),
    blade: makeMat('SlBlade', '#e8eff9', 0.16, 0.92),
    eye: makeMat('SlEye', '#161d30', 0.40, 0.0),
    // blade energy sheath: dim gold while charging, hot gold-white on strike
    glowDim: makeMat('SlBladeGlowDim', '#3a2a08', 0.35, 0.0, '#ff9a26', 1.05),
    glowHot: makeMat('SlBladeGlowHot', '#3a2a08', 0.35, 0.0, '#ffc24a', 2.9),
  };
  // --- golden-crimson emissive VFX (deep saturated colours; strengths kept
  // low enough that AgX preserves red/gold hue instead of washing to pastel) ---
  M.fx = {
    crimson: makeMat('FxCritCrimson', '#1a0406', 0.6, 0.0, '#c60a18', 1.05),
    crimsonHot: makeMat('FxCritCrimsonHot', '#1a0406', 0.6, 0.0, '#ff1c0e', 1.55),
    crimsonDim: makeMat('FxCritCrimsonDim', '#1a0406', 0.6, 0.0, '#94091a', 0.72),
    goldDeep: makeMat('FxCritGoldDeep', '#1a0c03', 0.6, 0.0, '#ee7206', 1.10),
    gold: makeMat('FxCritGold', '#1a0c03', 0.6, 0.0, '#ff930c', 1.45),
    goldHot: makeMat('FxCritGoldHot', '#1a0c03', 0.6, 0.0, '#ffb832', 2.0),
    amberDim: makeMat('FxCritAmberDim', '#1a0c03', 0.6, 0.0, '#c46a10', 0.85),
    core: makeMat('FxCritCore', '#1a1208', 0.6, 0.0, '#ffe9b8', 3.4),
    sparkGold: makeMat('FxCritSparkGold', '#1a0c03', 0.6, 0.0, '#ffc23a', 2.35),
    sparkRed: makeMat('FxCritSparkRed', '#1a0406', 0.6, 0.0, '#ff3a20', 1.9),
  };
  return M;
}

// ===========================================================================
// Character builder (articulated chibi swordsman; rig = objects per part)
// ===========================================================================

function buildKnight(M) {
  const rig = {
    torso: [], head: [], cape: [],
    upperR: [], foreR: [], upperL: [], foreL: [],
    thighR: [], shinR: [], footR: [], thighL: [], shinL: [], footL: [],
    weapon: [], glowDim: [], glowHot: [], shield: [],
    tipZ: 0.44, shieldGripBack: 0.055,
  };
  const sec = (arr, fn) => { bucket = arr; fn(); };

  sec(rig.torso, () => {
    boxAt(M.navy, [0.215, 0.20, 0.145], [0, 0, 0.005], null, 0.03, 'sl_pelvis');
    boxAt(M.blue, [0.03, 0.115, 0.19], [0.122, 0, -0.055], [0, 0.10, 0], 0.012, 'sl_tabard_f');
    boxAt(M.blue, [0.03, 0.115, 0.17], [-0.115, 0, -0.05], [0, -0.10, 0], 0.012, 'sl_tabard_b');
    boxAt(M.gold, [0.034, 0.12, 0.028], [0.134, 0, -0.138], [0, 0.10, 0], 0.008, 'sl_tabard_trim');
    ringLoft(M.leather, [
      { z: 0.030, rx: 0.140, ry: 0.125 },
      { z: 0.078, rx: 0.145, ry: 0.129 },
    ], 10, false, 'sl_belt');
    boxAt(M.gold, [0.052, 0.052, 0.052], [0.137, 0, 0.055], [0, Math.PI / 4, 0], 0.008, 'sl_buckle');
    ringLoft(M.steel, [
      { z: 0.060, rx: 0.135, ry: 0.119 },
      { z: 0.105, rx: 0.156, ry: 0.136 },
      { z: 0.190, rx: 0.176, ry: 0.151 },
      { z: 0.262, rx: 0.156, ry: 0.135 },
      { z: 0.305, rx: 0.102, ry: 0.092 },
    ], 10, false, 'sl_breastplate');
    ringLoft(M.gold, [
      { z: 0.060, rx: 0.143, ry: 0.125 },
      { z: 0.092, rx: 0.149, ry: 0.130 },
    ], 10, false, 'sl_waist_trim');
    ringLoft(M.blueDark, [
      { z: 0.282, rx: 0.102, ry: 0.094 },
      { z: 0.330, rx: 0.086, ry: 0.082 },
    ], 8, false, 'sl_collar');
    // chest emblem facing camera side
    boxAt(M.gold, [0.052, 0.026, 0.058], [0.082, -0.146, 0.198], [0, 0.22, 0.0], 0.008, 'sl_emblem');
    icoAt(M.blue, [0.020, 0.016, 0.024], [0.084, -0.160, 0.198], null, 1, 'sl_emblem_gem');
    for (const sy of [-1, 1]) {
      icoAt(M.steel, [0.106, 0.098, 0.086], [0, sy * 0.226, 0.278], null, 2, 'sl_pauldron_top');
      boxAt(M.steel, [0.158, 0.118, 0.074], [0, sy * 0.262, 0.226], [sy * 0.36, 0, 0], 0.02, 'sl_pauldron_low');
      boxAt(M.gold, [0.168, 0.030, 0.078], [0, sy * 0.286, 0.206], [sy * 0.36, 0, 0], 0.008, 'sl_pauldron_trim');
      icoAt(M.gold, [0.030, 0.030, 0.030], [0, sy * 0.228, 0.352], null, 1, 'sl_pauldron_stud');
    }
  });

  sec(rig.cape, () => {
    sail(M.cape, 'sl_cape', { len: 0.31, drop: 0.37, w0: 0.10, w1: 0.225, nu: 7, nv: 4 });
    sail(M.capeTrim, 'sl_cape_trim', { len: 0.27, drop: 0.31, w0: 0.07, w1: 0.19, nu: 5, nv: 3 });
  });

  sec(rig.head, () => {
    limb(M.skin, [0, 0, -0.015], [0.006, 0, 0.045], 0.048, 0.046, 8, 'sl_neck');
    icoAt(M.skin, [0.100, 0.098, 0.108], [0.012, 0, 0.085], null, 2, 'sl_head', true);
    for (const sy of [-1, 1]) {
      icoAt(M.eye, [0.014, 0.011, 0.021], [0.092, sy * 0.046, 0.088], null, 1, 'sl_eye');
      boxAt(M.auburn, [0.038, 0.014, 0.012], [0.096, sy * 0.046, 0.118], [0, 0.16, -sy * 0.10], 0, 'sl_brow');
    }
    limb(M.auburn, [0.074, -0.034, 0.146], [0.112, -0.040, 0.116], 0.024, 0.005, 5, 'sl_fringe');
    icoAt(M.steel, [0.121, 0.116, 0.093], [-0.012, 0, 0.168], null, 2, 'sl_helm_dome', true);
    ringLoftWithM(M.gold, [
      { z: 0.150, rx: 0.123, ry: 0.118, cx: -0.012, cy: 0 },
      { z: 0.182, rx: 0.121, ry: 0.116, cx: -0.012, cy: 0 },
    ], 12, false, 'sl_helm_band');
    for (const sy of [-1, 1]) {
      boxAt(M.steel, [0.086, 0.030, 0.088], [0.022, sy * 0.102, 0.104], [0, 0.10, 0], 0.012, 'sl_cheek');
    }
    boxAt(M.gold, [0.05, 0.036, 0.04], [0.028, 0, 0.242], [0, 0.2, 0], 0.008, 'sl_crest_holder');
    tubePolyline(M.auburn, [
      [0.030, 0, 0.246],
      [-0.012, 0, 0.292],
      [-0.082, 0, 0.284],
      [-0.150, 0, 0.224],
      [-0.196, 0, 0.130],
      [-0.208, 0, 0.052],
    ], [0.036, 0.050, 0.054, 0.048, 0.034, 0.010], 7, [0, 1, 0], 'sl_crest');
    tubePolyline(M.auburn, [
      [0.020, 0.0, 0.270],
      [-0.040, 0.0, 0.312],
      [-0.110, 0.0, 0.294],
      [-0.165, 0.0, 0.238],
    ], [0.022, 0.030, 0.026, 0.006], 5, [0, 1, 0], 'sl_crest_top');
  });

  const armGeo = (sy, arrU, arrF, isRight) => {
    const tag = isRight ? 'r' : 'l';
    sec(arrU, () => {
      limb(M.blueDark, [0, 0, 0.012], [0, 0, -0.20], 0.067, 0.055, 8, 'sl_uarm_' + tag);
      limb(M.gold, [0, 0, -0.152], [0, 0, -0.180], 0.062, 0.062, 8, 'sl_uarm_cuff_' + tag);
    });
    sec(arrF, () => {
      limb(M.gold, [0, 0, 0.020], [0, 0, -0.006], 0.068, 0.066, 8, 'sl_elbow_cuff_' + tag);
      limb(M.steel, [0, 0, 0.010], [0, 0, -0.170], 0.062, 0.050, 8, 'sl_vambrace_' + tag);
      limb(M.gold, [0, 0, -0.150], [0, 0, -0.174], 0.056, 0.054, 8, 'sl_wrist_cuff_' + tag);
      icoAt(M.steelDark, [0.048, 0.048, 0.052], [0, 0, -0.190], null, 1, 'sl_hand_' + tag);
    });
  };
  armGeo(-1, rig.upperR, rig.foreR, true);
  armGeo(1, rig.upperL, rig.foreL, false);

  sec(rig.weapon, () => {
    limb(M.leather, [0, 0, -0.075], [0, 0, 0.055], 0.025, 0.025, 8, 'sl_grip');
    icoAt(M.gold, [0.034, 0.034, 0.036], [0, 0, -0.098], null, 1, 'sl_pommel');
    boxAt(M.gold, [0.195, 0.048, 0.036], [0, 0, 0.070], null, 0.010, 'sl_guard');
    for (const sx of [-1, 1]) icoAt(M.gold, [0.028, 0.026, 0.026], [sx * 0.098, 0, 0.070], null, 1, 'sl_guard_tip');
    diamondBlade(M.blade, [
      { z: 0.085, hw: 0.045, ht: 0.016 },
      { z: 0.130, hw: 0.050, ht: 0.015 },
      { z: 0.280, hw: 0.042, ht: 0.011 },
      { z: 0.375, hw: 0.028, ht: 0.007 },
      { z: 0.440, hw: 0.003, ht: 0.002 },
    ], null, 'sl_blade', false);
  });

  const glowStations = [
    { z: 0.095, hw: 0.050, ht: 0.022 },
    { z: 0.140, hw: 0.056, ht: 0.021 },
    { z: 0.285, hw: 0.047, ht: 0.016 },
    { z: 0.378, hw: 0.031, ht: 0.011 },
    { z: 0.447, hw: 0.003, ht: 0.002 },
  ];
  sec(rig.glowDim, () => { diamondBlade(M.glowDim, glowStations, null, 'sl_blade_glow_dim', false); });
  sec(rig.glowHot, () => {
    diamondBlade(M.glowHot, [
      { z: 0.090, hw: 0.058, ht: 0.026 },
      { z: 0.140, hw: 0.066, ht: 0.026 },
      { z: 0.285, hw: 0.055, ht: 0.020 },
      { z: 0.380, hw: 0.036, ht: 0.013 },
      { z: 0.452, hw: 0.003, ht: 0.002 },
    ], null, 'sl_blade_glow_hot', false);
  });

  sec(rig.shield, () => {
    const outerPts = [
      [0, -0.205], [0.108, -0.020], [0.128, 0.170], [-0.128, 0.170], [-0.108, -0.020],
    ];
    extrudePoly(M.steel, outerPts, 0.046, null, 0.010, 'sl_shield_rim');
    const innerPts = outerPts.map((p) => [p[0] * 0.76, (p[1] + 0.015) * 0.80 - 0.005]);
    extrudePoly(M.blue, innerPts, 0.018,
      Matrix.Translation(Vector([0, -0.030, 0])), 0.006, 'sl_shield_face');
    boxAt(M.gold, [0.028, 0.018, 0.20], [0, -0.043, 0.012], null, 0.005, 'sl_shield_cross_v');
    boxAt(M.gold, [0.13, 0.018, 0.028], [0, -0.043, 0.062], null, 0.005, 'sl_shield_cross_h');
    icoAt(M.gold, [0.040, 0.026, 0.040], [0, -0.050, 0.012], null, 1, 'sl_shield_boss');
  });

  const legGeo = (sy, thighArr, shinArr, footArr) => {
    const tag = sy < 0 ? 'r' : 'l';
    sec(thighArr, () => {
      limb(M.blueDark, [0, 0, 0.015], [0, 0, -0.21], 0.083, 0.064, 8, 'sl_thigh_' + tag);
    });
    sec(shinArr, () => {
      icoAt(M.steel, [0.068, 0.066, 0.062], [0.006, 0, 0.0], null, 1, 'sl_knee_' + tag);
      icoAt(M.gold, [0.030, 0.030, 0.030], [0.060, 0, 0.0], null, 1, 'sl_knee_stud_' + tag);
      limb(M.steel, [0, 0, 0.0], [0, 0, -0.19], 0.064, 0.050, 8, 'sl_greave_' + tag);
      limb(M.gold, [0, 0, -0.162], [0, 0, -0.190], 0.057, 0.059, 8, 'sl_ankle_cuff_' + tag);
    });
    sec(footArr, () => {
      boxAt(M.leather, [0.21, 0.125, 0.085], [0.045, 0, -0.045], null, 0.022, 'sl_boot_' + tag);
      boxAt(M.steel, [0.075, 0.128, 0.060], [0.115, 0, -0.052], null, 0.015, 'sl_toecap_' + tag);
    });
  };
  legGeo(-1, rig.thighR, rig.shinR, rig.footR);
  legGeo(1, rig.thighL, rig.shinL, rig.footL);

  return rig;
}

// ===========================================================================
// Rig posing (2-bone IK arms/legs, planted feet on z=0)
// ===========================================================================

function T(x, y, z) { return Matrix.Translation(Vector([x, y, z])); }
function RY(a) { return Euler([0, a, 0], 'XYZ').to_matrix().to_4x4(); }
function RX(a) { return Euler([a, 0, 0], 'XYZ').to_matrix().to_4x4(); }
function RZ(a) { return Euler([0, 0, a], 'XYZ').to_matrix().to_4x4(); }

function cpV(v) { return new Vector([v.x, v.y, v.z]); }

function segMatrix(P, Q, xHint) {
  const ez = cpV(P).sub(Q).normalized(); // local +Z = joint -> child reversed
  let xh = new Vector(xHint || [1, 0, 0]);
  let ey = ez.cross(xh);
  if (ey.length < 1e-4) {
    xh = new Vector([0, 1, 0]);
    ey = ez.cross(xh);
  }
  ey.normalize();
  const ex = ey.cross(ez).normalized();
  return Matrix([
    [ex.x, ey.x, ez.x, P.x],
    [ex.y, ey.y, ez.y, P.y],
    [ex.z, ey.z, ez.z, P.z],
    [0, 0, 0, 1],
  ]);
}

function ik2(S, H, L1, L2, hint) {
  const d = cpV(H).sub(S);
  const dist = d.length;
  const maxD = L1 + L2 - 0.004;
  const minD = Math.abs(L1 - L2) + 0.025;
  let distC = dist;
  if (distC > maxD) distC = maxD;
  if (distC < minD) distC = minD;
  const clamped = Math.abs(distC - dist) > 1e-6;
  const dir = dist > 1e-6 ? cpV(d).div(dist) : new Vector([1, 0, 0]);
  const a = (L1 * L1 - L2 * L2 + distC * distC) / (2 * distC);
  const h = Math.sqrt(Math.max(L1 * L1 - a * a, 0));
  let hv = cpV(hint);
  let perp = cpV(hv).sub(cpV(dir).mul(hv.dot(dir)));
  if (perp.length < 1e-4) {
    hv = new Vector([0, 0, -1]);
    perp = cpV(hv).sub(cpV(dir).mul(hv.dot(dir)));
  }
  perp.normalize();
  const elbow = cpV(S).add(cpV(dir).mul(a)).add(perp.mul(h));
  const wrist = cpV(S).add(cpV(dir).mul(distC));
  return { elbow, wrist, clamped, err: dist - distC };
}

function setAll(objs, M) {
  for (let i = 0; i < objs.length; i++) objs[i].matrix_world = M;
}

// exact boot silhouette corners in foot-local (x, z) at bottom, matching the
// boot box + steel toe cap geometry above (ankle origin).
const BOOT_LOW_CORNERS = [[-0.060, -0.0875], [0.150, -0.0875], [0.1525, -0.082]];
function bootClearance(pitch) {
  const c = Math.cos(pitch), s = Math.sin(pitch);
  let mn = 1e9;
  for (let i = 0; i < BOOT_LOW_CORNERS.length; i++) {
    const x = BOOT_LOW_CORNERS[i][0], z = BOOT_LOW_CORNERS[i][1];
    const z2 = -x * s + z * c;
    if (z2 < mn) mn = z2;
  }
  return -mn;
}

function applyPose(rig, pose, diag, label) {
  const P = new Vector(pose.pelvis);
  const Mt = T(P.x, P.y, P.z).matmul(RY(pose.lean)).matmul(RZ(pose.twist || 0)).matmul(RX(pose.roll || 0));
  setAll(rig.torso, Mt);
  const Mh = Mt.matmul(T(0, 0, 0.33)).matmul(RY(pose.headPitch || 0));
  setAll(rig.head, Mh);
  const Mc = Mt.matmul(T(0, 0, 0.285)).matmul(RY(pose.cape ?? 0));
  setAll(rig.cape, Mc);
  // crimson crit sash: a short glowing crimson tabard strip follows the torso
  if (rig.sash) setAll(rig.sash, Mt);

  // right arm (near camera, weapon)
  const SR = tfV(Mt, [0, -0.205, 0.265]);
  const HR = new Vector(pose.handR);
  const rR = ik2(SR, HR, 0.20, 0.19, new Vector(pose.elbowR || [0.1, -0.3, -1]));
  if (rR.clamped) diag.push(`${label}: armR clamped (target ${pose.handR.join(',')}, distErr ${rR.err.toFixed(3)})`);
  setAll(rig.upperR, segMatrix(SR, rR.elbow, [0, 0, 1]));
  setAll(rig.foreR, segMatrix(rR.elbow, rR.wrist, [0, 0, 1]));
  const Mw = T(rR.wrist.x, rR.wrist.y, rR.wrist.z).matmul(RY(pose.weaponA)).matmul(RX(pose.weaponT || 0));
  setAll(rig.weapon, Mw);
  setAll(rig.glowDim, Mw);
  setAll(rig.glowHot, Mw);
  const gm = pose.glowMode || 0;
  for (let i = 0; i < rig.glowDim.length; i++) rig.glowDim[i].hide_render = gm !== 1;
  for (let i = 0; i < rig.glowHot.length; i++) rig.glowHot[i].hide_render = gm !== 2;
  const tip = tfV(Mw, [0, 0, rig.tipZ]);
  const butt = tfV(Mw, [0, 0, -0.48]);
  const handW = rR.wrist;

  // left arm + shield
  const SL = tfV(Mt, [0, 0.205, 0.265]);
  const sp = pose.shield;
  const Ms = T(sp.pos[0], sp.pos[1], sp.pos[2]).matmul(RY(sp.tiltY || 0)).matmul(RZ(sp.yaw || 0)).matmul(RX(sp.tiltX || 0));
  const HL = tfV(Ms, [0, rig.shieldGripBack, 0]);
  const rL = ik2(SL, HL, 0.20, 0.19, new Vector(pose.elbowL || [-0.3, 0.3, -1]));
  if (rL.clamped) diag.push(`${label}: armL clamped (distErr ${rL.err.toFixed(3)})`);
  setAll(rig.upperL, segMatrix(SL, rL.elbow, [0, 0, 1]));
  setAll(rig.foreL, segMatrix(rL.elbow, rL.wrist, [0, 0, 1]));
  setAll(rig.shield, Ms);

  // legs: ankles planted on z = bootClearance(pitch) (+ optional lift)
  for (const side of ['R', 'L']) {
    const sy = side === 'R' ? -1 : 1;
    const fp = pose['foot' + side];
    const hip = tfV(Mt, [0, sy * 0.105, -0.01]);
    const pitch = fp.pitch || 0;
    const A = new Vector([fp.x, fp.y, bootClearance(pitch) + (fp.lift || 0)]);
    const rr = ik2(hip, A, 0.21, 0.19, new Vector([1, sy * 0.32, 0.06]));
    if (rr.clamped) diag.push(`${label}: leg${side} clamped (want z ${A.z.toFixed(3)}, err ${rr.err.toFixed(3)})`);
    setAll(rig['thigh' + side], segMatrix(hip, rr.elbow, [0, sy, 0]));
    setAll(rig['shin' + side], segMatrix(rr.elbow, rr.wrist, [0, sy, 0]));
    const Mf = T(rr.wrist.x, rr.wrist.y, rr.wrist.z).matmul(RY(pitch));
    setAll(rig['foot' + side], Mf);
  }
  return { tip, butt, hand: handW, Mt, weaponM: Mw };
}

// ===========================================================================
// Pose tables (8 frames at phase = i/7). glowMode: 0 off, 1 dim gold, 2 hot.
// ===========================================================================

const READY = {
  pelvis: [0.00, 0, 0.435], lean: 0.12, twist: -0.14, roll: 0.0, headPitch: -0.02, cape: 0.16,
  footR: { x: 0.085, y: -0.11, pitch: 0 }, footL: { x: -0.10, y: 0.11, pitch: 0 },
  handR: [0.255, -0.20, 0.63], weaponA: 0.42, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
  shield: { pos: [0.255, -0.03, 0.46], yaw: 0.95, tiltY: 0.05, tiltX: 0.0 }, glowMode: 0,
};

const CRIT_POSES = [
  { // 0 ready guard, blade starting to kindle
    pelvis: [0.00, 0, 0.435], lean: 0.12, twist: -0.14, roll: 0.0, headPitch: -0.02, cape: 0.16,
    footR: { x: 0.085, y: -0.11, pitch: 0 }, footL: { x: -0.10, y: 0.11, pitch: 0 },
    handR: [0.255, -0.20, 0.63], weaponA: 0.42, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.255, -0.03, 0.46], yaw: 0.95, tiltY: 0.05, tiltX: 0.0 }, glowMode: 1,
  },
  { // 1 deep coil + charge peak: crouched back, sword drawn far back/up, sigil blazing
    pelvis: [-0.085, 0, 0.375], lean: -0.02, twist: -0.42, roll: 0.05, headPitch: 0.08, cape: 0.34,
    footR: { x: 0.085, y: -0.11, pitch: 0 }, footL: { x: -0.175, y: 0.12, pitch: 0 },
    handR: [-0.24, -0.225, 0.86], weaponA: -1.15, weaponT: 0.14, elbowR: [-0.5, -0.35, -0.6],
    shield: { pos: [0.13, -0.03, 0.50], yaw: 0.72, tiltY: -0.08, tiltX: 0.06 }, glowMode: 2,
  },
  { // 2 explosive dash launch: surging forward, sword sweeping over the top
    pelvis: [0.005, 0, 0.39], lean: 0.26, twist: -0.04, roll: -0.02, headPitch: -0.12, cape: 0.92,
    footR: { x: 0.165, y: -0.115, pitch: -0.15, lift: 0.055 }, footL: { x: -0.19, y: 0.115, pitch: 0.42 },
    handR: [0.13, -0.225, 0.86], weaponA: 0.30, weaponT: 0.18, elbowR: [0.5, -0.4, -0.2],
    shield: { pos: [0.11, -0.045, 0.50], yaw: 0.62, tiltY: -0.12, tiltX: 0.05 }, glowMode: 2,
  },
  { // 3 signature wide golden crescent: lunged, sword thrust high-forward, starburst at tip
    pelvis: [0.075, 0, 0.385], lean: 0.30, twist: 0.16, roll: -0.04, headPitch: -0.20, cape: 0.95,
    footR: { x: 0.265, y: -0.115, pitch: 0 }, footL: { x: -0.145, y: 0.12, pitch: 0.45 },
    handR: [0.365, -0.215, 0.90], weaponA: 0.76, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.09, 0.04, 0.46], yaw: 0.50, tiltY: 0.18, tiltX: 0.05 }, glowMode: 2,
  },
  { // 4 crimson descending cross slash: follow-through low-forward, X-arcs + starburst
    pelvis: [0.09, 0, 0.365], lean: 0.34, twist: 0.24, roll: -0.05, headPitch: -0.24, cape: 0.80,
    footR: { x: 0.275, y: -0.115, pitch: 0 }, footL: { x: -0.15, y: 0.12, pitch: 0.48 },
    handR: [0.40, -0.215, 0.56], weaponA: 2.52, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.10, 0.04, 0.45], yaw: 0.52, tiltY: 0.16, tiltX: 0.05 }, glowMode: 2,
  },
  { // 5 aftermath: settled low, blade trailing down-forward, arcs/embers fading
    pelvis: [0.085, 0, 0.385], lean: 0.32, twist: 0.16, roll: -0.03, headPitch: -0.16, cape: 0.55,
    footR: { x: 0.26, y: -0.115, pitch: 0 }, footL: { x: -0.15, y: 0.12, pitch: 0.36 },
    handR: [0.30, -0.20, 0.54], weaponA: 2.42, weaponT: 0.20, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.12, 0.03, 0.47], yaw: 0.62, tiltY: 0.10, tiltX: 0.04 }, glowMode: 1,
  },
  { // 6 recovery: rising, sword returning to guard, last wisps
    pelvis: [0.03, 0, 0.42], lean: 0.18, twist: 0.02, roll: 0.0, headPitch: -0.06, cape: 0.28,
    footR: { x: 0.16, y: -0.112, pitch: -0.08, lift: 0.03 }, footL: { x: -0.12, y: 0.115, pitch: 0.10 },
    handR: [0.25, -0.185, 0.61], weaponA: 0.75, weaponT: 0.20, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.21, 0.0, 0.50], yaw: 0.85, tiltY: 0.05, tiltX: 0.02 }, glowMode: 0,
  },
  { // 7 clean ready (same pose as frame 0, no VFX for clean loop)
    pelvis: [0.00, 0, 0.435], lean: 0.12, twist: -0.14, roll: 0.0, headPitch: -0.02, cape: 0.16,
    footR: { x: 0.085, y: -0.11, pitch: 0 }, footL: { x: -0.10, y: 0.11, pitch: 0 },
    handR: [0.255, -0.20, 0.63], weaponA: 0.42, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.255, -0.03, 0.46], yaw: 0.95, tiltY: 0.05, tiltX: 0.0 }, glowMode: 0,
  },
];

// ===========================================================================
// 3D VFX builders (rebuilt per frame, removed after render)
// ===========================================================================

let fxBucket = [];
let fxLights = [];

function clearFX() {
  for (let i = 0; i < fxBucket.length; i++) {
    const ob = fxBucket[i];
    const me = ob.data;
    try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
    try { if (me && me.users === 0) D.meshes.remove(me); } catch (e) {}
  }
  fxBucket = [];
  for (let i = 0; i < fxLights.length; i++) {
    const l = fxLights[i];
    const ld = l.data;
    try { D.objects.remove(l, { do_unlink: true }); } catch (e) {}
    try { if (ld && ld.users === 0) D.lights.remove(ld); } catch (e) {}
  }
  fxLights = [];
}

function tagFX(ob) {
  if (ob) ob.visible_shadow = false;
  return ob;
}

function addPointLight(name, loc, energy, color, radius) {
  const ld = D.lights.new(name, 'POINT');
  ld.energy = energy;
  ld.color = color;
  ld.shadow_soft_size = radius ?? 0.25;
  try { ld.use_shadow = false; } catch (e) {}
  const ob = D.objects.new(name, ld);
  C.scene.collection.objects.link(ob);
  ob.location = loc;
  fxLights.push(ob);
  return ob;
}

// Crescent slash trail: tapered 3D arc slab in the XZ plane around ctr=[cx,cz],
// clockwise sweep ph0 (tail) -> ph1 (head), diamond cross-section, layered.
function crescent(mat, name, ctr, R, ph0, ph1, halfW, thick, yBase, yTilt, segs) {
  const n = segs || 18;
  const verts = [];
  const rings = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const phi = ph0 + (ph1 - ph0) * t;
    let tp = Math.pow(Math.sin(Math.PI * t), 0.78) * (0.58 + 0.52 * t);
    tp = Math.min(tp / 1.04, 1.0);
    const ro = R + halfW * tp;
    const ri = R - halfW * tp * 0.62;
    const rm = (ro + ri) / 2;
    const th = thick * Math.max(tp, 0.05);
    const cp = Math.cos(phi), sp = Math.sin(phi);
    const yOut = yBase + yTilt * (ro - R);
    const yIn = yBase + yTilt * (ri - R);
    const yMid = yBase + yTilt * (rm - R);
    const base = verts.length;
    verts.push(
      [ctr[0] + ro * cp, yOut, ctr[1] + ro * sp],
      [ctr[0] + rm * cp, yMid - th, ctr[1] + rm * sp],
      [ctr[0] + ri * cp, yIn, ctr[1] + ri * sp],
      [ctr[0] + rm * cp, yMid + th, ctr[1] + rm * sp]
    );
    rings.push(base);
  }
  const faces = [];
  for (let i = 0; i < n; i++) {
    const A = rings[i], B = rings[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([rings[0] + 3, rings[0] + 2, rings[0] + 1, rings[0]]);
  const L = rings[n];
  faces.push([L, L + 1, L + 2, L + 3]);
  return tagFX(rawMesh(name, verts, faces, mat, false));
}

// Multi-layer crit slash arc. Outer crimson body, gold mid, hot inner, core.
function slashArc(fx, name, ctr, phiHead, cfg) {
  const y = cfg.y, yt = cfg.yTilt ?? -0.2, th = cfg.thick, hw = cfg.hw, Ro = cfg.Ro;
  // outer body (deep crimson): sweeps furthest back and forms a visible rim
  crescent(cfg.outerMat, name + '_o', ctr, Ro - hw, phiHead + cfg.sweep, phiHead + 0.02, hw, th, y, yt, 24);
  // main gold body, pulled slightly inside the outer edge so the crimson rim shows
  crescent(cfg.hotMat, name + '_m', ctr, Ro - hw * 0.70, phiHead + cfg.sweep * 0.86, phiHead + 0.025, hw * 0.56, th * 1.05, y - 0.030, yt, 22);
  // crimson-hot ridge line riding near the outer rim of the gold body
  if (cfg.edgeMat) {
    crescent(cfg.edgeMat, name + '_e', ctr, Ro - hw * 0.865, phiHead + cfg.sweep * 0.95, phiHead + 0.02, hw * 0.085, th * 1.0, y - 0.014, yt, 24);
  }
  // hot inner band
  crescent(cfg.coreMat, name + '_h', ctr, Ro - hw * 0.54, phiHead + cfg.sweep * 0.60, phiHead + 0.035, hw * 0.28, th * 1.1, y - 0.058, yt, 18);
  // bright core
  crescent(fx.core, name + '_c', ctr, Ro - hw * 0.36, phiHead + cfg.sweep * 0.32, phiHead + 0.045, hw * 0.13, th * 1.15, y - 0.086, yt, 14);
}

// Circular hoop (vertical ring facing camera) with diamond cross-section.
function ringFX(mat, name, ctr, R, halfW, thick, y, segs, ph0, ph1, taper) {
  const n = segs || 40;
  const full = ph0 === undefined || ph1 === undefined;
  const a0 = full ? 0 : ph0, a1 = full ? 2 * Math.PI : ph1;
  const verts = [];
  const rings = [];
  const cnt = full ? n : n + 1;
  for (let i = 0; i < cnt; i++) {
    const t = i / Math.max(1, cnt - 1);
    const a = full ? (2 * Math.PI * i) / n : a0 + (a1 - a0) * t;
    let tp = 1.0;
    if (!full) {
      tp = Math.pow(Math.sin(Math.PI * t), taper ?? 0.4);
      tp = Math.max(tp, 0.06);
    }
    const cp = Math.cos(a), sp = Math.sin(a);
    const hw = halfW * tp, th = thick * tp;
    const base = verts.length;
    verts.push(
      [ctr[0] + (R + hw) * cp, y, ctr[1] + (R + hw) * sp],
      [ctr[0] + R * cp, y - th, ctr[1] + R * sp],
      [ctr[0] + (R - hw) * cp, y, ctr[1] + (R - hw) * sp],
      [ctr[0] + R * cp, y + th, ctr[1] + R * sp]
    );
    rings.push(base);
  }
  const faces = [];
  const loops = full ? n : n;
  for (let i = 0; i < loops; i++) {
    const A = rings[i], B = rings[(i + 1) % cnt];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  if (!full) {
    faces.push([rings[0] + 3, rings[0] + 2, rings[0] + 1, rings[0]]);
    const L = rings[cnt - 1];
    faces.push([L, L + 1, L + 2, L + 3]);
  }
  return tagFX(rawMesh(name, verts, faces, mat, false));
}

// Elliptical tapered shock arc (Rx, Rz ellipse around ctr in XZ).
function shockArc(mat, name, ctr, Rx, Rz, ph0, ph1, halfW, thick, y, segs, taperPow) {
  const n = segs || 22;
  const verts = [];
  const rings = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const phi = ph0 + (ph1 - ph0) * t;
    let tp = Math.pow(Math.sin(Math.PI * t), taperPow ?? 0.55);
    tp = Math.max(tp, 0.05);
    const cp = Math.cos(phi), sp = Math.sin(phi);
    const base = verts.length;
    verts.push(
      [ctr[0] + (Rx + halfW * tp) * cp, y, ctr[1] + (Rz + halfW * 0.9 * tp) * sp],
      [ctr[0] + Rx * cp, y - thick * tp, ctr[1] + Rz * sp],
      [ctr[0] + (Rx - halfW * 0.72 * tp) * cp, y, ctr[1] + (Rz - halfW * 0.6 * tp) * sp],
      [ctr[0] + Rx * cp, y + thick * tp, ctr[1] + Rz * sp]
    );
    rings.push(base);
  }
  const faces = [];
  for (let i = 0; i < n; i++) {
    const A = rings[i], B = rings[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([rings[0] + 3, rings[0] + 2, rings[0] + 1, rings[0]]);
  const L = rings[n];
  faces.push([L, L + 1, L + 2, L + 3]);
  return tagFX(rawMesh(name, verts, faces, mat, false));
}

// Elongated 3D spindle/streak from tail [x,z] to head [x,z] at depth y.
function streak(mat, name, tail, head, H, thick, y, skew, segs) {
  const n = segs || 16;
  const dx = head[0] - tail[0], dz = head[1] - tail[1];
  const len = Math.hypot(dx, dz);
  if (len < 1e-4) return null;
  const nx = -dz / len, nz = dx / len;
  const prof = [];
  let pmax = 1e-6;
  const sk = skew ?? 0.45;
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const p = Math.pow(Math.sin(Math.PI * t), 0.9) * ((1 - sk) + sk * 2 * t);
    prof.push(p);
    if (p > pmax) pmax = p;
  }
  const verts = [];
  const rings = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const p = prof[i] / pmax;
    const h = Math.max(H * p, 0.0025);
    const thh = thick * h;
    const px = tail[0] + dx * t;
    const pz = tail[1] + dz * t;
    const base = verts.length;
    verts.push(
      [px + nx * h, y, pz + nz * h],
      [px, y - thh, pz],
      [px - nx * h, y, pz - nz * h],
      [px, y + thh, pz]
    );
    rings.push(base);
  }
  const faces = [];
  for (let i = 0; i < n; i++) {
    const A = rings[i], B = rings[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([rings[0] + 3, rings[0] + 2, rings[0] + 1, rings[0]]);
  const L = rings[n];
  faces.push([L, L + 1, L + 2, L + 3]);
  return tagFX(rawMesh(name, verts, faces, mat, false));
}

// Flare / starburst spike: fat near the root (r0), tapering to a point at r1.
function spike(mat, name, c, ang, r0, r1, halfW, thick, y, segs) {
  const n = segs || 8;
  const ux = Math.cos(ang), uz = Math.sin(ang);
  const nx = -uz, nz = ux;
  const verts = [];
  const rings = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const rad = r0 + (r1 - r0) * t;
    let w = Math.pow(1 - t, 0.85) * (0.50 + 0.50 * Math.sin(Math.PI * Math.min(1, t * 4.5)));
    if (i === n) w = 0.0;
    const h = Math.max(halfW * w, 0.0012);
    const th = thick * h;
    const px = c[0] + ux * rad, pz = c[1] + uz * rad;
    const base = verts.length;
    verts.push(
      [px + nx * h, y, pz + nz * h],
      [px, y - th, pz],
      [px - nx * h, y, pz - nz * h],
      [px, y + th, pz]
    );
    rings.push(base);
  }
  const faces = [];
  for (let i = 0; i < n; i++) {
    const A = rings[i], B = rings[i + 1];
    for (let s = 0; s < 4; s++) {
      const s2 = (s + 1) % 4;
      faces.push([A + s, A + s2, B + s2, B + s]);
    }
  }
  faces.push([rings[0] + 3, rings[0] + 2, rings[0] + 1, rings[0]]);
  const L = rings[n];
  faces.push([L, L + 1, L + 2, L + 3]);
  return tagFX(rawMesh(name, verts, faces, mat, false));
}

// Crit starburst / flare: 4 long gold spikes + 4 shorter crimson spikes (when
// n === 8), hot inner spikes on the long arms, fine crimson needles, a hot core
// orb and four broken shock arcs around it (reads as a sharp star, not a wheel).
function starburst(fx, name, c, y, R, rot, n, matA, matB, matCore, fat, withArcs) {
  const f = fat ?? 1.0;
  const m = n;
  for (let k = 0; k < m; k++) {
    const ang = rot + k * (2 * Math.PI / m);
    const long = (k % 2 === 0);
    const len = R * (long ? 1.0 : 0.56);
    spike(long ? matA : matB, name + '_o' + k, c, ang, 0.018, len, (long ? 0.052 : 0.032) * f, 0.55, y, 10);
    if (long || m <= 6) {
      spike(matCore, name + '_c' + k, c, ang, 0.010, len * 0.62, 0.026 * f, 0.6, y - 0.020, 9);
    }
  }
  if (withArcs) {
    for (let k = 0; k < m; k++) {
      const ang = rot + (k + 0.5) * (2 * Math.PI / m);
      spike(matB, name + '_n' + k, c, ang, 0.024, R * 0.46, 0.016 * f, 0.6, y + 0.010, 8);
    }
  }
  // core orb + halo
  icoAt(matB, [R * 0.30, 0.028, R * 0.30], [c[0], y + 0.022, c[1]], null, 2, name + '_halo', true);
  tagFX(fxBucket[fxBucket.length - 1]);
  icoAt(matCore, [R * 0.185, 0.028, R * 0.185], [c[0], y - 0.010, c[1]], null, 2, name + '_orb', true);
  tagFX(fxBucket[fxBucket.length - 1]);
  // broken shock arcs (four short segments at diagonals) instead of a full ring
  if (withArcs) {
    for (let k = 0; k < 4; k++) {
      const a0 = rot + 0.66 + k * (Math.PI / 2);
      ringFX(fx.goldHot, name + '_arc' + k, c, R * 0.82, 0.010, 0.5, y + 0.008, 6, a0, a0 + 0.86, 0.6);
    }
  }
}

function fxEmber(mat, name, x, z, r, y, dxDir, dzDir) {
  icoAt(mat, [r * 1.15, r * 0.8, r], [x, y, z], [0, 0.6, 0.4], 1, name, true);
  tagFX(fxBucket[fxBucket.length - 1]);
  if (dxDir !== undefined) {
    const L = Math.max(0.035, r * 4.2);
    streak(mat, name + '_t', [x - dxDir * L, z - dzDir * L], [x + dxDir * L * 0.15, z + dzDir * L * 0.15], r * 1.35, 0.6, y, 0.62, 7);
  }
}

function rnd(seed) {
  const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

function clampPt(p, loX, hiX, loZ, hiZ) {
  return [Math.min(hiX, Math.max(loX, p[0])), Math.min(hiZ, Math.max(loZ, p[1]))];
}

function clStreak(mat, name, tail, head, H, thick, y, skew, segs) {
  const a = clampPt(tail, -0.760, 0.760, 0.07, 1.415);
  const b = clampPt(head, -0.760, 0.760, 0.07, 1.415);
  return streak(mat, name, a, b, H, thick, y, skew, segs);
}

// ===========================================================================
// Per-frame crit VFX
// ===========================================================================

const FX_Y = -0.30;

function buildCritFX(i, info, fx) {
  bucket = fxBucket;
  const tip = info.tip;

  if (i === 0) {
    // --- charge start: thin sigil arc behind the knight, a few rising sparks ---
    const ctr = [-0.02, 0.67];
    shockArc(fx.gold, 'fx_aura0', ctr, 0.60, 0.60, 0.05, 2.35, 0.027, 0.55, 0.34, 26, 0.75);
    shockArc(fx.crimson, 'fx_aura0b', ctr, 0.642, 0.642, 0.30, 1.45, 0.024, 0.55, 0.37, 18, 0.8);
    // rising gold/crimson sparks
    const sp = [
      [-0.34, 0.30, 0.050, 'g'], [0.40, 0.38, 0.046, 'r'], [-0.46, 0.72, 0.055, 'g'],
      [-0.22, 1.10, 0.050, 'r'], [0.50, 0.24, 0.040, 'g'],
    ];
    for (let k = 0; k < sp.length; k++) {
      const s = sp[k];
      const mat = s[3] === 'g' ? fx.sparkGold : fx.sparkRed;
      const p1 = clampPt([s[0] + 0.025, s[1] + s[2] * 1.9], -0.75, 0.75, 0.07, 1.4);
      const p0 = clampPt([s[0] - 0.01, s[1] + s[2] * 0.3], -0.75, 0.75, 0.07, 1.4);
      streak(mat, 'fx_c0_spark', p0, p1, 0.008, 0.6, FX_Y, 0.6, 8);
      fxEmber(mat, 'fx_c0_mote', p1[0], p1[1], 0.008 + 0.003 * rnd(k + 2.0), FX_Y - 0.01);
    }
    // gathering ticks near the blade tip (tip ~ [0.435, 1.032])
    clStreak(fx.goldHot, 'fx_c0_g1', [0.52, 1.16], [0.465, 1.075], 0.016, 0.6, FX_Y - 0.02, 0.55, 8);
    clStreak(fx.sparkGold, 'fx_c0_g2', [0.33, 1.16], [0.40, 1.08], 0.014, 0.6, FX_Y - 0.02, 0.55, 8);
    fxEmber(fx.core, 'fx_c0_tipmote', 0.455, 1.065, 0.012, FX_Y - 0.025);
    addPointLight('fx_c0_light', [0.30, -0.38, 0.85], 5, [1.0, 0.72, 0.36], 0.3);
  }

  if (i === 1) {
    // --- charge peak: big blazing sigil ring behind, gems, radial sparks, embers ---
    const ctr = [-0.02, 0.68];
    // outer crimson sigil ring (gap at lower-left), tapered ends
    ringFX(fx.crimson, 'fx_ring_o', ctr, 0.625, 0.048, 0.55, 0.34, 52, -2.25, 3.12, 0.35);
    // inner gold ring with complementary gap
    ringFX(fx.gold, 'fx_ring_m', ctr, 0.545, 0.030, 0.60, 0.37, 44, -1.90, 2.80, 0.35);
    // hot inner sigil arcs
    ringFX(fx.goldHot, 'fx_ring_h1', ctr, 0.468, 0.017, 0.65, 0.395, 26, 0.25, 2.25, 0.6);
    ringFX(fx.crimsonHot, 'fx_ring_h2', ctr, 0.468, 0.016, 0.65, 0.395, 20, -1.75, -0.35, 0.6);
    // sigil gems riding the outer ring
    const gemAng = [-1.62, -0.82, 1.98, 2.62, 3.62];
    for (let k = 0; k < gemAng.length; k++) {
      const a = gemAng[k];
      icoAt(fx.goldHot, [0.030, 0.022, 0.030], [ctr[0] + 0.625 * Math.cos(a), 0.325, ctr[1] + 0.625 * Math.sin(a)], null, 1, 'fx_ring_gem', true);
      tagFX(fxBucket[fxBucket.length - 1]);
    }
    // radial charge streaks bursting off the ring
    const angs = [-0.28, 0.24, 0.80, 1.36, 1.92, 2.46, 2.94, 3.42];
    for (let k = 0; k < angs.length; k++) {
      const a = angs[k];
      const s = 3.0 + k * 2.7;
      const r0 = 0.69, r1 = 0.71 + 0.06 + 0.05 * rnd(s);
      const p0 = [ctr[0] + Math.cos(a) * r0, ctr[1] + Math.sin(a) * r0];
      const p1 = [ctr[0] + Math.cos(a) * r1, ctr[1] + Math.sin(a) * r1];
      const mat = k % 3 === 0 ? fx.sparkRed : (k % 2 === 0 ? fx.goldHot : fx.sparkGold);
      clStreak(mat, 'fx_ring_ray', p0, p1, 0.010 + 0.004 * rnd(s + 1), 0.6, FX_Y + 0.04, 0.55, 9);
    }
    // inward golden gather streaks near the drawn-back blade (tip ~ [-0.64, 1.04])
    clStreak(fx.goldHot, 'fx_gather1', [-0.40, 1.36], [-0.575, 1.14], 0.02, 0.6, FX_Y - 0.02, 0.55, 9);
    clStreak(fx.sparkGold, 'fx_gather2', [-0.76, 0.72], [-0.66, 0.94], 0.018, 0.6, FX_Y - 0.02, 0.55, 8);
    clStreak(fx.sparkRed, 'fx_gather3', [-0.20, 0.84], [-0.36, 0.92], 0.014, 0.6, FX_Y - 0.02, 0.55, 8);
    fxEmber(fx.core, 'fx_tipmote', -0.645, 1.045, 0.016, FX_Y - 0.03);
    // ground ember ring + rising motes around the boots
    shockArc(fx.amberDim, 'fx_base_ring', [0.0, 0.035], 0.36, 0.085, 0.12, Math.PI - 0.12, 0.026, 0.5, -0.27, 22, 0.6);
    shockArc(fx.goldDeep, 'fx_base_ring2', [-0.02, 0.03], 0.28, 0.06, 0.35, Math.PI - 0.35, 0.018, 0.5, -0.275, 18, 0.6);
    const emb = [
      [-0.48, 0.16, 0.017, 'g', 0.3], [-0.36, 0.34, 0.012, 'r', 0.4], [0.42, 0.13, 0.018, 'g', -0.2],
      [0.52, 0.30, 0.013, 'r', -0.3], [0.36, 0.48, 0.011, 'g', -0.2], [-0.56, 0.50, 0.011, 'r', 0.3],
      [0.0, 0.10, 0.013, 'r', 0.1],
    ];
    for (let k = 0; k < emb.length; k++) {
      const e = emb[k];
      fxEmber(e[3] === 'g' ? fx.sparkGold : fx.sparkRed, 'fx_c1_ember', e[0], e[1], e[2], FX_Y - 0.01, e[4] * 0.45, 0.9);
    }
    addPointLight('fx_c1_light', [0.0, -0.42, 0.8], 14, [1.0, 0.62, 0.30], 0.35);
  }

  if (i === 2) {
    // --- explosive dash launch: beginning gold arc, speed streaks, shock + flare ---
    // crescent begins at top, head near blade tip (tip ~ [0.26, 1.28])
    const ctr = [0.02, 0.60];
    const phiHead = 1.24;
    slashArc(fx, 'fx_arc2', ctr, phiHead, {
      Ro: 0.80, hw: 0.125, sweep: 1.36, thick: 0.030, y: -0.225, yTilt: -0.2,
      outerMat: fx.crimson, edgeMat: fx.crimsonHot, hotMat: fx.gold, coreMat: fx.goldHot,
    });
    // dash speed streaks trailing off to the left of the fighter
    const sp = [
      [[-0.73, 0.36], [-0.24, 0.40], 0.020, fx.gold, -0.30, 0.62],
      [[-0.70, 0.70], [-0.10, 0.77], 0.026, fx.goldHot, -0.32, 0.62],
      [[-0.755, 0.98], [-0.36, 1.03], 0.021, fx.crimsonHot, -0.28, 0.62],
      [[-0.62, 0.20], [-0.20, 0.22], 0.016, fx.goldDeep, -0.29, 0.62],
      [[-0.72, 0.55], [-0.44, 0.585], 0.015, fx.sparkGold, -0.33, 0.60],
      [[-0.56, 1.20], [-0.32, 1.26], 0.017, fx.crimson, -0.27, 0.60],
      [[-0.50, 0.49], [-0.22, 0.52], 0.013, fx.amberDim, -0.26, 0.62],
      [[-0.75, 0.86], [-0.28, 0.91], 0.012, fx.goldHot, -0.25, 0.62],
    ];
    for (let k = 0; k < sp.length; k++) {
      const s = sp[k];
      clStreak(s[3], 'fx_dash_streak', s[0], s[1], s[2], 0.58, s[4], s[5], 14);
    }
    // launch flare behind the rear boot (rear of pelvis)
    starburst(fx, 'fx_launch', [-0.42, 0.30], -0.315, 0.095, 0.22, 8, fx.goldHot, fx.crimsonHot, fx.core, 1.0, true);
    // ground shock arc along the dash
    shockArc(fx.gold, 'fx_ground2', [0.02, 0.03], 0.33, 0.085, 0.10, Math.PI - 0.10, 0.024, 0.5, -0.30, 24, 0.55);
    shockArc(fx.crimson, 'fx_ground2b', [0.02, 0.03], 0.41, 0.10, 0.22, Math.PI - 0.30, 0.016, 0.5, -0.29, 22, 0.6);
    // kicked-up ground sparks
    const gs = [[-0.50, 0.08, 0.13, 0.5], [-0.20, 0.10, 0.12, 0.25], [0.23, 0.08, 0.11, -0.3], [-0.62, 0.12, 0.10, 0.7]];
    for (let k = 0; k < gs.length; k++) {
      const g = gs[k];
      clStreak(k % 2 === 0 ? fx.goldHot : fx.crimsonHot, 'fx_kick', [g[0], g[1]], [g[0] + g[3] * g[2], g[1] + g[2]], 0.012, 0.6, FX_Y, 0.55, 7);
    }
    // embers shed from the forming arc
    fxEmber(fx.sparkGold, 'fx_e2a', 0.36, 1.26, 0.014, FX_Y - 0.02, 0.4, -0.9);
    fxEmber(fx.sparkRed, 'fx_e2b', 0.50, 1.02, 0.012, FX_Y - 0.02, 0.8, -0.5);
    fxEmber(fx.core, 'fx_e2c', 0.21, 1.36, 0.015, FX_Y - 0.03);
    fxEmber(fx.sparkRed, 'fx_e2d', 0.46, 1.30, 0.010, FX_Y - 0.02, 0.7, -0.6);
    fxEmber(fx.sparkGold, 'fx_e2e', 0.58, 1.14, 0.010, FX_Y - 0.02, 0.8, -0.5);
    fxEmber(fx.sparkGold, 'fx_e2f', 0.10, 1.38, 0.011, FX_Y - 0.03, -0.2, -0.9);
    addPointLight('fx_c2_light', [0.18, -0.40, 0.92], 24, [1.0, 0.66, 0.32], 0.35);
  }

  if (i === 3) {
    // --- SIGNATURE: huge golden crescent (crimson body + gold + hot core) ---
    const ctr = [0.03, 0.60];
    slashArc(fx, 'fx_arc3', ctr, 0.74, {
      Ro: 0.80, hw: 0.172, sweep: 2.16, thick: 0.034, y: -0.225, yTilt: -0.2,
      outerMat: fx.crimson, edgeMat: fx.crimsonHot, hotMat: fx.gold, coreMat: fx.goldHot,
    });
    // inner amber echo arc for depth (sits between knight and main arc)
    crescent(fx.amberDim, 'fx_arc3_echo', ctr, 0.565, 0.74 + 1.50, 0.74 + 0.16, 0.045, 0.022, -0.185, -0.2, 18);
    crescent(fx.goldDeep, 'fx_arc3_echo2', ctr, 0.565, 0.74 + 1.10, 0.74 + 0.10, 0.024, 0.022, -0.21, -0.2, 16);

    // crit starburst at the blade tip / impact (tip ~ [0.668, 1.219])
    starburst(fx, 'fx_star3', [0.565, 1.105], -0.395, 0.200, 0.35, 8, fx.goldHot, fx.crimsonHot, fx.core, 1.10, true);
    // crisp blade-aligned spikes shooting out of the actual sword tip
    const tipC = [tip.x, tip.z];
    const bladeAng = Math.atan2(Math.cos(0.76), Math.sin(0.76)); // XZ direction of blade (weaponA 0.76)
    spike(fx.core, 'fx_tip3_a', tipC, bladeAng, 0.0, 0.100, 0.022, 0.6, -0.425, 8);
    spike(fx.goldHot, 'fx_tip3_b', tipC, bladeAng + 2.35, 0.0, 0.085, 0.016, 0.6, -0.42, 8);
    spike(fx.crimsonHot, 'fx_tip3_c', tipC, bladeAng - 2.35, 0.0, 0.085, 0.016, 0.6, -0.42, 8);
    spike(fx.goldHot, 'fx_tip3_d', tipC, bladeAng + Math.PI, 0.0, 0.070, 0.016, 0.6, -0.42, 8);
    // micro sparks flung off the flare
    const ms = [[0.735, 1.22, 0.010], [0.46, 1.32, 0.011], [0.752, 0.95, 0.009], [0.43, 0.88, 0.012], [0.67, 0.83, 0.010], [0.31, 1.31, 0.010], [0.77, 1.09, 0.008]];
    for (let k = 0; k < ms.length; k++) fxEmber(k % 2 ? fx.sparkRed : fx.goldHot, 'fx_star3_mote', ms[k][0], ms[k][1], ms[k][2], -0.36);
    // trailing embers along / below the sweep
    const em = [
      [0.71, 1.02, 0.012, 'g', 0.7, -0.4], [0.67, 0.87, 0.016, 'r', 0.5, -0.8], [0.74, 0.73, 0.010, 'g', 0.8, -0.5],
      [0.57, 0.66, 0.018, 'y', 0.4, -0.9], [0.49, 0.50, 0.012, 'r', 0.2, -1.0], [0.66, 0.44, 0.014, 'g', 0.6, -0.7],
      [0.31, 0.45, 0.010, 'r', 0.0, -1.0], [0.74, 0.31, 0.009, 'y', 0.7, -0.6], [0.19, 0.78, 0.012, 'g', 0.1, -0.9],
      [-0.36, 1.02, 0.011, 'r', -0.5, -0.8],
    ];
    for (let k = 0; k < em.length; k++) {
      const e = em[k];
      const mat = e[3] === 'g' ? fx.sparkGold : (e[3] === 'r' ? fx.sparkRed : fx.core);
      fxEmber(mat, 'fx_c3_ember', e[0], e[1], e[2], k < 4 ? -0.33 : -0.29, e[4] * 0.5, e[5] * 0.55);
    }
    // a few residual dash lines far left (fading)
    clStreak(fx.gold, 'fx_dash3a', [-0.72, 0.30], [-0.36, 0.34], 0.024, 0.6, -0.29, 0.62, 12);
    clStreak(fx.crimson, 'fx_dash3b', [-0.70, 0.56], [-0.36, 0.61], 0.022, 0.6, -0.27, 0.62, 12);
    clStreak(fx.amberDim, 'fx_dash3c', [-0.62, 0.20], [-0.34, 0.22], 0.018, 0.6, -0.26, 0.62, 10);
    addPointLight('fx_c3_light', [0.42, -0.45, 1.0], 40, [1.0, 0.68, 0.34], 0.4);
  }

  if (i === 4) {
    // --- CRIMSON CROSS SLASH: fading gold overhead arc + vivid crimson descending arc ---
    // gold remnant (upper-left -> upper-right)
    const ctrG = [0.03, 0.60];
    slashArc(fx, 'fx_arc4g', ctrG, 0.66, {
      Ro: 0.80, hw: 0.095, sweep: 1.72, thick: 0.028, y: -0.185, yTilt: -0.2,
      outerMat: fx.crimsonDim, edgeMat: fx.crimson, hotMat: fx.goldDeep, coreMat: fx.gold,
    });
    // crimson descending cross arc (head at follow-through tip ~ [0.645, 0.195])
    const ctrC = [0.10, 0.60];
    slashArc(fx, 'fx_arc4c', ctrC, -0.62, {
      Ro: 0.67, hw: 0.155, sweep: 2.15, thick: 0.032, y: -0.24, yTilt: -0.2,
      outerMat: fx.crimson, edgeMat: fx.crimsonHot, hotMat: fx.crimsonHot, coreMat: fx.goldHot,
    });
    // thin gold inner filament following the crimson arc (gold-crimson fusion)
    crescent(fx.gold, 'fx_arc4c_fil', ctrC, 0.67 - 0.155 * 0.30, -0.62 + 2.15 * 0.80, -0.62 + 0.05, 0.155 * 0.10, 0.032, -0.305, -0.2, 20);

    // big starburst where the two arcs cross
    starburst(fx, 'fx_star4', [0.44, 1.04], -0.40, 0.210, 0.20, 8, fx.goldHot, fx.crimsonHot, fx.core, 1.10, true);
    // small follow-through flare at the blade tip (low right)
    starburst(fx, 'fx_tip4', [0.635, 0.26], -0.36, 0.086, 0.48, 6, fx.goldHot, fx.crimsonHot, fx.core, 0.9, false);

    // falling embers / shard motes across the right + lower area
    const em = [
      [0.72, 0.90, 0.011, 'g', 0.7, -0.5], [0.66, 0.72, 0.015, 'r', 0.5, -0.8], [0.74, 0.52, 0.011, 'y', 0.6, -0.7],
      [0.52, 0.62, 0.017, 'g', 0.2, -1.0], [0.38, 0.74, 0.012, 'r', 0.0, -1.0], [0.24, 0.90, 0.010, 'g', -0.2, -0.9],
      [0.58, 0.36, 0.013, 'y', 0.4, -0.9], [0.70, 0.14, 0.010, 'r', 0.6, -0.6], [0.20, 0.52, 0.011, 'g', -0.1, -1.0],
      [0.36, 0.24, 0.012, 'r', 0.1, -1.0], [0.16, 1.24, 0.010, 'g', -0.2, -0.8], [0.62, 1.20, 0.011, 'y', 0.3, -0.7],
    ];
    for (let k = 0; k < em.length; k++) {
      const e = em[k];
      const mat = e[3] === 'g' ? fx.sparkGold : (e[3] === 'r' ? fx.sparkRed : fx.core);
      fxEmber(mat, 'fx_c4_ember', e[0], e[1], e[2], k < 6 ? -0.33 : -0.29, e[4] * 0.5, e[5] * 0.55);
    }
    // ground shock + kicked-up dust sparks
    shockArc(fx.goldDeep, 'fx_ground4', [0.05, 0.03], 0.40, 0.09, 0.10, Math.PI - 0.10, 0.022, 0.5, -0.30, 24, 0.55);
    shockArc(fx.crimson, 'fx_ground4b', [0.05, 0.03], 0.48, 0.105, 0.20, Math.PI - 0.22, 0.014, 0.5, -0.29, 22, 0.6);
    const gs = [[-0.34, 0.09, 0.09, -0.6], [-0.12, 0.10, 0.10, -0.2], [0.36, 0.08, 0.08, 0.5]];
    for (let k = 0; k < gs.length; k++) {
      const g = gs[k];
      clStreak(k % 2 ? fx.crimsonHot : fx.goldDeep, 'fx_kick4', [g[0], g[1]], [g[0] + g[3] * g[2], g[1] + g[2]], 0.011, 0.6, -0.27, 0.55, 7);
    }
    addPointLight('fx_c4_light', [0.36, -0.45, 0.88], 34, [1.0, 0.50, 0.30], 0.4);
  }

  if (i === 5) {
    // --- aftermath: thinning gold + crimson arc remnants, collapsing flare, ember rain ---
    const ctrG = [0.03, 0.60];
    slashArc(fx, 'fx_arc5g', ctrG, 0.84, {
      Ro: 0.80, hw: 0.060, sweep: 1.12, thick: 0.024, y: -0.19, yTilt: -0.2,
      outerMat: fx.crimsonDim, edgeMat: fx.amberDim, hotMat: fx.amberDim, coreMat: fx.goldDeep,
    });
    const ctrC = [0.09, 0.60];
    slashArc(fx, 'fx_arc5c', ctrC, -0.66, {
      Ro: 0.635, hw: 0.095, sweep: 1.55, thick: 0.026, y: -0.24, yTilt: -0.2,
      outerMat: fx.crimsonDim, edgeMat: fx.crimson, hotMat: fx.crimson, coreMat: fx.goldDeep,
    });
    // small collapsing flare drifting down-right of the knight
    starburst(fx, 'fx_star5', [0.60, 0.72], -0.35, 0.080, 0.55, 6, fx.goldDeep, fx.crimsonHot, fx.goldHot, 0.9, true);
    // falling embers
    const em = [
      [0.64, 0.46, 0.013, 'g', 0.4, -0.9], [0.72, 0.30, 0.010, 'r', 0.6, -0.7], [0.50, 0.34, 0.012, 'y', 0.2, -1.0],
      [0.40, 0.56, 0.011, 'g', 0.0, -1.0], [0.22, 0.40, 0.011, 'r', -0.1, -1.0], [0.58, 0.16, 0.010, 'g', 0.4, -0.8],
      [0.30, 0.20, 0.012, 'y', 0.0, -1.0], [0.74, 0.62, 0.009, 'g', 0.6, -0.6], [0.14, 0.72, 0.010, 'r', -0.2, -0.9],
      [-0.16, 0.30, 0.010, 'g', -0.3, -0.8], [0.44, 1.06, 0.010, 'r', 0.1, -0.9],
    ];
    for (let k = 0; k < em.length; k++) {
      const e = em[k];
      const mat = e[3] === 'g' ? fx.sparkGold : (e[3] === 'r' ? fx.sparkRed : fx.goldHot);
      fxEmber(mat, 'fx_c5_ember', e[0], e[1], e[2], k < 5 ? -0.32 : -0.28, e[4] * 0.5, e[5] * 0.55);
    }
    // ground embers
    fxEmber(fx.goldDeep, 'fx_g5a', 0.44, 0.055, 0.012, -0.27);
    fxEmber(fx.crimson, 'fx_g5b', -0.38, 0.06, 0.011, -0.27);
    fxEmber(fx.amberDim, 'fx_g5c', 0.12, 0.045, 0.009, -0.27);
    addPointLight('fx_c5_light', [0.30, -0.45, 0.72], 13, [1.0, 0.55, 0.32], 0.4);
  }

  if (i === 6) {
    // --- recovery: last thin wisp arc + a few lingering motes ---
    crescent(fx.amberDim, 'fx_wisp6', [0.06, 0.60], 0.62, 1.85, 1.28, 0.013, 0.02, -0.2, -0.2, 18);
    crescent(fx.crimsonDim, 'fx_wisp6b', [0.10, 0.60], 0.54, 1.66, 1.30, 0.010, 0.02, -0.19, -0.2, 16);
    fxEmber(fx.goldDeep, 'fx_m6a', 0.62, 0.92, 0.011, -0.30, 0.2, -0.9);
    fxEmber(fx.crimson, 'fx_m6b', 0.70, 0.58, 0.010, -0.30, 0.3, -0.8);
    fxEmber(fx.amberDim, 'fx_m6c', 0.48, 0.38, 0.009, -0.29, 0.1, -0.9);
    fxEmber(fx.goldDeep, 'fx_m6d', -0.30, 0.42, 0.009, -0.29, -0.2, -0.9);
    fxEmber(fx.crimson, 'fx_m6e', 0.30, 1.16, 0.008, -0.29, 0.0, -0.9);
    fxEmber(fx.sparkGold, 'fx_m6f', 0.56, 0.70, 0.010, -0.30, 0.2, -0.9);
    fxEmber(fx.crimsonDim, 'fx_m6g', 0.40, 1.24, 0.008, -0.29, 0.0, -0.9);
    fxEmber(fx.goldDeep, 'fx_m6h', 0.20, 0.30, 0.008, -0.29, -0.1, -0.9);
  }
  // i === 7: clean recovery, no VFX.
}

// ===========================================================================
// Render loop
// ===========================================================================

function removeObjects(objs) {
  for (let i = 0; i < objs.length; i++) {
    const ob = objs[i];
    const me = ob.data;
    try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
    try { if (me && me.users === 0) D.meshes.remove(me); } catch (e) {}
  }
}

function rigObjects(rig) {
  let out = [];
  for (const k of Object.keys(rig)) {
    if (Array.isArray(rig[k])) out = out.concat(rig[k]);
  }
  return out;
}

// ===========================================================================
// Main
// ===========================================================================

await buildStage();
const MATS = buildMaterials();
const rig = buildKnight(MATS.knight);
const frames = [];
const diag = [];
const frameInfo = [];
for (let i = 0; i < 8; i++) {
  const pose = CRIT_POSES[i];
  const info = applyPose(rig, pose, diag, `${STYLE}#${i}`);
  buildCritFX(i, info, MATS.fx);
  C.view_layer.update();
  const path = `${FRAME_DIR}/${STYLE}_${i}.png`;
  const r = await ba.render.frame({ path });
  frames.push(path);
  const fxCount = fxBucket.length + fxLights.length;
  clearFX();
  frameInfo.push({
    i,
    phase: +(i / 7).toFixed(4),
    tip: [info.tip.x, info.tip.y, info.tip.z].map((v) => +v.toFixed(3)),
    fx_objects: fxCount,
    render: r && r.stats ? { mean_luma: r.stats.mean_luma ?? null } : null,
  });
}
// Keep the source frame index explicit: buildCritFX writes crit_slash_i.png and
// the assembler expects crit_slash_0..7.png, which is exactly the pattern above.
const sheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_${STYLE}.png`,
  images: frames,
  cols: 4,
  tile_width: 320,
});
removeObjects(rigObjects(rig));

return {
  style: STYLE,
  camera: { location: [stageCam.location.x, stageCam.location.y, stageCam.location.z], ortho_scale: ORTHO_SCALE, res: RES },
  frames,
  diag,
  sheet: { path: sheet.path, width: sheet.width, height: sheet.height, cells: sheet.cells },
  frameInfo,
};
