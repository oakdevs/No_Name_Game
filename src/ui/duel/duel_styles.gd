class_name DuelStyles
extends RefCounted
## Every fighting style of the duel, and which one a fighter uses.
##
## A style is a way to move with a kind of weapon: guard, blow, critical, parry, fall and victory. The weapon category
## of the item gives the usual style; `duel_style` of a character or class (characters.json, classes.json) can name
## another one. What the model really holds has the last word, so nobody swings a spear like a sword.

const SWORD: String = "sword"
const AXE: String = "axe"
## Two-handed axe, for fighters without a shield.
const GREATAXE: String = "greataxe"
## Spear above the rim of a shield.
const SPEAR: String = "spear"
## Spear in one hand and a lantern in the other.
const LANTERN: String = "lantern"
## Lance or spear in both hands.
const PIKE: String = "pike"
## Two-handed pole with an axe blade.
const HALBERD: String = "halberd"
## Two-handed spear of someone who fights from the air.
const DRAGOON: String = "dragoon"
## Bow of someone who takes the time to aim: tall, the arrow comes out of the quiver, the critical is shot kneeling.
const BOW: String = "bow"
## Bow of a skirmisher: low, an arrow always on the string, the critical is shot in the middle of a leap.
const SHORTBOW: String = "shortbow"
## Lance on horseback, see DuelMountClips. The models that have a mount always use it.
const RIDER: String = "rider"
## The same with a sword: rides past on the far side and cuts down at the near one.
const RIDER_SWORD: String = "rider_sword"

## far: strikes across the stage with something that flies.
## category: weapon category this style belongs to. two_hands: both hands are on the weapon.
## pole: a long shaft that thrusts. heavy: slow and loud. trail: colour behind the blade.
## alone / paired: the style to use instead when the other hand is empty / holds something.
const TABLE: Dictionary = {
	RIDER: {"category": "lance", "two_hands": false, "pole": true, "heavy": true, "trail": Color(0.80, 0.90, 1.0)},
	RIDER_SWORD: {"category": "sword", "two_hands": false, "pole": false, "heavy": true, "trail": Color(0.80, 0.90, 1.0)},
	SWORD: {"category": "sword", "two_hands": false, "pole": false, "heavy": false, "trail": Color(0.62, 0.80, 1.0)},
	AXE: {"category": "axe", "two_hands": false, "pole": false, "heavy": true, "trail": Color(1.0, 0.80, 0.58), "alone": GREATAXE},
	GREATAXE: {"category": "axe", "two_hands": true, "pole": false, "heavy": true, "trail": Color(1.0, 0.80, 0.58), "paired": AXE},
	SPEAR: {"category": "lance", "two_hands": false, "pole": true, "heavy": false, "trail": Color(0.72, 0.86, 1.0), "alone": PIKE},
	LANTERN: {"category": "lance", "two_hands": false, "pole": true, "heavy": false, "trail": Color(1.0, 0.86, 0.60), "alone": PIKE},
	PIKE: {"category": "lance", "two_hands": true, "pole": true, "heavy": false, "trail": Color(0.72, 0.86, 1.0), "paired": SPEAR},
	HALBERD: {"category": "lance", "two_hands": true, "pole": true, "heavy": true, "trail": Color(1.0, 0.84, 0.62), "paired": SPEAR},
	DRAGOON: {"category": "lance", "two_hands": true, "pole": true, "heavy": false, "trail": Color(1.0, 0.78, 0.66), "paired": SPEAR},
	BOW: {"category": "bow", "two_hands": true, "pole": false, "heavy": false, "trail": Color(1.0, 0.94, 0.76), "far": true},
	SHORTBOW: {"category": "bow", "two_hands": true, "pole": false, "heavy": false, "trail": Color(0.88, 1.0, 0.78), "far": true},
}
## The usual style of a weapon category. Categories that are not listed have no moves yet.
const USUAL: Dictionary = {"sword": SWORD, "axe": AXE, "lance": PIKE, "bow": BOW}


## The style for a weapon category; `wish` is a style's name and counts if it belongs to that category.
## Empty when nothing is known for this category.
static func named(category: String, wish: String = "") -> String:
	if TABLE.has(wish) and String(TABLE[wish]["category"]) == category:
		return wish
	return String(USUAL.get(category, ""))


## The style that suits what the model holds: `length` is the length of the weapon as a share of its owner's height,
## `other_hand` that something is in the hand without the weapon, `string` that the weapon has a string to draw.
static func fitting(style: String, length: float, other_hand: bool, string: bool = false) -> String:
	var out: String = style if TABLE.has(style) else SWORD
	if string:
		return out if is_bow(out) else BOW
	if is_bow(out):
		out = SWORD
	if length > 0.85 and not is_pole(out):
		out = PIKE
	elif length < 0.60 and is_pole(out):
		out = SWORD
	return String(TABLE[out].get("paired" if other_hand else "alone", out))


static func is_mounted(style: String) -> bool:
	return style == RIDER or style == RIDER_SWORD


static func is_pole(style: String) -> bool:
	return TABLE.has(style) and bool(TABLE[style]["pole"])


## Shoots or throws, and so reaches somebody who stands further away.
static func is_far(style: String) -> bool:
	return TABLE.has(style) and bool(TABLE[style].get("far", false))


static func is_bow(style: String) -> bool:
	return TABLE.has(style) and String(TABLE[style]["category"]) == "bow"


static func is_heavy(style: String) -> bool:
	return TABLE.has(style) and bool(TABLE[style]["heavy"])


static func two_hands(style: String) -> bool:
	return TABLE.has(style) and bool(TABLE[style]["two_hands"])


static func trail(style: String) -> Color:
	return TABLE[style]["trail"] if TABLE.has(style) else Color.WHITE
