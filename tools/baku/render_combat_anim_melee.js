// Baku Psychoscript: renders 3D-rendered 2D flipbook strips for the side-view
// CombatAnimationScreen — MELEE styles "slash" (sword strike) and "thrust"
// (lance/spear lunge). Self-contained: builds an articulated chibi fighter
// from separate primitive objects, drives a per-frame pose table (8 frames,
// phase 0.0 -> 1.0), renders 320x320 RGBA EEVEE frames with transparent film,
// and tiles QA contact sheets. Assembly into 2560x320 strips is done by
// tools/baku/assemble_combat_anim_melee.sh (ImageMagick `magick`).
//
// Run (render 16 frames + 2 QA sheets):
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-canim-melee script \
//     --timeout_ms 600000 --root <repo> \
//     tools/baku/render_combat_anim_melee.js
//
// Assemble strips, verify dimensions/alpha bbox/margins, build dark preview:
//   bash tools/baku/assemble_combat_anim_melee.sh
//
// Outputs:
//   /tmp/baku_canim_melee/slash_0.png .. slash_7.png   (320x320 RGBA frames)
//   /tmp/baku_canim_melee/thrust_0.png .. thrust_7.png (320x320 RGBA frames)
//   /tmp/baku_qa/sheet_anim_slash.png                  (4x2 QA contact sheet)
//   /tmp/baku_qa/sheet_anim_thrust.png                 (4x2 QA contact sheet)
//   assets/animations/combat/slash.png                 (2560x320 RGBA strip)
//   assets/animations/combat/thrust.png                (2560x320 RGBA strip)
//   /tmp/baku_qa/preview_anim_melee.png                (dark-bg preview sheet)
//
// LOCKED ANCHOR / CAMERA CONTRACT (identical every frame & style):
//   - Ortho camera at [0, -6, 0.68] looking +Y, target [0, 0, 0.68],
//     ortho_scale 1.7 => 320 px / 1.7 world units = 188.235 px per unit.
//   - World x=0 -> pixel x=160. Ground z=0 -> pixel y=288.
//   - Character faces +X (authored directly in +X-forward action space, which
//     is equivalent to rotating a -Y-front mini +90 deg about Z), root at
//     world origin, boot soles resting on z=0 every frame.
//   - Frame i (0..7) is rendered at phase = i/7:
//       i0 ready | i1 windup peak | i2-i5 active strike + VFX | i6-i7 recovery
//
// Style design:
//   slash  : blue/gold heroic swordsman, steel helm + auburn horsehair crest,
//            blue kite shield offhand, longsword; coiled overhead backswing,
//            fast diagonal sword slash right with layered pale-blue crescent
//            trails, follow-through, reset.
//   thrust : gold/blue armored lancer, gold helm + blue plume, round buckler,
//            long spear; deep crouched windup with spear pulled far back,
//            explosive forward lunge with spear tip reaching x~0.78 and
//            layered white-blue linear thrust streaks, braced recovery.

import { Matrix, Euler, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ROOT = '.';
const FRAME_DIR = '/tmp/baku_canim_melee';
const QA_DIR = '/tmp/baku_qa';

const RES = 320;
const ORTHO_SCALE = 1.7;
const CAM_Z = 0.68;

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
// attach point). Extends backward (-X) and down (-Z); the near-camera edge
// (v=-1) sits forward/toward camera and the far edge (v=+1) trails back, so
// the side-view silhouette shows the broad drape, not an edge-on sliver.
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
// Stage (camera, lights, world, EEVEE render settings)
// ===========================================================================

let stageCam = null;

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
  // warm key (front-right-above, camera side), cool fill (front-left low),
  // cool rim (behind, high) — matches the repo AgX miniature look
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
}

function buildMaterials() {
  const M = { slash: {}, thrust: {}, fx: {} };
  // --- slash swordsman ---
  M.slash = {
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
    glow: makeMat('SlBladeGlow', '#cfeaff', 0.30, 0.0, '#9fdcff', 3.2),
  };
  // --- thrust lancer ---
  M.thrust = {
    gold: makeMat('ThGold', '#e6b64e', 0.26, 0.85),
    goldDark: makeMat('ThGoldDark', '#b0802c', 0.34, 0.80),
    blue: makeMat('ThBlue', '#2c55b8', 0.42, 0.25),
    blueDark: makeMat('ThBlueDark', '#1f3a7a', 0.60, 0.06),
    navy: makeMat('ThNavy', '#1b2a52', 0.74, 0.0),
    cape: makeMat('ThCape', '#132c68', 0.66, 0.0),
    capeTrim: makeMat('ThCapeTrim', '#1b3a80', 0.66, 0.0),
    steel: makeMat('ThSteel', '#c2cede', 0.25, 0.88),
    skin: makeMat('ThSkin', '#eeb992', 0.60, 0.0),
    leather: makeMat('ThLeather', '#5f4028', 0.80, 0.0),
    shaft: makeMat('ThShaft', '#27448f', 0.40, 0.30),
    plume: makeMat('ThPlume', '#3f7bf0', 0.55, 0.0),
    eye: makeMat('ThEye', '#161d30', 0.40, 0.0),
    glow: makeMat('ThBladeGlow', '#d2ecff', 0.30, 0.0, '#a8e0ff', 3.0),
  };
  // --- emissive VFX ---
  // emission-led VFX materials (dark base so diffuse light does not wash
  // them out; AgX keeps the blue -> cyan -> white layering readable)
  M.fx = {
    blue: makeMat('FxBlue', '#0a1a30', 0.6, 0.0, '#1b69ff', 1.35),
    cyan: makeMat('FxCyan', '#0a1a30', 0.6, 0.0, '#3fa9ff', 2.1),
    core: makeMat('FxCore', '#0a1a30', 0.6, 0.0, '#e2f5ff', 3.8),
    spark: makeMat('FxSpark', '#0a1a30', 0.6, 0.0, '#8fd3ff', 2.8),
    dim: makeMat('FxDim', '#0a1a30', 0.6, 0.0, '#7fc0ff', 1.2),
  };
  return M;
}

// ===========================================================================
// Character builders (rig = lists of objects per rigid part)
// ===========================================================================

function buildSlashChar(M) {
  const rig = {
    torso: [], head: [], cape: [],
    upperR: [], foreR: [], upperL: [], foreL: [],
    thighR: [], shinR: [], footR: [], thighL: [], shinL: [], footL: [],
    weapon: [], glow: [], shield: [],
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
    // auburn fringe peeking under helm
    limb(M.auburn, [0.074, -0.034, 0.146], [0.112, -0.040, 0.116], 0.024, 0.005, 5, 'sl_fringe');
    // steel helm dome + gold brow band + cheek guards
    icoAt(M.steel, [0.121, 0.116, 0.093], [-0.012, 0, 0.168], null, 2, 'sl_helm_dome', true);
    ringLoftWithM(M.gold, [
      { z: 0.150, rx: 0.123, ry: 0.118, cx: -0.012, cy: 0 },
      { z: 0.182, rx: 0.121, ry: 0.116, cx: -0.012, cy: 0 },
    ], 12, false, 'sl_helm_band');
    for (const sy of [-1, 1]) {
      boxAt(M.steel, [0.086, 0.030, 0.088], [0.022, sy * 0.102, 0.104], [0, 0.10, 0], 0.012, 'sl_cheek');
    }
    // auburn horsehair crest sweeping back over the helm
    boxAt(M.gold, [0.05, 0.036, 0.04], [0.028, 0, 0.242], [0, 0.2, 0], 0.008, 'sl_crest_holder');
    tubePolyline(M.auburn, [
      [0.030, 0, 0.246],
      [-0.012, 0, 0.292],
      [-0.082, 0, 0.284],
      [-0.150, 0, 0.224],
      [-0.196, 0, 0.130],
      [-0.208, 0, 0.052],
    ], [0.036, 0.050, 0.054, 0.048, 0.034, 0.010], 7, [0, 1, 0], 'sl_crest');
    // small side plume tuft for volume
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

  sec(rig.glow, () => {
    diamondBlade(M.glow, [
      { z: 0.095, hw: 0.050, ht: 0.022 },
      { z: 0.140, hw: 0.056, ht: 0.021 },
      { z: 0.285, hw: 0.047, ht: 0.016 },
      { z: 0.378, hw: 0.031, ht: 0.011 },
      { z: 0.447, hw: 0.003, ht: 0.002 },
    ], null, 'sl_blade_glow', false);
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

  // legs (local frames: thigh/shin along -Z, foot origin at ankle)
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

function buildThrustChar(M) {
  const rig = {
    torso: [], head: [], cape: [],
    upperR: [], foreR: [], upperL: [], foreL: [],
    thighR: [], shinR: [], footR: [], thighL: [], shinL: [], footL: [],
    weapon: [], glow: [], shield: [],
    tipZ: 0.36, shieldGripBack: 0.05,
  };
  const sec = (arr, fn) => { bucket = arr; fn(); };

  sec(rig.torso, () => {
    boxAt(M.navy, [0.21, 0.195, 0.145], [0, 0, 0.005], null, 0.03, 'th_pelvis');
    ringLoft(M.blueDark, [
      { z: -0.085, rx: 0.148, ry: 0.128 },
      { z: -0.020, rx: 0.140, ry: 0.122 },
    ], 10, false, 'th_faulds');
    ringLoft(M.gold, [
      { z: -0.098, rx: 0.153, ry: 0.132 },
      { z: -0.070, rx: 0.151, ry: 0.131 },
    ], 10, false, 'th_faulds_trim');
    boxAt(M.blue, [0.05, 0.125, 0.115], [0.112, 0, -0.055], [0, 0.08, 0], 0.02, 'th_tasset');
    boxAt(M.gold, [0.054, 0.13, 0.03], [0.124, 0, -0.108], [0, 0.08, 0], 0.008, 'th_tasset_trim');
    ringLoft(M.leather, [
      { z: 0.030, rx: 0.140, ry: 0.124 },
      { z: 0.076, rx: 0.145, ry: 0.129 },
    ], 10, false, 'th_belt');
    boxAt(M.gold, [0.058, 0.056, 0.058], [0.136, 0, 0.054], [0, Math.PI / 4, 0], 0.008, 'th_buckle');
    ringLoft(M.blue, [
      { z: 0.060, rx: 0.135, ry: 0.119 },
      { z: 0.100, rx: 0.160, ry: 0.138 },
      { z: 0.190, rx: 0.178, ry: 0.152 },
      { z: 0.262, rx: 0.158, ry: 0.136 },
      { z: 0.305, rx: 0.100, ry: 0.090 },
    ], 10, false, 'th_breastplate');
    ringLoft(M.gold, [
      { z: 0.058, rx: 0.144, ry: 0.126 },
      { z: 0.094, rx: 0.152, ry: 0.131 },
    ], 10, false, 'th_waist_trim');
    ringLoft(M.gold, [
      { z: 0.214, rx: 0.171, ry: 0.146 },
      { z: 0.244, rx: 0.167, ry: 0.143 },
    ], 10, false, 'th_chest_band');
    ringLoft(M.gold, [
      { z: 0.282, rx: 0.104, ry: 0.094 },
      { z: 0.328, rx: 0.088, ry: 0.084 },
    ], 8, false, 'th_collar');
    icoAt(M.gold, [0.046, 0.028, 0.046], [0.100, -0.140, 0.190], null, 1, 'th_emblem');
    icoAt(M.plume, [0.020, 0.016, 0.020], [0.110, -0.156, 0.190], null, 1, 'th_emblem_gem');
    for (const sy of [-1, 1]) {
      icoAt(M.gold, [0.112, 0.102, 0.090], [0, sy * 0.228, 0.278], null, 2, 'th_pauldron_top');
      boxAt(M.blue, [0.168, 0.122, 0.076], [0, sy * 0.266, 0.224], [sy * 0.38, 0, 0], 0.02, 'th_pauldron_low');
      boxAt(M.gold, [0.178, 0.032, 0.082], [0, sy * 0.292, 0.202], [sy * 0.38, 0, 0], 0.008, 'th_pauldron_trim');
      icoAt(M.gold, [0.032, 0.032, 0.032], [0, sy * 0.230, 0.356], null, 1, 'th_pauldron_stud');
    }
  });

  sec(rig.cape, () => {
    sail(M.cape, 'th_cape', { len: 0.27, drop: 0.33, w0: 0.09, w1: 0.195, nu: 6, nv: 4 });
    sail(M.capeTrim, 'th_cape_trim', { len: 0.23, drop: 0.27, w0: 0.065, w1: 0.16, nu: 5, nv: 3 });
  });

  sec(rig.head, () => {
    limb(M.skin, [0, 0, -0.015], [0.006, 0, 0.045], 0.048, 0.046, 8, 'th_neck');
    icoAt(M.skin, [0.100, 0.098, 0.108], [0.012, 0, 0.085], null, 2, 'th_head', true);
    for (const sy of [-1, 1]) {
      icoAt(M.eye, [0.014, 0.011, 0.021], [0.092, sy * 0.046, 0.088], null, 1, 'th_eye');
      boxAt(M.blueDark, [0.038, 0.014, 0.012], [0.096, sy * 0.046, 0.118], [0, 0.16, -sy * 0.10], 0, 'th_brow');
    }
    // gold helm dome + brow band + blue cheek guards + gold nose guard
    icoAt(M.gold, [0.121, 0.116, 0.093], [-0.012, 0, 0.168], null, 2, 'th_helm_dome', true);
    ringLoftWithM(M.goldDark, [
      { z: 0.150, rx: 0.124, ry: 0.119, cx: -0.012, cy: 0 },
      { z: 0.184, rx: 0.122, ry: 0.117, cx: -0.012, cy: 0 },
    ], 12, false, 'th_helm_band');
    for (const sy of [-1, 1]) {
      boxAt(M.blue, [0.086, 0.030, 0.086], [0.020, sy * 0.103, 0.104], [0, 0.10, 0], 0.012, 'th_cheek');
    }
    boxAt(M.gold, [0.022, 0.024, 0.078], [0.104, 0, 0.120], null, 0.006, 'th_noseguard');
    // gold crest ridge + blue horsehair plume sweeping back
    boxAt(M.gold, [0.05, 0.036, 0.042], [0.028, 0, 0.242], [0, 0.2, 0], 0.008, 'th_crest_holder');
    tubePolyline(M.plume, [
      [0.026, 0, 0.248],
      [-0.016, 0, 0.296],
      [-0.086, 0, 0.290],
      [-0.156, 0, 0.232],
      [-0.204, 0, 0.140],
      [-0.220, 0, 0.062],
    ], [0.036, 0.050, 0.054, 0.048, 0.034, 0.010], 7, [0, 1, 0], 'th_plume');
    tubePolyline(M.plume, [
      [0.018, 0.0, 0.272],
      [-0.044, 0.0, 0.318],
      [-0.116, 0.0, 0.300],
      [-0.172, 0.0, 0.244],
    ], [0.022, 0.030, 0.026, 0.006], 5, [0, 1, 0], 'th_plume_top');
  });

  const armGeo = (sy, arrU, arrF, isRight) => {
    const tag = isRight ? 'r' : 'l';
    sec(arrU, () => {
      limb(M.blue, [0, 0, 0.012], [0, 0, -0.20], 0.067, 0.055, 8, 'th_uarm_' + tag);
      limb(M.gold, [0, 0, -0.152], [0, 0, -0.180], 0.062, 0.062, 8, 'th_uarm_cuff_' + tag);
    });
    sec(arrF, () => {
      limb(M.gold, [0, 0, 0.022], [0, 0, -0.006], 0.070, 0.068, 8, 'th_elbow_cuff_' + tag);
      limb(M.steel, [0, 0, 0.010], [0, 0, -0.168], 0.062, 0.050, 8, 'th_vambrace_' + tag);
      limb(M.gold, [0, 0, -0.148], [0, 0, -0.174], 0.056, 0.054, 8, 'th_wrist_cuff_' + tag);
      icoAt(M.gold, [0.049, 0.049, 0.053], [0, 0, -0.190], null, 1, 'th_hand_' + tag);
    });
  };
  armGeo(-1, rig.upperR, rig.foreR, true);
  armGeo(1, rig.upperL, rig.foreL, false);

  sec(rig.weapon, () => {
    limb(M.shaft, [0, 0, -0.48], [0, 0, 0.200], 0.020, 0.020, 8, 'th_shaft');
    icoAt(M.gold, [0.028, 0.028, 0.036], [0, 0, -0.486], null, 1, 'th_butt_cap');
    limb(M.gold, [0, 0, -0.482], [0, 0, -0.525], 0.020, 0.004, 6, 'th_butt_spike');
    limb(M.leather, [0, 0, -0.068], [0, 0, 0.060], 0.026, 0.026, 8, 'th_grip');
    for (const bz of [-0.105, 0.088, 0.156]) {
      limb(M.gold, [0, 0, bz - 0.013], [0, 0, bz + 0.013], 0.026, 0.026, 8, 'th_band');
    }
    limb(M.gold, [0, 0, 0.180], [0, 0, 0.212], 0.030, 0.048, 8, 'th_blade_collar');
    boxAt(M.gold, [0.108, 0.038, 0.026], [0, 0, 0.200], null, 0.008, 'th_quillon');
    diamondBlade(M.steel, [
      { z: 0.206, hw: 0.022, ht: 0.012 },
      { z: 0.234, hw: 0.052, ht: 0.016 },
      { z: 0.286, hw: 0.046, ht: 0.012 },
      { z: 0.336, hw: 0.022, ht: 0.007 },
      { z: 0.362, hw: 0.002, ht: 0.002 },
    ], null, 'th_blade', false);
    // blue tassel under the collar
    limb(M.plume, [0, 0.026, 0.176], [0.024, 0.034, 0.124], 0.019, 0.017, 6, 'th_tassel_1');
    limb(M.plume, [0.024, 0.034, 0.124], [0.012, 0.036, 0.068], 0.017, 0.005, 6, 'th_tassel_2');
  });

  sec(rig.glow, () => {
    diamondBlade(M.glow, [
      { z: 0.212, hw: 0.026, ht: 0.018 },
      { z: 0.238, hw: 0.058, ht: 0.022 },
      { z: 0.290, hw: 0.051, ht: 0.017 },
      { z: 0.340, hw: 0.025, ht: 0.010 },
      { z: 0.368, hw: 0.002, ht: 0.002 },
    ], null, 'th_blade_glow', false);
  });

  // round buckler: local face plane XZ, front normal -Y, radius 0.132
  sec(rig.shield, () => {
    limb(M.gold, [0, -0.012, 0], [0, 0.030, 0], 0.136, 0.136, 16, 'th_buckler_rim');
    limb(M.blue, [0, -0.030, 0], [0, 0.004, 0], 0.114, 0.114, 16, 'th_buckler_face');
    icoAt(M.gold, [0.042, 0.028, 0.042], [0, -0.040, 0], null, 1, 'th_buckler_boss');
    for (let k = 0; k < 4; k++) {
      const a = Math.PI / 4 + k * Math.PI / 2;
      icoAt(M.gold, [0.016, 0.012, 0.016], [Math.cos(a) * 0.078, -0.033, Math.sin(a) * 0.078], null, 1, 'th_buckler_stud');
    }
  });

  const legGeo = (sy, thighArr, shinArr, footArr) => {
    const tag = sy < 0 ? 'r' : 'l';
    sec(thighArr, () => {
      limb(M.navy, [0, 0, 0.015], [0, 0, -0.21], 0.084, 0.066, 8, 'th_thigh_' + tag);
    });
    sec(shinArr, () => {
      icoAt(M.gold, [0.068, 0.066, 0.064], [0.006, 0, 0.0], null, 1, 'th_knee_' + tag);
      icoAt(M.blue, [0.030, 0.030, 0.030], [0.060, 0, 0.0], null, 1, 'th_knee_stud_' + tag);
      limb(M.steel, [0, 0, 0.0], [0, 0, -0.19], 0.066, 0.052, 8, 'th_greave_' + tag);
      limb(M.gold, [0, 0, -0.162], [0, 0, -0.190], 0.058, 0.060, 8, 'th_ankle_cuff_' + tag);
    });
    sec(footArr, () => {
      boxAt(M.blue, [0.21, 0.125, 0.085], [0.045, 0, -0.045], null, 0.022, 'th_boot_' + tag);
      boxAt(M.gold, [0.075, 0.128, 0.060], [0.115, 0, -0.052], null, 0.015, 'th_toecap_' + tag);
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
  const tip = tfV(Mw, [0, 0, rig.tipZ]);
  const butt = tfV(Mw, [0, 0, -0.48]);
  const handW = rR.wrist;

  // left arm + shield/buckler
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
// Pose tables (8 frames at phase = i/7: 0 ready, 1 windup, 2-5 strike, 6-7 rec)
// ===========================================================================

const SLASH_POSES = [
  { // 0 ready guard
    pelvis: [0.00, 0, 0.445], lean: 0.10, twist: -0.10, roll: 0.0, headPitch: -0.02, cape: 0.10,
    footR: { x: 0.07, y: -0.11, pitch: 0 }, footL: { x: -0.09, y: 0.11, pitch: 0 },
    handR: [0.25, -0.20, 0.64], weaponA: 0.55, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.26, -0.03, 0.455], yaw: 0.95, tiltY: 0.05, tiltX: 0.0 }, glow: false,
  },
  { // 1 coiled windup peak (sword drawn back/up over shoulder, crouched back)
    pelvis: [-0.075, 0, 0.425], lean: -0.13, twist: -0.36, roll: 0.03, headPitch: 0.06, cape: 0.28,
    footR: { x: 0.06, y: -0.11, pitch: 0 }, footL: { x: -0.135, y: 0.12, pitch: 0 },
    handR: [-0.24, -0.215, 0.93], weaponA: -1.05, weaponT: 0.16, elbowR: [-0.4, -0.35, -1],
    shield: { pos: [0.115, -0.02, 0.51], yaw: 0.80, tiltY: -0.05, tiltX: 0.05 }, glow: false,
  },
  { // 2 strike launch: sweep over the top, stepping in, trail begins
    pelvis: [0.02, 0, 0.415], lean: 0.20, twist: -0.08, roll: 0.0, headPitch: -0.08, cape: 0.60,
    footR: { x: 0.10, y: -0.11, pitch: -0.12, lift: 0.045 }, footL: { x: -0.125, y: 0.115, pitch: 0.12 },
    handR: [0.16, -0.22, 1.00], weaponA: 0.42, weaponT: 0.20, elbowR: [0.6, -0.4, -0.2],
    shield: { pos: [0.14, -0.04, 0.50], yaw: 0.75, tiltY: -0.10, tiltX: 0.05 }, glow: true,
  },
  { // 3 active slash: arm & blade extended forward-down diagonal, lunge planted, big arc
    pelvis: [0.055, 0, 0.405], lean: 0.26, twist: 0.12, roll: -0.04, headPitch: -0.18, cape: 0.85,
    footR: { x: 0.215, y: -0.115, pitch: 0 }, footL: { x: -0.155, y: 0.12, pitch: 0.38 },
    handR: [0.40, -0.21, 0.82], weaponA: 1.15, weaponT: 0.22, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.155, 0.03, 0.47], yaw: 0.70, tiltY: 0.10, tiltX: 0.05 }, glow: true,
  },
  { // 4 follow-through: blade swept down-forward, arc sweeps low
    pelvis: [0.065, 0, 0.39], lean: 0.33, twist: 0.20, roll: -0.05, headPitch: -0.22, cape: 0.70,
    footR: { x: 0.225, y: -0.115, pitch: 0 }, footL: { x: -0.165, y: 0.12, pitch: 0.42 },
    handR: [0.40, -0.215, 0.60], weaponA: 2.15, weaponT: 0.22, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.17, 0.04, 0.44], yaw: 0.65, tiltY: 0.16, tiltX: 0.05 }, glow: true,
  },
  { // 5 follow-through settle: blade low, trail thinning/fading
    pelvis: [0.075, 0, 0.395], lean: 0.34, twist: 0.14, roll: -0.03, headPitch: -0.16, cape: 0.45,
    footR: { x: 0.22, y: -0.115, pitch: 0 }, footL: { x: -0.155, y: 0.12, pitch: 0.36 },
    handR: [0.26, -0.20, 0.52], weaponA: 2.62, weaponT: 0.20, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.17, 0.03, 0.46], yaw: 0.68, tiltY: 0.12, tiltX: 0.04 }, glow: true,
  },
  { // 6 recovery: rising, sword coming back to guard, fading motes only
    pelvis: [0.035, 0, 0.425], lean: 0.18, twist: 0.02, roll: 0.0, headPitch: -0.06, cape: 0.25,
    footR: { x: 0.15, y: -0.112, pitch: -0.08, lift: 0.03 }, footL: { x: -0.12, y: 0.115, pitch: 0.12 },
    handR: [0.24, -0.18, 0.62], weaponA: 1.15, weaponT: 0.20, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.205, 0.005, 0.505], yaw: 0.85, tiltY: 0.04, tiltX: 0.02 }, glow: false,
  },
  { // 7 reset to ready guard (same as frame 0 for clean loop)
    pelvis: [0.00, 0, 0.445], lean: 0.10, twist: -0.10, roll: 0.0, headPitch: -0.02, cape: 0.10,
    footR: { x: 0.07, y: -0.11, pitch: 0 }, footL: { x: -0.09, y: 0.11, pitch: 0 },
    handR: [0.25, -0.20, 0.64], weaponA: 0.55, weaponT: 0.20, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.26, -0.03, 0.455], yaw: 0.95, tiltY: 0.05, tiltX: 0.0 }, glow: false,
  },
];

const THRUST_POSES = [
  { // 0 braced ready guard (spear planted upright-forward, buckler guarding chest)
    pelvis: [0.0, 0, 0.455], lean: 0.08, twist: -0.08, roll: 0.0, headPitch: -0.02, cape: 0.12,
    footR: { x: 0.06, y: -0.11, pitch: 0 }, footL: { x: -0.09, y: 0.11, pitch: 0 },
    handR: [0.25, -0.22, 0.64], weaponA: 0.30, weaponT: 0.12, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.13, -0.045, 0.50], yaw: 1.0, tiltY: 0.04, tiltX: 0.0 }, glow: false,
  },
  { // 1 deep crouched windup: spear pulled far back level, cocked arm, coiled legs
    pelvis: [-0.09, 0, 0.345], lean: 0.15, twist: -0.30, roll: 0.0, headPitch: 0.16, cape: 0.20,
    footR: { x: 0.10, y: -0.11, pitch: 0 }, footL: { x: -0.20, y: 0.11, pitch: 0 },
    handR: [-0.275, -0.225, 0.56], weaponA: 1.38, weaponT: 0.06, elbowR: [-0.5, -0.2, 1.0],
    shield: { pos: [0.10, -0.03, 0.50], yaw: 0.85, tiltY: 0.05, tiltX: 0.0 }, glow: false,
  },
  { // 2 launch: driving forward, front leg reaching, arm punching spear forward, streak starts
    pelvis: [-0.02, 0, 0.39], lean: 0.28, twist: -0.10, roll: 0.0, headPitch: -0.10, cape: 0.80,
    footR: { x: 0.17, y: -0.115, pitch: -0.18, lift: 0.07 }, footL: { x: -0.19, y: 0.115, pitch: 0.32 },
    handR: [0.245, -0.20, 0.67], weaponA: 1.50, weaponT: 0.08, elbowR: [0.0, -0.3, -1],
    shield: { pos: [0.02, 0.02, 0.50], yaw: 0.75, tiltY: 0.08, tiltX: 0.0 }, glow: true,
  },
  { // 3 full lunge: front leg planted deep, rear leg driving, spear fully extended right
    pelvis: [0.03, 0, 0.415], lean: 0.33, twist: 0.12, roll: 0.0, headPitch: -0.22, cape: 0.85,
    footR: { x: 0.25, y: -0.115, pitch: 0 }, footL: { x: -0.16, y: 0.115, pitch: 0.38 },
    handR: [0.438, -0.17, 0.655], weaponA: 1.565, weaponT: 0.10, elbowR: [0.0, -0.3, -1],
    shield: { pos: [-0.11, 0.02, 0.51], yaw: 0.55, tiltY: 0.15, tiltX: 0.0 }, glow: true,
  },
  { // 4 max extension hold: body drives a touch further, streak peaks
    pelvis: [0.045, 0, 0.405], lean: 0.38, twist: 0.14, roll: 0.0, headPitch: -0.26, cape: 0.70,
    footR: { x: 0.26, y: -0.115, pitch: 0 }, footL: { x: -0.17, y: 0.115, pitch: 0.43 },
    handR: [0.440, -0.17, 0.645], weaponA: 1.585, weaponT: 0.10, elbowR: [0.0, -0.3, -1],
    shield: { pos: [-0.12, 0.02, 0.49], yaw: 0.55, tiltY: 0.16, tiltX: 0.0 }, glow: true,
  },
  { // 5 retract start: spear easing back, streak thinning, stance holding
    pelvis: [0.035, 0, 0.42], lean: 0.30, twist: 0.05, roll: 0.0, headPitch: -0.18, cape: 0.48,
    footR: { x: 0.25, y: -0.115, pitch: 0 }, footL: { x: -0.16, y: 0.115, pitch: 0.30 },
    handR: [0.38, -0.18, 0.62], weaponA: 1.50, weaponT: 0.10, elbowR: [0.0, -0.3, -1],
    shield: { pos: [-0.04, 0.03, 0.50], yaw: 0.62, tiltY: 0.12, tiltX: 0.0 }, glow: true,
  },
  { // 6 recovery: straightening, spear lifting back to guard, front foot stepping back
    pelvis: [0.0, 0, 0.435], lean: 0.16, twist: -0.05, roll: 0.0, headPitch: -0.06, cape: 0.25,
    footR: { x: 0.18, y: -0.112, pitch: -0.10, lift: 0.035 }, footL: { x: -0.13, y: 0.112, pitch: 0.10 },
    handR: [0.25, -0.20, 0.62], weaponA: 0.78, weaponT: 0.12, elbowR: [0.1, -0.3, -1],
    shield: { pos: [0.08, 0.0, 0.53], yaw: 0.80, tiltY: 0.06, tiltX: 0.0 }, glow: false,
  },
  { // 7 braced ready (same as frame 0 for clean loop)
    pelvis: [0.0, 0, 0.455], lean: 0.08, twist: -0.08, roll: 0.0, headPitch: -0.02, cape: 0.12,
    footR: { x: 0.06, y: -0.11, pitch: 0 }, footL: { x: -0.09, y: 0.11, pitch: 0 },
    handR: [0.25, -0.22, 0.64], weaponA: 0.30, weaponT: 0.12, elbowR: [0.2, -0.3, -1],
    shield: { pos: [0.13, -0.045, 0.50], yaw: 1.0, tiltY: 0.04, tiltX: 0.0 }, glow: false,
  },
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

function fxDot(mat, name, p, r) {
  return tagFX(icoAt(mat, [r, r, r], p, null, 1, name, true));
}

function rnd(seed) {
  const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

function clampPt(p, loX, hiX, loZ, hiZ) {
  return [Math.min(hiX, Math.max(loX, p[0])), Math.min(hiZ, Math.max(loZ, p[1]))];
}

function buildSlashFX(i, info, fx) {
  bucket = fxBucket;
  const ctr = [0.0, 0.62];
  if (i >= 2 && i <= 5) {
    const cfg = {
      2: { Ro: 0.765, hw: 0.125, sweep: 1.22, thick: 0.028, sparks: 0 },
      3: { Ro: 0.788, hw: 0.145, sweep: 1.74, thick: 0.032, sparks: 7 },
      4: { Ro: 0.786, hw: 0.115, sweep: 1.46, thick: 0.030, sparks: 6 },
      5: { Ro: 0.700, hw: 0.085, sweep: 0.96, thick: 0.025, sparks: 3 },
    }[i];
    const tip = info.tip;
    const phiHead = Math.atan2(tip.z - ctr[1], tip.x - ctr[0]);
    const phiTail = phiHead + cfg.sweep;
    // outer body (deep blue)
    crescent(fx.blue, 'fx_arc_big', ctr, cfg.Ro - cfg.hw, phiTail, phiHead, cfg.hw, cfg.thick, -0.235, -0.22, 18);
    // mid glow (cyan), nested toward outer edge
    const sw2 = cfg.sweep * 0.86;
    crescent(fx.cyan, 'fx_arc_mid', ctr, cfg.Ro - cfg.hw * 0.60, phiHead + sw2, phiHead + 0.03, cfg.hw * 0.60, cfg.thick * 1.05, -0.262, -0.22, 16);
    // core (near-white), near leading edge
    const sw3 = cfg.sweep * 0.52;
    crescent(fx.core, 'fx_arc_core', ctr, cfg.Ro - cfg.hw * 0.25, phiHead + sw3, phiHead + 0.045, cfg.hw * 0.25, cfg.thick * 1.1, -0.288, -0.22, 14);

    // flying sparks / darts shed tangentially from the swing
    for (let k = 0; k < cfg.sparks; k++) {
      const s = i * 13.7 + k * 3.1 + 1.3;
      const a = phiHead + 0.08 + rnd(s) * Math.min(0.95, cfg.sweep * 0.62);
      const rad = cfg.Ro * (0.80 + 0.24 * rnd(s + 7.1));
      const p0 = [ctr[0] + Math.cos(a) * rad, ctr[1] + Math.sin(a) * rad];
      const len = 0.06 + 0.095 * rnd(s + 3.3);
      const tx = Math.sin(a), tz = -Math.cos(a);
      const rx = Math.cos(a), rz = Math.sin(a);
      const dirx = tx + rx * 0.22, dirz = tz + rz * 0.22;
      const dn = Math.hypot(dirx, dirz);
      let p1 = [p0[0] + (dirx / dn) * len, p0[1] + (dirz / dn) * len];
      p1 = clampPt(p1, -0.79, 0.800, 0.06, 1.43);
      const a0 = clampPt(p0, -0.79, 0.790, 0.06, 1.43);
      const w = 0.011 + 0.010 * rnd(s + 9.7);
      streak(k % 2 === 0 ? fx.spark : fx.cyan, 'fx_slash_spark', a0, p1, w, 0.6, -0.30, 0.55, 7);
      if (k < 3) {
        fxDot(fx.core, 'fx_slash_mote', [p1[0], -0.31, p1[1]], 0.011 + 0.006 * rnd(s + 5.5));
      }
    }
  }
}

function buildThrustFX(i, info, fx) {
  bucket = fxBucket;
  if (i < 2 || i > 5) return;
  const tip = info.tip;
  // spear axis in XZ (pointing toward tip)
  const Mw = info.weaponM;
  const d0 = tf(Mw, 0, 0, 0);
  const d1 = tf(Mw, 0, 0, 0.3);
  let dx = d1[0] - d0[0], dz = d1[2] - d0[2];
  const dn = Math.hypot(dx, dz);
  dx /= dn; dz /= dn;
  const axisPt = (lead, zOff) => [tip.x + dx * lead, tip.z + dz * lead + zOff];
  const mk = (mat, name, lead, zOff, L, H, thick, y, skew) => {
    const hd = axisPt(lead, zOff);
    const tl = [hd[0] - dx * L, hd[1] - dz * L];
    return streak(mat, name, tl, hd, H, thick, y, skew, 18);
  };

  let nSp = 0;
  if (i === 2) {
    mk(fx.blue, 'fx_th_main', 0.00, 0.0, 0.44, 0.038, 0.55, -0.232, 0.4);
    mk(fx.cyan, 'fx_th_mid', 0.00, 0.0, 0.29, 0.019, 0.65, -0.250, 0.4);
    mk(fx.core, 'fx_th_core', 0.00, 0.0, 0.15, 0.009, 0.7, -0.264, 0.4);
    mk(fx.blue, 'fx_th_sideA', -0.06, -0.10, 0.38, 0.013, 0.6, -0.18, 0.5);
    mk(fx.blue, 'fx_th_sideB', -0.03, 0.12, 0.28, 0.011, 0.6, -0.18, 0.5);
    nSp = 2;
  } else if (i === 3) {
    mk(fx.blue, 'fx_th_main', 0.00, 0.0, 1.04, 0.064, 0.50, -0.232, 0.38);
    mk(fx.cyan, 'fx_th_mid', 0.00, 0.0, 0.88, 0.034, 0.62, -0.250, 0.38);
    mk(fx.core, 'fx_th_core', 0.00, 0.0, 0.66, 0.013, 0.75, -0.266, 0.38);
    mk(fx.cyan, 'fx_th_sideA', -0.09, -0.115, 0.78, 0.015, 0.6, -0.18, 0.5);
    mk(fx.blue, 'fx_th_sideB', -0.07, 0.115, 0.60, 0.013, 0.6, -0.18, 0.5);
    mk(fx.blue, 'fx_th_sideC', -0.12, 0.215, 0.44, 0.010, 0.6, -0.16, 0.5);
    nSp = 6;
  } else if (i === 4) {
    mk(fx.blue, 'fx_th_main', 0.00, 0.0, 0.94, 0.055, 0.50, -0.232, 0.38);
    mk(fx.cyan, 'fx_th_mid', 0.00, 0.0, 0.76, 0.030, 0.62, -0.250, 0.38);
    mk(fx.core, 'fx_th_core', 0.00, 0.0, 0.54, 0.012, 0.75, -0.266, 0.38);
    mk(fx.blue, 'fx_th_sideA', -0.08, -0.10, 0.68, 0.013, 0.6, -0.18, 0.5);
    mk(fx.blue, 'fx_th_sideB', -0.06, 0.10, 0.52, 0.012, 0.6, -0.18, 0.5);
    nSp = 5;
  } else if (i === 5) {
    mk(fx.cyan, 'fx_th_main', 0.00, 0.0, 0.54, 0.028, 0.55, -0.232, 0.42);
    mk(fx.core, 'fx_th_core', 0.00, 0.0, 0.34, 0.010, 0.7, -0.250, 0.42);
    mk(fx.blue, 'fx_th_sideA', -0.05, -0.075, 0.38, 0.010, 0.6, -0.18, 0.5);
    mk(fx.blue, 'fx_th_sideB', -0.04, 0.070, 0.30, 0.009, 0.6, -0.18, 0.5);
    nSp = 3;
  }

  // impact / motion sparks radiating around the spear point (kept inside bounds)
  if (nSp > 0) {
    const cx = tip.x - (i === 2 ? 0.02 : 0.075);
    const cz = tip.z;
    const angs = i === 5
      ? [120, 200, 300]
      : (i === 2 ? [70, 140] : (i === 3 ? [55, 85, 115, 150, 205, 235, 270, 310] : [60, 100, 140, 220, 265, 300]));
    for (let k = 0; k < nSp; k++) {
      const s = i * 17.3 + k * 4.7 + 0.7;
      const ang = (angs[k % angs.length] + (rnd(s) - 0.5) * 16) * Math.PI / 180;
      const ux = Math.cos(ang), uz = Math.sin(ang);
      const r0 = (i === 2 ? 0.03 : 0.06) + 0.025 * rnd(s + 1.9);
      const len = (i === 5 ? 0.035 : 0.055) + 0.045 * rnd(s + 3.1);
      let p0 = [cx + ux * r0, cz + uz * r0];
      let p1 = [cx + ux * (r0 + len), cz + uz * (r0 + len)];
      p1 = clampPt(p1, -0.79, 0.798, 0.07, 1.43);
      p0 = clampPt(p0, -0.79, 0.792, 0.07, 1.43);
      const w = 0.007 + 0.005 * rnd(s + 5.3);
      streak(k % 4 === 0 ? fx.core : fx.spark, 'fx_th_spark', [p0[0], p0[1]], [p1[0], p1[1]], w, 0.65, -0.29, 0.55, 7);
    }
    // small trailing embers along the streak axis
    if (i === 3 || i === 4) {
      for (let k = 0; k < 3; k++) {
        const s = i * 9.1 + k * 6.3;
        const ex = tip.x - 0.22 - 0.55 * rnd(s);
        const ez = tip.z + (rnd(s + 2.2) - 0.5) * 0.24;
        fxDot(fx.spark, 'fx_th_ember', [ex, -0.305, ez], 0.012 + 0.007 * rnd(s + 4.4));
      }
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

async function runStyle(style, buildFn, poses, fxFn, M) {
  const rig = buildFn(M[style]);
  const frames = [];
  const diag = [];
  const frameInfo = [];
  for (let i = 0; i < 8; i++) {
    const pose = poses[i];
    const info = applyPose(rig, pose, diag, `${style}#${i}`);
    buildSlashOrThrustFx(fxFn, i, info, M.fx);
    C.view_layer.update();
    const path = `${FRAME_DIR}/${style}_${i}.png`;
    const r = await ba.render.frame({ path });
    frames.push(path);
    clearFX();
    frameInfo.push({
      i,
      phase: +(i / 7).toFixed(4),
      tip: [info.tip.x, info.tip.y, info.tip.z].map((v) => +v.toFixed(3)),
      render: r && r.stats ? { mean_luma: r.stats.mean_luma ?? null } : null,
    });
  }
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_anim_${style}.png`,
    images: frames,
    cols: 4,
    tile_width: 320,
  });
  removeObjects(rigObjects(rig));
  return {
    style,
    frames,
    diag,
    sheet: { path: sheet.path, width: sheet.width, height: sheet.height, cells: sheet.cells },
    frameInfo,
  };
}

function buildSlashOrThrustFx(fn, i, info, fx) {
  if (fn === 'slash') buildSlashFX(i, info, fx);
  else buildThrustFX(i, info, fx);
}

// ===========================================================================
// Main
// ===========================================================================

await buildStage();
const MATS = buildMaterials();
const diagAll = [];
const results = [];
for (const cfg of [
  { style: 'slash', buildFn: buildSlashChar, poses: SLASH_POSES, fxFn: 'slash' },
  { style: 'thrust', buildFn: buildThrustChar, poses: THRUST_POSES, fxFn: 'thrust' },
]) {
  const r = await runStyle(cfg.style, cfg.buildFn, cfg.poses, cfg.fxFn, MATS);
  results.push(r);
}

return {
  camera: { location: [stageCam.location.x, stageCam.location.y, stageCam.location.z], ortho_scale: ORTHO_SCALE, res: RES },
  results,
};
