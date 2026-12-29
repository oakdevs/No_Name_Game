// Baku Psychoscript — build stylized low-poly nature & terrain props (baku-nature wave)
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-nature script \
//     --timeout_ms 300000 --root <repo> tools/baku/build_nature_props.js
//
// Builds 4 single-mesh multi-material GLB props in assets/models/props/ and renders
// 4-angle Cycles/EEVEE contact sheets to /tmp/baku_qa/sheet_<prop>.png.
// Blender Z-up: Z = 0.0 is tile surface top_y.

const OUT_DIR = 'assets/models/props';
const QA_DIR = '/tmp/baku_qa';

// ---------------------------------------------------------------- utilities
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const len = (a) => Math.sqrt(dot(a, a));
const norm = (a) => { const l = len(a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };
const lerp = (a, b, t) => a + (b - a) * t;
const lerp3 = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];

function newGeo() { return { v: [], f: [], m: [] }; }
function tri(g, a, b, c, mat) { g.f.push([a, b, c]); g.m.push(mat); }

// ---------------------------------------------------------------- icosphere
const ICO_CACHE = {};
function icoSphere(subdiv) {
  if (ICO_CACHE[subdiv]) return ICO_CACHE[subdiv];
  const t = (1 + Math.sqrt(5)) / 2;
  let verts = [
    [-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0],
    [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t],
    [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1],
  ].map(norm);
  let faces = [
    [0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
    [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
    [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
    [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
  ];
  for (let s = 0; s < subdiv; s++) {
    const cache = {};
    const mid = (a, b) => {
      const key = a < b ? a + '_' + b : b + '_' + a;
      if (cache[key] !== undefined) return cache[key];
      const p = norm(mul(add(verts[a], verts[b]), 0.5));
      verts.push(p);
      cache[key] = verts.length - 1;
      return cache[key];
    };
    const nf = [];
    for (const f of faces) {
      const ab = mid(f[0], f[1]), bc = mid(f[1], f[2]), ca = mid(f[2], f[0]);
      nf.push([f[0], ab, ca], [f[1], bc, ab], [f[2], ca, bc], [ab, bc, ca]);
    }
    faces = nf;
  }
  ICO_CACHE[subdiv] = { verts, faces };
  return ICO_CACHE[subdiv];
}

// Faceted jittered ellipsoid blob (foliage clusters, boulders, snow patches).
function addBlob(g, mat, cx, cy, cz, rx, ry, rz, opts) {
  opts = opts || {};
  const sub = opts.sub === undefined ? 1 : opts.sub;
  const jit = opts.jitter === undefined ? 0.11 : opts.jitter;
  const ico = icoSphere(sub);
  const rng = mulberry32(opts.seed || 7);
  const rotZ = opts.rotZ || 0;
  const c = Math.cos(rotZ), s = Math.sin(rotZ);
  const minZ = opts.minZ === undefined ? -0.012 : opts.minZ;
  const base = g.v.length;
  for (const u of ico.verts) {
    const f = 1 + jit * (rng() * 2 - 1);
    const x = u[0] * rx * f, y = u[1] * ry * f, z = u[2] * rz * f;
    const xr = x * c - y * s, yr = x * s + y * c;
    let pz = cz + z;
    if (pz < minZ) pz = minZ;
    g.v.push([cx + xr, cy + yr, pz]);
  }
  for (const f of ico.faces) tri(g, base + f[0], base + f[1], base + f[2], mat);
}

// ---------------------------------------------------------------- lathe / ring stack
// rings: [{x,y,z,r,sx?,sy?,rot?,zj?}], optional apex {x,y,z}, optional bandMats per band.
function addLathe(g, mat, opts) {
  const n = opts.n;
  const jitter = opts.jitter === undefined ? 0.12 : opts.jitter;
  const rng = mulberry32(opts.seed || 1);
  const phase = opts.phase || 0;
  const layers = [];
  for (const r of opts.rings) {
    const zj = r.zj === undefined ? (opts.zj || 0) : r.zj;
    const pts = [];
    for (let k = 0; k < n; k++) {
      const ang = phase + (r.rot || 0) + (k / n) * Math.PI * 2;
      const f = 1 + jitter * (rng() * 2 - 1);
      const rr = r.r * f;
      pts.push([
        (r.x || 0) + Math.cos(ang) * rr * (r.sx || 1),
        (r.y || 0) + Math.sin(ang) * rr * (r.sy || 1),
        r.z + (rng() * 2 - 1) * zj,
      ]);
    }
    layers.push(pts.map((p) => g.v.push(p) - 1));
  }
  // side bands
  for (let i = 0; i < layers.length - 1; i++) {
    const a = layers[i], b = layers[i + 1];
    const bm = opts.bandMats ? opts.bandMats[i] : mat;
    for (let k = 0; k < n; k++) {
      const k2 = (k + 1) % n;
      tri(g, a[k], a[k2], b[k2], bm);
      tri(g, a[k], b[k2], b[k], bm);
    }
  }
  // bottom cap
  if (opts.bottomCap !== false) {
    const r0 = opts.rings[0];
    const c = g.v.push([r0.x || 0, r0.y || 0, r0.z]) - 1;
    const b = layers[0];
    for (let k = 0; k < n; k++) tri(g, c, b[(k + 1) % n], b[k], opts.bottomMat !== undefined ? opts.bottomMat : mat);
  }
  // top: apex or cap
  const last = layers[layers.length - 1];
  if (opts.apex) {
    const ap = g.v.push([opts.apex.x, opts.apex.y, opts.apex.z]) - 1;
    const am = opts.apexMat !== undefined ? opts.apexMat : (opts.bandMats ? opts.bandMats[opts.bandMats.length - 1] : mat);
    for (let k = 0; k < n; k++) tri(g, last[k], last[(k + 1) % n], ap, am);
  } else if (opts.topCap !== false) {
    const rl = opts.rings[opts.rings.length - 1];
    const c = g.v.push([rl.x || 0, rl.y || 0, rl.z]) - 1;
    for (let k = 0; k < n; k++) tri(g, c, last[k], last[(k + 1) % n], mat);
  }
}

// Tapered spike along arbitrary axis (roots, limbs, splinters, branches).
function addSpike(g, mat, p0, p1, r0, rMid, sides, seed, jitter, phase) {
  jitter = jitter === undefined ? 0.07 : jitter;
  const rng = mulberry32(seed || 1);
  const axis = norm(sub(p1, p0));
  const ref = Math.abs(axis[2]) > 0.9 ? [1, 0, 0] : [0, 0, 1];
  const u = norm(cross(axis, ref));
  const v = cross(axis, u);
  const makeRing = (p, r) => {
    const ids = [];
    for (let k = 0; k < sides; k++) {
      const a = (phase || 0) + (k / sides) * Math.PI * 2;
      const rr = r * (1 + jitter * (rng() * 2 - 1));
      const pt = [
        p[0] + (u[0] * Math.cos(a) + v[0] * Math.sin(a)) * rr,
        p[1] + (u[1] * Math.cos(a) + v[1] * Math.sin(a)) * rr,
        p[2] + (u[2] * Math.cos(a) + v[2] * Math.sin(a)) * rr,
      ];
      ids.push(g.v.push(pt) - 1);
    }
    return ids;
  };
  const r0ids = makeRing(p0, r0);
  let lastIds = r0ids;
  if (rMid > 0) {
    const pmid = lerp3(p0, p1, 0.5);
    const rids = makeRing(pmid, rMid);
    for (let k = 0; k < sides; k++) {
      const k2 = (k + 1) % sides;
      tri(g, r0ids[k], r0ids[k2], rids[k2], mat);
      tri(g, r0ids[k], rids[k2], rids[k], mat);
    }
    lastIds = rids;
  }
  const ap = g.v.push(p1) - 1;
  for (let k = 0; k < sides; k++) tri(g, lastIds[k], lastIds[(k + 1) % sides], ap, mat);
  const c0 = g.v.push(p0) - 1;
  for (let k = 0; k < sides; k++) tri(g, c0, r0ids[(k + 1) % sides], r0ids[k], mat);
}

// Jagged star-shaped evergreen bough tier (pine).
function addBoughTier(g, mat, o) {
  const rng = mulberry32(o.seed);
  const tips = o.tips;
  const ring = [];
  const maxR = o.maxR || 10;
  for (let j = 0; j < tips; j++) {
    const aTip = o.twist + (j / tips) * Math.PI * 2;
    const alt = (o.alt || 0.84) * (j % 2 === 0 ? 1.0 : 1.0);
    const fTip = (j % 2 === 0 ? 1.0 : alt) * (1 + o.asym * (rng() * 2 - 1));
    let rTip = Math.min(o.r * fTip, maxR);
    let cx = o.cx + Math.cos(aTip) * rTip;
    let cy = o.cy + Math.sin(aTip) * rTip;
    // hard clamp radial extent from origin
    const rad = Math.hypot(cx, cy);
    if (rad > maxR) { cx *= maxR / rad; cy *= maxR / rad; }
    const zTip = o.zBase - o.droop * (0.45 + rng() * 0.65);
    ring.push(g.v.push([cx, cy, zTip]) - 1);
    const aNotch = aTip + Math.PI / tips;
    const fNotch = 1 + o.asym * (rng() * 2 - 1);
    let rNotch = Math.min(o.r * o.notch * fNotch, maxR);
    let nx = o.cx + Math.cos(aNotch) * rNotch;
    let ny = o.cy + Math.sin(aNotch) * rNotch;
    const radN = Math.hypot(nx, ny);
    if (radN > maxR) { nx *= maxR / radN; ny *= maxR / radN; }
    const zNotch = o.zBase + o.notchLift * (0.4 + rng() * 0.6);
    ring.push(g.v.push([nx, ny, zNotch]) - 1);
  }
  const ap = g.v.push([o.cx + o.apexDX, o.cy + o.apexDY, o.apexZ]) - 1;
  const cb = g.v.push([o.cx, o.cy, o.zBase + 0.018]) - 1;
  for (let k = 0; k < ring.length; k++) {
    const k2 = (k + 1) % ring.length;
    tri(g, ring[k], ring[k2], ap, mat);
    tri(g, cb, ring[k2], ring[k], mat);
  }
}

// ---------------------------------------------------------------- scene / materials
function clearScene() {
  for (const ob of Array.from(D.objects)) {
    for (const coll of Array.from(ob.users_collection)) coll.objects.unlink(ob);
    D.objects.remove(ob);
  }
  for (const coll of ['meshes', 'materials', 'lights', 'cameras', 'images']) {
    const bag = D[coll];
    if (!bag) continue;
    for (const item of Array.from(bag)) {
      if (item.users === 0) {
        try { bag.remove(item); } catch (e) { /* keep */ }
      }
    }
  }
}

function makeMaterial(name, color, rough, opts) {
  opts = opts || {};
  const m = D.materials.new(name);
  m.use_nodes = true;
  m.use_backface_culling = false;
  const b = m.node_tree.nodes.get('Principled BSDF');
  b.inputs.get('Base Color').default_value = [color[0], color[1], color[2], 1];
  b.inputs.get('Roughness').default_value = rough;
  if (opts.metallic !== undefined) b.inputs.get('Metallic').default_value = opts.metallic;
  if (opts.emission) {
    const e = opts.emission;
    b.inputs.get('Emission Color').default_value = [e[0], e[1], e[2], 1];
    b.inputs.get('Emission Strength').default_value = opts.strength || 1.0;
  }
  // solid-viewport color too
  m.diffuse_color = [color[0], color[1], color[2], 1];
  return m;
}

function makeProp(name, g, mats) {
  const mesh = D.meshes.new(name);
  mesh.from_pydata(g.v, [], g.f);
  mesh.update();
  const ob = D.objects.new(name, mesh);
  C.scene.collection.objects.link(ob);
  for (const m of mats) ob.data.materials.append(m);
  for (let i = 0; i < g.f.length; i++) ob.data.polygons[i].material_index = g.m[i];
  return ob;
}

// ---------------------------------------------------------------- QA stage + render
function setupWorldAndStage() {
  let world = D.worlds.get('QAWorld') || D.worlds.new('QAWorld');
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  if (bg) {
    bg.inputs.get('Color').default_value = [0.028, 0.036, 0.055, 1];
    bg.inputs.get('Strength').default_value = 0.65;
  }
  C.scene.world = world;

  C.scene.render.engine = 'BLENDER_EEVEE';
  try { C.scene.eevee.taa_render_samples = 24; } catch (e) { /* ignore */ }
  C.scene.render.film_transparent = false;
  try { C.scene.view_settings.view_transform = 'Khronos PBR Neutral'; } catch (e) { C.scene.view_settings.view_transform = 'AgX'; }
  try { C.scene.view_settings.look = 'None'; } catch (e) { /* ignore */ }
  C.scene.view_settings.exposure = -0.55;

  const stage = [];
  // ground disc
  const gg = newGeo();
  const matGround = makeMaterial('QA_Ground', [0.17, 0.185, 0.21], 0.92);
  const R = 1.15, N = 28, c = gg.v.push([0, 0, -0.016]) - 1;
  const ri = [];
  for (let k = 0; k < N; k++) {
    const a = (k / N) * Math.PI * 2;
    ri.push(gg.v.push([Math.cos(a) * R, Math.sin(a) * R, -0.016]) - 1);
  }
  for (let k = 0; k < N; k++) tri(gg, c, ri[k], ri[(k + 1) % N], 0);
  const ground = makeProp('QA_Ground', gg, [matGround]);
  stage.push(ground);

  const addSun = (nm, loc, energy, color) => {
    const ld = D.lights.new(nm, 'SUN');
    ld.energy = energy;
    ld.color = color;
    try { ld.angle = 0.28; } catch (e) { /* ignore */ }
    const ob = D.objects.new(nm, ld);
    C.scene.collection.objects.link(ob);
    const dir = sub([0, 0, 0.3], loc);
    ob.rotation_euler = Vector(dir).to_track_quat('-Z', 'Y').to_euler();
    stage.push(ob);
  };
  addSun('QA_Key', [-1.5, -1.9, 2.8], 3.0, [1.0, 0.94, 0.84]);
  addSun('QA_Fill', [2.1, -0.6, 1.6], 0.8, [0.72, 0.82, 1.0]);
  addSun('QA_Rim', [0.6, 2.2, 1.9], 1.4, [1.0, 0.82, 0.58]);
  return stage;
}

function removeStage(stage) {
  const datas = [];
  for (const ob of stage) {
    if (ob.data) datas.push([ob.data, ob.type]);
    for (const coll of Array.from(ob.users_collection)) coll.objects.unlink(ob);
    D.objects.remove(ob);
  }
  for (const [d, type] of datas) {
    if (d.users !== 0) continue;
    if (type === 'MESH') { D.meshes.remove(d); }
    else if (type === 'LIGHT') { D.lights.remove(d); }
  }
  for (const m of Array.from(D.materials)) {
    if (m.users === 0) D.materials.remove(m);
  }
}

function inspectGeo(ob, mode) {
  const me = ob.data;
  let minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9, minZ = 1e9, maxZ = -1e9, maxR = 0;
  let centerViol = 0, centerMaxZ = 0;
  for (const v of me.vertices) {
    const x = v.co[0], y = v.co[1], z = v.co[2];
    minX = Math.min(minX, x); maxX = Math.max(maxX, x);
    minY = Math.min(minY, y); maxY = Math.max(maxY, y);
    minZ = Math.min(minZ, z); maxZ = Math.max(maxZ, z);
    maxR = Math.max(maxR, Math.hypot(x, y));
    if (Math.abs(x) <= 0.221 && Math.abs(y) <= 0.221) {
      centerMaxZ = Math.max(centerMaxZ, z);
      if (z > 0.081) centerViol++;
    }
  }
  me.calc_loop_triangles();
  return {
    verts: me.vertices.length,
    tris: me.loop_triangles.length,
    materials: me.materials.length,
    min: [+minX.toFixed(3), +minY.toFixed(3), +minZ.toFixed(3)],
    max: [+maxX.toFixed(3), +maxY.toFixed(3), +maxZ.toFixed(3)],
    maxRadius: +maxR.toFixed(3),
    centerMaxZ: +centerMaxZ.toFixed(3),
    centerViolations: centerViol,
  };
}

// ---------------------------------------------------------------- prop 1: mountain
function buildMountain() {
  const g = newGeo();
  const mats = [
    makeMaterial('Mtn_Slate', [0.155, 0.17, 0.215], 0.86),
    makeMaterial('Mtn_Granite', [0.335, 0.365, 0.425], 0.83),
    makeMaterial('Mtn_LightCliff', [0.54, 0.585, 0.645], 0.80),
    makeMaterial('Mtn_Snow', [0.78, 0.83, 0.88], 0.78),
    makeMaterial('Mtn_DarkTalus', [0.095, 0.105, 0.13], 0.90),
  ];

  // lower slate-granite root mass
  addLathe(g, 0, {
    n: 8, jitter: 0.12, seed: 11, zj: 0.006,
    rings: [
      { x: 0.00, y: 0.00, z: -0.015, r: 0.39, sx: 1.0, sy: 0.97, rot: 0.10 },
      { x: 0.015, y: -0.01, z: 0.14, r: 0.355, sx: 1.0, sy: 0.95, rot: 0.42 },
      { x: -0.02, y: 0.02, z: 0.30, r: 0.28, sx: 0.97, sy: 0.95, rot: 0.78 },
      { x: 0.02, y: -0.01, z: 0.43, r: 0.19, rot: 1.10 },
    ],
    apex: { x: 0.0, y: 0.01, z: 0.56 },
  });

  // upper mult-faceted cliff spire (granite -> lighter cool grey top)
  addLathe(g, 1, {
    n: 7, jitter: 0.15, seed: 23, zj: 0.008,
    rings: [
      { x: 0.045, y: -0.01, z: 0.30, r: 0.205, sx: 0.98, sy: 0.93, rot: 0.20 },
      { x: 0.025, y: 0.015, z: 0.50, r: 0.165, sy: 0.92, rot: 0.55 },
      { x: 0.06, y: -0.01, z: 0.70, r: 0.105, rot: 0.90 },
      { x: 0.045, y: 0.01, z: 0.86, r: 0.055, rot: 1.20 },
    ],
    apex: { x: 0.055, y: 0.0, z: 0.995 },
    bandMats: [1, 1, 2, 2], apexMat: 2,
  });

  // secondary upper summit crag (behind-left of main spire) for a dramatic twin-peak silhouette
  addLathe(g, 1, {
    n: 6, jitter: 0.16, seed: 27, zj: 0.006,
    rings: [
      { x: -0.075, y: 0.07, z: 0.34, r: 0.14, sx: 0.98, sy: 0.94, rot: 0.30 },
      { x: -0.09, y: 0.085, z: 0.52, r: 0.10, rot: 0.65 },
      { x: -0.075, y: 0.075, z: 0.66, r: 0.062, rot: 1.0 },
    ],
    apex: { x: -0.085, y: 0.095, z: 0.80 },
    bandMats: [1, 1, 2], apexMat: 2,
  });
  addBlob(g, 3, -0.086, 0.088, 0.735, 0.05, 0.044, 0.038, { sub: 0, jitter: 0.14, seed: 29 });

  // crisp faceted snow cap draped over the summit shoulders
  addLathe(g, 3, {
    n: 8, jitter: 0.14, seed: 31, zj: 0.005,
    rings: [
      { x: 0.055, y: 0.0, z: 0.79, r: 0.094, sx: 1.05, sy: 0.90, rot: 0.25 },
      { x: 0.048, y: 0.012, z: 0.865, r: 0.076, rot: 0.62 },
      { x: 0.062, y: 0.0, z: 0.95, r: 0.050, rot: 0.95 },
    ],
    apex: { x: 0.050, y: 0.0, z: 1.068 },
  });
  // snow drips / streaks on upper cliff face
  addBlob(g, 3, 0.002, -0.050, 0.805, 0.046, 0.032, 0.052, { sub: 0, jitter: 0.16, seed: 33 });
  addBlob(g, 3, 0.112, 0.032, 0.812, 0.036, 0.030, 0.046, { sub: 0, jitter: 0.16, seed: 34 });

  // left stepped ridge / spur
  addLathe(g, 0, {
    n: 6, jitter: 0.15, seed: 41, zj: 0.005,
    rings: [
      { x: -0.245, y: 0.08, z: -0.015, r: 0.17, sx: 0.98, sy: 0.92, rot: 0.20 },
      { x: -0.26, y: 0.095, z: 0.14, r: 0.14, rot: 0.60 },
      { x: -0.28, y: 0.09, z: 0.27, r: 0.095, rot: 0.90 },
    ],
    apex: { x: -0.295, y: 0.10, z: 0.385 },
    bandMats: [0, 0, 1], apexMat: 1,
  });
  // snow dusting on left spur
  addBlob(g, 3, -0.283, 0.098, 0.342, 0.070, 0.060, 0.045, { sub: 1, jitter: 0.14, seed: 43 });
  addBlob(g, 3, -0.322, 0.118, 0.268, 0.036, 0.030, 0.040, { sub: 0, jitter: 0.16, seed: 44 });
  addBlob(g, 3, -0.236, 0.135, 0.152, 0.036, 0.030, 0.024, { sub: 0, jitter: 0.16, seed: 45 });

  // right-front stepped ridge / spur
  addLathe(g, 0, {
    n: 6, jitter: 0.15, seed: 53, zj: 0.005,
    rings: [
      { x: 0.265, y: -0.12, z: -0.015, r: 0.152, sy: 0.93, rot: 0.35 },
      { x: 0.28, y: -0.13, z: 0.13, r: 0.115, rot: 0.75 },
      { x: 0.295, y: -0.125, z: 0.24, r: 0.07, rot: 1.05 },
    ],
    apex: { x: 0.305, y: -0.13, z: 0.335 },
    bandMats: [0, 1, 2], apexMat: 2,
  });
  addBlob(g, 3, 0.295, -0.128, 0.285, 0.046, 0.038, 0.030, { sub: 0, jitter: 0.15, seed: 54 });

  // small front-left crag tooth
  addLathe(g, 0, {
    n: 6, jitter: 0.17, seed: 61, zj: 0.004,
    rings: [
      { x: -0.10, y: -0.31, z: -0.015, r: 0.11, sy: 0.92, rot: 0.4 },
      { x: -0.115, y: -0.32, z: 0.10, r: 0.072, rot: 0.8 },
    ],
    apex: { x: -0.125, y: -0.335, z: 0.215 },
    bandMats: [4, 1], apexMat: 1,
  });

  // jutting rock shards for rugged silhouette
  addSpike(g, 1, [-0.18, -0.27, 0.04], [-0.15, -0.31, 0.27], 0.06, 0.035, 5, 71, 0.14);
  addSpike(g, 0, [0.17, 0.27, 0.03], [0.215, 0.315, 0.21], 0.055, 0.032, 5, 72, 0.14);
  addSpike(g, 4, [-0.33, -0.02, 0.07], [-0.38, -0.04, 0.24], 0.05, 0.03, 5, 73, 0.14);

  // talus / scree boulders around base
  const boulders = [
    [-0.36, 0.22, 0.045, 0.085, 0.075, 0.06, 4, 101],
    [-0.30, -0.29, 0.045, 0.095, 0.08, 0.065, 0, 102],
    [0.33, 0.20, 0.05, 0.10, 0.085, 0.07, 4, 103],
    [0.13, -0.35, 0.035, 0.075, 0.07, 0.05, 0, 104],
    [-0.07, 0.36, 0.045, 0.09, 0.08, 0.06, 4, 105],
    [0.34, -0.26, 0.035, 0.07, 0.065, 0.05, 0, 106],
    [-0.37, -0.10, 0.04, 0.075, 0.065, 0.055, 1, 107],
    [0.30, 0.33, 0.04, 0.075, 0.07, 0.055, 4, 108],
  ];
  for (const b of boulders) {
    addBlob(g, b[6], b[0], b[1], b[2], b[3], b[4], b[5], { sub: 0, jitter: 0.18, seed: b[7] });
  }
  return { name: 'prop_mountain', g, mats };
}

// ---------------------------------------------------------------- prop 2: pine
function buildPine() {
  const g = newGeo();
  const mats = [
    makeMaterial('Pine_Bark', [0.265, 0.155, 0.08], 0.86),
    makeMaterial('Pine_DeepGreen', [0.055, 0.20, 0.115], 0.82),
    makeMaterial('Pine_MidGreen', [0.105, 0.325, 0.17], 0.80),
    makeMaterial('Pine_EmeraldTip', [0.20, 0.44, 0.225], 0.76),
  ];

  // gnarled tapered trunk
  addLathe(g, 0, {
    n: 6, jitter: 0.09, seed: 201, zj: 0.004,
    rings: [
      { x: 0.0, y: 0.0, z: -0.015, r: 0.050 },
      { x: 0.004, y: 0.0, z: 0.05, r: 0.041, rot: 0.2 },
      { x: -0.006, y: 0.005, z: 0.16, r: 0.033, rot: 0.4 },
      { x: 0.005, y: -0.004, z: 0.28, r: 0.027, rot: 0.6 },
      { x: 0.008, y: 0.003, z: 0.40, r: 0.020, rot: 0.8 },
      { x: 0.004, y: 0.0, z: 0.52, r: 0.012, rot: 1.0 },
    ],
  });

  // 3 flared root buttresses at Z = 0.0
  const rootAngles = [0.44, 2.53, 4.63];
  rootAngles.forEach((a, i) => {
    const dx = Math.cos(a), dy = Math.sin(a);
    addSpike(
      g, 0,
      [dx * 0.02, dy * 0.02, 0.075],
      [dx * 0.125, dy * 0.125, -0.008],
      0.042, 0.024, 5, 221 + i, 0.06
    );
  });

  // 4 asymmetrical layered evergreen bough tiers (jagged star tiers, not plain cones)
  addBoughTier(g, 1, {
    tips: 9, r: 0.222, cx: 0.006, cy: -0.004, zBase: 0.235, apexZ: 0.445,
    apexDX: 0.022, apexDY: -0.018, notch: 0.54, droop: 0.055, notchLift: 0.030,
    asym: 0.055, alt: 0.80, twist: 0.15, seed: 211, maxR: 0.236,
  });
  addBoughTier(g, 2, {
    tips: 8, r: 0.194, cx: -0.012, cy: 0.008, zBase: 0.335, apexZ: 0.555,
    apexDX: -0.020, apexDY: 0.015, notch: 0.55, droop: 0.048, notchLift: 0.026,
    asym: 0.06, alt: 0.80, twist: 0.50, seed: 212, maxR: 0.232,
  });
  addBoughTier(g, 2, {
    tips: 7, r: 0.152, cx: 0.010, cy: 0.006, zBase: 0.44, apexZ: 0.66,
    apexDX: 0.016, apexDY: 0.012, notch: 0.54, droop: 0.042, notchLift: 0.022,
    asym: 0.06, alt: 0.80, twist: 0.20, seed: 213, maxR: 0.225,
  });
  addBoughTier(g, 3, {
    tips: 6, r: 0.096, cx: -0.004, cy: -0.002, zBase: 0.545, apexZ: 0.76,
    apexDX: -0.008, apexDY: -0.006, notch: 0.52, droop: 0.028, notchLift: 0.015,
    asym: 0.055, alt: 0.80, twist: 0.55, seed: 214, maxR: 0.20,
  });

  // small faceted foliage tufts to break silhouette
  addBlob(g, 1, -0.183, -0.066, 0.285, 0.040, 0.038, 0.032, { sub: 0, jitter: 0.16, seed: 231, rotZ: 0.4 });
  addBlob(g, 1, 0.165, -0.102, 0.30, 0.036, 0.034, 0.030, { sub: 0, jitter: 0.16, seed: 232, rotZ: 1.1 });
  addBlob(g, 2, 0.058, 0.152, 0.405, 0.034, 0.032, 0.028, { sub: 0, jitter: 0.16, seed: 233, rotZ: 0.7 });
  addBlob(g, 2, -0.105, 0.115, 0.50, 0.030, 0.028, 0.026, { sub: 0, jitter: 0.16, seed: 234, rotZ: 0.2 });
  return { name: 'prop_pine', g, mats };
}

// ---------------------------------------------------------------- prop 3: oak
function buildOak() {
  const g = newGeo();
  const mats = [
    makeMaterial('Oak_Bark', [0.30, 0.185, 0.095], 0.86),
    makeMaterial('Oak_DeepGreen', [0.055, 0.19, 0.09], 0.82),
    makeMaterial('Oak_MidGreen', [0.125, 0.315, 0.12], 0.80),
    makeMaterial('Oak_SunlitOlive', [0.36, 0.45, 0.15], 0.78),
  ];

  // slightly curved warm-bark oak trunk
  addLathe(g, 0, {
    n: 7, jitter: 0.09, seed: 301, zj: 0.004,
    rings: [
      { x: 0.0, y: 0.0, z: -0.015, r: 0.060 },
      { x: 0.004, y: 0.0, z: 0.05, r: 0.050, rot: 0.15 },
      { x: 0.016, y: 0.004, z: 0.16, r: 0.042, rot: 0.35 },
      { x: 0.024, y: 0.008, z: 0.27, r: 0.034, rot: 0.55 },
      { x: 0.012, y: 0.010, z: 0.36, r: 0.026, rot: 0.75 },
    ],
  });

  // 4 root flares at Z = 0.0
  const rootAngles = [0.35, 2.01, 3.58, 5.15];
  rootAngles.forEach((a, i) => {
    const dx = Math.cos(a), dy = Math.sin(a);
    addSpike(
      g, 0,
      [dx * 0.025, dy * 0.025, 0.072],
      [dx * 0.128, dy * 0.128, -0.008],
      0.046, 0.026, 5, 321 + i, 0.06
    );
  });

  // 3 stout upper limbs
  addSpike(g, 0, [0.024, 0.008, 0.20], [-0.095, 0.035, 0.40], 0.030, 0.020, 5, 331, 0.08);
  addSpike(g, 0, [0.024, 0.008, 0.22], [0.105, 0.02, 0.41], 0.028, 0.019, 5, 332, 0.08);
  addSpike(g, 0, [0.018, 0.004, 0.24], [0.0, -0.085, 0.41], 0.026, 0.018, 5, 333, 0.08);

  // 8 overlapping sculpted low-poly foliage clusters
  // deep shadow green underside
  addBlob(g, 1, -0.095, -0.045, 0.365, 0.115, 0.108, 0.085, { sub: 1, jitter: 0.13, seed: 311, rotZ: 0.3 });
  addBlob(g, 1, 0.105, 0.035, 0.375, 0.112, 0.108, 0.083, { sub: 1, jitter: 0.13, seed: 312, rotZ: 0.9 });
  addBlob(g, 1, 0.005, -0.105, 0.40, 0.118, 0.098, 0.085, { sub: 1, jitter: 0.13, seed: 313, rotZ: 0.5 });
  // lush mid-green core
  addBlob(g, 2, -0.03, 0.055, 0.455, 0.132, 0.122, 0.105, { sub: 1, jitter: 0.13, seed: 314, rotZ: 0.2 });
  addBlob(g, 2, 0.095, -0.065, 0.455, 0.105, 0.10, 0.088, { sub: 1, jitter: 0.13, seed: 315, rotZ: 1.2 });
  // warm sunlit olive-green crown clusters
  addBlob(g, 3, 0.015, -0.005, 0.575, 0.128, 0.118, 0.105, { sub: 1, jitter: 0.13, seed: 316, rotZ: 0.7 });
  addBlob(g, 3, 0.075, 0.075, 0.505, 0.085, 0.08, 0.07, { sub: 1, jitter: 0.13, seed: 317, rotZ: 0.4 });
  addBlob(g, 3, -0.075, -0.06, 0.515, 0.082, 0.078, 0.068, { sub: 1, jitter: 0.13, seed: 318, rotZ: 1.0 });
  return { name: 'prop_oak', g, mats };
}

// ---------------------------------------------------------------- prop 4: burning forest
function buildBurningForest() {
  const g = newGeo();
  const mats = [
    makeMaterial('Burn_Ebony', [0.036, 0.03, 0.038], 0.86),
    makeMaterial('Burn_EmberGlow', [0.90, 0.22, 0.025], 0.55, { emission: [1.0, 0.24, 0.03], strength: 4.6 }),
    makeMaterial('Burn_FlameOrange', [1.0, 0.30, 0.03], 0.55, { emission: [1.0, 0.30, 0.03], strength: 4.0 }),
    makeMaterial('Burn_FlameGold', [1.0, 0.64, 0.10], 0.50, { emission: [1.0, 0.66, 0.11], strength: 5.2 }),
    makeMaterial('Burn_AshStone', [0.115, 0.105, 0.105], 0.90),
    makeMaterial('Burn_CharBrown', [0.075, 0.052, 0.042], 0.88),
  ];

  // trunk descriptors — kept along tile perimeter/corners (open center preserved)
  const trunks = [
    {
      bx: -0.325, by: -0.295, lx: -0.025, ly: -0.015, shoulder: 0.52, seed: 401,
      rootAngles: [3.49, 4.36, 2.36],
      branches: [
        { p0: [-0.345, -0.305, 0.36], p1: [-0.42, -0.31, 0.44] },
        { p0: [-0.325, -0.300, 0.44], p1: [-0.27, -0.40, 0.49] },
      ],
    },
    {
      bx: 0.335, by: -0.265, lx: 0.025, ly: -0.025, shoulder: 0.46, seed: 402,
      rootAngles: [-0.35, 1.05, 6.05],
      branches: [
        { p0: [0.35, -0.275, 0.31], p1: [0.425, -0.32, 0.38] },
        { p0: [0.33, -0.27, 0.39], p1: [0.28, -0.385, 0.46] },
      ],
    },
    {
      bx: 0.275, by: 0.335, lx: 0.02, ly: 0.02, shoulder: 0.48, seed: 403,
      rootAngles: [0.35, 1.22, 2.27],
      branches: [
        { p0: [0.29, 0.35, 0.33], p1: [0.41, 0.38, 0.40] },
        { p0: [0.28, 0.33, 0.40], p1: [0.20, 0.42, 0.47] },
      ],
    },
  ];

  const centerAt = (t, z) => {
    const f = (z + 0.015) / (t.shoulder + 0.015);
    return [t.bx + t.lx * f, t.by + t.ly * f];
  };
  const radiusAt = (t, z) => {
    const f = Math.max(0, Math.min(1, (z + 0.015) / (t.shoulder + 0.015)));
    return lerp(0.056, 0.028, f);
  };

  trunks.forEach((t, ti) => {
    const rng = mulberry32(t.seed);
    // charred trunk
    const zs = [-0.015, 0.10, 0.24, 0.36, t.shoulder];
    const rings = zs.map((z, i) => {
      const c = centerAt(t, z);
      return { x: c[0], y: c[1], z, r: radiusAt(t, z), rot: 0.15 + i * 0.37 };
    });
    addLathe(g, 0, {
      n: 6, jitter: 0.14, seed: t.seed, zj: 0.006, rings,
      bandMats: [0, 5, 0, 0],
    });

    // splintered top shards
    const topC = centerAt(t, t.shoulder);
    const spl = [
      { off: [-0.014, 0.0], tip: [topC[0] + 0.005, topC[1] - 0.005, t.shoulder + 0.18], r: 0.020 },
      { off: [0.012, 0.006], tip: [topC[0] + 0.03, topC[1] + 0.014, t.shoulder + 0.115], r: 0.016 },
      { off: [-0.006, 0.012], tip: [topC[0] - 0.026, topC[1] + 0.022, t.shoulder + 0.075], r: 0.014 },
    ];
    spl.forEach((s, si) => {
      addSpike(
        g, si === 1 ? 5 : 0,
        [topC[0] + s.off[0], topC[1] + s.off[1], t.shoulder - 0.045],
        s.tip, s.r, 0, 4, t.seed + 10 + si, 0.12
      );
    });

    // broken branch stubs
    t.branches.forEach((b, bi) => {
      addSpike(g, bi === 0 ? 5 : 0, b.p0, b.p1, 0.024, 0.013, 4, t.seed + 20 + bi, 0.10);
    });

    // flared charred root buttresses
    t.rootAngles.forEach((a, ri) => {
      const dx = Math.cos(a), dy = Math.sin(a);
      addSpike(
        g, ri === 1 ? 5 : 0,
        [t.bx + dx * 0.02, t.by + dy * 0.02, 0.07],
        [t.bx + dx * 0.105, t.by + dy * 0.105, -0.008],
        0.036, 0.021, 4, t.seed + 30 + ri, 0.07
      );
    });

    // glowing ember fissure veins (zigzagged segments hugging the bark)
    const crackSpecs = [
      { a0: 0.30, am: 0.62, a1: 0.42, z0: 0.06, zm: 0.17, z1: 0.28, w: 0.0075 },
      { a0: 2.25, am: 1.86, a1: 2.12, z0: 0.12, zm: 0.24, z1: 0.37, w: 0.007 },
      { a0: a0For(ti), am: a0For(ti) + 0.34, a1: a0For(ti) + 0.18, z0: 0.25, zm: 0.35, z1: 0.46, w: 0.0065 },
    ];
    const crackPt = (a, z) => {
      const c = centerAt(t, z), r = radiusAt(t, z) + 0.003;
      return [c[0] + Math.cos(a) * r, c[1] + Math.sin(a) * r, z];
    };
    crackSpecs.forEach((cs, ci) => {
      const pts = [
        crackPt(cs.a0, cs.z0), crackPt(cs.am, cs.zm), crackPt(cs.a1, cs.z1),
      ];
      for (let sgi = 0; sgi < 2; sgi++) {
        addSpike(g, 1, pts[sgi], pts[sgi + 1], cs.w, cs.w * 1.1, 4, t.seed + 50 + ci * 2 + sgi, 0.10);
      }
    });
  });
  function a0For(i) { return [1.1, 3.3, 5.0][i]; }

  // layered orange-gold flame tongues rising from broken branches / shattered tops
  const flames = [
    { x: -0.345, y: -0.305, z: 0.555, h: 0.235, w: 0.052, lx: -0.015, ly: -0.010, seed: 501 },
    { x: -0.418, y: -0.310, z: 0.415, h: 0.170, w: 0.040, lx: -0.018, ly: -0.004, seed: 502 },
    { x: -0.272, y: -0.398, z: 0.465, h: 0.155, w: 0.036, lx: 0.006, ly: -0.014, seed: 503 },
    { x: 0.360, y: -0.290, z: 0.480, h: 0.205, w: 0.046, lx: 0.010, ly: -0.010, seed: 504 },
    { x: 0.424, y: -0.322, z: 0.360, h: 0.150, w: 0.034, lx: 0.012, ly: -0.006, seed: 505 },
    { x: 0.282, y: -0.383, z: 0.440, h: 0.150, w: 0.034, lx: -0.008, ly: -0.010, seed: 506 },
    { x: 0.295, y: 0.355, z: 0.490, h: 0.190, w: 0.044, lx: 0.012, ly: 0.010, seed: 507 },
    { x: 0.408, y: 0.380, z: 0.385, h: 0.150, w: 0.032, lx: 0.015, ly: 0.006, seed: 508 },
    { x: 0.202, y: 0.418, z: 0.455, h: 0.140, w: 0.030, lx: -0.008, ly: 0.008, seed: 509 },
  ];
  flames.forEach((f, i) => {
    addTongue(g, 2, f.x, f.y, f.z, f.h, f.w, f.lx, f.ly, 5, f.seed);
    // gold inner core shifted outward (away from tile center) so it reads in front of orange
    const rad = Math.hypot(f.x, f.y) || 1;
    const ox = (f.x / rad) * f.w * 0.46, oy = (f.y / rad) * f.w * 0.46;
    addTongue(g, 3, f.x + ox, f.y + oy, f.z + 0.012, f.h * 0.68, f.w * 0.58, f.lx * 0.7 + ox * 0.3, f.ly * 0.7 + oy * 0.3, 5, f.seed + 100);
  });

  // dark scorched ash boulders around edges
  const ashes = [
    [-0.355, 0.12, 0.032, 0.066, 0.062, 0.046, 4, 601],
    [0.36, 0.12, 0.034, 0.070, 0.065, 0.048, 4, 602],
    [0.10, -0.36, 0.030, 0.062, 0.068, 0.044, 5, 603],
    [-0.06, 0.37, 0.032, 0.066, 0.060, 0.046, 4, 604],
    [0.37, -0.07, 0.028, 0.062, 0.058, 0.042, 5, 605],
    [-0.37, -0.09, 0.030, 0.064, 0.060, 0.044, 4, 606],
  ];
  for (const b of ashes) {
    addBlob(g, b[6], b[0], b[1], b[2], b[3], b[4], b[5], { sub: 0, jitter: 0.18, seed: b[7] });
  }

  // glowing charcoal clumps around the perimeter
  const clumps = [
    { x: -0.20, y: -0.35, s: 1.0, seed: 611 },
    { x: 0.21, y: 0.34, s: 0.95, seed: 612 },
    { x: 0.36, y: 0.22, s: 0.9, seed: 613 },
    { x: -0.35, y: 0.26, s: 0.92, seed: 614 },
  ];
  for (const cl of clumps) {
    const s = cl.s;
    addBlob(g, 5, cl.x, cl.y, 0.028 * s, 0.052 * s, 0.046 * s, 0.030 * s, { sub: 0, jitter: 0.16, seed: cl.seed });
    const rng = mulberry32(cl.seed + 7);
    for (let k = 0; k < 3; k++) {
      const a = (k / 3) * Math.PI * 2 + rng() * 0.8;
      const rr = (0.012 + rng() * 0.012) * s;
      const ex = cl.x + Math.cos(a) * 0.026 * s;
      const ey = cl.y + Math.sin(a) * 0.026 * s;
      addBlob(g, 1, ex, ey, 0.045 * s + rng() * 0.008, rr, rr * 0.9, rr * 0.85, {
        sub: 0, jitter: 0.20, seed: cl.seed + 20 + k,
      });
    }
  }
  return { name: 'prop_burning_forest', g, mats };
}

// layered flame tongue: lathe n sides, 3 rings + S-curved apex
function addTongue(g, mat, x, y, z, h, w, lx, ly, sides, seed) {
  addLathe(g, mat, {
    n: sides, jitter: 0.13, seed, zj: 0.002,
    rings: [
      { x, y, z, r: w * 0.55, rot: 0.1 },
      { x: x + lx * 0.28, y: y + ly * 0.28, z: z + h * 0.34, r: w, rot: 0.5 },
      { x: x + lx * 0.62, y: y + ly * 0.62, z: z + h * 0.68, r: w * 0.62, rot: 0.9 },
    ],
    apex: { x: x + lx, y: y + ly, z: z + h },
  });
}

// ---------------------------------------------------------------- render + export loop
async function processProp(built, viewSet, outReport) {
  const g = built.g;
  const ob = makeProp(built.name, g, built.mats);
  const stats = inspectGeo(ob);
  const ex = await ba.asset.export({
    path: OUT_DIR + '/' + built.name + '.glb',
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });

  // QA stage (never exported — export already happened with explicit object list)
  const stage = setupWorldAndStage();
  const sheetPath = QA_DIR + '/sheet_' + built.name.replace('prop_', '') + '.png';
  const cs = await ba.render.contact_sheet({
    path: sheetPath,
    views: viewSet,
    cols: 2,
    tile_width: 640,
    tile_height: 640,
    preset: 'scene',
  });
  removeStage(stage);

  // remove prop object + mesh so next build starts clean
  const me = ob.data;
  for (const coll of Array.from(ob.users_collection)) coll.objects.unlink(ob);
  D.objects.remove(ob);
  if (me && me.users === 0) D.meshes.remove(me);
  for (const m of built.mats) {
    if (m.users === 0) D.materials.remove(m);
  }

  outReport.push({
    name: built.name,
    bytes: ex.bytes,
    tris: ex.gltf ? ex.gltf.triangles : stats.tris,
    materials: ex.gltf ? ex.gltf.materials : stats.materials,
    primitives: ex.gltf ? ex.gltf.primitives : null,
    stats,
    sheet: cs.path,
    sheetSize: [cs.width, cs.height],
    cells: cs.cells,
  });
}

const VIEWS_MOUNTAIN = [
  { label: 'Hero 3/4', location: [1.6, -2.0, 1.55], target: [0, 0, 0.46], lens: 55 },
  { label: 'Front', location: [0, -2.75, 0.78], target: [0, 0, 0.42], lens: 55 },
  { label: 'Rear', location: [0, 2.75, 0.92], target: [0, 0, 0.44], lens: 55 },
  { label: 'Tactical Top', location: [0, -0.42, 2.95], target: [0, 0, 0.22], lens: 55 },
];
const VIEWS_TREE = [
  { label: 'Hero 3/4', location: [1.06, -1.34, 1.02], target: [0, 0, 0.34], lens: 55 },
  { label: 'Front', location: [0, -1.95, 0.60], target: [0, 0, 0.34], lens: 55 },
  { label: 'Rear', location: [0, 1.95, 0.72], target: [0, 0, 0.34], lens: 55 },
  { label: 'Tactical Top', location: [0, -0.32, 2.08], target: [0, 0, 0.20], lens: 55 },
];
const VIEWS_BURN = [
  { label: 'Hero 3/4', location: [1.52, -1.92, 1.50], target: [0, 0, 0.38], lens: 55 },
  { label: 'Front', location: [0, -2.65, 0.82], target: [0, 0, 0.36], lens: 55 },
  { label: 'Rear', location: [0, 2.65, 0.95], target: [0, 0, 0.38], lens: 55 },
  { label: 'Tactical Top', location: [0, -0.40, 2.82], target: [0, 0, 0.20], lens: 55 },
];

clearScene();
const report = [];
await processProp(buildMountain(), VIEWS_MOUNTAIN, report);
await processProp(buildPine(), VIEWS_TREE, report);
await processProp(buildOak(), VIEWS_TREE, report);
await processProp(buildBurningForest(), VIEWS_BURN, report);

return { report };
