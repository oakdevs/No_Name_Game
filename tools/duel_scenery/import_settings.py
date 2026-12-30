"""Writes Godot's import settings for the pictures of the duel's scenery: compressed for the card (S3TC), so that they
load without unpacking and also draw fast where the processor does the drawing; BPTC is five times as slow there. The
skies stay as they are painted, S3TC would show bands. Run once for new pictures, then `godot --headless --import`."""
import glob
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")

for path in sorted(glob.glob(os.path.join(ROOT, "assets/models/duel/scenery/*.png")) + glob.glob(os.path.join(ROOT, "assets/textures/duel/*.png"))):
    normal, sky = path.endswith("_n.png"), "distance_" in path
    if os.path.exists(path + ".import"):
        continue
    with open(path + ".import", "w") as f:
        f.write(f"""[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode={0 if sky else 2}
compress/high_quality=false
compress/normal_map={1 if normal else 0}
mipmaps/generate={"false" if sky else "true"}
detect_3d/compress_to=0
""")
