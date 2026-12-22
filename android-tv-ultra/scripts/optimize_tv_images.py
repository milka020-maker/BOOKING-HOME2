from pathlib import Path
import hashlib
import re
from PIL import Image, ImageOps, ImageFilter, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
IMAGE_DIR = ROOT / "app/src/main/res/drawable-nodpi"
MAX_BYTES = 2 * 1024 * 1024
MAX_SOURCE_WIDTH = 2560
TARGET_WIDTH = 1920
STYLE_FILE = ROOT / "app/src/main/java/com/bookinghome/ultra/ui/theme/GlassStyle.kt"
STYLE_TEXT = STYLE_FILE.read_text(encoding="utf-8")
BLUR_RADIUS = float(re.search(r"BACKGROUND_BLUR_RADIUS = ([0-9.]+)f", STYLE_TEXT).group(1))
BLUR_BRIGHTNESS = float(re.search(r"BACKGROUND_BRIGHTNESS = ([0-9.]+)f", STYLE_TEXT).group(1))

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

# Create a full-resolution 16:9 decode target while preserving the supplied Welcome artwork.
welcome_source = IMAGE_DIR / "welcome_screen.jpg"
welcome_target = IMAGE_DIR / "welcome_screen_1920.jpg"
if not welcome_source.exists():
    raise SystemExit("Required Welcome artwork welcome_screen.jpg was not found.")
with Image.open(welcome_source) as source:
    welcome = ImageOps.fit(source.convert("RGB"), (1920, 1080), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
    welcome.save(welcome_target, "JPEG", quality=86, optimize=True, progressive=True)
    print(f"Prepared {welcome_target.name}: {welcome.width}x{welcome.height}, {welcome_target.stat().st_size} bytes")
    welcome_glass = welcome.resize((960, 540), Image.Resampling.LANCZOS)
    welcome_glass = welcome_glass.filter(ImageFilter.GaussianBlur(radius=BLUR_RADIUS))
    welcome_glass = ImageEnhance.Brightness(welcome_glass).enhance(BLUR_BRIGHTNESS)
    welcome_glass.save(IMAGE_DIR / "welcome_screen_blur.webp", "WEBP", quality=88, method=6)
    print(f"Prepared welcome_screen_blur.webp: {welcome_glass.width}x{welcome_glass.height}")
    for asset in (welcome_target, IMAGE_DIR / "welcome_screen_blur.webp"):
        digest = hashlib.sha256(asset.read_bytes()).hexdigest()
        print(f"RESOURCE name={asset.name} size={asset.stat().st_size} sha256={digest}")
