// Category fallback icon generator (3D Baku / Blender 5.3 Psychoscript).
// Produces 7 bold 256x256 RGBA category emblem icons matching the item icon studio:
//   cat_sword, cat_lance, cat_axe, cat_bow, cat_tome, cat_consumable, cat_accessory
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-categories script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_icons_categories.js

import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared studio pattern with render_item_icons.js)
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

// Extruded prism from a 2D polygon in the XZ plane (pts CCW when viewed from -Y).
function makePrismXZ(name, pts, yFront, yBack, mat, smooth) {
  const n = pts.length;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([pts[i][0], yFront, pts[i][1]]);
  for (let i = 0; i < n; i++) verts.push([pts[i][0], yBack, pts[i][1]]);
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
  return makeMeshObj(name, verts, faces, mat, smooth || false);
}

// Extruded 8-point compass star (4 long cardinal rays + 4 shorter diagonal rays) in XZ plane.
function makeCompassStar(name, cx, cz, cardR, diagR, innerR, yFront, yBack, mat) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const aOut = (i * Math.PI) / 4;
    const rOut = i % 2 === 0 ? cardR : diagR;
    pts.push([cx + Math.cos(aOut) * rOut, cz + Math.sin(aOut) * rOut]);
    const aIn = aOut + Math.PI / 8;
    pts.push([cx + Math.cos(aIn) * innerR, cz + Math.sin(aIn) * innerR]);
  }
  return makePrismXZ(name, pts, yFront, yBack, mat, false);
}

// Faceted (pyramid) 8-point compass star in the XZ plane: rim at yRim, center peak at yPeak.
function makeCompassStarFaceted(name, cx, cz, cardR, diagR, innerR, yRim, yPeak, mat) {
  const rim = [];
  for (let i = 0; i < 8; i++) {
    const aOut = (i * Math.PI) / 4;
    const rOut = i % 2 === 0 ? cardR : diagR;
    rim.push([cx + Math.cos(aOut) * rOut, cz + Math.sin(aOut) * rOut]);
    const aIn = aOut + Math.PI / 8;
    rim.push([cx + Math.cos(aIn) * innerR, cz + Math.sin(aIn) * innerR]);
  }
  const n = rim.length;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([rim[i][0], yRim, rim[i][1]]);
  verts.push([cx, yPeak, cz]);
  const apex = n;
  const faces = [];
  for (let i = 0; i < n; i++) {
    faces.push([i, (i + 1) % n, apex]);
  }
  const back = [];
  for (let i = n - 1; i >= 0; i--) back.push(i);
  faces.push(back);
  return makeMeshObj(name, verts, faces, mat, false);
}

// Swept diamond-section ribbon/limb along a centerline of [x, z] points.
function makeSwept(name, pts, widths, thickness, mat) {
  const n = pts.length;
  const verts = [];
  const faces = [];
  for (let i = 0; i < n; i++) {
    const prev = pts[Math.max(0, i - 1)];
    const next = pts[Math.min(n - 1, i + 1)];
    let tx = next[0] - prev[0];
    let tz = next[1] - prev[1];
    const tl = Math.sqrt(tx * tx + tz * tz) || 1;
    tx /= tl;
    tz /= tl;
    const px = -tz;
    const pz = tx;
    const w = widths[i] * 0.5;
    const th = thickness * 0.5;
    const cx = pts[i][0];
    const cz = pts[i][1];
    verts.push([cx - px * w, 0, cz - pz * w]);
    verts.push([cx, th, cz]);
    verts.push([cx + px * w, 0, cz + pz * w]);
    verts.push([cx, -th, cz]);
  }
  for (let i = 0; i < n - 1; i++) {
    const a0 = i * 4;
    const b0 = (i + 1) * 4;
    for (let k = 0; k < 4; k++) {
      const k2 = (k + 1) % 4;
      faces.push([a0 + k, a0 + k2, b0 + k2, b0 + k]);
    }
  }
  faces.push([3, 2, 1, 0]);
  const e = (n - 1) * 4;
  faces.push([e, e + 1, e + 2, e + 3]);
  return makeMeshObj(name, verts, faces, mat, false);
}

// Faceted double-bit axe blade lofted along Z with a raised front/back ridge.
// stations: [{z, xi, xo, t, ridge}] for the right-hand bit; side=-1 mirrors it.
function makeAxeBit(name, side, stations, mat) {
  const verts = [];
  const faces = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    const xm = s.xi + (s.xo - s.xi) * 0.42;
    const tr = s.t * s.ridge;
    const te = s.t * 0.30;
    verts.push([side * s.xi, -s.t, s.z]);
    verts.push([side * xm, -tr, s.z]);
    verts.push([side * s.xo, -te, s.z]);
    verts.push([side * s.xo, te, s.z]);
    verts.push([side * xm, tr, s.z]);
    verts.push([side * s.xi, s.t, s.z]);
  }
  for (let i = 0; i < stations.length - 1; i++) {
    const a = i * 6;
    const b = (i + 1) * 6;
    for (let k = 0; k < 6; k++) {
      const k2 = (k + 1) % 6;
      faces.push([a + k, a + k2, b + k2, b + k]);
    }
  }
  const top = (stations.length - 1) * 6;
  faces.push([0, 1, 2, 3, 4, 5]);
  faces.push([top + 5, top + 4, top + 3, top + 2, top + 1, top + 0]);
  let finalVerts = verts;
  let finalFaces = faces;
  if (side < 0) {
    finalFaces = faces.map(function (f) { return f.slice().reverse(); });
  }
  return makeMeshObj(name, finalVerts, finalFaces, mat, false);
}

// Bright beveled cutting-edge strip for an axe bit (tapers to a sharp outer rim).
// stations: [{z, xi, xo, ti, to}] for the right-hand bit; side=-1 mirrors it.
function makeAxeEdge(name, side, stations, mat) {
  const verts = [];
  const faces = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    verts.push([side * s.xi, -s.ti, s.z]);
    verts.push([side * s.xo, -s.to, s.z]);
    verts.push([side * s.xo, s.to, s.z]);
    verts.push([side * s.xi, s.ti, s.z]);
  }
  for (let i = 0; i < stations.length - 1; i++) {
    const a = i * 4;
    const b = (i + 1) * 4;
    for (let k = 0; k < 4; k++) {
      const k2 = (k + 1) % 4;
      faces.push([a + k, a + k2, b + k2, b + k]);
    }
  }
  const top = (stations.length - 1) * 4;
  faces.push([0, 1, 2, 3]);
  faces.push([top + 3, top + 2, top + 1, top + 0]);
  const finalFaces = side < 0 ? faces.map(function (f) { return f.slice().reverse(); }) : faces;
  return makeMeshObj(name, verts, finalFaces, mat, false);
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

function rotateItemsZ(items, degZ) {
  C.view_layer.update();
  const R = Matrix.Rotation((degZ * Math.PI) / 180, 4, 'Z');
  for (let i = 0; i < items.length; i++) {
    items[i].matrix_world = R.matmul(items[i].matrix_world);
  }
  C.view_layer.update();
}

function rotateItemsX(items, degX) {
  C.view_layer.update();
  const R = Matrix.Rotation((degX * Math.PI) / 180, 4, 'X');
  for (let i = 0; i < items.length; i++) {
    items[i].matrix_world = R.matmul(items[i].matrix_world);
  }
  C.view_layer.update();
}

// Shared material palette helpers so all 7 emblems share a consistent metal/gold language.
function palGold(suffix) {
  return {
    gold: makeMat('Gold_' + suffix, { color: [1.0, 0.70, 0.21], metallic: 1.0, roughness: 0.22 }),
    goldBright: makeMat('GoldBright_' + suffix, { color: [1.0, 0.84, 0.40], metallic: 1.0, roughness: 0.16 })
  };
}

// ---------------------------------------------------------------------------
// 1. cat_sword — bright straight steel broadsword, deep blue hilt + fuller
// ---------------------------------------------------------------------------

function buildCatSword() {
  const steel = makeMat('SwordSteel', { color: [0.72, 0.79, 0.87], metallic: 1.0, roughness: 0.20 });
  const steelEdge = makeMat('SwordEdge', { color: [0.90, 0.94, 0.98], metallic: 1.0, roughness: 0.13 });
  const steelDark = makeMat('SwordRidge', { color: [0.36, 0.43, 0.53], metallic: 1.0, roughness: 0.26 });
  const blue = makeMat('RoyalBlueEnamel', { color: [0.025, 0.075, 0.34], metallic: 0.30, roughness: 0.22, coat: 0.55 });
  const blueLight = makeMat('RoyalBlueTrim', { color: [0.07, 0.20, 0.62], metallic: 0.35, roughness: 0.20, coat: 0.55 });
  const g = palGold('Sword');
  const gem = makeMat('SwordGem', { color: [0.035, 0.22, 0.92], roughness: 0.06, coat: 1.0, emission: [0.04, 0.24, 1.0], emission_strength: 0.65 });

  const items = [];

  // Broad chunky straight blade
  const bladeStations = [
    { x: 0.0, z: 0.16, hw: 0.155, t: 0.045 },
    { x: 0.0, z: 0.40, hw: 0.235, t: 0.062 },
    { x: 0.0, z: 0.86, hw: 0.250, t: 0.066 },
    { x: 0.0, z: 1.34, hw: 0.235, t: 0.060 },
    { x: 0.0, z: 1.70, hw: 0.165, t: 0.046 },
    { x: 0.0, z: 1.94, hw: 0.004, t: 0.010 }
  ];
  items.push(makeBlade('SwordBlade', bladeStations, steel));
  // bright cutting-edge strips
  const edgeR = bladeStations.map(function (s) {
    return { x: s.x + s.hw * 0.84, z: s.z, hw: Math.max(0.001, s.hw * 0.17), t: s.t + 0.010 };
  });
  const edgeL = bladeStations.map(function (s) {
    return { x: s.x - s.hw * 0.84, z: s.z, hw: Math.max(0.001, s.hw * 0.17), t: s.t + 0.010 };
  });
  items.push(makeBlade('SwordEdgeR', edgeR, steelEdge));
  items.push(makeBlade('SwordEdgeL', edgeL, steelEdge));
  // darker bevel shoulders framing the fuller
  const ridgeStations = [
    { x: 0.0, z: 0.20, hw: 0.065, t: 0.074 },
    { x: 0.0, z: 0.50, hw: 0.080, t: 0.086 },
    { x: 0.0, z: 0.94, hw: 0.082, t: 0.088 },
    { x: 0.0, z: 1.38, hw: 0.072, t: 0.078 },
    { x: 0.0, z: 1.68, hw: 0.040, t: 0.056 }
  ];
  items.push(makeBlade('SwordFullerBase', ridgeStations, steelDark));
  // deep blue enamel fuller inlay
  const fullerStations = [
    { x: 0.0, z: 0.28, hw: 0.022, t: 0.090 },
    { x: 0.0, z: 0.54, hw: 0.042, t: 0.100 },
    { x: 0.0, z: 0.96, hw: 0.044, t: 0.102 },
    { x: 0.0, z: 1.34, hw: 0.036, t: 0.090 },
    { x: 0.0, z: 1.60, hw: 0.012, t: 0.064 }
  ];
  items.push(makeBlade('SwordFuller', fullerStations, blueLight));

  // Blue crossguard: chunky lacquered bar sweeping up to gold caps
  items.push(addCube('GuardBlock', [0.36, 0.22, 0.24], [0, 0, 0.02], blue));
  items.push(addCyl('GuardCore', 0.105, 0.46, [0, 0, 0.03], blueLight, { verts: 10, rot: [0, Math.PI / 2, 0] }));
  items.push(addConeBetween('QuillonR', [0.20, 0, 0.03], [0.50, 0, 0.13], 0.098, 0.078, blue, { verts: 10 }));
  items.push(addConeBetween('QuillonL', [-0.20, 0, 0.03], [-0.50, 0, 0.13], 0.098, 0.078, blue, { verts: 10 }));
  items.push(addSphere('QuillonCapR', 0.105, [0.54, 0, 0.15], g.goldBright, { seg: 20, rings: 10 }));
  items.push(addSphere('QuillonCapL', 0.105, [-0.54, 0, 0.15], g.goldBright, { seg: 20, rings: 10 }));
  // gold center boss on the guard
  items.push(addCube('GuardBoss', [0.21, 0.27, 0.17], [0, 0, 0.05], g.gold, { rot: [0, Math.PI / 4, 0] }));
  items.push(addSphere('GuardGem', 0.072, [0, -0.145, 0.05], gem, { seg: 18, rings: 10 }));
  // gold collar above/below guard
  items.push(addTorus('GuardCollarTop', 0.155, 0.040, [0, 0, 0.165], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('GuardCollarBot', 0.145, 0.040, [0, 0, -0.115], g.gold, { majorSeg: 24, minorSeg: 8 }));

  // Deep blue wrapped grip with gold rings
  items.push(addCyl('Grip', 0.098, 0.70, [0, 0, -0.48], blue, { verts: 12 }));
  items.push(addCyl('GripCore', 0.112, 0.10, [0, 0, -0.48], blueLight, { verts: 12 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('GripWrap' + i, 0.108, 0.026, [0, 0, -0.74 + i * 0.17], g.gold, { majorSeg: 20, minorSeg: 8 }));
  }
  // chunky gold pommel with blue sapphire
  items.push(addIco('Pommel', 0.175, [0, 0, -0.93], g.gold, { sub: 1, scale: [1.0, 0.95, 1.08] }));
  items.push(addTorus('PommelRing', 0.155, 0.038, [0, 0, -0.815], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addSphere('PommelGem', 0.092, [0, 0, -1.075], gem, { seg: 20, rings: 10 }));
  items.push(addTorus('PommelGemRing', 0.095, 0.024, [0, 0, -1.045], g.goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 2. cat_lance — silver kite spearhead with blue core + tassel pennants
// ---------------------------------------------------------------------------

function buildCatLance() {
  const wood = makeMat('LanceWood', { color: [0.23, 0.12, 0.055], roughness: 0.62 });
  const leather = makeMat('LanceGrip', { color: [0.03, 0.08, 0.30], roughness: 0.58 });
  const blueCloth = makeMat('LancePennant', { color: [0.035, 0.12, 0.56], roughness: 0.50, coat: 0.25 });
  const blueClothLight = makeMat('LancePennantLight', { color: [0.10, 0.28, 0.80], roughness: 0.44, coat: 0.3 });
  const steel = makeMat('LanceSteel', { color: [0.74, 0.81, 0.89], metallic: 1.0, roughness: 0.20 });
  const steelBright = makeMat('LanceSteelBright', { color: [0.90, 0.94, 0.98], metallic: 1.0, roughness: 0.14 });
  const blueSteel = makeMat('LanceBlueCore', { color: [0.035, 0.17, 0.58], metallic: 0.80, roughness: 0.17, coat: 0.5 });
  const g = palGold('Lance');
  const gem = makeMat('LanceGem', { color: [0.05, 0.34, 1.0], roughness: 0.06, coat: 1.0, emission: [0.06, 0.36, 1.0], emission_strength: 0.9 });

  const items = [];
  // stout wooden shaft
  items.push(addCyl('Shaft', 0.086, 2.28, [0, 0, -0.39], wood, { verts: 10 }));
  items.push(addCone('ButtCap', 0.13, 0.045, 0.24, [0, 0, -1.64], steel, { verts: 10 }));
  items.push(addTorus('ButtRing', 0.108, 0.034, [0, 0, -1.50], g.gold, { majorSeg: 20, minorSeg: 8 }));
  // deep blue wrapped grip with gold bands
  items.push(addCyl('Grip', 0.112, 0.72, [0, 0, -0.34], leather, { verts: 10 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('GripWrap' + i, 0.116, 0.027, [0, 0, -0.60 + i * 0.175], g.goldBright, { majorSeg: 20, minorSeg: 8 }));
  }
  items.push(addTorus('ShaftBand', 0.102, 0.034, [0, 0, 0.34], g.gold, { majorSeg: 20, minorSeg: 8 }));

  // gilded + silver socket collar
  items.push(makeLathe('Socket', [[0.56, 0.095], [0.64, 0.205], [0.82, 0.205], [0.92, 0.13]], 10, g.gold, false));
  items.push(addTorus('SocketRing', 0.20, 0.042, [0, 0, 0.68], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('SocketRingTop', 0.138, 0.036, [0, 0, 0.92], steel, { majorSeg: 24, minorSeg: 8 }));

  // bold chrome/silver kite spearhead
  const headStations = [
    { x: 0.0, z: 0.84, hw: 0.11, t: 0.045 },
    { x: 0.0, z: 1.02, hw: 0.32, t: 0.082 },
    { x: 0.0, z: 1.30, hw: 0.46, t: 0.098 },
    { x: 0.0, z: 1.62, hw: 0.37, t: 0.086 },
    { x: 0.0, z: 1.92, hw: 0.20, t: 0.060 },
    { x: 0.0, z: 2.22, hw: 0.004, t: 0.010 }
  ];
  items.push(makeBlade('Spearhead', headStations, steel));
  // bright silver edge bevels
  const edgeR = headStations.map(function (s) {
    return { x: s.x + s.hw * 0.82, z: s.z, hw: Math.max(0.001, s.hw * 0.18), t: s.t + 0.012 };
  });
  const edgeL = headStations.map(function (s) {
    return { x: s.x - s.hw * 0.82, z: s.z, hw: Math.max(0.001, s.hw * 0.18), t: s.t + 0.012 };
  });
  items.push(makeBlade('HeadEdgeR', edgeR, steelBright));
  items.push(makeBlade('HeadEdgeL', edgeL, steelBright));
  // deep blue steel crest running down the center of the blade
  items.push(makeBlade('HeadBlueCrest', [
    { x: 0.0, z: 0.96, hw: 0.060, t: 0.114 },
    { x: 0.0, z: 1.15, hw: 0.140, t: 0.152 },
    { x: 0.0, z: 1.38, hw: 0.170, t: 0.164 },
    { x: 0.0, z: 1.64, hw: 0.125, t: 0.136 },
    { x: 0.0, z: 1.90, hw: 0.062, t: 0.094 },
    { x: 0.0, z: 2.12, hw: 0.010, t: 0.044 },
    { x: 0.0, z: 2.18, hw: 0.001, t: 0.012 }
  ], blueSteel));
  // blue gem set at base of the crest
  items.push(addTorus('CrestGemBezel', 0.098, 0.030, [0, 0, 1.06], g.goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  items.push(addSphere('CrestGem', 0.080, [0, -0.02, 1.06], gem, { seg: 18, rings: 10 }));

  // blue tassel pennants streaming down from the collar (strong silhouette + blue identity)
  items.push(makeLeaf('PennantR', [0.10, 0.98], [0.52, 0.18], 0.29, 0.072, -0.20, blueCloth, { seg: 12, yOffset: 0.0 }));
  items.push(makeLeaf('PennantL', [-0.10, 0.98], [-0.52, 0.18], 0.29, 0.072, 0.20, blueCloth, { seg: 12, yOffset: 0.0 }));
  items.push(makeLeaf('PennantRInner', [0.12, 0.96], [0.45, 0.27], 0.12, 0.090, -0.16, blueClothLight, { seg: 10, yOffset: -0.01 }));
  items.push(makeLeaf('PennantLInner', [-0.12, 0.96], [-0.45, 0.27], 0.12, 0.090, 0.16, blueClothLight, { seg: 10, yOffset: -0.01 }));
  items.push(addSphere('PennantKnot', 0.135, [0, 0, 0.93], g.goldBright, { seg: 20, rings: 10, scale: [1.25, 1.05, 0.85] }));

  return items;
}

// ---------------------------------------------------------------------------
// 3. cat_axe — chunky double-bit steel battle axe on wooden haft
// ---------------------------------------------------------------------------

function buildCatAxe() {
  const oak = makeMat('AxeOak', { color: [0.36, 0.175, 0.060], roughness: 0.60 });
  const oakDark = makeMat('AxeOakDark', { color: [0.19, 0.085, 0.032], roughness: 0.70 });
  const leather = makeMat('AxeLeather', { color: [0.13, 0.06, 0.03], roughness: 0.78 });
  const leatherLight = makeMat('AxeLeatherWrap', { color: [0.28, 0.13, 0.055], roughness: 0.70 });
  const steel = makeMat('AxeSteel', { color: [0.70, 0.77, 0.85], metallic: 1.0, roughness: 0.23 });
  const steelBright = makeMat('AxeEdge', { color: [0.94, 0.96, 0.99], metallic: 1.0, roughness: 0.12 });
  const steelDark = makeMat('AxeSocketShade', { color: [0.40, 0.47, 0.56], metallic: 1.0, roughness: 0.28 });
  const g = palGold('Axe');
  const blue = makeMat('AxeBlueWrap', { color: [0.035, 0.10, 0.42], roughness: 0.52, coat: 0.25 });

  const items = [];
  // haft: sturdy oak pole with gilded top finial, steel butt cap, leather + blue grips
  items.push(addCyl('Haft', 0.090, 2.94, [0, 0, -0.10], oak, { verts: 10 }));
  items.push(addCone('HaftTop', 0.105, 0.045, 0.24, [0, 0, 1.48], g.gold, { verts: 10 }));
  items.push(addCone('HaftButt', 0.12, 0.07, 0.20, [0, 0, -1.62], steelDark, { verts: 10 }));
  items.push(addTorus('HaftButtRing', 0.105, 0.034, [0, 0, -1.47], g.gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addCyl('LowerGrip', 0.120, 0.62, [0, 0, -1.06], leather, { verts: 10 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('GripWrap' + i, 0.122, 0.027, [0, 0, -1.28 + i * 0.145], leatherLight, { majorSeg: 20, minorSeg: 8 }));
  }
  // blue accent wrap below the head
  items.push(addCyl('BlueWrap', 0.118, 0.36, [0, 0, -0.38], blue, { verts: 10 }));
  items.push(addTorus('BlueWrapRing1', 0.122, 0.030, [0, 0, -0.53], g.goldBright, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('BlueWrapRing2', 0.122, 0.030, [0, 0, -0.23], g.goldBright, { majorSeg: 20, minorSeg: 8 }));

  // faceted double-bit blades (head centered z=0.72)
  const zc = 0.72;
  const baseStations = [
    { dz: -0.78, xi: 0.44, xo: 0.56, t: 0.022, ridge: 1.00 },
    { dz: -0.56, xi: 0.30, xo: 0.74, t: 0.052, ridge: 1.14 },
    { dz: -0.26, xi: 0.17, xo: 0.83, t: 0.070, ridge: 1.16 },
    { dz: 0.00, xi: 0.09, xo: 0.89, t: 0.080, ridge: 1.16 },
    { dz: 0.26, xi: 0.17, xo: 0.83, t: 0.070, ridge: 1.16 },
    { dz: 0.56, xi: 0.30, xo: 0.74, t: 0.052, ridge: 1.14 },
    { dz: 0.78, xi: 0.44, xo: 0.56, t: 0.022, ridge: 1.00 }
  ];
  const bitStations = baseStations.map(function (s) {
    return { z: zc + s.dz, xi: s.xi, xo: s.xo, t: s.t, ridge: s.ridge };
  });
  const edgeStations = baseStations.map(function (s) {
    const w = 0.085 + 0.075 * Math.max(0, 1 - Math.abs(s.dz) / 0.78);
    return { z: zc + s.dz, xi: s.xo - w, xo: s.xo + 0.015, ti: s.t * 0.92, to: 0.005 };
  });
  for (let side = -1; side <= 1; side += 2) {
    const tag = side > 0 ? 'R' : 'L';
    items.push(makeAxeBit('Blade' + tag, side, bitStations, steel));
    items.push(makeAxeEdge('BladeEdge' + tag, side, edgeStations, steelBright));
    // gold diamond cheek boss + rivets on both faces of each bit
    for (let f = -1; f <= 1; f += 2) {
      const yb = f * 0.098;
      items.push(addCube('CheekBoss' + tag + (f < 0 ? 'F' : 'B'), [0.235, 0.055, 0.235], [side * 0.255, yb, zc], g.gold, { rot: [0, Math.PI / 4, 0] }));
      items.push(addSphere('CheekRivetA' + tag + (f < 0 ? 'F' : 'B'), 0.052, [side * 0.205, f * 0.106, zc + 0.40], g.goldBright, { seg: 16, rings: 8 }));
      items.push(addSphere('CheekRivetB' + tag + (f < 0 ? 'F' : 'B'), 0.052, [side * 0.205, f * 0.106, zc - 0.40], g.goldBright, { seg: 16, rings: 8 }));
    }
  }

  // gilded socket collar + langets around the haft at the head
  items.push(makeLathe('Socket', [[0.34, 0.115], [0.42, 0.205], [0.72, 0.225], [1.02, 0.205], [1.10, 0.115]], 10, g.gold, false));
  items.push(addTorus('SocketRingTop', 0.205, 0.044, [0, 0, 1.04], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('SocketRingBot', 0.205, 0.044, [0, 0, 0.40], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('SocketRingMid', 0.232, 0.036, [0, 0, 0.72], g.goldBright, { majorSeg: 24, minorSeg: 8 }));
  // gold langet strips running down the haft
  items.push(addCube('LangetFront', [0.15, 0.055, 0.62], [0, -0.105, 0.12], g.gold));
  items.push(addCube('LangetBack', [0.15, 0.055, 0.62], [0, 0.105, 0.12], g.gold));
  items.push(addSphere('LangetRivet', 0.052, [0, -0.14, -0.10], g.goldBright, { seg: 16, rings: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 4. cat_bow — drawn recurve wooden bow with steel-tipped arrow and blue fletching
// Built in an "arrow points +Z" frame, then rolled 42 deg into the diagonal.
// ---------------------------------------------------------------------------

function buildCatBow() {
  const wood = makeMat('BowWood', { color: [0.27, 0.12, 0.035], roughness: 0.50, coat: 0.15 });
  const woodDark = makeMat('BowWoodDark', { color: [0.11, 0.048, 0.018], roughness: 0.62 });
  const leather = makeMat('BowGrip', { color: [0.12, 0.055, 0.025], roughness: 0.76 });
  const steel = makeMat('BowSteel', { color: [0.74, 0.81, 0.89], metallic: 1.0, roughness: 0.20 });
  const steelBright = makeMat('BowEdge', { color: [0.92, 0.95, 0.99], metallic: 1.0, roughness: 0.13 });
  const stringMat = makeMat('BowString', { color: [0.80, 0.76, 0.64], roughness: 0.72 });
  const blue = makeMat('BowFletchBlue', { color: [0.028, 0.10, 0.48], roughness: 0.50, coat: 0.25 });
  const blueLight = makeMat('BowFletchLight', { color: [0.09, 0.26, 0.78], roughness: 0.44, coat: 0.3 });
  const g = palGold('Bow');

  const items = [];
  // Bow limbs: long axis along X, belly pushed forward (+Z), tips sweeping back (-Z)
  // Full curve left tip -> grip -> right tip. Arrow travels along +Z at x=0.
  const limbPtsR = [
    [0.00, 0.06], [0.22, 0.03], [0.45, -0.06], [0.68, -0.20],
    [0.86, -0.38], [0.98, -0.60], [1.02, -0.78]
  ];
  const limbWR = [0.30, 0.265, 0.24, 0.215, 0.19, 0.16, 0.115];
  const limbPtsL = limbPtsR.slice(1).map(function (p) { return [-p[0], p[1]]; }).reverse();
  const limbWL = limbWR.slice(1).reverse();
  const fullPts = limbPtsL.concat(limbPtsR);
  const fullW = limbWL.concat(limbWR);
  items.push(makeSwept('BowLimbs', fullPts, fullW, 0.19, wood));
  // darker wood core stripe along the limbs for contrast
  const corePts = fullPts.map(function (p) { return [p[0] * 0.92, p[1] - 0.055 - 0.05 * Math.min(1, Math.abs(p[0]))]; });
  const coreW = fullW.map(function (w) { return w * 0.40; });
  items.push(makeSwept('BowLimbCore', corePts, coreW, 0.214, woodDark));

  // blue silk wraps on the limbs
  const wrapDefs = [
    { pts: [[0.41, -0.035], [0.46, -0.06], [0.51, -0.09]], w: [0.26, 0.255, 0.245] },
    { pts: [[0.85, -0.37], [0.89, -0.43], [0.93, -0.49]], w: [0.205, 0.195, 0.18] }
  ];
  for (let i = 0; i < wrapDefs.length; i++) {
    const wd = wrapDefs[i];
    items.push(makeSwept('LimbWrapR' + i, wd.pts, wd.w, 0.224, blue));
    const mir = wd.pts.map(function (p) { return [-p[0], p[1]]; }).reverse();
    const mirW = wd.w.slice().reverse();
    items.push(makeSwept('LimbWrapL' + i, mir, mirW, 0.224, blue));
  }

  // recurved limb tips with gold nocks
  items.push(addConeBetween('TipR', [0.96, 0, -0.60], [1.10, 0, -0.84], 0.095, 0.044, woodDark, { verts: 8 }));
  items.push(addConeBetween('TipL', [-0.96, 0, -0.60], [-1.10, 0, -0.84], 0.095, 0.044, woodDark, { verts: 8 }));
  items.push(addSphere('NockR', 0.078, [1.12, 0, -0.86], g.goldBright, { seg: 16, rings: 8 }));
  items.push(addSphere('NockL', 0.078, [-1.12, 0, -0.86], g.goldBright, { seg: 16, rings: 8 }));

  // leather wrapped riser / grip at center + gold accent bands
  items.push(addCube('Riser', [0.30, 0.24, 0.46], [0, 0, -0.02], woodDark));
  items.push(addCyl('Grip', 0.15, 0.40, [0, 0, -0.02], leather, { verts: 12 }));
  items.push(addTorus('GripBandTop', 0.155, 0.034, [0, 0, 0.16], g.gold, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('GripBandBot', 0.155, 0.034, [0, 0, -0.20], g.gold, { majorSeg: 20, minorSeg: 8 }));
  // blue silk wrap on grip center
  items.push(addCyl('GripBlue', 0.162, 0.13, [0, 0, -0.02], blue, { verts: 12 }));

  // bowstring pulled back to the nock point (string V)
  items.push(addRod('StringR', [1.12, 0, -0.86], [0, 0, -0.74], 0.026, stringMat, { verts: 6 }));
  items.push(addRod('StringL', [-1.12, 0, -0.86], [0, 0, -0.74], 0.026, stringMat, { verts: 6 }));

  // Arrow shaft along +Z at x=0 (passes in front of the riser)
  const arrowY = -0.22;
  items.push(addCyl('ArrowShaft', 0.052, 1.82, [0, arrowY, 0.25], wood, { verts: 10 }));
  items.push(addCyl('ArrowShaftCap', 0.060, 0.18, [0, arrowY, -0.48], g.gold, { verts: 10 }));
  items.push(addSphere('ArrowNock', 0.072, [0, arrowY, -0.69], g.goldBright, { seg: 18, rings: 10 }));

  // bold blue feather fletching: two swept vanes flanking the shaft in the icon plane
  const fletchR = makeLeaf('FletchR', [0.025, -0.58], [0.025, -0.12], 0.30, 0.060, -0.22, blue, { seg: 10 });
  fletchR.location = [0, arrowY, 0];
  const fletchL = makeLeaf('FletchL', [-0.025, -0.58], [-0.025, -0.12], 0.30, 0.060, 0.22, blue, { seg: 10 });
  fletchL.location = [0, arrowY, 0];
  const fletchRI = makeLeaf('FletchRInner', [0.03, -0.54], [0.03, -0.18], 0.12, 0.072, -0.19, blueLight, { seg: 10 });
  fletchRI.location = [0, arrowY - 0.008, 0];
  const fletchLI = makeLeaf('FletchLInner', [-0.03, -0.54], [-0.03, -0.18], 0.12, 0.072, 0.19, blueLight, { seg: 10 });
  fletchLI.location = [0, arrowY - 0.008, 0];
  items.push(fletchR, fletchL, fletchRI, fletchLI);
  // gold fletching bindings
  items.push(addTorus('FletchBindTop', 0.062, 0.022, [0, arrowY, -0.13], g.goldBright, { majorSeg: 18, minorSeg: 8 }));
  items.push(addTorus('FletchBindBot', 0.062, 0.022, [0, arrowY, -0.57], g.goldBright, { majorSeg: 18, minorSeg: 8 }));

  // chunky steel broadhead arrowhead
  const headStations = [
    { x: 0.0, z: 1.08, hw: 0.070, t: 0.030 },
    { x: 0.0, z: 1.25, hw: 0.205, t: 0.062 },
    { x: 0.0, z: 1.50, hw: 0.230, t: 0.068 },
    { x: 0.0, z: 1.77, hw: 0.155, t: 0.050 },
    { x: 0.0, z: 2.02, hw: 0.004, t: 0.010 }
  ];
  const head = makeBlade('Arrowhead', headStations, steel);
  head.location = [0, arrowY, 0];
  const edgeR = headStations.map(function (s) {
    return { x: s.x + s.hw * 0.82, z: s.z, hw: Math.max(0.001, s.hw * 0.18), t: s.t + 0.010 };
  });
  const edgeL = headStations.map(function (s) {
    return { x: s.x - s.hw * 0.82, z: s.z, hw: Math.max(0.001, s.hw * 0.18), t: s.t + 0.010 };
  });
  const headEdgeR = makeBlade('ArrowheadEdgeR', edgeR, steelBright);
  headEdgeR.location = [0, arrowY, 0];
  const headEdgeL = makeBlade('ArrowheadEdgeL', edgeL, steelBright);
  headEdgeL.location = [0, arrowY, 0];
  items.push(head, headEdgeR, headEdgeL);
  items.push(addTorus('ArrowheadCollar', 0.082, 0.032, [0, arrowY, 1.10], g.gold, { majorSeg: 18, minorSeg: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// 5. cat_tome — chunky violet/blue spellbook with bold golden compass star
// ---------------------------------------------------------------------------

function buildCatTome() {
  const violet = makeMat('TomeViolet', { color: [0.085, 0.022, 0.25], roughness: 0.46, coat: 0.30 });
  const violetLight = makeMat('TomePanel', { color: [0.17, 0.055, 0.48], roughness: 0.42, coat: 0.35 });
  const blue = makeMat('TomeSpineBlue', { color: [0.012, 0.032, 0.20], roughness: 0.42, coat: 0.35 });
  const blueLight = makeMat('TomeSpineTrim', { color: [0.035, 0.09, 0.42], roughness: 0.36, coat: 0.4 });
  const pages = makeMat('TomePages', { color: [0.62, 0.53, 0.34], roughness: 0.72 });
  const pagesShade = makeMat('TomePagesShade', { color: [0.40, 0.32, 0.19], roughness: 0.78 });
  // slightly less mirror-like gold so flat cover fittings stay warm and bright under the studio key
  const g = {
    gold: makeMat('TomeGold', { color: [1.0, 0.68, 0.18], metallic: 0.72, roughness: 0.26, coat: 0.15 }),
    goldBright: makeMat('TomeGoldBright', { color: [1.0, 0.83, 0.40], metallic: 0.78, roughness: 0.18, coat: 0.2 })
  };
  const gem = makeMat('TomeStarCore', { color: [1.0, 0.46, 0.07], roughness: 0.18, coat: 0.5, emission: [1.0, 0.42, 0.045], emission_strength: 1.35 });
  const gemBlue = makeMat('TomeClaspGem', { color: [0.025, 0.15, 0.82], roughness: 0.06, coat: 1.0, emission: [0.03, 0.16, 0.9], emission_strength: 0.5 });

  const items = [];
  // page block between the covers
  items.push(addCube('PageBlock', [1.20, 0.40, 1.48], [0.05, 0, 0], pages));
  // page fore-edge grooves for stacked-paper read
  for (let i = 0; i < 3; i++) {
    items.push(addCube('PageLine' + i, [0.014, 0.42, 0.038], [0.655, 0, -0.46 + i * 0.46], pagesShade));
  }
  // front and back covers (deep violet, slightly larger than pages)
  items.push(addCube('BackCover', [1.38, 0.10, 1.70], [0.0, 0.27, 0], blue));
  items.push(addCube('FrontCover', [1.38, 0.10, 1.70], [0.0, -0.27, 0], violet));
  // raised violet decorative panel on the front cover
  items.push(addCube('CoverPanel', [1.16, 0.05, 1.44], [0.05, -0.335, 0], violetLight));
  // gold inner frame bars around the panel
  items.push(addCube('FrameTop', [1.10, 0.055, 0.065], [0.05, -0.355, 0.655], g.gold));
  items.push(addCube('FrameBottom', [1.10, 0.055, 0.065], [0.05, -0.355, -0.655], g.gold));
  items.push(addCube('FrameLeft', [0.065, 0.055, 1.25], [-0.495, -0.355, 0], g.gold));
  items.push(addCube('FrameRight', [0.065, 0.055, 1.25], [0.595, -0.355, 0], g.gold));

  // deep blue rounded spine on the left with gold raised ribs
  items.push(addCube('Spine', [0.22, 0.66, 1.72], [-0.70, 0, 0], blue));
  items.push(addCyl('SpineRoll', 0.115, 1.72, [-0.79, 0, 0], blueLight, { verts: 10 }));
  for (let i = 0; i < 4; i++) {
    items.push(addCube('SpineRib' + i, [0.26, 0.70, 0.080], [-0.71, 0, -0.63 + i * 0.42], g.gold));
  }
  items.push(addCube('SpineCapTop', [0.26, 0.70, 0.095], [-0.71, 0, 0.82], g.goldBright));
  items.push(addCube('SpineCapBot', [0.26, 0.70, 0.095], [-0.71, 0, -0.82], g.goldBright));

  // gold corner protectors on the right fore-edge corners
  items.push(addCube('CornerTop', [0.20, 0.50, 0.20], [0.62, -0.10, 0.76], g.gold));
  items.push(addCube('CornerBot', [0.20, 0.50, 0.20], [0.62, -0.10, -0.76], g.gold));
  items.push(addCube('CornerFrontTop', [0.19, 0.065, 0.19], [0.635, -0.348, 0.785], g.goldBright));
  items.push(addCube('CornerFrontBot', [0.19, 0.065, 0.19], [0.635, -0.348, -0.785], g.goldBright));
  // gold clasp on the fore-edge middle with a blue gem
  items.push(addCube('Clasp', [0.19, 0.50, 0.25], [0.66, -0.10, 0.0], g.gold));
  items.push(addCube('ClaspFace', [0.22, 0.075, 0.29], [0.665, -0.348, 0.0], g.goldBright));
  items.push(addSphere('ClaspGem', 0.075, [0.665, -0.39, 0.0], gemBlue, { seg: 18, rings: 10 }));

  // bold faceted gold 8-point compass star filling the cover
  const scx = 0.05;
  const scz = 0.0;
  items.push(makeCompassStar('StarBase', scx, scz, 0.55, 0.35, 0.17, -0.405, -0.35, g.goldBright));
  items.push(makeCompassStarFaceted('StarTop', scx, scz, 0.49, 0.31, 0.15, -0.435, -0.575, g.gold));
  // glowing amber core with gold bezel
  items.push(addTorus('StarBezel', 0.125, 0.042, [scx, -0.563, scz], g.gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 24, minorSeg: 8 }));
  items.push(addSphere('StarCore', 0.098, [scx, -0.57, scz], gem, { seg: 22, rings: 12 }));

  // book sits upright; yaw it slightly so the fore-edge page block reads in 3/4
  rotateItemsZ(items, -24);
  return items;
}

// ---------------------------------------------------------------------------
// 6. cat_consumable — round red/amber potion flask with gold collar + cork
// ---------------------------------------------------------------------------

function buildCatConsumable() {
  const glass = makeMat('RubyGlass', { color: [0.50, 0.055, 0.02], transmission: 0.30, roughness: 0.09, ior: 1.46, coat: 0.9 });
  const elixir = makeMat('RubyElixir', { color: [0.86, 0.14, 0.02], roughness: 0.16, transmission: 0.08, emission: [1.0, 0.19, 0.02], emission_strength: 1.55 });
  const amberGlow = makeMat('AmberGlow', { color: [1.0, 0.46, 0.05], roughness: 0.14, emission: [1.0, 0.42, 0.035], emission_strength: 1.9 });
  const amberGem = makeMat('AmberGem', { color: [1.0, 0.38, 0.04], roughness: 0.07, coat: 1.0, emission: [1.0, 0.32, 0.025], emission_strength: 1.1 });
  const g = palGold('Flask');
  const cork = makeMat('FlaskCork', { color: [0.44, 0.27, 0.125], roughness: 0.86 });
  const corkDark = makeMat('FlaskCorkDark', { color: [0.28, 0.16, 0.07], roughness: 0.88 });

  const items = [];
  // round faceted 12-sided bulbous flask
  const glassProfile = [
    [-1.24, 0.0], [-1.14, 0.32], [-0.88, 0.58], [-0.46, 0.74],
    [-0.04, 0.74], [0.28, 0.56], [0.46, 0.32], [0.56, 0.21],
    [0.82, 0.21], [0.86, 0.0]
  ];
  items.push(makeLathe('GlassFlask', glassProfile, 12, glass, false));
  // glowing red/amber elixir inside
  const liquidProfile = [
    [-1.10, 0.0], [-1.02, 0.26], [-0.80, 0.48], [-0.44, 0.62],
    [-0.06, 0.62], [0.20, 0.45], [0.34, 0.24], [0.40, 0.0]
  ];
  items.push(makeLathe('Elixir', liquidProfile, 12, elixir, false));
  // amber upper "aura" meniscus inside
  items.push(makeLathe('ElixirAura', [
    [0.02, 0.0], [0.08, 0.30], [0.24, 0.34], [0.36, 0.18], [0.42, 0.0]
  ], 12, amberGlow, false));
  // glowing bubbles
  items.push(addSphere('Bubble1', 0.085, [-0.18, -0.24, -0.62], amberGlow, { seg: 18, rings: 10 }));
  items.push(addSphere('Bubble2', 0.060, [0.24, -0.16, -0.34], amberGlow, { seg: 18, rings: 10 }));
  items.push(addSphere('Bubble3', 0.048, [0.04, 0.26, -0.78], amberGlow, { seg: 16, rings: 8 }));
  items.push(addSphere('Bubble4', 0.040, [-0.26, 0.14, -0.26], amberGlow, { seg: 16, rings: 8 }));

  // gold collar around the neck
  items.push(makeLathe('NeckCollar', [
    [0.40, 0.23], [0.47, 0.34], [0.60, 0.345], [0.69, 0.27], [0.72, 0.21]
  ], 12, g.gold, false));
  items.push(addTorus('CollarRingBot', 0.325, 0.048, [0, 0, 0.47], g.goldBright, { majorSeg: 26, minorSeg: 8 }));
  items.push(addTorus('CollarRingTop', 0.285, 0.042, [0, 0, 0.67], g.goldBright, { majorSeg: 26, minorSeg: 8 }));
  // amber jewel on collar front
  items.push(addSphere('CollarGem', 0.085, [0, -0.335, 0.575], amberGem, { seg: 20, rings: 10 }));
  items.push(addTorus('CollarGemBezel', 0.092, 0.030, [0, -0.33, 0.575], g.goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  // chunky cork stopper with a flared head
  items.push(makeLathe('CorkStopper', [
    [0.70, 0.15], [0.76, 0.24], [0.98, 0.27], [1.12, 0.19], [1.17, 0.0]
  ], 12, cork, false));
  items.push(addTorus('CorkBand', 0.262, 0.040, [0, 0, 0.82], g.gold, { majorSeg: 24, minorSeg: 8 }));
  items.push(addTorus('CorkRim', 0.238, 0.032, [0, 0, 1.04], corkDark, { majorSeg: 24, minorSeg: 8 }));

  // gold belt band wrapping the round belly (embedded snugly against the faceted glass)
  items.push(addTorus('BellyBand', 0.735, 0.058, [0, 0, -0.42], g.gold, { majorSeg: 32, minorSeg: 10 }));
  items.push(addSphere('BellyClaspStud', 0.070, [0, -0.785, -0.42], g.goldBright, { seg: 18, rings: 9 }));

  return items;
}

// ---------------------------------------------------------------------------
// 7. cat_accessory — chunky gold ring with big faceted blue sapphire
// ---------------------------------------------------------------------------

function buildCatAccessory() {
  const g = palGold('Ring');
  const goldDeep = makeMat('RingGoldDeep', { color: [0.78, 0.50, 0.12], metallic: 1.0, roughness: 0.28 });
  const gem = makeMat('RingSapphire', { color: [0.006, 0.038, 0.44], roughness: 0.05, coat: 1.0, emission: [0.010, 0.055, 0.55], emission_strength: 0.35 });

  const items = [];
  // chunky gold band (facing viewer, torus in XZ plane)
  items.push(addTorus('GoldBand', 0.56, 0.175, [0, 0, 0], g.gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 34, minorSeg: 14 }));
  // raised bright ridge rings along the outer faces of the band for an engraved look
  items.push(addTorus('BandRidgeFront', 0.59, 0.045, [0, -0.125, 0], g.goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 34, minorSeg: 8 }));
  items.push(addTorus('BandRidgeBack', 0.59, 0.045, [0, 0.125, 0], g.goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 34, minorSeg: 8 }));
  items.push(addTorus('BandInner', 0.42, 0.060, [0, 0, 0], goldDeep, { rot: [Math.PI / 2, 0, 0], majorSeg: 30, minorSeg: 8 }));

  // gold crown/cup setting at top of band (band top sits at z ~ 0.735)
  const cupZ = 0.75;
  items.push(makeLathe('GemCup', [
    [cupZ - 0.05, 0.14], [cupZ, 0.26], [cupZ + 0.10, 0.305], [cupZ + 0.17, 0.29]
  ], 12, g.gold, false));
  items.push(addTorus('CupRim', 0.293, 0.050, [0, 0, cupZ + 0.09], g.goldBright, { majorSeg: 26, minorSeg: 8 }));
  // solid inner gold seat filling the gap between cup rim and gem base
  items.push(makeLathe('GemSeat', [
    [cupZ + 0.10, 0.29], [cupZ + 0.16, 0.25], [cupZ + 0.25, 0.205], [cupZ + 0.31, 0.18]
  ], 12, goldDeep, false));
  // little shoulder flourishes flanking the setting
  items.push(addSphere('ShoulderBeadL', 0.095, [-0.44, 0, cupZ - 0.20], g.goldBright, { seg: 18, rings: 9 }));
  items.push(addSphere('ShoulderBeadR', 0.095, [0.44, 0, cupZ - 0.20], g.goldBright, { seg: 18, rings: 9 }));
  items.push(addTorus('ShoulderSwirlL', 0.115, 0.042, [-0.50, 0, cupZ - 0.36], g.gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('ShoulderSwirlR', 0.115, 0.042, [0.50, 0, cupZ - 0.36], g.gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  // large faceted brilliant-cut sapphire (flat table top, deep saturated blue)
  const gemBase = cupZ + 0.04;
  items.push(makeLathe('Sapphire', [
    [gemBase, 0.0],
    [gemBase + 0.09, 0.16],
    [gemBase + 0.20, 0.29],
    [gemBase + 0.31, 0.305],
    [gemBase + 0.42, 0.21],
    [gemBase + 0.50, 0.105]
  ], 10, gem, false));

  // gold prongs cradling the gem
  for (let i = 0; i < 4; i++) {
    const ang = (i * Math.PI) / 2 + Math.PI / 4;
    const dx = Math.cos(ang);
    const dy = Math.sin(ang);
    items.push(addConeBetween('ProngBase' + i,
      [dx * 0.295, dy * 0.295, cupZ + 0.08],
      [dx * 0.285, dy * 0.285, cupZ + 0.33],
      0.064, 0.048, g.goldBright, { verts: 8 }));
    items.push(addSphere('ProngTip' + i, 0.054, [dx * 0.272, dy * 0.272, cupZ + 0.385], g.goldBright, { seg: 14, rings: 8 }));
  }

  // slight yaw so the ring band's thickness reads, then rolled 42 by the driver
  rotateItemsZ(items, -12);
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'cat_sword', build: buildCatSword, out: 'icon_cat_sword.png' },
  { id: 'cat_lance', build: buildCatLance, out: 'icon_cat_lance.png' },
  { id: 'cat_axe', build: buildCatAxe, out: 'icon_cat_axe.png' },
  { id: 'cat_bow', build: buildCatBow, out: 'icon_cat_bow.png' },
  { id: 'cat_tome', build: buildCatTome, out: 'icon_cat_tome.png' },
  { id: 'cat_consumable', build: buildCatConsumable, out: 'icon_cat_consumable.png' },
  { id: 'cat_accessory', build: buildCatAccessory, out: 'icon_cat_accessory.png' }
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
  path: '/tmp/baku_qa/sheet_icons_categories.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_categories.png', count: rendered.length };
