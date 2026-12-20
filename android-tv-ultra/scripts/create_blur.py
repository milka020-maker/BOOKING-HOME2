from pathlib import Path
from PIL import Image, ImageFilter
root = Path(__file__).resolve().parents[1]
source = root / "app/src/main/res/drawable-nodpi/bg_hero.jpg"
target = root / "app/src/main/res/drawable-nodpi/bg_hero_blur.jpg"
if not source.exists():
    print("Background is not installed; keeping the dark navy fallback.")
else:
    target.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(source) as image:
        image = image.convert("RGB")
        image.thumbnail((1920, 1080), Image.Resampling.LANCZOS)
        image.filter(ImageFilter.GaussianBlur(radius=18)).save(target, "JPEG", quality=82, optimize=True)
    print(f"Created {target}")
