import 'adaptive_layout.dart';
import 'booking_backend.dart';
import 'weather_service.dart';
import 'market_agent.dart';
import 'live_booking_pages.dart';
import 'reference_guest_home.dart';
import 'live_calendar_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

const appRole = String.fromEnvironment('APP_ROLE', defaultValue: 'guest');
const bool isOwnerBuild = appRole == 'owner';
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

const bg = Color(0xFF080B10), panel = Color(0x66131B27), muted = Color(0xFFCBD5E1), accent = Color(0xFFB9C8D8);
const terracotta = Color(0xFFF07862);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLog.init();
  BookingBackend.onDiagnostic = AppLog.add;
  AppLog.startSession();
  await BookingBackend.instance.restore();
  AppLog.setIntegration('Booking backend', BookingBackend.instance.configured ? 'SUPABASE CONFIGURED' : 'DEMO MODE', BookingBackend.instance.configured ? 'Shared backend client initialized' : 'Set SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts and live data');
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.add('FLUTTER UI ERROR', '${details.exceptionAsString()} | ${details.stack ?? ''}');
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.add('UNHANDLED APP ERROR', '$error | $stack');
    return true;
  };
  var tv = false;
  try { tv = await const MethodChannel('booking_home/device').invokeMethod<bool>('isTv') ?? false; } catch (_) {}
  try {
    final info = await const MethodChannel('booking_home/device').invokeMapMethod<String, dynamic>('deviceInfo');
    if (info != null) AppLog.deviceInfo = info;
  } catch (e) { AppLog.add('DEVICE INFO ERROR', e.toString()); }
  AppLog.add('Запуск приложения', tv ? 'Обнаружен Android TV / Leanback' : 'Обычный Android режим');
  runApp(BookingApp(isTv: tv));
}

class BookingApp extends StatelessWidget {
  final bool isTv;
  const BookingApp({super.key, required this.isTv});
  @override
  Widget build(BuildContext context) => TvRemoteShortcutLayer(child: MaterialApp(
    debugShowCheckedModeBanner: false, title: isOwnerBuild ? 'Booking Home Owner' : 'Booking Home Guest',
    navigatorObservers: [BookingDiagnosticsObserver()],
    theme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Manrope',
      textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Manrope', bodyColor: Colors.white, displayColor: Colors.white),
      scaffoldBackgroundColor: bg,
      canvasColor: const Color(0xFF0B1018),
      cardColor: panel,
      dividerColor: Colors.white10,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark).copyWith(
        surface: const Color(0xFF0B1018),
        surfaceContainerHighest: const Color(0x661B2430),
        outline: Colors.white24,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x44131B27),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withValues(alpha: .12))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withValues(alpha: .12))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent.withValues(alpha: .65), width: 1.2)),
        labelStyle: const TextStyle(color: muted),
        hintStyle: TextStyle(color: muted.withValues(alpha: .62)),
      ),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, centerTitle: false),
      focusColor: accent.withValues(alpha: isTv ? .28 : .16),
      useMaterial3: true,
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: const Color(0xAA0A0F16),
        indicatorColor: const Color(0x554D5B6B),
        selectedIconTheme: const IconThemeData(color: accent),
        unselectedIconTheme: const IconThemeData(color: muted),
        selectedLabelTextStyle: const TextStyle(color: accent, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: const TextStyle(color: muted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xB80A0F16),
        indicatorColor: const Color(0x554D5B6B),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          color: states.contains(WidgetState.selected) ? accent : muted,
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        )),
      ),
    ),
    builder: (context, child) => DefaultTextStyle.merge(
      style: const TextStyle(fontFamily: 'Manrope', fontFeatures: [ui.FontFeature.tabularFigures()]),
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: GlobalDiagnosticsInput(child: child ?? const SizedBox.shrink()),
      ),
    ),
    // Keep the owner flow unchanged; show onboarding only before the guest startup gate.
    home: PopScope<void>(
      // Also protect welcome/auth startup screens from accidental remote Back exit.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          AppLog.add('ПУЛЬТ · НАЗАД · КОРНЕВОЙ ЭКРАН', 'Закрытие Booking Home с корневого экрана предотвращено');
        }
      },
      child: isOwnerBuild
        ? StartupGate(isTv: isTv)
        : WelcomeGate(isTv: isTv, child: StartupGate(isTv: isTv)),
    ),
  ));
}



/// First-launch introduction for guests. Owner workflow starts directly at its dashboard.
class WelcomeGate extends StatefulWidget {
  final bool isTv;
  final Widget child;
  const WelcomeGate({super.key, required this.isTv, required this.child});
  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  static const _seenKey = 'booking_home_guest_welcome_seen_v1';
  bool _loading = true;
  bool _showWelcome = true;

  @override
  void initState() {
    super.initState();
    _restoreWelcomeState();
  }

  Future<void> _restoreWelcomeState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _showWelcome = !(prefs.getBool(_seenKey) ?? false);
    } catch (e) {
      AppLog.add('WELCOME PREFS ERROR', e.toString());
      _showWelcome = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _continue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seenKey, true);
    } catch (e) {
      AppLog.add('WELCOME SAVE ERROR', e.toString());
    }
    if (mounted) setState(() => _showWelcome = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(backgroundColor: bg, body: Center(child: CircularProgressIndicator(color: accent)));
    }
    if (!_showWelcome) return widget.child;
    return _WelcomeScreen(isTv: widget.isTv, onContinue: _continue);
  }
}

class _WelcomeScreen extends StatelessWidget {
  final bool isTv;
  final VoidCallback onContinue;
  const _WelcomeScreen({required this.isTv, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 700;
    final markSize = isTv ? 150.0 : 112.0;
    return Scaffold(
      backgroundColor: const Color(0xFF101827),
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/welcome/welcome_bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) => const DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xFF52677D), Color(0xFF101827)],
                )),
              ),
            ),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.center,
              colors: [Color(0x3310192B), Color(0x0010192B)], stops: [0, 1],
            ))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.center, end: Alignment.bottomCenter,
              colors: [Color(0x0010192B), Color(0xF20A1422)], stops: [0.12, 1],
            ))),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(isTv ? 64 : 26, compact ? 20 : 30, isTv ? 64 : 26, compact ? 22 : 30),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    Container(
                      width: markSize,
                      height: markSize,
                      padding: EdgeInsets.all(isTv ? 22 : 17),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color(0xAA34465D), Color(0x66505A68)],
                        ),
                        borderRadius: BorderRadius.circular(isTv ? 24 : 19),
                        border: Border.all(color: const Color(0x66FFFFFF), width: 1),
                        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 28, offset: Offset(0, 12))],
                      ),
                      child: Image.asset(
                        'assets/branding/booking_home_icon.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(Icons.home_work_outlined, size: 64, color: Color(0xFFE1C99D)),
                      ),
                    ),
                    const SizedBox(height: 15),
                    const Text('Booking Home', textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFE4D0A8), fontSize: 23, height: 1.05, fontWeight: FontWeight.w700, letterSpacing: .15,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 2))])),
                    const SizedBox(height: 8),
                    const Text('Private Apartments\nin Uzbekistan', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 13, height: 1.25, fontWeight: FontWeight.w500, letterSpacing: .35,
                        shadows: [Shadow(color: const Color(0xB3000000), blurRadius: 12)])),
                    const Spacer(flex: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: const Text('Удобное бронирование квартир\nдля вашего путешествия', textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 14, height: 1.35, fontWeight: FontWeight.w500,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 16)])),
                    ),
                    const SizedBox(height: 23),
                    SizedBox(width: double.infinity, height: 52,
                      child: FilledButton(
                        onPressed: onContinue,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xB8FFFFFF),
                          foregroundColor: const Color(0xFF17202C),
                          shape: const StadiumBorder(),
                          elevation: 0,
                          side: BorderSide(color: Colors.white.withValues(alpha: .45), width: 1),
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Начать'),
                      )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StartupGate extends StatefulWidget {
  final bool isTv;
  const StartupGate({super.key, required this.isTv});
  @override
  State<StartupGate> createState() => _StartupGateState();
}
class _StartupGateState extends State<StartupGate> {
  bool checking = true;
  bool authenticated = false;
  String? error;
  @override
  void initState() { super.initState(); _check(); }
  Future<void> _check() async {
    final backend = BookingBackend.instance;
    if (!backend.configured) {
      if (mounted) setState(() { checking = false; authenticated = true; });
      return;
    }
    await backend.restore();
    if (backend.signedIn) {
      try {
        final profile = await backend.profile();
        final role = profile['role']?.toString();
        final allowed = role == 'admin' || (isOwnerBuild ? role == 'owner' : role == 'guest');
        if (!allowed) {
          await backend.signOut();
          error = isOwnerBuild
            ? 'Аккаунт владельца ещё не подтверждён администратором.'
            : 'У аккаунта нет доступа к приложению гостя.';
        } else {
          authenticated = true;
        }
      } catch (e) { error = e.toString(); }
    }
    if (mounted) setState(() { checking = false; });
  }
  @override
  Widget build(BuildContext context) {
    if (checking) return const Scaffold(backgroundColor: bg, body: Center(child: CircularProgressIndicator(color: accent)));
    if (!BookingBackend.instance.configured) return HomePage(isTv: widget.isTv);
    if (authenticated) return HomePage(isTv: widget.isTv);
    return AuthPage(isTv: widget.isTv, initialError: error, onAuthenticated: () {
      if (mounted) setState(() { checking = true; error = null; });
      _check();
    });
  }
}

class AuthPage extends StatefulWidget {
  final bool isTv;
  final String? initialError;
  final VoidCallback onAuthenticated;
  const AuthPage({super.key, required this.isTv, required this.onAuthenticated, this.initialError});
  @override
  State<AuthPage> createState() => _AuthPageState();
}
class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  bool registering = false, busy = false;
  String? message;
  @override
  void initState() { super.initState(); message = widget.initialError; }
  @override
  void dispose() { email.dispose(); password.dispose(); name.dispose(); phone.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      final api = BookingBackend.instance;
      if (registering) {
        await api.signUp(email.text, password.text, name.text, phone.text);
        if (!api.signedIn) {
          setState(() => message = 'Аккаунт создан. Подтвердите электронную почту, затем войдите.');
          return;
        }
      } else {
        await api.signIn(email.text, password.text);
      }
      final profile = await api.profile();
      final role = profile['role']?.toString();
      final allowed = role == 'admin' || (isOwnerBuild ? role == 'owner' : role == 'guest');
      if (!allowed) {
        await api.signOut();
        throw Exception(isOwnerBuild ? 'Аккаунт владельца ожидает подтверждения администратором.' : 'Этот аккаунт не имеет роли гостя.');
      }
      widget.onAuthenticated();
    } catch (e) {
      if (mounted) setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    } finally { if (mounted) setState(() => busy = false); }
  }
  Widget field(TextEditingController controller, String label, {bool secret = false, TextInputType? type}) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: TextField(controller: controller, obscureText: secret, keyboardType: type,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(labelText: label, filled: true, fillColor: const Color(0x66101925),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.white.withValues(alpha: .12)))),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: Stack(fit: StackFit.expand, children: [
      Image.asset('assets/images/welcome/welcome_bg.jpg', fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const ColoredBox(color: bg)),
      const DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x77080D16), Color(0xAA080D16)]))),
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: ListView(
      shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.apartment_rounded, color: accent, size: 42),
        const SizedBox(height: 13),
        const Text('BOOKING HOME', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
        const SizedBox(height: 5),
        Text(isOwnerBuild ? 'КАБИНЕТ ВЛАДЕЛЬЦА' : 'КАБИНЕТ ГОСТЯ', textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 10, letterSpacing: 1.5)),
        const SizedBox(height: 24),
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0x66151D29), Color(0x66101824)]),
          borderRadius: BorderRadius.circular(23), border: Border.all(color: accent.withValues(alpha: .20))),
          child: Column(children: [
            Text(registering ? 'Создать аккаунт' : 'С возвращением', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            if (registering) field(name, 'Имя'),
            if (registering) field(phone, 'Телефон', type: TextInputType.phone),
            field(email, 'Электронная почта', type: TextInputType.emailAddress),
            field(password, 'Пароль', secret: true),
            if (message != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(message!, style: const TextStyle(color: terracotta, fontSize: 12))),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: busy ? null : submit,
              style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: bg, padding: const EdgeInsets.symmetric(vertical: 15)),
              child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: bg))
                : Text(registering ? 'Зарегистрироваться' : 'Войти'),
            )),
            TextButton(onPressed: busy ? null : () => setState(() { registering = !registering; message = null; }),
              child: Text(registering ? 'Уже есть аккаунт? Войти' : 'Создать новый аккаунт')),
          ]),
        ),
      ],
    ))),
    ]),
  );
}

class Stay {
  final String title, place, price, details;
  final Color color;
  final String imageUrl;
  const Stay(this.title, this.place, this.price, this.details, this.color, this.imageUrl);
}
const stays = [
  Stay('Old Town Courtyard', 'Бухара · Старый город', '480 000', '2 гостя · 1 спальня', Color(0xFF80664D), 'https://images.unsplash.com/photo-1600210492486-724fe5c67fb0?auto=format&fit=crop&w=1200&q=80'),
  Stay('Silk Road Residence', 'Бухара · Центр', '620 000', 'До 4 гостей · 2 спальни', Color(0xFF536D60), 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=1200&q=80'),
  Stay('The Minaret View', 'Бухара · Ляби-Хауз', '550 000', 'До 3 гостей · 1 спальня', Color(0xFF76675D), 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?auto=format&fit=crop&w=1200&q=80'),
];

class HomePage extends StatefulWidget {
  final bool isTv;
  const HomePage({super.key, required this.isTv});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final bool owner = isOwnerBuild;
  int tab = 0;
  final reservations = <String>[];

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final adaptive = BookingAdaptiveSpec.from(size: screenSize, isTv: widget.isTv);
    final wide = adaptive.wideContent;
    final useRail = adaptive.useNavigationRail;
    final pages = owner
      ? <Widget>[const LiveOwnerDashboard(), const OwnerListingsPage(), const LiveCalendarPage(), const LiveServicesPage(), const WeatherPage(), const MarketMonitorPage(), const ReportsPage(), ProfilePage(isTv: widget.isTv), DiagnosticsPage(isTv: widget.isTv)]
      : <Widget>[ReferenceGuestHomePage(wide: wide), const WeatherPage(), const LiveBookingListPage(), ProfilePage(isTv: widget.isTv), const ReportsPage(), DiagnosticsPage(isTv: widget.isTv)];
    return PopScope<void>(
      // The root tab shell must not be closed by a single remote Back press.
      // Nested pages/dialogs keep their normal Navigator back-stack behavior.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !mounted) return;
        if (tab != 0) {
          AppLog.add('ПУЛЬТ · НАЗАД', 'Возврат из раздела $tab на главный экран');
          setState(() => tab = 0);
        } else {
          AppLog.add('ПУЛЬТ · НАЗАД · КОРЕНЬ', 'Выход на рабочий стол предотвращён; пользователь остаётся в Booking Home');
        }
      },
      child: FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/images/welcome/welcome_bg.jpg', fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF0B1421), Color(0xFF080D16), Color(0xFF111A28)])))),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x77080D16), Color(0xAA080D16)]))),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment.center, radius: 1.15,
              colors: [Color(0x00080D16), Color(0xCC080D16)]))),
          SafeArea(child: Column(children: [
          Padding(padding: EdgeInsets.symmetric(horizontal: adaptive.horizontalPageInset, vertical: 12), child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/branding/booking_home_icon.png', width: 42, height: 42, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 42, height: 42, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF73859B), Color(0xFF3C4B5F)]), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.apartment_rounded, color: Colors.white)))),
            const SizedBox(width: 11),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('BOOKING HOME', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 2)),
              Text('PRIVATE APARTMENTS IN UZBEKISTAN', style: TextStyle(fontSize: 9, color: muted, letterSpacing: 1)),
            ])),
            if (widget.isTv) const Text('ANDROID TV  ·  D-PAD', style: TextStyle(color: accent, fontSize: 10)),

          ])),
          Expanded(child: Row(children: [
            if (useRail) NavigationRail(
              selectedIndex: tab, onDestinationSelected: (v) { AppLog.add('НАВИГАЦИЯ · УСПЕХ', 'Открыт раздел: ${owner ? const ['Обзор','Объекты','Календарь','Услуги','Погода','Рынок','Отчёты','Профиль','Диагностика'][v] : const ['Апартаменты','Погода','Брони','Профиль','Отчёты','Диагностика'][v]}'); setState(() => tab = v); },
              backgroundColor: bg, indicatorColor: const Color(0x554D5B6B),
              labelType: NavigationRailLabelType.all, destinations: destinations(owner)),
            Expanded(child: pages[tab]),
          ])),
        ])),
        ]),
        bottomNavigationBar: useRail ? null : NavigationBar(
          height: 84,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          selectedIndex: tab, onDestinationSelected: (v) { AppLog.add('НАВИГАЦИЯ · УСПЕХ', 'Открыт раздел: ${owner ? const ['Обзор','Объекты','Календарь','Услуги','Погода','Рынок','Отчёты','Профиль','Диагностика'][v] : const ['Апартаменты','Погода','Брони','Профиль','Отчёты','Диагностика'][v]}'); setState(() => tab = v); },
          backgroundColor: const Color(0xFF141D29), indicatorColor: const Color(0x554D5B6B),
          destinations: owner ? const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Обзор'),
            NavigationDestination(icon: Icon(Icons.apartment_outlined), label: 'Объекты'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Календарь'),
            NavigationDestination(icon: Icon(Icons.room_service_outlined), label: 'Услуги'),
            NavigationDestination(icon: Icon(Icons.cloud_outlined), label: 'Погода'),
            NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Рынок'),
            NavigationDestination(icon: Icon(Icons.assessment_outlined), label: 'Отчёты'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Профиль'),
            NavigationDestination(icon: Icon(Icons.build_circle_outlined), label: 'Диагностика'),
          ] : const [
            NavigationDestination(icon: Icon(Icons.apartment_outlined), label: 'Апартаменты'),
            NavigationDestination(icon: Icon(Icons.cloud_outlined), label: 'Погода'),
            NavigationDestination(icon: Icon(Icons.luggage_outlined), label: 'Брони'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Профиль'),
            NavigationDestination(icon: Icon(Icons.assessment_outlined), label: 'Отчёты'),
            NavigationDestination(icon: Icon(Icons.build_circle_outlined), label: 'Диагностика'),
          ],
        ),
      ),
      ),
    );
  }

  List<NavigationRailDestination> destinations(bool host) => host ? const [
    NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: Text('Обзор')),
    NavigationRailDestination(icon: Icon(Icons.apartment_outlined), selectedIcon: Icon(Icons.apartment), label: Text('Объекты')),
    NavigationRailDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: Text('Календарь')),
    NavigationRailDestination(icon: Icon(Icons.room_service_outlined), selectedIcon: Icon(Icons.room_service), label: Text('Услуги')),
    NavigationRailDestination(icon: Icon(Icons.cloud_outlined), selectedIcon: Icon(Icons.cloud), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: Text('Рынок')),
    NavigationRailDestination(icon: Icon(Icons.assessment_outlined), selectedIcon: Icon(Icons.assessment), label: Text('Отчёты')),
    NavigationRailDestination(icon: Icon(Icons.person_outline), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(Icons.build_circle_outlined), label: Text('Диагностика')),
  ] : const [
    NavigationRailDestination(icon: Icon(Icons.apartment_outlined), label: Text('Апартаменты')),
    NavigationRailDestination(icon: Icon(Icons.cloud_outlined), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(Icons.luggage_outlined), label: Text('Брони')),
    NavigationRailDestination(icon: Icon(Icons.person_outline), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(Icons.assessment_outlined), label: Text('Отчёты')),
    NavigationRailDestination(icon: Icon(Icons.build_circle_outlined), label: Text('Диагностика')),
  ];

  void book(Stay stay) {
    AppLog.add('Открытие квартиры', stay.title);
    Navigator.push(context, MaterialPageRoute(builder: (_) => BookingPage(stay: stay, onSave: (v) => setState(() => reservations.add(v)))));
  }
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0x66515E70), border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(20)),
    child: const Text('DEMO', style: TextStyle(color: accent, fontSize: 10, fontWeight: FontWeight.bold)));
}

class Frame extends StatelessWidget {
  final Widget child;
  const Frame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 1180), child: child));
}

class GuestPage extends StatelessWidget {
  final bool wide; final ValueChanged<Stay> onBook;
  const GuestPage({super.key, required this.wide, required this.onBook});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: EdgeInsets.all(wide ? 30 : 18), children: [
    Text('Ваш следующий\nадрес в Узбекистане.', style: TextStyle(fontSize: wide ? 38 : 30, height: 1.08, fontWeight: FontWeight.w700)),
    const SizedBox(height: 9),
    const Text('Частные квартиры. Продуманный комфорт. Поездки без лишних хлопот.', style: TextStyle(color: muted, fontSize: 13)),
    const SizedBox(height: 20),
    ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: wide ? 230 : 195, child: Stack(fit: StackFit.expand, children: [
      Image.network(stays[0].imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF35445A), Color(0xFF151D2A)])))),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Colors.black.withValues(alpha: .78), Colors.black.withValues(alpha: .08)]))),
      Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('БУХАРА · УЗБЕКИСТАН', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.bold)), const SizedBox(height: 9), Text('Почувствуйте\nатмосферу дома', style: TextStyle(fontSize: wide ? 30 : 23, height: 1.08, fontWeight: FontWeight.w700)), const SizedBox(height: 7), const Text('Частные апартаменты для особенных поездок', style: TextStyle(color: Colors.white70, fontSize: 11))]))
    ]))),
    const SizedBox(height: 22), const SearchPanel(), const SizedBox(height: 25),
    const Row(children: [Expanded(child: Text('Квартиры для знакомства', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))), Text('DEMO', style: TextStyle(color: accent, fontSize: 10))]),
    const SizedBox(height: 12),
    LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 820 ? 3 : (c.maxWidth > 530 ? 2 : 1);
      return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: stays.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 13, mainAxisSpacing: 13, childAspectRatio: cols == 1 ? 1.65 : .95),
        itemBuilder: (context, i) => StayCard(stay: stays[i], onTap: () { AppLog.add('Нажатие карточки квартиры', stays[i].title); onBook(stays[i]); }));
    }),
    const SizedBox(height: 12),
    const Text('Тестовые объекты. Реальная оплата отключена.', style: TextStyle(color: muted, fontSize: 11)),
  ]));
}

class SearchPanel extends StatelessWidget {
  const SearchPanel({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('НАЙТИ ЖИЛЬЁ', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1.6)),
      const SizedBox(height: 14),
      const SearchInfo(Icons.location_on_outlined, 'Город', 'Бухара, Узбекистан'),
      const Divider(color: Colors.white12, height: 24),
      const Wrap(spacing: 26, runSpacing: 14, children: [
        SearchInfo(Icons.calendar_today_outlined, 'Заезд', 'Выбрать дату'),
        SearchInfo(Icons.event_available_outlined, 'Выезд', 'Выбрать дату'),
        SearchInfo(Icons.people_outline, 'Гости', '2 взрослых'),
      ]),
      const SizedBox(height: 15),
      FilledButton.icon(onPressed: () { AppLog.add('Поиск квартир', 'Нажата кнопка Найти квартиру'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Показаны тестовые квартиры'))); },
        icon: const Icon(Icons.search), label: const Text('Найти квартиру'),
        style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: bg, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15))),
    ]));
}

class SearchInfo extends StatelessWidget {
  final IconData icon; final String title, value;
  const SearchInfo(this.icon, this.title, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: accent, size: 19), const SizedBox(width: 9),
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
  Widget build(BuildContext context) => Card(color: panel, clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Stack(fit: StackFit.expand, children: [
      Image.network(stay.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [stay.color, stay.color.withValues(alpha: .5), const Color(0xFF182231)])), child: const Center(child: Icon(Icons.apartment, size: 58, color: Colors.white70)))),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .05), Colors.black.withValues(alpha: .35)]))),
      const Positioned(left: 12, top: 12, child: DemoTag()), const Positioned(right: 12, bottom: 12, child: Icon(Icons.arrow_outward, color: Colors.white))
    ])),
    Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(stay.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      const SizedBox(height: 4), Text(stay.place, style: const TextStyle(color: muted, fontSize: 11)),
      const SizedBox(height: 6), Row(children: [Expanded(child: Text(stay.details, style: const TextStyle(color: muted, fontSize: 10))), Text(stay.price + ' UZS', style: const TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 12))]),
    ])),
  ])));
}

class BookingPage extends StatefulWidget {
  final Stay stay; final ValueChanged<String> onSave;
  const BookingPage({super.key, required this.stay, required this.onSave});
  @override
  State<BookingPage> createState() => _BookingPageState();
}
class _BookingPageState extends State<BookingPage> {
  int nights = 2;
  final selected = <String>{};
  final wishes = TextEditingController();
  final prices = {'Встреча и трансфер': 80000, 'Обратный трансфер': 80000, 'Поиск гида': 150000, 'Автомобиль с водителем': 200000};
  int get extra => selected.fold(0, (sum, name) => sum + (prices[name] ?? 0));
  int get total => int.parse(widget.stay.price.replaceAll(' ', '')) * nights + extra;
  @override
  void dispose() { wishes.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Детали бронирования')),
    body: Frame(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.stay.title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      Text(widget.stay.place, style: const TextStyle(color: muted)),
      const SizedBox(height: 18), const Text('ПРОЖИВАНИЕ', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1.5)),
      Row(children: [const Text('Количество ночей'), const Spacer(), IconButton(onPressed: () => setState(() => nights = (nights - 1).clamp(1, 30)), icon: const Icon(Icons.remove_circle_outline)), Text('$nights'), IconButton(onPressed: () => setState(() => nights = (nights + 1).clamp(1, 30)), icon: const Icon(Icons.add_circle_outline))]),
      const Divider(color: Colors.white12), const SizedBox(height: 10),
      const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1.5)),
      ...prices.entries.map((e) => CheckboxListTile(value: selected.contains(e.key), onChanged: (v) => setState(() => v == true ? selected.add(e.key) : selected.remove(e.key)),
        activeColor: accent, checkColor: bg, contentPadding: EdgeInsets.zero, title: Text(e.key), subtitle: Text('${e.value} UZS', style: const TextStyle(color: muted, fontSize: 11)))),
      CheckboxListTile(value: selected.contains('Продукты к приезду'), onChanged: (v) => setState(() => v == true ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду')),
        activeColor: accent, checkColor: bg, contentPadding: EdgeInsets.zero, title: const Text('Продукты к приезду'), subtitle: const Text('По запросу, после согласования')),
      if (selected.contains('Продукты к приезду')) TextField(controller: wishes, maxLines: 3, decoration: const InputDecoration(hintText: 'Молоко, яблоки, детский сок…', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: panel.withValues(alpha: .72), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .12))), child: Column(children: [
        const Row(children: [Icon(Icons.local_drink_outlined, color: accent), SizedBox(width: 8), Expanded(child: Text('Вода, чай, кофе и сахар включены в проживание'))]),
        const Divider(color: Colors.white12, height: 24),
        Row(children: [const Text('Проживание'), const Spacer(), Text('${int.parse(widget.stay.price.replaceAll(' ', '')) * nights} UZS')]),
        Row(children: [const Text('Дополнительные услуги'), const Spacer(), Text('$extra UZS')]),
        const Divider(color: Colors.white12, height: 22),
        Row(children: [const Text('ИТОГО · DEMO', style: TextStyle(color: accent, fontWeight: FontWeight.bold)), const Spacer(), Text('$total UZS', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))]),
      ])),
      const SizedBox(height: 15),
      FilledButton(onPressed: () {
        AppLog.add('Создание DEMO-брони', 'Объект: ${widget.stay.title}; ночей: $nights; сумма: $total UZS; услуги: ${selected.join(', ')}');
        widget.onSave('DEMO · ${widget.stay.title} · $nights ноч. · Итого: $total UZS' + (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
        Navigator.pop(context);
      }, style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: bg, padding: const EdgeInsets.all(16)), child: const Text('Подтвердить DEMO-бронирование')),
      const SizedBox(height: 8), const Text('Тестовая бронь. Реальная оплата не производится.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 10)),
    ])));
}

class OwnerPage extends StatelessWidget {
  final List<String> items;
  const OwnerPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Панель владельца', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
    const Text('Управление объектами и гостями', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    const Wrap(spacing: 12, runSpacing: 12, children: [MetricCard('Объекты', '3', Icons.apartment), MetricCard('Брони', '0', Icons.bookmark_added_outlined), MetricCard('Доход', '0', Icons.payments_outlined)]),
    const SizedBox(height: 24),
    ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: 190, child: Stack(fit: StackFit.expand, children: [
      Image.network(stays[0].imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: panel)),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .08), Colors.black.withValues(alpha: .78)]))),
      const Padding(padding: EdgeInsets.all(18), child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ВАШИ АПАРТАМЕНТЫ', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1.5)), SizedBox(height: 8), Text('Управление проживанием\nс комфортом', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300, height: 1.1))])),
    ]))),
    const SizedBox(height: 20), const Text('СЕГОДНЯ', style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1.6)),
    const SizedBox(height: 10), const InfoPanel('Подготовка квартиры', 'Проверьте уборку, бельё, воду, чай, кофе и пожелания гостя.'),
    const SizedBox(height: 22), const Text('Последние бронирования', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    if (items.isEmpty) const Text('Тестовые брони появятся здесь после оформления в режиме гостя.', style: TextStyle(color: muted))
    else ...items.reversed.map((e) => InfoPanel('Новая DEMO-заявка', e)),
    const SizedBox(height: 15), const Text('Серверные уведомления пока не подключены в этой визуальной версии.', style: TextStyle(color: muted, fontSize: 11)),
  ]));
}
class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(width: 145, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: accent), const SizedBox(height: 9), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(color: muted, fontSize: 11))]));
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
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x66151D29), Color(0x55101824)],
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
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
      return InkWell(onTap: busy ? null : () { setState(() => closed ? blocked.remove(day) : blocked.add(day)); AppLog.add('Календарь', 'Дата $day декабря ${closed ? 'открыта' : 'закрыта'}'); }, borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .78), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)), Icon(busy ? Icons.event_busy : closed ? Icons.lock_outline : Icons.check, size: 12, color: Colors.white70)])));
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
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel, border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(17)), child: SwitchListTile(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.add('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeColor: accent, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(Icons.room_service_outlined, color: accent))))),
    const SizedBox(height: 12), const Text('Стандартные запасы', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    const InfoPanel('Вода, чай, кофе и сахар', 'Базовый набор включён в проживание. Отмечайте наличие перед каждым заселением.'),
    const Text('Настройки услуг пока локальные на устройстве. После подключения серверной части изменения будут доступны всем сотрудникам.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override State<WeatherPage> createState() => _WeatherPageState();
}
class _WeatherPageState extends State<WeatherPage> with WidgetsBindingObserver {
  static const cities = OpenMeteoWeatherService.cities;
  String city = 'Бухара';
  bool loading = false;
  String? error;
  Map<String,dynamic>? fact;
  List<Map<String,dynamic>> days = [];
  DateTime? updatedAt;
  Timer? _refreshTimer;

  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _refreshTimer=Timer.periodic(const Duration(hours:3),(_)=>_load());
  }
  @override void dispose(){
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed && (updatedAt==null || DateTime.now().difference(updatedAt!)>const Duration(hours:3))){
      _load();
    }
  }
  Future<void> _load()async{
    if(mounted)setState((){
      loading=fact==null;
      error=null;
    });
    try{
      Map<String,dynamic> data;
      String provider;
      String providerDetails='';
      if(BookingBackend.instance.configured){
        try{
          final coordinates=OpenMeteoWeatherService.cities[city]!;
          data=await BookingBackend.instance.yandexWeather(city,latitude:coordinates[0],longitude:coordinates[1]);
          provider='Yandex Weather';
        }catch(yandexError){
          data=await OpenMeteoWeatherService.fetch(city);
          provider='Open-Meteo fallback';
          providerDetails='Yandex unavailable: $yandexError';
        }
      }else{
        data=await OpenMeteoWeatherService.fetch(city);
        provider='Open-Meteo fallback';
        providerDetails='Supabase/Yandex server not configured';
      }
      if(!mounted)return;
      setState((){
        fact=Map<String,dynamic>.from(data['fact'] as Map);
        days=(data['forecasts'] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
        updatedAt=DateTime.now();
        error=null;
      });
      AppLog.setIntegration('Weather API',provider=='Yandex Weather'?'YANDEX WEATHER CONNECTED':'OPEN-METEO FALLBACK',
        '$city · ${days.length} days · $providerDetails · refreshed ${updatedAt!.toIso8601String()}');
      AppLog.add('Обновление погоды','$city · $provider · ${days.length} дней');
    }catch(e){
      if(!mounted)return;
      setState(()=>error='Не удалось получить актуальный прогноз. Проверьте подключение и повторите попытку.');
      AppLog.setIntegration('Weather API','ERROR','$city | $e');
      AppLog.add('Ошибка прогноза погоды','$city | $e');
    }finally{
      if(mounted)setState(()=>loading=false);
    }
  }
  String _condition(String? code){
    const labels=<String,String>{
      'clear':'Ясно','partly-cloudy':'Малооблачно','cloudy':'Облачно',
      'overcast':'Пасмурно','drizzle':'Морось','light-rain':'Небольшой дождь','moderate-rain':'Дождь',
      'rain':'Дождь','heavy-rain':'Сильный дождь','continuous-heavy-rain':'Сильный дождь','showers':'Ливни','hail':'Град',
      'wet-snow':'Мокрый снег','light-snow':'Небольшой снег','snow':'Снег',
      'snow-showers':'Снегопад','thunderstorm':'Гроза','thunderstorm-with-hail':'Гроза с градом','fog':'Туман',
    };
    return labels[code]??'Переменная облачность';
  }
  IconData _weatherIcon(String? code){
    if(code=='clear')return Icons.wb_sunny_rounded;
    if(code!=null&&code.contains('thunderstorm'))return Icons.thunderstorm_rounded;
    if(code=='hail')return Icons.ac_unit_rounded;
    if(code!=null&&(code.contains('rain')||code.contains('showers')||code=='drizzle'))return Icons.water_drop_rounded;
    if(code!=null&&code.contains('snow'))return Icons.ac_unit_rounded;
    if(code=='fog')return Icons.foggy;
    if(code=='overcast'||code=='cloudy')return Icons.cloud_rounded;
    return Icons.wb_cloudy_rounded;
  }
  String _dateLabel(String? value){
    final date=DateTime.tryParse(value??'');
    if(date==null)return value??'';
    const weekdays=['Пн','Вт','Ср','Чт','Пт','Сб','Вс'];
    return '${weekdays[date.weekday-1]}, ${date.day.toString().padLeft(2,'0')}.${date.month.toString().padLeft(2,'0')}';
  }
  String _updatedLabel(){
    final value=updatedAt;
    if(value==null)return 'Ещё не обновлялось';
    final local=value.toLocal();
    return 'Обновлено сегодня в ${local.hour.toString().padLeft(2,'0')}:${local.minute.toString().padLeft(2,'0')}';
  }
  @override Widget build(BuildContext context)=>Frame(child:ListView(
    padding:const EdgeInsets.all(22),
    children:[
      Row(children:[
        const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Погода',style:TextStyle(fontSize:28,fontWeight:FontWeight.w700,letterSpacing:-.4)),
          SizedBox(height:3),
          Text('АКТУАЛЬНЫЕ ДАННЫЕ · ПРОГНОЗ НА 7 ДНЕЙ',style:TextStyle(color:muted,fontSize:9,letterSpacing:1.1)),
        ])),
        IconButton(onPressed:loading?null:()=>_load(),icon:const Icon(Icons.refresh_rounded),tooltip:'Обновить сейчас'),
      ]),
      const SizedBox(height:14),
      Container(
        padding:const EdgeInsets.symmetric(horizontal:15,vertical:5),
        decoration:BoxDecoration(color:const Color(0x55131B27),borderRadius:BorderRadius.circular(17),border:Border.all(color:Colors.white.withValues(alpha:.12))),
        child:DropdownButtonHideUnderline(child:DropdownButton<String>(
          value:city,isExpanded:true,dropdownColor:const Color(0xFF111821),
          icon:const Icon(Icons.keyboard_arrow_down_rounded,color:accent),
          items:cities.keys.map((name)=>DropdownMenuItem(value:name,child:Text(name))).toList(),
          onChanged:(value){
            if(value==null)return;
            setState((){city=value;fact=null;days=[];updatedAt=null;});
            _load();
          },
        )),
      ),
      const SizedBox(height:8),
      Text(_updatedLabel(),style:const TextStyle(color:muted,fontSize:10)),
      if(error!=null&&fact!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text('Не удалось обновить данные. Показан последний успешный прогноз.',style:TextStyle(color:Colors.orangeAccent.withValues(alpha:.9),fontSize:11))),
      const SizedBox(height:12),
      if(loading&&fact==null)
        const Padding(padding:EdgeInsets.all(35),child:Center(child:CircularProgressIndicator(color:accent)))
      else if(fact==null)
        _WeatherGlassCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Icon(Icons.cloud_off_rounded,color:accent,size:30),
          const SizedBox(height:12),
          Text(city,style:const TextStyle(color:muted)),
          const SizedBox(height:5),
          Text(error??'Нет данных о погоде.',style:const TextStyle(fontSize:13,height:1.45)),
          const SizedBox(height:12),
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>_load(),icon:const Icon(Icons.refresh),label:const Text('Повторить'))),
        ]))
      else
        _WeatherGlassCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(city.toUpperCase(),style:const TextStyle(color:muted,fontSize:10,letterSpacing:1.6)),
              const SizedBox(height:8),
              Text('${fact!['temp']??'—'}°',style:const TextStyle(fontSize:58,height:1,fontWeight:FontWeight.w300,letterSpacing:-2,fontFeatures:[ui.FontFeature.tabularFigures()])),
              const SizedBox(height:7),
              Text(_condition(fact!['condition']?.toString()),style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600)),
              if(fact!['feels_like']!=null)Text('Ощущается как ${fact!['feels_like']}°',style:const TextStyle(color:muted,fontSize:11)),
            ])),
            Container(width:82,height:82,decoration:BoxDecoration(
              shape:BoxShape.circle,
              gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[accent.withValues(alpha:.12),Colors.white.withValues(alpha:.03)]),
              border:Border.all(color:Colors.white.withValues(alpha:.16)),
            ),child:Icon(_weatherIcon(fact!['condition']?.toString()),size:42,color:accent)),
          ]),
          const SizedBox(height:20),
          Divider(color:Colors.white.withValues(alpha:.10),height:1),
          const SizedBox(height:13),
          Wrap(spacing:22,runSpacing:10,children:[
            _WeatherMetric(Icons.air_rounded,'Ветер',fact!['wind_speed']==null?'—':'${fact!['wind_speed']} м/с'),
            _WeatherMetric(Icons.water_drop_outlined,'Влажность',fact!['humidity']==null?'—':'${fact!['humidity']}%'),
            _WeatherMetric(Icons.speed_rounded,'Давление',fact!['pressure_mm']==null?'—':'${fact!['pressure_mm']} мм рт. ст.'),
          ]),
        ])),
      const SizedBox(height:23),
      const Text('ПРОГНОЗ ПО ДНЯМ',style:TextStyle(color:accent,fontSize:10,letterSpacing:1.7,fontWeight:FontWeight.bold)),
      const SizedBox(height:10),
      ...days.map((day)=>Container(
        margin:const EdgeInsets.only(bottom:8),
        padding:const EdgeInsets.symmetric(horizontal:14,vertical:13),
        decoration:BoxDecoration(color:const Color(0x44131B27),borderRadius:BorderRadius.circular(16),border:Border.all(color:Colors.white.withValues(alpha:.08))),
        child:Row(children:[
          Expanded(flex:4,child:Text(_dateLabel(day['date']?.toString()),style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600))),
          Icon(_weatherIcon(day['condition']?.toString()),color:accent,size:20),
          const SizedBox(width:8),
          Expanded(flex:5,child:Text(_condition(day['condition']?.toString()),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:muted,fontSize:11))),
          Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
            Text('${day['temp_min']??'—'}° / ${day['temp_max']??'—'}°',style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,fontFeatures:[ui.FontFeature.tabularFigures()])),
            if(day['precipitation_mm']!=null)Text('${day['precipitation_mm']} мм осадков',style:const TextStyle(color:muted,fontSize:9)),
          ]),
        ]),
      )),
      const SizedBox(height:10),
      const Text('Источник: Open-Meteo. Данные обновляются автоматически каждые 3 часа и при выборе города. Прогноз может меняться.',style:TextStyle(color:muted,fontSize:10,height:1.4)),
    ],
  ));
}

class _WeatherGlassCard extends StatelessWidget {
  final Widget child;
  const _WeatherGlassCard({required this.child});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x66151D29), Color(0x66101824), Color(0x55101620)]),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: .24), width: 1),
      ),
      child: child,
    ),
  );
}

class _WeatherMetric extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _WeatherMetric(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 15, color: accent), const SizedBox(width: 6),
    Text('$label  ', style: const TextStyle(color: muted, fontSize: 10)),
    Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
  ]);
}

Future<void> _sendDiagnosticReport(
  BuildContext context, {
  required bool isTv,
  required Size size,
}) async {
  AppLog.add('ОТЧЁТ · ОТПРАВКА ПОПЫТКА',
    'session=${AppLog.sessionId}; role=${isOwnerBuild ? 'owner' : 'guest'}');
  try {
    final result = await BookingBackend.instance.sendDiagnosticReport(
      report: AppLog.report(isTv: isTv, size: size),
      sessionId: AppLog.sessionId,
      appRole: isOwnerBuild ? 'owner' : 'guest',
      deviceContext: {
        ...AppLog.deviceInfo,
        'screenWidth': size.width,
        'screenHeight': size.height,
        'isTv': isTv,
      },
    );
    AppLog.setIntegration('Email delivery', 'SENT',
      'report_id=${result['report_id'] ?? 'unknown'}; provider=Resend');
    AppLog.add('ОТЧЁТ · ОТПРАВЛЕН',
      'report_id=${result['report_id'] ?? 'unknown'}; provider=Resend');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Диагностический отчёт отправлен на почту Booking Home.')),
      );
    }
  } catch (error) {
    AppLog.setIntegration('Email delivery', 'ERROR', error.toString());
    AppLog.add('ОТЧЁТ · ОШИБКА ОТПРАВКИ', error.toString());
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось отправить отчёт: ${error.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(isTv: size.width >= 850, size: size);
    final bookingAttempts = AppLog.events.where((e) => e.contains('БРОНИРОВАНИЕ · ПОПЫТКА')).length;
    final bookings = AppLog.events.where((e) => e.contains('БРОНИРОВАНИЕ · УСПЕХ')).length;
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      const Text('Операционные сводки Booking Home', style: TextStyle(color: muted)),
      const SizedBox(height: 18),
      InfoPanel('Бронирования', 'Успешно отправлено: $bookings · попыток в журнале: $bookingAttempts. Это локальная диагностическая статистика текущего устройства.'),
      const InfoPanel('Доход', 'Реальные платежи не подключены. Суммы тестовых заявок не считаются фактической выручкой.'),
      InfoPanel('Состояние сервисов', 'Погода: ${AppLog.integrations['Weather API'] ?? '—'} · Мониторинг рынка: ${AppLog.integrations['Hotel price monitoring'] ?? '—'}'),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: () async {
          try {
            await Clipboard.setData(ClipboardData(text: report));
            AppLog.add('Экспорт отчёта · УСПЕХ', 'Операционный отчёт скопирован в буфер обмена');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Отчёт скопирован в буфер обмена')),
              );
            }
          } catch (e) {
            AppLog.add('Экспорт отчёта · ОШИБКА', e.toString());
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Не удалось скопировать отчёт: $e')),
              );
            }
          }
        },
        icon: const Icon(Icons.copy),
        label: const Text('Скопировать отчёт'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => _sendDiagnosticReport(context, isTv: size.width >= 850, size: size),
        icon: const Icon(Icons.email_outlined),
        label: const Text('Автоматически отправить отчёт на почту'),
      ),
      OutlinedButton.icon(
        onPressed: () {
          AppLog.add('Открыт отчёт', 'Раздел отчётов');
          final events = AppLog.events;
          final attempts = events.where((e) => e.contains('БРОНИРОВАНИЕ · ПОПЫТКА')).length;
          final successes = events.where((e) => e.contains('БРОНИРОВАНИЕ · УСПЕХ')).length;
          final failures = events.where((e) => e.contains('БРОНИРОВАНИЕ · НЕ УДАЛОСЬ')).length;
          final backendErrors = events.where((e) => e.contains('BACKEND · ОШИБКА') || e.contains('BACKEND · СЕТЕВАЯ ОШИБКА')).length;
          final validationErrors = events.where((e) => e.contains('ВАЛИДАЦИЯ · ОШИБКА')).length;
          final serviceSelections = events.where((e) => e.contains('ВЫБОР УСЛУГИ')).length;
          final summary = [
            'Событий в локальном журнале: ${events.length}',
            'Попытки бронирования: $attempts',
            'Успешно отправлено: $successes',
            'Ошибки бронирования: $failures',
            'Ошибки backend / сети: $backendErrors',
            'Ошибки проверки данных: $validationErrors',
            'Выборы дополнительных услуг: $serviceSelections',
            '',
            'Состояние интеграций:',
            ...AppLog.integrations.entries.map((e) => '${e.key}: ${e.value}'),
            '',
            'Платежи: демонстрационный режим, реальные платежи не подключены.',
            'Это локальная техническая сводка, а не финансовый отчёт.',
          ].join('\n');
          showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor: panel,
              title: const Text('Сводка Booking Home'),
              content: SingleChildScrollView(child: SelectableText(summary)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть')),
              ],
            ),
          );
        },
        icon: const Icon(Icons.analytics_outlined),
        label: const Text('Открыть сводку'),
      ),
      const SizedBox(height: 10),
      const Text('Отчёт формируется из локального журнала устройства. Для финансовых и гостиничных отчётов потребуется серверная база и реальные источники данных.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
    ]));
  }
}

class MarketMonitorPage extends StatelessWidget {
  const MarketMonitorPage({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: const [MarketAgentDashboard()],
    ),
  );
}

class BookingListPage extends StatelessWidget {
  final List<String> items;
  const BookingListPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    if (items.isEmpty) const Text('Тестовые бронирования появятся здесь после оформления.', style: TextStyle(color: muted))
    else ...items.map((e) => InfoPanel('Бронирование DEMO', e)),
  ]));
}
class ProfilePage extends StatefulWidget {
  final bool isTv;
  const ProfilePage({super.key, required this.isTv});
  @override State<ProfilePage> createState() => _ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage> {
  Map<String,dynamic>? _profile;
  Map<String,dynamic>? _user;
  bool _loading = true;
  bool _signingOut = false;
  String? _error;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (!BookingBackend.instance.configured) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Сервер Booking Home не подключён. Сейчас доступен только просмотр четырёх демо-квартир; личный кабинет требует серверной авторизации.';
      });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final values = await Future.wait([
        BookingBackend.instance.profile(),
        BookingBackend.instance.authUser(),
      ]);
      if (mounted) setState(() {
        _profile = Map<String,dynamic>.from(values[0] as Map);
        _user = Map<String,dynamic>.from(values[1] as Map);
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Не удалось загрузить профиль: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await BookingBackend.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => StartupGate(isTv: widget.isTv)),
        (route) => false,
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось завершить сеанс: $error')),
      );
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }
  @override Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Профиль', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const Text('Данные текущего аккаунта Booking Home', style: TextStyle(color: muted)),
    const SizedBox(height: 16),
    if (_loading) const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator(color: accent))),
    if (_error != null) InfoPanel('Профиль недоступен', _error!),
    if (_profile != null && _user != null) ...[
      InfoPanel('Имя', (_profile!['display_name'] ?? 'Не указано').toString()),
      InfoPanel('Электронная почта', (_user!['email'] ?? 'Не указана').toString()),
      InfoPanel('Телефон', (_profile!['phone'] ?? 'Не указан').toString()),
      InfoPanel('Тип аккаунта', _profile!['role'] == 'owner' ? 'Владелец апартаментов' : _profile!['role'] == 'admin' ? 'Администратор' : 'Гость'),
      if (_profile!['role'] == 'guest') InfoPanel('Категория гостя', _profile!['guest_category'] == 'vip' ? 'VIP' : 'Regular'),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh), label: const Text('Обновить данные'),
      ),
    ],
    if (BookingBackend.instance.signedIn) ...[
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _signingOut ? null : _signOut,
        icon: _signingOut ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.logout),
        label: const Text('Выйти из аккаунта'),
        style: FilledButton.styleFrom(backgroundColor: terracotta, foregroundColor: Colors.white),
      ),
    ],
    const SizedBox(height: 12),
    const Text('Отчёты, диагностика и журнал действий доступны в отдельных разделах нижней навигации.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
  ]));
}


class AppLog {
  static const _storageKey = 'booking_home_diagnostic_events_v2';
  static const maxEvents = 1000;
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static String sessionId = '';
  static final Map<String, String> integrations = {
    'Weather API': 'YANDEX WEATHER PRIMARY · OPEN-METEO FALLBACK',
    'Hotel price monitoring': 'PUBLIC COMPETITOR SOURCES · LIVE DATA NOT VERIFIED',
    'Booking backend': 'DEMO / LOCAL',
    'Payments': 'PAYME CHECKOUT CODE PRESENT · LIVE CREDENTIALS UNVERIFIED',
    'Grocery pricing': 'OPTOGO MANUAL OWNER CHECK · API NOT CONNECTED',
    'Push notifications': 'IN-APP REMINDERS · PUSH NOT CONNECTED',
    'Email delivery': 'SERVER DELIVERY · NOT CONFIGURED',
    'Identity / E-mehmon': 'NOT CONNECTED',
  };
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      events.addAll(prefs.getStringList(_storageKey) ?? prefs.getStringList('booking_home_diagnostic_events_v1') ?? const []);
    } catch (e) {
      events.insert(0, '${DateTime.now().toIso8601String()} | STORAGE ERROR | Не удалось восстановить журнал');
    }
  }
  static void startSession() {
    sessionId = DateTime.now().microsecondsSinceEpoch.toString();
    add('СЕАНС · НАЧАЛО', 'session=$sessionId; app=Booking Home; version=0.1.0+1; role=${isOwnerBuild ? 'owner' : 'guest'}');
  }
  static String safe(String value) {
    var v = value.replaceAll(RegExp(r'(authorization|apikey|access_token|refresh_token|password|passwd|token)(\s*[:=]\s*)[^,;\s]+', caseSensitive: false), r'$1$2[REDACTED]');
    v = v.replaceAll(RegExp(r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}', caseSensitive: false), '[EMAIL]');
    v = v.replaceAll(RegExp(r'\+?\d[\d ()-]{7,}\d'), '[PHONE]');
    if (v.length > 500) v = '${v.substring(0,500)}…';
    return v;
  }
  static void setIntegration(String name, String status, [String details = '']) {
    integrations[name] = status;
    add('INTEGRATION STATUS', '$name = $status ${details.isEmpty ? '' : '| ${safe(details)}'}');
  }
  static Timer? _persistTimer;
  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, events.take(maxEvents).toList());
    } catch (_) {}
  }
  static void schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 300), () {
      _persistTimer = null;
      unawaited(_persist());
    });
  }
  static Future<void> flush() async {
    _persistTimer?.cancel();
    _persistTimer = null;
    await _persist();
  }
  static void add(String action, String details) {
    final now = DateTime.now().toIso8601String();
    events.insert(0, '$now | $action | ${safe(details)}');
    if (events.length > maxEvents) events.removeRange(maxEvents, events.length);
    schedulePersist();
  }
  static String report({required bool isTv, required Size size}) {
    final b = StringBuffer()
      ..writeln('BOOKING HOME DIAGNOSTIC REPORT')
      ..writeln('Session: $sessionId')
      ..writeln('App version: 0.1.0+1')
      ..writeln('Build role: ${isOwnerBuild ? 'OWNER' : 'GUEST'}')
      ..writeln('Device mode: ${isTv ? 'Android TV / D-pad' : size.shortestSide >= 600 ? 'Tablet / adaptive touch' : 'Phone / touch'}')
      ..writeln('Screen: ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}')
      ..writeln('Platform: Android / Flutter')
      ..writeln('Device details: $deviceInfo')
      ..writeln('Integration health:');
    for (final entry in integrations.entries) { b.writeln(' - ${entry.key}: ${entry.value}'); }
    b
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Persisted events: ${events.length} / $maxEvents')
      ..writeln('--- EVENT LOG (oldest to newest) ---');
    for (final e in events.reversed) { b.writeln(e); }
    return b.toString();
  }
}

class BookingDiagnosticsObserver extends NavigatorObserver {
  void _record(String action, Route<dynamic>? route) {
    final name = route?.settings.name ?? route?.runtimeType.toString() ?? 'unknown';
    AppLog.add(action, 'route=$name');
  }
  @override void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute); _record('ЭКРАН · ОТКРЫТ', route);
  }
  @override void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute); _record('ЭКРАН · ЗАКРЫТ / НАЗАД', route);
  }
  @override void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute); _record('ЭКРАН · ЗАМЕНЁН', newRoute);
  }
}
class GlobalDiagnosticsInput extends StatefulWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});
  @override State<GlobalDiagnosticsInput> createState() => _GlobalDiagnosticsInputState();
}
class _GlobalDiagnosticsInputState extends State<GlobalDiagnosticsInput> with WidgetsBindingObserver {
  FocusNode? _lastPrimaryFocus;
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_onFocusChanged);
  }
  @override void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    WidgetsBinding.instance.removeObserver(this);
    AppLog.add('СЕАНС · ЗАВЕРШЕНИЕ', 'session=${AppLog.sessionId}');
    unawaited(AppLog.flush());
    super.dispose();
  }
  void _onFocusChanged() {
    final current = FocusManager.instance.primaryFocus;
    if (identical(current, _lastPrimaryFocus)) return;
    _lastPrimaryFocus = current;
    final target = current?.context?.widget;
    AppLog.add('ФОКУС · ИЗМЕНЕНИЕ',
      'widget=${target?.runtimeType ?? 'none'}; label=${current?.debugLabel ?? ''}; hasFocus=${current?.hasFocus ?? false}');
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    AppLog.add('ЖИЗНЕННЫЙ ЦИКЛ', 'Приложение: ${state.name}');
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) unawaited(AppLog.flush());
  }
  @override Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, event) {
      if (event is KeyDownEvent) {
        final key = event.logicalKey;
        const controlKeys = <LogicalKeyboardKey>[
          LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter,
          LogicalKeyboardKey.escape, LogicalKeyboardKey.backspace,
          LogicalKeyboardKey.tab,
        ];
        // Never record character keys: text fields may contain passwords or personal data.
        if (controlKeys.contains(key)) {
          AppLog.add(
            'ВВОД · КЛАВИАТУРА / ПУЛЬТ',
            'controlKey=${key.keyLabel}; physicalHid=${event.physicalKey.usbHidUsage}',
          );
        }
      }
      return KeyEventResult.ignored;
    },
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => AppLog.add('ВВОД · СЕНСОР · НАЖАТИЕ',
        'kind=${event.kind.name}; x=${event.position.dx.toStringAsFixed(0)}; y=${event.position.dy.toStringAsFixed(0)}; buttons=${event.buttons}'),
      onPointerUp: (event) => AppLog.add('ВВОД · СЕНСОР · ОТПУСКАНИЕ',
        'kind=${event.kind.name}; x=${event.position.dx.toStringAsFixed(0)}; y=${event.position.dy.toStringAsFixed(0)}'),
      onPointerCancel: (event) => AppLog.add('ВВОД · СЕНСОР · ОТМЕНА',
        'kind=${event.kind.name}; x=${event.position.dx.toStringAsFixed(0)}; y=${event.position.dy.toStringAsFixed(0)}'),
      child: widget.child,
    ),
  );
}

class DiagnosticsPage extends StatefulWidget {
  final bool isTv;
  const DiagnosticsPage({super.key, required this.isTv});
  @override State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}
class _DiagnosticsPageState extends State<DiagnosticsPage> {
  bool _sending = false;
  Future<void> _sendOnce() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final size = MediaQuery.sizeOf(context);
      await _sendDiagnosticReport(context, isTv: widget.isTv, size: size);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final isTv = widget.isTv;
    final size = MediaQuery.sizeOf(context);
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты и диагностика', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      const Text('Технический журнал Booking Home', style: TextStyle(color: muted)),
      const SizedBox(height: 16),
      InfoPanel('Устройство', '${isTv ? 'Android TV / управление пультом' : size.shortestSide >= 600 ? 'Планшет / адаптивный сенсорный режим' : 'Телефон / сенсорный режим'}'),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Проверка дизайна', 'В журнал попадают Flutter-ошибки интерфейса, включая overflow и ошибки рендеринга. Визуальную кривизну шрифтов и отступов нужно дополнительно проверять на экране каждого типа устройства.'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () async {
          final report = AppLog.report(isTv: isTv, size: size);
          try {
            await Clipboard.setData(ClipboardData(text: report));
            AppLog.add('Экспорт отчёта · УСПЕХ', 'Диагностический отчёт скопирован в буфер обмена');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.')),
              );
            }
          } catch (e) {
            AppLog.add('Экспорт отчёта · ОШИБКА', e.toString());
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Не удалось скопировать отчёт: $e')),
              );
            }
          }
        },
        icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт'),
        style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: bg, padding: const EdgeInsets.all(15)),
      ),
      const SizedBox(height: 9),
      SwitchListTile.adaptive(
        value: _sending,
        onChanged: _sending ? null : (enabled) { if (enabled) _sendOnce(); },
        secondary: Icon(_sending ? Icons.sync : Icons.email_outlined, color: _sending ? accent : muted),
        title: const Text('Отправить отчёт на почту'),
        subtitle: Text(_sending ? 'Отправка через защищённый сервер…' : 'Однократная отправка текущего диагностического отчёта'),
        activeColor: accent,
        contentPadding: EdgeInsets.zero,
      ),
      const SizedBox(height: 12),
      const Text('Отчёт отправляется через защищённый серверный сервис. Статус доставки фиксируется в журнале; если серверная почта не настроена, приложение покажет причину ошибки.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiagnosticJournalPage())),
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Посмотреть полный отчёт'),
      ),
    ]));
  }
}


class DiagnosticJournalPage extends StatefulWidget {
  const DiagnosticJournalPage({super.key});
  @override State<DiagnosticJournalPage> createState() => _DiagnosticJournalPageState();
}
class _DiagnosticJournalPageState extends State<DiagnosticJournalPage> {
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(title: const Text('Полный журнал отчёта'), actions: [
      IconButton(tooltip: 'Обновить', onPressed: () => setState(() {}), icon: const Icon(Icons.refresh)),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18,8,18,12), child: Row(children: [
        Expanded(child: Text('Событий: ${AppLog.events.length} / ${AppLog.maxEvents}', style: const TextStyle(color: muted))),
        TextButton.icon(onPressed: () async {
          final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
            backgroundColor: panel, title: const Text('Очистить журнал?'),
            content: const Text('События будут удалены с этого устройства.'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Отмена')),
              FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Очистить'))],
          ));
          if (ok == true) { AppLog.events.clear(); AppLog.add('ЖУРНАЛ ОЧИЩЕН','Пользователь очистил локальный журнал'); if(mounted)setState((){}); }
        }, icon: const Icon(Icons.delete_outline), label: const Text('Очистить')),
      ])),
      Expanded(child: AppLog.events.isEmpty
        ? const Center(child: Text('Событий пока нет.', style: TextStyle(color: muted)))
        : ListView.separated(padding: const EdgeInsets.fromLTRB(18,0,18,24), itemCount: AppLog.events.length,
            separatorBuilder: (_,__) => const Divider(color: Colors.white10),
            itemBuilder: (_,i) => SelectableText(AppLog.events[i], style: const TextStyle(color: muted,fontSize:11,height:1.45)))),
    ]),
  );
}