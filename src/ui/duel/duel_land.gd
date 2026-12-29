class_name DuelLand
extends RefCounted
## What the country around a duel looks like: which painted distance, which ground, which props stand where.
## Only tables and the choice between them; DuelStage builds the set.

const MODELS: String = "res://assets/models/duel/scenery/%s"
const PICTURES: String = "res://assets/textures/duel/%s.png"

## The painted distances. "turns": how often the strip fits around the horizon; "begin": which part of it lies straight
## ahead; "lip": where the ground ends in front of a valley, 0 if it runs on into the picture.
const DISTANCES: Dictionary = {
	"green": {"turns": 6.0, "begin": 0.53, "haze": Color("d6eaf2"), "key": Color("ffe4b2"), "fill": Color("adcdf7"), "lip": 0.0, "dapple": 1.0},
	"burned": {"turns": 6.0, "begin": 0.53, "haze": Color("d9beb2"), "key": Color("ffd0a2"), "fill": Color("adb7d3"), "lip": 0.0, "dapple": 0.0},
	"castle": {"turns": 6.0, "begin": 0.587, "haze": Color("c4dcee"), "key": Color("ffe0ae"), "fill": Color("adc6f5"), "lip": -3.3, "dapple": 0.45},
	"mountain": {"turns": 6.0, "begin": 0.402, "haze": Color("e7d6dd"), "key": Color("ffd39c"), "fill": Color("a7bcec"), "lip": -3.6, "dapple": 0.0},
	"desert": {"turns": 6.0, "begin": 0.672, "haze": Color("f6c6a8"), "key": Color("ffe0ad"), "fill": Color("a7b9e2"), "lip": 0.0, "dapple": 0.0},
	"snow": {"turns": 6.0, "begin": 0.663, "haze": Color("d5cce8"), "key": Color("ffe2bc"), "fill": Color("9dbbee"), "lip": 0.0, "dapple": 0.0},
}
## Sky colours of the board's moods (BoardView), to know the land again from a mood without a "biome" of its own.
const MOOD_SKIES: Dictionary = {
	"ember": Color(0.14, 0.08, 0.11), "frost": Color(0.16, 0.30, 0.52), "desert": Color(0.20, 0.46, 0.78), "highland": Color(0.23, 0.41, 0.64),
	"citadel": Color(0.22, 0.40, 0.70), "dusk": Color(0.05, 0.08, 0.16), "plains": Color(0.20, 0.42, 0.74),
}
## Lands whose weather and light rule whatever tile the fight is on.
const BIOME_DISTANCE: Dictionary = {"frost": "snow", "desert": "desert", "ember": "burned"}
const TERRAIN_DISTANCE: Dictionary = {
	"snow": "snow", "ice": "snow", "desert": "desert", "burning_forest": "burned", "scorched_earth": "burned",
	"fort": "castle", "cracked_wall": "castle", "rubble": "castle", "mountain": "mountain",
}
## Where the ground melts into the painted distance, metres behind the fight; on a bridge the water ends at the painted meadow.
const MELT: Vector2 = Vector2(4.6, 9.8)
const MELT_BRIDGE: Vector2 = Vector2(2.9, 4.6)
const NEUTRAL_DISTANCE: Dictionary = {"highland": "mountain", "citadel": "castle"}

## Grounds: pictures of the trodden middle and of the verge, repeats per metre of both, where the middle ends behind and
## in front of the fighters, how wavy that edge is, how much the middle mirrors the sky (negative: the verge does).
const GROUNDS: Dictionary = {
	"plains": {"path": "turf", "verge": "turf", "often": Vector2(0.58, 0.58), "edge": Vector2(-1.5, 1.9), "wavy": 1.0, "mirror": 0.0, "path_tint": Color(1.0, 0.98, 1.1), "verge_tint": Color(0.92, 0.95, 0.9), "grass": 1.0},
	"road": {"path": "earth", "verge": "turf", "often": Vector2(0.385, 0.58), "edge": Vector2(-1.30, 1.55), "wavy": 1.0, "mirror": 0.0, "path_tint": Color(0.88, 0.89, 0.98), "verge_tint": Color(0.90, 0.91, 0.98), "grass": 1.0},
	"forest": {"path": "earth", "verge": "turf", "often": Vector2(0.385, 0.58), "edge": Vector2(-1.00, 1.35), "wavy": 1.5, "mirror": 0.0, "path_tint": Color(0.74, 0.75, 0.76), "verge_tint": Color(0.66, 0.76, 0.80), "grass": 1.2},
	"burning_forest": {"path": "earth", "verge": "earth", "often": Vector2(0.385, 0.5), "edge": Vector2(-1.15, 1.45), "wavy": 1.4, "mirror": 0.0, "path_tint": Color(0.66, 0.66, 0.80), "verge_tint": Color(0.40, 0.40, 0.52), "grass": 0.45},
	"scorched_earth": {"path": "earth", "verge": "earth", "often": Vector2(0.385, 0.5), "edge": Vector2(-1.30, 1.55), "wavy": 1.4, "mirror": 0.0, "path_tint": Color(0.54, 0.54, 0.66), "verge_tint": Color(0.34, 0.34, 0.45), "grass": 0.2},
	"fort": {"path": "flags", "verge": "flags", "often": Vector2(0.38, 0.38), "edge": Vector2(-60.0, 60.0), "wavy": 0.0, "mirror": 0.0, "path_tint": Color(0.93, 0.93, 0.96), "verge_tint": Color(0.93, 0.93, 0.96), "grass": 0.12},
	"cracked_wall": {"path": "flags", "verge": "flags", "often": Vector2(0.38, 0.38), "edge": Vector2(-60.0, 60.0), "wavy": 0.0, "mirror": 0.0, "path_tint": Color(0.90, 0.90, 0.93), "verge_tint": Color.WHITE, "grass": 0.2},
	"barricade": {"path": "earth", "verge": "turf", "often": Vector2(0.385, 0.58), "edge": Vector2(-1.60, 1.70), "wavy": 1.2, "mirror": 0.0, "path_tint": Color(0.86, 0.87, 0.95), "verge_tint": Color(0.90, 0.91, 0.98), "grass": 0.8},
	"rubble": {"path": "flags", "verge": "stony", "often": Vector2(0.45, 0.45), "edge": Vector2(-1.75, 1.50), "wavy": 1.3, "mirror": 0.0, "path_tint": Color(0.88, 0.88, 0.92), "verge_tint": Color(0.80, 0.86, 1.0), "grass": 0.3},
	"mountain": {"path": "stony", "verge": "turf", "often": Vector2(0.45, 0.58), "edge": Vector2(-60.0, 1.75), "wavy": 1.2, "mirror": 0.0, "path_tint": Color(0.88, 0.92, 1.02), "verge_tint": Color(0.86, 0.90, 0.9), "grass": 0.6},
	"desert": {"path": "sand", "verge": "sand", "often": Vector2(0.385, 0.385), "edge": Vector2(-60.0, 60.0), "wavy": 0.0, "mirror": 0.0, "path_tint": Color(0.95, 0.90, 1.05), "verge_tint": Color(0.95, 0.90, 1.05), "grass": 0.0},
	"snow": {"path": "snow", "verge": "snow", "often": Vector2(0.32, 0.32), "edge": Vector2(-60.0, 60.0), "wavy": 0.0, "mirror": 0.0, "path_tint": Color(0.91, 0.90, 0.97), "verge_tint": Color(0.93, 0.92, 0.98), "grass": 0.0},
	"ice": {"path": "ice", "verge": "snow", "often": Vector2(0.24, 0.32), "edge": Vector2(-2.70, 2.15), "wavy": 1.6, "mirror": 0.6, "path_tint": Color(0.84, 0.93, 0.93), "verge_tint": Color(0.95, 0.93, 1.0), "grass": 0.0},
	"bridge": {"path": "planks", "verge": "water", "often": Vector2(0.60, 0.42), "edge": Vector2(-1.30, 60.0), "wavy": 0.0, "mirror": -0.55, "path_tint": Color(0.92, 0.90, 0.90), "verge_tint": Color.WHITE, "grass": 0.0},
	"water": {"path": "water", "verge": "turf", "often": Vector2(0.42, 0.58), "edge": Vector2(-2.30, 2.05), "wavy": 1.6, "mirror": 0.55, "path_tint": Color(0.92, 0.95, 0.96), "verge_tint": Color(0.90, 0.91, 0.98), "grass": 0.8},
}

## Half the width of a prop where heads and weapons are (0.7 to 1.9 m above the ground), and its height, at scale 1.
const SHAPES: Dictionary = {
	"oak": Vector2(0.62, 3.1), "oak_burned": Vector2(0.95, 3.1), "fir": Vector2(0.95, 3.05), "fir_burned": Vector2(0.95, 3.05), "bush": Vector2(0.45, 0.60), "boulder": Vector2(0.45, 0.62), "fence": Vector2(0.60, 0.62), "fence_burned": Vector2(0.60, 0.62),
	"fern": Vector2(0.30, 0.42), "fern_burned": Vector2(0.30, 0.42), "embers": Vector2(0.22, 0.17), "wall": Vector2(1.39, 1.52), "tower": Vector2(0.92, 3.23), "ruin": Vector2(0.75, 1.41), "rubble": Vector2(0.50, 0.42), "banner": Vector2(0.40, 1.40), "banner_wall": Vector2(0.40, 0.9),
	"brazier": Vector2(0.30, 0.95), "spire": Vector2(0.95, 3.2), "sandstone": Vector2(0.55, 1.11), "sandrock": Vector2(0.36, 0.33), "cactus": Vector2(0.42, 1.28), "dry_bush": Vector2(0.32, 0.38), "palm": Vector2(0.45, 1.75),
	"snow_fir": Vector2(1.05, 3.05), "snow_boulder": Vector2(0.55, 0.55), "ice": Vector2(0.38, 0.91), "frozen_tree": Vector2(0.85, 1.70), "slab": Vector2(0.36, 0.05), "pebble": Vector2(0.1, 0.08),
}
## Props with a picture of another name.
const PICTURE_OF: Dictionary = {"wall": "masonry", "tower": "masonry", "ruin": "masonry", "rubble": "masonry", "banner": "masonry", "banner_wall": "masonry", "brazier": "masonry"}
## Broad and quiet: may stand behind a head in the wide shots.
const CALM: Array[String] = ["tower", "wall", "ruin", "banner_wall", "spire", "sandstone", "palm"]
## The same shape with another picture: [model, picture].
const VARIANTS: Dictionary = {"bush_burned": ["bush", "bush_burned"], "boulder_burned": ["boulder", "boulder_burned"]}
## Colour a picture is multiplied with.
const TINTS: Dictionary = {
	"masonry": Color(1.10, 1.09, 1.08), "boulder": Color(0.92, 0.92, 0.96), "spire": Color(1.24, 1.18, 1.10), "sandstone": Color(1.42, 1.32, 1.36),
	"sandrock": Color(1.12, 1.10, 1.14), "cactus": Color(1.22, 1.06, 1.16), "palm": Color(1.0, 0.92, 0.95), "snow_boulder": Color(1.05, 1.03, 1.0),
}
const WITH_BUMP: Array[String] = ["oak", "oak_burned", "fir", "fir_burned", "bush", "boulder", "spire", "sandstone", "sandrock", "snow_boulder", "frozen_tree"]

## Where things stand: [prop, x outwards from the middle, z, turn in degrees, scale]. "left"/"right": behind the fight on
## that side. "far": wide outside, seen only when the camera looks past a fighter. "front": the corner before the
## fight, which steps aside when the camera comes close; "front_right" if the right one is different.
const SETS: Dictionary = {
	"plains": {
		"left": [["oak", 3.25, -2.1, 0, 0.98], ["bush", 2.75, -3.1, 20, 0.75], ["bush", 5.0, -5.6, 100, 1.2]],
		"right": [["bush", 2.75, -2.5, 200, 0.95], ["boulder", 2.35, -2.3, 20, 0.6], ["fir", 3.5, -6.2, 0, 0.85], ["fir", 4.3, -7.6, 60, 0.95]],
		"far": [["fir", 7.6, -5.0, 0, 1.0], ["fir", 9.0, -7.0, 70, 1.15]],
		"front": [["boulder", 1.78, 1.05, 200, 0.72], ["fern", 1.42, 1.45, 30, 0.8]],
		"front_right": [],
	},
	"road": {
		"left": [["oak", 3.12, -1.45, 0, 1.08], ["fence", 1.92, -1.80, -4, 0.86], ["bush", 5.2, -4.6, 40, 1.15]],
		"right": [["fir", 3.75, -4.2, 20, 1.10], ["fir", 3.30, -6.6, 80, 0.80], ["fir", 3.60, -9.4, 40, 0.65], ["boulder", 2.55, -2.6, 10, 0.72], ["bush", 5.2, -3.0, 70, 0.9]],
		"far": [["fir", 7.7, -4.6, 0, 1.05], ["fir", 9.4, -6.8, 50, 1.2]],
		"front": [["boulder", 1.66, 1.10, 160, 0.92], ["fern", 1.36, 1.55, 10, 0.95]],
		"front_right": [],
	},
	"forest": {
		"left": [["oak", 2.95, -1.7, 8, 1.05], ["fir", 4.2, -4.0, 40, 0.95], ["fir", 5.6, -5.0, 90, 1.0], ["fir", 6.2, -3.2, 90, 1.1], ["fern", 2.0, -1.6, 0, 1.0]],
		"right": [["fir", 3.35, -3.5, 10, 0.95], ["fir", 4.6, -4.6, 60, 1.05], ["fir", 3.1, -6.2, 120, 0.8], ["fir", 4.1, -8.0, 0, 0.9], ["fern", 2.4, -1.9, 50, 1.0], ["boulder", 2.5, -2.4, 130, 0.65]],
		"far": [["fir", 7.4, -4.4, 0, 1.1], ["fir", 8.6, -6.2, 50, 1.25], ["fir", 10.2, -6.0, 90, 1.2]],
		"front": [["fern", 1.40, 1.45, 10, 1.0], ["boulder", 1.80, 1.0, 100, 0.8]],
		"front_right": [],
	},
	"burning_forest": {
		"left": [["oak_burned", 3.0, -1.6, 0, 1.0], ["fir_burned", 4.3, -4.2, 10, 0.95], ["fir_burned", 6.2, -5.4, 90, 0.9], ["embers", 2.05, -1.6, 20, 1.1], ["fern_burned", 2.35, -1.25, 0, 0.9]],
		"right": [["fir_burned", 3.6, -4.0, 20, 1.0], ["fir_burned", 3.3, -6.6, 80, 0.75], ["embers", 2.35, -2.0, 0, 1.2], ["boulder_burned", 2.7, -2.6, 40, 0.7]],
		"far": [["fir_burned", 7.6, -4.6, 0, 1.05], ["oak_burned", 9.0, -6.4, 50, 1.1]],
		"front": [["boulder_burned", 1.78, 1.05, 160, 0.8], ["fern_burned", 1.40, 1.45, 10, 0.9]],
		"front_right": [],
	},
	"scorched_earth": {
		"left": [["oak_burned", 3.3, -1.8, 0, 0.90], ["boulder_burned", 2.0, -2.0, 60, 0.75], ["embers", 1.6, -1.8, 0, 0.9], ["fence_burned", 1.75, -3.4, 15, 0.9]],
		"right": [["boulder_burned", 2.6, -2.2, 200, 0.95], ["embers", 2.0, -1.7, 70, 1.0], ["oak_burned", 4.3, -4.8, 180, 0.85]],
		"far": [["fir_burned", 7.8, -5.0, 0, 1.0], ["boulder_burned", 6.2, -3.0, 50, 1.3]],
		"front": [["boulder_burned", 1.78, 1.05, 160, 0.85], ["fern_burned", 1.40, 1.50, 10, 0.8]],
		"front_right": [],
	},
	"fort": {
		"left": [["tower", 2.42, -2.70, 8, 0.62], ["wall", 3.86, -1.90, 35, 0.98], ["banner_wall", 3.16, -2.14, 35, 0.72], ["brazier", 2.45, -1.62, 6, 0.72], ["rubble", 1.45, -2.55, 10, 0.75]],
		"right": [["ruin", 2.85, -2.45, -18, 0.95], ["wall", 4.6, -2.0, -24, 0.95], ["rubble", 1.95, -2.55, 170, 0.5]],
		"far": [["wall", 6.9, -2.9, -8, 1.0], ["wall", 9.6, -3.3, -8, 1.0]],
		"front": [],
		"front_right": [],
	},
	"cracked_wall": {
		"left": [["ruin", 3.05, -2.35, 12, 1.08], ["wall", 5.55, -2.05, 16, 1.0], ["rubble", 1.72, -2.05, 40, 0.8]],
		"right": [["ruin", 3.55, -2.45, -20, 1.0], ["banner", 2.62, -2.05, -12, 0.8], ["wall", 5.95, -2.6, -14, 1.0]],
		"far": [["wall", 8.4, -2.9, -6, 1.0]],
		"front": [["rubble", 1.80, 1.10, 100, 0.8]],
		"front_right": [],
	},
	"barricade": {
		"left": [["fence", 1.75, -1.75, -8, 0.90], ["fence", 2.95, -1.55, 10, 0.95], ["oak", 3.7, -2.9, 0, 1.0], ["bush", 5.0, -4.0, 0, 1.0]],
		"right": [["fence", 2.0, -1.85, 7, 0.92], ["fence", 3.2, -1.65, -9, 0.95], ["fir", 3.7, -4.6, 0, 1.0], ["fir", 3.4, -7.0, 0, 0.75], ["boulder", 2.75, -2.75, 60, 0.7]],
		"far": [["fir", 7.7, -4.6, 0, 1.05], ["fir", 9.4, -6.8, 50, 1.2]],
		"front": [["fern", 1.42, 1.45, 10, 0.9], ["boulder", 1.80, 1.05, 100, 0.7]],
		"front_right": [],
	},
	"rubble": {
		"left": [["ruin", 3.15, -2.35, 14, 1.0], ["rubble", 1.85, -1.75, 0, 1.0], ["rubble", 1.45, -2.7, 140, 0.7], ["tower", 5.4, -2.9, 0, 0.8]],
		"right": [["rubble", 2.15, -1.95, 200, 1.05], ["ruin", 3.9, -2.55, -22, 0.95], ["rubble", 2.9, -2.5, 80, 0.7]],
		"far": [["wall", 7.6, -2.9, -6, 1.0]],
		"front": [["rubble", 1.80, 1.10, 100, 0.85]],
		"front_right": [],
	},
	"mountain": {
		"left": [["spire", 3.65, -3.35, 10, 1.05], ["spire", 2.70, -3.6, 70, 0.62], ["fir", 3.35, -2.2, 0, 0.72], ["ruin", 1.95, -2.75, 10, 0.60], ["boulder", 2.65, -1.35, 60, 0.70], ["rubble", 1.52, -2.0, 20, 0.6]],
		"right": [["boulder", 2.75, -1.95, 130, 0.9], ["bush", 3.2, -2.5, 0, 0.7], ["fir", 3.9, -3.0, 0, 0.8]],
		"far": [["spire", 7.6, -3.6, 40, 1.1], ["fir", 6.5, -2.8, 0, 0.8]],
		"front": [["boulder", 1.80, 0.95, 30, 1.0], ["slab", 1.35, 1.35, 30, 1.0]],
		"front_right": [],
	},
	"desert": {
		"left": [["sandstone", 3.15, -2.9, 0, 1.25], ["palm", 2.70, -3.5, 0, 1.15], ["cactus", 2.75, -1.60, 10, 0.95], ["dry_bush", 2.12, -1.35, 0, 1.15], ["sandrock", 1.75, -2.3, 40, 0.8]],
		"right": [["sandstone", 3.05, -2.9, 160, 1.35], ["cactus", 2.70, -1.75, 200, 1.0], ["dry_bush", 2.12, -1.65, 90, 0.95], ["sandrock", 2.85, -1.25, 10, 1.0]],
		"far": [["sandstone", 7.6, -4.0, 60, 1.6], ["cactus", 6.6, -3.0, 40, 1.05]],
		"front": [["sandrock", 1.62, 1.35, 20, 0.62], ["sandrock", 1.25, 1.75, 0, 0.3]],
		"front_right": [],
	},
	"snow": {
		"left": [["snow_fir", 4.25, -3.0, 0, 1.0], ["snow_fir", 5.4, -5.6, 60, 0.95], ["frozen_tree", 3.05, -1.9, 0, 0.95], ["ice", 2.35, -1.75, 0, 0.70], ["snow_boulder", 2.75, -1.35, 0, 0.75]],
		"right": [["snow_fir", 3.65, -3.6, 120, 1.0], ["snow_boulder", 2.55, -2.3, 180, 0.8], ["ice", 1.95, -2.5, 160, 0.5], ["snow_fir", 3.4, -6.4, 30, 0.8]],
		"far": [["snow_fir", 7.7, -4.6, 0, 1.05], ["snow_fir", 9.4, -6.6, 50, 1.2]],
		"front": [["snow_boulder", 1.62, 1.30, 20, 0.45]],
		"front_right": [],
	},
	"ice": {
		"left": [["ice", 2.75, -2.9, 20, 1.0], ["snow_fir", 4.3, -3.4, 0, 0.98], ["snow_boulder", 3.15, -2.55, 0, 0.8], ["frozen_tree", 3.4, -2.8, 180, 1.0]],
		"right": [["ice", 2.45, -3.0, 160, 0.9], ["snow_boulder", 3.1, -2.9, 180, 0.9], ["snow_fir", 3.7, -4.4, 120, 1.0]],
		"far": [["snow_fir", 7.7, -4.6, 0, 1.05], ["ice", 6.4, -3.4, 0, 1.4]],
		"front": [["snow_boulder", 1.62, 1.35, 20, 0.5]],
		"front_right": [],
	},
	"bridge": {
		"left": [["fence", 0.62, -1.42, 0, 0.98], ["fence", 1.80, -1.42, 0, 0.98], ["fence", 2.98, -1.42, 0, 0.98], ["oak", 4.3, -4.6, 180, 1.0], ["bush", 5.2, -6.4, 0, 1.1]],
		"right": [["fence", 0.56, -1.42, 0, 0.98], ["fence", 1.74, -1.42, 0, 0.98], ["fence", 2.92, -1.42, 0, 0.98], ["fir", 3.5, -5.8, 0, 0.95], ["bush", 4.4, -5.0, 90, 1.0]],
		"far": [["fence", 4.12, -1.42, 0, 0.98], ["fir", 7.7, -5.6, 0, 1.05], ["fir", 9.4, -6.8, 50, 1.2]],
		"front": [],
		"front_right": [],
	},
	"water": {
		"left": [["oak", 3.5, -3.1, 0, 1.0], ["boulder", 2.35, -2.75, 0, 0.6], ["fern", 2.0, -2.75, 0, 0.9], ["bush", 5.0, -5.0, 0, 1.1]],
		"right": [["boulder", 2.4, -2.85, 90, 0.75], ["fern", 1.9, -2.95, 60, 1.0], ["fir", 3.75, -4.6, 0, 1.0], ["fir", 3.35, -7.0, 0, 0.75]],
		"far": [["fir", 7.7, -4.8, 0, 1.05], ["fir", 9.4, -6.8, 50, 1.2]],
		"front": [["boulder", 1.78, 1.50, 160, 0.7]],
		"front_right": [],
	},
}
const PLACES: Array[String] = ["left", "right", "far", "front", "front_right"]
## What grows where it is cold, dry or burned.
const SWAPS: Dictionary = {
	"snow": {"oak": "frozen_tree", "fir": "snow_fir", "bush": "snow_boulder", "boulder": "snow_boulder", "fern": "", "oak_burned": "frozen_tree"},
	"desert": {"oak": "palm", "fir": "palm", "bush": "dry_bush", "boulder": "sandrock", "fern": "dry_bush", "spire": "sandstone"},
	"burned": {"oak": "oak_burned", "fir": "fir_burned", "bush": "bush_burned", "boulder": "boulder_burned", "fern": "fern_burned", "fence": "fence_burned"},
}
## Turf in those lands: [picture, tint].
const TURF_SWAPS: Dictionary = {"snow": ["snow", Color(0.95, 0.93, 1.0)], "desert": ["sand", Color.WHITE], "burned": ["earth", Color(0.40, 0.40, 0.52)]}


static func biome_of(mood: Dictionary) -> String:
	if mood.has("biome"):
		return String(mood["biome"])
	var top: Color = mood["sky_top"]
	var best: String = "plains"
	var least: float = 0.02
	for biome: String in MOOD_SKIES:
		var sky: Color = MOOD_SKIES[biome]
		var gap: float = absf(sky.r - top.r) + absf(sky.g - top.g) + absf(sky.b - top.b)
		if gap < least:
			least = gap
			best = biome
	return best


## The painted distance for a fight between two tiles.
static func distance_of(left: String, right: String, biome: String) -> String:
	if BIOME_DISTANCE.has(biome):
		return BIOME_DISTANCE[biome]
	for terrain: String in [left, right]:
		if TERRAIN_DISTANCE.has(terrain):
			return TERRAIN_DISTANCE[terrain]
	return NEUTRAL_DISTANCE.get(biome, "green")


static func ground_of(terrain: String, distance: String) -> Dictionary:
	var ground: Dictionary = GROUNDS.get(terrain, GROUNDS["plains"])
	if not TURF_SWAPS.has(distance):
		return ground
	ground = ground.duplicate()
	for part: String in ["path", "verge"]:
		if ground[part] == "turf":
			ground[part] = TURF_SWAPS[distance][0]
			ground[part + "_tint"] = TURF_SWAPS[distance][1]
	return ground


## Props of one side of the set, already exchanged for what stands in that land.
static func props_of(terrain: String, place: String, distance: String) -> Array[Array]:
	var out: Array[Array] = []
	var swap: Dictionary = SWAPS.get(distance, {})
	for item: Array in (SETS.get(terrain, SETS["plains"]) as Dictionary)[place]:
		var prop: String = swap.get(item[0], item[0])
		if prop != "":
			out.append([prop, item[1], item[2], item[3], item[4]])
	return out


static func model_path(prop: String) -> String:
	return MODELS % (model_of(prop) + ".glb")


static func model_of(prop: String) -> String:
	return VARIANTS[prop][0] if VARIANTS.has(prop) else prop


static func picture_path(prop: String) -> String:
	return MODELS % (String(VARIANTS[prop][1] if VARIANTS.has(prop) else PICTURE_OF.get(prop, prop)) + ".png")


static func shape_of(prop: String) -> Vector2:
	return SHAPES.get(model_of(prop), Vector2(0.4, 0.5))
