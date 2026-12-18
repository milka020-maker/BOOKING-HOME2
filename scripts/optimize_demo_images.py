from pathlib import Path
from PIL import Image, ImageOps

ROOTS = [Path("assets/images/demo"), Path("assets/images/welcome")]
MAX_SIZE = (1920, 1920)
QUALITY = 82

for root in ROOTS:
    if not root.exists():
        raise SystemExit(f"Missing bundled image directory: {root}")
    for path in sorted(root.iterdir()):
        if not path.is_file() or path.suffix.lower() not in {".jpg", ".jpeg"}:
            continue
        before = path.stat().st_size
        with Image.open(path) as source:
            image = ImageOps.exif_transpose(source).convert("RGB")
            image.thumbnail(MAX_SIZE, Image.Resampling.LANCZOS)
            image.save(path, format="JPEG", quality=QUALITY, optimize=True, progressive=True)
        after = path.stat().st_size
        print(f"{path}: {before:,} -> {after:,} bytes")
