// 3D Baku item icons — tomes_storm group
// Renders 6 thick 3D spellbooks (aether, fire, firestorm, gale, tempest, thunder tomes).
//
// Reproduce with:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-tomes-storm \
//     script --timeout_ms 600000 \
//     --root <repo> \
//     tools/baku/render_icons_tomes_storm.js

import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (same studio conventions as render_item_icons.js)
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
    subdivisions: o.sub !== undefined ? o.sub : 1,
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

// Lathe along +Z. profile = [[z, radius], ...] bottom to top.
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
// Angles in degrees, standard math convention (0 = +X, 90 = +Z), centered at y=0.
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
// Extra icon helpers: extruded polygon reliefs in XZ, sweep ribbons
// ---------------------------------------------------------------------------

function polyArea(pts) {
  let a = 0;
  for (let i = 0; i < pts.length; i++) {
    const p = pts[i];
    const q = pts[(i + 1) % pts.length];
    a += p[0] * q[1] - q[0] * p[1];
  }
  return a * 0.5;
}

// Extruded polygon in XZ plane (front face at smaller Y = toward camera).
// bevelScale insets the front face toward centroid for a chamfered relief look.
function makePolyPrism(name, ptsIn, yBack, yFront, mat, bevelScale) {
  const pts = ptsIn.map(function (p) { return [p[0], p[1]]; });
  if (polyArea(pts) < 0) pts.reverse();
  const n = pts.length;
  let cx = 0;
  let cz = 0;
  for (let i = 0; i < n; i++) { cx += pts[i][0]; cz += pts[i][1]; }
  cx /= n;
  cz /= n;
  const bs = bevelScale !== undefined ? bevelScale : 0.8;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([pts[i][0], yBack, pts[i][1]]);
  for (let i = 0; i < n; i++) {
    verts.push([cx + (pts[i][0] - cx) * bs, yFront, cz + (pts[i][1] - cz) * bs]);
  }
  const faces = [];
  const backCap = [];
  for (let i = n - 1; i >= 0; i--) backCap.push(i);
  faces.push(backCap);
  const frontCap = [];
  for (let i = 0; i < n; i++) frontCap.push(n + i);
  faces.push(frontCap);
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([i, i2, n + i2, n + i]);
  }
  return makeMeshObj(name, verts, faces, mat, false);
}

// 4-point diamond/star outline helper
function diamondPts(cx, cz, halfW, halfH) {
  return [[cx, cz + halfH], [cx + halfW, cz], [cx, cz - halfH], [cx - halfW, cz]];
}

// Swept ribbon in XZ plane with diamond-ish 4-sided cross section and thickness in Y.
function makeSweepRibbon(name, pts, widths, thickness, mat, opts) {
  opts = opts || {};
  const yc = opts.y || 0;
  const n = pts.length;
  const verts = [];
  for (let i = 0; i < n; i++) {
    const p = pts[i];
    const a = pts[Math.max(0, i - 1)];
    const b = pts[Math.min(n - 1, i + 1)];
    let tx = b[0] - a[0];
    let tz = b[1] - a[1];
    const tl = Math.sqrt(tx * tx + tz * tz) || 1;
    tx /= tl;
    tz /= tl;
    const nx = -tz;
    const nz = tx;
    const w = widths[i] !== undefined ? widths[i] : widths[widths.length - 1];
    const th = opts.thicknessArr ? opts.thicknessArr[i] : thickness;
    const hw = w * 0.5;
    const ht = th * 0.5;
    verts.push([p[0] + nx * hw, yc, p[1] + nz * hw]);
    verts.push([p[0], yc - ht, p[1]]);
    verts.push([p[0] - nx * hw, yc, p[1] - nz * hw]);
    verts.push([p[0], yc + ht, p[1]]);
  }
  const faces = [];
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

// ---------------------------------------------------------------------------
// Shared studio setup, lights, camera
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
// Shared thick spellbook builder
// Book frame: cover faces -Y, width along X, height along Z, spine at +X.
// ---------------------------------------------------------------------------

function buildBook(cfg) {
  const T = cfg.thick || 0.46;
  const YF = -T * 0.5;
  const W = 1.48;
  const H = 1.86;
  const CX = -0.05;
  const m = cfg.mats;
  const items = [];
  const coverTh = 0.095;
  const pageThick = T - coverTh * 2 - 0.012;
  const big = !!cfg.bigCorners;

  // Covers
  items.push(addCube('CoverFront', [W, coverTh, H], [0, YF + coverTh * 0.5, 0], m.cover));
  items.push(addCube('CoverBack', [W, coverTh, H], [0, -YF - coverTh * 0.5, 0], m.cover));

  // Spine (right side, camera-facing side)
  items.push(addCube('Spine', [0.22, T + 0.045, H + 0.02], [0.69, 0, 0], m.cover));
  items.push(addCube('SpineInset', [0.016, T * 0.58, 1.30], [0.802, 0, 0], m.panel));
  const bandZ = cfg.bandZ || [-0.62, -0.21, 0.21, 0.62];
  for (let i = 0; i < bandZ.length; i++) {
    items.push(addCube('SpineBand' + i, [0.25, T + 0.09, 0.07], [0.69, 0, bandZ[i]], m.trim));
  }
  items.push(addCube('SpineCapTop', [0.25, T + 0.08, 0.068], [0.69, 0, 0.905], m.trimBright || m.trim));
  items.push(addCube('SpineCapBot', [0.25, T + 0.08, 0.068], [0.69, 0, -0.905], m.trimBright || m.trim));

  // Page block + top-edge page grooves
  items.push(addCube('PageBlock', [1.28, pageThick, 1.72], [-0.04, 0, 0], m.pages));
  for (let i = 0; i < 4; i++) {
    const gy = -pageThick * 0.30 + i * (pageThick * 0.20);
    items.push(addCube('PageGroove' + i, [1.255, 0.017, 0.014], [-0.04, gy, 0.857], m.pageLine));
  }
  // Headbands near spine ends
  items.push(addCyl('HeadbandTop', 0.035, pageThick + 0.02, [0.585, 0, 0.842], m.ribbon, { rot: [Math.PI / 2, 0, 0], verts: 10 }));
  items.push(addCyl('HeadbandBot', 0.035, pageThick + 0.02, [0.585, 0, -0.842], m.ribbon, { rot: [Math.PI / 2, 0, 0], verts: 10 }));

  // Raised decorative panel on the front cover
  items.push(addCube('CoverPanel', [1.03, 0.034, 1.46], [CX, YF - 0.013, 0], m.panel));

  // Metal border frame (proud of the panel)
  const fY = YF - 0.03;
  items.push(addCube('FrameTop', [1.255, 0.058, 0.058], [CX, fY, 0.80], m.trim));
  items.push(addCube('FrameBot', [1.255, 0.058, 0.058], [CX, fY, -0.80], m.trim));
  items.push(addCube('FrameLeft', [0.058, 0.058, 1.60], [CX - 0.60, fY, 0], m.trim));
  items.push(addCube('FrameRight', [0.058, 0.058, 1.60], [CX + 0.60, fY, 0], m.trim));

  // Corner caps with faceted studs
  const ccSize = big ? 0.19 : 0.155;
  const corners = [[-1, -1], [-1, 1], [1, -1], [1, 1]];
  for (let i = 0; i < corners.length; i++) {
    const cx = CX + corners[i][0] * 0.605;
    const cz = corners[i][1] * 0.805;
    items.push(addCube('CornerCap' + i, [ccSize, 0.08, ccSize], [cx, YF - 0.036, cz], m.trimBright || m.trim));
    items.push(addIco('CornerStud' + i, big ? 0.058 : 0.05, [cx, YF - 0.105, cz], m.trimBright || m.trim, { sub: 1, scale: [1, 0.7, 1] }));
  }

  // Bookmark ribbon hanging out of the bottom
  const rbPts = [[-0.24, -0.80], [-0.25, -0.92], [-0.31, -1.04], [-0.285, -1.13]];
  const rbW = [0.115, 0.115, 0.10, 0.075];
  items.push(makeSweepRibbon('BookmarkRibbon', rbPts, rbW, 0.034, m.ribbon, { y: -0.02 }));

  return items;
}

// ---------------------------------------------------------------------------
// 1. Aether Tome — purple/blue cosmic diamond star
// ---------------------------------------------------------------------------

function buildAetherTome() {
  const cover = makeMat('AetherLeather', { color: [0.14, 0.055, 0.42], roughness: 0.48, coat: 0.25 });
  const panel = makeMat('AetherPanel', { color: [0.065, 0.03, 0.25], roughness: 0.60 });
  const trim = makeMat('AetherSilver', { color: [0.62, 0.66, 0.92], metallic: 0.95, roughness: 0.24 });
  const trimBright = makeMat('AetherSilverBright', { color: [0.82, 0.86, 1.0], metallic: 0.95, roughness: 0.16 });
  const pages = makeMat('AetherPages', { color: [0.78, 0.74, 0.62], roughness: 0.78 });
  const pageLine = makeMat('AetherPageLine', { color: [0.46, 0.40, 0.34], roughness: 0.85 });
  const ribbon = makeMat('AetherRibbon', { color: [0.42, 0.30, 0.92], roughness: 0.55 });
  const starOuter = makeMat('AetherStar', { color: [0.18, 0.06, 0.82], roughness: 0.22, emission: [0.18, 0.05, 0.90], emission_strength: 0.40 });
  const starHot = makeMat('AetherStarHot', { color: [0.12, 0.42, 1.0], roughness: 0.18, emission: [0.10, 0.38, 1.0], emission_strength: 0.78 });
  const core = makeMat('AetherCore', { color: [0.52, 0.80, 1.0], roughness: 0.12, emission: [0.34, 0.66, 1.0], emission_strength: 1.05 });

  const items = buildBook({ mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon } });
  const CX = -0.05;
  const YF = -0.23;
  const EB = YF - 0.025;
  const EF = YF - 0.15;
  const EFA = YF - 0.19;

  // Broken orbit halo behind the star
  const haloY = YF - 0.07;
  const halo1 = makeCrescent('AetherHaloA', CX, 0.02, 0.435, 0.072, 12, 162, 0.06, trim, { seg: 24 });
  halo1.location.y = haloY;
  items.push(halo1);
  const halo2 = makeCrescent('AetherHaloB', CX, 0.02, 0.435, 0.072, 194, 344, 0.06, trim, { seg: 24 });
  halo2.location.y = haloY;
  items.push(halo2);

  // 4-point star made from crossed thick faceted diamonds
  items.push(makePolyPrism('AetherStarV', diamondPts(CX, 0.02, 0.195, 0.69), EB, EF, starOuter, 0.52));
  items.push(makePolyPrism('AetherStarH', diamondPts(CX, 0.02, 0.50, 0.185), EB, EF, starOuter, 0.52));
  items.push(makePolyPrism('AetherStarVHot', diamondPts(CX, 0.02, 0.086, 0.49), EF - 0.015, EFA, starHot, 0.56));
  items.push(makePolyPrism('AetherStarHHot', diamondPts(CX, 0.02, 0.365, 0.082), EF - 0.015, EFA, starHot, 0.56));
  items.push(addIco('AetherCoreGem', 0.105, [CX, EFA - 0.035, 0.02], core, { sub: 1, scale: [1, 0.8, 1] }));

  // Sparkle diamonds
  const sparks = [
    [-0.42, 0.50, 0.085, 0.028],
    [0.39, -0.46, 0.078, 0.026],
    [0.40, 0.52, 0.058, 0.020],
    [-0.43, -0.44, 0.056, 0.020]
  ];
  for (let i = 0; i < sparks.length; i++) {
    const s = sparks[i];
    items.push(makePolyPrism('AetherSpark' + i, diamondPts(CX + s[0], s[1], s[2], s[3]), EB, EF - 0.01, starHot, 0.6));
  }
  return items;
}

// ---------------------------------------------------------------------------
// 2. Fire Tome — red/orange flame
// ---------------------------------------------------------------------------

function buildFireTome() {
  const cover = makeMat('FireLeather', { color: [0.36, 0.018, 0.012], roughness: 0.50, coat: 0.22 });
  const panel = makeMat('FirePanel', { color: [0.18, 0.008, 0.006], roughness: 0.60 });
  const trim = makeMat('FireGold', { color: [1.0, 0.68, 0.20], metallic: 1.0, roughness: 0.24 });
  const trimBright = makeMat('FireGoldBright', { color: [1.0, 0.82, 0.38], metallic: 1.0, roughness: 0.16 });
  const pages = makeMat('FirePages', { color: [0.80, 0.73, 0.55], roughness: 0.78 });
  const pageLine = makeMat('FirePageLine', { color: [0.48, 0.38, 0.24], roughness: 0.85 });
  const ribbon = makeMat('FireRibbon', { color: [0.95, 0.48, 0.08], roughness: 0.55 });
  const flameOuter = makeMat('FireFlameOuter', { color: [0.36, 0.014, 0.001], roughness: 0.40, emission: [0.95, 0.03, 0.001], emission_strength: 0.25 });
  const flameMid = makeMat('FireFlameMid', { color: [0.68, 0.075, 0.002], roughness: 0.32, emission: [1.0, 0.07, 0.001], emission_strength: 0.42 });
  const flameInner = makeMat('FireFlameInner', { color: [0.92, 0.34, 0.012], roughness: 0.25, emission: [1.0, 0.27, 0.006], emission_strength: 0.62 });

  const items = buildBook({ mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon } });
  const CX = -0.05;
  const YF = -0.23;

  // Multi-layer sculpted flame emerging from the cover
  items.push(makeFlame('FireFlameSideL', [CX - 0.23, YF - 0.05, -0.44], 0.60, 0.135, -0.12, -0.02, flameMid, { sides: 10, seed: 1.4 }));
  items.push(makeFlame('FireFlameSideR', [CX + 0.24, YF - 0.05, -0.44], 0.68, 0.140, 0.13, -0.02, flameMid, { sides: 10, seed: 3.0 }));
  items.push(makeFlame('FireFlameOuter', [CX + 0.02, YF - 0.04, -0.46], 1.11, 0.285, 0.05, 0.01, flameOuter, { sides: 12, seed: 0.5 }));
  items.push(makeFlame('FireFlameMid', [CX + 0.025, YF - 0.09, -0.44], 0.85, 0.20, 0.04, 0.0, flameMid, { sides: 12, seed: 1.1 }));
  items.push(makeFlame('FireFlameInner', [CX + 0.01, YF - 0.14, -0.42], 0.56, 0.115, 0.03, 0.0, flameInner, { sides: 10, seed: 0.7 }));

  // Gold base bar under the flame
  items.push(addCube('FireBaseBar', [0.56, 0.075, 0.075], [CX, YF - 0.045, -0.53], trim));
  items.push(addIco('FireBaseStudL', 0.062, [CX - 0.30, YF - 0.055, -0.53], trimBright, { sub: 1, scale: [1, 0.7, 1] }));
  items.push(addIco('FireBaseStudR', 0.062, [CX + 0.30, YF - 0.055, -0.53], trimBright, { sub: 1, scale: [1, 0.7, 1] }));

  // Floating embers
  const embers = [
    [CX - 0.32, -0.31, 0.40, 0.046],
    [CX + 0.34, -0.31, 0.30, 0.050],
    [CX + 0.27, -0.31, 0.59, 0.038],
    [CX - 0.27, -0.31, 0.60, 0.032],
    [CX - 0.37, -0.31, 0.10, 0.030]
  ];
  for (let i = 0; i < embers.length; i++) {
    const e = embers[i];
    items.push(addIco('FireEmber' + i, e[3], [e[0], e[1], e[2]], flameInner, { sub: 1 }));
  }
  return items;
}

// ---------------------------------------------------------------------------
// 3. Firestorm Tome — crimson/gold swirling firestorm
// ---------------------------------------------------------------------------

function buildFirestormTome() {
  const cover = makeMat('FirestormLeather', { color: [0.25, 0.010, 0.028], roughness: 0.46, coat: 0.30 });
  const panel = makeMat('FirestormPanel', { color: [0.085, 0.005, 0.012], roughness: 0.58 });
  const trim = makeMat('FirestormGold', { color: [0.96, 0.62, 0.14], metallic: 1.0, roughness: 0.20 });
  const trimBright = makeMat('FirestormGoldBright', { color: [1.0, 0.82, 0.40], metallic: 1.0, roughness: 0.14 });
  const pages = makeMat('FirestormGiltPages', { color: [0.84, 0.66, 0.30], metallic: 0.45, roughness: 0.38 });
  const pageLine = makeMat('FirestormPageLine', { color: [0.40, 0.24, 0.08], roughness: 0.60 });
  const ribbon = makeMat('FirestormRibbon', { color: [0.98, 0.68, 0.18], metallic: 0.25, roughness: 0.42 });
  const swirl = makeMat('FirestormSwirl', { color: [0.40, 0.018, 0.007], roughness: 0.28, emission: [0.95, 0.035, 0.002], emission_strength: 0.35 });
  const hot = makeMat('FirestormHot', { color: [0.82, 0.17, 0.007], roughness: 0.24, emission: [1.0, 0.16, 0.004], emission_strength: 0.52 });
  const core = makeMat('FirestormCore', { color: [1.0, 0.50, 0.06], roughness: 0.18, emission: [1.0, 0.38, 0.03], emission_strength: 0.78 });

  const items = buildBook({
    thick: 0.58,
    bigCorners: true,
    bandZ: [-0.70, -0.35, 0.0, 0.35, 0.70],
    mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon }
  });
  const CX = -0.05;
  const YF = -0.29;

  // Outer swirling fire arms (3 comma-shaped crescents)
  const outerArcs = [[18, 142], [138, 262], [258, 382]];
  for (let i = 0; i < outerArcs.length; i++) {
    const c = makeCrescent('FirestormArm' + i, CX, 0.02, 0.355, 0.235, outerArcs[i][0], outerArcs[i][1], 0.14, swirl, { seg: 26 });
    c.location.y = YF - 0.085;
    items.push(c);
  }
  // Inner hot swirl arms
  const innerArcs = [[46, 166], [166, 286], [286, 406]];
  for (let i = 0; i < innerArcs.length; i++) {
    const c = makeCrescent('FirestormInner' + i, CX, 0.02, 0.20, 0.135, innerArcs[i][0], innerArcs[i][1], 0.12, hot, { seg: 22 });
    c.location.y = YF - 0.15;
    items.push(c);
  }
  // Glowing core
  items.push(addIco('FirestormCoreGem', 0.12, [CX, YF - 0.19, 0.02], core, { sub: 1, scale: [1, 0.65, 1] }));

  // Gold corner sparks
  const sparks = [[-0.41, 0.56, 0.042], [0.41, 0.56, 0.042], [-0.41, -0.53, 0.036], [0.41, -0.53, 0.036]];
  for (let i = 0; i < sparks.length; i++) {
    const s = sparks[i];
    items.push(addIco('FirestormSpark' + i, s[2], [CX + s[0], YF - 0.09, s[1]], hot, { sub: 1, scale: [1, 0.7, 1] }));
  }
  return items;
}

// ---------------------------------------------------------------------------
// 4. Gale Tome — teal/cyan wind swirl
// ---------------------------------------------------------------------------

function addWindBand(items, name, wavePts, curlCenter, curlStartDeg, curlSweepDeg, curlR0, curlR1, mat, y, thick, wBase, wCurlTail, nCurl) {
  const pts = [];
  const ws = [];
  for (let i = 0; i < wavePts.length; i++) {
    const t = i / (wavePts.length - 1);
    pts.push(wavePts[i]);
    ws.push(wBase * (0.58 + 0.42 * Math.pow(Math.max(0.0001, Math.sin(Math.PI * Math.min(1, t * 0.88 + 0.12))), 0.5)));
  }
  for (let i = 1; i <= nCurl; i++) {
    const t = i / nCurl;
    const ang = ((curlStartDeg + curlSweepDeg * t) * Math.PI) / 180;
    const r = curlR0 + (curlR1 - curlR0) * t;
    pts.push([curlCenter[0] + Math.cos(ang) * r, curlCenter[1] + Math.sin(ang) * r]);
    const prevW = ws[ws.length - 1];
    ws.push(i === 1 ? prevW * 0.92 : Math.max(0.022, wBase * (0.78 - 0.62 * t)));
  }
  items.push(makeSweepRibbon(name, pts, ws, thick, mat, { y: y }));
  return { pts: pts, ws: ws };
}

function buildGaleTome() {
  const cover = makeMat('GaleLeather', { color: [0.015, 0.25, 0.30], roughness: 0.50, coat: 0.22 });
  const panel = makeMat('GalePanel', { color: [0.008, 0.13, 0.18], roughness: 0.60 });
  const trim = makeMat('GaleGold', { color: [0.95, 0.80, 0.48], metallic: 1.0, roughness: 0.24 });
  const trimBright = makeMat('GaleGoldBright', { color: [1.0, 0.90, 0.64], metallic: 1.0, roughness: 0.16 });
  const pages = makeMat('GalePages', { color: [0.80, 0.78, 0.66], roughness: 0.78 });
  const pageLine = makeMat('GalePageLine', { color: [0.45, 0.50, 0.45], roughness: 0.85 });
  const ribbon = makeMat('GaleRibbon', { color: [0.50, 0.90, 0.93], roughness: 0.55 });
  const wind = makeMat('GaleWind', { color: [0.02, 0.50, 0.62], roughness: 0.28, emission: [0.02, 0.58, 0.75], emission_strength: 0.55 });
  const windLight = makeMat('GaleWindLight', { color: [0.58, 0.92, 0.97], roughness: 0.22, emission: [0.32, 0.78, 0.95], emission_strength: 0.70 });

  const items = buildBook({ mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon } });
  const CX = -0.05;
  const YF = -0.23;

  // --- Upper wind ribbon: wave flowing right into a clockwise curl ---
  const topWave = [];
  const topN = 11;
  for (let i = 0; i < topN; i++) {
    const t = i / (topN - 1);
    const x = CX - 0.45 + t * (0.65);
    const z = 0.335 + 0.055 * Math.sin(t * Math.PI * 2.0);
    topWave.push([x, z]);
  }
  // connect wave end (CX+0.20, ~0.335) to curl start around center (CX+0.30, 0.30)
  topWave[topN - 1] = [CX + 0.202, 0.372];
  const topBand = addWindBand(items, 'GaleTop', topWave, [CX + 0.30, 0.30], 140, -300, 0.128, 0.052, wind, YF - 0.085, 0.115, 0.135, 0.04, 14);

  // --- Middle wind ribbon: long S-wave sweeping across the cover ---
  const midWave = [];
  const midN = 15;
  for (let i = 0; i < midN; i++) {
    const t = i / (midN - 1);
    const x = CX - 0.475 + t * 0.955;
    const z = 0.02 + 0.082 * Math.sin(t * Math.PI * 2.0);
    midWave.push([x, z]);
  }
  const midWs = [];
  for (let i = 0; i < midN; i++) {
    const t = i / (midN - 1);
    midWs.push(0.145 * (0.5 + 0.5 * Math.pow(Math.max(0.0001, Math.sin(Math.PI * Math.min(1, t * 0.9 + 0.1))), 0.55)));
  }
  items.push(makeSweepRibbon('GaleMid', midWave, midWs, 0.12, wind, { y: YF - 0.085 }));

  // --- Lower wind ribbon: wave flowing left into a counter-clockwise curl ---
  const botWave = [];
  const botN = 11;
  for (let i = 0; i < botN; i++) {
    const t = i / (botN - 1);
    const x = CX + 0.40 - t * 0.60;
    const z = -0.335 + 0.075 * t + 0.055 * Math.sin(t * Math.PI * 2.0);
    botWave.push([x, z]);
  }
  botWave[botN - 1] = [CX - 0.198, -0.256];
  const botBand = addWindBand(items, 'GaleBot', botWave, [CX - 0.285, -0.315], 50, 295, 0.130, 0.052, wind, YF - 0.085, 0.115, 0.135, 0.04, 14);

  // Light inner highlights along each ribbon (proud ridge)
  function addHighlight(name, pts, ws, y) {
    const hp = [];
    const hw = [];
    const n = pts.length;
    const i0 = Math.floor(n * 0.10);
    const i1 = Math.ceil(n * 0.86);
    for (let i = i0; i <= i1 && i < n; i++) {
      hp.push(pts[i]);
      const t = (i - i0) / Math.max(1, i1 - i0);
      hw.push(0.042 * (0.45 + 0.55 * Math.sin(Math.PI * t)));
    }
    items.push(makeSweepRibbon(name, hp, hw, 0.132, windLight, { y: y }));
  }
  addHighlight('GaleTopHi', topBand.pts, topBand.ws, YF - 0.085);
  addHighlight('GaleMidHi', midWave, midWs, YF - 0.085);
  addHighlight('GaleBotHi', botBand.pts, botBand.ws, YF - 0.085);

  // Small airy motes near curls
  items.push(addIco('GaleMoteA', 0.050, [CX - 0.40, YF - 0.085, 0.58], windLight, { sub: 1 }));
  items.push(addIco('GaleMoteB', 0.042, [CX + 0.42, YF - 0.085, -0.52], windLight, { sub: 1 }));
  items.push(addIco('GaleMoteC', 0.036, [CX - 0.14, YF - 0.085, 0.60], wind, { sub: 1 }));
  return items;
}

// ---------------------------------------------------------------------------
// 5. Tempest Tome — deep blue/white storm cloud + lightning
// ---------------------------------------------------------------------------

const BOLT_CANON = [
  [0.0, 0.7], [0.45, 0.7], [0.12, 0.15], [0.38, 0.15],
  [-0.3, -0.7], [-0.1, -0.05], [-0.38, -0.05]
];

function boltPts(cx, cz, sx, sz) {
  return BOLT_CANON.map(function (p) { return [cx + p[0] * sx, cz + p[1] * sz]; });
}

function buildTempestTome() {
  const cover = makeMat('TempestLeather', { color: [0.018, 0.06, 0.27], roughness: 0.50, coat: 0.25 });
  const panel = makeMat('TempestPanel', { color: [0.008, 0.030, 0.155], roughness: 0.60 });
  const trim = makeMat('TempestSteel', { color: [0.62, 0.74, 0.86], metallic: 0.95, roughness: 0.22 });
  const trimBright = makeMat('TempestSteelBright', { color: [0.82, 0.90, 0.97], metallic: 0.95, roughness: 0.15 });
  const pages = makeMat('TempestPages', { color: [0.79, 0.80, 0.77], roughness: 0.78 });
  const pageLine = makeMat('TempestPageLine', { color: [0.42, 0.46, 0.52], roughness: 0.85 });
  const ribbon = makeMat('TempestRibbon', { color: [0.58, 0.78, 0.96], roughness: 0.55 });
  const cloudLight = makeMat('TempestCloudLight', { color: [0.62, 0.74, 0.90], roughness: 0.50, emission: [0.26, 0.40, 0.68], emission_strength: 0.12 });
  const cloudShade = makeMat('TempestCloudShade', { color: [0.15, 0.27, 0.58], roughness: 0.58, emission: [0.06, 0.15, 0.42], emission_strength: 0.14 });
  const bolt = makeMat('TempestBolt', { color: [0.86, 0.46, 0.015], roughness: 0.30, metallic: 0.10, emission: [1.0, 0.42, 0.008], emission_strength: 0.16 });
  const rain = makeMat('TempestRain', { color: [0.30, 0.62, 1.0], roughness: 0.20, emission: [0.16, 0.46, 1.0], emission_strength: 0.45 });

  const items = buildBook({ mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon } });
  const CX = -0.05;
  const YF = -0.23;
  const EB = YF - 0.02;

  // Puffy storm cloud (flattened smooth spheres with clear lobes)
  const cloudY = YF - 0.02;
  const puffsTop = [
    [CX - 0.29, 0.10, 0.160],
    [CX - 0.10, 0.24, 0.205],
    [CX + 0.13, 0.22, 0.190],
    [CX + 0.31, 0.10, 0.150]
  ];
  const puffsBase = [
    [CX - 0.10, 0.05, 0.165],
    [CX + 0.12, 0.05, 0.160]
  ];
  for (let i = 0; i < puffsBase.length; i++) {
    const p = puffsBase[i];
    items.push(addSphere('TempestCloudBase' + i, p[2], [p[0], cloudY + 0.02, p[1]], cloudShade, { seg: 18, rings: 9, scale: [1.08, 0.48, 0.82] }));
  }
  for (let i = 0; i < puffsTop.length; i++) {
    const p = puffsTop[i];
    items.push(addSphere('TempestCloudTop' + i, p[2], [p[0], cloudY, p[1]], cloudLight, { seg: 18, rings: 9, scale: [1.0, 0.52, 1.0] }));
  }

  // Lightning bolt dropping from the cloud
  const bPts = boltPts(CX + 0.02, -0.33, 0.62, 0.56);
  items.push(makePolyPrism('TempestBolt', bPts, YF - 0.05, YF - 0.195, bolt, 0.85));

  // Rain drops either side of the bolt
  const drops = [
    [CX - 0.40, -0.26, 0.044],
    [CX + 0.40, -0.40, 0.048],
    [CX - 0.34, -0.52, 0.040]
  ];
  for (let i = 0; i < drops.length; i++) {
    const d = drops[i];
    items.push(addSphere('TempestDrop' + i, d[2], [d[0], YF - 0.075, d[1]], rain, { seg: 14, rings: 8, scale: [0.72, 0.5, 1.35] }));
  }
  return items;
}

// ---------------------------------------------------------------------------
// 6. Thunder Tome — blue-violet lightning bolt
// ---------------------------------------------------------------------------

function buildThunderTome() {
  const cover = makeMat('ThunderLeather', { color: [0.105, 0.065, 0.42], roughness: 0.50, coat: 0.25 });
  const panel = makeMat('ThunderPanel', { color: [0.05, 0.025, 0.27], roughness: 0.60 });
  const trim = makeMat('ThunderGold', { color: [1.0, 0.72, 0.16], metallic: 1.0, roughness: 0.20 });
  const trimBright = makeMat('ThunderGoldBright', { color: [1.0, 0.84, 0.40], metallic: 1.0, roughness: 0.15 });
  const pages = makeMat('ThunderPages', { color: [0.80, 0.75, 0.58], roughness: 0.78 });
  const pageLine = makeMat('ThunderPageLine', { color: [0.45, 0.38, 0.24], roughness: 0.85 });
  const ribbon = makeMat('ThunderRibbon', { color: [0.95, 0.76, 0.26], roughness: 0.55 });
  const boltGold = makeMat('ThunderBolt', { color: [0.90, 0.48, 0.015], roughness: 0.26, metallic: 0.15, emission: [1.0, 0.42, 0.008], emission_strength: 0.17 });
  const aura = makeMat('ThunderAura', { color: [0.28, 0.11, 0.90], roughness: 0.25, emission: [0.32, 0.12, 1.0], emission_strength: 0.55 });
  const spark = makeMat('ThunderSpark', { color: [0.72, 0.82, 1.0], roughness: 0.15, emission: [0.45, 0.60, 1.0], emission_strength: 0.85 });

  const items = buildBook({ mats: { cover, panel, trim, trimBright, pages, pageLine, ribbon } });
  const CX = -0.05;
  const YF = -0.23;
  const EB = YF - 0.02;

  // Glowing violet electric aura bolt behind the gold bolt
  items.push(makePolyPrism('ThunderAura', boltPts(CX, 0.0, 0.88, 1.02), EB, YF - 0.085, aura, 0.88));
  // Bold gold lightning bolt
  items.push(makePolyPrism('ThunderBolt', boltPts(CX, 0.0, 0.68, 0.95), YF - 0.07, YF - 0.19, boltGold, 0.86));

  // Sparkle diamonds around the bolt
  const sparks = [
    [CX - 0.44, 0.50, 0.078, 0.026],
    [CX + 0.40, -0.47, 0.078, 0.026],
    [CX + 0.38, 0.55, 0.054, 0.019],
    [CX - 0.44, -0.54, 0.054, 0.019]
  ];
  for (let i = 0; i < sparks.length; i++) {
    const s = sparks[i];
    items.push(makePolyPrism('ThunderSpark' + i, diamondPts(s[0], s[1], s[2], s[3]), EB, YF - 0.12, spark, 0.6));
  }

  // Tiny gold arc dots near bolt notches
  items.push(addIco('ThunderDotA', 0.036, [CX - 0.33, YF - 0.10, 0.22], boltGold, { sub: 1 }));
  items.push(addIco('ThunderDotB', 0.032, [CX + 0.35, YF - 0.10, -0.20], boltGold, { sub: 1 }));
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'aether_tome', build: buildAetherTome, out: 'icon_aether_tome.png' },
  { id: 'fire_tome', build: buildFireTome, out: 'icon_fire_tome.png' },
  { id: 'firestorm_tome', build: buildFirestormTome, out: 'icon_firestorm_tome.png' },
  { id: 'gale_tome', build: buildGaleTome, out: 'icon_gale_tome.png' },
  { id: 'tempest_tome', build: buildTempestTome, out: 'icon_tempest_tome.png' },
  { id: 'thunder_tome', build: buildThunderTome, out: 'icon_thunder_tome.png' }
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
  path: '/tmp/baku_qa/sheet_icons_tomes_storm.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_tomes_storm.png', count: rendered.length };
