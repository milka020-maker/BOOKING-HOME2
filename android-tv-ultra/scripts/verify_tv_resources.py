import json
import re
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "app/src/main"
KOTLIN = APP / "java/com/bookinghome/ultra/MainActivity.kt"
TESTS = ROOT / "app/src/androidTest/java/com/bookinghome/ultra"
DRAWABLE_DIRS = [APP / "res/drawable", APP / "res/drawable-nodpi"]
GENERATED_DRAWABLES = {"bg_hero_clean", "bg_home_blur", "welcome_screen_1920"}
errors = []

drawable_names = set(GENERATED_DRAWABLES)
for directory in DRAWABLE_DIRS:
    if directory.exists():
        for path in directory.iterdir():
            if path.is_file():
                drawable_names.add(path.stem)

font_names = {p.stem for p in (APP / "res/font").glob("*") if p.is_file()}
if font_names != {"playfair_display_variable"}:
    errors.append(f"Only Playfair Display may remain in res/font; found: {sorted(font_names)}")
source = KOTLIN.read_text(encoding="utf-8")
strings_source = (APP / "res/values/strings.xml").read_text(encoding="utf-8")
BACKGROUND_SCRIPT = ROOT / "scripts/create_blur.py"
background_script = BACKGROUND_SCRIPT.read_text(encoding="utf-8")
if "GaussianBlur(radius=blur_radius * 0.75)" not in background_script:
    errors.append("960x540 preblur radius must scale to approximately 24dp on the 1280x720 design canvas")
if 'source = assets / "background_clean.png"' not in background_script or "with Image.open(source) as original" not in background_script:
    errors.append("The supplied background_clean.png must be the source of the single pre-blurred bitmap")
if not (APP / "res/drawable-nodpi/background_clean.png").is_file():
    errors.append("Supplied background_clean.png is missing")
if not (APP / "res/drawable-nodpi/booking_home_logo.png").is_file():
    errors.append("Supplied booking_home_logo.png is missing")
if (APP / "res/drawable-nodpi/booking_home_logo.PNG").exists():
    errors.append("Duplicate legacy booking_home_logo.PNG must be removed")
if "R.drawable.background_clean" not in source:
    errors.append("Main screen must render the supplied background_clean.png directly")
if "appString(R.string.app_name" in source or "Canvas(Modifier.size(22.dp))" in source:
    errors.append("A second app logo/wordmark must not be drawn over the desktop background")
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

for crop_name in ("sharp_400x200.png", "blur_400x200.png"):
    crop_path = ROOT / "docs" / "glass_check" / crop_name
    if not crop_path.is_file():
        errors.append(f"Glass review crop missing: docs/glass_check/{crop_name}")
    else:
        try:
            with Image.open(crop_path) as image:
                if image.size != (400, 200):
                    errors.append(f"{crop_name} must be 400x200, got {image.size}")
        except Exception as error:
            errors.append(f"Invalid glass review crop {crop_name}: {error}")

if not (ROOT / "build" / "diagnostics" / "bg_hero_clean.jpg").is_file():
    errors.append("Diagnostics crop generated from supplied background is missing")

for generated in ("bg_hero_clean.jpg", "bg_home_blur.webp", "welcome_screen_1920.jpg"):
    generated_path = APP / "res/drawable-nodpi" / generated
    if not generated_path.is_file():
        errors.append(f"Generated resource missing: {generated}")
    elif generated == "bg_home_blur.webp":
        try:
            with Image.open(generated_path) as image:
                if image.size != (960, 540):
                    errors.append(f"bg_home_blur.webp must be 960x540, got {image.size}")
        except Exception as error:
            errors.append(f"Invalid bg_home_blur.webp: {error}")
    elif generated == "glass_noise.png":
        try:
            with Image.open(generated_path) as image:
                if image.size != (128, 128):
                    errors.append(f"glass_noise.png must be 128x128, got {image.size}")
        except Exception as error:
            errors.append(f"Invalid glass_noise.png: {error}")
    elif generated in ("bg_hero_clean.jpg", "welcome_screen_1920.jpg"):
        try:
            with Image.open(generated_path) as image:
                if image.size != (1920, 1080):
                    errors.append(f"{generated} must be 1920x1080, got {image.size}")
        except Exception as error:
            errors.append(f"Invalid {generated}: {error}")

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
test_source = "\\n".join(p.read_text(encoding="utf-8") for p in TESTS.glob("*.kt"))

for forbidden in ("FF8A50", "radialGradient", "Modifier.blur", "Modifier.shadow", "bg_hero_blur", "booking_home_logo_main"):
    if forbidden in source:
        errors.append(f"Forbidden UI implementation remains: {forbidden}")

for required in (
    "rememberCardGlowBitmap", "drawWithCache", "val padPx = 36.dp.toPx()", "listOf(blurOuterPx to 0.6f, blurInnerPx to 0.9f)", "BlurMaskFilter.Blur.OUTER", "android.graphics.Color.rgb(0xB9, 0xC6, 0xD8)",
    "drawBorder = false",
    "drawTopHighlight = true", "tween(durationMillis = if (focused) 150 else 0)", "V=${BuildConfig.VERSION_NAME}", "FPS=${debugState.fps}",
    "focusGroup()", "focusRestorer", "focusProperties", "combinedClickable",
    "FocusRequester.Cancel", "scrollToItem(index)", "rapidDpadRepeat", "LocalTvKeyObserver", "indication = null",
    "rememberSaveable", "contentType = { _, _ ->", "testTag", "requestFocusSafely", "FocusRequester.Default",
    "navAttached", "onPlaced", "onSizeChanged", "LocalRootPixelSize", "produceState", "Dispatchers.IO", "debugState.jank", "debugState.fpsAvg", "debugState.fpsMin",
    "panelOrigin", "srcOffset = IntOffset", "listState.animateScrollToItem(index)", "layout.visibleItemsInfo", "context.imageLoader.execute(request)", "tvImageRequest(context, apartment.imageId, 448, 196",
    "debugState.focusLatencyMs", "LocalHeadingFont"
):
    if required not in source:
        errors.append(f"Required Compose TV focus implementation missing: {required}")

for legacy in ("homeZone", "menuIndex", "cardIndex", "held >= 600L"):
    if legacy in source:
        errors.append(f"Legacy manual navigation must be removed: {legacy}")

# Directional key handling is allowed only on scoped controls (details scrolling and focusable chips).
# Global/root routing is rejected separately below; blanket matching incorrectly flags local controls.
if re.search(r"BoxWithConstraints\([^)]*onPreviewKeyEvent", source, re.S):
    errors.append("A root/global key handler remains; keep debug observation on focus targets only")

if "GLOW_COLOR = Color(0xFFB9C6D8)" not in glass_source:
    errors.append("Focus glow color must be #B9C6D8 in GlassStyle.kt")
if "FF8A50" in glass_source or "FF8A50" in color_source:
    errors.append("Old orange accent #FF8A50 remains in the theme")

for color in (
    "0xFFD3DAE4", "0xFFB4BECC"
):
    if color not in color_source:
        errors.append(f"Text palette color missing: {color}")
if "Color.White" in source or "#FFFFFF" in source or "Color.White" in glass_source or "Color.White" in color_source or "0xFFFFFFFF" in color_source:
    errors.append("Color.White/#FFFFFF must not be used directly; use TextColors or glass tokens")

for setting in (
    "compileSdk = 34", "minSdk = 31", "targetSdk = 34",
    'abiFilters += "armeabi-v7a"', "abortOnError = false",
    "androidx.tv:tv-material:1.0.0"
):
    if setting not in build_source:
        errors.append(f"Android TV build setting missing: {setting}")

for required_glass in ("MATTE_LEVEL = 0.10f", "BACKGROUND_BLUR_RADIUS = 24f", "BACKGROUND_BRIGHTNESS = 0.85f", "STATIC_PANEL_OVERLAY_ALPHA = 0.10f", "CARD_GLASS_BLUR = true", "CARD_GLASS_BLUR_SELECTED = true", "GLASS_DEBUG = false"):
    if required_glass not in glass_source:
        errors.append(f"Matte glass parameter missing or incorrect: {required_glass}")
if 'applicationIdSuffix = ".debug"' in build_source:
    errors.append("Debug applicationId must remain unchanged for update compatibility")

if "useBackdrop = false" in source:
    errors.append("Every glass panel must use its pre-blurred backdrop")
if "FontFamily.Default" in source or "inter_variable" in source or "plus_jakarta_sans_variable" in source:
    errors.append("System/legacy font fallback remains in the Compose source")
if "Roboto" in source or "FontWeight.Bold" in source:
    errors.append("Only bundled Playfair Display weights are allowed")
if "fontSize = 26.sp" not in source or "fontWeight = FontWeight.Medium" not in source or "fontSize = 46.sp" not in source or "fontWeight = FontWeight.SemiBold" not in source or "fontSize = 17.sp" not in source or "fontWeight = FontWeight.Normal" not in source:
    errors.append("Home hero must use approved 26sp Medium / 46sp SemiBold / 17sp Normal typography")
if "useBackdrop = true" not in source:
    errors.append("Apartment cards must draw the pre-blurred glass backdrop")
if "GlassWelcomeBackdropCache" in source or "welcome_screen_blur" in source:
    errors.append("Only one shared pre-blurred bitmap may be used across the app")
if "noiseBrush" in source or "drawRect(noiseBrush" in source:
    errors.append("Noise texture must not be drawn over glass panels")
if "val glowAlpha = if (focused) 1f else 0f" not in source:
    errors.append("Focus glow must disappear immediately when focus exits")
if "Modifier.fillMaxWidth().height(64.dp)" not in source or "Alignment.Center).offset(x = (-9).dp).width(640.dp)" not in source:
    errors.append("Top menu must be centered independently of the left logo")
if "screenWidthDp * 0.207f" not in source or "screenHeightDp * 0.066f" not in source or "screenWidthDp * 0.0365f" not in source or "screenHeightDp * 0.0675f" not in source or "Alignment.TopStart" not in source or 'testTag("booking_home_logo")' not in source:
    errors.append("Supplied horizontal logo must follow the measured screen-relative size and position with ContentScale.Fit")
if "cardRequesters: List<FocusRequester>, firstFocus: FocusRequester" not in source:
    errors.append("Home hero must not receive or display weather data")
if "Modifier.fillMaxWidth().fillMaxHeight(0.65f).padding(horizontal = 64.dp)" not in source or "Modifier.weight(46f)" not in source or "Modifier.weight(40f)" not in source or "Spacer(Modifier.weight(4f))" not in source:
    errors.append("Details screen must use 46/40/4 proportions, 5% side margins and 65% height")
if "R.font.playfair_display_variable" not in source or "R.font.manrope_variable" in source:
    errors.append("Playfair Display must be the sole bundled UI font; Manrope must not be referenced")
if "inPreferredConfig = Bitmap.Config.ARGB_8888" not in source:
    errors.append("Shared pre-blurred backdrop must be decoded as ARGB_8888")
if "if (focused) {\n                        Box(Modifier.width(if (en) 66.dp" in source:
    errors.append("Focus state must not add a filled detail pill or inner focus rectangle")
if "debugPanelEnabled" not in source or "KEYCODE_MENU" not in source:
    errors.append("Debug overlay must be user-toggleable from the TV remote")
if "Modifier.offset(x = 32.dp).width(560.dp)" not in source:
    errors.append("Home hero must align at the approved 32dp left edge")
if "fontSize = 26.sp" not in source or "fontSize = 46.sp" not in source or "fontSize = 17.sp" not in source:
    errors.append("Home hero must use 26sp / 46sp / 17sp typography")
if "Spacer(Modifier.height(4.dp))" not in source or "Spacer(Modifier.height(2.dp))" not in source or "lineHeight = 20.sp" not in source:
    errors.append("Home hero line spacing must be 4dp and 20dp")
if "Ваш следующий адрес" not in strings_source or "Узбекистан" not in strings_source or not re.search(r'<string name="hero_subtitle">Почувствуй восточное(?:\\n|\s+)гостеприимство</string>', strings_source):
    errors.append("Russian hero copy does not match the approved three-line specification")
english_strings_path = APP / "res/values-en/strings.xml"
if not english_strings_path.is_file():
    errors.append("English localized hero resources are missing: res/values-en/strings.xml")
else:
    english_strings_source = english_strings_path.read_text(encoding="utf-8")
    if "Your next address" not in english_strings_source or "Uzbekistan" not in english_strings_source or not re.search(r'<string name="hero_subtitle">Feel the eastern(?:\\n|\s+)hospitality</string>', english_strings_source):
        errors.append("English hero copy does not match the approved three-line specification")
if "isDebuggable = false" not in build_source or "isMinifyEnabled = true" not in build_source or "isShrinkResources = true" not in build_source:
    errors.append("Debug APK must be non-debuggable with R8 and resource shrinking enabled")


if "GlassStyle.navy.copy(alpha = 0.42f)" in source or "GlassStyle.navy.copy(alpha = 0.22f)" in source:
    errors.append("Hero text must not have a separate gradient/scrim container")
if "targetValue = if (focused) 1.06f else 1f" not in source or "val padPx = 36.dp.toPx()" not in source or "BlurMaskFilter.Blur.OUTER" not in source or "tween(durationMillis = if (focused) 150 else 0)" not in source or "listOf(blurOuterPx to 0.6f, blurInnerPx to 0.9f)" not in source:
    errors.append("Unified focus treatment must use 1.06 scale, 36dp pad, 2 OUTER glow layers and 150ms tween")
if ".zIndex(if (focused) 1f else 0f)" not in source or "scaleX = animatedScale" not in source or "scaleY = animatedScale" not in source:
    errors.append("Focused items must be raised above neighbors and animate scale only on graphicsLayer")
if "alpha = alpha)" in source or "focusGlowAlpha" in source:
    errors.append("Focus animation must not animate draw alpha outside graphicsLayer")
if "menuFocusedAlpha" in glass_source or "detailsPillAlpha" in glass_source:
    errors.append("Unused focused menu fill and details focus pill styling must be removed")
if "fontFeatureSettings" not in source or "lnum" not in source:
    errors.append("Lining numeral feature setting lnum is missing from typography")
if "infoScrollState.animateScrollBy(infoScrollStepPx)" not in source or "Key.DirectionLeft -> { infoScrollScope.launch { requestFocusSafely(firstFocus) }" not in source:
    errors.append("Details A information panel must support D-pad scroll and return to photo")

if "android.permission.INTERNET" not in manifest_source:
    errors.append("INTERNET permission is missing")
if "android.permission.ACCESS_NETWORK_STATE" not in manifest_source:
    errors.append("ACCESS_NETWORK_STATE permission is missing")
if 'android:banner="@drawable/banner"' not in manifest_source or "LEANBACK_LAUNCHER" not in manifest_source:
    errors.append("Android TV launcher banner configuration is incomplete")
banner_path = APP / "res/drawable-xhdpi/banner.png"
if not banner_path.is_file():
    errors.append("Android TV banner drawable is missing")
else:
    try:
        with Image.open(banner_path) as image:
            if image.size != (320, 180):
                errors.append(f"TV banner must be 320x180, got {image.size}")
    except Exception as error:
        errors.append(f"Invalid TV banner: {error}")

if not (ROOT / "app/debug.keystore").is_file():
    errors.append("Project-owned Debug keystore is missing")
if 'storeFile = file("debug.keystore")' not in build_source or 'signingConfig = signingConfigs.getByName("debug")' not in build_source:
    errors.append("Debug signing must use the project-owned keystore")
if 'release {' not in build_source or 'isDebuggable = false' not in build_source or 'signingConfig = signingConfigs.getByName("debug")' not in build_source:
    errors.append("Release variant must be non-debuggable and signed with the project debug key")
if 'System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull() ?: 2' not in build_source or '"ultra-" + runNumber' not in build_source:
    errors.append("Debug versionCode/versionName must use the workflow run number")

if "workflow_dispatch:" not in workflow_source:
    errors.append("Debug workflow must retain manual dispatch")
if "push:" in workflow_source and ("branches:\n      - booking-home-ultra" not in workflow_source or "paths:\n      - '.github/workflows/booking-home-ultra.yml'" not in workflow_source):
    errors.append("Push trigger must be restricted to the Ultra branch and its workflow file")
if "assembleRelease" not in workflow_source or "assembleDebug" in workflow_source:
    errors.append("Workflow must build the Release variant only")
if "booking-home-release.apk" not in workflow_source:
    errors.append("Release APK artifact booking-home-release.apk is missing from the workflow")
if "apksigner" not in workflow_source or 'test "$apk_fingerprint" = "$key_fingerprint"' not in workflow_source:
    errors.append("Debug APK certificate verification is missing")

for required_key in ("Key.DirectionCenter", "Key.Enter", "Key.NumPadEnter", "advanceEventTime(700)"):
    if required_key not in test_source:
        errors.append(f"Compose key test missing: {required_key}")
for required_test in ("createComposeRule()", "performKeyInput", "menuDownEntersCardsAndUpReturnsToMenu",
                      "firstAndLastCardEdgesDoNotLoseFocus", "backFromDetailsRestoresSelectedCard", "upFromDetailsPhotoReturnsToTheSameApartmentCard", "apartmentDetailsPhotoAndInformationPanelNavigateVertically",
                      "rapidMenuMovementSettlesOnTheLastSelectedSection", "apartmentCatalogLoadingDoesNotStealInitialMenuFocus",
                      "changingLanguageKeepsTheAccountSectionAndFocusStable",
                      "debugOverlayCapturesFastRowAndMenuFocusMetrics", "firstApartmentCardRemainsFullyVisibleInsideCarouselViewport", "detailsVariantAPlacesPhotoOnLeftAndInfoPanelOnRight", "detailsInfoPanelUsesDpadToScrollAndReturnsToPhotoAtTop", "topMenuIsCenteredAndLogoDoesNotOverlapIt", "detailsLayoutUsesApprovedScreenProportions"):
    if required_test not in test_source:
        errors.append(f"Compose focus test missing: {required_test}")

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
    print("\\n".join(errors))
    raise SystemExit(1)
print("TV resources, Compose focus navigation, test key codes and text palette verified.")
