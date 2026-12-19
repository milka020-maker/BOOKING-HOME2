from pathlib import Path
from PIL import Image

SOURCE = Path("assets/branding/IMG_1190.PNG")
OUTPUT = Path("assets/branding/booking_home_icon.png")
SIZE = 1024
PADDING = 64

if not SOURCE.is_file():
    raise FileNotFoundError(f"Original Booking Home logo not found: {SOURCE}")

logo = Image.open(SOURCE).convert("RGBA")
logo.thumbnail((SIZE - PADDING * 2, SIZE - PADDING * 2), Image.Resampling.LANCZOS)

canvas = Image.new("RGBA", (SIZE, SIZE), (8, 13, 22, 255))
x = (SIZE - logo.width) // 2
y = (SIZE - logo.height) // 2
canvas.alpha_composite(logo, (x, y))

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
canvas.save(OUTPUT, format="PNG", optimize=True)
print(f"Created app icon from original logo: {SOURCE} -> {OUTPUT}")
