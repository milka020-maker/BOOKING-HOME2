import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "app/src/main"
KOTLIN = APP / "java/com/bookinghome/ultra/MainActivity.kt"
DRAWABLE_DIRS = [APP / "res/drawable", APP / "res/drawable-nodpi"]
GENERATED_DRAWABLES = {"bg_hero_clean", "bg_hero_blur", "booking_home_logo_main"}
errors = []

drawable_names = set(GENERATED_DRAWABLES)
for directory in DRAWABLE_DIRS:
    if directory.exists():
        for path in directory.iterdir():
            if path.is_file():
                drawable_names.add(path.stem)

font_names = {p.stem for p in (APP / "res/font").glob("*") if p.is_file()}
source = KOTLIN.read_text(encoding="utf-8")
for name in sorted(set(re.findall(r"R\.drawable\.([A-Za-z0-9_]+)", source))):
    if name not in drawable_names:
        errors.append(f"Missing R.drawable.{name}")
for name in sorted(set(re.findall(r"R\.font\.([A-Za-z0-9_]+)", source))):
    if name not in font_names:
        errors.append(f"Missing R.font.{name}")

for asset in ("apartments.json", "services.json", "guest_demo.json"):
    if not (APP / "assets" / asset).is_file():
        errors.append(f"Missing assets/{asset}")

apartments_file = APP / "assets/apartments.json"
if apartments_file.is_file():
    try:
        apartments = json.loads(apartments_file.read_text(encoding="utf-8"))
        if not isinstance(apartments, list) or not apartments:
            errors.append("assets/apartments.json must contain a non-empty array")
        else:
            photo_names = {
                path.name.lower()
                for path in (APP / "res/drawable-nodpi").glob("*")
                if path.is_file()
            }
            for apartment in apartments:
                for photo in apartment.get("photos", []):
                    if photo.lower() not in photo_names:
                        errors.append(f"Apartment photo missing or name mismatch: {photo}")
    except Exception as error:
        errors.append(f"Invalid assets/apartments.json: {error}")

for generated in ("bg_hero_clean.jpg", "bg_hero_blur.jpg", "booking_home_logo_main.png"):
    if not (APP / "res/drawable-nodpi" / generated).is_file():
        errors.append(f"Generated resource missing: {generated}")

if errors:
    print("\n".join(errors))
    raise SystemExit(1)
print("TV resources, font references and apartment photo filenames verified.")
