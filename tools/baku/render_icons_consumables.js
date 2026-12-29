// Baku 3D item icons: consumables group
// Renders: field_tonic, herb_salve, royal_elixir, vulnerary
// Usage:
// BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-ic-consumables \
//   script --timeout_ms 600000 --root <repo> \
//   tools/baku/render_icons_consumables.js
import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared conventions from render_item_icons.js)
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
  if (o.scale) ob.scale = o.scale;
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
  if (o.scale) ob.scale = o.scale;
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
  if (!opts.noCaps && rings[0].count) {
    const A = rings[0];
    const f = [];
    for (let s = sides - 1; s >= 0; s--) f.push(A.start + s);
    faces.push(f);
  }
  if (!opts.noCaps && rings[rings.length - 1].count) {
    const A = rings[rings.length - 1];
    const f = [];
    for (let s = 0; s < sides; s++) f.push(A.start + s);
    faces.push(f);
  }
  const ob = makeMeshObj(name, verts, faces, mat, smooth);
  if (opts.scale) ob.scale = opts.scale;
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

// ---------------------------------------------------------------------------
// Shared studio setup and camera (identical warm-key / cool-rim look)
// ---------------------------------------------------------------------------

function setupStudio() {
  const scene = C.scene;
  scene.render.engine = 'CYCLES';
  scene.cycles.samples = 48;
  scene.cycles.use_denoising = true;
  scene.cycles.device = 'GPU';
  scene.cycles.max_bounces = 6;
  scene.cycles.transmission_bounces = 6;
  scene.cycles.glossy_bounces = 4;
  scene.cycles.transparent_max_bounces = 10;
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
// 1. Field Tonic — flattened amber/brown soldier's hip flask with leather
//    sleeve, brass screw cap, and bright green sprig emblem.
// ---------------------------------------------------------------------------

function buildFieldTonic() {
  const amberGlass = makeMat('AmberFlaskGlass', { color: [0.19, 0.068, 0.014], transmission: 0.34, roughness: 0.09, ior: 1.46, coat: 0.9 });
  const amberLiquid = makeMat('AmberTonic', { color: [0.72, 0.27, 0.018], roughness: 0.16, transmission: 0.06, emission: [0.95, 0.33, 0.015], emission_strength: 0.95 });
  const amberBright = makeMat('AmberMote', { color: [1.0, 0.58, 0.12], roughness: 0.12, emission: [1.0, 0.46, 0.06], emission_strength: 1.7 });
  const leather = makeMat('FieldLeather', { color: [0.115, 0.052, 0.024], roughness: 0.78 });
  const leatherTrim = makeMat('LeatherTrim', { color: [0.28, 0.135, 0.06], roughness: 0.68 });
  const brass = makeMat('FlaskBrass', { color: [0.78, 0.46, 0.10], metallic: 0.95, roughness: 0.26 });
  const brassBright = makeMat('FlaskBrassBright', { color: [0.96, 0.64, 0.16], metallic: 0.95, roughness: 0.20 });
  const leafGreen = makeMat('SprigGreen', { color: [0.035, 0.34, 0.045], roughness: 0.33, coat: 0.35, emission: [0.02, 0.28, 0.03], emission_strength: 0.18 });
  const leafLime = makeMat('SprigLime', { color: [0.19, 0.48, 0.055], roughness: 0.32, coat: 0.35, emission: [0.11, 0.34, 0.03], emission_strength: 0.18 });

  const items = [];
  const flatten = [1.0, 0.46, 1.0];

  // Main hip-flask body: broad flattened faceted ovoid (sides 10)
  const flaskProfile = [
    [-0.88, 0.0], [-0.84, 0.28], [-0.70, 0.50], [-0.42, 0.60],
    [0.02, 0.62], [0.36, 0.57], [0.54, 0.42], [0.62, 0.24], [0.64, 0.16]
  ];
  items.push(makeLathe('FlaskGlass', flaskProfile, 10, amberGlass, false, { scale: flatten }));

  // Inner glowing amber tonic (slightly smaller, fills lower two-thirds)
  items.push(makeLathe('TonicLiquid', [
    [-0.80, 0.0], [-0.76, 0.23], [-0.63, 0.42], [-0.38, 0.51],
    [0.00, 0.52], [0.20, 0.45], [0.29, 0.32], [0.30, 0.0]
  ], 10, amberLiquid, false, { scale: flatten }));

  // Glowing surface motes just under the liquid line
  items.push(addSphere('Mote1', 0.055, [-0.16, -0.20, 0.06], amberBright, { seg: 14, rings: 8, scale: [1, 0.46, 1] }));
  items.push(addSphere('Mote2', 0.042, [0.17, -0.18, -0.08], amberBright, { seg: 14, rings: 8, scale: [1, 0.46, 1] }));
  items.push(addSphere('Mote3', 0.036, [0.02, -0.22, -0.26], amberBright, { seg: 14, rings: 8, scale: [1, 0.46, 1] }));

  // Rugged leather sleeve over the lower half (solid leather cup)
  items.push(makeLathe('LeatherSleeve', [
    [-0.905, 0.0], [-0.87, 0.31], [-0.73, 0.53], [-0.46, 0.62], [-0.42, 0.645], [-0.40, 0.60]
  ], 10, leather, false, { scale: flatten }));
  // Trim band along the sleeve opening
  items.push(addTorus('SleeveTrim', 0.638, 0.042, [0, 0, -0.42], leatherTrim, { majorSeg: 10, minorSeg: 6, smooth: false, scale: flatten }));
  items.push(addTorus('SleeveStitch', 0.612, 0.024, [0, 0, -0.60], leatherTrim, { majorSeg: 10, minorSeg: 6, smooth: false, scale: flatten }));

  // Brass rivets on sleeve corners
  items.push(addSphere('RivetL', 0.055, [-0.37, -0.215, -0.52], brassBright, { seg: 14, rings: 8 }));
  items.push(addSphere('RivetR', 0.055, [0.37, -0.215, -0.52], brassBright, { seg: 14, rings: 8 }));
  items.push(addSphere('RivetTop', 0.050, [0.0, -0.305, -0.335], brass, { seg: 14, rings: 8 }));

  // Neck brass collar and threaded cap
  items.push(makeLathe('FlaskCollar', [[0.58, 0.17], [0.62, 0.245], [0.72, 0.245], [0.77, 0.205], [0.79, 0.175]], 10, brass, false));
  items.push(addTorus('CollarRing', 0.245, 0.032, [0, 0, 0.635], brassBright, { majorSeg: 10, minorSeg: 6, smooth: false }));
  items.push(addTorus('NeckCord', 0.205, 0.030, [0, 0, 0.785], leatherTrim, { majorSeg: 10, minorSeg: 6, smooth: false }));
  items.push(makeLathe('BrassCap', [[0.80, 0.19], [0.84, 0.25], [0.98, 0.24], [1.03, 0.155], [1.045, 0.0]], 10, brass, false));
  items.push(addTorus('CapKnurl', 0.248, 0.024, [0, 0, 0.905], brassBright, { majorSeg: 10, minorSeg: 6, smooth: false }));
  // tiny cork/brass top stud
  items.push(addIco('CapStud', 0.07, [0, 0, 1.07], brassBright, { sub: 1, scale: [1, 1, 0.85] }));

  // Green sprig emblem on front face (stem + 5 chunky faceted leaves)
  items.push(addRod('SprigStem', [-0.20, -0.310, -0.28], [0.17, -0.298, 0.44], 0.030, leafGreen, { verts: 6 }));
  items.push(makeLeaf('SprigLeaf1', [-0.10, -0.20], [-0.38, 0.20], 0.185, 0.065, -0.07, leafGreen, { seg: 10, yOffset: -0.315 }));
  items.push(makeLeaf('SprigLeaf2', [0.00, -0.08], [0.38, 0.20], 0.185, 0.065, 0.07, leafLime, { seg: 10, yOffset: -0.318 }));
  items.push(makeLeaf('SprigLeaf3', [-0.02, 0.06], [-0.27, 0.46], 0.165, 0.062, -0.055, leafLime, { seg: 10, yOffset: -0.312 }));
  items.push(makeLeaf('SprigLeaf4', [0.09, 0.18], [0.34, 0.46], 0.150, 0.060, 0.055, leafGreen, { seg: 10, yOffset: -0.306 }));
  items.push(makeLeaf('SprigLeaf5', [0.15, 0.34], [0.20, 0.62], 0.135, 0.055, 0.03, leafLime, { seg: 10, yOffset: -0.298 }));
  items.push(addSphere('SprigBerry', 0.052, [-0.31, -0.330, -0.13], brassBright, { seg: 14, rings: 8 }));

  // Leather lanyard loop hanging off the collar side
  items.push(addTorus('LanyardLoop', 0.155, 0.034, [0.44, 0.06, 0.74], leatherTrim, { rot: [Math.PI / 2, 0.0, 0.55], majorSeg: 18, minorSeg: 8 }));
  items.push(addSphere('LanyardKnot', 0.070, [0.27, 0.05, 0.80], leather, { seg: 14, rings: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 2. Herb Salve — squat teal ceramic salve jar with domed lid, pale mint
//    band, embossed green leaf crest, and fresh leaves sprouting behind.
// ---------------------------------------------------------------------------

function buildHerbSalve() {
  const tealGlaze = makeMat('TealGlaze', { color: [0.008, 0.150, 0.145], roughness: 0.20, coat: 0.7, transmission: 0.04 });
  const tealLight = makeMat('TealEnamel', { color: [0.020, 0.245, 0.220], roughness: 0.22, coat: 0.6 });
  const tealDark = makeMat('TealShade', { color: [0.008, 0.10, 0.11], roughness: 0.32, coat: 0.35 });
  const mint = makeMat('MintBand', { color: [0.21, 0.50, 0.36], roughness: 0.34, coat: 0.3 });
  const gold = makeMat('SalveGold', { color: [0.74, 0.44, 0.075], metallic: 0.95, roughness: 0.29 });
  const goldBright = makeMat('SalveGoldBright', { color: [0.90, 0.58, 0.12], metallic: 0.95, roughness: 0.24 });
  const leafBright = makeMat('SalveLeafBright', { color: [0.028, 0.29, 0.038], roughness: 0.34, coat: 0.3, emission: [0.015, 0.22, 0.025], emission_strength: 0.10 });
  const leafDeep = makeMat('SalveLeafDeep', { color: [0.008, 0.155, 0.035], roughness: 0.38, coat: 0.25, emission: [0.005, 0.12, 0.025], emission_strength: 0.07 });
  const leafLime = makeMat('SalveLeafLime', { color: [0.155, 0.40, 0.048], roughness: 0.33, coat: 0.28, emission: [0.08, 0.27, 0.022], emission_strength: 0.10 });
  const woodKnob = makeMat('SalveKnobWood', { color: [0.36, 0.18, 0.06], roughness: 0.48, coat: 0.2 });
  const emblemGreen = makeMat('SalveEmblemGreen', { color: [0.020, 0.24, 0.032], roughness: 0.50, coat: 0.12 });
  const emblemLime = makeMat('SalveEmblemLime', { color: [0.115, 0.34, 0.038], roughness: 0.48, coat: 0.12 });

  const items = [];

  // Fresh herbal leaves tucked behind the lid (built first so yOrder is behind)
  items.push(addRod('HerbStemA', [0.02, 0.16, 0.38], [-0.42, 0.13, 1.10], 0.045, leafDeep, { verts: 6 }));
  items.push(addRod('HerbStemB', [0.05, 0.18, 0.38], [0.40, 0.16, 1.18], 0.045, leafDeep, { verts: 6 }));
  items.push(addRod('HerbStemC', [0.02, 0.20, 0.40], [-0.04, 0.20, 1.32], 0.042, leafBright, { verts: 6 }));
  items.push(makeLeaf('HerbLeafA', [-0.04, 0.36], [-0.68, 1.28], 0.36, 0.085, -0.15, leafBright, { seg: 12, yOffset: 0.12 }));
  items.push(makeLeaf('HerbLeafB', [0.06, 0.36], [0.66, 1.38], 0.34, 0.085, 0.15, leafDeep, { seg: 12, yOffset: 0.16 }));
  items.push(makeLeaf('HerbLeafC', [0.0, 0.38], [-0.05, 1.56], 0.31, 0.080, 0.05, leafLime, { seg: 12, yOffset: 0.20 }));
  items.push(makeLeaf('HerbLeafD', [0.0, 0.40], [0.30, 1.20], 0.20, 0.070, 0.09, leafBright, { seg: 10, yOffset: 0.23 }));

  // Squat faceted jar body
  items.push(makeLathe('SalveJar', [
    [-0.78, 0.0], [-0.75, 0.48], [-0.65, 0.64], [-0.48, 0.70],
    [-0.05, 0.70], [0.06, 0.63], [0.08, 0.60]
  ], 12, tealGlaze, false));

  // Raised pale-mint decorative band with open ends hidden inside the body
  items.push(makeLathe('JarBand', [
    [-0.30, 0.66], [-0.30, 0.725], [-0.14, 0.725], [-0.14, 0.66]
  ], 12, mint, false, { noCaps: true }));
  items.push(makeLathe('JarBandLower', [
    [-0.62, 0.60], [-0.62, 0.665], [-0.56, 0.665], [-0.56, 0.60]
  ], 12, tealLight, false, { noCaps: true }));

  // Embossed three-leaf crest on the jar front (sits proud of the band, shifted
  // slightly +X so it reads clearly on the camera-facing quarter after rotation)
  items.push(makeLeaf('CrestLeafMid', [0.02, -0.58], [0.06, -0.02], 0.25, 0.080, 0.02, emblemGreen, { seg: 12, yOffset: -0.765 }));
  items.push(makeLeaf('CrestLeafL', [-0.01, -0.52], [-0.21, -0.06], 0.17, 0.075, -0.055, emblemLime, { seg: 10, yOffset: -0.760 }));
  items.push(makeLeaf('CrestLeafR', [0.07, -0.50], [0.27, -0.08], 0.17, 0.075, 0.055, emblemLime, { seg: 10, yOffset: -0.756 }));
  items.push(addRod('CrestStem', [0.03, -0.775, -0.62], [0.04, -0.780, -0.46], 0.032, gold, { verts: 6 }));

  // Gold lid rim + domed teal enamel lid
  items.push(addTorus('LidRim', 0.685, 0.052, [0, 0, 0.09], gold, { majorSeg: 28, minorSeg: 8, smooth: false }));
  items.push(makeLathe('SalveLid', [
    [0.06, 0.69], [0.14, 0.705], [0.28, 0.665], [0.40, 0.53],
    [0.48, 0.31], [0.50, 0.18]
  ], 12, tealLight, false));
  items.push(addTorus('LidDomeRing', 0.54, 0.030, [0, 0, 0.385], goldBright, { majorSeg: 24, minorSeg: 8, smooth: false }));
  // Knob
  items.push(addCyl('KnobStem', 0.115, 0.14, [0, 0, 0.53], gold, { verts: 10 }));
  items.push(addTorus('KnobRing', 0.135, 0.032, [0, 0, 0.60], goldBright, { majorSeg: 20, minorSeg: 8, smooth: false }));
  items.push(addIco('Knob', 0.155, [0, 0, 0.71], woodKnob, { sub: 1, scale: [1.0, 1.0, 0.90] }));
  items.push(addSphere('KnobStud', 0.055, [0, 0, 0.845], goldBright, { seg: 16, rings: 8 }));

  // Small gold bee/sun studs on the lid dome front
  items.push(addIco('LidStudL', 0.050, [-0.30, -0.455, 0.24], goldBright, { sub: 1 }));
  items.push(addIco('LidStudR', 0.050, [0.30, -0.455, 0.24], goldBright, { sub: 1 }));
  items.push(addIco('LidStudC', 0.060, [0.0, -0.475, 0.27], gold, { sub: 1 }));

  return items;
}

// ---------------------------------------------------------------------------
// 3. Royal Elixir — tall royal purple gourd decanter with ornate gold foot,
//    collar, filigree, side handles, ruby belly jewel, and crown stopper.
// ---------------------------------------------------------------------------

function buildRoyalElixir() {
  const royalGlass = makeMat('RoyalPurpleGlass', { color: [0.058, 0.005, 0.16], transmission: 0.14, roughness: 0.13, ior: 1.50, coat: 0.85 });
  const violetElixir = makeMat('VioletElixir', { color: [0.125, 0.007, 0.33], roughness: 0.16, transmission: 0.03, emission: [0.33, 0.012, 0.62], emission_strength: 0.36 });
  const pinkBubble = makeMat('ElixirMote', { color: [0.90, 0.12, 0.55], roughness: 0.10, emission: [1.0, 0.09, 0.55], emission_strength: 1.2 });
  const gold = makeMat('CrownGold', { color: [0.76, 0.44, 0.068], metallic: 1.0, roughness: 0.30 });
  const goldBright = makeMat('CrownGoldBright', { color: [0.88, 0.56, 0.105], metallic: 1.0, roughness: 0.25 });
  const ruby = makeMat('CrownRuby', { color: [0.48, 0.008, 0.055], roughness: 0.10, coat: 0.9, emission: [0.88, 0.012, 0.10], emission_strength: 0.55 });
  const goldDark = makeMat('CrownGoldShade', { color: [0.50, 0.28, 0.045], metallic: 1.0, roughness: 0.35 });

  const items = [];

  // Ornate flared gold foot
  items.push(makeLathe('GoldFoot', [
    [-1.34, 0.0], [-1.31, 0.34], [-1.22, 0.47], [-1.08, 0.45],
    [-0.99, 0.32], [-0.96, 0.26]
  ], 10, gold, false));
  items.push(addTorus('FootRim', 0.462, 0.038, [0, 0, -1.21], goldBright, { majorSeg: 24, minorSeg: 8, smooth: false }));
  items.push(addTorus('FootNeck', 0.335, 0.036, [0, 0, -1.02], goldDark, { majorSeg: 22, minorSeg: 8, smooth: false }));

  // Tall gourd-shaped purple crystal body
  items.push(makeLathe('ElixirGlass', [
    [-1.00, 0.26], [-0.92, 0.46], [-0.70, 0.63], [-0.40, 0.70],
    [-0.10, 0.65], [0.10, 0.48], [0.24, 0.28], [0.34, 0.17],
    [0.52, 0.15], [0.84, 0.15], [0.92, 0.20], [0.96, 0.20]
  ], 10, royalGlass, false));

  // Glowing violet elixir inside the bulb
  items.push(makeLathe('VioletElixir', [
    [-0.92, 0.0], [-0.85, 0.38], [-0.68, 0.54], [-0.40, 0.60],
    [-0.13, 0.55], [0.04, 0.39], [0.16, 0.20], [0.20, 0.0]
  ], 10, violetElixir, false));
  items.push(addSphere('Mote1', 0.06, [-0.16, -0.22, -0.46], pinkBubble, { seg: 14, rings: 8 }));
  items.push(addSphere('Mote2', 0.045, [0.20, -0.18, -0.24], pinkBubble, { seg: 14, rings: 8 }));
  items.push(addSphere('Mote3', 0.040, [0.03, -0.20, -0.66], pinkBubble, { seg: 14, rings: 8 }));

  // Gold belly band and shoulder ornaments
  items.push(addTorus('BellyBand', 0.692, 0.044, [0, 0, -0.55], gold, { majorSeg: 24, minorSeg: 8, smooth: false }));
  items.push(addTorus('BellyBand2', 0.628, 0.032, [0, 0, -0.13], goldBright, { majorSeg: 24, minorSeg: 8, smooth: false }));

  // Twin ornate side handles at the shoulders
  items.push(addTorus('HandleR', 0.150, 0.042, [0.48, 0.0, 0.10], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8, smooth: false }));
  items.push(addTorus('HandleL', 0.150, 0.042, [-0.48, 0.0, 0.10], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8, smooth: false }));
  items.push(addSphere('HandleBeadR', 0.068, [0.48, 0.0, 0.255], goldBright, { seg: 14, rings: 8 }));
  items.push(addSphere('HandleBeadL', 0.068, [-0.48, 0.0, 0.255], goldBright, { seg: 14, rings: 8 }));

  // Front filigree leaves flanking a ruby belly jewel
  items.push(makeLeaf('FiligreeR', [0.15, -0.70], [0.44, -0.20], 0.150, 0.070, 0.09, gold, { seg: 12, yOffset: -0.640 }));
  items.push(makeLeaf('FiligreeL', [-0.15, -0.70], [-0.44, -0.20], 0.150, 0.070, -0.09, gold, { seg: 12, yOffset: -0.640 }));
  items.push(makeLeaf('FiligreeLowR', [0.12, -0.82], [0.38, -0.58], 0.115, 0.065, 0.06, goldBright, { seg: 10, yOffset: -0.628 }));
  items.push(makeLeaf('FiligreeLowL', [-0.12, -0.82], [-0.38, -0.58], 0.115, 0.065, -0.06, goldBright, { seg: 10, yOffset: -0.628 }));
  items.push(addTorus('BellyBezel', 0.148, 0.040, [0, -0.660, -0.40], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8, smooth: false }));
  items.push(addIco('BellyRuby', 0.125, [0, -0.682, -0.40], ruby, { sub: 1, scale: [1.0, 0.62, 1.12] }));

  // Gold neck collar and crown stopper
  items.push(makeLathe('NeckCollar', [[0.88, 0.16], [0.92, 0.29], [1.04, 0.29], [1.08, 0.25]], 10, gold, false));
  items.push(addTorus('NeckCollarRim', 0.292, 0.034, [0, 0, 1.045], goldBright, { majorSeg: 22, minorSeg: 8, smooth: false }));
  // Crown band
  items.push(addCyl('CrownBand', 0.315, 0.19, [0, 0, 1.16], gold, { verts: 10 }));
  items.push(addTorus('CrownBandBot', 0.315, 0.032, [0, 0, 1.075], goldBright, { majorSeg: 24, minorSeg: 8, smooth: false }));
  items.push(addTorus('CrownBandTop', 0.315, 0.030, [0, 0, 1.245], goldBright, { majorSeg: 24, minorSeg: 8, smooth: false }));
  // Crown prongs (5 around, gap at front center for the ruby)
  const prongAngles = [-54, -126, 18, 90, 162];
  for (let i = 0; i < prongAngles.length; i++) {
    const a = (prongAngles[i] * Math.PI) / 180;
    const px = Math.cos(a) * 0.255;
    const py = Math.sin(a) * 0.255;
    items.push(addCone('CrownProng' + i, 0.100, 0.028, 0.30, [px, py, 1.37], goldBright, { verts: 6 }));
    items.push(addIco('CrownProngTip' + i, 0.060, [px, py, 1.535], goldBright, { sub: 1 }));
  }
  // Central crown orb finial
  items.push(addSphere('CrownOrb', 0.115, [0, 0, 1.30], gold, { seg: 16, rings: 10 }));
  items.push(addIco('CrownOrbGem', 0.058, [0, -0.100, 1.30], ruby, { sub: 1 }));
  // Front crown ruby in gold bezel
  items.push(addTorus('CrownBezel', 0.142, 0.040, [0, -0.320, 1.16], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8, smooth: false }));
  items.push(addIco('CrownRuby', 0.122, [0, -0.340, 1.16], ruby, { sub: 1, scale: [1.0, 0.68, 1.12] }));
  // Small gold gem studs along crown band
  items.push(addIco('BandStudL', 0.040, [-0.245, -0.180, 1.16], ruby, { sub: 1 }));
  items.push(addIco('BandStudR', 0.040, [0.245, -0.180, 1.16], ruby, { sub: 1 }));

  return items;
}

// ---------------------------------------------------------------------------
// 4. Vulnerary — humble round-bulb clear glass flask with glowing ruby/rose
//    healing potion, big cork stopper, and twine wrap with dangling ends.
// ---------------------------------------------------------------------------

function buildVulnerary() {
  const clearGlass = makeMat('ClearFlaskGlass', { color: [0.66, 0.90, 0.94], transmission: 0.92, roughness: 0.035, ior: 1.45, coat: 1.0 });
  const rubyPotion = makeMat('RubyHealingPotion', { color: [0.27, 0.004, 0.012], roughness: 0.13, transmission: 0.03, ior: 1.38, coat: 0.8, emission: [0.74, 0.008, 0.032], emission_strength: 0.34 });
  const roseSurface = makeMat('RoseMeniscus', { color: [0.60, 0.035, 0.078], roughness: 0.12, coat: 0.8, emission: [0.90, 0.03, 0.075], emission_strength: 0.5 });
  const pinkBubble = makeMat('HealingBubble', { color: [0.82, 0.055, 0.115], roughness: 0.12, coat: 0.8, emission: [0.95, 0.04, 0.10], emission_strength: 0.55 });
  const cork = makeMat('FlaskCork', { color: [0.44, 0.255, 0.105], roughness: 0.86 });
  const corkDark = makeMat('FlaskCorkRidge', { color: [0.30, 0.16, 0.065], roughness: 0.88 });
  const twine = makeMat('FlaskTwine', { color: [0.42, 0.29, 0.13], roughness: 0.86 });
  const twineLight = makeMat('FlaskTwineLight', { color: [0.58, 0.43, 0.21], roughness: 0.84 });
  const parchment = makeMat('ParchmentTag', { color: [0.68, 0.58, 0.37], roughness: 0.82 });
  const waxRed = makeMat('WaxSealRed', { color: [0.48, 0.03, 0.05], roughness: 0.36, coat: 0.45 });

  const items = [];

  // Rich ruby potion bulb: forms the round silhouette of the flask (sides 12 faceted)
  items.push(makeLathe('PotionBulb', [
    [-1.04, 0.0], [-1.00, 0.28], [-0.88, 0.50], [-0.68, 0.65], [-0.42, 0.72],
    [-0.18, 0.70], [0.02, 0.60], [0.06, 0.56], [0.06, 0.0]
  ], 12, rubyPotion, false));
  // Lighter rose meniscus surface so the liquid line reads clearly
  items.push(makeLathe('PotionSurface', [
    [0.050, 0.505], [0.070, 0.520], [0.078, 0.500], [0.078, 0.0]
  ], 12, roseSurface, false));
  items.push(addTorus('MeniscusRim', 0.555, 0.032, [0, 0, 0.050], roseSurface, { majorSeg: 24, minorSeg: 8, smooth: false }));

  // Stylized glowing bubbles half-embedded on the front of the potion bulb
  const R = 0.70;
  const cz = -0.32;
  const bubs = [
    { d: [0.35, -0.85, -0.40], r: 0.068 },
    { d: [-0.40, -0.80, -0.45], r: 0.054 },
    { d: [0.05, -0.99, -0.15], r: 0.046 },
    { d: [-0.20, -0.92, 0.10], r: 0.042 }
  ];
  for (let i = 0; i < bubs.length; i++) {
    const d = bubs[i].d;
    const L = Math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
    const pos = [d[0] / L * R, d[1] / L * (R + 0.005), cz + d[2] / L * R];
    items.push(addSphere('Bubble' + i, bubs[i].r, pos, pinkBubble, { seg: 16, rings: 8 }));
  }

  // Clear glass upper shoulder, neck and flared lip above the liquid line
  items.push(makeLathe('GlassShoulder', [
    [0.030, 0.585], [0.080, 0.545], [0.21, 0.38], [0.33, 0.22],
    [0.39, 0.18], [0.63, 0.18], [0.67, 0.25], [0.74, 0.25], [0.76, 0.21]
  ], 12, clearGlass, false));
  // Thick glass seam ring where shoulder meets liquid
  items.push(addTorus('GlassSeam', 0.590, 0.038, [0, 0, 0.038], clearGlass, { majorSeg: 24, minorSeg: 8, smooth: false }));
  // Glass foot ring at base of flask
  items.push(addTorus('GlassFoot', 0.265, 0.050, [0, 0, -1.005], clearGlass, { majorSeg: 22, minorSeg: 8, smooth: false }));
  // Flared glass lip ring
  items.push(addTorus('GlassLip', 0.25, 0.045, [0, 0, 0.695], clearGlass, { majorSeg: 24, minorSeg: 8, smooth: false }));

  // Big faceted cork stopper
  items.push(makeLathe('Cork', [
    [0.70, 0.0], [0.70, 0.17], [0.78, 0.19], [0.93, 0.22], [1.03, 0.235], [1.07, 0.15], [1.085, 0.0]
  ], 10, cork, false));
  items.push(addTorus('CorkRidge', 0.226, 0.025, [0, 0, 1.00], corkDark, { majorSeg: 20, minorSeg: 6, smooth: false }));

  // Twine wrap around the neck (3 winds) + knot and dangling cord ends
  items.push(addTorus('Twine1', 0.205, 0.030, [0, 0, 0.455], twine, { rot: [0.10, 0.06, 0], majorSeg: 22, minorSeg: 8, smooth: false }));
  items.push(addTorus('Twine2', 0.205, 0.030, [0, 0, 0.515], twineLight, { rot: [-0.08, 0.05, 0], majorSeg: 22, minorSeg: 8, smooth: false }));
  items.push(addTorus('Twine3', 0.205, 0.030, [0, 0, 0.575], twine, { rot: [0.07, -0.06, 0], majorSeg: 22, minorSeg: 8, smooth: false }));
  items.push(addSphere('TwineKnot', 0.075, [0.02, -0.225, 0.515], twineLight, { seg: 16, rings: 8 }));
  items.push(addRod('TwineEndA', [0.00, -0.235, 0.50], [-0.17, -0.39, 0.24], 0.026, twine, { verts: 6 }));
  items.push(addRod('TwineEndB', [0.05, -0.235, 0.50], [0.23, -0.37, 0.21], 0.026, twineLight, { verts: 6 }));
  items.push(addSphere('TwineTipA', 0.034, [-0.175, -0.392, 0.232], twineLight, { seg: 12, rings: 6 }));
  items.push(addSphere('TwineTipB', 0.034, [0.235, -0.372, 0.202], twine, { seg: 12, rings: 6 }));

  // Small parchment tag hanging from the twine (humble handmade charm)
  items.push(addRod('TagString', [0.08, -0.225, 0.49], [0.31, -0.30, 0.30], 0.018, twine, { verts: 6 }));
  items.push(addCube('Tag', [0.20, 0.036, 0.25], [0.34, -0.315, 0.17], parchment, { rot: [0.10, 0.18, -0.32] }));
  items.push(addIco('TagSeal', 0.062, [0.345, -0.345, 0.15], waxRed, { sub: 1, scale: [1.0, 0.55, 1.0] }));

  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'field_tonic', build: buildFieldTonic, out: 'icon_field_tonic.png' },
  { id: 'herb_salve', build: buildHerbSalve, out: 'icon_herb_salve.png' },
  { id: 'royal_elixir', build: buildRoyalElixir, out: 'icon_royal_elixir.png' },
  { id: 'vulnerary', build: buildVulnerary, out: 'icon_vulnerary.png' }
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
  path: '/tmp/baku_qa/sheet_icons_consumables.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_consumables.png', count: rendered.length };
