"""The head of a man, turned from the outline of his drawn face (see parts_woman.py, whose lathe it uses, and README, "Faces after a drawing"):

    H = F.head(scale=0.92, **man(FACE, chin=0.006))
    drawn_face(H, "corvin_face.png", "faces_corvin.png", marks=(205, 448, 592), outline=FACE)
"""
from parts_woman import lady

PROFILE = ((0.7700, 0.040), (0.7760, 0.0650), (0.7830, 0.0780), (0.7920, 0.0820), (0.8020, 0.0805), (0.8110, 0.0835), (0.8200, 0.0850), (0.8320, 0.0855), (0.8500, 0.0875), (0.8650, 0.0865), (0.8800, 0.0840), (0.9000, 0.0905), (0.9200, 0.0895), (0.9450, 0.0820), (0.9700, 0.0650))
MAN = {"width": 0.86, "socket": 1.4, "lips": 0.8, "ear": 1.05, "ear_turn": -38, "ear_from": 0.066, "soft": 0.60, "under": 0.70, "neck": (0.050, 0.046),
       "nose": {"y": 0.8440, "z": 0.1040, "tip": 0.0066, "bridge": 0.0048, "wing": 0.0056, "wing_x": 0.0105}}


def man(outline, chin=0.0, **changes):
    """Arguments for Fighter.head(). chin: how much further it juts out, metres; the rest as in lady()."""
    profile = [(y, z + chin * max(0.0, min(1.0, (0.822 - y) / 0.030)) * (y > 0.774)) for y, z in PROFILE]
    return lady(outline, profile, **{**MAN, **changes, "nose": {**MAN["nose"], **changes.get("nose", {})}})
