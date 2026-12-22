package com.bookinghome.ultra

import android.os.Bundle
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BlurMaskFilter
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.os.SystemClock
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.animateScrollBy
import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRestorer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.window.Dialog
import androidx.compose.foundation.Image
import androidx.compose.foundation.Indication
import androidx.compose.foundation.IndicationInstance
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.ImageShader
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.TileMode
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.input.key.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import coil.compose.AsyncImage
import coil.imageLoader
import coil.request.CachePolicy
import coil.request.ImageRequest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.io.PrintWriter
import java.net.URL
import java.util.Locale
import java.text.NumberFormat
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.concurrent.atomic.AtomicBoolean
import com.bookinghome.ultra.ui.theme.*
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

private val ComponentActivity.dataStore by preferencesDataStore(name = "booking_home_guest")
private val LANGUAGE = stringPreferencesKey("language")
private val GUEST_NAME = stringPreferencesKey("guest_name")
private val IS_LOGGED_IN = booleanPreferencesKey("is_logged_in")
private const val REQUIRE_LOGIN = false

private object SessionRepository {
    suspend fun signIn(store: DataStore<Preferences>, guest: String) {
        store.edit { prefs ->
            prefs[IS_LOGGED_IN] = true
            prefs[GUEST_NAME] = guest
        }
    }

    fun isLoggedIn(prefs: Preferences): Boolean = prefs[IS_LOGGED_IN] ?: false
    fun currentGuest(prefs: Preferences): String? = prefs[GUEST_NAME]

    suspend fun signOut(store: DataStore<Preferences>) {
        store.edit { prefs ->
            prefs[IS_LOGGED_IN] = false
            prefs.remove(GUEST_NAME)
        }
    }
}
private val crashHandlerInstalled = AtomicBoolean(false)
private val SafeBackground = Color(0xFF0B1220)
private val LocalTvKeyObserver = staticCompositionLocalOf<(KeyEvent) -> Unit> { {} }
private val LocalRootPixelSize = staticCompositionLocalOf { IntSize.Zero }
private val LocalManropeFont: ProvidableCompositionLocal<FontFamily> = staticCompositionLocalOf { FontFamily.Default }
private val LocalPlusJakartaFont: ProvidableCompositionLocal<FontFamily> = staticCompositionLocalOf { FontFamily.Default }
private object GlassBackdropCache { @Volatile var bitmap: Bitmap? = null }
private object GlassSharpBackdropCache { @Volatile var bitmap: Bitmap? = null }
private object GlassWelcomeBackdropCache { @Volatile var bitmap: Bitmap? = null }
private object GlassWelcomeSharpBackdropCache { @Volatile var bitmap: Bitmap? = null }
private object GlassNoiseCache { @Volatile var brush: ShaderBrush? = null }
private object NoRippleIndication : Indication {
    @Composable
    override fun rememberUpdatedInstance(interactionSource: InteractionSource): IndicationInstance {
        return remember(interactionSource) {
            object : IndicationInstance {
                override fun ContentDrawScope.drawIndication() { drawContent() }
            }
        }
    }
}
@Immutable
private data class Apartment(
    val id: String, val titleRu: String, val titleEn: String, val city: String, val price: Int,
    val rating: Double, val photos: List<String>, val descriptionRu: String, val descriptionEn: String,
    val amenitiesRu: List<String>, val amenitiesEn: List<String>, val addressRu: String, val addressEn: String, val imageId: Int
)
@Immutable
private data class ServiceItem(val titleRu: String, val titleEn: String, val subtitleRu: String, val subtitleEn: String, val icon: String)
@Immutable
private data class GuestBooking(val number: String, val checkIn: String, val checkOut: String, val apartmentRu: String, val apartmentEn: String)
@Immutable
private data class WeatherDay(val date: String, val min: Int, val max: Int, val code: Int)
@Immutable
private data class WeatherPayload(val current: Int, val currentCode: Int, val days: List<WeatherDay>)
private enum class Screen { WELCOME, HOME, DETAILS, SERVICES, WEATHER, ACCOUNT, LOGIN }

private val fallbackApartments = emptyList<Apartment>()
private val fallbackServiceItems = emptyList<ServiceItem>()

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        installDebugCrashHandler()
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.setBackgroundDrawableResource(android.R.color.black)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            hide(WindowInsetsCompat.Type.systemBars())
        }
        setContent {
            // Calculate the TV density only after the first Compose layout pass.
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val originalDensity = LocalDensity.current
                val screenWidthPx = with(originalDensity) { maxWidth.toPx() }
                val requestedDensity = if (screenWidthPx > 0f) screenWidthPx / 1280f else originalDensity.density
                val safeDensity = requestedDensity.takeIf { it.isFinite() && it > 0f } ?: originalDensity.density
                CompositionLocalProvider(LocalDensity provides Density(safeDensity, fontScale = 1f)) {
                    val scope = rememberCoroutineScope()
                    var language by rememberSaveable { mutableStateOf(if (Locale.getDefault().language == "ru") "ru" else "en") }
                    var guestName by rememberSaveable { mutableStateOf(getString(R.string.guest_default)) }
                    var isLoggedIn by rememberSaveable { mutableStateOf(false) }
                    var pendingCrashReport by remember {
                        mutableStateOf(
                            if (BuildConfig.DEBUG) runCatching {
                                openFileInput("crash.txt").bufferedReader().use { it.readText() }
                            }.getOrNull()?.takeIf { it.isNotBlank() } else null
                        )
                    }
                    if (pendingCrashReport != null) {
                        CrashReportScreen(pendingCrashReport.orEmpty(), language == "en") {
                            runCatching { deleteFile("crash.txt") }
                            pendingCrashReport = null
                        }
                    } else {
                        LaunchedEffect(Unit) {
                            dataStore.data.collect { prefs ->
                                language = prefs[LANGUAGE] ?: if (Locale.getDefault().language == "ru") "ru" else "en"
                                guestName = SessionRepository.currentGuest(prefs) ?: localizedString(this@MainActivity, R.string.guest_default, language)
                                isLoggedIn = SessionRepository.isLoggedIn(prefs)
                            }
                        }
                        UltraApp(
                            language = language,
                            guestName = guestName,
                            isLoggedIn = isLoggedIn,
                            onLanguage = { value -> scope.launch { dataStore.edit { it[LANGUAGE] = value } } },
                            onGuestName = { value -> scope.launch {
                                if (value.isBlank()) SessionRepository.signOut(dataStore)
                                else SessionRepository.signIn(dataStore, value)
                            } },
                            onExit = { finish() }
                        )
                    }
                }
            }
        }
    }

    private fun installDebugCrashHandler() {
        if (!BuildConfig.DEBUG || !crashHandlerInstalled.compareAndSet(false, true)) return
        val appContext = applicationContext
        val previousHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            runCatching {
                appContext.openFileOutput("crash.txt", android.content.Context.MODE_PRIVATE)
                    .bufferedWriter(Charsets.UTF_8).use { writer ->
                        writer.write("Thread: ${thread.name}\n${throwable.javaClass.name}: ${throwable.message}\n\n")
                        throwable.printStackTrace(PrintWriter(writer))
                        writer.flush()
                    }
            }
            if (previousHandler != null) {
                previousHandler.uncaughtException(thread, throwable)
            } else {
                android.os.Process.killProcess(android.os.Process.myPid())
                kotlin.system.exitProcess(10)
            }
        }
    }
}

@Composable
private fun CrashReportScreen(report: String, en: Boolean, onDismiss: () -> Unit) {
    val focusRequester = remember { FocusRequester() }
    val scrollState = rememberScrollState()
    BackHandler { onDismiss() }
    LaunchedEffect(Unit) { requestFocusSafely(focusRequester) }
    Box(
        Modifier.fillMaxSize()
            .background(Brush.verticalGradient(listOf(SafeBackground, SafeBackground)))
            .focusRequester(focusRequester)
            .focusable()
            .onPreviewKeyEvent { event ->
                if (event.type == KeyEventType.KeyUp &&
                    (event.key == Key.DirectionCenter || event.key == Key.Enter || event.key == Key.NumPadEnter)
                ) {
                    onDismiss()
                    true
                } else false
            }
            .padding(48.dp)
    ) {
        Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(appString(R.string.crash_title, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
            Text(appString(R.string.crash_saved, en), color = TextColors.SECONDARY, fontSize = 17.sp)
            Text(
                report.take(5000),
                modifier = Modifier.weight(1f).fillMaxWidth().verticalScroll(scrollState),
                color = TextColors.SECONDARY,
                fontSize = 12.sp
            )
            Text(appString(R.string.crash_continue, en), color = TextColors.PRIMARY, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

private const val OPEN_ON_SHORT_PRESS = true
private enum class HeroStyle { PANEL, SCRIM }
private val HERO_STYLE = HeroStyle.PANEL

private class TvDebugState {
    var fps by mutableIntStateOf(0)
    var fpsAvg by mutableIntStateOf(0)
    var fpsMin by mutableIntStateOf(0)
    var jank by mutableIntStateOf(0)
    var focusLatencyMs by mutableLongStateOf(0L)
    var focusedTag by mutableStateOf("—")
    var keyCode by mutableIntStateOf(-1)
    var keyAction by mutableStateOf("—")
    var repeatCount by mutableIntStateOf(0)
    @Volatile var homeContentFocused = false
    @Volatile var sectionContentFocused = false
    @Volatile var lastKeyDownAt = 0L
    @Volatile var rapidDpadRepeat = false
    @Volatile var focusedApartmentIndex = 0
}

private suspend fun requestFocusSafely(target: FocusRequester, fallback: FocusRequester? = null) {
    // A requester may be detached during screen transitions or LazyRow recycling.
    // Never let that transient state escape as an IllegalStateException.
    repeat(3) { attempt ->
        withFrameNanos { }
        val requested = runCatching { target.requestFocus(); true }.getOrDefault(false)
        if (requested) return
        if (attempt < 2) delay(50L)
    }
    if (fallback != null) {
        repeat(3) { attempt ->
            withFrameNanos { }
            val requested = runCatching { fallback.requestFocus(); true }.getOrDefault(false)
            if (requested) return
            if (attempt < 2) delay(50L)
        }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun UltraApp(language: String, guestName: String, isLoggedIn: Boolean, onLanguage: (String)->Unit, onGuestName: (String)->Unit, onExit: ()->Unit) {
    val en = language == "en"
    val defaultGuestName = appString(R.string.guest_default, en)
    var screen by rememberSaveable { mutableStateOf(Screen.WELCOME) }
    var selectedIndex by rememberSaveable { mutableIntStateOf(0) }
    var photoIndex by rememberSaveable { mutableIntStateOf(0) }
    var cityIndex by rememberSaveable { mutableIntStateOf(0) }
    var weatherRetryToken by remember { mutableIntStateOf(0) }
    var orderedServices by rememberSaveable { mutableStateOf(emptyList<String>()) }
    var showLogoutDialog by rememberSaveable { mutableStateOf(false) }
    var showExitHint by remember { mutableStateOf(false) }
    var lastBackAt by remember { mutableLongStateOf(0L) }
    var restoreCardOnHome by remember { mutableStateOf(false) }
    var restoreAccountAction by rememberSaveable { mutableStateOf(false) }
    var preserveMenuFocusOnSectionChange by remember { mutableStateOf(false) }
    var menuFocusLock by remember { mutableStateOf(false) }

    val debugState = remember { TvDebugState() }
    var rootSizePx by remember { mutableStateOf(IntSize.Zero) }
    var repeatGeneration = 0
    var lastDpadRepeatAt = 0L

    var weather by remember { mutableStateOf<List<WeatherDay>>(emptyList()) }
    var weatherNow by remember { mutableIntStateOf(0) }
    var weatherCodeNow by remember { mutableIntStateOf(0) }
    var weatherError by remember { mutableStateOf(false) }
    val weatherCache = remember { mutableStateMapOf<Int, Pair<Long, WeatherPayload>>() }

    val navRequesters = remember { List(4) { FocusRequester() } }
    val navAttached = remember { mutableStateListOf(false, false, false, false) }
    val firstCardRequester = remember { FocusRequester() }
    val serviceFirstRequester = remember { FocusRequester() }
    val weatherFirstRequester = remember { FocusRequester() }
    val accountFirstRequester = remember { FocusRequester() }
    val accountActionRequester = remember { FocusRequester() }
    val loginFirstRequester = remember { FocusRequester() }
    val detailFirstRequester = remember { FocusRequester() }

    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val inputModeManager = LocalInputModeManager.current
    LaunchedEffect(inputModeManager) { inputModeManager.requestInputMode(InputMode.Keyboard) }
    val context = LocalContext.current
    val apartments by produceState(emptyList<Apartment>(), context) {
        value = withContext(Dispatchers.IO) { loadApartments(context) }
    }
    val serviceCatalog by produceState(emptyList<ServiceItem>(), context) {
        value = withContext(Dispatchers.IO) { loadServices(context) }
    }
    val guestPresets by produceState(emptyList<String>(), context, en) {
        value = withContext(Dispatchers.IO) { loadGuestPresets(context, en) }
    }
    val guestBookingFallback = remember(context) {
        GuestBooking("—", "—", "—",
            localizedString(context, R.string.no_active_booking, "ru"),
            localizedString(context, R.string.no_active_booking, "en"))
    }
    val guestBooking by produceState(guestBookingFallback, context, en) {
        value = withContext(Dispatchers.IO) { loadGuestBooking(context, en) }
    }
    val cardRequesters = remember(apartments, firstCardRequester) { List(apartments.size) { index -> if (index == 0) firstCardRequester else FocusRequester() } }
    val safeSelectedIndex by remember(selectedIndex, apartments) { derivedStateOf { selectedIndex.coerceIn(0, apartments.lastIndex.coerceAtLeast(0)) } }
    val current = apartments.getOrNull(safeSelectedIndex) ?: Apartment("empty", "", "", "", 0, 0.0, emptyList(), "", "", emptyList(), emptyList(), "", "", R.drawable.apartment_1_main)
    val glowBitmap = rememberCardGlowBitmap()

    val activeNavIndex = when (screen) {
        Screen.SERVICES -> 1
        Screen.WEATHER -> 2
        Screen.ACCOUNT, Screen.LOGIN -> 3
        else -> 0
    }
    val activeNavRequester = navRequesters[activeNavIndex]
    val navPanelShape = remember { RoundedCornerShape(23.dp) }
    val navItemShape = remember { RoundedCornerShape(19.dp) }
    val contentFirstRequester = when (screen) {
        Screen.HOME -> cardRequesters.getOrNull(safeSelectedIndex) ?: firstCardRequester
        Screen.SERVICES -> serviceFirstRequester
        Screen.WEATHER -> weatherFirstRequester
        Screen.ACCOUNT -> accountFirstRequester
        Screen.LOGIN -> loginFirstRequester
        else -> firstCardRequester
    }
    val reportFocus: (String, String) -> Unit = { tag, group ->
        debugState.focusedTag = tag
        if (debugState.lastKeyDownAt != 0L) {
            debugState.focusLatencyMs = (SystemClock.elapsedRealtime() - debugState.lastKeyDownAt).coerceAtLeast(0L)
            debugState.lastKeyDownAt = 0L
        }
        debugState.homeContentFocused = group == "home"
        debugState.sectionContentFocused = group == "section" || group == "login"
        if (group != "menu") menuFocusLock = false
        if (group == "home") {
            showExitHint = false
            lastBackAt = 0L
        }
    }

    val cities = appStringArray(R.array.weather_cities, en)
    val cityCoordinates = remember {
        listOf(41.2995 to 69.2401, 39.6542 to 66.9597, 39.7681 to 64.4556, 41.3775 to 60.3649)
    }

    LaunchedEffect(cityIndex, weatherRetryToken) {
        val index = cityIndex.coerceIn(cityCoordinates.indices)
        val cached = weatherCache[index]
        if (cached != null && SystemClock.elapsedRealtime() - cached.first < 30L * 60L * 1000L) {
            weatherNow = cached.second.current
            weatherCodeNow = cached.second.currentCode
            weather = cached.second.days
            weatherError = false
        } else {
            weather = emptyList()
            weatherError = false
            val coordinates = cityCoordinates[index]
            runCatching { loadWeather(coordinates.first, coordinates.second) }
                .onSuccess { payload ->
                    weatherCache[index] = SystemClock.elapsedRealtime() to payload
                    weatherNow = payload.current
                    weatherCodeNow = payload.currentCode
                    weather = payload.days
                    weatherError = false
                }
                .onFailure {
                    weather = emptyList()
                    weatherError = true
                }
        }
    }

    val welcomeRequest = remember(context) {
        runCatching {
            tvImageRequest(context, R.drawable.welcome_screen_1920, 1920, 1080,
                bitmapConfig = Bitmap.Config.RGB_565, memoryCacheEnabled = false, diskCacheEnabled = false)
        }.getOrNull()
    }
    val mainBackgroundRequest = remember(context) {
        runCatching { tvImageRequest(context, R.drawable.bg_hero_clean, 1920, 1080, bitmapConfig = Bitmap.Config.RGB_565) }.getOrNull()
    }
    val apartmentImageRequests = remember(context, apartments) {
        apartments.map { apartment ->
            runCatching { tvImageRequest(context, apartment.imageId, 600, 400, bitmapConfig = Bitmap.Config.RGB_565) }.getOrNull()
        }
    }

    LaunchedEffect(screen) {
        if (screen != Screen.HOME) {
            showExitHint = false
            lastBackAt = 0L
        }
        if (preserveMenuFocusOnSectionChange) {
            preserveMenuFocusOnSectionChange = false
            menuFocusLock = true
            withFrameNanos { }
            requestFocusSafely(navRequesters[activeNavIndex])
            return@LaunchedEffect
        }
        withFrameNanos { }
        val fallback = navRequesters[activeNavIndex]
        when (screen) {
            Screen.WELCOME -> Unit
            Screen.HOME -> {
                if (apartments.isNotEmpty()) {
                    listState.scrollToItem(safeSelectedIndex)
                    repeat(3) {
                        if (listState.layoutInfo.visibleItemsInfo.none { it.index == safeSelectedIndex }) withFrameNanos { }
                    }
                    if (listState.layoutInfo.visibleItemsInfo.any { it.index == safeSelectedIndex }) {
                        requestFocusSafely(cardRequesters.getOrNull(safeSelectedIndex) ?: firstCardRequester, navRequesters[0])
                    } else requestFocusSafely(navRequesters[0])
                } else {
                    requestFocusSafely(navRequesters[0])
                }
                restoreCardOnHome = false
            }
            Screen.DETAILS -> requestFocusSafely(detailFirstRequester, navRequesters[0])
            Screen.SERVICES -> if (serviceCatalog.isNotEmpty()) requestFocusSafely(serviceFirstRequester, fallback) else requestFocusSafely(fallback)
            Screen.WEATHER -> requestFocusSafely(weatherFirstRequester, fallback)
            Screen.ACCOUNT -> {
                requestFocusSafely(if (restoreAccountAction) accountActionRequester else accountFirstRequester, fallback)
                restoreAccountAction = false
            }
            Screen.LOGIN -> if (guestPresets.isNotEmpty()) requestFocusSafely(loginFirstRequester, fallback)
        }
    }

    LaunchedEffect(apartments.size) {
        if (!menuFocusLock && screen == Screen.HOME && apartments.isNotEmpty()) {
            listState.scrollToItem(safeSelectedIndex)
            repeat(3) {
                if (listState.layoutInfo.visibleItemsInfo.none { it.index == safeSelectedIndex }) withFrameNanos { }
            }
            if (listState.layoutInfo.visibleItemsInfo.any { it.index == safeSelectedIndex }) {
                requestFocusSafely(cardRequesters.getOrNull(safeSelectedIndex) ?: firstCardRequester, navRequesters[0])
            } else requestFocusSafely(navRequesters[0])
        }
    }

    LaunchedEffect(serviceCatalog.size) {
        if (!menuFocusLock && screen == Screen.SERVICES && serviceCatalog.isNotEmpty()) {
            requestFocusSafely(serviceFirstRequester, navRequesters[1])
        }
    }

    LaunchedEffect(guestPresets.size) {
        if (screen == Screen.LOGIN && guestPresets.isNotEmpty()) {
            requestFocusSafely(loginFirstRequester)
        }
    }

    DisposableEffect(BuildConfig.DEBUG) {
        if (!BuildConfig.DEBUG) {
            onDispose { }
        } else {
            val choreographer = android.view.Choreographer.getInstance()
            val slowFrames = ArrayDeque<Long>()
            var previousFrameNanos = 0L
            var frames = 0
            val fpsSamples = mutableListOf<Int>()
            var started = SystemClock.elapsedRealtime()
            val callback = object : android.view.Choreographer.FrameCallback {
                override fun doFrame(frameTimeNanos: Long) {
                    val now = SystemClock.elapsedRealtime()
                    if (previousFrameNanos != 0L && frameTimeNanos - previousFrameNanos > 32_000_000L) {
                        slowFrames.addLast(now)
                    }
                    previousFrameNanos = frameTimeNanos
                    while (slowFrames.isNotEmpty() && now - slowFrames.first() > 5_000L) slowFrames.removeFirst()
                    if (debugState.jank != slowFrames.size) debugState.jank = slowFrames.size
                    frames++
                    if (now - started >= 1000L) {
                        debugState.fps = frames
                        fpsSamples.add(frames)
                        if (fpsSamples.size > 5) fpsSamples.removeAt(0)
                        debugState.fpsAvg = fpsSamples.average().toInt()
                        debugState.fpsMin = fpsSamples.minOrNull() ?: frames
                        if (frames in 1..24) android.util.Log.w("BookingHome", "TV frame rate below 25 FPS: $frames")
                        frames = 0
                        started = now
                    }
                    choreographer.postFrameCallback(this)
                }
            }
            choreographer.postFrameCallback(callback)
            onDispose { choreographer.removeFrameCallback(callback) }
        }
    }

    val interFontFamily = remember {
        runCatching {
            FontFamily(
                Font(R.font.inter_variable, FontWeight.Normal),
                Font(R.font.inter_variable, FontWeight.Medium),
                Font(R.font.inter_variable, FontWeight.SemiBold),
                Font(R.font.inter_variable, FontWeight.Bold)
            )
        }.getOrElse { FontFamily.Default }
    }
    val manropeFontFamily = remember {
        runCatching {
            FontFamily(
                Font(R.font.manrope_variable, FontWeight.Normal),
                Font(R.font.manrope_variable, FontWeight.Medium),
                Font(R.font.manrope_variable, FontWeight.SemiBold),
                Font(R.font.manrope_variable, FontWeight.Bold)
            )
        }.getOrElse { FontFamily.Default }
    }
    val plusJakartaFontFamily = remember {
        runCatching {
            FontFamily(
                Font(R.font.plus_jakarta_sans_variable, FontWeight.Normal),
                Font(R.font.plus_jakarta_sans_variable, FontWeight.SemiBold),
                Font(R.font.plus_jakarta_sans_variable, FontWeight.Bold)
            )
        }.getOrElse { FontFamily.Default }
    }
    val appTypography = remember(interFontFamily) {
        val base = androidx.compose.material3.Typography()
        base.copy(
            displayLarge = base.displayLarge.copy(fontFamily = interFontFamily),
            displayMedium = base.displayMedium.copy(fontFamily = interFontFamily),
            displaySmall = base.displaySmall.copy(fontFamily = interFontFamily),
            headlineLarge = base.headlineLarge.copy(fontFamily = interFontFamily),
            headlineMedium = base.headlineMedium.copy(fontFamily = interFontFamily),
            headlineSmall = base.headlineSmall.copy(fontFamily = interFontFamily),
            titleLarge = base.titleLarge.copy(fontFamily = interFontFamily),
            titleMedium = base.titleMedium.copy(fontFamily = interFontFamily),
            titleSmall = base.titleSmall.copy(fontFamily = interFontFamily),
            bodyLarge = base.bodyLarge.copy(fontFamily = interFontFamily),
            bodyMedium = base.bodyMedium.copy(fontFamily = interFontFamily),
            bodySmall = base.bodySmall.copy(fontFamily = interFontFamily),
            labelLarge = base.labelLarge.copy(fontFamily = interFontFamily),
            labelMedium = base.labelMedium.copy(fontFamily = interFontFamily),
            labelSmall = base.labelSmall.copy(fontFamily = interFontFamily)
        )
    }

    BackHandler(enabled = screen == Screen.WELCOME) {
        val now = SystemClock.elapsedRealtime()
        if (lastBackAt != 0L && now - lastBackAt <= 2000L) onExit()
        else {
            lastBackAt = now
            showExitHint = true
            scope.launch { delay(2000); showExitHint = false; lastBackAt = 0L }
        }
    }

    BackHandler(enabled = screen != Screen.WELCOME) {
        debugState.keyCode = android.view.KeyEvent.KEYCODE_BACK
        debugState.keyAction = "DOWN"
        debugState.repeatCount = 0
        debugState.lastKeyDownAt = SystemClock.elapsedRealtime()
        when {
            showLogoutDialog -> { showLogoutDialog = false; scope.launch { withFrameNanos { }; requestFocusSafely(accountActionRequester, navRequesters[3]) } }
            screen == Screen.DETAILS -> {
                restoreCardOnHome = true
                screen = Screen.HOME
            }
            screen == Screen.LOGIN -> { if (REQUIRE_LOGIN) screen = Screen.WELCOME else { restoreAccountAction = true; screen = Screen.ACCOUNT } }
            screen == Screen.HOME && debugState.homeContentFocused -> {
                showExitHint = false
                lastBackAt = 0L
                scope.launch { requestFocusSafely(navRequesters[0]) }
            }
            screen == Screen.HOME -> {
                val now = SystemClock.elapsedRealtime()
                if (lastBackAt != 0L && now - lastBackAt <= 2000L) {
                    showExitHint = false
                    onExit()
                } else {
                    lastBackAt = now
                    showExitHint = true
                    scope.launch { delay(2000); showExitHint = false }
                }
            }
            screen == Screen.SERVICES || screen == Screen.WEATHER || screen == Screen.ACCOUNT -> {
                if (debugState.sectionContentFocused) scope.launch { requestFocusSafely(activeNavRequester, navRequesters[0]) } else screen = Screen.HOME
            }
        }
    }

    val keyObserver: (KeyEvent) -> Unit = { event ->
        debugState.keyCode = event.nativeKeyEvent.keyCode
        debugState.keyAction = if (event.type == KeyEventType.KeyDown) "DOWN" else "UP"
        debugState.repeatCount = event.nativeKeyEvent.repeatCount
        if (event.type == KeyEventType.KeyDown) debugState.lastKeyDownAt = SystemClock.elapsedRealtime()
        if (event.type == KeyEventType.KeyDown && event.nativeKeyEvent.repeatCount > 0 &&
            (event.key == Key.DirectionLeft || event.key == Key.DirectionRight)) {
            val now = SystemClock.elapsedRealtime()
            val repeatInterval = if (lastDpadRepeatAt == 0L) Long.MAX_VALUE else now - lastDpadRepeatAt
            lastDpadRepeatAt = now
            repeatGeneration++
            val generation = repeatGeneration
            debugState.rapidDpadRepeat = repeatInterval < 120L
            scope.launch {
                delay(180)
                if (generation == repeatGeneration) {
                    debugState.rapidDpadRepeat = false
                    lastDpadRepeatAt = 0L
                }
            }
        }
    }
    CompositionLocalProvider(
        LocalTvKeyObserver provides keyObserver,
        LocalRootPixelSize provides rootSizePx,
        LocalIndication provides NoRippleIndication,
        LocalManropeFont provides manropeFontFamily,
        LocalPlusJakartaFont provides plusJakartaFontFamily
    ) {
      MaterialTheme(typography = appTypography) {
        BoxWithConstraints(Modifier.fillMaxSize().background(SafeBackground).onSizeChanged { rootSizePx = it }) {
            val density = LocalDensity.current
            val rootHeightPx = rootSizePx.height.takeIf { it > 0 }?.toFloat() ?: with(density) { maxHeight.toPx() }
            val rootWidthPx = rootSizePx.width.takeIf { it > 0 }?.toFloat() ?: with(density) { maxWidth.toPx() }
            val verticalShade = remember(rootHeightPx) {
                Brush.verticalGradient(
                    listOf(Navy.copy(GlassStyle.backgroundBottomAlpha), Color.Transparent),
                    startY = rootHeightPx, endY = 0f
                )
            }
            val horizontalShade = remember(rootWidthPx) {
                Brush.horizontalGradient(
                    listOf(Navy.copy(GlassStyle.backgroundLeftAlpha), Color.Transparent),
                    startX = 0f, endX = rootWidthPx
                )
            }
            if (screen != Screen.WELCOME) {
                AsyncImage(model = mainBackgroundRequest, contentDescription = null,
                    modifier = Modifier.fillMaxSize().graphicsLayer { clip = false }, contentScale = ContentScale.Crop)
            }
            Box(Modifier.fillMaxSize().background(verticalShade))
            Box(Modifier.fillMaxSize().background(horizontalShade))

            Column(
                Modifier.fillMaxSize().then(
                    if (screen == Screen.WELCOME) Modifier
                    else Modifier.padding(start = 46.dp, top = 28.dp, end = 28.dp, bottom = 20.dp)
                )
            ) {
                if (screen != Screen.WELCOME && screen != Screen.DETAILS && screen != Screen.LOGIN) {
                    Row(Modifier.fillMaxWidth().height(46.dp), verticalAlignment = Alignment.CenterVertically) {
                        Row(
                            Modifier.width(180.dp).height(48.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
                        ) {
                            androidx.compose.foundation.Canvas(Modifier.size(22.dp)) {
                                val p = Path().apply {
                                    moveTo(size.width * .08f, size.height * .46f)
                                    lineTo(size.width * .50f, size.height * .10f)
                                    lineTo(size.width * .92f, size.height * .46f)
                                    moveTo(size.width * .20f, size.height * .40f)
                                    lineTo(size.width * .20f, size.height * .92f)
                                    lineTo(size.width * .80f, size.height * .92f)
                                    lineTo(size.width * .80f, size.height * .40f)
                                    moveTo(size.width * .43f, size.height * .92f)
                                    lineTo(size.width * .43f, size.height * .62f)
                                    lineTo(size.width * .60f, size.height * .62f)
                                    lineTo(size.width * .60f, size.height * .92f)
                                }
                                drawPath(p, TextColors.HOME_ICON,
                                    style = androidx.compose.ui.graphics.drawscope.Stroke(width = 2.dp.toPx()))
                            }
                            Text(appString(R.string.app_name, en), color = TextColors.PRIMARY, fontSize = 20.sp,
                                fontWeight = FontWeight.SemiBold, maxLines = 1)
                        }
                        Spacer(Modifier.width(94.dp))
                        FrostedGlassPanel(Modifier.width(640.dp).height(46.dp), navPanelShape) {
                            val labels = listOf(
                                appString(R.string.nav_home, en), appString(R.string.nav_services, en),
                                appString(R.string.nav_weather, en), appString(R.string.nav_account, en)
                            )
                            Row(
                                Modifier.fillMaxSize().padding(horizontal = 16.dp)
                                    .focusProperties { enter = { if (navAttached[activeNavIndex]) activeNavRequester else FocusRequester.Default } }
                                    .focusRestorer { activeNavRequester }.focusGroup(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                labels.forEachIndexed { index, label ->
                                    DisposableEffect(navRequesters[index]) {
                                        onDispose { navAttached[index] = false }
                                    }
                                    var focused by remember { mutableStateOf(false) }
                                    val active = index == activeNavIndex
                                    val destination = when (index) {
                                        1 -> Screen.SERVICES
                                        2 -> Screen.WEATHER
                                        3 -> Screen.ACCOUNT
                                        else -> Screen.HOME
                                    }
                                    LaunchedEffect(focused) {
                                        if (focused) {
                                            delay(150)
                                            if (focused && screen != destination) {
                                                preserveMenuFocusOnSectionChange = true
                                                menuFocusLock = true
                                                screen = destination
                                            }
                                        }
                                    }
                                    Box(
                                        Modifier.weight(1f).fillMaxHeight().padding(vertical = 4.dp)
                                            .focusRequester(navRequesters[index])
                                            .onPlaced { navAttached[index] = true }
                                            .focusProperties {
                                                up = FocusRequester.Cancel
                                                down = FocusRequester.Default
                                                if (index == 0) left = FocusRequester.Cancel
                                                if (index == labels.lastIndex) right = FocusRequester.Cancel
                                            }
                                            .onFocusChanged {
                                                focused = it.isFocused
                                                if (it.isFocused) reportFocus("nav_$index", "menu")
                                            }
                                            .focusGlowSmall(glowBitmap, focused)
                                            .clip(navItemShape)
                                            .background(if (focused) GlassStyle.glassWhite.copy(alpha = GlassStyle.menuFocusedAlpha) else if (active) GlassStyle.glassWhite.copy(alpha = GlassStyle.menuSelectedAlpha) else Color.Transparent)
                                            .combinedClickable(
                                                onClick = {
                                                    if (screen == destination) scope.launch { requestFocusSafely(contentFirstRequester, navRequesters[index]) }
                                                    else screen = destination
                                                },
                                                onLongClick = { if (screen != destination) screen = destination }
                                            )
                                            .focusable().testTag("nav_$index"),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(label,
                                            color = if (active || focused) TextColors.MENU_ACTIVE else TextColors.MENU_INACTIVE,
                                            fontSize = 16.sp,
                                            fontWeight = if (active || focused) FontWeight.SemiBold else FontWeight.Medium,
                                            maxLines = 1)
                                    }
                                }
                            }
                        }
                    }
                }

                when (screen) {
                    Screen.WELCOME -> WelcomeScreen(en, welcomeRequest, glowBitmap, onLanguage, onFocused = { debugState.focusedTag = it }) { screen = if (REQUIRE_LOGIN) Screen.LOGIN else Screen.HOME }
                    Screen.HOME -> HomeScreen(
                        en, apartments, apartmentImageRequests, listState, cardRequesters,
                        firstCardRequester, navRequesters[0], navAttached[0],
                        focusedCardIndex = { debugState.focusedApartmentIndex },
                        onSelected = { debugState.focusedApartmentIndex = it },
                        glowBitmap = glowBitmap,
                        isRapidDpadRepeat = { debugState.rapidDpadRepeat },
                        onFocused = { reportFocus(it, "home") },
                        onOpen = { index -> selectedIndex = index; photoIndex = 0; screen = Screen.DETAILS }
                    )
                    Screen.DETAILS -> DetailScreen(
                        en, current, photoIndex, detailFirstRequester, glowBitmap,
                        onFocused = { debugState.focusedTag = it },
                        onBack = { restoreCardOnHome = true; screen = Screen.HOME },
                        next = { photoIndex = (photoIndex + 1) % current.photos.size.coerceAtLeast(1) },
                        previous = { photoIndex = (photoIndex - 1 + current.photos.size.coerceAtLeast(1)) % current.photos.size.coerceAtLeast(1) }
                    )
                    Screen.SERVICES -> ServicesScreen(
                        en, serviceCatalog, orderedServices, serviceFirstRequester, navRequesters[1], navAttached[1], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onToggle = { index ->
                            val key = serviceCatalog.getOrNull(index)?.titleRu
                            if (key != null) orderedServices = if (key in orderedServices) orderedServices - key else orderedServices + key
                        }
                    )
                    Screen.WEATHER -> WeatherScreen(
                        en, cities, cityIndex, weatherNow, weatherCodeNow, weather, weatherError,
                        weatherFirstRequester, navRequesters[2], navAttached[2], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onSelectCity = { cityIndex = it },
                        onRetry = { weatherCache.remove(cityIndex); weatherRetryToken++ }
                    )
                    Screen.ACCOUNT -> AccountScreen(
                        en, guestName, isLoggedIn, guestBooking, accountFirstRequester, accountActionRequester, navRequesters[3], navAttached[3], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onLanguage = onLanguage,
                        onLogin = { screen = Screen.LOGIN },
                        onLogout = { showLogoutDialog = true }
                    )
                    Screen.LOGIN -> LoginScreen(
                        en, loginFirstRequester, guestPresets, glowBitmap,
                        onFocused = { reportFocus(it, "login") },
                        onSubmit = { onGuestName(if (BuildConfig.DEBUG) defaultGuestName else it); restoreAccountAction = true; screen = if (REQUIRE_LOGIN) Screen.HOME else Screen.ACCOUNT }
                    )
                }
            }

            if (showExitHint && (screen == Screen.HOME || screen == Screen.WELCOME)) {
                Text(appString(R.string.back_exit_hint, en),
                    Modifier.align(Alignment.BottomCenter).padding(bottom = 24.dp)
                        .background(GlassStyle.panelFill, RoundedCornerShape(10.dp))
                        .padding(horizontal = 16.dp, vertical = 9.dp),
                    color = TextColors.HINT, fontSize = 14.sp)
            }
            if (BuildConfig.DEBUG) {
                DebugFocusIndicator(
                    debugState,
                    Modifier.align(Alignment.BottomEnd).padding(end = 24.dp, bottom = 24.dp)
                )
            }
        }
      }
    }

    if (showLogoutDialog) {
      CompositionLocalProvider(LocalTvKeyObserver provides keyObserver, LocalIndication provides NoRippleIndication) {
        LogoutDialog(
            en, glowBitmap,
            onDismiss = { showLogoutDialog = false; scope.launch { requestFocusSafely(accountActionRequester, navRequesters[3]) } },
            onFocused = { debugState.focusedTag = it },
            onConfirm = {
                showLogoutDialog = false
                onGuestName("")
                restoreAccountAction = false
                screen = Screen.ACCOUNT
                scope.launch { requestFocusSafely(accountActionRequester, navRequesters[3]) }
            }
        )
      }
    }
}

@Composable
private fun DebugFocusIndicator(debugState: TvDebugState, modifier: Modifier = Modifier) {
    Text(
        "V=${BuildConfig.VERSION_NAME}  FOCUS=${debugState.focusedTag}  KEY=${debugState.keyCode}/${debugState.keyAction}  REP=${debugState.repeatCount}  FPS=${debugState.fps} AVG=${debugState.fpsAvg} MIN=${debugState.fpsMin} JANK=${debugState.jank}  FOCUS_MS=${debugState.focusLatencyMs}",
        modifier.background(Color.Black.copy(alpha = 0.55f), RoundedCornerShape(5.dp))
            .padding(horizontal = 8.dp, vertical = 4.dp).testTag("debug_focus_indicator"),
        color = TextColors.HINT, fontSize = 9.sp, maxLines = 1
    )
}

@Composable
private fun appString(resourceId: Int, english: Boolean): String {
    val context = LocalContext.current
    return remember(context, resourceId, english) {
        val configuration = android.content.res.Configuration(context.resources.configuration)
        configuration.setLocale(if (english) Locale.ENGLISH else Locale("ru"))
        context.createConfigurationContext(configuration).resources.getString(resourceId)
    }
}

@Composable
private fun appStringArray(resourceId: Int, english: Boolean): List<String> {
    val context = LocalContext.current
    return remember(context, resourceId, english) {
        val configuration = android.content.res.Configuration(context.resources.configuration)
        configuration.setLocale(if (english) Locale.ENGLISH else Locale("ru"))
        context.createConfigurationContext(configuration).resources.getStringArray(resourceId).toList()
    }
}

private fun localizedString(context: android.content.Context, resourceId: Int, language: String): String {
    val configuration = android.content.res.Configuration(context.resources.configuration)
    configuration.setLocale(if (language == "en") Locale.ENGLISH else Locale("ru"))
    return context.createConfigurationContext(configuration).resources.getString(resourceId)
}

@Composable
private fun Modifier.matteGlassBackground(shape: androidx.compose.ui.graphics.Shape, topHighlight: Boolean = true, useBackdrop: Boolean = true, sharpResource: Int = R.drawable.bg_hero_clean, blurResource: Int = R.drawable.bg_home_blur): Modifier {
    val context = LocalContext.current
    val rootSize = LocalRootPixelSize.current
    val view = LocalView.current
    val rootWidthPx = rootSize.width.takeIf { it > 0 } ?: view.width
    val rootHeightPx = rootSize.height.takeIf { it > 0 } ?: view.height
    val noiseBrush = remember(context) {
        runCatching {
            GlassNoiseCache.brush ?: BitmapFactory.decodeResource(context.resources, R.drawable.glass_noise)?.asImageBitmap()?.let {
                ShaderBrush(ImageShader(it, TileMode.Repeated, TileMode.Repeated)).also { brush ->
                    GlassNoiseCache.brush = brush
                }
            }
        }.getOrNull()
    }
    val backdropBitmap = remember(context, useBackdrop, blurResource) {
        if (!useBackdrop) null else runCatching {
            val cached = if (blurResource == R.drawable.welcome_screen_blur) GlassWelcomeBackdropCache.bitmap else GlassBackdropCache.bitmap
            cached ?: BitmapFactory.decodeResource(context.resources, blurResource)?.copy(Bitmap.Config.RGB_565, false)
                ?.also { if (blurResource == R.drawable.welcome_screen_blur) GlassWelcomeBackdropCache.bitmap = it else GlassBackdropCache.bitmap = it }
        }.getOrNull()
    }
    val sharpBackdropBitmap = remember(context, useBackdrop, sharpResource) {
        if (!useBackdrop) null else runCatching {
            val cached = if (sharpResource == R.drawable.welcome_screen_1920) GlassWelcomeSharpBackdropCache.bitmap else GlassSharpBackdropCache.bitmap
            cached ?: BitmapFactory.decodeResource(context.resources, sharpResource)?.copy(Bitmap.Config.RGB_565, false)
                ?.also { if (sharpResource == R.drawable.welcome_screen_1920) GlassWelcomeSharpBackdropCache.bitmap = it else GlassSharpBackdropCache.bitmap = it }
        }.getOrNull()
    }
    var panelBackdrop by remember { mutableStateOf<ImageBitmap?>(null) }
    var sharpPanelBackdrop by remember { mutableStateOf<ImageBitmap?>(null) }
    var lastPanelBounds by remember { mutableStateOf(androidx.compose.ui.unit.IntRect.Zero) }
    var lastPanelRootSize by remember { mutableStateOf(IntSize.Zero) }
    val panelPositionModifier = if (useBackdrop) Modifier.onGloballyPositioned { coordinates ->
        if (backdropBitmap != null && rootWidthPx > 0 && rootHeightPx > 0) {
            val position = coordinates.positionInRoot()
            val left = position.x.toInt().coerceIn(0, rootWidthPx - 1)
            val top = position.y.toInt().coerceIn(0, rootHeightPx - 1)
            val width = coordinates.size.width.coerceAtMost(rootWidthPx - left)
            val height = coordinates.size.height.coerceAtMost(rootHeightPx - top)
            val bounds = androidx.compose.ui.unit.IntRect(left, top, left + width, top + height)
            if (width > 0 && height > 0 && (bounds != lastPanelBounds || (rootWidthPx != lastPanelRootSize.width || rootHeightPx != lastPanelRootSize.height))) {
                runCatching {
                    val scaled = Bitmap.createScaledBitmap(backdropBitmap, rootWidthPx, rootHeightPx, true)
                    val fragment = Bitmap.createBitmap(scaled, left, top, width, height)
                    if (scaled !== backdropBitmap) scaled.recycle()
                    panelBackdrop = fragment.asImageBitmap()
                    if (sharpBackdropBitmap != null) {
                        val sharpScaled = Bitmap.createScaledBitmap(sharpBackdropBitmap, rootWidthPx, rootHeightPx, true)
                        val sharpFragment = Bitmap.createBitmap(sharpScaled, left, top, width, height)
                        if (sharpScaled !== sharpBackdropBitmap) sharpScaled.recycle()
                        sharpPanelBackdrop = sharpFragment.asImageBitmap()
                    }
                    lastPanelBounds = bounds
                    lastPanelRootSize = IntSize(rootWidthPx, rootHeightPx)
                }.onFailure { android.util.Log.w("BookingHome", "Glass fragment cache skipped", it) }
            }
        }
    } else Modifier
    return this.clip(shape).then(panelPositionModifier).drawWithCache {
        val tintBrush = Brush.verticalGradient(
            colors = listOf(
                GlassStyle.navy.copy(alpha = GlassStyle.STATIC_PANEL_OVERLAY_ALPHA),
                GlassStyle.navy.copy(alpha = GlassStyle.fillBottomAlpha)
            ),
            startY = 0f,
            endY = size.height
        )
        val cachedBackdrop = panelBackdrop
        val cachedSharpBackdrop = sharpPanelBackdrop
        onDrawBehind {
            if (!GlassStyle.GLASS_DEBUG && useBackdrop && cachedSharpBackdrop != null) {
                drawImage(cachedSharpBackdrop, dstSize = IntSize(size.width.toInt(), size.height.toInt()), alpha = 0.12f)
            }
            if (useBackdrop && cachedBackdrop != null) {
                drawImage(cachedBackdrop, dstSize = IntSize(size.width.toInt(), size.height.toInt()))
            }
            if (!GlassStyle.GLASS_DEBUG) {
                drawRect(tintBrush)
                drawRect(GlassStyle.glassWhite.copy(alpha = GlassStyle.whiteOverlayAlpha))
                if (noiseBrush != null) drawRect(noiseBrush, alpha = GlassStyle.NOISE_ALPHA)
                if (topHighlight) {
                    drawLine(
                        color = GlassStyle.glassWhite.copy(alpha = GlassStyle.topHighlightAlpha),
                        start = Offset(0f, 0.5.dp.toPx()),
                        end = Offset(size.width, 0.5.dp.toPx()),
                        strokeWidth = 1.dp.toPx()
                    )
                }
            }
        }
    }
}

@Composable
private fun FrostedGlassPanel(
    modifier: Modifier,
    shape: RoundedCornerShape,
    borderWidth: androidx.compose.ui.unit.Dp = GlassStyle.borderWidth,
    borderColor: Color = GlassStyle.border,
    drawBorder: Boolean = true,
    drawTopHighlight: Boolean = true,
    useBackdrop: Boolean = true,
    content: @Composable BoxScope.() -> Unit
) {
    Box(modifier = modifier.matteGlassBackground(shape, drawTopHighlight, useBackdrop)) {
        content()
        if (drawBorder) Box(Modifier.fillMaxSize().border(borderWidth, borderColor, shape))
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun WelcomeScreen(en: Boolean, welcomeRequest: ImageRequest?, glowBitmap: ImageBitmap,
    onLanguage: (String)->Unit, onFocused: (String)->Unit, onContinue: ()->Unit) {
    val continueRequester = remember { FocusRequester() }
    val panelShape = remember { RoundedCornerShape(18.dp) }
    DisposableEffect(Unit) {
        onDispose {
            runCatching { GlassWelcomeBackdropCache.bitmap?.recycle() }
            runCatching { GlassWelcomeSharpBackdropCache.bitmap?.recycle() }
            GlassWelcomeBackdropCache.bitmap = null
            GlassWelcomeSharpBackdropCache.bitmap = null
        }
    }
    LaunchedEffect(Unit) { withFrameNanos { }; requestFocusSafely(continueRequester) }
    Box(Modifier.fillMaxSize().background(SafeBackground)) {
        AsyncImage(model = welcomeRequest,
            contentDescription = appString(R.string.welcome_accessibility, en),
            modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        Box(Modifier.align(Alignment.BottomCenter).padding(bottom = 28.dp)
            .matteGlassBackground(panelShape, topHighlight = true, useBackdrop = true, sharpResource = R.drawable.welcome_screen_1920, blurResource = R.drawable.welcome_screen_blur)
            .border(GlassStyle.borderWidth, GlassStyle.border, panelShape)
            .padding(horizontal = 22.dp, vertical = 10.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.focusRestorer { continueRequester }.focusGroup()) {
                FocusPillText("RU", "welcome_ru", !en, glowBitmap, { onFocused("welcome_ru") }) { onLanguage("ru") }
                FocusPillText("EN", "welcome_en", en, glowBitmap, { onFocused("welcome_en") }) { onLanguage("en") }
                var focused by remember { mutableStateOf(false) }
                Text(appString(R.string.welcome_language_hint, en),
                    Modifier.focusRequester(continueRequester).onFocusChanged { focused = it.isFocused; if (it.isFocused) onFocused("welcome_continue") }
                        .focusGlowSmall(glowBitmap, focused)
                        .combinedClickable(onClick = onContinue, onLongClick = onContinue)
                        .focusable().testTag("welcome_continue"),
                    color = if (focused) TextColors.PRIMARY else TextColors.HINT, fontSize = 13.sp)
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun FocusPillText(label: String, tag: String, selected: Boolean, glowBitmap: ImageBitmap, onFocused: ()->Unit, onClick: ()->Unit) {
    var focused by remember { mutableStateOf(false) }
    Text(label,
        Modifier.onFocusChanged { focused = it.isFocused; if (it.isFocused) onFocused() }.focusGlowSmall(glowBitmap, focused)
            .combinedClickable(onClick = onClick, onLongClick = onClick).focusable().testTag(tag),
        color = if (selected) TextColors.MENU_ACTIVE else TextColors.MENU_INACTIVE,
        fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
}

@Composable
private fun rememberCardGlowBitmap(): ImageBitmap {
    val density = LocalDensity.current
    return remember(density) {
        val inset = with(density) { 28.dp.roundToPx() }
        val w = 400 - inset * 2
        val h = 300 - inset * 2
        val blur = with(density) { 24.dp.toPx() }
        val radius = with(density) { 16.dp.toPx() }
        val bitmap = Bitmap.createBitmap(w + inset * 2, h + inset * 2, Bitmap.Config.ARGB_8888)
        val canvas = android.graphics.Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = android.graphics.Color.argb(
                (GlassStyle.GLOW_ALPHA * 255f).toInt(),
                (GlassStyle.GLOW_COLOR.red * 255f).toInt(),
                (GlassStyle.GLOW_COLOR.green * 255f).toInt(),
                (GlassStyle.GLOW_COLOR.blue * 255f).toInt())
            style = Paint.Style.FILL
            maskFilter = BlurMaskFilter(blur, BlurMaskFilter.Blur.NORMAL)
        }
        canvas.drawRoundRect(inset.toFloat(), inset.toFloat(), (inset + w).toFloat(), (inset + h).toFloat(), radius, radius, paint)
        val clear = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR)
        }
        canvas.drawRoundRect(inset.toFloat(), inset.toFloat(), (inset + w).toFloat(), (inset + h).toFloat(), radius, radius, clear)
        bitmap.asImageBitmap()
    }
}

@Composable
private fun Modifier.focusGlow(glowBitmap: ImageBitmap, focused: Boolean, scaleFactor: Float = 1.05f, insetDp: Dp = 28.dp): Modifier {
    val alpha by animateFloatAsState(if (focused) 1f else 0f, tween(180), label = "focusGlowAlpha")
    val animatedScale by animateFloatAsState(if (focused) scaleFactor else 1f, tween(180), label = "focusGlowScale")
    val inset = with(LocalDensity.current) { insetDp.roundToPx() }
    val keyObserver = LocalTvKeyObserver.current
    return onPreviewKeyEvent { event -> keyObserver(event); false }.graphicsLayer {
        scaleX = animatedScale
        scaleY = animatedScale
        clip = false
    }.drawBehind {
        if (alpha > 0f) {
            drawImage(glowBitmap,
                dstOffset = androidx.compose.ui.unit.IntOffset(-inset, -inset),
                dstSize = androidx.compose.ui.unit.IntSize(size.width.toInt() + inset * 2, size.height.toInt() + inset * 2),
                alpha = alpha)
        }
    }
}

@Composable
private fun Modifier.focusGlowSmall(glowBitmap: ImageBitmap, focused: Boolean): Modifier =
    focusGlow(glowBitmap, focused, scaleFactor = 1.03f, insetDp = 16.dp)

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun HomeScreen(en: Boolean, apartments: List<Apartment>, imageRequests: List<ImageRequest?>,
    listState: androidx.compose.foundation.lazy.LazyListState,
    cardRequesters: List<FocusRequester>, firstFocus: FocusRequester, navFocus: FocusRequester, navAttached: Boolean,
    focusedCardIndex: () -> Int, onSelected: (Int)->Unit, glowBitmap: ImageBitmap,
    isRapidDpadRepeat: () -> Boolean, onFocused: (String)->Unit, onOpen: (Int)->Unit) {
    val heroWidth = if (HERO_STYLE == HeroStyle.PANEL) 500.dp else 520.dp
    val last = (apartments.size - 1).coerceAtLeast(0)
    val focusScrollScope = rememberCoroutineScope()
    val cardShape = remember { RoundedCornerShape(16.dp) }
    val heroOverlayBrush = remember { Brush.verticalGradient(listOf(Color.Transparent, GlassStyle.heroOverlay)) }
    val chipShape = remember { RoundedCornerShape(10.dp) }
    val detailsShape = remember { RoundedCornerShape(14.dp) }
    val fallbackApartmentPainter = painterResource(R.drawable.apartment_1_main)
    val ratingBackground = remember { Color.Black.copy(.60f) }
    Column(Modifier.fillMaxSize()) {
        Spacer(Modifier.height(60.dp))
        Box(Modifier.width(heroWidth).heightIn(min = 92.dp)
            .then(if (HERO_STYLE == HeroStyle.PANEL) Modifier.matteGlassBackground(RoundedCornerShape(20.dp)) else Modifier.background(heroOverlayBrush))
            .then(if (HERO_STYLE == HeroStyle.PANEL) Modifier.border(GlassStyle.borderWidth, GlassStyle.border, RoundedCornerShape(20.dp)) else Modifier)
            .padding(24.dp), contentAlignment = Alignment.CenterStart) {
            Column(verticalArrangement = Arrangement.Center) {
                Text(appString(R.string.hero_title, en), color = TextColors.PRIMARY, fontSize = 36.sp,
                    lineHeight = 42.sp, fontWeight = FontWeight.Bold, fontFamily = LocalPlusJakartaFont.current,
                    maxLines = 2, softWrap = true, overflow = TextOverflow.Ellipsis)
                Spacer(Modifier.height(10.dp))
                Text(appString(R.string.hero_subtitle, en), color = TextColors.SECONDARY, fontSize = 16.sp)
            }
        }
        Spacer(Modifier.height(137.dp))
        LazyRow(
                Modifier.fillMaxWidth().height(256.dp).graphicsLayer(clip = false)
                    .focusRestorer {
                        cardRequesters.getOrNull(focusedCardIndex())
                            ?: if (apartments.isNotEmpty()) firstFocus else FocusRequester.Default
                    }.focusGroup(),
                state = listState, userScrollEnabled = false,
                horizontalArrangement = Arrangement.spacedBy(15.dp), verticalAlignment = Alignment.CenterVertically,
                contentPadding = PaddingValues(start = 46.dp, end = 46.dp, top = 32.dp, bottom = 32.dp)
            ) {
                itemsIndexed(apartments, key = { index, item -> item.id + "-" + index }, contentType = { _, _ -> "apartment" }) { index, item ->
                    var focused by remember { mutableStateOf(false) }
                    Column(
                        Modifier.width(298.dp).height(192.dp)
                            .focusRequester(cardRequesters[index])
                            .focusProperties {
                                up = if (navAttached) navFocus else FocusRequester.Default
                                if (index == 0) left = FocusRequester.Cancel
                                if (index == last) right = FocusRequester.Cancel
                            }
                            .onFocusChanged {
                                focused = it.isFocused
                                if (it.isFocused) {
                                    onSelected(index)
                                    onFocused("apartment_card_" + index)
                                    focusScrollScope.launch {
                                        withFrameNanos { }
                                        if (isRapidDpadRepeat()) listState.scrollToItem(index)
                                        else {
                                            val itemInfo = listState.layoutInfo.visibleItemsInfo.firstOrNull { it.index == index }
                                            if (itemInfo != null) {
                                                val distance = (itemInfo.offset - listState.layoutInfo.viewportStartOffset).toFloat()
                                                if (distance != 0f) listState.animateScrollBy(distance, tween(200, easing = FastOutSlowInEasing))
                                            } else listState.animateScrollToItem(index)
                                        }
                                    }
                                }
                            }
                            .focusGlow(glowBitmap, focused)
                            .combinedClickable(
                                onClick = { if (OPEN_ON_SHORT_PRESS) onOpen(index) },
                                onLongClick = { onOpen(index) })
                            .focusable().graphicsLayer(clip = false).testTag("apartment_card_" + index),
                        verticalArrangement = Arrangement.Top
                    ) {
                        Box(Modifier.width(298.dp).height(192.dp).graphicsLayer(clip = false), contentAlignment = Alignment.Center) {
                            FrostedGlassPanel(Modifier.width(298.dp).height(192.dp).graphicsLayer { clip = false },
                                cardShape, drawBorder = true, drawTopHighlight = true, useBackdrop = false) {
                                AsyncImage(model = imageRequests.getOrNull(index), contentDescription = item.titleRu,
                                    modifier = Modifier.fillMaxWidth().height(130.dp).align(Alignment.TopCenter),
                                    contentScale = ContentScale.Crop)
                                Box(Modifier.align(Alignment.TopStart).padding(8.dp).clip(chipShape)
                                    .background(ratingBackground).height(20.dp).padding(horizontal = 8.dp),
                                    contentAlignment = Alignment.Center) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                                        Text("★", color = TextColors.STAR, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                                        Text(item.rating.toString(), color = TextColors.PRIMARY, fontSize = 11.sp, fontWeight = FontWeight.Medium)
                                    }
                                }
                                Column(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(62.dp)
                                    .matteGlassBackground(RoundedCornerShape(bottomStart = 16.dp, bottomEnd = 16.dp), topHighlight = true, useBackdrop = false)
                                    .padding(horizontal = 12.dp, vertical = 5.dp),
                                    verticalArrangement = Arrangement.SpaceBetween) {
                                    Text(if (en) item.titleEn else item.titleRu, color = TextColors.PRIMARY,
                                        fontSize = 16.sp, fontWeight = FontWeight.SemiBold, fontFamily = LocalManropeFont.current, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                        Text("$" + item.price.toString(), color = TextColors.PRICE, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                        Spacer(Modifier.width(4.dp))
                                        Text("/ " + appString(R.string.night, en), color = TextColors.SECONDARY, fontSize = 12.sp)
                                    }
                                }
                            }
                        }
                        Spacer(Modifier.height(6.dp))
                        if (focused) {
                            Box(Modifier.width(if (en) 66.dp else 86.dp).height(24.dp)
                                .align(Alignment.CenterHorizontally).clip(detailsShape)
                                .background(GlassStyle.navy.copy(alpha = GlassStyle.detailsPillAlpha)),
                                contentAlignment = Alignment.Center) {
                                    Text(appString(R.string.details, en), color = TextColors.HINT,
                                        fontSize = 10.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                                }
                        }
                    }
                }
            }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun DetailScreen(en: Boolean, apartment: Apartment, photoIndex: Int, firstFocus: FocusRequester,
    glowBitmap: ImageBitmap, onFocused: (String)->Unit, onBack: ()->Unit, next: ()->Unit, previous: ()->Unit) {
    val context = LocalContext.current
    val panelFocus = remember { FocusRequester() }
    val request = remember(context, apartment, photoIndex) {
        runCatching { tvImageRequest(context, apartment.galleryImage(photoIndex), 1280, 720, bitmapConfig = Bitmap.Config.RGB_565) }.getOrNull()
    }
    val fallbackApartmentPainter = painterResource(R.drawable.apartment_1_main)
    val shape = remember { RoundedCornerShape(20.dp) }
    Column(Modifier.fillMaxSize().padding(top = 16.dp).focusRestorer { firstFocus }.focusGroup(),
        verticalArrangement = Arrangement.spacedBy(12.dp)) {
        var imageFocused by remember { mutableStateOf(false) }
        AsyncImage(model = request, contentDescription = null,
            placeholder = fallbackApartmentPainter, error = fallbackApartmentPainter,
            modifier = Modifier.fillMaxWidth().height(340.dp).focusRequester(firstFocus)
                .focusProperties { down = panelFocus }
                .onFocusChanged { imageFocused = it.isFocused; if (it.isFocused) onFocused("details_photo") }
                .focusGlow(glowBitmap, imageFocused, scaleFactor = 1f, insetDp = 16.dp).clip(shape)
                .onPreviewKeyEvent { event ->
                    if (event.type == KeyEventType.KeyDown && event.key == Key.DirectionLeft) {
                        previous()
                        true
                    } else if (event.type == KeyEventType.KeyDown && event.key == Key.DirectionRight) {
                        next()
                        true
                    } else if (event.type == KeyEventType.KeyDown && event.key == Key.DirectionUp) {
                        onBack()
                        true
                    } else false
                }
                .combinedClickable(onClick = next, onLongClick = previous).focusable().testTag("details_photo"),
            contentScale = ContentScale.Crop)
        var panelFocused by remember { mutableStateOf(false) }
        Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState()).focusRequester(panelFocus)
            .focusProperties { up = firstFocus }
            .onFocusChanged { panelFocused = it.isFocused; if (it.isFocused) onFocused("details_info") }
            .focusGlow(glowBitmap, panelFocused, scaleFactor = 1f, insetDp = 16.dp).matteGlassBackground(shape, useBackdrop = false)
            .border(1.dp, GlassStyle.panelBorder, shape)
            .combinedClickable(onClick = {}, onLongClick = {}).focusable()
            .padding(24.dp).testTag("details_info")) {
            Text(if (en) apartment.titleEn else apartment.titleRu, color = TextColors.PRIMARY, fontSize = 27.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
            Spacer(Modifier.height(10.dp))
            Text("$" + apartment.price.toString() + " / " + appString(R.string.night, en), color = TextColors.PRICE, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
            Text("★ " + apartment.rating, color = TextColors.STAR, fontSize = 15.sp)
            Spacer(Modifier.height(18.dp))
            Text(if (en) apartment.descriptionEn else apartment.descriptionRu, color = TextColors.SECONDARY, fontSize = 16.sp)
            Spacer(Modifier.height(18.dp))
            Text(appString(R.string.amenities, en), color = TextColors.PRIMARY, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            (if (en) apartment.amenitiesEn else apartment.amenitiesRu).forEach { Text("• " + it, color = TextColors.SECONDARY, fontSize = 14.sp) }
            Spacer(Modifier.height(12.dp))
            Text(appString(R.string.address, en) + ": " + (if (en) apartment.addressEn else apartment.addressRu), color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.photo_counter, en).format(photoIndex + 1, apartment.photos.size.coerceAtLeast(1)), color = TextColors.HINT, fontSize = 12.sp)
            Text(appString(R.string.photo_navigation, en), color = TextColors.HINT, fontSize = 12.sp)
        }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun ServicesScreen(en: Boolean, items: List<ServiceItem>, orderedServices: List<String>,
    firstFocus: FocusRequester, navFocus: FocusRequester, navAttached: Boolean, glowBitmap: ImageBitmap,
    onFocused: (String)->Unit, onToggle: (Int)->Unit) {
    val focusers = remember(items) { List(items.size) { FocusRequester() } }
    val serviceCardShape = remember { RoundedCornerShape(18.dp) }
    Column(Modifier.fillMaxSize().padding(top = 38.dp)) {
        Text(appString(R.string.extra_services, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
        Spacer(Modifier.height(22.dp))
        LazyVerticalGrid(columns = GridCells.Fixed(3),
            modifier = Modifier.fillMaxWidth().height(410.dp).focusProperties { up = if (navAttached) navFocus else FocusRequester.Default }
                .focusRestorer { if (items.isNotEmpty()) firstFocus else FocusRequester.Default }.focusGroup(),
            horizontalArrangement = Arrangement.spacedBy(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            itemsIndexed(items, key = { index, item -> item.titleRu + "-" + index }, contentType = { _, _ -> "service" }) { index, item ->
                var focused by remember { mutableStateOf(false) }
                val ordered = item.titleRu in orderedServices
                Column(Modifier.width(250.dp).height(190.dp)
                    .focusRequester(if (index == 0) firstFocus else focusers[index])
                    .focusProperties {
                        up = if (navAttached) navFocus else FocusRequester.Default
                        if (index % 3 == 0) left = FocusRequester.Cancel
                        if (index % 3 == 2 || index == items.lastIndex) right = FocusRequester.Cancel
                    }
                    .onFocusChanged { focused = it.isFocused; if (it.isFocused) onFocused("service_card_" + index) }
                    .focusGlow(glowBitmap, focused).matteGlassBackground(serviceCardShape, useBackdrop = false)
                    .border(1.dp, GlassStyle.panelBorder, serviceCardShape)
                    .combinedClickable(onClick = { onToggle(index) }, onLongClick = { onToggle(index) })
                    .focusable().padding(18.dp).testTag("service_card_" + index),
                    verticalArrangement = Arrangement.SpaceBetween) {
                    Text(item.icon, color = TextColors.ICON, fontSize = 32.sp)
                    Column {
                        Text(if (en) item.titleEn else item.titleRu, color = TextColors.PRIMARY, fontSize = 19.sp, fontWeight = FontWeight.SemiBold, fontFamily = LocalManropeFont.current)
                        Text(if (en) item.subtitleEn else item.subtitleRu, color = TextColors.SECONDARY, fontSize = 13.sp)
                        if (ordered) {
                            Spacer(Modifier.height(6.dp))
                            Text(appString(R.string.ordered, en), color = TextColors.PRIMARY, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(18.dp))
        Text(appString(R.string.service_owner_approval, en), color = TextColors.HINT, fontSize = 14.sp)
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun WeatherScreen(en: Boolean, cities: List<String>, selectedCity: Int, current: Int, currentCode: Int,
    days: List<WeatherDay>, error: Boolean, firstFocus: FocusRequester, navFocus: FocusRequester, navAttached: Boolean,
    glowBitmap: ImageBitmap, onFocused: (String)->Unit, onSelectCity: (Int)->Unit, onRetry: ()->Unit) {
    val cityRequesters = remember(cities) { List(cities.size) { FocusRequester() } }
    val cityShape = remember { RoundedCornerShape(12.dp) }
    val cardShape = remember { RoundedCornerShape(16.dp) }
    Column(Modifier.fillMaxSize().padding(top = 34.dp)
        .focusProperties { up = if (navAttached) navFocus else FocusRequester.Default }) {
        Text(appString(R.string.nav_weather, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
        Spacer(Modifier.height(14.dp))
        Row(Modifier.focusProperties { up = if (navAttached) navFocus else FocusRequester.Default }.focusRestorer { firstFocus }.focusGroup(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            cities.forEachIndexed { index, city ->
                var focused by remember { mutableStateOf(false) }
                val active = selectedCity == index
                Box(Modifier.focusRequester(if (index == 0) firstFocus else cityRequesters[index])
                     .focusProperties {
                        up = if (navAttached) navFocus else FocusRequester.Default
                        if (index == 0) left = FocusRequester.Cancel
                        if (index == cities.lastIndex) right = FocusRequester.Cancel
                    }
                    .onFocusChanged {
                        focused = it.isFocused
                        if (it.isFocused) { onSelectCity(index); onFocused("weather_city_" + index) }
                    }
                    .focusGlowSmall(glowBitmap, focused).matteGlassBackground(cityShape, useBackdrop = false)
                    .background(if (active) TextColors.MENU_ACTIVE.copy(alpha = 0.16f) else Color.Transparent)
                    .border(1.dp, GlassStyle.panelBorder, cityShape)
                    .combinedClickable(onClick = { if (error) onRetry() else onSelectCity(index) }, onLongClick = onRetry)
                    .focusable().padding(horizontal = 14.dp, vertical = 10.dp).testTag("weather_city_" + index),
                    contentAlignment = Alignment.Center) {
                    Text(city, color = if (active) TextColors.MENU_ACTIVE else TextColors.MENU_INACTIVE,
                        fontSize = 18.sp, fontWeight = if (active || focused) FontWeight.SemiBold else FontWeight.Medium)
                }
            }
        }
        Spacer(Modifier.height(14.dp))
        if (!error && days.isNotEmpty()) {
            Text(appString(R.string.weather_now, en) + ": " + formatLocalizedNumber(current, en) + "°  " + weatherGlyph(currentCode),
                color = TextColors.PRIMARY, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
        }
        Spacer(Modifier.height(24.dp))
        if (error) {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(appString(R.string.weather_unavailable, en), color = TextColors.SECONDARY, fontSize = 16.sp)
                AccountAction(appString(R.string.retry, en), onRetry, remember { FocusRequester() },
                    "weather_retry", glowBitmap, { onFocused("weather_retry") })
            }
        } else if (days.isEmpty()) {
            Text(appString(R.string.weather_loading, en), color = TextColors.SECONDARY, fontSize = 16.sp)
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                days.forEach { day ->
                    Column(Modifier.width(150.dp).height(142.dp).clip(cardShape)
                        .matteGlassBackground(cardShape, useBackdrop = false).border(1.dp, GlassStyle.panelBorder, cardShape)
                        .padding(14.dp), verticalArrangement = Arrangement.SpaceBetween) {
                        Text(formatWeatherDate(day.date, en), color = TextColors.SECONDARY, fontSize = 13.sp)
                        Text(weatherGlyph(day.code), color = TextColors.ICON, fontSize = 28.sp)
                        Text(formatLocalizedNumber(day.max, en) + "° / " + formatLocalizedNumber(day.min, en) + "°", color = TextColors.PRIMARY, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        Spacer(Modifier.height(12.dp))
        Text(appString(R.string.weather_provider, en), color = TextColors.HINT, fontSize = 12.sp)
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun AccountScreen(en: Boolean, guestName: String, isLoggedIn: Boolean, booking: GuestBooking, firstFocus: FocusRequester,
    actionFocusRequester: FocusRequester, navFocus: FocusRequester, navAttached: Boolean, glowBitmap: ImageBitmap, onFocused: (String)->Unit,
    onLanguage: (String)->Unit, onLogin: ()->Unit, onLogout: ()->Unit) {
    val englishFocus = remember { FocusRequester() }
    val signedOut = !isLoggedIn
    val shape = remember { RoundedCornerShape(18.dp) }
    val displayName = if (signedOut) appString(R.string.guest_default, en) else guestName
    Column(Modifier.fillMaxSize().padding(top = 34.dp) .focusProperties { up = if (navAttached) navFocus else FocusRequester.Default }.focusRestorer { firstFocus }.focusGroup()) {
        Text(appString(R.string.guest_account, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
        Spacer(Modifier.height(20.dp))
        Column(Modifier.width(520.dp).matteGlassBackground(shape, useBackdrop = false)
            .border(1.dp, GlassStyle.panelBorder, shape).padding(22.dp)) {
            Text(appString(R.string.welcome_guest, en).format(displayName),
                color = TextColors.PRIMARY, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(8.dp))
            Text(appString(R.string.booking_number, en) + ": " + booking.number, color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.booking_dates, en) + ": " + formatBookingDate(booking.checkIn, en) + " — " + formatBookingDate(booking.checkOut, en), color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.booking_apartment, en) + ": " + (if (en) booking.apartmentEn else booking.apartmentRu), color = TextColors.SECONDARY, fontSize = 14.sp)
            Spacer(Modifier.height(20.dp))
            Text(appString(R.string.language, en), color = TextColors.PRIMARY, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                AccountAction(appString(R.string.language_ru, en), { onLanguage("ru") }, firstFocus, "account_language_ru", glowBitmap, { onFocused("account_language_ru") })
                AccountAction(appString(R.string.language_en, en), { onLanguage("en") }, englishFocus, "account_language_en", glowBitmap, { onFocused("account_language_en") })
            }
            Spacer(Modifier.height(16.dp))
            AccountAction(if (signedOut) appString(R.string.sign_in, en) else appString(R.string.sign_out, en),
                { if (signedOut) onLogin() else onLogout() }, actionFocusRequester, "account_sign_out", glowBitmap,
                { onFocused("account_sign_out") })
        }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun AccountInfoRow(text: String, tag: String, focusRequester: FocusRequester?, navFocus: FocusRequester?,
    glowBitmap: ImageBitmap, onFocused: ()->Unit, primary: Boolean = false) {
    var focused by remember { mutableStateOf(false) }
    Text(text, Modifier.fillMaxWidth()
        .then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier)
        .then(if (navFocus != null) Modifier.focusProperties { up = navFocus } else Modifier)
        .onFocusChanged { focused = it.isFocused; if (it.isFocused) onFocused() }
        .padding(vertical = 5.dp).testTag(tag),
        color = if (primary) TextColors.PRIMARY else TextColors.SECONDARY,
        fontSize = if (primary) 22.sp else 14.sp,
        fontWeight = if (primary) FontWeight.SemiBold else FontWeight.Normal)
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun LoginScreen(en: Boolean, firstFocus: FocusRequester, presets: List<String>, glowBitmap: ImageBitmap,
    onFocused: (String)->Unit, onSubmit: (String)->Unit) {
    val requesters = remember(presets) { List(presets.size) { FocusRequester() } }
    Column(Modifier.fillMaxSize().padding(start = 20.dp, top = 54.dp)
        .focusRestorer { if (presets.isNotEmpty()) firstFocus else FocusRequester.Default }.focusGroup(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(appString(R.string.guest_login, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold, fontFamily = LocalManropeFont.current)
        Text(appString(R.string.choose_guest, en), color = TextColors.SECONDARY, fontSize = 16.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            presets.forEachIndexed { index, preset ->
                AccountAction(preset, { onSubmit(preset) }, if (index == 0) firstFocus else requesters[index],
                    "login_preset_" + index, glowBitmap, { onFocused("login_preset_" + index) })
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun AccountAction(label: String, onClick: ()->Unit, focusRequester: FocusRequester, tag: String,
    glowBitmap: ImageBitmap, onFocused: ()->Unit, captureFocus: Boolean = false) {
    var focused by remember { mutableStateOf(false) }
    val shape = remember { RoundedCornerShape(12.dp) }
    Box(Modifier.padding(top = 8.dp).focusRequester(focusRequester)
        .onFocusChanged {
            focused = it.isFocused
            if (it.isFocused) { onFocused(); if (captureFocus) focusRequester.captureFocus() }
            else if (captureFocus) focusRequester.freeFocus()
        }
        .focusGlowSmall(glowBitmap, focused).matteGlassBackground(shape, useBackdrop = false)
        .border(1.dp, GlassStyle.panelBorder, shape)
        .onPreviewKeyEvent { event ->
            if (captureFocus && event.type == KeyEventType.KeyDown &&
                event.key in listOf(Key.DirectionLeft, Key.DirectionRight, Key.DirectionUp, Key.DirectionDown)) {
                focusRequester.freeFocus()
            }
            false
        }
        .combinedClickable(onClick = onClick, onLongClick = onClick).focusable()
        .padding(horizontal = 16.dp, vertical = 10.dp).testTag(tag)) {
        Text(label, color = TextColors.PRIMARY, fontSize = 14.sp, fontWeight = FontWeight.Medium)
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun LogoutDialog(en: Boolean, glowBitmap: ImageBitmap, onDismiss: ()->Unit, onFocused: (String)->Unit, onConfirm: ()->Unit) {
    val yes = remember { FocusRequester() }
    val no = remember { FocusRequester() }
    LaunchedEffect(Unit) { withFrameNanos { }; requestFocusSafely(no); runCatching { no.captureFocus() } }
    Dialog(onDismissRequest = onDismiss) {
        Column(Modifier.width(420.dp).clip(RoundedCornerShape(18.dp))
            .matteGlassBackground(RoundedCornerShape(18.dp), useBackdrop = false).border(1.dp, GlassStyle.panelBorder, RoundedCornerShape(18.dp))
            .padding(24.dp).focusRestorer { no }.focusGroup().testTag("logout_dialog"),
            verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Text(appString(R.string.logout_confirm, en),
                color = TextColors.PRIMARY, fontSize = 20.sp, fontWeight = FontWeight.SemiBold, fontFamily = LocalManropeFont.current)
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                AccountAction(appString(R.string.logout_yes, en), onConfirm, yes, "logout_yes", glowBitmap, { onFocused("logout_yes") }, true)
                AccountAction(appString(R.string.logout_no, en), onDismiss, no, "logout_no", glowBitmap, { onFocused("logout_no") }, true)
            }
        }
    }
}
private fun tvImageRequest(
    context: android.content.Context,
    drawableId: Int,
    widthPx: Int,
    heightPx: Int,
    bitmapConfig: Bitmap.Config = Bitmap.Config.ARGB_8888,
    memoryCacheEnabled: Boolean = true,
    diskCacheEnabled: Boolean = true
): ImageRequest = ImageRequest.Builder(context)
    .data(drawableId)
    .size(widthPx.coerceAtLeast(1), heightPx.coerceAtLeast(1))
    .bitmapConfig(bitmapConfig)
    .memoryCachePolicy(if (memoryCacheEnabled) CachePolicy.ENABLED else CachePolicy.DISABLED)
    .diskCachePolicy(if (diskCacheEnabled) CachePolicy.ENABLED else CachePolicy.DISABLED)
    .crossfade(false)
    .build()

private suspend fun loadWeather(lat: Double, lon: Double): WeatherPayload = withContext(Dispatchers.IO) {
    val url = URL("https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=5&timezone=auto")
    val connection = (url.openConnection() as HttpURLConnection).apply { connectTimeout=8000; readTimeout=8000; requestMethod="GET" }
    try {
        val json = JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        val current = json.getJSONObject("current")
        val currentTemp = current.getDouble("temperature_2m").toInt()
        val currentCode = current.getInt("weather_code")
        val daily = json.getJSONObject("daily")
        val dates = daily.getJSONArray("time")
        val highs = daily.getJSONArray("temperature_2m_max")
        val lows = daily.getJSONArray("temperature_2m_min")
        val codes = daily.getJSONArray("weather_code")
        WeatherPayload(currentTemp, currentCode, (0 until dates.length()).map { i ->
            WeatherDay(dates.getString(i),
                highs.getDouble(i).toInt(),lows.getDouble(i).toInt(),codes.getInt(i))
        })
    } finally { connection.disconnect() }
}
private fun loadGuestBooking(context: android.content.Context, english: Boolean): GuestBooking = runCatching {
    val root = JSONObject(context.assets.open("guest_demo.json").bufferedReader().use { it.readText() })
    val booking = root.getJSONObject("booking")
    GuestBooking(
        booking.optString("number", "—"),
        booking.optString("checkIn", "—"),
        booking.optString("checkOut", "—"),
        booking.optString("apartmentRu", localizedString(context, R.string.no_active_booking, "ru")),
        booking.optString("apartmentEn", localizedString(context, R.string.no_active_booking, "en"))
    )
}.getOrElse { GuestBooking("—", "—", "—", localizedString(context, R.string.no_active_booking, "ru"), localizedString(context, R.string.no_active_booking, "en")) }

private fun loadGuestPresets(context: android.content.Context, english: Boolean): List<String> = if (BuildConfig.DEBUG) {
    listOf(localizedString(context, R.string.debug_guest_login, if (english) "en" else "ru"))
} else runCatching {
    val json = JSONObject(context.assets.open("guest_demo.json").bufferedReader().use { it.readText() })
    val key = if (english) "presetsEn" else "presetsRu"
    val values = json.getJSONArray(key)
    (0 until values.length()).map { values.getString(it) }
}.getOrElse { listOf(localizedString(context, R.string.guest_default, if (english) "en" else "ru"), localizedString(context, R.string.guest_fallback_2, if (english) "en" else "ru"), localizedString(context, R.string.guest_fallback_3, if (english) "en" else "ru")) }

private fun loadServices(context: android.content.Context): List<ServiceItem> = runCatching {
    val array = JSONArray(context.assets.open("services.json").bufferedReader().use { it.readText() })
    (0 until array.length()).map { i ->
        val item = array.getJSONObject(i)
        ServiceItem(
            item.getString("title_ru"),
            item.optString("title_en").ifBlank { android.util.Log.w("BookingHome", "Missing title_en for service $i"); item.getString("title_ru") },
            item.getString("description_ru"),
            item.optString("description_en").ifBlank { android.util.Log.w("BookingHome", "Missing description_en for service $i"); item.getString("description_ru") },
            item.optString("icon", "✧")
        )
    }
}.getOrElse { fallbackServiceItems }
private fun loadApartments(context: android.content.Context): List<Apartment> = runCatching {
    val array = JSONArray(context.assets.open("apartments.json").bufferedReader().use { it.readText() })
    (0 until array.length()).map { i ->
        val item = array.getJSONObject(i)
        val id = item.getString("id")
        val photos = item.optJSONArray("photos")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList()
        val image = apartmentPhotoResource(photos.firstOrNull())
        val amenitiesRu = item.optJSONArray("amenities_ru")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList()
        val amenitiesEn = item.optJSONArray("amenities_en")?.let { a -> (0 until a.length()).map { a.getString(it) } }
            ?: run { android.util.Log.w("BookingHome", "Missing amenities_en for apartment $id"); amenitiesRu }
        Apartment(
            id,
            item.getString("title_ru"),
            item.optString("title_en").ifBlank { android.util.Log.w("BookingHome", "Missing title_en for apartment $id"); item.getString("title_ru") },
            item.optString("city"),
            item.getInt("price"),
            item.getDouble("rating"),
            photos,
            item.optString("description_ru"),
            item.optString("description_en").ifBlank { android.util.Log.w("BookingHome", "Missing description_en for apartment $id"); item.optString("description_ru") },
            amenitiesRu,
            amenitiesEn,
            item.optString("address_ru"),
            item.optString("address_en").ifBlank { android.util.Log.w("BookingHome", "Missing address_en for apartment $id"); item.optString("address_ru") },
            image
        )
    }.ifEmpty { fallbackApartments }
}.getOrElse { fallbackApartments }
private fun Apartment.galleryImage(index: Int): Int =
    apartmentPhotoResource(photos.getOrNull(index.coerceAtLeast(0) % photos.size.coerceAtLeast(1)))

private fun apartmentPhotoResource(fileName: String?): Int = when(fileName) {
    "apartment_1_main.jpg" -> R.drawable.apartment_1_main
    "apartment_1_interior.jpg" -> R.drawable.apartment_1_interior
    "apartment_2_main.jpg" -> R.drawable.apartment_2_main
    "apartment_2_interior.jpg" -> R.drawable.apartment_2_interior
    "apartment_3_main.jpg" -> R.drawable.apartment_3_main
    "apartment_3_interior.jpg" -> R.drawable.apartment_3_interior
    "apartment_4_main.jpg" -> R.drawable.apartment_4_main
    "apartment_4_interior.jpg" -> R.drawable.apartment_4_interior
    else -> R.drawable.apartment_1_main
}
private fun weatherGlyph(code:Int) = when(code) {0->"☀";1,2->"🌤";3->"☁";45,48->"≋";51,53,55,61,63,65,80,81,82->"☂";71,73,75,85,86->"❄";95,96,99->"⚡";else->"☁"}

private fun formatWeatherDate(isoDate: String, english: Boolean): String = runCatching {
    LocalDate.parse(isoDate).format(DateTimeFormatter.ofPattern("EEE, d MMM", if (english) Locale.ENGLISH else Locale("ru")))
}.getOrDefault(isoDate)

private fun formatBookingDate(value: String, english: Boolean): String = runCatching {
    LocalDate.parse(value).format(DateTimeFormatter.ofPattern("d MMM yyyy", if (english) Locale.ENGLISH else Locale("ru")))
}.getOrDefault(value)

private fun formatLocalizedNumber(value: Int, english: Boolean): String =
    NumberFormat.getIntegerInstance(if (english) Locale.ENGLISH else Locale("ru")).format(value)
