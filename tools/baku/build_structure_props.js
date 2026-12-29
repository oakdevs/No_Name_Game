// Baku Psychoscript: builds 5 weather-beaten medieval structure props for the
// 2.5D tactical board (single joined multi-material GLB each) and renders a
// 4-angle Cycles QA contact sheet per prop.
//
// Run:
//   BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-struct \
//     script --timeout_ms 300000 --root <repo> tools/baku/build_structure_props.js
//
// Props (all <= 2500 tris, <= 6 materials, single mesh, base at Z=0):
//   prop_fort.glb          (passable, open cobbled center Z<=0.04)
//   prop_cracked_wall.glb  (impassable, full obstacle)
//   prop_barricade.glb     (impassable, full obstacle)
//   prop_rubble.glb        (passable, low-profile scatter, center Z<=0.10)
//   prop_seize_shrine.glb  (passable objective landmark, center Z<=0.08)

import { Matrix, Euler, Vector } from 'mathutils';

const ROOT = '.';
const MODEL_DIR = `${ROOT}/assets/models/props`;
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
  // NOTE: bpy.ops.object.modifier_apply returns CANCELLED under script context
  // override, so bake the evaluated modifier result into a new mesh datablock.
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

function box(mat, size, loc, rot, bevel, name) {
  bpy.ops.mesh.primitive_cube_add({ size: 1 });
  const ob = C.active_object;
  place(ob, size, loc, rot);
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

function cone(mat, sides, r1, r2, depth, loc, rot, name) {
  bpy.ops.mesh.primitive_cone_add({
    vertices: sides,
    radius1: r1,
    radius2: r2,
    depth: depth,
    end_fill_type: 'TRIFAN',
  });
  const ob = C.active_object;
  place(ob, [1, 1, 1], loc, rot);
  return register(ob, mat, name);
}

function ico(mat, radii, loc, rot, subdiv, name) {
  bpy.ops.mesh.primitive_ico_sphere_add({ subdivisions: subdiv || 1, radius: 1 });
  const ob = C.active_object;
  place(ob, radii, loc, rot);
  return register(ob, mat, name);
}

function localToWorld(loc, rot, p) {
  const m = Matrix.Translation(Vector(loc)).matmul(Euler(rot, 'XYZ').to_matrix().to_4x4());
  const v = m.matmul(Vector(p));
  return [v.x, v.y, v.z];
}

// ---------------------------------------------------------------------------
// Prop 1: prop_fort (PASSABLE - open cobbled courtyard, center Z<=0.04)
// ---------------------------------------------------------------------------

function buildFort() {
  const Stone = makeMat('FortStone', '#938b7b', 0.86, 0.0);
  const Dark = makeMat('FortStoneDark', '#595247', 0.92, 0.0);
  const Slate = makeMat('FortSlate', '#3c5873', 0.56, 0.12);
  const Iron = makeMat('FortIron', '#2b2e34', 0.46, 0.82);
  const Crimson = makeMat('FortCrimson', '#9d2631', 0.72, 0.0);
  const Gold = makeMat('FortGold', '#d8a43e', 0.34, 0.72, '#ff9826', 1.6);

  // base slab (top 0.03)
  box(Dark, [0.92, 0.92, 0.03], [0, 0, 0.015], null, 0.006, 'fort_base');

  // open center cobbles 3x3: footprint +-0.242, tops 0.034..0.040 (<= 0.04)
  const tops = [0.038, 0.040, 0.036, 0.039, 0.034, 0.039, 0.037, 0.040, 0.036];
  const cobOffs = [-0.168, 0, 0.168];
  let ci = 0;
  for (const cy of cobOffs) {
    for (const cx of cobOffs) {
      const top = tops[ci % tops.length];
      box(ci % 4 === 1 ? Dark : Stone, [0.148, 0.148, 0.03], [cx, cy, top - 0.015], [0, 0, ((ci % 3) - 1) * 0.035], 0, `fort_cobble_${ci}`);
      ci++;
    }
  }

  // back wall (+Y): z 0.03..0.43, coping 0.43..0.465, merlons 0.465..0.56
  box(Stone, [0.90, 0.09, 0.40], [0, 0.405, 0.23], null, 0.012, 'fort_back_wall');
  box(Stone, [0.91, 0.10, 0.035], [0, 0.405, 0.4475], null, 0.008, 'fort_back_coping');
  for (const x of [-0.395, -0.24, -0.085, 0.07]) {
    box(Stone, [0.10, 0.085, 0.095], [x, 0.405, 0.5125], null, 0.010, 'fort_back_merlon');
  }

  // back wall exterior ashlar joint lines (flush dark relief)
  for (const hz of [0.16, 0.31]) {
    box(Dark, [0.86, 0.008, 0.012], [0, 0.451, hz], null, 0, 'fort_back_joint_h');
  }
  for (const [jx, jz, jh] of [[-0.24, 0.092, 0.114], [0.05, 0.092, 0.114], [0.28, 0.092, 0.114],
    [-0.14, 0.235, 0.126], [0.16, 0.235, 0.126], [0.36, 0.235, 0.126],
    [-0.28, 0.37, 0.096], [0.0, 0.37, 0.096], [0.24, 0.37, 0.096]]) {
    box(Dark, [0.010, 0.008, jh], [jx, 0.451, jz], null, 0, 'fort_back_joint_v');
  }

  // left/right walls: z 0.03..0.37, coping 0.37..0.405, merlons 0.405..0.50
  for (const sx of [-1, 1]) {
    const x = sx * 0.415;
    box(Stone, [0.09, 0.63, 0.34], [x, 0.045, 0.20], null, 0.012, 'fort_side_wall');
    box(Stone, [0.10, 0.635, 0.035], [x, 0.045, 0.3875], null, 0.008, 'fort_side_coping');
    for (const y of [-0.20, -0.035, 0.13]) {
      box(Stone, [0.085, 0.10, 0.095], [x, y, 0.4525], null, 0.010, 'fort_side_merlon');
    }
  }

  // front entrance (-Y): two posts + caps, open stone arch framing the entry
  for (const sx of [-1, 1]) {
    box(Stone, [0.12, 0.13, 0.32], [sx * 0.30, -0.385, 0.19], null, 0.012, 'fort_front_post');
    box(Stone, [0.15, 0.16, 0.045], [sx * 0.30, -0.385, 0.3725], null, 0.010, 'fort_front_post_cap');
  }
  const z0 = 0.345, yA = -0.39, rmid = 0.232;
  for (const [deg, t, r, key] of [[30, 0.125, 0.085, 0], [60, 0.125, 0.085, 0], [90, 0.115, 0.10, 1], [120, 0.125, 0.085, 0], [150, 0.125, 0.085, 0]]) {
    const a = (deg * Math.PI) / 180;
    box(Stone, [r, key ? 0.118 : 0.105, t], [rmid * Math.cos(a), yA, z0 + rmid * Math.sin(a)], [0, -a, 0], 0.010, 'fort_arch');
  }

  // corner buttress pilasters (front-left, front-right, rear-left); rear-right has tower plinth
  for (const [px, py] of [[-0.395, -0.395], [0.395, -0.395], [-0.395, 0.395]]) {
    box(Stone, [0.13, 0.13, 0.42], [px, py, 0.24], null, 0.012, 'fort_pilaster');
    box(Stone, [0.15, 0.15, 0.035], [px, py, 0.4675], null, 0.008, 'fort_pilaster_cap');
  }

  // rear-right watchtower turret at (+0.33, +0.33)
  const tx0 = 0.33, ty0 = 0.33;
  box(Stone, [0.20, 0.20, 0.42], [0.325, 0.325, 0.24], null, 0.014, 'fort_tower_plinth'); // 0.03..0.45
  cone(Stone, 8, 0.108, 0.108, 0.18, [tx0, ty0, 0.49], [0, 0, Math.PI / 8], 'fort_tower_body'); // 0.40..0.58
  cone(Stone, 8, 0.125, 0.125, 0.05, [tx0, ty0, 0.575], [0, 0, Math.PI / 8], 'fort_tower_parapet'); // 0.55..0.60
  cone(Slate, 8, 0.162, 0.004, 0.24, [tx0, ty0, 0.72], [0, 0, Math.PI / 8], 'fort_tower_spire'); // 0.60..0.84
  ico(Gold, [0.024, 0.024, 0.026], [tx0, ty0, 0.850], null, 1, 'fort_tower_finial');
  cone(Gold, 6, 0.011, 0.002, 0.075, [tx0, ty0, 0.898], [0, 0, 0], 'fort_tower_spike');

  // rear-left crimson-gold battle standard at (-0.33, +0.33)
  const sx0 = -0.33, sy0 = 0.33;
  cone(Iron, 6, 0.014, 0.012, 0.60, [sx0, sy0, 0.33], [0, 0, Math.PI / 6], 'fort_std_pole'); // 0.03..0.63
  cone(Iron, 6, 0.011, 0.010, 0.26, [-0.235, sy0, 0.592], [0, Math.PI / 2, 0], 'fort_std_bar');
  box(Crimson, [0.19, 0.024, 0.17], [-0.238, sy0, 0.495], null, 0.005, 'fort_std_banner');
  box(Crimson, [0.075, 0.024, 0.085], [-0.2955, sy0, 0.3675], null, 0.005, 'fort_std_tail_l');
  box(Crimson, [0.075, 0.024, 0.085], [-0.1805, sy0, 0.3675], null, 0.005, 'fort_std_tail_r');
  box(Gold, [0.062, 0.014, 0.062], [-0.238, sy0 - 0.014, 0.495], [0, Math.PI / 4, 0], 0, 'fort_std_emblem');
  box(Gold, [0.196, 0.030, 0.016], [-0.238, sy0, 0.579], null, 0, 'fort_std_trim');
  ico(Gold, [0.021, 0.021, 0.023], [sx0, sy0, 0.642], null, 1, 'fort_std_finial');
  cone(Gold, 6, 0.010, 0.002, 0.07, [sx0, sy0, 0.688], [0, 0, 0], 'fort_std_spear');

  // two warm glowing iron torch sconces on the front entrance posts
  for (const sx of [-1, 1]) {
    const x = sx * 0.30, y = -0.385, yaw = 0.3 * sx;
    box(Iron, [0.105, 0.115, 0.018], [x, y, 0.403], null, 0, 'fort_torch_plate'); // sits on post cap (0.395)
    cone(Iron, 6, 0.022, 0.050, 0.065, [x, y, 0.443], [0, 0, yaw], 'fort_torch_cup'); // 0.4105..0.4755
    ico(Gold, [0.034, 0.034, 0.058], [x, y, 0.498], [0, 0, yaw], 1, 'fort_torch_flame');
    ico(Gold, [0.019, 0.019, 0.036], [x + 0.006 * sx, y + 0.004, 0.547], null, 1, 'fort_torch_flame_tip');
  }
}

// ---------------------------------------------------------------------------
// Prop 2: prop_cracked_wall (IMPASSABLE, Z 0.0..0.72)
// ---------------------------------------------------------------------------

function buildCrackedWall() {
  const Stone = makeMat('WallStone', '#8e8779', 0.88, 0);
  const Mid = makeMat('WallStoneMid', '#6f695d', 0.90, 0);
  const Light = makeMat('WallStoneLight', '#a39884', 0.86, 0);
  const Dark = makeMat('WallDark', '#2e2b26', 0.95, 0);
  const Iron = makeMat('WallIron', '#3a3e45', 0.50, 0.65);
  const Moss = makeMat('WallMoss', '#4f5d3a', 0.88, 0);

  // stepped battered stone plinth (z 0..0.20)
  box(Mid, [0.92, 0.68, 0.09], [0, 0, 0.045], null, 0.014, 'wall_plinth1');
  box(Stone, [0.88, 0.60, 0.06], [0, 0, 0.12], null, 0.012, 'wall_plinth2');
  box(Mid, [0.84, 0.50, 0.05], [0, 0, 0.175], null, 0.010, 'wall_plinth3');
  // dark core backing behind the ashlar blocks
  box(Dark, [0.84, 0.34, 0.38], [0, 0, 0.39], null, 0, 'wall_core'); // 0.20..0.58

  // individual offset beveled ashlar courses (z 0.204..0.568)
  const H = 0.116;
  const layRow = (ysign, rowIdx, widths, z, mats) => {
    const gap = 0.01;
    const total = widths.reduce((a, b) => a + b, 0) + gap * (widths.length - 1);
    let x = -total / 2;
    widths.forEach((w, i) => {
      const cx = x + w / 2;
      x += w + gap;
      const y = ysign * (0.186 + (((i + rowIdx) % 3) - 1) * 0.003);
      box(mats[i % mats.length], [w - 0.006, 0.075, H], [cx, y, z], null, 0.010, 'wall_ashlar');
    });
  };
  const rowZ = [0.262, 0.386, 0.510];
  layRow(-1, 0, [0.212, 0.212, 0.212, 0.212], rowZ[0], [Light, Stone, Stone, Mid]);
  layRow(-1, 1, [0.284, 0.284, 0.284], rowZ[1], [Stone, Light, Stone]);
  layRow(-1, 2, [0.20, 0.30, 0.34], rowZ[2], [Mid, Stone, Light]);
  layRow(1, 0, [0.285, 0.285, 0.285], rowZ[0], [Stone, Mid, Stone]);
  layRow(1, 1, [0.28, 0.30, 0.27], rowZ[1], [Light, Stone, Mid]);
  layRow(1, 2, [0.24, 0.29, 0.33], rowZ[2], [Stone, Mid, Stone]);
  // end quoin blocks closing the wall ends over the dark core
  for (const sx of [-1, 1]) {
    const mats = sx < 0 ? [Stone, Light, Mid] : [Light, Mid, Stone];
    for (let r = 0; r < 3; r++) {
      box(mats[r], [0.074, 0.335 + (r % 2) * 0.006, H], [sx * 0.401, 0, rowZ[r]], [0, 0, sx * (r % 2 ? -0.015 : 0.01)], 0.010, 'wall_quoin');
    }
  }

  // top cap stones (z 0.565..0.63), one tilted and shifted
  const capZ = 0.5975, capH = 0.065;
  box(Stone, [0.21, 0.38, capH], [-0.33, 0, capZ], null, 0.010, 'wall_cap');
  box(Light, [0.21, 0.38, capH], [-0.11, 0, capZ], null, 0.010, 'wall_cap');
  box(Mid, [0.19, 0.36, capH], [0.10, -0.012, capZ - 0.004], [0, 0, 0.05], 0.010, 'wall_cap_tilted');
  box(Stone, [0.20, 0.38, capH], [0.315, 0.005, capZ], null, 0.010, 'wall_cap');

  // broken top crenellations (z 0.63..0.72)
  box(Light, [0.175, 0.30, 0.09], [-0.33, 0, 0.675], null, 0.008, 'wall_merlon');
  box(Stone, [0.15, 0.28, 0.09], [-0.04, -0.008, 0.675], null, 0.008, 'wall_merlon');
  box(Mid, [0.15, 0.24, 0.062], [0.255, 0.0, 0.661], [0.05, 0, 0.08], 0.008, 'wall_merlon_broken');
  box(Stone, [0.10, 0.20, 0.05], [0.395, 0.01, 0.655], [0.04, 0.08, -0.05], 0.006, 'wall_merlon_stub');

  // jagged dark fracture clefts (front & back)
  const addCrack = (pts, widths, y, thick) => {
    for (let i = 0; i < pts.length - 1; i++) {
      const [x1, z1] = pts[i];
      const [x2, z2] = pts[i + 1];
      const dx = x2 - x1, dz = z2 - z1;
      const len = Math.hypot(dx, dz);
      const a = Math.atan2(dz, dx);
      box(Dark, [len + 0.014, thick, widths[i]], [(x1 + x2) / 2, y, (z1 + z2) / 2], [0, -a, 0], 0, 'wall_crack');
    }
  };
  addCrack([[-0.18, 0.205], [-0.075, 0.30], [-0.105, 0.375], [0.01, 0.465], [-0.02, 0.552]], [0.048, 0.060, 0.052, 0.066], -0.228, 0.024);
  addCrack([[-0.075, 0.30], [-0.22, 0.345], [-0.27, 0.42]], [0.030, 0.022], -0.228, 0.022);
  addCrack([[0.01, 0.465], [0.13, 0.50], [0.20, 0.552]], [0.032, 0.022], -0.228, 0.022);
  addCrack([[0.01, 0.465], [0.10, 0.40]], [0.024], -0.228, 0.022);
  addCrack([[-0.26, 0.22], [-0.16, 0.33], [-0.19, 0.42], [-0.06, 0.50], [0.0, 0.556]], [0.035, 0.045, 0.040, 0.032], 0.228, 0.022);

  // subtle dark iron reinforcement bands + front rivets
  for (const bz of [0.262, 0.510]) {
    box(Iron, [0.884, 0.468, 0.020], [0, 0, bz], null, 0, 'wall_band');
    for (const rx of [-0.34, -0.02, 0.30]) {
      box(Iron, [0.018, 0.014, 0.018], [rx, -0.241, bz], null, 0, 'wall_rivet');
    }
  }

  // muted moss-green tufts tucked into the lower cracks / plinth steps
  ico(Moss, [0.075, 0.048, 0.028], [-0.28, -0.285, 0.158], [0, 0, 0.25], 1, 'wall_moss');
  ico(Moss, [0.070, 0.042, 0.026], [0.10, -0.296, 0.098], [0, 0, -0.2], 1, 'wall_moss');
  ico(Moss, [0.060, 0.050, 0.038], [-0.13, -0.238, 0.220], [0.2, 0, 0.1], 1, 'wall_moss');
  ico(Moss, [0.055, 0.046, 0.034], [0.34, -0.228, 0.212], [0, 0.2, 0.4], 1, 'wall_moss');
  ico(Moss, [0.070, 0.042, 0.026], [0.05, 0.285, 0.158], [0, 0, -0.25], 1, 'wall_moss');
}

// ---------------------------------------------------------------------------
// Prop 3: prop_barricade (IMPASSABLE, Z 0.0..0.58)
// ---------------------------------------------------------------------------

function buildBarricade() {
  const Wood = makeMat('BarWood', '#5c4129', 0.84, 0);
  const WoodLt = makeMat('BarWoodLight', '#7e5d3a', 0.80, 0);
  const Rope = makeMat('BarRope', '#ad9364', 0.90, 0);
  const Iron = makeMat('BarIron', '#3f424a', 0.44, 0.75);
  const Bag = makeMat('BarCanvas', '#9d8766', 0.92, 0);
  const BagDk = makeMat('BarCanvasDark', '#7e6b50', 0.93, 0);

  // ground sill logs
  cone(Wood, 8, 0.055, 0.055, 0.86, [0, -0.16, 0.055], [0, Math.PI / 2, 0], 'bar_sill_f');
  cone(WoodLt, 8, 0.055, 0.055, 0.86, [0, 0.16, 0.055], [0, Math.PI / 2, 0], 'bar_sill_b');
  // heavy horizontal timber beam + lower rail
  cone(Wood, 8, 0.078, 0.078, 0.90, [0, 0.0, 0.455], [0, Math.PI / 2, 0.015], 'bar_main_beam');
  cone(WoodLt, 8, 0.048, 0.048, 0.88, [0, 0.0, 0.275], [0, Math.PI / 2, -0.02], 'bar_lower_rail');
  // hemp rope lashings
  for (const x of [-0.30, 0, 0.30]) cone(Rope, 8, 0.086, 0.086, 0.042, [x, 0.0, 0.455], [0, Math.PI / 2, 0.015], 'bar_rope');
  for (const x of [-0.145, 0.155]) cone(Rope, 8, 0.056, 0.056, 0.036, [x, 0.0, 0.275], [0, Math.PI / 2, -0.02], 'bar_rope_low');

  // 5 stations of criss-crossed sharpened stakes angled outward with iron-banded tips
  const xs = [-0.32, -0.16, 0.0, 0.16, 0.32];
  const Ls = [0.64, 0.61, 0.65, 0.62, 0.63];
  const tiltY = [24, 22, 25, 23, 24].map((d) => (d * Math.PI) / 180);
  const tiltX = (16 * Math.PI) / 180;
  for (let i = 0; i < 5; i++) {
    const L = Ls[i], ry = tiltY[i];
    const cfgs = [
      { rot: [tiltX, ry, 0], loc: [xs[i], 0.0, 0.285], mat: i % 2 === 0 ? WoodLt : Wood },
      { rot: [-tiltX, -ry, 0], loc: [xs[i], 0.012, 0.285], mat: i % 2 === 0 ? Wood : WoodLt },
    ];
    for (const cfg of cfgs) {
      cone(cfg.mat, 6, 0.031, 0.005, L, cfg.loc, cfg.rot, 'bar_stake');
      const tipLoc = localToWorld(cfg.loc, cfg.rot, [0, 0, L / 2 - 0.05]);
      cone(Iron, 6, 0.036, 0.006, 0.10, tipLoc, cfg.rot, 'bar_stake_tip');
    }
  }

  // stacked / leaning wooden planks anchoring the base
  box(WoodLt, [0.115, 0.036, 0.34], [-0.23, -0.255, 0.155], [-0.42, 0, 0.10], 0.008, 'bar_plank_lean');
  box(WoodLt, [0.30, 0.10, 0.032], [0.305, -0.262, 0.046], [0, 0.03, 0.32], 0.008, 'bar_plank_stack1');
  box(Wood, [0.26, 0.09, 0.032], [0.265, -0.245, 0.080], [0, -0.03, 0.16], 0.008, 'bar_plank_stack2');
  box(WoodLt, [0.11, 0.036, 0.33], [-0.30, 0.255, 0.15], [0.40, 0, -0.08], 0.008, 'bar_plank_back');

  // woven earth-toned sandbags anchoring base
  box(Bag, [0.24, 0.14, 0.125], [-0.33, -0.248, 0.078], [0.05, 0.02, 0.16], 0.042, 'bar_bag1');
  box(BagDk, [0.22, 0.14, 0.115], [-0.10, -0.264, 0.070], [-0.04, 0.03, -0.10], 0.040, 'bar_bag2');
  box(Bag, [0.23, 0.145, 0.12], [0.33, 0.245, 0.072], [0.02, -0.02, 0.22], 0.040, 'bar_bag3');
  box(BagDk, [0.24, 0.14, 0.12], [0.05, 0.262, 0.072], [0.03, 0.01, -0.18], 0.040, 'bar_bag4');
  box(BagDk, [0.21, 0.125, 0.10], [-0.20, -0.258, 0.158], [0.06, 0.03, 0.05], 0.035, 'bar_bag5');
}

// ---------------------------------------------------------------------------
// Prop 4: prop_rubble (PASSABLE low-profile scatter, center Z<=0.10)
// ---------------------------------------------------------------------------

function buildRubble() {
  const Stone = makeMat('RubStone', '#968e7f', 0.88, 0);
  const Mid = makeMat('RubStoneMid', '#777065', 0.90, 0);
  const Dark = makeMat('RubStoneDark', '#45413a', 0.94, 0);
  const Flag = makeMat('RubFlagstone', '#827e74', 0.87, 0);
  const Moss = makeMat('RubMoss', '#56673e', 0.88, 0);

  // dark underlay + cracked flagstones (center stays <= 0.10)
  box(Dark, [0.74, 0.72, 0.022], [0.01, 0.0, 0.011], [0, 0, 0.08], 0, 'rub_underlay');
  const flags = [
    [-0.12, -0.105, 0.24, 0.22, 0.036, 0.05, 0.036],
    [0.12, -0.135, 0.20, 0.19, 0.032, -0.10, 0.036],
    [0.125, 0.09, 0.18, 0.22, 0.034, 0.07, 0.036],
    [-0.13, 0.115, 0.22, 0.17, 0.034, -0.08, 0.035],
    [0.01, 0.015, 0.12, 0.11, 0.026, 0.32, 0.045],
  ];
  for (const [x, y, w, d, h, rz, cz] of flags) {
    box(Flag, [w, d, h], [x, y, cz], [0, 0, rz], 0.007, 'rub_flagstone');
  }
  box(Dark, [0.46, 0.018, 0.022], [0.0, 0.0, 0.045], [0, 0, 0.10], 0, 'rub_crack');
  box(Dark, [0.016, 0.24, 0.022], [-0.01, -0.03, 0.045], [0, 0, 0.22], 0, 'rub_crack');

  // perimeter broken ashlar blocks
  const blocks = [
    [-0.34, -0.31, 0.20, 0.16, 0.15, 0.10, 0.06, 0.22, Stone],
    [0.375, -0.07, 0.14, 0.17, 0.15, -0.06, 0.04, 0.20, Mid],
    [0.37, 0.14, 0.16, 0.22, 0.18, 0.06, -0.08, 0.12, Stone],
    [0.24, 0.34, 0.20, 0.14, 0.13, 0.05, 0.04, 0.50, Mid],
    [-0.28, 0.34, 0.22, 0.15, 0.16, -0.06, 0.08, -0.20, Stone],
    [-0.38, 0.05, 0.13, 0.21, 0.17, 0.08, -0.05, 0.08, Mid],
    [-0.04, 0.395, 0.17, 0.11, 0.12, 0.12, 0.05, 0.15, Stone],
    [0.02, -0.36, 0.12, 0.09, 0.09, 0.10, 0.05, 0.30, Mid],
    [-0.17, -0.36, 0.13, 0.09, 0.08, 0.04, -0.06, -0.30, Stone],
  ];
  for (const [x, y, w, d, h, rx, ry, rz, mat] of blocks) {
    box(mat, [w, d, h], [x, y, h / 2 + 0.008], [rx, ry, rz], 0.012, 'rub_block');
  }

  // toppled fluted stone column drum near front-right corner (Z <= 0.24)
  const dc = [0.27, -0.29, 0.102];
  const yaw = 0.22;
  const u = [Math.cos(yaw), Math.sin(yaw), 0];
  cone(Stone, 12, 0.102, 0.102, 0.30, dc, [0, Math.PI / 2, yaw], 'rub_column_drum');
  cone(Dark, 10, 0.072, 0.072, 0.318, dc, [0, Math.PI / 2, yaw], 'rub_column_core');
  for (const deg of [48, 69, 90, 111, 132]) {
    const phi = (deg * Math.PI) / 180;
    const R = [-Math.cos(phi) * Math.sin(yaw), Math.cos(phi) * Math.cos(yaw), Math.sin(phi)];
    const T = [R[1] * u[2] - R[2] * u[1], R[2] * u[0] - R[0] * u[2], R[0] * u[1] - R[1] * u[0]];
    const rr = 0.098;
    const center = [dc[0] + R[0] * rr, dc[1] + R[1] * rr, dc[2] + R[2] * rr];
    boxOriented(Dark, [0.288, 0.020, 0.015], center, u, T, R, 0, 'rub_flute');
  }

  // small scree pebbles around the edges (and low ones inside the center)
  const pebbles = [
    [-0.42, -0.12, 0.050, 0.042, 0.032, Stone],
    [-0.10, -0.42, 0.050, 0.038, 0.032, Mid],
    [0.04, -0.43, 0.038, 0.034, 0.026, Stone],
    [0.43, -0.15, 0.042, 0.036, 0.030, Dark],
    [0.03, 0.43, 0.044, 0.038, 0.032, Mid],
    [-0.15, 0.43, 0.040, 0.036, 0.028, Stone],
    [-0.42, 0.32, 0.044, 0.038, 0.030, Mid],
    [0.22, 0.19, 0.045, 0.040, 0.036, Stone],
    [-0.20, -0.19, 0.042, 0.038, 0.034, Mid],
    [0.02, -0.20, 0.036, 0.032, 0.030, Dark],
  ];
  pebbles.forEach(([x, y, rx, ry, rz, mat], i) => {
    ico(mat, [rx, ry, rz], [x, y, rz * 0.95], [0, 0, i * 0.7], 1, 'rub_pebble');
  });

  // small moss tufts at perimeter crevices
  ico(Moss, [0.065, 0.048, 0.024], [-0.24, 0.25, 0.036], [0, 0, 0.3], 1, 'rub_moss');
  ico(Moss, [0.060, 0.042, 0.022], [0.36, 0.27, 0.040], [0, 0, -0.4], 1, 'rub_moss');
}

// ---------------------------------------------------------------------------
// Prop 5: prop_seize_shrine (PASSABLE objective landmark, center Z<=0.08)
// ---------------------------------------------------------------------------

function buildShrine() {
  const Stone = makeMat('ShrineStone', '#989186', 0.82, 0);
  const Dark = makeMat('ShrineStoneDark', '#50545e', 0.86, 0);
  const Blue = makeMat('ShrineBlue', '#3a4d68', 0.58, 0.1);
  const Gold = makeMat('ShrineGold', '#d6a64c', 0.32, 0.82);
  const Glow = makeMat('ShrineGlow', '#eeb84f', 0.30, 0.1, '#ff9e2c', 2.2);
  const Warm = makeMat('ShrineStoneWarm', '#ab9c83', 0.80, 0);

  const oct = Math.PI / 8;

  // stepped octagonal stone dais (top 0.068, all center details <= 0.08)
  cone(Dark, 8, 0.43, 0.43, 0.030, [0, 0, 0.015], [0, 0, oct], 'shrine_step1'); // 0..0.030
  cone(Blue, 8, 0.433, 0.433, 0.009, [0, 0, 0.0295], [0, 0, oct], 'shrine_trim1');
  cone(Stone, 8, 0.355, 0.355, 0.022, [0, 0, 0.041], [0, 0, oct], 'shrine_step2'); // 0.03..0.052
  cone(Blue, 8, 0.357, 0.357, 0.008, [0, 0, 0.0515], [0, 0, oct], 'shrine_trim2');
  cone(Warm, 8, 0.272, 0.272, 0.016, [0, 0, 0.060], [0, 0, oct], 'shrine_step3'); // 0.052..0.068

  // center inlay: gold ring, blue disc, gold star emblem, glowing gem
  cone(Gold, 8, 0.135, 0.135, 0.009, [0, 0, 0.0695], [0, 0, oct], 'shrine_gold_ring'); // top 0.074
  cone(Blue, 8, 0.10, 0.10, 0.010, [0, 0, 0.070], [0, 0, oct], 'shrine_blue_disc'); // top 0.075
  box(Gold, [0.150, 0.022, 0.007], [0, 0, 0.074], [0, 0, Math.PI / 4], 0, 'shrine_star_a'); // top 0.0775
  box(Gold, [0.150, 0.022, 0.007], [0, 0, 0.074], [0, 0, -Math.PI / 4], 0, 'shrine_star_b');
  ico(Glow, [0.026, 0.026, 0.0065], [0, 0, 0.0725], null, 1, 'shrine_center_gem'); // top 0.079

  // gold flat inlays at the four cardinal edges of the top step
  for (const [x, y, w, d] of [[0, -0.212, 0.09, 0.05], [0, 0.212, 0.09, 0.05], [-0.212, 0, 0.05, 0.09], [0.212, 0, 0.05, 0.09]]) {
    box(Gold, [w, d, 0.010], [x, y, 0.071], [0, 0, 0], 0.003, 'shrine_edge_inlay'); // top 0.076
  }

  // four gilded corner braziers / pillars at the outer corners (+-0.36, +-0.36)
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      const px = sx * 0.36, py = sy * 0.36;
      box(Dark, [0.185, 0.185, 0.032], [px, py, 0.016], null, 0.008, 'shrine_pad'); // 0..0.032
      cone(Stone, 8, 0.068, 0.068, 0.045, [px, py, 0.0565], [0, 0, oct], 'shrine_plinth'); // 0.034..0.079
      cone(Gold, 8, 0.055, 0.055, 0.020, [px, py, 0.087], [0, 0, oct], 'shrine_collar'); // 0.077..0.097
      cone(Warm, 8, 0.032, 0.030, 0.25, [px, py, 0.212], [0, 0, oct], 'shrine_shaft'); // 0.087..0.337
      cone(Gold, 8, 0.041, 0.041, 0.022, [px, py, 0.195], [0, 0, oct], 'shrine_band_mid');
      cone(Gold, 8, 0.044, 0.044, 0.024, [px, py, 0.318], [0, 0, oct], 'shrine_band_top');
      cone(Gold, 8, 0.072, 0.072, 0.052, [px, py, 0.360], [0, 0, oct], 'shrine_bowl'); // 0.334..0.386
      cone(Gold, 8, 0.083, 0.083, 0.016, [px, py, 0.392], [0, 0, oct], 'shrine_bowl_rim'); // 0.384..0.400
      ico(Glow, [0.046, 0.046, 0.076], [px, py, 0.462], [0, 0, 0.4 * sx * sy + 0.2], 1, 'shrine_crystal'); // 0.386..0.538
      ico(Gold, [0.016, 0.016, 0.016], [px, py, 0.548], null, 1, 'shrine_cap'); // top 0.564
    }
  }
}

// ---------------------------------------------------------------------------
// QA stage, export, contact sheets
// ---------------------------------------------------------------------------

async function buildStage() {
  await ba.session.reset({});
  C.scene.render.engine = 'CYCLES';
  C.scene.cycles.device = 'CPU';
  C.scene.cycles.samples = 40;
  C.scene.cycles.use_denoising = true;
  C.scene.cycles.max_bounces = 4;
  C.scene.render.resolution_x = 640;
  C.scene.render.resolution_y = 640;
  C.scene.render.resolution_percentage = 100;
  try { C.scene.view_settings.view_transform = 'AgX'; } catch (e) {}
  try { C.scene.view_settings.look = 'AgX - Medium High Contrast'; } catch (e) {}

  const world = D.worlds.new('QaWorld');
  C.scene.world = world;
  world.use_nodes = true;
  const bg = world.node_tree.nodes.get('Background');
  bg.inputs.get('Color').default_value = [0.014, 0.020, 0.034, 1];
  bg.inputs.get('Strength').default_value = 1.0;

  bpy.ops.mesh.primitive_plane_add({ size: 14, location: [0, 0, -0.002] });
  const ground = C.active_object;
  ground.name = 'QaGround';
  const gm = makeMat('QaGroundMat', '#2c3440', 0.92, 0.0);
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
  addArea('QaKey', [1.9, -2.5, 2.9], [0, 0, 0.25], 170, [1.0, 0.86, 0.70], 2.4);
  addArea('QaFill', [-2.4, -1.4, 1.7], [0, 0, 0.25], 55, [0.66, 0.78, 1.0], 3.0);
  addArea('QaRim', [-1.5, 2.5, 2.3], [0, 0, 0.35], 130, [0.72, 0.84, 1.0], 1.6);
}

async function finalizeAndExport(name) {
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
  if (tris > 2500) throw new Error(`${name}: over triangle budget (${tris})`);
  if (matList.length > 6) throw new Error(`${name}: over material budget (${matList.length})`);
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
    bounds: { min: mn.map((v) => +v.toFixed(3)), max: mx.map((v) => +v.toFixed(3)) },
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
  const s = clamp(0.78 + 0.42 * zmax, 0.85, 1.28);
  const tz = zmax * 0.42;
  const views = [
    { label: 'Hero 3/4', location: [1.28 * s, -1.74 * s, 1.22 * s + zmax * 0.12], target: [0, 0, tz], lens: 55 },
    { label: 'Front', location: [0, -2.35 * s, 0.42 + zmax * 0.30], target: [0, 0, tz], lens: 55 },
    { label: 'Rear', location: [-1.12 * s, 2.20 * s, 0.95 * s + zmax * 0.18], target: [0, 0, tz], lens: 55 },
    { label: 'Tactical Top', location: [0, 0.0001, 1.72 + 0.55 * zmax], target: [0, 0, 0.10], lens: 55 },
  ];
  const sheet = await ba.render.contact_sheet({
    path: `${QA_DIR}/sheet_${key}.png`,
    preset: 'scene',
    tile_width: 520,
    tile_height: 520,
    cols: 2,
    title: `prop_${key} - 4-Angle Cycles QA`,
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
  { key: 'fort', name: 'prop_fort', fn: buildFort },
  { key: 'cracked_wall', name: 'prop_cracked_wall', fn: buildCrackedWall },
  { key: 'barricade', name: 'prop_barricade', fn: buildBarricade },
  { key: 'rubble', name: 'prop_rubble', fn: buildRubble },
  { key: 'seize_shrine', name: 'prop_seize_shrine', fn: buildShrine },
];

await buildStage();
const results = [];
for (const b of BUILDERS) {
  parts = [];
  b.fn();
  const stats = await finalizeAndExport(b.name);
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

return { props: results, scene_objects: Array.from(D.objects).map((o) => `${o.name}:${o.type}`) };
