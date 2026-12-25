import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'backend/booking_backend.dart';

const appRole = String.fromEnvironment('APP_ROLE', defaultValue: 'guest');
const bool isOwnerBuild = appRole == 'owner';

const diagnosticsEmail = 'amiran.khalilov@yandex.com';
const weatherForecastDays = 7;

Future<void> openDiagnosticEmail(String subject, String body) async {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    // iOS has no Booking Home emailReport MethodChannel implementation.
    // Use the native share sheet so the user can choose Apple Mail or another provider.
    await Share.share(body, subject: subject);
    return;
  }
  await const MethodChannel('booking_home/device').invokeMethod('emailReport', {
    'to': diagnosticsEmail,
    'subject': subject,
    'body': body,
  });
}
Future<bool> deliverDiagnosticReport(String report) async {
  if (!AppLog.usageConsent.value) {
    throw StateError('Сначала включите «Журнал действий» в профиле и подтвердите отправку диагностических данных.');
  }
  if (BookingBackend.isInitialized && BookingBackend.currentUser != null) {
    final emailId = await BookingBackend.sendDiagnosticReport(report);
    AppLog.add('DIAGNOSTIC EMAIL ACCEPTED', 'Email provider accepted report for $diagnosticsEmail · id=${emailId ?? 'not returned'}');
    return true;
  }
  await openDiagnosticEmail('[BOOKING HOME] Diagnostic report', report);
  AppLog.add('DIAGNOSTIC REPORT SHARED MANUALLY', 'System share sheet opened; automatic email delivery was not performed.');
  return false;
}

const bg = Color(0xFF0B1020), panel = Color(0xB81B2437), muted = Color(0xFFB8C4D4), lime = Color(0xFF2878F0);
const terracotta = Color(0xFFF07862);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLog.init();
  AppLog.deviceInfo = {
    'operatingSystem': Platform.operatingSystem,
    'operatingSystemVersion': Platform.operatingSystemVersion,
    'locale': Platform.localeName,
    'appRole': appRole,
    'debugMode': kDebugMode,
  };
  final backendReady = await BookingBackend.initialize();
  AppLog.setIntegration(
    'Booking backend',
    backendReady
        ? 'CONNECTED · AUTHENTICATION REQUIRED'
        : BookingBackend.isConfigured
            ? 'INITIALIZATION ERROR'
            : 'CONFIGURATION MISSING · DEMO MODE',
    'Supabase URL and public anon key are supplied through build-time dart-define values.',
  );
  await AppearanceController.load();
  FramePerformanceMonitor.start();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.add('FLUTTER UI ERROR', '${details.exceptionAsString()} | ${details.stack ?? ''}');
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.add('UNHANDLED APP ERROR', '$error | $stack');
    return true;
  };
  AppLog.add('Запуск приложения', AppLog.platformLabel);
  runApp(const BookingApp());
}

class AppearanceController {
  static const _key = 'booking_home_appearance_v1';
  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.dark);

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_key);
      mode.value = switch (value) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };
    } catch (e) {
      AppLog.add('Настройки оформления', 'Не удалось загрузить тему: $e');
    }
  }

  static Future<void> set(ThemeMode value) async {
    mode.value = value;
    final stored = switch (value) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      _ => 'dark',
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, stored);
      AppLog.userAction('Настройки оформления', 'Выбрана тема: $stored');
    } catch (e) {
      AppLog.add('Ошибка сохранения темы', e.toString());
    }
  }

  static Future<void> showChooser(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (context, selected, _) => AlertDialog(
          title: const Text('Тема оформления'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            RadioListTile<ThemeMode>(
              value: ThemeMode.dark, groupValue: selected,
              title: const Text('Тёмная'),
              onChanged: (v) { if (v != null) { set(v); Navigator.pop(dialogContext); } },
            ),
            RadioListTile<ThemeMode>(
              value: ThemeMode.light, groupValue: selected,
              title: const Text('Светлая'),
              onChanged: (v) { if (v != null) { set(v); Navigator.pop(dialogContext); } },
            ),
            RadioListTile<ThemeMode>(
              value: ThemeMode.system, groupValue: selected,
              title: const Text('Как на устройстве'),
              onChanged: (v) { if (v != null) { set(v); Navigator.pop(dialogContext); } },
            ),
          ]),
        ),
      ),
    );
  }
}

class BookingApp extends StatelessWidget {
  const BookingApp({super.key});
  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final accent = lime;
    final base = ThemeData(
      brightness: brightness,
      platform: TargetPlatform.iOS,
      fontFamily: 'Inter',
      splashFactory: NoSplash.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
        },
      ),
      scaffoldBackgroundColor: dark ? bg : const Color(0xFFF3F5F8),
      cardColor: dark ? panel : Colors.white.withValues(alpha: .94),
      dividerColor: dark ? Colors.white12 : const Color(0xFFDCE2EA),
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: brightness),
      focusColor: accent.withValues(alpha: .18),
      useMaterial3: true,
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: dark ? bg : const Color(0xFFF3F5F8),
        indicatorColor: dark ? const Color(0xFF29374A) : const Color(0xFFDCE8F8),
        selectedIconTheme: IconThemeData(color: accent),
        unselectedIconTheme: IconThemeData(color: dark ? muted : const Color(0xFF667085)),
        selectedLabelTextStyle: TextStyle(color: accent, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: TextStyle(color: dark ? muted : const Color(0xFF667085)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xE6162232) : const Color(0xFFF8FAFC),
        indicatorColor: dark ? const Color(0xFF34475D) : const Color(0xFFDCE8F8),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          color: states.contains(WidgetState.selected) ? accent : (dark ? muted : const Color(0xFF667085)),
          fontSize: 11,
        )),
      ),
    );
    return base;
  }
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: AppearanceController.mode,
    builder: (context, mode, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: isOwnerBuild ? 'BOOKING HOME PREMIUM — Owner' : 'BOOKING HOME PREMIUM',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: mode,
      scrollBehavior: const CupertinoScrollBehavior(),
      builder: (context, child) => GlobalDiagnosticsInput(child: child ?? const SizedBox.shrink()),
      home: const HomePage(),
    ),
  );
}

class Stay {
  final String title, place, displayPrice, details;
  final String description;
  final int nightlyRateUzs;
  final Color color;
  final String imageAsset;
  final String? backendId;
  final String? backendOwnerId;
  final int maxGuests;
  final List<String> photoUrls;
  final List<Map<String, String>> amenities;
  const Stay(this.title, this.place, this.nightlyRateUzs, this.displayPrice, this.details, this.color, this.imageAsset, {
    this.backendId,
    this.backendOwnerId,
    this.maxGuests = 8,
    this.photoUrls = const [],
    this.amenities = const [],
    this.description = '',
  });
}

ImageProvider _apartmentImageProvider(String source) =>
    source.startsWith('https://') ? NetworkImage(source) : AssetImage(source);

IconData _amenityIconFor(String key) => switch (key) {
  'wifi' => CupertinoIcons.wifi,
  'parking' => CupertinoIcons.car,
  'air_conditioning' => CupertinoIcons.snow,
  'tv' => CupertinoIcons.tv,
  'kitchen' => CupertinoIcons.house,
  'washer' => CupertinoIcons.drop,
  'balcony' => CupertinoIcons.sun_max,
  'pool' => CupertinoIcons.water,
  'workspace' => CupertinoIcons.desktopcomputer,
  'pets_allowed' => CupertinoIcons.paw,
  'heating' => CupertinoIcons.flame,
  'breakfast' => CupertinoIcons.sunrise,
  _ => CupertinoIcons.check_mark,
};
List<Map<String, Object?>> parseProductRequestItems(String value) {
  final rawItems = value
      .split(RegExp(r'[,;\n]+'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);
  final parsed = <Map<String, Object?>>[];
  for (final raw in rawItems) {
    final match = RegExp(r'^(.*?)(?:\s*[xх×]\s*(\d+))?$').firstMatch(raw);
    final name = (match?.group(1) ?? raw).trim();
    if (name.isEmpty) continue;
    final quantity = int.tryParse(match?.group(2) ?? '') ?? 1;
    parsed.add({'name': name, 'quantity': quantity});
  }
  return parsed;
}

String _groupThousands(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return value < 0 ? '-$out' : out.toString();
}

const stays = [
  Stay('Апартаменты Registan', 'Бухара · ул. Регистан', 500000, '\u002450', '4.9 · 124 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-1-main.JPG'),
  Stay('Апартаменты Ark', 'Бухара · Старый город', 600000, '\u002460', '4.8 · 96 отзывов', Color(0xFF253B5D), 'assets/apartments/apartment-2-main.JPG'),
  Stay('Апартаменты Lyabi House', 'Бухара · Ляби-Хауз', 450000, '\u002445', '4.7 · 82 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-3-main.JPG'),
  Stay('Апартаменты Mirzo Ulugbek', 'Бухара · Центр', 550000, '\u002455', '4.9 · 101 отзыв', Color(0xFF253B5D), 'assets/apartments/apartment-4-main.JPG'),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final bool owner = isOwnerBuild;
  int tab = isOwnerBuild ? 3 : 0;
  final reservations = <String>[];
  List<Stay> _stays = stays;
  bool _catalogLoading = false;
  bool _showWelcome = !isOwnerBuild;

  @override
  void initState() {
    super.initState();
    _loadLiveCatalogue();
  }

  Future<void> _loadLiveCatalogue() async {
    if (!BookingBackend.isInitialized) return;
    setState(() => _catalogLoading = true);
    try {
      final remote = await BookingBackend.loadActiveApartments();
      if (!mounted || remote.isEmpty) return;
      _stays = remote.asMap().entries.map((entry) {
        final item = entry.value;
        final local = stays[entry.key % stays.length];
        final grouped = _groupThousands(item.nightlyPrice);
        final label = item.currency.toUpperCase() == 'UZS' ? '$grouped сум' : '$grouped ${item.currency}';
        final reviewSummary = item.reviewCount > 0 && item.rating != null
            ? '${item.rating!.toStringAsFixed(1)} · ${item.reviewCount} отзывов'
            : local.details;
        return Stay(item.title, 'Бухара · Узбекистан', item.nightlyPrice, label,
          reviewSummary, local.color, local.imageAsset, backendId: item.id, backendOwnerId: item.ownerId,
          maxGuests: item.maxGuests, photoUrls: item.photoUrls, amenities: item.amenities,
          description: item.description);
      }).toList(growable: false);
      AppLog.setIntegration('Apartment catalogue', 'LIVE · ${_stays.length} LISTINGS', 'Loaded from Supabase.');
    } catch (e) {
      AppLog.add('Ошибка загрузки каталога', e.toString());
      AppLog.setIntegration('Apartment catalogue', 'LOAD ERROR', e.toString());
    } finally {
      if (mounted) setState(() => _catalogLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome) {
      return WelcomeStartPage(onContinue: () {
        AppLog.userAction('Welcome', 'Пользователь перешёл к каталогу квартир');
        setState(() => _showWelcome = false);
      });
    }
    final wide = MediaQuery.sizeOf(context).width >= 850;
    final pages = <Widget>[
      GuestPage(
        wide: wide,
        items: _stays,
        loading: _catalogLoading,
        onBook: book,
        onWeatherTap: () {
          AppLog.userAction('Главная погода', 'Открыт прогноз погоды в Бухаре');
          setState(() => tab = 1);
        },
      ),
      const WeatherPage(),
      BookingListPage(items: reservations),
      owner ? const OwnerPage() : const ProfilePage(),
      const ReportsPage(),
    ];
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Scaffold(
        body: Container(decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/backgrounds/main-background.JPG'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x99080D16), BlendMode.darken))), child: SafeArea(child: Column(children: [
          Expanded(child: Row(children: [
            if (wide) NavigationRail(
              selectedIndex: tab, onDestinationSelected: (v) { AppLog.userAction('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
              backgroundColor: bg, indicatorColor: const Color(0xFF29374A),
              labelType: NavigationRailLabelType.all, destinations: destinations(owner)),
            Expanded(child: pages[tab]),
          ])),
        ]))),
        bottomNavigationBar: wide ? null : NavigationBar(
          height: 70,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: tab, onDestinationSelected: (v) { AppLog.userAction('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
          backgroundColor: const Color(0xD9141D2B), indicatorColor: Colors.transparent,
          destinations: const [
            NavigationDestination(icon: Icon(CupertinoIcons.search), label: 'Поиск'),
            NavigationDestination(icon: Icon(CupertinoIcons.cloud), label: 'Погода'),
            NavigationDestination(icon: Icon(CupertinoIcons.ticket), label: 'Брони'),
            NavigationDestination(icon: Icon(CupertinoIcons.person), label: 'Профиль'),
            NavigationDestination(icon: Icon(CupertinoIcons.doc_text), label: 'Отчёты'),
          ],
        ),
      ),
    );
  }

  List<NavigationRailDestination> destinations(bool host) => const [
    NavigationRailDestination(icon: Icon(CupertinoIcons.search), label: Text('Поиск')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.cloud), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.ticket), label: Text('Брони')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.person), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.doc_text), label: Text('Отчёты')),
  ];

  void book(Stay stay) {
    AppLog.userAction('Открытие карточки квартиры', stay.title);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ApartmentDetailsPage(
      stay: stay,
      onBook: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingPage(
        stay: stay,
        onSave: (v) => setState(() => reservations.add(v)),
      ))),
    )));
  }
}

class WelcomeStartPage extends StatelessWidget {
  final VoidCallback onContinue;
  const WelcomeStartPage({super.key, required this.onContinue});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/backgrounds/welcome-screen.JPG',
          fit: BoxFit.cover,
          cacheWidth: (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context)).round().clamp(900, 2200).toInt(),
          errorBuilder: (_, __, ___) => const ColoredBox(color: bg),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x18000000), Color(0x33000000), Color(0xAA000000)],
              stops: [0, .55, 1],
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: SizedBox(
                width: double.infinity,
                child: CupertinoButton.filled(
                  onPressed: onContinue,
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: const Text('Продолжить',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 16,
                      fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFF34475D), border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(20)),
    child: const Text('DEMO', style: TextStyle(color: lime, fontSize: 10, fontWeight: FontWeight.bold)));
}

class Frame extends StatelessWidget {
  final Widget child;
  const Frame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 1180), child: child));
}

class HomeWeatherSnapshot {
  final int temperature;
  final int code;
  final bool isDay;

  const HomeWeatherSnapshot({
    required this.temperature,
    required this.code,
    required this.isDay,
  });
}

Future<HomeWeatherSnapshot?> loadHomeWeather() async {
  const cacheKey = 'booking_home_weather_home_bukhara';
  HomeWeatherSnapshot? cached;
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(cacheKey);
    if (raw != null) {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final temperature = data['temperature'];
      final code = data['code'];
      if (temperature is num && code is num) {
        cached = HomeWeatherSnapshot(
          temperature: temperature.round(),
          code: code.toInt(),
          isDay: data['isDay'] as bool? ?? true,
        );
      }
    }
  } catch (e) {
    AppLog.add('Ошибка чтения кеша погоды на главной', e.toString());
  }

  if (BookingBackend.isInitialized) {
    try {
      final data = await BookingBackend.loadYandexWeatherForecast(
        latitude: 39.7747,
        longitude: 64.4286,
        days: 1,
      );
      final snapshot = HomeWeatherSnapshot(
        temperature: (data['current'] as num).round(),
        code: (data['code'] as num).toInt(),
        isDay: data['isDay'] as bool? ?? true,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode({
        'temperature': snapshot.temperature,
        'code': snapshot.code,
        'isDay': snapshot.isDay,
      }));
      AppLog.setIntegration('Weather API', 'YANDEX WEATHER', 'Bukhara current weather · cached');
      return snapshot;
    } catch (e) {
      AppLog.add('Yandex Weather недоступен на главном экране · резервный источник', e.toString());
    }
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '39.7747',
      'longitude': '64.4286',
      'current': 'temperature_2m,weather_code,is_day',
      'timezone': 'auto',
    });
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Open-Meteo HTTP ${response.statusCode}');
    }
    final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    final snapshot = HomeWeatherSnapshot(
      temperature: (current['temperature_2m'] as num).round(),
      code: (current['weather_code'] as num).toInt(),
      isDay: (current['is_day'] as num?)?.toInt() != 0,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode({
        'temperature': snapshot.temperature,
        'code': snapshot.code,
        'isDay': snapshot.isDay,
      }));
    } catch (e) {
      AppLog.add('Ошибка сохранения кеша погоды на главной', e.toString());
    }
    AppLog.setIntegration('Weather API', 'OPEN-METEO FALLBACK', 'Bukhara current weather · cache enabled');
    return snapshot;
  } catch (e) {
    AppLog.add('Ошибка обновления погоды на главной', 'Бухара | $e');
    return cached;
  } finally {
    client.close(force: true);
  }
}

class HomeWeatherChip extends StatefulWidget {
  final VoidCallback onTap;
  final Future<HomeWeatherSnapshot?> Function()? loadWeather;

  const HomeWeatherChip({
    super.key,
    required this.onTap,
    this.loadWeather,
  });

  @override
  State<HomeWeatherChip> createState() => _HomeWeatherChipState();
}

class _HomeWeatherChipState extends State<HomeWeatherChip> with WidgetsBindingObserver {
  HomeWeatherSnapshot? _weather;
  bool _loading = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final loader = widget.loadWeather ?? loadHomeWeather;
      final value = await loader();
      if (mounted && value != null) setState(() => _weather = value);
    } catch (e) {
      AppLog.add('Ошибка отображения погоды на главной', e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final temperature = _weather?.temperature;
    final temperatureLabel = temperature == null
        ? '—°'
        : '${temperature > 0 ? '+' : ''}$temperature°';
    final emoji = _weather == null
        ? '☁️'
        : weatherEmojiForCode(_weather!.code, isDay: _weather!.isDay);

    return Semantics(
      button: true,
      label: 'Открыть погоду в Бухаре. Температура: $temperatureLabel',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x55313D54),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 7),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(temperatureLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Text('Бухара', style: TextStyle(color: Colors.white70, fontSize: 9)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class GuestPage extends StatelessWidget {
  final bool wide;
  final ValueChanged<Stay> onBook;
  final List<Stay> items;
  final bool loading;
  final VoidCallback onWeatherTap;

  const GuestPage({
    super.key,
    required this.wide,
    required this.items,
    required this.loading,
    required this.onBook,
    required this.onWeatherTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 390;
    return Frame(child: ListView(
      padding: EdgeInsets.fromLTRB(compact ? 13 : 18, 8, compact ? 13 : 18, 18),
      children: [
        Row(children: [
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('BOOKING HOME', style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            Text('Private Apartments in Uzbekistan', style: TextStyle(color: Colors.white70, fontSize: 9)),
          ])),
          HomeWeatherChip(onTap: onWeatherTap),
        ]),
        const SizedBox(height: 18),
        const Padding(
          padding: EdgeInsets.only(left: 2, right: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Добро пожаловать в Бухару!',
                style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 23,
                  height: 1.08, fontWeight: FontWeight.w800, color: Colors.white)),
              SizedBox(height: 6),
              Text('Комфортные апартаменты для вашего отдыха',
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.3)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (loading) const Padding(padding: EdgeInsets.only(bottom: 10), child: LinearProgressIndicator()),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth < 340 ? 1 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: columns == 1 ? 1.35 : .98,
            ),
            itemBuilder: (context, index) => StayCard(
              stay: items[index],
              onTap: () {
                AppLog.userAction('Нажатие карточки квартиры', items[index].title);
                onBook(items[index]);
              },
            ),
          );
        }),
      ],
    ));
  }
}
class _PhotoAction extends StatelessWidget {
  final IconData icon; final VoidCallback onTap; final bool active;
  const _PhotoAction({required this.icon, required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x99131B2A), shape: const CircleBorder(),
    child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
      child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 19, color: active ? const Color(0xFFFF5577) : Colors.white))),
  );
}

class _AmenityIcon extends StatelessWidget {
  final IconData icon; final String label;
  const _AmenityIcon(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 42, height: 42, decoration: BoxDecoration(
      color: const Color(0x66313D54), borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: .12))),
      child: Icon(icon, size: 20, color: Colors.white)),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(fontSize: 8, color: Colors.white70)),
  ]);
}

class ApartmentDetailsPage extends StatefulWidget {
  final Stay stay;
  final VoidCallback onBook;
  const ApartmentDetailsPage({super.key, required this.stay, required this.onBook});
  @override
  State<ApartmentDetailsPage> createState() => _ApartmentDetailsPageState();
}

class _ApartmentDetailsPageState extends State<ApartmentDetailsPage> {
  bool favorite = false;
  void _openPhotoGallery(List<String> photos, int initialIndex) {
    AppLog.userAction('Галерея квартиры', 'Открыт просмотр фото ${initialIndex + 1} из ${photos.length} · ${widget.stay.title}');
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ApartmentPhotoViewer(
        photos: photos,
        initialIndex: initialIndex,
        apartmentTitle: widget.stay.title,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final apartmentNumber = widget.stay.imageAsset.split('apartment-').last.split('-').first;
    final gallery = widget.stay.photoUrls.isNotEmpty ? widget.stay.photoUrls : [
      'assets/apartments/apartment-$apartmentNumber-main.JPG',
      'assets/apartments/apartment-$apartmentNumber-2.JPG',
      'assets/apartments/apartment-$apartmentNumber-3.JPG',
      'assets/apartments/apartment-$apartmentNumber-interior.JPG',
    ];
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(children: [
        const ColoredBox(color: bg),
        SafeArea(child: Frame(child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
            child: SizedBox(height: MediaQuery.sizeOf(context).width > 700 ? 360 : 250,
              child: Stack(fit: StackFit.expand, children: [
                PageView.builder(
                  itemCount: gallery.length,
                  itemBuilder: (context, index) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openPhotoGallery(gallery, index),
                    child: Image(image: _apartmentImageProvider(gallery[index]), fit: BoxFit.cover, cacheWidth: 1600,
                    errorBuilder: (_, __, ___) => Container(color: panel,
                      child: const Center(child: Icon(Icons.apartment, size: 56, color: muted))),
                    ),
                  ),
                ),
                IgnorePointer(child: DecoratedBox(decoration: const BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0x55000000), Color(0x00000000), Color(0xD9000000)],
                  stops: [0, .42, 1],
                )))),
                Positioned(left: 8, right: 8, top: 4, child: Row(children: [
                  _PhotoAction(icon: Icons.arrow_back, onTap: () => Navigator.maybePop(context)),
                  const Spacer(),
                  _PhotoAction(icon: favorite ? Icons.favorite : Icons.favorite_border,
                    onTap: () => setState(() => favorite = !favorite), active: favorite),
                  const SizedBox(width: 7),
                  _PhotoAction(icon: Icons.ios_share, onTap: () => Share.share('${widget.stay.title} · ${widget.stay.place}')),
                ])),
                Positioned(left: 17, right: 17, bottom: 17, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.stay.title, style: const TextStyle(fontFamily: 'Manrope', fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 5),
                    if (widget.stay.details.isNotEmpty)
                      Row(children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 16),
                        const SizedBox(width: 4),
                        Text(widget.stay.details, style: const TextStyle(color: Colors.white, fontSize: 11)),
                      ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.location_on_outlined, color: Colors.white70, size: 14),
                      const SizedBox(width: 4),
                      Text(widget.stay.place, style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ]),
                  ],
                )),
              ]),
            ),
          )),
          SliverPadding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 120),
            sliver: SliverList(delegate: SliverChildListDelegate([
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: widget.stay.amenities.isNotEmpty
                  ? widget.stay.amenities.map((item) => Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: _AmenityIcon(
                        _amenityIconFor(item['key'] ?? ''),
                        item['label'] ?? 'Удобства',
                      ),
                    )).toList(growable: false)
                  : widget.stay.backendId == null
                    ? const [
                        _AmenityIcon(Icons.wifi, 'Wi-Fi'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.directions_car_filled_outlined, 'Парковка'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.ac_unit, 'Кондиционер'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.tv, 'ТВ'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.pets_outlined, 'Удобства'),
                      ]
                    : const [Text('Удобства пока не указаны', style: TextStyle(color: muted, fontSize: 11))]),
              ),
              const SizedBox(height: 18),
              const Text('Галерея', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SizedBox(height: 92, child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gallery.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) => GestureDetector(
                  onTap: () => _openPhotoGallery(gallery, index),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: AspectRatio(aspectRatio: 1.35, child: Image(image: _apartmentImageProvider(gallery[index]), fit: BoxFit.cover, cacheWidth: 640,
                      errorBuilder: (_, __, ___) => Container(color: panel,
                        child: const Icon(Icons.image_not_supported_outlined, color: muted)))),
                  ),
                ),
              )),
              const SizedBox(height: 22),
              const Text('Описание', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(widget.stay.description.isNotEmpty
                  ? widget.stay.description
                  : widget.stay.backendId == null
                    ? 'Частные апартаменты в Бухаре. Подробные сведения об объекте уточняются.'
                    : 'Описание квартиры пока не добавлено владельцем.',
                style: const TextStyle(color: muted, height: 1.55)),
              const SizedBox(height: 20),
              const Text('Отзывы', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const InfoPanel('Рейтинг из каталога', 'Показатель пока хранится в исходной карточке. Подключение подтверждённых отзывов и автоматический пересчёт рейтинга ещё не выполнены.'),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ApartmentReviewsPage(stay: widget.stay))),
                icon: const Icon(Icons.rate_review_outlined), label: const Text('Открыть отзывы'),
              ),
            ]))),
        ]))),
        Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: Container(
          padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
          decoration: BoxDecoration(color: const Color(0xEE141D2B),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .12)))),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('от ' + widget.stay.displayPrice, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const Text('за ночь', style: TextStyle(color: muted, fontSize: 11)),
            ])),
            FilledButton(onPressed: widget.onBook,
              style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15)),
              child: const Text('Забронировать')),
          ]),
        ))),
      ]),
    );
  }
}

class ApartmentPhotoViewer extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final String apartmentTitle;
  const ApartmentPhotoViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
    required this.apartmentTitle,
  });

  @override
  State<ApartmentPhotoViewer> createState() => _ApartmentPhotoViewerState();
}

class _ApartmentPhotoViewerState extends State<ApartmentPhotoViewer> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) => Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Image(
                  image: _apartmentImageProvider(widget.photos[index]),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  cacheWidth: (MediaQuery.sizeOf(context).width *
                    MediaQuery.devicePixelRatioOf(context)).round().clamp(800, 2400).toInt(),
                  errorBuilder: (_, __, ___) => const Icon(
                    CupertinoIcons.photo, color: Colors.white54, size: 64),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8, left: 12, right: 12,
            child: Row(
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 23),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.photos.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 18, right: 18, bottom: 16,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  widget.apartmentTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ReviewDraft {
  final int rating;
  final String comment;
  const ReviewDraft(this.rating, this.comment);
}

class ApartmentReviewsPage extends StatefulWidget {
  final Stay stay;
  const ApartmentReviewsPage({super.key, required this.stay});
  @override
  State<ApartmentReviewsPage> createState() => _ApartmentReviewsPageState();
}

class _ApartmentReviewsPageState extends State<ApartmentReviewsPage> {
  List<Map<String, dynamic>> _reviews = const [];
  bool _loading = false;
  bool _canReview = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (!BookingBackend.isInitialized || widget.stay.backendId == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      _reviews = await BookingBackend.loadApartmentReviews(widget.stay.backendId!);
      if (BookingBackend.currentUser != null) {
        _canReview = await BookingBackend.reviewableReservationId(widget.stay.backendId!) != null;
      } else {
        _canReview = false;
      }
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка загрузки отзывов', e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openReviewForm() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null || widget.stay.backendId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Чтобы оставить отзыв, войдите в аккаунт после подключения сервера.')),
      );
      return;
    }
    try {
      final reservationId = await BookingBackend.reviewableReservationId(widget.stay.backendId!);
      if (reservationId == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Отзыв доступен после завершённого проживания.')),
        );
        return;
      }
      final controller = TextEditingController();
      int rating = 5;
      String? validationError;
      final draft = await showDialog<ReviewDraft>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1B2437),
            title: const Text('Оставить отзыв'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Ваша оценка', style: TextStyle(color: muted, fontSize: 12)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setDialogState(() => rating = index + 1),
                  icon: Icon(Icons.star_rounded, color: index < rating ? const Color(0xFFFFC84A) : Colors.white24, size: 28),
                ))),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Ваш комментарий (от 10 символов)'),
              ),
              if (validationError != null)
                Text(validationError!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11)),
            ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
              FilledButton(
                onPressed: () {
                  final comment = controller.text.trim();
                  if (comment.length < 10) {
                    setDialogState(() => validationError = 'Добавьте не менее 10 символов.');
                    return;
                  }
                  Navigator.pop(dialogContext, ReviewDraft(rating, comment));
                },
                child: const Text('Отправить'),
              ),
            ],
          ),
        ),
      );
      controller.dispose();
      if (draft == null) return;
      final reviewId = await BookingBackend.submitApartmentReview(
        reservationId: reservationId,
        rating: draft.rating,
        comment: draft.comment,
      );
      AppLog.add('Отзыв отправлен', 'Квартира: ${widget.stay.title} · ID: $reviewId');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Спасибо! Ваш подтверждённый отзыв опубликован.')),
      );
      await _loadReviews();
    } catch (e) {
      AppLog.add('Ошибка отправки отзыва', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить отзыв: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.stay.details.split(' · ');
    final demoRating = parts.isNotEmpty ? parts.first : '—';
    final demoCount = parts.length > 1 ? parts[1] : 'Демо-данные';
    final average = _reviews.isEmpty
        ? demoRating
        : (_reviews.map((row) => (row['rating'] as num?)?.toDouble() ?? 0)
            .reduce((a, b) => a + b) / _reviews.length).toStringAsFixed(1);
    final count = _reviews.isEmpty ? demoCount : '${_reviews.length} отзывов';
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          Row(children: [
            IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
            const Expanded(child: Text('Отзывы', textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
            IconButton(onPressed: _loadReviews, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
          ]),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) InfoPanel('Не удалось загрузить отзывы', _error!),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: .09))),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 27),
                const SizedBox(width: 7),
                Text(average, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              ]),
              Text(_reviews.isEmpty ? 'Демонстрационный рейтинг · $count' : 'на основе $count',
                style: const TextStyle(color: muted, fontSize: 10)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                Icon(Icons.star, color: index < (_reviews.isEmpty ? 5 : double.tryParse(average)!.round())
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 19))),
            ]),
          ),
          const SizedBox(height: 14),
          if (_reviews.isEmpty) Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Column(children: [
              const Icon(Icons.rate_review_outlined, size: 32, color: muted),
              const SizedBox(height: 9),
              const Text('Отзывы гостей', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Пока нет опубликованных комментариев. Демонстрационные звёзды сохраняются для тестирования; вымышленные имена и отзывы не показываются.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 10, height: 1.45)),
            ]),
          ) else ..._reviews.map((review) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(review['guest_display_name']?.toString() ?? 'Гость',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                Text(review['created_at']?.toString().split('T').first ?? '',
                  style: const TextStyle(color: muted, fontSize: 9)),
              ]),
              const SizedBox(height: 4),
              Row(children: List.generate(5, (index) => Icon(Icons.star_rounded,
                color: index < ((review['rating'] as num?)?.toInt() ?? 0)
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 14))),
              const SizedBox(height: 7),
              Text(review['comment']?.toString() ?? '', style: const TextStyle(fontSize: 11, height: 1.45)),
            ]),
          )),
        ])),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          decoration: BoxDecoration(color: const Color(0xEE151E2D),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
          child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
            onPressed: _canReview ? _openReviewForm : () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Отзыв доступен после завершённого проживания и входа в аккаунт.'))),
            style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
            child: const Text('Оставить отзыв'),
          )),
        ),
      ])),
    );
  }
}

class SearchPanel extends StatelessWidget {
  const SearchPanel({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('НАЙТИ ЖИЛЬЁ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.6)),
      const SizedBox(height: 14),
      const SearchInfo(Icons.location_on_outlined, 'Город', 'Бухара, Узбекистан'),
      const Divider(color: Colors.white12, height: 24),
      const Wrap(spacing: 26, runSpacing: 14, children: [
        SearchInfo(Icons.calendar_today_outlined, 'Заезд', 'Выбрать дату'),
        SearchInfo(Icons.event_available_outlined, 'Выезд', 'Выбрать дату'),
        SearchInfo(Icons.people_outline, 'Гости', '2 взрослых'),
      ]),
      const SizedBox(height: 15),
      FilledButton.icon(onPressed: () { AppLog.userAction('Поиск квартир', 'Нажата кнопка Найти квартиру'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Показаны тестовые квартиры'))); },
        icon: const Icon(Icons.search), label: const Text('Найти квартиру'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15))),
    ]));
}

class SearchInfo extends StatelessWidget {
  final IconData icon; final String title, value;
  const SearchInfo(this.icon, this.title, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: lime, size: 19), const SizedBox(width: 9),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 10)),
      Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  ]);
}

class StayCard extends StatelessWidget {
  final Stay stay; final VoidCallback onTap;
  const StayCard({super.key, required this.stay, required this.onTap});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(13),
    child: Material(
      color: const Color(0xAA1A2232),
      child: InkWell(
        onTap: onTap,
        child: Stack(fit: StackFit.expand, children: [
          Image(image: _apartmentImageProvider(
            stay.photoUrls.isNotEmpty ? stay.photoUrls.first : stay.imageAsset,
          ), fit: BoxFit.cover,
            cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round().clamp(500, 1600).toInt(),
            errorBuilder: (_, __, ___) => Container(color: stay.color)),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x33000000), Color(0xE8000000)],
              stops: [0, .42, 1]),
          )),
          Positioned(left: 9, right: 8, bottom: 9, child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(stay.title.replaceFirst('Апартаменты ', 'Апартаменты\n'),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Manrope', color: Colors.white, fontSize: 11, height: 1.08, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(children: [
                if (stay.details.isNotEmpty) ...[
                  const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 12),
                  const SizedBox(width: 3),
                  Expanded(child: Text(stay.details, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 9))),
                  const SizedBox(width: 6),
                ] else
                  const Expanded(child: Text('Рейтинг и отзывы',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white70, fontSize: 9))),
                Text('от ${stay.displayPrice}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
              ]),
            ],
          )),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            border: Border.all(color: Colors.white.withValues(alpha: .27), width: .8),
            borderRadius: BorderRadius.circular(13),
          ))),
        ]),
      ),
    ),
  );
}
class BookingPage extends StatefulWidget {
  final Stay stay; final ValueChanged<String> onSave;
  const BookingPage({super.key, required this.stay, required this.onSave});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  late DateTimeRange selectedDates;
  late DateTime visibleMonth;
  int guests = 1;
  final selected = <String>{};
  final Set<String> _unavailableDates = {};
  bool _availabilityLoading = false;
  final wishes = TextEditingController();
  final prices = {
    'Встреча и трансфер': 80000,
    'Обратный трансфер': 80000,
    'Поиск гида': 150000,
    'Автомобиль с водителем': 200000,
    'Продукты к приезду': 0,
  };
  int get nights => selectedDates.duration.inDays;
  int get extra => selected.fold(0, (sum, name) => sum + (prices[name] ?? 0));
  int get total => widget.stay.nightlyRateUzs * nights + extra;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
    selectedDates = DateTimeRange(start: start, end: start.add(const Duration(days: 1)));
    visibleMonth = DateTime(start.year, start.month);
    _loadAvailability();
  }

  @override
  void dispose() { wishes.dispose(); super.dispose(); }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  bool _isUnavailable(DateTime date) => _unavailableDates.contains(_dateKey(date));

  bool _rangeContainsUnavailable(DateTime start, DateTime end) {
    var date = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (date.isBefore(last)) {
      if (_isUnavailable(date)) return true;
      date = date.add(const Duration(days: 1));
    }
    return false;
  }

  Future<void> _loadAvailability() async {
    final apartmentId = widget.stay.backendId;
    if (!BookingBackend.isInitialized || apartmentId == null) return;
    if (mounted) setState(() => _availabilityLoading = true);
    try {
      final today = DateTime.now();
      final periods = await BookingBackend.loadApartmentUnavailablePeriods(
        apartmentId: apartmentId,
        from: DateTime(today.year, today.month, today.day),
        to: DateTime(today.year + 1, today.month, today.day),
      );
      final dates = <String>{};
      for (final period in periods) {
        final start = DateTime.parse(period['check_in'].toString());
        final end = DateTime.parse(period['check_out'].toString());
        var day = DateTime(start.year, start.month, start.day);
        final last = DateTime(end.year, end.month, end.day);
        while (day.isBefore(last)) {
          dates.add(_dateKey(day));
          day = day.add(const Duration(days: 1));
        }
      }
      if (mounted) setState(() {
        _unavailableDates
          ..clear()
          ..addAll(dates);
        if (_isUnavailable(selectedDates.start)) {
          var candidate = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
          var attempts = 0;
          while (_isUnavailable(candidate) && attempts < 365) {
            candidate = candidate.add(const Duration(days: 1));
            attempts++;
          }
          if (!_isUnavailable(candidate)) {
            selectedDates = DateTimeRange(
              start: candidate,
              end: candidate.add(const Duration(days: 1)),
            );
            visibleMonth = DateTime(candidate.year, candidate.month);
          }
        }
      });
      AppLog.setIntegration('Apartment availability', 'LIVE · ${dates.length} OCCUPIED DAYS');
    } catch (e) {
      AppLog.add('Ошибка загрузки доступности квартиры', e.toString());
      AppLog.setIntegration('Apartment availability', 'LOAD ERROR', e.toString());
    } finally {
      if (mounted) setState(() => _availabilityLoading = false);
    }
  }

  void _selectDate(DateTime date) {
    if (!date.isAfter(DateTime.now()) ||
        date.month != visibleMonth.month || date.year != visibleMonth.year) return;
    final choosingStart = date.isBefore(selectedDates.start) ||
        DateUtils.isSameDay(date, selectedDates.start);
    if (choosingStart && _isUnavailable(date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Эта дата уже занята. Выберите другой заезд.')),
      );
      return;
    }
    if (!choosingStart && _rangeContainsUnavailable(selectedDates.start, date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выбранный период пересекается с занятой датой.')),
      );
      return;
    }
    setState(() {
      if (choosingStart) {
        selectedDates = DateTimeRange(start: date, end: date.add(const Duration(days: 1)));
      } else {
        selectedDates = DateTimeRange(start: selectedDates.start, end: date);
      }
    });
    AppLog.userAction('Выбор даты', 'Заезд: ${selectedDates.start.toIso8601String()} · Выезд: ${selectedDates.end.toIso8601String()}');
  }

  String _monthName(DateTime date) {
    const months = ['Январь','Февраль','Март','Апрель','Май','Июнь','Июль','Август','Сентябрь','Октябрь','Ноябрь','Декабрь'];
    return '${months[date.month - 1]} ${date.year}';
  }

  Future<void> _finishBooking(Set<String> services, String serviceDetails) async {
    final serviceNote = services.isEmpty
        ? ''
        : 'Запрошенные услуги (ожидают согласования владельцем): ${services.join(', ')}';
    final note = [wishes.text.trim(), serviceDetails.trim(), serviceNote]
        .where((part) => part.isNotEmpty)
        .join('\n');
    try {
      if (BookingBackend.isInitialized) {
        if (BookingBackend.currentUser == null) {
          throw StateError('Сначала войдите в аккаунт в разделе «Профиль».');
        }
        if (widget.stay.backendId == null) {
          throw StateError('Эта квартира пока не синхронизирована с серверным каталогом.');
        }
        final reservationId = await BookingBackend.createReservation(
          apartmentId: widget.stay.backendId!,
          checkIn: selectedDates.start,
          checkOut: selectedDates.end,
          guestCount: guests,
          guestNote: note,
        );
        final productRequested = services.any((item) => item.toLowerCase().contains('продукт'));
        final serviceSelections = services.where((item) => !item.toLowerCase().contains('продукт')).toList();
        String serviceResult = services.isEmpty ? 'не выбраны' : 'ожидают передачи';
        final serviceIssues = <String>[];

        if (serviceSelections.isNotEmpty && widget.stay.backendOwnerId != null) {
          try {
            final catalogue = await BookingBackend.loadAvailableServices(widget.stay.backendOwnerId!);
            final requested = <Map<String, dynamic>>[];
            final usedServiceIds = <String>{};
            for (final selection in serviceSelections) {
              final name = selection.toLowerCase();
              final candidates = name.contains('гид')
                  ? ['гид', 'экскурс', 'guide']
                  : ['водител', 'трансфер', 'driver', 'transfer', 'авто'];
              BookingService? match;
              for (final item in catalogue) {
                final serviceName = item.name.toLowerCase();
                if (!usedServiceIds.contains(item.id) && candidates.any(serviceName.contains)) {
                  match = item;
                  break;
                }
              }
              if (match != null) {
                usedServiceIds.add(match.id);
                requested.add({
                  'service_id': match.id,
                  'quantity': 1,
                  'details': serviceDetails.trim().isEmpty ? wishes.text.trim() : serviceDetails.trim(),
                });
              }
            }
            if (requested.isNotEmpty) {
              await BookingBackend.selectReservationServices(
                reservationId: reservationId,
                items: requested,
              );
              serviceResult = 'услуги переданы владельцу на согласование';
            }
            if (requested.length != serviceSelections.length) {
              serviceIssues.add('Не все выбранные услуги найдены в серверном каталоге.');
            }
          } catch (e) {
            serviceIssues.add('Услуги: $e');
            AppLog.add('Ошибка передачи услуг владельцу', e.toString());
          }
        } else if (serviceSelections.isNotEmpty) {
          serviceIssues.add('Не найден владелец квартиры для привязки услуг.');
        }

        if (productRequested) {
          final match = RegExp(r'Продукты к приезду:\s*([\s\S]+)', caseSensitive: false)
              .firstMatch(serviceDetails);
          final items = parseProductRequestItems(match?.group(1) ?? '');
          if (items.isEmpty) {
            serviceIssues.add('Укажите список продуктов в разделе «Магазин».');
          } else {
            try {
              final orderId = await BookingBackend.createGroceryOrder(
                reservationId: reservationId,
                items: items,
              );
              serviceResult = serviceResult == 'не выбраны'
                  ? 'список продуктов отправлен владельцу'
                  : '$serviceResult; список продуктов отправлен владельцу';
              AppLog.add('Создан запрос продуктов', 'Заказ: $orderId · Бронь: $reservationId');
            } catch (e) {
              serviceIssues.add('Продукты: $e');
              AppLog.add('Ошибка создания запроса продуктов', e.toString());
            }
          }
        }
        final serviceIssue = serviceIssues.isEmpty ? null : serviceIssues.join(' ');
        AppLog.add('Создана серверная заявка', 'ID: $reservationId · ${widget.stay.title}');
        widget.onSave('ЗАЯВКА · $reservationId · ${widget.stay.title} · ${selectedDates.start.toIso8601String()} — ${selectedDates.end.toIso8601String()} · $nights ноч. · $guests гостей · Услуги: $serviceResult');
        if (serviceIssue != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Заявка создана. Услуги не все переданы: $serviceIssue')),
          );
        }
      } else {
        AppLog.add('Создание DEMO-брони', 'Объект: ${widget.stay.title}; заезд: ${selectedDates.start}; выезд: ${selectedDates.end}; ночей: $nights; гостей: $guests; сумма: $total UZS; услуги: ${services.join(', ')}');
        widget.onSave('DEMO · ${widget.stay.title} · ${selectedDates.start.toIso8601String()} — ${selectedDates.end.toIso8601String()} · $nights ноч. · $guests гостей · Итого: $total UZS · Услуги: ${services.join(', ')}' +
          (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
      }
      if (!mounted) return;
      Navigator.pop(context);
      Navigator.pop(context);
    } catch (e) {
      AppLog.add('Ошибка оформления бронирования', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Бронирование не создано: $e')),
      );
    }
  }

  Widget _calendar() {
    final firstWeekday = DateTime(visibleMonth.year, visibleMonth.month, 1).weekday - 1;
    final daysInMonth = DateUtils.getDaysInMonth(visibleMonth.year, visibleMonth.month);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
      decoration: BoxDecoration(
        color: const Color(0xB820293B),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withValues(alpha: .10)),
      ),
      child: Column(children: [
        Row(children: [
          const Expanded(child: Text('Выберите даты',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w700))),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month - 1)),
            icon: const Icon(Icons.chevron_left, size: 18),
          ),
          Text(_monthName(visibleMonth), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month + 1)),
            icon: const Icon(Icons.chevron_right, size: 18),
          ),
        ]),
        if (_availabilityLoading)
          const Padding(padding: EdgeInsets.only(bottom: 5),
            child: LinearProgressIndicator(minHeight: 2)),
        if (BookingBackend.isInitialized && widget.stay.backendId != null)
          const Padding(padding: EdgeInsets.only(bottom: 6),
            child: Text('Занятые даты отмечены серым · проверка доступности с сервера',
              style: TextStyle(color: muted, fontSize: 9))),
        const SizedBox(height: 5),
        Row(children: [
          'Пн','Вт','Ср','Чт','Пт','Сб','Вс'
        ].map((day) => Expanded(child: Center(child: Text(day,
          style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w600))))).toList()),
        const SizedBox(height: 7),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7, mainAxisSpacing: 3, crossAxisSpacing: 2, childAspectRatio: 1.2,
          ),
          itemBuilder: (context, index) {
            final day = index - firstWeekday + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = DateTime(visibleMonth.year, visibleMonth.month, day);
            final start = DateUtils.isSameDay(date, selectedDates.start);
            final end = DateUtils.isSameDay(date, selectedDates.end);
            final inRange = date.isAfter(selectedDates.start) && date.isBefore(selectedDates.end);
            final unavailable = _isUnavailable(date);
            final canCheckout = date.isAfter(selectedDates.start) &&
                !_rangeContainsUnavailable(selectedDates.start, date);
            final disabled = !date.isAfter(DateTime.now()) || (unavailable && !canCheckout);
            return Center(child: Material(
              color: start || end ? lime : inRange ? const Color(0x554078F8) : unavailable ? const Color(0x553B4658) : Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: disabled ? null : () => _selectDate(date),
                child: SizedBox(width: 31, height: 31, child: Center(child: Text('$day',
                  style: TextStyle(
                    color: start || end ? Colors.white : unavailable ? Colors.white54 : disabled ? Colors.white30 : Colors.white,
                    fontSize: 11, fontWeight: start || end ? FontWeight.w800 : FontWeight.w500,
                  ),
                ))),
              ),
            ));
          },
        ),
      ]),
    );
  }

  Widget _serviceTile(String title, String subtitle, IconData icon, bool value, ValueChanged<bool> onChanged) =>
    Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: const Color(0x99242F43),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .09)),
      ),
      child: Material(color: Colors.transparent, child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: lime,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        secondary: Container(
          width: 38, height: 38,
          decoration: BoxDecoration(color: const Color(0x553D67B8), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: const TextStyle(color: muted, fontSize: 9)),
      )),
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 18), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
          const Expanded(child: Text('Бронирование', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 8),
        _calendar(),
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(color: const Color(0xB820293B), borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withValues(alpha: .10))),
          child: Row(children: [
            const Text('Гости', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests > 1 ? () => setState(() => guests--) : null,
              icon: const Icon(Icons.remove_circle_outline, size: 21),
            ),
            Text('$guests ${guests == 1 ? 'гость' : 'гостей'}', style: const TextStyle(fontSize: 11)),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests < widget.stay.maxGuests ? () => setState(() => guests++) : null,
              icon: const Icon(Icons.add_circle_outline, size: 21),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Дополнительные услуги', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        _serviceTile('Магазин', 'Продукты и товары к приезду', Icons.shopping_cart_outlined,
          selected.contains('Продукты к приезду'), (v) => setState(() => v ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду'))),
        _serviceTile('Водитель', 'Трансфер и поездки по городу', selected.contains('Автомобиль с водителем') ? Icons.directions_car_filled : Icons.directions_car_outlined,
          selected.contains('Встреча и трансфер') || selected.contains('Автомобиль с водителем'), (v) => setState(() {
            if (v) { selected.add('Встреча и трансфер'); }
            else { selected.remove('Встреча и трансфер'); selected.remove('Обратный трансфер'); selected.remove('Автомобиль с водителем'); }
          })),
        _serviceTile('Гид', 'Экскурсии по Бухаре', Icons.tour_outlined,
          selected.contains('Поиск гида'), (v) => setState(() => v ? selected.add('Поиск гида') : selected.remove('Поиск гида'))),
        if (selected.contains('Продукты к приезду'))
          Padding(padding: const EdgeInsets.only(top: 4), child: TextField(
            controller: wishes, maxLines: 2,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Что подготовить к приезду?',
              filled: true, fillColor: const Color(0x99242F43),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            ),
          )),
      ])),
      Container(
        padding: const EdgeInsets.fromLTRB(17, 10, 17, 10),
        decoration: BoxDecoration(color: const Color(0xEE151E2D),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
        child: SizedBox(width: double.infinity, height: 48, child: FilledButton(
          onPressed: () {
            AppLog.userAction('Переход к деталям сервиса',
              'Объект: ${widget.stay.title}; заезд: ${selectedDates.start}; выезд: ${selectedDates.end}; ночей: $nights; гостей: $guests');
            Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailsPage(
              stay: widget.stay,
              selectedServices: Set<String>.from(selected),
              onDone: (selection) {
                setState(() {
                  selected
                    ..clear()
                    ..addAll(selection.services);
                });
                _finishBooking(selection.services, selection.details);
              },
            )));
          },
          child: const Text('Продолжить', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        )),
      ),
    ])),
  );
}

class ServiceSelection {
  final Set<String> services;
  final String details;
  const ServiceSelection(this.services, this.details);
}

class ServiceDetailsPage extends StatefulWidget {
  final Stay stay;
  final Set<String> selectedServices;
  final ValueChanged<ServiceSelection> onDone;
  const ServiceDetailsPage({super.key, required this.stay, required this.selectedServices, required this.onDone});
  @override
  State<ServiceDetailsPage> createState() => _ServiceDetailsPageState();
}

class _ServiceDetailsPageState extends State<ServiceDetailsPage> {
  late final Set<String> selected;
  final _driverNotes = TextEditingController();
  final _productNotes = TextEditingController();
  String _tripType = 'Аэропорт';
  String _guideGender = 'Без предпочтения';
  DateTime? _pickupDate;
  TimeOfDay? _pickupTime;
  bool _returnTransfer = false;
  DateTime? _returnDate;
  TimeOfDay? _returnTime;

  bool get _driverSelected =>
      selected.contains('Встреча и трансфер') || selected.contains('Автомобиль с водителем');

  @override
  void initState() {
    super.initState();
    selected = Set<String>.from(widget.selectedServices);
  }

  @override
  void dispose() {
    _driverNotes.dispose();
    _productNotes.dispose();
    super.dispose();
  }

  Future<void> _chooseDate({required bool returning}) async {
    final now = DateTime.now();
    final initial = returning
        ? (_returnDate ?? _pickupDate ?? now.add(const Duration(days: 1)))
        : (_pickupDate ?? now.add(const Duration(days: 1)));
    final value = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(now.year, now.month, now.day)) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, now.month, now.day),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (returning) {
        _returnDate = value;
      } else {
        _pickupDate = value;
        if (_returnDate != null && !_returnDate!.isAfter(value)) {
          _returnDate = value.add(const Duration(days: 1));
        }
      }
    });
  }

  Future<void> _chooseTime({required bool returning}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: returning ? (_returnTime ?? TimeOfDay.now()) : (_pickupTime ?? TimeOfDay.now()),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (returning) {
        _returnTime = value;
      } else {
        _pickupTime = value;
      }
    });
  }

  String _dateLabel(DateTime? date) => date == null
      ? 'Выбрать дату'
      : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

  String _timeLabel(TimeOfDay? time) {
    if (time == null) return 'Выбрать время';
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _submit() {
    if (_driverSelected && (_pickupDate == null || _pickupTime == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите дату и время подачи автомобиля.')),
      );
      return;
    }
    if (_returnTransfer && _pickupDate != null && _returnDate != null && !_returnDate!.isAfter(_pickupDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Обратный трансфер должен быть позже подачи автомобиля.')),
      );
      return;
    }
    if (_returnTransfer && (_returnDate == null || _returnTime == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите дату и время обратного трансфера.')),
      );
      return;
    }
    final details = <String>[];
    if (_driverSelected) {
      details.add('Водитель: $_tripType; подача: ${_dateLabel(_pickupDate)} ${_timeLabel(_pickupTime)}; место/маршрут: ${_driverNotes.text.trim()}');
      if (_returnTransfer) {
        details.add('Обратный трансфер: ${_dateLabel(_returnDate)} ${_timeLabel(_returnTime)}');
      }
    }
    if (selected.contains('Поиск гида')) {
      details.add('Предпочтение по полу гида: $_guideGender');
    }
    if (selected.contains('Продукты к приезду') && _productNotes.text.trim().isNotEmpty) {
      details.add('Продукты к приезду: ${_productNotes.text.trim()}');
    }
    widget.onDone(ServiceSelection(Set<String>.from(selected), details.join('\n')));
  }

  Widget _service(IconData icon, String title, String subtitle, String keyName) {
    final active = selected.contains(keyName);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: .08))),
      child: Row(children: [
        Container(width: 38, height: 38,
          decoration: BoxDecoration(color: const Color(0x553B67B8), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, color: Colors.white, size: 20)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 9)),
        ])),
        const Text('по запросу', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: muted)),
        const SizedBox(width: 7),
        Switch(value: active, onChanged: (v) => setState(() {
          if (v) { selected.add(keyName); } else { selected.remove(keyName); }
        }), activeThumbColor: lime),
      ]),
    );
  }

  Widget _dateTimeRow({
    required String title,
    required DateTime? date,
    required TimeOfDay? time,
    required VoidCallback onDate,
    required VoidCallback onTime,
  }) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
    const SizedBox(height: 6),
    Row(children: [
      Expanded(child: OutlinedButton.icon(
        onPressed: onDate,
        icon: const Icon(Icons.calendar_today_outlined, size: 15),
        label: Text(_dateLabel(date), style: const TextStyle(fontSize: 10)),
      )),
      const SizedBox(width: 7),
      Expanded(child: OutlinedButton.icon(
        onPressed: onTime,
        icon: const Icon(Icons.access_time, size: 15),
        label: Text(_timeLabel(time), style: const TextStyle(fontSize: 10)),
      )),
    ]),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(15, 6, 15, 16), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
          const Expanded(child: Text('Детали сервиса', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 7),
        Container(
          height: 142,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF34465F), Color(0xFF182233)]),
            border: Border.all(color: Colors.white.withValues(alpha: .10)),
          ),
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/services/transfer-car.jpg', fit: BoxFit.cover, cacheWidth: 1200, errorBuilder: (_, __, ___) => const ColoredBox(color: panel))),
            const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Color(0xCC080D16)])))),
            Positioned(left: 15, bottom: 15, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('Водитель', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              SizedBox(height: 4),
              Text('Трансфер и поездки по Бухаре', style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.25)),
            ])),
          ]),
        ),
        const SizedBox(height: 13),
        _service(Icons.directions_car_outlined, 'Трансфер', 'Аэропорт, железнодорожный или автовокзал', 'Встреча и трансфер'),
        _service(Icons.directions_car_filled_outlined, 'Водитель по городу', 'Автомобиль с водителем на выбранное время', 'Автомобиль с водителем'),
        _service(Icons.person_outline, 'Гид', 'Экскурсии по Бухаре', 'Поиск гида'),
        _service(Icons.shopping_cart_outlined, 'Магазин', 'Продукты и товары к приезду', 'Продукты к приезду'),
        if (_driverSelected) Container(
          margin: const EdgeInsets.only(top: 3, bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Данные для водителя', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _tripType,
              decoration: const InputDecoration(labelText: 'Тип поездки'),
              items: const ['Аэропорт', 'Железнодорожный вокзал', 'Автовокзал', 'Поездка по городу']
                  .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
              onChanged: (value) { if (value != null) setState(() => _tripType = value); },
            ),
            const SizedBox(height: 8),
            _dateTimeRow(
              title: 'Дата и время подачи (AM/PM)',
              date: _pickupDate,
              time: _pickupTime,
              onDate: () => _chooseDate(returning: false),
              onTime: () => _chooseTime(returning: false),
            ),
            TextField(
              controller: _driverNotes,
              decoration: const InputDecoration(labelText: 'Номер рейса / место встречи / адрес'),
              minLines: 1,
              maxLines: 2,
            ),
            Material(color: Colors.transparent, child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _returnTransfer,
              onChanged: (value) => setState(() => _returnTransfer = value),
              title: const Text('Нужен обратный трансфер', style: TextStyle(fontSize: 11)),
            )),
            if (_returnTransfer) _dateTimeRow(
              title: 'Дата и время обратной подачи (AM/PM)',
              date: _returnDate,
              time: _returnTime,
              onDate: () => _chooseDate(returning: true),
              onTime: () => _chooseTime(returning: true),
            ),
          ]),
        ),
        if (selected.contains('Поиск гида')) Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12)),
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _guideGender,
                decoration: const InputDecoration(labelText: 'Предпочтение по полу гида'),
                items: const ['Без предпочтения', 'Мужчина', 'Женщина']
                    .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                onChanged: (value) { if (value != null) setState(() => _guideGender = value); },
              ),
              const SizedBox(height: 10),
              Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _guideGender = 'Мужчина'),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _guideGender == 'Мужчина' ? lime : Colors.white24,
                      width: _guideGender == 'Мужчина' ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/services/guide-man.JPG',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: panel),
                      ),
                      const Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: Color(0xAA080D16),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: EdgeInsets.all(7),
                              child: Text(
                                'Гид-мужчина',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _guideGender = 'Женщина'),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _guideGender == 'Женщина' ? lime : Colors.white24,
                      width: _guideGender == 'Женщина' ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/services/guide-woman.JPG',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: panel),
                      ),
                      const Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: Color(0xAA080D16),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: EdgeInsets.all(7),
                              child: Text(
                                'Гид-женщина',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
              ]),
            ],
          ),
        ),
        if (selected.contains('Продукты к приезду')) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: _productNotes,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Список через запятую · количество укажите x2 (например, молоко x2)',
              filled: true,
              fillColor: const Color(0x99242F43),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withValues(alpha: .08))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Выбранные услуги', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 9),
            if (selected.isEmpty)
              const Text('Пока ничего не выбрано', style: TextStyle(color: muted, fontSize: 10))
            else ...selected.map((name) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(Icons.check_circle, color: Color(0xFF4DBB83), size: 16),
                const SizedBox(width: 7),
                Expanded(child: Text(name, style: const TextStyle(fontSize: 10))),
              ]),
            )),
            const SizedBox(height: 5),
            const Text('Окончательная стоимость дополнительных услуг будет рассчитана по серверному каталогу и, если требуется, согласована владельцем.',
              style: TextStyle(color: muted, fontSize: 9, height: 1.4)),
          ]),
        ),
      ])),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        decoration: BoxDecoration(color: const Color(0xEE151E2D),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
        child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
          child: const Text('Готово', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        )),
      ),
    ])),
  );
}

class OwnerPage extends StatefulWidget {
  const OwnerPage({super.key});

  @override
  State<OwnerPage> createState() => _OwnerPageState();
}

class _OwnerPageState extends State<OwnerPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];
  List<Map<String, dynamic>> _tasks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized) {
      if (mounted) setState(() => _error = 'Сервер не настроен. Реальные заявки и задачи пока недоступны.');
      return;
    }
    if (BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца, чтобы загрузить реальные задачи.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        BookingBackend.loadOwnerReservations(),
        BookingBackend.loadOwnerTasks(),
      ]);
      _rows = results[0];
      _tasks = results[1];
      AppLog.setIntegration('Owner dashboard', 'LIVE · ${_rows.length} RESERVATIONS · ${_tasks.where((task) => task['status'] != 'done').length} OPEN TASKS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner dashboard', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки кабинета владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeTask(String taskId) async {
    try {
      await BookingBackend.completeOwnerTask(taskId);
      AppLog.add('Задача владельца выполнена', taskId);
      await _load();
    } catch (e) {
      AppLog.add('Ошибка завершения задачи владельца', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось завершить задачу: $e')),
      );
    }
  }

  DateTime? _localDate(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  bool _isTomorrow(Object? value) {
    final date = _localDate(value);
    if (date == null) return false;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    return date.year == tomorrow.year && date.month == tomorrow.month && date.day == tomorrow.day;
  }

  Widget _task(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle, {
    required VoidCallback onTap,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: const Color(0x99242F43),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white.withValues(alpha: .09)),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Container(
                width: 38,
                height: 38,
                color: const Color(0x553B5D9B),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
            ])),
            const Icon(Icons.chevron_right, color: muted, size: 19),
          ]),
        ),
      ),
    ),
  );

  Widget _menu(BuildContext context, IconData icon, String title, VoidCallback onTap) =>
    Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0x99242F43),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: .07)),
      ),
      child: Material(color: Colors.transparent, child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(icon, size: 18, color: Colors.white70),
        title: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.chevron_right, color: muted, size: 18),
        visualDensity: const VisualDensity(vertical: -2),
      )),
    );

  void _openReservations(String source) {
    AppLog.userAction('Кабинет владельца', 'Открыта очередь заявок: $source');
    Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerReservationsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final newRequests = _rows.where((row) => row['status'] == 'requested').toList();
    final arrivals = _rows.where((row) =>
      row['status'] == 'confirmed' && _isTomorrow(row['check_in'])).toList();
    final departures = _rows.where((row) =>
      row['status'] == 'confirmed' && _isTomorrow(row['check_out'])).toList();
    final activeReservations = _rows.where((row) =>
      row['status'] == 'requested' || row['status'] == 'confirmed').toList();
    final transport = activeReservations.where((row) {
      final note = (row['guest_note'] ?? '').toString().toLowerCase();
      return note.contains('водитель') || note.contains('трансфер');
    }).toList();
    final guideRequests = activeReservations.where((row) =>
      (row['guest_note'] ?? '').toString().toLowerCase().contains('гид')).toList();
    final productRequests = activeReservations.where((row) =>
      (row['guest_note'] ?? '').toString().toLowerCase().contains('продукт')).toList();

    return Frame(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Row(children: [
          const Expanded(child: Text('Кабинет владельца',
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          if (_loading) const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить задачи',
            icon: const Icon(Icons.refresh, size: 19)),
        ]),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xCC304B78), Color(0xAA202B40)],
            ),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withValues(alpha: .13)),
          ),
          child: Row(children: [
            Container(width: 43, height: 43,
              decoration: BoxDecoration(color: const Color(0x553F83FF), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.calendar_month_outlined, color: Colors.white, size: 23)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Новые брони', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(_error != null ? '—' : '${newRequests.length}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ])),
            const Icon(Icons.chevron_right, color: Colors.white70),
          ]),
        ),
        const SizedBox(height: 17),
        const Text('ЗАДАЧИ И НАПОМИНАНИЯ',
          style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (_error != null) InfoPanel('Нет данных сервера', _error!),
        if (_error == null && !_loading && newRequests.isEmpty && arrivals.isEmpty &&
            departures.isEmpty && transport.isEmpty && guideRequests.isEmpty &&
            productRequests.isEmpty)
          const InfoPanel('Предстоящих задач нет',
            'Когда появятся серверные бронирования, здесь отобразятся новые заявки, заезды, выезды и запросы на транспорт.'),
        if (newRequests.isNotEmpty) _task(context, Icons.mark_email_unread_outlined,
          'Новые заявки', '${newRequests.length} бронирований ожидают решения',
          onTap: () => _openReservations('новые заявки')),
        if (arrivals.isNotEmpty) _task(context, Icons.key_outlined,
          'Заезд завтра', '${arrivals.length} подтверждённых заездов · проверьте готовность квартир',
          onTap: () => _openReservations('заезды завтра')),
        if (departures.isNotEmpty) _task(context, Icons.cleaning_services_outlined,
          'Выезд и уборка завтра', '${departures.length} выездов · подготовьте уборку после гостей',
          onTap: () => _openReservations('выезды и уборка')),
        if (transport.isNotEmpty) _task(context, Icons.directions_car_outlined,
          'Транспортные запросы', '${transport.length} активных заявок содержат запрос водителя или трансфера',
          onTap: () => _openReservations('транспорт')),
        if (guideRequests.isNotEmpty) _task(context, Icons.tour_outlined,
          'Запросы гида', '${guideRequests.length} активных заявок содержат пожелания по гиду',
          onTap: () => _openReservations('гид')),
        if (productRequests.isNotEmpty) _task(context, Icons.shopping_basket_outlined,
          'Подготовить продукты', '${productRequests.length} активных заявок содержат список продуктов',
          onTap: () => _openReservations('продукты')),
        if (_tasks.any((task) => task['status'] != 'done')) ...[
          const SizedBox(height: 10),
          const Text('ПЕРСОНАЛЬНЫЕ ЗАДАЧИ', style: TextStyle(
            color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ..._tasks.where((task) => task['status'] != 'done').map((task) {
            final due = _localDate(task['due_at']);
            final dueLabel = due == null ? 'Срок не указан' :
              '${due.day.toString().padLeft(2, '0')}.${due.month.toString().padLeft(2, '0')} · ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}';
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: const Color(0x99242F43),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white.withValues(alpha: .08))),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task['title']?.toString() ?? 'Задача',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(task['details']?.toString() ?? '',
                    style: const TextStyle(color: muted, fontSize: 9)),
                  const SizedBox(height: 3),
                  Text(dueLabel, style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 9)),
                ])),
                Checkbox(
                  value: false,
                  onChanged: _loading ? null : (value) {
                    if (value == true) _completeTask(task['id'].toString());
                  },
                ),
              ]),
            );
          }),
        ],
        const SizedBox(height: 13),
        _menu(context, Icons.home_work_outlined, 'Мои апартаменты', () {
          AppLog.userAction('Кабинет владельца', 'Открыт раздел Мои апартаменты');
          Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerApartmentsPage()));
        }),
        _menu(context, Icons.calendar_month_outlined, 'Календарь', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CalendarPage()));
        }),
        _menu(context, Icons.fact_check_outlined, 'Заявки и согласование', () {
          _openReservations('полный список');
        }),
        _menu(context, Icons.room_service_outlined, 'Услуги', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ServicesPage()));
        }),
        _menu(context, Icons.shopping_basket_outlined, 'Заказы продуктов', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerGroceryOrdersPage()));
        }),
        _menu(context, Icons.price_change_outlined, 'Мониторинг рынка', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const MarketMonitorPage()));
        }),
        _menu(context, Icons.assessment_outlined, 'Отчёты', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsPage()));
        }),
        _menu(context, Icons.settings_outlined, 'Настройки', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage()));
        }),
      ],
    ));
  }
}
class OwnerGroceryOrdersPage extends StatefulWidget {
  const OwnerGroceryOrdersPage({super.key});
  @override
  State<OwnerGroceryOrdersPage> createState() => _OwnerGroceryOrdersPageState();
}

class _OwnerGroceryOrdersPageState extends State<OwnerGroceryOrdersPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _orders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца и подключите сервер.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _orders = await BookingBackend.loadOwnerGroceryOrders();
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка загрузки заказов продуктов владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _quote(Map<String, dynamic> order) async {
    final controller = TextEditingController(
      text: order['supplier_subtotal']?.toString() ?? '',
    );
    final subtotal = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1B2437),
        title: const Text('Рассчитать предложение'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Подтверждённая сумма закупки (UZS)',
            ),
          ),
          const SizedBox(height: 8),
          const Text('Сервер автоматически добавит 30%. Гость увидит только итоговую сумму.',
            style: TextStyle(color: muted, fontSize: 10)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена')),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 0) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Отправить предложение'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (subtotal == null) return;
    try {
      final total = await BookingBackend.ownerQuoteGroceryOrder(
        orderId: order['id'].toString(),
        supplierSubtotal: subtotal,
      );
      AppLog.add('Владелец отправил предложение по продуктам',
        'Заказ: ${order['id']} · закупка: $subtotal · итог с наценкой 30%: $total');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Предложение отправлено: ${_groupThousands(total)} UZS')),
      );
      await _load();
    } catch (e) {
      AppLog.add('Ошибка расчёта предложения по продуктам', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить предложение: $e')),
      );
    }
  }

  Future<void> _decline(String orderId) async {
    try {
      await BookingBackend.ownerDeclineGroceryOrder(orderId);
      AppLog.add('Владелец отклонил заказ продуктов', orderId);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отклонить запрос: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Заказы продуктов', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh)),
      ]),
      const InfoPanel('Расчёт стоимости',
        'Укажите подтверждённую сумму закупки. Наценка 30% применяется на сервере; гость не получает базовую цену и размер наценки. Автоматический источник Opto Go ещё не подключён.'),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Заказы недоступны', _error!),
      if (!_loading && _error == null && _orders.isEmpty)
        const InfoPanel('Новых заказов нет', 'Запросы продуктов от гостей появятся здесь после оформления бронирования.'),
      ..._orders.map((order) {
        final items = (order['items'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => '${item['name']} × ${item['quantity']}')
            .join(' · ');
        final status = order['quote_status']?.toString() ?? 'requested';
        final base = order['supplier_subtotal'] is num
            ? _groupThousands((order['supplier_subtotal'] as num).toInt())
            : '—';
        final total = order['customer_quote_total'] is num
            ? _groupThousands((order['customer_quote_total'] as num).toInt())
            : '—';
        final orderId = order['id'].toString();
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Запрос · ${order['reservation_id']}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
            const SizedBox(height: 6),
            Text(items, style: const TextStyle(color: muted, fontSize: 11)),
            if (order['supplier_subtotal'] != null) ...[
              const SizedBox(height: 8),
              Text('Закупка: $base UZS · Наценка: ${order['markup_percent']}%',
                style: const TextStyle(color: muted, fontSize: 10)),
              Text('Итог для гостя: $total UZS',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ],
            if (status == 'requested' || status == 'quoted')
              Wrap(spacing: 7, children: [
                FilledButton(
                  onPressed: _loading ? null : () => _quote(order),
                  child: Text(status == 'quoted' ? 'Изменить предложение' : 'Рассчитать цену'),
                ),
                OutlinedButton(
                  onPressed: _loading ? null : () => _decline(orderId),
                  child: const Text('Отклонить'),
                ),
              ]),
            if (status == 'accepted')
              const Text('Гость принял предложение', style: TextStyle(color: Color(0xFF70D6A0), fontSize: 10)),
            if (status == 'declined' || status == 'expired')
              Text(status == 'declined' ? 'Отклонено' : 'Срок истёк',
                style: const TextStyle(color: muted, fontSize: 10)),
          ]),
        );
      }),
    ],
  ));
}

class OwnerApartmentsPage extends StatefulWidget {
  const OwnerApartmentsPage({super.key});
  @override
  State<OwnerApartmentsPage> createState() => _OwnerApartmentsPageState();
}

class _OwnerApartmentsPageState extends State<OwnerApartmentsPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _apartments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      setState(() => _error = 'Войдите в аккаунт владельца, чтобы управлять квартирами.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _apartments = await BookingBackend.loadOwnerApartments();
      AppLog.setIntegration('Owner apartments', 'LIVE · ${_apartments.length} LISTINGS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner apartments', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Map<String, dynamic> apartment) async {
    final title = TextEditingController(text: apartment['title']?.toString() ?? '');
    final description = TextEditingController(text: apartment['description']?.toString() ?? '');
    final price = TextEditingController(text: apartment['nightly_price']?.toString() ?? '');
    final guests = TextEditingController(text: apartment['max_guests']?.toString() ?? '1');
    String? validationError;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1B2437),
          title: const Text('Изменить апартаменты'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Название')),
            TextField(controller: description, minLines: 2, maxLines: 5,
              maxLength: 5000, decoration: const InputDecoration(labelText: 'Описание')),
            TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Цена за ночь')),
            TextField(controller: guests, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Максимум гостей')),
            if (validationError != null)
              Text(validationError!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
            FilledButton(
              onPressed: () {
                final parsedPrice = int.tryParse(price.text.trim());
                final parsedGuests = int.tryParse(guests.text.trim());
                if (title.text.trim().length < 3 || parsedPrice == null || parsedPrice <= 0 ||
                    parsedGuests == null || parsedGuests < 1 || parsedGuests > 30) {
                  setDialogState(() => validationError = 'Проверьте название, цену и вместимость (1–30 гостей).');
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await BookingBackend.updateOwnerApartment(
          apartmentId: apartment['id'].toString(),
          title: title.text,
          description: description.text,
          nightlyPrice: int.parse(price.text.trim()),
          maxGuests: int.parse(guests.text.trim()),
        );
        AppLog.add('Владелец изменил карточку квартиры', apartment['id'].toString());
        await _load();
      } catch (e) {
        AppLog.add('Ошибка изменения квартиры', e.toString());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось сохранить изменения: $e')),
        );
      }
    }
    title.dispose();
    description.dispose();
    price.dispose();
    guests.dispose();
  }

  Future<void> _manageMedia(Map<String, dynamic> apartment) async {
    final apartmentId = apartment['id'].toString();
    try {
      var photos = await BookingBackend.loadApartmentPhotos(apartmentId);
      final current = await BookingBackend.loadApartmentAmenities(apartmentId);
      const options = <Map<String, String>>[
        {'key': 'wifi', 'label': 'Wi-Fi'},
        {'key': 'parking', 'label': 'Парковка'},
        {'key': 'air_conditioning', 'label': 'Кондиционер'},
        {'key': 'tv', 'label': 'Телевизор'},
        {'key': 'kitchen', 'label': 'Кухня'},
        {'key': 'washer', 'label': 'Стиральная машина'},
        {'key': 'balcony', 'label': 'Балкон'},
        {'key': 'pool', 'label': 'Бассейн'},
        {'key': 'workspace', 'label': 'Рабочее место'},
        {'key': 'pets_allowed', 'label': 'Можно с питомцами'},
        {'key': 'heating', 'label': 'Отопление'},
        {'key': 'breakfast', 'label': 'Завтрак'},
      ];
      final selected = current.map((item) => item['amenity_key']?.toString() ?? '').toSet();
      var busy = false;
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1B2437),
            title: const Text('Фотографии и удобства'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Фотографии квартиры', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (photos.isEmpty)
                    const Text('Фотографии ещё не загружены.', style: TextStyle(color: muted, fontSize: 11)),
                  Wrap(spacing: 8, runSpacing: 8, children: photos.map((photo) => SizedBox(
                    width: 92, height: 92,
                    child: Stack(fit: StackFit.expand, children: [
                      ClipRRect(borderRadius: BorderRadius.circular(10),
                        child: Image.network(photo['url'].toString(), fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: panel, child: Icon(Icons.broken_image_outlined, color: muted)))),
                      Positioned(right: 2, top: 2, child: IconButton(
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(backgroundColor: Colors.black87),
                        onPressed: busy ? null : () async {
                          setDialogState(() => busy = true);
                          try {
                            await BookingBackend.deleteOwnerApartmentPhoto(
                              photoId: photo['id'].toString(),
                              storagePath: photo['storage_path'].toString(),
                            );
                            photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                            setDialogState(() => busy = false);
                          } catch (e) {
                            setDialogState(() => busy = false);
                            AppLog.add('Ошибка удаления фото квартиры', e.toString());
                          }
                        },
                        icon: const Icon(Icons.close, size: 15, color: Colors.white),
                      )),
                    ]),
                  )).toList()),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 85,
                        maxWidth: 2400,
                      );
                      if (picked == null) return;
                      setDialogState(() => busy = true);
                      try {
                        final extension = picked.name.split('.').last.toLowerCase();
                        final mime = switch (extension) {
                          'png' => 'image/png',
                          'webp' => 'image/webp',
                          'jpg' || 'jpeg' => 'image/jpeg',
                          _ => '',
                        };
                        if (mime.isEmpty) throw ArgumentError('Выберите JPEG, PNG или WebP.');
                        await BookingBackend.uploadOwnerApartmentPhoto(
                          apartmentId: apartmentId,
                          fileName: picked.name,
                          bytes: await picked.readAsBytes(),
                          contentType: mime,
                        );
                        photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                        setDialogState(() => busy = false);
                        AppLog.add('Владелец загрузил фото квартиры', apartmentId);
                      } catch (e) {
                        setDialogState(() => busy = false);
                        AppLog.add('Ошибка загрузки фото квартиры', e.toString());
                      }
                    },
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Добавить фото'),
                  ),
                  const Divider(height: 24),
                  const Text('Удобства', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: options.map((item) => FilterChip(
                    label: Text(item['label']!),
                    selected: selected.contains(item['key']),
                    onSelected: busy ? null : (value) => setDialogState(() {
                      if (value) { selected.add(item['key']!); } else { selected.remove(item['key']); }
                    }),
                  )).toList()),
                  if (busy) const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: LinearProgressIndicator(),
                  ),
                ],
              )),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Закрыть')),
              FilledButton(
                onPressed: busy ? null : () async {
                  setDialogState(() => busy = true);
                  try {
                    await BookingBackend.replaceOwnerApartmentAmenities(
                      apartmentId: apartmentId,
                      amenities: options.where((item) => selected.contains(item['key']))
                        .map((item) => {'key': item['key']!, 'label': item['label']!}).toList(),
                    );
                    if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                  } catch (e) {
                    setDialogState(() => busy = false);
                    AppLog.add('Ошибка сохранения удобств квартиры', e.toString());
                  }
                },
                child: const Text('Сохранить удобства'),
              ),
            ],
          ),
        ),
      );
      if (saved == true && mounted) {
        AppLog.add('Владелец обновил удобства квартиры', apartmentId);
        await _load();
      }
    } catch (e) {
      AppLog.add('Ошибка открытия управления фото и удобствами', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось открыть управление квартирой: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Мои апартаменты', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Каталог владельца недоступен', _error!),
      if (!_loading && _error == null && _apartments.isEmpty)
        const InfoPanel('Апартаменты не найдены', 'У этого аккаунта пока нет квартир, доступных для управления.'),
      ..._apartments.map((apartment) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(apartment['title']?.toString() ?? 'Апартаменты',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 5),
          Text('Цена: ${apartment['nightly_price']} ${apartment['currency']} · Гостей: ${apartment['max_guests']} · ${apartment['active'] == true ? 'Активна' : 'Скрыта'}',
            style: const TextStyle(color: muted, fontSize: 10)),
          Wrap(alignment: WrapAlignment.end, spacing: 6, children: [
            TextButton.icon(
              onPressed: () => _edit(apartment),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Изменить данные'),
            ),
            TextButton.icon(
              onPressed: () => _manageMedia(apartment),
              icon: const Icon(Icons.photo_library_outlined, size: 16),
              label: const Text('Фото и удобства'),
            ),
          ]),
        ]),
      )),
      const InfoPanel('Фото и удобства',
        'Владелец может загружать фотографии в защищённое хранилище квартиры и сохранять список удобств. Для работы необходимы настроенный Supabase Storage и применённая миграция 013.'),
    ],
  ));
}

class ReservationChatPage extends StatefulWidget {
  final String reservationId;
  final String title;
  const ReservationChatPage({super.key, required this.reservationId, required this.title});
  @override
  State<ReservationChatPage> createState() => _ReservationChatPageState();
}

class _ReservationChatPageState extends State<ReservationChatPage> {
  final _message = TextEditingController();
  Map<String, dynamic>? _conversation;
  Stream<List<Map<String, dynamic>>>? _messages;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversation();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadConversation() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() { _loading = false; _error = 'Войдите в аккаунт, чтобы открыть чат.'; });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      _conversation = await BookingBackend.loadConversation(widget.reservationId);
      if (_conversation != null) {
        final conversationId = _conversation!['id'].toString();
        _messages = BookingBackend.watchConversationMessages(conversationId);
        await BookingBackend.markConversationRead(conversationId);
      } else {
        _messages = Stream.value(const <Map<String, dynamic>>[]);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await BookingBackend.sendReservationMessage(
        reservationId: widget.reservationId,
        body: body,
      );
      _message.clear();
      await _loadConversation();
      AppLog.add('Сообщение отправлено', 'Бронирование ${widget.reservationId}');
    } catch (e) {
      AppLog.add('Ошибка отправки сообщения', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить сообщение: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = BookingBackend.currentUser?.id;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontFamily: 'Manrope', fontSize: 16)),
        backgroundColor: bg,
      ),
      body: SafeArea(child: Column(children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(
          padding: const EdgeInsets.all(14),
          child: InfoPanel('Чат недоступен', _error!),
        ),
        Expanded(child: _messages == null
          ? const Center(child: Text('Переписка пока не создана.', style: TextStyle(color: muted)))
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: _messages,
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text('Ошибка чата: ${snapshot.error}'));
                final messages = snapshot.data ?? const <Map<String, dynamic>>[];
                if (messages.isEmpty) return const Center(
                  child: Text('Начните переписку по бронированию.', style: TextStyle(color: muted)),
                );
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final mine = message['sender_id'] == userId;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFF245EAD) : const Color(0xAA29374D),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Align(alignment: Alignment.centerLeft,
                            child: Text(message['body']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 13))),
                          const SizedBox(height: 4),
                          Text(message['created_at']?.toString() ?? '',
                            style: const TextStyle(color: Colors.white70, fontSize: 8)),
                        ]),
                      ),
                    );
                  },
                );
              },
            )),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(color: Color(0xEE151E2D)),
          child: Row(children: [
            Expanded(child: TextField(
              controller: _message,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                hintText: 'Сообщение владельцу или гостю',
                border: InputBorder.none,
              ),
            )),
            IconButton(
              onPressed: _sending || _error != null ? null : _send,
              icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send, color: lime),
            ),
          ]),
        ),
      ])),
    );
  }
}

class OwnerReservationsPage extends StatefulWidget {
  const OwnerReservationsPage({super.key});
  @override
  State<OwnerReservationsPage> createState() => _OwnerReservationsPageState();
}

class _OwnerReservationsPageState extends State<OwnerReservationsPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      setState(() => _error = 'Для просмотра заявок войдите в аккаунт владельца.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _rows = await BookingBackend.loadOwnerReservations();
      AppLog.setIntegration('Owner reservation queue', 'LIVE · ${_rows.length} RECORDS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner reservation queue', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeStatus(String id, String status) async {
    try {
      await BookingBackend.updateReservationStatus(reservationId: id, status: status);
      AppLog.add('Изменён статус заявки владельцем', '$id → $status');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения статуса заявки', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось изменить статус: $e')));
    }
  }

  Future<void> _reviewServices(String reservationId) async {
    try {
      final lines = await BookingBackend.loadPendingServiceLines(reservationId);
      if (!mounted) return;
      if (lines.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет услуг, ожидающих согласования.')));
        return;
      }
      final approve = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Услуги на согласовании'),
          content: SizedBox(width: 320, child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...lines.map((line) => ListTile(
              dense: true,
              title: Text(line['service_name']?.toString() ?? 'Услуга'),
              subtitle: Text('Количество: ${line['quantity']} · Цена: ${line['unit_price']}'),
            )),
            const Text('Подтверждение добавит стоимость одобренных услуг в сумму бронирования.', style: TextStyle(color: muted, fontSize: 11)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отклонить')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Одобрить')),
          ],
        ),
      );
      if (approve == null) return;
      final total = await BookingBackend.reviewReservationServices(
        reservationId: reservationId,
        serviceLineIds: lines.map((line) => line['id'].toString()).toList(),
        approve: approve,
      );
      AppLog.add('Решение владельца по услугам', '$reservationId · approve=$approve · total=$total');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка согласования услуг', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось обработать услуги: $e')));
    }
  }

  Future<void> _offerPrice(String reservationId) async {
    final controller = TextEditingController();
    try {
      final total = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Предложить цену'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Новая итоговая сумма, UZS'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
            FilledButton(
              onPressed: () {
                final value = int.tryParse(controller.text.trim());
                if (value != null && value > 0) Navigator.pop(dialogContext, value);
              },
              child: const Text('Отправить'),
            ),
          ],
        ),
      );
      if (total == null) return;
      final offerId = await BookingBackend.createPriceOffer(
        reservationId: reservationId,
        proposedTotal: total,
        note: 'Предложение владельца Booking Home',
      );
      AppLog.add('Предложение цены создано', '$reservationId · offer=$offerId · $total UZS');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Предложение отправлено гостю.')));
    } catch (e) {
      AppLog.add('Ошибка предложения цены', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось отправить предложение: $e')));
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Заявки и согласование', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Очередь заявок недоступна', _error!),
      if (!_loading && _error == null && _rows.isEmpty)
        const InfoPanel('Новых заявок нет', 'Серверная очередь бронирований пуста.'),
      ..._rows.map((row) {
        final apartment = row['apartments'];
        final apartmentName = apartment is Map ? apartment['title']?.toString() ?? 'Апартаменты' : 'Апартаменты';
        final id = row['id'].toString();
        final status = row['status']?.toString() ?? 'unknown';
        final canDecide = status == 'requested';
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(apartmentName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Статус: $status\nЗаезд: ${row['check_in']}\nВыезд: ${row['check_out']}\nГостей: ${row['guest_count']}\nСумма: ${row['total']} ${row['currency']}',
              style: const TextStyle(color: muted, fontSize: 11, height: 1.5)),
            if ((row['guest_note']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 7),
                child: Text('Пожелания гостя: ${row['guest_note']}', style: const TextStyle(fontSize: 11))),
            Wrap(spacing: 7, runSpacing: 4, children: [
              if (canDecide) FilledButton(
                onPressed: () => _changeStatus(id, 'confirmed'),
                child: const Text('Подтвердить'),
              ),
              if (canDecide) OutlinedButton(
                onPressed: () => _changeStatus(id, 'declined'),
                child: const Text('Отклонить'),
              ),
              OutlinedButton(
                onPressed: () => _reviewServices(id),
                child: const Text('Услуги'),
              ),
              OutlinedButton(
                onPressed: () => _offerPrice(id),
                child: const Text('Предложить цену'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ReservationChatPage(reservationId: id, title: apartmentName))),
                child: const Text('Чат с гостем'),
              ),
            ]),
          ]),
        );
      }),
    ],
  ));
}

class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(width: 145, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: lime), const SizedBox(height: 9), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(color: muted, fontSize: 11))]));
}
class InfoPanel extends StatelessWidget {
  final String title, body;
  const InfoPanel(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(19),
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // Translucent matte surface: avoids a per-card BackdropFilter during scrolling.
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xB8293B50), Color(0x88202C3B)],
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withValues(alpha: .13)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .14),
            blurRadius: 9,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.5)),
        ],
      ),
    ),
  );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}
class _CalendarPageState extends State<CalendarPage> {
  final Set<int> blocked = {8, 9, 10};
  final Set<int> reserved = {3, 4, 5, 12, 13, 20, 21, 22};
  Future<void> _respondGroceryQuote(String orderId, bool accept) async {
    try {
      await BookingBackend.guestRespondGroceryQuote(orderId: orderId, accept: accept);
      AppLog.add('Ответ на предложение продуктов', '$orderId · accepted=$accept');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка ответа на предложение продуктов', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обработать предложение: $e')),
      );
    }
  }

  Future<void> _selectGroceryQuote(String orderId, bool selected) async {
    try {
      await BookingBackend.guestSelectGroceryQuote(orderId: orderId, selected: selected);
      AppLog.add('Изменён состав бронирования: продукты', '$orderId · selected=$selected');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения состава бронирования: продукты', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обновить сумму бронирования: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Календарь объектов', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Декабрь 2026 · DEMO · нажмите на свободную дату, чтобы закрыть или открыть её', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    Wrap(spacing: 8, runSpacing: 8, children: List.generate(31, (i) {
      final day = i + 1;
      final busy = reserved.contains(day);
      final closed = blocked.contains(day);
      final color = busy ? const Color(0xFF8D514C) : closed ? const Color(0xFF6A7280) : const Color(0xFF276B57);
      return InkWell(onTap: busy ? null : () { setState(() => closed ? blocked.remove(day) : blocked.add(day)); AppLog.userAction('Календарь', 'Дата $day декабря ${closed ? 'открыта' : 'закрыта'}'); }, borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .78), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)), Icon(busy ? Icons.event_busy : closed ? Icons.lock_outline : Icons.check, size: 12, color: Colors.white70)])));
    })),
    const SizedBox(height: 16),
    const Wrap(spacing: 14, runSpacing: 8, children: [Text('● Забронировано', style: TextStyle(color: Color(0xFFE58A7E), fontSize: 11)), Text('● Закрыто владельцем', style: TextStyle(color: Color(0xFFADB8C8), fontSize: 11)), Text('● Свободно', style: TextStyle(color: Color(0xFF68C5A4), fontSize: 11))]),
    const SizedBox(height: 16),
    const Text('Изменения календаря сохраняются локально в этой демо-сессии. Для синхронизации между устройствами нужен сервер бронирований.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}
class _ServicesPageState extends State<ServicesPage> {
  final Map<String, bool> enabled = {'Встреча и трансфер': true, 'Обратный трансфер': true, 'Поиск гида': true, 'Автомобиль с водителем': true, 'Продукты к приезду': false};
  final Map<String, String> prices = {'Встреча и трансфер': '80 000 UZS', 'Обратный трансфер': '80 000 UZS', 'Поиск гида': '150 000 UZS', 'Автомобиль с водителем': '200 000 UZS', 'Продукты к приезду': 'По запросу'};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Услуги и подготовка', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Управляйте дополнительными услугами для гостей', style: TextStyle(color: muted)), const SizedBox(height: 14),
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel, border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(17)), child: Material(color: Colors.transparent, child: SwitchListTile(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.userAction('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeThumbColor: lime, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(Icons.room_service_outlined, color: lime)))))),
    const SizedBox(height: 12), const Text('Стандартные запасы', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    const InfoPanel('Вода, чай, кофе и сахар', 'Базовый набор включён в проживание. Отмечайте наличие перед каждым заселением.'),
    const Text('Настройки услуг пока локальные на устройстве. После подключения серверной части изменения будут доступны всем сотрудникам.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

String weatherEmojiForCode(int code, {bool isDay = true}) {
  if (code == 0) return isDay ? '☀️' : '🌙';
  if (code == 1) return '🌤️';
  if (code == 2) return '🌥️';
  if (code == 3) return '☁️';
  if ([45, 48].contains(code)) return '🌫️';
  if ([51, 53, 55, 56, 57].contains(code)) return '🌦️';
  if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return '🌧️';
  if ([71, 73, 75, 77, 85, 86].contains(code)) return '🌨️';
  if ([95, 96, 99].contains(code)) return '⛈️';
  return '☁️';
}

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> with WidgetsBindingObserver {
  // The coordinates and Open-Meteo request follow the working Booking Home Ultra implementation.
  static const cities = <String, List<double>>{
    'Ташкент': [41.2995, 69.2401],
    'Самарканд': [39.6542, 66.9597],
    'Бухара': [39.7747, 64.4286],
    'Хива': [41.3775, 60.3649],
  };

  String city = 'Бухара';
  bool loading = false;
  bool refreshing = false;
  String? error;
  List<Map<String, dynamic>> days = [];
  int? currentTemp;
  int? currentCode;
  bool isDay = true;
  int? feelsLike;
  int? humidity;
  double? windSpeed;
  double? pressure;
  Timer? refreshTimer;
  int requestGeneration = 0;

  String get _cacheKey => 'booking_home_weather_${city.toLowerCase()}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(silent: true);
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Map<String, dynamic> _snapshot() => {
    'current': currentTemp,
    'code': currentCode,
    'isDay': isDay,
    'feelsLike': feelsLike,
    'humidity': humidity,
    'windSpeed': windSpeed,
    'pressure': pressure,
    'days': days,
  };

  Future<void> _restoreCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return;
      final cached = jsonDecode(raw) as Map<String, dynamic>;
      final cachedDays = (cached['days'] as List? ?? const [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        currentTemp = (cached['current'] as num?)?.round();
        currentCode = (cached['code'] as num?)?.toInt();
        isDay = cached['isDay'] as bool? ?? true;
        feelsLike = (cached['feelsLike'] as num?)?.round();
        humidity = (cached['humidity'] as num?)?.round();
        windSpeed = (cached['windSpeed'] as num?)?.toDouble();
        pressure = (cached['pressure'] as num?)?.toDouble();
        days = cachedDays;
      });
    } catch (e) {
      AppLog.add('Ошибка чтения кеша погоды', '$city | $e');
    }
  }

  Future<Map<String, dynamic>> _loadOpenMeteoPayload(
    HttpClient client,
    List<double> coordinates,
  ) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': coordinates[0].toString(),
      'longitude': coordinates[1].toString(),
      'current': 'temperature_2m,weather_code,is_day,apparent_temperature,relative_humidity_2m,wind_speed_10m,surface_pressure',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
      'forecast_days': weatherForecastDays.toString(),
      'timezone': 'auto',
    });
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Open-Meteo HTTP ${response.statusCode}');
    }
    final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;
    final dates = (daily['time'] as List).cast<String>();
    final highs = daily['temperature_2m_max'] as List;
    final lows = daily['temperature_2m_min'] as List;
    final codes = daily['weather_code'] as List;
    final freshDays = List.generate(dates.length, (i) => <String, dynamic>{
      'date': dates[i], 'high': highs[i], 'low': lows[i], 'code': codes[i],
    });
    return {
      'source': 'open_meteo',
      'current': (current['temperature_2m'] as num).round(),
      'code': (current['weather_code'] as num).toInt(),
      'isDay': (current['is_day'] as num?)?.toInt() != 0,
      'feelsLike': (current['apparent_temperature'] as num?)?.round(),
      'humidity': (current['relative_humidity_2m'] as num?)?.round(),
      'windSpeed': (current['wind_speed_10m'] as num?)?.toDouble(),
      'pressure': (current['surface_pressure'] as num?)?.toDouble(),
      'days': freshDays,
    };
  }

  Future<void> _load({bool silent = false}) async {
    final generation = ++requestGeneration;
    if (!silent && currentTemp == null && mounted) {
      setState(() { loading = true; error = null; });
    } else if (mounted) {
      setState(() { refreshing = true; error = null; });
    }

    if (currentTemp == null) await _restoreCache();
    final coordinates = cities[city]!;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      Map<String, dynamic> payload;
      var provider = 'OPEN-METEO FALLBACK';
      if (BookingBackend.isInitialized) {
        try {
          payload = await BookingBackend.loadYandexWeatherForecast(
            latitude: coordinates[0],
            longitude: coordinates[1],
            days: weatherForecastDays,
          );
          provider = 'YANDEX WEATHER';
        } catch (e) {
          AppLog.add('Yandex Weather недоступен · переход на резервный источник', '$city | $e');
          payload = await _loadOpenMeteoPayload(client, coordinates);
        }
      } else {
        payload = await _loadOpenMeteoPayload(client, coordinates);
      }
      final freshDays = (payload['days'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
      if (!mounted || generation != requestGeneration) return;
      setState(() {
        currentTemp = (payload['current'] as num).round();
        currentCode = (payload['code'] as num).toInt();
        isDay = payload['isDay'] as bool? ?? true;
        feelsLike = (payload['feelsLike'] as num?)?.round();
        humidity = (payload['humidity'] as num?)?.round();
        windSpeed = (payload['windSpeed'] as num?)?.toDouble();
        pressure = (payload['pressure'] as num?)?.toDouble();
        days = freshDays;
        error = null;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(_snapshot()));
      } catch (e) {
        AppLog.add('Ошибка сохранения кеша погоды', '$city | $e');
      }
      AppLog.setIntegration('Weather API', provider, '$city · 7-day forecast · cache enabled');
    } catch (e) {
      if (!mounted || generation != requestGeneration) return;
      if (currentTemp == null) await _restoreCache();
      if (!mounted) return;
      setState(() {
        error = currentTemp == null
            ? 'Не удалось загрузить прогноз. Проверьте интернет и повторите.'
            : null;
      });
      AppLog.setIntegration('Weather API', currentTemp == null ? 'ERROR' : 'CACHE FALLBACK', '$city | $e');
      AppLog.add('Ошибка загрузки погоды', '$city | $e');
    } finally {
      client.close(force: true);
      if (mounted && generation == requestGeneration) {
        setState(() { loading = false; refreshing = false; });
      }
    }
  }

  String _description(int code) {
    if (code == 0) return 'Ясно';
    if ([1, 2, 3].contains(code)) return 'Переменная облачность';
    if ([45, 48].contains(code)) return 'Туман';
    if ([51, 53, 55, 56, 57].contains(code)) return 'Морось';
    if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return 'Дождь';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'Снег';
    if ([95, 96, 99].contains(code)) return 'Гроза';
    return 'Переменная погода';
  }

  String _weekday(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return names[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 20), children: [
    Row(children: [
      Expanded(child: Text('Погода в $city', style: const TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
      if (refreshing) const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)),
      IconButton(onPressed: loading || refreshing ? null : () => _load(), icon: const Icon(Icons.refresh, size: 19), tooltip: 'Обновить прогноз'),
    ]),
    Row(children: [
      const Icon(Icons.location_on_outlined, size: 14, color: muted),
      const SizedBox(width: 4),
      const Text('Узбекистан', style: TextStyle(color: muted, fontSize: 10)),
      const Spacer(),
      DropdownButton<String>(
        value: city,
        underline: const SizedBox.shrink(),
        isDense: true,
        style: const TextStyle(color: Colors.white, fontSize: 11),
        dropdownColor: const Color(0xFF202B3D),
        items: cities.keys.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
        onChanged: (v) async {
          if (v == null || v == city) return;
          setState(() {
            city = v; currentTemp = null; currentCode = null; days = [];
            feelsLike = null; humidity = null; windSpeed = null; pressure = null;
            loading = true; error = null;
          });
          await _load();
        },
      ),
    ]),
    const SizedBox(height: 10),
    if (loading && currentTemp == null)
      const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
    else if (error != null && currentTemp == null)
      InfoPanel('Нет соединения', error!)
    else if (currentTemp != null) ClipRRect(borderRadius: BorderRadius.circular(20), child: Stack(children: [
      SizedBox(height: 320, width: double.infinity, child: Image.asset(
        'assets/backgrounds/weather-background.jpg', fit: BoxFit.cover, alignment: Alignment.bottomCenter,
        cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round().clamp(800, 1800).toInt(),
      )),
      Container(height: 320, decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xAA111A2A), Color(0x33111A2A), Color(0xDD111A2A)],
      ))),
      SizedBox(height: 320, child: Padding(padding: const EdgeInsets.fromLTRB(17, 18, 17, 14), child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(weatherEmojiForCode(currentCode ?? 0, isDay: isDay), style: const TextStyle(fontSize: 68, height: 1)),
          const SizedBox(width: 13),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('+${currentTemp}°C', style: const TextStyle(fontSize: 38, height: 1, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 5),
            Text(_description(currentCode ?? 0), style: const TextStyle(color: Colors.white, fontSize: 12)),
            Text('Ощущается как +${feelsLike ?? currentTemp}°', style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ]),
        ]),
        const Spacer(),
        Row(children: [
          Expanded(child: _WeatherMetric('Влажность', '${humidity ?? '—'}%', Icons.water_drop_outlined)),
          Expanded(child: _WeatherMetric('Ветер', '${windSpeed?.toStringAsFixed(0) ?? '—'} м/с', Icons.air)),
          Expanded(child: _WeatherMetric('Давление', '${pressure?.toStringAsFixed(0) ?? '—'} мм', Icons.speed)),
        ]),
      ]))),
    ])),
    const SizedBox(height: 17),
    const Text('ПРОГНОЗ НА 7 ДНЕЙ', style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    SizedBox(height: 108, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: days.length,
      separatorBuilder: (_, __) => const SizedBox(width: 7),
      itemBuilder: (context, index) {
        final d = days[index];
        return Container(width: 62, padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: .08))),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_weekday(d['date'] as String), style: const TextStyle(color: muted, fontSize: 9)),
            Text(weatherEmojiForCode((d['code'] as num).toInt()), style: const TextStyle(fontSize: 22, height: 1)),
            Text('+ ${(d['high'] as num).round()}°', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    )),
    const SizedBox(height: 10),
    const Text('Прогноз обновляется автоматически. При отсутствии сети показываются последние сохранённые данные.',
      style: TextStyle(color: muted, fontSize: 9, height: 1.4)),
  ]));
}

class _WeatherMetric extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _WeatherMetric(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 18, color: muted),
    const SizedBox(height: 5),
    Text(label, style: const TextStyle(color: muted, fontSize: 10)),
    const SizedBox(height: 3),
    Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
  ]);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(size: size);
    final bookings = AppLog.events.where((e) => e.contains('Создание DEMO-брони')).length;
    return Frame(child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
      const Center(child: Text('Посмотреть отчёт',
        style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xAA29374D), Color(0xAA182233)]),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: Column(children: [
          Container(width: 76, height: 76,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFB9C7DC), width: 2)),
            child: const Stack(alignment: Alignment.center, children: [
              Icon(Icons.assignment_outlined, size: 51, color: Color(0xFFB9C7DC)),
              Positioned(bottom: 1, right: 0, child: Icon(Icons.check_circle, size: 27, color: Color(0xFF4DBB83))),
            ]),
          ),
          const SizedBox(height: 13),
          const Text('Отчёт подготовлен', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          const Text('Отчёт Booking Home готов. При подключённом сервере он отправляется автоматически; без сервера откроется системное меню отправки.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.45)),
          const SizedBox(height: 4),
          const Text(diagnosticsEmail, style: TextStyle(color: Colors.white, fontSize: 10)),
          const SizedBox(height: 15),
          SizedBox(width: double.infinity, height: 42, child: OutlinedButton(
            onPressed: () {
              AppLog.userAction('Открыт отчёт', 'Открыт журнал диагностики');
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DiagnosticsPage()));
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xAA59677F),
              side: BorderSide(color: Colors.white.withValues(alpha: .17)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            ),
            child: const Text('Открыть отчёт', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          )),
          const SizedBox(height: 7),
          SizedBox(width: double.infinity, height: 40, child: TextButton.icon(
            onPressed: () async {
              try {
                final sent = await deliverDiagnosticReport(report);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(sent
                    ? 'Почтовый сервис подтвердил приём отчёта.'
                    : 'Открылось меню отправки. Письмо нужно отправить вручную.')),
                );
              } catch (e) {
                AppLog.add('Ошибка отправки отчёта', e.toString());
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть отправку: $e')));
              }
            },
            icon: const Icon(Icons.email_outlined, size: 16),
            label: const Text('Отправить отчёт', style: TextStyle(fontSize: 10)),
          )),
        ]),
      ),
      const SizedBox(height: 18),
      const Text('Последние события', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty)
        const Text('Событий пока нет.', style: TextStyle(color: muted, fontSize: 10))
      else ...AppLog.events.take(3).map((event) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(color: const Color(0x99242F43), borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle, color: Color(0xFF4DBB83), size: 15),
          const SizedBox(width: 8),
          Expanded(child: Text(event, style: const TextStyle(color: Colors.white70, fontSize: 9, height: 1.35))),
        ]),
      )),
      const SizedBox(height: 5),
      Text('Локальных тестовых заявок: $bookings · Платежи: DEMO ONLY',
        style: const TextStyle(color: muted, fontSize: 9)),
    ]));
  }
}

class MarketMonitorPage extends StatelessWidget {
  const MarketMonitorPage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мониторинг рынка', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const Text('Бухара · квартиры, гостиницы, отели и гостевые дома', style: TextStyle(color: muted)),
    const SizedBox(height: 16),
    const InfoPanel('Что сравниваем', 'Стоимость за сутки с одинаковыми датами, количеством гостей, категорией номера, питанием, условиями отмены и дополнительными сборами.'),
    const InfoPanel('Источники и актуальность', 'Для автоматического мониторинга нужны подключённые источники бронирования или партнёрские API. Они пока не подключены, поэтому реальные цены здесь не подменяются выдуманными.'),
    const InfoPanel('Аналитика владельца', 'После подключения источников здесь появятся минимальная, средняя и максимальная цена, динамика, дата проверки и ссылка на источник.'),
    const InfoPanel('Рекомендации', 'Система сможет предложить повысить, снизить или оставить цену. Изменение тарифа всегда подтверждает владелец. Автоматически цены не меняются.'),
    const Text('Следующий этап интеграции: подключение источников данных рынка и серверного расписания проверок.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class BookingListPage extends StatefulWidget {
  final List<String> items;
  const BookingListPage({super.key, required this.items});
  @override
  State<BookingListPage> createState() => _BookingListPageState();
}

class _BookingListPageState extends State<BookingListPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _remote = const [];
  List<Map<String, dynamic>> _offers = const [];
  List<Map<String, dynamic>> _groceryOrders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        BookingBackend.loadMyReservations(),
        BookingBackend.loadGuestPriceOffers(),
        BookingBackend.loadGuestGroceryOrders(),
      ]);
      _remote = results[0];
      _offers = results[1];
      _groceryOrders = results[2];
      AppLog.setIntegration('Guest reservations', 'LIVE · ${_remote.length} RECORDS · ${_offers.where((offer) => offer['status'] == 'pending').length} PRICE OFFERS · ${_groceryOrders.length} PRODUCT ORDERS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Guest reservations', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respondOffer(String offerId, bool accept) async {
    try {
      await BookingBackend.respondToPriceOffer(offerId: offerId, accept: accept);
      AppLog.add('Ответ на предложение цены', '$offerId · accepted=$accept');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка ответа на предложение цены', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обработать предложение: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    Row(children: [
      const Expanded(child: Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold))),
      IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
    ]),
    if (_loading) const LinearProgressIndicator(),
    if (_error != null) InfoPanel('Не удалось загрузить бронирования', _error!),
    ..._offers.where((offer) => offer['status'] == 'pending').map((offer) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: const Color(0xAA34475D), borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Новое предложение владельца', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text('${offer['proposed_total']} ${offer['currency']} · действует до ${offer['expires_at']}',
          style: const TextStyle(color: Colors.white, fontSize: 12)),
        if ((offer['note']?.toString() ?? '').isNotEmpty)
          Text(offer['note'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        Wrap(spacing: 8, children: [
          FilledButton(onPressed: () => _respondOffer(offer['id'].toString(), true),
            child: const Text('Принять')),
          OutlinedButton(onPressed: () => _respondOffer(offer['id'].toString(), false),
            child: const Text('Отклонить')),
        ]),
      ]),
    )),
    ..._groceryOrders.map((order) {
      final orderId = order['id'].toString();
      final items = (order['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => '${item['name']} × ${item['quantity']}')
          .join(' · ');
      final status = order['quote_status']?.toString() ?? 'requested';
      final total = order['customer_quote_total'] is num
          ? _groupThousands((order['customer_quote_total'] as num).toInt())
          : null;
      final included = order['included_in_booking'] == true;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: const Color(0xAA26364B),
          borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Магазин · заказ продуктов', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(items, style: const TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 5),
          if (status == 'requested')
            const Text('Список отправлен владельцу. Ожидается расчёт стоимости.',
              style: TextStyle(color: Color(0xFFFFC46B), fontSize: 10)),
          if (status == 'quoted') ...[
            Text('Предложение владельца: $total UZS',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            if (order['deadline'] != null)
              Text('Действует до: ${order['deadline']}',
                style: const TextStyle(color: muted, fontSize: 9)),
            Wrap(spacing: 8, children: [
              FilledButton(onPressed: () => _respondGroceryQuote(orderId, true),
                child: const Text('Принять')),
              OutlinedButton(onPressed: () => _respondGroceryQuote(orderId, false),
                child: const Text('Отклонить')),
            ]),
          ],
          if (status == 'accepted') ...[
            Text('Согласовано: $total UZS',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: included,
              onChanged: (value) => _selectGroceryQuote(orderId, value),
              title: const Text('Включить в сумму бронирования', style: TextStyle(fontSize: 11)),
              subtitle: const Text('Изменение доступно до оплаты', style: TextStyle(color: muted, fontSize: 9)),
            ),
          ],
          if (status == 'declined' || status == 'expired')
            Text(status == 'declined' ? 'Предложение отклонено' : 'Срок предложения истёк',
              style: const TextStyle(color: muted, fontSize: 10)),
        ]),
      );
    }),
    if (_remote.isNotEmpty) ..._remote.map((row) {
      final total = row['total'] ?? '—';
      final currency = row['currency'] ?? '';
      final id = row['id'].toString();
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Бронирование · ${row['status'] ?? 'статус не указан'}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('Заезд: ${row['check_in'] ?? '—'}\\nВыезд: ${row['check_out'] ?? '—'}\\nГостей: ${row['guest_count'] ?? '—'}\\nИтого: $total $currency',
            style: const TextStyle(color: muted, fontSize: 11, height: 1.45)),
          if (row['payment_deadline_at'] != null && row['payment_status'] != 'paid')
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('Оплатить до: ${row['payment_deadline_at']} · срок 15 минут',
                style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 10, fontWeight: FontWeight.w600)),
            ),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => ReservationChatPage(reservationId: id, title: 'Чат с владельцем'))),
            icon: const Icon(Icons.chat_bubble_outline, size: 16),
            label: const Text('Чат с владельцем'),
          )),
        ]),
      );
    }),
    if (widget.items.isNotEmpty) ...widget.items.map((e) => InfoPanel(
      e.startsWith('ЗАЯВКА') ? 'Серверная заявка' : 'Бронирование DEMO', e)),
    if (_remote.isEmpty && widget.items.isEmpty && !_loading && _error == null)
      const Text('Бронирований пока нет.', style: TextStyle(color: muted)),
  ]));
}
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> _openAuthentication() async {
    if (!BookingBackend.isInitialized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сервер не настроен. Авторизация сейчас недоступна; приложение остаётся в DEMO-режиме.')),
      );
      return;
    }
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const AuthDialog(),
    );
    if (changed == true && mounted) setState(() {});
  }

  Future<void> _signOut() async {
    try {
      await BookingBackend.signOut();
      if (mounted) setState(() {});
      AppLog.add('Выход из аккаунта', 'Пользователь завершил сессию Supabase Auth');
    } catch (e) {
      AppLog.add('Ошибка выхода из аккаунта', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выйти: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = BookingBackend.currentUser;
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Профиль', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user?.email ?? 'Гость DEMO',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(user == null
              ? BookingBackend.isInitialized
                  ? 'Войдите, чтобы синхронизировать бронирования и услуги.'
                  : 'Локальный тестовый профиль · сервер не настроен'
              : 'Аккаунт подключён · ${user.id}',
            style: const TextStyle(color: muted, fontSize: 10)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: user == null
            ? FilledButton.icon(
                onPressed: _openAuthentication,
                icon: const Icon(Icons.login),
                label: const Text('Войти / Создать аккаунт'),
              )
            : OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Выйти из аккаунта'),
              )),
        ]),
      ),
      const SizedBox(height: 12),
      ...['Личные данные', 'Избранные квартиры', 'Уведомления', 'Язык приложения', 'Тема оформления', 'Конфиденциальность', 'Поддержка'].map((e) => Card(color: panel, margin: const EdgeInsets.only(bottom: 7), child: ListTile(
        onTap: e == 'Тема оформления'
          ? () => AppearanceController.showChooser(context)
          : e == 'Конфиденциальность'
            ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()))
            : () => showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
              backgroundColor: panel, title: Text(e),
              content: Text(e == 'Язык приложения' ? 'Русский язык выбран. Дополнительные языки будут добавлены отдельно.' : e == 'Избранные квартиры' ? 'Синхронизация избранного ещё не подключена.' : e == 'Личные данные' ? 'Редактирование личных данных будет доступно после подключения профиля к форме настроек.' : e == 'Уведомления' ? 'Push-уведомления ещё не подключены.' : 'Связь с поддержкой будет доступна после настройки сервиса.'),
              actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))])),
        title: Text(e),
        subtitle: e == 'Тема оформления' ? ValueListenableBuilder<ThemeMode>(valueListenable: AppearanceController.mode, builder: (_, mode, __) => Text(mode == ThemeMode.dark ? 'Тёмная' : mode == ThemeMode.light ? 'Светлая' : 'Как на устройстве', style: const TextStyle(color: muted, fontSize: 11))) : null,
        trailing: const Icon(Icons.chevron_right, color: muted),
      ))),
      ValueListenableBuilder<bool>(
        valueListenable: AppLog.usageConsent,
        builder: (context, enabled, _) => SwitchListTile(
          value: enabled,
          onChanged: (value) => AppLog.setUsageConsent(value),
          secondary: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Журнал действий'),
          subtitle: const Text('Запись действий приложения для диагностики. Включается только с вашего согласия; координаты касаний и нажатия клавиш не собираются.', style: TextStyle(color: muted, fontSize: 11)),
        ),
      ),
      const Text('Booking Home · версия 0.1.0', style: TextStyle(color: muted, fontSize: 10)),
    ]));
  }
}

class AuthDialog extends StatefulWidget {
  const AuthDialog({super.key});
  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty ||
        (_createAccount && _name.text.trim().isEmpty)) {
      setState(() => _error = 'Заполните обязательные поля.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      if (_createAccount) {
        final response = await BookingBackend.signUp(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
        );
        if (response.session == null) {
          setState(() => _error = 'Аккаунт создан. Подтвердите адрес электронной почты, затем войдите.');
          return;
        }
      } else {
        await BookingBackend.signIn(email: _email.text, password: _password.text);
      }
      AppLog.add('Авторизация', _createAccount ? 'Создан аккаунт' : 'Вход выполнен');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = 'Ошибка авторизации: $e');
      AppLog.add('Ошибка авторизации', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFF1B2437),
    title: Text(_createAccount ? 'Создать аккаунт' : 'Вход в Booking Home'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_createAccount) ...[
        TextField(controller: _name, textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Имя')),
        const SizedBox(height: 8),
      ],
      TextField(controller: _email, keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Электронная почта')),
      const SizedBox(height: 8),
      TextField(controller: _password, obscureText: true,
        autofillHints: [_createAccount ? AutofillHints.newPassword : AutofillHints.password],
        decoration: const InputDecoration(labelText: 'Пароль')),
      if (_error != null) Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 12)),
      ),
    ])),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => setState(() { _createAccount = !_createAccount; _error = null; }),
        child: Text(_createAccount ? 'Уже есть аккаунт' : 'Создать аккаунт'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(_createAccount ? 'Зарегистрироваться' : 'Войти'),
      ),
    ],
  );
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: const [
        Text('Конфиденциальность', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        SizedBox(height: 14),
        InfoPanel('Текущий режим приложения', 'Booking Home находится в тестовом режиме. Авторизация, серверные бронирования, платежи, чат и push-уведомления ещё не подключены. Не вводите платёжные реквизиты или документы в демо-версию.'),
        InfoPanel('Журнал действий', 'Сбор пользовательских действий выключен по умолчанию. Он включается только переключателем «Журнал действий» в профиле. Сохраняются понятные действия внутри приложения, а не координаты касаний или сырые нажатия клавиш. Вы можете отключить сбор в любой момент.'),
        InfoPanel('Техническая диагностика', 'Приложение сохраняет локальный технический журнал ошибок, статуса интеграций и агрегированных задержек кадров для диагностики. Автоматическая отправка отчётов на сервер ещё не подключена; перед отправкой диагностических данных потребуется понятное уведомление и согласие.'),
        InfoPanel('Данные и удаление', 'В текущей демо-версии регистрация реального аккаунта не включена. Перед выпуском с аккаунтами будет добавлена функция удаления аккаунта и связанных данных, кроме сведений, которые необходимо хранить по закону.'),
        InfoPanel('Обновление политики', 'Перед релизом App Store эту политику необходимо дополнить точным перечнем данных, сроками хранения, поставщиками сервисов, контактами оператора и URL публичной политики. Текст будет обновляться вместе с реальными интеграциями.'),
      ],
    ),
  );
}

class FramePerformanceMonitor {
  static bool _started = false;
  static int _slowFrames = 0;
  static Duration _maxTotal = Duration.zero;
  static Duration _maxBuild = Duration.zero;
  static Duration _maxRaster = Duration.zero;
  static const _frameBudget = Duration(milliseconds: 16);

  static void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    Timer.periodic(const Duration(seconds: 30), (_) => _flush());
  }

  static void _onTimings(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      if (timing.totalSpan <= _frameBudget) continue;
      _slowFrames++;
      if (timing.totalSpan > _maxTotal) _maxTotal = timing.totalSpan;
      if (timing.buildDuration > _maxBuild) _maxBuild = timing.buildDuration;
      if (timing.rasterDuration > _maxRaster) _maxRaster = timing.rasterDuration;
    }
  }

  static void _flush() {
    if (_slowFrames == 0) return;
    AppLog.add(
      'ПРОИЗВОДИТЕЛЬНОСТЬ / FRAME HITCH',
      'За последние 30 секунд кадров дольше 16 мс: $_slowFrames; '
      'максимум кадра: ${_maxTotal.inMilliseconds} мс; '
      'build: ${_maxBuild.inMilliseconds} мс; '
      'raster: ${_maxRaster.inMilliseconds} мс',
    );
    _slowFrames = 0;
    _maxTotal = Duration.zero;
    _maxBuild = Duration.zero;
    _maxRaster = Duration.zero;
  }
}

class AppLog {
  static String get platformLabel => kIsWeb ? 'Web' : switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iOS / iPhone or iPad',
    TargetPlatform.android => 'Android',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };

  static const _storageKey = 'booking_home_diagnostic_events_v1';
  static const _consentKey = 'booking_home_usage_diagnostics_consent_v1';
  static final ValueNotifier<bool> usageConsent = ValueNotifier<bool>(false);
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static final Map<String, String> integrations = {
    'Weather API': 'YANDEX EDGE ADAPTER · SECRET PENDING · OPEN-METEO FALLBACK',
    'Hotel price monitoring': 'WAITING FOR PARTNER DATA SOURCES',
    'Booking backend': 'DEMO / LOCAL',
    'Payments': 'DEMO ONLY',
    'Push notifications': 'NOT CONNECTED',
    'Email delivery': 'SERVER FUNCTION · RESEND CONFIG REQUIRED',
    'Identity / E-mehmon': 'NOT CONNECTED',
  };
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      events.addAll(prefs.getStringList(_storageKey) ?? const []);
      usageConsent.value = prefs.getBool(_consentKey) ?? false;
    } catch (_) {}
  }
  static Future<void> setUsageConsent(bool enabled) async {
    usageConsent.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_consentKey, enabled);
      add('Согласие на журнал действий', enabled ? 'Пользователь разрешил запись действий' : 'Запись действий отключена');
    } catch (e) {
      add('Ошибка сохранения согласия на диагностику', e.toString());
    }
  }

  static void userAction(String action, String details) {
    if (!usageConsent.value) return;
    add(action, details);
  }

  static void setIntegration(String name, String status, [String details = '']) {
    integrations[name] = status;
    add('INTEGRATION STATUS', '$name = $status ${details.isEmpty ? '' : '| $details'}');
  }
  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, events.take(1000).toList());
    } catch (_) {}
  }
  static String _redactSensitiveText(String value) {
    var safe = value.replaceAllMapped(
      RegExp(r'\b(authorization|access_token|refresh_token|apikey|api_key|password|secret)\s*[:=]\s*[^,\s;]+', caseSensitive: false),
      (match) => '${match[1]}=[REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(r'\bBearer\s+[^\s,;]+', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b', caseSensitive: false),
      '[EMAIL REDACTED]',
    );
    return safe;
  }

  static void add(String action, String details) {
    final now = DateTime.now().toIso8601String();
    final safeAction = _redactSensitiveText(action);
    final safeDetails = _redactSensitiveText(details);
    events.insert(0, '$now | $safeAction | $safeDetails');
    if (events.length > 1000) events.removeLast();
    unawaited(_persist());
  }
  static String report({required Size size}) {
    final b = StringBuffer()
      ..writeln('BOOKING HOME DIAGNOSTIC REPORT')
      ..writeln('Email: $diagnosticsEmail')
      ..writeln('Device mode: ${AppLog.platformLabel}')
      ..writeln('Screen: ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}')
      ..writeln('Platform: ${AppLog.platformLabel} / Flutter')
      ..writeln('Device details: $deviceInfo')
      ..writeln('User action logging consent: ${usageConsent.value ? 'ON' : 'OFF'}')
      ..writeln('Integration health:');
    for (final entry in integrations.entries) {
      b.writeln(' - ${entry.key}: ${entry.value}');
    }
    b
      ..writeln('Payments: DEMO ONLY')
      ..writeln('Visual QA: iPhone/iPad runtime comparison against the approved eight-screen reference is pending')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Persisted events: ${events.length} / 1000')
      ..writeln('--- EVENT LOG ---');
    for (final e in events) { b.writeln(e); }
    return b.toString();
  }
}

class GlobalDiagnosticsInput extends StatelessWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});

  // Raw pointer coordinates and key presses are deliberately not collected.
  // User activity is recorded only as meaningful in-app actions after consent.
  @override
  Widget build(BuildContext context) => child;
}

class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты и диагностика', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      const Text('Технический журнал Booking Home', style: TextStyle(color: muted)), 
      const SizedBox(height: 16),
      InfoPanel('Устройство', AppLog.platformLabel),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Контекст приложения', 'Записываются версия ОС, локаль, роль сборки, размер экрана, интеграционные статусы и ошибки Flutter. Визуальное и производительное тестирование выполняется отдельно на iPhone и iPad.'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () { Clipboard.setData(ClipboardData(text: AppLog.report(size: size))); AppLog.userAction('Экспорт отчёта', 'Отчёт скопирован в буфер обмена'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.'))); },
        icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(15)),
      ),
      const SizedBox(height: 9),
      OutlinedButton.icon(
        onPressed: () async {
          final body = AppLog.report(size: size);
          try {
            final sent = await deliverDiagnosticReport(body);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(sent
                ? 'Почтовый сервис подтвердил приём отчёта.'
                : 'Открылось меню отправки. Письмо нужно отправить вручную.')),
            );
          } catch (e) {
            AppLog.add('Ошибка почты', e.toString());
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
          }
        },
        icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту'),
      ),
      const SizedBox(height: 12),
      const Text('Автоматическая отправка на amiran.khalilov@yandex.com выполняется только при подключённом сервере, активной учётной записи и настроенном почтовом провайдере. В противном случае откроется системное меню, и письмо потребуется отправить вручную.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)), 
      const SizedBox(height: 20),
      const Text('Последние действия', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty) const Text('Событий пока нет.', style: TextStyle(color: muted))
      else ...AppLog.events.take(40).map((e) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(e, style: const TextStyle(color: muted, fontSize: 10)))),
    ]));
  }
}
).firstMatch(raw);
    final name = (match?.group(1) ?? raw).trim();
    if (name.isEmpty) continue;
    final quantity = int.tryParse(match?.group(2) ?? '') ?? 1;
    parsed.add({'name': name, 'quantity': quantity});
  }
  return parsed;
}

String _groupThousands(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return value < 0 ? '-$out' : out.toString();
}

const stays = [
  Stay('Апартаменты Registan', 'Бухара · ул. Регистан', 500000, '\u002450', '4.9 · 124 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-1-main.JPG'),
  Stay('Апартаменты Ark', 'Бухара · Старый город', 600000, '\u002460', '4.8 · 96 отзывов', Color(0xFF253B5D), 'assets/apartments/apartment-2-main.JPG'),
  Stay('Апартаменты Lyabi House', 'Бухара · Ляби-Хауз', 450000, '\u002445', '4.7 · 82 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-3-main.JPG'),
  Stay('Апартаменты Mirzo Ulugbek', 'Бухара · Центр', 550000, '\u002455', '4.9 · 101 отзыв', Color(0xFF253B5D), 'assets/apartments/apartment-4-main.JPG'),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final bool owner = isOwnerBuild;
  int tab = isOwnerBuild ? 3 : 0;
  final reservations = <String>[];
  List<Stay> _stays = stays;
  bool _catalogLoading = false;
  bool _showWelcome = !isOwnerBuild;

  @override
  void initState() {
    super.initState();
    _loadLiveCatalogue();
  }

  Future<void> _loadLiveCatalogue() async {
    if (!BookingBackend.isInitialized) return;
    setState(() => _catalogLoading = true);
    try {
      final remote = await BookingBackend.loadActiveApartments();
      if (!mounted || remote.isEmpty) return;
      _stays = remote.asMap().entries.map((entry) {
        final item = entry.value;
        final local = stays[entry.key % stays.length];
        final grouped = _groupThousands(item.nightlyPrice);
        final label = item.currency.toUpperCase() == 'UZS' ? '$grouped сум' : '$grouped ${item.currency}';
        final reviewSummary = item.reviewCount > 0 && item.rating != null
            ? '${item.rating!.toStringAsFixed(1)} · ${item.reviewCount} отзывов'
            : local.details;
        return Stay(item.title, 'Бухара · Узбекистан', item.nightlyPrice, label,
          reviewSummary, local.color, local.imageAsset, backendId: item.id, backendOwnerId: item.ownerId,
          maxGuests: item.maxGuests, photoUrls: item.photoUrls, amenities: item.amenities,
          description: item.description);
      }).toList(growable: false);
      AppLog.setIntegration('Apartment catalogue', 'LIVE · ${_stays.length} LISTINGS', 'Loaded from Supabase.');
    } catch (e) {
      AppLog.add('Ошибка загрузки каталога', e.toString());
      AppLog.setIntegration('Apartment catalogue', 'LOAD ERROR', e.toString());
    } finally {
      if (mounted) setState(() => _catalogLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome) {
      return WelcomeStartPage(onContinue: () {
        AppLog.userAction('Welcome', 'Пользователь перешёл к каталогу квартир');
        setState(() => _showWelcome = false);
      });
    }
    final wide = MediaQuery.sizeOf(context).width >= 850;
    final pages = <Widget>[
      GuestPage(
        wide: wide,
        items: _stays,
        loading: _catalogLoading,
        onBook: book,
        onWeatherTap: () {
          AppLog.userAction('Главная погода', 'Открыт прогноз погоды в Бухаре');
          setState(() => tab = 1);
        },
      ),
      const WeatherPage(),
      BookingListPage(items: reservations),
      owner ? const OwnerPage() : const ProfilePage(),
      const ReportsPage(),
    ];
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Scaffold(
        body: Container(decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/backgrounds/main-background.JPG'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x99080D16), BlendMode.darken))), child: SafeArea(child: Column(children: [
          Expanded(child: Row(children: [
            if (wide) NavigationRail(
              selectedIndex: tab, onDestinationSelected: (v) { AppLog.userAction('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
              backgroundColor: bg, indicatorColor: const Color(0xFF29374A),
              labelType: NavigationRailLabelType.all, destinations: destinations(owner)),
            Expanded(child: pages[tab]),
          ])),
        ]))),
        bottomNavigationBar: wide ? null : NavigationBar(
          height: 70,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: tab, onDestinationSelected: (v) { AppLog.userAction('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
          backgroundColor: const Color(0xD9141D2B), indicatorColor: Colors.transparent,
          destinations: const [
            NavigationDestination(icon: Icon(CupertinoIcons.search), label: 'Поиск'),
            NavigationDestination(icon: Icon(CupertinoIcons.cloud), label: 'Погода'),
            NavigationDestination(icon: Icon(CupertinoIcons.ticket), label: 'Брони'),
            NavigationDestination(icon: Icon(CupertinoIcons.person), label: 'Профиль'),
            NavigationDestination(icon: Icon(CupertinoIcons.doc_text), label: 'Отчёты'),
          ],
        ),
      ),
    );
  }

  List<NavigationRailDestination> destinations(bool host) => const [
    NavigationRailDestination(icon: Icon(CupertinoIcons.search), label: Text('Поиск')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.cloud), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.ticket), label: Text('Брони')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.person), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(CupertinoIcons.doc_text), label: Text('Отчёты')),
  ];

  void book(Stay stay) {
    AppLog.userAction('Открытие карточки квартиры', stay.title);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ApartmentDetailsPage(
      stay: stay,
      onBook: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingPage(
        stay: stay,
        onSave: (v) => setState(() => reservations.add(v)),
      ))),
    )));
  }
}

class WelcomeStartPage extends StatelessWidget {
  final VoidCallback onContinue;
  const WelcomeStartPage({super.key, required this.onContinue});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/backgrounds/welcome-screen.JPG',
          fit: BoxFit.cover,
          cacheWidth: (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context)).round().clamp(900, 2200).toInt(),
          errorBuilder: (_, __, ___) => const ColoredBox(color: bg),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x18000000), Color(0x33000000), Color(0xAA000000)],
              stops: [0, .55, 1],
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: SizedBox(
                width: double.infinity,
                child: CupertinoButton.filled(
                  onPressed: onContinue,
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: const Text('Продолжить',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 16,
                      fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFF34475D), border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(20)),
    child: const Text('DEMO', style: TextStyle(color: lime, fontSize: 10, fontWeight: FontWeight.bold)));
}

class Frame extends StatelessWidget {
  final Widget child;
  const Frame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 1180), child: child));
}

class HomeWeatherSnapshot {
  final int temperature;
  final int code;
  final bool isDay;

  const HomeWeatherSnapshot({
    required this.temperature,
    required this.code,
    required this.isDay,
  });
}

Future<HomeWeatherSnapshot?> loadHomeWeather() async {
  const cacheKey = 'booking_home_weather_home_bukhara';
  HomeWeatherSnapshot? cached;
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(cacheKey);
    if (raw != null) {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final temperature = data['temperature'];
      final code = data['code'];
      if (temperature is num && code is num) {
        cached = HomeWeatherSnapshot(
          temperature: temperature.round(),
          code: code.toInt(),
          isDay: data['isDay'] as bool? ?? true,
        );
      }
    }
  } catch (e) {
    AppLog.add('Ошибка чтения кеша погоды на главной', e.toString());
  }

  if (BookingBackend.isInitialized) {
    try {
      final data = await BookingBackend.loadYandexWeatherForecast(
        latitude: 39.7747,
        longitude: 64.4286,
        days: 1,
      );
      final snapshot = HomeWeatherSnapshot(
        temperature: (data['current'] as num).round(),
        code: (data['code'] as num).toInt(),
        isDay: data['isDay'] as bool? ?? true,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode({
        'temperature': snapshot.temperature,
        'code': snapshot.code,
        'isDay': snapshot.isDay,
      }));
      AppLog.setIntegration('Weather API', 'YANDEX WEATHER', 'Bukhara current weather · cached');
      return snapshot;
    } catch (e) {
      AppLog.add('Yandex Weather недоступен на главном экране · резервный источник', e.toString());
    }
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '39.7747',
      'longitude': '64.4286',
      'current': 'temperature_2m,weather_code,is_day',
      'timezone': 'auto',
    });
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Open-Meteo HTTP ${response.statusCode}');
    }
    final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    final snapshot = HomeWeatherSnapshot(
      temperature: (current['temperature_2m'] as num).round(),
      code: (current['weather_code'] as num).toInt(),
      isDay: (current['is_day'] as num?)?.toInt() != 0,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode({
        'temperature': snapshot.temperature,
        'code': snapshot.code,
        'isDay': snapshot.isDay,
      }));
    } catch (e) {
      AppLog.add('Ошибка сохранения кеша погоды на главной', e.toString());
    }
    AppLog.setIntegration('Weather API', 'OPEN-METEO FALLBACK', 'Bukhara current weather · cache enabled');
    return snapshot;
  } catch (e) {
    AppLog.add('Ошибка обновления погоды на главной', 'Бухара | $e');
    return cached;
  } finally {
    client.close(force: true);
  }
}

class HomeWeatherChip extends StatefulWidget {
  final VoidCallback onTap;
  final Future<HomeWeatherSnapshot?> Function()? loadWeather;

  const HomeWeatherChip({
    super.key,
    required this.onTap,
    this.loadWeather,
  });

  @override
  State<HomeWeatherChip> createState() => _HomeWeatherChipState();
}

class _HomeWeatherChipState extends State<HomeWeatherChip> with WidgetsBindingObserver {
  HomeWeatherSnapshot? _weather;
  bool _loading = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final loader = widget.loadWeather ?? loadHomeWeather;
      final value = await loader();
      if (mounted && value != null) setState(() => _weather = value);
    } catch (e) {
      AppLog.add('Ошибка отображения погоды на главной', e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final temperature = _weather?.temperature;
    final temperatureLabel = temperature == null
        ? '—°'
        : '${temperature > 0 ? '+' : ''}$temperature°';
    final emoji = _weather == null
        ? '☁️'
        : weatherEmojiForCode(_weather!.code, isDay: _weather!.isDay);

    return Semantics(
      button: true,
      label: 'Открыть погоду в Бухаре. Температура: $temperatureLabel',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x55313D54),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 7),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(temperatureLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Text('Бухара', style: TextStyle(color: Colors.white70, fontSize: 9)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class GuestPage extends StatelessWidget {
  final bool wide;
  final ValueChanged<Stay> onBook;
  final List<Stay> items;
  final bool loading;
  final VoidCallback onWeatherTap;

  const GuestPage({
    super.key,
    required this.wide,
    required this.items,
    required this.loading,
    required this.onBook,
    required this.onWeatherTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 390;
    return Frame(child: ListView(
      padding: EdgeInsets.fromLTRB(compact ? 13 : 18, 8, compact ? 13 : 18, 18),
      children: [
        Row(children: [
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('BOOKING HOME', style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            Text('Private Apartments in Uzbekistan', style: TextStyle(color: Colors.white70, fontSize: 9)),
          ])),
          HomeWeatherChip(onTap: onWeatherTap),
        ]),
        const SizedBox(height: 18),
        const Padding(
          padding: EdgeInsets.only(left: 2, right: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Добро пожаловать в Бухару!',
                style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 23,
                  height: 1.08, fontWeight: FontWeight.w800, color: Colors.white)),
              SizedBox(height: 6),
              Text('Комфортные апартаменты для вашего отдыха',
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.3)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (loading) const Padding(padding: EdgeInsets.only(bottom: 10), child: LinearProgressIndicator()),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth < 340 ? 1 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: columns == 1 ? 1.35 : .98,
            ),
            itemBuilder: (context, index) => StayCard(
              stay: items[index],
              onTap: () {
                AppLog.userAction('Нажатие карточки квартиры', items[index].title);
                onBook(items[index]);
              },
            ),
          );
        }),
      ],
    ));
  }
}
class _PhotoAction extends StatelessWidget {
  final IconData icon; final VoidCallback onTap; final bool active;
  const _PhotoAction({required this.icon, required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x99131B2A), shape: const CircleBorder(),
    child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
      child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 19, color: active ? const Color(0xFFFF5577) : Colors.white))),
  );
}

class _AmenityIcon extends StatelessWidget {
  final IconData icon; final String label;
  const _AmenityIcon(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 42, height: 42, decoration: BoxDecoration(
      color: const Color(0x66313D54), borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: .12))),
      child: Icon(icon, size: 20, color: Colors.white)),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(fontSize: 8, color: Colors.white70)),
  ]);
}

class ApartmentDetailsPage extends StatefulWidget {
  final Stay stay;
  final VoidCallback onBook;
  const ApartmentDetailsPage({super.key, required this.stay, required this.onBook});
  @override
  State<ApartmentDetailsPage> createState() => _ApartmentDetailsPageState();
}

class _ApartmentDetailsPageState extends State<ApartmentDetailsPage> {
  bool favorite = false;
  void _openPhotoGallery(List<String> photos, int initialIndex) {
    AppLog.userAction('Галерея квартиры', 'Открыт просмотр фото ${initialIndex + 1} из ${photos.length} · ${widget.stay.title}');
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ApartmentPhotoViewer(
        photos: photos,
        initialIndex: initialIndex,
        apartmentTitle: widget.stay.title,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final apartmentNumber = widget.stay.imageAsset.split('apartment-').last.split('-').first;
    final gallery = widget.stay.photoUrls.isNotEmpty ? widget.stay.photoUrls : [
      'assets/apartments/apartment-$apartmentNumber-main.JPG',
      'assets/apartments/apartment-$apartmentNumber-2.JPG',
      'assets/apartments/apartment-$apartmentNumber-3.JPG',
      'assets/apartments/apartment-$apartmentNumber-interior.JPG',
    ];
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(children: [
        const ColoredBox(color: bg),
        SafeArea(child: Frame(child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
            child: SizedBox(height: MediaQuery.sizeOf(context).width > 700 ? 360 : 250,
              child: Stack(fit: StackFit.expand, children: [
                PageView.builder(
                  itemCount: gallery.length,
                  itemBuilder: (context, index) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openPhotoGallery(gallery, index),
                    child: Image(image: _apartmentImageProvider(gallery[index]), fit: BoxFit.cover, cacheWidth: 1600,
                    errorBuilder: (_, __, ___) => Container(color: panel,
                      child: const Center(child: Icon(Icons.apartment, size: 56, color: muted))),
                    ),
                  ),
                ),
                IgnorePointer(child: DecoratedBox(decoration: const BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0x55000000), Color(0x00000000), Color(0xD9000000)],
                  stops: [0, .42, 1],
                )))),
                Positioned(left: 8, right: 8, top: 4, child: Row(children: [
                  _PhotoAction(icon: Icons.arrow_back, onTap: () => Navigator.maybePop(context)),
                  const Spacer(),
                  _PhotoAction(icon: favorite ? Icons.favorite : Icons.favorite_border,
                    onTap: () => setState(() => favorite = !favorite), active: favorite),
                  const SizedBox(width: 7),
                  _PhotoAction(icon: Icons.ios_share, onTap: () => Share.share('${widget.stay.title} · ${widget.stay.place}')),
                ])),
                Positioned(left: 17, right: 17, bottom: 17, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.stay.title, style: const TextStyle(fontFamily: 'Manrope', fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 5),
                    if (widget.stay.details.isNotEmpty)
                      Row(children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 16),
                        const SizedBox(width: 4),
                        Text(widget.stay.details, style: const TextStyle(color: Colors.white, fontSize: 11)),
                      ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.location_on_outlined, color: Colors.white70, size: 14),
                      const SizedBox(width: 4),
                      Text(widget.stay.place, style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ]),
                  ],
                )),
              ]),
            ),
          )),
          SliverPadding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 120),
            sliver: SliverList(delegate: SliverChildListDelegate([
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: widget.stay.amenities.isNotEmpty
                  ? widget.stay.amenities.map((item) => Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: _AmenityIcon(
                        _amenityIconFor(item['key'] ?? ''),
                        item['label'] ?? 'Удобства',
                      ),
                    )).toList(growable: false)
                  : widget.stay.backendId == null
                    ? const [
                        _AmenityIcon(Icons.wifi, 'Wi-Fi'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.directions_car_filled_outlined, 'Парковка'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.ac_unit, 'Кондиционер'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.tv, 'ТВ'),
                        SizedBox(width: 12),
                        _AmenityIcon(Icons.pets_outlined, 'Удобства'),
                      ]
                    : const [Text('Удобства пока не указаны', style: TextStyle(color: muted, fontSize: 11))]),
              ),
              const SizedBox(height: 18),
              const Text('Галерея', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SizedBox(height: 92, child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gallery.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) => GestureDetector(
                  onTap: () => _openPhotoGallery(gallery, index),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: AspectRatio(aspectRatio: 1.35, child: Image(image: _apartmentImageProvider(gallery[index]), fit: BoxFit.cover, cacheWidth: 640,
                      errorBuilder: (_, __, ___) => Container(color: panel,
                        child: const Icon(Icons.image_not_supported_outlined, color: muted)))),
                  ),
                ),
              )),
              const SizedBox(height: 22),
              const Text('Описание', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(widget.stay.description.isNotEmpty
                  ? widget.stay.description
                  : widget.stay.backendId == null
                    ? 'Частные апартаменты в Бухаре. Подробные сведения об объекте уточняются.'
                    : 'Описание квартиры пока не добавлено владельцем.',
                style: const TextStyle(color: muted, height: 1.55)),
              const SizedBox(height: 20),
              const Text('Отзывы', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const InfoPanel('Рейтинг из каталога', 'Показатель пока хранится в исходной карточке. Подключение подтверждённых отзывов и автоматический пересчёт рейтинга ещё не выполнены.'),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ApartmentReviewsPage(stay: widget.stay))),
                icon: const Icon(Icons.rate_review_outlined), label: const Text('Открыть отзывы'),
              ),
            ]))),
        ]))),
        Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: Container(
          padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
          decoration: BoxDecoration(color: const Color(0xEE141D2B),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .12)))),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('от ' + widget.stay.displayPrice, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const Text('за ночь', style: TextStyle(color: muted, fontSize: 11)),
            ])),
            FilledButton(onPressed: widget.onBook,
              style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15)),
              child: const Text('Забронировать')),
          ]),
        ))),
      ]),
    );
  }
}

class ApartmentPhotoViewer extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final String apartmentTitle;
  const ApartmentPhotoViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
    required this.apartmentTitle,
  });

  @override
  State<ApartmentPhotoViewer> createState() => _ApartmentPhotoViewerState();
}

class _ApartmentPhotoViewerState extends State<ApartmentPhotoViewer> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) => Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Image(
                  image: _apartmentImageProvider(widget.photos[index]),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  cacheWidth: (MediaQuery.sizeOf(context).width *
                    MediaQuery.devicePixelRatioOf(context)).round().clamp(800, 2400).toInt(),
                  errorBuilder: (_, __, ___) => const Icon(
                    CupertinoIcons.photo, color: Colors.white54, size: 64),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8, left: 12, right: 12,
            child: Row(
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 23),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.photos.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 18, right: 18, bottom: 16,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  widget.apartmentTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ReviewDraft {
  final int rating;
  final String comment;
  const ReviewDraft(this.rating, this.comment);
}

class ApartmentReviewsPage extends StatefulWidget {
  final Stay stay;
  const ApartmentReviewsPage({super.key, required this.stay});
  @override
  State<ApartmentReviewsPage> createState() => _ApartmentReviewsPageState();
}

class _ApartmentReviewsPageState extends State<ApartmentReviewsPage> {
  List<Map<String, dynamic>> _reviews = const [];
  bool _loading = false;
  bool _canReview = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (!BookingBackend.isInitialized || widget.stay.backendId == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      _reviews = await BookingBackend.loadApartmentReviews(widget.stay.backendId!);
      if (BookingBackend.currentUser != null) {
        _canReview = await BookingBackend.reviewableReservationId(widget.stay.backendId!) != null;
      } else {
        _canReview = false;
      }
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка загрузки отзывов', e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openReviewForm() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null || widget.stay.backendId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Чтобы оставить отзыв, войдите в аккаунт после подключения сервера.')),
      );
      return;
    }
    try {
      final reservationId = await BookingBackend.reviewableReservationId(widget.stay.backendId!);
      if (reservationId == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Отзыв доступен после завершённого проживания.')),
        );
        return;
      }
      final controller = TextEditingController();
      int rating = 5;
      String? validationError;
      final draft = await showDialog<ReviewDraft>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1B2437),
            title: const Text('Оставить отзыв'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Ваша оценка', style: TextStyle(color: muted, fontSize: 12)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setDialogState(() => rating = index + 1),
                  icon: Icon(Icons.star_rounded, color: index < rating ? const Color(0xFFFFC84A) : Colors.white24, size: 28),
                ))),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Ваш комментарий (от 10 символов)'),
              ),
              if (validationError != null)
                Text(validationError!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11)),
            ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
              FilledButton(
                onPressed: () {
                  final comment = controller.text.trim();
                  if (comment.length < 10) {
                    setDialogState(() => validationError = 'Добавьте не менее 10 символов.');
                    return;
                  }
                  Navigator.pop(dialogContext, ReviewDraft(rating, comment));
                },
                child: const Text('Отправить'),
              ),
            ],
          ),
        ),
      );
      controller.dispose();
      if (draft == null) return;
      final reviewId = await BookingBackend.submitApartmentReview(
        reservationId: reservationId,
        rating: draft.rating,
        comment: draft.comment,
      );
      AppLog.add('Отзыв отправлен', 'Квартира: ${widget.stay.title} · ID: $reviewId');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Спасибо! Ваш подтверждённый отзыв опубликован.')),
      );
      await _loadReviews();
    } catch (e) {
      AppLog.add('Ошибка отправки отзыва', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить отзыв: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.stay.details.split(' · ');
    final demoRating = parts.isNotEmpty ? parts.first : '—';
    final demoCount = parts.length > 1 ? parts[1] : 'Демо-данные';
    final average = _reviews.isEmpty
        ? demoRating
        : (_reviews.map((row) => (row['rating'] as num?)?.toDouble() ?? 0)
            .reduce((a, b) => a + b) / _reviews.length).toStringAsFixed(1);
    final count = _reviews.isEmpty ? demoCount : '${_reviews.length} отзывов';
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          Row(children: [
            IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
            const Expanded(child: Text('Отзывы', textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
            IconButton(onPressed: _loadReviews, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
          ]),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) InfoPanel('Не удалось загрузить отзывы', _error!),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: .09))),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 27),
                const SizedBox(width: 7),
                Text(average, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              ]),
              Text(_reviews.isEmpty ? 'Демонстрационный рейтинг · $count' : 'на основе $count',
                style: const TextStyle(color: muted, fontSize: 10)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                Icon(Icons.star, color: index < (_reviews.isEmpty ? 5 : double.tryParse(average)!.round())
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 19))),
            ]),
          ),
          const SizedBox(height: 14),
          if (_reviews.isEmpty) Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Column(children: [
              const Icon(Icons.rate_review_outlined, size: 32, color: muted),
              const SizedBox(height: 9),
              const Text('Отзывы гостей', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Пока нет опубликованных комментариев. Демонстрационные звёзды сохраняются для тестирования; вымышленные имена и отзывы не показываются.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 10, height: 1.45)),
            ]),
          ) else ..._reviews.map((review) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xAA242F43),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(review['guest_display_name']?.toString() ?? 'Гость',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                Text(review['created_at']?.toString().split('T').first ?? '',
                  style: const TextStyle(color: muted, fontSize: 9)),
              ]),
              const SizedBox(height: 4),
              Row(children: List.generate(5, (index) => Icon(Icons.star_rounded,
                color: index < ((review['rating'] as num?)?.toInt() ?? 0)
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 14))),
              const SizedBox(height: 7),
              Text(review['comment']?.toString() ?? '', style: const TextStyle(fontSize: 11, height: 1.45)),
            ]),
          )),
        ])),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          decoration: BoxDecoration(color: const Color(0xEE151E2D),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
          child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
            onPressed: _canReview ? _openReviewForm : () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Отзыв доступен после завершённого проживания и входа в аккаунт.'))),
            style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
            child: const Text('Оставить отзыв'),
          )),
        ),
      ])),
    );
  }
}

class SearchPanel extends StatelessWidget {
  const SearchPanel({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('НАЙТИ ЖИЛЬЁ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.6)),
      const SizedBox(height: 14),
      const SearchInfo(Icons.location_on_outlined, 'Город', 'Бухара, Узбекистан'),
      const Divider(color: Colors.white12, height: 24),
      const Wrap(spacing: 26, runSpacing: 14, children: [
        SearchInfo(Icons.calendar_today_outlined, 'Заезд', 'Выбрать дату'),
        SearchInfo(Icons.event_available_outlined, 'Выезд', 'Выбрать дату'),
        SearchInfo(Icons.people_outline, 'Гости', '2 взрослых'),
      ]),
      const SizedBox(height: 15),
      FilledButton.icon(onPressed: () { AppLog.userAction('Поиск квартир', 'Нажата кнопка Найти квартиру'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Показаны тестовые квартиры'))); },
        icon: const Icon(Icons.search), label: const Text('Найти квартиру'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15))),
    ]));
}

class SearchInfo extends StatelessWidget {
  final IconData icon; final String title, value;
  const SearchInfo(this.icon, this.title, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: lime, size: 19), const SizedBox(width: 9),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 10)),
      Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  ]);
}

class StayCard extends StatelessWidget {
  final Stay stay; final VoidCallback onTap;
  const StayCard({super.key, required this.stay, required this.onTap});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(13),
    child: Material(
      color: const Color(0xAA1A2232),
      child: InkWell(
        onTap: onTap,
        child: Stack(fit: StackFit.expand, children: [
          Image(image: _apartmentImageProvider(
            stay.photoUrls.isNotEmpty ? stay.photoUrls.first : stay.imageAsset,
          ), fit: BoxFit.cover,
            cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round().clamp(500, 1600).toInt(),
            errorBuilder: (_, __, ___) => Container(color: stay.color)),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x33000000), Color(0xE8000000)],
              stops: [0, .42, 1]),
          )),
          Positioned(left: 9, right: 8, bottom: 9, child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(stay.title.replaceFirst('Апартаменты ', 'Апартаменты\n'),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Manrope', color: Colors.white, fontSize: 11, height: 1.08, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(children: [
                if (stay.details.isNotEmpty) ...[
                  const Icon(Icons.star_rounded, color: Color(0xFFFFC84A), size: 12),
                  const SizedBox(width: 3),
                  Expanded(child: Text(stay.details, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 9))),
                  const SizedBox(width: 6),
                ] else
                  const Expanded(child: Text('Рейтинг и отзывы',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white70, fontSize: 9))),
                Text('от ${stay.displayPrice}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
              ]),
            ],
          )),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            border: Border.all(color: Colors.white.withValues(alpha: .27), width: .8),
            borderRadius: BorderRadius.circular(13),
          ))),
        ]),
      ),
    ),
  );
}
class BookingPage extends StatefulWidget {
  final Stay stay; final ValueChanged<String> onSave;
  const BookingPage({super.key, required this.stay, required this.onSave});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  late DateTimeRange selectedDates;
  late DateTime visibleMonth;
  int guests = 1;
  final selected = <String>{};
  final Set<String> _unavailableDates = {};
  bool _availabilityLoading = false;
  final wishes = TextEditingController();
  final prices = {
    'Встреча и трансфер': 80000,
    'Обратный трансфер': 80000,
    'Поиск гида': 150000,
    'Автомобиль с водителем': 200000,
    'Продукты к приезду': 0,
  };
  int get nights => selectedDates.duration.inDays;
  int get extra => selected.fold(0, (sum, name) => sum + (prices[name] ?? 0));
  int get total => widget.stay.nightlyRateUzs * nights + extra;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
    selectedDates = DateTimeRange(start: start, end: start.add(const Duration(days: 1)));
    visibleMonth = DateTime(start.year, start.month);
    _loadAvailability();
  }

  @override
  void dispose() { wishes.dispose(); super.dispose(); }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  bool _isUnavailable(DateTime date) => _unavailableDates.contains(_dateKey(date));

  bool _rangeContainsUnavailable(DateTime start, DateTime end) {
    var date = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (date.isBefore(last)) {
      if (_isUnavailable(date)) return true;
      date = date.add(const Duration(days: 1));
    }
    return false;
  }

  Future<void> _loadAvailability() async {
    final apartmentId = widget.stay.backendId;
    if (!BookingBackend.isInitialized || apartmentId == null) return;
    if (mounted) setState(() => _availabilityLoading = true);
    try {
      final today = DateTime.now();
      final periods = await BookingBackend.loadApartmentUnavailablePeriods(
        apartmentId: apartmentId,
        from: DateTime(today.year, today.month, today.day),
        to: DateTime(today.year + 1, today.month, today.day),
      );
      final dates = <String>{};
      for (final period in periods) {
        final start = DateTime.parse(period['check_in'].toString());
        final end = DateTime.parse(period['check_out'].toString());
        var day = DateTime(start.year, start.month, start.day);
        final last = DateTime(end.year, end.month, end.day);
        while (day.isBefore(last)) {
          dates.add(_dateKey(day));
          day = day.add(const Duration(days: 1));
        }
      }
      if (mounted) setState(() {
        _unavailableDates
          ..clear()
          ..addAll(dates);
        if (_isUnavailable(selectedDates.start)) {
          var candidate = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
          var attempts = 0;
          while (_isUnavailable(candidate) && attempts < 365) {
            candidate = candidate.add(const Duration(days: 1));
            attempts++;
          }
          if (!_isUnavailable(candidate)) {
            selectedDates = DateTimeRange(
              start: candidate,
              end: candidate.add(const Duration(days: 1)),
            );
            visibleMonth = DateTime(candidate.year, candidate.month);
          }
        }
      });
      AppLog.setIntegration('Apartment availability', 'LIVE · ${dates.length} OCCUPIED DAYS');
    } catch (e) {
      AppLog.add('Ошибка загрузки доступности квартиры', e.toString());
      AppLog.setIntegration('Apartment availability', 'LOAD ERROR', e.toString());
    } finally {
      if (mounted) setState(() => _availabilityLoading = false);
    }
  }

  void _selectDate(DateTime date) {
    if (!date.isAfter(DateTime.now()) ||
        date.month != visibleMonth.month || date.year != visibleMonth.year) return;
    final choosingStart = date.isBefore(selectedDates.start) ||
        DateUtils.isSameDay(date, selectedDates.start);
    if (choosingStart && _isUnavailable(date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Эта дата уже занята. Выберите другой заезд.')),
      );
      return;
    }
    if (!choosingStart && _rangeContainsUnavailable(selectedDates.start, date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выбранный период пересекается с занятой датой.')),
      );
      return;
    }
    setState(() {
      if (choosingStart) {
        selectedDates = DateTimeRange(start: date, end: date.add(const Duration(days: 1)));
      } else {
        selectedDates = DateTimeRange(start: selectedDates.start, end: date);
      }
    });
    AppLog.userAction('Выбор даты', 'Заезд: ${selectedDates.start.toIso8601String()} · Выезд: ${selectedDates.end.toIso8601String()}');
  }

  String _monthName(DateTime date) {
    const months = ['Январь','Февраль','Март','Апрель','Май','Июнь','Июль','Август','Сентябрь','Октябрь','Ноябрь','Декабрь'];
    return '${months[date.month - 1]} ${date.year}';
  }

  Future<void> _finishBooking(Set<String> services, String serviceDetails) async {
    final serviceNote = services.isEmpty
        ? ''
        : 'Запрошенные услуги (ожидают согласования владельцем): ${services.join(', ')}';
    final note = [wishes.text.trim(), serviceDetails.trim(), serviceNote]
        .where((part) => part.isNotEmpty)
        .join('\n');
    try {
      if (BookingBackend.isInitialized) {
        if (BookingBackend.currentUser == null) {
          throw StateError('Сначала войдите в аккаунт в разделе «Профиль».');
        }
        if (widget.stay.backendId == null) {
          throw StateError('Эта квартира пока не синхронизирована с серверным каталогом.');
        }
        final reservationId = await BookingBackend.createReservation(
          apartmentId: widget.stay.backendId!,
          checkIn: selectedDates.start,
          checkOut: selectedDates.end,
          guestCount: guests,
          guestNote: note,
        );
        final productRequested = services.any((item) => item.toLowerCase().contains('продукт'));
        final serviceSelections = services.where((item) => !item.toLowerCase().contains('продукт')).toList();
        String serviceResult = services.isEmpty ? 'не выбраны' : 'ожидают передачи';
        final serviceIssues = <String>[];

        if (serviceSelections.isNotEmpty && widget.stay.backendOwnerId != null) {
          try {
            final catalogue = await BookingBackend.loadAvailableServices(widget.stay.backendOwnerId!);
            final requested = <Map<String, dynamic>>[];
            final usedServiceIds = <String>{};
            for (final selection in serviceSelections) {
              final name = selection.toLowerCase();
              final candidates = name.contains('гид')
                  ? ['гид', 'экскурс', 'guide']
                  : ['водител', 'трансфер', 'driver', 'transfer', 'авто'];
              BookingService? match;
              for (final item in catalogue) {
                final serviceName = item.name.toLowerCase();
                if (!usedServiceIds.contains(item.id) && candidates.any(serviceName.contains)) {
                  match = item;
                  break;
                }
              }
              if (match != null) {
                usedServiceIds.add(match.id);
                requested.add({
                  'service_id': match.id,
                  'quantity': 1,
                  'details': serviceDetails.trim().isEmpty ? wishes.text.trim() : serviceDetails.trim(),
                });
              }
            }
            if (requested.isNotEmpty) {
              await BookingBackend.selectReservationServices(
                reservationId: reservationId,
                items: requested,
              );
              serviceResult = 'услуги переданы владельцу на согласование';
            }
            if (requested.length != serviceSelections.length) {
              serviceIssues.add('Не все выбранные услуги найдены в серверном каталоге.');
            }
          } catch (e) {
            serviceIssues.add('Услуги: $e');
            AppLog.add('Ошибка передачи услуг владельцу', e.toString());
          }
        } else if (serviceSelections.isNotEmpty) {
          serviceIssues.add('Не найден владелец квартиры для привязки услуг.');
        }

        if (productRequested) {
          final match = RegExp(r'Продукты к приезду:\s*([\s\S]+)', caseSensitive: false)
              .firstMatch(serviceDetails);
          final rawItems = (match?.group(1) ?? '')
              .split(RegExp(r'[,;\n]+'))
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList(growable: false);
          if (rawItems.isEmpty) {
            serviceIssues.add('Укажите список продуктов в разделе «Магазин».');
          } else {
            try {
              final items = rawItems.map((raw) {
                final quantityMatch = RegExp(r'^(.*?)(?:\s*[xх×]\s*(\d+))?$').firstMatch(raw);
                final name = (quantityMatch?.group(1) ?? raw).trim();
                final quantity = int.tryParse(quantityMatch?.group(2) ?? '') ?? 1;
                return <String, Object?>{'name': name, 'quantity': quantity};
              }).toList(growable: false);
              final orderId = await BookingBackend.createGroceryOrder(
                reservationId: reservationId,
                items: items,
              );
              serviceResult = serviceResult == 'не выбраны'
                  ? 'список продуктов отправлен владельцу'
                  : '$serviceResult; список продуктов отправлен владельцу';
              AppLog.add('Создан запрос продуктов', 'Заказ: $orderId · Бронь: $reservationId');
            } catch (e) {
              serviceIssues.add('Продукты: $e');
              AppLog.add('Ошибка создания запроса продуктов', e.toString());
            }
          }
        }
        final serviceIssue = serviceIssues.isEmpty ? null : serviceIssues.join(' ');
        AppLog.add('Создана серверная заявка', 'ID: $reservationId · ${widget.stay.title}');
        widget.onSave('ЗАЯВКА · $reservationId · ${widget.stay.title} · ${selectedDates.start.toIso8601String()} — ${selectedDates.end.toIso8601String()} · $nights ноч. · $guests гостей · Услуги: $serviceResult');
        if (serviceIssue != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Заявка создана. Услуги не все переданы: $serviceIssue')),
          );
        }
      } else {
        AppLog.add('Создание DEMO-брони', 'Объект: ${widget.stay.title}; заезд: ${selectedDates.start}; выезд: ${selectedDates.end}; ночей: $nights; гостей: $guests; сумма: $total UZS; услуги: ${services.join(', ')}');
        widget.onSave('DEMO · ${widget.stay.title} · ${selectedDates.start.toIso8601String()} — ${selectedDates.end.toIso8601String()} · $nights ноч. · $guests гостей · Итого: $total UZS · Услуги: ${services.join(', ')}' +
          (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
      }
      if (!mounted) return;
      Navigator.pop(context);
      Navigator.pop(context);
    } catch (e) {
      AppLog.add('Ошибка оформления бронирования', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Бронирование не создано: $e')),
      );
    }
  }

  Widget _calendar() {
    final firstWeekday = DateTime(visibleMonth.year, visibleMonth.month, 1).weekday - 1;
    final daysInMonth = DateUtils.getDaysInMonth(visibleMonth.year, visibleMonth.month);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
      decoration: BoxDecoration(
        color: const Color(0xB820293B),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withValues(alpha: .10)),
      ),
      child: Column(children: [
        Row(children: [
          const Expanded(child: Text('Выберите даты',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w700))),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month - 1)),
            icon: const Icon(Icons.chevron_left, size: 18),
          ),
          Text(_monthName(visibleMonth), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month + 1)),
            icon: const Icon(Icons.chevron_right, size: 18),
          ),
        ]),
        if (_availabilityLoading)
          const Padding(padding: EdgeInsets.only(bottom: 5),
            child: LinearProgressIndicator(minHeight: 2)),
        if (BookingBackend.isInitialized && widget.stay.backendId != null)
          const Padding(padding: EdgeInsets.only(bottom: 6),
            child: Text('Занятые даты отмечены серым · проверка доступности с сервера',
              style: TextStyle(color: muted, fontSize: 9))),
        const SizedBox(height: 5),
        Row(children: [
          'Пн','Вт','Ср','Чт','Пт','Сб','Вс'
        ].map((day) => Expanded(child: Center(child: Text(day,
          style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w600))))).toList()),
        const SizedBox(height: 7),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7, mainAxisSpacing: 3, crossAxisSpacing: 2, childAspectRatio: 1.2,
          ),
          itemBuilder: (context, index) {
            final day = index - firstWeekday + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = DateTime(visibleMonth.year, visibleMonth.month, day);
            final start = DateUtils.isSameDay(date, selectedDates.start);
            final end = DateUtils.isSameDay(date, selectedDates.end);
            final inRange = date.isAfter(selectedDates.start) && date.isBefore(selectedDates.end);
            final unavailable = _isUnavailable(date);
            final canCheckout = date.isAfter(selectedDates.start) &&
                !_rangeContainsUnavailable(selectedDates.start, date);
            final disabled = !date.isAfter(DateTime.now()) || (unavailable && !canCheckout);
            return Center(child: Material(
              color: start || end ? lime : inRange ? const Color(0x554078F8) : unavailable ? const Color(0x553B4658) : Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: disabled ? null : () => _selectDate(date),
                child: SizedBox(width: 31, height: 31, child: Center(child: Text('$day',
                  style: TextStyle(
                    color: start || end ? Colors.white : unavailable ? Colors.white54 : disabled ? Colors.white30 : Colors.white,
                    fontSize: 11, fontWeight: start || end ? FontWeight.w800 : FontWeight.w500,
                  ),
                ))),
              ),
            ));
          },
        ),
      ]),
    );
  }

  Widget _serviceTile(String title, String subtitle, IconData icon, bool value, ValueChanged<bool> onChanged) =>
    Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: const Color(0x99242F43),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .09)),
      ),
      child: Material(color: Colors.transparent, child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: lime,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        secondary: Container(
          width: 38, height: 38,
          decoration: BoxDecoration(color: const Color(0x553D67B8), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: const TextStyle(color: muted, fontSize: 9)),
      )),
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 18), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
          const Expanded(child: Text('Бронирование', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 8),
        _calendar(),
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(color: const Color(0xB820293B), borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withValues(alpha: .10))),
          child: Row(children: [
            const Text('Гости', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests > 1 ? () => setState(() => guests--) : null,
              icon: const Icon(Icons.remove_circle_outline, size: 21),
            ),
            Text('$guests ${guests == 1 ? 'гость' : 'гостей'}', style: const TextStyle(fontSize: 11)),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests < widget.stay.maxGuests ? () => setState(() => guests++) : null,
              icon: const Icon(Icons.add_circle_outline, size: 21),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Дополнительные услуги', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        _serviceTile('Магазин', 'Продукты и товары к приезду', Icons.shopping_cart_outlined,
          selected.contains('Продукты к приезду'), (v) => setState(() => v ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду'))),
        _serviceTile('Водитель', 'Трансфер и поездки по городу', selected.contains('Автомобиль с водителем') ? Icons.directions_car_filled : Icons.directions_car_outlined,
          selected.contains('Встреча и трансфер') || selected.contains('Автомобиль с водителем'), (v) => setState(() {
            if (v) { selected.add('Встреча и трансфер'); }
            else { selected.remove('Встреча и трансфер'); selected.remove('Обратный трансфер'); selected.remove('Автомобиль с водителем'); }
          })),
        _serviceTile('Гид', 'Экскурсии по Бухаре', Icons.tour_outlined,
          selected.contains('Поиск гида'), (v) => setState(() => v ? selected.add('Поиск гида') : selected.remove('Поиск гида'))),
        if (selected.contains('Продукты к приезду'))
          Padding(padding: const EdgeInsets.only(top: 4), child: TextField(
            controller: wishes, maxLines: 2,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Что подготовить к приезду?',
              filled: true, fillColor: const Color(0x99242F43),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            ),
          )),
      ])),
      Container(
        padding: const EdgeInsets.fromLTRB(17, 10, 17, 10),
        decoration: BoxDecoration(color: const Color(0xEE151E2D),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
        child: SizedBox(width: double.infinity, height: 48, child: FilledButton(
          onPressed: () {
            AppLog.userAction('Переход к деталям сервиса',
              'Объект: ${widget.stay.title}; заезд: ${selectedDates.start}; выезд: ${selectedDates.end}; ночей: $nights; гостей: $guests');
            Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailsPage(
              stay: widget.stay,
              selectedServices: Set<String>.from(selected),
              onDone: (selection) {
                setState(() {
                  selected
                    ..clear()
                    ..addAll(selection.services);
                });
                _finishBooking(selection.services, selection.details);
              },
            )));
          },
          child: const Text('Продолжить', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        )),
      ),
    ])),
  );
}

class ServiceSelection {
  final Set<String> services;
  final String details;
  const ServiceSelection(this.services, this.details);
}

class ServiceDetailsPage extends StatefulWidget {
  final Stay stay;
  final Set<String> selectedServices;
  final ValueChanged<ServiceSelection> onDone;
  const ServiceDetailsPage({super.key, required this.stay, required this.selectedServices, required this.onDone});
  @override
  State<ServiceDetailsPage> createState() => _ServiceDetailsPageState();
}

class _ServiceDetailsPageState extends State<ServiceDetailsPage> {
  late final Set<String> selected;
  final _driverNotes = TextEditingController();
  final _productNotes = TextEditingController();
  String _tripType = 'Аэропорт';
  String _guideGender = 'Без предпочтения';
  DateTime? _pickupDate;
  TimeOfDay? _pickupTime;
  bool _returnTransfer = false;
  DateTime? _returnDate;
  TimeOfDay? _returnTime;

  bool get _driverSelected =>
      selected.contains('Встреча и трансфер') || selected.contains('Автомобиль с водителем');

  @override
  void initState() {
    super.initState();
    selected = Set<String>.from(widget.selectedServices);
  }

  @override
  void dispose() {
    _driverNotes.dispose();
    _productNotes.dispose();
    super.dispose();
  }

  Future<void> _chooseDate({required bool returning}) async {
    final now = DateTime.now();
    final initial = returning
        ? (_returnDate ?? _pickupDate ?? now.add(const Duration(days: 1)))
        : (_pickupDate ?? now.add(const Duration(days: 1)));
    final value = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(now.year, now.month, now.day)) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, now.month, now.day),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (returning) {
        _returnDate = value;
      } else {
        _pickupDate = value;
        if (_returnDate != null && !_returnDate!.isAfter(value)) {
          _returnDate = value.add(const Duration(days: 1));
        }
      }
    });
  }

  Future<void> _chooseTime({required bool returning}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: returning ? (_returnTime ?? TimeOfDay.now()) : (_pickupTime ?? TimeOfDay.now()),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (returning) {
        _returnTime = value;
      } else {
        _pickupTime = value;
      }
    });
  }

  String _dateLabel(DateTime? date) => date == null
      ? 'Выбрать дату'
      : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

  String _timeLabel(TimeOfDay? time) {
    if (time == null) return 'Выбрать время';
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _submit() {
    if (_driverSelected && (_pickupDate == null || _pickupTime == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите дату и время подачи автомобиля.')),
      );
      return;
    }
    if (_returnTransfer && _pickupDate != null && _returnDate != null && !_returnDate!.isAfter(_pickupDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Обратный трансфер должен быть позже подачи автомобиля.')),
      );
      return;
    }
    if (_returnTransfer && (_returnDate == null || _returnTime == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите дату и время обратного трансфера.')),
      );
      return;
    }
    final details = <String>[];
    if (_driverSelected) {
      details.add('Водитель: $_tripType; подача: ${_dateLabel(_pickupDate)} ${_timeLabel(_pickupTime)}; место/маршрут: ${_driverNotes.text.trim()}');
      if (_returnTransfer) {
        details.add('Обратный трансфер: ${_dateLabel(_returnDate)} ${_timeLabel(_returnTime)}');
      }
    }
    if (selected.contains('Поиск гида')) {
      details.add('Предпочтение по полу гида: $_guideGender');
    }
    if (selected.contains('Продукты к приезду') && _productNotes.text.trim().isNotEmpty) {
      details.add('Продукты к приезду: ${_productNotes.text.trim()}');
    }
    widget.onDone(ServiceSelection(Set<String>.from(selected), details.join('\n')));
  }

  Widget _service(IconData icon, String title, String subtitle, String keyName) {
    final active = selected.contains(keyName);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: .08))),
      child: Row(children: [
        Container(width: 38, height: 38,
          decoration: BoxDecoration(color: const Color(0x553B67B8), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, color: Colors.white, size: 20)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 9)),
        ])),
        const Text('по запросу', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: muted)),
        const SizedBox(width: 7),
        Switch(value: active, onChanged: (v) => setState(() {
          if (v) { selected.add(keyName); } else { selected.remove(keyName); }
        }), activeThumbColor: lime),
      ]),
    );
  }

  Widget _dateTimeRow({
    required String title,
    required DateTime? date,
    required TimeOfDay? time,
    required VoidCallback onDate,
    required VoidCallback onTime,
  }) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
    const SizedBox(height: 6),
    Row(children: [
      Expanded(child: OutlinedButton.icon(
        onPressed: onDate,
        icon: const Icon(Icons.calendar_today_outlined, size: 15),
        label: Text(_dateLabel(date), style: const TextStyle(fontSize: 10)),
      )),
      const SizedBox(width: 7),
      Expanded(child: OutlinedButton.icon(
        onPressed: onTime,
        icon: const Icon(Icons.access_time, size: 15),
        label: Text(_timeLabel(time), style: const TextStyle(fontSize: 10)),
      )),
    ]),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(15, 6, 15, 16), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, size: 20)),
          const Expanded(child: Text('Детали сервиса', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 7),
        Container(
          height: 142,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF34465F), Color(0xFF182233)]),
            border: Border.all(color: Colors.white.withValues(alpha: .10)),
          ),
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/services/transfer-car.jpg', fit: BoxFit.cover, cacheWidth: 1200, errorBuilder: (_, __, ___) => const ColoredBox(color: panel))),
            const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Color(0xCC080D16)])))),
            Positioned(left: 15, bottom: 15, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('Водитель', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              SizedBox(height: 4),
              Text('Трансфер и поездки по Бухаре', style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.25)),
            ])),
          ]),
        ),
        const SizedBox(height: 13),
        _service(Icons.directions_car_outlined, 'Трансфер', 'Аэропорт, железнодорожный или автовокзал', 'Встреча и трансфер'),
        _service(Icons.directions_car_filled_outlined, 'Водитель по городу', 'Автомобиль с водителем на выбранное время', 'Автомобиль с водителем'),
        _service(Icons.person_outline, 'Гид', 'Экскурсии по Бухаре', 'Поиск гида'),
        _service(Icons.shopping_cart_outlined, 'Магазин', 'Продукты и товары к приезду', 'Продукты к приезду'),
        if (_driverSelected) Container(
          margin: const EdgeInsets.only(top: 3, bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Данные для водителя', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _tripType,
              decoration: const InputDecoration(labelText: 'Тип поездки'),
              items: const ['Аэропорт', 'Железнодорожный вокзал', 'Автовокзал', 'Поездка по городу']
                  .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
              onChanged: (value) { if (value != null) setState(() => _tripType = value); },
            ),
            const SizedBox(height: 8),
            _dateTimeRow(
              title: 'Дата и время подачи (AM/PM)',
              date: _pickupDate,
              time: _pickupTime,
              onDate: () => _chooseDate(returning: false),
              onTime: () => _chooseTime(returning: false),
            ),
            TextField(
              controller: _driverNotes,
              decoration: const InputDecoration(labelText: 'Номер рейса / место встречи / адрес'),
              minLines: 1,
              maxLines: 2,
            ),
            Material(color: Colors.transparent, child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _returnTransfer,
              onChanged: (value) => setState(() => _returnTransfer = value),
              title: const Text('Нужен обратный трансфер', style: TextStyle(fontSize: 11)),
            )),
            if (_returnTransfer) _dateTimeRow(
              title: 'Дата и время обратной подачи (AM/PM)',
              date: _returnDate,
              time: _returnTime,
              onDate: () => _chooseDate(returning: true),
              onTime: () => _chooseTime(returning: true),
            ),
          ]),
        ),
        if (selected.contains('Поиск гида')) Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12)),
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _guideGender,
                decoration: const InputDecoration(labelText: 'Предпочтение по полу гида'),
                items: const ['Без предпочтения', 'Мужчина', 'Женщина']
                    .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                onChanged: (value) { if (value != null) setState(() => _guideGender = value); },
              ),
              const SizedBox(height: 10),
              Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _guideGender = 'Мужчина'),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _guideGender == 'Мужчина' ? lime : Colors.white24,
                      width: _guideGender == 'Мужчина' ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/services/guide-man.JPG',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: panel),
                      ),
                      const Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: Color(0xAA080D16),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: EdgeInsets.all(7),
                              child: Text(
                                'Гид-мужчина',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _guideGender = 'Женщина'),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _guideGender == 'Женщина' ? lime : Colors.white24,
                      width: _guideGender == 'Женщина' ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/services/guide-woman.JPG',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: panel),
                      ),
                      const Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: Color(0xAA080D16),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: EdgeInsets.all(7),
                              child: Text(
                                'Гид-женщина',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
              ]),
            ],
          ),
        ),
        if (selected.contains('Продукты к приезду')) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: _productNotes,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Список через запятую · количество укажите x2 (например, молоко x2)',
              filled: true,
              fillColor: const Color(0x99242F43),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withValues(alpha: .08))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Выбранные услуги', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 9),
            if (selected.isEmpty)
              const Text('Пока ничего не выбрано', style: TextStyle(color: muted, fontSize: 10))
            else ...selected.map((name) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(Icons.check_circle, color: Color(0xFF4DBB83), size: 16),
                const SizedBox(width: 7),
                Expanded(child: Text(name, style: const TextStyle(fontSize: 10))),
              ]),
            )),
            const SizedBox(height: 5),
            const Text('Окончательная стоимость дополнительных услуг будет рассчитана по серверному каталогу и, если требуется, согласована владельцем.',
              style: TextStyle(color: muted, fontSize: 9, height: 1.4)),
          ]),
        ),
      ])),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        decoration: BoxDecoration(color: const Color(0xEE151E2D),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .10)))),
        child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
          child: const Text('Готово', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        )),
      ),
    ])),
  );
}

class OwnerPage extends StatefulWidget {
  const OwnerPage({super.key});

  @override
  State<OwnerPage> createState() => _OwnerPageState();
}

class _OwnerPageState extends State<OwnerPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];
  List<Map<String, dynamic>> _tasks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized) {
      if (mounted) setState(() => _error = 'Сервер не настроен. Реальные заявки и задачи пока недоступны.');
      return;
    }
    if (BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца, чтобы загрузить реальные задачи.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        BookingBackend.loadOwnerReservations(),
        BookingBackend.loadOwnerTasks(),
      ]);
      _rows = results[0];
      _tasks = results[1];
      AppLog.setIntegration('Owner dashboard', 'LIVE · ${_rows.length} RESERVATIONS · ${_tasks.where((task) => task['status'] != 'done').length} OPEN TASKS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner dashboard', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки кабинета владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeTask(String taskId) async {
    try {
      await BookingBackend.completeOwnerTask(taskId);
      AppLog.add('Задача владельца выполнена', taskId);
      await _load();
    } catch (e) {
      AppLog.add('Ошибка завершения задачи владельца', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось завершить задачу: $e')),
      );
    }
  }

  DateTime? _localDate(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  bool _isTomorrow(Object? value) {
    final date = _localDate(value);
    if (date == null) return false;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    return date.year == tomorrow.year && date.month == tomorrow.month && date.day == tomorrow.day;
  }

  Widget _task(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle, {
    required VoidCallback onTap,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: const Color(0x99242F43),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white.withValues(alpha: .09)),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Container(
                width: 38,
                height: 38,
                color: const Color(0x553B5D9B),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
            ])),
            const Icon(Icons.chevron_right, color: muted, size: 19),
          ]),
        ),
      ),
    ),
  );

  Widget _menu(BuildContext context, IconData icon, String title, VoidCallback onTap) =>
    Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0x99242F43),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: .07)),
      ),
      child: Material(color: Colors.transparent, child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(icon, size: 18, color: Colors.white70),
        title: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.chevron_right, color: muted, size: 18),
        visualDensity: const VisualDensity(vertical: -2),
      )),
    );

  void _openReservations(String source) {
    AppLog.userAction('Кабинет владельца', 'Открыта очередь заявок: $source');
    Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerReservationsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final newRequests = _rows.where((row) => row['status'] == 'requested').toList();
    final arrivals = _rows.where((row) =>
      row['status'] == 'confirmed' && _isTomorrow(row['check_in'])).toList();
    final departures = _rows.where((row) =>
      row['status'] == 'confirmed' && _isTomorrow(row['check_out'])).toList();
    final activeReservations = _rows.where((row) =>
      row['status'] == 'requested' || row['status'] == 'confirmed').toList();
    final transport = activeReservations.where((row) {
      final note = (row['guest_note'] ?? '').toString().toLowerCase();
      return note.contains('водитель') || note.contains('трансфер');
    }).toList();
    final guideRequests = activeReservations.where((row) =>
      (row['guest_note'] ?? '').toString().toLowerCase().contains('гид')).toList();
    final productRequests = activeReservations.where((row) =>
      (row['guest_note'] ?? '').toString().toLowerCase().contains('продукт')).toList();

    return Frame(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Row(children: [
          const Expanded(child: Text('Кабинет владельца',
            style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
          if (_loading) const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить задачи',
            icon: const Icon(Icons.refresh, size: 19)),
        ]),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xCC304B78), Color(0xAA202B40)],
            ),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withValues(alpha: .13)),
          ),
          child: Row(children: [
            Container(width: 43, height: 43,
              decoration: BoxDecoration(color: const Color(0x553F83FF), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.calendar_month_outlined, color: Colors.white, size: 23)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Новые брони', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(_error != null ? '—' : '${newRequests.length}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ])),
            const Icon(Icons.chevron_right, color: Colors.white70),
          ]),
        ),
        const SizedBox(height: 17),
        const Text('ЗАДАЧИ И НАПОМИНАНИЯ',
          style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (_error != null) InfoPanel('Нет данных сервера', _error!),
        if (_error == null && !_loading && newRequests.isEmpty && arrivals.isEmpty &&
            departures.isEmpty && transport.isEmpty && guideRequests.isEmpty &&
            productRequests.isEmpty)
          const InfoPanel('Предстоящих задач нет',
            'Когда появятся серверные бронирования, здесь отобразятся новые заявки, заезды, выезды и запросы на транспорт.'),
        if (newRequests.isNotEmpty) _task(context, Icons.mark_email_unread_outlined,
          'Новые заявки', '${newRequests.length} бронирований ожидают решения',
          onTap: () => _openReservations('новые заявки')),
        if (arrivals.isNotEmpty) _task(context, Icons.key_outlined,
          'Заезд завтра', '${arrivals.length} подтверждённых заездов · проверьте готовность квартир',
          onTap: () => _openReservations('заезды завтра')),
        if (departures.isNotEmpty) _task(context, Icons.cleaning_services_outlined,
          'Выезд и уборка завтра', '${departures.length} выездов · подготовьте уборку после гостей',
          onTap: () => _openReservations('выезды и уборка')),
        if (transport.isNotEmpty) _task(context, Icons.directions_car_outlined,
          'Транспортные запросы', '${transport.length} активных заявок содержат запрос водителя или трансфера',
          onTap: () => _openReservations('транспорт')),
        if (guideRequests.isNotEmpty) _task(context, Icons.tour_outlined,
          'Запросы гида', '${guideRequests.length} активных заявок содержат пожелания по гиду',
          onTap: () => _openReservations('гид')),
        if (productRequests.isNotEmpty) _task(context, Icons.shopping_basket_outlined,
          'Подготовить продукты', '${productRequests.length} активных заявок содержат список продуктов',
          onTap: () => _openReservations('продукты')),
        if (_tasks.any((task) => task['status'] != 'done')) ...[
          const SizedBox(height: 10),
          const Text('ПЕРСОНАЛЬНЫЕ ЗАДАЧИ', style: TextStyle(
            color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ..._tasks.where((task) => task['status'] != 'done').map((task) {
            final due = _localDate(task['due_at']);
            final dueLabel = due == null ? 'Срок не указан' :
              '${due.day.toString().padLeft(2, '0')}.${due.month.toString().padLeft(2, '0')} · ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}';
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: const Color(0x99242F43),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white.withValues(alpha: .08))),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task['title']?.toString() ?? 'Задача',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(task['details']?.toString() ?? '',
                    style: const TextStyle(color: muted, fontSize: 9)),
                  const SizedBox(height: 3),
                  Text(dueLabel, style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 9)),
                ])),
                Checkbox(
                  value: false,
                  onChanged: _loading ? null : (value) {
                    if (value == true) _completeTask(task['id'].toString());
                  },
                ),
              ]),
            );
          }),
        ],
        const SizedBox(height: 13),
        _menu(context, Icons.home_work_outlined, 'Мои апартаменты', () {
          AppLog.userAction('Кабинет владельца', 'Открыт раздел Мои апартаменты');
          Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerApartmentsPage()));
        }),
        _menu(context, Icons.calendar_month_outlined, 'Календарь', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CalendarPage()));
        }),
        _menu(context, Icons.fact_check_outlined, 'Заявки и согласование', () {
          _openReservations('полный список');
        }),
        _menu(context, Icons.room_service_outlined, 'Услуги', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ServicesPage()));
        }),
        _menu(context, Icons.shopping_basket_outlined, 'Заказы продуктов', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerGroceryOrdersPage()));
        }),
        _menu(context, Icons.price_change_outlined, 'Мониторинг рынка', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const MarketMonitorPage()));
        }),
        _menu(context, Icons.assessment_outlined, 'Отчёты', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsPage()));
        }),
        _menu(context, Icons.settings_outlined, 'Настройки', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage()));
        }),
      ],
    ));
  }
}
class OwnerGroceryOrdersPage extends StatefulWidget {
  const OwnerGroceryOrdersPage({super.key});
  @override
  State<OwnerGroceryOrdersPage> createState() => _OwnerGroceryOrdersPageState();
}

class _OwnerGroceryOrdersPageState extends State<OwnerGroceryOrdersPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _orders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца и подключите сервер.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _orders = await BookingBackend.loadOwnerGroceryOrders();
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка загрузки заказов продуктов владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _quote(Map<String, dynamic> order) async {
    final controller = TextEditingController(
      text: order['supplier_subtotal']?.toString() ?? '',
    );
    final subtotal = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1B2437),
        title: const Text('Рассчитать предложение'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Подтверждённая сумма закупки (UZS)',
            ),
          ),
          const SizedBox(height: 8),
          const Text('Сервер автоматически добавит 30%. Гость увидит только итоговую сумму.',
            style: TextStyle(color: muted, fontSize: 10)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена')),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 0) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Отправить предложение'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (subtotal == null) return;
    try {
      final total = await BookingBackend.ownerQuoteGroceryOrder(
        orderId: order['id'].toString(),
        supplierSubtotal: subtotal,
      );
      AppLog.add('Владелец отправил предложение по продуктам',
        'Заказ: ${order['id']} · закупка: $subtotal · итог с наценкой 30%: $total');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Предложение отправлено: ${_groupThousands(total)} UZS')),
      );
      await _load();
    } catch (e) {
      AppLog.add('Ошибка расчёта предложения по продуктам', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить предложение: $e')),
      );
    }
  }

  Future<void> _decline(String orderId) async {
    try {
      await BookingBackend.ownerDeclineGroceryOrder(orderId);
      AppLog.add('Владелец отклонил заказ продуктов', orderId);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отклонить запрос: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Заказы продуктов', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh)),
      ]),
      const InfoPanel('Расчёт стоимости',
        'Укажите подтверждённую сумму закупки. Наценка 30% применяется на сервере; гость не получает базовую цену и размер наценки. Автоматический источник Opto Go ещё не подключён.'),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Заказы недоступны', _error!),
      if (!_loading && _error == null && _orders.isEmpty)
        const InfoPanel('Новых заказов нет', 'Запросы продуктов от гостей появятся здесь после оформления бронирования.'),
      ..._orders.map((order) {
        final items = (order['items'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => '${item['name']} × ${item['quantity']}')
            .join(' · ');
        final status = order['quote_status']?.toString() ?? 'requested';
        final base = order['supplier_subtotal'] is num
            ? _groupThousands((order['supplier_subtotal'] as num).toInt())
            : '—';
        final total = order['customer_quote_total'] is num
            ? _groupThousands((order['customer_quote_total'] as num).toInt())
            : '—';
        final orderId = order['id'].toString();
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Запрос · ${order['reservation_id']}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
            const SizedBox(height: 6),
            Text(items, style: const TextStyle(color: muted, fontSize: 11)),
            if (order['supplier_subtotal'] != null) ...[
              const SizedBox(height: 8),
              Text('Закупка: $base UZS · Наценка: ${order['markup_percent']}%',
                style: const TextStyle(color: muted, fontSize: 10)),
              Text('Итог для гостя: $total UZS',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ],
            if (status == 'requested' || status == 'quoted')
              Wrap(spacing: 7, children: [
                FilledButton(
                  onPressed: _loading ? null : () => _quote(order),
                  child: Text(status == 'quoted' ? 'Изменить предложение' : 'Рассчитать цену'),
                ),
                OutlinedButton(
                  onPressed: _loading ? null : () => _decline(orderId),
                  child: const Text('Отклонить'),
                ),
              ]),
            if (status == 'accepted')
              const Text('Гость принял предложение', style: TextStyle(color: Color(0xFF70D6A0), fontSize: 10)),
            if (status == 'declined' || status == 'expired')
              Text(status == 'declined' ? 'Отклонено' : 'Срок истёк',
                style: const TextStyle(color: muted, fontSize: 10)),
          ]),
        );
      }),
    ],
  ));
}

class OwnerApartmentsPage extends StatefulWidget {
  const OwnerApartmentsPage({super.key});
  @override
  State<OwnerApartmentsPage> createState() => _OwnerApartmentsPageState();
}

class _OwnerApartmentsPageState extends State<OwnerApartmentsPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _apartments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      setState(() => _error = 'Войдите в аккаунт владельца, чтобы управлять квартирами.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _apartments = await BookingBackend.loadOwnerApartments();
      AppLog.setIntegration('Owner apartments', 'LIVE · ${_apartments.length} LISTINGS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner apartments', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Map<String, dynamic> apartment) async {
    final title = TextEditingController(text: apartment['title']?.toString() ?? '');
    final description = TextEditingController(text: apartment['description']?.toString() ?? '');
    final price = TextEditingController(text: apartment['nightly_price']?.toString() ?? '');
    final guests = TextEditingController(text: apartment['max_guests']?.toString() ?? '1');
    String? validationError;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1B2437),
          title: const Text('Изменить апартаменты'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Название')),
            TextField(controller: description, minLines: 2, maxLines: 5,
              maxLength: 5000, decoration: const InputDecoration(labelText: 'Описание')),
            TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Цена за ночь')),
            TextField(controller: guests, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Максимум гостей')),
            if (validationError != null)
              Text(validationError!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
            FilledButton(
              onPressed: () {
                final parsedPrice = int.tryParse(price.text.trim());
                final parsedGuests = int.tryParse(guests.text.trim());
                if (title.text.trim().length < 3 || parsedPrice == null || parsedPrice <= 0 ||
                    parsedGuests == null || parsedGuests < 1 || parsedGuests > 30) {
                  setDialogState(() => validationError = 'Проверьте название, цену и вместимость (1–30 гостей).');
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await BookingBackend.updateOwnerApartment(
          apartmentId: apartment['id'].toString(),
          title: title.text,
          description: description.text,
          nightlyPrice: int.parse(price.text.trim()),
          maxGuests: int.parse(guests.text.trim()),
        );
        AppLog.add('Владелец изменил карточку квартиры', apartment['id'].toString());
        await _load();
      } catch (e) {
        AppLog.add('Ошибка изменения квартиры', e.toString());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось сохранить изменения: $e')),
        );
      }
    }
    title.dispose();
    description.dispose();
    price.dispose();
    guests.dispose();
  }

  Future<void> _manageMedia(Map<String, dynamic> apartment) async {
    final apartmentId = apartment['id'].toString();
    try {
      var photos = await BookingBackend.loadApartmentPhotos(apartmentId);
      final current = await BookingBackend.loadApartmentAmenities(apartmentId);
      const options = <Map<String, String>>[
        {'key': 'wifi', 'label': 'Wi-Fi'},
        {'key': 'parking', 'label': 'Парковка'},
        {'key': 'air_conditioning', 'label': 'Кондиционер'},
        {'key': 'tv', 'label': 'Телевизор'},
        {'key': 'kitchen', 'label': 'Кухня'},
        {'key': 'washer', 'label': 'Стиральная машина'},
        {'key': 'balcony', 'label': 'Балкон'},
        {'key': 'pool', 'label': 'Бассейн'},
        {'key': 'workspace', 'label': 'Рабочее место'},
        {'key': 'pets_allowed', 'label': 'Можно с питомцами'},
        {'key': 'heating', 'label': 'Отопление'},
        {'key': 'breakfast', 'label': 'Завтрак'},
      ];
      final selected = current.map((item) => item['amenity_key']?.toString() ?? '').toSet();
      var busy = false;
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1B2437),
            title: const Text('Фотографии и удобства'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Фотографии квартиры', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (photos.isEmpty)
                    const Text('Фотографии ещё не загружены.', style: TextStyle(color: muted, fontSize: 11)),
                  Wrap(spacing: 8, runSpacing: 8, children: photos.map((photo) => SizedBox(
                    width: 92, height: 92,
                    child: Stack(fit: StackFit.expand, children: [
                      ClipRRect(borderRadius: BorderRadius.circular(10),
                        child: Image.network(photo['url'].toString(), fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: panel, child: Icon(Icons.broken_image_outlined, color: muted)))),
                      Positioned(right: 2, top: 2, child: IconButton(
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(backgroundColor: Colors.black87),
                        onPressed: busy ? null : () async {
                          setDialogState(() => busy = true);
                          try {
                            await BookingBackend.deleteOwnerApartmentPhoto(
                              photoId: photo['id'].toString(),
                              storagePath: photo['storage_path'].toString(),
                            );
                            photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                            setDialogState(() => busy = false);
                          } catch (e) {
                            setDialogState(() => busy = false);
                            AppLog.add('Ошибка удаления фото квартиры', e.toString());
                          }
                        },
                        icon: const Icon(Icons.close, size: 15, color: Colors.white),
                      )),
                    ]),
                  )).toList()),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 85,
                        maxWidth: 2400,
                      );
                      if (picked == null) return;
                      setDialogState(() => busy = true);
                      try {
                        final extension = picked.name.split('.').last.toLowerCase();
                        final mime = switch (extension) {
                          'png' => 'image/png',
                          'webp' => 'image/webp',
                          'jpg' || 'jpeg' => 'image/jpeg',
                          _ => '',
                        };
                        if (mime.isEmpty) throw ArgumentError('Выберите JPEG, PNG или WebP.');
                        await BookingBackend.uploadOwnerApartmentPhoto(
                          apartmentId: apartmentId,
                          fileName: picked.name,
                          bytes: await picked.readAsBytes(),
                          contentType: mime,
                        );
                        photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                        setDialogState(() => busy = false);
                        AppLog.add('Владелец загрузил фото квартиры', apartmentId);
                      } catch (e) {
                        setDialogState(() => busy = false);
                        AppLog.add('Ошибка загрузки фото квартиры', e.toString());
                      }
                    },
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Добавить фото'),
                  ),
                  const Divider(height: 24),
                  const Text('Удобства', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: options.map((item) => FilterChip(
                    label: Text(item['label']!),
                    selected: selected.contains(item['key']),
                    onSelected: busy ? null : (value) => setDialogState(() {
                      if (value) { selected.add(item['key']!); } else { selected.remove(item['key']); }
                    }),
                  )).toList()),
                  if (busy) const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: LinearProgressIndicator(),
                  ),
                ],
              )),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Закрыть')),
              FilledButton(
                onPressed: busy ? null : () async {
                  setDialogState(() => busy = true);
                  try {
                    await BookingBackend.replaceOwnerApartmentAmenities(
                      apartmentId: apartmentId,
                      amenities: options.where((item) => selected.contains(item['key']))
                        .map((item) => {'key': item['key']!, 'label': item['label']!}).toList(),
                    );
                    if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                  } catch (e) {
                    setDialogState(() => busy = false);
                    AppLog.add('Ошибка сохранения удобств квартиры', e.toString());
                  }
                },
                child: const Text('Сохранить удобства'),
              ),
            ],
          ),
        ),
      );
      if (saved == true && mounted) {
        AppLog.add('Владелец обновил удобства квартиры', apartmentId);
        await _load();
      }
    } catch (e) {
      AppLog.add('Ошибка открытия управления фото и удобствами', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось открыть управление квартирой: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Мои апартаменты', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Каталог владельца недоступен', _error!),
      if (!_loading && _error == null && _apartments.isEmpty)
        const InfoPanel('Апартаменты не найдены', 'У этого аккаунта пока нет квартир, доступных для управления.'),
      ..._apartments.map((apartment) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(apartment['title']?.toString() ?? 'Апартаменты',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 5),
          Text('Цена: ${apartment['nightly_price']} ${apartment['currency']} · Гостей: ${apartment['max_guests']} · ${apartment['active'] == true ? 'Активна' : 'Скрыта'}',
            style: const TextStyle(color: muted, fontSize: 10)),
          Wrap(alignment: WrapAlignment.end, spacing: 6, children: [
            TextButton.icon(
              onPressed: () => _edit(apartment),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Изменить данные'),
            ),
            TextButton.icon(
              onPressed: () => _manageMedia(apartment),
              icon: const Icon(Icons.photo_library_outlined, size: 16),
              label: const Text('Фото и удобства'),
            ),
          ]),
        ]),
      )),
      const InfoPanel('Фото и удобства',
        'Владелец может загружать фотографии в защищённое хранилище квартиры и сохранять список удобств. Для работы необходимы настроенный Supabase Storage и применённая миграция 013.'),
    ],
  ));
}

class ReservationChatPage extends StatefulWidget {
  final String reservationId;
  final String title;
  const ReservationChatPage({super.key, required this.reservationId, required this.title});
  @override
  State<ReservationChatPage> createState() => _ReservationChatPageState();
}

class _ReservationChatPageState extends State<ReservationChatPage> {
  final _message = TextEditingController();
  Map<String, dynamic>? _conversation;
  Stream<List<Map<String, dynamic>>>? _messages;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversation();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadConversation() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() { _loading = false; _error = 'Войдите в аккаунт, чтобы открыть чат.'; });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      _conversation = await BookingBackend.loadConversation(widget.reservationId);
      if (_conversation != null) {
        final conversationId = _conversation!['id'].toString();
        _messages = BookingBackend.watchConversationMessages(conversationId);
        await BookingBackend.markConversationRead(conversationId);
      } else {
        _messages = Stream.value(const <Map<String, dynamic>>[]);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await BookingBackend.sendReservationMessage(
        reservationId: widget.reservationId,
        body: body,
      );
      _message.clear();
      await _loadConversation();
      AppLog.add('Сообщение отправлено', 'Бронирование ${widget.reservationId}');
    } catch (e) {
      AppLog.add('Ошибка отправки сообщения', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить сообщение: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = BookingBackend.currentUser?.id;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontFamily: 'Manrope', fontSize: 16)),
        backgroundColor: bg,
      ),
      body: SafeArea(child: Column(children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(
          padding: const EdgeInsets.all(14),
          child: InfoPanel('Чат недоступен', _error!),
        ),
        Expanded(child: _messages == null
          ? const Center(child: Text('Переписка пока не создана.', style: TextStyle(color: muted)))
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: _messages,
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text('Ошибка чата: ${snapshot.error}'));
                final messages = snapshot.data ?? const <Map<String, dynamic>>[];
                if (messages.isEmpty) return const Center(
                  child: Text('Начните переписку по бронированию.', style: TextStyle(color: muted)),
                );
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final mine = message['sender_id'] == userId;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFF245EAD) : const Color(0xAA29374D),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Align(alignment: Alignment.centerLeft,
                            child: Text(message['body']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 13))),
                          const SizedBox(height: 4),
                          Text(message['created_at']?.toString() ?? '',
                            style: const TextStyle(color: Colors.white70, fontSize: 8)),
                        ]),
                      ),
                    );
                  },
                );
              },
            )),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(color: Color(0xEE151E2D)),
          child: Row(children: [
            Expanded(child: TextField(
              controller: _message,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                hintText: 'Сообщение владельцу или гостю',
                border: InputBorder.none,
              ),
            )),
            IconButton(
              onPressed: _sending || _error != null ? null : _send,
              icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send, color: lime),
            ),
          ]),
        ),
      ])),
    );
  }
}

class OwnerReservationsPage extends StatefulWidget {
  const OwnerReservationsPage({super.key});
  @override
  State<OwnerReservationsPage> createState() => _OwnerReservationsPageState();
}

class _OwnerReservationsPageState extends State<OwnerReservationsPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      setState(() => _error = 'Для просмотра заявок войдите в аккаунт владельца.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _rows = await BookingBackend.loadOwnerReservations();
      AppLog.setIntegration('Owner reservation queue', 'LIVE · ${_rows.length} RECORDS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner reservation queue', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeStatus(String id, String status) async {
    try {
      await BookingBackend.updateReservationStatus(reservationId: id, status: status);
      AppLog.add('Изменён статус заявки владельцем', '$id → $status');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения статуса заявки', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось изменить статус: $e')));
    }
  }

  Future<void> _reviewServices(String reservationId) async {
    try {
      final lines = await BookingBackend.loadPendingServiceLines(reservationId);
      if (!mounted) return;
      if (lines.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет услуг, ожидающих согласования.')));
        return;
      }
      final approve = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Услуги на согласовании'),
          content: SizedBox(width: 320, child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...lines.map((line) => ListTile(
              dense: true,
              title: Text(line['service_name']?.toString() ?? 'Услуга'),
              subtitle: Text('Количество: ${line['quantity']} · Цена: ${line['unit_price']}'),
            )),
            const Text('Подтверждение добавит стоимость одобренных услуг в сумму бронирования.', style: TextStyle(color: muted, fontSize: 11)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отклонить')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Одобрить')),
          ],
        ),
      );
      if (approve == null) return;
      final total = await BookingBackend.reviewReservationServices(
        reservationId: reservationId,
        serviceLineIds: lines.map((line) => line['id'].toString()).toList(),
        approve: approve,
      );
      AppLog.add('Решение владельца по услугам', '$reservationId · approve=$approve · total=$total');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка согласования услуг', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось обработать услуги: $e')));
    }
  }

  Future<void> _offerPrice(String reservationId) async {
    final controller = TextEditingController();
    try {
      final total = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Предложить цену'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Новая итоговая сумма, UZS'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
            FilledButton(
              onPressed: () {
                final value = int.tryParse(controller.text.trim());
                if (value != null && value > 0) Navigator.pop(dialogContext, value);
              },
              child: const Text('Отправить'),
            ),
          ],
        ),
      );
      if (total == null) return;
      final offerId = await BookingBackend.createPriceOffer(
        reservationId: reservationId,
        proposedTotal: total,
        note: 'Предложение владельца Booking Home',
      );
      AppLog.add('Предложение цены создано', '$reservationId · offer=$offerId · $total UZS');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Предложение отправлено гостю.')));
    } catch (e) {
      AppLog.add('Ошибка предложения цены', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось отправить предложение: $e')));
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back)),
        const Expanded(child: Text('Заявки и согласование', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Очередь заявок недоступна', _error!),
      if (!_loading && _error == null && _rows.isEmpty)
        const InfoPanel('Новых заявок нет', 'Серверная очередь бронирований пуста.'),
      ..._rows.map((row) {
        final apartment = row['apartments'];
        final apartmentName = apartment is Map ? apartment['title']?.toString() ?? 'Апартаменты' : 'Апартаменты';
        final id = row['id'].toString();
        final status = row['status']?.toString() ?? 'unknown';
        final canDecide = status == 'requested';
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(apartmentName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Статус: $status\nЗаезд: ${row['check_in']}\nВыезд: ${row['check_out']}\nГостей: ${row['guest_count']}\nСумма: ${row['total']} ${row['currency']}',
              style: const TextStyle(color: muted, fontSize: 11, height: 1.5)),
            if ((row['guest_note']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 7),
                child: Text('Пожелания гостя: ${row['guest_note']}', style: const TextStyle(fontSize: 11))),
            Wrap(spacing: 7, runSpacing: 4, children: [
              if (canDecide) FilledButton(
                onPressed: () => _changeStatus(id, 'confirmed'),
                child: const Text('Подтвердить'),
              ),
              if (canDecide) OutlinedButton(
                onPressed: () => _changeStatus(id, 'declined'),
                child: const Text('Отклонить'),
              ),
              OutlinedButton(
                onPressed: () => _reviewServices(id),
                child: const Text('Услуги'),
              ),
              OutlinedButton(
                onPressed: () => _offerPrice(id),
                child: const Text('Предложить цену'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ReservationChatPage(reservationId: id, title: apartmentName))),
                child: const Text('Чат с гостем'),
              ),
            ]),
          ]),
        );
      }),
    ],
  ));
}

class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(width: 145, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: lime), const SizedBox(height: 9), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(color: muted, fontSize: 11))]));
}
class InfoPanel extends StatelessWidget {
  final String title, body;
  const InfoPanel(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(19),
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // Translucent matte surface: avoids a per-card BackdropFilter during scrolling.
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xB8293B50), Color(0x88202C3B)],
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withValues(alpha: .13)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .14),
            blurRadius: 9,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.5)),
        ],
      ),
    ),
  );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}
class _CalendarPageState extends State<CalendarPage> {
  final Set<int> blocked = {8, 9, 10};
  final Set<int> reserved = {3, 4, 5, 12, 13, 20, 21, 22};
  Future<void> _respondGroceryQuote(String orderId, bool accept) async {
    try {
      await BookingBackend.guestRespondGroceryQuote(orderId: orderId, accept: accept);
      AppLog.add('Ответ на предложение продуктов', '$orderId · accepted=$accept');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка ответа на предложение продуктов', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обработать предложение: $e')),
      );
    }
  }

  Future<void> _selectGroceryQuote(String orderId, bool selected) async {
    try {
      await BookingBackend.guestSelectGroceryQuote(orderId: orderId, selected: selected);
      AppLog.add('Изменён состав бронирования: продукты', '$orderId · selected=$selected');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения состава бронирования: продукты', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обновить сумму бронирования: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Календарь объектов', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Декабрь 2026 · DEMO · нажмите на свободную дату, чтобы закрыть или открыть её', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    Wrap(spacing: 8, runSpacing: 8, children: List.generate(31, (i) {
      final day = i + 1;
      final busy = reserved.contains(day);
      final closed = blocked.contains(day);
      final color = busy ? const Color(0xFF8D514C) : closed ? const Color(0xFF6A7280) : const Color(0xFF276B57);
      return InkWell(onTap: busy ? null : () { setState(() => closed ? blocked.remove(day) : blocked.add(day)); AppLog.userAction('Календарь', 'Дата $day декабря ${closed ? 'открыта' : 'закрыта'}'); }, borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .78), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)), Icon(busy ? Icons.event_busy : closed ? Icons.lock_outline : Icons.check, size: 12, color: Colors.white70)])));
    })),
    const SizedBox(height: 16),
    const Wrap(spacing: 14, runSpacing: 8, children: [Text('● Забронировано', style: TextStyle(color: Color(0xFFE58A7E), fontSize: 11)), Text('● Закрыто владельцем', style: TextStyle(color: Color(0xFFADB8C8), fontSize: 11)), Text('● Свободно', style: TextStyle(color: Color(0xFF68C5A4), fontSize: 11))]),
    const SizedBox(height: 16),
    const Text('Изменения календаря сохраняются локально в этой демо-сессии. Для синхронизации между устройствами нужен сервер бронирований.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}
class _ServicesPageState extends State<ServicesPage> {
  final Map<String, bool> enabled = {'Встреча и трансфер': true, 'Обратный трансфер': true, 'Поиск гида': true, 'Автомобиль с водителем': true, 'Продукты к приезду': false};
  final Map<String, String> prices = {'Встреча и трансфер': '80 000 UZS', 'Обратный трансфер': '80 000 UZS', 'Поиск гида': '150 000 UZS', 'Автомобиль с водителем': '200 000 UZS', 'Продукты к приезду': 'По запросу'};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Услуги и подготовка', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Управляйте дополнительными услугами для гостей', style: TextStyle(color: muted)), const SizedBox(height: 14),
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel, border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(17)), child: Material(color: Colors.transparent, child: SwitchListTile(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.userAction('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeThumbColor: lime, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(Icons.room_service_outlined, color: lime)))))),
    const SizedBox(height: 12), const Text('Стандартные запасы', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    const InfoPanel('Вода, чай, кофе и сахар', 'Базовый набор включён в проживание. Отмечайте наличие перед каждым заселением.'),
    const Text('Настройки услуг пока локальные на устройстве. После подключения серверной части изменения будут доступны всем сотрудникам.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

String weatherEmojiForCode(int code, {bool isDay = true}) {
  if (code == 0) return isDay ? '☀️' : '🌙';
  if (code == 1) return '🌤️';
  if (code == 2) return '🌥️';
  if (code == 3) return '☁️';
  if ([45, 48].contains(code)) return '🌫️';
  if ([51, 53, 55, 56, 57].contains(code)) return '🌦️';
  if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return '🌧️';
  if ([71, 73, 75, 77, 85, 86].contains(code)) return '🌨️';
  if ([95, 96, 99].contains(code)) return '⛈️';
  return '☁️';
}

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> with WidgetsBindingObserver {
  // The coordinates and Open-Meteo request follow the working Booking Home Ultra implementation.
  static const cities = <String, List<double>>{
    'Ташкент': [41.2995, 69.2401],
    'Самарканд': [39.6542, 66.9597],
    'Бухара': [39.7747, 64.4286],
    'Хива': [41.3775, 60.3649],
  };

  String city = 'Бухара';
  bool loading = false;
  bool refreshing = false;
  String? error;
  List<Map<String, dynamic>> days = [];
  int? currentTemp;
  int? currentCode;
  bool isDay = true;
  int? feelsLike;
  int? humidity;
  double? windSpeed;
  double? pressure;
  Timer? refreshTimer;
  int requestGeneration = 0;

  String get _cacheKey => 'booking_home_weather_${city.toLowerCase()}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(silent: true);
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Map<String, dynamic> _snapshot() => {
    'current': currentTemp,
    'code': currentCode,
    'isDay': isDay,
    'feelsLike': feelsLike,
    'humidity': humidity,
    'windSpeed': windSpeed,
    'pressure': pressure,
    'days': days,
  };

  Future<void> _restoreCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return;
      final cached = jsonDecode(raw) as Map<String, dynamic>;
      final cachedDays = (cached['days'] as List? ?? const [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        currentTemp = (cached['current'] as num?)?.round();
        currentCode = (cached['code'] as num?)?.toInt();
        isDay = cached['isDay'] as bool? ?? true;
        feelsLike = (cached['feelsLike'] as num?)?.round();
        humidity = (cached['humidity'] as num?)?.round();
        windSpeed = (cached['windSpeed'] as num?)?.toDouble();
        pressure = (cached['pressure'] as num?)?.toDouble();
        days = cachedDays;
      });
    } catch (e) {
      AppLog.add('Ошибка чтения кеша погоды', '$city | $e');
    }
  }

  Future<Map<String, dynamic>> _loadOpenMeteoPayload(
    HttpClient client,
    List<double> coordinates,
  ) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': coordinates[0].toString(),
      'longitude': coordinates[1].toString(),
      'current': 'temperature_2m,weather_code,is_day,apparent_temperature,relative_humidity_2m,wind_speed_10m,surface_pressure',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
      'forecast_days': weatherForecastDays.toString(),
      'timezone': 'auto',
    });
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Open-Meteo HTTP ${response.statusCode}');
    }
    final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;
    final dates = (daily['time'] as List).cast<String>();
    final highs = daily['temperature_2m_max'] as List;
    final lows = daily['temperature_2m_min'] as List;
    final codes = daily['weather_code'] as List;
    final freshDays = List.generate(dates.length, (i) => <String, dynamic>{
      'date': dates[i], 'high': highs[i], 'low': lows[i], 'code': codes[i],
    });
    return {
      'source': 'open_meteo',
      'current': (current['temperature_2m'] as num).round(),
      'code': (current['weather_code'] as num).toInt(),
      'isDay': (current['is_day'] as num?)?.toInt() != 0,
      'feelsLike': (current['apparent_temperature'] as num?)?.round(),
      'humidity': (current['relative_humidity_2m'] as num?)?.round(),
      'windSpeed': (current['wind_speed_10m'] as num?)?.toDouble(),
      'pressure': (current['surface_pressure'] as num?)?.toDouble(),
      'days': freshDays,
    };
  }

  Future<void> _load({bool silent = false}) async {
    final generation = ++requestGeneration;
    if (!silent && currentTemp == null && mounted) {
      setState(() { loading = true; error = null; });
    } else if (mounted) {
      setState(() { refreshing = true; error = null; });
    }

    if (currentTemp == null) await _restoreCache();
    final coordinates = cities[city]!;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      Map<String, dynamic> payload;
      var provider = 'OPEN-METEO FALLBACK';
      if (BookingBackend.isInitialized) {
        try {
          payload = await BookingBackend.loadYandexWeatherForecast(
            latitude: coordinates[0],
            longitude: coordinates[1],
            days: weatherForecastDays,
          );
          provider = 'YANDEX WEATHER';
        } catch (e) {
          AppLog.add('Yandex Weather недоступен · переход на резервный источник', '$city | $e');
          payload = await _loadOpenMeteoPayload(client, coordinates);
        }
      } else {
        payload = await _loadOpenMeteoPayload(client, coordinates);
      }
      final freshDays = (payload['days'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
      if (!mounted || generation != requestGeneration) return;
      setState(() {
        currentTemp = (payload['current'] as num).round();
        currentCode = (payload['code'] as num).toInt();
        isDay = payload['isDay'] as bool? ?? true;
        feelsLike = (payload['feelsLike'] as num?)?.round();
        humidity = (payload['humidity'] as num?)?.round();
        windSpeed = (payload['windSpeed'] as num?)?.toDouble();
        pressure = (payload['pressure'] as num?)?.toDouble();
        days = freshDays;
        error = null;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(_snapshot()));
      } catch (e) {
        AppLog.add('Ошибка сохранения кеша погоды', '$city | $e');
      }
      AppLog.setIntegration('Weather API', provider, '$city · 7-day forecast · cache enabled');
    } catch (e) {
      if (!mounted || generation != requestGeneration) return;
      if (currentTemp == null) await _restoreCache();
      if (!mounted) return;
      setState(() {
        error = currentTemp == null
            ? 'Не удалось загрузить прогноз. Проверьте интернет и повторите.'
            : null;
      });
      AppLog.setIntegration('Weather API', currentTemp == null ? 'ERROR' : 'CACHE FALLBACK', '$city | $e');
      AppLog.add('Ошибка загрузки погоды', '$city | $e');
    } finally {
      client.close(force: true);
      if (mounted && generation == requestGeneration) {
        setState(() { loading = false; refreshing = false; });
      }
    }
  }

  String _description(int code) {
    if (code == 0) return 'Ясно';
    if ([1, 2, 3].contains(code)) return 'Переменная облачность';
    if ([45, 48].contains(code)) return 'Туман';
    if ([51, 53, 55, 56, 57].contains(code)) return 'Морось';
    if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return 'Дождь';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'Снег';
    if ([95, 96, 99].contains(code)) return 'Гроза';
    return 'Переменная погода';
  }

  String _weekday(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return names[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 20), children: [
    Row(children: [
      Expanded(child: Text('Погода в $city', style: const TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700))),
      if (refreshing) const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)),
      IconButton(onPressed: loading || refreshing ? null : () => _load(), icon: const Icon(Icons.refresh, size: 19), tooltip: 'Обновить прогноз'),
    ]),
    Row(children: [
      const Icon(Icons.location_on_outlined, size: 14, color: muted),
      const SizedBox(width: 4),
      const Text('Узбекистан', style: TextStyle(color: muted, fontSize: 10)),
      const Spacer(),
      DropdownButton<String>(
        value: city,
        underline: const SizedBox.shrink(),
        isDense: true,
        style: const TextStyle(color: Colors.white, fontSize: 11),
        dropdownColor: const Color(0xFF202B3D),
        items: cities.keys.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
        onChanged: (v) async {
          if (v == null || v == city) return;
          setState(() {
            city = v; currentTemp = null; currentCode = null; days = [];
            feelsLike = null; humidity = null; windSpeed = null; pressure = null;
            loading = true; error = null;
          });
          await _load();
        },
      ),
    ]),
    const SizedBox(height: 10),
    if (loading && currentTemp == null)
      const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
    else if (error != null && currentTemp == null)
      InfoPanel('Нет соединения', error!)
    else if (currentTemp != null) ClipRRect(borderRadius: BorderRadius.circular(20), child: Stack(children: [
      SizedBox(height: 320, width: double.infinity, child: Image.asset(
        'assets/backgrounds/weather-background.jpg', fit: BoxFit.cover, alignment: Alignment.bottomCenter,
        cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round().clamp(800, 1800).toInt(),
      )),
      Container(height: 320, decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xAA111A2A), Color(0x33111A2A), Color(0xDD111A2A)],
      ))),
      SizedBox(height: 320, child: Padding(padding: const EdgeInsets.fromLTRB(17, 18, 17, 14), child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(weatherEmojiForCode(currentCode ?? 0, isDay: isDay), style: const TextStyle(fontSize: 68, height: 1)),
          const SizedBox(width: 13),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('+${currentTemp}°C', style: const TextStyle(fontSize: 38, height: 1, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 5),
            Text(_description(currentCode ?? 0), style: const TextStyle(color: Colors.white, fontSize: 12)),
            Text('Ощущается как +${feelsLike ?? currentTemp}°', style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ]),
        ]),
        const Spacer(),
        Row(children: [
          Expanded(child: _WeatherMetric('Влажность', '${humidity ?? '—'}%', Icons.water_drop_outlined)),
          Expanded(child: _WeatherMetric('Ветер', '${windSpeed?.toStringAsFixed(0) ?? '—'} м/с', Icons.air)),
          Expanded(child: _WeatherMetric('Давление', '${pressure?.toStringAsFixed(0) ?? '—'} мм', Icons.speed)),
        ]),
      ]))),
    ])),
    const SizedBox(height: 17),
    const Text('ПРОГНОЗ НА 7 ДНЕЙ', style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    SizedBox(height: 108, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: days.length,
      separatorBuilder: (_, __) => const SizedBox(width: 7),
      itemBuilder: (context, index) {
        final d = days[index];
        return Container(width: 62, padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          decoration: BoxDecoration(color: const Color(0xAA242F43), borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: .08))),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_weekday(d['date'] as String), style: const TextStyle(color: muted, fontSize: 9)),
            Text(weatherEmojiForCode((d['code'] as num).toInt()), style: const TextStyle(fontSize: 22, height: 1)),
            Text('+ ${(d['high'] as num).round()}°', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    )),
    const SizedBox(height: 10),
    const Text('Прогноз обновляется автоматически. При отсутствии сети показываются последние сохранённые данные.',
      style: TextStyle(color: muted, fontSize: 9, height: 1.4)),
  ]));
}

class _WeatherMetric extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _WeatherMetric(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 18, color: muted),
    const SizedBox(height: 5),
    Text(label, style: const TextStyle(color: muted, fontSize: 10)),
    const SizedBox(height: 3),
    Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
  ]);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(size: size);
    final bookings = AppLog.events.where((e) => e.contains('Создание DEMO-брони')).length;
    return Frame(child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
      const Center(child: Text('Посмотреть отчёт',
        style: TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700))),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xAA29374D), Color(0xAA182233)]),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: Column(children: [
          Container(width: 76, height: 76,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFB9C7DC), width: 2)),
            child: const Stack(alignment: Alignment.center, children: [
              Icon(Icons.assignment_outlined, size: 51, color: Color(0xFFB9C7DC)),
              Positioned(bottom: 1, right: 0, child: Icon(Icons.check_circle, size: 27, color: Color(0xFF4DBB83))),
            ]),
          ),
          const SizedBox(height: 13),
          const Text('Отчёт подготовлен', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          const Text('Отчёт Booking Home готов. При подключённом сервере он отправляется автоматически; без сервера откроется системное меню отправки.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.45)),
          const SizedBox(height: 4),
          const Text(diagnosticsEmail, style: TextStyle(color: Colors.white, fontSize: 10)),
          const SizedBox(height: 15),
          SizedBox(width: double.infinity, height: 42, child: OutlinedButton(
            onPressed: () {
              AppLog.userAction('Открыт отчёт', 'Открыт журнал диагностики');
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DiagnosticsPage()));
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xAA59677F),
              side: BorderSide(color: Colors.white.withValues(alpha: .17)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            ),
            child: const Text('Открыть отчёт', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          )),
          const SizedBox(height: 7),
          SizedBox(width: double.infinity, height: 40, child: TextButton.icon(
            onPressed: () async {
              try {
                final sent = await deliverDiagnosticReport(report);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(sent
                    ? 'Почтовый сервис подтвердил приём отчёта.'
                    : 'Открылось меню отправки. Письмо нужно отправить вручную.')),
                );
              } catch (e) {
                AppLog.add('Ошибка отправки отчёта', e.toString());
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть отправку: $e')));
              }
            },
            icon: const Icon(Icons.email_outlined, size: 16),
            label: const Text('Отправить отчёт', style: TextStyle(fontSize: 10)),
          )),
        ]),
      ),
      const SizedBox(height: 18),
      const Text('Последние события', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty)
        const Text('Событий пока нет.', style: TextStyle(color: muted, fontSize: 10))
      else ...AppLog.events.take(3).map((event) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(color: const Color(0x99242F43), borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle, color: Color(0xFF4DBB83), size: 15),
          const SizedBox(width: 8),
          Expanded(child: Text(event, style: const TextStyle(color: Colors.white70, fontSize: 9, height: 1.35))),
        ]),
      )),
      const SizedBox(height: 5),
      Text('Локальных тестовых заявок: $bookings · Платежи: DEMO ONLY',
        style: const TextStyle(color: muted, fontSize: 9)),
    ]));
  }
}

class MarketMonitorPage extends StatelessWidget {
  const MarketMonitorPage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мониторинг рынка', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const Text('Бухара · квартиры, гостиницы, отели и гостевые дома', style: TextStyle(color: muted)),
    const SizedBox(height: 16),
    const InfoPanel('Что сравниваем', 'Стоимость за сутки с одинаковыми датами, количеством гостей, категорией номера, питанием, условиями отмены и дополнительными сборами.'),
    const InfoPanel('Источники и актуальность', 'Для автоматического мониторинга нужны подключённые источники бронирования или партнёрские API. Они пока не подключены, поэтому реальные цены здесь не подменяются выдуманными.'),
    const InfoPanel('Аналитика владельца', 'После подключения источников здесь появятся минимальная, средняя и максимальная цена, динамика, дата проверки и ссылка на источник.'),
    const InfoPanel('Рекомендации', 'Система сможет предложить повысить, снизить или оставить цену. Изменение тарифа всегда подтверждает владелец. Автоматически цены не меняются.'),
    const Text('Следующий этап интеграции: подключение источников данных рынка и серверного расписания проверок.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class BookingListPage extends StatefulWidget {
  final List<String> items;
  const BookingListPage({super.key, required this.items});
  @override
  State<BookingListPage> createState() => _BookingListPageState();
}

class _BookingListPageState extends State<BookingListPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _remote = const [];
  List<Map<String, dynamic>> _offers = const [];
  List<Map<String, dynamic>> _groceryOrders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        BookingBackend.loadMyReservations(),
        BookingBackend.loadGuestPriceOffers(),
        BookingBackend.loadGuestGroceryOrders(),
      ]);
      _remote = results[0];
      _offers = results[1];
      _groceryOrders = results[2];
      AppLog.setIntegration('Guest reservations', 'LIVE · ${_remote.length} RECORDS · ${_offers.where((offer) => offer['status'] == 'pending').length} PRICE OFFERS · ${_groceryOrders.length} PRODUCT ORDERS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Guest reservations', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respondOffer(String offerId, bool accept) async {
    try {
      await BookingBackend.respondToPriceOffer(offerId: offerId, accept: accept);
      AppLog.add('Ответ на предложение цены', '$offerId · accepted=$accept');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка ответа на предложение цены', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось обработать предложение: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    Row(children: [
      const Expanded(child: Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold))),
      IconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(Icons.refresh)),
    ]),
    if (_loading) const LinearProgressIndicator(),
    if (_error != null) InfoPanel('Не удалось загрузить бронирования', _error!),
    ..._offers.where((offer) => offer['status'] == 'pending').map((offer) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: const Color(0xAA34475D), borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Новое предложение владельца', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text('${offer['proposed_total']} ${offer['currency']} · действует до ${offer['expires_at']}',
          style: const TextStyle(color: Colors.white, fontSize: 12)),
        if ((offer['note']?.toString() ?? '').isNotEmpty)
          Text(offer['note'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        Wrap(spacing: 8, children: [
          FilledButton(onPressed: () => _respondOffer(offer['id'].toString(), true),
            child: const Text('Принять')),
          OutlinedButton(onPressed: () => _respondOffer(offer['id'].toString(), false),
            child: const Text('Отклонить')),
        ]),
      ]),
    )),
    ..._groceryOrders.map((order) {
      final orderId = order['id'].toString();
      final items = (order['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => '${item['name']} × ${item['quantity']}')
          .join(' · ');
      final status = order['quote_status']?.toString() ?? 'requested';
      final total = order['customer_quote_total'] is num
          ? _groupThousands((order['customer_quote_total'] as num).toInt())
          : null;
      final included = order['included_in_booking'] == true;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: const Color(0xAA26364B),
          borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Магазин · заказ продуктов', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(items, style: const TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 5),
          if (status == 'requested')
            const Text('Список отправлен владельцу. Ожидается расчёт стоимости.',
              style: TextStyle(color: Color(0xFFFFC46B), fontSize: 10)),
          if (status == 'quoted') ...[
            Text('Предложение владельца: $total UZS',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            if (order['deadline'] != null)
              Text('Действует до: ${order['deadline']}',
                style: const TextStyle(color: muted, fontSize: 9)),
            Wrap(spacing: 8, children: [
              FilledButton(onPressed: () => _respondGroceryQuote(orderId, true),
                child: const Text('Принять')),
              OutlinedButton(onPressed: () => _respondGroceryQuote(orderId, false),
                child: const Text('Отклонить')),
            ]),
          ],
          if (status == 'accepted') ...[
            Text('Согласовано: $total UZS',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: included,
              onChanged: (value) => _selectGroceryQuote(orderId, value),
              title: const Text('Включить в сумму бронирования', style: TextStyle(fontSize: 11)),
              subtitle: const Text('Изменение доступно до оплаты', style: TextStyle(color: muted, fontSize: 9)),
            ),
          ],
          if (status == 'declined' || status == 'expired')
            Text(status == 'declined' ? 'Предложение отклонено' : 'Срок предложения истёк',
              style: const TextStyle(color: muted, fontSize: 10)),
        ]),
      );
    }),
    if (_remote.isNotEmpty) ..._remote.map((row) {
      final total = row['total'] ?? '—';
      final currency = row['currency'] ?? '';
      final id = row['id'].toString();
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Бронирование · ${row['status'] ?? 'статус не указан'}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('Заезд: ${row['check_in'] ?? '—'}\\nВыезд: ${row['check_out'] ?? '—'}\\nГостей: ${row['guest_count'] ?? '—'}\\nИтого: $total $currency',
            style: const TextStyle(color: muted, fontSize: 11, height: 1.45)),
          if (row['payment_deadline_at'] != null && row['payment_status'] != 'paid')
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('Оплатить до: ${row['payment_deadline_at']} · срок 15 минут',
                style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 10, fontWeight: FontWeight.w600)),
            ),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => ReservationChatPage(reservationId: id, title: 'Чат с владельцем'))),
            icon: const Icon(Icons.chat_bubble_outline, size: 16),
            label: const Text('Чат с владельцем'),
          )),
        ]),
      );
    }),
    if (widget.items.isNotEmpty) ...widget.items.map((e) => InfoPanel(
      e.startsWith('ЗАЯВКА') ? 'Серверная заявка' : 'Бронирование DEMO', e)),
    if (_remote.isEmpty && widget.items.isEmpty && !_loading && _error == null)
      const Text('Бронирований пока нет.', style: TextStyle(color: muted)),
  ]));
}
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> _openAuthentication() async {
    if (!BookingBackend.isInitialized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сервер не настроен. Авторизация сейчас недоступна; приложение остаётся в DEMO-режиме.')),
      );
      return;
    }
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const AuthDialog(),
    );
    if (changed == true && mounted) setState(() {});
  }

  Future<void> _signOut() async {
    try {
      await BookingBackend.signOut();
      if (mounted) setState(() {});
      AppLog.add('Выход из аккаунта', 'Пользователь завершил сессию Supabase Auth');
    } catch (e) {
      AppLog.add('Ошибка выхода из аккаунта', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выйти: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = BookingBackend.currentUser;
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Профиль', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user?.email ?? 'Гость DEMO',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(user == null
              ? BookingBackend.isInitialized
                  ? 'Войдите, чтобы синхронизировать бронирования и услуги.'
                  : 'Локальный тестовый профиль · сервер не настроен'
              : 'Аккаунт подключён · ${user.id}',
            style: const TextStyle(color: muted, fontSize: 10)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: user == null
            ? FilledButton.icon(
                onPressed: _openAuthentication,
                icon: const Icon(Icons.login),
                label: const Text('Войти / Создать аккаунт'),
              )
            : OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Выйти из аккаунта'),
              )),
        ]),
      ),
      const SizedBox(height: 12),
      ...['Личные данные', 'Избранные квартиры', 'Уведомления', 'Язык приложения', 'Тема оформления', 'Конфиденциальность', 'Поддержка'].map((e) => Card(color: panel, margin: const EdgeInsets.only(bottom: 7), child: ListTile(
        onTap: e == 'Тема оформления'
          ? () => AppearanceController.showChooser(context)
          : e == 'Конфиденциальность'
            ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()))
            : () => showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
              backgroundColor: panel, title: Text(e),
              content: Text(e == 'Язык приложения' ? 'Русский язык выбран. Дополнительные языки будут добавлены отдельно.' : e == 'Избранные квартиры' ? 'Синхронизация избранного ещё не подключена.' : e == 'Личные данные' ? 'Редактирование личных данных будет доступно после подключения профиля к форме настроек.' : e == 'Уведомления' ? 'Push-уведомления ещё не подключены.' : 'Связь с поддержкой будет доступна после настройки сервиса.'),
              actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))])),
        title: Text(e),
        subtitle: e == 'Тема оформления' ? ValueListenableBuilder<ThemeMode>(valueListenable: AppearanceController.mode, builder: (_, mode, __) => Text(mode == ThemeMode.dark ? 'Тёмная' : mode == ThemeMode.light ? 'Светлая' : 'Как на устройстве', style: const TextStyle(color: muted, fontSize: 11))) : null,
        trailing: const Icon(Icons.chevron_right, color: muted),
      ))),
      ValueListenableBuilder<bool>(
        valueListenable: AppLog.usageConsent,
        builder: (context, enabled, _) => SwitchListTile(
          value: enabled,
          onChanged: (value) => AppLog.setUsageConsent(value),
          secondary: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Журнал действий'),
          subtitle: const Text('Запись действий приложения для диагностики. Включается только с вашего согласия; координаты касаний и нажатия клавиш не собираются.', style: TextStyle(color: muted, fontSize: 11)),
        ),
      ),
      const Text('Booking Home · версия 0.1.0', style: TextStyle(color: muted, fontSize: 10)),
    ]));
  }
}

class AuthDialog extends StatefulWidget {
  const AuthDialog({super.key});
  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty ||
        (_createAccount && _name.text.trim().isEmpty)) {
      setState(() => _error = 'Заполните обязательные поля.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      if (_createAccount) {
        final response = await BookingBackend.signUp(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
        );
        if (response.session == null) {
          setState(() => _error = 'Аккаунт создан. Подтвердите адрес электронной почты, затем войдите.');
          return;
        }
      } else {
        await BookingBackend.signIn(email: _email.text, password: _password.text);
      }
      AppLog.add('Авторизация', _createAccount ? 'Создан аккаунт' : 'Вход выполнен');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = 'Ошибка авторизации: $e');
      AppLog.add('Ошибка авторизации', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFF1B2437),
    title: Text(_createAccount ? 'Создать аккаунт' : 'Вход в Booking Home'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_createAccount) ...[
        TextField(controller: _name, textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Имя')),
        const SizedBox(height: 8),
      ],
      TextField(controller: _email, keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Электронная почта')),
      const SizedBox(height: 8),
      TextField(controller: _password, obscureText: true,
        autofillHints: [_createAccount ? AutofillHints.newPassword : AutofillHints.password],
        decoration: const InputDecoration(labelText: 'Пароль')),
      if (_error != null) Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 12)),
      ),
    ])),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => setState(() { _createAccount = !_createAccount; _error = null; }),
        child: Text(_createAccount ? 'Уже есть аккаунт' : 'Создать аккаунт'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(_createAccount ? 'Зарегистрироваться' : 'Войти'),
      ),
    ],
  );
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: const [
        Text('Конфиденциальность', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        SizedBox(height: 14),
        InfoPanel('Текущий режим приложения', 'Booking Home находится в тестовом режиме. Авторизация, серверные бронирования, платежи, чат и push-уведомления ещё не подключены. Не вводите платёжные реквизиты или документы в демо-версию.'),
        InfoPanel('Журнал действий', 'Сбор пользовательских действий выключен по умолчанию. Он включается только переключателем «Журнал действий» в профиле. Сохраняются понятные действия внутри приложения, а не координаты касаний или сырые нажатия клавиш. Вы можете отключить сбор в любой момент.'),
        InfoPanel('Техническая диагностика', 'Приложение сохраняет локальный технический журнал ошибок, статуса интеграций и агрегированных задержек кадров для диагностики. Автоматическая отправка отчётов на сервер ещё не подключена; перед отправкой диагностических данных потребуется понятное уведомление и согласие.'),
        InfoPanel('Данные и удаление', 'В текущей демо-версии регистрация реального аккаунта не включена. Перед выпуском с аккаунтами будет добавлена функция удаления аккаунта и связанных данных, кроме сведений, которые необходимо хранить по закону.'),
        InfoPanel('Обновление политики', 'Перед релизом App Store эту политику необходимо дополнить точным перечнем данных, сроками хранения, поставщиками сервисов, контактами оператора и URL публичной политики. Текст будет обновляться вместе с реальными интеграциями.'),
      ],
    ),
  );
}

class FramePerformanceMonitor {
  static bool _started = false;
  static int _slowFrames = 0;
  static Duration _maxTotal = Duration.zero;
  static Duration _maxBuild = Duration.zero;
  static Duration _maxRaster = Duration.zero;
  static const _frameBudget = Duration(milliseconds: 16);

  static void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    Timer.periodic(const Duration(seconds: 30), (_) => _flush());
  }

  static void _onTimings(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      if (timing.totalSpan <= _frameBudget) continue;
      _slowFrames++;
      if (timing.totalSpan > _maxTotal) _maxTotal = timing.totalSpan;
      if (timing.buildDuration > _maxBuild) _maxBuild = timing.buildDuration;
      if (timing.rasterDuration > _maxRaster) _maxRaster = timing.rasterDuration;
    }
  }

  static void _flush() {
    if (_slowFrames == 0) return;
    AppLog.add(
      'ПРОИЗВОДИТЕЛЬНОСТЬ / FRAME HITCH',
      'За последние 30 секунд кадров дольше 16 мс: $_slowFrames; '
      'максимум кадра: ${_maxTotal.inMilliseconds} мс; '
      'build: ${_maxBuild.inMilliseconds} мс; '
      'raster: ${_maxRaster.inMilliseconds} мс',
    );
    _slowFrames = 0;
    _maxTotal = Duration.zero;
    _maxBuild = Duration.zero;
    _maxRaster = Duration.zero;
  }
}

class AppLog {
  static String get platformLabel => kIsWeb ? 'Web' : switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iOS / iPhone or iPad',
    TargetPlatform.android => 'Android',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };

  static const _storageKey = 'booking_home_diagnostic_events_v1';
  static const _consentKey = 'booking_home_usage_diagnostics_consent_v1';
  static final ValueNotifier<bool> usageConsent = ValueNotifier<bool>(false);
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static final Map<String, String> integrations = {
    'Weather API': 'YANDEX EDGE ADAPTER · SECRET PENDING · OPEN-METEO FALLBACK',
    'Hotel price monitoring': 'WAITING FOR PARTNER DATA SOURCES',
    'Booking backend': 'DEMO / LOCAL',
    'Payments': 'DEMO ONLY',
    'Push notifications': 'NOT CONNECTED',
    'Email delivery': 'SERVER FUNCTION · RESEND CONFIG REQUIRED',
    'Identity / E-mehmon': 'NOT CONNECTED',
  };
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      events.addAll(prefs.getStringList(_storageKey) ?? const []);
      usageConsent.value = prefs.getBool(_consentKey) ?? false;
    } catch (_) {}
  }
  static Future<void> setUsageConsent(bool enabled) async {
    usageConsent.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_consentKey, enabled);
      add('Согласие на журнал действий', enabled ? 'Пользователь разрешил запись действий' : 'Запись действий отключена');
    } catch (e) {
      add('Ошибка сохранения согласия на диагностику', e.toString());
    }
  }

  static void userAction(String action, String details) {
    if (!usageConsent.value) return;
    add(action, details);
  }

  static void setIntegration(String name, String status, [String details = '']) {
    integrations[name] = status;
    add('INTEGRATION STATUS', '$name = $status ${details.isEmpty ? '' : '| $details'}');
  }
  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, events.take(1000).toList());
    } catch (_) {}
  }
  static String _redactSensitiveText(String value) {
    var safe = value.replaceAllMapped(
      RegExp(r'\b(authorization|access_token|refresh_token|apikey|api_key|password|secret)\s*[:=]\s*[^,\s;]+', caseSensitive: false),
      (match) => '${match[1]}=[REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(r'\bBearer\s+[^\s,;]+', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b', caseSensitive: false),
      '[EMAIL REDACTED]',
    );
    return safe;
  }

  static void add(String action, String details) {
    final now = DateTime.now().toIso8601String();
    final safeAction = _redactSensitiveText(action);
    final safeDetails = _redactSensitiveText(details);
    events.insert(0, '$now | $safeAction | $safeDetails');
    if (events.length > 1000) events.removeLast();
    unawaited(_persist());
  }
  static String report({required Size size}) {
    final b = StringBuffer()
      ..writeln('BOOKING HOME DIAGNOSTIC REPORT')
      ..writeln('Email: $diagnosticsEmail')
      ..writeln('Device mode: ${AppLog.platformLabel}')
      ..writeln('Screen: ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}')
      ..writeln('Platform: ${AppLog.platformLabel} / Flutter')
      ..writeln('Device details: $deviceInfo')
      ..writeln('User action logging consent: ${usageConsent.value ? 'ON' : 'OFF'}')
      ..writeln('Integration health:');
    for (final entry in integrations.entries) {
      b.writeln(' - ${entry.key}: ${entry.value}');
    }
    b
      ..writeln('Payments: DEMO ONLY')
      ..writeln('Visual QA: iPhone/iPad runtime comparison against the approved eight-screen reference is pending')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Persisted events: ${events.length} / 1000')
      ..writeln('--- EVENT LOG ---');
    for (final e in events) { b.writeln(e); }
    return b.toString();
  }
}

class GlobalDiagnosticsInput extends StatelessWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});

  // Raw pointer coordinates and key presses are deliberately not collected.
  // User activity is recorded only as meaningful in-app actions after consent.
  @override
  Widget build(BuildContext context) => child;
}

class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты и диагностика', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      const Text('Технический журнал Booking Home', style: TextStyle(color: muted)), 
      const SizedBox(height: 16),
      InfoPanel('Устройство', AppLog.platformLabel),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Контекст приложения', 'Записываются версия ОС, локаль, роль сборки, размер экрана, интеграционные статусы и ошибки Flutter. Визуальное и производительное тестирование выполняется отдельно на iPhone и iPad.'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () { Clipboard.setData(ClipboardData(text: AppLog.report(size: size))); AppLog.userAction('Экспорт отчёта', 'Отчёт скопирован в буфер обмена'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.'))); },
        icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(15)),
      ),
      const SizedBox(height: 9),
      OutlinedButton.icon(
        onPressed: () async {
          final body = AppLog.report(size: size);
          try {
            final sent = await deliverDiagnosticReport(body);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(sent
                ? 'Почтовый сервис подтвердил приём отчёта.'
                : 'Открылось меню отправки. Письмо нужно отправить вручную.')),
            );
          } catch (e) {
            AppLog.add('Ошибка почты', e.toString());
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
          }
        },
        icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту'),
      ),
      const SizedBox(height: 12),
      const Text('Автоматическая отправка на amiran.khalilov@yandex.com выполняется только при подключённом сервере, активной учётной записи и настроенном почтовом провайдере. В противном случае откроется системное меню, и письмо потребуется отправить вручную.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)), 
      const SizedBox(height: 20),
      const Text('Последние действия', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty) const Text('Событий пока нет.', style: TextStyle(color: muted))
      else ...AppLog.events.take(40).map((e) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(e, style: const TextStyle(color: muted, fontSize: 10)))),
    ]));
  }
}
