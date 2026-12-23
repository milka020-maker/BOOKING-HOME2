from pathlib import Path
import shutil
import hashlib
import re
from PIL import Image, ImageFilter, ImageDraw, ImageEnhance, ImageOps

root = Path(__file__).resolve().parents[1]
assets = root / "app/src/main/res/drawable-nodpi"
source = assets / "bg_hero.jpg"
clean_target = assets / "bg_hero_clean.jpg"
style_file = root / "app/src/main/java/com/bookinghome/ultra/ui/theme/GlassStyle.kt"
style_text = style_file.read_text(encoding="utf-8")
blur_radius = float(re.search(r"BACKGROUND_BLUR_RADIUS = ([0-9.]+)f", style_text).group(1))
brightness = float(re.search(r"BACKGROUND_BRIGHTNESS = ([0-9.]+)f", style_text).group(1))

if not source.exists():
    raise SystemExit("Required main background bg_hero.jpg was not found.")

with Image.open(source) as original:
    image = original.convert("RGB")
    width, height = image.size
    sx, sy = width / 512.0, height / 288.0
    left, top, right, bottom = (round(18*sx), round(18*sy), round(120*sx), round(45*sy))
    diagnostics = root / "build" / "diagnostics"
    logo_docs = root / "docs" / "logo_cleanup"
    glass_docs = root / "docs" / "glass_check"
    diagnostics.mkdir(parents=True, exist_ok=True)
    logo_docs.mkdir(parents=True, exist_ok=True)
    glass_docs.mkdir(parents=True, exist_ok=True)
    # The embedded logo in bg_hero.jpg is user artwork. Preserve those pixels;
    # the before/after crops document that no second logo or cleanup patch is applied.
    logo_crop = image.crop((left, top, right, bottom))
    logo_crop.save(diagnostics / "logo_before.png")
    logo_crop.save(logo_docs / "logo_before.png")
    logo_crop.save(diagnostics / "logo_after.png")
    logo_crop.save(logo_docs / "logo_after.png")
    image = ImageOps.fit(image, (1920, 1080), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
    image.save(clean_target, "JPEG", quality=86, optimize=True, progressive=True)

with Image.open(clean_target) as original:
    glass = original.convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
    # Backdrop is rendered at 960x540 then displayed on the 1280x720 design canvas.
    # Scale the radius by 0.75 so the final on-screen blur is approximately 24dp.
    glass = glass.filter(ImageFilter.GaussianBlur(radius=blur_radius * 0.75))
    glass = ImageEnhance.Brightness(glass).enhance(brightness)
    glass = ImageEnhance.Color(glass).enhance(0.9)
    glass.save(assets / "bg_home_blur.webp", "WEBP", quality=88, method=6)

shutil.copy2(clean_target, diagnostics / "bg_hero_clean.jpg")
shutil.copy2(clean_target, logo_docs / "bg_hero_clean.jpg")
shutil.copy2(assets / "bg_home_blur.webp", diagnostics / "bg_home_blur.webp")

# Paired 400x200 source crops for visual sharp-versus-blur inspection.
with Image.open(clean_target) as sharp_source:
    sharp_preview = ImageOps.fit(sharp_source.convert("RGB"), (400, 200), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
    sharp_preview.save(glass_docs / "sharp_400x200.png", "PNG", optimize=True)
with Image.open(assets / "bg_home_blur.webp") as blur_source:
    blur_preview = ImageOps.fit(blur_source.convert("RGB"), (400, 200), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
    blur_preview.save(glass_docs / "blur_400x200.png", "PNG", optimize=True)
shutil.copy2(glass_docs / "sharp_400x200.png", diagnostics / "logo_glass_sharp_400x200.png")
shutil.copy2(glass_docs / "blur_400x200.png", diagnostics / "logo_glass_blur_400x200.png")

# Deterministic 128x128 grayscale noise tile for app-wide repeated grain.
import random
noise = Image.new("L", (128, 128))
pixels = noise.load()
random.seed(20261222)
for y in range(128):
    for x in range(128):
        pixels[x, y] = random.randint(0, 255)
noise.convert("RGB").save(assets / "glass_noise.png", "PNG", optimize=True)
shutil.copy2(assets / "glass_noise.png", diagnostics / "glass_noise.png")

for path in (clean_target, assets / "bg_home_blur.webp", assets / "glass_noise.png", glass_docs / "sharp_400x200.png", glass_docs / "blur_400x200.png"):
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    print(f"RESOURCE name={path.name} size={path.stat().st_size} sha256={digest}")
print(f"Embedded background logo preservation review files: {logo_docs}")
print(f"Prepared original main background with its embedded logo preserved: {clean_target}")
print(f"Prepared matte-glass background: {assets / 'bg_home_blur.webp'}")
