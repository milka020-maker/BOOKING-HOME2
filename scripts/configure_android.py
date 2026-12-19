from pathlib import Path
import xml.etree.ElementTree as ET

manifest = Path("android/app/src/main/AndroidManifest.xml")
tree = ET.parse(manifest)
root = tree.getroot()
a = "{http://schemas.android.com/apk/res/android}"

permission = "{http://schemas.android.com/apk/res/android}name"
if not any(p.get(permission) == "android.permission.INTERNET" for p in root.findall("uses-permission")):
    root.insert(0, ET.Element("uses-permission", {permission: "android.permission.INTERNET"}))

def feature(name):
    for item in root.findall("uses-feature"):
        if item.get(a + "name") == name:
            item.set(a + "required", "false")
            return
    node = ET.Element("uses-feature", {a + "name": name, a + "required": "false"})
    root.insert(0, node)

feature("android.software.leanback")
feature("android.hardware.touchscreen")
activity = root.find(".//activity")
if activity is not None and not any(x.get(a + "name") == "android.intent.category.LEANBACK_LAUNCHER" for x in activity.findall(".//category")):
    f = ET.SubElement(activity, "intent-filter")
    ET.SubElement(f, "action", {a + "name": "android.intent.action.MAIN"})
    ET.SubElement(f, "category", {a + "name": "android.intent.category.LEANBACK_LAUNCHER"})
ET.register_namespace("android", "http://schemas.android.com/apk/res/android")
tree.write(manifest, encoding="utf-8", xml_declaration=True)

gradle = Path("android/app/build.gradle.kts")
if gradle.exists():
    source = gradle.read_text(encoding="utf-8")
    if 'flavorDimensions += "role"' not in source:
        source = source.replace(
            "android {",
            """android {
    flavorDimensions += "role"
    productFlavors {
        create("guest") {
            dimension = "role"
            applicationIdSuffix = ".guest"
        }
        create("owner") {
            dimension = "role"
            applicationIdSuffix = ".owner"
        }
    }""",
            1,
        )
        gradle.write_text(source, encoding="utf-8")

kotlin = Path("android/app/src/main/kotlin/com/bookinghome/booking_home/MainActivity.kt")
kotlin.parent.mkdir(parents=True, exist_ok=True)
kotlin.write_text("""package com.bookinghome.booking_home
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
class MainActivity : FlutterActivity() {
 override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
  super.configureFlutterEngine(flutterEngine)
  MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "booking_home/device").setMethodCallHandler { call, result ->
   when (call.method) {
    "isTv" -> {
     val pm = packageManager
     result.success(pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK) || pm.hasSystemFeature(PackageManager.FEATURE_TELEVISION))
    }
    "deviceInfo" -> {
     val pm = packageManager
     result.success(mapOf(
      "manufacturer" to Build.MANUFACTURER,
      "model" to Build.MODEL,
      "androidVersion" to Build.VERSION.RELEASE,
      "sdkInt" to Build.VERSION.SDK_INT,
      "supportedAbis" to Build.SUPPORTED_ABIS.joinToString(", "),
      "screenWidthPx" to resources.displayMetrics.widthPixels,
      "screenHeightPx" to resources.displayMetrics.heightPixels,
      "density" to resources.displayMetrics.density,
      "isTv" to (pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK) || pm.hasSystemFeature(PackageManager.FEATURE_TELEVISION))
     ))
    }
    "emailReport" -> {
     val to = call.argument<String>("to") ?: "dalida0852@gmail.com"
     val subject = call.argument<String>("subject") ?: "Booking Home diagnostic report"
     val body = call.argument<String>("body") ?: ""
     val intent = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
      type = "message/rfc822"
      putExtra(android.content.Intent.EXTRA_EMAIL, arrayOf(to))
      putExtra(android.content.Intent.EXTRA_SUBJECT, subject)
      putExtra(android.content.Intent.EXTRA_TEXT, body)
     }
     try {
      startActivity(android.content.Intent.createChooser(intent, "Отправить отчёт через почту"))
      result.success(true)
     } catch (e: Exception) { result.error("EMAIL_APP_NOT_FOUND", e.message, null) }
    }
    else -> result.notImplemented()
   }
  }
 }
}
""", encoding="utf-8")
