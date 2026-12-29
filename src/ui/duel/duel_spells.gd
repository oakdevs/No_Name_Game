class_name DuelSpells
extends RefCounted
## What every spell of the duel looks like, and which one belongs to a weapon. DuelMagic plays them.
##
## path: how it comes: a BOLT flies from the hand, the SKY sends it down on the target, the GROUND carries it there.
## speed: metres per second of a bolt or of what runs along the ground (a critical is slower); takes: seconds from the
## sky. form: what is seen on the way, blow: what happens where it arrives; both are names in DuelMagic.
## core, main, deep: colours from the hottest part to the edge; smoke: what is left; light: what falls on both fighters;
## solid: ice or stone, shine: how much that glows by itself. shake: how much the ground feels it.
## words: parts of an item's id that name the spell. tags: terrain tags that do, statuses: what it inflicts, if no word
## does. Nothing here is a saturated red: on a body that would look like blood.

const BOLT: String = "bolt"
const SKY: String = "sky"
const GROUND: String = "ground"

const FIRE: String = "fire"
const FIRESTORM: String = "firestorm"
const METEOR: String = "meteor"
const FROST: String = "frost"
const WIND: String = "wind"
const GALE: String = "gale"
const TEMPEST: String = "tempest"
const THUNDER: String = "thunder"
const RADIANT: String = "radiant"
const STARLIGHT: String = "starlight"
const AETHER: String = "aether"
const DARK: String = "dark"
const DUSK: String = "dusk"
const MIASMA: String = "miasma"
const WITCHFIRE: String = "witchfire"

## Longer names first: a firestorm is no plain fire.
const TABLE: Dictionary = {
	FIRESTORM: {
		"path": GROUND, "speed": 6.4, "speed_critical": 5.6, "form": "eruptions", "blow": "pillar", "size": 0.12, "shake": 0.022,
		"core": Color(1.0, 0.94, 0.62), "main": Color(1.0, 0.58, 0.10), "deep": Color(0.84, 0.38, 0.10), "smoke": Color(0.24, 0.20, 0.19),
		"light": Color(1.0, 0.60, 0.26), "solid": Color(0.30, 0.25, 0.23), "words": ["firestorm", "inferno"], "tags": [], "statuses": [],
	},
	METEOR: {
		"path": SKY, "takes": 0.42, "form": "rock", "blow": "crash", "size": 0.16, "shake": 0.040,
		"core": Color(1.0, 0.92, 0.60), "main": Color(1.0, 0.56, 0.12), "deep": Color(0.82, 0.38, 0.12), "smoke": Color(0.30, 0.26, 0.24),
		"light": Color(1.0, 0.62, 0.30), "solid": Color(0.34, 0.28, 0.26), "words": ["meteor", "comet"], "tags": [], "statuses": [],
	},
	FROST: {
		"path": BOLT, "speed": 8.0, "speed_critical": 6.6, "form": "shards", "blow": "crystals", "size": 0.10, "shake": 0.014,
		"core": Color(0.94, 1.0, 1.0), "main": Color(0.56, 0.86, 1.0), "deep": Color(0.24, 0.52, 0.86), "smoke": Color(0.86, 0.95, 1.0),
		"light": Color(0.60, 0.86, 1.0), "solid": Color(0.26, 0.60, 0.92), "shine": 0.12, "words": ["frost", "ice", "snow", "blizzard"], "tags": ["ice"], "statuses": [],
	},
	GALE: {
		"path": BOLT, "speed": 9.0, "speed_critical": 7.4, "form": "blades", "blow": "cuts", "count": 3, "size": 0.17, "shake": 0.012,
		"core": Color(1.0, 1.0, 1.0), "main": Color(0.28, 0.82, 0.74), "deep": Color(0.05, 0.42, 0.46), "smoke": Color(0.90, 0.97, 0.94),
		"light": Color(0.72, 1.0, 0.90), "solid": Color(0.42, 0.66, 0.26), "words": ["gale", "gust"], "tags": [], "statuses": [],
	},
	TEMPEST: {
		"path": BOLT, "speed": 5.6, "speed_critical": 4.8, "form": "whirl", "blow": "twister", "size": 0.18, "shake": 0.026,
		"core": Color(0.96, 1.0, 1.0), "main": Color(0.36, 0.64, 0.94), "deep": Color(0.14, 0.22, 0.50), "smoke": Color(0.66, 0.74, 0.84),
		"light": Color(0.70, 0.86, 1.0), "solid": Color(0.36, 0.42, 0.50), "words": ["tempest", "storm", "hurricane"], "tags": [], "statuses": [],
	},
	THUNDER: {
		"path": SKY, "takes": 0.24, "form": "thundercloud", "blow": "stroke", "size": 0.09, "shake": 0.034,
		"core": Color(1.0, 1.0, 0.86), "main": Color(1.0, 0.80, 0.12), "deep": Color(0.24, 0.22, 0.42), "smoke": Color(0.50, 0.50, 0.62),
		"light": Color(1.0, 0.95, 0.66), "solid": Color(0.40, 0.38, 0.36), "words": ["thunder", "lightning", "bolt", "volt"], "tags": [], "statuses": [],
	},
	STARLIGHT: {
		"path": BOLT, "speed": 5.8, "speed_critical": 5.0, "form": "stars", "blow": "starburst", "size": 0.14, "shake": 0.012,
		"core": Color(1.0, 0.98, 0.80), "main": Color(1.0, 0.86, 0.42), "deep": Color(0.32, 0.26, 0.78), "smoke": Color(0.84, 0.86, 1.0),
		"light": Color(0.80, 0.82, 1.0), "solid": Color(0.80, 0.84, 1.0), "words": ["star", "astral", "moon"], "tags": [], "statuses": [],
	},
	RADIANT: {
		"path": SKY, "takes": 0.28, "form": "ray", "blow": "column", "size": 0.12, "shake": 0.012,
		"core": Color(1.0, 1.0, 0.94), "main": Color(1.0, 0.82, 0.28), "deep": Color(0.86, 0.56, 0.10), "smoke": Color(1.0, 0.96, 0.84),
		"light": Color(1.0, 0.94, 0.72), "solid": Color(1.0, 0.92, 0.66), "words": ["radiant", "light", "holy", "sun"], "tags": [], "statuses": [],
	},
	AETHER: {
		"path": BOLT, "speed": 6.0, "speed_critical": 5.0, "form": "rings", "blow": "wave", "size": 0.11, "shake": 0.016,
		"core": Color(0.94, 1.0, 1.0), "main": Color(0.16, 0.80, 0.90), "deep": Color(0.22, 0.24, 0.74), "smoke": Color(0.78, 0.94, 1.0),
		"light": Color(0.50, 0.95, 1.0), "solid": Color(0.60, 0.94, 1.0), "words": ["aether", "ether", "arcane"], "tags": [], "statuses": [],
	},
	DUSK: {
		"path": GROUND, "speed": 6.0, "speed_critical": 5.2, "form": "creeping", "blow": "tendrils", "size": 0.12, "shake": 0.012,
		"core": Color(1.0, 0.84, 0.62), "main": Color(0.58, 0.44, 0.92), "deep": Color(0.11, 0.08, 0.24), "smoke": Color(0.20, 0.16, 0.34),
		"light": Color(0.62, 0.50, 1.0), "solid": Color(0.20, 0.16, 0.34), "words": ["dusk", "shadow", "night"], "tags": [], "statuses": [],
	},
	MIASMA: {
		"path": GROUND, "speed": 5.0, "speed_critical": 4.4, "form": "fog", "blow": "swamp", "size": 0.13, "shake": 0.008,
		"core": Color(0.92, 1.0, 0.62), "main": Color(0.62, 0.80, 0.28), "deep": Color(0.26, 0.36, 0.26), "smoke": Color(0.60, 0.80, 0.30),
		"light": Color(0.72, 0.95, 0.40), "solid": Color(0.44, 0.56, 0.24), "words": ["miasma", "poison", "venom", "plague"], "tags": [], "statuses": ["poison"],
	},
	WITCHFIRE: {
		"path": BOLT, "speed": 5.2, "speed_critical": 4.4, "form": "wisps", "blow": "haunting", "size": 0.13, "shake": 0.010,
		"core": Color(0.96, 1.0, 0.80), "main": Color(0.26, 0.86, 0.40), "deep": Color(0.04, 0.38, 0.30), "smoke": Color(0.30, 0.42, 0.38),
		"light": Color(0.55, 1.0, 0.60), "solid": Color(0.40, 0.80, 0.48), "words": ["lantern", "witch", "wisp"], "tags": [], "statuses": [],
	},
	DARK: {
		"path": BOLT, "speed": 5.4, "speed_critical": 4.6, "form": "orb", "blow": "collapse", "size": 0.12, "shake": 0.018,
		"core": Color(0.94, 0.80, 1.0), "main": Color(0.62, 0.30, 0.92), "deep": Color(0.09, 0.04, 0.17), "smoke": Color(0.17, 0.11, 0.26),
		"light": Color(0.68, 0.42, 1.0), "solid": Color(0.20, 0.12, 0.30), "words": ["dark", "curse", "void", "hex"], "tags": ["corrupt", "dark"], "statuses": [],
	},
	WIND: {
		"path": BOLT, "speed": 8.0, "speed_critical": 6.8, "form": "blades", "blow": "cuts", "count": 1, "size": 0.26, "shake": 0.012,
		"core": Color(1.0, 1.0, 1.0), "main": Color(0.40, 0.84, 0.44), "deep": Color(0.10, 0.50, 0.30), "smoke": Color(0.92, 0.98, 0.92),
		"light": Color(0.80, 1.0, 0.84), "solid": Color(0.46, 0.70, 0.24), "words": ["wind", "air", "breeze"], "tags": [], "statuses": [],
	},
	FIRE: {
		"path": BOLT, "speed": 7.0, "speed_critical": 6.0, "form": "ball", "blow": "blaze", "size": 0.135, "shake": 0.014,
		"core": Color(1.0, 0.95, 0.66), "main": Color(1.0, 0.60, 0.12), "deep": Color(0.86, 0.40, 0.10), "smoke": Color(0.26, 0.22, 0.21),
		"light": Color(1.0, 0.62, 0.28), "solid": Color(0.30, 0.25, 0.23), "words": ["fire", "flame", "ember"], "tags": ["fire"], "statuses": [],
	},
}
## For tomes nobody has described: plain magic without an element.
const USUAL: String = AETHER


static func named(spell: String) -> Dictionary:
	return TABLE.get(spell, TABLE[USUAL])


## The spell in this weapon: its id decides, then the ground it changes, then what it does to people.
static func of(weapon: ItemDef) -> String:
	if weapon == null:
		return USUAL
	var id: String = weapon.id.to_lower()
	for spell: String in TABLE:
		for word: String in TABLE[spell]["words"]:
			if id.contains(word):
				return spell
	for spell: String in TABLE:
		for tag: String in TABLE[spell]["tags"]:
			if weapon.terrain_tags.has(tag):
				return spell
	for spell: String in TABLE:
		if (TABLE[spell]["statuses"] as Array).has(String(weapon.inflicts_status.get("id", ""))):
			return spell
	return USUAL
