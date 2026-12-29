// Baku item icon generator: sword / blade group (6 icons).
// Reproducible via:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-blades script --timeout_ms 600000 \
//     --root <repo> tools/baku/render_icons_blades.js
// Outputs 256x256 RGBA transparent PNGs into assets/icons/ and a QA sheet at
// /tmp/baku_qa/sheet_icons_blades.png.
import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared contract with render_item_icons.js)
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
  if (o.scale) ob.scale = o.scale;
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

// Curved blade with diamond cross-section. stations: [{x, z, hw, t}, ...]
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

// Triangular saw-tooth prism in XZ plane (thickness along Y), base at x=baseX,
// barb pointing toward peakX.
function makeTooth(name, baseX, z0, z1, peakX, peakZ, thick, mat) {
  const h = thick * 0.5;
  const verts = [
    [baseX, -h, z0], [peakX, -h, peakZ], [baseX, -h, z1],
    [baseX, h, z0], [peakX, h, peakZ], [baseX, h, z1]
  ];
  const faces = [
    [0, 2, 1], [3, 4, 5],
    [0, 1, 4, 3], [1, 2, 5, 4], [2, 0, 3, 5]
  ];
  return makeMeshObj(name, verts, faces, mat, false);
}

// Interpolate a blade station at given z.
function interpStations(stations, z) {
  if (z <= stations[0].z) return stations[0];
  for (let i = 0; i < stations.length - 1; i++) {
    const a = stations[i];
    const b = stations[i + 1];
    if (z <= b.z) {
      const t = (z - a.z) / (b.z - a.z);
      return { x: a.x + (b.x - a.x) * t, z: z, hw: a.hw + (b.hw - a.hw) * t, t: a.t + (b.t - a.t) * t };
    }
  }
  return stations[stations.length - 1];
}

// Create a thin raised bevel strip running along one side of a blade.
// side: +1 cutting edge, -1 spine. offsetFrac/widthFrac relative to hw.
function bladeStrip(stations, side, offsetFrac, widthFrac, thickAdd, minHw) {
  const out = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    out.push({
      x: s.x + side * s.hw * offsetFrac,
      z: s.z,
      hw: Math.max(minHw || 0.007, s.hw * widthFrac),
      t: s.t + thickAdd
    });
  }
  return out;
}

// ---------------------------------------------------------------------------
// Shared studio setup and camera
// ---------------------------------------------------------------------------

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
// 1. Armorslayer — heavy crimson armor-cracking blade with golden saw teeth
// ---------------------------------------------------------------------------

function buildArmorslayer() {
  const crimson = makeMat('ArmorCrimson', { color: [0.52, 0.05, 0.035], metallic: 0.78, roughness: 0.30 });
  const crimsonBright = makeMat('ArmorCrimsonBright', { color: [0.82, 0.15, 0.07], metallic: 0.72, roughness: 0.24 });
  const crimsonDeep = makeMat('ArmorCrimsonDeep', { color: [0.28, 0.024, 0.02], metallic: 0.68, roughness: 0.40 });
  const emberEdge = makeMat('EmberEdge', { color: [0.97, 0.46, 0.12], metallic: 0.74, roughness: 0.20 });
  const gold = makeMat('ArmorGold', { color: [1.0, 0.74, 0.26], metallic: 0.95, roughness: 0.22 });
  const goldBright = makeMat('ArmorGoldBright', { color: [1.0, 0.87, 0.46], metallic: 0.95, roughness: 0.15 });
  const goldDark = makeMat('ArmorGoldDark', { color: [0.58, 0.36, 0.10], metallic: 0.95, roughness: 0.34 });
  const leather = makeMat('GripLeather', { color: [0.12, 0.05, 0.028], roughness: 0.78 });
  const wrapRed = makeMat('WrapCrimson', { color: [0.50, 0.045, 0.035], roughness: 0.58 });
  const gem = makeMat('GuardGarnet', { color: [0.62, 0.02, 0.018], roughness: 0.08, coat: 0.98, emission: [0.85, 0.03, 0.015], emission_strength: 0.8 });

  const items = [];
  const st = [
    { x: 0.00, z: 0.02, hw: 0.135, t: 0.058 },
    { x: 0.02, z: 0.32, hw: 0.205, t: 0.078 },
    { x: 0.05, z: 0.72, hw: 0.250, t: 0.088 },
    { x: 0.09, z: 1.12, hw: 0.278, t: 0.080 },
    { x: 0.14, z: 1.48, hw: 0.262, t: 0.066 },
    { x: 0.19, z: 1.74, hw: 0.180, t: 0.046 },
    { x: 0.22, z: 1.92, hw: 0.004, t: 0.008 }
  ];
  items.push(makeBlade('ArmorBlade', st, crimson));
  // wide bright bevel band on the cutting side, then hot ember edge
  items.push(makeBlade('ArmorBevel', bladeStrip(st, 1, 0.56, 0.50, 0.011, 0.006), crimsonBright));
  items.push(makeBlade('ArmorEdge', bladeStrip(st, 1, 0.90, 0.15, 0.017, 0.005), emberEdge));
  items.push(makeBlade('ArmorSpine', bladeStrip(st, -1, 0.80, 0.20, 0.012, 0.006), crimsonDeep));
  // central fuller ridge in deep crimson
  const ridge = st.map(function (s) { return { x: s.x - 0.01, z: s.z, hw: Math.max(0.010, s.hw * 0.13), t: s.t + 0.015 }; });
  items.push(makeBlade('ArmorRidge', ridge, crimsonDeep));

  // golden saw teeth bolted along the spine (armor-cracking hook silhouette)
  const toothZ = [0.40, 0.65, 0.90, 1.15, 1.39];
  for (let i = 0; i < toothZ.length; i++) {
    const zc = toothZ[i];
    const s = interpStations(st, zc);
    const baseX = s.x - s.hw + 0.075;
    const peakX = s.x - s.hw - 0.150;
    const fade = 1 - i * 0.085;
    items.push(makeTooth('ArmorTooth' + i, baseX, zc - 0.105 * fade, zc + 0.105 * fade, peakX, zc + 0.050, 0.118, i % 2 === 0 ? gold : goldBright));
    items.push(addSphere('ToothRivet' + i, 0.032, [s.x - s.hw + 0.07, -0.068, zc], goldBright, { seg: 12, rings: 6 }));
  }

  // chunky armored crossguard
  items.push(addCube('GuardCore', [0.34, 0.21, 0.24], [0, 0, -0.09], goldDark));
  items.push(addRod('GuardBar', [-0.48, 0, -0.09], [0.48, 0, -0.09], 0.082, gold, { verts: 10 }));
  items.push(addCube('GuardBlockL', [0.18, 0.21, 0.25], [-0.42, 0, -0.055], gold));
  items.push(addCube('GuardBlockR', [0.18, 0.21, 0.25], [0.42, 0, -0.055], gold));
  items.push(addConeBetween('GuardFangL', [-0.46, 0, 0.03], [-0.66, 0, 0.32], 0.090, 0.012, goldBright, { verts: 8 }));
  items.push(addConeBetween('GuardFangR', [0.46, 0, 0.03], [0.66, 0, 0.32], 0.090, 0.012, goldBright, { verts: 8 }));
  items.push(addSphere('GuardBossL', 0.078, [-0.42, -0.115, -0.055], goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('GuardBossR', 0.078, [0.42, -0.115, -0.055], goldBright, { seg: 16, rings: 8 }));
  // blade collar
  items.push(addCyl('BladeCollar', 0.158, 0.10, [0, 0, 0.045], gold, { verts: 8 }));
  items.push(addTorus('CollarRing', 0.170, 0.036, [0, 0, 0.09], goldBright, { majorSeg: 22, minorSeg: 8 }));
  // garnet set in guard front
  items.push(addSphere('GuardGem', 0.085, [0, -0.195, -0.10], gem, { seg: 18, rings: 10 }));
  items.push(addTorus('GuardGemRing', 0.104, 0.028, [0, -0.185, -0.10], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  // leather grip with crimson wraps
  items.push(addCyl('Grip', 0.102, 0.62, [0, 0, -0.68], leather, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.108, 0.030, [0, 0, -0.87 + i * 0.115], wrapRed, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('GripCollarTop', 0.125, 0.038, [0, 0, -0.225], gold, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('GripCollarBot', 0.125, 0.038, [0, 0, -0.985], gold, { majorSeg: 22, minorSeg: 8 }));

  // heavy faceted gold pommel
  items.push(addIco('Pommel', 0.175, [0, 0, -1.14], gold, { sub: 1, scale: [1.0, 1.0, 1.15] }));
  items.push(addCone('PommelSpike', 0.085, 0.02, 0.16, [0, 0, -1.34], goldBright, { verts: 8, rot: [Math.PI, 0, 0] }));
  return items;
}

// ---------------------------------------------------------------------------
// 2. Fencing Sword — slim elegant swept/knuckle-bow hilt, royal blue grip, gold speed-wing
// ---------------------------------------------------------------------------

function buildFencingSword() {
  const silver = makeMat('FencingSilver', { color: [0.78, 0.83, 0.89], metallic: 0.88, roughness: 0.17 });
  const silverBright = makeMat('FencingSilverBright', { color: [0.89, 0.92, 0.95], metallic: 0.90, roughness: 0.11 });
  const silverShade = makeMat('FencingSilverShade', { color: [0.42, 0.48, 0.58], metallic: 0.95, roughness: 0.26 });
  const gold = makeMat('FencingGold', { color: [1.0, 0.76, 0.27], metallic: 0.95, roughness: 0.21 });
  const goldBright = makeMat('FencingGoldBright', { color: [1.0, 0.86, 0.46], metallic: 0.95, roughness: 0.15 });
  const blue = makeMat('FencingBlue', { color: [0.05, 0.16, 0.62], roughness: 0.42, coat: 0.35 });
  const blueLight = makeMat('FencingBlueBright', { color: [0.14, 0.36, 0.92], roughness: 0.30, coat: 0.4 });
  const gem = makeMat('FencingSapphire', { color: [0.07, 0.32, 0.90], roughness: 0.08, coat: 0.95, emission: [0.06, 0.28, 0.88], emission_strength: 0.55 });

  const items = [];
  const st = [
    { x: 0, z: 0.06, hw: 0.072, t: 0.040 },
    { x: 0, z: 0.32, hw: 0.090, t: 0.046 },
    { x: 0, z: 0.95, hw: 0.076, t: 0.038 },
    { x: 0, z: 1.46, hw: 0.058, t: 0.030 },
    { x: 0, z: 1.70, hw: 0.038, t: 0.022 },
    { x: 0, z: 1.85, hw: 0.003, t: 0.006 }
  ];
  items.push(makeBlade('FencingBlade', st, silver));
  items.push(makeBlade('FencingBevel', bladeStrip(st, 1, 0.53, 0.50, 0.009, 0.005), silverBright));
  items.push(makeBlade('FencingSpine', bladeStrip(st, -1, 0.80, 0.20, 0.009, 0.005), silverShade));
  // gilded ricasso collar blending into the guard
  items.push(makeBlade('FencingRicasso', [
    { x: 0, z: 0.04, hw: 0.108, t: 0.054 },
    { x: 0, z: 0.17, hw: 0.112, t: 0.052 },
    { x: 0, z: 0.28, hw: 0.072, t: 0.046 }
  ], gold));

  // clean gold swept guard: bar + bead tips + small upward curls
  items.push(addCube('GuardCore', [0.21, 0.15, 0.15], [0, 0, -0.085], gold));
  items.push(addRod('QuillonBar', [-0.33, 0, -0.10], [0.33, 0, -0.10], 0.050, gold, { verts: 10 }));
  items.push(addSphere('QuillonTipL', 0.070, [-0.37, 0, -0.10], goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('QuillonTipR', 0.070, [0.37, 0, -0.10], goldBright, { seg: 16, rings: 8 }));
  items.push(addConeBetween('QuillonCurlL', [-0.38, 0, -0.08], [-0.47, 0, 0.13], 0.040, 0.010, goldBright, { verts: 8 }));
  items.push(addConeBetween('QuillonCurlR', [0.38, 0, -0.08], [0.47, 0, 0.13], 0.040, 0.010, goldBright, { verts: 8 }));

  // slim oval knuckle bow around the grip (swept hilt loop)
  items.push(addTorus('KnuckleBow', 0.345, 0.031, [0.065, 0, -0.455], gold, {
    rot: [Math.PI / 2, 0, 0], scale: [0.62, 1.0, 1.0], majorSeg: 36, minorSeg: 10
  }));
  items.push(addSphere('BowBead', 0.050, [0.275, 0, -0.46], goldBright, { seg: 14, rings: 8 }));

  // speed-wing feathers sweeping forward along the cutting edge (spd motif)
  items.push(makeLeaf('SpeedWingA', [0.115, 0.03], [0.68, 0.55], 0.130, 0.048, 0.07, goldBright, { seg: 12 }));
  items.push(makeLeaf('SpeedWingB', [0.115, -0.03], [0.63, 0.25], 0.110, 0.044, 0.055, gold, { seg: 12 }));

  // royal blue grip with bright blue wraps and gold ferrules
  items.push(addCyl('Grip', 0.078, 0.74, [0, 0, -0.54], blue, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.082, 0.018, [0, 0, -0.83 + i * 0.135], blueLight, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addCyl('FerruleTop', 0.094, 0.10, [0, 0, -0.205], gold, { verts: 12 }));
  items.push(addCyl('FerruleBot', 0.094, 0.10, [0, 0, -0.885], gold, { verts: 12 }));
  items.push(addTorus('FerruleRing', 0.098, 0.024, [0, 0, -0.19], goldBright, { majorSeg: 20, minorSeg: 8 }));

  // gold pommel with sapphire cabochon
  items.push(addSphere('Pommel', 0.130, [0, 0, -1.02], gold, { seg: 22, rings: 12 }));
  items.push(addTorus('PommelBand', 0.108, 0.028, [0, 0, -0.935], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addSphere('PommelGem', 0.066, [0, -0.108, -1.05], gem, { seg: 18, rings: 10 }));
  items.push(addTorus('PommelGemRing', 0.078, 0.022, [0, -0.102, -1.05], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 3. Iron Sword — clean classic arming sword, bright steel, warm gold guard, brown grip
// ---------------------------------------------------------------------------

function buildIronSword() {
  const steel = makeMat('IronSteel', { color: [0.79, 0.83, 0.89], metallic: 0.88, roughness: 0.19 });
  const steelBright = makeMat('IronSteelBright', { color: [0.89, 0.91, 0.94], metallic: 0.90, roughness: 0.12 });
  const steelShade = makeMat('IronSteelShade', { color: [0.42, 0.47, 0.55], metallic: 0.95, roughness: 0.28 });
  const gold = makeMat('IronGold', { color: [0.95, 0.69, 0.23], metallic: 0.95, roughness: 0.24 });
  const goldBright = makeMat('IronGoldBright', { color: [1.0, 0.83, 0.40], metallic: 0.95, roughness: 0.17 });
  const leather = makeMat('IronLeather', { color: [0.36, 0.17, 0.07], roughness: 0.68 });
  const leatherDark = makeMat('IronLeatherDark', { color: [0.19, 0.085, 0.035], roughness: 0.78 });

  const items = [];
  const st = [
    { x: 0, z: 0.05, hw: 0.130, t: 0.060 },
    { x: 0, z: 0.32, hw: 0.162, t: 0.072 },
    { x: 0, z: 0.95, hw: 0.150, t: 0.066 },
    { x: 0, z: 1.50, hw: 0.126, t: 0.056 },
    { x: 0, z: 1.76, hw: 0.088, t: 0.040 },
    { x: 0, z: 1.98, hw: 0.004, t: 0.008 }
  ];
  items.push(makeBlade('IronBlade', st, steel));
  items.push(makeBlade('IronBevel', bladeStrip(st, 1, 0.54, 0.50, 0.011, 0.006), steelBright));
  items.push(makeBlade('IronSpine', bladeStrip(st, -1, 0.80, 0.20, 0.010, 0.006), steelShade));
  // raised central fuller ridge
  const ridge = st.map(function (s) { return { x: s.x, z: s.z, hw: Math.max(0.008, s.hw * 0.16), t: s.t + 0.014 }; });
  items.push(makeBlade('IronRidge', ridge, steelBright));

  // simple straight gold crossguard
  items.push(addCube('GuardCore', [0.24, 0.17, 0.19], [0, 0, -0.05], gold));
  items.push(addRod('GuardBar', [-0.54, 0, -0.05], [0.54, 0, -0.05], 0.074, gold, { verts: 10 }));
  items.push(addTorus('GuardBandL', 0.080, 0.023, [-0.34, 0, -0.05], goldBright, { rot: [0, Math.PI / 2, 0], majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GuardBandR', 0.080, 0.023, [0.34, 0, -0.05], goldBright, { rot: [0, Math.PI / 2, 0], majorSeg: 20, minorSeg: 8 }));
  items.push(addSphere('GuardTipL', 0.098, [-0.575, 0, -0.05], goldBright, { seg: 18, rings: 10 }));
  items.push(addSphere('GuardTipR', 0.098, [0.575, 0, -0.05], goldBright, { seg: 18, rings: 10 }));
  items.push(addCyl('BladeCollar', 0.150, 0.09, [0, 0, 0.03], gold, { verts: 10 }));

  // brown leather grip with dark wraps
  items.push(addCyl('Grip', 0.088, 0.72, [0, 0, -0.54], leather, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.092, 0.023, [0, 0, -0.82 + i * 0.135], leatherDark, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('GripBandTop', 0.102, 0.030, [0, 0, -0.20], gold, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('GripBandBot', 0.102, 0.030, [0, 0, -0.90], gold, { majorSeg: 22, minorSeg: 8 }));

  // classic round gold pommel
  items.push(addSphere('Pommel', 0.155, [0, 0, -1.03], gold, { seg: 20, rings: 12 }));
  items.push(addTorus('PommelCollar', 0.090, 0.032, [0, 0, -0.92], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addIco('PommelStud', 0.058, [0, -0.145, -1.03], goldBright, { sub: 1 }));
  return items;
}

// ---------------------------------------------------------------------------
// 4. Piercing Rapier — long dark needle blade, gilded cup guard, burgundy grip
// ---------------------------------------------------------------------------

function buildPiercingRapier() {
  const darkSteel = makeMat('RapierDarkSteel', { color: [0.26, 0.31, 0.44], metallic: 0.90, roughness: 0.22 });
  const edgeSteel = makeMat('RapierEdgeSteel', { color: [0.80, 0.86, 0.94], metallic: 0.90, roughness: 0.12 });
  const gold = makeMat('RapierGold', { color: [1.0, 0.73, 0.24], metallic: 0.95, roughness: 0.22 });
  const goldBright = makeMat('RapierGoldBright', { color: [1.0, 0.85, 0.44], metallic: 0.95, roughness: 0.15 });
  const goldDark = makeMat('RapierGoldDark', { color: [0.60, 0.39, 0.11], metallic: 0.95, roughness: 0.32 });
  const burgundy = makeMat('RapierBurgundy', { color: [0.42, 0.04, 0.065], roughness: 0.50, coat: 0.3 });
  const burgundyDark = makeMat('RapierBurgundyDark', { color: [0.15, 0.012, 0.022], roughness: 0.66 });

  const items = [];
  const st = [
    { x: 0, z: 0.08, hw: 0.070, t: 0.042 },
    { x: 0, z: 0.45, hw: 0.058, t: 0.036 },
    { x: 0, z: 1.20, hw: 0.045, t: 0.028 },
    { x: 0, z: 1.85, hw: 0.033, t: 0.020 },
    { x: 0, z: 2.14, hw: 0.017, t: 0.011 },
    { x: 0, z: 2.29, hw: 0.002, t: 0.004 }
  ];
  items.push(makeBlade('RapierBlade', st, darkSteel));
  items.push(makeBlade('RapierBevel', bladeStrip(st, 1, 0.55, 0.48, 0.008, 0.004), edgeSteel));
  items.push(makeBlade('RapierSpine', bladeStrip(st, -1, 0.82, 0.22, 0.007, 0.004), goldDark));
  // gilded ricasso socket
  items.push(addCyl('Ricasso', 0.066, 0.20, [0, 0, 0.10], gold, { verts: 10 }));
  items.push(addTorus('RicassoRing', 0.072, 0.024, [0, 0, 0.17], goldBright, { majorSeg: 20, minorSeg: 8 }));

  // gilded cup guard (shallow bell facing the blade)
  items.push(makeLathe('CupGuard', [
    [-0.10, 0.0], [-0.075, 0.21], [-0.02, 0.305], [0.055, 0.335], [0.088, 0.250], [0.065, 0.13]
  ], 12, gold, false));
  items.push(addTorus('CupRim', 0.332, 0.032, [0, 0, 0.058], goldBright, { majorSeg: 28, minorSeg: 8 }));
  items.push(addTorus('CupInnerRing', 0.175, 0.024, [0, 0, 0.085], goldDark, { majorSeg: 24, minorSeg: 8 }));

  // swept S-quillons curling down toward the grip
  for (let side = -1; side <= 1; side += 2) {
    const tag = side < 0 ? 'L' : 'R';
    items.push(addConeBetween('QuillonA' + tag, [side * 0.06, 0, -0.03], [side * 0.33, 0, 0.01], 0.064, 0.052, gold, { verts: 8 }));
    items.push(addConeBetween('QuillonB' + tag, [side * 0.33, 0, 0.01], [side * 0.48, 0, -0.18], 0.052, 0.036, gold, { verts: 8 }));
    items.push(addConeBetween('QuillonC' + tag, [side * 0.48, 0, -0.18], [side * 0.45, 0, -0.36], 0.036, 0.010, goldBright, { verts: 8 }));
    items.push(addSphere('QuillonKnot' + tag, 0.062, [side * 0.33, 0, 0.01], goldBright, { seg: 14, rings: 8 }));
  }
  // central knuckle ring under guard
  items.push(addTorus('GuardRing', 0.138, 0.030, [0, 0, -0.115], goldBright, { majorSeg: 22, minorSeg: 8 }));

  // burgundy grip with gold wire bands
  items.push(addCyl('Grip', 0.080, 0.66, [0, 0, -0.56], burgundy, { verts: 12 }));
  for (let i = 0; i < 3; i++) {
    items.push(addTorus('GripBand' + i, 0.085, 0.024, [0, 0, -0.72 + i * 0.16], gold, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addCyl('FerruleTop', 0.096, 0.10, [0, 0, -0.16], gold, { verts: 12 }));
  items.push(addCyl('FerruleBot', 0.096, 0.10, [0, 0, -0.90], gold, { verts: 12 }));
  items.push(addTorus('FerruleRing', 0.100, 0.024, [0, 0, -0.15], goldBright, { majorSeg: 20, minorSeg: 8 }));

  // faceted gold pommel
  items.push(addIco('Pommel', 0.150, [0, 0, -1.03], gold, { sub: 1, scale: [1.0, 1.0, 1.12] }));
  items.push(addTorus('PommelBand', 0.095, 0.028, [0, 0, -0.925], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addCone('PommelSpike', 0.06, 0.012, 0.12, [0, 0, -1.21], goldBright, { verts: 6, rot: [Math.PI, 0, 0] }));
  return items;
}

// ---------------------------------------------------------------------------
// 5. Scimitar — strongly curved desert blade, polished steel with gold inlay, crimson grip
// ---------------------------------------------------------------------------

function buildScimitar() {
  const polished = makeMat('ScimitarSteel', { color: [0.83, 0.85, 0.90], metallic: 0.88, roughness: 0.17 });
  const polishedBright = makeMat('ScimitarEdge', { color: [0.90, 0.92, 0.95], metallic: 0.90, roughness: 0.11 });
  const shade = makeMat('ScimitarShade', { color: [0.42, 0.46, 0.55], metallic: 0.95, roughness: 0.27 });
  const gold = makeMat('ScimitarGold', { color: [1.0, 0.73, 0.24], metallic: 0.95, roughness: 0.22 });
  const goldBright = makeMat('ScimitarGoldBright', { color: [1.0, 0.86, 0.46], metallic: 0.95, roughness: 0.16 });
  const goldDark = makeMat('ScimitarGoldDark', { color: [0.62, 0.40, 0.11], metallic: 0.95, roughness: 0.32 });
  const red = makeMat('ScimitarRed', { color: [0.66, 0.055, 0.05], roughness: 0.48, coat: 0.25 });
  const redDark = makeMat('ScimitarRedDark', { color: [0.30, 0.02, 0.022], roughness: 0.64 });

  const items = [];
  const st = [
    { x: 0.00, z: 0.06, hw: 0.112, t: 0.052 },
    { x: 0.025, z: 0.34, hw: 0.168, t: 0.066 },
    { x: 0.095, z: 0.66, hw: 0.224, t: 0.070 },
    { x: 0.225, z: 0.98, hw: 0.268, t: 0.066 },
    { x: 0.430, z: 1.28, hw: 0.286, t: 0.058 },
    { x: 0.685, z: 1.55, hw: 0.248, t: 0.048 },
    { x: 0.930, z: 1.75, hw: 0.164, t: 0.034 },
    { x: 1.115, z: 1.89, hw: 0.004, t: 0.008 }
  ];
  items.push(makeBlade('ScimitarBlade', st, polished));
  items.push(makeBlade('ScimitarBevel', bladeStrip(st, 1, 0.55, 0.50, 0.011, 0.005), polishedBright));
  items.push(makeBlade('ScimitarSpine', bladeStrip(st, -1, 0.80, 0.20, 0.010, 0.005), shade));
  // golden spine inlay following the curve
  items.push(makeBlade('ScimitarInlay', bladeStrip(st, -1, 0.58, 0.13, 0.015, 0.005), gold));
  // gold fuller studs along blade (desert ornament)
  const dotStation = [0.46, 0.73, 1.00, 1.27, 1.54];
  for (let i = 0; i < dotStation.length; i++) {
    const s = interpStations(st, dotStation[i]);
    items.push(addSphere('ScimitarStud' + i, 0.034, [s.x + 0.02, -s.t - 0.018, s.z], goldBright, { seg: 12, rings: 6 }));
  }

  // gold crossguard with down-curled quillons
  items.push(addCube('GuardCore', [0.22, 0.17, 0.18], [0, 0, -0.05], gold));
  items.push(addTorus('BladeCollar', 0.140, 0.038, [0, 0, 0.045], goldBright, { majorSeg: 24, minorSeg: 8 }));
  for (let side = -1; side <= 1; side += 2) {
    const tag = side < 0 ? 'L' : 'R';
    items.push(addConeBetween('QuillonA' + tag, [side * 0.05, 0, -0.05], [side * 0.33, 0, -0.015], 0.072, 0.060, gold, { verts: 8 }));
    items.push(addConeBetween('QuillonB' + tag, [side * 0.33, 0, -0.015], [side * 0.52, 0, -0.16], 0.060, 0.040, gold, { verts: 8 }));
    items.push(addConeBetween('QuillonC' + tag, [side * 0.52, 0, -0.16], [side * 0.49, 0, -0.35], 0.040, 0.010, goldBright, { verts: 8 }));
    items.push(addSphere('QuillonBead' + tag, 0.064, [side * 0.33, 0, -0.015], goldBright, { seg: 14, rings: 8 }));
  }
  items.push(addSphere('GuardGem', 0.062, [0, -0.140, -0.05], goldBright, { seg: 16, rings: 8 }));

  // crimson grip with dark red bands
  items.push(addCyl('Grip', 0.084, 0.70, [0, 0, -0.535], red, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripBand' + i, 0.088, 0.022, [0, 0, -0.80 + i * 0.13], redDark, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('GripCollarTop', 0.104, 0.032, [0, 0, -0.20], gold, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('GripCollarBot', 0.104, 0.032, [0, 0, -0.885], gold, { majorSeg: 22, minorSeg: 8 }));

  // gold faceted pommel
  items.push(addIco('Pommel', 0.152, [0, 0, -1.01], gold, { sub: 1, scale: [1.0, 1.0, 1.12] }));
  items.push(addTorus('PommelBand', 0.082, 0.028, [0, 0, -0.905], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addCone('PommelTip', 0.07, 0.015, 0.14, [0, 0, -1.20], goldBright, { verts: 6, rot: [Math.PI, 0, 0] }));
  return items;
}

// ---------------------------------------------------------------------------
// 6. Steel Sword — heavier broad blue-steel blade, winged steel guard, blue grip
// ---------------------------------------------------------------------------

function buildSteelSword() {
  const blueSteel = makeMat('BladeBlueSteel', { color: [0.30, 0.47, 0.74], metallic: 0.90, roughness: 0.22 });
  const blueBright = makeMat('BladeBlueBright', { color: [0.62, 0.80, 0.95], metallic: 0.90, roughness: 0.13 });
  const blueDark = makeMat('BladeBlueDark', { color: [0.12, 0.20, 0.40], metallic: 0.92, roughness: 0.30 });
  const coldSteel = makeMat('GuardColdSteel', { color: [0.64, 0.71, 0.80], metallic: 0.90, roughness: 0.22 });
  const coldBright = makeMat('GuardColdSteelBright', { color: [0.86, 0.90, 0.95], metallic: 0.90, roughness: 0.14 });
  const gripBlue = makeMat('GripNavy', { color: [0.05, 0.12, 0.44], roughness: 0.52, coat: 0.25 });
  const wrapBlue = makeMat('GripBlueWrap', { color: [0.16, 0.34, 0.78], roughness: 0.40, coat: 0.25 });
  const gem = makeMat('SteelSapphire', { color: [0.07, 0.34, 0.92], roughness: 0.07, coat: 0.95, emission: [0.06, 0.30, 0.90], emission_strength: 0.55 });

  const items = [];
  const st = [
    { x: 0, z: 0.05, hw: 0.170, t: 0.068 },
    { x: 0, z: 0.34, hw: 0.222, t: 0.082 },
    { x: 0, z: 0.92, hw: 0.216, t: 0.080 },
    { x: 0, z: 1.42, hw: 0.190, t: 0.068 },
    { x: 0, z: 1.72, hw: 0.132, t: 0.050 },
    { x: 0, z: 1.93, hw: 0.004, t: 0.008 }
  ];
  items.push(makeBlade('SteelBlade', st, blueSteel));
  items.push(makeBlade('SteelBevel', bladeStrip(st, 1, 0.55, 0.50, 0.014, 0.006), blueBright));
  items.push(makeBlade('SteelSpine', bladeStrip(st, -1, 0.80, 0.20, 0.012, 0.006), blueDark));
  // broad central ridge
  const ridge = st.map(function (s) { return { x: s.x, z: s.z, hw: Math.max(0.009, s.hw * 0.15), t: s.t + 0.018 }; });
  items.push(makeBlade('SteelRidge', ridge, blueBright));

  // wide steel guard with swept-up wing quillons
  items.push(addCube('GuardCore', [0.30, 0.21, 0.22], [0, 0, -0.04], coldSteel));
  items.push(addRod('GuardBar', [-0.50, 0, -0.04], [0.50, 0, -0.04], 0.082, coldSteel, { verts: 10 }));
  for (let side = -1; side <= 1; side += 2) {
    const tag = side < 0 ? 'L' : 'R';
    items.push(addConeBetween('WingA' + tag, [side * 0.48, 0, -0.04], [side * 0.66, 0, 0.03], 0.092, 0.070, coldSteel, { verts: 8 }));
    items.push(addConeBetween('WingB' + tag, [side * 0.66, 0, 0.03], [side * 0.74, 0, 0.25], 0.070, 0.032, coldBright, { verts: 8 }));
    items.push(addConeBetween('WingC' + tag, [side * 0.74, 0, 0.25], [side * 0.70, 0, 0.43], 0.032, 0.006, coldBright, { verts: 8 }));
    items.push(addSphere('WingJoint' + tag, 0.076, [side * 0.66, 0, 0.03], coldBright, { seg: 14, rings: 8 }));
    items.push(addSphere('GuardTip' + tag, 0.070, [side * 0.50, 0, -0.04], coldBright, { seg: 14, rings: 8 }));
  }
  items.push(addCyl('BladeCollar', 0.190, 0.095, [0, 0, 0.055], coldSteel, { verts: 8 }));
  items.push(addTorus('CollarRim', 0.198, 0.036, [0, 0, 0.10], coldBright, { majorSeg: 24, minorSeg: 8 }));
  // sapphire set in guard front
  items.push(addSphere('GuardGem', 0.082, [0, -0.165, -0.04], gem, { seg: 18, rings: 10 }));
  items.push(addTorus('GuardGemRing', 0.098, 0.026, [0, -0.150, -0.04], coldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  // navy grip with blue wraps and steel ferrules
  items.push(addCyl('Grip', 0.098, 0.72, [0, 0, -0.57], gripBlue, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.102, 0.026, [0, 0, -0.85 + i * 0.13], wrapBlue, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('GripFerruleTop', 0.120, 0.034, [0, 0, -0.215], coldSteel, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('GripFerruleBot', 0.120, 0.034, [0, 0, -0.925], coldSteel, { majorSeg: 22, minorSeg: 8 }));

  // big steel pommel with sapphire
  items.push(addSphere('Pommel', 0.168, [0, 0, -1.08], coldSteel, { seg: 22, rings: 12 }));
  items.push(addTorus('PommelBand', 0.102, 0.032, [0, 0, -0.96], coldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addSphere('PommelGem', 0.078, [0, -0.132, -1.10], gem, { seg: 18, rings: 10 }));
  items.push(addTorus('PommelGemRing', 0.090, 0.024, [0, -0.126, -1.10], coldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'armorslayer', build: buildArmorslayer, out: 'icon_armorslayer.png' },
  { id: 'fencing_sword', build: buildFencingSword, out: 'icon_fencing_sword.png' },
  { id: 'iron_sword', build: buildIronSword, out: 'icon_iron_sword.png' },
  { id: 'piercing_rapier', build: buildPiercingRapier, out: 'icon_piercing_rapier.png' },
  { id: 'scimitar', build: buildScimitar, out: 'icon_scimitar.png' },
  { id: 'steel_sword', build: buildSteelSword, out: 'icon_steel_sword.png' }
];

const rendered = [];
for (let i = 0; i < jobs.length; i++) {
  const job = jobs[i];
  clearAll();
  setupStudio();
  const items = job.build();
  rotateItems(items, 42, 0);
  const names = items.map(function (ob) { return ob.name; });
  await ba.camera.fit({ objects: names, fill: 0.78, apply: true });
  const outPath = ICON_DIR + '/' + job.out;
  await ba.render.frame({ path: outPath });
  rendered.push(outPath);
}

const sheet = await ba.render.contact_sheet({
  path: '/tmp/baku_qa/sheet_icons_blades.png',
  images: rendered,
  tile_width: 256,
  cols: 3
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_blades.png', count: rendered.length };
