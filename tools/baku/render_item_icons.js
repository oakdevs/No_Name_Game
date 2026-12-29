import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers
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

// Sculpted stylized flame tongue with wavy lobes, closed bottom, pointed top.
function makeFlame(name, base, height, radius, leanX, leanY, mat, opts) {
  opts = opts || {};
  const sides = opts.sides || 12;
  const seed = opts.seed || 0;
  const ts = [0, 0.12, 0.28, 0.46, 0.64, 0.80, 0.92];
  const prof = [0.78, 0.98, 1.0, 0.82, 0.58, 0.34, 0.14];
  const verts = [];
  const rings = [];
  for (let i = 0; i < ts.length; i++) {
    const t = ts[i];
    const z = base[2] + height * t;
    const cx = base[0] + leanX * Math.pow(t, 1.5);
    const cy = base[1] + leanY * Math.pow(t, 1.5);
    const start = verts.length;
    for (let s = 0; s < sides; s++) {
      const theta = (2 * Math.PI * s) / sides + seed * 0.4;
      const wob = 1 + 0.14 * Math.sin(3 * theta + t * 5.5 + seed);
      const rr = radius * prof[i] * wob;
      const zz = z + 0.025 * Math.cos(2 * theta + seed) * t;
      verts.push([cx + Math.cos(theta) * rr, cy + Math.sin(theta) * rr, zz]);
    }
    rings.push({ start: start, count: sides });
  }
  const topIdx = verts.length;
  verts.push([base[0] + leanX * 1.12, base[1] + leanY * 1.12, base[2] + height]);
  const botIdx = verts.length;
  verts.push([base[0], base[1], base[2] - 0.02]);
  const faces = [];
  for (let i = 0; i < rings.length - 1; i++) {
    const A = rings[i];
    const B = rings[i + 1];
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([A.start + s, A.start + s2, B.start + s2, B.start + s]);
    }
  }
  const last = rings[rings.length - 1];
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([last.start + s, last.start + s2, topIdx]);
  }
  const first = rings[0];
  for (let s = 0; s < sides; s++) {
    const s2 = (s + 1) % sides;
    faces.push([first.start + s2, first.start + s, botIdx]);
  }
  return makeMeshObj(name, verts, faces, mat, opts.smooth || false);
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
// 1. Torch
// ---------------------------------------------------------------------------

function buildTorch() {
  const oak = makeMat('Oak', { color: [0.36, 0.19, 0.075], roughness: 0.66 });
  const oakDark = makeMat('OakDark', { color: [0.22, 0.11, 0.045], roughness: 0.72 });
  const leather = makeMat('Leather', { color: [0.16, 0.065, 0.028], roughness: 0.78 });
  const leatherLight = makeMat('LeatherStrip', { color: [0.30, 0.14, 0.06], roughness: 0.72 });
  const iron = makeMat('WroughtIron', { color: [0.17, 0.18, 0.20], metallic: 0.92, roughness: 0.36 });
  const ironEdge = makeMat('IronEdge', { color: [0.30, 0.31, 0.34], metallic: 0.95, roughness: 0.28 });
  const ember = makeMat('Ember', { color: [0.65, 0.09, 0.005], roughness: 0.7, emission: [1.0, 0.10, 0.005], emission_strength: 0.9 });
  const flameOuter = makeMat('FlameOuter', { color: [0.65, 0.045, 0.002], roughness: 0.42, emission: [1.0, 0.055, 0.002], emission_strength: 0.55 });
  const flameMid = makeMat('FlameMid', { color: [0.95, 0.20, 0.004], roughness: 0.34, emission: [1.0, 0.19, 0.003], emission_strength: 0.85 });
  const flameInner = makeMat('FlameInner', { color: [1.0, 0.52, 0.04], roughness: 0.27, emission: [1.0, 0.46, 0.025], emission_strength: 1.25 });

  const items = [];
  // handle
  items.push(addCyl('Handle', 0.105, 2.12, [0, 0, -0.74], oak, { verts: 10 }));
  // carved oak notches
  items.push(addCyl('Carve1', 0.125, 0.065, [0, 0, -1.56], oakDark, { verts: 10 }));
  items.push(addCyl('Carve2', 0.122, 0.06, [0, 0, -1.34], oakDark, { verts: 10 }));
  items.push(addCyl('Carve3', 0.122, 0.06, [0, 0, -0.17], oakDark, { verts: 10 }));
  // leather grip
  items.push(addCyl('Grip', 0.142, 0.62, [0, 0, -1.02], leather, { verts: 12 }));
  items.push(addTorus('GripWrap1', 0.142, 0.024, [0, 0, -0.84], leatherLight, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GripWrap2', 0.142, 0.024, [0, 0, -1.02], leatherLight, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GripWrap3', 0.142, 0.024, [0, 0, -1.20], leatherLight, { majorSeg: 20, minorSeg: 8 }));
  // iron rings
  items.push(addCyl('IronRing1', 0.135, 0.085, [0, 0, -0.24], ironEdge, { verts: 12 }));
  items.push(addCyl('IronRing2', 0.135, 0.085, [0, 0, 0.02], ironEdge, { verts: 12 }));
  items.push(addCyl('IronRing3', 0.13, 0.07, [0, 0, -1.64], ironEdge, { verts: 12 }));
  // brazier base collar
  items.push(addCone('BrazierCollar', 0.115, 0.30, 0.26, [0, 0, 0.46], iron, { verts: 12 }));
  items.push(addTorus('CollarRim', 0.295, 0.045, [0, 0, 0.58], ironEdge, { majorSeg: 24, minorSeg: 8 }));
  // flared basket
  items.push(addCone('Basket', 0.245, 0.50, 0.48, [0, 0, 0.84], iron, { verts: 12 }));
  items.push(addTorus('BasketRim', 0.495, 0.058, [0, 0, 1.07], ironEdge, { majorSeg: 28, minorSeg: 10 }));
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2 + 0.39;
    const bx = Math.cos(a) * 0.25;
    const by = Math.sin(a) * 0.25;
    const tx = Math.cos(a) * 0.49;
    const ty = Math.sin(a) * 0.49;
    items.push(addRod('BasketSlat' + i, [bx, by, 0.61], [tx, ty, 1.06], 0.03, ironEdge, { verts: 6 }));
  }
  // glowing ember bed
  items.push(addCyl('Embers', 0.405, 0.05, [0, 0, 1.065], ember, { verts: 12 }));

  // sculpted multi-layered flame
  items.push(makeFlame('FlameBack', [0.02, 0.16, 1.04], 0.58, 0.17, 0.02, 0.06, flameOuter, { sides: 10, seed: 2.4 }));
  items.push(makeFlame('FlameSideL', [-0.175, 0.02, 1.04], 0.62, 0.165, -0.08, 0.0, flameMid, { sides: 10, seed: 1.3 }));
  items.push(makeFlame('FlameSideR', [0.175, -0.02, 1.04], 0.68, 0.17, 0.09, -0.02, flameMid, { sides: 10, seed: 3.1 }));
  items.push(makeFlame('FlameOuter', [0.01, 0.0, 1.03], 1.02, 0.285, 0.06, 0.025, flameOuter, { sides: 12, seed: 0.4 }));
  items.push(makeFlame('FlameMid', [0.015, 0.015, 1.04], 0.78, 0.195, 0.05, 0.015, flameMid, { sides: 12, seed: 1.0 }));
  items.push(makeFlame('FlameInner', [0.0, 0.03, 1.05], 0.52, 0.115, 0.03, 0.01, flameInner, { sides: 10, seed: 0.7 }));
  return items;
}

// ---------------------------------------------------------------------------
// 2. Antidote
// ---------------------------------------------------------------------------

function buildAntidote() {
  const glass = makeMat('EmeraldGlass', { color: [0.02, 0.30, 0.13], transmission: 0.35, roughness: 0.10, ior: 1.46, coat: 0.9 });
  const elixir = makeMat('HerbalElixir', { color: [0.02, 0.58, 0.16], roughness: 0.18, transmission: 0.10, emission: [0.03, 0.75, 0.16], emission_strength: 2.2 });
  const bubble = makeMat('ElixirBubble', { color: [0.20, 0.95, 0.42], roughness: 0.12, emission: [0.22, 0.95, 0.44], emission_strength: 3.0 });
  const silver = makeMat('Silver', { color: [0.78, 0.82, 0.86], metallic: 1.0, roughness: 0.18 });
  const gold = makeMat('LeafGold', { color: [1.0, 0.76, 0.25], metallic: 1.0, roughness: 0.2 });
  const cork = makeMat('Cork', { color: [0.55, 0.35, 0.17], roughness: 0.86 });

  const items = [];
  const glassProfile = [
    [-1.28, 0.0], [-1.18, 0.30], [-0.96, 0.53], [-0.54, 0.66],
    [-0.10, 0.62], [0.15, 0.45], [0.30, 0.24], [0.42, 0.18],
    [0.60, 0.18], [0.64, 0.25], [0.69, 0.25]
  ];
  items.push(makeLathe('GlassFlask', glassProfile, 8, glass, false));
  const liquidProfile = [
    [-1.10, 0.0], [-1.03, 0.25], [-0.86, 0.44], [-0.52, 0.55],
    [-0.13, 0.51], [0.05, 0.35], [0.15, 0.15], [0.18, 0.0]
  ];
  items.push(makeLathe('Elixir', liquidProfile, 8, elixir, false));
  // tiny bubbling motes inside
  items.push(addSphere('Bubble1', 0.075, [-0.14, -0.18, -0.72], bubble, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble2', 0.052, [0.20, -0.10, -0.40], bubble, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble3', 0.040, [0.05, 0.20, -0.86], bubble, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble4', 0.035, [-0.22, 0.12, -0.30], bubble, { seg: 16, rings: 8 }));

  // silver neck collar
  items.push(addCyl('NeckCollar', 0.245, 0.115, [0, 0, 0.50], silver, { verts: 8 }));
  items.push(addTorus('CollarRing1', 0.235, 0.032, [0, 0, 0.445], silver, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('CollarRing2', 0.235, 0.030, [0, 0, 0.56], silver, { majorSeg: 24, minorSeg: 8 }));
  // cork stopper
  items.push(addCone('Cork', 0.155, 0.20, 0.32, [0, 0, 0.80], cork, { verts: 10 }));
  items.push(addTorus('CorkRidge', 0.20, 0.022, [0, 0, 0.93], cork, { majorSeg: 20, minorSeg: 8 }));
  // leaf emblem on collar front
  const leafMat = gold;
  items.push(makeLeaf('EmblemLeafA', [-0.09, 0.43], [0.13, 0.60], 0.125, 0.060, 0.025, leafMat, { seg: 10, yOffset: -0.292 }));
  items.push(makeLeaf('EmblemLeafB', [0.12, 0.42], [-0.07, 0.57], 0.100, 0.055, -0.020, leafMat, { seg: 10, yOffset: -0.298 }));
  items.push(addSphere('EmblemGem', 0.048, [0.02, -0.325, 0.50], bubble, { seg: 16, rings: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 3. Horseslayer
// ---------------------------------------------------------------------------

function buildHorseslayer() {
  const wood = makeMat('DarkWood', { color: [0.19, 0.10, 0.05], roughness: 0.62 });
  const leather = makeMat('GripLeather', { color: [0.14, 0.06, 0.03], roughness: 0.78 });
  const brass = makeMat('GildedBrass', { color: [0.95, 0.68, 0.22], metallic: 1.0, roughness: 0.22 });
  const steel = makeMat('SilverSteel', { color: [0.74, 0.80, 0.86], metallic: 1.0, roughness: 0.20 });
  const steelDark = makeMat('SteelShade', { color: [0.45, 0.50, 0.56], metallic: 1.0, roughness: 0.28 });

  const items = [];
  // haft
  items.push(addCyl('Haft', 0.082, 2.74, [0, 0, -0.44], wood, { verts: 10 }));
  items.push(addCone('ButtCap', 0.13, 0.045, 0.19, [0, 0, -1.86], steelDark, { verts: 10 }));
  items.push(addTorus('ButtRing', 0.103, 0.026, [0, 0, -1.74], brass, { majorSeg: 20, minorSeg: 8 }));
  // leather grip bands
  items.push(addCyl('HaftGrip', 0.102, 0.52, [0, 0, -0.62], leather, { verts: 10 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('HaftWrap' + i, 0.102, 0.020, [0, 0, -0.81 + i * 0.13], brass, { majorSeg: 18, minorSeg: 8 }));
  }
  items.push(addTorus('HaftBand', 0.098, 0.026, [0, 0, 0.22], brass, { majorSeg: 20, minorSeg: 8 }));
  // gilded socket collar
  items.push(makeLathe('Socket', [[0.82, 0.095], [0.88, 0.175], [1.02, 0.165], [1.09, 0.105]], 8, brass, false));
  items.push(addTorus('SocketRing1', 0.172, 0.035, [0, 0, 0.905], brass, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('SocketRing2', 0.158, 0.026, [0, 0, 1.035], brass, { majorSeg: 24, minorSeg: 8 }));
  // broad beveled leaf spearhead
  items.push(makeBlade('Spearhead', [
    { x: 0.0, z: 1.07, hw: 0.09, t: 0.030 },
    { x: 0.0, z: 1.24, hw: 0.30, t: 0.058 },
    { x: 0.0, z: 1.44, hw: 0.37, t: 0.062 },
    { x: 0.0, z: 1.66, hw: 0.29, t: 0.052 },
    { x: 0.0, z: 1.86, hw: 0.17, t: 0.038 },
    { x: 0.0, z: 2.04, hw: 0.004, t: 0.008 }
  ], steel));
  // central steel bevel ridge accent
  items.push(makeBlade('SpearRidge', [
    { x: 0.0, z: 1.12, hw: 0.022, t: 0.078 },
    { x: 0.0, z: 1.38, hw: 0.026, t: 0.084 },
    { x: 0.0, z: 1.72, hw: 0.018, t: 0.060 },
    { x: 0.0, z: 1.96, hw: 0.003, t: 0.012 }
  ], steelDark));
  // twin curved side lugs / wings
  items.push(makeLeaf('LugRight', [0.11, 1.00], [0.62, 1.50], 0.24, 0.070, 0.12, steel, { seg: 12 }));
  items.push(makeLeaf('LugLeft', [-0.11, 1.00], [-0.62, 1.50], 0.24, 0.070, -0.12, steel, { seg: 12 }));
  items.push(makeLeaf('LugRightInset', [0.13, 1.01], [0.53, 1.40], 0.09, 0.078, 0.09, steelDark, { seg: 10 }));
  items.push(makeLeaf('LugLeftInset', [-0.13, 1.01], [-0.53, 1.40], 0.09, 0.078, -0.09, steelDark, { seg: 10 }));
  // decorative brass rivets on lugs
  items.push(addSphere('RivetR', 0.040, [0.28, -0.050, 1.14], brass, { seg: 16, rings: 8 }));
  items.push(addSphere('RivetL', 0.040, [-0.28, -0.050, 1.14], brass, { seg: 16, rings: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 4. Venom Blade
// ---------------------------------------------------------------------------

function buildVenomBlade() {
  const gunmetal = makeMat('DarkGunmetal', { color: [0.13, 0.16, 0.20], metallic: 0.92, roughness: 0.29 });
  const gunmetalEdge = makeMat('BladeBevel', { color: [0.32, 0.37, 0.44], metallic: 0.95, roughness: 0.22 });
  const bronze = makeMat('Bronze', { color: [0.62, 0.38, 0.13], metallic: 1.0, roughness: 0.26 });
  const bronzeBright = makeMat('BronzeBright', { color: [0.85, 0.56, 0.20], metallic: 1.0, roughness: 0.20 });
  const leather = makeMat('GripLeather', { color: [0.13, 0.055, 0.03], roughness: 0.78 });
  const leatherBand = makeMat('GripBand', { color: [0.26, 0.12, 0.055], roughness: 0.70 });
  const venom = makeMat('VenomEdge', { color: [0.04, 0.55, 0.16], metallic: 0.40, roughness: 0.20, emission: [0.05, 0.85, 0.20], emission_strength: 2.2 });
  const dropMat = makeMat('VenomDrop', { color: [0.015, 0.46, 0.075], roughness: 0.06, transmission: 0.10, coat: 1.0, emission: [0.02, 0.62, 0.075], emission_strength: 0.75 });

  const items = [];
  // blade stations (curved broad falchion)
  const bladeStations = [
    { x: 0.00, z: 0.20, hw: 0.125, t: 0.040 },
    { x: 0.012, z: 0.44, hw: 0.185, t: 0.050 },
    { x: 0.065, z: 0.74, hw: 0.240, t: 0.056 },
    { x: 0.155, z: 1.06, hw: 0.280, t: 0.052 },
    { x: 0.270, z: 1.38, hw: 0.300, t: 0.046 },
    { x: 0.405, z: 1.68, hw: 0.255, t: 0.038 },
    { x: 0.505, z: 1.90, hw: 0.150, t: 0.026 },
    { x: 0.560, z: 2.06, hw: 0.004, t: 0.006 }
  ];
  items.push(makeBlade('Falchion', bladeStations, gunmetal));
  // bright inner bevel highlight strip along the body bevel
  const bevelStations = bladeStations.map(function (s) {
    return { x: s.x + s.hw * 0.32, z: s.z, hw: Math.max(0.010, s.hw * 0.34), t: s.t + 0.014 };
  });
  items.push(makeBlade('BladeBevel', bevelStations, gunmetalEdge));
  // (thin highlight along back edge)
  const spineStations = bladeStations.map(function (s) {
    return { x: s.x - s.hw * 0.83, z: s.z, hw: Math.max(0.008, s.hw * 0.15), t: s.t + 0.008 };
  });
  items.push(makeBlade('BladeSpine', spineStations, gunmetalEdge));
  // poison edge strip along convex cutting edge
  const venomStations = bladeStations.map(function (s) {
    return { x: s.x + s.hw * 0.90, z: s.z + 0.005, hw: Math.max(0.010, s.hw * 0.115), t: s.t + 0.010 };
  });
  items.push(makeBlade('VenomEdge', venomStations, venom));

  // venom droplets along blade edge
  const drops = [
    [0.255, -0.015, 1.04, 0.058],
    [0.392, -0.015, 1.36, 0.075],
    [0.548, -0.015, 1.63, 0.064],
    [0.610, -0.010, 1.84, 0.048],
    [0.605, 0.000, 2.035, 0.042],
    [0.470, 0.055, 1.50, 0.040]
  ];
  for (let i = 0; i < drops.length; i++) {
    const d = drops[i];
    items.push(addSphere('VenomDrop' + i, d[3], [d[0], d[1], d[2]], dropMat, { seg: 18, rings: 10 }));
  }
  // droplet trail spheres smaller
  items.push(addSphere('VenomSpeck1', 0.028, [0.70, -0.01, 1.72], dropMat, { seg: 14, rings: 8 }));
  items.push(addSphere('VenomSpeck2', 0.024, [0.56, 0.06, 1.24], dropMat, { seg: 14, rings: 8 }));

  // bronze crossguard
  items.push(addCube('GuardBlock', [0.30, 0.17, 0.17], [0, 0, 0.10], bronze));
  items.push(addRod('Quillon', [-0.47, 0, 0.10], [0.47, 0, 0.10], 0.070, bronze, { verts: 10 }));
  items.push(addSphere('QuillonCapL', 0.095, [-0.49, 0, 0.10], bronzeBright, { seg: 20, rings: 10 }));
  items.push(addSphere('QuillonCapR', 0.095, [0.49, 0, 0.10], bronzeBright, { seg: 20, rings: 10 }));
  items.push(addCone('QuillonSpikeL', 0.055, 0.012, 0.24, [-0.60, 0, 0.19], bronzeBright, { verts: 8, rotQuat: new Vector([-0.55, 0, 0.84]).to_track_quat('Z', 'Y') }));
  items.push(addCone('QuillonSpikeR', 0.055, 0.012, 0.24, [0.60, 0, 0.19], bronzeBright, { verts: 8, rotQuat: new Vector([0.55, 0, 0.84]).to_track_quat('Z', 'Y') }));
  items.push(addTorus('GuardRing', 0.115, 0.030, [0, 0, 0.185], bronzeBright, { majorSeg: 24, minorSeg: 8 }));

  // leather-wrapped grip
  items.push(addCyl('Grip', 0.092, 0.86, [0, 0, -0.37], leather, { verts: 12 }));
  for (let i = 0; i < 6; i++) {
    items.push(addTorus('GripWrap' + i, 0.093, 0.022, [0, 0, -0.74 + i * 0.135], leatherBand, { majorSeg: 20, minorSeg: 8 }));
  }
  // pommel with emerald gem
  items.push(addIco('Pommel', 0.145, [0, 0, -0.92], gunmetal, { sub: 1, scale: [1.0, 1.0, 1.15] }));
  items.push(addTorus('PommelRing', 0.125, 0.030, [0, 0, -0.82], bronzeBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addSphere('PommelGem', 0.080, [0, 0, -1.075], dropMat, { seg: 18, rings: 10 }));
  return items;
}

// ---------------------------------------------------------------------------
// 5. Heal Staff
// ---------------------------------------------------------------------------

function buildHealStaff() {
  const ivoryWood = makeMat('IvoryWood', { color: [0.78, 0.65, 0.43], roughness: 0.44, coat: 0.25 });
  const gold = makeMat('SunGold', { color: [1.0, 0.72, 0.24], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('SunGoldBright', { color: [1.0, 0.82, 0.38], metallic: 1.0, roughness: 0.17 });
  const amber = makeMat('HealingCrystal', { color: [0.92, 0.32, 0.015], metallic: 0.15, roughness: 0.12, coat: 0.8, emission: [1.0, 0.28, 0.005], emission_strength: 0.75 });
  const amberCore = makeMat('HealingCore', { color: [1.0, 0.60, 0.10], roughness: 0.2, emission: [1.0, 0.52, 0.06], emission_strength: 1.25 });

  const items = [];
  // shaft
  items.push(addCyl('Shaft', 0.075, 2.36, [0, 0, -0.63], ivoryWood, { verts: 10 }));
  items.push(addCone('StaffFerrule', 0.105, 0.055, 0.16, [0, 0, -1.86], gold, { verts: 10 }));
  // gold bands along shaft
  for (let i = 0; i < 4; i++) {
    items.push(addCyl('ShaftBand' + i, 0.095, 0.075, [0, 0, -1.42 + i * 0.62], gold, { verts: 10 }));
  }
  // finial base collar
  items.push(makeLathe('FinialCollar', [[0.42, 0.085], [0.50, 0.155], [0.66, 0.125], [0.74, 0.085]], 8, gold, false));
  items.push(addTorus('CollarTorus', 0.15, 0.035, [0, 0, 0.52], goldBright, { majorSeg: 24, minorSeg: 8 }));

  // sun ring lying in XZ plane
  const ringZ = 1.13;
  items.push(addTorus('SunRing', 0.37, 0.062, [0, 0, ringZ], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 32, minorSeg: 10 }));
  items.push(addTorus('SunRingInner', 0.255, 0.022, [0, 0, ringZ], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 8 }));
  // small sun ray spikes around upper arc of ring
  items.push(makeLeaf('SunRayTop', [0, 1.52], [0, 1.83], 0.125, 0.045, 0.0, goldBright, { seg: 8 }));
  items.push(makeLeaf('SunRayTopL', [-0.26, 1.45], [-0.43, 1.72], 0.095, 0.040, 0.03, goldBright, { seg: 8 }));
  items.push(makeLeaf('SunRayTopR', [0.26, 1.45], [0.43, 1.72], 0.095, 0.040, -0.03, goldBright, { seg: 8 }));
  items.push(makeLeaf('SunRaySideR', [0.39, 1.24], [0.67, 1.32], 0.085, 0.040, -0.03, goldBright, { seg: 8 }));
  items.push(makeLeaf('SunRaySideL', [-0.39, 1.24], [-0.67, 1.32], 0.085, 0.040, 0.03, goldBright, { seg: 8 }));

  // glowing amber crystal inside ring (faceted bipyramid)
  items.push(makeLathe('HealingCrystal', [
    [0.76, 0.0], [0.90, 0.145], [1.09, 0.195], [1.28, 0.145], [1.48, 0.0]
  ], 8, amber, false));
  items.push(makeLathe('HealingCore', [
    [0.88, 0.0], [0.99, 0.070], [1.12, 0.095], [1.27, 0.065], [1.38, 0.0]
  ], 6, amberCore, false));

  // golden winged feathers
  const wings = [
    { p0: [0.30, 1.05], p1: [1.04, 1.54], width: 0.22, bend: 0.10 },
    { p0: [0.31, 0.94], p1: [1.10, 1.19], width: 0.21, bend: 0.12 },
    { p0: [0.27, 0.82], p1: [0.94, 0.84], width: 0.17, bend: 0.10 },
    { p0: [0.20, 1.16], p1: [0.78, 1.79], width: 0.155, bend: 0.09 }
  ];
  for (let i = 0; i < wings.length; i++) {
    const w = wings[i];
    items.push(makeLeaf('WingR' + i, w.p0, w.p1, w.width, 0.055, w.bend, i === 3 ? goldBright : gold, { seg: 12 }));
    items.push(makeLeaf('WingL' + i, [-w.p0[0], w.p0[1]], [-w.p1[0], w.p1[1]], w.width, 0.055, -w.bend, i === 3 ? goldBright : gold, { seg: 12 }));
  }
  // small gold hub jewel at ring bottom
  items.push(addSphere('FinialJewel', 0.10, [0, 0, 0.76], amber, { seg: 20, rings: 10 }));
  items.push(addTorus('JewelRing', 0.11, 0.03, [0, 0, 0.76], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 6. Mend Staff
// ---------------------------------------------------------------------------

function buildMendStaff() {
  const darkIvory = makeMat('PolishedDarkIvory', { color: [0.74, 0.71, 0.62], roughness: 0.18, coat: 0.6 });
  const gold = makeMat('RoyalGold', { color: [1.0, 0.76, 0.28], metallic: 1.0, roughness: 0.19 });
  const goldBright = makeMat('RoyalGoldBright', { color: [1.0, 0.86, 0.45], metallic: 1.0, roughness: 0.15 });
  const sapphire = makeMat('SapphireCore', { color: [0.015, 0.08, 0.68], roughness: 0.06, coat: 1.0, emission: [0.025, 0.11, 0.90], emission_strength: 0.65 });
  const goldCore = makeMat('RadiantCenter', { color: [0.98, 0.58, 0.12], roughness: 0.18, emission: [1.0, 0.50, 0.06], emission_strength: 1.25 });

  const items = [];
  // shaft
  items.push(addCyl('Shaft', 0.086, 2.24, [0, 0, -0.68], darkIvory, { verts: 10 }));
  items.push(addCone('StaffFerrule', 0.12, 0.06, 0.18, [0, 0, -1.86], gold, { verts: 10 }));
  for (let i = 0; i < 5; i++) {
    items.push(addCyl('ShaftBand' + i, 0.105, 0.070, [0, 0, -1.46 + i * 0.46], gold, { verts: 10 }));
  }
  // ornate collar
  items.push(makeLathe('Collar', [[0.30, 0.09], [0.38, 0.18], [0.52, 0.16], [0.60, 0.095]], 8, gold, false));
  items.push(addTorus('CollarRingTop', 0.18, 0.032, [0, 0, 0.38], goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('CollarRingBot', 0.17, 0.028, [0, 0, 0.30], goldBright, { majorSeg: 24, minorSeg: 8 }));

  const cz = 1.14;
  // core orb (sapphire with radiant gold center)
  items.push(addSphere('CoreOrb', 0.295, [0, 0, cz], sapphire, { seg: 32, rings: 16 }));
  items.push(addSphere('CoreCenter', 0.155, [0, 0, cz], goldCore, { seg: 24, rings: 12 }));
  // tilted armillary ring around orb
  items.push(addTorus('ArmillaryRing', 0.335, 0.026, [0, 0, cz], goldBright, { rot: [1.20, 0.35, 0.25], majorSeg: 30, minorSeg: 8 }));

  // twin halo crescents above and below orb
  items.push(makeCrescent('CrescentLower', 0, cz, 0.56, 0.125, 202, 338, 0.072, gold, { seg: 28 }));
  items.push(makeCrescent('CrescentUpper', 0, cz, 0.60, 0.115, 24, 156, 0.068, goldBright, { seg: 28 }));
  // small sapphire finial gem at top
  items.push(addSphere('TopGem', 0.085, [0, 0, 1.86], sapphire, { seg: 20, rings: 10 }));
  items.push(addTorus('TopGemRing', 0.095, 0.025, [0, 0, 1.86], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8 }));

  // filigree wings (4 feathers per side)
  const wings = [
    { p0: [0.30, 1.22], p1: [1.16, 1.78], width: 0.20, bend: 0.11 },
    { p0: [0.35, 1.08], p1: [1.30, 1.44], width: 0.21, bend: 0.13 },
    { p0: [0.35, 0.95], p1: [1.22, 1.06], width: 0.19, bend: 0.12 },
    { p0: [0.28, 0.83], p1: [0.98, 0.68], width: 0.16, bend: 0.09 }
  ];
  for (let i = 0; i < wings.length; i++) {
    const w = wings[i];
    items.push(makeLeaf('FiligreeR' + i, w.p0, w.p1, w.width, 0.060, w.bend, i < 2 ? goldBright : gold, { seg: 14 }));
    items.push(makeLeaf('FiligreeL' + i, [-w.p0[0], w.p0[1]], [-w.p1[0], w.p1[1]], w.width, 0.060, -w.bend, i < 2 ? goldBright : gold, { seg: 14 }));
  }
  // scroll curls near hub
  items.push(addTorus('ScrollR', 0.115, 0.032, [0.43, 0, 0.96], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('ScrollL', 0.115, 0.032, [-0.43, 0, 0.96], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// 7. Ward Tonic
// ---------------------------------------------------------------------------

function buildWardTonic() {
  const crystal = makeMat('RoyalBlueCrystal', { color: [0.03, 0.12, 0.62], transmission: 0.32, roughness: 0.08, ior: 1.48, coat: 0.9 });
  const azure = makeMat('AzureElixir', { color: [0.03, 0.28, 0.95], roughness: 0.14, transmission: 0.10, emission: [0.04, 0.30, 1.0], emission_strength: 2.2 });
  const gold = makeMat('CageGold', { color: [1.0, 0.70, 0.20], metallic: 0.85, roughness: 0.26, coat: 0.3 });
  const goldBright = makeMat('StopperGold', { color: [1.0, 0.78, 0.30], metallic: 0.85, roughness: 0.24, coat: 0.4 });
  const sapphireGem = makeMat('WardGem', { color: [0.12, 0.45, 1.0], roughness: 0.08, emission: [0.12, 0.45, 1.0], emission_strength: 3.0 });

  const items = [];
  // outer octagonal crystal vial
  items.push(makeLathe('CrystalVial', [
    [-1.20, 0.0], [-1.05, 0.30], [-0.82, 0.47], [0.24, 0.47],
    [0.44, 0.32], [0.58, 0.17], [0.68, 0.17]
  ], 8, crystal, false));
  // glowing azure elixir inside
  items.push(makeLathe('AzureElixir', [
    [-1.09, 0.0], [-0.97, 0.26], [-0.78, 0.40], [0.17, 0.40],
    [0.33, 0.27], [0.44, 0.12], [0.46, 0.0]
  ], 8, azure, false));
  // glowing bubbles inside
  items.push(addSphere('Bubble1', 0.065, [-0.12, -0.16, -0.55], sapphireGem, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble2', 0.048, [0.16, -0.14, -0.20], sapphireGem, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble3', 0.040, [0.04, 0.18, -0.72], sapphireGem, { seg: 16, rings: 8 }));

  // bottom gold cap
  items.push(makeLathe('BaseCap', [[-1.38, 0.0], [-1.25, 0.17], [-1.13, 0.24], [-1.06, 0.20]], 8, gold, false));
  // protective cage horizontal bands
  const bandZ = [-0.66, -0.16, 0.19];
  for (let i = 0; i < bandZ.length; i++) {
    items.push(addCyl('CageBand' + i, 0.505, 0.085, [0, 0, bandZ[i]], gold, { verts: 8 }));
  }
  // vertical cage ribs at four octagon corners
  for (let i = 0; i < 4; i++) {
    const a = (i * Math.PI) / 2;
    const x = Math.cos(a) * 0.485;
    const y = Math.sin(a) * 0.485;
    items.push(addRod('CageRib' + i, [x, y, -0.82], [x, y, 0.25], 0.045, goldBright, { verts: 8 }));
  }
  // neck collar
  items.push(addCyl('NeckCollar', 0.225, 0.15, [0, 0, 0.63], gold, { verts: 8 }));
  items.push(addTorus('NeckRing', 0.225, 0.038, [0, 0, 0.71], goldBright, { majorSeg: 24, minorSeg: 8 }));
  // faceted gold stopper
  items.push(makeLathe('GoldStopper', [
    [0.73, 0.18], [0.80, 0.285], [1.03, 0.285], [1.16, 0.165], [1.25, 0.0]
  ], 8, goldBright, false));
  // small wax-seal sapphire gem on stopper front
  items.push(addSphere('SealGem', 0.060, [0, -0.275, 0.91], sapphireGem, { seg: 18, rings: 10 }));
  items.push(addTorus('SealGemRing', 0.068, 0.020, [0, -0.268, 0.91], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 18, minorSeg: 8 }));
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'torch', build: buildTorch, out: 'icon_torch.png' },
  { id: 'antidote', build: buildAntidote, out: 'icon_antidote.png' },
  { id: 'horseslayer', build: buildHorseslayer, out: 'icon_horseslayer.png' },
  { id: 'venom_blade', build: buildVenomBlade, out: 'icon_venom_blade.png' },
  { id: 'heal_staff', build: buildHealStaff, out: 'icon_heal_staff.png' },
  { id: 'mend_staff', build: buildMendStaff, out: 'icon_mend_staff.png' },
  { id: 'ward_tonic', build: buildWardTonic, out: 'icon_ward_tonic.png' }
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
  path: '/tmp/baku_qa/sheet_icons.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons.png', count: rendered.length };
