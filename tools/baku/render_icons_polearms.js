// 3D-rendered lance / polearm item icons (polearms batch).
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ba --session ds-baku-ic-polearms script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_icons_polearms.js
//
// Writes 256x256 RGBA transparent PNGs to assets/icons/ for:
//   guardian_lance, halberd_lance, iron_lance, javelin, lantern_spear, short_spear
// and a QA contact sheet to /tmp/baku_qa/sheet_icons_polearms.png.

import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (matches tools/baku/render_item_icons.js)
// ---------------------------------------------------------------------------

function clearAll() {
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
}

function makeMat(name, o) {
  const m = D.materials.new(name);
  m.use_nodes = true;
  const p = m.node_tree.nodes.get('Principled BSDF');
  const set = function (k, v) {
    const s = p.inputs.get(k);
    if (s) s.default_value = v;
  };
  const c = o.color || [0.8, 0.8, 0.8];
  set('Base Color', [c[0], c[1], c[2], 1]);
  set('Metallic', o.metallic !== undefined ? o.metallic : 0);
  set('Roughness', o.roughness !== undefined ? o.roughness : 0.5);
  if (o.ior !== undefined) set('IOR', o.ior);
  if (o.transmission !== undefined) set('Transmission Weight', o.transmission);
  if (o.coat !== undefined) {
    set('Coat Weight', o.coat);
    set('Coat Roughness', o.coat_rough !== undefined ? o.coat_rough : 0.06);
  }
  if (o.emission) {
    set('Emission Color', [o.emission[0], o.emission[1], o.emission[2], 1]);
    set('Emission Strength', o.emission_strength !== undefined ? o.emission_strength : 2.5);
  }
  if (o.alpha !== undefined) set('Alpha', o.alpha);
  return m;
}

function finish(ob, mat, smooth) {
  if (mat) ob.data.materials.append(mat);
  if (smooth) ob.data.shade_smooth();
  return ob;
}

function addCyl(name, r, depth, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_cylinder_add({
    vertices: o.verts || 12,
    radius: r,
    depth: depth,
    location: loc,
    rotation: o.rot || [0, 0, 0]
  });
  const ob = C.active_object;
  ob.name = name;
  if (o.rotQuat) ob.rotation_euler = o.rotQuat.to_euler();
  return finish(ob, mat, o.smooth);
}

function addCone(name, r1, r2, depth, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_cone_add({
    vertices: o.verts || 12,
    radius1: r1,
    radius2: r2,
    depth: depth,
    location: loc,
    rotation: o.rot || [0, 0, 0],
    end_fill_type: o.fill || 'NGON'
  });
  const ob = C.active_object;
  ob.name = name;
  if (o.rotQuat) ob.rotation_euler = o.rotQuat.to_euler();
  return finish(ob, mat, o.smooth);
}

function addSphere(name, r, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_uv_sphere_add({
    segments: o.seg || 24,
    ring_count: o.rings || 12,
    radius: r,
    location: loc
  });
  const ob = C.active_object;
  ob.name = name;
  if (o.scale) ob.scale = o.scale;
  if (o.rot) ob.rotation_euler = o.rot;
  return finish(ob, mat, o.smooth !== undefined ? o.smooth : true);
}

function addIco(name, r, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_ico_sphere_add({
    subdivisions: o.sub || 1,
    radius: r,
    location: loc
  });
  const ob = C.active_object;
  ob.name = name;
  if (o.scale) ob.scale = o.scale;
  if (o.rot) ob.rotation_euler = o.rot;
  return finish(ob, mat, o.smooth || false);
}

function addCube(name, sizes, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_cube_add({ size: 1, location: loc, rotation: o.rot || [0, 0, 0] });
  const ob = C.active_object;
  ob.name = name;
  ob.scale = [sizes[0], sizes[1], sizes[2]];
  return finish(ob, mat, o.smooth || false);
}

function addTorus(name, majorR, minorR, loc, mat, o) {
  o = o || {};
  bpy.ops.mesh.primitive_torus_add({
    major_radius: majorR,
    minor_radius: minorR,
    major_segments: o.majorSeg || 28,
    minor_segments: o.minorSeg || 10,
    location: loc,
    rotation: o.rot || [0, 0, 0]
  });
  const ob = C.active_object;
  ob.name = name;
  return finish(ob, mat, o.smooth !== undefined ? o.smooth : true);
}

function addRod(name, p1, p2, r, mat, o) {
  o = o || {};
  const a = new Vector(p1);
  const b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).div(2);
  const q = d.to_track_quat('Z', 'Y');
  return addCyl(name, r, len, [mid.x, mid.y, mid.z], mat, Object.assign({}, o, { rotQuat: q }));
}

function addConeBetween(name, p1, p2, r1, r2, mat, o) {
  o = o || {};
  const a = new Vector(p1);
  const b = new Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).div(2);
  const q = d.to_track_quat('Z', 'Y');
  return addCone(name, r1, r2, len, [mid.x, mid.y, mid.z], mat, Object.assign({}, o, { rotQuat: q }));
}

function makeMeshObj(name, verts, faces, mat, smooth) {
  const me = D.meshes.new(name);
  me.from_pydata(verts, [], faces);
  me.update();
  const ob = D.objects.new(name, me);
  C.scene.collection.objects.link(ob);
  if (mat) me.materials.append(mat);
  if (smooth) me.shade_smooth();
  return ob;
}

// Lathe along +Z. profile = [[z, radius], ...] bottom to top. radius ~ 0 makes pole.
function makeLathe(name, profile, sides, mat, smooth, opts) {
  opts = opts || {};
  const verts = [];
  const rings = [];
  for (let i = 0; i < profile.length; i++) {
    const z = profile[i][0];
    const r = profile[i][1];
    if (r < 1e-5) {
      const idx = verts.length;
      verts.push([0, 0, z]);
      rings.push({ single: idx });
    } else {
      const start = verts.length;
      const twist = opts.twist ? opts.twist * i : 0;
      for (let s = 0; s < sides; s++) {
        const a = (2 * Math.PI * s) / sides + twist;
        verts.push([Math.cos(a) * r, Math.sin(a) * r, z]);
      }
      rings.push({ start: start, count: sides });
    }
  }
  const faces = [];
  for (let i = 0; i < rings.length - 1; i++) {
    const A = rings[i];
    const B = rings[i + 1];
    if (A.count && B.count) {
      for (let s = 0; s < sides; s++) {
        const s2 = (s + 1) % sides;
        faces.push([A.start + s, A.start + s2, B.start + s2, B.start + s]);
      }
    } else if (A.count && B.single !== undefined) {
      for (let s = 0; s < sides; s++) {
        const s2 = (s + 1) % sides;
        faces.push([A.start + s, A.start + s2, B.single]);
      }
    } else if (A.single !== undefined && B.count) {
      for (let s = 0; s < sides; s++) {
        const s2 = (s + 1) % sides;
        faces.push([A.single, B.start + s2, B.start + s]);
      }
    }
  }
  if (rings[0].count) {
    const A = rings[0];
    const f = [];
    for (let s = sides - 1; s >= 0; s--) f.push(A.start + s);
    faces.push(f);
  }
  if (rings[rings.length - 1].count) {
    const A = rings[rings.length - 1];
    const f = [];
    for (let s = 0; s < sides; s++) f.push(A.start + s);
    faces.push(f);
  }
  return makeMeshObj(name, verts, faces, mat, smooth);
}

// Curved blade with diamond cross-section in XY at each z station.
// stations: [{x, z, hw, t}, ...]
function makeBlade(name, stations, mat, smooth) {
  const verts = [];
  const faces = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    const hw = Math.max(0.001, s.hw || 0);
    const t = Math.max(0.001, s.t || 0);
    verts.push([s.x - hw, 0, s.z]);
    verts.push([s.x, t, s.z]);
    verts.push([s.x + hw, 0, s.z]);
    verts.push([s.x, -t, s.z]);
  }
  for (let i = 0; i < stations.length - 1; i++) {
    const a0 = i * 4;
    const b0 = (i + 1) * 4;
    for (let k = 0; k < 4; k++) {
      const k2 = (k + 1) % 4;
      faces.push([a0 + k, a0 + k2, b0 + k2, b0 + k]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const e = (stations.length - 1) * 4;
  faces.push([e, e + 1, e + 2, e + 3]);
  return makeMeshObj(name, verts, faces, mat, smooth || false);
}

function makeBladeAt(name, stations, mat, yOff) {
  const ob = makeBlade(name, stations, mat, false);
  ob.location = [ob.location.x, yOff || 0, ob.location.z];
  return ob;
}

// Leaf / feather slab in XZ plane, thickness along Y, bent centerline.
function makeLeaf(name, p0, p1, width, thickness, bend, mat, opts) {
  opts = opts || {};
  const seg = opts.seg || 10;
  const dx = p1[0] - p0[0];
  const dz = p1[1] - p0[1];
  const len = Math.sqrt(dx * dx + dz * dz);
  const px = -dz / len;
  const pz = dx / len;
  const yOff = opts.yOffset || 0;
  const verts = [];
  const faces = [];
  for (let i = 0; i <= seg; i++) {
    const t = i / seg;
    const wave = Math.sin(Math.PI * t);
    const cx0 = p0[0] + dx * t + px * bend * wave;
    const cz0 = p0[1] + dz * t + pz * bend * wave;
    const w = Math.max(0.004, width * Math.pow(wave, 0.72));
    const th = thickness * Math.max(0.12, Math.pow(wave, 0.45));
    const ax = cx0 + px * (w * 0.5);
    const az = cz0 + pz * (w * 0.5);
    const bx = cx0 - px * (w * 0.5);
    const bz = cz0 - pz * (w * 0.5);
    verts.push([ax, yOff, az]);
    verts.push([cx0, yOff + th * 0.5, cz0]);
    verts.push([bx, yOff, bz]);
    verts.push([cx0, yOff - th * 0.5, cz0]);
  }
  for (let i = 0; i < seg; i++) {
    const a0 = i * 4;
    const b0 = (i + 1) * 4;
    for (let k = 0; k < 4; k++) {
      const k2 = (k + 1) % 4;
      faces.push([a0 + k, a0 + k2, b0 + k2, b0 + k]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const e = seg * 4;
  faces.push([e, e + 1, e + 2, e + 3]);
  return makeMeshObj(name, verts, faces, mat, false);
}

// Crescent / arc ribbon in XZ plane, thick middle tapering to points at ends.
// Angles in degrees, standard math convention (0 = +X, 90 = +Z).
function makeCrescent(name, cx, cz, r, radialThick, a0, a1, thicknessY, mat, opts) {
  opts = opts || {};
  const seg = opts.seg || 26;
  const verts = [];
  const faces = [];
  const r0 = (a0 * Math.PI) / 180;
  const r1 = (a1 * Math.PI) / 180;
  for (let i = 0; i <= seg; i++) {
    const t = i / seg;
    const ang = r0 + (r1 - r0) * t;
    const wave = Math.sin(Math.PI * t);
    const half = (radialThick * 0.5) * Math.pow(Math.max(0.0001, wave), 0.62);
    const ro = r + half;
    const ri = r - half;
    const ca = Math.cos(ang);
    const sa = Math.sin(ang);
    const ox = cx + ca * ro;
    const oz = cz + sa * ro;
    const ix = cx + ca * ri;
    const iz = cz + sa * ri;
    const mx = cx + ca * r;
    const mz = cz + sa * r;
    const th = thicknessY * Math.max(0.25, Math.pow(Math.max(0.0001, wave), 0.35));
    verts.push([ox, 0, oz]);
    verts.push([mx, th * 0.5, mz]);
    verts.push([ix, 0, iz]);
    verts.push([mx, -th * 0.5, mz]);
  }
  for (let i = 0; i < seg; i++) {
    const a = i * 4;
    const b = (i + 1) * 4;
    for (let k = 0; k < 4; k++) {
      const k2 = (k + 1) % 4;
      faces.push([a + k, a + k2, b + k2, b + k]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const e = seg * 4;
  faces.push([e, e + 1, e + 2, e + 3]);
  return makeMeshObj(name, verts, faces, mat, false);
}

// Extruded faceted plate from an XZ outline (convex-ish, fan triangulated).
function makePlate(name, outline, thicknessY, yCenter, mat, bevel) {
  const n = outline.length;
  let cx = 0;
  let cz = 0;
  for (let i = 0; i < n; i++) { cx += outline[i][0]; cz += outline[i][1]; }
  cx /= n; cz /= n;
  const yf = yCenter - thicknessY * 0.5;
  const yb = yCenter + thicknessY * 0.5;
  const verts = [];
  const faces = [];
  // front center (0), front ring (1..n), back center (n+1), back ring (n+2..2n+1)
  verts.push([cx, yf, cz]);
  for (let i = 0; i < n; i++) verts.push([outline[i][0], yf, outline[i][1]]);
  verts.push([cx, yb, cz]);
  for (let i = 0; i < n; i++) verts.push([outline[i][0], yb, outline[i][1]]);
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    faces.push([0, 1 + i, 1 + j]);
    faces.push([n + 1, n + 2 + j, n + 2 + i]);
    faces.push([1 + i, n + 2 + i, n + 2 + j, 1 + j]);
  }
  return makeMeshObj(name, verts, faces, mat, false);
}

function scaleOutline(outline, cx, cz, s) {
  const out = [];
  for (let i = 0; i < outline.length; i++) {
    out.push([cx + (outline[i][0] - cx) * s, cz + (outline[i][1] - cz) * s]);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Shared studio setup and camera (warm key / cool rim / warm fill, AgX, Cycles GPU)
// ---------------------------------------------------------------------------

function addArea(name, loc, target, energy, color, size) {
  const ld = D.lights.new(name, 'AREA');
  ld.energy = energy;
  ld.color = color;
  ld.shape = 'DISK';
  ld.size = size;
  const ob = D.objects.new(name, ld);
  C.scene.collection.objects.link(ob);
  ob.location = loc;
  ob.rotation_euler = new Vector(target).sub(new Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
  return ob;
}

function setupStudio() {
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.samples = 48;
  scene.cycles.use_denoising = true;
  scene.cycles.device = 'GPU';
  scene.cycles.max_bounces = 6;
  scene.cycles.transmission_bounces = 4;
  scene.cycles.glossy_bounces = 4;
  scene.cycles.transparent_max_bounces = 8;
  scene.render.resolution_x = 256;
  scene.render.resolution_y = 256;
  scene.render.resolution_percentage = 100;
  scene.render.film_transparent = true;
  scene.render.image_settings.file_format = 'PNG';
  scene.render.image_settings.color_mode = 'RGBA';
  scene.render.image_settings.color_depth = '8';
  scene.render.image_settings.compression = 15;

  try {
    scene.view_settings.view_transform = 'AgX';
    scene.view_settings.look = 'AgX - Medium High Contrast';
  } catch (e) {
    try { scene.view_settings.look = 'Medium High Contrast'; } catch (e2) {}
  }

  const world = D.worlds.new('IconWorld');
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  if (bg) {
    bg.inputs[0].default_value = [0.16, 0.18, 0.24, 1];
    bg.inputs[1].default_value = 0.80;
  }
  scene.world = world;

  const camData = D.cameras.new('IconCam');
  camData.lens = 65;
  camData.clip_start = 0.05;
  camData.clip_end = 100;
  const cam = D.objects.new('IconCam', camData);
  scene.collection.objects.link(cam);
  scene.camera = cam;
  cam.location = [3.2, -5.6, 2.4];
  cam.rotation_euler = new Vector([0, 0, 0]).sub(new Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler();

  addArea('Key_Warm', [-1.6, -4.6, 4.4], [0, 0, 0.2], 780, [1.0, 0.82, 0.62], 3.2);
  addArea('Rim_Cool', [-3.4, 4.4, 2.6], [0, 0, 0.2], 1250, [0.42, 0.72, 1.0], 2.4);
  addArea('Fill_Warm', [4.5, -2.6, -0.4], [0, 0, 0], 240, [1.0, 0.78, 0.58], 4.2);
  return cam;
}

function rotateItems(items, degY, degX) {
  C.view_layer.update();
  let R = Matrix.Rotation((degY * Math.PI) / 180, 4, 'Y');
  if (degX) R = Matrix.Rotation((degX * Math.PI) / 180, 4, 'X').matmul(R);
  for (let i = 0; i < items.length; i++) {
    items[i].matrix_world = R.matmul(items[i].matrix_world);
  }
  C.view_layer.update();
}

// ---------------------------------------------------------------------------
// 1. Guardian Lance - broad blue/gold shield-guard lance
// ---------------------------------------------------------------------------

function buildGuardianLance() {
  const steelBlue = makeMat('GuardSteelBlue', { color: [0.16, 0.25, 0.40], metallic: 0.88, roughness: 0.32 });
  const steelBright = makeMat('GuardSilver', { color: [0.74, 0.80, 0.87], metallic: 1.0, roughness: 0.19 });
  const steelDark = makeMat('GuardSilverShade', { color: [0.40, 0.47, 0.57], metallic: 1.0, roughness: 0.28 });
  const royalBlue = makeMat('GuardRoyalBlue', { color: [0.035, 0.15, 0.58], roughness: 0.20, coat: 0.55 });
  const gold = makeMat('GuardGold', { color: [0.98, 0.72, 0.23], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('GuardGoldBright', { color: [1.0, 0.84, 0.42], metallic: 1.0, roughness: 0.16 });
  const navyLeather = makeMat('GuardNavyLeather', { color: [0.055, 0.075, 0.14], roughness: 0.72 });
  const cyanGem = makeMat('GuardCyanGem', { color: [0.10, 0.55, 0.95], roughness: 0.10, coat: 0.6, emission: [0.08, 0.50, 1.0], emission_strength: 0.9 });
  const wingSilver = makeMat('GuardWingSilver', { color: [0.82, 0.87, 0.93], metallic: 0.55, roughness: 0.30 });

  const items = [];
  // heavy steel-blue shaft
  items.push(addCyl('GuardianShaft', 0.09, 2.46, [0, 0, -0.52], steelBlue, { verts: 10 }));
  // butt cap + ring
  items.push(addCone('GuardianButt', 0.032, 0.118, 0.26, [0, 0, -1.87], gold, { verts: 10 }));
  items.push(addTorus('GuardianButtRing', 0.105, 0.030, [0, 0, -1.72], goldBright, { majorSeg: 20, minorSeg: 8 }));
  // navy leather grip with gold wraps
  items.push(addCyl('GuardianGrip', 0.108, 0.58, [0, 0, -0.80], navyLeather, { verts: 12 }));
  items.push(addTorus('GuardianGripWrap1', 0.108, 0.024, [0, 0, -1.02], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GuardianGripWrap2', 0.108, 0.024, [0, 0, -0.80], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GuardianGripWrap3', 0.108, 0.024, [0, 0, -0.58], gold, { majorSeg: 20, minorSeg: 8 }));
  // shaft rings
  items.push(addTorus('GuardianShaftBand1', 0.103, 0.028, [0, 0, -0.34], gold, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('GuardianShaftBand2', 0.103, 0.028, [0, 0, 0.12], gold, { majorSeg: 22, minorSeg: 8 }));

  // large heater-shield guard
  const shieldOutline = [
    [-0.60, 1.48], [0.60, 1.48], [0.68, 1.16], [0.50, 0.68],
    [0.0, 0.28], [-0.50, 0.68], [-0.68, 1.16]
  ];
  items.push(makePlate('GuardianShieldRim', shieldOutline, 0.15, 0.0, gold, true));
  items.push(makePlate('GuardianShieldField', scaleOutline(shieldOutline, 0, 0.98, 0.80), 0.08, -0.08, royalBlue, true));
  // heraldic silver wings on the blue field
  items.push(makeLeaf('GuardianWingR1', [0.08, 1.04], [0.46, 1.36], 0.175, 0.052, -0.040, wingSilver, { seg: 12, yOffset: -0.12 }));
  items.push(makeLeaf('GuardianWingL1', [-0.08, 1.04], [-0.46, 1.36], 0.175, 0.052, 0.040, wingSilver, { seg: 12, yOffset: -0.12 }));
  items.push(makeLeaf('GuardianWingR2', [0.08, 0.98], [0.52, 1.14], 0.145, 0.048, -0.032, wingSilver, { seg: 12, yOffset: -0.12 }));
  items.push(makeLeaf('GuardianWingL2', [-0.08, 0.98], [-0.52, 1.14], 0.145, 0.048, 0.032, wingSilver, { seg: 12, yOffset: -0.12 }));
  // central gold diamond boss + cyan gem
  items.push(makeBladeAt('GuardianShieldBoss', [
    { x: 0.0, z: 0.62, hw: 0.014, t: 0.022 },
    { x: 0.0, z: 0.88, hw: 0.215, t: 0.115 },
    { x: 0.0, z: 1.00, hw: 0.190, t: 0.105 },
    { x: 0.0, z: 1.34, hw: 0.010, t: 0.018 }
  ], gold, -0.11));
  items.push(makeBladeAt('GuardianBossRidge', [
    { x: 0.0, z: 0.72, hw: 0.008, t: 0.016 },
    { x: 0.0, z: 0.90, hw: 0.075, t: 0.075 },
    { x: 0.0, z: 1.00, hw: 0.065, t: 0.068 },
    { x: 0.0, z: 1.24, hw: 0.006, t: 0.014 }
  ], goldBright, -0.145));
  items.push(addSphere('GuardianShieldGem', 0.072, [0, -0.225, 0.96], cyanGem, { seg: 20, rings: 10, scale: [1.0, 0.62, 1.22] }));
  // shield corner studs
  items.push(addSphere('GuardianStudL', 0.050, [-0.52, -0.085, 1.38], goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('GuardianStudR', 0.050, [0.52, -0.085, 1.38], goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('GuardianStudBot', 0.046, [0.0, -0.085, 0.38], goldBright, { seg: 16, rings: 8 }));
  // blue pennant tails hanging from lower-left of shield
  items.push(makeLeaf('GuardianPennantA', [-0.26, 0.54], [-0.56, -0.10], 0.24, 0.048, 0.08, royalBlue, { seg: 12 }));
  items.push(makeLeaf('GuardianPennantB', [-0.14, 0.52], [-0.34, -0.04], 0.16, 0.042, 0.05, royalBlue, { seg: 10 }));

  // gold socket + broad silver spearhead rising from the shield crown
  items.push(makeLathe('GuardianSocket', [[1.38, 0.085], [1.46, 0.185], [1.60, 0.165], [1.68, 0.085]], 8, gold, false));
  items.push(addTorus('GuardianSocketRing', 0.175, 0.032, [0, 0, 1.47], goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(makeBlade('GuardianSpearhead', [
    { x: 0.0, z: 1.62, hw: 0.085, t: 0.032 },
    { x: 0.0, z: 1.80, hw: 0.295, t: 0.062 },
    { x: 0.0, z: 2.00, hw: 0.255, t: 0.055 },
    { x: 0.0, z: 2.22, hw: 0.140, t: 0.036 },
    { x: 0.0, z: 2.44, hw: 0.004, t: 0.008 }
  ], steelBright));
  items.push(makeBlade('GuardianSpearRidge', [
    { x: 0.0, z: 1.69, hw: 0.024, t: 0.064 },
    { x: 0.0, z: 1.92, hw: 0.028, t: 0.070 },
    { x: 0.0, z: 2.20, hw: 0.018, t: 0.045 },
    { x: 0.0, z: 2.34, hw: 0.003, t: 0.012 }
  ], steelDark));
  return items;
}

// ---------------------------------------------------------------------------
// 2. Halberd Lance - axe-bladed cavalry polearm
// ---------------------------------------------------------------------------

function buildHalberdLance() {
  const wood = makeMat('HalberdWood', { color: [0.27, 0.145, 0.065], roughness: 0.62 });
  const leather = makeMat('HalberdLeather', { color: [0.30, 0.07, 0.04], roughness: 0.74 });
  const brass = makeMat('HalberdBrass', { color: [0.88, 0.62, 0.21], metallic: 1.0, roughness: 0.24 });
  const brassBright = makeMat('HalberdBrassBright', { color: [1.0, 0.80, 0.36], metallic: 1.0, roughness: 0.18 });
  const steel = makeMat('HalberdSteel', { color: [0.73, 0.79, 0.85], metallic: 1.0, roughness: 0.21 });
  const steelDark = makeMat('HalberdSteelShade', { color: [0.36, 0.41, 0.49], metallic: 1.0, roughness: 0.29 });

  const items = [];
  // tall wooden haft
  items.push(addCyl('HalberdHaft', 0.080, 2.88, [0, 0, -0.36], wood, { verts: 10 }));
  // iron butt spike + brass collar
  items.push(addCone('HalberdButtSpike', 0.028, 0.105, 0.26, [0, 0, -1.92], steelDark, { verts: 10 }));
  items.push(addTorus('HalberdButtRing', 0.102, 0.028, [0, 0, -1.77], brass, { majorSeg: 20, minorSeg: 8 }));
  // leather grip + brass wraps
  items.push(addCyl('HalberdGrip', 0.100, 0.58, [0, 0, -0.78], leather, { verts: 12 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('HalberdGripWrap' + i, 0.101, 0.022, [0, 0, -0.98 + i * 0.135], brass, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('HalberdHaftBand1', 0.098, 0.026, [0, 0, -0.18], brass, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('HalberdHaftBand2', 0.098, 0.026, [0, 0, 0.28], brass, { majorSeg: 20, minorSeg: 8 }));

  // steel head socket with brass rings
  items.push(makeLathe('HalberdSocket', [[0.78, 0.088], [0.86, 0.175], [1.02, 0.165], [1.12, 0.088]], 8, steelDark, false));
  items.push(addTorus('HalberdSocketRing1', 0.172, 0.034, [0, 0, 0.88], brass, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('HalberdSocketRing2', 0.160, 0.028, [0, 0, 1.04], brassBright, { majorSeg: 24, minorSeg: 8 }));

  // large bearded axe blade (+X)
  items.push(addCube('HalberdAxeMount', [0.48, 0.13, 0.22], [0.24, 0, 1.54], steelDark));
  items.push(makeCrescent('HalberdAxeBlade', 0.02, 1.54, 0.62, 0.42, -62, 62, 0.085, steel, { seg: 26 }));
  items.push(makeCrescent('HalberdAxeInset', 0.02, 1.54, 0.55, 0.26, -48, 48, 0.105, steelDark, { seg: 22 }));
  items.push(addSphere('HalberdAxeRivet', 0.058, [0.30, -0.088, 1.54], brassBright, { seg: 18, rings: 9 }));
  // back fluke hook (-X)
  items.push(addCube('HalberdFlukeMount', [0.40, 0.11, 0.17], [-0.20, 0, 1.56], steelDark));
  items.push(makeCrescent('HalberdFluke', 0.02, 1.56, 0.46, 0.32, 122, 224, 0.075, steel, { seg: 22 }));
  items.push(addSphere('HalberdFlukeRivet', 0.048, [-0.22, -0.072, 1.56], brass, { seg: 18, rings: 9 }));

  // long central spike
  items.push(makeBlade('HalberdSpike', [
    { x: 0.0, z: 1.06, hw: 0.085, t: 0.034 },
    { x: 0.0, z: 1.28, hw: 0.175, t: 0.056 },
    { x: 0.0, z: 1.60, hw: 0.155, t: 0.050 },
    { x: 0.0, z: 1.94, hw: 0.085, t: 0.032 },
    { x: 0.0, z: 2.28, hw: 0.004, t: 0.008 }
  ], steel));
  items.push(makeBlade('HalberdSpikeRidge', [
    { x: 0.0, z: 1.12, hw: 0.022, t: 0.060 },
    { x: 0.0, z: 1.38, hw: 0.026, t: 0.064 },
    { x: 0.0, z: 1.72, hw: 0.018, t: 0.045 },
    { x: 0.0, z: 2.08, hw: 0.004, t: 0.012 }
  ], steelDark));
  return items;
}

// ---------------------------------------------------------------------------
// 3. Iron Lance - classic simple spearhead on wooden shaft
// ---------------------------------------------------------------------------

function buildIronLance() {
  const oak = makeMat('IronLanceOak', { color: [0.43, 0.25, 0.105], roughness: 0.58 });
  const oakDark = makeMat('IronLanceOakDark', { color: [0.23, 0.125, 0.055], roughness: 0.68 });
  const leather = makeMat('IronLanceLeather', { color: [0.14, 0.065, 0.032], roughness: 0.78 });
  const brass = makeMat('IronLanceBrass', { color: [0.93, 0.67, 0.22], metallic: 1.0, roughness: 0.22 });
  const brassBright = makeMat('IronLanceBrassBright', { color: [1.0, 0.82, 0.38], metallic: 1.0, roughness: 0.17 });
  const steel = makeMat('IronLanceSteel', { color: [0.70, 0.76, 0.83], metallic: 1.0, roughness: 0.21 });
  const steelDark = makeMat('IronLanceSteelShade', { color: [0.37, 0.42, 0.50], metallic: 1.0, roughness: 0.28 });
  const blueCloth = makeMat('IronLanceBlueCloth', { color: [0.055, 0.22, 0.68], roughness: 0.55 });
  const blueLight = makeMat('IronLanceBlueLight', { color: [0.10, 0.35, 0.80], roughness: 0.50 });

  const items = [];
  // straight wooden shaft
  items.push(addCyl('IronShaft', 0.076, 2.98, [0, 0, -0.48], oak, { verts: 10 }));
  // subtle carved bands
  items.push(addCyl('IronCarve1', 0.090, 0.055, [0, 0, -1.50], oakDark, { verts: 10 }));
  items.push(addCyl('IronCarve2', 0.090, 0.055, [0, 0, 0.30], oakDark, { verts: 10 }));
  // leather grip + brass wraps
  items.push(addCyl('IronGrip', 0.094, 0.54, [0, 0, -0.80], leather, { verts: 12 }));
  items.push(addTorus('IronGripWrap1', 0.094, 0.021, [0, 0, -1.00], brass, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('IronGripWrap2', 0.094, 0.021, [0, 0, -0.80], brass, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('IronGripWrap3', 0.094, 0.021, [0, 0, -0.60], brass, { majorSeg: 20, minorSeg: 8 }));
  // iron butt cap
  items.push(addCone('IronButtCap', 0.030, 0.100, 0.22, [0, 0, -2.03], steelDark, { verts: 10 }));
  items.push(addTorus('IronButtRing', 0.095, 0.024, [0, 0, -1.91], brass, { majorSeg: 20, minorSeg: 8 }));

  // gilded socket collar
  items.push(makeLathe('IronSocket', [[0.84, 0.078], [0.92, 0.158], [1.03, 0.140], [1.10, 0.072]], 8, brass, false));
  items.push(addTorus('IronSocketRingTop', 0.150, 0.030, [0, 0, 0.93], brassBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('IronSocketRingBot', 0.112, 0.024, [0, 0, 0.86], brass, { majorSeg: 22, minorSeg: 8 }));

  // classic broad leaf spearhead
  items.push(makeBlade('IronSpearhead', [
    { x: 0.0, z: 1.06, hw: 0.080, t: 0.030 },
    { x: 0.0, z: 1.24, hw: 0.255, t: 0.058 },
    { x: 0.0, z: 1.46, hw: 0.300, t: 0.062 },
    { x: 0.0, z: 1.68, hw: 0.205, t: 0.046 },
    { x: 0.0, z: 1.88, hw: 0.105, t: 0.030 },
    { x: 0.0, z: 2.08, hw: 0.004, t: 0.008 }
  ], steel));
  items.push(makeBlade('IronSpearRidge', [
    { x: 0.0, z: 1.12, hw: 0.022, t: 0.062 },
    { x: 0.0, z: 1.40, hw: 0.026, t: 0.068 },
    { x: 0.0, z: 1.74, hw: 0.017, t: 0.046 },
    { x: 0.0, z: 1.98, hw: 0.003, t: 0.012 }
  ], steelDark));

  // blue tassel pennant tied under the collar (+X side)
  items.push(addSphere('IronTasselKnot', 0.072, [0.135, -0.01, 0.885], brassBright, { seg: 18, rings: 9 }));
  items.push(makeLeaf('IronBlueTasselA', [0.15, 0.88], [0.72, 0.58], 0.27, 0.055, -0.08, blueCloth, { seg: 12 }));
  items.push(makeLeaf('IronBlueTasselB', [0.15, 0.84], [0.56, 0.38], 0.19, 0.048, 0.06, blueCloth, { seg: 12 }));
  items.push(makeLeaf('IronBlueTasselC', [0.13, 0.90], [0.44, 0.80], 0.15, 0.045, -0.04, blueLight, { seg: 10 }));
  return items;
}

// ---------------------------------------------------------------------------
// 4. Javelin - light short throwing spear with fletching
// ---------------------------------------------------------------------------

function buildJavelin() {
  const lightWood = makeMat('JavelinAsh', { color: [0.56, 0.37, 0.17], roughness: 0.54 });
  const redWrap = makeMat('JavelinRedWrap', { color: [0.50, 0.045, 0.03], roughness: 0.62 });
  const redBright = makeMat('JavelinRedVane', { color: [0.68, 0.07, 0.04], roughness: 0.56 });
  const cream = makeMat('JavelinCream', { color: [0.86, 0.79, 0.60], roughness: 0.60 });
  const brass = makeMat('JavelinBrass', { color: [0.92, 0.67, 0.24], metallic: 1.0, roughness: 0.22 });
  const steel = makeMat('JavelinSteel', { color: [0.79, 0.85, 0.91], metallic: 1.0, roughness: 0.18 });
  const steelDark = makeMat('JavelinSteelShade', { color: [0.43, 0.49, 0.57], metallic: 1.0, roughness: 0.27 });

  const items = [];
  // slender ash shaft
  items.push(addCyl('JavelinShaft', 0.056, 2.56, [0, 0, -0.34], lightWood, { verts: 10 }));
  // red spiral wraps along shaft
  for (let i = 0; i < 9; i++) {
    const z = -1.24 + i * 0.215;
    items.push(addTorus('JavelinWrap' + i, 0.058, 0.022, [0, 0, z], redWrap, {
      rot: [i % 2 === 0 ? 0.30 : -0.30, 0, 0], majorSeg: 18, minorSeg: 7
    }));
  }
  // red cord grip
  items.push(addCyl('JavelinGrip', 0.070, 0.34, [0, 0, -0.28], redWrap, { verts: 10 }));
  // brass butt cap
  items.push(addCone('JavelinButt', 0.024, 0.056, 0.12, [0, 0, -1.67], brass, { verts: 10 }));
  items.push(addTorus('JavelinButtRing', 0.058, 0.020, [0, 0, -1.58], brass, { majorSeg: 18, minorSeg: 7 }));

  // four fletching vanes (side fins read clearly in the 3/4 view) with cream inner stripes
  for (let i = 0; i < 4; i++) {
    const ang = (i * Math.PI) / 2;
    const vane = makeLeaf('JavelinVane' + i, [0.03, -0.74], [0.03, -1.54], 0.29, 0.038, 0.130, redBright, { seg: 12 });
    vane.rotation_euler = [0, 0, ang];
    items.push(vane);
    const stripe = makeLeaf('JavelinVaneStripe' + i, [0.03, -0.90], [0.03, -1.38], 0.080, 0.052, 0.128, cream, { seg: 10 });
    stripe.rotation_euler = [0, 0, ang];
    items.push(stripe);
  }

  // brass socket + slim steel head
  items.push(addTorus('JavelinCollar', 0.068, 0.026, [0, 0, 0.86], brass, { majorSeg: 20, minorSeg: 8 }));
  items.push(makeLathe('JavelinSocket', [[0.86, 0.060], [0.92, 0.125], [1.01, 0.105], [1.06, 0.055]], 8, brass, false));
  items.push(makeBlade('JavelinHead', [
    { x: 0.0, z: 1.02, hw: 0.055, t: 0.026 },
    { x: 0.0, z: 1.20, hw: 0.155, t: 0.046 },
    { x: 0.0, z: 1.42, hw: 0.135, t: 0.040 },
    { x: 0.0, z: 1.66, hw: 0.068, t: 0.025 },
    { x: 0.0, z: 1.86, hw: 0.003, t: 0.006 }
  ], steel));
  items.push(makeBlade('JavelinHeadRidge', [
    { x: 0.0, z: 1.08, hw: 0.012, t: 0.046 },
    { x: 0.0, z: 1.26, hw: 0.015, t: 0.050 },
    { x: 0.0, z: 1.50, hw: 0.010, t: 0.036 },
    { x: 0.0, z: 1.72, hw: 0.003, t: 0.010 }
  ], steelDark));
  return items;
}

// ---------------------------------------------------------------------------
// 5. Lantern Spear - ornate spear with hanging glowing lantern
// ---------------------------------------------------------------------------

function buildLanternSpear() {
  const ebony = makeMat('LanternEbony', { color: [0.16, 0.105, 0.085], roughness: 0.52 });
  const leather = makeMat('LanternLeather', { color: [0.10, 0.055, 0.035], roughness: 0.76 });
  const gold = makeMat('LanternGold', { color: [0.96, 0.70, 0.24], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('LanternGoldBright', { color: [1.0, 0.85, 0.44], metallic: 1.0, roughness: 0.15 });
  const steelPale = makeMat('LanternPaleSteel', { color: [0.78, 0.84, 0.90], metallic: 1.0, roughness: 0.18 });
  const steelDark = makeMat('LanternSteelShade', { color: [0.42, 0.48, 0.57], metallic: 1.0, roughness: 0.27 });
  const teal = makeMat('LanternTealCloth', { color: [0.035, 0.46, 0.48], roughness: 0.36, coat: 0.35 });
  const tealGem = makeMat('LanternTealGem', { color: [0.06, 0.62, 0.62], roughness: 0.10, coat: 0.6, emission: [0.04, 0.55, 0.58], emission_strength: 0.7 });
  const lanternGlass = makeMat('LanternGlowGlass', { color: [0.86, 0.63, 0.10], roughness: 0.16, coat: 0.45, emission: [1.0, 0.78, 0.14], emission_strength: 0.90 });
  const lanternCore = makeMat('LanternCore', { color: [1.0, 0.82, 0.35], roughness: 0.20, emission: [1.0, 0.80, 0.28], emission_strength: 1.50 });

  const items = [];
  // dark ebony shaft
  items.push(addCyl('LanternShaft', 0.068, 2.52, [0, 0, -0.45], ebony, { verts: 10 }));
  // gold butt ferrule
  items.push(addCone('LanternButt', 0.026, 0.092, 0.24, [0, 0, -1.81], gold, { verts: 10 }));
  items.push(addTorus('LanternButtRing', 0.084, 0.025, [0, 0, -1.68], goldBright, { majorSeg: 20, minorSeg: 8 }));
  // leather grip + gold bands
  items.push(addCyl('LanternGrip', 0.086, 0.50, [0, 0, -0.86], leather, { verts: 12 }));
  items.push(addTorus('LanternGripBand1', 0.086, 0.022, [0, 0, -1.06], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('LanternGripBand2', 0.086, 0.022, [0, 0, -0.86], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('LanternGripBand3', 0.086, 0.022, [0, 0, -0.66], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('LanternHaftBand1', 0.080, 0.024, [0, 0, -0.26], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('LanternHaftBand2', 0.080, 0.024, [0, 0, 0.22], gold, { majorSeg: 20, minorSeg: 8 }));

  // ornate gold collar
  items.push(makeLathe('LanternCollar', [[0.66, 0.072], [0.74, 0.160], [0.88, 0.135], [0.95, 0.070]], 8, gold, false));
  items.push(addTorus('LanternCollarRing1', 0.160, 0.032, [0, 0, 0.75], goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('LanternCollarRing2', 0.138, 0.026, [0, 0, 0.88], gold, { majorSeg: 24, minorSeg: 8 }));
  items.push(addSphere('LanternCollarGem', 0.058, [0, -0.148, 0.81], tealGem, { seg: 18, rings: 9 }));

  // pale diamond spearhead
  items.push(makeBlade('LanternSpearhead', [
    { x: 0.0, z: 0.92, hw: 0.070, t: 0.028 },
    { x: 0.0, z: 1.10, hw: 0.205, t: 0.054 },
    { x: 0.0, z: 1.42, hw: 0.245, t: 0.052 },
    { x: 0.0, z: 1.68, hw: 0.125, t: 0.036 },
    { x: 0.0, z: 1.96, hw: 0.004, t: 0.008 }
  ], steelPale));
  items.push(makeBlade('LanternSpearRidge', [
    { x: 0.0, z: 0.98, hw: 0.020, t: 0.058 },
    { x: 0.0, z: 1.30, hw: 0.024, t: 0.064 },
    { x: 0.0, z: 1.62, hw: 0.015, t: 0.042 },
    { x: 0.0, z: 1.84, hw: 0.003, t: 0.012 }
  ], steelDark));
  // small gold decorative ring on the blade base
  items.push(addTorus('LanternBladeCollar', 0.095, 0.026, [0, 0, 1.01], goldBright, { majorSeg: 20, minorSeg: 8 }));

  // teal speed-feather accent near the collar pointing up-left
  items.push(makeLeaf('LanternTealLeafA', [-0.09, 0.82], [-0.62, 1.02], 0.180, 0.050, -0.05, teal, { seg: 12 }));
  items.push(makeLeaf('LanternTealLeafB', [-0.07, 0.78], [-0.40, 0.87], 0.120, 0.042, 0.04, teal, { seg: 10 }));

  // gold bracket arm extending left (-X) from shaft
  items.push(addSphere('LanternArmHub', 0.080, [0, 0, 0.54], gold, { seg: 18, rings: 9 }));
  items.push(addRod('LanternArmA', [-0.02, 0, 0.54], [-0.34, 0, 0.62], 0.044, gold, { verts: 8 }));
  items.push(addRod('LanternArmB', [-0.34, 0, 0.62], [-0.56, 0, 0.81], 0.040, gold, { verts: 8 }));
  items.push(addTorus('LanternArmCurl', 0.090, 0.030, [-0.34, 0, 0.51], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  items.push(addSphere('LanternArmTip', 0.052, [-0.56, 0, 0.82], goldBright, { seg: 16, rings: 8 }));

  // hanging chain links + larger lantern lowered beside the shaft
  const lx = -0.56;
  const lz = 0.27;
  items.push(addTorus('LanternChainLinkA', 0.046, 0.018, [lx, 0, 0.735], goldBright, { rot: [Math.PI / 2, 0, 0.5], majorSeg: 18, minorSeg: 7 }));
  items.push(addTorus('LanternChainLinkB', 0.036, 0.016, [lx, 0, 0.675], goldBright, { rot: [Math.PI / 2, 0, -0.4], majorSeg: 18, minorSeg: 7 }));
  // glass orb + hot core
  const glassR = 0.195;
  items.push(addSphere('LanternGlass', glassR, [lx, 0, lz], lanternGlass, { seg: 24, rings: 12, scale: [1.0, 1.0, 1.04] }));
  items.push(addSphere('LanternCore', 0.095, [lx, -0.015, lz], lanternCore, { seg: 18, rings: 9 }));
  // gold cage: two meridians + belt
  const cageR = glassR + 0.020;
  items.push(addTorus('LanternCageXZ', cageR, 0.021, [lx, 0, lz], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 26, minorSeg: 8 }));
  items.push(addTorus('LanternCageYZ', cageR, 0.021, [lx, 0, lz], gold, { rot: [Math.PI / 2, 0, Math.PI / 2], majorSeg: 26, minorSeg: 8 }));
  items.push(addTorus('LanternCageBelt', cageR + 0.004, 0.018, [lx, 0, lz], goldBright, { majorSeg: 26, minorSeg: 8 }));
  // lantern roof cap + bottom finial (lathes offset to lantern x)
  const roof = makeLathe('LanternRoof', [
    [lz + 0.185, 0.060], [lz + 0.235, 0.180], [lz + 0.300, 0.130], [lz + 0.355, 0.042]
  ], 8, gold, false);
  roof.location = [lx, 0, 0];
  items.push(roof);
  const base = makeLathe('LanternBase', [
    [lz - 0.345, 0.0], [lz - 0.270, 0.038], [lz - 0.205, 0.120], [lz - 0.145, 0.092]
  ], 8, gold, false);
  base.location = [lx, 0, 0];
  items.push(base);
  items.push(addTorus('LanternRoofRim', 0.176, 0.026, [lx, 0, lz + 0.235], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('LanternBaseRim', 0.122, 0.022, [lx, 0, lz - 0.205], goldBright, { majorSeg: 22, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 6. Short Spear - compact infantry spear with spd wing charm
// ---------------------------------------------------------------------------

function buildShortSpear() {
  const redWood = makeMat('ShortSpearRedWood', { color: [0.37, 0.165, 0.07], roughness: 0.56 });
  const redWoodDark = makeMat('ShortSpearRedWoodDark', { color: [0.21, 0.09, 0.04], roughness: 0.66 });
  const leather = makeMat('ShortSpearLeather', { color: [0.13, 0.06, 0.03], roughness: 0.78 });
  const gold = makeMat('ShortSpearGold', { color: [0.96, 0.70, 0.23], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('ShortSpearGoldBright', { color: [1.0, 0.85, 0.43], metallic: 1.0, roughness: 0.15 });
  const steel = makeMat('ShortSpearSteel', { color: [0.76, 0.82, 0.88], metallic: 1.0, roughness: 0.18 });
  const steelDark = makeMat('ShortSpearSteelShade', { color: [0.40, 0.46, 0.54], metallic: 1.0, roughness: 0.26 });
  const redCloth = makeMat('ShortSpearRedCloth', { color: [0.64, 0.07, 0.05], roughness: 0.55 });
  const redClothBright = makeMat('ShortSpearRedClothBright', { color: [0.86, 0.16, 0.08], roughness: 0.52 });
  const speedFeather = makeMat('ShortSpearSpeedFeather', { color: [0.48, 0.84, 0.96], roughness: 0.40 });
  const speedJade = makeMat('ShortSpearSpeedJade', { color: [0.07, 0.58, 0.60], roughness: 0.12, coat: 0.6, emission: [0.05, 0.50, 0.54], emission_strength: 0.75 });

  const items = [];
  // short, sturdy reddish wooden shaft
  items.push(addCyl('ShortShaft', 0.086, 2.22, [0, 0, -0.39], redWood, { verts: 10 }));
  items.push(addCyl('ShortCarve1', 0.100, 0.055, [0, 0, -1.18], redWoodDark, { verts: 10 }));
  items.push(addCyl('ShortCarve2', 0.100, 0.055, [0, 0, 0.26], redWoodDark, { verts: 10 }));
  // gold butt cap
  items.push(addCone('ShortButt', 0.030, 0.115, 0.22, [0, 0, -1.63], gold, { verts: 10 }));
  items.push(addTorus('ShortButtRing', 0.104, 0.028, [0, 0, -1.52], goldBright, { majorSeg: 20, minorSeg: 8 }));
  // leather grip + red wraps
  items.push(addCyl('ShortGrip', 0.105, 0.56, [0, 0, -0.66], leather, { verts: 12 }));
  items.push(addTorus('ShortGripWrap1', 0.105, 0.024, [0, 0, -0.90], redCloth, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('ShortGripWrap2', 0.105, 0.024, [0, 0, -0.72], redCloth, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('ShortGripWrap3', 0.105, 0.024, [0, 0, -0.54], redCloth, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('ShortGripBand1', 0.110, 0.028, [0, 0, -0.95], gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('ShortGripBand2', 0.110, 0.028, [0, 0, -0.37], gold, { majorSeg: 20, minorSeg: 8 }));

  // gold guard ring + socket under the head
  items.push(addTorus('ShortGuardRing', 0.215, 0.052, [0, 0, 0.74], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 30, minorSeg: 10 }));
  items.push(addTorus('ShortGuardRingInner', 0.105, 0.040, [0, 0, 0.74], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  items.push(makeLathe('ShortSocket', [[0.66, 0.090], [0.74, 0.175], [0.87, 0.150], [0.95, 0.080]], 8, gold, false));
  items.push(addTorus('ShortSocketRing', 0.158, 0.030, [0, 0, 0.86], goldBright, { majorSeg: 24, minorSeg: 8 }));

  // bold diamond/kite spearhead
  items.push(makeBlade('ShortSpearhead', [
    { x: 0.0, z: 0.91, hw: 0.085, t: 0.032 },
    { x: 0.0, z: 1.07, hw: 0.275, t: 0.066 },
    { x: 0.0, z: 1.25, hw: 0.315, t: 0.070 },
    { x: 0.0, z: 1.44, hw: 0.190, t: 0.046 },
    { x: 0.0, z: 1.64, hw: 0.004, t: 0.008 }
  ], steel));
  items.push(makeBlade('ShortSpearRidge', [
    { x: 0.0, z: 0.96, hw: 0.024, t: 0.070 },
    { x: 0.0, z: 1.14, hw: 0.028, t: 0.076 },
    { x: 0.0, z: 1.36, hw: 0.018, t: 0.050 },
    { x: 0.0, z: 1.54, hw: 0.003, t: 0.012 }
  ], steelDark));

  // crimson tassel hanging from the collar (+X side)
  items.push(addSphere('ShortTasselKnot', 0.066, [0.105, -0.02, 0.655], goldBright, { seg: 18, rings: 9 }));
  items.push(makeLeaf('ShortTasselA', [0.12, 0.64], [0.44, 0.04], 0.25, 0.052, -0.07, redCloth, { seg: 12 }));
  items.push(makeLeaf('ShortTasselB', [0.10, 0.61], [0.30, 0.10], 0.18, 0.048, 0.05, redClothBright, { seg: 12 }));
  items.push(makeLeaf('ShortTasselC', [0.13, 0.63], [0.54, 0.30], 0.15, 0.044, -0.05, redClothBright, { seg: 10 }));

  // spd motif: sky-jade wing charm on the opposite (-X) side
  items.push(addSphere('ShortSpeedGem', 0.068, [-0.11, -0.03, 0.635], speedJade, { seg: 20, rings: 10 }));
  items.push(addTorus('ShortSpeedGemBezel', 0.072, 0.022, [-0.11, -0.03, 0.635], goldBright, { rot: [0, Math.PI / 2, 0], majorSeg: 20, minorSeg: 8 }));
  items.push(makeLeaf('ShortSpeedWingA', [-0.12, 0.64], [-0.60, 0.92], 0.155, 0.048, 0.055, speedFeather, { seg: 12 }));
  items.push(makeLeaf('ShortSpeedWingB', [-0.12, 0.59], [-0.52, 0.66], 0.125, 0.044, 0.045, speedFeather, { seg: 12 }));
  items.push(makeLeaf('ShortSpeedWingC', [-0.12, 0.70], [-0.44, 1.04], 0.105, 0.040, 0.035, speedFeather, { seg: 10 }));
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'guardian_lance', build: buildGuardianLance, out: 'icon_guardian_lance.png' },
  { id: 'halberd_lance', build: buildHalberdLance, out: 'icon_halberd_lance.png' },
  { id: 'iron_lance', build: buildIronLance, out: 'icon_iron_lance.png' },
  { id: 'javelin', build: buildJavelin, out: 'icon_javelin.png' },
  { id: 'lantern_spear', build: buildLanternSpear, out: 'icon_lantern_spear.png' },
  { id: 'short_spear', build: buildShortSpear, out: 'icon_short_spear.png' }
];

const rendered = [];
for (let i = 0; i < jobs.length; i++) {
  const job = jobs[i];
  clearAll();
  setupStudio();
  const items = job.build();
  rotateItems(items, 44, 0);
  const names = items.map(function (ob) { return ob.name; });
  await ba.camera.fit({ objects: names, fill: 0.78, apply: true });
  const outPath = ICON_DIR + '/' + job.out;
  await ba.render.frame({ path: outPath });
  rendered.push(outPath);
}

const sheet = await ba.render.contact_sheet({
  path: '/tmp/baku_qa/sheet_icons_polearms.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_polearms.png', count: rendered.length };
