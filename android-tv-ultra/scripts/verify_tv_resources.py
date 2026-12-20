import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "app/src/main"
KOTLIN = APP / "java/com/bookinghome/ultra/MainActivity.kt"
DRAWABLE_DIRS = [APP / "res/drawable", APP / "res/drawable-nodpi"]
GENERATED_DRAWABLES = {"bg_hero_clean"}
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

for generated in ("bg_hero_clean.jpg",):
    if not (APP / "res/drawable-nodpi" / generated).is_file():
        errors.append(f"Generated resource missing: {generated}")


# Guard the approved TV interaction, glass and glow implementation against regressions.
GLASS_STYLE = APP / "java/com/bookinghome/ultra/ui/theme/GlassStyle.kt"
COLOR_STYLE = APP / "java/com/bookinghome/ultra/ui/theme/Color.kt"
BUILD_GRADLE = ROOT / "app/build.gradle.kts"
MANIFEST = APP / "AndroidManifest.xml"
WORKFLOW = ROOT.parent / ".github/workflows/booking-home-ultra.yml"
glass_source = GLASS_STYLE.read_text(encoding="utf-8")
color_source = COLOR_STYLE.read_text(encoding="utf-8")
build_source = BUILD_GRADLE.read_text(encoding="utf-8")
manifest_source = MANIFEST.read_text(encoding="utf-8")
workflow_source = WORKFLOW.read_text(encoding="utf-8")

for forbidden in ("FF8A50", "radialGradient", "Modifier.blur", "Modifier.shadow", "bg_hero_blur", "booking_home_logo_main"):
    if forbidden in source:
        errors.append(f"Forbidden UI implementation remains: {forbidden}")
for required in ("GLOW_COLOR", "GLOW_ALPHA", "rememberCardGlowBitmap", "BlurMaskFilter", "PorterDuff.Mode.CLEAR",
                 "drawBehind", "drawBorder = false", "drawTopHighlight = false", "tween(180)",
                 "Key.NumPadEnter", "held >= 600L", "FPS=$debugFps", "homeZone"):
    if required not in source:
        errors.append(f"Required TV implementation missing: {required}")
if "GLOW_COLOR = Color(0xFFDCE6F5)" not in glass_source or "GLOW_ALPHA = 0.60f" not in glass_source:
    errors.append("Card glow constants must be #DCE6F5 and alpha 0.60 in GlassStyle.kt")
if "FF8A50" in glass_source or "FF8A50" in color_source:
    errors.append("Old orange accent #FF8A50 remains in the theme")
for setting in ('compileSdk = 34', 'minSdk = 31', 'targetSdk = 34', 'abiFilters += "armeabi-v7a"', 'abortOnError = false', 'androidx.tv:tv-material:1.0.0'):
    if setting not in build_source:
        errors.append(f"Android TV build setting missing: {setting}")
if 'android:banner="@drawable/banner"' not in manifest_source or 'LEANBACK_LAUNCHER' not in manifest_source:
    errors.append("Android TV launcher banner configuration is incomplete")
if "assembleDebug" not in workflow_source or "assembleRelease" in workflow_source:
    errors.append("Workflow must build Debug only")
if "name: booking-home-debug.apk" not in workflow_source:
    errors.append("Debug artifact name must be booking-home-debug.apk")
guest_file = APP / "assets/guest_demo.json"
if guest_file.is_file():
    try:
        guest = json.loads(guest_file.read_text(encoding="utf-8"))
        booking = guest.get("booking", {})
        for field in ("number", "checkIn", "checkOut", "apartmentRu", "apartmentEn"):
            if field not in booking:
                errors.append(f"guest_demo.json missing booking.{field}")
    except Exception as error:
        errors.append(f"Invalid assets/guest_demo.json: {error}")

if errors:
    print("\n".join(errors))
    raise SystemExit(1)
print("TV resources, font references and apartment photo filenames verified.")
