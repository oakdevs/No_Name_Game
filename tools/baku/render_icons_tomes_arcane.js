import { Matrix, Vector } from 'mathutils';

// Reproducible Baku item-icon generator for the "tomes_arcane" group.
// Renders 5 thick 3D spellbooks with raised emissive cover emblems:
//   dusk_tome, meteor_tome, miasma_tome, radiant_tome, starlight_tome
//
// Run with:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-tomes-arcane \
//     script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_icons_tomes_arcane.js

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (shared Baku icon conventions)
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
    const w = Math.max(0.004, width * Math.pow(wave, opts.power !== undefined ? opts.power : 0.72));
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

// Faceted 4-point star gem / prism in XZ plane with a raised pyramid apex.
// tipRadii = [top, left, bottom, right], valleyR = diagonal inner radius.
function makeStarPrism(name, cx, cz, tipRadii, valleyR, yBack, yFront, yApex, mat) {
  const tips = [
    [90, tipRadii[0]],
    [180, tipRadii[1]],
    [270, tipRadii[2]],
    [0, tipRadii[3]]
  ];
  const outline = [];
  // CCW starting at top tip, alternating tip / diagonal valley
  for (let i = 0; i < 4; i++) {
    const aTip = (tips[i][0] * Math.PI) / 180;
    outline.push([cx + Math.cos(aTip) * tips[i][1], cz + Math.sin(aTip) * tips[i][1]]);
    const aVal = ((tips[i][0] + 45) * Math.PI) / 180;
    outline.push([cx + Math.cos(aVal) * valleyR, cz + Math.sin(aVal) * valleyR]);
  }
  const verts = [];
  const n = 8;
  for (let i = 0; i < n; i++) verts.push([outline[i][0], yBack, outline[i][1]]);
  for (let i = 0; i < n; i++) verts.push([outline[i][0], yFront, outline[i][1]]);
  const apex = verts.length;
  verts.push([cx, yApex, cz]);
  const faces = [];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([i, i2, n + i2, n + i]);
    faces.push([n + i, n + i2, apex]);
  }
  const back = [];
  for (let i = n - 1; i >= 0; i--) back.push(i);
  faces.push(back);
  return makeMeshObj(name, verts, faces, mat, false);
}

// ---------------------------------------------------------------------------
// Shared studio setup and camera (same as render_item_icons.js)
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
// Generic thick spellbook body
// ---------------------------------------------------------------------------

function buildBookBody(cfg) {
  const m = cfg.mats;
  const W = cfg.W;
  const H = cfg.H;
  const items = [];
  const pageW = W - 0.15;
  const pageT = 0.36;
  const pageH = H - 0.15;
  const pageY = 0.015;
  const pageRight = 0.01 + pageW / 2;
  const pageTop = pageH / 2;

  // Page block
  items.push(addCube('Pages', [pageW, pageT, pageH], [0.01, pageY, 0], m.pages));
  // Page grooves on fore-edge (right face) and top face
  const gz = [-2, -1, 0, 1, 2];
  for (let i = 0; i < gz.length; i++) {
    const z = gz[i] * 0.34 * (pageH / 2.0);
    items.push(addCube('PageLineR' + i, [0.014, pageT - 0.06, 0.022], [pageRight + 0.002, pageY, z], m.pageLine));
  }
  const gy = [-0.105, 0, 0.105];
  for (let i = 0; i < gy.length; i++) {
    items.push(addCube('PageLineT' + i, [pageW - 0.16, 0.020, 0.014], [0.01, pageY + gy[i], pageTop + 0.002], m.pageLine));
  }

  // Front / back covers
  items.push(addCube('FrontCover', [W, 0.09, H], [0, -0.225, 0], m.cover));
  items.push(addCube('BackCover', [W, 0.09, H], [0, 0.24, 0], m.cover));

  // Rounded spine on the left, with raised bands and end caps
  items.push(addCyl('Spine', 0.305, H + 0.02, [-W / 2, 0.008, 0], m.spine, { verts: 16 }));
  const bz = [-0.80, -0.42, 0, 0.42, 0.80];
  for (let i = 0; i < bz.length; i++) {
    const isEnd = i === 0 || i === bz.length - 1;
    items.push(addCyl('SpineBand' + i, isEnd ? 0.335 : 0.325, isEnd ? 0.10 : 0.075,
      [-W / 2, 0.008, bz[i] * (H / 2)], i % 2 === 0 ? m.trimBright : m.trim, { verts: 16 }));
  }

  // Raised front panel
  items.push(addCube('FrontPanel', [W - 0.34, 0.04, H - 0.34], [0, -0.285, 0], m.panel));

  // Raised metal frame around the panel
  const frameHW = W / 2 - 0.14;
  const frameHH = H / 2 - 0.14;
  const bar = 0.078;
  items.push(addCube('FrameTop', [W - 0.28, 0.06, bar], [0, -0.305, frameHH], m.trim));
  items.push(addCube('FrameBot', [W - 0.28, 0.06, bar], [0, -0.305, -frameHH], m.trim));
  items.push(addCube('FrameLeft', [bar, 0.06, H - 0.28], [-frameHW, -0.305, 0], m.trim));
  items.push(addCube('FrameRight', [bar, 0.06, H - 0.28], [frameHW, -0.305, 0], m.trim));

  // Chunky corner bosses with faceted studs
  const cx = W / 2 - 0.115;
  const cz = H / 2 - 0.115;
  const corners = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
  for (let i = 0; i < corners.length; i++) {
    const px = corners[i][0] * cx;
    const pz = corners[i][1] * cz;
    items.push(addCube('CornerBoss' + i, [0.21, 0.085, 0.21], [px, -0.305, pz], m.trim));
    items.push(addIco('CornerStud' + i, 0.056, [px, -0.36, pz], m.trimBright, { sub: 1, scale: [1, 0.6, 1] }));
  }

  // Fore-edge clasp strap with gem (lower-right)
  const claspZ = cfg.claspZ !== undefined ? cfg.claspZ : -0.58;
  items.push(addCube('ClaspFront', [0.30, 0.07, 0.17], [W / 2 - 0.06, -0.315, claspZ], m.trim));
  items.push(addCube('ClaspWrap', [0.09, 0.60, 0.17], [W / 2 + 0.012, 0.005, claspZ], m.trim));
  items.push(addCube('ClaspBack', [0.30, 0.07, 0.17], [W / 2 - 0.06, 0.33, claspZ], m.trim));
  items.push(addIco('ClaspGem', 0.072, [W / 2 - 0.07, -0.365, claspZ], m.gem, { sub: 1, scale: [0.95, 0.55, 1.15] }));
  items.push(addTorus('ClaspGemRing', 0.080, 0.022, [W / 2 - 0.07, -0.36, claspZ], m.trimBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 16, minorSeg: 6 }));

  // Bookmark ribbon peeking out the bottom
  items.push(addCube('Ribbon', [0.115, 0.032, 0.40], [0.28, 0.085, -H / 2 - 0.08], m.ribbon, { rot: [0.10, 0.16, 0] }));
  return items;
}

// ---------------------------------------------------------------------------
// 1. Dusk Tome — deep purple, gold crescent cradling an orange setting sun
// ---------------------------------------------------------------------------

function buildDuskTome() {
  const mats = {
    cover: makeMat('DuskPurpleLeather', { color: [0.038, 0.015, 0.105], roughness: 0.62 }),
    panel: makeMat('DuskPurplePanel', { color: [0.070, 0.028, 0.170], roughness: 0.55 }),
    spine: makeMat('DuskSpine', { color: [0.026, 0.009, 0.070], roughness: 0.60 }),
    trim: makeMat('DuskGold', { color: [0.90, 0.52, 0.11], metallic: 1.0, roughness: 0.24 }),
    trimBright: makeMat('DuskGoldBright', { color: [1.0, 0.74, 0.26], metallic: 1.0, roughness: 0.18 }),
    pages: makeMat('DuskPages', { color: [0.58, 0.48, 0.32], roughness: 0.80 }),
    pageLine: makeMat('DuskPageLine', { color: [0.20, 0.145, 0.08], roughness: 0.86 }),
    gem: makeMat('DuskGem', { color: [0.28, 0.06, 0.62], roughness: 0.12, coat: 0.8, emission: [0.32, 0.05, 0.75], emission_strength: 0.9 }),
    ribbon: makeMat('DuskRibbon', { color: [0.40, 0.06, 0.022], roughness: 0.72 }),
    sun: makeMat('DuskSunOrange', { color: [0.52, 0.065, 0.003], roughness: 0.28, emission: [0.95, 0.10, 0.003], emission_strength: 0.62 }),
    sunCore: makeMat('DuskSunCore', { color: [0.85, 0.26, 0.010], roughness: 0.24, emission: [1.0, 0.26, 0.008], emission_strength: 0.80 }),
    horizon: makeMat('DuskHorizonGold', { color: [0.36, 0.12, 0.018], metallic: 0.9, roughness: 0.26 })
  };
  const W = 1.72;
  const H = 2.14;
  const items = buildBookBody({ mats: mats, W: W, H: H, claspZ: -0.58 });

  // Gold crescent moon (opening to the right)
  const crescent = makeCrescent('DuskCrescent', 0.02, 0.10, 0.50, 0.21, 58, 302, 0.15, mats.trim, { seg: 26 });
  crescent.location = [0, -0.375, 0];
  items.push(crescent);
  // bright inner ridge on crescent
  const crescentT = makeCrescent('DuskCrescentRidge', 0.02, 0.10, 0.50, 0.075, 66, 294, 0.20, mats.trimBright, { seg: 24 });
  crescentT.location = [0, -0.385, 0];
  items.push(crescentT);

  // Setting sun disc nested in the crescent hollow
  items.push(addCyl('DuskSun', 0.295, 0.15, [0.15, -0.405, 0.10], mats.sun, { verts: 24, rot: [Math.PI / 2, 0, 0], smooth: false }));
  items.push(addCyl('DuskSunCore', 0.185, 0.07, [0.15, -0.50, 0.10], mats.sunCore, { verts: 20, rot: [Math.PI / 2, 0, 0] }));
  // horizon bar across lower sun
  items.push(addCube('DuskHorizon1', [0.58, 0.075, 0.050], [0.19, -0.50, -0.27], mats.horizon));
  items.push(addCube('DuskHorizon2', [0.40, 0.070, 0.045], [0.23, -0.46, -0.36], mats.horizon));

  // gold star studs at upper-right of panel and diamond emblem bottom
  const studs = [[0.48, 0.62, 0.055], [0.56, 0.36, 0.040], [0.40, 0.84, 0.036]];
  for (let i = 0; i < studs.length; i++) {
    items.push(addIco('DuskStar' + i, studs[i][2], [studs[i][0], -0.36, studs[i][1]], mats.trimBright, { sub: 1, scale: [1, 0.6, 1] }));
  }
  items.push(addIco('DuskDiamond', 0.105, [0.0, -0.37, -0.70], mats.trim, { sub: 1, scale: [0.9, 0.55, 1.2] }));
  items.push(addIco('DuskDiamondCore', 0.052, [0.0, -0.425, -0.70], mats.sunCore, { sub: 1, scale: [0.9, 0.55, 1.2] }));

  return { items: items, rotY: 42 };
}

// ---------------------------------------------------------------------------
// 2. Meteor Tome — burnt orange/brown, craggy rock with blazing fire trail
// ---------------------------------------------------------------------------

function buildMeteorTome() {
  const mats = {
    cover: makeMat('MeteorRustLeather', { color: [0.115, 0.035, 0.008], roughness: 0.66 }),
    panel: makeMat('MeteorBurntOrange', { color: [0.200, 0.060, 0.012], roughness: 0.58 }),
    spine: makeMat('MeteorSpine', { color: [0.068, 0.021, 0.006], roughness: 0.68 }),
    trim: makeMat('MeteorCopper', { color: [0.58, 0.19, 0.042], metallic: 0.85, roughness: 0.30 }),
    trimBright: makeMat('MeteorCopperBright', { color: [1.0, 0.42, 0.09], metallic: 0.95, roughness: 0.22 }),
    pages: makeMat('MeteorPages', { color: [0.56, 0.44, 0.27], roughness: 0.82 }),
    pageLine: makeMat('MeteorPageLine', { color: [0.19, 0.12, 0.055], roughness: 0.86 }),
    gem: makeMat('MeteorGem', { color: [0.55, 0.075, 0.004], roughness: 0.16, emission: [1.0, 0.14, 0.006], emission_strength: 0.95 }),
    ribbon: makeMat('MeteorRibbon', { color: [0.26, 0.02, 0.005], roughness: 0.74 }),
    rock: makeMat('MeteorBasalt', { color: [0.028, 0.022, 0.020], roughness: 0.86, metallic: 0.10 }),
    rockEdge: makeMat('MeteorBasaltLight', { color: [0.070, 0.054, 0.046], roughness: 0.78 }),
    lava: makeMat('MeteorLava', { color: [0.50, 0.060, 0.004], roughness: 0.32, emission: [1.0, 0.12, 0.005], emission_strength: 0.95 }),
    flameOuter: makeMat('MeteorFlameOuter', { color: [0.32, 0.016, 0.002], roughness: 0.45, emission: [0.90, 0.045, 0.002], emission_strength: 0.38 }),
    flameMid: makeMat('MeteorFlameMid', { color: [0.52, 0.085, 0.005], roughness: 0.38, emission: [1.0, 0.15, 0.005], emission_strength: 0.55 }),
    flameInner: makeMat('MeteorFlameInner', { color: [0.82, 0.32, 0.018], roughness: 0.30, emission: [1.0, 0.40, 0.022], emission_strength: 0.72 })
  };
  const W = 1.78;
  const H = 2.08;
  const items = buildBookBody({ mats: mats, W: W, H: H, claspZ: -0.54 });

  // Fire trail trailing down-left from the meteor (layered faceted cones)
  const yF = -0.405;
  // outer deep red-orange
  items.push(addConeBetween('MeteorTrailO1', [0.04, yF, 0.12], [-0.56, yF + 0.02, -0.46], 0.24, 0.008, mats.flameOuter, { verts: 8 }));
  items.push(addConeBetween('MeteorTrailO2', [0.08, yF, 0.00], [-0.60, yF + 0.03, -0.12], 0.19, 0.008, mats.flameOuter, { verts: 8 }));
  items.push(addConeBetween('MeteorTrailO3', [-0.04, yF, 0.30], [-0.58, yF + 0.01, 0.46], 0.16, 0.008, mats.flameOuter, { verts: 7 }));
  items.push(addConeBetween('MeteorTrailO4', [0.02, yF, 0.20], [-0.50, yF + 0.02, 0.10], 0.17, 0.008, mats.flameOuter, { verts: 7 }));
  // mid orange
  items.push(addConeBetween('MeteorTrailM1', [0.08, yF - 0.05, 0.13], [-0.38, yF - 0.02, -0.30], 0.155, 0.006, mats.flameMid, { verts: 8 }));
  items.push(addConeBetween('MeteorTrailM2', [0.09, yF - 0.045, 0.02], [-0.40, yF - 0.02, -0.08], 0.115, 0.006, mats.flameMid, { verts: 7 }));
  items.push(addConeBetween('MeteorTrailM3', [-0.03, yF - 0.045, 0.28], [-0.36, yF - 0.02, 0.36], 0.100, 0.006, mats.flameMid, { verts: 7 }));
  items.push(addConeBetween('MeteorTrailM4', [0.06, yF - 0.045, 0.20], [-0.30, yF - 0.02, 0.12], 0.110, 0.006, mats.flameMid, { verts: 7 }));
  // hot yellow core
  items.push(addConeBetween('MeteorTrailI1', [0.11, yF - 0.095, 0.13], [-0.22, yF - 0.065, -0.16], 0.100, 0.004, mats.flameInner, { verts: 7 }));
  items.push(addConeBetween('MeteorTrailI2', [0.10, yF - 0.09, 0.03], [-0.16, yF - 0.065, -0.02], 0.075, 0.004, mats.flameInner, { verts: 6 }));
  items.push(addConeBetween('MeteorTrailI3', [0.04, yF - 0.09, 0.22], [-0.14, yF - 0.065, 0.20], 0.065, 0.004, mats.flameInner, { verts: 6 }));

  // Craggy faceted meteor rock (upper-right of emblem)
  items.push(addIco('MeteorRockMain', 0.40, [0.18, -0.475, 0.27], mats.rock, { sub: 1, scale: [1.08, 0.78, 1.0], rot: [0.35, 0.3, 0.55] }));
  items.push(addIco('MeteorRockChunkA', 0.23, [0.34, -0.52, 0.06], mats.rock, { sub: 1, scale: [0.95, 0.72, 0.85], rot: [0.8, 0.2, 0.3] }));
  items.push(addIco('MeteorRockChunkB', 0.17, [-0.02, -0.52, 0.13], mats.rockEdge, { sub: 1, scale: [1.0, 0.72, 0.85], rot: [0.2, 0.7, 0.1] }));
  items.push(addIco('MeteorRockChunkC', 0.13, [0.37, -0.49, 0.42], mats.rockEdge, { sub: 1, scale: [1.0, 0.75, 0.9], rot: [0.5, 0.1, 0.8] }));
  // glowing lava fissures / molten chunks set into the rock face
  items.push(addIco('MeteorLavaA', 0.120, [0.10, -0.782, 0.33], mats.lava, { sub: 1, scale: [1.5, 0.30, 0.26], rot: [0.1, 0.6, 0.55] }));
  items.push(addIco('MeteorLavaB', 0.095, [0.27, -0.770, 0.20], mats.lava, { sub: 1, scale: [1.2, 0.30, 0.28], rot: [0.2, 0.2, -0.60] }));
  items.push(addIco('MeteorLavaC', 0.080, [0.08, -0.768, 0.17], mats.lava, { sub: 1, scale: [0.8, 0.30, 1.25], rot: [0.0, 0.4, 0.20] }));
  items.push(addIco('MeteorLavaD', 0.062, [0.25, -0.730, 0.42], mats.lava, { sub: 1, scale: [1.05, 0.30, 0.45], rot: [0.3, 0.2, 0.70] }));
  // small glowing ember shards trailing off
  items.push(addIco('MeteorEmber1', 0.062, [-0.55, -0.36, 0.03], mats.lava, { sub: 1, scale: [1.2, 0.7, 0.9], rot: [0.4, 0.2, 0.7] }));
  items.push(addIco('MeteorEmber2', 0.050, [-0.61, -0.35, 0.30], mats.lava, { sub: 1, scale: [1.0, 0.7, 1.2], rot: [0.1, 0.5, 0.3] }));
  items.push(addIco('MeteorEmber3', 0.046, [-0.45, -0.36, -0.44], mats.flameMid, { sub: 1, scale: [1.1, 0.7, 0.9], rot: [0.6, 0.2, 0.2] }));
  items.push(addIco('MeteorEmber4', 0.040, [-0.18, -0.36, 0.66], mats.flameMid, { sub: 1, scale: [1.0, 0.7, 1.0], rot: [0.2, 0.4, 0.5] }));
  items.push(addIco('MeteorEmber5', 0.036, [0.52, -0.36, 0.62], mats.lava, { sub: 1, scale: [1.0, 0.7, 1.0], rot: [0.5, 0.2, 0.3] }));
  return { items: items, rotY: 44 };
}

// ---------------------------------------------------------------------------
// 3. Miasma Tome — dark green/black, toxic vapor orb with a pale skull
// ---------------------------------------------------------------------------

function buildMiasmaTome() {
  const mats = {
    cover: makeMat('MiasmaDarkGreen', { color: [0.009, 0.030, 0.017], roughness: 0.62 }),
    panel: makeMat('MiasmaMossPanel', { color: [0.018, 0.056, 0.032], roughness: 0.54 }),
    spine: makeMat('MiasmaSpine', { color: [0.005, 0.016, 0.010], roughness: 0.62 }),
    trim: makeMat('MiasmaVerdigris', { color: [0.050, 0.155, 0.075], metallic: 0.85, roughness: 0.34 }),
    trimBright: makeMat('MiasmaVerdigrisBright', { color: [0.13, 0.36, 0.15], metallic: 0.90, roughness: 0.26 }),
    pages: makeMat('MiasmaPages', { color: [0.42, 0.48, 0.34], roughness: 0.84 }),
    pageLine: makeMat('MiasmaPageLine', { color: [0.12, 0.16, 0.095], roughness: 0.88 }),
    gem: makeMat('MiasmaGem', { color: [0.10, 0.68, 0.07], roughness: 0.14, coat: 0.7, emission: [0.11, 0.78, 0.07], emission_strength: 1.15 }),
    ribbon: makeMat('MiasmaRibbon', { color: [0.045, 0.27, 0.075], roughness: 0.74 }),
    orb: makeMat('MiasmaOrb', { color: [0.008, 0.13, 0.024], roughness: 0.26, emission: [0.020, 0.36, 0.032], emission_strength: 0.65 }),
    vapor: makeMat('MiasmaVapor', { color: [0.055, 0.40, 0.055], roughness: 0.30, emission: [0.08, 0.52, 0.065], emission_strength: 0.75 }),
    bone: makeMat('MiasmaBone', { color: [0.58, 0.64, 0.45], roughness: 0.50 }),
    boneShade: makeMat('MiasmaBoneShade', { color: [0.34, 0.39, 0.26], roughness: 0.60 }),
    socket: makeMat('MiasmaSocket', { color: [0.003, 0.006, 0.004], roughness: 0.90 }),
    eye: makeMat('MiasmaEyeGlow', { color: [0.14, 0.82, 0.08], roughness: 0.2, emission: [0.20, 1.0, 0.10], emission_strength: 1.6 })
  };
  const W = 1.66;
  const H = 2.22;
  const items = buildBookBody({ mats: mats, W: W, H: H, claspZ: -0.62 });

  // Spiked dark-iron crown on top edge (distinct creeping silhouette)
  items.push(addCone('MiasmaSpikeC', 0.095, 0.006, 0.34, [0, -0.455, H / 2 + 0.06], mats.trim, { verts: 6 }));
  items.push(addCone('MiasmaSpikeL', 0.075, 0.006, 0.26, [-0.26, -0.455, H / 2 + 0.02], mats.trim, { verts: 6, rot: [0, -0.20, 0] }));
  items.push(addCone('MiasmaSpikeR', 0.075, 0.006, 0.26, [0.26, -0.455, H / 2 + 0.02], mats.trim, { verts: 6, rot: [0, 0.20, 0] }));
  items.push(addIco('MiasmaSpikeGem', 0.060, [0, -0.47, H / 2 - 0.02], mats.gem, { sub: 1, scale: [0.9, 0.6, 1.2] }));

  // Toxic vapor orb behind the skull (faceted emissive icosahedron)
  items.push(addIco('MiasmaOrb', 0.43, [0.0, -0.36, 0.10], mats.orb, { sub: 2, scale: [1.0, 0.56, 1.0] }));
  items.push(addTorus('MiasmaOrbRing', 0.44, 0.036, [0.0, -0.352, 0.10], mats.trimBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 8 }));

  // Vapor wisps curling around the orb (denser clusters left, right, bottom)
  const wisps = [
    [-0.46, -0.40, 0.38, 0.080, 1.6, 0.6, 0.85],
    [-0.54, -0.37, 0.20, 0.064, 1.3, 0.6, 0.9],
    [-0.48, -0.39, 0.02, 0.066, 1.4, 0.6, 0.8],
    [0.47, -0.40, 0.32, 0.078, 1.6, 0.6, 0.85],
    [0.55, -0.38, 0.12, 0.060, 1.3, 0.6, 0.9],
    [0.44, -0.39, -0.10, 0.062, 1.4, 0.6, 0.8],
    [0.24, -0.39, -0.37, 0.062, 1.4, 0.6, 0.8],
    [-0.24, -0.39, -0.38, 0.060, 1.4, 0.6, 0.8],
    [0.0, -0.38, -0.46, 0.060, 1.5, 0.6, 0.7]
  ];
  for (let i = 0; i < wisps.length; i++) {
    const w = wisps[i];
    items.push(addIco('MiasmaWisp' + i, w[3], [w[0], w[1], w[2]], mats.vapor, { sub: 1, scale: [w[4], w[5], w[6]], rot: [0.2, i * 0.5, 0.3] }));
  }

  // Stylised skull in front of the orb (bigger cranium, deep sockets on the surface)
  items.push(addSphere('SkullCranium', 0.265, [0.0, -0.600, 0.28], mats.bone, { seg: 22, rings: 12, scale: [0.95, 0.72, 1.00] }));
  items.push(addSphere('SkullBrow', 0.180, [0.0, -0.665, 0.165], mats.bone, { seg: 18, rings: 10, scale: [1.0, 0.56, 0.66] }));
  items.push(addCube('SkullJaw', [0.21, 0.13, 0.120], [0.0, -0.64, -0.065], mats.boneShade));
  items.push(addCube('SkullTeeth', [0.155, 0.07, 0.060], [0.0, -0.70, -0.05], mats.bone));
  items.push(addCube('SkullMouthGap', [0.145, 0.07, 0.020], [0.0, -0.70, -0.008], mats.socket));
  // eye sockets + glowing pupils on the front surface of the cranium
  items.push(addSphere('SkullSocketL', 0.096, [-0.102, -0.775, 0.245], mats.socket, { seg: 16, rings: 8, scale: [1.0, 0.42, 1.22] }));
  items.push(addSphere('SkullSocketR', 0.096, [0.102, -0.775, 0.245], mats.socket, { seg: 16, rings: 8, scale: [1.0, 0.42, 1.22] }));
  items.push(addSphere('SkullEyeL', 0.034, [-0.102, -0.818, 0.245], mats.eye, { seg: 12, rings: 6 }));
  items.push(addSphere('SkullEyeR', 0.034, [0.102, -0.818, 0.245], mats.eye, { seg: 12, rings: 6 }));
  // nasal cavity (dark inverted teardrop)
  items.push(addIco('SkullNose', 0.056, [0.0, -0.792, 0.115], mats.socket, { sub: 1, scale: [0.62, 0.36, 1.05] }));
  // cheekbone ridges framing the eye sockets
  items.push(addIco('SkullCheekL', 0.060, [-0.172, -0.735, 0.075], mats.boneShade, { sub: 1, scale: [0.8, 0.5, 0.95] }));
  items.push(addIco('SkullCheekR', 0.060, [0.172, -0.735, 0.075], mats.boneShade, { sub: 1, scale: [0.8, 0.5, 0.95] }));

  // Bottom emblem stud
  items.push(addIco('MiasmaDiamond', 0.095, [0.0, -0.37, -0.80], mats.gem, { sub: 1, scale: [0.85, 0.55, 1.2] }));
  return { items: items, rotY: 41 };
}

// ---------------------------------------------------------------------------
// 4. Radiant Tome — ivory/gold, blazing sunburst medallion with crown crest
// ---------------------------------------------------------------------------

function buildRadiantTome() {
  const mats = {
    cover: makeMat('RadiantIvoryLeather', { color: [0.38, 0.28, 0.145], roughness: 0.52 }),
    panel: makeMat('RadiantIvoryPanel', { color: [0.52, 0.40, 0.215], roughness: 0.46 }),
    spine: makeMat('RadiantAmberSpine', { color: [0.26, 0.12, 0.028], roughness: 0.46 }),
    trim: makeMat('RadiantGold', { color: [0.74, 0.39, 0.06], metallic: 1.0, roughness: 0.21 }),
    trimBright: makeMat('RadiantGoldBright', { color: [1.0, 0.60, 0.15], metallic: 1.0, roughness: 0.16 }),
    pages: makeMat('RadiantPages', { color: [0.58, 0.48, 0.32], roughness: 0.82 }),
    pageLine: makeMat('RadiantPageLine', { color: [0.25, 0.18, 0.09], roughness: 0.86 }),
    gem: makeMat('RadiantGem', { color: [0.72, 0.18, 0.012], roughness: 0.16, emission: [1.0, 0.20, 0.012], emission_strength: 0.85 }),
    ribbon: makeMat('RadiantRibbon', { color: [0.38, 0.04, 0.016], roughness: 0.72 }),
    sunCore: makeMat('RadiantSunCore', { color: [0.58, 0.125, 0.008], roughness: 0.36, emission: [1.0, 0.20, 0.008], emission_strength: 0.58 }),
    rayGold: makeMat('RadiantRayGold', { color: [0.68, 0.31, 0.04], metallic: 0.95, roughness: 0.22 }),
    rayBright: makeMat('RadiantRayBright', { color: [1.0, 0.56, 0.10], metallic: 0.95, roughness: 0.16 })
  };
  const W = 1.74;
  const H = 2.14;
  const items = buildBookBody({ mats: mats, W: W, H: H, claspZ: -0.60 });

  // Sunburst centered on the cover
  const cx = 0.0;
  const cz = 0.06;
  const yR = -0.38;
  // 12 bold faceted rays (cardinal long, mid medium, diagonal short)
  for (let i = 0; i < 12; i++) {
    const ang = (i * 30 + 90) * Math.PI / 180; // 0 = up
    const cardinal = i % 3 === 0;
    const mid = i % 3 === 1;
    const r0 = 0.19;
    const len = cardinal ? 0.50 : (mid ? 0.40 : 0.32);
    const wid = cardinal ? 0.215 : (mid ? 0.165 : 0.135);
    const p0 = [cx + Math.cos(ang) * r0, cz + Math.sin(ang) * r0];
    const p1 = [cx + Math.cos(ang) * (r0 + len), cz + Math.sin(ang) * (r0 + len)];
    items.push(makeLeaf('RadiantRay' + i, p0, p1, wid, 0.115, 0, cardinal ? mats.rayBright : mats.rayGold,
      { seg: 4, yOffset: yR, power: 0.50 }));
  }
  // small raised diamond studs between ray bases
  for (let i = 0; i < 6; i++) {
    const ang = (i * 60 + 60) * Math.PI / 180;
    items.push(addIco('RadiantStud' + i, 0.044, [cx + Math.cos(ang) * 0.54, -0.42, cz + Math.sin(ang) * 0.54], mats.trimBright, { sub: 1, scale: [1, 0.6, 1] }));
  }
  // central medallion ring and glowing core
  items.push(addTorus('RadiantRing', 0.275, 0.066, [cx, -0.415, cz], mats.trimBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 10 }));
  items.push(addSphere('RadiantCore', 0.215, [cx, -0.395, cz], mats.sunCore, { seg: 22, rings: 12, scale: [1.0, 0.62, 1.0] }));
  items.push(addTorus('RadiantInnerRing', 0.135, 0.030, [cx, -0.505, cz], mats.rayBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8 }));

  // Crown of gold rays rising above the top cover edge
  items.push(makeLeaf('RadiantCrestC', [0, H / 2 - 0.06], [0, H / 2 + 0.34], 0.215, 0.115, 0, mats.rayBright, { seg: 6, yOffset: -0.36, power: 0.55 }));
  items.push(makeLeaf('RadiantCrestL', [-0.20, H / 2 - 0.07], [-0.42, H / 2 + 0.21], 0.155, 0.105, 0.03, mats.rayGold, { seg: 6, yOffset: -0.355, power: 0.55 }));
  items.push(makeLeaf('RadiantCrestR', [0.20, H / 2 - 0.07], [0.42, H / 2 + 0.21], 0.155, 0.105, -0.03, mats.rayGold, { seg: 6, yOffset: -0.355, power: 0.55 }));
  items.push(addIco('RadiantCrestGem', 0.080, [0, -0.42, H / 2 - 0.02], mats.gem, { sub: 1, scale: [0.9, 0.55, 1.2] }));

  // Bottom emblem stud
  items.push(addIco('RadiantBottomDiamond', 0.095, [0, -0.37, -0.72], mats.trimBright, { sub: 1, scale: [0.85, 0.55, 1.2] }));
  return { items: items, rotY: 43 };
}

// ---------------------------------------------------------------------------
// 5. Starlight Tome — midnight blue, tall silver/cyan faceted star
// ---------------------------------------------------------------------------

function buildStarlightTome() {
  const mats = {
    cover: makeMat('StarlightNavyLeather', { color: [0.009, 0.018, 0.080], roughness: 0.62 }),
    panel: makeMat('StarlightBluePanel', { color: [0.018, 0.036, 0.135], roughness: 0.54 }),
    spine: makeMat('StarlightSpine', { color: [0.005, 0.009, 0.042], roughness: 0.62 }),
    trim: makeMat('StarlightSilver', { color: [0.40, 0.48, 0.64], metallic: 1.0, roughness: 0.22 }),
    trimBright: makeMat('StarlightSilverBright', { color: [0.66, 0.76, 0.92], metallic: 1.0, roughness: 0.16 }),
    pages: makeMat('StarlightPages', { color: [0.52, 0.55, 0.62], roughness: 0.82 }),
    pageLine: makeMat('StarlightPageLine', { color: [0.16, 0.19, 0.28], roughness: 0.86 }),
    gem: makeMat('StarlightGem', { color: [0.04, 0.42, 0.92], roughness: 0.12, coat: 0.9, emission: [0.05, 0.40, 0.98], emission_strength: 1.25 }),
    ribbon: makeMat('StarlightRibbon', { color: [0.02, 0.14, 0.40], roughness: 0.72 }),
    starSilver: makeMat('StarlightStarSilver', { color: [0.52, 0.62, 0.85], metallic: 0.95, roughness: 0.18 }),
    starCyan: makeMat('StarlightStarCyan', { color: [0.05, 0.34, 0.85], roughness: 0.18, emission: [0.06, 0.46, 1.0], emission_strength: 1.5 }),
    starWhite: makeMat('StarlightStarWhite', { color: [0.64, 0.76, 0.94], roughness: 0.22, emission: [0.38, 0.58, 0.95], emission_strength: 0.8 })
  };
  const W = 1.72;
  const H = 2.12;
  const items = buildBookBody({ mats: mats, W: W, H: H, claspZ: -0.56 });

  const cx = 0.0;
  const cz = 0.06;
  const yBack = -0.30;
  const yFront = -0.41;
  const yApex = -0.515;

  // Compass ring behind the star
  items.push(addTorus('StarlightRing', 0.455, 0.036, [cx, -0.345, cz], mats.trim, { rot: [Math.PI / 2, 0, 0], majorSeg: 30, minorSeg: 8 }));
  items.push(addTorus('StarlightRingInner', 0.39, 0.020, [cx, -0.36, cz], mats.trimBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 26, minorSeg: 6 }));

  // Main elongated 4-point star (top point breaks above cover edge)
  // tipRadii = [top, left, bottom, right]; top reaches z = 0.06 + 1.22 = 1.28
  items.push(makeStarPrism('StarlightStar', cx, cz, [1.22, 0.64, 0.64, 0.64], 0.20, yBack, yFront, yApex, mats.starSilver));

  // Glowing cyan inner star gem
  items.push(makeStarPrism('StarlightStarCore', cx, cz, [0.62, 0.30, 0.30, 0.30], 0.088, -0.44, -0.535, -0.615, mats.starCyan));
  // tiny white diamond hub
  items.push(addIco('StarlightHub', 0.060, [cx, -0.60, cz], mats.starWhite, { sub: 1, scale: [0.85, 0.55, 1.2] }));

  // Small companion stars on the cover
  const smallStars = [
    [0.47, 0.66, 0.155, 'w'],
    [-0.47, 0.62, 0.130, 'c'],
    [0.48, -0.48, 0.120, 'c'],
    [-0.47, -0.50, 0.150, 'w']
  ];
  for (let i = 0; i < smallStars.length; i++) {
    const s = smallStars[i];
    const mat = s[3] === 'w' ? mats.starWhite : mats.starCyan;
    items.push(makeStarPrism('StarlightSmallStar' + i, s[0], s[1], [s[2], s[2] * 0.86, s[2], s[2] * 0.86], s[2] * 0.30,
      -0.32, -0.395, -0.455, mat));
  }
  // faint silver sparkle dots
  const dots = [[0.24, 0.82, 0.038], [-0.24, 0.80, 0.034], [0.58, 0.22, 0.032], [-0.58, 0.20, 0.032]];
  for (let i = 0; i < dots.length; i++) {
    items.push(addIco('StarlightDot' + i, dots[i][2], [dots[i][0], -0.345, dots[i][1]], mats.trimBright, { sub: 1, scale: [1, 0.6, 1] }));
  }
  return { items: items, rotY: 46 };
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'dusk_tome', build: buildDuskTome, out: 'icon_dusk_tome.png' },
  { id: 'meteor_tome', build: buildMeteorTome, out: 'icon_meteor_tome.png' },
  { id: 'miasma_tome', build: buildMiasmaTome, out: 'icon_miasma_tome.png' },
  { id: 'radiant_tome', build: buildRadiantTome, out: 'icon_radiant_tome.png' },
  { id: 'starlight_tome', build: buildStarlightTome, out: 'icon_starlight_tome.png' }
];

const rendered = [];
for (let i = 0; i < jobs.length; i++) {
  const job = jobs[i];
  clearAll();
  setupStudio();
  const built = job.build();
  const items = built.items;
  rotateItems(items, built.rotY || 42, 0);
  const names = items.map(function (ob) { return ob.name; });
  await ba.camera.fit({ objects: names, fill: 0.78, apply: true });
  const outPath = ICON_DIR + '/' + job.out;
  await ba.render.frame({ path: outPath });
  rendered.push(outPath);
}

const sheetPath = '/tmp/baku_qa/sheet_icons_tomes_arcane.png';
const sheet = await ba.render.contact_sheet({
  path: sheetPath,
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || sheetPath, count: rendered.length };
