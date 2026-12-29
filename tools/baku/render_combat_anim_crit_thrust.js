// Baku Psychoscript: renders the SPECIALIZED CRIT flipbook strip for the
// "thrust" (lance) combat style — an explosive golden-charged critical lance
// charge. Self-contained: builds the articulated chibi lancer from separate
// beveled primitive parts, drives a per-frame crit pose table (8 frames,
// phase 0.0 -> 1.0), layers 3D emissive critical VFX (golden charge rings +
// gathered spearhead light, cyan-white + gold piercing beam, impact ring +
// starburst at the tip, shock streaks + dust at the feet, embers), renders
// 320x320 RGBA EEVEE frames with transparent film + AgX + compositor bloom,
// tiles a QA contact sheet, and assembles the final strip via
// tools/baku/assemble_combat_anim_crit_thrust.sh (ImageMagick `magick`).
//
// Run (render 8 frames + QA sheet):
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-crit-thrust script \
//     --timeout_ms 600000 --root <repo> \
//     tools/baku/render_combat_anim_crit_thrust.js
// (always wrapped in /tmp/opencode/baku_slot_run.sh in multi-worker runs)
//
// Assemble strip, verify dimensions/alpha bbox/margins, build dark preview:
//   bash tools/baku/assemble_combat_anim_crit_thrust.sh
//
// Outputs:
//   /tmp/baku_canim_crit_thrust/crit_thrust_0..7.png  (320x320 RGBA frames)
//   /tmp/baku_qa/sheet_anim_crit_thrust.png           (4x2 QA contact sheet)
//   assets/animations/combat/crit_thrust.png          (2560x320 RGBA strip)
//   /tmp/baku_qa/preview_anim_crit_thrust.png         (dark-bg preview)
//
// LOCKED ANCHOR / CAMERA CONTRACT (identical every frame & to the normal strip):
//   - Ortho camera at [0, -6, 0.68] looking +Y, target [0, 0, 0.68],
//     ortho_scale 1.7 => 320 px / 1.7 world units = 188.235 px per unit.
//   - World x=0 -> pixel x=160. Ground z=0 -> pixel y=288.
//   - Character faces +X, root centered near x=0 (short lunge dash +XX during
//     active frames, recoils to 0). Boot soles rest on z=0 every grounded frame.
//   - Frame i (0..7) is rendered at phase = i/7:
//       i0 ready + charge ring igniting | i1 deep crouch windup, ring + light peak
//       i2 explosive launch + beam forming | i3 full lunge, piercing streak +
//       impact ring/starburst | i4 max extension + peak starburst/shock halo |
//       i5 recoil, beam fading + broken ring | i6 recovery, embers |
//       i7 clean ready (same pose as i0, no VFX)
//
// Crit direction vs normal thrust:
//   - Deeper crouch, wider stance, longer body lunge; spearhead light gathers
//     inside concentric golden charge rings behind the fighter.
//   - Signature beam is a multi-layer gold sheath + deep blue + cyan + white
//     core with side sheaths, shock diamonds and wake lines (much taller,
//     longer and more saturated than the normal strip's single cyan streak).
//   - Golden impact ring + inner cyan ring + cardinal/diagonal starburst rays
//     + expanding shock arcs at the far right, dust puffs + ground shock
//     streaks at the feet, rising embers on recovery.

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const FRAME_DIR = '/tmp/baku_canim_crit_thrust';
const QA_DIR = '/tmp/baku_qa';
const STYLE = 'crit_thrust';

const RES = 320;
const ORTHO_SCALE = 1.7;
const CAM_Z = 0.68;

// Safe FX bounding box in world (x, z) so content + bloom keeps >= 6 px
// transparent margin on all sides of the 320x320 cell (x=0 -> px 160,
// z=0 -> px y 288, 1 world unit = 188.235 px).
const FXB = { x0: -0.770, x1: 0.790, z0: 0.032, z1: 1.440 };

// ===========================================================================
// Scene / material helpers
// ===========================================================================

function clearAll() {
  const objs = Array.from(D.objects);
  for (let i = 0; i < objs.length; i++) {
    try { D.objects.remove(objs[i], { do_unlink: true }); } catch (e) {}
  }
  const groups = ['meshes', 'materials', 'lights', 'cameras', 'curves', 'worlds', 'images', 'node_groups'];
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

let allMats = [];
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
  allMats.push(m);
  return m;
}

function setEmit(mat, strength) {
  const bs = mat.node_tree.nodes.get('Principled BSDF');
  if (bs) bs.inputs.get('Emission Strength').default_value = strength;
  try { mat.node_tree.update_tag(); } catch (e) {}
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

function boxWithM(mat, size, M, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const S = Matrix.Diagonal([size[0], size[1], size[2], 1]);
  ob.data.transform(M.matmul(S));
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

// Flowing cape sheet authored in cape-local frame (origin at upper-back
// attach point). Extends backward (-X) and down (-Z).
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
    const t = D.node_groups.new('CritComp', 'CompositorNodeTree');
    t.interface.new_socket({ name: 'Image', in_out: 'OUTPUT', socket_type: 'NodeSocketColor' });
    const rl = t.nodes.new('CompositorNodeRLayers');
    const gl = t.nodes.new('CompositorNodeGlare');
    gl.inputs.get('Type').default_value = 'Bloom';
    try { gl.inputs.get('Quality').default_value = 'Medium'; } catch (e) {}
    gl.inputs.get('Threshold').default_value = 0.65;
    try { gl.inputs.get('Smoothness').default_value = 0.3; } catch (e) {}
    gl.inputs.get('Strength').default_value = 0.32;
    gl.inputs.get('Size').default_value = 0.30;
    try { gl.inputs.get('Saturation').default_value = 1.0; } catch (e) {}
    const out = t.nodes.new('NodeGroupOutput');
    t.links.new(rl.outputs.get('Image'), gl.inputs.get('Image'));
    t.links.new(gl.outputs.get('Image'), out.inputs.get('Image'));
    C.scene.compositing_node_group = t;
    C.scene.render.use_compositing = true;
    return true;
  } catch (e) {
    try { C.scene.render.use_compositing = false; } catch (e2) {}
    return false;
  }
}

async function buildStage() {
  await ba.session.reset({});
  clearAll();
  allMats = [];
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
  try { scene.view_settings.exposure = 0.08; } catch (e) {}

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
  // warm key (front-right-above, camera side), cool fill (front-left low),
  // cool rim (behind, high) — same miniature look as the normal strips.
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

  const bloomOK = setupBloom();
  C.view_layer.update();
  return bloomOK;
}

function buildMaterials() {
  const M = { char: {}, fx: {} };
  // --- crit lancer (same palette/identity as the normal thrust lancer) ---
  M.char = {
    gold: makeMat('ThGold', '#e6b64e', 0.26, 0.85),
    goldDark: makeMat('ThGoldDark', '#b0802c', 0.34, 0.80),
    blue: makeMat('ThBlue', '#2c55b8', 0.42, 0.25),
    blueDark: makeMat('ThBlueDark', '#1f3a7a', 0.60, 0.06),
    navy: makeMat('ThNavy', '#1b2a52', 0.74, 0.0),
    cape: makeMat('ThCape', '#132c68', 0.66, 0.0),
    capeTrim: makeMat('ThCapeTrim', '#1b3a80', 0.66, 0.0),
    steel: makeMat('ThSteel', '#c8d5e6', 0.24, 0.88),
    skin: makeMat('ThSkin', '#eeb992', 0.60, 0.0),
    leather: makeMat('ThLeather', '#5f4028', 0.80, 0.0),
    shaft: makeMat('ThShaft', '#27448f', 0.40, 0.30),
    plume: makeMat('ThPlume', '#3f7bf0', 0.55, 0.0),
    eye: makeMat('ThEye', '#161d30', 0.40, 0.0),
    bladeGlow: makeMat('ThCritBladeGlow', '#101a2a', 0.30, 0.0, '#b8e6ff', 4.0),
  };
  // --- emissive crit VFX (dark base so diffuse light never washes them out;
  //     AgX + light bloom keeps gold/amber/cyan layering saturated) ---
  // NOTE: emission strengths are deliberately ~0.9-2.2 (not 3-5): a swatch
  // test under AgX Medium High Contrast showed that AgX desaturates bright
  // emitters toward pale peach/white, while ~1.0-1.5 keeps deep amber-gold,
  // rich blue and cyan. Bloom then adds glow only to the hottest layers.
  M.fx = {
    goldDeep: makeMat('FxGoldDeep', '#1a0e04', 0.6, 0.0, '#ff8608', 0.98),
    gold: makeMat('FxGold', '#1a0e04', 0.6, 0.0, '#ff9e10', 1.20),
    goldHot: makeMat('FxGoldHot', '#1a0e04', 0.6, 0.0, '#ffba28', 1.55),
    goldCore: makeMat('FxGoldCore', '#1a0e04', 0.6, 0.0, '#ffde82', 2.25),
    blue: makeMat('FxBlue', '#0a1a30', 0.6, 0.0, '#1545ff', 1.18),
    cyan: makeMat('FxCyan', '#0a1a30', 0.6, 0.0, '#229fff', 1.68),
    core: makeMat('FxCore', '#0a1a30', 0.6, 0.0, '#e6f5ff', 2.60),
    spark: makeMat('FxSpark', '#0a1a30', 0.6, 0.0, '#8fd6ff', 1.90),
    ember: makeMat('FxEmber', '#1a0c04', 0.6, 0.0, '#ff6410', 1.25),
    dust: makeDustMat(),
  };
  return M;
}

// Warm, lightly self-lit golden dust material (opaque, so it stays readable
// over the dark UI background; reads as sunlit dust clouds, not grey smoke).
let dustBlendOK = 'opaque-cluster';
function makeDustMat() {
  const m = D.materials.new('FxDust');
  m.use_nodes = true;
  const bs = m.node_tree.nodes.get('Principled BSDF');
  bs.inputs.get('Base Color').default_value = [...lin('#dcb682'), 1];
  bs.inputs.get('Roughness').default_value = 1.0;
  bs.inputs.get('Metallic').default_value = 0.0;
  bs.inputs.get('Emission Color').default_value = [...lin('#ffb656'), 1];
  bs.inputs.get('Emission Strength').default_value = 0.55;
  m.diffuse_color = [...lin('#dcb682'), 1];
  allMats.push(m);
  return m;
}

// ===========================================================================
// Character builder — lancer (identical geometry/proportions to normal thrust)
// ===========================================================================

function buildLancer(Mc) {
  const rig = {
    torso: [], head: [], cape: [],
    upperR: [], foreR: [], upperL: [], foreL: [],
    thighR: [], shinR: [], footR: [], thighL: [], shinL: [], footL: [],
    weapon: [], glow: [], shield: [],
    tipZ: 0.36, shieldGripBack: 0.05,
  };
  const sec = (arr, fn) => { bucket = arr; fn(); };

  sec(rig.torso, () => {
    boxAt(Mc.navy, [0.21, 0.195, 0.145], [0, 0, 0.005], null, 0.03, 'th_pelvis');
    ringLoft(Mc.blueDark, [
      { z: -0.085, rx: 0.148, ry: 0.128 },
      { z: -0.020, rx: 0.140, ry: 0.122 },
    ], 10, false, 'th_faulds');
    ringLoft(Mc.gold, [
      { z: -0.098, rx: 0.153, ry: 0.132 },
      { z: -0.070, rx: 0.151, ry: 0.131 },
    ], 10, false, 'th_faulds_trim');
    boxAt(Mc.blue, [0.05, 0.125, 0.115], [0.112, 0, -0.055], [0, 0.08, 0], 0.02, 'th_tasset');
    boxAt(Mc.gold, [0.054, 0.13, 0.03], [0.124, 0, -0.108], [0, 0.08, 0], 0.008, 'th_tasset_trim');
    ringLoft(Mc.leather, [
      { z: 0.030, rx: 0.140, ry: 0.124 },
      { z: 0.076, rx: 0.145, ry: 0.129 },
    ], 10, false, 'th_belt');
    boxAt(Mc.gold, [0.058, 0.056, 0.058], [0.136, 0, 0.054], [0, Math.PI / 4, 0], 0.008, 'th_buckle');
    ringLoft(Mc.blue, [
      { z: 0.060, rx: 0.135, ry: 0.119 },
      { z: 0.100, rx: 0.160, ry: 0.138 },
      { z: 0.190, rx: 0.178, ry: 0.152 },
      { z: 0.262, rx: 0.158, ry: 0.136 },
      { z: 0.305, rx: 0.100, ry: 0.090 },
    ], 10, false, 'th_breastplate');
    ringLoft(Mc.gold, [
      { z: 0.058, rx: 0.144, ry: 0.126 },
      { z: 0.094, rx: 0.152, ry: 0.131 },
    ], 10, false, 'th_waist_trim');
    ringLoft(Mc.gold, [
      { z: 0.214, rx: 0.171, ry: 0.146 },
      { z: 0.244, rx: 0.167, ry: 0.143 },
    ], 10, false, 'th_chest_band');
    ringLoft(Mc.gold, [
      { z: 0.282, rx: 0.104, ry: 0.094 },
      { z: 0.328, rx: 0.088, ry: 0.084 },
    ], 8, false, 'th_collar');
    icoAt(Mc.gold, [0.046, 0.028, 0.046], [0.100, -0.140, 0.190], null, 1, 'th_emblem');
    icoAt(Mc.plume, [0.020, 0.016, 0.020], [0.110, -0.156, 0.190], null, 1, 'th_emblem_gem');
    for (const sy of [-1, 1]) {
      icoAt(Mc.gold, [0.112, 0.102, 0.090], [0, sy * 0.228, 0.278], null, 2, 'th_pauldron_top');
      boxAt(Mc.blue, [0.168, 0.122, 0.076], [0, sy * 0.266, 0.224], [sy * 0.38, 0, 0], 0.02, 'th_pauldron_low');
      boxAt(Mc.gold, [0.178, 0.032, 0.082], [0, sy * 0.292, 0.202], [sy * 0.38, 0, 0], 0.008, 'th_pauldron_trim');
      icoAt(Mc.gold, [0.032, 0.032, 0.032], [0, sy * 0.230, 0.356], null, 1, 'th_pauldron_stud');
    }
  });

  sec(rig.cape, () => {
    sail(Mc.cape, 'th_cape', { len: 0.27, drop: 0.33, w0: 0.09, w1: 0.195, nu: 6, nv: 4 });
    sail(Mc.capeTrim, 'th_cape_trim', { len: 0.23, drop: 0.27, w0: 0.065, w1: 0.16, nu: 5, nv: 3 });
  });

  sec(rig.head, () => {
    limb(Mc.skin, [0, 0, -0.015], [0.006, 0, 0.045], 0.048, 0.046, 8, 'th_neck');
    icoAt(Mc.skin, [0.100, 0.098, 0.108], [0.012, 0, 0.085], null, 2, 'th_head', true);
    for (const sy of [-1, 1]) {
      icoAt(Mc.eye, [0.014, 0.011, 0.021], [0.092, sy * 0.046, 0.088], null, 1, 'th_eye');
      boxAt(Mc.blueDark, [0.038, 0.014, 0.012], [0.096, sy * 0.046, 0.118], [0, 0.16, -sy * 0.10], 0, 'th_brow');
    }
    icoAt(Mc.gold, [0.121, 0.116, 0.093], [-0.012, 0, 0.168], null, 2, 'th_helm_dome', true);
    ringLoftWithM(Mc.goldDark, [
      { z: 0.150, rx: 0.124, ry: 0.119, cx: -0.012, cy: 0 },
      { z: 0.184, rx: 0.122, ry: 0.117, cx: -0.012, cy: 0 },
    ], 12, false, 'th_helm_band');
    for (const sy of [-1, 1]) {
      boxAt(Mc.blue, [0.086, 0.030, 0.086], [0.020, sy * 0.103, 0.104], [0, 0.10, 0], 0.012, 'th_cheek');
    }
    boxAt(Mc.gold, [0.022, 0.024, 0.078], [0.104, 0, 0.120], null, 0.006, 'th_noseguard');
    boxAt(Mc.gold, [0.05, 0.036, 0.042], [0.028, 0, 0.242], [0, 0.2, 0], 0.008, 'th_crest_holder');
    tubePolyline(Mc.plume, [
      [0.026, 0, 0.248],
      [-0.016, 0, 0.296],
      [-0.086, 0, 0.290],
      [-0.156, 0, 0.232],
      [-0.204, 0, 0.140],
      [-0.220, 0, 0.062],
    ], [0.036, 0.050, 0.054, 0.048, 0.034, 0.010], 7, [0, 1, 0], 'th_plume');
    tubePolyline(Mc.plume, [
      [0.018, 0.0, 0.272],
      [-0.044, 0.0, 0.318],
      [-0.116, 0.0, 0.300],
      [-0.172, 0.0, 0.244],
    ], [0.022, 0.030, 0.026, 0.006], 5, [0, 1, 0], 'th_plume_top');
  });

  const armGeo = (sy, arrU, arrF, isRight) => {
    const tag = isRight ? 'r' : 'l';
    sec(arrU, () => {
      limb(Mc.blue, [0, 0, 0.012], [0, 0, -0.20], 0.067, 0.055, 8, 'th_uarm_' + tag);
      limb(Mc.gold, [0, 0, -0.152], [0, 0, -0.180], 0.062, 0.062, 8, 'th_uarm_cuff_' + tag);
    });
    sec(arrF, () => {
      limb(Mc.gold, [0, 0, 0.022], [0, 0, -0.006], 0.070, 0.068, 8, 'th_elbow_cuff_' + tag);
      limb(Mc.steel, [0, 0, 0.010], [0, 0, -0.168], 0.062, 0.050, 8, 'th_vambrace_' + tag);
      limb(Mc.gold, [0, 0, -0.148], [0, 0, -0.174], 0.056, 0.054, 8, 'th_wrist_cuff_' + tag);
      icoAt(Mc.gold, [0.049, 0.049, 0.053], [0, 0, -0.190], null, 1, 'th_hand_' + tag);
    });
  };
  armGeo(-1, rig.upperR, rig.foreR, true);
  armGeo(1, rig.upperL, rig.foreL, false);

  sec(rig.weapon, () => {
    limb(Mc.shaft, [0, 0, -0.48], [0, 0, 0.200], 0.020, 0.020, 8, 'th_shaft');
    icoAt(Mc.gold, [0.028, 0.028, 0.036], [0, 0, -0.486], null, 1, 'th_butt_cap');
    limb(Mc.gold, [0, 0, -0.482], [0, 0, -0.525], 0.020, 0.004, 6, 'th_butt_spike');
    limb(Mc.leather, [0, 0, -0.068], [0, 0, 0.060], 0.026, 0.026, 8, 'th_grip');
    for (const bz of [-0.105, 0.088, 0.156]) {
      limb(Mc.gold, [0, 0, bz - 0.013], [0, 0, bz + 0.013], 0.026, 0.026, 8, 'th_band');
    }
    limb(Mc.gold, [0, 0, 0.180], [0, 0, 0.212], 0.030, 0.048, 8, 'th_blade_collar');
    boxAt(Mc.gold, [0.108, 0.038, 0.026], [0, 0, 0.200], null, 0.008, 'th_quillon');
    diamondBlade(Mc.steel, [
      { z: 0.206, hw: 0.022, ht: 0.012 },
      { z: 0.234, hw: 0.052, ht: 0.016 },
      { z: 0.286, hw: 0.046, ht: 0.012 },
      { z: 0.336, hw: 0.022, ht: 0.007 },
      { z: 0.362, hw: 0.002, ht: 0.002 },
    ], null, 'th_blade', false);
    limb(Mc.plume, [0, 0.026, 0.176], [0.024, 0.034, 0.124], 0.019, 0.017, 6, 'th_tassel_1');
    limb(Mc.plume, [0.024, 0.034, 0.124], [0.012, 0.036, 0.068], 0.017, 0.005, 6, 'th_tassel_2');
  });

  sec(rig.glow, () => {
    diamondBlade(Mc.bladeGlow, [
      { z: 0.212, hw: 0.026, ht: 0.018 },
      { z: 0.238, hw: 0.058, ht: 0.022 },
      { z: 0.290, hw: 0.051, ht: 0.017 },
      { z: 0.340, hw: 0.025, ht: 0.010 },
      { z: 0.368, hw: 0.002, ht: 0.002 },
    ], null, 'th_blade_glow', false);
  });

  sec(rig.shield, () => {
    limb(Mc.gold, [0, -0.012, 0], [0, 0.030, 0], 0.136, 0.136, 16, 'th_buckler_rim');
    limb(Mc.blue, [0, -0.030, 0], [0, 0.004, 0], 0.114, 0.114, 16, 'th_buckler_face');
    icoAt(Mc.gold, [0.042, 0.028, 0.042], [0, -0.040, 0], null, 1, 'th_buckler_boss');
    for (let k = 0; k < 4; k++) {
      const a = Math.PI / 4 + k * Math.PI / 2;
      icoAt(Mc.gold, [0.016, 0.012, 0.016], [Math.cos(a) * 0.078, -0.033, Math.sin(a) * 0.078], null, 1, 'th_buckler_stud');
    }
  });

  const legGeo = (sy, thighArr, shinArr, footArr) => {
    const tag = sy < 0 ? 'r' : 'l';
    sec(thighArr, () => {
      limb(Mc.navy, [0, 0, 0.015], [0, 0, -0.21], 0.084, 0.066, 8, 'th_thigh_' + tag);
    });
    sec(shinArr, () => {
      icoAt(Mc.gold, [0.068, 0.066, 0.064], [0.006, 0, 0.0], null, 1, 'th_knee_' + tag);
      icoAt(Mc.blue, [0.030, 0.030, 0.030], [0.060, 0, 0.0], null, 1, 'th_knee_stud_' + tag);
      limb(Mc.steel, [0, 0, 0.0], [0, 0, -0.19], 0.066, 0.052, 8, 'th_greave_' + tag);
      limb(Mc.gold, [0, 0, -0.162], [0, 0, -0.190], 0.058, 0.060, 8, 'th_ankle_cuff_' + tag);
    });
    sec(footArr, () => {
      boxAt(Mc.blue, [0.21, 0.125, 0.085], [0.045, 0, -0.045], null, 0.022, 'th_boot_' + tag);
      boxAt(Mc.gold, [0.075, 0.128, 0.060], [0.115, 0, -0.052], null, 0.015, 'th_toecap_' + tag);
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
  const ez = cpV(P).sub(Q).normalized();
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

// exact boot silhouette corners in foot-local (x, z) at bottom (ankle origin).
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

function applyPose(rig, pose, diag, label, bladeGlowMat) {
  const P = new Vector(pose.pelvis);
  const Mt = T(P.x, P.y, P.z).matmul(RY(pose.lean)).matmul(RZ(pose.twist || 0)).matmul(RX(pose.roll || 0));
  setAll(rig.torso, Mt);
  const Mh = Mt.matmul(T(0, 0, 0.33)).matmul(RY(pose.headPitch || 0));
  setAll(rig.head, Mh);
  const Mc = Mt.matmul(T(0, 0, 0.285)).matmul(RY(pose.cape ?? 0));
  setAll(rig.cape, Mc);

  // right arm (near camera, weapon)
  const SR = tfV(Mt, [0, -0.205, 0.265]);
  const HR = new Vector(pose.handR);
  const rR = ik2(SR, HR, 0.20, 0.19, new Vector(pose.elbowR || [0.1, -0.3, -1]));
  if (rR.clamped) diag.push(`${label}: armR clamped (target ${pose.handR.join(',')}, distErr ${rR.err.toFixed(3)})`);
  setAll(rig.upperR, segMatrix(SR, rR.elbow, [0, 0, 1]));
  setAll(rig.foreR, segMatrix(rR.elbow, rR.wrist, [0, 0, 1]));
  const Mw = T(rR.wrist.x, rR.wrist.y, rR.wrist.z).matmul(RY(pose.weaponA)).matmul(RX(pose.weaponT || 0));
  setAll(rig.weapon, Mw);
  setAll(rig.glow, Mw);
  for (let i = 0; i < rig.glow.length; i++) rig.glow[i].hide_render = !pose.glow;
  if (pose.glow) setEmit(bladeGlowMat, pose.glowStrength || 4.0);
  const tip = tfV(Mw, [0, 0, rig.tipZ]);
  const butt = tfV(Mw, [0, 0, -0.48]);
  const handW = rR.wrist;

  // left arm + buckler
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
// Crit pose table (8 frames at phase = i/7)
//   0 ready (+ charge igniting) | 1 deep crouch windup peak | 2 launch |
//   3 signature full lunge | 4 peak impact / max extension | 5 recoil |
//   6 recovery | 7 clean ready (= 0)
// ===========================================================================

const READY_POSE = {
  pelvis: [0.0, 0, 0.44], lean: 0.10, twist: -0.10, roll: 0.0, headPitch: 0.0, cape: 0.14,
  footR: { x: 0.07, y: -0.11, pitch: 0 }, footL: { x: -0.10, y: 0.11, pitch: 0 },
  handR: [0.26, -0.22, 0.635], weaponA: 0.34, weaponT: 0.12, elbowR: [0.2, -0.3, -1],
  shield: { pos: [0.13, -0.045, 0.495], yaw: 1.0, tiltY: 0.04, tiltX: 0.0 }, glow: false,
};

const CRIT_POSES = [
  { ...READY_POSE, pelvis: [0.0, 0, 0.435], lean: 0.11 },
  { // 1 deep crouch windup peak: coiled low, spear cocked far back, buckler tucked
    pelvis: [-0.11, 0, 0.30], lean: 0.22, twist: -0.34, roll: 0.0, headPitch: 0.22, cape: 0.38,
    footR: { x: 0.115, y: -0.115, pitch: 0 }, footL: { x: -0.225, y: 0.115, pitch: 0 },
    handR: [-0.29, -0.225, 0.50], weaponA: 1.36, weaponT: 0.05, elbowR: [-0.5, -0.2, 1.0],
    shield: { pos: [0.055, -0.03, 0.415], yaw: 0.85, tiltY: 0.06, tiltX: 0.0 }, glow: true, glowStrength: 2.4,
  },
  { // 2 explosive launch: driving forward off the rear leg, arm punching spear out
    pelvis: [0.03, 0, 0.36], lean: 0.37, twist: -0.08, roll: 0.0, headPitch: -0.12, cape: 0.88,
    footR: { x: 0.235, y: -0.115, pitch: -0.24, lift: 0.085 }, footL: { x: -0.20, y: 0.115, pitch: 0.44 },
    handR: [0.285, -0.19, 0.60], weaponA: 1.50, weaponT: 0.06, elbowR: [0.0, -0.3, -1],
    shield: { pos: [-0.01, 0.02, 0.46], yaw: 0.72, tiltY: 0.10, tiltX: 0.0 }, glow: true, glowStrength: 4.0,
  },
  { // 3 signature full lunge: front foot planted deep, spear fully extended
    pelvis: [0.065, 0, 0.37], lean: 0.38, twist: 0.14, roll: 0.0, headPitch: -0.25, cape: 1.0,
    footR: { x: 0.30, y: -0.115, pitch: 0 }, footL: { x: -0.19, y: 0.115, pitch: 0.52 },
    handR: [0.375, -0.17, 0.585], weaponA: 1.565, weaponT: 0.05, elbowR: [0.05, -0.3, -1],
    shield: { pos: [-0.105, 0.03, 0.44], yaw: 0.50, tiltY: 0.18, tiltX: 0.0 }, glow: true, glowStrength: 4.4,
  },
  { // 4 peak impact / max extension hold
    pelvis: [0.085, 0, 0.358], lean: 0.44, twist: 0.16, roll: 0.0, headPitch: -0.30, cape: 0.9,
    footR: { x: 0.315, y: -0.115, pitch: 0 }, footL: { x: -0.212, y: 0.115, pitch: 0.58 },
    handR: [0.378, -0.17, 0.575], weaponA: 1.58, weaponT: 0.05, elbowR: [0.05, -0.3, -1],
    shield: { pos: [-0.115, 0.03, 0.425], yaw: 0.50, tiltY: 0.20, tiltX: 0.0 }, glow: true, glowStrength: 4.4,
  },
  { // 5 recoil start: body rocking back, spear easing back, VFX dissipating
    pelvis: [0.035, 0, 0.405], lean: 0.24, twist: 0.05, roll: 0.0, headPitch: -0.15, cape: 0.55,
    footR: { x: 0.25, y: -0.115, pitch: 0 }, footL: { x: -0.165, y: 0.115, pitch: 0.30 },
    handR: [0.315, -0.18, 0.585], weaponA: 1.49, weaponT: 0.07, elbowR: [0.02, -0.3, -1],
    shield: { pos: [-0.03, 0.03, 0.47], yaw: 0.62, tiltY: 0.12, tiltX: 0.0 }, glow: true, glowStrength: 3.0,
  },
  { // 6 recovery: straightening, front foot stepping back, spear lifting to guard
    pelvis: [0.005, 0, 0.435], lean: 0.15, twist: -0.05, roll: 0.0, headPitch: -0.05, cape: 0.26,
    footR: { x: 0.175, y: -0.112, pitch: -0.10, lift: 0.03 }, footL: { x: -0.125, y: 0.112, pitch: 0.10 },
    handR: [0.25, -0.20, 0.63], weaponA: 0.80, weaponT: 0.12, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.075, 0.0, 0.52], yaw: 0.82, tiltY: 0.06, tiltX: 0.0 }, glow: false,
  },
  { ...READY_POSE, pelvis: [0.0, 0, 0.435], lean: 0.11 },
];

// ===========================================================================
// 3D VFX builders (rebuilt per frame, removed after render)
// ===========================================================================

let fxBucket = [];

function clearFX() {
  for (let i = 0; i < fxBucket.length; i++) {
    const ob = fxBucket[i];
    const me = ob.data;
    try { D.objects.remove(ob, { do_unlink: true }); } catch (e) {}
    try { if (me && me.users === 0) D.meshes.remove(me); } catch (e) {}
  }
  fxBucket = [];
}

function tagFX(ob) {
  ob.visible_shadow = false;
  return ob;
}

function rnd(seed) {
  const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

function clampPt(p, loX, hiX, loZ, hiZ) {
  return [Math.min(hiX, Math.max(loX, p[0])), Math.min(hiZ, Math.max(loZ, p[1]))];
}

// Elongated 3D spindle/streak from tail [x,z] to head [x,z] at depth y.
// Tapered both ends, skewed fat toward head, diamond cross-section in (u, y).
function streak(mat, name, tail, head, H, thick, y, skew, segs) {
  const n = segs || 18;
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
    const h = Math.max(H * p, 0.0022);
    const thh = Math.max(thick * h, 0.0016);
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

// Pointed ray/spike: starts at a, swells quickly (peak at `fat` of length),
// then tapers to a sharp point at b. Diamond cross-section in (u, y).
function spike(mat, name, a, b, H, thick, y, fat, segs) {
  const n = segs || 10;
  const dx = b[0] - a[0], dz = b[1] - a[1];
  const len = Math.hypot(dx, dz);
  if (len < 1e-4) return null;
  const nx = -dz / len, nz = dx / len;
  const f = Math.max(0.06, Math.min(0.5, fat ?? 0.22));
  const prof = [];
  let pm = 1e-6;
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const p = Math.pow(Math.min(1, t / f), 0.55) * Math.pow(1 - t, 0.85);
    prof.push(p);
    if (p > pm) pm = p;
  }
  const verts = [];
  const rings = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const p = prof[i] / pm;
    const h = Math.max(H * p, 0.0012);
    const thh = Math.max(thick * h, 0.0012);
    const px = a[0] + dx * t;
    const pz = a[1] + dz * t;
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

// Closed torus / elliptical ring in the XZ plane (faces the side camera),
// centered at ctr = [x, y, z] with radii Rx, Rz and tube radius r.
function torusXZ(mat, name, ctr, Rx, Rz, r, segs, sides) {
  const ns = segs || 40, nt = sides || 8;
  const verts = [];
  for (let i = 0; i < ns; i++) {
    const a = (2 * Math.PI * i) / ns;
    const ca = Math.cos(a), sa = Math.sin(a);
    const cx = ctr[0] + Rx * ca, cz = ctr[2] + Rz * sa;
    let nx = ca / Math.max(Rx, 1e-4), nz = sa / Math.max(Rz, 1e-4);
    const nl = Math.hypot(nx, nz);
    nx /= nl; nz /= nl;
    for (let j = 0; j < nt; j++) {
      const b = (2 * Math.PI * j) / nt;
      const rr = Math.cos(b) * r;
      const yy = Math.sin(b) * r;
      verts.push([cx + nx * rr, ctr[1] + yy, cz + nz * rr]);
    }
  }
  const faces = [];
  for (let i = 0; i < ns; i++) {
    const i2 = (i + 1) % ns;
    for (let j = 0; j < nt; j++) {
      const j2 = (j + 1) % nt;
      faces.push([i * nt + j, i2 * nt + j, i2 * nt + j2, i * nt + j2]);
    }
  }
  return tagFX(rawMesh(name, verts, faces, mat, true));
}

// Tapered arc segment in the XZ plane (angles in radians, x=cos, z=sin).
function arcXZ(mat, name, c2, R, a0, a1, tube, y, n) {
  const N = n || 14;
  const pts = [];
  const radii = [];
  for (let i = 0; i <= N; i++) {
    const t = i / N;
    const a = a0 + (a1 - a0) * t;
    pts.push([c2[0] + R * Math.cos(a), y, c2[1] + R * Math.sin(a)]);
    const tp = Math.sin(Math.PI * t);
    radii.push(Math.max(tube * (0.12 + 0.88 * Math.pow(tp, 0.7)), 0.0014));
  }
  return tagFX(tubePolyline(mat, pts, radii, 6, [0, 1, 0], name, true));
}

function fxDot(mat, name, p, r) {
  return tagFX(icoAt(mat, [r, r, r], p, null, 1, name, true));
}

// One layer of the piercing energy beam, built along the spear axis.
function beamLayer(mat, name, tip, ux, uz, lead, zOff, L, H, thick, y, skew) {
  const hx = tip.x + ux * lead;
  const hz = tip.z + uz * lead + zOff;
  let hd = [hx, hz];
  let tl = [hx - ux * L, hz - uz * L];
  hd = clampPt(hd, FXB.x0, FXB.x1, FXB.z0, FXB.z1);
  tl = clampPt(tl, FXB.x0, FXB.x1, FXB.z0, FXB.z1);
  return streak(mat, name, tl, hd, H, thick, y, skew, 20);
}

// Starburst / charge ray from c2 = [x, z] at angle angDeg, radius r0 -> r1.
function ray(mat, name, c2, angDeg, r0, r1, H, thick, y, fat) {
  const a = angDeg * Math.PI / 180;
  const ux = Math.cos(a), uz = Math.sin(a);
  let a0 = [c2[0] + ux * r0, c2[1] + uz * r0];
  let a1 = [c2[0] + ux * r1, c2[1] + uz * r1];
  a0 = clampPt(a0, FXB.x0, FXB.x1, FXB.z0, FXB.z1);
  a1 = clampPt(a1, FXB.x0, FXB.x1, FXB.z0, FXB.z1);
  return spike(mat, name, a0, a1, H, thick, y, fat ?? 0.20, 10);
}

// Kicked-up dust cluster: 3 overlapping flattened smooth puffs (a main lobe
// plus two smaller side lobes) so each cloud has an irregular silhouette.
function dustPuff(fx, x, z, rx, rz, y, seed) {
  const s = seed ?? (x * 9.1 + z * 7.3 + 1.0);
  const yy = y ?? -0.19;
  const parts = [
    [0, 0, 1.0, 1.0],
    [-0.62 * rx, 0.34 * rz, 0.64, 0.70],
    [0.66 * rx, 0.20 * rz, 0.58, 0.64],
  ];
  for (let k = 0; k < parts.length; k++) {
    const ox = parts[k][0], oz = parts[k][1], fr = parts[k][2], fz = parts[k][3];
    const r1 = rx * fr, r2 = rz * fz;
    const a = s + k * 1.7;
    icoAt(fx.dust, [r1, r1 * 0.5, r2], [x + ox, yy + 0.02 * k, z + oz + r2 * 0.55], [0.2 * a, a * 0.9, 0.4 * a], 2, 'fx_dust', true);
  }
}

// Small flying spark with optional short trail.
function sparkMote(fx, mat, x, y, z, r) {
  fxDot(mat, 'fx_mote', [x, y, z], r);
}

// ===========================================================================
// Per-frame crit VFX
// ===========================================================================

function buildCritFX(i, info, fx) {
  bucket = fxBucket;
  const tip = info.tip;
  const W = info.weaponM;
  const p0 = tf(W, 0, 0, 0), p1 = tf(W, 0, 0, 0.3);
  let ux = p1[0] - p0[0], uz = p1[2] - p0[2];
  const ul = Math.hypot(ux, uz) || 1;
  ux /= ul; uz /= ul;
  const c2tip = [tip.x, tip.z];

  // -------------------------------------------------------------------------
  // FRAME 0: ready guard — golden charge ring igniting, spearhead light waking
  // -------------------------------------------------------------------------
  if (i === 0) {
    const rc = [-0.03, 0.64];
    torusXZ(fx.goldDeep, 'chg_ring', [rc[0], 0.27, rc[1]], 0.40, 0.40, 0.007, 56, 8);
    arcXZ(fx.gold, 'chg_arc', rc, 0.465, 0.58, 1.18, 0.011, 0.265, 12);
    arcXZ(fx.gold, 'chg_arc', rc, 0.465, 2.25, 2.85, 0.011, 0.265, 12);
    arcXZ(fx.cyan, 'chg_arc2', rc, 0.465, 3.55, 4.10, 0.009, 0.26, 12);
    for (let k = 0; k < 8; k++) {
      ray(fx.gold, 'chg_tick', rc, k * 45 + 22.5, 0.412, 0.458, 0.012, 0.5, 0.265);
    }
    // gathered light gathering at the spearhead
    fxDot(fx.gold, 'ch_orbO', [c2tip[0], -0.300, c2tip[1]], 0.030);
    fxDot(fx.goldHot, 'ch_orbM', [c2tip[0], -0.312, c2tip[1]], 0.019);
    fxDot(fx.goldCore, 'ch_orbC', [c2tip[0], -0.324, c2tip[1]], 0.010);
    torusXZ(fx.gold, 'ch_tipring', [c2tip[0], -0.302, c2tip[1]], 0.060, 0.060, 0.006, 28, 8);
    for (const a of [15, 105, 195, 285]) {
      ray(fx.goldHot, 'ch_tipray', c2tip, a, 0.066, 0.108, 0.010, 0.5, -0.302);
    }
    // ground halo + first embers
    torusXZ(fx.gold, 'ch_floor', [0.0, -0.235, 0.03], 0.30, 0.052, 0.007, 36, 8);
    for (const e of [[-0.30, 0.10, 0.010], [-0.42, 0.22, 0.008], [0.31, 0.16, 0.009], [0.43, 0.34, 0.007], [0.16, 0.30, 0.006]]) {
      fxDot(fx.ember, 'ch_ember', [e[0], -0.24, e[1]], e[2]);
    }
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 1: deep crouch windup peak — concentric golden rings, aura arcs,
  // gathered spearhead light with converging energy streaks
  // -------------------------------------------------------------------------
  if (i === 1) {
    const rc = [-0.07, 0.59];
    torusXZ(fx.gold, 'chg_ring1', [rc[0], 0.27, rc[1]], 0.42, 0.42, 0.010, 60, 8);
    torusXZ(fx.cyan, 'chg_ring2', [rc[0], 0.275, rc[1]], 0.335, 0.335, 0.007, 52, 8);
    for (const [a0, a1, mat] of [[0.28, 0.90, fx.goldHot], [1.45, 1.95, fx.gold], [3.35, 3.85, fx.goldHot], [4.35, 4.95, fx.cyan]]) {
      arcXZ(mat, 'chg_arc', rc, 0.50, a0, a1, 0.014, 0.265, 14);
    }
    for (let k = 0; k < 12; k++) {
      ray(k % 2 ? fx.goldHot : fx.cyan, 'chg_tick', rc, k * 30 + 15, 0.432, 0.492, 0.013, 0.55, 0.255);
    }
    for (let k = 0; k < 6; k++) {
      const a = (k * 60 + 18) * Math.PI / 180;
      fxDot(fx.goldHot, 'chg_node', [rc[0] + Math.cos(a) * 0.42, 0.25, rc[1] + Math.sin(a) * 0.42], 0.018);
    }
    // gathered spearhead light (layered orbs + double ring + rays), floating
    // just ahead of the spearhead so the chest/buckler stay readable
    const lc = [c2tip[0] + ux * 0.028, c2tip[1] + uz * 0.028];
    fxDot(fx.gold, 'ch_orbO', [lc[0], -0.295, lc[1]], 0.056);
    fxDot(fx.goldHot, 'ch_orbM', [lc[0], -0.310, lc[1]], 0.038);
    fxDot(fx.goldCore, 'ch_orbC', [lc[0], -0.325, lc[1]], 0.021);
    torusXZ(fx.goldHot, 'ch_lightring1', [lc[0], -0.303, lc[1]], 0.082, 0.082, 0.009, 32, 8);
    torusXZ(fx.cyan, 'ch_lightring2', [lc[0], -0.290, lc[1]], 0.116, 0.116, 0.005, 32, 8);
    for (let k = 0; k < 8; k++) {
      ray(fx.goldHot, 'ch_lightray', lc, k * 45 + 22, 0.136, 0.190, 0.012, 0.5, -0.300);
    }
    // converging gather streaks pulled into the spearhead
    for (let k = 0; k < 12; k++) {
      const s = 3.7 + k * 2.9;
      const ang = k * 30 + (rnd(s) - 0.5) * 16;
      const a = ang * Math.PI / 180;
      const rIn = 0.128;
      const len = 0.10 + 0.085 * rnd(s + 1.3);
      const rOut = rIn + len;
      let pA = clampPt([lc[0] + Math.cos(a) * rOut, lc[1] + Math.sin(a) * rOut], FXB.x0 + 0.03, FXB.x1 - 0.03, FXB.z0 + 0.02, FXB.z1 - 0.03);
      let pB = clampPt([lc[0] + Math.cos(a) * rIn, lc[1] + Math.sin(a) * rIn], FXB.x0 + 0.03, FXB.x1 - 0.03, FXB.z0 + 0.02, FXB.z1 - 0.03);
      streak(k % 2 ? fx.gold : fx.cyan, 'ch_gather', pA, pB, 0.012 + 0.005 * rnd(s + 2), 0.6, -0.300, -0.42, 8);
    }
    // ground halo rings
    torusXZ(fx.goldHot, 'ch_floor1', [rc[0] + 0.05, -0.235, 0.03], 0.37, 0.065, 0.009, 44, 8);
    torusXZ(fx.cyan, 'ch_floor2', [rc[0] + 0.05, -0.230, 0.03], 0.25, 0.042, 0.006, 36, 8);
    // rising embers around the crouched fighter
    for (let k = 0; k < 7; k++) {
      const s = 5.1 + k * 3.3;
      const ex = -0.45 + 0.85 * rnd(s);
      const ez = 0.12 + 0.36 * rnd(s + 1.7);
      fxDot(k % 2 ? fx.ember : fx.goldHot, 'ch_ember', [ex, -0.24, ez], 0.008 + 0.008 * rnd(s + 3.1));
      if (k % 2 === 0) streak(fx.gold, 'ch_ember_tail', [ex, ez + 0.04], [ex + 0.01, ez + 0.006], 0.007, 0.6, -0.245, 0.5, 6);
    }
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 2: explosive launch — expanding launch halo, beam igniting, dust burst
  // -------------------------------------------------------------------------
  if (i === 2) {
    const lc = [-0.10, 0.58];
    torusXZ(fx.goldDeep, 'ln_ring', [lc[0], 0.28, lc[1]], 0.50, 0.50, 0.008, 60, 8);
    arcXZ(fx.gold, 'ln_arc', lc, 0.56, 0.35, 0.95, 0.012, 0.27, 14);
    arcXZ(fx.cyan, 'ln_arc', lc, 0.56, 3.50, 4.05, 0.010, 0.27, 14);
    for (let k = 0; k < 8; k++) {
      ray(k % 2 ? fx.gold : fx.goldDeep, 'ln_tick', lc, k * 45 + 40, 0.508, 0.562, 0.012, 0.5, 0.26);
    }
    torusXZ(fx.gold, 'ln_floor', [-0.08, -0.24, 0.03], 0.46, 0.085, 0.008, 44, 8);

    // beam forming (thinner/shorter than signature frames)
    beamLayer(fx.gold, 'ln_gold', tip, ux, uz, 0.02, 0.0, 0.74, 0.062, 0.45, -0.220, 0.28);
    beamLayer(fx.blue, 'ln_blue', tip, ux, uz, 0.028, 0.0, 0.68, 0.050, 0.50, -0.236, 0.30);
    beamLayer(fx.cyan, 'ln_cyan', tip, ux, uz, 0.034, 0.0, 0.58, 0.027, 0.60, -0.251, 0.32);
    beamLayer(fx.core, 'ln_core', tip, ux, uz, 0.040, 0.0, 0.42, 0.012, 0.70, -0.265, 0.32);
    beamLayer(fx.gold, 'ln_sideG1', tip, ux, uz, 0.00, -0.095, 0.48, 0.012, 0.6, -0.205, 0.30);
    beamLayer(fx.gold, 'ln_sideG2', tip, ux, uz, -0.02, 0.100, 0.42, 0.011, 0.6, -0.205, 0.30);
    beamLayer(fx.cyan, 'ln_sideC1', tip, ux, uz, 0.01, -0.050, 0.56, 0.010, 0.6, -0.262, 0.30);
    beamLayer(fx.cyan, 'ln_sideC2', tip, ux, uz, 0.00, 0.052, 0.50, 0.010, 0.6, -0.262, 0.30);

    // ignition ring + flare at the tip
    const rc = [tip.x - 0.005, tip.z];
    torusXZ(fx.goldHot, 'ln_tipring', [rc[0], -0.272, rc[1]], 0.060, 0.060, 0.009, 30, 8);
    fxDot(fx.goldHot, 'ln_coreO', [tip.x + 0.015, -0.285, tip.z], 0.030);
    fxDot(fx.goldCore, 'ln_coreI', [tip.x + 0.018, -0.296, tip.z], 0.017);
    for (const [a, r1c, m] of [[0, 0.128, fx.goldHot], [90, 0.115, fx.gold], [-90, 0.105, fx.gold], [45, 0.095, fx.goldHot], [-45, 0.095, fx.goldHot], [135, 0.085, fx.cyan], [-135, 0.085, fx.cyan], [22, 0.09, fx.core], [-22, 0.09, fx.core]]) {
      ray(m, 'ln_ray', rc, a, 0.045, r1c, 0.012, 0.55, -0.282);
    }
    for (let k = 0; k < 2; k++) {
      const bx = tip.x - 0.16 - k * 0.16;
      icoAt(k ? fx.cyan : fx.goldHot, [0.034 - k * 0.005, 0.026, 0.027 - k * 0.004], [bx, -0.28, tip.z - 0.006 * k], null, 1, 'ln_diamond', true);
    }
    // wake speed lines behind the body
    for (const [tx, tz, hx2, hz2, m, w] of [
      [-0.72, 0.82, -0.36, 0.82, fx.gold, 0.009],
      [-0.70, 0.52, -0.40, 0.53, fx.cyan, 0.008],
      [-0.60, 0.96, -0.30, 0.94, fx.goldDeep, 0.008],
    ]) streak(m, 'ln_wake', [tx, tz], [hx2, hz2], w, 0.6, 0.25, 0.35, 9);

    // dust burst at push-off (rear foot) + under the reaching front foot
    for (const [x, z, rx, rz] of [
      [-0.36, 0.05, 0.064, 0.034], [-0.28, 0.10, 0.050, 0.030], [-0.45, 0.10, 0.044, 0.026],
      [-0.19, 0.04, 0.050, 0.026], [0.33, 0.05, 0.050, 0.030], [0.42, 0.09, 0.036, 0.024],
      [0.25, 0.035, 0.040, 0.022],
    ]) dustPuff(fx, x, z, rx, rz);
    // ground shock streaks
    for (const [tx, tz, hx2, hz2, m, w] of [
      [-0.56, 0.045, -0.36, 0.05, fx.gold, 0.009], [-0.48, 0.09, -0.30, 0.075, fx.cyan, 0.007],
      [0.22, 0.04, 0.10, 0.04, fx.gold, 0.007],
    ]) streak(m, 'ln_gshock', [tx, tz], [hx2, hz2], w, 0.55, -0.27, 0.3, 9);
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 3: SIGNATURE STRIKE — long layered gold + blue + cyan + white piercing
  // streak, golden impact ring + starburst at the far right, dust + shock lines
  // -------------------------------------------------------------------------
  if (i === 3) {
    // main layered piercing beam (amber-gold sheath -> deep blue -> cyan ->
    // white core -> thin gold filament), kept below the fighter's face line
    beamLayer(fx.goldDeep, 'st_goldOut', tip, ux, uz, 0.002, 0.0, 1.16, 0.098, 0.40, -0.214, 0.24);
    beamLayer(fx.gold, 'st_gold', tip, ux, uz, 0.018, 0.0, 1.12, 0.084, 0.44, -0.224, 0.26);
    beamLayer(fx.blue, 'st_blue', tip, ux, uz, 0.028, 0.0, 1.06, 0.078, 0.50, -0.236, 0.28);
    beamLayer(fx.cyan, 'st_cyan', tip, ux, uz, 0.038, 0.0, 0.94, 0.042, 0.60, -0.252, 0.30);
    beamLayer(fx.core, 'st_core', tip, ux, uz, 0.048, 0.0, 0.82, 0.016, 0.70, -0.266, 0.30);
    beamLayer(fx.goldHot, 'st_goldCore', tip, ux, uz, 0.053, 0.0, 0.48, 0.009, 0.70, -0.275, 0.30);
    // outer gold side sheaths
    beamLayer(fx.gold, 'st_sG1', tip, ux, uz, 0.00, -0.112, 0.94, 0.020, 0.60, -0.205, 0.28);
    beamLayer(fx.gold, 'st_sG2', tip, ux, uz, -0.01, 0.108, 0.86, 0.018, 0.60, -0.205, 0.28);
    beamLayer(fx.goldDeep, 'st_sG3', tip, ux, uz, -0.06, -0.170, 0.66, 0.014, 0.60, -0.196, 0.30);
    beamLayer(fx.goldDeep, 'st_sG4', tip, ux, uz, -0.07, 0.158, 0.60, 0.013, 0.60, -0.196, 0.30);
    // cyan inner side streaks
    beamLayer(fx.cyan, 'st_sC1', tip, ux, uz, 0.02, -0.058, 0.98, 0.012, 0.60, -0.262, 0.30);
    beamLayer(fx.cyan, 'st_sC2', tip, ux, uz, 0.01, 0.056, 0.90, 0.011, 0.60, -0.262, 0.30);
    beamLayer(fx.spark, 'st_sC3', tip, ux, uz, -0.10, -0.140, 0.72, 0.009, 0.60, -0.258, 0.32);
    beamLayer(fx.spark, 'st_sC4', tip, ux, uz, -0.11, 0.135, 0.66, 0.009, 0.60, -0.258, 0.32);
    // wake speed lines behind the dashed body
    for (const [tx, tz, hx2, hz2, m, w, yy] of [
      [-0.75, 0.86, -0.30, 0.84, fx.gold, 0.010, 0.25],
      [-0.74, 1.00, -0.34, 0.97, fx.goldDeep, 0.008, 0.24],
      [-0.74, 0.50, -0.34, 0.55, fx.cyan, 0.009, 0.25],
      [-0.70, 0.28, -0.36, 0.34, fx.gold, 0.008, 0.23],
    ]) streak(m, 'st_wake', [tx, tz], [hx2, hz2], w, 0.6, yy, 0.3, 9);

    // shock diamonds along the beam core
    for (let k = 0; k < 4; k++) {
      const bx = tip.x - 0.17 - k * 0.145;
      const bz = tip.z - 0.005 * k;
      icoAt(fx.goldHot, [0.036 - k * 0.004, 0.028, 0.030 - k * 0.003], [bx, -0.280, bz], null, 1, 'st_diamondG', true);
      if (k < 3) icoAt(fx.cyan, [0.026 - k * 0.003, 0.024, 0.022 - k * 0.003], [bx - 0.072 + k * 0.006, -0.278, bz + 0.002], null, 1, 'st_diamondC', true);
    }

    // golden impact ring + inner cyan ring + left-half shock halo
    const R_out = 0.112;
    const cx = Math.min(tip.x - 0.060, FXB.x1 - R_out - 0.004);
    const cz = tip.z;
    const c = [cx, cz];
    arcXZ(fx.gold, 'st_halo', c, 0.168, 1.52, 2.38, 0.014, -0.270, 16);
    arcXZ(fx.cyan, 'st_halo2', c, 0.204, 1.74, 2.16, 0.010, -0.268, 14);
    arcXZ(fx.gold, 'st_haloRT', c, 0.132, 0.56, 1.26, 0.011, -0.270, 12);
    arcXZ(fx.goldDeep, 'st_haloRB', c, 0.132, 5.02, 5.72, 0.011, -0.270, 12);
    torusXZ(fx.goldDeep, 'st_ringOut', [cx, -0.276, cz], R_out, R_out, 0.007, 48, 8);
    torusXZ(fx.goldHot, 'st_ringMain', [cx, -0.288, cz], 0.094, 0.094, 0.015, 44, 8);
    torusXZ(fx.cyan, 'st_ringIn', [cx, -0.296, cz], 0.060, 0.060, 0.008, 36, 8);
    // core flare (compact so the golden ring stays crisp around it)
    icoAt(fx.goldHot, [0.036, 0.018, 0.036], [cx, -0.292, cz], null, 1, 'st_coreO', true);
    icoAt(fx.goldCore, [0.025, 0.016, 0.025], [cx, -0.302, cz], null, 1, 'st_coreM', true);
    icoAt(fx.core, [0.013, 0.012, 0.013], [cx, -0.308, cz], null, 1, 'st_coreI', true);
    // cardinal flares (gold) + diagonal rays (gold / cyan / white-gold)
    const rays = [
      [0, 0.020, 0.130, 0.022, fx.goldHot], [90, 0.022, 0.400, 0.022, fx.goldHot], [-90, 0.022, 0.290, 0.020, fx.goldHot],
      [180, 0.030, 0.170, 0.018, fx.gold],
      [34, 0.030, 0.155, 0.015, fx.gold], [62, 0.030, 0.185, 0.014, fx.cyan], [118, 0.030, 0.190, 0.014, fx.gold], [146, 0.030, 0.160, 0.015, fx.cyan],
      [214, 0.030, 0.150, 0.015, fx.gold], [242, 0.030, 0.170, 0.013, fx.cyan], [298, 0.030, 0.160, 0.015, fx.gold], [326, 0.030, 0.150, 0.014, fx.cyan],
      [18, 0.036, 0.108, 0.010, fx.goldCore], [78, 0.036, 0.128, 0.010, fx.goldCore], [102, 0.036, 0.124, 0.010, fx.goldCore],
      [165, 0.036, 0.110, 0.010, fx.spark], [270, 0.036, 0.115, 0.010, fx.goldCore], [345, 0.036, 0.104, 0.010, fx.cyan],
    ];
    for (const [a, r0, r1, h, m] of rays) ray(m, 'st_ray', c, a, r0, r1, h, 0.5, -0.304);

    // flying embers + streaks around the impact / along the beam
    for (let k = 0; k < 13; k++) {
      const s = 21.3 + k * 4.1;
      const ex = 0.02 + 0.76 * rnd(s);
      const ez = 0.40 + 0.62 * rnd(s + 2.7);
      const rad = 0.009 + 0.008 * rnd(s + 1.1);
      fxDot(k % 3 === 0 ? fx.goldHot : (k % 3 === 1 ? fx.ember : fx.spark), 'st_ember', [Math.min(FXB.x1 - 0.01, ex), -0.312, ez], rad);
      if (k % 2 === 0) {
        const ang = (rnd(s + 5.5) * 55 - 12) * Math.PI / 180;
        const tl = 0.07 + 0.05 * rnd(s + 8.1);
        const hx2 = Math.min(FXB.x1, ex + Math.cos(ang) * tl);
        const hz2 = Math.min(FXB.z1, ez + Math.sin(ang) * tl);
        streak(k % 4 === 0 ? fx.goldHot : fx.cyan, 'st_espark', [ex, ez], [hx2, hz2], rad * 0.8, 0.6, -0.300, 0.35, 7);
      }
    }
    // dust burst + ground shock streaks around the feet (clear of both boots:
    // rear push-off is around x=-0.19, planted front boot spans x 0.24..0.49)
    for (const [x, z, rx, rz] of [
      [-0.38, 0.06, 0.068, 0.038], [-0.30, 0.11, 0.052, 0.032], [-0.47, 0.12, 0.048, 0.028], [-0.24, 0.04, 0.038, 0.022],
      [-0.57, 0.08, 0.040, 0.024], [-0.68, 0.11, 0.028, 0.017],
      [0.20, 0.045, 0.046, 0.024], [0.12, 0.08, 0.036, 0.022], [0.54, 0.06, 0.052, 0.030],
      [0.63, 0.105, 0.038, 0.024], [0.48, 0.035, 0.034, 0.018],
    ]) dustPuff(fx, x, z, rx, rz);
    for (const [tx, tz, hx2, hz2, m, w] of [
      [-0.74, 0.045, -0.44, 0.05, fx.gold, 0.011], [-0.66, 0.10, -0.40, 0.08, fx.cyan, 0.009],
      [-0.72, 0.14, -0.50, 0.13, fx.goldDeep, 0.008], [0.18, 0.035, 0.02, 0.035, fx.gold, 0.008],
      [0.52, 0.05, 0.70, 0.06, fx.gold, 0.008], [0.50, 0.09, 0.66, 0.10, fx.cyan, 0.007],
    ]) streak(m, 'st_gshock', [tx, tz], [hx2, hz2], w, 0.55, -0.275, 0.3, 9);
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 4: PEAK IMPACT — biggest starburst + expanding outer ring & shock
  // arcs, beam slightly shorter but fatter, most embers and dust thrown
  // -------------------------------------------------------------------------
  if (i === 4) {
    beamLayer(fx.goldDeep, 'pk_goldOut', tip, ux, uz, 0.002, 0.0, 1.08, 0.102, 0.40, -0.214, 0.22);
    beamLayer(fx.gold, 'pk_gold', tip, ux, uz, 0.018, 0.0, 1.03, 0.088, 0.44, -0.224, 0.24);
    beamLayer(fx.blue, 'pk_blue', tip, ux, uz, 0.028, 0.0, 0.96, 0.080, 0.50, -0.236, 0.27);
    beamLayer(fx.cyan, 'pk_cyan', tip, ux, uz, 0.038, 0.0, 0.84, 0.044, 0.60, -0.252, 0.30);
    beamLayer(fx.core, 'pk_core', tip, ux, uz, 0.048, 0.0, 0.70, 0.017, 0.70, -0.266, 0.30);
    beamLayer(fx.goldHot, 'pk_goldCore', tip, ux, uz, 0.053, 0.0, 0.42, 0.009, 0.70, -0.275, 0.30);
    beamLayer(fx.gold, 'pk_sG1', tip, ux, uz, 0.00, -0.118, 0.86, 0.021, 0.60, -0.205, 0.28);
    beamLayer(fx.gold, 'pk_sG2', tip, ux, uz, -0.01, 0.112, 0.78, 0.019, 0.60, -0.205, 0.28);
    beamLayer(fx.goldDeep, 'pk_sG3', tip, ux, uz, -0.05, -0.175, 0.58, 0.015, 0.60, -0.196, 0.30);
    beamLayer(fx.goldDeep, 'pk_sG4', tip, ux, uz, -0.06, 0.160, 0.52, 0.014, 0.60, -0.196, 0.30);
    beamLayer(fx.cyan, 'pk_sC1', tip, ux, uz, 0.02, -0.062, 0.86, 0.013, 0.60, -0.262, 0.30);
    beamLayer(fx.cyan, 'pk_sC2', tip, ux, uz, 0.01, 0.060, 0.78, 0.012, 0.60, -0.262, 0.30);
    beamLayer(fx.spark, 'pk_sC3', tip, ux, uz, -0.08, -0.146, 0.62, 0.010, 0.60, -0.258, 0.32);
    beamLayer(fx.spark, 'pk_sC4', tip, ux, uz, -0.09, 0.140, 0.56, 0.010, 0.60, -0.258, 0.32);
    beamLayer(fx.goldHot, 'pk_sG5', tip, ux, uz, -0.12, -0.215, 0.40, 0.010, 0.60, -0.200, 0.34);
    beamLayer(fx.goldHot, 'pk_sG6', tip, ux, uz, -0.13, 0.208, 0.36, 0.010, 0.60, -0.200, 0.34);

    for (const [tx, tz, hx2, hz2, m, w, yy] of [
      [-0.75, 0.88, -0.28, 0.86, fx.gold, 0.010, 0.25],
      [-0.74, 1.04, -0.32, 1.00, fx.goldDeep, 0.008, 0.24],
      [-0.74, 0.48, -0.32, 0.54, fx.cyan, 0.009, 0.25],
      [-0.70, 0.24, -0.36, 0.30, fx.gold, 0.008, 0.23],
    ]) streak(m, 'pk_wake', [tx, tz], [hx2, hz2], w, 0.6, yy, 0.3, 9);

    for (let k = 0; k < 4; k++) {
      const bx = tip.x - 0.19 - k * 0.155;
      const bz = tip.z - 0.005 * k;
      icoAt(fx.goldHot, [0.042 - k * 0.005, 0.030, 0.034 - k * 0.004], [bx, -0.280, bz], null, 1, 'pk_diamondG', true);
      if (k < 3) icoAt(fx.cyan, [0.028 - k * 0.003, 0.026, 0.024 - k * 0.003], [bx - 0.078 + k * 0.006, -0.278, bz + 0.002], null, 1, 'pk_diamondC', true);
    }

    // expanding golden ring + inner cyan ring + left-half shock arcs
    const R_out = 0.130;
    const cx = Math.min(tip.x - 0.072, FXB.x1 - R_out - 0.004);
    const cz = tip.z;
    const c = [cx, cz];
    arcXZ(fx.goldHot, 'pk_halo1', c, 0.190, 1.42, 2.22, 0.016, -0.270, 18);
    arcXZ(fx.gold, 'pk_halo2', c, 0.212, 2.28, 2.82, 0.013, -0.268, 14);
    arcXZ(fx.cyan, 'pk_halo3', c, 0.240, 1.80, 2.10, 0.010, -0.266, 14);
    arcXZ(fx.goldHot, 'pk_haloRT', c, 0.150, 0.52, 1.22, 0.014, -0.270, 14);
    arcXZ(fx.gold, 'pk_haloRB', c, 0.150, 5.06, 5.76, 0.012, -0.270, 14);
    arcXZ(fx.cyan, 'pk_haloR2T', c, 0.172, 0.74, 1.08, 0.009, -0.268, 10);
    torusXZ(fx.goldDeep, 'pk_ringOut', [cx, -0.274, cz], R_out, R_out, 0.008, 52, 8);
    torusXZ(fx.goldHot, 'pk_ringMain', [cx, -0.288, cz], 0.104, 0.104, 0.016, 48, 8);
    torusXZ(fx.cyan, 'pk_ringIn', [cx, -0.296, cz], 0.068, 0.068, 0.009, 40, 8);
    icoAt(fx.goldHot, [0.040, 0.019, 0.040], [cx, -0.292, cz], null, 1, 'pk_coreO', true);
    icoAt(fx.goldCore, [0.028, 0.017, 0.028], [cx, -0.302, cz], null, 1, 'pk_coreM', true);
    icoAt(fx.core, [0.015, 0.013, 0.015], [cx, -0.308, cz], null, 1, 'pk_coreI', true);
    const rays = [
      [0, 0.020, 0.150, 0.024, fx.goldHot], [90, 0.022, 0.520, 0.026, fx.goldHot], [-90, 0.022, 0.360, 0.023, fx.goldHot],
      [90, 0.400, 0.700, 0.009, fx.goldCore], [180, 0.030, 0.185, 0.020, fx.gold],
      [30, 0.030, 0.190, 0.016, fx.gold], [58, 0.030, 0.215, 0.015, fx.goldHot], [82, 0.036, 0.270, 0.013, fx.cyan],
      [112, 0.036, 0.230, 0.014, fx.gold], [140, 0.030, 0.190, 0.015, fx.cyan], [158, 0.030, 0.165, 0.014, fx.gold],
      [202, 0.030, 0.165, 0.015, fx.gold], [222, 0.030, 0.185, 0.014, fx.cyan], [248, 0.032, 0.195, 0.014, fx.gold], [272, 0.036, 0.235, 0.013, fx.cyan],
      [292, 0.036, 0.175, 0.014, fx.gold], [318, 0.030, 0.170, 0.015, fx.gold], [336, 0.030, 0.155, 0.014, fx.cyan],
      [15, 0.038, 0.118, 0.011, fx.goldCore], [46, 0.038, 0.128, 0.011, fx.core], [70, 0.038, 0.138, 0.011, fx.goldCore],
      [98, 0.038, 0.145, 0.011, fx.goldCore], [126, 0.038, 0.132, 0.011, fx.core], [150, 0.038, 0.116, 0.010, fx.goldCore],
      [210, 0.038, 0.118, 0.010, fx.goldCore], [235, 0.038, 0.122, 0.010, fx.core], [260, 0.038, 0.128, 0.010, fx.goldCore],
      [285, 0.038, 0.122, 0.010, fx.goldCore], [306, 0.038, 0.116, 0.010, fx.core], [330, 0.038, 0.112, 0.010, fx.goldCore],
    ];
    for (const [a, r0, r1, h, m] of rays) ray(m, 'pk_ray', c, a, r0, r1, h, 0.5, -0.306);

    // flying embers + streaks (most energetic frame)
    for (let k = 0; k < 16; k++) {
      const s = 37.1 + k * 3.7;
      const ex = -0.05 + 0.84 * rnd(s);
      const ez = 0.36 + 0.72 * rnd(s + 2.3);
      const rad = 0.009 + 0.009 * rnd(s + 1.1);
      fxDot(k % 3 === 0 ? fx.goldHot : (k % 3 === 1 ? fx.ember : fx.spark), 'pk_ember', [Math.min(FXB.x1 - 0.012, ex), -0.314, ez], rad);
      if (k % 2 === 0) {
        const ang = (rnd(s + 5.5) * 70 - 8) * Math.PI / 180;
        const tl = 0.08 + 0.06 * rnd(s + 8.1);
        const hx2 = Math.min(FXB.x1, ex + Math.cos(ang) * tl);
        const hz2 = Math.min(FXB.z1, ez + Math.sin(ang) * tl);
        streak(k % 4 === 0 ? fx.goldHot : fx.cyan, 'pk_espark', [ex, ez], [hx2, hz2], rad * 0.85, 0.6, -0.302, 0.35, 7);
      }
    }
    // dust thrown wider + longer ground shock streaks (clear of both boots:
    // rear push-off around x=-0.21, planted front boot spans x 0.26..0.50)
    for (const [x, z, rx, rz] of [
      [-0.42, 0.06, 0.076, 0.042], [-0.33, 0.125, 0.056, 0.036], [-0.52, 0.13, 0.052, 0.030], [-0.26, 0.045, 0.042, 0.024],
      [-0.63, 0.09, 0.042, 0.026], [-0.72, 0.125, 0.028, 0.017],
      [0.19, 0.045, 0.050, 0.026], [0.11, 0.085, 0.038, 0.024], [0.57, 0.06, 0.058, 0.032],
      [0.66, 0.11, 0.042, 0.026], [0.51, 0.035, 0.036, 0.020],
    ]) dustPuff(fx, x, z, rx, rz);
    for (const [tx, tz, hx2, hz2, m, w] of [
      [-0.75, 0.045, -0.42, 0.05, fx.gold, 0.012], [-0.68, 0.10, -0.38, 0.08, fx.cyan, 0.010],
      [-0.74, 0.15, -0.48, 0.14, fx.goldDeep, 0.009], [-0.62, 0.20, -0.46, 0.19, fx.goldHot, 0.007],
      [0.20, 0.035, 0.02, 0.035, fx.gold, 0.009], [0.54, 0.05, 0.74, 0.06, fx.gold, 0.009],
      [0.52, 0.09, 0.70, 0.105, fx.cyan, 0.008], [0.50, 0.135, 0.64, 0.145, fx.goldDeep, 0.007],
    ]) streak(m, 'pk_gshock', [tx, tz], [hx2, hz2], w, 0.55, -0.277, 0.3, 9);
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 5: recoil start — beam thinning/fading, broken ring arcs, drifting embers
  // -------------------------------------------------------------------------
  if (i === 5) {
    beamLayer(fx.gold, 'rc_gold', tip, ux, uz, 0.0, 0.0, 0.62, 0.046, 0.50, -0.224, 0.34);
    beamLayer(fx.blue, 'rc_blue', tip, ux, uz, 0.006, 0.0, 0.54, 0.036, 0.55, -0.238, 0.34);
    beamLayer(fx.cyan, 'rc_cyan', tip, ux, uz, 0.012, 0.0, 0.42, 0.020, 0.62, -0.252, 0.34);
    beamLayer(fx.core, 'rc_core', tip, ux, uz, 0.016, 0.0, 0.28, 0.009, 0.70, -0.264, 0.34);
    beamLayer(fx.goldDeep, 'rc_sG1', tip, ux, uz, -0.02, -0.078, 0.42, 0.011, 0.60, -0.205, 0.34);
    beamLayer(fx.goldDeep, 'rc_sG2', tip, ux, uz, -0.03, 0.082, 0.36, 0.010, 0.60, -0.205, 0.34);
    beamLayer(fx.cyan, 'rc_sC1', tip, ux, uz, -0.01, -0.040, 0.36, 0.008, 0.60, -0.258, 0.34);
    beamLayer(fx.cyan, 'rc_sC2', tip, ux, uz, -0.02, 0.044, 0.30, 0.008, 0.60, -0.258, 0.34);

    for (let k = 0; k < 2; k++) {
      const bx = tip.x - 0.16 - k * 0.15;
      icoAt(k ? fx.cyan : fx.goldHot, [0.026 - k * 0.006, 0.022, 0.022 - k * 0.005], [bx, -0.28, tip.z - 0.004 * k], null, 1, 'rc_diamond', true);
    }

    // broken dissipating impact ring arcs around where the tip struck
    const cx = Math.min(tip.x - 0.045, FXB.x1 - 0.17);
    const cz = tip.z;
    const c = [cx, cz];
    fxDot(fx.gold, 'rc_coreO', [cx, -0.288, cz], 0.024);
    fxDot(fx.goldCore, 'rc_coreI', [cx, -0.30, cz], 0.013);
    for (const [R, a0, a1, tube, mat, yy] of [
      [0.100, 0.25, 0.95, 0.011, fx.gold, -0.286], [0.100, 1.30, 1.95, 0.009, fx.cyan, -0.282],
      [0.100, 2.70, 3.35, 0.010, fx.goldDeep, -0.286], [0.100, 4.05, 4.70, 0.008, fx.cyan, -0.282],
      [0.142, 1.05, 1.48, 0.009, fx.goldDeep, -0.272], [0.142, 2.20, 2.62, 0.008, fx.gold, -0.272],
      [0.142, 4.30, 4.66, 0.008, fx.cyan, -0.270],
    ]) arcXZ(mat, 'rc_arc', c, R, a0, a1, tube, yy, 12);
    for (const [a, r1, h, m] of [
      [90, 0.165, 0.013, fx.gold], [-90, 0.15, 0.012, fx.gold], [36, 0.12, 0.010, fx.goldDeep], [140, 0.12, 0.010, fx.cyan],
      [-34, 0.12, 0.010, fx.goldDeep], [-142, 0.12, 0.010, fx.cyan], [65, 0.12, 0.009, fx.goldHot], [115, 0.12, 0.009, fx.goldHot],
    ]) ray(m, 'rc_ray', c, a, 0.035, r1, h, 0.5, -0.296);

    // drifting embers rising with the recoil
    for (let k = 0; k < 11; k++) {
      const s = 51.7 + k * 4.3;
      const ex = -0.25 + 1.02 * rnd(s);
      const ez = 0.46 + 0.74 * rnd(s + 1.9);
      const rad = 0.008 + 0.008 * rnd(s + 3.3);
      fxDot(k % 3 === 0 ? fx.goldHot : (k % 3 === 1 ? fx.ember : fx.gold), 'rc_ember', [ex, -0.30 + 0.04 * k, ez], rad);
      if (k % 3 === 1) {
        const tl = 0.045 + 0.035 * rnd(s + 6.1);
        streak(fx.goldDeep, 'rc_etail', [ex, ez + tl], [ex + 0.015, ez], rad * 0.65, 0.6, -0.298, 0.2, 6);
      }
    }
    // settling dust + last ground streaks (front boot spans x 0.19..0.44)
    for (const [x, z, rx, rz] of [
      [-0.39, 0.05, 0.052, 0.026], [-0.30, 0.08, 0.040, 0.022], [-0.49, 0.08, 0.034, 0.019],
      [0.51, 0.05, 0.046, 0.026], [0.59, 0.08, 0.032, 0.020], [0.14, 0.04, 0.034, 0.018],
    ]) dustPuff(fx, x, z, rx, rz);
    for (const [tx, tz, hx2, hz2, m, w] of [
      [-0.66, 0.045, -0.48, 0.05, fx.cyan, 0.008], [-0.62, 0.09, -0.46, 0.085, fx.goldDeep, 0.007],
    ]) streak(m, 'rc_gshock', [tx, tz], [hx2, hz2], w, 0.55, -0.27, 0.3, 8);
    return;
  }

  // -------------------------------------------------------------------------
  // FRAME 6: recovery — only fading gold/cyan motes + tiny broken halo remnant
  // -------------------------------------------------------------------------
  if (i === 6) {
    const cc = [Math.min(tip.x - 0.02, 0.70), tip.z];
    arcXZ(fx.goldDeep, 'rv_arc', cc, 0.085, 0.55, 1.25, 0.006, -0.29, 10);
    arcXZ(fx.cyan, 'rv_arc', cc, 0.085, 2.65, 3.15, 0.005, -0.288, 10);
    arcXZ(fx.goldDeep, 'rv_arc2', cc, 0.125, 6.05, 6.55, 0.005, -0.286, 10);
    fxDot(fx.gold, 'rv_mote', [cc[0], -0.30, cc[1]], 0.010);
    for (let k = 0; k < 7; k++) {
      const s = 67.3 + k * 4.7;
      const ex = -0.18 + 0.92 * rnd(s);
      const ez = 0.56 + 0.66 * rnd(s + 2.5);
      const rad = 0.007 + 0.007 * rnd(s + 1.2);
      fxDot(k % 2 ? fx.gold : fx.ember, 'rv_ember', [ex, -0.30, ez], rad);
      if (k % 3 === 0) {
        const tl = 0.04 + 0.03 * rnd(s + 6.1);
        streak(fx.goldDeep, 'rv_etail', [ex, ez + tl], [ex + 0.012, ez], rad * 0.65, 0.6, -0.298, 0.2, 6);
      }
    }
    for (const [x, z, rx, rz] of [[-0.32, 0.03, 0.026, 0.014], [0.32, 0.028, 0.022, 0.012]]) {
      dustPuff(fx, x, z, rx, rz, -0.17, 2.0 + x);
    }
  }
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

const bloomOK = await buildStage();
const MATS = buildMaterials();
const rig = buildLancer(MATS.char);
const frames = [];
const diag = [];
const frameInfo = [];
const t0 = Date.now();

for (let i = 0; i < 8; i++) {
  const pose = CRIT_POSES[i];
  const info = applyPose(rig, pose, diag, `${STYLE}#${i}`, MATS.char.bladeGlow);
  buildCritFX(i, info, MATS.fx);
  C.view_layer.update();
  const path = `${FRAME_DIR}/${STYLE}_${i}.png`;
  const tFrame = Date.now();
  const r = await ba.render.frame({ path });
  frames.push(path);
  const fxCount = fxBucket.length;
  clearFX();
  frameInfo.push({
    i,
    phase: +(i / 7).toFixed(4),
    tip: [info.tip.x, info.tip.y, info.tip.z].map((v) => +v.toFixed(3)),
    butt: [info.butt.x, info.butt.y, info.butt.z].map((v) => +v.toFixed(3)),
    hand: [info.hand.x, info.hand.y, info.hand.z].map((v) => +v.toFixed(3)),
    fxCount,
    renderMs: Date.now() - tFrame,
    meanLuma: r && r.stats ? (r.stats.mean_luma ?? null) : null,
  });
}

const sheet = await ba.render.contact_sheet({
  path: `${QA_DIR}/sheet_anim_${STYLE}.png`,
  images: frames,
  cols: 4,
  tile_width: 320,
});
removeObjects(rigObjects(rig));

return {
  style: STYLE,
  bloom: bloomOK,
  dustBlendOK,
  camera: { location: [stageCam.location.x, stageCam.location.y, stageCam.location.z], ortho_scale: ORTHO_SCALE, res: RES },
  totalMs: Date.now() - t0,
  diag,
  frameInfo,
  sheet: { path: sheet.path, width: sheet.width, height: sheet.height, cells: sheet.cells },
};
