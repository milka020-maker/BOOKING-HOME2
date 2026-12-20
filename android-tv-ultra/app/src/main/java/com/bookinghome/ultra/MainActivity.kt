package com.bookinghome.ultra

import android.os.Bundle
import android.graphics.Bitmap
import android.os.SystemClock
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.animate
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.draw.clip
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
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.input.key.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import coil.compose.AsyncImage
import coil.compose.AsyncImagePainter
import coil.compose.rememberAsyncImagePainter
import coil.imageLoader
import coil.request.CachePolicy
import coil.request.ImageRequest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.Job
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.io.PrintWriter
import java.net.URL
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import com.bookinghome.ultra.ui.theme.*
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

private val ComponentActivity.dataStore by preferencesDataStore(name = "booking_home_guest")
private val LANGUAGE = stringPreferencesKey("language")
private val GUEST_NAME = stringPreferencesKey("guest_name")
private val crashHandlerInstalled = AtomicBoolean(false)
private val SafeBackground = Color(0xFF0B1220)
@Immutable
private data class Apartment(
    val id: String, val titleRu: String, val titleEn: String, val city: String, val price: Int,
    val rating: Double, val photos: List<String>, val descriptionRu: String, val descriptionEn: String,
    val amenities: List<String>, val address: String, val imageId: Int
)
private data class ServiceItem(val titleRu: String, val titleEn: String, val subtitleRu: String, val subtitleEn: String, val icon: String)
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
                    var language by rememberSaveable { mutableStateOf("ru") }
                    var guestName by rememberSaveable { mutableStateOf("Гость") }
                    var pendingCrashReport by remember {
                        mutableStateOf(
                            if (BuildConfig.DEBUG) runCatching {
                                openFileInput("crash.txt").bufferedReader().use { it.readText() }
                            }.getOrNull()?.takeIf { it.isNotBlank() } else null
                        )
                    }
                    if (pendingCrashReport != null) {
                        CrashReportScreen(pendingCrashReport.orEmpty()) {
                            runCatching { deleteFile("crash.txt") }
                            pendingCrashReport = null
                        }
                    } else {
                        LaunchedEffect(Unit) {
                            dataStore.data.collect { prefs ->
                                language = prefs[LANGUAGE] ?: "ru"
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
private fun CrashReportScreen(report: String, onDismiss: () -> Unit) {
    val focusRequester = remember { FocusRequester() }
    val scrollState = rememberScrollState()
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
            Text("Приложение закрылось", color = White, fontSize = 30.sp, fontWeight = FontWeight.Bold)
            Text("Причина сохранена в crash.txt. Нажмите OK, чтобы продолжить.", color = White.copy(.82f), fontSize = 17.sp)
            Text(
                report.take(5000),
                modifier = Modifier.weight(1f).fillMaxWidth().verticalScroll(scrollState),
                color = White.copy(.72f),
                fontSize = 12.sp
            )
            Text("OK — продолжить", color = White, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable private fun UltraApp(language: String, guestName: String, onLanguage: (String) -> Unit, onGuestName: (String) -> Unit, onExit: () -> Unit) {
    val en = language == "en"
    var screen by rememberSaveable { mutableStateOf(Screen.WELCOME) }
    var tab by rememberSaveable { mutableIntStateOf(0) }
    var selected by rememberSaveable { mutableIntStateOf(0) }
    var photoIndex by rememberSaveable { mutableIntStateOf(0) }
    var cityIndex by rememberSaveable { mutableIntStateOf(0) }
    var serviceIndex by rememberSaveable { mutableIntStateOf(0) }
    var serviceRequestStatus by rememberSaveable { mutableStateOf("") }
    var lastHomeBackAt by remember { mutableLongStateOf(0L) }
    var weather by remember { mutableStateOf<List<WeatherDay>>(emptyList()) }
    var weatherNow by remember { mutableIntStateOf(0) }
    var weatherCodeNow by remember { mutableIntStateOf(0) }
    var weatherError by remember { mutableStateOf(false) }
    val weatherCache = remember { mutableStateMapOf<Int, Pair<Long, WeatherPayload>>() }
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val apartments = remember(context) { loadApartments(context) }
    val serviceCatalog = remember(context) { loadServices(context) }
    val guestPresets = remember(context, en) { loadGuestPresets(context, en) }
    val safeApartmentCount = apartments.size.coerceAtLeast(1)
    val selectedIndex by remember(selected, safeApartmentCount) {
        derivedStateOf { selected.coerceIn(0, safeApartmentCount - 1) }
    }
    val current = apartments.getOrElse(selectedIndex) { fallbackApartments.first() }
    val imageLoader = remember(context) { context.imageLoader }
    val welcomeRequest = remember(context) {
        runCatching {
            tvImageRequest(
                context, R.drawable.welcome_screen, 1920, 1080,
                bitmapConfig = Bitmap.Config.RGB_565,
                memoryCacheEnabled = false,
                diskCacheEnabled = false
            )
        }.getOrNull()
    }
    val mainBackgroundRequest = remember(context) {
        runCatching {
            tvImageRequest(context, R.drawable.bg_hero_clean, 1920, 1080, bitmapConfig = Bitmap.Config.RGB_565)
        }.getOrNull()
    }
    val blurRequest = remember(context) {
        runCatching {
            tvImageRequest(context, R.drawable.bg_hero_blur, 960, 540, bitmapConfig = Bitmap.Config.RGB_565)
        }.getOrNull()
    }
    val apartmentImageRequests = remember(context, apartments) {
        apartments.map { apartment ->
            runCatching { tvImageRequest(context, apartment.imageId, 600, 400) }.getOrNull()
        }
    }
    // Only preload the first four catalogue images after Welcome has been disposed.
    // The remaining photos are requested by LazyRow only when their cards become visible.
    LaunchedEffect(screen) {
        if (screen == Screen.HOME) {
            apartmentImageRequests.take(4).forEach { request ->
                request?.let { imageLoader.enqueue(it) }
            }
        }
    }
    val navFocusers = remember { List(4) { FocusRequester() } }
    val cardFocusers = remember(apartments.size) { List(apartments.size) { FocusRequester() } }
    val contentFocus = remember { FocusRequester() }
    val navPanelShape = remember { RoundedCornerShape(17.dp) }
    val navItemShape = remember { RoundedCornerShape(15.dp) }
    val cities = listOf("Ташкент","Самарканд","Бухара","Хива")
    val cityCoords = listOf(41.2995 to 69.2401,39.6542 to 66.9597,39.7747 to 64.4286,41.3775 to 60.3639)

    LaunchedEffect(screen, cityIndex) {
        if (screen == Screen.WEATHER) {
            weatherError = false
            try { val cached = weatherCache[cityIndex]
                val now = SystemClock.elapsedRealtime()
                val payload = if (cached != null && now - cached.first < 30 * 60 * 1000L) cached.second else loadWeather(cityCoords[cityIndex].first, cityCoords[cityIndex].second).also { weatherCache[cityIndex] = now to it }
                weather = payload.days; weatherNow = payload.current; weatherCodeNow = payload.currentCode }
            catch (_: Exception) { weatherError = true }
        }
    }
    BackHandler(enabled = true) {
        when (screen) {
            Screen.WELCOME -> Unit
            Screen.DETAILS -> { lastHomeBackAt = 0L; screen = Screen.HOME; scope.launch { listState.scrollToItem(selectedIndex); delay(80); cardFocusers.getOrNull(selectedIndex)?.let { runCatching { it.requestFocus() } } } }
            Screen.LOGIN -> { lastHomeBackAt = 0L; screen = Screen.ACCOUNT; scope.launch { delay(100); contentFocus.requestFocus() } }
            Screen.SERVICES, Screen.WEATHER, Screen.ACCOUNT -> { lastHomeBackAt = 0L; screen = Screen.HOME; tab = 0; scope.launch { delay(320); navFocusers[0].requestFocus() } }
            Screen.HOME -> {
                val now = SystemClock.elapsedRealtime()
                if (lastHomeBackAt != 0L && now - lastHomeBackAt <= 2000L) {
                    lastHomeBackAt = 0L
                    onExit()
                } else {
                    lastHomeBackAt = now
                    tab = 0
                    scope.launch { delay(320); navFocusers[0].requestFocus() }
                    Toast.makeText(context, if (en) "Press Back again to exit" else "Нажмите Back ещё раз, чтобы выйти", Toast.LENGTH_SHORT).show()
                }
            }
        }
    }
    LaunchedEffect(screen) {
        delay(120)
        when (screen) {
            Screen.WELCOME -> Unit
            Screen.HOME -> {
                if (tab == 0) {
                    listState.scrollToItem(selectedIndex)
                    cardFocusers.getOrNull(selectedIndex)?.let { runCatching { it.requestFocus() } }
                } else navFocusers[tab].requestFocus()
            }
            Screen.DETAILS, Screen.SERVICES, Screen.WEATHER, Screen.ACCOUNT -> contentFocus.requestFocus()
            Screen.LOGIN -> contentFocus.requestFocus()
        }
    }
    val interFontFamily = remember {
        runCatching { FontFamily(Font(R.font.inter_variable)) }.getOrElse { FontFamily.Default }
    }
    val appTypography = remember(interFontFamily) {
        val baseTypography = androidx.compose.material3.Typography()
        baseTypography.copy(
            displayLarge = baseTypography.displayLarge.copy(fontFamily = interFontFamily),
            displayMedium = baseTypography.displayMedium.copy(fontFamily = interFontFamily),
            displaySmall = baseTypography.displaySmall.copy(fontFamily = interFontFamily),
            headlineLarge = baseTypography.headlineLarge.copy(fontFamily = interFontFamily),
            headlineMedium = baseTypography.headlineMedium.copy(fontFamily = interFontFamily),
            headlineSmall = baseTypography.headlineSmall.copy(fontFamily = interFontFamily),
            titleLarge = baseTypography.titleLarge.copy(fontFamily = interFontFamily),
            titleMedium = baseTypography.titleMedium.copy(fontFamily = interFontFamily),
            titleSmall = baseTypography.titleSmall.copy(fontFamily = interFontFamily),
            bodyLarge = baseTypography.bodyLarge.copy(fontFamily = interFontFamily),
            bodyMedium = baseTypography.bodyMedium.copy(fontFamily = interFontFamily),
            bodySmall = baseTypography.bodySmall.copy(fontFamily = interFontFamily),
            labelLarge = baseTypography.labelLarge.copy(fontFamily = interFontFamily),
            labelMedium = baseTypography.labelMedium.copy(fontFamily = interFontFamily),
            labelSmall = baseTypography.labelSmall.copy(fontFamily = interFontFamily)
        )
    }
    MaterialTheme(typography = appTypography) {
        val blurredBackground = rememberAsyncImagePainter(
            model = if (screen == Screen.WELCOME) null else blurRequest,
            imageLoader = imageLoader
        )
        BoxWithConstraints(Modifier.fillMaxSize().background(SafeBackground)) {
            val density = LocalDensity.current
            val rootSize = with(density) { IntSize(maxWidth.roundToPx(), maxHeight.roundToPx()) }
            val verticalShade = remember(maxHeight, density) {
                with(density) { Brush.verticalGradient(listOf(Navy.copy(GlassStyle.backgroundBottomAlpha), Color.Transparent), startY = maxHeight.toPx(), endY = 0f) }
            }
            val horizontalShade = remember { Brush.horizontalGradient(listOf(Navy.copy(GlassStyle.backgroundLeftAlpha), Color.Transparent)) }
            // Keep a low-memory solid fallback under every image. Never compose the
            // main full-screen background while Welcome is still visible.
            if (screen != Screen.WELCOME) {
                AsyncImage(
                    model = mainBackgroundRequest,
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                    contentScale = ContentScale.Crop
                )
            }
            Box(Modifier.fillMaxSize().background(verticalShade))
            Box(Modifier.fillMaxSize().background(horizontalShade))
            Column(Modifier.fillMaxSize().then(if (screen == Screen.WELCOME) Modifier else Modifier.padding(start = 45.dp, top = 44.dp, end = 28.dp, bottom = 20.dp))) {
                if (screen != Screen.WELCOME && screen != Screen.DETAILS && screen != Screen.LOGIN) {
                    Row(Modifier.fillMaxWidth().height(62.dp), verticalAlignment = Alignment.CenterVertically) {
                        AsyncImage(model = R.drawable.booking_home_logo_main, contentDescription = "Booking Home", modifier = Modifier.width(154.dp).height(48.dp), contentScale = ContentScale.Fit)
                        Spacer(Modifier.width(94.dp))
                        FrostedGlassPanel(
                            modifier = Modifier.width(475.dp).height(33.dp),
                            rootSize = rootSize,
                            blurPainter = blurredBackground,
                            shape = navPanelShape
                        ) {
                            Row(Modifier.fillMaxSize().padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                                val labels = if (en) listOf("Home","Extra services","Weather","Guest account") else listOf("Главная","Доп. услуги","Погода","Кабинет гостя")
                                labels.forEachIndexed { index, label ->
                                    val active = tab == index
                                    Box(Modifier.weight(1f).fillMaxHeight().focusRequester(navFocusers[index]).clip(navItemShape).background(if (active) White.copy(.14f) else Color.Transparent)
                                        .focusable().onPreviewKeyEvent { event ->
                                            if (event.type == KeyEventType.KeyUp) when (event.key) {
                                                Key.DirectionLeft -> { tab = (tab - 1).coerceAtLeast(0); navFocusers[(index - 1).coerceAtLeast(0)].requestFocus(); true }
                                                Key.DirectionRight -> { tab = (tab + 1).coerceAtMost(3); navFocusers[(index + 1).coerceAtMost(3)].requestFocus(); true }
                                                Key.DirectionDown, Key.DirectionCenter -> { screen = when(tab){1->Screen.SERVICES;2->Screen.WEATHER;3->Screen.ACCOUNT;else->Screen.HOME}; scope.launch { delay(260); if(tab==0) cardFocusers.getOrNull(selectedIndex)?.let { runCatching { it.requestFocus() } } else contentFocus.requestFocus() }; true }
                                                else -> false
                                            } else false
                                        }, contentAlignment = Alignment.Center) {
                                        Text(label, color = White.copy(if (active) 1f else .75f), fontSize = 14.sp, fontWeight = if(active) FontWeight.SemiBold else FontWeight.Medium, maxLines = 1)
                                    }
                                }
                            }
                        }
                    }
                }
                // Immediate screen replacement avoids retaining Welcome and Home bitmaps together.
                when (screen) {
                    Screen.WELCOME -> WelcomeScreen(en, welcomeRequest) { screen = Screen.HOME; tab = 0 }
                    Screen.HOME -> HomeScreen(en, apartments, apartmentImageRequests, selectedIndex, { selected = it }, listState, cardFocusers, navFocusers, tab, rootSize, blurredBackground,
                        onOpen = { screen = Screen.DETAILS; photoIndex = 0 })
                    Screen.DETAILS -> DetailScreen(en, current, photoIndex, contentFocus,
                        { photoIndex = (photoIndex + 1) % current.photos.size.coerceAtLeast(1) },
                        { photoIndex = (photoIndex - 1 + current.photos.size.coerceAtLeast(1)) % current.photos.size.coerceAtLeast(1) })
                    Screen.SERVICES -> ServicesScreen(en, serviceCatalog, serviceIndex, contentFocus, navFocusers[1],
                        onSelect = { serviceIndex = it },
                        requestStatus = serviceRequestStatus,
                        onRequest = { index ->
                            serviceRequestStatus = if (en) "Demo service selected: ${serviceCatalog.getOrNull(index)?.titleEn.orEmpty()}" else "Услуга выбрана в демо: ${serviceCatalog.getOrNull(index)?.titleRu.orEmpty()}"
                        })
                    Screen.WEATHER -> WeatherScreen(en, cities[cityIndex], weatherNow, weatherCodeNow, weather, weatherError, contentFocus, navFocusers[2],
                        { cityIndex = (cityIndex + 3) % 4 }, { cityIndex = (cityIndex + 1) % 4 })
                    Screen.ACCOUNT -> AccountScreen(en, guestName, contentFocus, navFocusers[3], onLanguage = onLanguage,
                        onLogin = { screen = Screen.LOGIN }, onLogout = { onGuestName(if(en) "Guest" else "Гость"); screen = Screen.LOGIN })
                    Screen.LOGIN -> LoginScreen(en, contentFocus, guestPresets, onSubmit = { onGuestName(it); screen = Screen.ACCOUNT })
                }
            }
        }
    }
}

@Composable
private fun FrostedGlassPanel(
    modifier: Modifier,
    rootSize: IntSize,
    blurPainter: AsyncImagePainter,
    shape: RoundedCornerShape,
    borderWidth: androidx.compose.ui.unit.Dp = GlassStyle.borderWidth,
    borderColor: Color = GlassStyle.border,
    content: @Composable BoxScope.() -> Unit
) {
    var panelPosition by remember { mutableStateOf(Offset.Zero) }
    val density = androidx.compose.ui.platform.LocalDensity.current
    val rootWidth = with(density) { rootSize.width.toDp() }
    val rootHeight = with(density) { rootSize.height.toDp() }

    Box(
        modifier = modifier
            .clip(shape)
            .onGloballyPositioned { coordinates ->
                val nextPosition = coordinates.positionInRoot()
                if (panelPosition != nextPosition) panelPosition = nextPosition
            }
    ) {
        // If the pre-blurred asset is unavailable or fails to decode, keep the
        // glass panel on a safe dark fallback instead of exposing a broken image.
        Box(Modifier.fillMaxSize().background(SafeBackground))
        if (rootSize.width > 0 && rootSize.height > 0 && blurPainter.state is AsyncImagePainter.State.Success) {
            Image(
                painter = blurPainter,
                contentDescription = null,
                modifier = Modifier
                    .graphicsLayer {
                        translationX = -panelPosition.x
                        translationY = -panelPosition.y
                        alpha = GlassStyle.blurAlpha
                    }
                    .requiredSize(rootWidth, rootHeight),
                contentScale = ContentScale.Crop
            )
        }
        val glassFill = remember { Brush.verticalGradient(listOf(GlassStyle.fillTop, GlassStyle.fillBottom)) }
        Box(Modifier.fillMaxSize().background(glassFill))
        content()
        Box(Modifier.fillMaxSize().border(borderWidth, borderColor, shape))
    }
}

@Composable private fun WelcomeScreen(en: Boolean, welcomeRequest: ImageRequest?, onContinue: () -> Unit) {
    val welcomeFocus = remember { FocusRequester() }
    val welcomePanelShape = remember { RoundedCornerShape(18.dp) }
    val welcomeGlassFill = remember { Brush.verticalGradient(listOf(GlassStyle.fillTop, GlassStyle.fillBottom)) }
    LaunchedEffect(Unit) { welcomeFocus.requestFocus() }
    Box(
        Modifier.fillMaxSize()
            .background(SafeBackground)
            .focusRequester(welcomeFocus)
            .focusable()
            .onPreviewKeyEvent { event ->
                if (event.type == KeyEventType.KeyUp && (event.key == Key.DirectionCenter || event.key == Key.Enter)) {
                    onContinue()
                    true
                } else false
            }
    ) {
        AsyncImage(
            model = welcomeRequest,
            contentDescription = if (en) "Booking Home welcome screen" else "Стартовая страница Booking Home",
            modifier = Modifier.fillMaxSize(),
            contentScale = ContentScale.Crop
        )
        Box(
            Modifier.align(Alignment.BottomCenter)
                .padding(bottom = 28.dp)
                .clip(welcomePanelShape)
                .background(welcomeGlassFill)
                .border(GlassStyle.borderWidth, GlassStyle.border, welcomePanelShape)
                .padding(horizontal = 22.dp, vertical = 10.dp)
        ) {
            Text(
                if (en) "Press OK to continue" else "Нажмите OK, чтобы продолжить",
                color = White,
                fontSize = 15.sp,
                fontWeight = FontWeight.Medium
            )
        }
    }
}

@Composable
private fun HomeScreen(
    en: Boolean,
    apartments: List<Apartment>,
    imageRequests: List<ImageRequest?>,
    selected: Int,
    onSelect: (Int) -> Unit,
    listState: androidx.compose.foundation.lazy.LazyListState,
    cardFocusers: List<FocusRequester>,
    navFocusers: List<FocusRequester>,
    tab: Int,
    rootSize: IntSize,
    blurredBackground: AsyncImagePainter,
    onOpen: () -> Unit
) {
    var heroWidth by remember { mutableStateOf(582.dp) }
    val safeLastIndex = (apartments.size - 1).coerceAtLeast(0)
    var movingIndex by remember { mutableIntStateOf(selected.coerceIn(0, safeLastIndex)) }
    val lastDpadMoveAt = remember { AtomicLong(0L) }
    val scrollJob = remember { AtomicReference<Job?>(null) }
    val cardScope = rememberCoroutineScope()
    val cardStridePx = with(LocalDensity.current) { (298.dp + 15.dp).toPx() }
    val heroShape = remember { RoundedCornerShape(20.dp) }
    val cardShape = remember { RoundedCornerShape(16.dp) }
    val chipShape = remember { RoundedCornerShape(10.dp) }
    val detailsShape = remember { RoundedCornerShape(10.dp) }
    val heroOverlay = remember { Brush.verticalGradient(listOf(Navy.copy(GlassStyle.heroOverlayTopAlpha), GlassStyle.heroOverlay)) }
    val cardGlass = remember { Brush.verticalGradient(listOf(GlassStyle.fillTop, GlassStyle.fillBottom)) }
    val ratingChipBackground = remember { Color.Black.copy(.48f) }

    LaunchedEffect(selected) { movingIndex = selected }

    Column(Modifier.fillMaxSize()) {
        Spacer(Modifier.height(28.dp))
        FrostedGlassPanel(
            modifier = Modifier.width(heroWidth).heightIn(min = 190.dp),
            rootSize = rootSize,
            blurPainter = blurredBackground,
            shape = heroShape
        ) {
            Box(Modifier.fillMaxSize().background(heroOverlay))
            Column(
                Modifier.align(Alignment.CenterStart).padding(horizontal = 28.dp, vertical = 27.dp),
                verticalArrangement = Arrangement.Center
            ) {
                Text(
                    if (en) "Your next address\nin Uzbekistan" else "Ваш следующий адрес\nв Узбекистане",
                    color = White,
                    fontSize = 48.sp,
                    lineHeight = 52.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 2,
                    softWrap = false,
                    overflow = TextOverflow.Visible,
                    onTextLayout = { layout ->
                        if (layout.didOverflowWidth && heroWidth != 640.dp) heroWidth = 640.dp
                    }
                )
                Spacer(Modifier.height(10.dp))
                Text(
                    if (en) "Feel the atmosphere of home" else "Почувствуйте атмосферу дома",
                    color = White.copy(.88f),
                    fontSize = 18.sp
                )
            }
        }

        Spacer(Modifier.height(140.dp))
        LazyRow(
            modifier = Modifier.fillMaxWidth().height(216.dp),
            state = listState,
            userScrollEnabled = false,
            horizontalArrangement = Arrangement.spacedBy(15.dp),
            contentPadding = PaddingValues(end = 28.dp)
        ) {
            itemsIndexed(apartments, key = { index, item -> "${item.id}-$index" }) { index, item ->
                val active = index == selected.coerceIn(0, safeLastIndex)
                val scale by animateFloatAsState(
                    targetValue = if (active) 1.05f else 1f,
                    animationSpec = tween(220),
                    label = "selectedCardScale"
                )
                Column(
                    Modifier.width(298.dp)
                        .height(216.dp)
                        .graphicsLayer(clip = false)
                        .then(cardFocusers.getOrNull(index)?.let { Modifier.focusRequester(it) } ?: Modifier)
                        .focusable()
                        .onPreviewKeyEvent { event ->
                            if (event.type == KeyEventType.KeyDown &&
                                (event.key == Key.DirectionLeft || event.key == Key.DirectionRight)
                            ) {
                                val direction = if (event.key == Key.DirectionRight) 1 else -1
                                val target = (movingIndex + direction).coerceIn(0, safeLastIndex)
                                if (target != movingIndex) {
                                    movingIndex = target
                                    onSelect(target)
                                    val now = SystemClock.elapsedRealtime()
                                    val previousMoveAt = lastDpadMoveAt.getAndSet(now)
                                    val rapidRepeat = event.nativeKeyEvent.repeatCount > 0 ||
                                        (previousMoveAt != 0L && now - previousMoveAt < 120L)
                                    scrollJob.getAndSet(null)?.cancel()
                                    val nextScrollJob = cardScope.launch {
                                        if (rapidRepeat) {
                                            listState.scrollToItem(target)
                                        } else {
                                            val distance = cardStridePx * direction
                                            listState.scroll {
                                                var previous = 0f
                                                animate(0f, distance, animationSpec = tween(220)) { value, _ ->
                                                    scrollBy(value - previous)
                                                    previous = value
                                                }
                                            }
                                        }
                                        cardFocusers.getOrNull(target)?.requestFocus()
                                    }
                                    scrollJob.set(nextScrollJob)
                                }
                                true
                            } else if (event.type == KeyEventType.KeyUp) {
                                when (event.key) {
                                    Key.DirectionUp -> { navFocusers[tab].requestFocus(); true }
                                    Key.DirectionDown -> true
                                    Key.DirectionCenter, Key.Enter -> { onSelect(index); onOpen(); true }
                                    else -> false
                                }
                            } else false
                        },
                    verticalArrangement = Arrangement.Top
                ) {
                    Box(
                        Modifier.width(298.dp).height(192.dp).graphicsLayer(clip = false),
                        contentAlignment = Alignment.Center
                    ) {
                        // Compose-drawn glow: Android shape XML is not a Painter-compatible asset.
                        if (active) {
                            Box(
                                Modifier.align(Alignment.Center)
                                    .size(350.dp, 235.dp)
                                    .drawWithCache {
                                        val glowBrush = Brush.radialGradient(
                                            colors = listOf(
                                                Color(0x8CFF8A50),
                                                Color(0x00FF8A50)
                                            ),
                                            center = Offset(size.width / 2f, size.height / 2f),
                                            radius = maxOf(size.width, size.height) / 2f + 24.dp.toPx()
                                        )
                                        onDrawBehind {
                                            drawRoundRect(brush = glowBrush)
                                        }
                                    }
                            )
                        }
                        FrostedGlassPanel(
                            modifier = Modifier.width(298.dp).height(192.dp).graphicsLayer {
                                scaleX = scale
                                scaleY = scale
                                clip = false
                            },
                            rootSize = rootSize,
                            blurPainter = blurredBackground,
                            shape = cardShape,
                            borderWidth = if (active) 2.dp else GlassStyle.borderWidth,
                            borderColor = if (active) GlassStyle.selected else GlassStyle.border
                        ) {
                            AsyncImage(
                                model = imageRequests.getOrNull(index),
                                contentDescription = item.titleRu,
                                modifier = Modifier.fillMaxWidth().height(130.dp).align(Alignment.TopCenter),
                                contentScale = ContentScale.Crop
                            )
                            Box(
                                Modifier.align(Alignment.TopStart)
                                    .padding(8.dp)
                                    .clip(chipShape)
                                    .background(ratingChipBackground)
                                    .height(20.dp)
                                    .padding(horizontal = 8.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Text("★  ${item.rating}", color = White, fontSize = 11.sp, fontWeight = FontWeight.Medium)
                            }
                            Column(
                                Modifier.align(Alignment.BottomCenter)
                                    .fillMaxWidth()
                                    .height(62.dp)
                                    .background(cardGlass)
                                    .padding(horizontal = 12.dp, vertical = 5.dp),
                                verticalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(
                                    if (en) item.titleEn else item.titleRu,
                                    color = White,
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                    Text("${item.price}", color = White, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                    Spacer(Modifier.width(4.dp))
                                    Text(if (en) "/ night" else "/ ночь", color = White.copy(.72f), fontSize = 12.sp)
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(6.dp))
                    if (active) {
                        FrostedGlassPanel(
                            modifier = Modifier.width(if (en) 66.dp else 86.dp)
                                .height(18.dp)
                                .align(Alignment.CenterHorizontally),
                            rootSize = rootSize,
                            blurPainter = blurredBackground,
                            shape = detailsShape
                        ) {
                            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                                Text(
                                    if (en) "Details" else "Подробнее",
                                    color = White,
                                    fontSize = 10.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable private fun DetailScreen(en: Boolean, apartment: Apartment, photoIndex: Int, focusRequester: FocusRequester, next: ()->Unit, previous: ()->Unit) {
    var focus by remember { mutableIntStateOf(0) }
    val detailShape = remember { RoundedCornerShape(20.dp) }
    Column(Modifier.fillMaxSize().padding(top=16.dp).focusRequester(focusRequester).focusable().onPreviewKeyEvent { event ->
        if(event.type==KeyEventType.KeyUp) when(event.key) {
            Key.DirectionLeft -> { previous(); true }
            Key.DirectionRight -> { next(); true }
            else -> false
        } else false
    }) {
        Text(if(en)"←  Apartment details" else "←  Подробнее об апартаментах", color=White.copy(.9f), fontSize=20.sp, fontWeight=FontWeight.SemiBold)
        Spacer(Modifier.height(18.dp))
        Row(Modifier.fillMaxSize(), horizontalArrangement=Arrangement.spacedBy(24.dp)) {
            AsyncImage(model=apartment.galleryImage(photoIndex), contentDescription=null, modifier=Modifier.weight(1.2f).fillMaxHeight(.82f).clip(detailShape), contentScale=ContentScale.Crop)
            Column(Modifier.weight(1f).fillMaxHeight(.82f).clip(detailShape).background(GlassStyle.panelFill).border(1.dp,GlassStyle.panelBorder,detailShape).padding(24.dp)) {
                Text(if(en)apartment.titleEn else apartment.titleRu,color=White,fontSize=27.sp,fontWeight=FontWeight.Bold)
                Spacer(Modifier.height(10.dp))
                Text("$${apartment.price} / "+if(en)"night" else "ночь",color=White,fontSize=20.sp,fontWeight=FontWeight.SemiBold)
                Text("★ ${apartment.rating}",color=GlassStyle.ratingGold,fontSize=15.sp)
                Spacer(Modifier.height(18.dp))
                Text(if(en)apartment.descriptionEn else apartment.descriptionRu,color=White.copy(.86f),fontSize=16.sp)
                Spacer(Modifier.height(18.dp))
                Text(if(en)"Amenities" else "Удобства",color=White,fontSize=16.sp,fontWeight=FontWeight.SemiBold)
                apartment.amenities.forEach { Text("• $it",color=White.copy(.8f),fontSize=14.sp) }
                Spacer(Modifier.height(12.dp))
                Text((if(en)"Address: " else "Адрес: ")+apartment.address,color=White.copy(.8f),fontSize=14.sp)
                Text(if(en)"Photo ${photoIndex+1} of ${apartment.photos.size.coerceAtLeast(1)}" else "Фото ${photoIndex+1} из ${apartment.photos.size.coerceAtLeast(1)}",color=White.copy(.55f),fontSize=12.sp)
                Text(if(en)"Use ← → to browse photos" else "← → — переключение фотографий",color=White.copy(.55f),fontSize=12.sp)
            }
        }
    }
}

@Composable private fun ServicesScreen(
    en: Boolean,
    items: List<ServiceItem>,
    selected: Int,
    firstFocus: FocusRequester,
    navFocus: FocusRequester,
    onSelect: (Int)->Unit,
    requestStatus: String,
    onRequest: (Int)->Unit
) {
    val focusers = remember(items) { List(items.size) { FocusRequester() } }
    val serviceScope = rememberCoroutineScope()
    val serviceCardShape = remember { RoundedCornerShape(18.dp) }
    Column(Modifier.fillMaxSize().padding(top=38.dp)) {
        Text(if(en)"Extra services" else "Дополнительные услуги",color=White,fontSize=30.sp,fontWeight=FontWeight.Bold)
        Spacer(Modifier.height(22.dp))
        Row(horizontalArrangement=Arrangement.spacedBy(16.dp)) {
            items.forEachIndexed { index, item ->
                val active = selected==index
                Column(
                    Modifier.width(250.dp).height(190.dp)
                        .focusRequester(if(index==0) firstFocus else focusers[index])
                        .clip(serviceCardShape)
                        .background(if(active) GlassStyle.selectedFill else GlassStyle.panelFill)
                        .border(if(active)2.dp else 1.dp,if(active)GlassStyle.selected else GlassStyle.selectedBorder,serviceCardShape)
                        .focusable()
                        .onPreviewKeyEvent { e ->
                            if(e.type==KeyEventType.KeyUp) when(e.key) {
                                Key.DirectionLeft -> {
                                    val target=(index-1).coerceAtLeast(0); onSelect(target)
                                    serviceScope.launch { delay(40); if(target==0) firstFocus.requestFocus() else focusers[target].requestFocus() }; true
                                }
                                Key.DirectionRight -> {
                                    val target=(index+1).coerceAtMost(items.lastIndex); onSelect(target)
                                    serviceScope.launch { delay(40); focusers[target].requestFocus() }; true
                                }
                                Key.DirectionUp -> { navFocus.requestFocus(); true }
                                Key.DirectionCenter -> { onSelect(index); onRequest(index); true }
                                else -> false
                            } else false
                        }
                        .padding(18.dp),
                    verticalArrangement=Arrangement.SpaceBetween
                ) {
                    Text(item.icon,color=GlassStyle.serviceBlue,fontSize=32.sp)
                    Column {
                        Text(if(en)item.titleEn else item.titleRu,color=White,fontSize=19.sp,fontWeight=FontWeight.SemiBold)
                        Text(if(en)item.subtitleEn else item.subtitleRu,color=White.copy(.68f),fontSize=13.sp)
                    }
                }
            }
        }
        Spacer(Modifier.height(18.dp))
        Text(if(en)"Press OK on a service to select it in this demo." else "Нажмите OK на услуге, чтобы выбрать её в демо.",color=White.copy(.65f),fontSize=14.sp)
        if(requestStatus.isNotBlank()) {
            Spacer(Modifier.height(12.dp))
            Text(requestStatus,color=White,fontSize=16.sp,fontWeight=FontWeight.SemiBold)
        }
    }
}

@Composable private fun WeatherScreen(en: Boolean, city: String, current: Int, currentCode: Int, days: List<WeatherDay>, error: Boolean, firstFocus: FocusRequester, navFocus: FocusRequester, previous: ()->Unit, next: ()->Unit) {
    val weatherCardShape = remember { RoundedCornerShape(16.dp) }
    Column(Modifier.fillMaxSize().padding(top=34.dp)) {
        Text(if(en)"Weather" else "Погода",color=White,fontSize=30.sp,fontWeight=FontWeight.Bold)
        Spacer(Modifier.height(14.dp))
        Text("‹      $city      ›",color=White,fontSize=23.sp,fontWeight=FontWeight.SemiBold,
            modifier=Modifier.focusRequester(firstFocus).focusable().onPreviewKeyEvent { e -> if(e.type==KeyEventType.KeyUp) when(e.key){Key.DirectionLeft->{previous();true};Key.DirectionRight->{next();true};Key.DirectionUp->{navFocus.requestFocus();true};else->false}else false })
        Spacer(Modifier.height(14.dp))
        if(!error && days.isNotEmpty()) Text((if(en)"Now: " else "Сейчас: ")+"$current°  "+weatherGlyph(currentCode),color=White,fontSize=20.sp,fontWeight=FontWeight.SemiBold)
        Spacer(Modifier.height(24.dp))
        if(error) Text(if(en)"Weather is temporarily unavailable. Check your internet connection." else "Погода временно недоступна. Проверьте подключение к интернету.",color=White.copy(.7f),fontSize=16.sp)
        else if(days.isEmpty()) Text(if(en)"Loading forecast…" else "Загружаем прогноз…",color=White.copy(.7f),fontSize=16.sp)
        else Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            days.forEach { day ->
                Column(Modifier.width(150.dp).height(142.dp).clip(weatherCardShape).background(GlassStyle.panelFill).border(1.dp,White.copy(.15f),weatherCardShape).padding(14.dp),verticalArrangement=Arrangement.SpaceBetween) {
                    Text(day.date,color=White.copy(.7f),fontSize=13.sp)
                    Text(weatherGlyph(day.code),color=GlassStyle.ratingGold,fontSize=28.sp)
                    Text("${day.max}°  /  ${day.min}°",color=White,fontSize=17.sp,fontWeight=FontWeight.SemiBold)
                }
            }
        }
        Spacer(Modifier.height(12.dp))
        Text(if(en)"Forecast provided by Open-Meteo · refreshes every 30 minutes" else "Прогноз Open-Meteo · обновление каждые 30 минут",color=White.copy(.5f),fontSize=12.sp)
    }
}

@Composable private fun AccountScreen(en: Boolean, guestName: String, firstFocus: FocusRequester, navFocus: FocusRequester, onLanguage: (String)->Unit, onLogin: ()->Unit, onLogout: ()->Unit) {
    val englishFocus = remember { FocusRequester() }
    val accountActionFocus = remember { FocusRequester() }
    val signedOut = guestName=="Гость" || guestName=="Guest"
    val accountPanelShape = remember { RoundedCornerShape(18.dp) }
    Column(Modifier.fillMaxSize().padding(top=34.dp)) {
        Text(if(en)"Guest account" else "Кабинет гостя",color=White,fontSize=30.sp,fontWeight=FontWeight.Bold)
        Spacer(Modifier.height(20.dp))
        Column(Modifier.width(520.dp).clip(accountPanelShape).background(GlassStyle.panelFill).border(1.dp,GlassStyle.panelBorder,accountPanelShape).padding(22.dp)) {
            val displayName = if(en && guestName=="Гость") "Guest" else if(!en && guestName=="Guest") "Гость" else guestName
            Text(if(en)"Welcome, $displayName" else "Добро пожаловать, $displayName",color=White,fontSize=22.sp,fontWeight=FontWeight.SemiBold)
            Spacer(Modifier.height(8.dp))
            Text(if(en)"No active bookings yet. Demo account has no confirmed reservations." else "Активных бронирований пока нет. В демо-кабинете подтверждённых броней нет.",color=White.copy(.7f),fontSize=14.sp)
            Spacer(Modifier.height(20.dp))
            Text(if(en)"Language / Язык" else "Язык / Language",color=White,fontSize=15.sp,fontWeight=FontWeight.SemiBold)
            Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                AccountAction("Русский",onClick={onLanguage("ru")},focusRequester=firstFocus,
                    onUp={navFocus.requestFocus()},onRight={englishFocus.requestFocus()},onDown={accountActionFocus.requestFocus()})
                AccountAction("English",onClick={onLanguage("en")},focusRequester=englishFocus,
                    onUp={navFocus.requestFocus()},onLeft={firstFocus.requestFocus()},onDown={accountActionFocus.requestFocus()})
            }
            Spacer(Modifier.height(16.dp))
            AccountAction(if(signedOut) { if(en)"Sign in" else "Войти" } else { if(en)"Log out" else "Выйти" },
                onClick={if(signedOut) onLogin else onLogout},focusRequester=accountActionFocus,
                onUp={firstFocus.requestFocus()},onLeft={firstFocus.requestFocus()},onRight={englishFocus.requestFocus()})
        }
    }
}

@Composable private fun LoginScreen(en: Boolean, firstFocus: FocusRequester, presets: List<String>, onSubmit: (String)->Unit) {
    var name by rememberSaveable { mutableStateOf("") }
    Column(Modifier.fillMaxSize().padding(start=20.dp,top=54.dp),verticalArrangement=Arrangement.spacedBy(16.dp)) {
        Text(if(en)"Guest sign in" else "Вход гостя",color=White,fontSize=30.sp,fontWeight=FontWeight.Bold)
        Text(if(en)"Use the TV remote to choose a name preset." else "Выберите имя гостя с помощью пульта.",color=White.copy(.7f),fontSize=16.sp)
        Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            presets.forEachIndexed { index, preset ->
                AccountAction(preset,onClick={name=preset;onSubmit(preset)},focusRequester=if(index==0) firstFocus else null)
            }
        }
        if(name.isNotBlank()) Text(name,color=White)
    }
}

@Composable private fun AccountAction(
    label: String,
    onClick: ()->Unit,
    focusRequester: FocusRequester? = null,
    onUp: (() -> Unit)? = null,
    onDown: (() -> Unit)? = null,
    onLeft: (() -> Unit)? = null,
    onRight: (() -> Unit)? = null
) {
    var focused by remember { mutableStateOf(false) }
    val actionShape = remember { RoundedCornerShape(12.dp) }
    Box(Modifier.padding(top=8.dp).clip(actionShape).background(if(focused)GlassStyle.actionFocusedFill else GlassStyle.panelFill)
        .border(1.dp,if(focused)GlassStyle.selected else GlassStyle.panelBorder,actionShape)
        .then(if(focusRequester!=null) Modifier.focusRequester(focusRequester) else Modifier)
        .focusable().onFocusChangedCompat { focused=it }.onPreviewKeyEvent { e ->
            if(e.type==KeyEventType.KeyUp) when(e.key) {
                Key.DirectionCenter -> { onClick(); true }
                Key.DirectionUp -> { onUp?.invoke() ?: return@onPreviewKeyEvent false; true }
                Key.DirectionDown -> { onDown?.invoke() ?: return@onPreviewKeyEvent false; true }
                Key.DirectionLeft -> { onLeft?.invoke() ?: return@onPreviewKeyEvent false; true }
                Key.DirectionRight -> { onRight?.invoke() ?: return@onPreviewKeyEvent false; true }
                else -> false
            } else false
        }
        .padding(horizontal=16.dp,vertical=10.dp)) {
        Text(label,color=White,fontSize=14.sp,fontWeight=FontWeight.Medium)
    }
}

private fun Modifier.onFocusChangedCompat(onChanged:(Boolean)->Unit): Modifier =
    this.onFocusChanged { onChanged(it.isFocused) }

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
        ServiceItem(item.getString("titleRu"),item.getString("titleEn"),item.getString("descriptionRu"),item.getString("descriptionEn"),item.optString("icon","✧"))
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
        Apartment(id,item.getString("titleRu"),item.getString("titleEn"),item.getString("city"),item.getInt("price"),
            item.getDouble("rating"),photos,item.optString("descriptionRu"),item.optString("descriptionEn"),amenities,item.optString("address"),image)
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
