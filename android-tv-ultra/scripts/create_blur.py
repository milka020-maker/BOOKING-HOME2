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
    feather = max(2, round(4 * min(sx, sy)))
    mask = Image.new("L", patch.size, 0)
    ImageDraw.Draw(mask).rectangle(
        (feather, feather, patch.width - feather, patch.height - feather),
        fill=255
    )
    mask = mask.filter(ImageFilter.GaussianBlur(feather))
    image.paste(patch, (left, top), mask)
    image.thumbnail((1920, 1080), Image.Resampling.LANCZOS)
    image.save(clean_target, "JPEG", quality=82, optimize=True)

    blurred = image.copy()
    blurred.thumbnail((960, 540), Image.Resampling.LANCZOS)
    blurred.filter(ImageFilter.GaussianBlur(radius=18)).save(blur_target, "JPEG", quality=82, optimize=True)

logo_source = assets / "booking_home_logo.png"
logo_target = assets / "booking_home_logo_main.png"
with Image.open(logo_source) as original_logo:
    logo = original_logo.convert("RGBA")
    logo_w, logo_h = logo.size
    icon = logo.crop((round(0.29*logo_w), round(0.08*logo_h), round(0.72*logo_w), round(0.46*logo_h)))
    wordmark = logo.crop((round(0.20*logo_w), round(0.49*logo_h), round(0.80*logo_w), round(0.76*logo_h)))
    icon_alpha = icon.getchannel("A").getbbox()
    word_alpha = wordmark.getchannel("A").getbbox()
    if icon_alpha:
        icon = icon.crop(icon_alpha)
    if word_alpha:
        wordmark = wordmark.crop(word_alpha)
    target_height = 42
    icon = icon.resize((round(icon.width * target_height / icon.height), target_height), Image.Resampling.LANCZOS)
    wordmark = wordmark.resize((round(wordmark.width * target_height / wordmark.height), target_height), Image.Resampling.LANCZOS)
    gap = 10
    combined = Image.new("RGBA", (154, 48), (0, 0, 0, 0))
    combined.alpha_composite(icon, (0, 3))
    combined.alpha_composite(wordmark, (icon.width + gap, 3))
    combined.save(logo_target, "PNG", optimize=True)

print(f"Prepared clean main background: {clean_target}")
print(f"Prepared matching blurred background: {blur_target}")
print(f"Prepared main-screen logo without the subtitle: {logo_target}")
