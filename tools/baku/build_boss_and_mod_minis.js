// Baku Psychoscript: builds 6 stylized low-poly 3D tabletop miniature figurines
// for dark-magic, undead, nightwatch, and campaign boss classes
// (single joined multi-material GLB each) and renders a 4-angle Cycles QA
// contact sheet per miniature.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-boss \
//     script --timeout_ms 360000 --root <repo> tools/baku/build_boss_and_mod_minis.js
//
// Minis (all face -Y, feet at Z=0, <= 2800 tris, <= 7 materials, 1 mesh, footprint <= +-0.42):
//   mini_dark_mage.glb        (height 0.96-1.08)
//   mini_night_ranger.glb     (height 0.96-1.08)
//   mini_lantern_warden.glb   (height 0.96-1.08)
//   mini_skeleton_warrior.glb (height 0.96-1.08)
//   mini_frost_monarch.glb    (height 1.12-1.22, boss)
//   mini_veil_queen.glb       (height 1.12-1.22, boss)

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/units`;
const QA_DIR = '/tmp/baku_qa';

const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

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
// Geometry helpers: every part's vertices are baked into world space with an
// identity object transform so joining into the root mesh stays clean.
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

function register(ob, mat, name) {
  ob.name = name || mat.name;
  ob.data.materials.append(mat);
  parts.push(ob);
  return ob;
}

function localToWorld(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot, 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
  return [v.x, v.y, v.z];
}

function box(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([size[0], size[1], size[2], 1]));
  ob.data.transform(m);
  ob.data.update();
  bevelize(ob, bevel);
  return register(ob, mat, name);
}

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

function cone(mat, sides, r1, r2, depth, loc, rot, name, scale) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides,
    radius1: r1,
    radius2: r2,
    depth: depth,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const sc = scale || [1, 1, 1];
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([sc[0], sc[1], sc[2], 1]));
  ob.data.transform(m);
  ob.data.update();
  return register(ob, mat, name);
}

function limb(mat, sides, r1, r2, p1, p2, name) {
  const a = Vector(p1);
  const b = Vector(p2);
  const d = b.sub(a);
  const len = d.length;
  const mid = a.add(b).mul(0.5);
  const q = d.normalized().to_track_quat('Z', 'Y');
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides,
    radius1: r1,
    radius2: r2,
    depth: len,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  const m = Matrix.Translation(mid).matmul(q.to_matrix().to_4x4());
  ob.data.transform(m);
  ob.data.update();
  return register(ob, mat, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  const e = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const m = Matrix.Translation(Vector(loc)).matmul(e).matmul(Matrix.Diagonal([radii[0], radii[1], radii[2], 1]));
  ob.data.transform(m);
  ob.data.update();
  return register(ob, mat, name);
}

// Octahedron / double-pyramid shard: half-extents radii[0..2] around loc, rotated by rot.
function octa(mat, radii, loc, rot, name) {
  const R = Euler(rot || [0, 0, 0], 'XYZ').to_matrix().to_4x4();
  const T = Matrix.Translation(Vector(loc));
  const S = Matrix.Diagonal([radii[0], radii[1], radii[2], 1]);
  const flip = Euler([Math.PI, 0, 0], 'XYZ').to_matrix().to_4x4();
  for (const sgn of [1, -1]) {
    bpy.ops.mesh.primitive_cone_add({ vertices: 4, radius1: 1, radius2: 0, depth: 1, end_fill_type: 'TRIFAN' });
    const ob = C.active_object;
    let m = T.matmul(R);
    if (sgn === 1) {
      m = m.matmul(Matrix.Translation(Vector([0, 0, radii[2] * 0.5]))).matmul(S);
    } else {
      m = m.matmul(Matrix.Translation(Vector([0, 0, -radii[2] * 0.5]))).matmul(flip).matmul(S);
    }
    ob.data.transform(m);
    ob.data.update();
    register(ob, mat, name);
  }
}

// Curved band / crescent / bow in the XZ plane (centered at center, depth along Y).
function arc(mat, segments, radius, thick, depth, center, a0, a1, name, bevel) {
  for (let i = 0; i < segments; i++) {
    const t0 = a0 + (a1 - a0) * i / segments;
    const t1 = a0 + (a1 - a0) * (i + 1) / segments;
    const p0 = [center[0] + radius * Math.cos(t0), center[1], center[2] + radius * Math.sin(t0)];
    const p1 = [center[0] + radius * Math.cos(t1), center[1], center[2] + radius * Math.sin(t1)];
    const dx = p1[0] - p0[0];
    const dz = p1[2] - p0[2];
    const L = Math.hypot(dx, dz);
    const ex = [dx / L, 0, dz / L];
    const ey = [0, 1, 0];
    const ez = [-ex[2], 0, ex[0]];
    const mid = [(p0[0] + p1[0]) * 0.5, center[1], (p0[2] + p1[2]) * 0.5];
    boxOriented(mat, [L * 1.08, depth, thick], mid, ex, ey, ez, bevel || 0, name);
  }
}

// ---------------------------------------------------------------------------
// Mini 1: mini_dark_mage — sinister dark-robed sorcerer
// ---------------------------------------------------------------------------

function buildDarkMage() {
  const Obsidian = makeMat('MageObsidian', '#241c36', 0.78, 0.0);
  const Violet = makeMat('MageViolet', '#523187', 0.70, 0.0);
  const Iron = makeMat('MageIron', '#30333f', 0.42, 0.85);
  const Shadow = makeMat('MageShadow', '#0f0c18', 0.90, 0.0);
  const Magenta = makeMat('MageMagenta', '#ff48dc', 0.30, 0.0, '#ff48dc', 3.5);
  const Parchment = makeMat('MageParchment', '#a48fba', 0.85, 0.0);

  // Boots resting at Z=0
  for (const sx of [-1, 1]) {
    box(Obsidian, [0.115, 0.20, 0.095], [sx * 0.088, -0.025, 0.0475], null, 0.02, 'mage_boot');
  }
  // Flared obsidian robe skirt
  cone(Obsidian, 10, 0.285, 0.16, 0.55, [0, 0, 0.37], null, 'mage_skirt', [1, 0.86, 1]);
  // Tattered hem points around the skirt base
  for (let i = 0; i < 6; i++) {
    const ang = (i / 6) * Math.PI * 2 + Math.PI / 6;
    cone(Obsidian, 4, 0.062, 0.0, 0.14, [Math.cos(ang) * 0.245, Math.sin(ang) * 0.205, 0.108],
      [Math.PI, 0, 0], 'mage_tatter');
  }
  // Deep-violet front tabard
  box(Violet, [0.14, 0.035, 0.42], [0, -0.185, 0.40], [-0.24, 0, 0], 0.01, 'mage_tabard');
  // Iron belt
  cone(Iron, 8, 0.176, 0.176, 0.05, [0, 0, 0.635], null, 'mage_belt', [1, 0.86, 1]);
  // Violet torso robe
  cone(Violet, 8, 0.16, 0.205, 0.26, [0, 0, 0.75], null, 'mage_torso', [1, 0.80, 1]);
  // Dark iron shoulder mantle + collar + back mantle plate
  cone(Iron, 8, 0.195, 0.135, 0.075, [0, 0.015, 0.875], null, 'mage_collar', [1, 0.9, 1]);
  box(Iron, [0.34, 0.07, 0.16], [0, 0.135, 0.80], [0.12, 0, 0], 0.012, 'mage_back_mantle');
  for (const sx of [-1, 1]) {
    box(Iron, [0.16, 0.19, 0.07], [sx * 0.215, 0.0, 0.855], [0, sx * 0.38, 0], 0.02, 'mage_pauldron');
  }
  // Sleeves reaching forward to the grimoire
  for (const sx of [-1, 1]) {
    limb(Violet, 6, 0.075, 0.062, [sx * 0.20, 0, 0.83], [sx * 0.27, -0.07, 0.70], 'mage_upper_sleeve');
    limb(Violet, 6, 0.062, 0.045, [sx * 0.27, -0.07, 0.70], [sx * 0.16, -0.235, 0.765], 'mage_fore_sleeve');
    ico(Shadow, [0.045, 0.045, 0.05], [sx * 0.16, -0.235, 0.765], null, 1, 'mage_hand');
  }
  // Shadowed face + hood + pointed cowl peak + horns
  ico(Shadow, [0.10, 0.095, 0.105], [0, -0.05, 0.94], null, 2, 'mage_face');
  ico(Obsidian, [0.16, 0.16, 0.135], [0, 0.025, 0.935], null, 2, 'mage_hood');
  cone(Obsidian, 4, 0.085, 0.0, 0.09, [0, 0.075, 1.02], [-0.4, 0, 0], 'mage_hood_peak');
  for (const sx of [-1, 1]) {
    const b0 = [sx * 0.125, 0.01, 0.995];
    const b1 = [sx * 0.20, -0.005, 1.02];
    const b2 = [sx * 0.235, -0.02, 1.05];
    limb(Obsidian, 5, 0.038, 0.022, b0, b1, 'mage_horn');
    limb(Obsidian, 5, 0.022, 0.0, b1, b2, 'mage_horn_tip');
    ico(Magenta, [0.027, 0.014, 0.017], [sx * 0.042, -0.140, 0.955], null, 1, 'mage_eye');
  }
  // Levitating open dark grimoire
  const bookC = [0.0, -0.265, 0.765];
  const pitch = 0.95;
  box(Obsidian, [0.03, 0.20, 0.05], localToWorld(bookC, [pitch, 0, 0], [0, 0, -0.012]), [pitch, 0, 0], 0, 'mage_book_spine');
  for (const sx of [-1, 1]) {
    const halfRot = [pitch, sx * 0.12, 0];
    const lc = [sx * 0.078, 0, 0];
    box(Obsidian, [0.155, 0.20, 0.028], localToWorld(bookC, halfRot, [sx * 0.078, 0, -0.012]), halfRot, 0.008, 'mage_book_cover');
    box(Parchment, [0.14, 0.185, 0.032], localToWorld(bookC, halfRot, [sx * 0.076, 0, 0.016]), halfRot, 0, 'mage_book_pages');
  }
  // Levitating violet arcane orb + motes (offset beside the face for clear silhouette)
  ico(Magenta, [0.062, 0.062, 0.062], [0.165, -0.285, 0.985], null, 2, 'mage_orb');
  ico(Magenta, [0.02, 0.02, 0.02], [0.065, -0.275, 0.925], null, 1, 'mage_mote_a');
  ico(Magenta, [0.018, 0.018, 0.018], [0.225, -0.26, 1.02], null, 1, 'mage_mote_b');
}

// ---------------------------------------------------------------------------
// Mini 2: mini_night_ranger — moonlit shadow scout
// ---------------------------------------------------------------------------

function buildNightRanger() {
  const Navy = makeMat('RangerNavy', '#16213d', 0.78, 0.0);
  const Silver = makeMat('RangerSilver', '#bcc7d8', 0.34, 0.72);
  const Leather = makeMat('RangerLeather', '#2c2420', 0.68, 0.0);
  const Skin = makeMat('RangerSkin', '#d8a37c', 0.72, 0.0);
  const Lantern = makeMat('RangerLantern', '#ffb347', 0.35, 0.0, '#ffb347', 2.8);
  const Wood = makeMat('RangerWood', '#5e412d', 0.78, 0.0);

  // Boots + legs
  for (const sx of [-1, 1]) {
    box(Leather, [0.105, 0.19, 0.10], [sx * 0.085, -0.02, 0.05], null, 0.02, 'ranger_boot');
    limb(Leather, 6, 0.055, 0.065, [sx * 0.085, 0, 0.10], [sx * 0.082, 0, 0.37], 'ranger_leg');
  }
  // Leather tunic skirt + cuirass
  cone(Leather, 8, 0.195, 0.15, 0.26, [0, 0, 0.43], null, 'ranger_tunic', [1, 0.80, 1]);
  cone(Leather, 8, 0.15, 0.185, 0.28, [0, 0, 0.65], null, 'ranger_torso', [1, 0.78, 1]);
  // Belt + silver buckle + diagonal chest strap
  cone(Leather, 8, 0.17, 0.17, 0.045, [0, 0, 0.535], null, 'ranger_belt', [1, 0.80, 1]);
  box(Silver, [0.055, 0.02, 0.045], [0, -0.137, 0.535], null, 0, 'ranger_buckle');
  box(Leather, [0.05, 0.03, 0.34], [0, -0.132, 0.66], [0, 0.6, 0], 0, 'ranger_strap');
  // Leather pauldrons
  for (const sx of [-1, 1]) {
    box(Leather, [0.13, 0.17, 0.06], [sx * 0.195, 0, 0.765], [0, sx * 0.32, 0], 0.015, 'ranger_pauldron');
  }
  // Hooded navy cloak with silver hem and shoulder clasps
  const cloakC = [0, 0.16, 0.54];
  const cloakR = [0.10, 0, 0];
  box(Navy, [0.40, 0.055, 0.56], cloakC, cloakR, 0.015, 'ranger_cloak');
  box(Silver, [0.405, 0.064, 0.045], localToWorld(cloakC, cloakR, [0, 0, -0.262]), cloakR, 0, 'ranger_cloak_trim');
  for (const sx of [-1, 1]) {
    ico(Silver, [0.028, 0.028, 0.028], [sx * 0.16, 0.085, 0.80], null, 1, 'ranger_clasp');
  }
  // Hood, face, eyes, pointed hood tip
  ico(Navy, [0.148, 0.15, 0.145], [0, 0.02, 0.87], null, 2, 'ranger_hood');
  cone(Navy, 4, 0.08, 0.0, 0.085, [0, 0.065, 0.995], [-0.35, 0, 0], 'ranger_hood_peak');
  ico(Skin, [0.092, 0.088, 0.102], [0, -0.05, 0.855], null, 2, 'ranger_face');
  for (const sx of [-1, 1]) {
    box(Leather, [0.028, 0.012, 0.013], [sx * 0.036, -0.134, 0.866], null, 0, 'ranger_eye');
  }
  // Scarf collar + silver clasp
  cone(Navy, 8, 0.155, 0.115, 0.07, [0, 0.005, 0.79], null, 'ranger_scarf', [1, 0.85, 1]);
  ico(Silver, [0.03, 0.025, 0.035], [0, -0.125, 0.785], null, 1, 'ranger_scarf_clasp');
  // Quiver on back + silver rim + arrows
  limb(Wood, 8, 0.05, 0.057, [0.13, 0.165, 0.48], [0.21, 0.19, 0.80], 'ranger_quiver');
  limb(Silver, 8, 0.064, 0.064, [0.198, 0.185, 0.762], [0.216, 0.192, 0.814], 'ranger_quiver_rim');
  limb(Wood, 4, 0.007, 0.007, [0.19, 0.19, 0.78], [0.225, 0.205, 0.90], 'ranger_arrow');
  limb(Wood, 4, 0.007, 0.007, [0.155, 0.175, 0.80], [0.185, 0.19, 0.91], 'ranger_arrow');
  box(Silver, [0.028, 0.012, 0.05], [0.227, 0.206, 0.905], [0.25, 0, 0], 0, 'ranger_fletch');
  box(Silver, [0.028, 0.012, 0.05], [0.187, 0.191, 0.915], [0.15, 0, 0], 0, 'ranger_fletch');
  // Arms: left holds bow, right rests at belt
  limb(Navy, 6, 0.062, 0.052, [-0.18, 0, 0.75], [-0.245, -0.09, 0.64], 'ranger_upper_arm');
  limb(Leather, 6, 0.05, 0.04, [-0.245, -0.09, 0.64], [-0.295, -0.155, 0.625], 'ranger_forearm');
  ico(Skin, [0.042, 0.042, 0.048], [-0.305, -0.16, 0.62], null, 1, 'ranger_hand');
  limb(Navy, 6, 0.062, 0.052, [0.18, 0, 0.75], [0.245, -0.04, 0.63], 'ranger_upper_arm');
  limb(Leather, 6, 0.05, 0.04, [0.245, -0.04, 0.63], [0.17, -0.14, 0.55], 'ranger_forearm');
  ico(Skin, [0.042, 0.042, 0.048], [0.165, -0.15, 0.545], null, 1, 'ranger_hand');
  // Moonlit bow (silver-tipped), string, nocked arrow
  const bowC = [0.0, -0.15, 0.62];
  arc(Wood, 6, 0.31, 0.022, 0.028, bowC, 2 * Math.PI * (112 / 360), 2 * Math.PI * (248 / 360), 'ranger_bow', 0);
  for (const sz of [1, -1]) {
    ico(Silver, [0.024, 0.022, 0.036], [-0.116, -0.15, 0.62 + sz * 0.287], null, 1, 'ranger_bow_tip');
  }
  box(Silver, [0.036, 0.038, 0.11], [-0.31, -0.15, 0.62], null, 0.006, 'ranger_bow_grip');
  box(Silver, [0.008, 0.008, 0.574], [-0.116, -0.15, 0.62], null, 0, 'ranger_bow_string');
  limb(Wood, 4, 0.008, 0.008, [-0.116, -0.15, 0.62], [-0.14, -0.34, 0.62], 'ranger_nocked_arrow');
  limb(Silver, 4, 0.022, 0.0, [-0.14, -0.34, 0.62], [-0.148, -0.378, 0.62], 'ranger_arrowhead');
  // Hip-mounted warm lantern charm
  limb(Silver, 4, 0.007, 0.007, [0.165, -0.115, 0.53], [0.20, -0.135, 0.455], 'ranger_charm_chain');
  cone(Silver, 4, 0.055, 0.02, 0.035, [0.20, -0.135, 0.438], null, 'ranger_charm_top');
  ico(Lantern, [0.036, 0.036, 0.05], [0.20, -0.135, 0.395], null, 1, 'ranger_charm_glass');
  cone(Silver, 4, 0.025, 0.045, 0.025, [0.20, -0.135, 0.352], null, 'ranger_charm_bottom');
}

// ---------------------------------------------------------------------------
// Mini 3: mini_lantern_warden — stalwart dusk-watch sentinel
// ---------------------------------------------------------------------------

function buildLanternWarden() {
  const Slate = makeMat('WardenSlate', '#3d4856', 0.50, 0.70);
  const Cloak = makeMat('WardenCloak', '#232b38', 0.85, 0.0);
  const Steel = makeMat('WardenSteel', '#a6b3c2', 0.32, 0.85);
  const Leather = makeMat('WardenLeather', '#4c3627', 0.75, 0.0);
  const Lantern = makeMat('WardenLantern', '#ffc24a', 0.32, 0.0, '#ffc24a', 4.0);
  const Brass = makeMat('WardenBrass', '#a8792f', 0.38, 0.78);

  // Heavy boots + greaves + steel knees
  for (const sx of [-1, 1]) {
    box(Slate, [0.12, 0.21, 0.11], [sx * 0.095, -0.02, 0.055], null, 0.022, 'warden_boot');
    limb(Slate, 6, 0.065, 0.078, [sx * 0.095, 0, 0.11], [sx * 0.088, 0, 0.40], 'warden_greave');
    ico(Steel, [0.072, 0.072, 0.065], [sx * 0.088, -0.025, 0.395], null, 1, 'warden_knee');
  }
  // Faulds + front tabard + brass emblem
  cone(Slate, 8, 0.225, 0.165, 0.22, [0, 0, 0.45], null, 'warden_faulds', [1, 0.82, 1]);
  box(Cloak, [0.135, 0.04, 0.34], [0, -0.175, 0.40], [-0.08, 0, 0], 0.01, 'warden_tabard');
  ico(Brass, [0.035, 0.02, 0.045], [0, -0.20, 0.42], null, 1, 'warden_emblem');
  // Cuirass + steel chestplate + leather belt + brass buckle
  cone(Slate, 8, 0.175, 0.23, 0.32, [0, 0, 0.66], null, 'warden_cuirass', [1, 0.78, 1]);
  box(Steel, [0.22, 0.06, 0.20], [0, -0.135, 0.68], null, 0.02, 'warden_chestplate');
  cone(Leather, 8, 0.192, 0.192, 0.05, [0, 0, 0.545], null, 'warden_belt', [1, 0.82, 1]);
  box(Brass, [0.06, 0.025, 0.05], [0, -0.16, 0.545], null, 0, 'warden_buckle');
  // Layered pauldrons with steel top plates
  for (const sx of [-1, 1]) {
    box(Slate, [0.19, 0.23, 0.085], [sx * 0.225, 0, 0.795], [0, sx * 0.32, 0], 0.025, 'warden_pauldron');
    box(Slate, [0.16, 0.20, 0.07], [sx * 0.255, 0, 0.72], [0, sx * 0.47, 0], 0.02, 'warden_lame');
    box(Steel, [0.12, 0.16, 0.03], [sx * 0.235, 0, 0.842], [0, sx * 0.32, 0], 0.006, 'warden_pauldron_trim');
  }
  // Hooded cloak + hood + steel helm + dark visor slit
  box(Cloak, [0.44, 0.065, 0.62], [0, 0.165, 0.53], [0.10, 0, 0], 0.015, 'warden_cloak');
  ico(Cloak, [0.155, 0.16, 0.145], [0, 0.02, 0.89], null, 2, 'warden_hood');
  cone(Cloak, 4, 0.085, 0.0, 0.075, [0, 0.06, 1.012], [-0.32, 0, 0], 'warden_hood_peak');
  ico(Steel, [0.102, 0.102, 0.108], [0, -0.055, 0.885], null, 2, 'warden_helm');
  box(Cloak, [0.125, 0.025, 0.022], [0, -0.152, 0.90], null, 0, 'warden_visor');
  // Arms: right grips the halberd, left guards at the hip
  limb(Slate, 6, 0.07, 0.058, [0.225, 0, 0.765], [0.27, -0.075, 0.66], 'warden_upper_arm');
  limb(Slate, 6, 0.058, 0.048, [0.27, -0.075, 0.66], [0.275, -0.165, 0.63], 'warden_forearm');
  ico(Steel, [0.055, 0.055, 0.06], [0.275, -0.16, 0.63], null, 1, 'warden_gauntlet');
  limb(Slate, 6, 0.07, 0.058, [-0.225, 0, 0.765], [-0.275, -0.035, 0.62], 'warden_upper_arm');
  limb(Slate, 6, 0.058, 0.048, [-0.275, -0.035, 0.62], [-0.26, -0.12, 0.52], 'warden_forearm');
  ico(Steel, [0.055, 0.055, 0.06], [-0.26, -0.125, 0.515], null, 1, 'warden_gauntlet');
  // Halberd shaft + ferrule + axe blade + spear tip + crook
  limb(Leather, 6, 0.027, 0.027, [0.275, -0.165, 0.04], [0.275, -0.165, 0.95], 'warden_shaft');
  cone(Steel, 6, 0.032, 0.022, 0.07, [0.275, -0.165, 0.075], null, 'warden_ferrule');
  box(Steel, [0.115, 0.032, 0.21], [0.345, -0.165, 0.875], null, 0.015, 'warden_axe_blade');
  box(Steel, [0.08, 0.032, 0.11], [0.35, -0.165, 0.785], [0, -0.5, 0], 0.01, 'warden_axe_beard');
  cone(Steel, 4, 0.045, 0.0, 0.12, [0.275, -0.165, 1.00], null, 'warden_spear_tip');
  arc(Brass, 4, 0.076, 0.024, 0.03, [0.20, -0.165, 0.905], 2 * Math.PI * (15 / 360), 2 * Math.PI * (175 / 360), 'warden_crook', 0);
  // Hanging lantern from crook
  limb(Steel, 4, 0.007, 0.007, [0.124, -0.165, 0.912], [0.124, -0.185, 0.876], 'warden_lantern_chain');
  cone(Brass, 6, 0.052, 0.025, 0.045, [0.124, -0.185, 0.855], null, 'warden_lantern_top');
  ico(Lantern, [0.04, 0.04, 0.052], [0.124, -0.185, 0.797], null, 1, 'warden_lantern_glass');
  cone(Brass, 6, 0.03, 0.045, 0.03, [0.124, -0.185, 0.758], null, 'warden_lantern_bottom');
}

// ---------------------------------------------------------------------------
// Mini 4: mini_skeleton_warrior — undead boneguard
// ---------------------------------------------------------------------------

function buildSkeletonWarrior() {
  const Bone = makeMat('SkellyBone', '#ded3b6', 0.78, 0.0);
  const Teal = makeMat('SkellyTeal', '#6ff0df', 0.30, 0.0, '#6ff0df', 3.5);
  const Rust = makeMat('SkellyRustIron', '#7a4b33', 0.72, 0.45);
  const DarkIron = makeMat('SkellyDarkIron', '#323742', 0.42, 0.82);
  const Wood = makeMat('SkellyWood', '#6b4a30', 0.82, 0.0);
  const Socket = makeMat('SkellySocket', '#141219', 0.90, 0.0);

  // Feet + shins + knees + thighs
  for (const sx of [-1, 1]) {
    box(Bone, [0.095, 0.17, 0.06], [sx * 0.09, -0.035, 0.03], null, 0.015, 'skelly_foot');
    limb(Bone, 6, 0.036, 0.042, [sx * 0.09, 0, 0.06], [sx * 0.085, 0, 0.30], 'skelly_shin');
    ico(Bone, [0.052, 0.052, 0.052], [sx * 0.085, -0.01, 0.305], null, 1, 'skelly_knee');
    limb(Bone, 6, 0.038, 0.045, [sx * 0.085, 0, 0.305], [sx * 0.075, 0, 0.52], 'skelly_thigh');
  }
  // Pelvis + spine + dark ribcage cavity + sternum
  box(Bone, [0.19, 0.12, 0.09], [0, 0, 0.53], null, 0.022, 'skelly_pelvis');
  limb(Bone, 6, 0.03, 0.034, [0, 0.01, 0.55], [0, 0.01, 0.82], 'skelly_spine');
  ico(Socket, [0.095, 0.085, 0.125], [0, 0.01, 0.69], null, 1, 'skelly_cavity');
  box(Bone, [0.035, 0.03, 0.22], [0, -0.115, 0.69], null, 0, 'skelly_sternum');
  // Rib pairs: 4 levels around the chest
  const ribZ = [0.60, 0.66, 0.72, 0.78];
  for (const rz of ribZ) {
    for (const sx of [-1, 1]) {
      box(Bone, [0.03, 0.14, 0.026], [sx * 0.112, 0.005, rz], null, 0, 'skelly_rib_side');
      box(Bone, [0.10, 0.028, 0.026], [sx * 0.072, -0.092, rz], [0, 0, sx * 0.5], 0, 'skelly_rib_front');
    }
  }
  // Clavicles + skull + jaw + face cavities + glowing eyes
  for (const sx of [-1, 1]) {
    limb(Bone, 6, 0.03, 0.028, [sx * 0.03, 0, 0.815], [sx * 0.175, 0, 0.795], 'skelly_clavicle');
  }
  ico(Bone, [0.115, 0.108, 0.12], [0, -0.02, 0.90], null, 2, 'skelly_skull');
  box(Bone, [0.105, 0.09, 0.055], [0, -0.055, 0.80], null, 0.012, 'skelly_jaw');
  box(Socket, [0.07, 0.02, 0.018], [0, -0.103, 0.812], null, 0, 'skelly_mouth');
  ico(Socket, [0.016, 0.014, 0.022], [0, -0.128, 0.875], null, 1, 'skelly_nose');
  for (const sx of [-1, 1]) {
    ico(Socket, [0.034, 0.02, 0.036], [sx * 0.046, -0.112, 0.915], null, 1, 'skelly_socket');
    ico(Teal, [0.017, 0.014, 0.018], [sx * 0.046, -0.128, 0.915], null, 1, 'skelly_eye');
  }
  // Rusted iron pauldrons
  for (const sx of [-1, 1]) {
    box(Rust, [0.155, 0.20, 0.08], [sx * 0.21, 0, 0.82], [0, sx * 0.35, 0], 0.022, 'skelly_pauldron');
  }
  // Arms: right holds notched sword, left bears the cracked round shield
  limb(Bone, 6, 0.032, 0.03, [-0.20, 0, 0.785], [-0.275, -0.075, 0.65], 'skelly_upper_arm');
  limb(Bone, 6, 0.03, 0.026, [-0.275, -0.075, 0.65], [-0.305, -0.175, 0.565], 'skelly_forearm');
  ico(Bone, [0.045, 0.045, 0.05], [-0.305, -0.185, 0.56], null, 1, 'skelly_hand');
  limb(Bone, 6, 0.032, 0.03, [0.20, 0, 0.785], [0.25, -0.05, 0.65], 'skelly_upper_arm');
  limb(Bone, 6, 0.03, 0.026, [0.25, -0.05, 0.65], [0.215, -0.16, 0.62], 'skelly_forearm');
  ico(Bone, [0.045, 0.045, 0.05], [0.212, -0.17, 0.615], null, 1, 'skelly_hand');
  // Cracked round wooden-iron shield (facing -Y)
  const shC = [0.21, -0.215, 0.63];
  cone(Rust, 12, 0.20, 0.20, 0.028, [shC[0], -0.215, shC[2]], [Math.PI / 2, 0, 0], 'skelly_shield_rim');
  cone(Wood, 12, 0.172, 0.172, 0.03, [shC[0], -0.238, shC[2]], [Math.PI / 2, 0, 0], 'skelly_shield_wood');
  ico(Rust, [0.052, 0.035, 0.052], [shC[0], -0.258, shC[2]], null, 1, 'skelly_shield_boss');
  box(Rust, [0.29, 0.012, 0.022], [shC[0], -0.255, 0.70], null, 0, 'skelly_shield_band');
  box(Rust, [0.29, 0.012, 0.022], [shC[0], -0.255, 0.56], null, 0, 'skelly_shield_band');
  box(Socket, [0.016, 0.012, 0.11], [0.285, -0.254, 0.59], [0, 0.55, 0], 0, 'skelly_shield_crack');
  box(Socket, [0.014, 0.012, 0.08], [0.14, -0.254, 0.68], [0, -0.5, 0], 0, 'skelly_shield_crack');
  // Notched dark-iron short sword
  limb(DarkIron, 6, 0.022, 0.022, [-0.305, -0.20, 0.50], [-0.305, -0.20, 0.63], 'skelly_sword_grip');
  ico(DarkIron, [0.032, 0.032, 0.032], [-0.305, -0.20, 0.49], null, 1, 'skelly_sword_pommel');
  box(DarkIron, [0.145, 0.045, 0.032], [-0.305, -0.20, 0.63], null, 0.008, 'skelly_sword_guard');
  box(DarkIron, [0.078, 0.028, 0.24], [-0.305, -0.20, 0.765], null, 0.01, 'skelly_sword_blade');
  box(DarkIron, [0.05, 0.026, 0.13], [-0.328, -0.20, 0.935], null, 0.008, 'skelly_sword_blade_upper');
  cone(DarkIron, 4, 0.028, 0.0, 0.05, [-0.328, -0.20, 1.018], null, 'skelly_sword_tip', [1, 0.45, 1]);
}

// ---------------------------------------------------------------------------
// Mini 5: mini_frost_monarch — towering glacial sovereign boss
// ---------------------------------------------------------------------------

function buildFrostMonarch() {
  const DarkSteel = makeMat('FrostDarkSteel', '#2c3544', 0.45, 0.80);
  const Glacier = makeMat('FrostGlacier', '#4f80ae', 0.40, 0.50);
  const Cape = makeMat('FrostCape', '#5f93c9', 0.80, 0.0);
  const Frost = makeMat('FrostTrim', '#cfe7f6', 0.34, 0.35);
  const IceGlow = makeMat('FrostIceGlow', '#7fe6ff', 0.25, 0.0, '#7fe6ff', 2.8);
  const IceCrystal = makeMat('FrostIceCrystal', '#b8e6f5', 0.24, 0.15);

  // Layered boots + greaves + knees + knee ice spikes
  for (const sx of [-1, 1]) {
    box(DarkSteel, [0.14, 0.23, 0.115], [sx * 0.11, -0.02, 0.0575], null, 0.025, 'frost_boot');
    box(Glacier, [0.115, 0.09, 0.075], [sx * 0.11, -0.135, 0.045], null, 0.015, 'frost_sabaton');
    limb(Glacier, 6, 0.078, 0.092, [sx * 0.108, 0, 0.115], [sx * 0.10, 0, 0.45], 'frost_greave');
    ico(DarkSteel, [0.082, 0.082, 0.078], [sx * 0.10, -0.03, 0.445], null, 1, 'frost_knee');
    limb(IceCrystal, 4, 0.032, 0.0, [sx * 0.10, -0.06, 0.45], [sx * 0.10, -0.16, 0.47], 'frost_knee_spike');
  }
  // Faulds + front / side tassets
  cone(Glacier, 8, 0.255, 0.19, 0.26, [0, 0, 0.50], null, 'frost_faulds', [1, 0.84, 1]);
  box(DarkSteel, [0.16, 0.055, 0.26], [0, -0.185, 0.47], [-0.08, 0, 0], 0.015, 'frost_front_tasset');
  for (const sx of [-1, 1]) {
    box(DarkSteel, [0.06, 0.18, 0.23], [sx * 0.225, 0.0, 0.47], [0, sx * 0.12, 0], 0.012, 'frost_side_tasset');
  }
  // Cuirass + glacier chestplate + frost gorget
  cone(DarkSteel, 8, 0.19, 0.26, 0.34, [0, 0, 0.76], null, 'frost_cuirass', [1, 0.78, 1]);
  box(Glacier, [0.26, 0.07, 0.22], [0, -0.16, 0.79], null, 0.025, 'frost_chestplate');
  cone(Frost, 8, 0.16, 0.13, 0.07, [0, 0, 0.935], null, 'frost_gorget', [1, 0.82, 1]);
  // Layered pauldrons + crystalline shoulder shards
  for (const sx of [-1, 1]) {
    box(Glacier, [0.20, 0.24, 0.09], [sx * 0.25, 0, 0.905], [0, sx * 0.33, 0], 0.03, 'frost_pauldron');
    box(DarkSteel, [0.17, 0.21, 0.075], [sx * 0.285, 0, 0.825], [0, sx * 0.47, 0], 0.022, 'frost_pauldron_lame');
    cone(IceCrystal, 4, 0.035, 0.0, 0.14, [sx * 0.30, 0.02, 0.97], [0, sx * 0.5, 0], 'frost_shoulder_shard');
    cone(IceCrystal, 4, 0.03, 0.0, 0.11, [sx * 0.25, 0.04, 0.98], [0, sx * 0.25, 0], 'frost_shoulder_shard');
  }
  // Tattered ice-blue royal cape with frost collar trim
  const capeC = [0, 0.215, 0.60];
  const capeR = [0.10, 0, 0];
  box(Cape, [0.48, 0.06, 0.72], capeC, capeR, 0.018, 'frost_cape');
  box(Frost, [0.49, 0.075, 0.05], localToWorld(capeC, capeR, [0, 0, 0.21]), capeR, 0, 'frost_cape_trim');
  for (const tx of [-0.17, -0.057, 0.057, 0.17]) {
    cone(Cape, 4, 0.06, 0.0, 0.15, [tx, 0.252, 0.205], [Math.PI, 0, 0], 'frost_cape_tatter');
  }
  // Helm + glowing eyes + frost brow + crown ring + jagged ice crown
  ico(Glacier, [0.105, 0.105, 0.112], [0, -0.045, 1.00], null, 2, 'frost_helm');
  for (const sx of [-1, 1]) {
    ico(IceGlow, [0.022, 0.014, 0.014], [sx * 0.042, -0.142, 1.01], null, 1, 'frost_eye');
  }
  box(Frost, [0.17, 0.05, 0.035], [0, -0.125, 1.055], null, 0.008, 'frost_brow');
  cone(Frost, 8, 0.118, 0.112, 0.045, [0, 0.0, 1.095], null, 'frost_crown_ring', [1, 0.95, 1]);
  cone(IceCrystal, 4, 0.045, 0.0, 0.115, [0, -0.07, 1.15], [-0.12, 0, 0], 'frost_crown_shard');
  for (const sx of [-1, 1]) {
    cone(IceCrystal, 4, 0.035, 0.0, 0.10, [sx * 0.075, -0.045, 1.155], [-0.10, sx * 0.25, 0], 'frost_crown_shard');
    cone(IceCrystal, 4, 0.038, 0.0, 0.105, [sx * 0.085, 0.04, 1.15], [0.15, sx * 0.20, 0], 'frost_crown_shard');
  }
  cone(IceCrystal, 4, 0.032, 0.0, 0.11, [0, 0.07, 1.15], [0.20, 0, 0], 'frost_crown_shard');
  ico(IceGlow, [0.022, 0.02, 0.028], [0, -0.085, 1.13], null, 1, 'frost_crown_gem');
  // Arms + glacier gauntlets
  limb(DarkSteel, 6, 0.075, 0.062, [0.245, 0, 0.88], [0.325, -0.06, 0.75], 'frost_upper_arm');
  limb(DarkSteel, 6, 0.062, 0.052, [0.325, -0.06, 0.75], [0.295, -0.155, 0.80], 'frost_forearm');
  ico(Glacier, [0.058, 0.058, 0.062], [0.29, -0.16, 0.80], null, 1, 'frost_gauntlet');
  limb(DarkSteel, 6, 0.075, 0.062, [-0.245, 0, 0.88], [-0.30, -0.03, 0.73], 'frost_upper_arm');
  limb(DarkSteel, 6, 0.062, 0.052, [-0.30, -0.03, 0.73], [-0.285, -0.13, 0.61], 'frost_forearm');
  ico(Glacier, [0.058, 0.058, 0.062], [-0.285, -0.14, 0.605], null, 1, 'frost_gauntlet');
  // Massive glowing pale-cyan crystalline greatsword (planted tip near ground)
  const swX = 0.285;
  const swY = -0.17;
  limb(DarkSteel, 6, 0.024, 0.024, [swX, swY, 0.70], [swX, swY, 0.845], 'frost_sword_grip');
  octa(IceCrystal, [0.045, 0.045, 0.06], [swX, swY, 0.865], null, 'frost_sword_pommel');
  box(DarkSteel, [0.23, 0.06, 0.05], [swX, swY, 0.70], null, 0.012, 'frost_sword_guard');
  for (const sx of [-1, 1]) {
    octa(IceCrystal, [0.024, 0.024, 0.04], [swX + sx * 0.10, swY, 0.715], [0, sx * 0.3, 0], 'frost_guard_spike');
  }
  box(IceGlow, [0.13, 0.048, 0.54], [swX, swY, 0.42], null, 0.02, 'frost_sword_blade');
  box(IceCrystal, [0.025, 0.058, 0.46], [swX, swY, 0.43], null, 0, 'frost_sword_ridge');
  cone(IceGlow, 4, 0.07, 0.0, 0.15, [swX, swY, 0.085], [Math.PI, 0, 0], 'frost_sword_tip', [1, 0.38, 1]);
}

// ---------------------------------------------------------------------------
// Mini 6: mini_veil_queen — regal twilight sorceress boss
// ---------------------------------------------------------------------------

function buildVeilQueen() {
  const DarkPlum = makeMat('VeilDarkPlum', '#3a1b42', 0.78, 0.0);
  const RoyalPlum = makeMat('VeilRoyalPlum', '#6b3080', 0.72, 0.0);
  const Silver = makeMat('VeilSilver', '#cfd5e2', 0.34, 0.75);
  const Gold = makeMat('VeilGold', '#d6a03e', 0.36, 0.80);
  const Amethyst = makeMat('VeilAmethyst', '#7b3fc4', 0.28, 0.10);
  const Starlight = makeMat('VeilStarlight', '#d2a8ff', 0.25, 0.0, '#d2a8ff', 3.0);
  const Skin = makeMat('VeilSkin', '#e3bda8', 0.65, 0.0);

  // Peeking shoes resting at Z=0
  for (const sx of [-1, 1]) {
    box(RoyalPlum, [0.085, 0.14, 0.055], [sx * 0.055, -0.255, 0.0275], null, 0.012, 'veil_shoe');
  }
  // Sweeping gown: main skirt + royal overskirt + silver hem + front silver strips
  cone(DarkPlum, 12, 0.35, 0.145, 0.72, [0, 0, 0.36], null, 'veil_skirt', [1, 0.82, 1]);
  cone(RoyalPlum, 10, 0.305, 0.145, 0.32, [0, 0, 0.56], null, 'veil_overskirt', [1, 0.84, 1]);
  cone(Silver, 12, 0.358, 0.342, 0.036, [0, 0, 0.028], null, 'veil_hem', [1, 0.82, 1]);
  for (const sx of [-1, 1]) {
    box(Silver, [0.032, 0.024, 0.34], [sx * 0.095, -0.212, 0.30], [-0.27, 0, 0], 0, 'veil_trim_strip');
  }
  // Gold belt + amethyst gem + royal bodice + silver corset V
  cone(Gold, 8, 0.158, 0.158, 0.048, [0, 0, 0.727], null, 'veil_belt', [1, 0.82, 1]);
  ico(Amethyst, [0.036, 0.024, 0.042], [0, -0.132, 0.727], null, 1, 'veil_belt_gem');
  cone(RoyalPlum, 8, 0.135, 0.17, 0.23, [0, 0, 0.815], null, 'veil_bodice', [1, 0.78, 1]);
  for (const sx of [-1, 1]) {
    box(Silver, [0.028, 0.02, 0.15], [sx * 0.045, -0.115, 0.83], [0, sx * 0.28, 0], 0, 'veil_corset');
  }
  // Neck + silver collar + hair + face + glowing eyes
  limb(Skin, 6, 0.038, 0.036, [0, 0, 0.92], [0, 0, 0.97], 'veil_neck');
  cone(Silver, 8, 0.13, 0.085, 0.055, [0, 0, 0.93], null, 'veil_collar', [1, 0.80, 1]);
  ico(DarkPlum, [0.104, 0.10, 0.108], [0, 0.03, 1.00], null, 2, 'veil_hair');
  ico(Skin, [0.088, 0.085, 0.096], [0, -0.045, 0.99], null, 2, 'veil_face');
  for (const sx of [-1, 1]) {
    ico(Starlight, [0.015, 0.010, 0.015], [sx * 0.035, -0.123, 1.00], null, 1, 'veil_eye');
  }
  // Tall ornate gold-and-amethyst crescent veil crown (sits forward of the hair)
  cone(Gold, 8, 0.112, 0.102, 0.04, [0, 0.01, 1.108], null, 'veil_crown_band', [1, 0.95, 1]);
  const crownC = [0, -0.06, 1.165];
  arc(Gold, 8, 0.095, 0.026, 0.046, crownC, 2 * Math.PI * (158 / 360), 2 * Math.PI * (382 / 360), 'veil_crown_crescent', 0);
  ico(Amethyst, [0.028, 0.02, 0.034], [0, -0.105, 1.108], null, 1, 'veil_crown_gem');
  for (const angDeg of [180, 360]) {
    const a = 2 * Math.PI * (angDeg / 360);
    ico(Amethyst, [0.018, 0.016, 0.022], [0.095 * Math.cos(a), -0.09, crownC[2] + 0.095 * Math.sin(a)], null, 1, 'veil_crown_gem');
  }
  // Sleeved arms: left holds staff, right extends gracefully
  limb(RoyalPlum, 6, 0.05, 0.04, [-0.145, 0, 0.90], [-0.235, -0.055, 0.80], 'veil_upper_sleeve');
  limb(RoyalPlum, 6, 0.042, 0.032, [-0.235, -0.055, 0.80], [-0.285, -0.105, 0.86], 'veil_fore_sleeve');
  limb(Silver, 6, 0.046, 0.046, [-0.283, -0.098, 0.852], [-0.292, -0.107, 0.863], 'veil_cuff');
  ico(Skin, [0.036, 0.036, 0.04], [-0.29, -0.105, 0.862], null, 1, 'veil_hand');
  limb(RoyalPlum, 6, 0.05, 0.04, [0.145, 0, 0.90], [0.245, -0.03, 0.80], 'veil_upper_sleeve');
  limb(RoyalPlum, 6, 0.042, 0.032, [0.245, -0.03, 0.80], [0.31, -0.085, 0.68], 'veil_fore_sleeve');
  limb(Silver, 6, 0.046, 0.046, [0.30, -0.08, 0.696], [0.316, -0.089, 0.672], 'veil_cuff');
  ico(Skin, [0.036, 0.036, 0.04], [0.315, -0.088, 0.675], null, 1, 'veil_hand');
  // Floating cape panels: center back panel + two swept side panels, silver-trimmed + clasps
  const cbC = [0, 0.225, 0.64];
  const cbR = [0.10, 0, 0];
  box(RoyalPlum, [0.26, 0.045, 0.56], cbC, cbR, 0.012, 'veil_cape_center');
  box(Silver, [0.265, 0.05, 0.03], localToWorld(cbC, cbR, [0, 0, -0.265]), cbR, 0, 'veil_cape_center_trim');
  for (const tx of [-0.07, 0.07]) {
    cone(RoyalPlum, 4, 0.06, 0.0, 0.13, [tx, 0.255, 0.33], [Math.PI, 0, 0], 'veil_cape_tatter');
  }
  for (const sx of [-1, 1]) {
    const spC = [sx * 0.30, 0.11, 0.66];
    const spR = [0.10, -sx * 0.20, 0];
    box(RoyalPlum, [0.05, 0.17, 0.46], spC, spR, 0.012, 'veil_cape_side');
    box(Silver, [0.055, 0.18, 0.03], localToWorld(spC, spR, [0, 0, -0.22]), spR, 0, 'veil_cape_side_trim');
    ico(Silver, [0.035, 0.035, 0.028], [sx * 0.215, 0.075, 0.895], null, 1, 'veil_shoulder_clasp');
  }
  // Tall crescent twilight staff: shaft + ferrule + finial + crescent + starlight orb
  const stX = -0.29;
  const stY = -0.105;
  limb(Gold, 6, 0.023, 0.02, [stX, stY, 0.005], [stX, stY, 1.03], 'veil_staff_shaft');
  cone(Silver, 6, 0.03, 0.022, 0.06, [stX, stY, 0.04], null, 'veil_staff_ferrule');
  ico(Gold, [0.03, 0.03, 0.025], [stX, stY, 1.03], null, 1, 'veil_staff_finial');
  ico(Starlight, [0.056, 0.056, 0.056], [stX, stY, 1.095], null, 2, 'veil_staff_orb');
  arc(Gold, 5, 0.078, 0.022, 0.038, [stX, stY, 1.095], 2 * Math.PI * (195 / 360), 2 * Math.PI * (345 / 360), 'veil_staff_crescent', 0);
  // Twin orbiting shadow-star shards with tiny starlight cores
  octa(Amethyst, [0.03, 0.022, 0.055], [-0.205, -0.15, 1.13], [0.3, 0.4, 0.5], 'veil_shadow_star');
  ico(Starlight, [0.014, 0.014, 0.014], [-0.205, -0.15, 1.13], null, 1, 'veil_star_core');
  octa(Amethyst, [0.026, 0.02, 0.05], [-0.365, -0.06, 1.01], [-0.4, 0.3, -0.6], 'veil_shadow_star');
  ico(Starlight, [0.013, 0.013, 0.013], [-0.365, -0.06, 1.01], null, 1, 'veil_star_core');
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 32;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 512;
  C.scene.render.resolution_y = 512;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('MiniQaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.016, 0.022, 0.036, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'MiniQaGround';
  const gm = makeMat('MiniQaGroundMat', '#2c3440', 0.92, 0.0);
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
  addArea('MiniQaKey', [1.9, -2.5, 2.9], [0, 0, 0.5], 190, [1.0, 0.87, 0.72], 2.4);
  addArea('MiniQaFill', [-2.4, -1.4, 1.8], [0, 0, 0.5], 60, [0.66, 0.78, 1.0], 3.0);
  addArea('MiniQaRim', [-1.5, 2.5, 2.4], [0, 0, 0.55], 150, [0.72, 0.84, 1.0], 1.6);
}

const SPECS = {
  dark_mage: { height: [0.96, 1.08] },
  night_ranger: { height: [0.96, 1.08] },
  lantern_warden: { height: [0.96, 1.08] },
  skeleton_warrior: { height: [0.96, 1.08] },
  frost_monarch: { height: [1.12, 1.22] },
  veil_queen: { height: [1.12, 1.22] },
};

async function finalizeAndExport(key, name) {
  if (!parts.length) throw new Error(`${name}: no parts`);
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
  const spec = SPECS[key];
  if (tris > 2800) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 7) throw new Error(`${name}: over material budget (${matList.length})`);
  if (Math.abs(mn[2]) > 0.003) throw new Error(`${name}: not grounded at Z=0 (min z ${mn[2]})`);
  if (mx[2] < spec.height[0] || mx[2] > spec.height[1]) {
    throw new Error(`${name}: height ${mx[2]} outside ${spec.height[0]}-${spec.height[1]}`);
  }
  if (Math.max(Math.abs(mn[0]), Math.abs(mx[0]), Math.abs(mn[1]), Math.abs(mx[1])) > 0.42) {
    throw new Error(`${name}: footprint exceeds +-0.42 (${mn} .. ${mx})`);
  }
  const exp = await ba.asset.export({
    path: `${MODEL_DIR}/${name}.glb`,
    format: 'GLB',
    objects: [ob.name],
    apply_modifiers: true,
  });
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
      glb_primitives: exp.gltf ? exp.gltf.primitives : null,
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
    path: `${QA_DIR}/sheet_mini_${key}.png`,
    preset: 'scene',
    tile_width: 500,
    tile_height: 500,
    cols: 2,
    title: `mini_${key} - 4-Angle Cycles QA`,
    views,
  });
  return {
    path: sheet.path,
    cells: sheet.cells,
    width: sheet.width,
    height: sheet.height,
    elapsed_ms: sheet.elapsed_ms,
    warnings: sheet.warnings || [],
  };
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

const BUILDERS = [
  { key: 'dark_mage', name: 'mini_dark_mage', fn: buildDarkMage },
  { key: 'night_ranger', name: 'mini_night_ranger', fn: buildNightRanger },
  { key: 'lantern_warden', name: 'mini_lantern_warden', fn: buildLanternWarden },
  { key: 'skeleton_warrior', name: 'mini_skeleton_warrior', fn: buildSkeletonWarrior },
  { key: 'frost_monarch', name: 'mini_frost_monarch', fn: buildFrostMonarch },
  { key: 'veil_queen', name: 'mini_veil_queen', fn: buildVeilQueen },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.key, b.name);
  const sheet = await renderSheet(b.key, stats.bounds.max[2]);
  results.push({
    key: b.key,
    name: b.name,
    tris: stats.tris,
    verts: stats.verts,
    materials: stats.materials,
    bounds: stats.bounds,
    export: stats.export,
    sheet,
  });
  D.objects.remove(stats.ob, { do_unlink: true });
}

return { minis: results };
