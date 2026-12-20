from pathlib import Path
from PIL import Image, ImageFilter, ImageDraw

root = Path(__file__).resolve().parents[1]
assets = root / "app/src/main/res/drawable-nodpi"
source = assets / "bg_hero.jpg"
clean_target = assets / "bg_hero_clean.jpg"
blur_target = assets / "bg_hero_blur.jpg"

if not source.exists():
    raise SystemExit("Required main background bg_hero.jpg was not found.")

with Image.open(source) as original:
    image = original.convert("RGB")
    width, height = image.size
    # The embedded Booking Home wordmark occupies the top-left sky area.
    # Coordinates are scaled from the checked 512x288 reference preview.
    sx = width / 512.0
    sy = height / 288.0
    left, top, right, bottom = (round(18*sx), round(18*sy), round(120*sx), round(45*sy))
    patch_left = round(132*sx)
    patch = image.crop((patch_left, top, patch_left + (right-left), bottom))
    mask = Image.new("L", patch.size, 255)
    feather = max(2, round(3 * min(sx, sy)))
    mask = mask.filter(ImageFilter.GaussianBlur(feather))
    image.paste(patch, (left, top), mask)
    image.save(clean_target, "JPEG", quality=94, optimize=True)

    blurred = image.copy()
    blurred.thumbnail((1920, 1080), Image.Resampling.LANCZOS)
    blurred.filter(ImageFilter.GaussianBlur(radius=18)).save(blur_target, "JPEG", quality=86, optimize=True)

print(f"Prepared clean main background: {clean_target}")
print(f"Prepared matching blurred background: {blur_target}")
