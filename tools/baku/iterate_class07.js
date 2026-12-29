// Baku Psychoscript: Wave-2 detail/identity iteration for class group 07.
//   mini_skeleton_warrior.glb  (iconic bony soldier: detailed skull/teeth/ribcage,
//                               rusted open spangenhelm, weathered round shield with
//                               bone sigil, chipped arming sword, blue-grey rags, azure eyes)
//   mini_goblin_shaman.glb     (wild forest-green/bone/red witch-doctor: visible goblin face,
//                               horned ram-skull + layered feather headdress, fur mantle,
//                               ragged robes, forked gnarled staff cradling a red-orange
//                               fetish orb, charm bags/necklace, bone rattle)
//
// Run under the machine-wide Baku slot wrapper:
//   /tmp/opencode/baku_slot_run.sh bash -c '
//     export BAKU_RUNTIME_DIR=/tmp/baku; BA=~/.local/bin/ba
//     session="ds-baku-iter-class07"
//     trap "$BA --session $session session.shutdown >/dev/null 2>&1 || true" EXIT
//     $BA --session "$session" script --timeout_ms 600000 \
//       --root <repo> tools/baku/iterate_class07.js'
//
// Outputs (overwrites only the two assigned GLBs):
//   assets/models/units/mini_skeleton_warrior.glb
//   assets/models/units/mini_goblin_shaman.glb
// QA: /tmp/baku_qa/iterate_<key>.png (4-angle contact sheet, 512 px tiles)
//
// Contract enforced in-script: single joined mesh, <= 2800 tris, <= 7 Principled
// BSDF materials, grounded Z=0, height 0.92..1.08, footprint within +-0.42.

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

function lin(hex) {
  const h = hex.replace('#', '');
  const out = [];
  for (let i = 0; i < 3; i++) {
    const c = parseInt(h.slice(i * 2, i * 2 + 2), 16) / 255;
    out.push(c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
  }
  return out;
}

function makeMat(name, hex, rough, metal, emitHex, emitStrength) {
  const m = D.materials.new(name);
  m.use_nodes = true;
  const bs = m.node_tree.nodes.get('Principled BSDF');
  bs.inputs.get('Base Color').default_value = [...lin(hex), 1];
  bs.inputs.get('Roughness').default_value = rough;
  bs.inputs.get('Metallic').default_value = metal ?? 0;
  if (emitHex) {
    bs.inputs.get('Emission Color').default_value = [...lin(emitHex), 1];
    bs.inputs.get('Emission Strength').default_value = emitStrength;
  }
  m.diffuse_color = [...lin(hex), 1];
  return m;
}

// ---------------------------------------------------------------------------
// Geometry helpers (baked into world space, identity object transforms)
// ---------------------------------------------------------------------------

let parts = [];

function bevelize(ob, bevel) {
  if (!bevel || bevel <= 0) return;
  const mod = ob.modifiers.new({ name: 'Bevel', type: 'BEVEL' });
  mod.width = bevel;
  mod.segments = 1;
  mod.limit_method = 'ANGLE';
  mod.angle_limit = 0.5236;
  const dg = C.evaluated_depsgraph_get();
  dg.update();
  const baked = D.meshes.new_from_object(ob.evaluated_get(dg));
  ob.modifiers.clear();
  ob.data = baked;
  ob.data.update();
}

function place(ob, size, loc, rot) {
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([size[0], size[1], size[2], 1]));
  ob.data.transform(m);
  ob.data.update();
}

function register(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  parts.push(ob);
  return ob;
}

function shape(mat, size, loc, rot, deform, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  if (deform) for (const v of ob.data.vertices) deform(v.co);
  place(ob, size, loc, rot);
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

function box(mat, size, loc, rot, bevel, name) {
  return shape(mat, size, loc, rot, null, bevel, name);
}

const dTaperTop = (tx, ty) => (c) => {
  if (c.z > 0) { c.x *= tx; c.y *= ty; }
};
const dTaperBot = (tx, ty) => (c) => {
  if (c.z < 0) { c.x *= tx; c.y *= ty; }
};

function boxOriented(mat, size, center, ex, ey, ez, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const m = Matrix([
    [ex[0] * size[0], ey[0] * size[1], ez[0] * size[2], center[0]],
    [ex[1] * size[0], ey[1] * size[1], ez[1] * size[2], center[1]],
    [ex[2] * size[0], ey[2] * size[1], ez[2] * size[2], center[2]],
    [0, 0, 0, 1],
  ]);
  ob.data.transform(m);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Strut from p1 to p2: length along axis, thickness `d` (perpendicular), width `w` (along upHint).
function strut(mat, p1, p2, w, d, bevel, name, upHint) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const ex = axis.div(len);
  let hint = Vector(upHint || [0, 0, 1]);
  if (Math.abs(ex.dot(hint)) > 0.95) hint = Vector([0, 1, 0]);
  let ez = hint.sub(ex.mul(hint.dot(ex)));
  if (ez.length < 1e-4) { hint = Vector([1, 0, 0]); ez = hint.sub(ex.mul(hint.dot(ex))); }
  ez = ez.div(ez.length);
  const ey = ez.cross(ex);
  ey.normalize();
  const mid = a.add(b).div(2);
  return boxOriented(mat, [len, d, w], [mid.x, mid.y, mid.z],
    [ex.x, ex.y, ex.z], [ey.x, ey.y, ey.z], [ez.x, ez.y, ez.z], bevel, name);
}

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: depth, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  place(ob, scale || [1, 1, 1], loc, rot);
  return register(ob, mat, name);
}

function cylBetween(mat, sides, r1, r2, p1, p2, name) {
  const a = Vector(p1), b = Vector(p2);
  const axis = b.sub(a);
  const len = axis.length;
  const mid = a.add(b).div(2);
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides, radius1: r1, radius2: r2, depth: len, end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const axn = axis.div(len);
  const q = axn.to_track_quat('Z', 'Y').to_matrix().to_4x4();
  ob.data.transform(Matrix.Translation(mid).matmul(q));
  ob.data.update();
  return register(ob, mat, name);
}

function limb(mat, sides, r1, r2, p1, p2, name) {
  return cylBetween(mat, sides, r1, r2, p1, p2, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  place(ob, radii, loc, rot);
  return register(ob, mat, name);
}

// Extruded polygon plate from arbitrary 3D polygon points `pts` + `offset` vector.
function plate(mat, pts, offset, bevel, name) {
  let fp = pts.map((p) => [p[0], p[1], p[2]]);
  const n = new Vector([0, 0, 0]);
  for (let i = 0; i < fp.length; i++) {
    const a = Vector(fp[i]);
    const b = Vector(fp[(i + 1) % fp.length]);
    n.add(a.cross(b));
  }
  const off = Vector(offset);
  if (n.dot(off) > 0) fp = fp.slice().reverse();
  const N = fp.length;
  const verts = fp.concat(fp.map((p) => [p[0] + off.x, p[1] + off.y, p[2] + off.z]));
  const faces = [];
  faces.push(Array.from({ length: N }, (_, i) => i));
  faces.push(Array.from({ length: N }, (_, i) => 2 * N - 1 - i));
  for (let i = 0; i < N; i++) {
    const j = (i + 1) % N;
    faces.push([i, N + i, N + j, j]);
  }
  const me = D.meshes.new(name || 'plate');
  me.from_pydata(verts, [], faces);
  me.update();
  const ob = D.objects.new(name || 'plate', me);
  C.scene.collection.objects.link(ob);
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

// Leaf / feather: base anchored at `base`, grows along rotated +Z, pointed tip.
function feather(mat, base, rot, len, wid, thick, name) {
  const deform = (c) => {
    const t = c.z + 0.5;
    let f;
    if (t < 0.7) f = 0.42 + 0.58 * (t / 0.7);
    else f = Math.max(0.05, 1 - ((t - 0.7) / 0.3) * 0.95);
    c.x *= f;
    c.z += 0.5;
  };
  return shape(mat, [wid, thick, len], base, rot, deform, 0, name);
}

// Lofted elliptical rings (faceted skirt / robe torso).
function ringLoft(mat, rings, sides, name, phase) {
  const verts = [];
  for (const r of rings) {
    for (let i = 0; i < sides; i++) {
      const a = phase + (i / sides) * Math.PI * 2;
      verts.push([(r.cx || 0) + r.rx * Math.cos(a), (r.cy || 0) + r.ry * Math.sin(a), r.z]);
    }
  }
  const faces = [];
  for (let k = 0; k < rings.length - 1; k++) {
    for (let i = 0; i < sides; i++) {
      const j = (i + 1) % sides;
      const a = k * sides + i, b = k * sides + j;
      const c = (k + 1) * sides + j, d = (k + 1) * sides + i;
      faces.push([a, b, c, d]);
    }
  }
  const bot = [];
  const top = [];
  for (let i = 0; i < sides; i++) {
    bot.push(i);
    top.push((rings.length - 1) * sides + i);
  }
  faces.push(bot.slice().reverse());
  faces.push(top);
  const me = D.meshes.new(name || 'loft');
  me.from_pydata(verts, [], faces);
  me.update();
  const ob = D.objects.new(name || 'loft', me);
  C.scene.collection.objects.link(ob);
  return register(ob, mat, name);
}

function l2w(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
  return [v.x, v.y, v.z];
}

const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

function shaftBand(mat, a, b, t, len, r, sides, name) {
  return cylBetween(mat, sides, r, r, lerp3(a, b, t), lerp3(a, b, t + len), name);
}

// ===========================================================================
// 1. mini_skeleton_warrior — iconic bony soldier
//    Distinct from Rattlebones (kettle hat / orange eyes / red tabard / wooden
//    shield) and Boneguard (black-teal plate / horned full helm / crimson cape).
//    Here: bare detailed skeleton, rusted open spangenhelm with steel nasal bar
//    and rivets, one rust pauldron + greave, blue-grey one-shoulder half cape,
//    belt + hip sash, broad chipped steel arming sword, weathered round shield
//    with bone-white sigil, subtle azure eye glow.
// ===========================================================================

function buildSkeletonWarrior() {
  const Bone = makeMat('SkBone', '#d9ceb2', 0.74, 0.0);
  const Socket = makeMat('SkSocket', '#15141c', 0.90, 0.0);
  const Glow = makeMat('SkGlow', '#4aa8f2', 0.30, 0.0, '#4aa8f2', 1.7);
  const Rust = makeMat('SkRust', '#8c5331', 0.68, 0.45);
  const Steel = makeMat('SkSteel', '#5c6573', 0.38, 0.82);
  const Wood = makeMat('SkWood', '#5a3e27', 0.86, 0.0);
  const Cloth = makeMat('SkCloth', '#515b6d', 0.93, 0.0);

  // ---- Legs: bony, wide stance, tibia + fibula, rust kneecaps ----
  for (const sx of [-1, 1]) {
    const lx = sx * 0.108;
    shape(Bone, [0.10, 0.185, 0.06], [lx, -0.025, 0.03], null,
      (c) => { if (c.z > 0) { c.x *= 0.82; c.y *= 0.80; } }, 0.016, 'sk_foot');
    for (const dx of [-0.034, 0, 0.034]) {
      box(Bone, [0.025, 0.058, 0.03], [lx + dx, -0.128 + Math.abs(dx) * 0.3, 0.017], null, 0, 'sk_toe');
    }
    ico(Bone, [0.042, 0.046, 0.046], [lx, -0.004, 0.078], null, 1, 'sk_ankle');
    limb(Bone, 6, 0.042, 0.036, [lx, -0.006, 0.088], [sx * 0.101, -0.014, 0.325], 'sk_tibia');
    limb(Bone, 6, 0.018, 0.016, [lx + sx * 0.04, -0.006, 0.105], [sx * 0.101 + sx * 0.036, -0.02, 0.305], 'sk_fibula');
    ico(Bone, [0.058, 0.056, 0.056], [sx * 0.101, -0.02, 0.33], null, 1, 'sk_knee');
    shape(Rust, [0.094, 0.036, 0.078], [sx * 0.101, -0.067, 0.335], [0.10, 0, 0], null, 0, 'sk_kneecap');
    limb(Bone, 6, 0.042, 0.052, [sx * 0.101, -0.016, 0.34], [sx * 0.094, 0.0, 0.53], 'sk_femur');
  }
  // left rusted greave + straps, right leather thigh strap
  shape(Rust, [0.10, 0.055, 0.20], [0.103, -0.048, 0.195], [0.06, 0, 0], dTaperBot(0.86, 1.0), 0, 'sk_greave');
  limb(Wood, 6, 0.053, 0.051, [0.103, -0.012, 0.14], [0.103, -0.014, 0.168], 'sk_greave_strap_a');
  limb(Wood, 6, 0.05, 0.048, [0.103, -0.012, 0.255], [0.103, -0.014, 0.283], 'sk_greave_strap_b');
  limb(Wood, 6, 0.06, 0.058, [-0.097, -0.004, 0.435], [-0.096, -0.002, 0.468], 'sk_thigh_strap');

  // ---- Pelvis, belt, buckle, pouch ----
  shape(Bone, [0.235, 0.14, 0.105], [0, 0.0, 0.548], null,
    (c) => { if (c.z < 0) { c.x *= 0.72; c.y *= 0.85; } }, 0.028, 'sk_pelvis');
  cone(Wood, 8, 0.152, 0.146, 0.052, [0, 0.0, 0.598], [0, 0, 0.3927], 'sk_belt', [1.04, 0.80, 1]);
  box(Steel, [0.076, 0.03, 0.068], [0, -0.122, 0.598], null, 0, 'sk_buckle');
  box(Rust, [0.04, 0.02, 0.034], [0, -0.137, 0.598], null, 0, 'sk_buckle_in');
  shape(Wood, [0.072, 0.052, 0.085], [0.128, -0.082, 0.556], [0.05, 0, 0.28], null, 0, 'sk_pouch');

  // ---- Spine, dark ribcage cavity, sternum, 5 pairs of curved ribs ----
  limb(Bone, 6, 0.037, 0.031, [0, 0.045, 0.555], [0, 0.048, 0.855], 'sk_spine');
  ico(Socket, [0.10, 0.075, 0.145], [0, 0.0, 0.715], null, 1, 'sk_cavity');
  box(Bone, [0.05, 0.034, 0.20], [0, -0.106, 0.722], null, 0, 'sk_sternum');
  cone(Bone, 4, 0.002, 0.02, 0.055, [0, -0.106, 0.598], null, 'sk_xiphoid');
  const ribZ = [0.625, 0.668, 0.711, 0.754, 0.797];
  const ribW = [0.84, 0.93, 1.0, 1.05, 1.0];
  for (let i = 0; i < ribZ.length; i++) {
    const z = ribZ[i], w = ribW[i];
    for (const sx of [-1, 1]) {
      box(Bone, [0.03, 0.15 * w, 0.026], [sx * 0.116 * w, 0.025, z], [0, 0, sx * 0.10], 0, 'sk_rib_side');
      box(Bone, [0.112 * w, 0.028, 0.026], [sx * 0.064 * w, -0.088, z - 0.003], [0, 0, sx * 0.52], 0, 'sk_rib_front');
    }
  }
  // back vertebrae + scapulae + clavicles + shoulder joints
  for (let i = 0; i < 5; i++) {
    box(Bone, [0.036, 0.05, 0.03], [0, 0.088, 0.60 + i * 0.058], [0.45, 0, 0], 0, 'sk_spinous');
  }
  for (const sx of [-1, 1]) {
    shape(Bone, [0.10, 0.03, 0.145], [sx * 0.128, 0.092, 0.792], [0.10, sx * -0.22, sx * -0.32], null, 0, 'sk_scapula');
    strut(Bone, [sx * 0.028, -0.032, 0.85], [sx * 0.188, -0.006, 0.843], 0.038, 0.038, 0, 'sk_clavicle', [0, 0, 1]);
    ico(Bone, [0.056, 0.056, 0.056], [sx * 0.203, 0.0, 0.835], null, 1, 'sk_shoulder');
  }

  // ---- Neck + detailed skull (brow, sockets, glow, cheekbones, teeth rows, jaw) ----
  limb(Bone, 6, 0.033, 0.031, [0, 0.005, 0.862], [0, -0.012, 0.895], 'sk_neck');
  ico(Bone, [0.112, 0.112, 0.108], [0, -0.03, 0.94], null, 2, 'sk_cranium');
  for (const sx of [-1, 1]) {
    box(Bone, [0.062, 0.036, 0.026], [sx * 0.05, -0.129, 0.975], [0.12, 0, sx * 0.14], 0, 'sk_brow');
    ico(Socket, [0.036, 0.022, 0.038], [sx * 0.048, -0.128, 0.946], null, 1, 'sk_socket');
    ico(Glow, [0.017, 0.014, 0.018], [sx * 0.048, -0.143, 0.944], null, 1, 'sk_eye');
    box(Bone, [0.052, 0.045, 0.028], [sx * 0.079, -0.106, 0.912], [0, 0, sx * -0.35], 0, 'sk_cheek');
    box(Bone, [0.026, 0.064, 0.084], [sx * 0.066, -0.048, 0.868], [0.12, 0, 0], 0, 'sk_jaw_ramus');
  }
  ico(Socket, [0.026, 0.018, 0.032], [0, -0.134, 0.905], null, 1, 'sk_nasal');
  shape(Bone, [0.11, 0.085, 0.052], [0, -0.094, 0.882], null, dTaperBot(0.9, 0.92), 0.014, 'sk_maxilla');
  box(Socket, [0.104, 0.03, 0.034], [0, -0.118, 0.861], null, 0, 'sk_mouth');
  for (const x of [-0.045, -0.027, -0.009, 0.009, 0.027, 0.045]) {
    box(Bone, [0.0135, 0.017, 0.032], [x, -0.135, 0.878], null, 0, 'sk_tooth_u');
  }
  shape(Bone, [0.10, 0.088, 0.036], [0, -0.086, 0.839], null, null, 0.012, 'sk_mandible');
  for (const x of [-0.036, -0.012, 0.012, 0.036]) {
    box(Bone, [0.014, 0.016, 0.027], [x, -0.133, 0.846], null, 0, 'sk_tooth_l');
  }

  // ---- Rusted open spangenhelm: dome, steel band, nasal bar, cheek guards, ridge ----
  ico(Rust, [0.128, 0.132, 0.084], [0, 0.002, 0.983], null, 2, 'sk_helm_dome');
  cone(Steel, 8, 0.137, 0.131, 0.042, [0, 0.004, 0.985], [-0.07, 0, 0.3927], 'sk_helm_band');
  box(Steel, [0.026, 0.03, 0.082], [0, -0.138, 0.966], [-0.10, 0, 0], 0, 'sk_helm_nasal');
  for (const sx of [-1, 1]) {
    shape(Rust, [0.03, 0.092, 0.088], [sx * 0.113, -0.048, 0.912], [0, 0, sx * -0.18], null, 0, 'sk_helm_cheek');
    box(Steel, [0.022, 0.02, 0.022], [sx * 0.062, -0.126, 0.988], [-0.07, 0, 0], 0, 'sk_helm_rivet_a');
  }
  box(Steel, [0.03, 0.085, 0.022], [0, 0.0, 1.057], [0.03, 0, 0], 0, 'sk_helm_ridge_c');
  box(Steel, [0.03, 0.075, 0.022], [0, -0.068, 1.040], [0.58, 0, 0], 0, 'sk_helm_ridge_f');
  box(Steel, [0.03, 0.075, 0.022], [0, 0.068, 1.040], [-0.58, 0, 0], 0, 'sk_helm_ridge_b');
  // ragged blue-grey cloth tail at the back of the helm
  shape(Cloth, [0.075, 0.028, 0.17], [0.03, 0.118, 0.905], [-0.30, 0, 0.08], dTaperBot(0.7, 1), 0, 'sk_helm_tail_a');
  shape(Cloth, [0.05, 0.026, 0.125], [-0.035, 0.114, 0.92], [-0.34, 0, -0.10], dTaperBot(0.6, 1), 0, 'sk_helm_tail_b');

  // ---- Rusted layered pauldron on shield-side shoulder (+X) with studs ----
  shape(Rust, [0.175, 0.215, 0.088], [0.242, 0.0, 0.855], [0, 0.40, 0], dTaperBot(0.82, 0.86), 0.028, 'sk_pauldron');
  shape(Steel, [0.145, 0.19, 0.06], [0.288, 0.0, 0.792], [0, 0.64, 0], dTaperBot(0.8, 0.85), 0.02, 'sk_pauldron_lame');
  for (const ly of [-0.06, 0.06]) {
    box(Steel, [0.028, 0.028, 0.022], l2w([0.242, 0.0, 0.855], [0, 0.40, 0], [0.02, ly, 0.042]), [0, 0.40, 0], 0, 'sk_pauldron_stud');
  }

  // ---- Blue-grey one-shoulder half cape (right shoulder -X) + shoulder wrap ----
  const capY = (z) => 0.112 + (0.86 - z) * 0.17;
  const cp = (x, z) => [x, capY(z), z];
  plate(Cloth, [
    cp(-0.238, 0.832), cp(-0.035, 0.858), cp(-0.005, 0.66),
    cp(-0.04, 0.515), cp(-0.088, 0.585), cp(-0.13, 0.445), cp(-0.175, 0.54),
    cp(-0.218, 0.46), cp(-0.252, 0.60),
  ], [0, 0.026, 0], 0, 'sk_halfcape');
  shape(Cloth, [0.17, 0.205, 0.06], [-0.198, 0.005, 0.865], [0, -0.34, 0], null, 0, 'sk_shoulder_wrap');
  ico(Steel, [0.026, 0.03, 0.026], l2w([-0.198, 0.005, 0.865], [0, -0.34, 0], [0.0, -0.088, 0.026]), null, 1, 'sk_shoulder_pin');

  // ---- Leather baldric across the ribcage (two segments + steel ring) ----
  strut(Wood, [-0.165, -0.048, 0.856], [-0.012, -0.118, 0.742], 0.028, 0.05, 0, 'sk_baldric_a', [0, 0, 1]);
  strut(Wood, [-0.012, -0.118, 0.742], [0.138, -0.122, 0.602], 0.028, 0.05, 0, 'sk_baldric_b', [0, 0, 1]);
  boxOriented(Steel, [0.06, 0.024, 0.06], [-0.012, -0.14, 0.742], [-0.55, -0.835, 0], [0, 0, 1], [-0.835, 0.55, 0], 0, 'sk_baldric_ring');

  // ---- Tattered blue-grey belt sash: knot + ragged front panels ----
  shape(Cloth, [0.09, 0.07, 0.07], [0.142, -0.062, 0.592], [0, 0, 0.3], null, 0, 'sk_sash_knot');
  plate(Cloth, [
    [0.05, -0.100, 0.588], [0.165, -0.080, 0.588],
    [0.172, -0.104, 0.43], [0.142, -0.108, 0.485], [0.112, -0.110, 0.365], [0.078, -0.106, 0.47], [0.038, -0.102, 0.445],
  ], [0.0, 0.02, 0.0], 0, 'sk_sash_front');
  plate(Cloth, [
    [-0.105, -0.100, 0.588], [-0.03, -0.110, 0.588],
    [-0.035, -0.100, 0.455], [-0.06, -0.102, 0.505], [-0.082, -0.100, 0.425], [-0.10, -0.098, 0.49],
  ], [0, 0.02, 0], 0, 'sk_rag_front_b');

  // ---- Right arm (-X) holding chipped arming sword ----
  const shR = [-0.205, 0.0, 0.835], elR = [-0.292, -0.062, 0.705], haR = [-0.292, -0.205, 0.625];
  limb(Bone, 6, 0.037, 0.034, shR, elR, 'sk_uparm_r');
  ico(Bone, [0.048, 0.048, 0.048], elR, null, 1, 'sk_elbow_r');
  limb(Bone, 6, 0.034, 0.028, elR, haR, 'sk_forearm_r');
  limb(Bone, 6, 0.018, 0.016, [elR[0] + 0.028, elR[1] + 0.008, elR[2] - 0.004], [haR[0] + 0.026, haR[1] + 0.008, haR[2]], 'sk_ulna_r');
  ico(Bone, [0.05, 0.052, 0.056], [haR[0], haR[1] - 0.005, haR[2] - 0.004], null, 1, 'sk_hand_r');
  for (const dz of [-0.02, 0.0, 0.02]) {
    box(Bone, [0.064, 0.042, 0.019], [-0.295, -0.226, 0.622 + dz], null, 0, 'sk_finger_r');
  }

  // ---- Left arm (+X) behind the round shield, leather bracer ----
  const shL = [0.205, 0.0, 0.835], elL = [0.288, -0.045, 0.705], haL = [0.235, -0.19, 0.652];
  limb(Bone, 6, 0.037, 0.034, shL, elL, 'sk_uparm_l');
  ico(Bone, [0.048, 0.048, 0.048], elL, null, 1, 'sk_elbow_l');
  limb(Bone, 6, 0.034, 0.028, elL, haL, 'sk_forearm_l');
  limb(Bone, 6, 0.018, 0.016, [elL[0] - 0.028, elL[1] + 0.008, elL[2] - 0.004], [haL[0] - 0.026, haL[1] + 0.004, haL[2]], 'sk_ulna_l');
  strut(Wood, lerp3(elL, haL, 0.34), lerp3(elL, haL, 0.78), 0.052, 0.056, 0, 'sk_bracer_l', [0, 0, 1]);
  ico(Bone, [0.05, 0.052, 0.056], [haL[0], haL[1] - 0.006, haL[2] - 0.004], null, 1, 'sk_hand_l');

  // ---- Chipped arming sword (notched polygon blade, rust guard, wrapped grip) ----
  const gx = -0.295, gy = -0.226;
  limb(Wood, 6, 0.024, 0.024, [gx, gy, 0.548], [gx, gy, 0.676], 'sk_grip');
  limb(Steel, 6, 0.028, 0.028, [gx, gy, 0.662], [gx, gy, 0.680], 'sk_grip_collar');
  ico(Steel, [0.04, 0.04, 0.044], [gx, gy, 0.538], null, 1, 'sk_pommel');
  shape(Rust, [0.176, 0.052, 0.038], [gx, gy, 0.690], null,
    (c) => { c.z -= Math.max(0, Math.abs(c.x) - 0.25) * 0.55; }, 0, 'sk_guard');
  for (const sx of [-1, 1]) box(Steel, [0.034, 0.058, 0.042], [gx + sx * 0.086, gy, 0.688], null, 0, 'sk_guard_tip');
  plate(Steel, [
    [-0.336, gy, 0.702], [-0.256, gy, 0.702], [-0.252, gy, 0.81], [-0.256, gy, 0.92], [-0.270, gy, 0.985],
    [-0.306, gy, 1.040], [-0.328, gy, 0.985], [-0.348, gy, 0.952], [-0.340, gy, 0.90], [-0.316, gy, 0.875],
    [-0.344, gy, 0.848], [-0.342, gy, 0.775], [-0.320, gy, 0.757], [-0.340, gy, 0.726],
  ], [0, 0.026, 0], 0, 'sk_blade');
  // rust patch on the blade face
  plate(Rust, [
    [-0.324, gy - 0.004, 0.715], [-0.286, gy - 0.004, 0.72], [-0.282, gy - 0.004, 0.775],
    [-0.305, gy - 0.004, 0.79], [-0.328, gy - 0.004, 0.76],
  ], [0, 0.008, 0], 0, 'sk_blade_rust');

  // ---- Weathered round shield with steel rim, planks, boss, bone sigil, patch ----
  const a = 0.24;
  const C = [0.20, -0.232, 0.64];
  const n = [Math.sin(a), -Math.cos(a), 0];
  const nn = [-n[0], -n[1], 0];
  const u = [Math.cos(a), Math.sin(a), 0];
  const v = [0, 0, 1];
  const shw = (lu, lv, ln) => [
    C[0] + u[0] * lu + n[0] * ln,
    C[1] + u[1] * lu + n[1] * ln,
    C[2] + lv,
  ];
  cone(Steel, 10, 0.208, 0.198, 0.03, C, [Math.PI / 2, 0, a], 'sk_shield_rim');
  const D = 0.014;
  cone(Wood, 10, 0.176, 0.170, 0.036, shw(0, 0, D), [Math.PI / 2, 0, a], 'sk_shield_wood');
  for (const lu of [-0.06, 0.06]) {
    boxOriented(Socket, [0.011, 0.012, 0.285], shw(lu, 0, D + 0.024), u, nn, v, 0, 'sk_shield_seam');
  }
  cone(Rust, 8, 0.09, 0.078, 0.024, shw(0, 0, D + 0.026), [Math.PI / 2, 0, a], 'sk_shield_boss_ring');
  ico(Steel, [0.06, 0.042, 0.06], shw(0, 0, D + 0.038), [Math.PI / 2, 0, a], 1, 'sk_shield_boss');
  for (let i = 0; i < 4; i++) {
    const ang = Math.PI / 4 + i * Math.PI / 2;
    const rr = [u[0] * Math.cos(ang) + v[0] * Math.sin(ang), u[1] * Math.cos(ang) + v[1] * Math.sin(ang), Math.sin(ang)];
    const tt = [u[0] * -Math.sin(ang) + v[0] * Math.cos(ang), u[1] * -Math.sin(ang) + v[1] * Math.cos(ang), Math.cos(ang)];
    boxOriented(Steel, [0.026, 0.022, 0.026], shw(0.191 * Math.cos(ang), 0.191 * Math.sin(ang), 0.014), rr, n, tt, 0, 'sk_shield_rivet');
  }
  // bone-white sigil: diamond above the boss + downward chevron below
  const ff = (lu, lv) => shw(lu, lv, 0.034);
  const NOFF = [n[0] * 0.014, n[1] * 0.014, 0];
  plate(Bone, [ff(0, 0.160), ff(0.036, 0.128), ff(0, 0.096), ff(-0.036, 0.128)], NOFF, 0, 'sk_emblem_dia');
  strut(Bone, ff(0.0, -0.152), ff(0.112, -0.04), 0.024, 0.042, 0, 'sk_emblem_bar_r', n);
  strut(Bone, ff(0.0, -0.152), ff(-0.112, -0.04), 0.024, 0.042, 0, 'sk_emblem_bar_l', n);
  // crack on the wood face + riveted iron patch over a rim break
  strut(Socket, shw(0.088, -0.10, 0.036), shw(0.115, -0.128, 0.036), 0.014, 0.012, 0, 'sk_shield_crack', n);
  const pAng = -0.66;
  const rad = [u[0] * Math.cos(pAng) + v[0] * Math.sin(pAng), u[1] * Math.cos(pAng) + v[1] * Math.sin(pAng), v[2] * Math.sin(pAng)];
  const tan = [u[0] * -Math.sin(pAng) + v[0] * Math.cos(pAng), u[1] * -Math.sin(pAng) + v[1] * Math.cos(pAng), v[2] * Math.cos(pAng)];
  const pc = shw(0.192 * Math.cos(pAng), 0.192 * Math.sin(pAng), 0.02);
  boxOriented(Steel, [0.078, 0.02, 0.086], pc, tan, n, rad, 0, 'sk_shield_patch');
  boxOriented(Steel, [0.026, 0.022, 0.026], shw(0.192 * Math.cos(pAng), 0.192 * Math.sin(pAng), 0.02), tan, n, rad, 0, 'sk_shield_patch_rivet');
}

// ===========================================================================
// 2. mini_goblin_shaman — wild forest-green / bone / red witch-doctor
//    Distinct from Zogzog (ochre/teal palette, skull face mask, antlers, green
//    orb on a skull staff, staff in the other hand, no visible face) and from
//    the old class mini (skull mask, giant green hand orb, green staff orb).
//    Here: visible mossy-green goblin face with hooked nose, amber eyes, tusks
//    and red war paint; dark curled-horn ram skull + wide layered feather
//    headdress; tan fur mantle, leather pauldron, forest-green ragged robes
//    with red trim & sash, charm bag + leather pouch + hip skull + bone
//    necklace; gnarled forked staff cradling a glowing red-orange fetish orb;
//    raised hand gripping a horned bone rattle with red ribbons.
// ===========================================================================

function buildGoblinShaman() {
  const Skin = makeMat('GsSkin', '#6f8f45', 0.72, 0.0);
  const Forest = makeMat('GsForest', '#2f4b32', 0.88, 0.0);
  const Bone = makeMat('GsBone', '#e3d6b6', 0.52, 0.04);
  const Red = makeMat('GsRed', '#b33a2a', 0.68, 0.0);
  const Leather = makeMat('GsLeather', '#8a6a44', 0.92, 0.0);
  const Wood = makeMat('GsWood', '#4a3322', 0.84, 0.0);
  const Glow = makeMat('GsGlow', '#d4451a', 0.30, 0.0, '#ff2400', 1.15);

  // ---- Bare clawed goblin feet + wrapped shins ----
  for (const sx of [-1, 1]) {
    const fx = sx * 0.115;
    shape(Skin, [0.125, 0.20, 0.08], [fx, -0.11, 0.04], null,
      (c) => { if (c.z > 0) { c.x *= 0.82; c.y *= 0.85; } }, 0, 'gs_foot');
    for (const dx of [-0.042, 0, 0.042]) {
      shape(Skin, [0.038, 0.075, 0.044], [fx + dx, -0.222 + Math.abs(dx) * 0.45, 0.024], null,
        (c) => { if (c.z > 0) c.y *= 0.8; }, 0, 'gs_toe');
      cone(Bone, 3, 0.018, 0.002, 0.06, [fx + dx, -0.276 + Math.abs(dx) * 0.45, 0.028], [1.30, 0, 0], 'gs_claw');
    }
    const shA = [fx, -0.03, 0.075], shB = [sx * 0.105, -0.01, 0.30];
    limb(Skin, 6, 0.054, 0.06, shA, shB, 'gs_shin');
    cylBetween(Wood, 5, 0.068, 0.064, lerp3(shA, shB, 0.12), lerp3(shA, shB, 0.28), 'gs_wrap_a');
  }

  // ---- Layered skirt with red hem band + ragged hem tatters ----
  cone(Forest, 8, 0.278, 0.16, 0.42, [0, 0.01, 0.32], [0, 0, 0.3927], 'gs_skirt', [1, 0.88, 1]);
  cone(Red, 8, 0.272, 0.256, 0.042, [0, 0.012, 0.19], [0, 0, 0.3927], 'gs_hem_trim', [1, 0.88, 1]);
  const tatMats = [Forest, Forest, Leather, Red, Forest, Leather, Forest, Forest];
  for (let i = 0; i < 8; i++) {
    const ang = (i / 8) * Math.PI * 2 + 0.4;
    const tx = Math.cos(ang) * 0.248, ty = 0.011 + Math.sin(ang) * 0.218;
    if (ty < -0.10 && Math.abs(tx) < 0.11) continue;
    cone(tatMats[i], 4, 0.064, 0.0, 0.15, [tx, ty, 0.10], [Math.PI, 0, ang], 'gs_tatter');
  }
  // long ragged red front sash over the skirt
  plate(Red, [
    [-0.075, -0.145, 0.552], [0.06, -0.145, 0.552],
    [0.072, -0.184, 0.36], [0.07, -0.205, 0.265], [0.036, -0.208, 0.34], [0.004, -0.210, 0.245],
    [-0.032, -0.207, 0.335], [-0.072, -0.196, 0.275], [-0.082, -0.178, 0.37],
  ], [0, -0.016, 0], 0, 'gs_sash_front');

  // ---- Hunched robed torso (8-sided loft, flat front) ----
  ringLoft(Forest, [
    { z: 0.52, rx: 0.175, ry: 0.142, cy: 0.005 },
    { z: 0.61, rx: 0.188, ry: 0.148, cy: -0.006 },
    { z: 0.70, rx: 0.20, ry: 0.153, cy: -0.024 },
    { z: 0.78, rx: 0.186, ry: 0.138, cy: -0.05 },
    { z: 0.83, rx: 0.11, ry: 0.098, cy: -0.065 },
  ], 8, 'gs_torso', Math.PI / 8);

  // ---- Tan fur mantle: hump, shoulders, front lapels ----
  ico(Leather, [0.235, 0.165, 0.10], [0, 0.085, 0.80], null, 1, 'gs_fur_hump');
  ico(Leather, [0.15, 0.155, 0.095], [0.185, 0.01, 0.80], null, 1, 'gs_fur_l');
  ico(Leather, [0.14, 0.15, 0.09], [-0.185, 0.015, 0.795], null, 1, 'gs_fur_r');
  for (const sx of [-1, 1]) {
    ico(Leather, [0.095, 0.075, 0.13], [sx * 0.148, -0.118, 0.755], [0.16, 0, sx * -0.35], 1, 'gs_fur_lapel');
  }
  // chunky leather pauldron on raised-arm shoulder (+X) with bone studs
  ico(Leather, [0.118, 0.128, 0.072], [0.238, -0.005, 0.825], [0, 0.35, 0], 1, 'gs_pauldron');
  for (const ly of [-0.055, 0.055]) {
    box(Bone, [0.03, 0.03, 0.024], l2w([0.238, -0.005, 0.825], [0, 0.35, 0], [0.0, ly, 0.066]), [0, 0.35, 0], 0, 'gs_pauldron_stud');
  }

  // ---- Rope belt, charm bag, leather pouch, hip skull, feather ----
  cone(Wood, 8, 0.19, 0.182, 0.048, [0, -0.002, 0.548], [0, 0, 0.3927], 'gs_rope_belt', [1, 0.82, 1]);
  shape(Red, [0.058, 0.05, 0.075], [-0.118, -0.135, 0.505], [0.08, 0, 0.18], null, 0, 'gs_charm_bag');
  cylBetween(Wood, 3, 0.03, 0.028, [-0.115, -0.134, 0.538], [-0.114, -0.135, 0.558], 'gs_charm_tie');
  shape(Leather, [0.088, 0.062, 0.10], [0.155, -0.085, 0.475], [0.06, 0, -0.30], null, 0, 'gs_pouch');
  box(Wood, [0.09, 0.066, 0.024], [0.152, -0.09, 0.512], [0.06, 0, -0.30], 0, 'gs_pouch_flap');
  box(Bone, [0.03, 0.024, 0.03], [0.137, -0.126, 0.498], [0, 0, 0.6], 0, 'gs_pouch_toggle');
  // hip skull trophy on the left side with hanging red feather
  ico(Bone, [0.05, 0.046, 0.052], [-0.172, 0.005, 0.495], null, 1, 'gs_hip_skull');
  box(Bone, [0.04, 0.04, 0.03], [-0.176, -0.012, 0.462], null, 0, 'gs_hip_skull_jaw');
  box(Wood, [0.02, 0.02, 0.022], [-0.19, -0.034, 0.502], null, 0, 'gs_hip_skull_eye_a');
  box(Wood, [0.02, 0.02, 0.022], [-0.164, -0.04, 0.502], null, 0, 'gs_hip_skull_eye_b');
  feather(Red, [-0.192, -0.012, 0.452], [2.95, 0.25, 0], 0.11, 0.038, 0.016, 'gs_hip_feather');

  // ---- Bone-bead necklace with red charm pouch + two fangs ----
  const nk = (t) => {
    const s = Math.sin(t * Math.PI);
    return [-0.125 + 0.25 * t, -0.150 - s * 0.045, 0.815 - s * 0.062];
  };
  for (const t of [0.12, 0.30, 0.70, 0.88]) {
    ico(Bone, [0.023, 0.02, 0.025], nk(t), null, 1, 'gs_neck_bead');
  }
  shape(Red, [0.054, 0.036, 0.062], [0, -0.198, 0.735], [0.1, 0, 0], null, 0, 'gs_neck_pouch');
  box(Wood, [0.058, 0.022, 0.02], [0, -0.196, 0.764], null, 0, 'gs_neck_pouch_tie');
  for (const sx of [-1, 1]) {
    box(Bone, [0.032, 0.03, 0.032], [sx * 0.052, -0.192, 0.742], null, 0, 'gs_neck_bead_s');
    cone(Bone, 4, 0.002, 0.018, 0.062, [sx * 0.055, -0.194, 0.708], null, 'gs_neck_fang');
  }

  // ---- Ragged forest-green back cape with red stripe + tied feather trophies ----
  const capeY = (z) => 0.150 + (0.79 - z) * 0.11;
  const cpt = (x, z) => [x, capeY(z), z];
  plate(Forest, [
    cpt(-0.19, 0.795), cpt(0.19, 0.795), cpt(0.225, 0.60),
    cpt(0.215, 0.30), cpt(0.135, 0.375), cpt(0.065, 0.235), cpt(-0.01, 0.355),
    cpt(-0.095, 0.245), cpt(-0.165, 0.365), cpt(-0.225, 0.305), cpt(-0.235, 0.60),
  ], [0, 0.026, 0], 0, 'gs_cape');
  const cptB = (x, z) => [x, capeY(z) + 0.026, z];
  plate(Red, [
    cptB(-0.202, 0.615), cptB(0.202, 0.615), cptB(0.208, 0.56), cptB(-0.21, 0.56),
  ], [0, 0.012, 0], 0, 'gs_cape_stripe');
  feather(Red, [-0.10, capeY(0.668) + 0.036, 0.668], [2.95, -0.35, 0], 0.13, 0.044, 0.018, 'gs_cape_feather_a');
  feather(Bone, [-0.05, capeY(0.688) + 0.034, 0.688], [2.95, -0.15, 0], 0.115, 0.04, 0.018, 'gs_cape_feather_b');
  box(Bone, [0.05, 0.026, 0.05], [-0.073, capeY(0.708) + 0.03, 0.708], [0, 0, 0.6], 0, 'gs_cape_clasp');

  // ---- Staff arm (-X): sleeve, red cuff, wrapped forearm, bone bracelet, gripping hand ----
  const shS = [-0.19, -0.025, 0.765], elS = [-0.292, -0.088, 0.665], haS = [-0.266, -0.19, 0.712];
  limb(Forest, 6, 0.062, 0.056, shS, elS, 'gs_sleeve_s');
  limb(Red, 6, 0.066, 0.062, lerp3(shS, elS, 0.72), lerp3(shS, elS, 0.94), 'gs_cuff_s');
  ico(Skin, [0.06, 0.06, 0.06], elS, null, 1, 'gs_elbow_s');
  limb(Skin, 6, 0.058, 0.05, elS, haS, 'gs_forearm_s');
  cylBetween(Leather, 5, 0.068, 0.064, lerp3(elS, haS, 0.20), lerp3(elS, haS, 0.42), 'gs_wrap_s_a');
  cylBetween(Wood, 5, 0.064, 0.06, lerp3(elS, haS, 0.46), lerp3(elS, haS, 0.64), 'gs_wrap_s_b');
  cylBetween(Bone, 5, 0.06, 0.058, lerp3(elS, haS, 0.78), lerp3(elS, haS, 0.92), 'gs_brace_s');
  ico(Skin, [0.058, 0.06, 0.062], [haS[0], haS[1] - 0.01, haS[2]], null, 1, 'gs_hand_s');
  for (const dz of [-0.022, 0, 0.022]) {
    box(Skin, [0.08, 0.045, 0.022], [-0.268, -0.226, 0.712 + dz], null, 0, 'gs_finger_s');
  }

  // ---- Raised arm (+X): sleeve, red cuff, wraps, bracelet, hand + bone rattle ----
  const shR = [0.19, -0.03, 0.765], elR = [0.30, -0.062, 0.708], haR = [0.318, -0.195, 0.80];
  limb(Forest, 6, 0.062, 0.056, shR, elR, 'gs_sleeve_r');
  limb(Red, 6, 0.066, 0.062, lerp3(shR, elR, 0.72), lerp3(shR, elR, 0.94), 'gs_cuff_r');
  ico(Skin, [0.06, 0.06, 0.06], elR, null, 1, 'gs_elbow_r');
  limb(Skin, 6, 0.058, 0.05, elR, haR, 'gs_forearm_r');
  cylBetween(Leather, 5, 0.068, 0.064, lerp3(elR, haR, 0.20), lerp3(elR, haR, 0.42), 'gs_wrap_r_a');
  cylBetween(Wood, 5, 0.064, 0.06, lerp3(elR, haR, 0.46), lerp3(elR, haR, 0.64), 'gs_wrap_r_b');
  cylBetween(Bone, 5, 0.06, 0.058, lerp3(elR, haR, 0.78), lerp3(elR, haR, 0.92), 'gs_brace_r');
  ico(Skin, [0.058, 0.06, 0.064], [haR[0], haR[1] - 0.006, haR[2]], null, 1, 'gs_hand_r');
  // horned bone rattle wand with red ribbons
  const RB = [0.318, -0.205, 0.79], RT = [0.352, -0.242, 0.925];
  limb(Wood, 3, 0.018, 0.015, RB, RT, 'gs_rattle_handle');
  for (const t of [0.18, 0.38, 0.58]) {
    const p = lerp3(RB, RT, t);
    box(Skin, [0.075, 0.045, 0.024], [p[0] - 0.002, p[1] - 0.012, p[2]], [0, 0, 0.3], 0, 'gs_finger_r');
  }
  const RH = lerp3(RB, RT, 1.04);
  ico(Bone, [0.04, 0.044, 0.04], RH, null, 1, 'gs_rattle_skull');
  shape(Bone, [0.034, 0.045, 0.03], [RH[0], RH[1] - 0.022, RH[2] - 0.02], [0.35, 0, 0], null, 0, 'gs_rattle_snout');
  box(Wood, [0.016, 0.016, 0.018], [RH[0] - 0.019, RH[1] - 0.046, RH[2] + 0.006], null, 0, 'gs_rattle_eye_a');
  box(Wood, [0.016, 0.016, 0.018], [RH[0] + 0.019, RH[1] - 0.046, RH[2] + 0.006], null, 0, 'gs_rattle_eye_b');
  for (const sx of [-1, 1]) {
    cone(Bone, 3, 0.015, 0.002, 0.05, [RH[0] + sx * 0.028, RH[1] + 0.008, RH[2] + 0.028], [0, sx * 0.95, 0], 'gs_rattle_horn');
  }
  plate(Red, [
    [0.322, -0.232, 0.895], [0.345, -0.236, 0.895], [0.372, -0.205, 0.79], [0.352, -0.20, 0.815],
    [0.338, -0.21, 0.755], [0.325, -0.21, 0.82],
  ], [0.0, -0.012, 0.0], 0, 'gs_rattle_ribbon');

  // ---- Head: mossy goblin face, hooked nose, amber eyes, tusks, red war paint ----
  limb(Skin, 6, 0.062, 0.058, [0, -0.04, 0.825], [0, -0.09, 0.875], 'gs_neck');
  ico(Skin, [0.108, 0.108, 0.098], [0, -0.105, 0.90], null, 2, 'gs_cranium');
  shape(Skin, [0.15, 0.10, 0.075], [0, -0.168, 0.858], null, dTaperTop(0.84, 0.92), 0.026, 'gs_jaw');
  box(Wood, [0.118, 0.03, 0.036], [0, -0.212, 0.853], null, 0, 'gs_mouth');
  for (const x of [-0.018, 0, 0.018]) {
    box(Bone, [0.017, 0.017, 0.024], [x, -0.228, 0.846], null, 0, 'gs_tooth_low');
  }
  for (const sx of [-1, 1]) {
    cone(Bone, 4, 0.02, 0.003, 0.08, [sx * 0.06, -0.234, 0.88], [0.14, sx * 0.12, 0], 'gs_tusk');
    cone(Bone, 4, 0.013, 0.002, 0.036, [sx * 0.036, -0.232, 0.86], [Math.PI, 0, 0], 'gs_fang_up');
    box(Wood, [0.068, 0.03, 0.046], [sx * 0.048, -0.186, 0.918], [0, 0, sx * 0.15], 0, 'gs_eye_socket');
    ico(Glow, [0.023, 0.016, 0.017], [sx * 0.048, -0.204, 0.917], null, 1, 'gs_eye');
    box(Skin, [0.08, 0.05, 0.032], [sx * 0.052, -0.193, 0.946], [0.1, -sx * 0.36, 0], 0, 'gs_brow');
    box(Red, [0.02, 0.02, 0.055], [sx * 0.086, -0.176, 0.878], [0, 0, sx * 0.35], 0, 'gs_cheek_paint');
    cone(Skin, 4, 0.062, 0.004, 0.21, [sx * 0.183, -0.09, 0.936], [0, sx * 1.22, 0], 'gs_ear', [1, 0.5, 1]);
  }
  // big hooked goblin nose
  box(Skin, [0.052, 0.058, 0.072], [0, -0.20, 0.922], [0.20, 0, 0], 0, 'gs_nose_bridge');
  shape(Skin, [0.06, 0.10, 0.062], [0, -0.25, 0.906], [0.30, 0, 0],
    (c) => { if (c.y > 0) c.x *= 0.8; }, 0.018, 'gs_nose');
  cone(Skin, 4, 0.025, 0.006, 0.06, [0, -0.302, 0.889], [2.08, 0, 0], 'gs_nose_tip', [1, 0.85, 1]);
  // bone ear bead + hanging red ear feather on the +X ear
  box(Bone, [0.036, 0.036, 0.036], [0.255, -0.095, 0.912], [0.3, 0, 0.6], 0, 'gs_ear_bead');
  feather(Red, [0.262, -0.098, 0.895], [2.95, -0.35, 0], 0.115, 0.04, 0.016, 'gs_ear_feather');

  // ---- Headdress: horned ram skull + wide layered feather fan ----
  ico(Bone, [0.08, 0.09, 0.066], [0, -0.085, 0.998], null, 2, 'gs_skull');
  shape(Bone, [0.062, 0.09, 0.06], [0, -0.163, 0.975], [0.38, 0, 0],
    (c) => { if (c.y < 0) c.x *= 0.7; }, 0, 'gs_skull_snout');
  for (const sx of [-1, 1]) {
    box(Wood, [0.03, 0.03, 0.032], [sx * 0.034, -0.162, 1.0], [0, 0, sx * 0.2], 0, 'gs_skull_eye');
    const h0 = [sx * 0.062, -0.026, 1.025], h1 = [sx * 0.125, -0.024, 1.036];
    const h2 = [sx * 0.176, -0.026, 0.998];
    cylBetween(Wood, 5, 0.038, 0.031, h0, h1, 'gs_horn_a');
    cylBetween(Wood, 5, 0.031, 0.025, h1, h2, 'gs_horn_b');
    cylBetween(Bone, 5, 0.024, 0.002, h2, [sx * 0.142, -0.062, 0.90], 'gs_horn_tip');
  }
  // layered feather fan behind the skull
  // wide winged fan: outer tan, mid bone, red wing pairs + tall red pair + bone crest
  feather(Leather, [0.065, 0.03, 0.945], [-0.22, 1.47, 0], 0.172, 0.056, 0.022, 'gs_feather_out_r');
  feather(Leather, [-0.065, 0.03, 0.945], [-0.22, -1.47, 0], 0.172, 0.056, 0.022, 'gs_feather_out_l');
  feather(Bone, [0.06, 0.022, 0.96], [-0.24, 1.28, 0], 0.17, 0.056, 0.022, 'gs_feather_mid_r');
  feather(Bone, [-0.06, 0.022, 0.96], [-0.24, -1.28, 0], 0.17, 0.056, 0.022, 'gs_feather_mid_l');
  feather(Red, [0.055, 0.026, 0.975], [-0.255, 1.35, 0], 0.195, 0.062, 0.022, 'gs_feather_wing_r');
  feather(Red, [-0.055, 0.026, 0.975], [-0.255, -1.35, 0], 0.195, 0.062, 0.022, 'gs_feather_wing_l');
  feather(Red, [0.045, 0.03, 0.96], [-0.466, 0.627, 0], 0.13, 0.058, 0.022, 'gs_feather_tall_r');
  feather(Red, [-0.045, 0.03, 0.96], [-0.466, -0.627, 0], 0.13, 0.058, 0.022, 'gs_feather_tall_l');
  feather(Bone, [0, 0.015, 0.965], [-0.35, 0.02, 0], 0.11, 0.06, 0.024, 'gs_feather_c');

  // ---- Gnarled forked staff cradling the glowing red-orange fetish orb ----
  const SB = [-0.315, -0.135, 0.02], ST = [-0.258, -0.205, 0.862];
  cylBetween(Wood, 5, 0.027, 0.022, SB, ST, 'gs_staff');
  ico(Wood, [0.034, 0.032, 0.04], lerp3(SB, ST, 0.24), null, 1, 'gs_staff_knot_a');
  cylBetween(Leather, 5, 0.031, 0.031, lerp3(SB, ST, 0.22), lerp3(SB, ST, 0.30), 'gs_staff_wrap_a');
  cylBetween(Red, 5, 0.033, 0.033, lerp3(SB, ST, 0.57), lerp3(SB, ST, 0.64), 'gs_staff_wrap_b');
  cylBetween(Bone, 5, 0.032, 0.032, lerp3(SB, ST, 0.31), lerp3(SB, ST, 0.335), 'gs_staff_ring');
  const O = [-0.256, -0.212, 0.968];
  const prongs = [
    [[-0.268, -0.205, 0.855], [-0.328, -0.208, 0.905], [-0.334, -0.215, 0.972], [-0.278, -0.22, 1.04]],
    [[-0.25, -0.205, 0.855], [-0.188, -0.208, 0.905], [-0.182, -0.215, 0.972], [-0.232, -0.22, 1.04]],
  ];
  for (const pr of prongs) {
    cylBetween(Wood, 5, 0.026, 0.021, pr[0], pr[1], 'gs_prong_a');
    cylBetween(Wood, 5, 0.021, 0.016, pr[1], pr[2], 'gs_prong_b');
    cylBetween(Bone, 5, 0.016, 0.002, pr[2], pr[3], 'gs_prong_claw');
  }
  ico(Glow, [0.054, 0.054, 0.058], O, null, 2, 'gs_orb');
  // dangling fang charms under the fork
  for (const [dx, dz] of [[-0.042, -0.012], [0.04, -0.016]]) {
    const p = [-0.262 + dx, -0.238, 0.872 + dz];
    cylBetween(Wood, 3, 0.006, 0.006, [-0.262 + dx * 0.4, -0.224, 0.898 + dz * 0.4], p, 'gs_charm_cord');
    cone(Bone, 4, 0.016, 0.002, 0.055, [p[0], p[1], p[2] - 0.03], [Math.PI, 0, 0], 'gs_charm_fang');
  }
  // red swallowtail banner fluttering from the shaft (toward -X)
  const rp = lerp3(SB, ST, 0.60);
  plate(Red, [
    [rp[0] - 0.01, rp[1] - 0.012, rp[2] + 0.055], [rp[0] - 0.01, rp[1] - 0.012, rp[2] - 0.02],
    [rp[0] - 0.11, rp[1] + 0.02, rp[2] - 0.075], [rp[0] - 0.085, rp[1] + 0.015, rp[2] - 0.015],
    [rp[0] - 0.10, rp[1] + 0.02, rp[2] + 0.045],
  ], [0, 0.012, 0], 0, 'gs_staff_banner');
  // tied feather charms below the orb
  feather(Red, [-0.305, -0.212, 0.835], [2.95, 0.55, 0], 0.12, 0.042, 0.018, 'gs_staff_feather_a');
  feather(Bone, [-0.308, -0.2, 0.82], [2.95, 0.80, 0], 0.09, 0.036, 0.016, 'gs_staff_feather_b');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 24;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 512;
  C.scene.render.resolution_y = 512;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('IterQaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'IterQaGround';
  const gm = makeMat('IterQaGroundMat', '#2c3440', 0.92, 0.0);
  ground.data.materials.append(gm);

  const addArea = (name, loc, target, energy, color, size) => {
    bpy.ops.object.light_add({ type: 'AREA', location: loc });
    const l = C.active_object;
    l.name = name;
    l.data.energy = energy;
    l.data.color = color;
    l.data.size = size;
    l.rotation_euler = Vector(target).sub(Vector(loc)).to_track_quat('-Z', 'Y').to_euler();
    return l;
  };
  addArea('IterQaKey', [1.9, -2.5, 2.9], [0, 0, 0.5], 190, [1.0, 0.87, 0.72], 2.4);
  addArea('IterQaFill', [-2.4, -1.4, 1.8], [0, 0, 0.5], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('IterQaRim', [-1.5, 2.5, 2.4], [0, 0, 0.55], 150, [0.72, 0.84, 1.0], 1.6);
}

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
  const byMat = {};
  for (const p of parts) {
    let tt = 0;
    for (const poly of p.data.polygons) tt += poly.vertices.length - 2;
    const k = p.name.split('_').slice(0, 2).join('_');
    byMat[k] = (byMat[k] || 0) + tt;
  }
  const top = Object.entries(byMat).sort((a, b) => b[1] - a[1]).slice(0, 40).map(([k, v]) => `${k}:${v}`).join(' ');
  const root = D.objects.new(name, D.meshes.new(name));
  C.scene.collection.objects.link(root);
  bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
  const ob = D.objects.get(name);
  for (let i = ob.material_slots.length - 1; i >= 0; i--) {
    if (!ob.material_slots[i].material) {
      ob.active_material_index = i;
      bpy.ops.object.material_slot_remove({}, { object: ob, active_object: ob, selected_objects: [ob] });
    }
  }
  const mesh = ob.data;
  mesh.calc_loop_triangles();
  const tris = mesh.loop_triangles.length;
  const matList = ob.material_slots.map((s) => s.material.name);
  const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
  for (const v of mesh.vertices) {
    for (let k = 0; k < 3; k++) {
      const c = k === 0 ? v.co.x : k === 1 ? v.co.y : v.co.z;
      if (c < mn[k]) mn[k] = c;
      if (c > mx[k]) mx[k] = c;
    }
  }
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris}); top=${top}`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2].toFixed(4)})`);
  if (mx[2] < 0.92 || mx[2] > 1.08) throw new Error(`${name}: height ${mx[2].toFixed(4)} outside 0.92-1.08`);
  const maxAbs = Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1]));
  if (maxAbs > 0.42) throw new Error(`${name}: footprint exceeds +-0.42 (${mn.map((v) => v.toFixed(3))} .. ${mx.map((v) => v.toFixed(3))})`);
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
  if (exp.gltf && exp.gltf.triangles > 2800) throw new Error(`${name}: exported glb over triangle budget (${exp.gltf.triangles})`);
  if (exp.gltf && exp.gltf.materials > 7) throw new Error(`${name}: exported glb over material budget (${exp.gltf.materials})`);
  return {
    ob,
    tris,
    verts: mesh.vertices.length,
    materials: matList,
    bounds: { min: mn.map((v) => +v.toFixed(4)), max: mx.map((v) => +v.toFixed(4)) },
    export: {
      path: exp.path,
      bytes: exp.bytes,
      glb_triangles: exp.gltf ? exp.gltf.triangles : null,
      glb_materials: exp.gltf ? exp.gltf.materials : null,
    },
  };
}

async function renderSheet(key, zmax) {
  const s = zmax / 1.02;
  const tz = zmax * 0.5;
  const views = [
    { label: 'Hero 3/4', location: [1.30 * s, -1.95 * s, tz + 0.55 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, tz + 0.10 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.05 * s, 2.25 * s, tz + 0.45 * s], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.001, tz + 2.15 * s], target: [0, 0, tz], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/iterate_${key}.png`,
    preset: 'scene',
    tile_width: 512,
    tile_height: 512,
    cols: 2,
    title: `mini_${key} - 4-Angle QA (iterate class07)`,
    views,
  });
  return { path: sheet.path, cells: sheet.cells, width: sheet.width, height: sheet.height, elapsed_ms: sheet.elapsed_ms };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'skeleton_warrior', name: 'mini_skeleton_warrior', fn: buildSkeletonWarrior },
  { key: 'goblin_shaman', name: 'mini_goblin_shaman', fn: buildGoblinShaman },
];

const NO_RENDER = (typeof params !== 'undefined') && params && !!params.no_render;
const ONLY = (typeof params !== 'undefined') && params && params.only
  ? (Array.isArray(params.only) ? params.only : [params.only]) : null;
await buildStage();
const results = [];
for (const b of BUILDERS.filter((x) => !ONLY || ONLY.includes(x.key) || ONLY.includes(x.name))) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  let sheet = { skipped: true };
  if (!NO_RENDER) {
    try {
      sheet = await renderSheet(b.key, stats.bounds.max[2]);
    } catch (e) {
      sheet = { error: String(e) };
    }
  }
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    material_count: stats.materials.length,
    materials: stats.materials,
    bounds: stats.bounds,
    height: stats.bounds.max[2],
    export: stats.export,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
