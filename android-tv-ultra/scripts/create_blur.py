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
    patch_left = round(132*sx)
    diagnostics = root / "build" / "diagnostics"
    logo_docs = root / "docs" / "logo_cleanup"
    glass_docs = root / "docs" / "glass_check"
    diagnostics.mkdir(parents=True, exist_ok=True)
    logo_docs.mkdir(parents=True, exist_ok=True)
    glass_docs.mkdir(parents=True, exist_ok=True)
    image.crop((left, top, right, bottom)).save(diagnostics / "logo_before.png")
    image.crop((left, top, right, bottom)).save(logo_docs / "logo_before.png")
    patch = image.crop((patch_left, top, patch_left + (right-left), bottom))
    feather = max(2, round(4 * min(sx, sy)))
    mask = Image.new("L", patch.size, 0)
    ImageDraw.Draw(mask).rectangle((feather, feather, patch.width-feather, patch.height-feather), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(feather))
    image.paste(patch, (left, top), mask)
    image.crop((left, top, right, bottom)).save(diagnostics / "logo_after.png")
    image.crop((left, top, right, bottom)).save(logo_docs / "logo_after.png")
    image = ImageOps.fit(image, (1920, 1080), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
    image.save(clean_target, "JPEG", quality=86, optimize=True, progressive=True)

with Image.open(clean_target) as original:
    glass = original.convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
    glass = glass.filter(ImageFilter.GaussianBlur(radius=blur_radius))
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
print(f"Logo cleanup review files: {logo_docs}")
print(f"Prepared cleaned original main background: {clean_target}")
print(f"Prepared matte-glass background: {assets / 'bg_home_blur.webp'}")
