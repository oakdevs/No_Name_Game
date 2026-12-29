// Baku item icon generator — "heavy" weapons group (swords + axes).
// Renders 7 transparent 256x256 RGBA icons into assets/icons/ and builds
// /tmp/baku_qa/sheet_icons_heavy.png.
//
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-heavy script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_icons_heavy.js

import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared pattern from render_item_icons.js)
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

// ---------------------------------------------------------------------------
// Extruded faceted plate helper (for axe heads / blade bevels) in XZ plane.
// pts: [[x, z], ...] simple polygon (auto-oriented CCW), thickness along Y.
// ---------------------------------------------------------------------------

function polyArea(pts) {
  let a = 0;
  for (let i = 0; i < pts.length; i++) {
    const p = pts[i];
    const q = pts[(i + 1) % pts.length];
    a += p[0] * q[1] - q[0] * p[1];
  }
  return a / 2;
}

function pointInTri(p, a, b, c) {
  const d1 = (p[0] - b[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (p[1] - b[1]);
  const d2 = (p[0] - c[0]) * (b[1] - c[1]) - (b[0] - c[0]) * (p[1] - c[1]);
  const d3 = (p[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (p[1] - a[1]);
  const hasNeg = (d1 < 0) || (d2 < 0) || (d3 < 0);
  const hasPos = (d1 > 0) || (d2 > 0) || (d3 > 0);
  return !(hasNeg && hasPos);
}

function triangulatePoly(pts) {
  const n = pts.length;
  const idx = [];
  for (let i = 0; i < n; i++) idx.push(i);
  const tris = [];
  let guard = 0;
  while (idx.length > 3 && guard < 2000) {
    guard++;
    let clipped = false;
    for (let i = 0; i < idx.length; i++) {
      const ia = idx[(i + idx.length - 1) % idx.length];
      const ib = idx[i];
      const ic = idx[(i + 1) % idx.length];
      const a = pts[ia];
      const b = pts[ib];
      const c = pts[ic];
      const cross = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
      if (cross <= 1e-9) continue;
      let contains = false;
      for (let j = 0; j < idx.length; j++) {
        const ip = idx[j];
        if (ip === ia || ip === ib || ip === ic) continue;
        if (pointInTri(pts[ip], a, b, c)) { contains = true; break; }
      }
      if (contains) continue;
      tris.push([ia, ib, ic]);
      idx.splice(i, 1);
      clipped = true;
      break;
    }
    if (!clipped) break;
  }
  if (idx.length === 3) {
    tris.push([idx[0], idx[1], idx[2]]);
  } else if (idx.length > 3) {
    for (let i = 1; i < idx.length - 1; i++) tris.push([idx[0], idx[i], idx[i + 1]]);
  }
  return tris;
}

function makePlateXZ(name, pts, yCenter, thickness, mat) {
  const p = pts.map(function (q) { return [q[0], q[1]]; });
  if (polyArea(p) < 0) p.reverse();
  const n = p.length;
  const yf = yCenter - thickness * 0.5;
  const yb = yCenter + thickness * 0.5;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([p[i][0], yf, p[i][1]]);
  for (let i = 0; i < n; i++) verts.push([p[i][0], yb, p[i][1]]);
  const tris = triangulatePoly(p);
  const faces = [];
  for (let i = 0; i < tris.length; i++) {
    const t = tris[i];
    faces.push([t[0], t[1], t[2]]);
    faces.push([n + t[0], n + t[2], n + t[1]]);
  }
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    faces.push([i, n + i, n + j, j]);
  }
  return makeMeshObj(name, verts, faces, mat, false);
}

// ---------------------------------------------------------------------------
// Shared studio setup and camera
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
// 1. Oathkeeper Blade — regal gold/white ceremonial sword with cyan gem accents
// ---------------------------------------------------------------------------

function buildOathkeeperBlade() {
  const ivoryBlade = makeMat('OathIvorySteel', { color: [0.82, 0.84, 0.87], metallic: 0.85, roughness: 0.17 });
  const gold = makeMat('OathGold', { color: [1.0, 0.72, 0.24], metallic: 1.0, roughness: 0.20 });
  const goldBright = makeMat('OathGoldBright', { color: [1.0, 0.84, 0.42], metallic: 1.0, roughness: 0.15 });
  const tealGem = makeMat('OathTealGem', { color: [0.03, 0.55, 0.50], roughness: 0.07, coat: 1.0, emission: [0.05, 0.72, 0.64], emission_strength: 1.15 });
  const ivoryGrip = makeMat('OathIvoryGrip', { color: [0.78, 0.74, 0.64], roughness: 0.48, coat: 0.25 });

  const items = [];

  const bladeStations = [
    { x: 0.0, z: 0.24, hw: 0.155, t: 0.045 },
    { x: 0.0, z: 0.52, hw: 0.205, t: 0.058 },
    { x: 0.0, z: 1.10, hw: 0.185, t: 0.052 },
    { x: 0.0, z: 1.72, hw: 0.158, t: 0.044 },
    { x: 0.0, z: 2.16, hw: 0.108, t: 0.030 },
    { x: 0.0, z: 2.44, hw: 0.004, t: 0.006 }
  ];
  items.push(makeBlade('OathBlade', bladeStations, ivoryBlade));

  // Regal gold spine along the back edge
  const spineStations = bladeStations.map(function (s) {
    return { x: s.x - s.hw * 0.86, z: s.z, hw: Math.max(0.008, s.hw * 0.14), t: s.t + 0.012 };
  });
  items.push(makeBlade('OathSpine', spineStations, gold));

  // Gold central fuller ridge with pointed end
  items.push(makeBlade('OathFuller', [
    { x: 0.0, z: 0.42, hw: 0.040, t: 0.070 },
    { x: 0.0, z: 0.62, hw: 0.052, t: 0.078 },
    { x: 0.0, z: 1.10, hw: 0.050, t: 0.070 },
    { x: 0.0, z: 1.70, hw: 0.040, t: 0.060 },
    { x: 0.0, z: 2.00, hw: 0.006, t: 0.040 }
  ], gold));

  // Gold ricasso collar at blade base
  items.push(makeBlade('OathRicasso', [
    { x: 0.0, z: 0.20, hw: 0.170, t: 0.060 },
    { x: 0.0, z: 0.32, hw: 0.195, t: 0.068 },
    { x: 0.0, z: 0.44, hw: 0.175, t: 0.060 }
  ], gold));
  // Jeweled octagonal boss on the ricasso face
  items.push(addCyl('RicassoBoss', 0.072, 0.06, [0, -0.065, 0.58], goldBright, { verts: 8, rot: [Math.PI / 2, 0, 0] }));
  items.push(addSphere('RicassoGem', 0.045, [0, -0.11, 0.58], tealGem, { seg: 16, rings: 8 }));

  // Ornate winged crossguard
  items.push(addCyl('GuardHub', 0.14, 0.17, [0, 0, 0.20], gold, { verts: 8, rot: [Math.PI / 2, 0, 0] }));
  items.push(addCyl('GuardHubFront', 0.105, 0.195, [0, 0, 0.20], goldBright, { verts: 8, rot: [Math.PI / 2, 0, 0] }));
  items.push(addSphere('GuardGem', 0.082, [0, -0.108, 0.20], tealGem, { seg: 18, rings: 10 }));
  items.push(addTorus('GuardGemBezel', 0.094, 0.026, [0, -0.115, 0.20], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  items.push(makeLeaf('WingR', [0.08, 0.20], [0.70, 0.36], 0.22, 0.095, 0.09, gold, { seg: 12 }));
  items.push(makeLeaf('WingL', [-0.08, 0.20], [-0.70, 0.36], 0.22, 0.095, -0.09, gold, { seg: 12 }));
  items.push(makeLeaf('WingRInner', [0.14, 0.21], [0.60, 0.34], 0.095, 0.115, 0.07, goldBright, { seg: 10 }));
  items.push(makeLeaf('WingLInner', [-0.14, 0.21], [-0.60, 0.34], 0.095, 0.115, -0.07, goldBright, { seg: 10 }));
  items.push(makeLeaf('WingUpR', [0.10, 0.26], [0.32, 0.62], 0.15, 0.085, 0.05, gold, { seg: 10 }));
  items.push(makeLeaf('WingUpL', [-0.10, 0.26], [-0.32, 0.62], 0.15, 0.085, -0.05, gold, { seg: 10 }));
  items.push(makeLeaf('WingUpRInner', [0.11, 0.30], [0.27, 0.55], 0.07, 0.10, 0.035, goldBright, { seg: 8 }));
  items.push(makeLeaf('WingUpLInner', [-0.11, 0.30], [-0.27, 0.55], 0.07, 0.10, -0.035, goldBright, { seg: 8 }));
  items.push(addSphere('WingTipR', 0.06, [0.70, 0, 0.36], goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('WingTipL', 0.06, [-0.70, 0, 0.36], goldBright, { seg: 16, rings: 8 }));

  // Ivory grip with gold rings
  items.push(addCone('GripFerrule', 0.105, 0.086, 0.14, [0, 0, 0.02], gold, { verts: 10 }));
  items.push(addCyl('Grip', 0.088, 1.02, [0, 0, -0.46], ivoryGrip, { verts: 10 }));
  const gripRings = [-0.86, -0.66, -0.46, -0.26, -0.06];
  for (let i = 0; i < gripRings.length; i++) {
    items.push(addTorus('GripRing' + i, 0.09, 0.02, [0, 0, gripRings[i]], gold, { majorSeg: 20, minorSeg: 8 }));
  }

  // Gold pommel with teal gem and finial
  items.push(makeLathe('Pommel', [
    [-1.06, 0.06], [-1.00, 0.14], [-0.92, 0.12], [-0.88, 0.095]
  ], 8, gold, false));
  items.push(addTorus('PommelRing', 0.12, 0.028, [0, 0, -0.93], goldBright, { majorSeg: 20, minorSeg: 8 }));
  items.push(addSphere('PommelGem', 0.075, [0, 0, -1.12], tealGem, { seg: 18, rings: 10 }));
  items.push(addCone('PommelTip', 0.004, 0.06, 0.16, [0, 0, -1.27], goldBright, { verts: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 2. Titan Greatsword — massive slab-like greatsword
// ---------------------------------------------------------------------------

function buildTitanGreatsword() {
  const slabSteel = makeMat('TitanSlabSteel', { color: [0.23, 0.28, 0.35], metallic: 0.90, roughness: 0.33 });
  const bevelSteel = makeMat('TitanBevelSteel', { color: [0.72, 0.78, 0.84], metallic: 0.95, roughness: 0.20 });
  const darkIron = makeMat('TitanDarkIron', { color: [0.14, 0.16, 0.19], metallic: 0.86, roughness: 0.40 });
  const bronze = makeMat('TitanBronze', { color: [0.58, 0.34, 0.10], metallic: 1.0, roughness: 0.32 });
  const bronzeBright = makeMat('TitanBronzeBright', { color: [0.80, 0.52, 0.18], metallic: 1.0, roughness: 0.24 });
  const gripLeather = makeMat('TitanGripLeather', { color: [0.16, 0.075, 0.035], roughness: 0.80 });
  const bandLeather = makeMat('TitanBandLeather', { color: [0.30, 0.14, 0.06], roughness: 0.72 });

  const items = [];

  const bladeStations = [
    { x: 0.0, z: 0.22, hw: 0.34, t: 0.090 },
    { x: 0.0, z: 0.60, hw: 0.37, t: 0.100 },
    { x: 0.0, z: 1.35, hw: 0.39, t: 0.105 },
    { x: 0.0, z: 2.10, hw: 0.38, t: 0.100 },
    { x: 0.0, z: 2.42, hw: 0.35, t: 0.090 },
    { x: 0.0, z: 2.62, hw: 0.20, t: 0.062 },
    { x: 0.0, z: 2.74, hw: 0.004, t: 0.008 }
  ];
  items.push(makeBlade('TitanBlade', bladeStations, slabSteel));

  // Bright honed cutting edge on the right side
  const edgeStations = bladeStations.map(function (s) {
    return { x: s.x + s.hw * 0.88, z: s.z, hw: Math.max(0.006, s.hw * 0.14), t: s.t + 0.014 };
  });
  items.push(makeBlade('TitanEdge', edgeStations, bevelSteel));

  // Heavy dark spine on the left side
  const spineStations = bladeStations.map(function (s) {
    return { x: s.x - s.hw * 0.90, z: s.z, hw: Math.max(0.006, s.hw * 0.10), t: s.t + 0.018 };
  });
  items.push(makeBlade('TitanSpine', spineStations, darkIron));

  // Raised dark central rib/fuller channel
  items.push(makeBlade('TitanRib', [
    { x: 0.0, z: 0.34, hw: 0.105, t: 0.118 },
    { x: 0.0, z: 1.40, hw: 0.115, t: 0.122 },
    { x: 0.0, z: 2.15, hw: 0.110, t: 0.118 },
    { x: 0.0, z: 2.46, hw: 0.090, t: 0.100 },
    { x: 0.0, z: 2.64, hw: 0.010, t: 0.040 }
  ], darkIron));

  // Bronze rivets along the rib (front and back)
  const ribRivets = [0.95, 1.50, 2.00];
  for (let i = 0; i < ribRivets.length; i++) {
    items.push(addSphere('RibRivetF' + i, 0.045, [0, -0.132, ribRivets[i]], bronzeBright, { seg: 14, rings: 8 }));
    items.push(addSphere('RibRivetB' + i, 0.045, [0, 0.132, ribRivets[i]], bronzeBright, { seg: 14, rings: 8 }));
  }

  // Heavy bronze clamp collars at blade base
  items.push(addCube('BladeClamp', [0.74, 0.22, 0.16], [0, 0, 0.30], bronze));
  items.push(addCube('BladeClampTrim', [0.62, 0.235, 0.045], [0, 0, 0.40], bronzeBright));

  // Massive squared crossguard
  items.push(addCube('GuardBar', [1.06, 0.20, 0.15], [0, 0, 0.18], bronze));
  items.push(addCube('GuardEndR', [0.16, 0.28, 0.26], [0.48, 0, 0.18], darkIron));
  items.push(addCube('GuardEndL', [0.16, 0.28, 0.26], [-0.48, 0, 0.18], darkIron));
  items.push(addCube('GuardTopTrim', [0.60, 0.22, 0.05], [0, 0, 0.265], bronzeBright));
  items.push(addCube('GuardBotTrim', [0.60, 0.22, 0.05], [0, 0, 0.095], bronzeBright));
  items.push(addSphere('GuardBoltR', 0.045, [0.48, -0.14, 0.18], bronzeBright, { seg: 14, rings: 8 }));
  items.push(addSphere('GuardBoltL', 0.045, [-0.48, -0.14, 0.18], bronzeBright, { seg: 14, rings: 8 }));

  // Thick leather-wrapped grip
  items.push(addCone('GripFerrule', 0.16, 0.115, 0.14, [0, 0, 0.0], bronze, { verts: 10 }));
  items.push(addCyl('Grip', 0.11, 0.94, [0, 0, -0.42], gripLeather, { verts: 10 }));
  const wrapBands = [-0.74, -0.50, -0.26, -0.02];
  for (let i = 0; i < wrapBands.length; i++) {
    items.push(addCyl('GripWrap' + i, 0.123, 0.075, [0, 0, wrapBands[i]], bandLeather, { verts: 10 }));
  }

  // Huge heavy pommel
  items.push(addCyl('PommelCollar', 0.145, 0.10, [0, 0, -0.90], bronze, { verts: 8 }));
  items.push(addIco('Pommel', 0.20, [0, 0, -1.09], bronze, { sub: 1, scale: [1, 1, 1.1] }));
  items.push(addCyl('PommelBand', 0.175, 0.07, [0, 0, -1.13], darkIron, { verts: 8 }));
  items.push(addCone('PommelTip', 0.09, 0.16, 0.14, [0, 0, -1.31], darkIron, { verts: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 3. Berserker Axe — jagged brutal copper/brass fanged axe
// ---------------------------------------------------------------------------

function buildBerserkerAxe() {
  const haftWood = makeMat('BerserkHaftWood', { color: [0.17, 0.085, 0.04], roughness: 0.68 });
  const crimson = makeMat('BerserkCrimsonWrap', { color: [0.34, 0.06, 0.035], roughness: 0.70 });
  const copper = makeMat('BerserkCopper', { color: [0.62, 0.27, 0.08], metallic: 0.70, roughness: 0.36 });
  const copperDark = makeMat('BerserkCopperDark', { color: [0.32, 0.13, 0.045], metallic: 0.72, roughness: 0.42 });
  const brassEdge = makeMat('BerserkBrassEdge', { color: [1.0, 0.74, 0.24], metallic: 0.55, roughness: 0.34 });
  const brassBright = makeMat('BerserkBrassBright', { color: [1.0, 0.84, 0.40], metallic: 0.70, roughness: 0.28 });
  const iron = makeMat('BerserkIron', { color: [0.16, 0.17, 0.19], metallic: 0.90, roughness: 0.36 });

  const items = [];

  // Haft and spikes (shortened so the big jagged head dominates)
  items.push(addCyl('Haft', 0.078, 2.82, [0, 0, -0.04], haftWood, { verts: 10 }));
  items.push(addCone('ButtSpike', 0.105, 0.03, 0.20, [0, 0, -1.53], iron, { verts: 8 }));
  items.push(addTorus('ButtRing', 0.095, 0.028, [0, 0, -1.40], iron, { majorSeg: 20, minorSeg: 8 }));
  items.push(addConeBetween('TopSpike', [0, 0, 1.34], [0, 0, 1.66], 0.095, 0.006, iron, { verts: 8 }));

  // Crimson grip with brass bands
  items.push(addCyl('Grip', 0.096, 0.54, [0, 0, -0.86], crimson, { verts: 10 }));
  const gripBands = [-1.05, -0.86, -0.67];
  for (let i = 0; i < gripBands.length; i++) {
    items.push(addTorus('GripBand' + i, 0.098, 0.02, [0, 0, gripBands[i]], brassEdge, { majorSeg: 18, minorSeg: 8 }));
  }
  items.push(addCyl('HaftBandMid', 0.095, 0.09, [0, 0, 0.22], iron, { verts: 10 }));

  // Axe head: one bold jagged golden blade plate with a copper face inlay
  // leaving a bright brass fanged cutting rim on the right side.
  items.push(makePlateXZ('AxeHeadGold', [
    [0.02, 1.50], [0.28, 1.58], [0.58, 1.52], [0.92, 1.64], [0.72, 1.26],
    [1.02, 1.10], [0.66, 0.90], [0.90, 0.64], [0.50, 0.46], [0.30, 0.64], [0.02, 0.78]
  ], 0, 0.14, brassEdge));
  items.push(makePlateXZ('AxeFaceCopper', [
    [0.04, 1.44], [0.28, 1.50], [0.52, 1.44], [0.72, 1.50], [0.58, 1.27],
    [0.82, 1.12], [0.56, 0.98], [0.72, 0.78], [0.48, 0.60], [0.30, 0.72], [0.04, 0.84]
  ], 0, 0.165, copper));
  // Brass ridge highlights on the copper face
  items.push(makeBlade('FaceRidge', [
    { x: 0.26, z: 0.70, hw: 0.035, t: 0.105 },
    { x: 0.28, z: 1.04, hw: 0.045, t: 0.112 },
    { x: 0.26, z: 1.38, hw: 0.030, t: 0.10 }
  ], copperDark));

  // Rivets on cheek
  const rivetPos = [[0.20, 1.26], [0.24, 1.06], [0.20, 0.86]];
  for (let i = 0; i < rivetPos.length; i++) {
    items.push(addSphere('RivetF' + i, 0.045, [rivetPos[i][0], -0.095, rivetPos[i][1]], brassBright, { seg: 14, rings: 8 }));
    items.push(addSphere('RivetB' + i, 0.045, [rivetPos[i][0], 0.095, rivetPos[i][1]], brassBright, { seg: 14, rings: 8 }));
  }

  // Socket, collars, poll spike
  items.push(addCube('Socket', [0.24, 0.22, 0.78], [0, 0, 1.12], copperDark));
  items.push(addCyl('SocketCollarBot', 0.115, 0.13, [0, 0, 0.76], iron, { verts: 8 }));
  items.push(addCyl('SocketCollarTop', 0.115, 0.12, [0, 0, 1.46], iron, { verts: 8 }));
  items.push(addCube('Poll', [0.20, 0.17, 0.32], [-0.15, 0, 1.10], copperDark));
  items.push(addConeBetween('PollSpike', [-0.04, 0, 1.12], [-0.40, 0, 1.15], 0.085, 0.008, iron, { verts: 6 }));

  return items;
}

// ---------------------------------------------------------------------------
// 4. Executioner Axe — heavy steel double crescent / cleaver
// ---------------------------------------------------------------------------

function buildExecutionerAxe() {
  const steelDark = makeMat('ExecSteelDark', { color: [0.20, 0.23, 0.28], metallic: 0.85, roughness: 0.36 });
  const steel = makeMat('ExecSteel', { color: [0.55, 0.61, 0.68], metallic: 0.80, roughness: 0.26 });
  const steelBright = makeMat('ExecSteelBright', { color: [0.82, 0.86, 0.90], metallic: 0.68, roughness: 0.26 });
  const haft = makeMat('ExecHaftWood', { color: [0.15, 0.08, 0.045], roughness: 0.66 });
  const redLeather = makeMat('ExecRedLeather', { color: [0.42, 0.045, 0.035], roughness: 0.62 });
  const bronze = makeMat('ExecBronze', { color: [0.58, 0.36, 0.13], metallic: 1.0, roughness: 0.28 });
  const iron = makeMat('ExecIron', { color: [0.12, 0.13, 0.15], metallic: 0.90, roughness: 0.38 });

  const items = [];

  // Haft
  items.push(addCyl('Haft', 0.08, 2.94, [0, 0, -0.04], haft, { verts: 10 }));
  items.push(addCone('ButtCap', 0.105, 0.03, 0.22, [0, 0, -1.58], iron, { verts: 8 }));
  items.push(addTorus('ButtRing', 0.095, 0.028, [0, 0, -1.45], iron, { majorSeg: 20, minorSeg: 8 }));

  // Red leather grip with bronze rings
  items.push(addCyl('Grip', 0.095, 0.54, [0, 0, -0.92], redLeather, { verts: 10 }));
  const gripBands = [-1.14, -0.92, -0.70];
  for (let i = 0; i < gripBands.length; i++) {
    items.push(addTorus('GripBand' + i, 0.098, 0.02, [0, 0, gripBands[i]], bronze, { majorSeg: 18, minorSeg: 8 }));
  }

  // Double crescent blades (right + mirrored left): bright honed plate with
  // a dark steel face inlay, leaving a crisp silver crescent rim.
  const bladePts = [
    [0.06, 1.56], [0.24, 1.66], [0.56, 1.92], [0.86, 1.62], [1.04, 1.22],
    [1.08, 1.02], [1.02, 0.80], [0.86, 0.42], [0.56, 0.12], [0.24, 0.38],
    [0.06, 0.48], [0.20, 0.70], [0.32, 1.02], [0.20, 1.34]
  ];
  const facePts = [
    [0.14, 1.52], [0.26, 1.60], [0.50, 1.78], [0.70, 1.58], [0.88, 1.22],
    [0.92, 1.02], [0.88, 0.82], [0.72, 0.44], [0.50, 0.26], [0.28, 0.42],
    [0.22, 0.68], [0.38, 1.02], [0.26, 1.32]
  ];
  const mirror = function (pts) { return pts.map(function (q) { return [-q[0], q[1]]; }); };

  items.push(makePlateXZ('BladeR', bladePts, 0, 0.15, steelBright));
  items.push(makePlateXZ('BladeL', mirror(bladePts), 0, 0.15, steelBright));
  items.push(makePlateXZ('BladeFaceR', facePts, 0, 0.168, steelDark));
  items.push(makePlateXZ('BladeFaceL', mirror(facePts), 0, 0.168, steelDark));

  // Mid-tone inlaid arcs on blade faces
  items.push(makeCrescent('BladeArcR', 0.26, 1.02, 0.42, 0.08, -52, 52, 0.18, steel, { seg: 20 }));
  items.push(makeCrescent('BladeArcL', -0.26, 1.02, 0.42, 0.08, 128, 232, 0.18, steel, { seg: 20 }));

  // Bronze rivets on the dark blade faces
  const rivetPos = [[0.60, 1.40], [0.60, 0.64]];
  for (let i = 0; i < rivetPos.length; i++) {
    for (let s = 0; s < 2; s++) {
      const sx = s === 0 ? rivetPos[i][0] : -rivetPos[i][0];
      items.push(addSphere('RivetF' + i + '_' + s, 0.048, [sx, -0.095, rivetPos[i][1]], bronze, { seg: 14, rings: 8 }));
      items.push(addSphere('RivetB' + i + '_' + s, 0.048, [sx, 0.095, rivetPos[i][1]], bronze, { seg: 14, rings: 8 }));
    }
  }

  // Clean socket housing: dark iron block, slim bronze plates, steel boss
  items.push(addCube('Socket', [0.26, 0.19, 0.92], [0, 0, 1.02], iron));
  items.push(addCube('SocketPlateF', [0.15, 0.045, 0.66], [0, -0.105, 1.02], bronze));
  items.push(addCube('SocketPlateB', [0.15, 0.045, 0.66], [0, 0.105, 1.02], bronze));
  items.push(addCyl('BossF', 0.075, 0.05, [0, -0.142, 1.02], steel, { verts: 8, rot: [Math.PI / 2, 0, 0] }));
  items.push(addCyl('BossB', 0.075, 0.05, [0, 0.142, 1.02], steel, { verts: 8, rot: [Math.PI / 2, 0, 0] }));
  items.push(addCyl('SocketCollarTop', 0.115, 0.08, [0, 0, 1.47], iron, { verts: 8 }));
  items.push(addCyl('SocketCollarBot', 0.115, 0.08, [0, 0, 0.57], iron, { verts: 8 }));

  // Top spike
  items.push(addConeBetween('TopSpike', [0, 0, 1.44], [0, 0, 1.98], 0.09, 0.008, steel, { verts: 8 }));
  items.push(addTorus('SpikeRing', 0.09, 0.022, [0, 0, 1.52], bronze, { majorSeg: 18, minorSeg: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 5. Hand Axe — compact stubby throwing axe with blue-grey head and red grip
// ---------------------------------------------------------------------------

function buildHandAxe() {
  const woodLight = makeMat('HandAxeWood', { color: [0.45, 0.27, 0.11], roughness: 0.62 });
  const leatherRed = makeMat('HandAxeRedLeather', { color: [0.55, 0.065, 0.045], roughness: 0.55 });
  const ropeTan = makeMat('HandAxeRope', { color: [0.72, 0.55, 0.32], roughness: 0.70 });
  const steelBlue = makeMat('HandAxeBlueSteel', { color: [0.26, 0.36, 0.48], metallic: 0.85, roughness: 0.30 });
  const steelBlueEdge = makeMat('HandAxeHonedEdge', { color: [0.84, 0.89, 0.94], metallic: 0.62, roughness: 0.26 });
  const steelDark = makeMat('HandAxeDarkSteel', { color: [0.14, 0.17, 0.21], metallic: 0.85, roughness: 0.40 });
  const bronze = makeMat('HandAxeBronze', { color: [0.72, 0.46, 0.16], metallic: 1.0, roughness: 0.28 });

  const items = [];

  // Short compact haft
  items.push(addCyl('Haft', 0.072, 1.70, [0, 0, -0.10], woodLight, { verts: 10 }));

  // Head body plate
  items.push(makePlateXZ('HeadBody', [
    [-0.12, 0.88], [0.12, 0.94], [0.40, 0.96], [0.58, 0.90], [0.76, 0.66],
    [0.80, 0.46], [0.68, 0.26], [0.48, 0.15], [0.34, 0.24], [0.22, 0.34],
    [0.10, 0.30], [-0.12, 0.28]
  ], 0, 0.15, steelBlue));
  items.push(makeCrescent('CuttingEdge', 0.24, 0.58, 0.50, 0.18, -50, 50, 0.175, steelBlueEdge, { seg: 24 }));
  items.push(makePlateXZ('CheekPlate', [
    [-0.02, 0.84], [0.20, 0.88], [0.40, 0.86], [0.50, 0.76], [0.48, 0.58],
    [0.38, 0.44], [0.24, 0.46], [0.14, 0.56], [0.0, 0.50]
  ], 0, 0.165, steelDark));

  // Blunt poll with bright face and short top peen
  items.push(addCube('Poll', [0.18, 0.20, 0.34], [-0.15, 0, 0.58], steelDark));
  items.push(addCube('PollFace', [0.04, 0.22, 0.26], [-0.25, 0, 0.58], steelBlue));
  items.push(addConeBetween('TopPeen', [0.0, 0, 0.86], [0.0, 0, 1.12], 0.085, 0.012, steelBlue, { verts: 6 }));
  items.push(addTorus('PeenCollar', 0.08, 0.026, [0, 0, 0.90], steelDark, { majorSeg: 16, minorSeg: 8 }));
  items.push(addCyl('HeadCollar', 0.10, 0.09, [0, 0, 0.27], steelDark, { verts: 8 }));

  // Bronze rivets on cheek
  const rivets = [[0.20, 0.70], [0.14, 0.54]];
  for (let i = 0; i < rivets.length; i++) {
    items.push(addSphere('RivetF' + i, 0.045, [rivets[i][0], -0.094, rivets[i][1]], bronze, { seg: 14, rings: 8 }));
    items.push(addSphere('RivetB' + i, 0.045, [rivets[i][0], 0.094, rivets[i][1]], bronze, { seg: 14, rings: 8 }));
  }

  // Red grip with tan rope wraps
  items.push(addCyl('Grip', 0.088, 0.52, [0, 0, -0.60], leatherRed, { verts: 10 }));
  const ropeZ = [-0.80, -0.67, -0.54, -0.41];
  for (let i = 0; i < ropeZ.length; i++) {
    items.push(addTorus('RopeWrap' + i, 0.09, 0.016, [0, 0, ropeZ[i]], ropeTan, { majorSeg: 18, minorSeg: 8 }));
  }

  // Pommel + lanyard ring
  items.push(addIco('Pommel', 0.10, [0, 0, -0.97], steelDark, { sub: 1 }));
  items.push(addTorus('PommelBand', 0.085, 0.024, [0, 0, -0.89], bronze, { majorSeg: 18, minorSeg: 8 }));
  items.push(addTorus('LanyardRing', 0.10, 0.024, [0.04, 0, -1.09], leatherRed, { rot: [Math.PI / 2, 0, 0.18], majorSeg: 20, minorSeg: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 6. Iron Axe — plain reliable wood + iron bearded axe
// ---------------------------------------------------------------------------

function buildIronAxe() {
  const wood = makeMat('IronAxeOak', { color: [0.38, 0.21, 0.085], roughness: 0.64 });
  const gripLeather = makeMat('IronAxeGrip', { color: [0.24, 0.12, 0.055], roughness: 0.78 });
  const iron = makeMat('IronAxeIron', { color: [0.29, 0.33, 0.38], metallic: 0.85, roughness: 0.36 });
  const ironEdge = makeMat('IronAxeHonedEdge', { color: [0.86, 0.89, 0.92], metallic: 0.62, roughness: 0.26 });
  const ironDark = makeMat('IronAxeDarkIron', { color: [0.14, 0.16, 0.19], metallic: 0.85, roughness: 0.42 });

  const items = [];

  // Long wooden haft
  items.push(addCyl('Haft', 0.076, 2.94, [0, 0, -0.08], wood, { verts: 10 }));
  items.push(addCone('ButtCap', 0.10, 0.035, 0.18, [0, 0, -1.61], ironDark, { verts: 8 }));
  items.push(addTorus('ButtRing', 0.09, 0.026, [0, 0, -1.50], iron, { majorSeg: 20, minorSeg: 8 }));
  items.push(addCyl('Grip', 0.09, 0.52, [0, 0, -1.02], gripLeather, { verts: 10 }));
  const gripRings = [-1.24, -1.02, -0.80];
  for (let i = 0; i < gripRings.length; i++) {
    items.push(addTorus('GripRing' + i, 0.092, 0.018, [0, 0, gripRings[i]], ironDark, { majorSeg: 18, minorSeg: 8 }));
  }
  items.push(addCyl('TopCapRim', 0.104, 0.045, [0, 0, 1.44], iron, { verts: 8 }));
  items.push(addCyl('TopCap', 0.092, 0.12, [0, 0, 1.53], ironDark, { verts: 8 }));
  items.push(addCyl('HaftBand', 0.088, 0.06, [0, 0, 0.38], ironDark, { verts: 10 }));

  // Classic bearded single-bit head
  items.push(makePlateXZ('HeadBody', [
    [-0.10, 1.47], [0.14, 1.51], [0.42, 1.47], [0.62, 1.49], [0.82, 1.35],
    [0.94, 1.11], [0.88, 0.87], [0.74, 0.65], [0.56, 0.51], [0.46, 0.61],
    [0.38, 0.79], [0.20, 0.89], [-0.10, 0.91]
  ], 0, 0.14, iron));
  items.push(makeCrescent('HonedEdge', 0.34, 1.09, 0.54, 0.19, -62, 56, 0.175, ironEdge, { seg: 26 }));
  items.push(makePlateXZ('CheekPlate', [
    [-0.02, 1.40], [0.16, 1.44], [0.40, 1.38], [0.54, 1.28], [0.56, 1.10],
    [0.48, 0.92], [0.34, 0.88], [0.22, 0.98], [0.02, 1.00]
  ], 0, 0.165, ironDark));

  // Rivets on cheek
  const rivets = [[0.16, 1.28], [0.16, 1.06]];
  for (let i = 0; i < rivets.length; i++) {
    items.push(addSphere('RivetF' + i, 0.045, [rivets[i][0], -0.092, rivets[i][1]], ironEdge, { seg: 14, rings: 8 }));
    items.push(addSphere('RivetB' + i, 0.045, [rivets[i][0], 0.092, rivets[i][1]], ironEdge, { seg: 14, rings: 8 }));
  }

  // Socket, collars, poll
  items.push(addCube('Socket', [0.26, 0.21, 0.62], [0, 0, 1.18], ironDark));
  items.push(addCyl('SocketCollarBot', 0.115, 0.09, [0, 0, 0.84], iron, { verts: 8 }));
  items.push(addCyl('SocketCollarTop', 0.115, 0.09, [0, 0, 1.47], iron, { verts: 8 }));
  items.push(addCube('Poll', [0.22, 0.20, 0.36], [-0.18, 0, 1.16], ironDark));
  items.push(addCube('PollFace', [0.05, 0.22, 0.28], [-0.30, 0, 1.16], iron));

  return items;
}

// ---------------------------------------------------------------------------
// 7. Reaper Axe — dark hooked scythe-axe with eerie teal glow
// ---------------------------------------------------------------------------

function buildReaperAxe() {
  const darkWood = makeMat('ReaperDarkWood', { color: [0.045, 0.052, 0.06], roughness: 0.55 });
  const gunmetal = makeMat('ReaperGunmetal', { color: [0.095, 0.115, 0.14], metallic: 0.92, roughness: 0.28 });
  const gunmetalHi = makeMat('ReaperPaleSteel', { color: [0.27, 0.33, 0.39], metallic: 0.95, roughness: 0.20 });
  const tealGlow = makeMat('ReaperTealGlow', { color: [0.03, 0.30, 0.24], roughness: 0.22, emission: [0.05, 0.80, 0.52], emission_strength: 1.0 });
  const tealGem = makeMat('ReaperTealGem', { color: [0.04, 0.46, 0.37], roughness: 0.06, coat: 1.0, emission: [0.06, 0.80, 0.55], emission_strength: 0.75 });
  const gripDark = makeMat('ReaperGrip', { color: [0.07, 0.05, 0.04], roughness: 0.72 });
  const iron = makeMat('ReaperIron', { color: [0.12, 0.13, 0.15], metallic: 0.90, roughness: 0.36 });

  const items = [];

  // Long dark haft with butt spike
  items.push(addCyl('Haft', 0.075, 3.06, [0, 0, -0.06], darkWood, { verts: 10 }));
  items.push(addConeBetween('ButtSpike', [0, 0, -1.50], [0, 0, -1.80], 0.095, 0.008, gunmetal, { verts: 6 }));
  items.push(addTorus('ButtRing', 0.088, 0.026, [0, 0, -1.45], iron, { majorSeg: 20, minorSeg: 8 }));

  // Dark grip with eerie glowing bands
  items.push(addCyl('Grip', 0.092, 0.56, [0, 0, -1.06], gripDark, { verts: 10 }));
  items.push(addTorus('GlowBandLow', 0.096, 0.019, [0, 0, -1.28], tealGlow, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GlowBandHigh', 0.096, 0.019, [0, 0, -1.12], tealGlow, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GripBandLow', 0.094, 0.020, [0, 0, -0.96], gunmetal, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GripBandHigh', 0.094, 0.020, [0, 0, -0.82], gunmetal, { majorSeg: 20, minorSeg: 8 }));
  items.push(addCyl('HaftBandMid', 0.09, 0.08, [0, 0, 0.30], gunmetal, { verts: 8 }));

  // Hooked scythe-like blade (dark body)
  items.push(makePlateXZ('HookBlade', [
    [0.02, 1.50], [0.34, 1.72], [0.66, 1.68], [0.92, 1.44], [1.04, 1.08],
    [0.96, 0.74], [0.72, 0.44], [0.38, 0.24],
    [0.50, 0.40], [0.72, 0.64], [0.86, 0.90], [0.90, 1.12], [0.80, 1.36],
    [0.60, 1.50], [0.36, 1.54], [0.04, 1.26]
  ], 0, 0.13, gunmetal));

  // Slim glowing eerie cutting edge ribbon hugging the outer curve
  items.push(makePlateXZ('HookGlowEdge', [
    [0.66, 1.72], [0.95, 1.48], [1.08, 1.09], [1.00, 0.72], [0.75, 0.39], [0.37, 0.18],
    [0.48, 0.28], [0.70, 0.47], [0.92, 0.75], [1.00, 1.08], [0.89, 1.44], [0.66, 1.63]
  ], 0, 0.155, tealGlow));

  // Pale steel highlight along upper spine
  items.push(makePlateXZ('SpineInlay', [
    [0.06, 1.46], [0.36, 1.66], [0.62, 1.64], [0.68, 1.55], [0.40, 1.58], [0.10, 1.36]
  ], 0, 0.148, gunmetalHi));

  // Socket, skirt, top collar, rear pick
  items.push(addCube('Socket', [0.30, 0.20, 0.48], [0, 0, 1.24], gunmetal));
  items.push(addCone('SocketSkirt', 0.055, 0.135, 0.30, [0, 0, 0.89], gunmetal, { verts: 6 }));
  items.push(addCyl('SocketCollarTop', 0.115, 0.09, [0, 0, 1.46], gunmetalHi, { verts: 8 }));
  items.push(addConeBetween('RearPick', [-0.08, 0, 1.28], [-0.48, 0, 1.14], 0.10, 0.008, gunmetalHi, { verts: 6 }));

  // Eerie gem set in socket bezel
  items.push(addSphere('SocketGem', 0.082, [0, -0.13, 1.24], tealGem, { seg: 18, rings: 10 }));
  items.push(addTorus('GemBezel', 0.10, 0.028, [0, -0.115, 1.24], gunmetalHi, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'oathkeeper_blade', build: buildOathkeeperBlade, out: 'icon_oathkeeper_blade.png', yaw: 42 },
  { id: 'titan_greatsword', build: buildTitanGreatsword, out: 'icon_titan_greatsword.png', yaw: 42 },
  { id: 'berserker_axe', build: buildBerserkerAxe, out: 'icon_berserker_axe.png', yaw: 45 },
  { id: 'executioner_axe', build: buildExecutionerAxe, out: 'icon_executioner_axe.png', yaw: 45 },
  { id: 'hand_axe', build: buildHandAxe, out: 'icon_hand_axe.png', yaw: 45 },
  { id: 'iron_axe', build: buildIronAxe, out: 'icon_iron_axe.png', yaw: 45 },
  { id: 'reaper_axe', build: buildReaperAxe, out: 'icon_reaper_axe.png', yaw: 45 }
];

const rendered = [];
for (let i = 0; i < jobs.length; i++) {
  const job = jobs[i];
  clearAll();
  setupStudio();
  const items = job.build();
  rotateItems(items, job.yaw, 0);
  const names = items.map(function (ob) { return ob.name; });
  await ba.camera.fit({ objects: names, fill: 0.78, apply: true });
  const outPath = ICON_DIR + '/' + job.out;
  await ba.render.frame({ path: outPath });
  rendered.push(outPath);
}

const sheet = await ba.render.contact_sheet({
  path: '/tmp/baku_qa/sheet_icons_heavy.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_heavy.png', count: rendered.length };
