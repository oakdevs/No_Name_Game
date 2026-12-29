import { Matrix, Vector } from 'mathutils';

// Renders the "cloaks" icon group: bulwark_cloak, desert_cloak, shadow_cloak, windstep_boots
// Reproduce with:
//   export BAKU_RUNTIME_DIR=/tmp/baku
//   ~/.local/bin/ba --session ds-baku-ic-cloaks script --timeout_ms 600000 \
//     --root <repo> tools/baku/render_icons_cloaks.js

const D = bpy.data;
const C = bpy.context;

const ICON_DIR = 'assets/icons';

// ---------------------------------------------------------------------------
// Scene / material helpers (mirrors tools/baku/render_item_icons.js)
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
// Extra sculpted-cloth / accessory helpers
// ---------------------------------------------------------------------------

function rowsOffset(rows, dr, dz) {
  const out = [];
  for (let i = 0; i < rows.length; i++) {
    const r = rows[i];
    out.push({
      t: r.t,
      z: r.z + (dz || 0),
      rx: r.rx + (dr || 0),
      ry: r.ry + (dr || 0),
      cx: r.cx || 0,
      cy: r.cy || 0,
      foldW: r.foldW,
      tiltX: r.tiltX || 0,
      gap: r.gap
    });
  }
  return out;
}

function foldWob(th, t, folds, foldPhase) {
  return Math.sin(folds * th + foldPhase + t * 1.3) + 0.35 * Math.sin((folds * 2 + 1) * th + foldPhase * 1.7 + t * 0.8);
}

function rowRadius(row, th, t, spec, dr) {
  const folds = spec.folds !== undefined ? spec.folds : 6;
  const foldAmp = spec.foldAmp !== undefined ? spec.foldAmp : 0.06;
  const foldPhase = spec.foldPhase || 0;
  const foldPow = spec.foldPow !== undefined ? spec.foldPow : 1.0;
  const fw = row.foldW !== undefined ? row.foldW : Math.pow(t, foldPow);
  const rr = 1 + foldAmp * fw * foldWob(th, t, folds, foldPhase);
  return { rx: row.rx * rr + (dr || 0), ry: row.ry * rr + (dr || 0) };
}

// Sculpted thick cloth shell. rows = [{z, rx, ry, cx, cy, foldW, tiltX, t}] top to bottom.
// Partial arc when theta1-theta0 < 2*PI (gap at front -Y when centered around -PI/2).
// frontOpen: true -> per-row `gap` (radians, half-opening around -Y) creates arch-shaped cowl openings.
function makeClothShell(name, spec, mat, smooth) {
  const rows = spec.rows;
  const R = rows.length;
  const frontOpen = spec.frontOpen === true;
  const t0 = spec.theta0 !== undefined ? spec.theta0 : 0;
  const t1 = spec.theta1 !== undefined ? spec.theta1 : 2 * Math.PI;
  const closed = !frontOpen && (spec.theta1 === undefined || Math.abs(t1 - t0 - 2 * Math.PI) < 1e-3);
  const S = spec.steps || 36;
  const N = closed ? S : S + 1;
  const thick = spec.thickness !== undefined ? spec.thickness : 0.05;
  const hemWave = spec.hemWave || 0;
  const hemFreq = spec.hemFreq || 1;
  const hemPhase = spec.hemPhase || 0;
  const outer = [];
  const inner = [];
  const rowRads = [];
  for (let j = 0; j < R; j++) {
    const row = rows[j];
    const t = row.t !== undefined ? row.t : j / (R - 1);
    const cx = row.cx || 0;
    const cy = row.cy || 0;
    let thStart = t0;
    let thEnd = t1;
    let nPts = N;
    let denom = S;
    if (frontOpen) {
      const gap = row.gap || 0;
      thStart = -Math.PI / 2 + gap;
      thEnd = -Math.PI / 2 + 2 * Math.PI - gap;
      nPts = S + 1;
      denom = S;
    } else if (closed) {
      nPts = S;
      denom = S;
      thEnd = thStart + 2 * Math.PI;
    } else {
      nPts = S + 1;
      denom = S;
    }
    rowRads.push(nPts);
    for (let i = 0; i < nPts; i++) {
      const th = thStart + ((thEnd - thStart) * i) / denom;
      const rad = rowRadius(row, th, t, spec, 0);
      const rx = rad.rx;
      const ry = rad.ry;
      const z = row.z + hemWave * Math.pow(t, 2.0) * Math.sin(hemFreq * th + hemPhase) + (row.tiltX || 0) * Math.cos(th);
      outer.push([cx + Math.cos(th) * rx, cy + Math.sin(th) * ry, z]);
      const irx = Math.max(0.012, rx - thick);
      const iry = Math.max(0.012, ry - thick);
      inner.push([cx + Math.cos(th) * irx, cy + Math.sin(th) * iry, z]);
    }
  }
  const faces = [];
  const offs = [];
  let acc = 0;
  for (let j = 0; j < R; j++) { offs.push(acc); acc += rowRads[j]; }
  const total = acc;
  const verts2 = outer.concat(inner);
  for (let j = 0; j < R - 1; j++) {
    const nA = rowRads[j];
    const nB = rowRads[j + 1];
    const segs = closed ? nA : nA - 1;
    for (let i = 0; i < segs; i++) {
      const iA0 = offs[j] + i;
      const iA1 = offs[j] + (closed ? (i + 1) % nA : i + 1);
      const iB0 = offs[j + 1] + (closed ? i % nB : i);
      const iB1 = offs[j + 1] + (closed ? (i + 1) % nB : i + 1);
      faces.push([iA0, iA1, iB1, iB0]);
      faces.push([total + iA0, total + iB0, total + iB1, total + iA1]);
    }
  }
  // bottom & top rims
  const jb = R - 1;
  const nBot = rowRads[jb];
  const segsBot = closed ? nBot : nBot - 1;
  for (let i = 0; i < segsBot; i++) {
    const b0 = offs[jb] + i;
    const b1 = offs[jb] + (closed ? (i + 1) % nBot : i + 1);
    faces.push([b0, total + b0, total + b1, b1]);
    const t0i = offs[0] + (closed ? i % rowRads[0] : i);
    const t1i = offs[0] + (closed ? (i + 1) % rowRads[0] : i + 1);
    faces.push([t0i, t1i, total + t1i, total + t0i]);
  }
  // side edges for open rows
  if (!closed) {
    for (let j = 0; j < R - 1; j++) {
      const nA = rowRads[j];
      const nB = rowRads[j + 1];
      const a0 = offs[j];
      const b0 = offs[j + 1];
      faces.push([a0, b0, total + b0, total + a0]);
      const a1 = offs[j] + nA - 1;
      const b1 = offs[j + 1] + nB - 1;
      faces.push([a1, total + a1, total + b1, b1]);
    }
  }
  return makeMeshObj(name, verts2, faces, mat, smooth || false);
}

// Colored rolled trim ribbon following a hood/cowl arch opening edge.
function makeHoodTrim(name, rows, spec, side, widthRad, dr, thick, mat, smooth) {
  const active = [];
  for (let j = 0; j < rows.length; j++) {
    const row = rows[j];
    const gap = row.gap || 0;
    if (gap < 0.07) continue;
    active.push({ row: row, t: row.t !== undefined ? row.t : j / (rows.length - 1), gap: gap });
  }
  if (active.length < 2) return null;
  const outer = [];
  const inner = [];
  for (let j = 0; j < active.length; j++) {
    const item = active[j];
    const row = item.row;
    const t = item.t;
    const cx = row.cx || 0;
    const cy = row.cy || 0;
    const w = widthRad * Math.min(1.0, item.gap / 0.24);
    const edge = side > 0 ? -Math.PI / 2 + item.gap : -Math.PI / 2 + 2 * Math.PI - item.gap;
    for (let c = 0; c < 2; c++) {
      const th = edge + side * w * c;
      const rad = rowRadius(row, th, t, spec, dr);
      outer.push([cx + Math.cos(th) * rad.rx, cy + Math.sin(th) * rad.ry, row.z]);
      const irx = Math.max(0.012, rad.rx - thick);
      const iry = Math.max(0.012, rad.ry - thick);
      inner.push([cx + Math.cos(th) * irx, cy + Math.sin(th) * iry, row.z]);
    }
  }
  const A = active.length;
  const verts = outer.concat(inner);
  const total = A * 2;
  const faces = [];
  for (let j = 0; j < A - 1; j++) {
    const a0 = j * 2;
    const a1 = j * 2 + 1;
    const b0 = (j + 1) * 2;
    const b1 = (j + 1) * 2 + 1;
    faces.push([a0, a1, b1, b0]);
    faces.push([total + a0, total + b0, total + b1, total + a1]);
    faces.push([a0, b0, total + b0, total + a0]);
    faces.push([a1, total + a1, total + b1, b1]);
  }
  faces.push([0, 1, total + 1, total + 0]);
  const e = (A - 1) * 2;
  faces.push([e, total + e, total + e + 1, e + 1]);
  return makeMeshObj(name, verts, faces, mat, smooth !== undefined ? smooth : true);
}

// Beveled heater shield plate in local XZ plane, front pointing -Y.
function makeShieldPlate(name, w, h, thick, bevel, mat) {
  const outline = [
    [0.00, 0.50], [0.20, 0.485], [0.36, 0.44], [0.46, 0.36], [0.50, 0.22],
    [0.50, 0.02], [0.455, -0.16], [0.36, -0.32], [0.21, -0.44], [0.00, -0.50],
    [-0.21, -0.44], [-0.36, -0.32], [-0.455, -0.16], [-0.50, 0.02], [-0.50, 0.22],
    [-0.46, 0.36], [-0.36, 0.44], [-0.20, 0.485]
  ];
  const n = outline.length;
  const verts = [];
  for (let i = 0; i < n; i++) verts.push([outline[i][0] * w, thick * 0.5, outline[i][1] * h]);
  for (let i = 0; i < n; i++) verts.push([outline[i][0] * w, -thick * 0.5, outline[i][1] * h]);
  for (let i = 0; i < n; i++) verts.push([outline[i][0] * w * 0.80, -thick * 0.5 - bevel, outline[i][1] * h * 0.80]);
  const cIdx = verts.length;
  verts.push([0, -thick * 0.5 - bevel - 0.008, 0]);
  const faces = [];
  for (let i = 0; i < n; i++) {
    const i2 = (i + 1) % n;
    faces.push([i, i2, n + i2, n + i]);
    faces.push([n + i, n + i2, 2 * n + i2, 2 * n + i]);
    faces.push([2 * n + i, 2 * n + i2, cIdx]);
    faces.push([i, cIdx, i2]);
  }
  return makeMeshObj(name, verts, faces, mat, false);
}

// Lofted boot-shaped solid along X. stations = [{x, w, zBot, zTop}].
function makeFootLoft(name, stations, mat, smooth) {
  const ring = [
    [0.0, 1.0], [0.70, 0.82], [1.0, 0.0], [0.70, -0.82],
    [0.0, -1.0], [-0.70, -0.82], [-1.0, 0.0], [-0.70, 0.82]
  ];
  const M = ring.length;
  const verts = [];
  for (let i = 0; i < stations.length; i++) {
    const s = stations[i];
    const zc = (s.zBot + s.zTop) * 0.5;
    const hh = (s.zTop - s.zBot) * 0.5;
    for (let k = 0; k < M; k++) {
      verts.push([s.x, ring[k][0] * s.w, zc + ring[k][1] * hh]);
    }
  }
  const faces = [];
  for (let i = 0; i < stations.length - 1; i++) {
    for (let k = 0; k < M; k++) {
      const k2 = (k + 1) % M;
      faces.push([i * M + k, i * M + k2, (i + 1) * M + k2, (i + 1) * M + k]);
    }
  }
  const last = (stations.length - 1) * M;
  const f0 = [];
  const f1 = [];
  for (let k = 0; k < M; k++) {
    f0.push(k);
    f1.push(last + (M - 1 - k));
  }
  faces.push(f0);
  faces.push(f1);
  return makeMeshObj(name, verts, faces, mat, smooth || false);
}

function makeDiamond(name, w, h, depthScale, loc, mat) {
  const ob = makeLathe(name, [[-h, 0], [0, w], [h, 0]], 4, mat, false);
  ob.location = loc;
  ob.scale = [1, depthScale, 1];
  return ob;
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
// 1. Bulwark Cloak — heavy steel-blue armored mantle
// ---------------------------------------------------------------------------

function buildBulwarkCloak() {
  const steelBlue = makeMat('BulwarkCloth', { color: [0.032, 0.098, 0.270], roughness: 0.80 });
  const steelBlueLight = makeMat('BulwarkClothLight', { color: [0.070, 0.195, 0.455], roughness: 0.66 });
  const navy = makeMat('BulwarkNavyTrim', { color: [0.008, 0.024, 0.072], roughness: 0.86 });
  const plate = makeMat('BulwarkPlate', { color: [0.125, 0.195, 0.320], metallic: 0.58, roughness: 0.44 });
  const plateDark = makeMat('BulwarkPlateDark', { color: [0.068, 0.115, 0.205], metallic: 0.58, roughness: 0.48 });
  const plateBright = makeMat('BulwarkPlateBright', { color: [0.330, 0.455, 0.620], metallic: 0.80, roughness: 0.28 });
  const silver = makeMat('BulwarkShieldSilver', { color: [0.540, 0.630, 0.740], metallic: 0.66, roughness: 0.28 });
  const gold = makeMat('BulwarkGold', { color: [0.90, 0.56, 0.11], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('BulwarkGoldBright', { color: [1.0, 0.74, 0.27], metallic: 1.0, roughness: 0.16 });
  const sapphire = makeMat('BulwarkGem', { color: [0.020, 0.170, 0.800], roughness: 0.07, coat: 0.85, emission: [0.03, 0.20, 1.0], emission_strength: 0.65 });

  const items = [];

  // draped heavy cloth mantle body with rolled collar
  const bodyRows = [
    { z: 0.68, rx: 0.54, ry: 0.40, foldW: 0.0 },
    { z: 0.57, rx: 0.44, ry: 0.34, foldW: 0.05 },
    { z: 0.42, rx: 0.66, ry: 0.43, foldW: 0.25 },
    { z: 0.18, rx: 0.84, ry: 0.51, foldW: 0.5 },
    { z: -0.30, rx: 0.90, ry: 0.56, foldW: 0.8 },
    { z: -0.78, rx: 0.95, ry: 0.60, foldW: 1.05 },
    { z: -1.10, rx: 1.01, ry: 0.64, foldW: 1.18 }
  ];
  items.push(makeClothShell('MantleBody', {
    rows: bodyRows, folds: 6, foldAmp: 0.085, steps: 34, thickness: 0.065
  }, steelBlue, false));
  // gold trim around the rolled collar
  items.push(makeClothShell('CollarTrim', {
    rows: [
      { t: 0.0, z: 0.665, rx: 0.558, ry: 0.418, foldW: 0.0 },
      { t: 0.06, z: 0.60, rx: 0.505, ry: 0.38, foldW: 0.03 }
    ],
    folds: 6, foldAmp: 0.085, steps: 34, thickness: 0.04
  }, gold, true));

  // dark navy hem band
  items.push(makeClothShell('MantleHemBand', {
    rows: [
      { t: 0.86, z: -0.94, rx: 1.005, ry: 0.648, foldW: 1.1 },
      { t: 1.0, z: -1.16, rx: 1.055, ry: 0.688, foldW: 1.22 }
    ],
    folds: 6, foldAmp: 0.085, steps: 34, thickness: 0.055
  }, navy, false));

  // thin gold hem cord above the dark band
  items.push(makeClothShell('MantleHemCord', {
    rows: [
      { t: 0.80, z: -0.875, rx: 0.972, ry: 0.628, foldW: 1.02 },
      { t: 0.86, z: -0.925, rx: 0.988, ry: 0.642, foldW: 1.08 }
    ],
    folds: 6, foldAmp: 0.085, steps: 34, thickness: 0.04
  }, gold, true));

  // raised center placket strip on lower front
  items.push(addCube('FrontPlacket', [0.17, 0.06, 0.40], [0, -0.635, -0.88], navy, { rot: [-0.08, 0, 0] }));
  items.push(addCube('PlacketTrimL', [0.036, 0.076, 0.40], [-0.078, -0.64, -0.88], gold, { rot: [-0.08, 0, 0] }));
  items.push(addCube('PlacketTrimR', [0.036, 0.076, 0.40], [0.078, -0.64, -0.88], gold, { rot: [-0.08, 0, 0] }));
  items.push(addSphere('PlacketStud1', 0.038, [0, -0.68, -0.78], goldBright, { seg: 14, rings: 8 }));
  items.push(addSphere('PlacketStud2', 0.038, [0, -0.69, -0.98], goldBright, { seg: 14, rings: 8 }));

  // recessed gorget fill inside the collar
  items.push(addSphere('NeckGorget', 1.0, [0, 0.04, 0.59], plateDark, { seg: 18, rings: 10, scale: [0.42, 0.33, 0.15] }));
  items.push(addTorus('NeckGorgetRim', 0.40, 0.045, [0, 0.04, 0.615], plate, {
    majorSeg: 24, minorSeg: 8, scale: [1.0, 0.80, 1.0]
  }));

  // low-profile layered steel pauldrons with bright rims
  const pauldronProfile = [[0.0, 0.42], [0.05, 0.455], [0.13, 0.415], [0.21, 0.29], [0.26, 0.0]];
  for (let side = -1; side <= 1; side += 2) {
    const tag = side < 0 ? 'L' : 'R';
    const tilt = 0.20 * side;
    const loc = [0.82 * side, 0.0, 0.40];
    const plateTop = makeLathe('PauldronMain' + tag, pauldronProfile, 12, plate, true);
    plateTop.location = loc;
    plateTop.rotation_euler = [0, tilt, 0];
    plateTop.scale = [1.08, 1.0, 0.78];
    items.push(plateTop);
    items.push(addTorus('PauldronRim' + tag, 0.438, 0.038, [loc[0] + Math.sin(tilt) * 0.03, 0, loc[2] + Math.cos(tilt) * 0.03], plateBright, {
      rot: [0, tilt, 0], majorSeg: 22, minorSeg: 8, scale: [1.08, 1.0, 0.9]
    }));
    const lame = makeLathe('PauldronLame' + tag, [[0.0, 0.36], [0.05, 0.39], [0.12, 0.31], [0.17, 0.15], [0.19, 0.0]], 12, plateDark, true);
    lame.location = [1.00 * side, 0.0, 0.24];
    lame.rotation_euler = [0, 0.62 * side, 0];
    lame.scale = [1.0, 0.98, 0.78];
    items.push(lame);
    items.push(addTorus('PauldronLameRim' + tag, 0.366, 0.03, [1.00 * side + Math.sin(0.62 * side) * 0.03, 0, 0.24 + Math.cos(0.62 * side) * 0.03], plate, {
      rot: [0, 0.62 * side, 0], majorSeg: 20, minorSeg: 7, scale: [1.0, 0.98, 0.9]
    }));
    // navy tab under shoulder lame
    items.push(addCube('PauldronTab' + tag, [0.10, 0.23, 0.11], [1.10 * side, 0.0, 0.08], navy, {
      rot: [0, 0.62 * side, 0]
    }));
    // gold rivets on front of plates
    items.push(addSphere('PauldronRivetA' + tag, 0.05, [0.76 * side, -0.435, 0.42], gold, { seg: 14, rings: 8 }));
    items.push(addSphere('PauldronRivetB' + tag, 0.042, [0.99 * side, -0.385, 0.30], goldBright, { seg: 14, rings: 8 }));
    items.push(addSphere('PauldronRivetC' + tag, 0.034, [1.08 * side, -0.295, 0.185], gold, { seg: 14, rings: 8 }));
  }

  // gold brooch clasp with sapphire at collar
  items.push(addCyl('BroochBase', 0.185, 0.09, [0, -0.455, 0.46], gold, { verts: 20, rot: [Math.PI / 2, 0, 0] }));
  items.push(addTorus('BroochRing', 0.185, 0.042, [0, -0.507, 0.46], goldBright, {
    rot: [Math.PI / 2, 0, 0], majorSeg: 22, minorSeg: 8
  }));
  items.push(addSphere('BroochGem', 0.098, [0, -0.537, 0.46], sapphire, { seg: 20, rings: 10 }));
  items.push(addRod('ClaspStrapL', [-0.13, -0.445, 0.47], [-0.60, -0.345, 0.375], 0.048, gold, { verts: 8 }));
  items.push(addRod('ClaspStrapR', [0.13, -0.445, 0.47], [0.60, -0.345, 0.375], 0.048, gold, { verts: 8 }));
  items.push(addSphere('StrapBossL', 0.062, [-0.60, -0.345, 0.375], goldBright, { seg: 14, rings: 8 }));
  items.push(addSphere('StrapBossR', 0.062, [0.60, -0.345, 0.375], goldBright, { seg: 14, rings: 8 }));

  // large chest shield crest
  const sLoc = [0, -0.565, -0.22];
  const sRot = [-0.08, 0, 0];
  const rim = makeShieldPlate('ShieldRim', 0.94, 1.12, 0.12, 0.04, plate);
  rim.location = sLoc;
  rim.rotation_euler = sRot;
  items.push(rim);
  const face = makeShieldPlate('ShieldFace', 0.76, 0.92, 0.075, 0.05, silver);
  face.location = [0, -0.625, -0.22];
  face.rotation_euler = sRot;
  items.push(face);
  items.push(addCube('ShieldCrossV', [0.105, 0.05, 0.74], [0, -0.70, -0.225], steelBlue, { rot: sRot }));
  items.push(addCube('ShieldCrossH', [0.52, 0.05, 0.105], [0, -0.705, -0.07], steelBlue, { rot: sRot }));
  items.push(addSphere('ShieldBoss', 0.074, [0, -0.725, -0.07], goldBright, { seg: 18, rings: 9 }));
  items.push(addTorus('ShieldBossRing', 0.092, 0.024, [0, -0.72, -0.07], gold, { rot: [Math.PI / 2, 0, 0], majorSeg: 18, minorSeg: 7 }));
  items.push(addSphere('ShieldRivetL', 0.040, [-0.32, -0.69, 0.155], gold, { seg: 12, rings: 6 }));
  items.push(addSphere('ShieldRivetR', 0.040, [0.32, -0.69, 0.155], gold, { seg: 12, rings: 6 }));

  return items;
}

// ---------------------------------------------------------------------------
// 2. Desert Cloak — sand/tan hooded flowing wrap with gold trim
// ---------------------------------------------------------------------------

function buildDesertCloak() {
  const sand = makeMat('DesertCloth', { color: [0.185, 0.098, 0.032], roughness: 0.84 });
  const sandLight = makeMat('DesertClothLight', { color: [0.275, 0.158, 0.052], roughness: 0.80 });
  const sandPale = makeMat('DesertClothPale', { color: [0.360, 0.220, 0.082], roughness: 0.78 });
  const sandDark = makeMat('DesertLining', { color: [0.055, 0.028, 0.010], roughness: 0.90 });
  const gold = makeMat('DesertGold', { color: [0.88, 0.53, 0.10], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('DesertGoldBright', { color: [1.0, 0.72, 0.24], metallic: 1.0, roughness: 0.16 });
  const crimson = makeMat('DesertCrimson', { color: [0.250, 0.018, 0.010], roughness: 0.76 });
  const azure = makeMat('DesertGem', { color: [0.012, 0.180, 0.620], roughness: 0.07, coat: 0.85, emission: [0.02, 0.22, 0.85], emission_strength: 0.65 });
  const shadow = makeMat('DesertFaceShadow', { color: [0.004, 0.002, 0.001], roughness: 0.94 });

  const items = [];
  const gap = 0.46;
  const theta0 = -Math.PI / 2 + gap;
  const theta1 = -Math.PI / 2 + 2 * Math.PI - gap;
  const hemWave = 0.055;
  const hemFreq = 2;
  const hemPhase = 0.8;

  const bodyRows = [
    { z: 0.42, rx: 0.46, ry: 0.37, foldW: 0.0 },
    { z: 0.16, rx: 0.74, ry: 0.49, foldW: 0.22 },
    { z: -0.18, rx: 0.85, ry: 0.57, foldW: 0.5 },
    { z: -0.62, rx: 0.93, ry: 0.63, foldW: 0.8, tiltX: 0.02 },
    { z: -1.02, rx: 1.02, ry: 0.69, foldW: 1.05, tiltX: 0.055 },
    { z: -1.16, rx: 1.06, ry: 0.72, foldW: 1.12, tiltX: 0.085 }
  ];
  items.push(makeClothShell('DesertBody', {
    rows: bodyRows, theta0: theta0, theta1: theta1,
    folds: 6, foldAmp: 0.125, steps: 34, thickness: 0.062,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, sand, false));

  // dark inner lining visible through front opening
  items.push(makeClothShell('DesertLining', {
    rows: rowsOffset(bodyRows, -0.085, 0),
    theta0: -Math.PI / 2 + 0.10, theta1: -Math.PI / 2 + 2 * Math.PI - 0.10,
    folds: 6, foldAmp: 0.05, steps: 44, thickness: 0.03,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, sandDark, true));

  // gold trim along both front edges
  items.push(makeClothShell('DesertTrimL', {
    rows: rowsOffset(bodyRows, 0.028, 0),
    theta0: theta0, theta1: theta0 + 0.09,
    folds: 6, foldAmp: 0.095, steps: 4, thickness: 0.048,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, gold, true));
  items.push(makeClothShell('DesertTrimR', {
    rows: rowsOffset(bodyRows, 0.028, 0),
    theta0: theta1 - 0.09, theta1: theta1,
    folds: 6, foldAmp: 0.095, steps: 4, thickness: 0.048,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, gold, true));

  // crimson hem band with gold dashes
  items.push(makeClothShell('DesertHemBand', {
    rows: [
      { t: 0.86, z: -1.00, rx: 1.045, ry: 0.712, foldW: 1.05, tiltX: 0.052 },
      { t: 1.0, z: -1.185, rx: 1.098, ry: 0.748, foldW: 1.15, tiltX: 0.09 }
    ],
    theta0: theta0 - 0.015, theta1: theta1 + 0.015,
    folds: 6, foldAmp: 0.108, steps: 34, thickness: 0.055,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, crimson, false));

  const dashCount = 16;
  for (let k = 0; k < dashCount; k++) {
    const th = theta0 + 0.14 + ((theta1 - theta0 - 0.28) * k) / (dashCount - 1);
    const wob = foldWob(th, 1.0, 6, 0);
    const rr = 1 + 0.095 * 1.12 * wob;
    const x = Math.cos(th) * 1.070 * rr;
    const y = Math.sin(th) * 0.727 * rr;
    const z = -1.10 + 0.074 * Math.cos(th) + hemWave * Math.sin(hemFreq * th + hemPhase);
    items.push(addCube('HemDash' + k, [0.070, 0.05, 0.125], [x, y, z], gold, {
      rot: [0, 0, th - Math.PI / 2]
    }));
  }

  // lighter draped shoulder wrap
  const shawlRows = [
    { z: 0.40, rx: 0.46, ry: 0.385, foldW: 0.0 },
    { z: 0.24, rx: 0.71, ry: 0.485, foldW: 0.3 },
    { z: 0.05, rx: 0.82, ry: 0.555, foldW: 0.75, tiltX: 0.02 },
    { z: -0.09, rx: 0.87, ry: 0.59, foldW: 1.0, tiltX: 0.045 }
  ];
  items.push(makeClothShell('DesertShawl', {
    rows: shawlRows,
    theta0: -Math.PI / 2 + 0.56, theta1: -Math.PI / 2 + 2 * Math.PI - 0.56,
    folds: 5, foldAmp: 0.072, steps: 42, thickness: 0.05
  }, sandPale, false));
  // gold trim along shawl front edges
  items.push(makeClothShell('ShawlTrimL', {
    rows: rowsOffset(shawlRows, 0.022, 0),
    theta0: -Math.PI / 2 + 0.56, theta1: -Math.PI / 2 + 0.645,
    folds: 5, foldAmp: 0.072, steps: 4, thickness: 0.036
  }, gold, true));
  items.push(makeClothShell('ShawlTrimR', {
    rows: rowsOffset(shawlRows, 0.022, 0),
    theta0: -Math.PI / 2 + 2 * Math.PI - 0.645, theta1: -Math.PI / 2 + 2 * Math.PI - 0.56,
    folds: 5, foldAmp: 0.072, steps: 4, thickness: 0.036
  }, gold, true));

  // arch-opening hood (rolled-back cowl with back-drooping tip)
  const hoodSpec = { folds: 4, foldAmp: 0.055, steps: 32, thickness: 0.058, frontOpen: true };
  const hoodRows = [
    { z: 0.32, rx: 0.56, ry: 0.52, cy: 0.0, foldW: 0.0, gap: 0.62 },
    { z: 0.52, rx: 0.61, ry: 0.58, cy: 0.03, foldW: 0.15, gap: 0.60 },
    { z: 0.78, rx: 0.59, ry: 0.575, cy: 0.07, foldW: 0.35, gap: 0.56 },
    { z: 0.98, rx: 0.51, ry: 0.515, cy: 0.11, foldW: 0.55, gap: 0.44 },
    { z: 1.12, rx: 0.43, ry: 0.46, cy: 0.16, foldW: 0.62, gap: 0.26 },
    { z: 1.26, rx: 0.33, ry: 0.38, cy: 0.22, foldW: 0.70, gap: 0.0 },
    { z: 1.40, rx: 0.20, ry: 0.275, cy: 0.29, foldW: 0.75, gap: 0.0 },
    { z: 1.50, rx: 0.085, ry: 0.135, cy: 0.37, foldW: 0.75, gap: 0.0 },
    { z: 1.57, rx: 0.020, ry: 0.032, cy: 0.44, foldW: 0.65, gap: 0.0 }
  ];
  items.push(makeClothShell('DesertHood', Object.assign({ rows: hoodRows }, hoodSpec), sandLight, false));
  // dark hood lining inside
  const hoodLiningRows = rowsOffset(hoodRows, -0.066, 0);
  for (let i = 0; i < hoodLiningRows.length; i++) {
    const g = hoodLiningRows[i].gap || 0;
    hoodLiningRows[i].gap = g > 0 ? g + 0.025 : 0;
  }
  items.push(makeClothShell('DesertHoodLining', Object.assign({ rows: hoodLiningRows }, hoodSpec, { thickness: 0.02, steps: 34, foldAmp: 0.03 }), sandDark, true));
  // dark shadowed face cavity inside the hood
  items.push(addSphere('DesertFaceVoid', 1.0, [0, 0.07, 0.72], shadow, { seg: 20, rings: 12, scale: [0.335, 0.36, 0.37] }));
  // gold rolled trim following both sides of the arch opening
  const hoodTrimSpec = { folds: 4, foldAmp: 0.055 };
  const trimL = makeHoodTrim('DesertHoodTrimL', hoodRows, hoodTrimSpec, 1, 0.105, 0.03, 0.055, gold, true);
  const trimR = makeHoodTrim('DesertHoodTrimR', hoodRows, hoodTrimSpec, -1, 0.105, 0.03, 0.055, gold, true);
  if (trimL) items.push(trimL);
  if (trimR) items.push(trimR);

  // sapphire clasp at hood base front
  items.push(addCyl('DesertClasp', 0.115, 0.08, [0, -0.545, 0.34], gold, { verts: 18, rot: [Math.PI / 2, 0, 0] }));
  items.push(addTorus('DesertClaspRing', 0.108, 0.032, [0, -0.588, 0.34], goldBright, {
    rot: [Math.PI / 2, 0, 0], majorSeg: 20, minorSeg: 8
  }));
  items.push(addSphere('DesertClaspGem', 0.07, [0, -0.605, 0.34], azure, { seg: 20, rings: 10 }));

  return items;
}

// ---------------------------------------------------------------------------
// 3. Shadow Cloak — deep indigo hooded cloak with teal/violet accents
// ---------------------------------------------------------------------------

function buildShadowCloak() {
  const indigo = makeMat('ShadowCloth', { color: [0.008, 0.008, 0.052], roughness: 0.80 });
  const violet = makeMat('ShadowClothViolet', { color: [0.032, 0.015, 0.105], roughness: 0.70 });
  const lining = makeMat('ShadowLining', { color: [0.002, 0.002, 0.007], roughness: 0.92 });
  const violetRim = makeMat('ShadowVioletRim', { color: [0.125, 0.048, 0.270], roughness: 0.50 });
  const teal = makeMat('ShadowTealGlow', { color: [0.008, 0.260, 0.280], roughness: 0.26, emission: [0.01, 0.55, 0.52], emission_strength: 0.9 });
  const tealSoft = makeMat('ShadowTealSoft', { color: [0.020, 0.210, 0.300], roughness: 0.35, emission: [0.02, 0.38, 0.50], emission_strength: 0.45 });
  const gemCyan = makeMat('ShadowGem', { color: [0.12, 0.48, 0.72], roughness: 0.10, coat: 0.8, emission: [0.08, 0.55, 0.85], emission_strength: 0.75 });
  const dark = makeMat('ShadowFaceVoid', { color: [0.002, 0.001, 0.006], roughness: 0.94 });

  const items = [];
  const gap = 0.50;
  const theta0 = -Math.PI / 2 + gap;
  const theta1 = -Math.PI / 2 + 2 * Math.PI - gap;
  const hemWave = 0.14;
  const hemFreq = 3;
  const hemPhase = 0.5;

  const bodyRows = [
    { z: 0.50, rx: 0.42, ry: 0.34, foldW: 0.0 },
    { z: 0.28, rx: 0.64, ry: 0.43, foldW: 0.2 },
    { z: 0.02, rx: 0.78, ry: 0.50, foldW: 0.5 },
    { z: -0.38, rx: 0.84, ry: 0.54, foldW: 0.8 },
    { z: -0.82, rx: 0.92, ry: 0.58, foldW: 1.05 },
    { z: -1.14, rx: 0.99, ry: 0.62, foldW: 1.15 }
  ];
  items.push(makeClothShell('ShadowBody', {
    rows: bodyRows, theta0: theta0, theta1: theta1,
    folds: 7, foldAmp: 0.098, steps: 34, thickness: 0.062,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, indigo, false));

  // dark inner lining
  items.push(makeClothShell('ShadowLining', {
    rows: rowsOffset(bodyRows, -0.082, 0),
    theta0: -Math.PI / 2 + 0.12, theta1: -Math.PI / 2 + 2 * Math.PI - 0.12,
    folds: 7, foldAmp: 0.05, steps: 44, thickness: 0.03,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, lining, true));

  // dark inner rune panel across the front opening
  items.push(makeClothShell('ShadowFrontPanel', {
    rows: rowsOffset(bodyRows, -0.055, 0),
    theta0: -Math.PI / 2 - 0.44, theta1: -Math.PI / 2 + 0.44,
    folds: 7, foldAmp: 0.055, steps: 16, thickness: 0.03,
    hemWave: hemWave * 0.5, hemFreq: hemFreq, hemPhase: hemPhase
  }, lining, true));

  // violet trim along front opening edges + glowing teal piping beside it
  items.push(makeClothShell('ShadowTrimL', {
    rows: rowsOffset(bodyRows, 0.028, 0),
    theta0: theta0, theta1: theta0 + 0.10,
    folds: 7, foldAmp: 0.098, steps: 4, thickness: 0.048,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, violetRim, true));
  items.push(makeClothShell('ShadowTrimR', {
    rows: rowsOffset(bodyRows, 0.028, 0),
    theta0: theta1 - 0.10, theta1: theta1,
    folds: 7, foldAmp: 0.098, steps: 4, thickness: 0.048,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, violetRim, true));
  items.push(makeClothShell('ShadowPipeL', {
    rows: rowsOffset(bodyRows, 0.026, 0),
    theta0: theta0 + 0.10, theta1: theta0 + 0.145,
    folds: 7, foldAmp: 0.098, steps: 3, thickness: 0.04,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, teal, true));
  items.push(makeClothShell('ShadowPipeR', {
    rows: rowsOffset(bodyRows, 0.026, 0),
    theta0: theta1 - 0.145, theta1: theta1 - 0.10,
    folds: 7, foldAmp: 0.098, steps: 3, thickness: 0.04,
    hemWave: hemWave, hemFreq: hemFreq, hemPhase: hemPhase
  }, teal, true));

  // violet shoulder capelet layer
  const capeletRows = [
    { z: 0.60, rx: 0.35, ry: 0.30, foldW: 0.0 },
    { z: 0.46, rx: 0.61, ry: 0.43, foldW: 0.25 },
    { z: 0.26, rx: 0.76, ry: 0.495, foldW: 0.6 },
    { z: 0.06, rx: 0.83, ry: 0.54, foldW: 0.9 }
  ];
  const capGap = 0.36;
  const capT0 = -Math.PI / 2 + capGap;
  const capT1 = -Math.PI / 2 + 2 * Math.PI - capGap;
  items.push(makeClothShell('ShadowCapelet', {
    rows: capeletRows, theta0: capT0, theta1: capT1,
    folds: 5, foldAmp: 0.068, steps: 30, thickness: 0.055
  }, violet, false));
  // brighter violet edge on capelet
  items.push(makeClothShell('ShadowCapeletHem', {
    rows: [
      { z: 0.16, rx: 0.812, ry: 0.53, foldW: 0.82 },
      { z: 0.055, rx: 0.858, ry: 0.568, foldW: 0.92 }
    ],
    theta0: capT0, theta1: capT1,
    folds: 5, foldAmp: 0.068, steps: 42, thickness: 0.04
  }, violetRim, true));

  // tall pointed arch-opening hood with backward-curling tip
  const hoodSpec = { folds: 5, foldAmp: 0.04, steps: 32, thickness: 0.055, frontOpen: true };
  const hoodRows = [
    { z: 0.34, rx: 0.53, ry: 0.49, cy: 0.0, foldW: 0.0, gap: 0.64 },
    { z: 0.54, rx: 0.58, ry: 0.54, cy: 0.03, foldW: 0.15, gap: 0.62 },
    { z: 0.80, rx: 0.55, ry: 0.535, cy: 0.07, foldW: 0.35, gap: 0.58 },
    { z: 1.00, rx: 0.46, ry: 0.47, cy: 0.12, foldW: 0.5, gap: 0.44 },
    { z: 1.12, rx: 0.40, ry: 0.42, cy: 0.17, foldW: 0.58, gap: 0.20 },
    { z: 1.22, rx: 0.33, ry: 0.37, cy: 0.21, foldW: 0.66, gap: 0.0 },
    { z: 1.34, rx: 0.27, ry: 0.32, cy: 0.25, foldW: 0.70, gap: 0.0 },
    { z: 1.48, rx: 0.16, ry: 0.22, cy: 0.34, foldW: 0.72, gap: 0.0 },
    { z: 1.60, rx: 0.065, ry: 0.09, cy: 0.44, foldW: 0.72, gap: 0.0 },
    { z: 1.66, rx: 0.015, ry: 0.024, cy: 0.52, foldW: 0.62, gap: 0.0 }
  ];
  items.push(makeClothShell('ShadowHood', Object.assign({ rows: hoodRows }, hoodSpec), indigo, false));
  const hoodLiningRows = rowsOffset(hoodRows, -0.062, 0);
  for (let i = 0; i < hoodLiningRows.length; i++) {
    const g = hoodLiningRows[i].gap || 0;
    hoodLiningRows[i].gap = g > 0 ? g + 0.025 : 0;
  }
  items.push(makeClothShell('ShadowHoodLining', Object.assign({ rows: hoodLiningRows }, hoodSpec, { thickness: 0.02, steps: 34, foldAmp: 0.025 }), lining, true));
  items.push(addSphere('ShadowFaceVoid', 1.0, [0, 0.07, 0.74], dark, { seg: 20, rings: 12, scale: [0.325, 0.36, 0.36] }));
  const hoodTrimSpec = { folds: 5, foldAmp: 0.04 };
  const trimL = makeHoodTrim('ShadowHoodTrimL', hoodRows, hoodTrimSpec, 1, 0.10, 0.028, 0.05, violetRim, true);
  const trimR = makeHoodTrim('ShadowHoodTrimR', hoodRows, hoodTrimSpec, -1, 0.10, 0.028, 0.05, violetRim, true);
  if (trimL) items.push(trimL);
  if (trimR) items.push(trimR);

  // cyan diamond on hood brow + collar clasp
  items.push(addSphere('BrowGemBacking', 0.13, [0, -0.235, 1.15], lining, { seg: 14, rings: 8, scale: [1.0, 0.42, 1.15] }));
  items.push(makeDiamond('HoodGem', 0.082, 0.128, 0.5, [0, -0.285, 1.15], gemCyan));
  items.push(addCyl('ClaspBase', 0.105, 0.07, [0, -0.50, 0.42], violetRim, { verts: 16, rot: [Math.PI / 2, 0, 0] }));
  items.push(addTorus('ClaspRing', 0.102, 0.028, [0, -0.535, 0.42], teal, {
    rot: [Math.PI / 2, 0, 0], majorSeg: 18, minorSeg: 7
  }));
  items.push(addSphere('ClaspGem', 0.064, [0, -0.555, 0.42], gemCyan, { seg: 18, rings: 9 }));

  // glowing cyan rune diamonds on the dark chest panel
  items.push(makeDiamond('ChestGem1', 0.070, 0.108, 0.5, [0, -0.475, 0.075], gemCyan));
  items.push(makeDiamond('ChestGem2', 0.086, 0.132, 0.5, [0, -0.505, -0.165], gemCyan));
  items.push(makeDiamond('ChestGem3', 0.066, 0.102, 0.5, [0, -0.515, -0.395], gemCyan));
  // side diamonds on chest cloth
  items.push(makeDiamond('SideGemL', 0.070, 0.108, 0.5, [-0.46, -0.39, -0.10], gemCyan));
  items.push(makeDiamond('SideGemR', 0.070, 0.108, 0.5, [0.46, -0.39, -0.10], gemCyan));
  // tiny teal studs on capelet shoulders
  items.push(makeDiamond('CapeStudL', 0.052, 0.082, 0.55, [-0.58, -0.33, 0.45], gemCyan));
  items.push(makeDiamond('CapeStudR', 0.052, 0.082, 0.55, [0.58, -0.33, 0.45], gemCyan));

  // teal spectral tendrils curling off the hem and sides
  const wisps = [
    { p0: [-0.78, -0.68], p1: [-1.50, -0.28], width: 0.135, bend: -0.30, y: 0.04, mat: tealSoft },
    { p0: [-0.70, -1.00], p1: [-1.34, -0.82], width: 0.13, bend: -0.22, y: -0.08, mat: teal },
    { p0: [0.80, -0.74], p1: [1.52, -0.34], width: 0.135, bend: 0.30, y: 0.04, mat: tealSoft },
    { p0: [0.72, -1.05], p1: [1.36, -0.88], width: 0.13, bend: 0.22, y: -0.10, mat: teal },
    { p0: [-0.80, 0.12], p1: [-1.22, 0.50], width: 0.095, bend: -0.19, y: 0.14, mat: tealSoft },
    { p0: [0.82, 0.08], p1: [1.24, 0.46], width: 0.095, bend: 0.19, y: 0.12, mat: tealSoft }
  ];
  for (let i = 0; i < wisps.length; i++) {
    const w = wisps[i];
    items.push(makeLeaf('ShadowWisp' + i, w.p0, w.p1, w.width, 0.06, w.bend, w.mat, { seg: 12, yOffset: w.y }));
  }

  return items;
}

// ---------------------------------------------------------------------------
// 4. Windstep Boots — brown leather winged boots with cyan wind accents
// ---------------------------------------------------------------------------

function buildWindstepBoots() {
  const leather = makeMat('BootLeather', { color: [0.095, 0.038, 0.014], roughness: 0.56, coat: 0.16 });
  const leatherDark = makeMat('BootLeatherDark', { color: [0.028, 0.012, 0.005], roughness: 0.72 });
  const leatherLight = makeMat('BootLeatherLight', { color: [0.195, 0.095, 0.032], roughness: 0.52 });
  const gold = makeMat('BootGold', { color: [0.88, 0.52, 0.10], metallic: 1.0, roughness: 0.22 });
  const goldBright = makeMat('BootGoldBright', { color: [1.0, 0.72, 0.24], metallic: 1.0, roughness: 0.16 });
  const feather = makeMat('BootFeather', { color: [0.68, 0.75, 0.86], roughness: 0.48, coat: 0.22 });
  const featherShade = makeMat('BootFeatherShade', { color: [0.36, 0.47, 0.64], roughness: 0.54 });
  const cyan = makeMat('BootWindGlow', { color: [0.002, 0.200, 0.560], roughness: 0.24, emission: [0.002, 0.32, 0.85], emission_strength: 0.85 });
  const cyanSoft = makeMat('BootWindSoft', { color: [0.012, 0.260, 0.600], roughness: 0.32, emission: [0.006, 0.32, 0.78], emission_strength: 0.35 });

  const items = [];

  // sole
  items.push(makeFootLoft('Sole', [
    { x: -0.82, w: 0.20, zBot: -1.02, zTop: -0.84 },
    { x: -0.62, w: 0.235, zBot: -1.02, zTop: -0.84 },
    { x: -0.10, w: 0.245, zBot: -1.02, zTop: -0.84 },
    { x: 0.25, w: 0.30, zBot: -1.01, zTop: -0.84 },
    { x: 0.52, w: 0.28, zBot: -1.00, zTop: -0.84 },
    { x: 0.72, w: 0.20, zBot: -0.98, zTop: -0.84 },
    { x: 0.84, w: 0.08, zBot: -0.94, zTop: -0.86 }
  ], leatherDark, false));

  // gold welt trim
  items.push(makeFootLoft('Welt', [
    { x: -0.80, w: 0.205, zBot: -0.855, zTop: -0.785 },
    { x: -0.58, w: 0.248, zBot: -0.855, zTop: -0.785 },
    { x: -0.10, w: 0.262, zBot: -0.855, zTop: -0.785 },
    { x: 0.25, w: 0.318, zBot: -0.855, zTop: -0.785 },
    { x: 0.52, w: 0.298, zBot: -0.855, zTop: -0.785 },
    { x: 0.73, w: 0.215, zBot: -0.852, zTop: -0.788 },
    { x: 0.845, w: 0.085, zBot: -0.852, zTop: -0.80 }
  ], gold, false));

  // leather foot upper
  items.push(makeFootLoft('FootUpper', [
    { x: -0.78, w: 0.185, zBot: -0.845, zTop: -0.34 },
    { x: -0.58, w: 0.215, zBot: -0.845, zTop: -0.30 },
    { x: -0.30, w: 0.225, zBot: -0.845, zTop: -0.40 },
    { x: -0.02, w: 0.235, zBot: -0.845, zTop: -0.50 },
    { x: 0.26, w: 0.27, zBot: -0.845, zTop: -0.57 },
    { x: 0.50, w: 0.26, zBot: -0.845, zTop: -0.62 },
    { x: 0.68, w: 0.20, zBot: -0.845, zTop: -0.69 },
    { x: 0.82, w: 0.085, zBot: -0.845, zTop: -0.75 }
  ], leather, false));

  // lighter leather toe cap
  items.push(makeFootLoft('ToeCap', [
    { x: 0.50, w: 0.272, zBot: -0.842, zTop: -0.60 },
    { x: 0.68, w: 0.214, zBot: -0.842, zTop: -0.675 },
    { x: 0.835, w: 0.092, zBot: -0.842, zTop: -0.738 }
  ], leatherLight, false));

  // boot shaft (leaning slightly back)
  const shaftLoc = [-0.40, 0.0, -0.46];
  const shaftRot = [0, -0.13, 0];
  const shaftScale = [1.0, 0.88, 1.0];
  function shaftPoint(lz) {
    return [shaftLoc[0] + Math.sin(shaftRot[1]) * lz, 0, shaftLoc[2] + Math.cos(shaftRot[1]) * lz];
  }
  const shaft = makeLathe('Shaft', [
    [0.0, 0.30], [0.10, 0.33], [0.45, 0.355], [0.85, 0.375], [1.08, 0.395], [1.16, 0.425]
  ], 12, leather, false);
  shaft.location = shaftLoc;
  shaft.rotation_euler = shaftRot;
  shaft.scale = shaftScale;
  items.push(shaft);

  // folded cuff
  const cuff = makeLathe('Cuff', [
    [1.12, 0.425], [1.17, 0.468], [1.30, 0.487], [1.39, 0.478], [1.43, 0.432], [1.44, 0.375]
  ], 12, leatherLight, false);
  cuff.location = shaftLoc;
  cuff.rotation_euler = shaftRot;
  cuff.scale = shaftScale;
  items.push(cuff);

  // dark boot opening + gold inner rim
  items.push(addCyl('BootOpening', 0.355, 0.055, shaftPoint(1.425), leatherDark, {
    verts: 14, rot: shaftRot, scale: shaftScale, smooth: false
  }));
  items.push(addTorus('CuffGoldRim', 0.408, 0.032, shaftPoint(1.435), goldBright, {
    rot: shaftRot, majorSeg: 24, minorSeg: 8, scale: shaftScale
  }));
  // gold band lower on shaft
  items.push(addTorus('ShaftGoldBand', 0.392, 0.036, shaftPoint(1.0), gold, {
    rot: shaftRot, majorSeg: 24, minorSeg: 8, scale: shaftScale
  }));
  // dark leather strap around shaft with gold buckle
  const strapP = shaftPoint(0.55);
  items.push(addTorus('ShaftStrap', 0.358, 0.046, strapP, leatherDark, {
    rot: shaftRot, majorSeg: 24, minorSeg: 8, scale: shaftScale
  }));
  items.push(addCube('ShaftBuckle', [0.115, 0.06, 0.135], [strapP[0] + 0.01, -0.325, strapP[2]], gold, {
    rot: shaftRot
  }));
  items.push(addCube('ShaftBucklePin', [0.048, 0.068, 0.058], [strapP[0] + 0.01, -0.331, strapP[2]], leatherDark, {
    rot: shaftRot
  }));
  // decorative leather seam ring near ankle
  items.push(addTorus('ShaftSeamLow', 0.332, 0.022, shaftPoint(0.16), leatherDark, {
    rot: shaftRot, majorSeg: 22, minorSeg: 7, scale: shaftScale
  }));
  // front laces (two crossed pairs)
  function laceRadius(lz) {
    if (lz <= 0.45) return 0.33 + (0.355 - 0.33) * ((lz - 0.10) / 0.35);
    if (lz <= 0.85) return 0.355 + (0.375 - 0.355) * ((lz - 0.45) / 0.40);
    return 0.375 + (0.395 - 0.375) * ((lz - 0.85) / 0.23);
  }
  function lacePoint(lz, dx) {
    const c = shaftPoint(lz);
    return [c[0] + dx, -laceRadius(lz) * 0.88 - 0.028, c[2]];
  }
  for (let k = 0; k < 2; k++) {
    const lzA = 0.74 + k * 0.145;
    const lzB = lzA + 0.13;
    items.push(addRod('LaceA' + k, lacePoint(lzA, -0.115), lacePoint(lzB, 0.115), 0.021, leatherLight, { verts: 6 }));
    items.push(addRod('LaceB' + k, lacePoint(lzA, 0.115), lacePoint(lzB, -0.115), 0.021, leatherLight, { verts: 6 }));
  }

  // instep strap with buckle
  items.push(addTorus('InstepStrap', 0.265, 0.044, [0.10, 0.0, -0.64], leatherDark, {
    rot: [0, Math.PI / 2, 0], majorSeg: 22, minorSeg: 8, scale: [0.74, 1.03, 1.0]
  }));
  items.push(addCube('InstepBuckle', [0.095, 0.05, 0.105], [0.10, -0.315, -0.63], gold, {}));
  items.push(addSphere('InstepStud', 0.036, [0.10, -0.335, -0.63], goldBright, { seg: 12, rings: 6 }));

  // lighter heel counter
  items.push(addSphere('HeelCap', 1.0, [-0.755, 0.0, -0.58], leatherLight, {
    seg: 16, rings: 8, scale: [0.12, 0.18, 0.255]
  }));

  // --- wings ---
  items.push(addSphere('WingMount', 0.12, [-0.74, -0.20, 0.22], gold, {
    seg: 16, rings: 8, scale: [0.95, 0.85, 1.05]
  }));
  items.push(addSphere('WingMountBack', 0.098, [-0.72, 0.20, 0.28], gold, { seg: 14, rings: 7 }));

  const aF = [-0.76, -0.23, 0.22];
  const frontFeathers = [
    { p0: [0.02, 0.08], p1: [-0.60, 1.02], width: 0.21, bend: 0.10, mat: feather },
    { p0: [0.05, 0.04], p1: [-0.98, 0.76], width: 0.225, bend: 0.12, mat: feather },
    { p0: [0.07, 0.00], p1: [-1.10, 0.35], width: 0.21, bend: 0.12, mat: featherShade },
    { p0: [0.08, -0.05], p1: [-0.96, -0.10], width: 0.18, bend: 0.10, mat: feather },
    { p0: [0.08, -0.08], p1: [-0.70, -0.43], width: 0.145, bend: 0.08, mat: featherShade }
  ];
  for (let i = 0; i < frontFeathers.length; i++) {
    const f = frontFeathers[i];
    const leaf = makeLeaf('WingFront' + i, f.p0, f.p1, f.width, 0.065, f.bend, f.mat, { seg: 12 });
    leaf.location = aF;
    items.push(leaf);
  }
  // glowing cyan feathers layered on the wing
  const cyanFeathers = [
    { p0: [0.0, -0.01], p1: [-0.66, 0.23], width: 0.085, bend: 0.07, mat: cyan },
    { p0: [0.0, 0.05], p1: [-0.45, 0.60], width: 0.075, bend: 0.06, mat: cyanSoft }
  ];
  for (let i = 0; i < cyanFeathers.length; i++) {
    const f = cyanFeathers[i];
    const leaf = makeLeaf('WingGlow' + i, f.p0, f.p1, f.width, 0.055, f.bend, f.mat, { seg: 10 });
    leaf.location = [aF[0] + 0.03, aF[1] - 0.055, aF[2] + 0.01];
    items.push(leaf);
  }
  // secondary wing behind the ankle
  const aB = [-0.72, 0.20, 0.28];
  const backFeathers = [
    { p0: [0.03, 0.06], p1: [-0.46, 1.06], width: 0.19, bend: 0.09, mat: featherShade },
    { p0: [0.05, 0.03], p1: [-0.90, 0.84], width: 0.20, bend: 0.11, mat: feather },
    { p0: [0.07, -0.01], p1: [-1.00, 0.44], width: 0.185, bend: 0.10, mat: featherShade }
  ];
  for (let i = 0; i < backFeathers.length; i++) {
    const f = backFeathers[i];
    const leaf = makeLeaf('WingBack' + i, f.p0, f.p1, f.width, 0.06, f.bend, f.mat, { seg: 12 });
    leaf.location = aB;
    items.push(leaf);
  }

  // --- cyan wind speed ribbons / swirl ---
  const streaks = [
    { p0: [-0.72, -0.42], p1: [-1.70, -0.58], width: 0.165, bend: -0.17, y: -0.05, mat: cyan },
    { p0: [-0.80, -0.74], p1: [-1.60, -0.90], width: 0.145, bend: -0.14, y: -0.15, mat: cyanSoft },
    { p0: [-0.62, -0.10], p1: [-1.44, -0.20], width: 0.125, bend: -0.14, y: 0.12, mat: cyanSoft }
  ];
  for (let i = 0; i < streaks.length; i++) {
    const s = streaks[i];
    items.push(makeLeaf('WindStreak' + i, s.p0, s.p1, s.width, 0.065, s.bend, s.mat, { seg: 14, yOffset: s.y }));
  }
  const swirl = makeCrescent('WindSwirl', 0.05, -0.35, 0.99, 0.13, 198, 332, 0.065, cyan, { seg: 28 });
  swirl.location = [0, -0.06, 0];
  items.push(swirl);
  const swirl2 = makeCrescent('WindSwirlSoft', 0.05, -0.35, 1.07, 0.10, 208, 322, 0.055, cyanSoft, { seg: 24 });
  swirl2.location = [0, 0.10, 0];
  items.push(swirl2);

  return items;
}

// ---------------------------------------------------------------------------
// Render driver
// ---------------------------------------------------------------------------

const jobs = [
  { id: 'bulwark_cloak', build: buildBulwarkCloak, out: 'icon_bulwark_cloak.png' },
  { id: 'desert_cloak', build: buildDesertCloak, out: 'icon_desert_cloak.png' },
  { id: 'shadow_cloak', build: buildShadowCloak, out: 'icon_shadow_cloak.png' },
  { id: 'windstep_boots', build: buildWindstepBoots, out: 'icon_windstep_boots.png' }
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

const sheetPath = '/tmp/baku_qa/sheet_icons_cloaks.png';
const sheet = await ba.render.contact_sheet({
  path: sheetPath,
  images: rendered,
  tile_width: 256
});

return { rendered: rendered, sheet_path: sheet.path || sheetPath, count: rendered.length };
