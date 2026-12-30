# Fighters for the 3D duel

A fighter is one short script of descriptions. `cedric.py` (human, plate, cowl, cape, sword) and `thrain.py`
(dwarf, beard, helmet, axe, shield) are the examples to copy from.

| File | What it holds |
| --- | --- |
| `parts.py` | `Fighter`: plates, trunk, cape, cowl, belt, skirt, arms, hands, legs, boots, fur |
| `parts_head.py` | `Head`: skull and face shape, ears, locks, beard, braid, band, helmet, horn, hood |
| `parts_arms.py` | weapons and shields |
| `parts_woman.py` | `lady(outline)`: the head of a grown woman for `F.head(**lady(FACE))`, turned from the outline of the drawn face |
| `parts_man.py` | `man(outline, chin=…)`: the same for a man: wider neck, bigger nose, ears that stand off |
| `parts_curls.py` | `Curls`: thick locks with free, hooked tips, traced with pixel numbers from front, side and back of a drawing; `fit_hair` presses hair that is already traced onto another head |
| `parts_blades.py`, `parts_poles.py` | katana and scabbard; shaft, spear head from an outline, butt |
| `parts_thorns.py` | raised ridges and thorns on plates and shields |
| `face_drawn.py` | `drawn_face(...)`: the four faces taken from the drawn sheet `drawn/faces_<id>.png` and laid on the head |
| `parts_hair.py` | `Mane`: long hair (`front` traced from the drawn face, `swoop` combed over the skull, `sheaf` a row of waves, `flow`, `raw`, `body` the dark ground below), `plait` |
| `parts_finery.py` | circlet, drops, hoops, brooch, open diamonds, buckle, strap, leaf, star; `small_leaf` with eight triangles for laurels |
| `parts_robe.py` | collar, bell sleeve, mantle, hanging panel, second cape border, `gown_chains`, `leave_away` |
| `parts_cloak.py` | cloth thrown over one shoulder (`drape`), a coloured field with a crest on the cape (`cape_picture`, its texture from the drawn sheet with `field_texture`), short rolled sleeve |
| `parts_greatsword.py` | greatsword for two hands with a lion's head on the guard |
| `parts_magic.py` | star, crescent, scrolls on cloth, long pendants, spell book, open hand under a floating light |
| `parts_witch.py` | `WitchHat` (`pin` finds places for charms on crown and brim), bird's skull, bones, flower, lavender, chain; `sprig` of leaves stitched on cloth, `ruffle`, `coil` of hair, hanging lantern and `fist_round_ring` |
| `parts_hood.py` | raised hood with a golden border |
| `parts_staff.py` | shaft, ferrule, crystal head, closed book |
| `parts_layers.py` | `fold_layer`: cloth in layers round neck and shoulders with crisp edges running to a point in front and behind (lowered hood, scarf, shoulder cape) |
| `parts_bow.py`, `arrows.py` | bow with a string that can be drawn, quiver, arrows; `arrows.py` writes `arrow_<key>.glb` |
| `parts_crossbow.py` | siege crossbow with drum, cogwheel and crank, and its bricks: `crossbow_table`, `siege_crossbow`, `cogwheel`, `brick` |
| `parts_orc.py` | `Orc` (a `Fighter`): orc head with tusks, bare trunk and arms, big fists, big boots, fur shawl, sash, skull buckle, slabs, spikes, leg rings; `mark` paints a sharp sign on any part |
| `parts_fur.py` | soft thick fur in a few big rows: `collar` round neck and shoulders, `cuff` round a limb, `strokes` paints its picture. For all new fur; `Orc.shawl` stays for the finished ones |
| `parts_goblin.py` | `goblin_head` (after the drawn outline, also with a long nose), `goblin_ears`, `tone_skin`, `on_cap`, `patch` and `stitch` for sewn caps, `lacing` for quivers |
| `parts_shroud.py` | hood after a drawn outline, also pointed (`shroud`, `loft`; `widest=` puts its broadest place further back, behind the ears), coat with a slit (`coat_half`), `border` along its edges, ornaments that lie on cloth (`on_grid`, `strokes_on`), `puff_sleeve`, bright line round the sole (`sole_line`) |
| `parts_fleece.py` | coats of the steppe: rolls of `fleece` along a border, `woven` (picture with zigzag bands) laid on coat and sleeves (`lay_coat`, `lay_sleeve`) |
| `parts_dreads.py` | `Dreads`: thick round ropes of hair with a pointed end, tied with bands |
| `parts_flask.py` | alchemy: flasks, tubes and vials with painted glass and liquid (`potions`, `bottle`, `tube`), `goggles`, a `stained` apron |
| `parts_locks.py` | Broad locks traced from a drawing, flat with crisp edges and dark valleys between them, and smooth ringed horns. |
| `parts_fringe.py` | Straight-cut fringe and the solid core of a ponytail, both in the head's space. |
| `parts_tome.py` | open spell book above a hand (`above_hand`, `open_tome` with emblem and corners), `flames` out of it, `loose_hand` for the arm that holds nothing |
| `parts_bones.py` | hands of bone (`bone_hand`: open, grip, loose), single bones, ring at the wrist |
| `parts_charms.py` | bead, fang, feather or leaf, small skull, staff of bones, crystal between horns |
| `parts_skeleton.py` | skeletons: `skull` (field), `skull_faces` (drawn faces from ahead and the drawn side view in one picture, no warping), `skull_mesh`, `rib_cage`, `spine`, `knee`, `shin`, `gloved_bones` (hand of fat finger bones on a dark glove). All bones lie on a dark body, so bends never pull them apart |
| `parts_tattered.py` | `Weathered` (rusty metal from one painted picture, "Rust:steel" and so on), `ragged` and `torn` (cloth with a traced torn hem and slits), `valleys` (darker folds) |
| `face.py` | paints the picture with the four faces: eyes, brows, mouth, stubble, scars, war paint, wrinkles |
| `hair_paint.py` | `columns(...)`: the picture on the locks, one colour set per column; `ribbons(...)`: smooth, with broad bands of light, for long hair |
| `surfaces.py` | materials (`metal`, `matte`, `painted`, `GOLD`), borders, one lock, one fist |
| `kit.py` | raw tools: fields, meshes, sweeps |
| `../skeleton.py` | turns the joint table into the bones the duel code expects |
| `../build_duel_rigs.py` | bone weights, soft shadows, writes the `.glb` |
| `rowan.py`, `brigand_1.py` | the first two fighters. They have their own builders and joints from the old miniatures |

## Build

```
<blender python> tools/duel_rig/models/cedric.py -- /tmp/cedric.npz
<python with numpy, scipy> tools/duel_rig/build_duel_rigs.py cedric --detail=/tmp/cedric.npz --out=assets/models/duel/duel_cedric.glb
<godot> --headless --import
```

The key is the character id; `DuelCasting.model_key` finds the model by it. The first step also writes
`<key>_face.png` and `<key>_hair.png` next to the script. `PARTS=head,hair` in front of the first command builds only
parts whose names start like that, to look at the mesh; the second step needs the whole model.

`rowan.py` and `brigand_1.py` still take the old route: `parts.json <key>` for the build script and a joints file as
first argument of the model script.

## Faces after a drawing

`maren.py`, `lyra.py` and `talia.py` show it. The drawn sheet is laid over the front view of the head:

1. Copy `faces_<id>.png` to `drawn/`. Read three pixel numbers in its first face: column of the middle, row of the pupils,
   row of the lowest point of the chin (`marks`). One pixel is then 0.103 / (chin - pupils) metres of the head's space;
   pupils stand at height 0.879, the chin at 0.776.
2. `FACE`: half width of the drawn face for some heights. `lady(FACE)` turns the head from it, `drawn_face(..., outline=FACE)`
   lays eyes, brows, nose and mouth of all four expressions on it. Between them the skin is clean, the duel has its own light.
3. `hide=[polygon, ...]` for strands and jewels across the face, a little larger than they are; `mirror=[...]` for a brow
   that is half covered. Keep the polygons 3 mm away from what is to stay: the edge is softened.
   `keep=[polygon, ...]` takes over what lies outside eyes, nose and mouth: scar, burn, folds of the forehead;
   `spread=[(side, low, high, metres)]` lets such a mark run on round the edge of the face.
   `own=[polygon, ...]`: a beauty mark or scar that the other half must not borrow. If hair covers one eye, hide that whole
   half above the lower lid; the free eye is then mirrored, which is cleaner than a patchwork of both.
4. Hair at the front: `M.front(((x, height, distance above the skull), ...), width)` with the numbers read from the same drawing.
5. Test: render the head from the front without perspective, 0.36 m wide, and blend it with the drawing at the same scale.
   Eyes, nose, mouth and chin must coincide; then look at it in the light of the duel (`gain`, `warm`, `rose`).

## Step by step

1. **Measure the drawing.** Pick the metres per pixel from the height (Cedric 1.13 m, Thrain 0.97 m with horns) and
   note heights and half widths: chin, eyes, shoulder, elbow, middle of the fist, belt, hip, knee, ankle, hem.
   Sheets are not drawn true from view to view; the front view wins, the side view gives the depths.
2. **Skeleton table** (`SKELETON`, see `../skeleton.py`). Only the left side; `"<joint>_r"` where the right one differs.
3. **Palette.** Take colours from the drawing, not from a render. `side_colour=True` on at most one or two cloths: the
   duel paints them in the colour of the side.
4. **Head.** All heads are described in the same space (chin 0.778, mouth 0.820, eyes 0.884, brows 0.905, skull top
   1.012); `scale` and the `neck` joint put it on the body. Start from `HUMAN` in `parts_head.py`, change what the
   drawing changes, paint the face with `H.paint`; it makes all four expressions (see below).
5. **Hair.** A dark `hair_cap`, then locks in rows from the nape upwards: `H.lay(L, width, (azimuth, elevation,
   height), ...)` from root to tip. Vary lean and length from lock to lock, or it looks like roof tiles. A beard is the
   same around its own body (`beard_body`, `about=`).
6. **Body**, from inside to outside: `trunk`, `cuirass`, plates, belt, cape, cowl, arms, legs, boots, weapon, shield.
7. **Look**: neutral light next to the drawing first (proportions), then the duel light, from the duel's side first.
   The duel camera sees the fighter's right side at three quarters.
8. **Count**: 20,000 to 35,000 triangles. Hair, head, cape and hands take most.
9. **Test**: add the fighter to `DUELS` and `STYLES` in `tests/test_duel_rigs.gd`, run
   `test_runner.gd -- --suite test_duel_rigs`, then play whole duels and look at the frames.

## Four faces

A duel shows a fighter calm, straining, hurt and with closed eyes. All four are in one picture, side by side:

| Field | 0 | 1 | 2 | 3 |
| --- | --- | --- | --- | --- |
| Face | `normal` | `effort` | `hurt` | `closed` |

* **Material**: `painted("<key>_face.png", ..., faces=4)` makes the build script name it `Skin_faces4` (`<name>_faces<number>`).
  `DuelRig` finds the material by this ending; without it a model has one face and `set_face()` does nothing.
* **UVs** are those of a single picture (0 to 1 over one field). The `.glb` holds the scale 1/4 in
  `KHR_texture_transform`, which Godot reads into `uv1_scale`. So the first field shows without any code, and the code
  only sets `uv1_offset.x = field / 4`. The glow uses the same picture and moves along.
* **Plain skin**: neck, ears and hands use the same material. They point at the upper left corner, which is plain skin in
  every field, so they never change.
* **Size**: 1024 x 682 per field, 4096 x 682 in all: as many pixels as one 2048 x 1365 face.

`H.paint` describes the normal face. `express()` in `face.py` derives the others: brows pulled down or lifted at the
inner end, narrowed or shut eyes, bared teeth or an open mouth. `faces=` corrects single values:

```
H.paint("thrain_face.png", skin=..., eyes=..., brows=..., mouth=...,
        faces={"effort": {"mouth": dict(y=0.8125, width=0.086)}, "hurt": {"mouth": dict(y=0.8085, height=0.050)}})
```

The keys per face are `eyes`, `brows`, `mouth`, `blush` and `extras` (more painters, for example tears). Brows have to be
painted to move: modelled brows (the raider's) stay where they are. Compare with `faces_<id>.png`, the drawing of the four.
Front projected heads (`face_rowan.py`, `face_brigand_1.py`) use the same painters through `OnCanvas`.

## Traps

**Skeleton and weapon**

* The fist is stiff on the weapon. In the resting pose the forearm must meet the shaft at about a right angle, with the
  edge on the far side. So a hanging arm points its weapon forward (`way` (0, 0.1, 1), `edge` (0, -1, 0)).
* A swung axe slips through the hand by up to 0.30 m, one-handed as well. Rest the hand right below the head (`held`)
  and leave that much shaft below it, or the fist closes on air and the axe creeps while it is stuck in the ground.
* Body travel in the clips is in metres, arm travel in arm lengths. Small fighters have the least slack: with arms that
  are too short a stuck axe is dragged along; with big hands on low shoulders the fist dips into the ground.
* `tip` and `base` mark the cutting part. For an axe give the distance towards the edge too: `(height, distance)`.
* `hip` is the hidden joint inside the hip plates. Put it as high as the belly allows (Cedric 0.555 with the belt at 0.608):
  a leg that is too short to reach its mark in a lunge drags the foot over the ground.
* The toe of the boot should end 0.14 to 0.16 in front of the ankle joint; the duel rolls the foot over that length.
* The shield arm rests bent, with the forearm pointing at the back of the shield.

**Second weapon**

* `"weapon_l": {"hand": "l", "way", "edge", "tip", "base"}` in the skeleton table: dagger or scabbard as its own node in the
  left hand. Mesh parts get the region `weapon_l`; `other_hand(...)` does it by itself.

**Bow, staff, long skirt**

* A crossbow sits in the right hand: `"weapon": crossbow_table(muzzle, string, span)`, +Y to the muzzle, +Z down. Its bone
  `weapon_string` draws string and limbs when moved towards -Y (not -Z as with a bow), up to about 0.18 m.
* A bow sits in the left hand: `"weapon": bow_table(LIMB, brace)`. It adds the bone `weapon_string` at the nock; moved
  towards -Z it draws the string and bends the limbs, up to about 0.35 m. Everything on the limbs needs the region `bow`,
  also golden tips, or they stay behind in the air.
* `arrow_<key>.glb` has no skeleton: origin at the nock, +Y to the point.
* A hand that takes the shaft as well (staff, lance): `F.fist(s, ..., second=True)`.
* A long robe: region `gown:<tag>` with `gown_chains(tag, angles, ...)` in the skeleton table; `"skirt": {"follow", "swing"}`
  says how much of it goes with the legs and how much swings. If the skirt hides the legs, use `follow` 1.0 and `swing`
  0.22 to 0.30, thin trousers below it, and cut hidden trousers (`leave_away`) only above mid thigh.
* A book lies above the open right hand: `"weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.16, "base": 0.06}`;
  the palm looks along the weapon's +Y, the fingers along its +Z. `above_hand(F, height, ahead)` gives the frame for the book.
* A lantern on a ring: the hand holds the ring (`fist_round_ring`), the lantern is a chain of three bones from the hand, region
  `dyn:lantern0`. The flame is at the last bone.
* A strip that hangs in front of a gown needs room: keep the gown behind it 4 cm further back at the hem.

**Shape**

* `rim` borders keep their width round corners, but a grid whose corner has less than about 60 degrees still gets a thin border.
* Hip plates need room (`off`) for a deep crouch, and stop at about 130 degrees or they come through the cape.
* The kneecap moves with the shin (region `kneecap`). Leave its lower half without a border, or draw it well inside the
  dip of the greave, or the two borders cross.
* A cowl is a handful of rolls that melt together. If the `base` is too big it swallows the folds.
* Lock tips are only sharp if the last step of the path is not doubled back; `even()` spaces the points by length.
* `open_=True` leaves out the underside of locks that lie on something solid. Never for locks that stick out.
* Under a robe (`skirt`) leave the trousers away, or give the robe 3 cm more than the legs.
* The cape's grid and the `cape` line of the skeleton must agree, above all at the hem.
* The cape hangs heavily and is pushed out of the body in a fall. Put the second point of its line high (about 0.23 m
  below the first for a human) and 3 cm further back than the straight line. With the point half-way down, Cedric's cape
  lay up to 8 cm inside the chest while falling; now it is 4 cm for a few frames. Thrain needed a third point (four in all).

* The cape's hem must not reach further forward than the ankle: `wrap` about 60, 72, 82 degrees for a narrow cape. The
  back foot stands beside it in guard and the test `duel_capes_hang_and_stay_out_of_the_body` counts every touch.
* Everything bound to `chest` widens the body that pushes the cape. Keep the bottom of a quiver close to the cape.
* `F.vambrace` and `F.shoulder_plate` are made of "Steel" unless `mat=` says otherwise.
* An open boot top shows the sky through it from the side: let the trousers fill it (`to` 0.78 and more).

* Long curls: neighbours wave in step (same phase, a little later each), every second one 1.5 cm further out, at least ten
  steps to a wave. Two layers waving against each other look like fur.
* Hair below a hat: drop what `WitchHat.covers()` says, otherwise tips come out of the brim.

**Colour**

* The duel lowers the shine of metals (`DuelRig._prepare_materials`) and its sky is blue: dark steel turns navy. Use a
  greyer colour than the drawing. Light hair and skin turn pale in the sun: go a step darker.
  Brown and red hair too: Rowan's drawn #9b4218 came out as #e87e3a. Measure in the duel light, not in the neutral picture.
* A material name must not end in `_cloth`; that ending is what `side_colour=True` adds.
* Neck, ears and hands with `uv=0.004` point at the upper left corner of the face picture, which is plain skin.
* Lines on the face that are thinner than 0.0015 vanish at duel size.

**Regions** decide the bone weights: `torso`, `chest`, `capelet`, `cape`, `dyn:<chain>`, `pauldron`, `lame`, `sleeve`,
`farm`, `hand`, `bow`, `string`, `gown:<tag>`, `leg`, `tasset`, `robe`, `kneecap`, `shin`, `boot`, `foot`, `head`, `neck`, `weapon`, `shield`. Paired
regions take `side="l"` or `"r"`. Chains with `hair` in the name swing like hair, `bandana` like ribbons, the rest like
cloth.
