plugins {
 id("com.android.application")
 id("org.jetbrains.kotlin.android")
 id("org.jetbrains.kotlin.plugin.compose")
}
android {
 namespace = "com.bookinghome.ultra"
 compileSdk = 34
 defaultConfig {
  applicationId = "com.bookinghome.ultra"
  minSdk = 31
  targetSdk = 34
  val runNumber = System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull() ?: 2
  versionCode = runNumber
  versionName = "ultra-" + runNumber
  testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
  ndk { abiFilters += "armeabi-v7a" }
 }
 lint {
  abortOnError = false
 }
 signingConfigs {
  getByName("debug") {
   storeFile = file("debug.keystore")
   storePassword = "android"
   keyAlias = "androiddebugkey"
   keyPassword = "android"
  }
  create("release") {
   storeFile = file("release-key.jks")
   storePassword = System.getenv("KEYSTORE_PASSWORD") ?: ""
   keyAlias = System.getenv("KEY_ALIAS") ?: ""
   keyPassword = System.getenv("KEY_PASSWORD") ?: ""
  }
 }
 buildTypes {
  debug {
   isDebuggable = false
   isMinifyEnabled = true
   isShrinkResources = true
   signingConfig = signingConfigs.getByName("debug")
   proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
  }
  release {
   isMinifyEnabled = true
   isShrinkResources = true
   isDebuggable = false
   signingConfig = signingConfigs.getByName("release")
   proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
  }
 }
 buildFeatures { compose = true; buildConfig = true }
 compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
 kotlinOptions { jvmTarget = "17" }
}
dependencies {
 val composeBom = platform("androidx.compose:compose-bom:2024.06.00")
 implementation(composeBom)
 implementation("androidx.activity:activity-compose:1.9.3")
 implementation("androidx.core:core-ktx:1.13.1")
 implementation("androidx.compose.ui:ui")
 implementation("androidx.compose.ui:ui-tooling-preview")
 implementation("androidx.compose.foundation:foundation")
 implementation("androidx.compose.material3:material3")
 implementation("androidx.tv:tv-material:1.0.0")
 implementation("androidx.datastore:datastore-preferences:1.1.1")
 implementation("io.coil-kt:coil-compose:2.7.0")
 androidTestImplementation("androidx.compose.ui:ui-test-junit4:1.6.8")
 androidTestImplementation("androidx.test.ext:junit:1.2.1")
 androidTestImplementation("androidx.test:runner:1.6.2")
 debugImplementation("androidx.compose.ui:ui-test-manifest:1.6.8")
 debugImplementation("androidx.compose.ui:ui-tooling")
}