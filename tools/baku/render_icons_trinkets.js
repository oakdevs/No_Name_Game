import { Matrix, Vector } from 'mathutils';

// Trinket icon generator (6 icons):
//   hunter_talisman, iron_ring, sage_circlet, speed_charm, moon_herb, phoenix_feather
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku && \
//   ~/.local/bin/ba --session ds-baku-ic-trinkets script --timeout_ms 600000 \
//     --root <repo> tools/baku/render_icons_trinkets.js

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
  if (o.rotQuat) ob.rotation_euler = o.rotQuat.to_euler();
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
function makeLathe(name, profile, sides, mat, smooth) {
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
      for (let s = 0; s < sides; s++) {
        const a = (2 * Math.PI * s) / sides;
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
    const tp = opts.taperPow !== undefined ? opts.taperPow : 0.72;
    const w = Math.max(0.004, width * Math.pow(Math.max(0.0001, wave), tp));
    const th = thickness * Math.max(0.12, Math.pow(Math.max(0.0001, wave), 0.45));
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

// Scalloped feather slab in XZ plane with asymmetric half-widths.
function makeFeather(name, p0, p1, wLeft, wRight, thickness, bend, mat, opts) {
  opts = opts || {};
  const seg = opts.seg || 20;
  const notch = opts.notch !== undefined ? opts.notch : 0.16;
  const barbs = opts.barbs || 5;
  const taperPow = opts.taperPow !== undefined ? opts.taperPow : 0.55;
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
    const shape = Math.pow(Math.max(0.0001, wave), taperPow);
    const scallop = 1 - notch * (0.5 - 0.5 * Math.cos(2 * Math.PI * barbs * t));
    const wl = Math.max(0.004, wLeft * shape * scallop);
    const wr = Math.max(0.004, wRight * shape * scallop);
    const th = thickness * Math.max(0.14, Math.pow(Math.max(0.0001, wave), 0.45));
    const ax = cx0 + px * wl;
    const az = cz0 + pz * wl;
    const bx = cx0 - px * wr;
    const bz = cz0 - pz * wr;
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
  return makeMeshObj(name, verts, faces, mat, opts.smooth || false);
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

// Curved tube swept along an arbitrary 3D polyline.
function makeTube(name, pts, radii, sides, mat, smooth) {
  const P = [];
  for (let i = 0; i < pts.length; i++) P.push(new Vector(pts[i]));
  const n = P.length;
  const verts = [];
  const faces = [];
  for (let i = 0; i < n; i++) {
    const prev = P[Math.max(0, i - 1)];
    const next = P[Math.min(n - 1, i + 1)];
    const t = next.sub(prev).normalized();
    const ref = Math.abs(t.y) > 0.92 ? new Vector([1, 0, 0]) : new Vector([0, 1, 0]);
    const u = t.cross(ref).normalized();
    const v = t.cross(u).normalized();
    let r;
    if (typeof radii === 'function') r = radii(n > 1 ? i / (n - 1) : 0);
    else if (Array.isArray(radii)) r = radii[i];
    else r = radii;
    const c = P[i];
    for (let s = 0; s < sides; s++) {
      const a = (2 * Math.PI * s) / sides;
      const p = c.add(u.mul(Math.cos(a) * r)).add(v.mul(Math.sin(a) * r));
      verts.push([p.x, p.y, p.z]);
    }
  }
  for (let i = 0; i < n - 1; i++) {
    for (let s = 0; s < sides; s++) {
      const s2 = (s + 1) % sides;
      faces.push([i * sides + s, i * sides + s2, (i + 1) * sides + s2, (i + 1) * sides + s]);
    }
  }
  const capA = [];
  for (let s = sides - 1; s >= 0; s--) capA.push(s);
  faces.push(capA);
  const capB = [];
  for (let s = 0; s < sides; s++) capB.push((n - 1) * sides + s);
  faces.push(capB);
  return makeMeshObj(name, verts, faces, mat, smooth !== undefined ? smooth : true);
}

// Beveled ring band in the XZ plane (axis along Y).
function makeRingBand(name, R, radialHalf, depthHalf, segs, mat, opts) {
  opts = opts || {};
  const bevel = opts.bevel !== undefined ? opts.bevel : 0.4;
  const rb = Math.min(radialHalf, depthHalf) * bevel;
  const prof = [
    [radialHalf - rb, -depthHalf],
    [radialHalf, -depthHalf + rb],
    [radialHalf, depthHalf - rb],
    [radialHalf - rb, depthHalf],
    [-(radialHalf - rb), depthHalf],
    [-radialHalf, depthHalf - rb],
    [-radialHalf, -depthHalf + rb],
    [-(radialHalf - rb), -depthHalf]
  ];
  const K = prof.length;
  const verts = [];
  const faces = [];
  for (let i = 0; i < segs; i++) {
    const a = (2 * Math.PI * i) / segs;
    const ca = Math.cos(a);
    const sa = Math.sin(a);
    for (let k = 0; k < K; k++) {
      const rr = R + prof[k][0];
      verts.push([ca * rr, prof[k][1], sa * rr]);
    }
  }
  for (let i = 0; i < segs; i++) {
    const j = (i + 1) % segs;
    for (let k = 0; k < K; k++) {
      const k2 = (k + 1) % K;
      faces.push([i * K + k, i * K + k2, j * K + k2, j * K + k]);
    }
  }
  return makeMeshObj(name, verts, faces, mat, opts.smooth || false);
}

// Quadratic bezier helpers (3D and 2D)
function qbez3(p0, pc, p1, t) {
  const a = 1 - t;
  const b = 2 * a * t;
  const c = t * t;
  return [
    a * a * p0[0] + b * pc[0] + c * p1[0],
    a * a * p0[1] + b * pc[1] + c * p1[1],
    a * a * p0[2] + b * pc[2] + c * p1[2]
  ];
}

function bezPts3(p0, pc, p1, n) {
  const out = [];
  for (let i = 0; i <= n; i++) out.push(qbez3(p0, pc, p1, i / n));
  return out;
}

// Point on a makeLeaf/makeFeather centerline (XZ plane)
function curveXZ(p0, p1, bend, t) {
  const dx = p1[0] - p0[0];
  const dz = p1[1] - p0[1];
  const len = Math.sqrt(dx * dx + dz * dz);
  const px = -dz / len;
  const pz = dx / len;
  const wave = Math.sin(Math.PI * t);
  return [p0[0] + dx * t + px * bend * wave, p0[1] + dz * t + pz * bend * wave, px, pz];
}

function leafCurvePts(p0, p1, bend, yOff, thickness, t0, t1, n) {
  const out = [];
  for (let i = 0; i <= n; i++) {
    const t = t0 + (t1 - t0) * (i / n);
    const c = curveXZ(p0, p1, bend, t);
    const wave = Math.sin(Math.PI * t);
    const th = thickness * Math.max(0.12, Math.pow(Math.max(0.0001, wave), 0.45));
    out.push([c[0], yOff - th * 0.5 * 0.82, c[1]]);
  }
  return out;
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

function rotateGroup(items, axis, deg) {
  C.view_layer.update();
  const R = Matrix.Rotation((deg * Math.PI) / 180, 4, axis);
  for (let i = 0; i < items.length; i++) {
    items[i].matrix_world = R.matmul(items[i].matrix_world);
  }
  C.view_layer.update();
}

// ---------------------------------------------------------------------------
// 1. Hunter Talisman — beaded amber/teal necklace with fang & feather pendant
// ---------------------------------------------------------------------------

function buildHunterTalisman() {
  const leather = makeMat('TalismanCord', { color: [0.15, 0.065, 0.024], roughness: 0.66, coat: 0.10 });
  const leatherDark = makeMat('TalismanCordDark', { color: [0.075, 0.032, 0.012], roughness: 0.76 });
  const amber = makeMat('TribalAmber', { color: [0.70, 0.22, 0.010], roughness: 0.16, coat: 0.55, emission: [0.75, 0.17, 0.004], emission_strength: 0.16 });
  const amberDeep = makeMat('TribalAmberDeep', { color: [0.40, 0.095, 0.004], roughness: 0.20, coat: 0.50, emission: [0.50, 0.09, 0.002], emission_strength: 0.12 });
  const woodBead = makeMat('WoodBead', { color: [0.105, 0.045, 0.015], roughness: 0.64, coat: 0.10 });
  const bronze = makeMat('TalismanBronze', { color: [0.72, 0.42, 0.10], metallic: 0.85, roughness: 0.30, coat: 0.15 });
  const teal = makeMat('TalismanTeal', { color: [0.005, 0.25, 0.23], roughness: 0.10, coat: 0.65, emission: [0.009, 0.38, 0.31], emission_strength: 0.28 });
  const tealCore = makeMat('TalismanTealCore', { color: [0.10, 0.62, 0.53], roughness: 0.16, emission: [0.09, 0.68, 0.57], emission_strength: 0.70 });
  const ivory = makeMat('FangIvory', { color: [0.64, 0.54, 0.34], roughness: 0.40, coat: 0.22 });
  const ivoryTip = makeMat('FangIvoryTip', { color: [0.80, 0.72, 0.50], roughness: 0.30, coat: 0.28 });
  const featherGold = makeMat('TalismanFeatherGold', { color: [0.62, 0.27, 0.035], metallic: 0.35, roughness: 0.38, coat: 0.22, emission: [0.80, 0.22, 0.015], emission_strength: 0.12 });
  const featherTeal = makeMat('TalismanFeatherTeal', { color: [0.007, 0.24, 0.23], roughness: 0.34, coat: 0.30, emission: [0.012, 0.36, 0.31], emission_strength: 0.18 });

  const items = [];

  // Oval beaded necklace loop
  const loopCz = 0.34;
  const rx = 0.47;
  const rz = 0.50;
  const loopPts = [];
  for (let i = 0; i <= 44; i++) {
    const th = (2 * Math.PI * i) / 44;
    loopPts.push([rx * Math.cos(th), 0.0, loopCz + rz * Math.sin(th)]);
  }
  items.push(makeTube('NecklaceLoop', loopPts, 0.052, 9, leather, true));

  // Big faceted tribal beads strung around the loop (gap at the bottom for the pendant)
  const beadMats = [amber, woodBead, amberDeep, bronze, amber, woodBead, amber, bronze, amberDeep, woodBead, amber];
  const beadRad = [0.110, 0.092, 0.102, 0.090, 0.112, 0.094, 0.108, 0.090, 0.102, 0.092, 0.108];
  for (let i = 0; i < 11; i++) {
    const th = ((-72 + i * 32.4) * Math.PI) / 180;
    const bx = rx * Math.cos(th);
    const bz = loopCz + rz * Math.sin(th);
    items.push(addIco('LoopBead_' + i, beadRad[i], [bx, 0.0, bz], beadMats[i], { sub: 1, scale: [1.0, 1.0, 1.04], rot: [0.4 + i * 0.7, 0.3 * i, 0.2 * i] }));
  }
  // Bronze spacer rings between beads near the bottom
  for (let si = 0; si < 2; si++) {
    const sgn = si === 0 ? -1 : 1;
    const th = (-90 + sgn * 20) * Math.PI / 180;
    const sx = rx * Math.cos(th);
    const sz = loopCz + rz * Math.sin(th);
    const tx = -rx * Math.sin(th);
    const tz = rz * Math.cos(th);
    const dir = new Vector([tx, 0, tz]).normalized();
    items.push(addTorus('Spacer_' + si, 0.058, 0.028, [sx, 0, sz], bronze, { majorSeg: 14, minorSeg: 8, rotQuat: dir.to_track_quat('Z', 'Y') }));
  }
  // Leather wrap accents at the top of the loop
  const topDir = new Vector([1, 0, 0]);
  items.push(addTorus('TopWrap1', 0.056, 0.026, [-0.055, 0, loopCz + rz - 0.004], leatherDark, { majorSeg: 14, minorSeg: 8, rotQuat: topDir.to_track_quat('Z', 'Y') }));
  items.push(addTorus('TopWrap2', 0.056, 0.026, [0.055, 0, loopCz + rz - 0.004], leatherDark, { majorSeg: 14, minorSeg: 8, rotQuat: topDir.to_track_quat('Z', 'Y') }));

  // Pendant bail connecting loop bottom to medallion
  items.push(addTorus('PendantBail', 0.115, 0.045, [0, -0.10, -0.175], bronze, { rot: [Math.PI / 2, 0, 0], majorSeg: 24, minorSeg: 8 }));

  // Teal cabochon medallion in a bronze bezel
  const MZ = -0.405;
  const gem = makeLathe('TalismanGem', [[0.0, 0.0], [0.050, 0.155], [0.110, 0.205], [0.185, 0.115], [0.225, 0.0]], 8, teal, false);
  gem.rotation_euler = [Math.PI / 2, 0, 0];
  gem.location = [0, -0.15, MZ];
  items.push(gem);
  const core = makeLathe('TalismanGemCore', [[0.0, 0.0], [0.022, 0.062], [0.046, 0.082], [0.070, 0.0]], 8, tealCore, false);
  core.rotation_euler = [Math.PI / 2, 0, 0];
  core.location = [0, -0.315, MZ];
  items.push(core);
  items.push(addTorus('GemBezel', 0.205, 0.052, [0, -0.16, MZ], bronze, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 8 }));
  for (let k = 0; k < 4; k++) {
    const a = Math.PI / 4 + k * Math.PI / 2;
    items.push(addSphere('GemProng_' + k, 0.044, [Math.cos(a) * 0.228, -0.20, MZ + Math.sin(a) * 0.228], bronze, { seg: 12, rings: 6 }));
  }

  // Two long curved ivory fangs hanging from the medallion
  const sides = [-1, 1];
  for (let si = 0; si < 2; si++) {
    const sgn = sides[si];
    const f0 = [sgn * 0.150, -0.08, -0.60];
    const fc = [sgn * 0.29, -0.13, -0.96];
    const f1 = [sgn * 0.155, -0.06, -1.34];
    const rfn = function (t) { return 0.104 * Math.pow(1 - t, 0.82) + 0.010; };
    items.push(makeTube('Fang_' + si, bezPts3(f0, fc, f1, 14), rfn, 10, ivory, true));
    // brighter glossy ridge along the front of the fang
    const fp = bezPts3(f0, fc, f1, 10);
    const tipPts = [];
    for (let i = 4; i <= 10; i++) {
      const t = i / 10;
      const rr = rfn(t);
      tipPts.push([fp[i][0], fp[i][1] - rr * 0.45, fp[i][2]]);
    }
    items.push(makeTube('FangTip_' + si, tipPts, function (t) { return 0.038 * (1 - t) + 0.005; }, 8, ivoryTip, true));
    // bronze fang socket collar aligned to the fang root
    const fdir = new Vector(fc).sub(new Vector(f0)).normalized();
    const cloc = new Vector(f0).add(fdir.mul(0.085));
    items.push(addTorus('FangCollar_' + si, 0.112, 0.040, [cloc.x, cloc.y, cloc.z], bronze, { majorSeg: 20, minorSeg: 8, rotQuat: fdir.to_track_quat('Z', 'Y') }));
    // golden feather with a teal tip behind each fang, angled outward
    const e0 = [sgn * 0.18, 0.06, -0.44];
    const e1 = [sgn * 0.80, 0.08, -1.04];
    items.push(makeFeather('SideFeather_' + si, [e0[0], e0[2]], [e1[0], e1[2]], 0.175, 0.175, 0.115, sgn * -0.10, featherGold, { seg: 20, notch: 0.15, barbs: 4, taperPow: 0.60, yOffset: e0[1] }));
    const b0 = [e0[0] + (e1[0] - e0[0]) * 0.56, e0[2] + (e1[2] - e0[2]) * 0.56];
    const b1 = [e0[0] + (e1[0] - e0[0]) * 0.99, e0[2] + (e1[2] - e0[2]) * 0.99];
    items.push(makeLeaf('FeatherTip_' + si, b0, b1, 0.235, 0.135, sgn * -0.055, featherTeal, { seg: 12, yOffset: e0[1], taperPow: 0.62 }));
  }

  return items;
}

// ---------------------------------------------------------------------------
// 2. Iron Ring — chunky silver guard ring with gold crest and blue gem
// ---------------------------------------------------------------------------

function buildIronRing() {
  const silver = makeMat('GuardSilver', { color: [0.70, 0.73, 0.78], metallic: 1.0, roughness: 0.21, coat: 0.10 });
  const silverDark = makeMat('GuardSilverDark', { color: [0.14, 0.16, 0.20], metallic: 0.9, roughness: 0.34 });
  const gold = makeMat('RingGold', { color: [0.90, 0.56, 0.10], metallic: 0.88, roughness: 0.24 });
  const goldBright = makeMat('RingGoldBright', { color: [1.0, 0.78, 0.27], metallic: 0.88, roughness: 0.18 });
  const sapphire = makeMat('GuardSapphire', { color: [0.010, 0.085, 0.60], roughness: 0.08, coat: 0.72, emission: [0.018, 0.14, 0.82], emission_strength: 0.28 });
  const sapphireCore = makeMat('GuardSapphireCore', { color: [0.12, 0.42, 0.92], roughness: 0.12, emission: [0.09, 0.34, 0.90], emission_strength: 0.65 });

  const items = [];
  const CZ = -0.10;

  // Chunky beveled silver band
  const band = makeRingBand('RingBand', 0.56, 0.125, 0.19, 36, silver, { bevel: 0.46 });
  band.location = [0, 0, CZ];
  items.push(band);
  // Dark recessed trim rings on both faces
  items.push(addTorus('TrimFront', 0.56, 0.034, [0, -0.185, CZ], silverDark, { rot: [Math.PI / 2, 0, 0], majorSeg: 36, minorSeg: 8 }));
  items.push(addTorus('TrimBack', 0.56, 0.034, [0, 0.185, CZ], silverDark, { rot: [Math.PI / 2, 0, 0], majorSeg: 36, minorSeg: 8 }));
  // Gold inlay rivets on the front face along the band
  const rivetAngles = [8, 44, 136, 172, 220, 270, 320];
  for (let i = 0; i < rivetAngles.length; i++) {
    const a = (rivetAngles[i] * Math.PI) / 180;
    items.push(addSphere('BandRivet_' + i, 0.056, [Math.cos(a) * 0.56, -0.20, CZ + Math.sin(a) * 0.56], goldBright, { seg: 14, rings: 8 }));
  }
  // Gold bottom clasp plate on the band
  items.push(addSphere('BottomClasp', 0.125, [0, -0.195, CZ - 0.575], gold, { seg: 18, rings: 10, scale: [1.5, 0.42, 0.75] }));

  // Faceted gold crest plate sitting on top of the band
  const plate = makeLathe('CrestPlate', [[0.0, 0.0], [0.05, 0.27], [0.11, 0.35], [0.175, 0.24], [0.205, 0.0]], 8, gold, false);
  plate.rotation_euler = [Math.PI / 2, 0, 0];
  plate.scale = [1.10, 1.04, 1.0];
  plate.location = [0, -0.055, 0.67];
  items.push(plate);
  // Small faceted gold crown tips tucked at the top behind the bezel
  items.push(makeLeaf('CrestHornR', [0.17, 0.80], [0.31, 0.99], 0.135, 0.10, 0.03, gold, { seg: 8, yOffset: -0.06, taperPow: 0.6 }));
  items.push(makeLeaf('CrestHornL', [-0.17, 0.80], [-0.31, 0.99], 0.135, 0.10, -0.03, gold, { seg: 8, yOffset: -0.06, taperPow: 0.6 }));
  // Raised gold bezel ring framing the gem
  items.push(addTorus('GemBezel', 0.235, 0.058, [0, -0.235, 0.67], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 32, minorSeg: 10, scale: [0.94, 1.06, 1.0] }));
  // Faceted oval sapphire gem facing front (-Y)
  const gem = makeLathe('SapphireGem', [[0.0, 0.0], [0.045, 0.145], [0.10, 0.205], [0.16, 0.115], [0.20, 0.0]], 8, sapphire, false);
  gem.rotation_euler = [Math.PI / 2, 0, 0];
  gem.scale = [0.92, 1.06, 1.0];
  gem.location = [0, -0.205, 0.67];
  items.push(gem);
  // small bright inner facet highlight
  const gcore = makeLathe('SapphireCore', [[0.0, 0.0], [0.018, 0.040], [0.036, 0.054], [0.052, 0.0]], 8, sapphireCore, false);
  gcore.rotation_euler = [Math.PI / 2, 0, 0];
  gcore.scale = [0.92, 1.06, 1.0];
  gcore.location = [0, -0.392, 0.67];
  items.push(gcore);
  // Four gold prongs on bezel
  for (let k = 0; k < 4; k++) {
    const a = Math.PI / 4 + k * Math.PI / 2;
    items.push(addSphere('BezelProng_' + k, 0.044, [Math.cos(a) * 0.225 * 0.94, -0.275, 0.67 + Math.sin(a) * 0.225 * 1.06], goldBright, { seg: 12, rings: 6 }));
  }
  // Shoulder guard studs on both sides of the band
  items.push(addSphere('ShoulderStudL', 0.088, [-0.64, -0.08, 0.24], gold, { seg: 16, rings: 8, scale: [0.72, 0.95, 1.0] }));
  items.push(addSphere('ShoulderStudR', 0.088, [0.64, -0.08, 0.24], gold, { seg: 16, rings: 8, scale: [0.72, 0.95, 1.0] }));

  return items;
}

// ---------------------------------------------------------------------------
// 3. Sage Circlet — gold circlet with ice-blue gems and wing motifs
// ---------------------------------------------------------------------------

function buildSageCirclet() {
  const gold = makeMat('CircletGold', { color: [0.88, 0.55, 0.10], metallic: 0.9, roughness: 0.22 });
  const goldBright = makeMat('CircletGoldBright', { color: [1.0, 0.78, 0.27], metallic: 0.9, roughness: 0.16 });
  const goldDeep = makeMat('CircletGoldDeep', { color: [0.42, 0.23, 0.04], metallic: 0.85, roughness: 0.32 });
  const iceBlue = makeMat('CircletIceBlue', { color: [0.010, 0.15, 0.68], roughness: 0.08, coat: 0.70, emission: [0.018, 0.20, 0.88], emission_strength: 0.28 });
  const iceCore = makeMat('CircletIceCore', { color: [0.10, 0.42, 0.95], roughness: 0.12, emission: [0.07, 0.32, 0.92], emission_strength: 0.52 });
  const iceSide = makeMat('CircletIceSide', { color: [0.015, 0.20, 0.72], roughness: 0.09, coat: 0.65, emission: [0.026, 0.26, 0.92], emission_strength: 0.30 });

  const items = [];
  const a = 0.61;
  const b = 0.61 * 0.82;

  // Elliptical gold circlet band (in local XY plane, front = -Y)
  items.push(addTorus('CircletBand', a, 0.088, [0, 0, 0], gold, { majorSeg: 40, minorSeg: 12, scale: [1.0, 0.82, 1.0] }));
  items.push(addTorus('CircletRimTop', a, 0.030, [0, 0, 0.056], goldBright, { majorSeg: 40, minorSeg: 8, scale: [1.0, 0.82, 1.0] }));
  items.push(addTorus('CircletRimBot', a, 0.026, [0, 0, -0.056], goldDeep, { majorSeg: 40, minorSeg: 8, scale: [1.0, 0.82, 1.0] }));
  // Decorative beads along the band sides/back
  const beadAngles = [0, 35, 70, 110, 145, 180];
  for (let i = 0; i < beadAngles.length; i++) {
    const th = (beadAngles[i] * Math.PI) / 180;
    items.push(addIco('BandBead_' + i, 0.066, [a * Math.cos(th), b * Math.sin(th), 0.084], goldBright, { sub: 1, scale: [1, 1, 0.85] }));
  }

  // Small round ice-blue gems on the front sides of the band
  for (let si = 0; si < 2; si++) {
    const sgn = si === 0 ? -1 : 1;
    const th = (-90 + sgn * 64) * Math.PI / 180;
    const gx = a * Math.cos(th);
    const gy = b * Math.sin(th);
    items.push(addSphere('SideCup_' + si, 0.145, [gx, gy, 0.078], goldBright, { seg: 18, rings: 10, scale: [1.0, 1.0, 0.55] }));
    items.push(addSphere('SideGem_' + si, 0.105, [gx, gy, 0.128], iceSide, { seg: 18, rings: 10 }));
    items.push(addSphere('SideGemCore_' + si, 0.034, [gx, gy - 0.066, 0.150], iceCore, { seg: 14, rings: 8 }));
  }

  // Central gold backing leaf and tall faceted ice-blue spire gem
  items.push(makeLeaf('GemBacking', [0, 0.06], [0, 1.10], 0.56, 0.125, 0.0, gold, { seg: 14, yOffset: -0.42, taperPow: 0.80 }));
  items.push(makeLeaf('GemBackingInner', [0, 0.14], [0, 1.02], 0.42, 0.14, 0.0, goldDeep, { seg: 12, yOffset: -0.40, taperPow: 0.78 }));
  const gem = makeLathe('SpireGem', [[0.0, 0.0], [0.08, 0.105], [0.42, 0.218], [0.94, 0.0]], 8, iceBlue, false);
  gem.scale = [1.0, 0.58, 1.0];
  gem.location = [0, -0.51, 0.12];
  items.push(gem);
  // inner bright core shard
  const gcore = makeLathe('SpireCore', [[0.0, 0.0], [0.05, 0.036], [0.20, 0.068], [0.46, 0.0]], 6, iceCore, false);
  gcore.scale = [1.0, 0.30, 1.0];
  gcore.location = [0, -0.595, 0.34];
  items.push(gcore);
  // Gold base collar and filigree scrolls framing the gem bottom
  items.push(addTorus('GemCollar', 0.17, 0.055, [0, -0.465, 0.16], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 28, minorSeg: 10 }));
  items.push(addSphere('GemCollarBead', 0.105, [0, -0.52, 0.13], gold, { seg: 18, rings: 10, scale: [1.15, 0.75, 0.85] }));
  items.push(makeLeaf('BaseScrollR', [0.10, 0.14], [0.42, 0.32], 0.115, 0.09, 0.06, goldBright, { seg: 10, yOffset: -0.435, taperPow: 0.7 }));
  items.push(makeLeaf('BaseScrollL', [-0.10, 0.14], [-0.42, 0.32], 0.115, 0.09, -0.06, goldBright, { seg: 10, yOffset: -0.435, taperPow: 0.7 }));

  // Swept gold wing / feather motifs on both sides (alternating bright and deep gold)
  const wings = [
    { p0: [0.20, 0.20], p1: [0.82, 1.00], width: 0.215, bend: 0.11, mat: goldBright },
    { p0: [0.24, 0.12], p1: [0.91, 0.76], width: 0.225, bend: 0.13, mat: gold },
    { p0: [0.25, 0.03], p1: [0.84, 0.42], width: 0.195, bend: 0.11, mat: goldBright },
    { p0: [0.22, -0.06], p1: [0.66, 0.12], width: 0.155, bend: 0.08, mat: goldDeep }
  ];
  for (let i = 0; i < wings.length; i++) {
    const w = wings[i];
    items.push(makeLeaf('WingR_' + i, w.p0, w.p1, w.width, 0.10, w.bend, w.mat, { seg: 14, yOffset: -0.385, taperPow: 0.64 }));
    items.push(makeLeaf('WingL_' + i, [-w.p0[0], w.p0[1]], [-w.p1[0], w.p1[1]], w.width, 0.10, -w.bend, w.mat, { seg: 14, yOffset: -0.385, taperPow: 0.64 }));
  }
  // Deep gold wing-root cups
  items.push(addSphere('WingRootR', 0.09, [0.25, -0.42, 0.10], goldDeep, { seg: 16, rings: 8 }));
  items.push(addSphere('WingRootL', 0.09, [-0.25, -0.42, 0.10], goldDeep, { seg: 16, rings: 8 }));

  // Tilt circlet toward camera so the opening and front jewels present cleanly
  rotateGroup(items, 'X', 21);
  return items;
}

// ---------------------------------------------------------------------------
// 4. Speed Charm — golden winged charm with teal gem and top loop
// ---------------------------------------------------------------------------

function buildSpeedCharm() {
  const gold = makeMat('CharmGold', { color: [0.88, 0.55, 0.10], metallic: 0.9, roughness: 0.22 });
  const goldBright = makeMat('CharmGoldBright', { color: [1.0, 0.78, 0.27], metallic: 0.9, roughness: 0.16 });
  const goldDeep = makeMat('CharmGoldDeep', { color: [0.42, 0.23, 0.04], metallic: 0.85, roughness: 0.32 });
  const teal = makeMat('SpeedTeal', { color: [0.003, 0.22, 0.125], roughness: 0.08, coat: 0.70, emission: [0.006, 0.40, 0.19], emission_strength: 0.26 });
  const tealCore = makeMat('SpeedTealCore', { color: [0.09, 0.58, 0.34], roughness: 0.14, emission: [0.07, 0.56, 0.28], emission_strength: 0.60 });

  const items = [];

  // Gold almond backing plate
  items.push(makeLeaf('CharmBack', [0, -0.78], [0, 0.52], 0.47, 0.14, 0.0, goldDeep, { seg: 14, yOffset: 0.03, taperPow: 0.72 }));
  // Faceted teal gem, vertical oval
  const gem = makeLathe('CharmGem', [[0.0, 0.0], [0.12, 0.12], [0.42, 0.205], [0.72, 0.14], [0.84, 0.0]], 8, teal, false);
  gem.scale = [1.0, 0.62, 1.0];
  gem.location = [0, -0.10, -0.44];
  items.push(gem);
  const gcore = makeLathe('CharmGemCore', [[0.0, 0.0], [0.055, 0.040], [0.225, 0.075], [0.40, 0.0]], 6, tealCore, false);
  gcore.scale = [1.0, 0.32, 1.0];
  gcore.location = [0, -0.212, -0.22];
  items.push(gcore);
  // Gold bezel ring around the gem
  items.push(addTorus('CharmBezel', 0.205, 0.048, [0, -0.065, -0.02], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 30, minorSeg: 10, scale: [1.0, 1.46, 1.0] }));
  // Gold claws gripping the gem
  for (let k = 0; k < 4; k++) {
    const a = Math.PI / 4 + k * Math.PI / 2;
    items.push(addSphere('CharmProng_' + k, 0.046, [Math.cos(a) * 0.20, -0.105, -0.02 + Math.sin(a) * 0.285], goldBright, { seg: 12, rings: 6 }));
  }

  // Top suspension loop + collar
  items.push(addSphere('TopCollar', 0.118, [0, -0.03, 0.48], goldBright, { seg: 18, rings: 10, scale: [1.2, 0.85, 0.75] }));
  items.push(addTorus('SuspensionLoop', 0.155, 0.052, [0, -0.02, 0.67], goldBright, { rot: [Math.PI / 2, 0, 0], majorSeg: 26, minorSeg: 10 }));
  items.push(addSphere('LoopBead', 0.054, [0, -0.02, 0.845], gold, { seg: 14, rings: 8 }));

  // Bottom finial drop
  items.push(addSphere('BottomCollar', 0.108, [0, -0.02, -0.75], goldBright, { seg: 16, rings: 8, scale: [1.25, 0.85, 0.7] }));
  items.push(addCone('BottomDrop', 0.018, 0.10, 0.25, [0, -0.02, -0.92], goldBright, { verts: 10, smooth: true }));

  // Swept golden wing feathers (4 per side, mixed bright / mid / deep gold)
  const wings = [
    { p0: [0.15, 0.17], p1: [0.98, 0.88], width: 0.215, bend: 0.10, mat: goldBright },
    { p0: [0.18, 0.07], p1: [1.08, 0.50], width: 0.230, bend: 0.12, mat: gold },
    { p0: [0.18, -0.03], p1: [0.95, 0.06], width: 0.205, bend: 0.10, mat: goldBright },
    { p0: [0.14, -0.12], p1: [0.66, -0.40], width: 0.175, bend: 0.08, mat: goldDeep }
  ];
  for (let i = 0; i < wings.length; i++) {
    const w = wings[i];
    items.push(makeLeaf('WingR_' + i, w.p0, w.p1, w.width, 0.105, w.bend, w.mat, { seg: 14, yOffset: 0.035, taperPow: 0.64 }));
    items.push(makeLeaf('WingL_' + i, [-w.p0[0], w.p0[1]], [-w.p1[0], w.p1[1]], w.width, 0.105, -w.bend, w.mat, { seg: 14, yOffset: 0.035, taperPow: 0.64 }));
  }
  // Deep gold wing shoulder accents
  items.push(addSphere('WingShoulderR', 0.085, [0.20, -0.02, 0.03], goldDeep, { seg: 16, rings: 8, scale: [1.1, 0.8, 1.3] }));
  items.push(addSphere('WingShoulderL', 0.085, [-0.20, -0.02, 0.03], goldDeep, { seg: 16, rings: 8, scale: [1.1, 0.8, 1.3] }));

  return items;
}

// ---------------------------------------------------------------------------
// 5. Moon Herb — luminous teal/silver crescent-moon herb sprig
// ---------------------------------------------------------------------------

function buildMoonHerb() {
  const wrapPurple = makeMat('HerbWrap', { color: [0.11, 0.028, 0.25], roughness: 0.45, coat: 0.25 });
  const silver = makeMat('HerbSilver', { color: [0.78, 0.82, 0.88], metallic: 0.80, roughness: 0.20, coat: 0.2 });
  const tealDeep = makeMat('HerbTealDeep', { color: [0.002, 0.060, 0.085], roughness: 0.34, coat: 0.25, emission: [0.004, 0.12, 0.13], emission_strength: 0.10 });
  const tealMain = makeMat('HerbTealMain', { color: [0.004, 0.135, 0.145], roughness: 0.27, coat: 0.30, emission: [0.007, 0.23, 0.20], emission_strength: 0.13 });
  const tealBright = makeMat('HerbTealBright', { color: [0.011, 0.235, 0.215], roughness: 0.25, coat: 0.34, emission: [0.016, 0.34, 0.29], emission_strength: 0.18 });
  const vein = makeMat('HerbVein', { color: [0.44, 0.83, 0.77], roughness: 0.36, emission: [0.24, 0.72, 0.64], emission_strength: 0.38 });
  const moonSilver = makeMat('MoonSilver', { color: [0.82, 0.87, 0.94], metallic: 0.55, roughness: 0.17, coat: 0.50, emission: [0.24, 0.46, 0.78], emission_strength: 0.20 });
  const starIce = makeMat('StarIce', { color: [0.84, 0.94, 1.0], roughness: 0.24, emission: [0.40, 0.70, 0.94], emission_strength: 0.80 });
  const pearl = makeMat('DewPearl', { color: [0.85, 0.94, 0.98], roughness: 0.15, emission: [0.36, 0.66, 0.88], emission_strength: 0.55 });

  const items = [];

  // Chunky octagonal purple wrap base with silver bands
  items.push(addCyl('HerbBaseWrap', 0.175, 0.22, [0, 0, -0.845], wrapPurple, { verts: 8, smooth: false }));
  items.push(addTorus('BaseBandTop', 0.172, 0.034, [0, 0, -0.765], silver, { majorSeg: 20, minorSeg: 8 }));
  items.push(addTorus('BaseBandBot', 0.172, 0.034, [0, 0, -0.925], silver, { majorSeg: 20, minorSeg: 8 }));
  items.push(addCone('BaseFoot', 0.09, 0.145, 0.09, [0, 0, -0.985], silver, { verts: 8, smooth: false }));

  // Pointed herb leaf sprigs (back to front layers)
  const leaves = [
    { n: 'BackL', p0: [-0.04, -0.70], p1: [-0.50, 1.02], w: 0.28, th: 0.09, bend: -0.10, y: 0.12, mat: tealDeep },
    { n: 'BackR', p0: [0.04, -0.70], p1: [0.44, 1.06], w: 0.28, th: 0.09, bend: 0.10, y: 0.12, mat: tealDeep },
    { n: 'OuterL', p0: [-0.08, -0.68], p1: [-0.90, 0.14], w: 0.36, th: 0.10, bend: -0.16, y: 0.05, mat: tealMain },
    { n: 'OuterR', p0: [0.08, -0.68], p1: [0.88, 0.12], w: 0.36, th: 0.10, bend: 0.16, y: 0.05, mat: tealMain },
    { n: 'InnerL', p0: [-0.05, -0.69], p1: [-0.48, 0.76], w: 0.37, th: 0.105, bend: -0.12, y: 0.0, mat: tealMain },
    { n: 'InnerR', p0: [0.05, -0.69], p1: [0.46, 0.74], w: 0.37, th: 0.105, bend: 0.12, y: 0.0, mat: tealMain },
    { n: 'Center', p0: [0.0, -0.70], p1: [0.02, 1.12], w: 0.42, th: 0.12, bend: 0.02, y: -0.055, mat: tealBright }
  ];
  for (let i = 0; i < leaves.length; i++) {
    const L = leaves[i];
    items.push(makeLeaf('Leaf_' + L.n, L.p0, L.p1, L.w, L.th, L.bend, L.mat, { seg: 16, yOffset: L.y, taperPow: 0.88 }));
    // glowing midrib vein tube
    const vpts = leafCurvePts(L.p0, L.p1, L.bend, L.y, L.th, 0.06, 0.90, 9);
    items.push(makeTube('Vein_' + L.n, vpts, function (t) { return 0.026 * (1 - t) + 0.008; }, 6, vein, true));
  }

  // Curved silver stem carrying the crescent moon at the upper right
  const mstem = bezPts3([0.12, 0.15, -0.46], [0.72, 0.15, 0.16], [0.45, 0.0, 0.61], 12);
  items.push(makeTube('MoonStem', mstem, function (t) { return 0.042 - 0.012 * t; }, 8, silver, true));
  // Crescent moon (thick middle, sharp horns, bulge to the right)
  const moon = makeCrescent('CrescentMoon', 0.58, 0.88, 0.29, 0.22, -118, 76, 0.135, moonSilver, { seg: 28 });
  moon.location = [0, -0.02, 0];
  items.push(moon);
  // Small inner icy crescent highlight
  const moonInner = makeCrescent('CrescentInner', 0.602, 0.88, 0.262, 0.078, -88, 48, 0.15, starIce, { seg: 20 });
  moonInner.location = [0, -0.03, 0];
  items.push(moonInner);

  // Curved silver stem carrying the four-point star at the upper left
  const sstem = bezPts3([-0.12, 0.15, -0.46], [-0.70, 0.13, 0.14], [-0.69, 0.0, 0.62], 12);
  items.push(makeTube('StarStem', sstem, function (t) { return 0.036 - 0.010 * t; }, 8, silver, true));
  const starCx = -0.70;
  const starCz = 0.80;
  items.push(makeLeaf('StarVert', [starCx, starCz - 0.22], [starCx, starCz + 0.22], 0.16, 0.085, 0.0, starIce, { seg: 10, yOffset: 0.0, taperPow: 0.72 }));
  items.push(makeLeaf('StarHoriz', [starCx - 0.21, starCz], [starCx + 0.21, starCz], 0.16, 0.085, 0.0, starIce, { seg: 10, yOffset: 0.0, taperPow: 0.72 }));
  items.push(addSphere('StarHub', 0.072, [starCx, -0.008, starCz], starIce, { seg: 16, rings: 8 }));

  // Luminous dew pearls at the outer leaf tips
  items.push(addSphere('DewL', 0.062, [-0.905, -0.06, 0.165], pearl, { seg: 18, rings: 10 }));
  items.push(addSphere('DewR', 0.062, [0.885, -0.06, 0.145], pearl, { seg: 18, rings: 10 }));
  // small teal bud nestled at the base front
  items.push(addSphere('BaseBud', 0.078, [0.0, -0.155, -0.63], tealBright, { seg: 16, rings: 8, scale: [1.0, 0.8, 1.3] }));

  return items;
}

// ---------------------------------------------------------------------------
// 6. Phoenix Feather — fiery orange/gold feather with glowing tip
// ---------------------------------------------------------------------------

function buildPhoenixFeather() {
  const fireOrange = makeMat('PhoenixOrange', { color: [0.42, 0.028, 0.001], roughness: 0.44, coat: 0.20, emission: [0.85, 0.045, 0.001], emission_strength: 0.10 });
  const fireGold = makeMat('PhoenixGold', { color: [0.60, 0.155, 0.006], metallic: 0.15, roughness: 0.36, coat: 0.20, emission: [0.90, 0.15, 0.004], emission_strength: 0.14 });
  const sunYellow = makeMat('PhoenixYellow', { color: [0.68, 0.27, 0.024], roughness: 0.30, coat: 0.20, emission: [0.95, 0.23, 0.014], emission_strength: 0.17 });
  const glowCore = makeMat('PhoenixCore', { color: [0.86, 0.55, 0.12], roughness: 0.25, emission: [1.0, 0.42, 0.05], emission_strength: 0.42 });
  const rachisMat = makeMat('PhoenixRachis', { color: [0.72, 0.38, 0.055], metallic: 0.82, roughness: 0.26, coat: 0.2 });
  const quillMat = makeMat('PhoenixQuill', { color: [0.32, 0.105, 0.012], metallic: 0.35, roughness: 0.40, coat: 0.2 });
  const barbMat = makeMat('PhoenixBarb', { color: [0.72, 0.30, 0.035], roughness: 0.32, emission: [1.0, 0.24, 0.02], emission_strength: 0.13 });
  const tipGlow = makeMat('PhoenixTipGlow', { color: [0.82, 0.35, 0.05], roughness: 0.26, emission: [1.0, 0.24, 0.02], emission_strength: 0.50 });
  const emberFlame = makeMat('PhoenixEmber', { color: [0.72, 0.135, 0.010], roughness: 0.32, emission: [1.0, 0.14, 0.008], emission_strength: 0.46 });
  const starGold = makeMat('PhoenixStar', { color: [0.86, 0.44, 0.06], roughness: 0.28, emission: [1.0, 0.28, 0.025], emission_strength: 0.42 });

  const items = [];
  // Built nearly vertical so the 42-degree roll lands on a classic diagonal feather
  const p0 = [-0.16, -0.96];
  const p1 = [0.10, 0.96];
  const bend = 0.16;
  const dx = p1[0] - p0[0];
  const dz = p1[1] - p0[1];
  const len = Math.sqrt(dx * dx + dz * dz);
  const ux = dx / len;
  const uz = dz / len;

  // Layered vanes: deep orange outer, gold mid, bright yellow inner, hot core
  items.push(makeFeather('VaneOuter', p0, p1, 0.33, 0.36, 0.115, bend, fireOrange, { seg: 28, notch: 0.20, barbs: 6, taperPow: 0.55 }));
  items.push(makeFeather('VaneMid', p0, p1, 0.225, 0.245, 0.110, bend, fireGold, { seg: 26, notch: 0.17, barbs: 5, taperPow: 0.62, yOffset: -0.062 }));
  items.push(makeFeather('VaneInner', p0, p1, 0.125, 0.136, 0.082, bend, sunYellow, { seg: 22, notch: 0.09, barbs: 4, taperPow: 0.72, yOffset: -0.098 }));
  items.push(makeFeather('VaneCore', p0, p1, 0.050, 0.056, 0.046, bend, glowCore, { seg: 18, notch: 0.0, barbs: 2, taperPow: 1.0, yOffset: -0.118 }));

  // Curved rachis (shaft) along centerline
  const shaft = [];
  for (let i = 0; i <= 18; i++) {
    const t = i / 18;
    const c = curveXZ(p0, p1, bend, t);
    shaft.push([c[0], -0.115, c[1]]);
  }
  items.push(makeTube('Rachis', shaft, function (t) { return 0.046 * (1 - t) + 0.017; }, 8, rachisMat, true));
  // Exposed quill tail below the vane
  const tailTip = [p0[0] - ux * 0.24, -0.115, p0[1] - uz * 0.24];
  const tailBase = [p0[0] + ux * 0.10, -0.115, p0[1] + uz * 0.10];
  items.push(addConeBetween('Quill', tailTip, tailBase, 0.022, 0.060, quillMat, { verts: 8, smooth: true }));

  // Barb ridges on the golden mid-vane
  const barbTs = [0.16, 0.29, 0.42, 0.55, 0.68, 0.80];
  for (let b = 0; b < barbTs.length; b++) {
    const t = barbTs[b];
    const c = curveXZ(p0, p1, bend, t);
    const px = c[2];
    const pz = c[3];
    const wave = Math.sin(Math.PI * t);
    const shape = Math.pow(Math.max(0.0001, wave), 0.62);
    const reachL = 0.215 * shape * 0.78;
    const reachR = 0.232 * shape * 0.78;
    const yb = -0.114;
    const start = [c[0] + px * 0.03 - ux * 0.055, yb, c[1] + pz * 0.03 - uz * 0.055];
    const endL = [c[0] + px * reachL + ux * 0.10, yb, c[1] + pz * reachL + uz * 0.10];
    const endR = [c[0] - px * reachR + ux * 0.10, yb, c[1] - pz * reachR + uz * 0.10];
    items.push(makeTube('BarbL_' + b, [start, endL], 0.014, 5, barbMat, true));
    items.push(makeTube('BarbR_' + b, [start, endR], 0.014, 5, barbMat, true));
  }

  // Glowing tip overlay + flame wisps at the feather tip
  const cA = curveXZ(p0, p1, bend, 0.87);
  const cB = [p1[0] + ux * 0.045, p1[1] + uz * 0.045];
  items.push(makeLeaf('TipGlow', [cA[0], cA[1]], cB, 0.205, 0.055, 0.015, tipGlow, { seg: 10, yOffset: -0.094, taperPow: 0.86 }));
  items.push(makeFlame('TipFlameA', [p1[0] - 0.025, -0.135, 0.775], 0.46, 0.078, 0.055, 0.0, emberFlame, { sides: 9, seed: 0.6 }));
  items.push(makeFlame('TipFlameB', [p1[0] - 0.005, -0.185, 0.80], 0.29, 0.052, 0.03, 0.0, tipGlow, { sides: 9, seed: 2.2 }));

  // Four-point sparkle star nestled against the lower-left vane edge
  const scx = -0.60;
  const scz = -0.26;
  items.push(makeLeaf('SparkVert', [scx, scz - 0.19], [scx, scz + 0.19], 0.155, 0.070, 0.0, starGold, { seg: 10, yOffset: -0.045, taperPow: 0.72 }));
  items.push(makeLeaf('SparkHoriz', [scx - 0.20, scz], [scx + 0.20, scz], 0.155, 0.070, 0.0, starGold, { seg: 10, yOffset: -0.045, taperPow: 0.72 }));
  items.push(addSphere('SparkHub', 0.050, [scx, -0.06, scz], starGold, { seg: 14, rings: 8 }));
  // Glowing ember mote touching the lower-right vane edge
  items.push(addSphere('EmberMote', 0.055, [0.125, -0.04, 0.145], emberFlame, { seg: 14, rings: 8 }));

  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'hunter_talisman', build: buildHunterTalisman, out: 'icon_hunter_talisman.png' },
  { id: 'iron_ring', build: buildIronRing, out: 'icon_iron_ring.png' },
  { id: 'sage_circlet', build: buildSageCirclet, out: 'icon_sage_circlet.png' },
  { id: 'speed_charm', build: buildSpeedCharm, out: 'icon_speed_charm.png' },
  { id: 'moon_herb', build: buildMoonHerb, out: 'icon_moon_herb.png' },
  { id: 'phoenix_feather', build: buildPhoenixFeather, out: 'icon_phoenix_feather.png' }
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
  path: '/tmp/baku_qa/sheet_icons_trinkets.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_trinkets.png', count: rendered.length };
