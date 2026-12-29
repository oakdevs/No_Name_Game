import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared with tools/baku/render_item_icons.js)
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

// Lathe along +Y (front = -Y, back = +Y). profile = [[y, radius], ...] front to back.
function makeLatheY(name, profile, sides, mat, smooth) {
  const verts = [];
  const rings = [];
  for (let i = 0; i < profile.length; i++) {
    const y = profile[i][0];
    const r = profile[i][1];
    if (r < 1e-5) {
      const idx = verts.length;
      verts.push([0, y, 0]);
      rings.push({ single: idx });
    } else {
      const start = verts.length;
      for (let s = 0; s < sides; s++) {
        const a = (2 * Math.PI * s) / sides;
        verts.push([Math.cos(a) * r, y, Math.sin(a) * r]);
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
        faces.push([A.start + s, B.start + s, B.start + s2, A.start + s2]);
      }
    } else if (A.single !== undefined && B.count) {
      for (let s = 0; s < sides; s++) {
        const s2 = (s + 1) % sides;
        faces.push([A.single, B.start + s, B.start + s2]);
      }
    } else if (A.count && B.single !== undefined) {
      for (let s = 0; s < sides; s++) {
        const s2 = (s + 1) % sides;
        faces.push([A.start + s, B.single, A.start + s2]);
      }
    }
  }
  return makeMeshObj(name, verts, faces, mat, smooth);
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

// Beveled, optionally bent extruded plaque. pts = CCW outline in XZ viewed from -Y.
function makeBeveledPoly(name, pts, mat, o) {
  o = o || {};
  const n = pts.length;
  const t = o.thickness !== undefined ? o.thickness : 0.3;
  const b = o.bevel !== undefined ? o.bevel : 0.05;
  const inset = o.inset !== undefined ? o.inset : 0.05;
  const yc = o.y !== undefined ? o.y : 0;
  const bendK = o.bendK || 0;
  let cx = 0;
  let cz = 0;
  if (o.cx !== undefined) cx = o.cx;
  else { for (let i = 0; i < n; i++) cx += pts[i][0]; cx /= n; }
  if (o.cz !== undefined) cz = o.cz;
  else { for (let i = 0; i < n; i++) cz += pts[i][1]; cz /= n; }

  const warp = function (x, y, z) {
    return [x, y + bendK * x * x, z];
  };
  const ringDefs = [
    { s: 1 - inset, y: yc - t * 0.5 },
    { s: 1, y: yc - t * 0.5 + b },
    { s: 1, y: yc + t * 0.5 - b },
    { s: 1 - inset, y: yc + t * 0.5 }
  ];
  const verts = [];
  const ringStart = [];
  for (let r = 0; r < ringDefs.length; r++) {
    ringStart.push(verts.length);
    for (let i = 0; i < n; i++) {
      const x = cx + (pts[i][0] - cx) * ringDefs[r].s;
      const z = cz + (pts[i][1] - cz) * ringDefs[r].s;
      verts.push(warp(x, ringDefs[r].y, z));
    }
  }
  const cfIdx = verts.length;
  verts.push(warp(cx, yc - t * 0.5, cz));
  const cbIdx = verts.length;
  verts.push(warp(cx, yc + t * 0.5, cz));

  const faces = [];
  const r0 = ringStart[0];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([cfIdx, r0 + i, r0 + i2]);
  }
  for (let r = 0; r < ringDefs.length - 1; r++) {
    const A = ringStart[r];
    const B = ringStart[r + 1];
    for (let i = 0; i < n; i++) {
      const i2 = (i + 1) % n;
      faces.push([A + i, B + i, B + i2, A + i2]);
    }
  }
  const r3 = ringStart[ringDefs.length - 1];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([cbIdx, r3 + i2, r3 + i]);
  }
  return makeMeshObj(name, verts, faces, mat, o.smooth || false);
}

function scalePts(pts, s, cx, cz) {
  const out = [];
  for (let i = 0; i < pts.length; i++) {
    out.push([cx + (pts[i][0] - cx) * s, cz + (pts[i][1] - cz) * s]);
  }
  return out;
}

function regularPoly(radius, sides, cx, cz, rotDeg) {
  const out = [];
  const rot = (rotDeg || 0) * Math.PI / 180;
  for (let i = 0; i < sides; i++) {
    const a = (2 * Math.PI * i) / sides + rot;
    out.push([cx + Math.cos(a) * radius, cz + Math.sin(a) * radius]);
  }
  return out;
}

// Puffed heart / pillow loft from CCW XZ outline. layers = [{y, s}] front to back.
function makePuffed(name, pts, layers, mat, smooth) {
  const n = pts.length;
  let cx = 0;
  let cz = 0;
  for (let i = 0; i < n; i++) { cx += pts[i][0]; cz += pts[i][1]; }
  cx /= n; cz /= n;
  const verts = [];
  const ringStart = [];
  for (let r = 0; r < layers.length; r++) {
    ringStart.push(verts.length);
    for (let i = 0; i < n; i++) {
      verts.push([
        cx + (pts[i][0] - cx) * layers[r].s,
        layers[r].y,
        cz + (pts[i][1] - cz) * layers[r].s
      ]);
    }
  }
  const frontY = layers[0].y - 0.02;
  const backY = layers[layers.length - 1].y + 0.02;
  const cf = verts.length;
  verts.push([cx, frontY, cz]);
  const cb = verts.length;
  verts.push([cx, backY, cz]);
  const faces = [];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([cf, ringStart[0] + i, ringStart[0] + i2]);
  }
  for (let r = 0; r < layers.length - 1; r++) {
    const A = ringStart[r];
    const B = ringStart[r + 1];
    for (let i = 0; i < n; i++) {
      const i2 = (i + 1) % n;
      faces.push([A + i, B + i, B + i2, A + i2]);
    }
  }
  const last = ringStart[layers.length - 1];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([cb, last + i2, last + i]);
  }
  return makeMeshObj(name, verts, faces, mat, smooth);
}

// Faceted radial spike lying in the XZ plane with a diamond cross-section.
function makeSpike(name, angleDeg, rBase, rTip, halfW, halfT, mat, yOff) {
  const a = (angleDeg * Math.PI) / 180;
  const ux = Math.cos(a);
  const uz = Math.sin(a);
  const vx = -Math.sin(a);
  const vz = Math.cos(a);
  const y0 = yOff || 0;
  const bx = ux * rBase;
  const bz = uz * rBase;
  const tx = ux * rTip;
  const tz = uz * rTip;
  const verts = [
    [bx + vx * halfW, y0, bz + vz * halfW],
    [bx, y0 + halfT, bz],
    [bx - vx * halfW, y0, bz - vz * halfW],
    [bx, y0 - halfT, bz],
    [tx, y0, tz]
  ];
  const faces = [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4], [3, 2, 1, 0]];
  return makeMeshObj(name, verts, faces, mat, false);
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
// 1. Boot (flier family badge) - tan leather winged boot
// ---------------------------------------------------------------------------

function buildBoot() {
  const tan = makeMat('BootTanLeather', { color: [0.36, 0.16, 0.055], roughness: 0.50, coat: 0.14 });
  const tanLight = makeMat('BootLightLeather', { color: [0.56, 0.30, 0.105], roughness: 0.46, coat: 0.16 });
  const tanDark = makeMat('BootDarkLeather', { color: [0.14, 0.055, 0.025], roughness: 0.58, coat: 0.08 });
  const sole = makeMat('BootSole', { color: [0.045, 0.038, 0.036], roughness: 0.62 });
  const inside = makeMat('BootInside', { color: [0.02, 0.012, 0.01], roughness: 0.9 });
  const gold = makeMat('BootWingGold', { color: [0.90, 0.48, 0.08], metallic: 0.78, roughness: 0.27 });
  const goldBright = makeMat('BootWingGoldBright', { color: [1.0, 0.66, 0.16], metallic: 0.78, roughness: 0.22 });
  const cream = makeMat('BootWingCream', { color: [0.92, 0.74, 0.42], metallic: 0.20, roughness: 0.42 });

  const items = [];
  // chunky dark sole, lighter welt strip and heel block
  items.push(makeBeveledPoly('Sole', [
    [-0.68, -1.07], [0.78, -1.07], [0.97, -0.99], [1.04, -0.86], [0.96, -0.79], [-0.68, -0.80]
  ], sole, { thickness: 0.62, bevel: 0.055, inset: 0.035, y: 0 }));
  items.push(addCube('Heel', [0.46, 0.60, 0.20], [-0.42, 0, -1.12], sole));
  // boot side silhouette (X = toe, Z = up), CCW viewed from -Y
  const body = [
    [-0.62, -0.95], [0.70, -0.95], [0.90, -0.89], [1.00, -0.74], [0.98, -0.58],
    [0.86, -0.44], [0.66, -0.36], [0.45, -0.26], [0.28, -0.12], [0.20, 0.08],
    [0.16, 0.30], [0.19, 0.62], [-0.30, 0.62], [-0.33, 0.42], [-0.36, 0.20],
    [-0.43, 0.02], [-0.58, -0.12], [-0.68, -0.34], [-0.68, -0.62], [-0.62, -0.85]
  ];
  items.push(makeBeveledPoly('BootBody', body, tan, { thickness: 0.52, bevel: 0.10, inset: 0.045, y: 0 }));
  // lighter reinforced toe cap wrapping the toe
  const toe = [
    [0.74, -0.96], [0.92, -0.90], [1.02, -0.75], [1.00, -0.58], [0.86, -0.44],
    [0.62, -0.37], [0.49, -0.48], [0.48, -0.76], [0.60, -0.93]
  ];
  items.push(makeBeveledPoly('ToeCap', toe, tanLight, { thickness: 0.575, bevel: 0.055, inset: 0.045, y: 0 }));
  // flared dark cuff at top of shaft
  const cuff = [
    [-0.40, 0.56], [0.26, 0.56], [0.33, 0.80], [0.23, 0.90], [-0.30, 0.90], [-0.44, 0.78]
  ];
  items.push(makeBeveledPoly('Cuff', cuff, tanDark, { thickness: 0.63, bevel: 0.075, inset: 0.05, y: 0 }));
  // dark boot opening on top
  items.push(addCyl('Opening', 0.30, 0.035, [-0.05, 0, 0.885], inside, { verts: 20, scale: [1.0, 0.66, 1] }));
  // ankle strap + gold buckle on the side face
  const strap = [[-0.43, 0.01], [0.24, 0.01], [0.25, 0.27], [-0.42, 0.27]];
  items.push(makeBeveledPoly('Strap', strap, tanDark, { thickness: 0.60, bevel: 0.04, inset: 0.03, y: 0 }));
  items.push(addCube('BuckleFrame', [0.24, 0.06, 0.27], [0.02, -0.325, 0.15], gold));
  items.push(addCube('BuckleInset', [0.125, 0.03, 0.15], [0.02, -0.35, 0.15], tanDark));
  items.push(addCube('BucklePin', [0.04, 0.045, 0.20], [0.02, -0.345, 0.15], goldBright));
  // swift golden wing mounted on the side, sweeping up-left
  const wingY = -0.30;
  items.push(makeLeaf('WingFeatherLow', [-0.34, 0.02], [-1.04, 0.10], 0.27, 0.10, -0.05, gold, { seg: 14, yOffset: wingY }));
  items.push(makeLeaf('WingFeatherMid', [-0.34, 0.10], [-1.20, 0.44], 0.30, 0.105, -0.10, gold, { seg: 14, yOffset: wingY }));
  items.push(makeLeaf('WingFeatherTop', [-0.32, 0.18], [-1.14, 0.90], 0.32, 0.11, -0.12, goldBright, { seg: 14, yOffset: wingY }));
  items.push(makeLeaf('WingCovert', [-0.33, 0.12], [-0.92, 0.54], 0.17, 0.125, -0.055, cream, { seg: 12, yOffset: wingY - 0.02 }));
  // gold wing root clasp
  items.push(addSphere('WingHub', 0.105, [-0.33, -0.315, 0.11], goldBright, { seg: 18, rings: 10, scale: [1, 0.75, 1] }));
  return items;
}

// ---------------------------------------------------------------------------
// 2. Effective (effectiveness starburst badge)
// ---------------------------------------------------------------------------

function buildEffective() {
  const gold = makeMat('BurstGold', { color: [0.90, 0.48, 0.065], metallic: 0.78, roughness: 0.31 });
  const goldBright = makeMat('BurstGoldBright', { color: [1.0, 0.62, 0.12], metallic: 0.70, roughness: 0.30 });
  const goldDeep = makeMat('BurstGoldDeep', { color: [0.60, 0.28, 0.035], metallic: 0.78, roughness: 0.36 });
  const coreMat = makeMat('BurstCore', { color: [0.95, 0.32, 0.015], metallic: 0.12, roughness: 0.24, coat: 0.5, emission: [1.0, 0.34, 0.02], emission_strength: 0.55 });
  const heartMat = makeMat('BurstHeart', { color: [1.0, 0.80, 0.30], roughness: 0.22, emission: [1.0, 0.68, 0.18], emission_strength: 0.9 });

  const items = [];
  // 8 minor rays behind
  for (let k = 0; k < 8; k++) {
    items.push(makeSpike('RayMinor' + k, 22.5 + k * 45, 0.24, 0.62, 0.125, 0.09, goldDeep, 0.11));
  }
  // 4 diagonal spikes
  for (let k = 0; k < 4; k++) {
    items.push(makeSpike('SpikeDiag' + k, 45 + k * 90, 0.21, 0.82, 0.23, 0.125, goldBright, 0.01));
  }
  // 4 long cardinal spikes
  for (let k = 0; k < 4; k++) {
    items.push(makeSpike('SpikeMain' + k, k * 90, 0.20, 1.03, 0.285, 0.145, gold, -0.02));
  }
  // gold bezel ring
  items.push(addTorus('Bezel', 0.26, 0.068, [0, -0.07, 0], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 10 }));
  // faceted amber sun jewel core
  items.push(makeLatheY('SunJewel', [
    [-0.38, 0.0], [-0.30, 0.105], [-0.14, 0.22], [0.02, 0.25], [0.13, 0.16], [0.18, 0.0]
  ], 10, coreMat, false));
  // hot golden inner facet
  items.push(makeLatheY('SunHeart', [
    [-0.44, 0.0], [-0.37, 0.075], [-0.29, 0.105], [-0.24, 0.0]
  ], 4, heartMat, false));
  return items;
}

// ---------------------------------------------------------------------------
// 3. HP Heart - glossy red puffed heart
// ---------------------------------------------------------------------------

function heartOutline() {
  const pts = [];
  const cxL = 0.48;
  const czL = 0.44;
  const R = 0.50;
  const aStart = (-38 * Math.PI) / 180;
  const aCleft = Math.acos(-cxL / R);
  const tip = [0, -0.98];
  // bottom -> right lower side (quadratic bezier)
  const pr = [cxL + R * Math.cos(aStart), czL + R * Math.sin(aStart)];
  const ctrlR = [0.64, -0.50];
  const nSide = 7;
  for (let i = 0; i < nSide; i++) {
    const t = i / nSide;
    const u = 1 - t;
    pts.push([
      u * u * tip[0] + 2 * u * t * ctrlR[0] + t * t * pr[0],
      u * u * tip[1] + 2 * u * t * ctrlR[1] + t * t * pr[1]
    ]);
  }
  // right lobe arc from aStart CCW to aCleft
  const nLobe = 18;
  for (let i = 0; i <= nLobe; i++) {
    const a = aStart + (aCleft - aStart) * (i / nLobe);
    pts.push([cxL + R * Math.cos(a), czL + R * Math.sin(a)]);
  }
  // left lobe arc from (PI - aCleft) CCW to (PI + 38deg), skip duplicate cleft point
  const pl = [-pr[0], pr[1]];
  const ctrlL = [-0.64, -0.50];
  const aLStart = Math.PI - aCleft;
  const aLEnd = Math.PI - aStart;
  for (let i = 1; i <= nLobe; i++) {
    const a = aLStart + (aLEnd - aLStart) * (i / nLobe);
    pts.push([-cxL + R * Math.cos(a), czL + R * Math.sin(a)]);
  }
  // left lower side back to tip (quadratic bezier)
  for (let i = 1; i <= nSide; i++) {
    const t = i / nSide;
    const u = 1 - t;
    pts.push([
      u * u * pl[0] + 2 * u * t * ctrlL[0] + t * t * tip[0],
      u * u * pl[1] + 2 * u * t * ctrlL[1] + t * t * tip[1]
    ]);
  }
  return pts;
}

function buildHpHeart() {
  const ruby = makeMat('HeartRuby', { color: [0.50, 0.005, 0.016], roughness: 0.15, coat: 1.0, coat_rough: 0.03, emission: [0.55, 0.006, 0.018], emission_strength: 0.08 });
  const points = heartOutline();
  const layers = [
    { y: -0.44, s: 0.14 }, { y: -0.37, s: 0.52 }, { y: -0.26, s: 0.83 },
    { y: -0.10, s: 0.97 }, { y: 0.06, s: 1.0 }, { y: 0.22, s: 0.87 },
    { y: 0.34, s: 0.60 }, { y: 0.42, s: 0.22 }
  ];
  const items = [];
  items.push(makePuffed('HeartBody', points, layers, ruby, true));
  return items;
}

// ---------------------------------------------------------------------------
// 4. Shield - blue/gold knight's heater shield
// ---------------------------------------------------------------------------

function buildShield() {
  const gold = makeMat('ShieldGold', { color: [0.88, 0.45, 0.065], metallic: 0.80, roughness: 0.30 });
  const goldBright = makeMat('ShieldGoldBright', { color: [1.0, 0.62, 0.14], metallic: 0.80, roughness: 0.24 });
  const blue = makeMat('ShieldBlueEnamel', { color: [0.015, 0.10, 0.46], roughness: 0.22, coat: 0.65, emission: [0.02, 0.12, 0.55], emission_strength: 0.20 });
  const gem = makeMat('ShieldGem', { color: [0.02, 0.20, 0.85], roughness: 0.08, coat: 1.0, emission: [0.05, 0.28, 0.95], emission_strength: 0.35 });

  // heater shield outline, CCW viewed from -Y (bottom -> right -> top -> left)
  const outline = [
    [0, -0.74], [0.19, -0.60], [0.36, -0.40], [0.49, -0.18], [0.575, 0.06],
    [0.60, 0.30], [0.56, 0.57], [0.30, 0.64], [0, 0.66],
    [-0.30, 0.64], [-0.56, 0.57], [-0.60, 0.30], [-0.575, 0.06], [-0.49, -0.18],
    [-0.36, -0.40], [-0.19, -0.60]
  ];
  const bendK = 0.34;
  const yFieldFront = -0.205;
  const items = [];
  // gold backing / rim
  items.push(makeBeveledPoly('ShieldRim', outline, gold, { thickness: 0.27, bevel: 0.06, inset: 0.045, y: -0.02, bendK: bendK }));
  // blue enamel field
  items.push(makeBeveledPoly('ShieldField', scalePts(outline, 0.83, 0, 0.03), blue, { thickness: 0.19, bevel: 0.05, inset: 0.035, y: -0.11, bendK: bendK }));
  // raised gold cross
  const vBar = [[-0.088, -0.455], [0.088, -0.455], [0.088, 0.535], [-0.088, 0.535]];
  const hBar = [[-0.415, 0.112], [0.415, 0.112], [0.415, 0.285], [-0.415, 0.285]];
  items.push(makeBeveledPoly('CrossVert', vBar, goldBright, { thickness: 0.075, bevel: 0.022, inset: 0.07, y: -0.215, bendK: bendK, cx: 0, cz: 0.04 }));
  items.push(makeBeveledPoly('CrossHoriz', hBar, goldBright, { thickness: 0.075, bevel: 0.022, inset: 0.07, y: -0.215, bendK: bendK, cx: 0, cz: 0.1985 }));
  // boss medallion + blue gem at cross junction
  items.push(makeBeveledPoly('BossGold', regularPoly(0.15, 8, 0, 0.1985, Math.PI / 8), gold, { thickness: 0.075, bevel: 0.022, inset: 0.07, y: -0.24, bendK: bendK, cx: 0, cz: 0.1985 }));
  items.push(makeBeveledPoly('BossGem', regularPoly(0.095, 8, 0, 0.1985, Math.PI / 8), gem, { thickness: 0.065, bevel: 0.022, inset: 0.10, y: -0.292, bendK: bendK, cx: 0, cz: 0.1985 }));
  // gold rivets on the blue field (positions on the bent front surface)
  const rivets = [[0.335, 0.47], [-0.335, 0.47], [0.35, -0.12], [-0.35, -0.12]];
  for (let i = 0; i < rivets.length; i++) {
    const rx = rivets[i][0];
    const rz = rivets[i][1];
    const ry = -0.185 + bendK * rx * rx;
    items.push(addIco('Rivet' + i, 0.045, [rx, ry, rz], goldBright, { sub: 1, scale: [1, 0.7, 1] }));
  }
  return items;
}

// ---------------------------------------------------------------------------
// 5. Tri Down / Tri Up - chunky stat arrows
// ---------------------------------------------------------------------------

function arrowOutline(up) {
  const sz = up ? 1 : -1;
  let pts = [
    [-0.36, -0.86], [0.36, -0.86], [0.36, -0.08], [0.86, -0.08],
    [0, 0.86], [-0.86, -0.08], [-0.36, -0.08]
  ];
  pts = pts.map(function (p) { return [p[0], p[1] * sz]; });
  // for downward arrow the mirrored outline is CW; reverse to CCW
  if (!up) pts.reverse();
  return pts;
}

function buildArrow(up) {
  const isUp = up;
  const bodyMat = makeMat(isUp ? 'ArrowGreenBody' : 'ArrowRedBody', isUp
    ? { color: [0.012, 0.22, 0.036], roughness: 0.24, coat: 0.5, emission: [0.01, 0.28, 0.045], emission_strength: 0.15 }
    : { color: [0.36, 0.011, 0.013], roughness: 0.24, coat: 0.5, emission: [0.42, 0.01, 0.012], emission_strength: 0.15 });
  const faceMat = makeMat(isUp ? 'ArrowGreenFace' : 'ArrowRedFace', isUp
    ? { color: [0.025, 0.42, 0.055], roughness: 0.18, coat: 0.65, emission: [0.025, 0.44, 0.055], emission_strength: 0.22 }
    : { color: [0.62, 0.022, 0.02], roughness: 0.18, coat: 0.65, emission: [0.68, 0.02, 0.016], emission_strength: 0.20 });

  const pts = arrowOutline(up);
  const tag = up ? 'Up' : 'Down';
  const items = [];
  // chunky beveled body
  items.push(makeBeveledPoly('ArrowBody' + tag, pts, bodyMat, { thickness: 0.34, bevel: 0.085, inset: 0.055, y: 0.0 }));
  // raised bright inner arrow for faceted layered look
  let cx = 0;
  let cz = 0;
  for (let i = 0; i < pts.length; i++) { cx += pts[i][0]; cz += pts[i][1]; }
  cx /= pts.length; cz /= pts.length;
  const innerPts = scalePts(pts, 0.64, cx, cz);
  items.push(makeBeveledPoly('ArrowFace' + tag, innerPts, faceMat, { thickness: 0.105, bevel: 0.038, inset: 0.075, y: -0.19 }));
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'boot', build: buildBoot, out: 'icon_boot.png', yaw: 32 },
  { id: 'effective', build: buildEffective, out: 'icon_effective.png', yaw: 36 },
  { id: 'hp_heart', build: buildHpHeart, out: 'icon_hp_heart.png', yaw: 36 },
  { id: 'shield', build: buildShield, out: 'icon_shield.png', yaw: 36 },
  { id: 'tri_down', build: function () { return buildArrow(false); }, out: 'icon_tri_down.png', yaw: 36 },
  { id: 'tri_up', build: function () { return buildArrow(true); }, out: 'icon_tri_up.png', yaw: 36 }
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
  path: '/tmp/baku_qa/sheet_icons_badges.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_badges.png', count: rendered.length };
