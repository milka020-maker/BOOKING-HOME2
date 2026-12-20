from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
IMAGE_DIR = ROOT / "app/src/main/res/drawable-nodpi"
MAX_BYTES = 2 * 1024 * 1024
MAX_SOURCE_WIDTH = 2560
TARGET_WIDTH = 1920

targets = [IMAGE_DIR / "bg_hero.jpg", IMAGE_DIR / "welcome_screen.jpg"]
targets.extend(sorted(IMAGE_DIR.glob("apartment_*.jpg")))

for path in targets:
    if not path.exists():
        continue
    if path.stat().st_size <= MAX_BYTES:
        with Image.open(path) as probe:
            if probe.width <= MAX_SOURCE_WIDTH:
                continue
    with Image.open(path) as source:
        image = source.convert("RGB")
        if image.width > TARGET_WIDTH:
            target_height = max(1, round(image.height * TARGET_WIDTH / image.width))
            image = image.resize((TARGET_WIDTH, target_height), Image.Resampling.LANCZOS)
        image.save(path, "JPEG", quality=82, optimize=True, progressive=True)
        print(f"Optimized {path.name}: {image.width}x{image.height}, {path.stat().st_size} bytes")
