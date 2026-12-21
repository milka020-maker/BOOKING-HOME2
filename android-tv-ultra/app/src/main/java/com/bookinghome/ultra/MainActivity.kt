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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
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
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.input.key.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onGloballyPositioned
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
import java.util.concurrent.atomic.AtomicBoolean
import com.bookinghome.ultra.ui.theme.*
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

private val ComponentActivity.dataStore by preferencesDataStore(name = "booking_home_guest")
private val LANGUAGE = stringPreferencesKey("language")
private val GUEST_NAME = stringPreferencesKey("guest_name")
private val crashHandlerInstalled = AtomicBoolean(false)
private val SafeBackground = Color(0xFF0B1220)
private val LocalTvKeyObserver = staticCompositionLocalOf<(KeyEvent) -> Unit> { {} }
private object GlassBackdropCache { @Volatile var bitmap: ImageBitmap? = null }
@Immutable
private data class Apartment(
    val id: String, val titleRu: String, val titleEn: String, val city: String, val price: Int,
    val rating: Double, val photos: List<String>, val descriptionRu: String, val descriptionEn: String,
    val amenities: List<String>, val address: String, val imageId: Int
)
private data class ServiceItem(val titleRu: String, val titleEn: String, val subtitleRu: String, val subtitleEn: String, val icon: String)
@Immutable
private data class GuestBooking(val number: String, val checkIn: String, val checkOut: String, val apartmentRu: String, val apartmentEn: String)
private data class WeatherDay(val date: String, val min: Int, val max: Int, val code: Int)
private data class WeatherPayload(val current: Int, val currentCode: Int, val days: List<WeatherDay>)
private enum class Screen { WELCOME, HOME, DETAILS, SERVICES, WEATHER, ACCOUNT, LOGIN }

private val fallbackApartments = listOf(
    Apartment("registan-penthouse","Резиденция Регистан Пентхаус","Registan Residence Penthouse","Самарканд",150,4.9, emptyList(),"Просторные апартаменты с панорамным видом на исторический Самарканд.","Spacious apartment with panoramic views of historic Samarkand.", listOf("Wi-Fi","Кондиционер","Кухня","Парковка"),"Самарканд, центр",R.drawable.apartment_1_main),
    Apartment("bukhara-boutique-loft","Бухара Бутик Лофт","Bukhara Boutique Loft","Бухара",120,4.9, emptyList(),"Уютный лофт в атмосфере старой Бухары.","A comfortable loft in the atmosphere of old Bukhara.",listOf("Wi-Fi","Кондиционер","Кухня"),"Бухара, старый город",R.drawable.apartment_2_main),
    Apartment("tashkent-sky-villa","Ташкент Скай Вилла","Tashkent Sky Villa","Ташкент",210,4.9, emptyList(),"Современная вилла с просторной гостиной.","Modern villa with a spacious living room.",listOf("Wi-Fi","Кондиционер","Кухня","Парковка"),"Ташкент",R.drawable.apartment_3_main),
    Apartment("samarkand-panorama","Самарканд Панорама","Samarkand Panorama","Самарканд",140,4.9, emptyList(),"Светлые апартаменты с видом на город.","Bright apartment overlooking the city.",listOf("Wi-Fi","Кондиционер","Кухня"),"Самарканд",R.drawable.apartment_4_main),
    Apartment("khiva-courtyard","Хива Дворик","Khiva Courtyard","Хива",115,4.8, emptyList(),"Тихий дворик в исторической части Хивы.","A quiet courtyard in historic Khiva.",listOf("Wi-Fi","Кондиционер"),"Хива",R.drawable.apartment_1_main),
    Apartment("silk-road-residence","Шёлковый Путь Резиденция","Silk Road Residence","Бухара",175,4.9, emptyList(),"Элегантная резиденция для спокойного отдыха.","An elegant residence for a relaxing stay.",listOf("Wi-Fi","Кухня","Парковка"),"Бухара",R.drawable.apartment_2_main),
    Apartment("old-city-suite","Старый город Сьют","Old City Suite","Хива",105,4.8, emptyList(),"Камерные апартаменты рядом с достопримечательностями.","An intimate apartment near local sights.",listOf("Wi-Fi","Кондиционер"),"Хива",R.drawable.apartment_3_main),
    Apartment("blue-dome-apartment","Апартаменты Голубой Купол","Blue Dome Apartment","Самарканд",160,4.9, emptyList(),"Комфортное пространство в центре города.","A comfortable space in the city centre.",listOf("Wi-Fi","Кухня","Кондиционер"),"Самарканд",R.drawable.apartment_4_main),
    Apartment("tashkent-garden","Ташкент Гарден Резиденция","Tashkent Garden Residence","Ташкент",190,4.9, emptyList(),"Приватная резиденция с зелёной зоной.","A private residence with a garden area.",listOf("Wi-Fi","Кухня","Парковка"),"Ташкент",R.drawable.apartment_1_main),
    Apartment("bukhara-courtyard-suite","Бухарский Дворик Сьют","Bukhara Courtyard Suite","Бухара",130,4.8, emptyList(),"Традиционная атмосфера и современный комфорт.","Traditional atmosphere with modern comfort.",listOf("Wi-Fi","Кондиционер","Кухня"),"Бухара",R.drawable.apartment_2_main)
)
private val fallbackServiceItems = listOf(
    ServiceItem("Трансфер","Transfer","Встреча в аэропорту, на вокзале и поездки по городу","Airport, station pickup and city rides","↗"),
    ServiceItem("Экскурсии","Tours","Индивидуальные экскурсии с гидом","Private guided tours","✧"),
    ServiceItem("Еда и продукты","Food & groceries","Заказ продуктов и готовой еды","Groceries and ready-made meals","＋"),
    ServiceItem("Уборка","Cleaning","Дополнительная уборка апартаментов","Additional apartment cleaning","⌂")
)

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
                    var guestName by rememberSaveable { mutableStateOf("Гость") }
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
                                guestName = prefs[GUEST_NAME] ?: if (prefs[LANGUAGE] == "en") "Guest" else "Гость"
                            }
                        }
                        UltraApp(
                            language = language,
                            guestName = guestName,
                            onLanguage = { value -> scope.launch { dataStore.edit { it[LANGUAGE] = value } } },
                            onGuestName = { value -> scope.launch { dataStore.edit { prefs ->
                                if (value == "Гость" || value == "Guest") prefs.remove(GUEST_NAME) else prefs[GUEST_NAME] = value
                            } } },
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
    LaunchedEffect(Unit) { runCatching { focusRequester.requestFocus() } }
    Box(
        Modifier.fillMaxSize()
            .background(Brush.verticalGradient(listOf(SafeBackground, SafeBackground)))
            .focusRequester(focusRequester)
            .focusable()
            .onPreviewKeyEvent { event ->
                if (event.type == KeyEventType.KeyUp &&
                    (event.key == Key.DirectionCenter || event.key == Key.Enter)
                ) {
                    onDismiss()
                    true
                } else false
            }
            .padding(48.dp)
    ) {
        Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(appString(R.string.crash_title, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold)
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

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun UltraApp(language: String, guestName: String, onLanguage: (String)->Unit, onGuestName: (String)->Unit, onExit: ()->Unit) {
    val en = language == "en"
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

    var lastKeyCode by remember { mutableIntStateOf(-1) }
    var lastKeyAction by remember { mutableStateOf("—") }
    var lastRepeatCount by remember { mutableIntStateOf(0) }
    var rapidDpadRepeat by remember { mutableStateOf(false) }
    var repeatGeneration by remember { mutableIntStateOf(0) }
    var lastDpadRepeatAt by remember { mutableLongStateOf(0L) }
    var debugFps by remember { mutableIntStateOf(0) }
    var focusedTag by remember { mutableStateOf("—") }
    var homeContentFocused by remember { mutableStateOf(false) }
    var sectionContentFocused by remember { mutableStateOf(false) }

    var weather by remember { mutableStateOf<List<WeatherDay>>(emptyList()) }
    var weatherNow by remember { mutableIntStateOf(0) }
    var weatherCodeNow by remember { mutableIntStateOf(0) }
    var weatherError by remember { mutableStateOf(false) }
    val weatherCache = remember { mutableStateMapOf<Int, Pair<Long, WeatherPayload>>() }

    val navRequesters = remember { List(4) { FocusRequester() } }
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
    val apartments = remember(context) { loadApartments(context) }
    val serviceCatalog = remember(context) { loadServices(context) }
    val guestPresets = remember(context, en) { loadGuestPresets(context, en) }
    val guestBooking = remember(context) { loadGuestBooking(context) }
    val cardRequesters = remember(apartments, firstCardRequester) { List(apartments.size) { index -> if (index == 0) firstCardRequester else FocusRequester() } }
    val safeSelectedIndex = selectedIndex.coerceIn(0, apartments.lastIndex.coerceAtLeast(0))
    val current = apartments.getOrElse(safeSelectedIndex) { fallbackApartments.first() }
    val glowBitmap = rememberCardGlowBitmap()

    val activeNavIndex = when (screen) {
        Screen.SERVICES -> 1
        Screen.WEATHER -> 2
        Screen.ACCOUNT, Screen.LOGIN -> 3
        else -> 0
    }
    val activeNavRequester = navRequesters[activeNavIndex]
    val contentFirstRequester = when (screen) {
        Screen.HOME -> cardRequesters.getOrNull(safeSelectedIndex) ?: firstCardRequester
        Screen.SERVICES -> serviceFirstRequester
        Screen.WEATHER -> weatherFirstRequester
        Screen.ACCOUNT -> accountFirstRequester
        Screen.LOGIN -> loginFirstRequester
        else -> firstCardRequester
    }
    val reportFocus: (String, String) -> Unit = { tag, group ->
        focusedTag = tag
        homeContentFocused = group == "home"
        sectionContentFocused = group == "section" || group == "login"
        if (group == "home") {
            showExitHint = false
            lastBackAt = 0L
        }
    }

    val cities = if (en) listOf("Tashkent", "Samarkand", "Bukhara", "Khiva")
        else listOf("Ташкент", "Самарканд", "Бухара", "Хива")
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
            tvImageRequest(context, R.drawable.welcome_screen, 1920, 1080,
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
        withFrameNanos { }
        when (screen) {
            Screen.WELCOME -> Unit
            Screen.HOME -> {
                if (restoreCardOnHome) {
                    listState.scrollToItem(safeSelectedIndex)
                    withFrameNanos { }
                    cardRequesters.getOrNull(safeSelectedIndex)?.requestFocus()
                    restoreCardOnHome = false
                } else {
                    navRequesters[0].requestFocus()
                }
            }
            Screen.DETAILS -> detailFirstRequester.requestFocus()
            Screen.SERVICES -> serviceFirstRequester.requestFocus()
            Screen.WEATHER -> weatherFirstRequester.requestFocus()
            Screen.ACCOUNT -> {
                if (restoreAccountAction) { accountActionRequester.requestFocus(); restoreAccountAction = false }
                else accountFirstRequester.requestFocus()
            }
            Screen.LOGIN -> loginFirstRequester.requestFocus()
        }
    }

    LaunchedEffect(BuildConfig.DEBUG) {
        if (BuildConfig.DEBUG) {
            var frames = 0
            var started = 0L
            while (true) {
                androidx.compose.runtime.withFrameNanos { }
                frames++
                val now = SystemClock.elapsedRealtime()
                if (started == 0L) started = now
                if (now - started >= 1000L) {
                    debugFps = frames
                    frames = 0
                    started = now
                }
            }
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
        lastKeyCode = android.view.KeyEvent.KEYCODE_BACK
        lastKeyAction = "DOWN"
        lastRepeatCount = 0
        when {
            showLogoutDialog -> { showLogoutDialog = false; scope.launch { withFrameNanos { }; accountActionRequester.requestFocus() } }
            screen == Screen.DETAILS -> {
                restoreCardOnHome = true
                screen = Screen.HOME
            }
            screen == Screen.LOGIN -> { restoreAccountAction = true; screen = Screen.ACCOUNT }
            screen == Screen.HOME && homeContentFocused -> {
                showExitHint = false
                lastBackAt = 0L
                navRequesters[0].requestFocus()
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
                if (sectionContentFocused) activeNavRequester.requestFocus() else screen = Screen.HOME
            }
        }
    }

    val keyObserver: (KeyEvent) -> Unit = { event ->
        lastKeyCode = event.nativeKeyEvent.keyCode
        lastKeyAction = if (event.type == KeyEventType.KeyDown) "DOWN" else "UP"
        lastRepeatCount = event.nativeKeyEvent.repeatCount
        if (event.type == KeyEventType.KeyDown && event.nativeKeyEvent.repeatCount > 0 &&
            (event.key == Key.DirectionLeft || event.key == Key.DirectionRight)) {
            val now = SystemClock.elapsedRealtime()
            val repeatInterval = if (lastDpadRepeatAt == 0L) Long.MAX_VALUE else now - lastDpadRepeatAt
            lastDpadRepeatAt = now
            repeatGeneration++
            val generation = repeatGeneration
            rapidDpadRepeat = repeatInterval < 120L
            scope.launch {
                delay(180)
                if (generation == repeatGeneration) {
                    rapidDpadRepeat = false
                    lastDpadRepeatAt = 0L
                }
            }
        }
    }
    CompositionLocalProvider(LocalTvKeyObserver provides keyObserver) {
      MaterialTheme(typography = appTypography) {
        BoxWithConstraints(Modifier.fillMaxSize().background(SafeBackground)) {
            val density = LocalDensity.current
            val verticalShade = remember(maxHeight, density) {
                with(density) {
                    Brush.verticalGradient(
                        listOf(Navy.copy(GlassStyle.backgroundBottomAlpha), Color.Transparent),
                        startY = maxHeight.toPx(), endY = 0f
                    )
                }
            }
            val horizontalShade = remember {
                Brush.horizontalGradient(listOf(Navy.copy(GlassStyle.backgroundLeftAlpha), Color.Transparent))
            }
            if (screen != Screen.WELCOME) {
                AsyncImage(model = mainBackgroundRequest, contentDescription = null,
                    modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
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
                                    style = androidx.compose.ui.graphics.drawscope.Stroke(width = 1.8.dp.toPx()))
                            }
                            Text("Booking Home", color = TextColors.PRIMARY, fontSize = 20.sp,
                                fontWeight = FontWeight.SemiBold, maxLines = 1)
                        }
                        Spacer(Modifier.width(94.dp))
                        FrostedGlassPanel(Modifier.width(640.dp).height(46.dp), RoundedCornerShape(23.dp)) {
                            val labels = listOf(
                                appString(R.string.nav_home, en), appString(R.string.nav_services, en),
                                appString(R.string.nav_weather, en), appString(R.string.nav_account, en)
                            )
                            Row(
                                Modifier.fillMaxSize().padding(horizontal = 14.dp)
                                    .focusProperties { enter = { activeNavRequester } }
                                    .focusRestorer { activeNavRequester }.focusGroup(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                labels.forEachIndexed { index, label ->
                                    var focused by remember { mutableStateOf(false) }
                                    val active = index == activeNavIndex
                                    val destination = when (index) {
                                        1 -> Screen.SERVICES
                                        2 -> Screen.WEATHER
                                        3 -> Screen.ACCOUNT
                                        else -> Screen.HOME
                                    }
                                    Box(
                                        Modifier.weight(1f).fillMaxHeight()
                                            .focusRequester(navRequesters[index])
                                            .focusProperties {
                                                down = contentFirstRequester
                                                if (index == 0) left = FocusRequester.Cancel
                                                if (index == labels.lastIndex) right = FocusRequester.Cancel
                                            }
                                            .onFocusChanged {
                                                focused = it.isFocused
                                                if (it.isFocused) reportFocus("nav_$index", "menu")
                                            }
                                            .focusGlowSmall(glowBitmap, focused)
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(if (focused) Color(0xFFFFFFFF).copy(alpha = 0.16f) else if (active) GlassStyle.GLOW_COLOR.copy(alpha = 0.14f) else Color.Transparent)
                                            .combinedClickable(
                                                onClick = {
                                                    if (screen == destination) contentFirstRequester.requestFocus()
                                                    else screen = destination
                                                },
                                                onLongClick = { if (screen != destination) screen = destination }
                                            )
                                            .focusable().testTag("nav_$index"),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(label,
                                            color = if (active) TextColors.MENU_ACTIVE else TextColors.MENU_INACTIVE,
                                            fontSize = 14.sp,
                                            fontWeight = if (active || focused) FontWeight.SemiBold else FontWeight.Medium,
                                            maxLines = 1)
                                    }
                                }
                            }
                        }
                    }
                }

                when (screen) {
                    Screen.WELCOME -> WelcomeScreen(en, welcomeRequest, glowBitmap, onLanguage, onFocused = { focusedTag = it }) { screen = Screen.HOME }
                    Screen.HOME -> HomeScreen(
                        en, apartments, apartmentImageRequests, listState, cardRequesters,
                        firstCardRequester, navRequesters[0], glowBitmap, rapidDpadRepeat,
                        onSelected = { selectedIndex = it },
                        onFocused = { reportFocus(it, "home") },
                        onOpen = { index -> selectedIndex = index; photoIndex = 0; screen = Screen.DETAILS }
                    )
                    Screen.DETAILS -> DetailScreen(
                        en, current, photoIndex, detailFirstRequester, glowBitmap,
                        onFocused = { focusedTag = it },
                        next = { photoIndex = (photoIndex + 1) % current.photos.size.coerceAtLeast(1) },
                        previous = { photoIndex = (photoIndex - 1 + current.photos.size.coerceAtLeast(1)) % current.photos.size.coerceAtLeast(1) }
                    )
                    Screen.SERVICES -> ServicesScreen(
                        en, serviceCatalog, orderedServices, serviceFirstRequester, navRequesters[1], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onToggle = { index ->
                            val key = serviceCatalog.getOrNull(index)?.titleRu
                            if (key != null) orderedServices = if (key in orderedServices) orderedServices - key else orderedServices + key
                        }
                    )
                    Screen.WEATHER -> WeatherScreen(
                        en, cities, cityIndex, weatherNow, weatherCodeNow, weather, weatherError,
                        weatherFirstRequester, navRequesters[2], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onSelectCity = { cityIndex = it },
                        onRetry = { weatherCache.remove(cityIndex); weatherRetryToken++ }
                    )
                    Screen.ACCOUNT -> AccountScreen(
                        en, guestName, guestBooking, accountFirstRequester, accountActionRequester, navRequesters[3], glowBitmap,
                        onFocused = { reportFocus(it, "section") },
                        onLanguage = onLanguage,
                        onLogin = { screen = Screen.LOGIN },
                        onLogout = { showLogoutDialog = true }
                    )
                    Screen.LOGIN -> LoginScreen(
                        en, loginFirstRequester, guestPresets, glowBitmap,
                        onFocused = { reportFocus(it, "login") },
                        onSubmit = { onGuestName(it); restoreAccountAction = true; screen = Screen.ACCOUNT }
                    )
                }
            }

            if (showExitHint && (screen == Screen.HOME || screen == Screen.WELCOME)) {
                Text(if (en) "Press BACK again to exit" else "Нажмите ещё раз для выхода",
                    Modifier.align(Alignment.BottomCenter).padding(bottom = 24.dp)
                        .background(GlassStyle.panelFill, RoundedCornerShape(10.dp))
                        .padding(horizontal = 16.dp, vertical = 9.dp),
                    color = TextColors.HINT, fontSize = 14.sp)
            }
            if (BuildConfig.DEBUG) {
                Text(
                    "FOCUS=$focusedTag  KEY=$lastKeyCode/$lastKeyAction  REP=$lastRepeatCount  FPS=$debugFps",
                    Modifier.align(Alignment.BottomEnd).padding(end = 24.dp, bottom = 24.dp)
                        .background(Color.Black.copy(alpha = 0.55f), RoundedCornerShape(5.dp))
                        .padding(horizontal = 8.dp, vertical = 4.dp).testTag("debug_focus_indicator"),
                    color = TextColors.HINT, fontSize = 9.sp, maxLines = 1
                )
            }
        }
      }
    }

    if (showLogoutDialog) {
      CompositionLocalProvider(LocalTvKeyObserver provides keyObserver) {
        LogoutDialog(
            en, glowBitmap,
            onDismiss = { showLogoutDialog = false; scope.launch { withFrameNanos { }; accountActionRequester.requestFocus() } },
            onFocused = { focusedTag = it },
            onConfirm = {
                showLogoutDialog = false
                onGuestName(if (en) "Guest" else "Гость")
                restoreAccountAction = true
                screen = Screen.LOGIN
            }
        )
      }
    }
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
private fun FrostedGlassPanel(
    modifier: Modifier,
    shape: RoundedCornerShape,
    borderWidth: androidx.compose.ui.unit.Dp = GlassStyle.borderWidth,
    borderColor: Color = GlassStyle.border,
    drawBorder: Boolean = true,
    drawTopHighlight: Boolean = true,
    content: @Composable BoxScope.() -> Unit
) {

    val context = LocalContext.current
    val view = LocalView.current
    val backdrop = remember(context) {
        runCatching {
            GlassBackdropCache.bitmap ?: BitmapFactory.decodeResource(context.resources, R.drawable.bg_home_blur)
                ?.copy(Bitmap.Config.RGB_565, false)?.asImageBitmap()
                ?.also { GlassBackdropCache.bitmap = it }
        }.getOrNull()
    }
    var panelPosition by remember { mutableStateOf(Offset.Zero) }
    Box(
        modifier = modifier.clip(shape).onGloballyPositioned { panelPosition = it.positionInRoot() }
    ) {
        if (backdrop != null && view.width > 0 && view.height > 0) {
            Box(Modifier.fillMaxSize().drawWithCache {
                onDrawBehind {
                    drawImage(
                        image = backdrop,
                        dstOffset = IntOffset(-panelPosition.x.toInt(), -panelPosition.y.toInt()),
                        dstSize = IntSize(view.width, view.height)
                    )
                }
            })
        }
        Box(Modifier.fillMaxSize().background(Color(0xFF0B1220).copy(alpha = 0.30f)))
        Box(Modifier.fillMaxSize().background(Color(0xFFFFFFFF).copy(alpha = 0.06f)))
        content()
        if (drawTopHighlight) Box(Modifier.fillMaxWidth().height(1.dp).align(Alignment.TopCenter).background(GlassStyle.glassWhite.copy(alpha = 0.25f)))
        if (drawBorder) Box(Modifier.fillMaxSize().border(borderWidth, borderColor, shape))
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun WelcomeScreen(en: Boolean, welcomeRequest: ImageRequest?, glowBitmap: ImageBitmap,
    onLanguage: (String)->Unit, onFocused: (String)->Unit, onContinue: ()->Unit) {
    val continueRequester = remember { FocusRequester() }
    val panelShape = remember { RoundedCornerShape(18.dp) }
    val glassFill = remember { Brush.verticalGradient(listOf(GlassStyle.fillTop, GlassStyle.fillBottom)) }
    LaunchedEffect(Unit) { withFrameNanos { }; continueRequester.requestFocus() }
    Box(Modifier.fillMaxSize().background(SafeBackground)) {
        AsyncImage(model = welcomeRequest,
            contentDescription = if (en) "Booking Home welcome screen" else "Стартовая страница Booking Home",
            modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        Box(Modifier.align(Alignment.BottomCenter).padding(bottom = 28.dp).clip(panelShape)
            .background(glassFill).border(GlassStyle.borderWidth, GlassStyle.border, panelShape)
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
        val w = with(density) { 298.dp.roundToPx() }
        val h = with(density) { 192.dp.roundToPx() }
        val inset = with(density) { 28.dp.roundToPx() }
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
    cardRequesters: List<FocusRequester>, firstFocus: FocusRequester, navFocus: FocusRequester,
    glowBitmap: ImageBitmap, rapidDpadRepeat: Boolean, onSelected: (Int)->Unit, onFocused: (String)->Unit, onOpen: (Int)->Unit) {
    val heroWidth = 520.dp
    val last = (apartments.size - 1).coerceAtLeast(0)
    val focusScrollScope = rememberCoroutineScope()
    val heroShape = remember { RoundedCornerShape(20.dp) }
    val cardShape = remember { RoundedCornerShape(16.dp) }
    val chipShape = remember { RoundedCornerShape(10.dp) }
    val detailsShape = remember { RoundedCornerShape(10.dp) }
    val heroOverlay = remember { Brush.verticalGradient(listOf(Navy.copy(GlassStyle.heroOverlayTopAlpha), GlassStyle.heroOverlay)) }
    val cardGlass = remember { Brush.verticalGradient(listOf(GlassStyle.fillTop, GlassStyle.fillBottom)) }
    val ratingBackground = remember { Color.Black.copy(.48f) }
    Column(Modifier.fillMaxSize()) {
        Spacer(Modifier.height(60.dp))
        FrostedGlassPanel(Modifier.width(520.dp).height(170.dp), heroShape) {
            Box(Modifier.fillMaxSize().background(heroOverlay))
            Column(Modifier.align(Alignment.CenterStart).padding(horizontal = 24.dp, vertical = 24.dp),
                verticalArrangement = Arrangement.Center) {
                Text(appString(R.string.hero_title, en), color = TextColors.PRIMARY, fontSize = 36.sp,
                    lineHeight = 42.sp, fontWeight = FontWeight.Bold, maxLines = 2, softWrap = false,
                    overflow = TextOverflow.Visible,
                    onTextLayout = { })
                Spacer(Modifier.height(10.dp))
                Text(appString(R.string.hero_subtitle, en), color = TextColors.SECONDARY, fontSize = 16.sp)
            }
        }
        Spacer(Modifier.height(128.dp))
        LazyRow(
                Modifier.fillMaxWidth().height(256.dp).graphicsLayer(clip = false)
                    .focusRestorer { firstFocus }.focusGroup(),
                state = listState, userScrollEnabled = false,
                horizontalArrangement = Arrangement.spacedBy(15.dp), verticalAlignment = Alignment.CenterVertically,
                contentPadding = PaddingValues(start = 46.dp, end = 46.dp, top = 32.dp, bottom = 32.dp)
            ) {
                itemsIndexed(apartments, key = { index, item -> item.id + "-" + index }) { index, item ->
                    var focused by remember { mutableStateOf(false) }
                    Column(
                        Modifier.width(298.dp).height(192.dp)
                            .focusRequester(cardRequesters[index])
                            .focusProperties {
                                up = navFocus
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
                                        if (rapidDpadRepeat) listState.scrollToItem(index)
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
                                cardShape, drawBorder = false, drawTopHighlight = false) {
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
                                    .background(cardGlass).padding(horizontal = 12.dp, vertical = 5.dp),
                                    verticalArrangement = Arrangement.SpaceBetween) {
                                    Text(if (en) item.titleEn else item.titleRu, color = TextColors.PRIMARY,
                                        fontSize = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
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
                            FrostedGlassPanel(Modifier.width(if (en) 66.dp else 86.dp).height(24.dp)
                                .align(Alignment.CenterHorizontally), detailsShape) {
                                Box(Modifier.fillMaxSize().background(GlassStyle.GLOW_COLOR.copy(alpha = 0.12f)),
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
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun DetailScreen(en: Boolean, apartment: Apartment, photoIndex: Int, firstFocus: FocusRequester,
    glowBitmap: ImageBitmap, onFocused: (String)->Unit, next: ()->Unit, previous: ()->Unit) {
    val context = LocalContext.current
    val panelFocus = remember { FocusRequester() }
    val request = remember(context, apartment, photoIndex) {
        runCatching { tvImageRequest(context, apartment.galleryImage(photoIndex), 1280, 720, bitmapConfig = Bitmap.Config.RGB_565) }.getOrNull()
    }
    val shape = remember { RoundedCornerShape(20.dp) }
    Row(Modifier.fillMaxSize().padding(top = 16.dp).focusRestorer { firstFocus }.focusGroup(),
        horizontalArrangement = Arrangement.spacedBy(24.dp)) {
        var imageFocused by remember { mutableStateOf(false) }
        AsyncImage(model = request, contentDescription = null,
            modifier = Modifier.weight(1.2f).fillMaxHeight(.82f).focusRequester(firstFocus)
                .focusProperties { down = panelFocus }
                .onFocusChanged { imageFocused = it.isFocused; if (it.isFocused) onFocused("details_photo") }
                .focusGlowSmall(glowBitmap, imageFocused).clip(shape)
                .onPreviewKeyEvent { event ->
                    if (event.type == KeyEventType.KeyDown && event.key == Key.DirectionLeft) {
                        previous()
                        true
                    } else if (event.type == KeyEventType.KeyDown && event.key == Key.DirectionRight) {
                        next()
                        true
                    } else false
                }
                .combinedClickable(onClick = next, onLongClick = previous).focusable().testTag("details_photo"),
            contentScale = ContentScale.Crop)
        var panelFocused by remember { mutableStateOf(false) }
        Column(Modifier.weight(1f).fillMaxHeight(.82f).verticalScroll(rememberScrollState()).focusRequester(panelFocus)
            .focusProperties { left = firstFocus; up = firstFocus }
            .onFocusChanged { panelFocused = it.isFocused; if (it.isFocused) onFocused("details_info") }
            .focusGlowSmall(glowBitmap, panelFocused).clip(shape).background(GlassStyle.panelFill)
            .border(1.dp, GlassStyle.panelBorder, shape)
            .combinedClickable(onClick = {}, onLongClick = {}).focusable()
            .padding(24.dp).testTag("details_info")) {
            Text(if (en) apartment.titleEn else apartment.titleRu, color = TextColors.PRIMARY, fontSize = 27.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(10.dp))
            Text("$" + apartment.price.toString() + " / " + appString(R.string.night, en), color = TextColors.PRICE, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
            Text("★ " + apartment.rating, color = TextColors.STAR, fontSize = 15.sp)
            Spacer(Modifier.height(18.dp))
            Text(if (en) apartment.descriptionEn else apartment.descriptionRu, color = TextColors.SECONDARY, fontSize = 16.sp)
            Spacer(Modifier.height(18.dp))
            Text(appString(R.string.amenities, en), color = TextColors.PRIMARY, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            apartment.amenities.forEach { Text("• " + it, color = TextColors.SECONDARY, fontSize = 14.sp) }
            Spacer(Modifier.height(12.dp))
            Text(appString(R.string.address, en) + ": " + apartment.address, color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.photo_counter, en).format(photoIndex + 1, apartment.photos.size.coerceAtLeast(1)), color = TextColors.HINT, fontSize = 12.sp)
            Text(appString(R.string.photo_navigation, en), color = TextColors.HINT, fontSize = 12.sp)
        }
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalComposeUiApi::class)
@Composable
private fun ServicesScreen(en: Boolean, items: List<ServiceItem>, orderedServices: List<String>,
    firstFocus: FocusRequester, navFocus: FocusRequester, glowBitmap: ImageBitmap,
    onFocused: (String)->Unit, onToggle: (Int)->Unit) {
    val focusers = remember(items) { List(items.size) { FocusRequester() } }
    Column(Modifier.fillMaxSize().padding(top = 38.dp)) {
        Text(appString(R.string.extra_services, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(22.dp))
        LazyVerticalGrid(columns = GridCells.Fixed(3),
            modifier = Modifier.fillMaxWidth().height(410.dp).focusRestorer { firstFocus }.focusGroup(),
            horizontalArrangement = Arrangement.spacedBy(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            itemsIndexed(items, key = { index, item -> item.titleRu + "-" + index }) { index, item ->
                var focused by remember { mutableStateOf(false) }
                val ordered = item.titleRu in orderedServices
                Column(Modifier.width(250.dp).height(190.dp)
                    .focusRequester(if (index == 0) firstFocus else focusers[index])
                    .focusProperties {
                        if (index < 3) up = navFocus
                        if (index % 3 == 0) left = FocusRequester.Cancel
                        if (index % 3 == 2 || index == items.lastIndex) right = FocusRequester.Cancel
                    }
                    .onFocusChanged { focused = it.isFocused; if (it.isFocused) onFocused("service_card_" + index) }
                    .focusGlow(glowBitmap, focused).clip(RoundedCornerShape(18.dp))
                    .background(if (ordered) GlassStyle.selectedFill else GlassStyle.panelFill)
                    .border(1.dp, if (ordered) GlassStyle.selected else GlassStyle.selectedBorder, RoundedCornerShape(18.dp))
                    .combinedClickable(onClick = { onToggle(index) }, onLongClick = { onToggle(index) })
                    .focusable().padding(18.dp).testTag("service_card_" + index),
                    verticalArrangement = Arrangement.SpaceBetween) {
                    Text(item.icon, color = TextColors.ICON, fontSize = 32.sp)
                    Column {
                        Text(if (en) item.titleEn else item.titleRu, color = TextColors.PRIMARY, fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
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
    days: List<WeatherDay>, error: Boolean, firstFocus: FocusRequester, navFocus: FocusRequester,
    glowBitmap: ImageBitmap, onFocused: (String)->Unit, onSelectCity: (Int)->Unit, onRetry: ()->Unit) {
    val cityRequesters = remember(cities) { List(cities.size) { FocusRequester() } }
    val cardShape = remember { RoundedCornerShape(16.dp) }
    Column(Modifier.fillMaxSize().padding(top = 34.dp)) {
        Text(appString(R.string.nav_weather, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(14.dp))
        Row(Modifier.focusRestorer { firstFocus }.focusGroup(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            cities.forEachIndexed { index, city ->
                var focused by remember { mutableStateOf(false) }
                val active = selectedCity == index
                Box(Modifier.focusRequester(if (index == 0) firstFocus else cityRequesters[index])
                    .focusProperties {
                        up = navFocus
                        if (index == 0) left = FocusRequester.Cancel
                        if (index == cities.lastIndex) right = FocusRequester.Cancel
                    }
                    .onFocusChanged {
                        focused = it.isFocused
                        if (it.isFocused) { onSelectCity(index); onFocused("weather_city_" + index) }
                    }
                    .focusGlowSmall(glowBitmap, focused).clip(RoundedCornerShape(12.dp))
                    .background(if (active) GlassStyle.selectedFill else GlassStyle.panelFill)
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
            Text(appString(R.string.weather_now, en) + ": " + current + "°  " + weatherGlyph(currentCode),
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
                        .background(GlassStyle.panelFill).border(1.dp, GlassStyle.panelBorder, cardShape)
                        .padding(14.dp), verticalArrangement = Arrangement.SpaceBetween) {
                        Text(day.date, color = TextColors.SECONDARY, fontSize = 13.sp)
                        Text(weatherGlyph(day.code), color = TextColors.ICON, fontSize = 28.sp)
                        Text(day.max.toString() + "° / " + day.min + "°", color = TextColors.PRIMARY, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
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
private fun AccountScreen(en: Boolean, guestName: String, booking: GuestBooking, firstFocus: FocusRequester,
    actionFocusRequester: FocusRequester, navFocus: FocusRequester, glowBitmap: ImageBitmap, onFocused: (String)->Unit,
    onLanguage: (String)->Unit, onLogin: ()->Unit, onLogout: ()->Unit) {
    val englishFocus = remember { FocusRequester() }
    val russianFocus = remember { FocusRequester() }
    val signedOut = guestName == "Гость" || guestName == "Guest"
    val shape = remember { RoundedCornerShape(18.dp) }
    val displayName = if (en && guestName == "Гость") "Guest" else if (!en && guestName == "Guest") "Гость" else guestName
    Column(Modifier.fillMaxSize().padding(top = 34.dp).focusRestorer { firstFocus }.focusGroup()) {
        Text(appString(R.string.guest_account, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(20.dp))
        Column(Modifier.width(520.dp).clip(shape).background(GlassStyle.panelFill)
            .border(1.dp, GlassStyle.panelBorder, shape).padding(22.dp)) {
            Text(appString(R.string.welcome_guest, en).format(displayName),
                color = TextColors.PRIMARY, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(8.dp))
            Text(appString(R.string.booking_number, en) + ": " + booking.number, color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.booking_dates, en) + ": " + booking.checkIn + " — " + booking.checkOut, color = TextColors.SECONDARY, fontSize = 14.sp)
            Text(appString(R.string.booking_apartment, en) + ": " + (if (en) booking.apartmentEn else booking.apartmentRu), color = TextColors.SECONDARY, fontSize = 14.sp)
            Spacer(Modifier.height(20.dp))
            Text(appString(R.string.language, en), color = TextColors.PRIMARY, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                AccountAction("Русский", { onLanguage("ru") }, firstFocus, "account_language_ru", glowBitmap, { onFocused("account_language_ru") })
                AccountAction("English", { onLanguage("en") }, englishFocus, "account_language_en", glowBitmap, { onFocused("account_language_en") })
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
        .focusRestorer { firstFocus }.focusGroup(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(appString(R.string.guest_login, en), color = TextColors.PRIMARY, fontSize = 30.sp, fontWeight = FontWeight.Bold)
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
        .focusGlowSmall(glowBitmap, focused).clip(shape)
        .background(GlassStyle.panelFill)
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
    LaunchedEffect(Unit) { withFrameNanos { }; no.requestFocus(); no.captureFocus() }
    Dialog(onDismissRequest = onDismiss) {
        Column(Modifier.width(420.dp).clip(RoundedCornerShape(18.dp))
            .background(GlassStyle.panelFill).border(1.dp, GlassStyle.panelBorder, RoundedCornerShape(18.dp))
            .padding(24.dp).focusRestorer { no }.focusGroup().testTag("logout_dialog"),
            verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Text(appString(R.string.logout_confirm, en),
                color = TextColors.PRIMARY, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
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
            WeatherDay(dates.getString(i).substring(8,10)+"."+dates.getString(i).substring(5,7),
                highs.getDouble(i).toInt(),lows.getDouble(i).toInt(),codes.getInt(i))
        })
    } finally { connection.disconnect() }
}
private fun loadGuestBooking(context: android.content.Context): GuestBooking = runCatching {
    val root = JSONObject(context.assets.open("guest_demo.json").bufferedReader().use { it.readText() })
    val booking = root.getJSONObject("booking")
    GuestBooking(
        booking.optString("number", "—"),
        booking.optString("checkIn", "—"),
        booking.optString("checkOut", "—"),
        booking.optString("apartmentRu", "Нет активного бронирования"),
        booking.optString("apartmentEn", "No active booking")
    )
}.getOrElse { GuestBooking("—", "—", "—", "Нет активного бронирования", "No active booking") }

private fun loadGuestPresets(context: android.content.Context, english: Boolean): List<String> = runCatching {
    val json = JSONObject(context.assets.open("guest_demo.json").bufferedReader().use { it.readText() })
    val key = if (english) "presetsEn" else "presetsRu"
    val values = json.getJSONArray(key)
    (0 until values.length()).map { values.getString(it) }
}.getOrElse { if (english) listOf("Guest", "Amiran", "Dalida") else listOf("Гость", "Амиран", "Далида") }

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
        val amenities = item.optJSONArray("amenities")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList()
        Apartment(
            id,
            item.getString("title_ru"),
            item.optString("title_en").ifBlank { android.util.Log.w("BookingHome", "Missing title_en for apartment $id"); item.getString("title_ru") },
            item.getString("city"),
            item.getInt("price"),
            item.getDouble("rating"),
            photos,
            item.optString("description_ru"),
            item.optString("description_en").ifBlank { android.util.Log.w("BookingHome", "Missing description_en for apartment $id"); item.optString("description_ru") },
            amenities,
            item.optString("address"),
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
