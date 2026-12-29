#!/usr/bin/env python3
"""Reproducible generator for the Nightwatch Campaign maps.

Usage:
    python3 tools/nightwatch_art/build_maps.py

Writes mods/nightwatch_campaign/maps/dusk_marsh.json (18x14, defeat_boss, fog_of_war)
and mods/nightwatch_campaign/maps/shadow_citadel.json (20x16, defeat_boss, fog_of_war).

Terrain IDs are restricted to base pack terrains (plains, forest, water, fort,
bridge, road, rubble, barricade, cracked_wall, burning_forest, scorched_earth,
mountain) so the pack carries no view/terrain dependency.
"""
from __future__ import annotations

import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MAP_DIR = os.path.join(ROOT, "mods", "nightwatch_campaign", "maps")

BASE_TERRAINS = {
    "plains", "forest", "water", "fort", "bridge", "road", "rubble",
    "barricade", "cracked_wall", "burning_forest", "scorched_earth", "mountain",
}
IMPASSABLE = {
    "water": {"infantry", "cavalry", "armored"},
    "cracked_wall": {"infantry", "cavalry", "armored"},
    "barricade": {"infantry", "cavalry", "armored"},
    "mountain": {"cavalry", "armored"},
}
CHARACTER_CLASS = {
    "seren": ("night_ranger", "infantry"),
    "draven": ("lantern_warden", "infantry"),
    "veil_queen": ("veil_queen", "infantry"),
    "rowan": ("vanguard", "infantry"),
    "lyra": ("archer", "infantry"),
    "maren": ("mage", "infantry"),
    "brigand_1": ("brigand", "infantry"),
    "cavalier_1": ("cavalier", "cavalry"),
    "archer_1": ("archer", "infantry"),
    "knight_boss": ("knight", "armored"),
}


def build_tiles(width: int, height: int, default_terrain: str, overrides: list[tuple[int, int, str]]) -> list[dict]:
    seen: dict[tuple[int, int], str] = {}
    for x, y, terrain in overrides:
        if not (0 <= x < width and 0 <= y < height):
            raise ValueError(f"tile out of bounds: {(x, y)}")
        if terrain not in BASE_TERRAINS:
            raise ValueError(f"unknown terrain: {terrain}")
        seen[(x, y)] = terrain
    tiles = [
        {"x": x, "y": y, "terrain": terrain}
        for (x, y), terrain in sorted(seen.items(), key=lambda item: (item[0][1], item[0][0]))
        if terrain != default_terrain
    ]
    return tiles


def terrain_at(width: int, height: int, default_terrain: str, tiles: list[dict], pos: tuple[int, int]) -> str:
    for tile in tiles:
        if (tile["x"], tile["y"]) == pos:
            return str(tile["terrain"])
    return default_terrain


def check_map(m: dict) -> None:
    width = int(m["width"])
    height = int(m["height"])
    default_terrain = str(m["default_terrain"])
    tiles = m["tiles"]
    assert default_terrain in BASE_TERRAINS, default_terrain
    for tile in tiles:
        assert tile["terrain"] in BASE_TERRAINS, tile
        assert 0 <= tile["x"] < width and 0 <= tile["y"] < height, tile

    boss_id = str(m["objective"].get("boss_id", ""))
    all_spawns: list[dict] = []
    seen_ids: set[str] = set()
    seen_pos: dict[tuple[int, int], str] = {}
    top_ids: set[str] = set()

    def check_spawns(spawns: list[dict], is_top: bool) -> None:
        for sp in spawns:
            uid = sp["unit_id"]
            assert uid and uid not in seen_ids, f"duplicate/empty unit_id {uid}"
            seen_ids.add(uid)
            if is_top:
                top_ids.add(uid)
            pos = (int(sp["x"]), int(sp["y"]))
            assert 0 <= pos[0] < width and 0 <= pos[1] < height, f"spawn out of bounds {uid} {pos}"
            assert pos not in seen_pos, f"duplicate spawn tile {pos}: {uid} vs {seen_pos[pos]}"
            seen_pos[pos] = uid
            assert sp["character_id"] in CHARACTER_CLASS, f"unknown character {sp['character_id']}"
            _, movement = CHARACTER_CLASS[sp["character_id"]]
            terrain = terrain_at(width, height, default_terrain, tiles, pos)
            blocked = IMPASSABLE.get(terrain, set())
            assert movement not in blocked, f"spawn {uid} ({movement}) blocked on {terrain} at {pos}"
            assert sp["faction"] in ("player", "enemy", "ally"), f"bad faction {sp['faction']}"

    check_spawns(m["spawns"], True)
    for entry in m.get("reinforcements", []):
        assert int(entry["turn"]) >= 1, entry
        assert entry["faction"] in ("player", "enemy", "ally"), entry
        phase = str(entry.get("phase", ""))
        assert phase in ("", "player", "enemy", "ally"), entry
        assert len(entry["spawns"]) >= 1, entry
        check_spawns(entry["spawns"], False)

    objective = m["objective"]
    if objective["type"] == "defeat_boss":
        assert boss_id in top_ids, f"boss_id {boss_id} not in top-level spawns"

    for field in ("intro_cutscene", "outro_victory", "outro_defeat"):
        beats = m.get(field, [])
        assert len(beats) >= 2, f"{field} needs at least 2 beats"
        for beat in beats:
            assert beat["kind"] in ("dialogue", "narration", "title_card"), beat
            assert beat.get("background", "") == m["backdrop_id"], beat
            if beat["kind"] == "title_card":
                assert beat.get("title", "").strip(), beat
            else:
                assert beat.get("text", "").strip(), beat


def make_beat(kind: str, background: str, *, speaker: str = "", portrait_id: str = "",
              side: str = "left", text: str = "", title: str = "", subtitle: str = "",
              sfx: str = "") -> dict:
    beat = {
        "kind": kind,
        "speaker": speaker,
        "portrait_id": portrait_id,
        "side": side,
        "text": text,
        "title": title,
        "subtitle": subtitle,
        "background": background,
    }
    if sfx:
        beat["sfx"] = sfx
    return beat


# ---------------------------------------------------------------------------
# Map 1: Dusk Marsh (18x14, defeat_boss, fog_of_war)
# ---------------------------------------------------------------------------
def dusk_marsh() -> dict:
    width, height = 18, 14
    default_terrain = "plains"
    bg = "dusk_marsh"
    o: list[tuple[int, int, str]] = []

    # Two marsh channels (x=5 and x=12) cut the field into three islands.
    for y in range(height):
        if y not in (4, 10):
            o.append((5, y, "water"))
        if y not in (5, 9):
            o.append((12, y, "water"))
    # Bridges / fords across the channels.
    for pos in [(5, 4), (5, 10), (12, 5), (12, 9)]:
        o.append((pos[0], pos[1], "bridge"))

    # Left island (player staging): roads, woods, bogs and rubble.
    for x in range(0, 5):
        o.append((x, 10, "road"))
    o.append((2, 11, "road"))
    o.append((2, 12, "road"))
    for pos in [(2, 2), (3, 2), (2, 3), (4, 5), (3, 6), (2, 7), (4, 8), (3, 13), (4, 13)]:
        o.append((pos[0], pos[1], "forest"))
    for pos in [(0, 8), (4, 3), (0, 5), (1, 13)]:
        o.append((pos[0], pos[1], "rubble"))
    o.append((0, 0, "mountain"))
    o.append((1, 0, "mountain"))
    o.append((0, 1, "mountain"))
    o.append((0, 13, "mountain"))
    o.append((3, 4, "fort"))

    # Middle island: road spine linking both bridges, fort and dense woods.
    for x in range(6, 9):
        o.append((x, 10, "road"))
    for x in range(8, 12):
        o.append((x, 9, "road"))
    for y in range(5, 11):
        o.append((8, y, "road"))
    for x in range(8, 12):
        o.append((x, 5, "road"))
    for pos in [(6, 2), (7, 2), (6, 3), (9, 3), (10, 2), (11, 3), (6, 8), (7, 7),
                (10, 7), (11, 8), (6, 11), (7, 12), (10, 12), (11, 11), (9, 12)]:
        o.append((pos[0], pos[1], "forest"))
    for pos in [(7, 4), (10, 8), (6, 5), (9, 13)]:
        o.append((pos[0], pos[1], "rubble"))
    o.append((9, 6, "fort"))
    o.append((11, 2, "burning_forest"))
    o.append((7, 13, "scorched_earth"))
    o.append((10, 13, "scorched_earth"))
    o.append((6, 0, "mountain"))
    o.append((11, 0, "mountain"))
    o.append((9, 11, "barricade"))
    o.append((7, 11, "barricade"))

    # Right island (Dusk Warden's redoubt): road, forts, rubble and blight.
    for y in range(2, 10):
        o.append((14, y, "road"))
    for x in range(13, 15):
        o.append((x, 9, "road"))
    for x in range(13, 15):
        o.append((x, 5, "road"))
    for pos in [(13, 1), (13, 2), (13, 6), (15, 7), (16, 9), (13, 11), (15, 11), (16, 12), (13, 13)]:
        o.append((pos[0], pos[1], "forest"))
    for pos in [(15, 2), (17, 6), (13, 8), (16, 10)]:
        o.append((pos[0], pos[1], "rubble"))
    o.append((15, 1, "fort"))
    o.append((16, 5, "fort"))
    o.append((13, 4, "barricade"))
    o.append((13, 6, "barricade"))
    o.append((17, 0, "mountain"))
    o.append((16, 0, "mountain"))
    o.append((17, 1, "mountain"))
    o.append((17, 13, "mountain"))
    o.append((17, 12, "burning_forest"))
    o.append((15, 13, "scorched_earth"))

    tiles = build_tiles(width, height, default_terrain, o)

    spawns = [
        # Player vanguard (west island, marsh road head).
        {"unit_id": "marsh_seren", "character_id": "seren", "faction": "player", "x": 1, "y": 10, "display_name": "Seren"},
        {"unit_id": "marsh_draven", "character_id": "draven", "faction": "player", "x": 2, "y": 10, "display_name": "Draven"},
        {"unit_id": "marsh_rowan", "character_id": "rowan", "faction": "player", "x": 3, "y": 10, "display_name": "Rowan"},
        {"unit_id": "marsh_maren", "character_id": "maren", "faction": "player", "x": 2, "y": 11, "display_name": "Maren"},
        {"unit_id": "marsh_corvin", "character_id": "corvin", "faction": "player", "x": 1, "y": 11},
        # Enemy pickets across the channels.
        {"unit_id": "marsh_boss", "character_id": "knight_boss", "faction": "enemy", "x": 15, "y": 2, "display_name": "Dusk Warden Vael"},
        {"unit_id": "marsh_guard", "character_id": "brigand_1", "faction": "enemy", "x": 16, "y": 3, "display_name": "Redoubt Bruiser"},
        {"unit_id": "marsh_archer_1", "character_id": "archer_1", "faction": "enemy", "x": 15, "y": 4, "display_name": "Fen Marksman"},
        {"unit_id": "marsh_archer_2", "character_id": "archer_1", "faction": "enemy", "x": 10, "y": 5, "display_name": "Bridge Watch"},
        {"unit_id": "marsh_cavalier", "character_id": "cavalier_1", "faction": "enemy", "x": 9, "y": 7, "display_name": "Bog Outrider"},
        {"unit_id": "marsh_cavalier_2", "character_id": "cavalier_1", "faction": "enemy", "x": 11, "y": 9, "display_name": "Bridge Outrider"},
        {"unit_id": "marsh_brigand_1", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 6, "display_name": "Marsh Raider"},
        {"unit_id": "marsh_brigand_2", "character_id": "brigand_1", "faction": "enemy", "x": 10, "y": 10, "display_name": "Reed Stalker"},
    ]

    reinforcements = [
        {
            "turn": 2,
            "phase": "enemy",
            "faction": "enemy",
            "spawns": [
                {"unit_id": "marsh_reinf_flank_brigand", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 9, "display_name": "Bog Flanker"},
                {"unit_id": "marsh_reinf_flank_brigand_2", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 8, "display_name": "Reed Ambusher"},
                {"unit_id": "marsh_reinf_flank_cavalier", "character_id": "cavalier_1", "faction": "enemy", "x": 1, "y": 9, "display_name": "Bog Outrider"},
                {"unit_id": "marsh_reinf_east_archer", "character_id": "archer_1", "faction": "enemy", "x": 14, "y": 6, "display_name": "Marsh Poacher"},
            ],
        },
        {
            "turn": 3,
            "phase": "enemy",
            "faction": "enemy",
            "spawns": [
                {"unit_id": "marsh_reinf_cavalier", "character_id": "cavalier_1", "faction": "enemy", "x": 0, "y": 9, "display_name": "Trail Outrider"},
                {"unit_id": "marsh_reinf_brigand", "character_id": "brigand_1", "faction": "enemy", "x": 16, "y": 10, "display_name": "Redoubt Reaver"},
                {"unit_id": "marsh_reinf_east_archer_2", "character_id": "archer_1", "faction": "enemy", "x": 14, "y": 8, "display_name": "Redoubt Lookout"},
                {"unit_id": "marsh_reinf_cavalier_2", "character_id": "cavalier_1", "faction": "enemy", "x": 13, "y": 10, "display_name": "Fen Rider"},
            ],
        },
    ]

    intro_cutscene = [
        make_beat("title_card", bg, title="Dusk Marsh", subtitle="Nightwatch Campaign - Chapter I"),
        make_beat(
            "narration", bg,
            text="Night falls early over the fen. Lanterns that once marked the causeway are dark, and something cold moves between the reeds.",
            sfx="weather_thunder",
        ),
        make_beat(
            "dialogue", bg, speaker="Seren", portrait_id="portrait_seren", side="left",
            text="The old watchfires are cold, Draven. Whatever took the marsh has already crossed the bridges.",
        ),
        make_beat(
            "dialogue", bg, speaker="Draven", portrait_id="portrait_draven", side="right",
            text="Then we cut through the fog and relight them ourselves. Rowan, Maren, stay close. The Dusk Warden holds the eastern redoubt.",
        ),
        make_beat(
            "dialogue", bg, speaker="Corvin", portrait_id="portrait_corvin", side="left",
            text="There's a dry path under the reeds. I ran lamp oil along it for years, and nobody ever paid duty.",
        ),
    ]

    outro_victory = [
        make_beat(
            "dialogue", bg, speaker="Rowan", portrait_id="portrait_rowan", side="left",
            text="The Warden has fallen. The causeway is ours again, and the fog is thinning.",
        ),
        make_beat(
            "dialogue", bg, speaker="Maren", portrait_id="portrait_maren", side="right",
            text="This was only the outer watch. The Dusk Tome's trail leads east, to the Shadow Citadel.",
        ),
        make_beat(
            "narration", bg,
            text="Lantern light creeps back across Dusk Marsh. Beyond the last bridge, a black spire waits in the mist.",
            sfx="victory",
        ),
    ]

    outro_defeat = [
        make_beat(
            "dialogue", bg, speaker="Seren", portrait_id="portrait_seren", side="left",
            text="The fog has swallowed our line. Fall back across the west bridge!",
        ),
        make_beat(
            "dialogue", bg, speaker="Draven", portrait_id="portrait_draven", side="right",
            text="No retreat. Hold the causeway until the lanterns answer...",
        ),
        make_beat(
            "narration", bg,
            text="The watchfires gutter out one by one, and Dusk Marsh closes over the Nightwatch.",
            sfx="defeat",
        ),
    ]

    return {
        "id": "dusk_marsh",
        "name": "Dusk Marsh",
        "order": 1,
        "width": width,
        "height": height,
        "default_terrain": default_terrain,
        "backdrop_id": bg,
        "fog_of_war": True,
        "factions": ["player", "enemy"],
        "tiles": tiles,
        "spawns": spawns,
        "objective": {
            "type": "defeat_boss",
            "boss_id": "marsh_boss",
            "label": "Defeat the Dusk Warden in the fog",
        },
        "reinforcements": reinforcements,
        "intro_cutscene": intro_cutscene,
        "outro_victory": outro_victory,
        "outro_defeat": outro_defeat,
    }


# ---------------------------------------------------------------------------
# Map 2: Shadow Citadel (20x16, defeat_boss, fog_of_war)
# ---------------------------------------------------------------------------
def shadow_citadel() -> dict:
    width, height = 20, 16
    default_terrain = "plains"
    bg = "shadow_citadel"
    o: list[tuple[int, int, str]] = []

    # Moat channel x=7 with two bridges.
    for y in range(height):
        if y not in (4, 11):
            o.append((7, y, "water"))
    o.append((7, 4, "bridge"))
    o.append((7, 11, "bridge"))

    # West approach (player spawn): road, courtyard walls, cover.
    for x in range(1, 7):
        o.append((x, 11, "road"))
    for y in range(4, 12):
        o.append((4, y, "road"))
    for x in range(4, 7):
        o.append((x, 4, "road"))
    for pos in [(1, 6), (2, 7), (5, 8), (3, 9), (1, 2), (2, 3), (5, 2), (3, 13), (5, 14)]:
        o.append((pos[0], pos[1], "forest"))
    for pos in [(0, 7), (6, 5), (5, 13), (1, 9), (2, 13)]:
        o.append((pos[0], pos[1], "rubble"))
    o.append((2, 5, "fort"))
    o.append((0, 0, "mountain"))
    o.append((1, 0, "mountain"))
    o.append((2, 0, "mountain"))
    o.append((0, 1, "mountain"))
    o.append((0, 15, "mountain"))
    o.append((6, 8, "cracked_wall"))
    o.append((6, 14, "barricade"))
    o.append((3, 6, "scorched_earth"))
    o.append((1, 13, "burning_forest"))

    # East grounds: roads from both bridges converge on the inner gate.
    for x in range(8, 13):
        o.append((x, 11, "road"))
    for y in range(7, 12):
        o.append((12, y, "road"))
    for x in range(12, 16):
        o.append((x, 7, "road"))
    for x in range(8, 13):
        o.append((x, 4, "road"))
    for y in range(4, 8):
        o.append((12, y, "road"))
    for y in range(5, 8):
        o.append((15, y, "road"))

    # Throne chamber walls (x=13, y=0..5 and y=6 x=13..19 except gate at x=15).
    for y in range(0, 6):
        o.append((13, y, "cracked_wall"))
    for x in range(13, 20):
        if x != 15:
            o.append((x, 6, "cracked_wall"))

    # Throne chamber floor and dais.
    for pos in [(15, 5), (15, 4), (15, 3), (15, 2), (16, 4), (16, 3), (16, 2), (17, 3),
                (17, 2), (14, 4), (14, 3), (18, 3), (17, 4), (16, 1), (15, 1)]:
        o.append((pos[0], pos[1], "road"))
    o.append((14, 1, "fort"))
    o.append((18, 2, "fort"))
    o.append((18, 4, "scorched_earth"))
    o.append((14, 5, "scorched_earth"))
    o.append((17, 5, "rubble"))
    o.append((19, 0, "cracked_wall"))
    o.append((19, 5, "cracked_wall"))

    # East grounds cover.
    for pos in [(9, 2), (10, 3), (9, 6), (8, 8), (9, 9), (10, 12), (8, 13), (9, 14),
                (10, 8), (17, 8), (18, 10), (17, 12), (13, 12), (14, 13)]:
        o.append((pos[0], pos[1], "forest"))
    for pos in [(10, 6), (11, 8), (8, 9), (10, 13), (13, 11), (15, 9), (17, 10)]:
        o.append((pos[0], pos[1], "rubble"))
    o.append((10, 5, "fort"))
    o.append((11, 9, "barricade"))
    o.append((11, 10, "barricade"))
    o.append((9, 10, "barricade"))
    o.append((13, 13, "scorched_earth"))
    o.append((15, 12, "burning_forest"))
    o.append((16, 13, "scorched_earth"))
    o.append((18, 14, "scorched_earth"))
    o.append((19, 15, "scorched_earth"))
    o.append((10, 15, "scorched_earth"))
    o.append((18, 12, "barricade"))
    o.append((19, 6, "cracked_wall"))
    o.append((15, 14, "rubble"))
    o.append((12, 2, "rubble"))
    o.append((11, 1, "forest"))
    o.append((12, 1, "burning_forest"))
    o.append((18, 15, "rubble"))
    o.append((19, 12, "barricade"))

    # Clean up: bridge tiles must not remain water duplicates.
    tiles = build_tiles(width, height, default_terrain, o)

    spawns = [
        # Player strike team (west courtyard).
        {"unit_id": "citadel_seren", "character_id": "seren", "faction": "player", "x": 2, "y": 11, "display_name": "Seren"},
        {"unit_id": "citadel_draven", "character_id": "draven", "faction": "player", "x": 3, "y": 11, "display_name": "Draven"},
        {"unit_id": "citadel_rowan", "character_id": "rowan", "faction": "player", "x": 4, "y": 12, "display_name": "Rowan"},
        {"unit_id": "citadel_maren", "character_id": "maren", "faction": "player", "x": 2, "y": 13, "display_name": "Maren"},
        {"unit_id": "citadel_neris", "character_id": "neris", "faction": "player", "x": 3, "y": 12, "display_name": "Neris"},
        # Citadel garrison.
        {"unit_id": "citadel_veil_queen", "character_id": "veil_queen", "faction": "enemy", "x": 16, "y": 3, "display_name": "Veil Queen"},
        {"unit_id": "citadel_warden", "character_id": "knight_boss", "faction": "enemy", "x": 14, "y": 7, "display_name": "Citadel Warden"},
        {"unit_id": "citadel_archer_1", "character_id": "archer_1", "faction": "enemy", "x": 16, "y": 1, "display_name": "Throne Marksman"},
        {"unit_id": "citadel_archer_2", "character_id": "archer_1", "faction": "enemy", "x": 10, "y": 4, "display_name": "Bridge Watch"},
        {"unit_id": "citadel_cavalier", "character_id": "cavalier_1", "faction": "enemy", "x": 9, "y": 11, "display_name": "Hall Outrider"},
        {"unit_id": "citadel_brigand_1", "character_id": "cavalier_1", "faction": "enemy", "x": 10, "y": 10, "display_name": "Gate Rider"},
        {"unit_id": "citadel_brigand_2", "character_id": "brigand_1", "faction": "enemy", "x": 12, "y": 5, "display_name": "Stair Sentinel"},
    ]

    reinforcements = [
        {
            "turn": 2,
            "phase": "enemy",
            "faction": "enemy",
            "spawns": [
                {"unit_id": "citadel_reinf_cavalier", "character_id": "cavalier_1", "faction": "enemy", "x": 1, "y": 14, "display_name": "Courtyard Outrider"},
                {"unit_id": "citadel_reinf_brigand", "character_id": "cavalier_1", "faction": "enemy", "x": 9, "y": 1, "display_name": "North Wall Rider"},
            ],
        },
        {
            "turn": 3,
            "phase": "enemy",
            "faction": "enemy",
            "spawns": [
                {"unit_id": "citadel_reinf_archer", "character_id": "archer_1", "faction": "enemy", "x": 18, "y": 8, "display_name": "Rampart Archer"},
            ],
        },
    ]

    intro_cutscene = [
        make_beat("title_card", bg, title="Shadow Citadel", subtitle="Nightwatch Campaign - Chapter II"),
        make_beat(
            "narration", bg,
            text="The black spire rises beyond the moat. Its gates stand open, and violet lanterns burn along the throne-room walls.",
        ),
        make_beat(
            "dialogue", bg, speaker="Seren", portrait_id="portrait_seren", side="left",
            text="The Veil Queen is close. I can feel the Dusk Tome pulling at every shadow in this hall.",
        ),
        make_beat(
            "dialogue", bg, speaker="Neris", portrait_id="portrait_neris", side="left",
            text="Nine years I kept my hut in her marsh, and never once did I bow. Follow my lantern. Whatever its light touches forgets how to hurry.",
        ),
        make_beat(
            "dialogue", bg, speaker="Veil Queen", portrait_id="portrait_veil_queen", side="right",
            text="Little lantern-bearers, you walk into my veil and call it victory? Come, let the dark drink your light.",
        ),
    ]

    outro_victory = [
        make_beat(
            "dialogue", bg, speaker="Veil Queen", portrait_id="portrait_veil_queen", side="right",
            text="The veil... fades...? No lantern of yours can hold back the dusk forever...",
        ),
        make_beat(
            "dialogue", bg, speaker="Draven", portrait_id="portrait_draven", side="left",
            text="It does not have to. It only has to burn until morning.",
        ),
        make_beat(
            "dialogue", bg, speaker="Maren", portrait_id="portrait_maren", side="left",
            text="The Dusk Tome is silent. Every shadow in the citadel just... let go.",
        ),
        make_beat(
            "narration", bg,
            text="Dawn breaks over the Shadow Citadel, and the Nightwatch's lanterns answer across the valley.",
            sfx="victory",
        ),
    ]

    outro_defeat = [
        make_beat(
            "dialogue", bg, speaker="Veil Queen", portrait_id="portrait_veil_queen", side="right",
            text="Your lanterns gutter and die. The citadel keeps its queen, and the marsh keeps your names.",
        ),
        make_beat(
            "dialogue", bg, speaker="Seren", portrait_id="portrait_seren", side="left",
            text="Draven... take the others and fall back. I will cover the gate.",
        ),
        make_beat(
            "dialogue", bg, speaker="Draven", portrait_id="portrait_draven", side="right",
            text="Nightwatch never leaves its own behind. We regroup, and we return with a brighter flame.",
        ),
        make_beat(
            "narration", bg,
            text="The throne-room doors slam shut, sealing the citadel in shadow until the Nightwatch can try again.",
            sfx="defeat",
        ),
    ]

    return {
        "id": "shadow_citadel",
        "name": "Shadow Citadel",
        "order": 2,
        "width": width,
        "height": height,
        "default_terrain": default_terrain,
        "backdrop_id": bg,
        "fog_of_war": True,
        "factions": ["player", "enemy"],
        "tiles": tiles,
        "spawns": spawns,
        "objective": {
            "type": "defeat_boss",
            "boss_id": "citadel_veil_queen",
            "label": "Defeat the Veil Queen",
        },
        "reinforcements": reinforcements,
        "intro_cutscene": intro_cutscene,
        "outro_victory": outro_victory,
        "outro_defeat": outro_defeat,
    }


def main() -> int:
    os.makedirs(MAP_DIR, exist_ok=True)
    maps = [dusk_marsh(), shadow_citadel()]
    for m in maps:
        check_map(m)
        path = os.path.join(MAP_DIR, f"{m['id']}.json")
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(m, fh, indent=2)
            fh.write("\n")
        print(f"Wrote {path} ({m['width']}x{m['height']}, {len(m['tiles'])} tiles, {len(m['spawns'])} spawns, {len(m['reinforcements'])} reinforcement waves)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
