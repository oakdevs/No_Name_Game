// Baku item icon generator — bow weapon group.
// Renders 5 stylized 3D bow icons (256x256 RGBA transparent PNG) + QA sheet.
// Run:
//   export BAKU_RUNTIME_DIR=/tmp/baku && ~/.local/bin/ba --session ds-baku-ic-bows \
//     script --timeout_ms 600000 --root <repo> \
//     tools/baku/render_icons_bows.js
import { Matrix, Vector } from 'mathutils';

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Shared scene / material helpers (same studio as tools/baku/render_item_icons.js)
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
    const w = Math.max(0.004, width * Math.pow(wave, opts.taperPow || 0.72));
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
  const yOff = opts.yOffset || 0;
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
    verts.push([ox, yOff, oz]);
    verts.push([mx, yOff + th * 0.5, mz]);
    verts.push([ix, yOff, iz]);
    verts.push([mx, yOff - th * 0.5, mz]);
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

// Diamond-section arrowhead extending along +X. stations: {x, hw (z), t (y)}
function makeBladeX(name, stations, mat, smooth) {
  const verts = [];
  const faces = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    const hw = Math.max(0.002, s.hw || 0);
    const t = Math.max(0.002, s.t || 0);
    verts.push([s.x, 0, hw]);
    verts.push([s.x, -t, 0]);
    verts.push([s.x, 0, -hw]);
    verts.push([s.x, t, 0]);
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

// ---------------------------------------------------------------------------
// Bow geometry helpers
// ---------------------------------------------------------------------------

function catmull(points, samples) {
  const out = [];
  const n = points.length;
  for (let s = 0; s <= samples; s++) {
    const u = (s / samples) * (n - 1);
    const i = Math.min(n - 2, Math.floor(u));
    const t = u - i;
    const p0 = points[Math.max(0, i - 1)];
    const p1 = points[i];
    const p2 = points[i + 1];
    const p3 = points[Math.min(n - 1, i + 2)];
    const t2 = t * t;
    const t3 = t2 * t;
    const f = function (a, b, c, d) {
      return 0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
    };
    out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
  }
  return out;
}

// topPts: control points from just above grip to top tip. Mirrored for bottom limb.
function sampleBow(topPts, opts) {
  opts = opts || {};
  const gripX = opts.gripX !== undefined ? opts.gripX : 0.05;
  const bottom = topPts.map(function (p) { return [p[0], -p[1]]; }).reverse();
  const ctrl = bottom.concat([[gripX, 0]], topPts);
  if (opts.poly) return ctrl;
  return catmull(ctrl, opts.samples || 44);
}

// Swept 3D bow limb mesh along XZ centerline with faceted/beveled cross-section.
function makeBowLimb(name, samples, wFn, dFn, mat, opts) {
  opts = opts || {};
  const n = samples.length;
  const section = opts.section || 'facet6';
  let profile;
  if (section === 'blade4') {
    profile = [[1, 0], [0, 1], [-1, 0], [0, -1]];
  } else if (section === 'round8') {
    profile = [[1, 0], [0.78, 0.62], [0, 1], [-0.78, 0.62], [-1, 0], [-0.78, -0.62], [0, -1], [0.78, -0.62]];
  } else {
    profile = [[1, 0], [0.55, 1], [-0.55, 1], [-1, 0], [-0.55, -1], [0.55, -1]];
  }
  const verts = [];
  const faces = [];
  for (let i = 0; i < n; i++) {
    const t = i / (n - 1);
    const p = samples[i];
    const pa = samples[Math.max(0, i - 1)];
    const pb = samples[Math.min(n - 1, i + 1)];
    let tx = pb[0] - pa[0];
    let tz = pb[1] - pa[1];
    const tl = Math.sqrt(tx * tx + tz * tz) || 1;
    tx /= tl;
    tz /= tl;
    const nx = -tz;
    const nz = tx;
    const w = Math.max(opts.minW !== undefined ? opts.minW : 0.003, wFn(t));
    const d = Math.max(opts.minD !== undefined ? opts.minD : 0.003, dFn(t));
    for (let k = 0; k < profile.length; k++) {
      const u = profile[k][0] * w;
      const v = profile[k][1] * d;
      verts.push([p[0] + nx * u, v, p[1] + nz * u]);
    }
  }
  const sides = profile.length;
  for (let i = 0; i < n - 1; i++) {
    const a0 = i * sides;
    const b0 = (i + 1) * sides;
    for (let k = 0; k < sides; k++) {
      const k2 = (k + 1) % sides;
      faces.push([a0 + k, a0 + k2, b0 + k2, b0 + k]);
    }
  }
  const c0 = [];
  for (let k = sides - 1; k >= 0; k--) c0.push(k);
  faces.push(c0);
  const e = (n - 1) * sides;
  const c1 = [];
  for (let k = 0; k < sides; k++) c1.push(e + k);
  faces.push(c1);
  return makeMeshObj(name, verts, faces, mat, false);
}

function atZ(samples, z) {
  let best = 0;
  let bd = 1e9;
  for (let i = 0; i < samples.length; i++) {
    const d = Math.abs(samples[i][1] - z);
    if (d < bd) {
      bd = d;
      best = i;
    }
  }
  const p = samples[best];
  const pa = samples[Math.max(0, best - 1)];
  const pb = samples[Math.min(samples.length - 1, best + 1)];
  let tx = pb[0] - pa[0];
  let tz = pb[1] - pa[1];
  const l = Math.sqrt(tx * tx + tz * tz) || 1;
  tx /= l;
  tz /= l;
  return { pt: p, tan: [tx, tz], t: best / (samples.length - 1) };
}

// Slanted band / tip cap aligned to limb tangent around a point.
function limbBand(name, at, halfLen, r, mat, verts) {
  const p1 = [at.pt[0] - at.tan[0] * halfLen, 0, at.pt[1] - at.tan[1] * halfLen];
  const p2 = [at.pt[0] + at.tan[0] * halfLen, 0, at.pt[1] + at.tan[1] * halfLen];
  return addRod(name, p1, p2, r, mat, { verts: verts || 12 });
}

function tipCap(name, tip, prev, mat, rBase, rTip, ext) {
  let tx = tip[0] - prev[0];
  let tz = tip[1] - prev[1];
  const l = Math.sqrt(tx * tx + tz * tz) || 1;
  tx /= l;
  tz /= l;
  const p1 = [tip[0] - tx * 0.03, 0, tip[1] - tz * 0.03];
  const p2 = [tip[0] + tx * ext, 0, tip[1] + tz * ext];
  return addConeBetween(name, p1, p2, rBase, rTip, mat, { verts: 8 });
}

// Angular barb / fin: broad at the base (embedded in limb), sharp point at the tip.
function makeBarb(name, p0, p1, width, thickness, bend, mat, opts) {
  opts = opts || {};
  const seg = opts.seg || 8;
  const dx = p1[0] - p0[0];
  const dz = p1[1] - p0[1];
  const len = Math.sqrt(dx * dx + dz * dz);
  const px = -dz / len;
  const pz = dx / len;
  const verts = [];
  const faces = [];
  for (let i = 0; i <= seg; i++) {
    const t = i / seg;
    const cx0 = p0[0] + dx * t + px * bend * t * t;
    const cz0 = p0[1] + dz * t + pz * bend * t * t;
    const w = Math.max(0.004, width * Math.pow(1 - t, 0.78));
    const th = thickness * Math.max(0.10, Math.pow(1 - t, 0.55));
    verts.push([cx0 + px * (w * 0.5), 0, cz0 + pz * (w * 0.5)]);
    verts.push([cx0, th * 0.5, cz0]);
    verts.push([cx0 - px * (w * 0.5), 0, cz0 - pz * (w * 0.5)]);
    verts.push([cx0, -th * 0.5, cz0]);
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

// Fletching feather slab: vertical fin crossing the shaft, squared near the nock, tapering forward.
function makeFletch(name, x0, x1, height, thickness, mat, opts) {
  opts = opts || {};
  const seg = opts.seg || 12;
  const prof = opts.prof || [0.62, 0.95, 1.0, 0.92, 0.80, 0.66, 0.50, 0.34, 0.18, 0.04];
  const verts = [];
  const faces = [];
  for (let i = 0; i <= seg; i++) {
    const t = i / seg;
    const x = x0 + (x1 - x0) * t;
    const u = t * (prof.length - 1);
    const i0 = Math.floor(u);
    const i1 = Math.min(prof.length - 1, i0 + 1);
    const pf = prof[i0] + (prof[i1] - prof[i0]) * (u - i0);
    const h = Math.max(0.006, height * 0.5 * pf);
    const th = thickness * Math.max(0.22, Math.min(1, pf + 0.08));
    verts.push([x, 0, h]);
    verts.push([x, th * 0.5, 0]);
    verts.push([x, 0, -h]);
    verts.push([x, -th * 0.5, 0]);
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

// Nocked bowstring from top tip through nock to bottom tip.
function buildString(items, cfg) {
  const xs = cfg.nockX;
  const ay = cfg.arrowY;
  const r = cfg.stringR || 0.016;
  items.push(addRod('StringTop', [xs, 0, cfg.topTip[1]], [xs, ay, 0], r, cfg.stringMat, { verts: 8 }));
  items.push(addRod('StringBottom', [xs, 0, cfg.botTip[1]], [xs, ay, 0], r, cfg.stringMat, { verts: 8 }));
  // center serving wrap
  items.push(addCyl('StringServing', r * 1.7, 0.16, [xs, ay, 0], cfg.serveMat || cfg.stringMat, { verts: 8 }));
  return items;
}

// Nocked arrow pointing +X, sitting in front of the bow grip.
function buildArrow(items, cfg) {
  const y = cfg.arrowY !== undefined ? cfg.arrowY : -0.105;
  const x0 = cfg.nockX;
  const x1 = cfg.shaftEnd;
  const sr = cfg.shaftR || 0.034;
  items.push(addRod('ArrowShaft', [x0, y, 0], [x1, y, 0], sr, cfg.shaftMat, { verts: 10 }));
  items.push(addRod('ArrowNock', [x0 - 0.015, y, 0], [x0 + 0.10, y, 0], sr * 1.32, cfg.nockMat, { verts: 10 }));

  const f0 = x0 + 0.12;
  const f1 = f0 + (cfg.finLength || 0.44);
  const rolls = [-70, 0, 70];
  const baseH = cfg.finHeight || 0.34;
  const heights = [baseH * 0.76, baseH, baseH * 0.76];
  for (let i = 0; i < 3; i++) {
    const ob = makeFletch('ArrowFin' + i, f0, f1, heights[i], 0.030, i === 1 ? cfg.finMat : (cfg.finMat2 || cfg.finMat), { seg: 12 });
    ob.location = [0, y, 0];
    ob.rotation_euler = [(rolls[i] * Math.PI) / 180, 0, 0];
    items.push(ob);
  }
  items.push(addRod('ArrowBindA', [f0 - 0.035, y, 0], [f0 + 0.030, y, 0], sr * 1.24, cfg.bindMat || cfg.nockMat, { verts: 10 }));
  items.push(addRod('ArrowBindB', [f1 - 0.030, y, 0], [f1 + 0.035, y, 0], sr * 1.24, cfg.bindMat || cfg.nockMat, { verts: 10 }));

  const L = cfg.headLength || 0.38;
  const wide = cfg.headWide || 0.15;
  const stations = cfg.headStations ? cfg.headStations(x1, L, wide) : [
    { x: x1 - 0.025, hw: 0.042, t: 0.034 },
    { x: x1 + 0.055, hw: 0.058, t: 0.042 },
    { x: x1 + L * 0.30, hw: wide, t: 0.050 },
    { x: x1 + L * 0.70, hw: wide * 0.42, t: 0.030 },
    { x: x1 + L, hw: 0.004, t: 0.005 }
  ];
  const head = makeBladeX('ArrowHead', stations, cfg.headMat);
  head.location = [0, y, 0];
  items.push(head);
  items.push(addRod('HeadCollar', [x1 - 0.065, y, 0], [x1 + 0.025, y, 0], sr * 1.24, cfg.collarMat || cfg.headMat, { verts: 10 }));
  return items;
}

// ---------------------------------------------------------------------------
// Studio (warm key / cool rim / warm fill, AgX, Cycles GPU)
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
// 1. Iron Bow — warm wooden recurve, red leather grip, wrought-iron bands, nocked arrow
// ---------------------------------------------------------------------------

function buildIronBow() {
  const wood = makeMat('OakWood', { color: [0.40, 0.21, 0.085], roughness: 0.58 });
  const woodLight = makeMat('OakInlay', { color: [0.64, 0.40, 0.17], roughness: 0.48 });
  const leather = makeMat('RedLeather', { color: [0.43, 0.065, 0.045], roughness: 0.62 });
  const leatherLight = makeMat('RedLeatherWrap', { color: [0.62, 0.12, 0.075], roughness: 0.58 });
  const iron = makeMat('WroughtIron', { color: [0.16, 0.18, 0.21], metallic: 0.92, roughness: 0.34 });
  const ironEdge = makeMat('IronEdge', { color: [0.42, 0.45, 0.50], metallic: 0.95, roughness: 0.24 });
  const stringMat = makeMat('BowString', { color: [0.84, 0.80, 0.70], roughness: 0.68 });
  const feather = makeMat('WhiteFeather', { color: [0.82, 0.84, 0.88], roughness: 0.58 });
  const featherShade = makeMat('WhiteFeatherShade', { color: [0.60, 0.65, 0.74], roughness: 0.60 });
  const steel = makeMat('ArrowSteel', { color: [0.72, 0.77, 0.84], metallic: 1.0, roughness: 0.22 });
  const shaftWood = makeMat('ArrowWood', { color: [0.55, 0.32, 0.13], roughness: 0.52 });

  const topPts = [
    [0.06, 0.14], [0.05, 0.40], [-0.04, 0.70], [-0.24, 0.98], [-0.48, 1.22], [-0.68, 1.44]
  ];
  const gx = 0.06;
  const samples = sampleBow(topPts, { gripX: gx, samples: 50 });
  const wFn = function (t) { return 0.026 + 0.075 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.55); };
  const dFn = function (t) { return 0.050 + 0.060 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.55); };

  const items = [];
  items.push(makeBowLimb('BowLimbWood', samples, wFn, dFn, wood, { section: 'facet6' }));
  items.push(makeBowLimb('BowLimbInlay', samples, function (t) { return wFn(t) * 0.24; }, function (t) { return dFn(t) + 0.009; }, woodLight, { section: 'facet6' }));

  // red leather grip + iron collars
  items.push(addCyl('GripSleeve', 0.116, 0.50, [gx, 0, 0], leather, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.118, 0.022, [gx, 0, -0.16 + i * 0.08], leatherLight, { majorSeg: 22, minorSeg: 8 }));
  }
  items.push(addCyl('GripCollarTop', 0.128, 0.070, [gx, 0, 0.29], iron, { verts: 12 }));
  items.push(addCyl('GripCollarBot', 0.128, 0.070, [gx, 0, -0.29], iron, { verts: 12 }));
  items.push(addTorus('CollarRimTop', 0.125, 0.022, [gx, 0, 0.325], ironEdge, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('CollarRimBot', 0.125, 0.022, [gx, 0, -0.325], ironEdge, { majorSeg: 22, minorSeg: 8 }));

  // iron limb bands (one per limb)
  for (let s = 0; s < 2; s++) {
    const z = 0.94 * (s === 0 ? 1 : -1);
    const at = atZ(samples, z);
    items.push(limbBand('LimbBand_' + s, at, 0.050, 0.116, iron, 12));
  }
  // iron tip caps
  const topTip = samples[samples.length - 1];
  const botTip = samples[0];
  items.push(tipCap('TipCapTop', topTip, samples[samples.length - 3], ironEdge, 0.062, 0.028, 0.080));
  items.push(tipCap('TipCapBot', botTip, samples[2], ironEdge, 0.062, 0.028, 0.080));

  const tipX = (topTip[0] + botTip[0]) / 2;
  const arrowY = -0.110;
  buildString(items, { topTip: topTip, botTip: botTip, nockX: tipX, arrowY: arrowY, stringR: 0.016, stringMat: stringMat, serveMat: leatherLight });
  buildArrow(items, {
    nockX: tipX, arrowY: arrowY, shaftEnd: 0.95, shaftR: 0.036, shaftMat: shaftWood,
    nockMat: iron, finMat: feather, finMat2: featherShade, bindMat: ironEdge,
    finHeight: 0.34, finLength: 0.44, headLength: 0.38, headWide: 0.155, headMat: steel, collarMat: ironEdge
  });
  return items;
}

// ---------------------------------------------------------------------------
// 2. Longbow — tall slender yew bow, dark leather grip, brass collars, emerald fletching
// ---------------------------------------------------------------------------

function buildLongbow() {
  const yew = makeMat('YewWood', { color: [0.52, 0.31, 0.11], roughness: 0.52 });
  const yewLight = makeMat('YewInlay', { color: [0.76, 0.54, 0.24], roughness: 0.44 });
  const leather = makeMat('DarkLeather', { color: [0.18, 0.08, 0.035], roughness: 0.78 });
  const leatherMid = makeMat('LeatherWrap', { color: [0.32, 0.16, 0.07], roughness: 0.70 });
  const brass = makeMat('Brass', { color: [0.95, 0.68, 0.24], metallic: 1.0, roughness: 0.22 });
  const brassBright = makeMat('BrassBright', { color: [1.0, 0.82, 0.42], metallic: 1.0, roughness: 0.17 });
  const stringMat = makeMat('BowString', { color: [0.86, 0.82, 0.72], roughness: 0.66 });
  const emerald = makeMat('EmeraldFeather', { color: [0.08, 0.50, 0.22], roughness: 0.58 });
  const emeraldLight = makeMat('EmeraldFeatherLight', { color: [0.24, 0.72, 0.38], roughness: 0.54 });
  const bronze = makeMat('BronzeTip', { color: [0.92, 0.68, 0.32], metallic: 1.0, roughness: 0.24 });
  const shaftWood = makeMat('ArrowAsh', { color: [0.66, 0.45, 0.20], roughness: 0.50 });

  const topPts = [
    [0.06, 0.14], [0.03, 0.58], [-0.10, 1.04], [-0.32, 1.46], [-0.55, 1.80], [-0.70, 2.04]
  ];
  const gx = 0.06;
  const samples = sampleBow(topPts, { gripX: gx, samples: 56 });
  const wFn = function (t) { return 0.018 + 0.052 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.55); };
  const dFn = function (t) { return 0.034 + 0.050 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.55); };

  const items = [];
  items.push(makeBowLimb('LongbowLimb', samples, wFn, dFn, yew, { section: 'facet6' }));
  items.push(makeBowLimb('LongbowInlay', samples, function (t) { return wFn(t) * 0.24; }, function (t) { return dFn(t) + 0.008; }, yewLight, { section: 'facet6' }));

  // leather grip
  items.push(addCyl('GripSleeve', 0.098, 0.48, [gx, 0, 0], leather, { verts: 12 }));
  for (let i = 0; i < 4; i++) {
    items.push(addTorus('GripWrap' + i, 0.100, 0.019, [gx, 0, -0.15 + i * 0.10], leatherMid, { majorSeg: 22, minorSeg: 8 }));
  }
  items.push(addCyl('GripCollarTop', 0.110, 0.060, [gx, 0, 0.285], brass, { verts: 12 }));
  items.push(addCyl('GripCollarBot', 0.110, 0.060, [gx, 0, -0.285], brass, { verts: 12 }));
  items.push(addTorus('CollarRimTop', 0.107, 0.020, [gx, 0, 0.32], brassBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('CollarRimBot', 0.107, 0.020, [gx, 0, -0.32], brassBright, { majorSeg: 22, minorSeg: 8 }));

  // slim brass bands along limbs
  for (let s = 0; s < 2; s++) {
    const z = 1.30 * (s === 0 ? 1 : -1);
    const at = atZ(samples, z);
    items.push(limbBand('LimbBand_' + s, at, 0.036, 0.076, brass, 12));
  }
  // horn / brass nock tips
  const topTip = samples[samples.length - 1];
  const botTip = samples[0];
  items.push(tipCap('TipCapTop', topTip, samples[samples.length - 3], brass, 0.056, 0.014, 0.110));
  items.push(tipCap('TipCapBot', botTip, samples[2], brass, 0.056, 0.014, 0.110));

  const tipX = (topTip[0] + botTip[0]) / 2;
  const arrowY = -0.100;
  buildString(items, { topTip: topTip, botTip: botTip, nockX: tipX, arrowY: arrowY, stringR: 0.015, stringMat: stringMat, serveMat: brassBright });
  buildArrow(items, {
    nockX: tipX, arrowY: arrowY, shaftEnd: 1.04, shaftR: 0.034, shaftMat: shaftWood,
    nockMat: brass, finMat: emerald, finMat2: emeraldLight, bindMat: brassBright,
    finHeight: 0.35, finLength: 0.46, headLength: 0.42, headWide: 0.16, headMat: bronze, collarMat: brass
  });
  return items;
}

// ---------------------------------------------------------------------------
// 3. Moonlit Bow — Nightwatch blue/silver crescent-moon bow with glowing moon accents
// ---------------------------------------------------------------------------

function buildMoonlitBow() {
  const nightBlue = makeMat('NightwatchBlue', { color: [0.07, 0.15, 0.50], metallic: 0.72, roughness: 0.25, coat: 0.3 });
  const silverIce = makeMat('SilverIce', { color: [0.60, 0.76, 0.94], metallic: 0.9, roughness: 0.18 });
  const moonCrescent = makeMat('MoonCrescent', { color: [0.15, 0.34, 0.80], metallic: 0.70, roughness: 0.20, emission: [0.20, 0.46, 1.0], emission_strength: 0.40 });
  const moonTrim = makeMat('MoonTrim', { color: [0.70, 0.84, 0.98], metallic: 0.88, roughness: 0.15, emission: [0.40, 0.66, 0.95], emission_strength: 0.32 });
  const moonOrb = makeMat('MoonOrb', { color: [0.30, 0.60, 1.0], roughness: 0.16, emission: [0.22, 0.52, 1.0], emission_strength: 0.95 });
  const purple = makeMat('VioletGrip', { color: [0.18, 0.08, 0.40], roughness: 0.55 });
  const purpleLight = makeMat('VioletWrap', { color: [0.36, 0.19, 0.68], roughness: 0.50 });
  const stringMat = makeMat('MoonString', { color: [0.72, 0.86, 1.0], roughness: 0.40, emission: [0.45, 0.70, 1.0], emission_strength: 0.22 });
  const shaftMat = makeMat('MoonShaft', { color: [0.60, 0.74, 0.92], metallic: 0.40, roughness: 0.28, emission: [0.30, 0.50, 0.85], emission_strength: 0.14 });
  const feather = makeMat('VioletFeather', { color: [0.34, 0.18, 0.68], roughness: 0.55 });
  const featherShade = makeMat('VioletFeatherShade', { color: [0.20, 0.10, 0.44], roughness: 0.58 });
  const arrowHead = makeMat('MoonSteel', { color: [0.72, 0.85, 0.97], metallic: 0.95, roughness: 0.18 });

  const topPts = [
    [0.06, 0.14], [0.03, 0.50], [-0.10, 0.88], [-0.34, 1.20], [-0.60, 1.44], [-0.88, 1.70]
  ];
  const gx = 0.06;
  const samples = sampleBow(topPts, { gripX: gx, samples: 54 });
  const wFn = function (t) { return 0.018 + 0.058 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.50); };
  const dFn = function (t) { return 0.036 + 0.050 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.50); };

  const items = [];
  items.push(makeBowLimb('MoonLimb', samples, wFn, dFn, nightBlue, { section: 'round8' }));
  items.push(makeBowLimb('MoonLimbInlay', samples, function (t) { return wFn(t) * 0.24; }, function (t) { return dFn(t) + 0.009; }, silverIce, { section: 'facet6' }));

  // violet grip + silver collars
  items.push(addCyl('GripSleeve', 0.108, 0.46, [gx, 0, 0], purple, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.110, 0.019, [gx, 0, -0.15 + i * 0.075], purpleLight, { majorSeg: 22, minorSeg: 8 }));
  }
  items.push(addCyl('GripCollarTop', 0.120, 0.065, [gx, 0, 0.275], silverIce, { verts: 12 }));
  items.push(addCyl('GripCollarBot', 0.120, 0.065, [gx, 0, -0.275], silverIce, { verts: 12 }));
  items.push(addTorus('CollarRimTop', 0.117, 0.020, [gx, 0, 0.312], moonTrim, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('CollarRimBot', 0.117, 0.020, [gx, 0, -0.312], moonTrim, { majorSeg: 22, minorSeg: 8 }));

  // moonstone studs on limb fronts
  const studZ = [0.72, 1.26];
  for (let s = 0; s < 2; s++) {
    for (let k = 0; k < studZ.length; k++) {
      const at = atZ(samples, studZ[k] * (s === 0 ? 1 : -1));
      items.push(addIco('MoonStud_' + s + '_' + k, 0.038, [at.pt[0], -(dFn(at.t) + 0.006), at.pt[1]], moonTrim, { sub: 1, scale: [1.0, 0.75, 1.25] }));
    }
  }
  // silver ice tip caps + glowing tip gems
  const topTip = samples[samples.length - 1];
  const botTip = samples[0];
  items.push(tipCap('TipCapTop', topTip, samples[samples.length - 3], silverIce, 0.054, 0.014, 0.090));
  items.push(tipCap('TipCapBot', botTip, samples[2], silverIce, 0.054, 0.014, 0.090));
  items.push(addIco('TipGemTop', 0.034, [topTip[0], 0, topTip[1]], moonTrim, { sub: 1, scale: [1.1, 1.0, 1.3] }));
  items.push(addIco('TipGemBot', 0.034, [botTip[0], 0, botTip[1]], moonTrim, { sub: 1, scale: [1.1, 1.0, 1.3] }));

  // crescent moon ornament cradling a glowing moonstone
  items.push(makeCrescent('MoonCrescent', 0.66, 0, 0.52, 0.22, 102, 258, 0.14, moonCrescent, { seg: 32 }));
  items.push(makeCrescent('MoonCrescentTrim', 0.66, 0, 0.52, 0.070, 108, 252, 0.17, moonTrim, { seg: 28 }));
  items.push(addSphere('Moonstone', 0.125, [0.60, 0, 0], moonOrb, { seg: 24, rings: 12 }));
  items.push(addRod('MoonProngTop', [0.255, 0, 0.16], [0.49, 0, 0.07], 0.022, silverIce, { verts: 8 }));
  items.push(addRod('MoonProngBot', [0.255, 0, -0.16], [0.49, 0, -0.07], 0.022, silverIce, { verts: 8 }));
  items.push(addTorus('MoonstoneRing', 0.098, 0.016, [0.60, 0, 0], moonTrim, { rot: [Math.PI / 2, 0, 0], majorSeg: 24, minorSeg: 8 }));

  const tipX = (topTip[0] + botTip[0]) / 2;
  const arrowY = -0.105;
  buildString(items, { topTip: topTip, botTip: botTip, nockX: tipX, arrowY: arrowY, stringR: 0.015, stringMat: stringMat, serveMat: purpleLight });
  buildArrow(items, {
    nockX: tipX, arrowY: arrowY, shaftEnd: 1.00, shaftR: 0.032, shaftMat: shaftMat,
    nockMat: silverIce, finMat: feather, finMat2: featherShade, bindMat: moonTrim,
    finHeight: 0.33, finLength: 0.44, headLength: 0.37, headWide: 0.145, headMat: arrowHead, collarMat: silverIce
  });
  return items;
}

// ---------------------------------------------------------------------------
// 4. Recurve Bow — compact lacquered green/teal recurve, gold grip bands, blue-fletched arrow
// ---------------------------------------------------------------------------

function buildRecurveBow() {
  const jade = makeMat('JadeLacquer', { color: [0.035, 0.40, 0.29], roughness: 0.28, coat: 0.5 });
  const jadeLight = makeMat('JadeInlay', { color: [0.22, 0.78, 0.55], roughness: 0.24, coat: 0.4 });
  const greenDark = makeMat('DeepGreenGrip', { color: [0.05, 0.22, 0.15], roughness: 0.55 });
  const gold = makeMat('RoyalGold', { color: [0.95, 0.68, 0.24], metallic: 1.0, roughness: 0.24 });
  const goldBright = makeMat('GoldBright', { color: [1.0, 0.84, 0.44], metallic: 1.0, roughness: 0.18 });
  const stringMat = makeMat('BowString', { color: [0.86, 0.84, 0.74], roughness: 0.66 });
  const blueFin = makeMat('AzureFeather', { color: [0.10, 0.28, 0.72], roughness: 0.56 });
  const blueFinLight = makeMat('AzureFeatherLight', { color: [0.30, 0.54, 0.92], roughness: 0.52 });
  const steel = makeMat('ArrowSteel', { color: [0.74, 0.80, 0.86], metallic: 1.0, roughness: 0.22 });
  const shaftWood = makeMat('ArrowTulip', { color: [0.64, 0.42, 0.18], roughness: 0.50 });

  const topPts = [
    [0.07, 0.14], [0.05, 0.42], [-0.06, 0.70], [-0.28, 0.94], [-0.50, 1.16], [-0.72, 1.38]
  ];
  const gx = 0.07;
  const samples = sampleBow(topPts, { gripX: gx, samples: 50 });
  const wFn = function (t) { return 0.026 + 0.085 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.45); };
  const dFn = function (t) { return 0.044 + 0.058 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.50); };

  const items = [];
  items.push(makeBowLimb('RecurveLimb', samples, wFn, dFn, jade, { section: 'facet6' }));
  items.push(makeBowLimb('RecurveInlay', samples, function (t) { return wFn(t) * 0.25; }, function (t) { return dFn(t) + 0.010; }, jadeLight, { section: 'facet6' }));

  // green grip sleeve with gold bands
  items.push(addCyl('GripSleeve', 0.122, 0.48, [gx, 0, 0], greenDark, { verts: 12 }));
  for (let i = 0; i < 3; i++) {
    items.push(addTorus('GoldRib' + i, 0.125, 0.025, [gx, 0, -0.13 + i * 0.13], gold, { majorSeg: 22, minorSeg: 8 }));
  }
  items.push(addCyl('GripCollarTop', 0.134, 0.065, [gx, 0, 0.285], gold, { verts: 12 }));
  items.push(addCyl('GripCollarBot', 0.134, 0.065, [gx, 0, -0.285], gold, { verts: 12 }));
  items.push(addTorus('CollarRimTop', 0.131, 0.022, [gx, 0, 0.32], goldBright, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('CollarRimBot', 0.131, 0.022, [gx, 0, -0.32], goldBright, { majorSeg: 22, minorSeg: 8 }));

  // slim gold limb band
  for (let s = 0; s < 2; s++) {
    const z = 0.88 * (s === 0 ? 1 : -1);
    const at = atZ(samples, z);
    items.push(limbBand('LimbBand_' + s, at, 0.036, 0.112, gold, 12));
  }
  // gold tip caps
  const topTip = samples[samples.length - 1];
  const botTip = samples[0];
  items.push(tipCap('TipCapTop', topTip, samples[samples.length - 3], goldBright, 0.066, 0.018, 0.075));
  items.push(tipCap('TipCapBot', botTip, samples[2], goldBright, 0.066, 0.018, 0.075));

  const tipX = (topTip[0] + botTip[0]) / 2;
  const arrowY = -0.115;
  buildString(items, { topTip: topTip, botTip: botTip, nockX: tipX, arrowY: arrowY, stringR: 0.016, stringMat: stringMat, serveMat: gold });
  buildArrow(items, {
    nockX: tipX, arrowY: arrowY, shaftEnd: 0.94, shaftR: 0.036, shaftMat: shaftWood,
    nockMat: gold, finMat: blueFin, finMat2: blueFinLight, bindMat: goldBright,
    finHeight: 0.32, finLength: 0.42, headLength: 0.36, headWide: 0.15, headMat: steel, collarMat: gold
  });
  return items;
}

// ---------------------------------------------------------------------------
// 5. Stalker Bow — dark purple/black assassin bow with sharp angular limbs and violet glow
// ---------------------------------------------------------------------------

function buildStalkerBow() {
  const obsidian = makeMat('ObsidianLimb', { color: [0.12, 0.085, 0.22], metallic: 0.55, roughness: 0.30 });
  const violetGlow = makeMat('VioletGlow', { color: [0.38, 0.14, 0.86], roughness: 0.25, emission: [0.50, 0.20, 1.0], emission_strength: 1.10 });
  const gunmetal = makeMat('DarkGunmetal', { color: [0.16, 0.16, 0.20], metallic: 0.9, roughness: 0.30 });
  const crimson = makeMat('CrimsonGrip', { color: [0.42, 0.045, 0.055], roughness: 0.60 });
  const crimsonLight = makeMat('CrimsonWrap', { color: [0.66, 0.10, 0.10], roughness: 0.55 });
  const stringMat = makeMat('StalkerString', { color: [0.74, 0.46, 0.96], roughness: 0.40, emission: [0.66, 0.32, 0.95], emission_strength: 0.55 });
  const shaftMat = makeMat('AmberShaft', { color: [0.58, 0.33, 0.09], roughness: 0.50 });
  const redFin = makeMat('CrimsonFeather', { color: [0.70, 0.07, 0.07], roughness: 0.55 });
  const redFinLight = makeMat('CrimsonFeatherLight', { color: [0.90, 0.20, 0.14], roughness: 0.52 });
  const steel = makeMat('SilverSteel', { color: [0.72, 0.76, 0.84], metallic: 1.0, roughness: 0.24 });

  const topPts = [
    [0.05, 0.12], [0.00, 0.42], [-0.20, 0.70], [-0.36, 1.00], [-0.60, 1.24], [-0.78, 1.46], [-0.90, 1.66]
  ];
  const gx = 0.05;
  const samples = sampleBow(topPts, { gripX: gx, poly: true });
  const wFn = function (t) { return 0.022 + 0.070 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.50); };
  const dFn = function (t) { return 0.048 + 0.048 * Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.50); };

  const items = [];
  items.push(makeBowLimb('StalkerLimb', samples, wFn, dFn, obsidian, { section: 'blade4' }));
  items.push(makeBowLimb('StalkerGlowCore', samples, function (t) { return wFn(t) * 0.26; }, function (t) { return dFn(t) + 0.010; }, violetGlow, { section: 'blade4' }));

  // crimson grip + gunmetal collars with thin violet rims
  items.push(addCyl('GripSleeve', 0.108, 0.44, [gx, 0, 0], crimson, { verts: 12 }));
  for (let i = 0; i < 5; i++) {
    items.push(addTorus('GripWrap' + i, 0.110, 0.019, [gx, 0, -0.15 + i * 0.075], crimsonLight, { majorSeg: 22, minorSeg: 8 }));
  }
  items.push(addCyl('GripCollarTop', 0.122, 0.070, [gx, 0, 0.265], gunmetal, { verts: 12 }));
  items.push(addCyl('GripCollarBot', 0.122, 0.070, [gx, 0, -0.265], gunmetal, { verts: 12 }));
  items.push(addTorus('CollarRimTop', 0.119, 0.018, [gx, 0, 0.305], violetGlow, { majorSeg: 22, minorSeg: 8 }));
  items.push(addTorus('CollarRimBot', 0.119, 0.018, [gx, 0, -0.305], violetGlow, { majorSeg: 22, minorSeg: 8 }));

  // clean angular shark-fin barbs sweeping off the limbs
  for (let s = 0; s < 2; s++) {
    const sg = s === 0 ? 1 : -1;
    items.push(makeBarb('LimbBarb_' + s, [-0.34, sg * 0.94], [-0.82, sg * 1.10], 0.17, 0.072, sg * 0.035, obsidian, { seg: 8 }));
    items.push(makeBarb('GuardFin_' + s, [0.07, sg * 0.27], [0.40, sg * 0.45], 0.145, 0.066, sg * 0.03, obsidian, { seg: 8 }));
  }
  // sharp tip caps + violet tip gems
  const topTip = samples[samples.length - 1];
  const botTip = samples[0];
  items.push(tipCap('TipCapTop', topTip, samples[samples.length - 2], obsidian, 0.060, 0.010, 0.10));
  items.push(tipCap('TipCapBot', botTip, samples[1], obsidian, 0.060, 0.010, 0.10));
  items.push(addIco('TipGemTop', 0.032, [topTip[0], 0, topTip[1]], violetGlow, { sub: 1, scale: [1.0, 0.8, 1.2] }));
  items.push(addIco('TipGemBot', 0.032, [botTip[0], 0, botTip[1]], violetGlow, { sub: 1, scale: [1.0, 0.8, 1.2] }));

  const tipX = (topTip[0] + botTip[0]) / 2;
  const arrowY = -0.105;
  buildString(items, { topTip: topTip, botTip: botTip, nockX: tipX, arrowY: arrowY, stringR: 0.015, stringMat: stringMat, serveMat: crimsonLight });
  buildArrow(items, {
    nockX: tipX, arrowY: arrowY, shaftEnd: 0.96, shaftR: 0.034, shaftMat: shaftMat,
    nockMat: gunmetal, finMat: redFin, finMat2: redFinLight, bindMat: crimsonLight,
    finHeight: 0.33, finLength: 0.43, headLength: 0.40, headWide: 0.145, headMat: steel, collarMat: gunmetal
  });
  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'iron_bow', build: buildIronBow, out: 'icon_iron_bow.png' },
  { id: 'longbow', build: buildLongbow, out: 'icon_longbow.png' },
  { id: 'moonlit_bow', build: buildMoonlitBow, out: 'icon_moonlit_bow.png' },
  { id: 'recurve_bow', build: buildRecurveBow, out: 'icon_recurve_bow.png' },
  { id: 'stalker_bow', build: buildStalkerBow, out: 'icon_stalker_bow.png' }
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
  path: '/tmp/baku_qa/sheet_icons_bows.png',
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || '/tmp/baku_qa/sheet_icons_bows.png', count: rendered.length };
