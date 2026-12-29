// Baku Psychoscript — build stylized low-poly biome scatter props (baku-biome-props wave 2)
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-biomes script \
//     --timeout_ms 240000 --root <repo> tools/baku/build_biome_props.js
//
// Builds 3 single-mesh multi-material GLB props in assets/models/props/:
//   prop_desert_cactus.glb, prop_snow_pine.glb, prop_ice_crystal.glb
// and renders 4-angle QA contact sheets to /tmp/baku_qa/sheet_<prop>.png.
// Blender Z-up: Z = 0.0 is tile surface top_y. Base rests at Z = 0.0, centered (0,0).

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
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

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

// Faceted jittered ellipsoid blob (pebbles, rocks, snow drifts).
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
// rings: [{x,y,z,r,rot?,zj?}], optional apex {x,y,z}, optional bandMats per band.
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
        (r.x || 0) + Math.cos(ang) * rr,
        (r.y || 0) + Math.sin(ang) * rr,
        r.z + (rng() * 2 - 1) * zj,
      ]);
    }
    layers.push(pts.map((p) => g.v.push(p) - 1));
  }
  for (let i = 0; i < layers.length - 1; i++) {
    const a = layers[i], b = layers[i + 1];
    const bm = opts.bandMats ? opts.bandMats[i] : mat;
    for (let k = 0; k < n; k++) {
      const k2 = (k + 1) % n;
      tri(g, a[k], a[k2], b[k2], bm);
      tri(g, a[k], b[k2], b[k], bm);
    }
  }
  if (opts.bottomCap !== false) {
    const r0 = opts.rings[0];
    const c = g.v.push([r0.x || 0, r0.y || 0, r0.z]) - 1;
    const b = layers[0];
    for (let k = 0; k < n; k++) tri(g, c, b[(k + 1) % n], b[k], opts.bottomMat !== undefined ? opts.bottomMat : mat);
  }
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

// Tapered spike along arbitrary axis (roots, petals).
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

// ---------------------------------------------------------------- ribbed cactus column
// 3 vertices per rib per ring: a (ridge-left), b (ridge-right), v (deep valley).
function ribRingLocal(nRibs, ridgeHalf, valleyMul) {
  const step = Math.PI * 2 / nRibs;
  const out = [];
  for (let k = 0; k < nRibs; k++) {
    const th = k * step;
    out.push({ a: th - ridgeHalf * step, b: th + ridgeHalf * step, v: th + 0.5 * step, isValley: false });
  }
  return out;
}

function addRibbedColumn(g, matRidge, matValley, opts) {
  const nRibs = opts.nRibs;
  const step = Math.PI * 2 / nRibs;
  const ridgeHalf = opts.ridgeHalf === undefined ? 0.22 : opts.ridgeHalf;
  const valleyMul = opts.valleyMul === undefined ? 0.84 : opts.valleyMul;
  const jitter = opts.jitter === undefined ? 0.025 : opts.jitter;
  const rng = mulberry32(opts.seed || 1);
  const phase = opts.phase || 0;
  const layers = [];
  const ringData = [];
  for (const r of opts.rings) {
    const pts = [];
    const cx = r.x || 0, cy = r.y || 0, cz = r.z;
    const rot = phase + (r.rot || 0);
    for (let k = 0; k < nRibs; k++) {
      const th = rot + k * step;
      const angs = [th - ridgeHalf * step, th + ridgeHalf * step, th + 0.5 * step];
      const rads = [r.r, r.r, r.r * valleyMul];
      for (let j = 0; j < 3; j++) {
        const rr = rads[j] * (1 + jitter * (rng() * 2 - 1));
        const x = cx + Math.cos(angs[j]) * rr;
        const y = cy + Math.sin(angs[j]) * rr;
        const z = cz + (j === 2 ? -Math.abs(r.zj || 0) * rng() : 0) + (r.dz ? (rng() * 2 - 1) * r.dz : 0);
        pts.push(g.v.push([x, y, z]) - 1);
      }
    }
    layers.push(pts);
    ringData.push(r);
  }
  for (let i = 0; i < layers.length - 1; i++) {
    const L = layers[i], U = layers[i + 1];
    for (let k = 0; k < nRibs; k++) {
      const k2 = (k + 1) % nRibs;
      const La = L[k * 3], Lb = L[k * 3 + 1], Lv = L[k * 3 + 2];
      const Ua = U[k * 3], Ub = U[k * 3 + 1], Uv = U[k * 3 + 2];
      const Ln = L[k2 * 3], Un = U[k2 * 3];
      // flat rib strip
      tri(g, La, Lb, Ub, matRidge);
      tri(g, La, Ub, Ua, matRidge);
      // flank b -> valley
      tri(g, Lb, Lv, Uv, matValley);
      tri(g, Lb, Uv, Ub, matValley);
      // flank valley -> next rib a
      tri(g, Lv, Ln, Un, matValley);
      tri(g, Lv, Un, Uv, matValley);
    }
  }
  // bottom cap
  const r0 = ringData[0];
  const c0 = g.v.push([r0.x || 0, r0.y || 0, r0.z]) - 1;
  const bot = layers[0];
  for (let k = 0; k < bot.length; k++) tri(g, c0, bot[(k + 1) % bot.length], bot[k], matValley);
  // top apex
  const ap = g.v.push([opts.apex.x, opts.apex.y, opts.apex.z]) - 1;
  const top = layers[layers.length - 1];
  for (let k = 0; k < top.length; k++) tri(g, top[k], top[(k + 1) % top.length], ap, matRidge);
}

// Curved ribbed tube along a path (cactus arms).
function addRibbedTube(g, matRidge, matValley, path, radii, opts) {
  const nRibs = opts.nRibs || 6;
  const step = Math.PI * 2 / nRibs;
  const ridgeHalf = opts.ridgeHalf === undefined ? 0.24 : opts.ridgeHalf;
  const valleyMul = opts.valleyMul === undefined ? 0.84 : opts.valleyMul;
  const jitter = opts.jitter === undefined ? 0.025 : opts.jitter;
  const rng = mulberry32(opts.seed || 1);
  const phase = opts.phase || 0;
  const n = path.length;
  const tangents = [];
  for (let i = 0; i < n; i++) {
    const p0 = path[Math.max(0, i - 1)], p1 = path[Math.min(n - 1, i + 1)];
    tangents.push(norm(sub(p1, p0)));
  }
  const layers = [];
  for (let i = 0; i < n; i++) {
    const axis = tangents[i];
    const ref = Math.abs(axis[1]) > 0.85 ? [0, 0, 1] : [0, 1, 0];
    const u = norm(cross(axis, ref));
    const v = cross(axis, u);
    const c = path[i];
    const rBase = radii[i] * (1 + jitter * (rng() * 2 - 1));
    const row = [];
    for (let k = 0; k < nRibs; k++) {
      const th = phase + k * step;
      const angs = [th - ridgeHalf * step, th + ridgeHalf * step, th + 0.5 * step];
      const rads = [rBase, rBase, rBase * valleyMul];
      for (let j = 0; j < 3; j++) {
        const ca = Math.cos(angs[j]), sa = Math.sin(angs[j]);
        const rr = rads[j];
        const pt = [
          c[0] + (u[0] * ca + v[0] * sa) * rr,
          c[1] + (u[1] * ca + v[1] * sa) * rr,
          c[2] + (u[2] * ca + v[2] * sa) * rr,
        ];
        row.push(g.v.push(pt) - 1);
      }
    }
    layers.push(row);
  }
  for (let i = 0; i < layers.length - 1; i++) {
    const L = layers[i], U = layers[i + 1];
    for (let k = 0; k < nRibs; k++) {
      const k2 = (k + 1) % nRibs;
      const La = L[k * 3], Lb = L[k * 3 + 1], Lv = L[k * 3 + 2];
      const Ua = U[k * 3], Ub = U[k * 3 + 1], Uv = U[k * 3 + 2];
      const Ln = L[k2 * 3], Un = U[k2 * 3];
      tri(g, La, Lb, Ub, matRidge);
      tri(g, La, Ub, Ua, matRidge);
      tri(g, Lb, Lv, Uv, matValley);
      tri(g, Lb, Uv, Ub, matValley);
      tri(g, Lv, Ln, Un, matValley);
      tri(g, Lv, Un, Uv, matValley);
    }
  }
  // bottom cap (inside trunk)
  const c0 = g.v.push(path[0]) - 1;
  const bot = layers[0];
  for (let k = 0; k < bot.length; k++) tri(g, c0, bot[(k + 1) % bot.length], bot[k], matValley);
  // rounded tip
  const tipDir = tangents[n - 1];
  const apexPt = add(path[n - 1], mul(tipDir, opts.tipExtend === undefined ? 0.014 : opts.tipExtend));
  const ap = g.v.push(apexPt) - 1;
  const top = layers[n - 1];
  for (let k = 0; k < top.length; k++) tri(g, top[k], top[(k + 1) % top.length], ap, matRidge);
}

// ---------------------------------------------------------------- evergreen bough tier + snow cap
function addBoughTier(g, mats, o) {
  const rng = mulberry32(o.seed);
  const tips = o.tips;
  const ring = [];
  const maxR = o.maxR || 0.238;
  const cx = o.cx || 0, cy = o.cy || 0;
  for (let j = 0; j < tips; j++) {
    const aTip = o.twist + (j / tips) * Math.PI * 2;
    const alt = (j % 2 === 0) ? 1.0 : (o.alt === undefined ? 0.82 : o.alt);
    const fTip = alt * (1 + o.asym * (rng() * 2 - 1));
    let rTip = Math.min(o.r * fTip, maxR);
    let tx = cx + Math.cos(aTip) * rTip;
    let ty = cy + Math.sin(aTip) * rTip;
    const rad = Math.hypot(tx, ty);
    if (rad > maxR) { tx *= maxR / rad; ty *= maxR / rad; }
    const zTip = o.zBase - o.droop * (0.45 + rng() * 0.65);
    ring.push(g.v.push([tx, ty, zTip]) - 1);
    const aNotch = aTip + Math.PI / tips;
    const fNotch = (o.notch === undefined ? 0.66 : o.notch) * (1 + o.asym * (rng() * 2 - 1));
    let rNotch = Math.min(o.r * fNotch, maxR * 0.78);
    let nx = cx + Math.cos(aNotch) * rNotch;
    let ny = cy + Math.sin(aNotch) * rNotch;
    const radN = Math.hypot(nx, ny);
    if (radN > maxR * 0.80) { const k = maxR * 0.80 / radN; nx *= k; ny *= k; }
    const zNotch = o.zBase + o.notchLift * (0.45 + rng() * 0.55);
    ring.push(g.v.push([nx, ny, zNotch]) - 1);
  }
  const ap = g.v.push([cx + (o.apexDX || 0), cy + (o.apexDY || 0), o.apexZ]) - 1;
  const cb = g.v.push([cx, cy, o.zBase + 0.012]) - 1;
  for (let k = 0; k < ring.length; k++) {
    const k2 = (k + 1) % ring.length;
    // top faces frosty green, underside deep green
    const topMat = (k % 2 === 0) ? mats.pineTop : mats.pineTop2;
    tri(g, ring[k], ring[k2], ap, topMat);
    tri(g, cb, ring[k2], ring[k], mats.pineDeep);
  }
}

// Thick sculpted cool snowdrift draped over a bough tier.
function addSnowCap(g, mats, o) {
  const rng = mulberry32(o.seed);
  const n = 12;
  const R = o.R;
  const zB = o.zBase;
  const snowH = o.snowH;
  const cx = o.cx || 0, cy = o.cy || 0;
  const makeLobeRing = (radius, z, rot, radVar, zVar) => {
    const pts = [];
    for (let k = 0; k < n; k++) {
      const ang = rot + (k / n) * Math.PI * 2;
      const rr = radius * (1 + radVar * (rng() * 2 - 1));
      const zz = z + zVar * (rng() * 2 - 1);
      pts.push(g.v.push([cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr, zz]) - 1);
    }
    return pts;
  };
  const skirt = makeLobeRing(R * 0.95, zB - snowH * 0.46, 0.0, 0.11, 0.004);
  const rim = makeLobeRing(R * 0.82, zB + snowH * 0.40, 0.11, 0.13, 0.005);
  const mid = makeLobeRing(R * 0.56, zB + snowH * 0.72, 0.23, 0.12, 0.004);
  const inner = makeLobeRing(R * 0.28, zB + snowH * 0.90, 0.36, 0.10, 0.003);
  const apPt = [cx + (o.apexDx || 0), cy + (o.apexDy || 0), zB + snowH + snowH * 0.03 * (rng() * 2 - 1)];
  const ap = g.v.push(apPt) - 1;
  const band = (A, B, mat) => {
    for (let k = 0; k < n; k++) {
      const k2 = (k + 1) % n;
      tri(g, A[k], A[k2], B[k2], mat);
      tri(g, A[k], B[k2], B[k], mat);
    }
  };
  band(skirt, rim, mats.snowShadow);
  band(rim, mid, mats.snow);
  band(mid, inner, mats.snow);
  for (let k = 0; k < n; k++) {
    tri(g, inner[k], inner[(k + 1) % n], ap, mats.snow);
  }
  // sculpted snow drift lump resting on the slope
  if (o.drift) {
    const d = o.drift;
    addBlob(g, mats.snow, cx + d.dx, cy + d.dy, d.z, d.rx, d.ry, d.rz, {
      sub: 0, jitter: 0.14, seed: o.seed + 77, rotZ: d.rot || 0, minZ: -1,
    });
  }
}

// Sharp hexagonal glacier ice crystal spire.
function addCrystalSpire(g, mats, o) {
  const rng = mulberry32(o.seed);
  const axis = norm(o.dir);
  const ref = Math.abs(axis[2]) > 0.86 ? [1, 0, 0] : [0, 0, 1];
  const u = norm(cross(axis, ref));
  const v = cross(axis, u); // u x v = axis
  const ts = [0.0, 0.26, 0.68, 0.84];
  const rs = [0.70, 0.92, 1.0, 0.70];
  const rots = [0.0, 0.03, 0.07, 0.11];
  const rings = [];
  for (let i = 0; i < ts.length; i++) {
    const c = add(o.base, mul(axis, o.L * ts[i]));
    const row = [];
    for (let k = 0; k < 6; k++) {
      const ang = (o.phase || 0) + rots[i] + (k / 6) * Math.PI * 2;
      const rr = o.R * rs[i] * (1 + 0.035 * (rng() * 2 - 1));
      const ca = Math.cos(ang), sa = Math.sin(ang);
      const pt = [
        c[0] + (u[0] * ca + v[0] * sa) * rr,
        c[1] + (u[1] * ca + v[1] * sa) * rr,
        c[2] + (u[2] * ca + v[2] * sa) * rr,
      ];
      row.push(g.v.push(pt) - 1);
    }
    rings.push(row);
  }
  const apex = g.v.push(add(o.base, mul(axis, o.L))) - 1;
  const parity = o.parity || 0;
  for (let i = 0; i < rings.length - 1; i++) {
    const A = rings[i], B = rings[i + 1];
    for (let k = 0; k < 6; k++) {
      const k2 = (k + 1) % 6;
      const colMat = (((k + parity) % 2) === 0) ? mats.iceAzure : mats.iceDeep;
      tri(g, A[k], A[k2], B[k2], colMat);
      tri(g, A[k], B[k2], B[k], colMat);
    }
  }
  const top = rings[rings.length - 1];
  for (let k = 0; k < 6; k++) {
    const k2 = (k + 1) % 6;
    const tipMat = (((k + parity) % 2) === 0) ? mats.iceFrost : mats.iceAzure;
    tri(g, top[k], top[k2], apex, tipMat);
  }
  // base cap (embedded inside rock)
  const c0 = g.v.push(o.base) - 1;
  const bot = rings[0];
  for (let k = 0; k < 6; k++) tri(g, c0, bot[(k + 1) % 6], bot[k], mats.iceDeep);
}

// ---------------------------------------------------------------- scene / materials
function clearScene() {
  for (const ob of Array.from(D.objects)) {
    for (const coll of Array.from(ob.users_collection)) coll.objects.unlink(ob);
    D.objects.remove(ob);
  }
  for (const coll of ['meshes', 'materials', 'lights', 'cameras', 'images', 'worlds']) {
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
  // cold slate ground disc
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

function inspectGeo(ob) {
  const me = ob.data;
  let minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9, minZ = 1e9, maxZ = -1e9, maxR = 0;
  for (const v of me.vertices) {
    const x = v.co[0], y = v.co[1], z = v.co[2];
    minX = Math.min(minX, x); maxX = Math.max(maxX, x);
    minY = Math.min(minY, y); maxY = Math.max(maxY, y);
    minZ = Math.min(minZ, z); maxZ = Math.max(maxZ, z);
    maxR = Math.max(maxR, Math.hypot(x, y));
  }
  me.calc_loop_triangles();
  return {
    verts: me.vertices.length,
    tris: me.loop_triangles.length,
    materials: me.materials.length,
    min: [+minX.toFixed(3), +minY.toFixed(3), +minZ.toFixed(3)],
    max: [+maxX.toFixed(3), +maxY.toFixed(3), +maxZ.toFixed(3)],
    maxRadius: +maxR.toFixed(3),
    height: +(maxZ - minZ).toFixed(3),
  };
}

// ---------------------------------------------------------------- prop 1: desert cactus
function buildDesertCactus() {
  const g = newGeo();
  const mats = [
    makeMaterial('Cactus_RibGreen', [0.20, 0.42, 0.24], 0.70),
    makeMaterial('Cactus_ValleyGreen', [0.115, 0.29, 0.195], 0.76),
    makeMaterial('Cactus_Blossom', [0.95, 0.72, 0.16], 0.52),
    makeMaterial('Pebble_Sandstone', [0.72, 0.60, 0.44], 0.88),
    makeMaterial('Pebble_SandWarm', [0.55, 0.44, 0.32], 0.90),
  ];
  const RIB = 0, VAL = 1, BLOOM = 2, STONE = 3, STONE2 = 4;

  // sandy sun-baked mound at base (low, flattened)
  addBlob(g, STONE2, 0, 0, 0.016, 0.105, 0.100, 0.028, {
    sub: 1, jitter: 0.09, seed: 8, minZ: 0.0, rotZ: 0.3,
  });

  // ribbed saguaro trunk
  addRibbedColumn(g, RIB, VAL, {
    nRibs: 8, seed: 11, jitter: 0.022, ridgeHalf: 0.24, valleyMul: 0.82,
    rings: [
      { x: 0.000, y: 0.000, z: 0.000, r: 0.075, zj: 0 },
      { x: 0.003, y: 0.000, z: 0.045, r: 0.072 },
      { x: -0.002, y: 0.002, z: 0.150, r: 0.067 },
      { x: 0.002, y: 0.001, z: 0.260, r: 0.062 },
      { x: 0.000, y: -0.002, z: 0.360, r: 0.056 },
      { x: -0.002, y: -0.001, z: 0.432, r: 0.047 },
      { x: 0.000, y: 0.000, z: 0.456, r: 0.034 },
    ],
    apex: { x: 0.0, y: 0.0, z: 0.470 },
  });

  // arm 1: lower left, sweeps out then curves up
  addRibbedTube(g, RIB, VAL,
    [
      [-0.020, 0.004, 0.205],
      [-0.082, 0.014, 0.204],
      [-0.131, 0.024, 0.220],
      [-0.153, 0.030, 0.263],
      [-0.158, 0.032, 0.316],
      [-0.156, 0.033, 0.350],
    ],
    [0.036, 0.036, 0.034, 0.032, 0.030, 0.023],
    { nRibs: 6, seed: 21, phase: 0.2, tipExtend: 0.014 }
  );

  // arm 2: higher right, taller asymmetric curve
  addRibbedTube(g, RIB, VAL,
    [
      [0.022, -0.006, 0.275],
      [0.080, -0.022, 0.280],
      [0.121, -0.034, 0.300],
      [0.139, -0.040, 0.344],
      [0.144, -0.042, 0.394],
      [0.142, -0.042, 0.426],
    ],
    [0.033, 0.033, 0.031, 0.029, 0.027, 0.020],
    { nRibs: 6, seed: 27, phase: 0.55, tipExtend: 0.014 }
  );

  // warm-yellow blossom bud on top
  addBlob(g, BLOOM, 0, 0, 0.489, 0.020, 0.020, 0.023, {
    sub: 0, jitter: 0.10, seed: 41, minZ: -1,
  });
  for (let k = 0; k < 6; k++) {
    const a = (k / 6) * Math.PI * 2 + 0.35;
    const rIn = 0.007, rOut = 0.033 + (k % 2 === 0 ? 0.004 : 0.0);
    const p0 = [Math.cos(a) * rIn, Math.sin(a) * rIn, 0.478];
    const p1 = [Math.cos(a) * rOut, Math.sin(a) * rOut, 0.492 + (k % 2 === 0 ? 0.014 : 0.008)];
    addSpike(g, BLOOM, p0, p1, 0.011, 0.013, 4, 50 + k, 0.08, 0.4 + k * 0.3);
  }

  // 3 sun-bleached sandstone pebbles around base
  addBlob(g, STONE, 0.096, -0.052, 0.024, 0.050, 0.041, 0.030, {
    sub: 0, jitter: 0.16, seed: 61, rotZ: 0.4, minZ: 0.0,
  });
  addBlob(g, STONE2, -0.086, 0.066, 0.028, 0.056, 0.044, 0.034, {
    sub: 0, jitter: 0.15, seed: 62, rotZ: 1.1, minZ: 0.0,
  });
  addBlob(g, STONE, 0.018, 0.104, 0.018, 0.036, 0.032, 0.022, {
    sub: 0, jitter: 0.17, seed: 63, rotZ: 2.0, minZ: 0.0,
  });

  return {
    name: 'prop_desert_cactus', g, mats,
    limits: { maxR: 0.22, tris: 1500, mats: 5, heightMin: 0.48, heightMax: 0.56 },
  };
}

// ---------------------------------------------------------------- prop 2: snow pine
function buildSnowPine() {
  const g = newGeo();
  const mats = [
    makeMaterial('Pine_BarkFrost', [0.25, 0.19, 0.14], 0.86),
    makeMaterial('Pine_DeepGreen', [0.095, 0.21, 0.155], 0.80),
    makeMaterial('Pine_FrostGreen', [0.15, 0.31, 0.225], 0.76),
    makeMaterial('Snow_Cool', [0.78, 0.84, 0.90], 0.78),
    makeMaterial('Snow_Shadow', [0.58, 0.69, 0.83], 0.82),
  ];
  const BARK = 0, DEEP = 1, TOP = 2, SNOW = 3, SHADOW = 4;
  const tierMats = { pineDeep: DEEP, pineTop: TOP, pineTop2: 2, snow: SNOW, snowShadow: SHADOW };

  // gnarled frost trunk (slight S-bend, flared base)
  addLathe(g, BARK, {
    n: 8, jitter: 0.075, seed: 31, zj: 0.002, phase: 0.25,
    rings: [
      { x: -0.006, y: 0.004, z: 0.000, r: 0.062, zj: 0 },
      { x: -0.004, y: 0.003, z: 0.052, r: 0.047 },
      { x: 0.002, y: 0.000, z: 0.130, r: 0.040 },
      { x: 0.007, y: -0.003, z: 0.215, r: 0.036 },
      { x: 0.010, y: 0.001, z: 0.315, r: 0.032 },
      { x: 0.005, y: 0.004, z: 0.420, r: 0.027 },
      { x: 0.003, y: 0.004, z: 0.510, r: 0.022 },
    ],
    apex: { x: 0.002, y: 0.004, z: 0.630 },
  });

  // flared gnarled roots clawing into the snow
  const roots = [
    { a: 0.32, rMid: 0.082, rTip: 0.136, z1: 0.032, z2: 0.004, seed: 71 },
    { a: 1.58, rMid: 0.075, rTip: 0.122, z1: 0.030, z2: 0.003, seed: 72 },
    { a: 2.82, rMid: 0.088, rTip: 0.148, z1: 0.036, z2: 0.004, seed: 73 },
    { a: 4.05, rMid: 0.078, rTip: 0.130, z1: 0.030, z2: 0.003, seed: 74 },
    { a: 5.25, rMid: 0.084, rTip: 0.140, z1: 0.034, z2: 0.004, seed: 75 },
  ];
  for (const rt of roots) {
    const ca = Math.cos(rt.a), sa = Math.sin(rt.a);
    const p0 = [ca * 0.030 - 0.004, sa * 0.030 + 0.002, 0.058];
    const pm = [ca * rt.rMid, sa * rt.rMid, rt.z1];
    const pt = [ca * rt.rTip, sa * rt.rTip, rt.z2];
    addSpike(g, BARK, p0, pm, 0.030, 0.021, 5, rt.seed, 0.10, rt.a);
    addSpike(g, BARK, pm, pt, 0.022, 0.012, 5, rt.seed + 10, 0.10, rt.a + 0.3);
  }

  // low snow patches around roots
  addBlob(g, SHADOW, 0.070, -0.058, 0.016, 0.052, 0.044, 0.024, {
    sub: 0, jitter: 0.14, seed: 81, rotZ: 0.5, minZ: 0.0,
  });
  addBlob(g, SNOW, -0.072, 0.056, 0.018, 0.048, 0.040, 0.026, {
    sub: 0, jitter: 0.14, seed: 82, rotZ: 1.4, minZ: 0.0,
  });

  // 4 notched evergreen bough tiers (bottom to top) — snow caps sit inside
  // the notched green skirts so each star-shaped evergreen tier reads clearly.
  const tiers = [
    { zBase: 0.195, r: 0.238, tips: 8, twist: 0.20, alt: 0.78, notch: 0.60, droop: 0.052, notchLift: 0.020, asym: 0.08, apexZ: 0.247, cx: 0.004, cy: -0.002, snowH: 0.070, snowR: 0.70, seed: 101 },
    { zBase: 0.325, r: 0.205, tips: 8, twist: 0.58, alt: 0.79, notch: 0.61, droop: 0.046, notchLift: 0.018, asym: 0.08, apexZ: 0.374, cx: 0.006, cy: -0.001, snowH: 0.066, snowR: 0.70, seed: 121 },
    { zBase: 0.450, r: 0.166, tips: 7, twist: 0.94, alt: 0.80, notch: 0.62, droop: 0.038, notchLift: 0.016, asym: 0.08, apexZ: 0.494, cx: 0.004, cy: 0.002, snowH: 0.062, snowR: 0.70, seed: 141 },
    { zBase: 0.568, r: 0.118, tips: 6, twist: 1.30, alt: 0.82, notch: 0.64, droop: 0.032, notchLift: 0.014, asym: 0.07, apexZ: 0.666, cx: 0.002, cy: 0.002, snowH: 0.192, snowR: 0.74, seed: 161 },
  ];
  tiers.forEach((t, ti) => {
    addBoughTier(g, tierMats, {
      zBase: t.zBase, r: t.r, tips: t.tips, twist: t.twist, alt: t.alt,
      notch: t.notch, droop: t.droop, notchLift: t.notchLift, asym: t.asym,
      apexZ: t.apexZ, cx: t.cx, cy: t.cy, seed: t.seed, maxR: 0.238,
    });
    const dxs = [0.032, -0.035, 0.024, -0.020][ti];
    const dys = [-0.020, 0.026, -0.018, 0.016][ti];
    addSnowCap(g, tierMats, {
      R: t.r * t.snowR, zBase: t.zBase, snowH: t.snowH, cx: t.cx, cy: t.cy,
      seed: t.seed + 200, apexDx: [0.004, -0.005, 0.003, 0.0][ti],
      apexDy: [-0.003, 0.004, -0.002, 0.0][ti],
      drift: {
        dx: dxs * (t.r / 0.238), dy: dys * (t.r / 0.238),
        z: t.zBase + t.snowH * 0.80,
        rx: 0.050 * (t.r / 0.238), ry: 0.042 * (t.r / 0.238), rz: 0.024 * (t.r / 0.238),
        rot: 0.4 + ti * 0.6,
      },
    });
  });

  return {
    name: 'prop_snow_pine', g, mats,
    limits: { maxR: 0.24, tris: 1500, mats: 5, heightMin: 0.70, heightMax: 0.82 },
  };
}

// ---------------------------------------------------------------- prop 3: ice crystal cluster
function buildIceCrystal() {
  const g = newGeo();
  const mats = [
    makeMaterial('Ice_Azure', [0.45, 0.78, 0.94], 0.18, {
      emission: [0.45, 0.78, 0.94], strength: 0.35,
    }),
    makeMaterial('Ice_Deep', [0.24, 0.52, 0.80], 0.22, {
      emission: [0.30, 0.62, 0.90], strength: 0.30,
    }),
    makeMaterial('Ice_FrostBright', [0.68, 0.89, 0.97], 0.20, {
      emission: [0.60, 0.85, 0.96], strength: 0.35,
    }),
    makeMaterial('Rock_Frost', [0.27, 0.31, 0.36], 0.86),
    makeMaterial('Rock_Rime', [0.52, 0.60, 0.66], 0.82),
  ];
  const m = {
    iceAzure: 0, iceDeep: 1, iceFrost: 2, rock: 3, rime: 4,
  };

  // frosted faceted rock base
  addBlob(g, m.rock, -0.022, 0.008, 0.040, 0.098, 0.088, 0.052, {
    sub: 1, jitter: 0.16, seed: 211, rotZ: 0.3, minZ: 0.0,
  });
  addBlob(g, m.rock, 0.064, -0.024, 0.030, 0.067, 0.059, 0.038, {
    sub: 1, jitter: 0.17, seed: 212, rotZ: 1.2, minZ: 0.0,
  });
  addBlob(g, m.rock, -0.054, -0.049, 0.026, 0.058, 0.052, 0.034, {
    sub: 1, jitter: 0.18, seed: 213, rotZ: 2.1, minZ: 0.0,
  });

  // rime / snow plates draped on rock shelves
  addBlob(g, m.rime, -0.052, 0.062, 0.034, 0.049, 0.040, 0.020, {
    sub: 0, jitter: 0.15, seed: 221, rotZ: 0.8, minZ: 0.0,
  });
  addBlob(g, m.rime, 0.086, 0.024, 0.028, 0.040, 0.036, 0.018, {
    sub: 0, jitter: 0.16, seed: 222, rotZ: 2.2, minZ: 0.0,
  });
  addBlob(g, m.rime, 0.012, 0.086, 0.022, 0.042, 0.034, 0.016, {
    sub: 0, jitter: 0.15, seed: 223, rotZ: 0.2, minZ: 0.0,
  });
  addBlob(g, m.rime, 0.068, -0.056, 0.016, 0.034, 0.030, 0.014, {
    sub: 0, jitter: 0.16, seed: 224, rotZ: 1.5, minZ: 0.0,
  });

  // 5 sharp hexagonal glacier crystal spires angled outward
  const spires = [
    { base: [-0.005, 0.006, 0.022], dir: [0.06, -0.04, 1.0], L: 0.460, R: 0.056, phase: 0.0, parity: 0, seed: 301 },
    { base: [0.030, -0.024, 0.020], dir: [0.38, -0.18, 0.90], L: 0.275, R: 0.038, phase: 0.45, parity: 1, seed: 302 },
    { base: [-0.040, 0.030, 0.020], dir: [-0.40, 0.20, 0.89], L: 0.265, R: 0.040, phase: 0.85, parity: 0, seed: 303 },
    { base: [-0.046, -0.024, 0.018], dir: [-0.48, -0.24, 0.84], L: 0.205, R: 0.032, phase: 1.15, parity: 1, seed: 304 },
    { base: [0.028, 0.044, 0.018], dir: [0.29, 0.44, 0.85], L: 0.205, R: 0.030, phase: 1.55, parity: 0, seed: 305 },
  ];
  for (const sp of spires) addCrystalSpire(g, m, sp);

  return {
    name: 'prop_ice_crystal', g, mats,
    limits: { maxR: 0.22, tris: 1500, mats: 5, heightMin: 0.44, heightMax: 0.52 },
  };
}

// ---------------------------------------------------------------- render + export loop
const VIEW_SETS = {
  prop_desert_cactus: [
    { label: 'Hero 3/4', location: [0.72, -0.95, 0.68], target: [0, 0, 0.25], lens: 55 },
    { label: 'Front', location: [0, -1.45, 0.46], target: [0, 0, 0.25], lens: 55 },
    { label: 'Rear', location: [0, 1.45, 0.52], target: [0, 0, 0.25], lens: 55 },
    { label: 'Tactical Top', location: [0, -0.26, 1.55], target: [0, 0, 0.14], lens: 55 },
  ],
  prop_snow_pine: [
    { label: 'Hero 3/4', location: [1.05, -1.32, 1.00], target: [0, 0, 0.35], lens: 55 },
    { label: 'Front', location: [0, -1.95, 0.58], target: [0, 0, 0.35], lens: 55 },
    { label: 'Rear', location: [0, 1.95, 0.70], target: [0, 0, 0.35], lens: 55 },
    { label: 'Tactical Top', location: [0, -0.34, 2.10], target: [0, 0, 0.20], lens: 55 },
  ],
  prop_ice_crystal: [
    { label: 'Hero 3/4', location: [0.70, -0.92, 0.62], target: [0, 0, 0.22], lens: 55 },
    { label: 'Front', location: [0, -1.35, 0.44], target: [0, 0, 0.22], lens: 55 },
    { label: 'Rear', location: [0, 1.35, 0.52], target: [0, 0, 0.22], lens: 55 },
    { label: 'Tactical Top', location: [0, -0.26, 1.45], target: [0, 0, 0.13], lens: 55 },
  ],
};

function validateProp(built, stats) {
  const lim = built.limits;
  if (stats.tris > lim.tris) throw new Error(`${built.name}: tri budget exceeded (${stats.tris} > ${lim.tris})`);
  if (stats.materials > lim.mats) throw new Error(`${built.name}: material budget exceeded (${stats.materials} > ${lim.mats})`);
  if (stats.maxRadius > lim.maxR + 1e-4) throw new Error(`${built.name}: maxRadius exceeded (${stats.maxRadius} > ${lim.maxR})`);
  if (Math.abs(stats.min[2]) > 0.002) throw new Error(`${built.name}: base not grounded at Z=0 (minZ=${stats.min[2]})`);
  if (stats.height < lim.heightMin || stats.height > lim.heightMax) {
    throw new Error(`${built.name}: height ${stats.height} out of range [${lim.heightMin}, ${lim.heightMax}]`);
  }
}

async function processProp(built, outReport) {
  const ob = makeProp(built.name, built.g, built.mats);
  const stats = inspectGeo(ob);
  validateProp(built, stats);
  const ex = await ba.asset.export({
    path: OUT_DIR + '/' + built.name + '.glb',
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });

  const stage = setupWorldAndStage();
  const sheetPath = QA_DIR + '/sheet_' + built.name + '.png';
  const cs = await ba.render.contact_sheet({
    path: sheetPath,
    views: VIEW_SETS[built.name],
    cols: 2,
    tile_width: 640,
    tile_height: 640,
    preset: 'scene',
  });
  removeStage(stage);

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

clearScene();
const report = [];
await processProp(buildDesertCactus(), report);
await processProp(buildSnowPine(), report);
await processProp(buildIceCrystal(), report);

return { report };
