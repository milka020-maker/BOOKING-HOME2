import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'backend/booking_backend.dart';

const appRole = String.fromEnvironment('APP_ROLE', defaultValue: 'guest');
const bool isOwnerBuild = appRole == 'owner';

const diagnosticsEmail = 'amiran.khalilov@yandex.com';
const weatherForecastDays = 7;

String ownerReservationStatusLabel(Object? status) => switch (status?.toString()) {
  'confirmed' => 'Подтверждено',
  'preparing' => 'Подготовка',
  'ready_for_arrival' => 'Готово к заезду',
  'checked_in' => 'Гость заселён',
  'checked_out' => 'Гость выехал',
  'cancelled' => 'Отменено',
  'declined' => 'Отклонено',
  _ => status?.toString() ?? 'Статус не указан',
};

String ownerGroceryOrderStatusLabel(Object? status) => switch (status?.toString()) {
  'requested' => 'К исполнению',
  'quoted' => 'Расчёт подготовлен',
  'accepted' => 'Принято',
  'declined' => 'Отклонено',
  'cancelled' => 'Отменено',
  'expired' => 'Истёк срок',
  _ => 'Статус не указан',
};

String ownerReservationEventLabel(Object? eventType) => switch (eventType?.toString()) {
  'reservation_requested' => 'Создано бронирование',
  'payment_confirmed' => 'Оплата подтверждена',
  'owner_status_changed' => 'Статус бронирования обновлён',
  'services_selected' => 'Выбраны дополнительные услуги',
  'grocery_order_requested' => 'Добавлен заказ продуктов',
  'shopping_estimate_applied' => 'Рассчитана стоимость продуктов',
  'grocery_quote_created' => 'Создан расчёт продуктов',
  'grocery_quote_accepted' => 'Расчёт продуктов принят',
  'grocery_quote_rejected' => 'Расчёт продуктов отклонён',
  _ => eventType?.toString() ?? 'Событие',
};

String ownerPaymentStatusLabel(Object? status) => switch (status?.toString()) {
  'paid' => 'Оплачено',
  'pending' => 'Ожидает оплату',
  'failed' => 'Ошибка оплаты',
  'refunded' => 'Возврат',
  'not_required' => 'Не требуется',
  _ => 'Не оплачено',
};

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
  if (BookingBackend.isInitialized && BookingBackend.currentUser != null) {
    try {
      final emailId = await BookingBackend.sendDiagnosticReport(report);
      AppLog.add('DIAGNOSTIC EMAIL ACCEPTED', 'Email provider accepted report for $diagnosticsEmail · id=${emailId ?? 'not returned'}');
      return true;
    } catch (e) {
      if (!isOwnerBuild) rethrow;
      AppLog.add('DIAGNOSTIC AUTOMATIC EMAIL FAILED', '$e · falling back to the iOS share sheet');
    }
  }
  await openDiagnosticEmail('[BOOKING HOME] Diagnostic report', report);
  AppLog.add('DIAGNOSTIC REPORT SHARED MANUALLY', 'System share sheet opened; automatic email delivery was not performed.');
  return false;
}

const bg = Color(0xCC0B1020), panel = Color(0x99232D40), muted = Color(0xFFB8C4D4);
const guestAccent = Color(0xFF3478F6);
const ownerAppleGreen = guestAccent;
const appAccent = isOwnerBuild ? ownerAppleGreen : guestAccent;
const ownerOptoYellow = Color(0xFFFFC400);
const terracotta = Color(0xFFF07862);


/// Keeps the previous page stationary during the interactive iOS back swipe.
/// The active page remains swipe-dismissible without the default page parallax.
class BookingPageRoute<T> extends CupertinoPageRoute<T> {
  BookingPageRoute({
    required super.builder,
    super.fullscreenDialog,
  });

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Every pushed page must paint an opaque surface. The app shell uses
    // transparent scaffolds to show its approved photographic backgrounds;
    // without this route-level surface, the previous page bleeds through the
    // incoming page during an interactive iOS back swipe.
    final routeSurface = ColoredBox(
      color: fullscreenDialog ? Colors.black : const Color(0xFF252A32),
      child: child,
    );
    // Keep Flutter's standard Cupertino transition implementation: it owns
    // the private edge-swipe gesture detector. A custom transition bypasses
    // that detector and breaks interactive back navigation.
    return super.buildTransitions(
      context,
      animation,
      kAlwaysDismissedAnimation,
      routeSurface,
    );
  }
}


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
  unawaited(AppLog.sendAutomaticReportIfDue());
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
    await showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (context, selected, _) => CupertinoAlertDialog(
          title: const Text('Тема оформления'),
          content: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _AppearanceOption(label: 'Тёмная', value: ThemeMode.dark, selected: selected,
                onSelect: () async { await set(ThemeMode.dark); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
              _AppearanceOption(label: 'Светлая', value: ThemeMode.light, selected: selected,
                onSelect: () async { await set(ThemeMode.light); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
              _AppearanceOption(label: 'Как на устройстве', value: ThemeMode.system, selected: selected,
                onSelect: () async { await set(ThemeMode.system); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
            ]),
          ),
          actions: [CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Готово'),
          )],
        ),
      ),
    );
  }
}

class _CupertinoChoiceField extends StatelessWidget {
  final String title;
  final String value;
  final List<String> choices;
  final ValueChanged<String> onChanged;

  const _CupertinoChoiceField({
    required this.title,
    required this.value,
    required this.choices,
    required this.onChanged,
  });

  Future<void> _showChoices(BuildContext context) async {
    final selected = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        actions: choices.map((choice) => CupertinoActionSheetAction(
          isDefaultAction: choice == value,
          onPressed: () => Navigator.of(context).pop(choice),
          child: Text(choice),
        )).toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
      ),
    );
    if (selected != null && selected != value) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    minimumSize: const Size(0, 44),
    onPressed: () => _showChoices(context),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontFamily: null, fontSize: 10,
          color: CupertinoColors.secondaryLabel.resolveFrom(context))),
        const SizedBox(height: 3),
        Text(value, style: TextStyle(fontFamily: null, fontSize: 13,
          fontWeight: FontWeight.w600, color: CupertinoColors.label.resolveFrom(context))),
      ])),
      Icon(CupertinoIcons.chevron_down, size: 15,
        color: CupertinoColors.secondaryLabel.resolveFrom(context)),
    ]),
  );
}

class _AppearanceOption extends StatelessWidget {
  final String label;
  final ThemeMode value;
  final ThemeMode selected;
  final VoidCallback onSelect;
  const _AppearanceOption({required this.label, required this.value, required this.selected, required this.onSelect});
  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
    minimumSize: const Size(0, 44),
    onPressed: onSelect,
    child: Row(children: [
      Expanded(child: Text(label, textAlign: TextAlign.left,
        style: TextStyle(color: CupertinoColors.label.resolveFrom(context), fontSize: 15))),
      Icon(value == selected ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.circle,
        size: 20, color: value == selected ? appAccent : CupertinoColors.secondaryLabel.resolveFrom(context)),
    ]),
  );
}

class BookingApp extends StatelessWidget {
  const BookingApp({super.key});

  Brightness _resolvedBrightness(ThemeMode mode) => switch (mode) {
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system => WidgetsBinding.instance.platformDispatcher.platformBrightness,
  };
  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final accent = appAccent;
    final base = ThemeData(
      brightness: brightness,
      platform: TargetPlatform.iOS,
      fontFamily: null,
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
      scaffoldBackgroundColor: dark ? Colors.transparent : const Color(0xFFF3F5F8),
      cardColor: dark ? const Color(0x70202D40) : Colors.white.withValues(alpha: .78),
      dividerColor: dark ? Colors.white.withValues(alpha: .16) : const Color(0xFFDCE2EA),
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: brightness),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: dark ? Colors.white.withValues(alpha: .12) : const Color(0xFFE5EAF1),
        circularTrackColor: dark ? Colors.white.withValues(alpha: .12) : const Color(0xFFE5EAF1),
        linearMinHeight: 2.5,
      ),
      focusColor: accent.withValues(alpha: .18),
      useMaterial3: true,
      cardTheme: CardThemeData(
        color: dark ? const Color(0x70232D40) : Colors.white.withValues(alpha: .82),
        elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: dark ? Colors.white.withValues(alpha: .10) : Colors.white.withValues(alpha: .82))),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: accent, foregroundColor: Colors.white, elevation: 0,
        shadowColor: Colors.transparent, splashFactory: NoSplash.splashFactory,
        padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 14),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: null, fontWeight: FontWeight.w800, fontSize: 13),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: dark ? Colors.white : const Color(0xFF182230),
        backgroundColor: dark ? const Color(0x443D5069) : Colors.white.withValues(alpha: .58),
        side: BorderSide(color: dark ? Colors.white.withValues(alpha: .16) : Colors.white.withValues(alpha: .72)),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
        textStyle: const TextStyle(fontFamily: null, fontSize: 12, fontWeight: FontWeight.w600),
      )),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
        foregroundColor: accent, splashFactory: NoSplash.splashFactory,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: null, fontSize: 12, fontWeight: FontWeight.w600),
      )),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(
        foregroundColor: dark ? Colors.white : const Color(0xFF182230),
        backgroundColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      )),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: true,
        dragHandleColor: dark ? Colors.white38 : Colors.black26,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: dark ? const Color(0xD92A3A50) : const Color(0xE8202A3A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        contentTextStyle: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 12),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? bg.withValues(alpha: .62) : const Color(0xBFF8FAFC),
        foregroundColor: dark ? Colors.white : const Color(0xFF182230),
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(fontFamily: null, fontSize: 17,
          fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF182230)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xE82A394E) : const Color(0xF2FFFFFF),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: dark ? Colors.white.withValues(alpha: .16) : Colors.white.withValues(alpha: .88))),
        titleTextStyle: TextStyle(fontFamily: null, fontSize: 19,
          fontWeight: FontWeight.w800, color: dark ? Colors.white : const Color(0xFF182230)),
        contentTextStyle: TextStyle(fontFamily: null, fontSize: 13, height: 1.4,
          color: dark ? const Color(0xFFD5DCE8) : const Color(0xFF475467)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: .25),
        selectionHandleColor: accent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0x5533445B) : const Color(0xBFE8EDF4),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        labelStyle: TextStyle(fontFamily: null, fontSize: 12,
          color: dark ? muted : const Color(0xFF667085)),
        floatingLabelStyle: TextStyle(fontFamily: null, fontSize: 11,
          fontWeight: FontWeight.w600, color: accent),
        hintStyle: TextStyle(fontFamily: null, fontSize: 12,
          color: dark ? Colors.white54 : const Color(0xFF98A2B3)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: dark ? Colors.white.withValues(alpha: .12) : const Color(0xFFD8E0EA))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: dark ? Colors.white.withValues(alpha: .10) : const Color(0xFFD8E0EA))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accent.withValues(alpha: .82), width: 1.2)),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: dark ? bg : const Color(0xFFF3F5F8),
        indicatorColor: dark ? const Color(0xFF29374A) : const Color(0xFFDCE8F8),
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
      navigatorObservers: [CNTabBarRouteObserver()],
      builder: (context, child) => CupertinoTheme(
        data: CupertinoThemeData(
          primaryColor: appAccent,
          brightness: _resolvedBrightness(mode),
          scaffoldBackgroundColor: _resolvedBrightness(mode) == Brightness.light
              ? const Color(0xFFF3F5F8) : bg,
          barBackgroundColor: _resolvedBrightness(mode) == Brightness.light
              ? const Color(0xF8FFFFFF) : const Color(0xE6162232),
          textTheme: CupertinoTextThemeData(
            primaryColor: appAccent,
            textStyle: TextStyle(fontFamily: null,
              color: _resolvedBrightness(mode) == Brightness.light ? const Color(0xFF182230) : Colors.white),
            navTitleTextStyle: const TextStyle(fontFamily: null,
              fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        child: GlobalDiagnosticsInput(
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0xFF252A32)),
            child ?? const SizedBox.shrink(),
          ]),
        ),
      ),
      home: const HomePage(),
    ),
  );
}


/// Shared translucent surface for interactive and information layers.
/// Keeps the content readable while allowing the page artwork to show through.
/// Central native Liquid Glass surface system.
/// iOS 26+ uses Apple's SwiftUI glass effect through cupertino_native_better.
/// No Flutter blur filters, fake refraction gradients or painted glass borders.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final double blur;
  final Color? tint;
  final bool highlight;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.radius = 20,
    this.blur = 18,
    this.tint,
    this.highlight = true,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isOwnerBuild ? ownerAppleGreen : guestAccent;
    return Padding(
      padding: margin,
      child: LiquidGlassContainer(
        config: LiquidGlassConfig(
          effect: CNGlassEffect.regular,
          shape: CNGlassEffectShape.rect,
          cornerRadius: radius,
          tint: tint ?? accent.withValues(alpha: .10),
          interactive: true,
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}


/// Native Liquid Glass backing for compact secondary actions.
/// The original button remains responsible for its label, accessibility,
/// enabled state and callback; this wrapper only supplies the glass material.
class LiquidGlassActionSurface extends StatelessWidget {
  final Widget child;
  const LiquidGlassActionSurface({super.key, required this.child});

  @override
  Widget build(BuildContext context) => LiquidGlassSurface(
    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
    radius: 20,
    blur: 16,
    child: child,
  );
}

/// Native glass card wrapper. Keeps the caller's layout, radius and content
/// decoration while delegating the material itself to Apple's glass renderer.
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxDecoration decoration;
  final double? width;
  final double? height;
  const LiquidGlassCard({super.key, this.padding, this.margin, this.width, this.height, required this.decoration, required this.child});

  @override
  Widget build(BuildContext context) {
    final radius = decoration.borderRadius is BorderRadius
        ? decoration.borderRadius as BorderRadius
        : BorderRadius.circular(16);
    final radiusValue = radius.topLeft.x;
    final accent = isOwnerBuild ? ownerAppleGreen : guestAccent;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: LiquidGlassContainer(
        config: LiquidGlassConfig(
          effect: CNGlassEffect.regular,
          shape: CNGlassEffectShape.rect,
          cornerRadius: radiusValue,
          tint: accent.withValues(alpha: .08),
          interactive: true,
        ),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: decoration.copyWith(
            color: decoration.color?.withValues(alpha: .10),
            border: null,
            boxShadow: const [],
            gradient: null,
          ),
          child: child,
        ),
      ),
    );
  }
}


/// Consistent Owner card treatment matching the Guest glass surface system.
/// Keeps each screen's content and callbacks intact while normalizing the
/// card radius, translucent material and border treatment.
class OwnerGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxDecoration decoration;
  final double? width;
  final double? height;

  const OwnerGlassCard({
    super.key,
    this.padding,
    this.margin,
    this.width,
    this.height,
    required this.decoration,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final sourceColor = decoration.color ?? panel;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: LiquidGlassContainer(
        config: LiquidGlassConfig(
          effect: CNGlassEffect.regular,
          shape: CNGlassEffectShape.rect,
          cornerRadius: 20,
          tint: guestAccent.withValues(alpha: .09),
          interactive: true,
        ),
        child: Container(
          width: width,
          height: height,
          padding: padding ?? const EdgeInsets.all(16),
          decoration: decoration.copyWith(
            color: sourceColor.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(20),
            border: null,
            boxShadow: const [],
            gradient: null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Reusable native Liquid Glass action control for page toolbars and inline actions.
class LiquidGlassIconButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget icon;
  final String? tooltip;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry padding;
  final VisualDensity? visualDensity;
  final Color? glassTint;

  const LiquidGlassIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.constraints,
    this.padding = const EdgeInsets.all(8),
    this.visualDensity,
    this.glassTint,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isOwnerBuild ? ownerAppleGreen : guestAccent;
    return LiquidGlassContainer(
      config: LiquidGlassConfig(
        effect: CNGlassEffect.regular,
        shape: CNGlassEffectShape.capsule,
        tint: glassTint ?? accent.withValues(alpha: .12),
        interactive: onPressed != null,
      ),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        constraints: constraints,
        padding: padding,
        visualDensity: visualDensity,
        icon: icon,
      ),
    );
  }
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
  'pool' => CupertinoIcons.drop,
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

String _shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

const stays = [
  Stay('Апартаменты Registan', 'Бухара · ул. Регистан', 500000, '\u002450', '4.9 · 124 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-1-main.JPG'),
  Stay('Апартаменты Ark', 'Бухара · Старый город', 600000, '\u002460', '4.8 · 96 отзывов', Color(0xFF253B5D), 'assets/apartments/apartment-2-main.JPG'),
  Stay('Апартаменты Lyabi House', 'Бухара · Ляби-Хауз', 450000, '\u002445', '4.7 · 82 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-3-main.JPG'),
  Stay('Апартаменты Mirzo Ulugbek', 'Бухара · Центр', 550000, '\u002455', '4.9 · 101 отзыв', Color(0xFF253B5D), 'assets/apartments/apartment-4-main.JPG'),
];

class _ReferenceGlassBottomNav extends StatelessWidget {
  final bool owner;
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _ReferenceGlassBottomNav({required this.owner, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final items = owner
        ? [
            ('Главная', 'house.fill'),
            ('Брони', 'calendar'),
            ('Сервисы', 'shippingbox.fill'),
            ('Отчёты', 'chart.bar.fill'),
            ('Профиль', 'person.crop.circle'),
          ]
        : [
            ('Поиск', 'magnifyingglass'),
            ('Брони', 'calendar'),
            ('Погода', 'cloud.sun'),
            ('Профиль', 'person.crop.circle'),
          ];

    return CNTabBar(
      items: [
        for (final item in items)
          CNTabBarItem(label: item.$1, icon: CNSymbol(item.$2, size: 20)),
      ],
      iconSize: 20,
      tint: owner ? ownerAppleGreen : guestAccent,
      backgroundColor: owner ? null : Colors.transparent,
      currentIndex: currentIndex,
      onTap: onTap,
    );
  }
}
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final bool owner = isOwnerBuild;
  int tab = 0;
  final List<Widget?> _guestPageCache = List<Widget?>.filled(5, null);
  final reservations = <String>[];
  List<Stay> _stays = stays;
  bool _catalogLoading = false;
  bool _showWelcome = !isOwnerBuild;
  bool _backgroundsPreloaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_backgroundsPreloaded) return;
    _backgroundsPreloaded = true;
    if (owner) {
      unawaited(precacheImage(const AssetImage('assets/branding/owner-background/owner-background.PNG'), context));
    } else {
      unawaited(precacheImage(const AssetImage('Fon-Foto-test/Fon-Foto-test.PNG'), context));
      unawaited(precacheImage(const AssetImage('assets/backgrounds/weather-background.jpg'), context));
      unawaited(precacheImage(const AssetImage('assets/backgrounds/Welcom_gost.JPG'), context));
    }
  }

  @override
  void initState() {
    super.initState();
    _loadLiveCatalogue();
    _loadLocalReservations();
  }

  Future<void> _loadLocalReservations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('booking_home_guest_reservations_v1') ?? const <String>[];
      if (!mounted) return;
      setState(() {
        reservations
          ..clear()
          ..addAll(saved);
      });
    } catch (e) {
      AppLog.add('Ошибка загрузки локальных бронирований', e.toString());
    }
  }

  Future<void> _addLocalReservation(String value) async {
    setState(() => reservations.insert(0, value));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('booking_home_guest_reservations_v1', reservations.take(100).toList());
    } catch (e) {
      AppLog.add('Ошибка сохранения локального бронирования', e.toString());
    }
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
    if (!owner && tab == 0) {
      // Refresh the stateless home view with the latest catalogue/loading state.
      _guestPageCache[0] = GuestPage(
        wide: wide,
        items: _stays,
        loading: _catalogLoading,
        onBook: book,
        onQuickBook: quickBook,
        onWeatherTap: () {
          AppLog.userAction('Главная погода', 'Открыт прогноз погоды в Бухаре');
          setState(() => tab = 2);
        },
      );
    } else if (!owner && _guestPageCache[tab] == null) {
      _guestPageCache[tab] = switch (tab) {
        1 => BookingListPage(items: reservations),
        2 => const WeatherPage(),
        3 => const ProfilePage(),
        _ => const ReportsPage(),
      };
    }
    final pages = owner
        ? <Widget>[
            const OwnerPage(),
            const OwnerReservationsPage(),
            const OwnerServicesPage(),
            const DiagnosticsPage(),
            const ProfilePage(),
          ]
        : const <Widget>[];
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Scaffold(
        extendBody: true,
        body: Container(
          decoration: owner
              ? tab == 0
                  ? const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/branding/owner-background/owner-background.PNG'),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(Color(0x55080D16), BlendMode.darken),
                      ),
                    )
                  : const BoxDecoration(color: Color(0xFF252A32))
              : tab == 0
                  ? const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('Fon-Foto-test/Fon-Foto-test.PNG'),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(Color(0x55080D16), BlendMode.darken),
                      ),
                    )
                  : tab == 2
                      ? const BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage('assets/backgrounds/weather-background.jpg'),
                            fit: BoxFit.cover,
                            colorFilter: ColorFilter.mode(Color(0x66080D16), BlendMode.darken),
                          ),
                        )
                      : const BoxDecoration(color: Color(0xFF252A32)),
          child: SafeArea(
            child: Row(
              children: [
                if (wide)
                  LiquidGlassContainer(
                    config: const LiquidGlassConfig(
                      effect: CNGlassEffect.regular,
                      shape: CNGlassEffectShape.rect,
                      cornerRadius: 22,
                      interactive: true,
                    ),
                    child: Container(
                      width: 92,
                      decoration: const BoxDecoration(color: Color(0x160D1625)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (index) {
                          const guestIcons = [
                            CupertinoIcons.search,
                            CupertinoIcons.calendar,
                            CupertinoIcons.cloud_sun,
                            CupertinoIcons.person,
                            CupertinoIcons.doc_text,
                          ];
                          const guestActiveIcons = [
                            CupertinoIcons.search,
                            CupertinoIcons.calendar,
                            CupertinoIcons.cloud_sun_fill,
                            CupertinoIcons.person_crop_circle_fill,
                            CupertinoIcons.doc_text_fill,
                          ];
                          const ownerIcons = [
                            CupertinoIcons.house,
                            CupertinoIcons.calendar,
                            CupertinoIcons.cube_box,
                            CupertinoIcons.chart_bar,
                            CupertinoIcons.person,                          ];
                          const guestLabels = ['Поиск', 'Брони', 'Погода', 'Профиль', 'Отчёты'];
                          const ownerLabels = ['Главная', 'Брони', 'Сервисы', 'Отчёты', 'Профиль'];
                          final icons = owner ? ownerIcons : guestIcons;
                          final labels = owner ? ownerLabels : guestLabels;
                          final selected = tab == index;
                          final icon = owner
                              ? icons[index]
                              : selected ? guestActiveIcons[index] : icons[index];
                          final accent = owner ? ownerAppleGreen : guestAccent;
                          final itemContent = Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icon,
                                size: 23,
                                color: selected ? accent : Colors.white70,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                labels[index],
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: null,
                                  fontSize: 9,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: selected ? accent : Colors.white70,
                                ),
                              ),
                            ],
                          );
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(76, 64),
                              onPressed: () {
                                AppLog.userAction('Навигация', 'Открыт раздел: ${index + 1}');
                                setState(() => tab = index);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                width: 76,
                                height: 64,
                                child: selected
                                    ? LiquidGlassContainer(
                                        config: LiquidGlassConfig(
                                          effect: CNGlassEffect.regular,
                                          shape: CNGlassEffectShape.rect,
                                          cornerRadius: 17,
                                          tint: accent.withValues(alpha: .22),
                                          interactive: true,
                                        ),
                                        child: itemContent,
                                      )
                                    : itemContent,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                Expanded(
                  child: owner
                      ? pages[tab]
                      : IndexedStack(
                          index: tab,
                          children: _guestPageCache
                              .map((page) => page ?? const SizedBox.shrink())
                              .toList(growable: false),
                        ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : _ReferenceGlassBottomNav(
                owner: owner,
                currentIndex: tab,
                onTap: (index) {
                  AppLog.userAction(
                    owner ? 'Навигация владельца' : 'Навигация',
                    'Открыт раздел: ${index + 1}',
                  );
                  setState(() => tab = index);
                },
              ),
      ),
    );
  }

  void quickBook(Stay stay) {
    AppLog.userAction('Быстрое бронирование из карточки', stay.title);
    Navigator.push(context, BookingPageRoute(builder: (_) => BookingPage(
      stay: stay,
      returnToDetails: false,
      onSave: _addLocalReservation,
    )));
  }

  void book(Stay stay) {
    AppLog.userAction('Открытие карточки квартиры', stay.title);
    Navigator.push(context, BookingPageRoute(builder: (_) => ApartmentDetailsPage(
      stay: stay,
      onBook: () => Navigator.push(context, BookingPageRoute(builder: (_) => BookingPage(
        stay: stay,
        onSave: _addLocalReservation,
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
        // Keep the full Welcome artwork visible on iPhone screens.
        // The existing main background fills the unused space instead of black bars.
        const ColoredBox(color: bg),
        Image.asset(
          'assets/backgrounds/Welcom_gost.JPG',
          fit: BoxFit.contain,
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
                    style: TextStyle(fontFamily: null, fontSize: 16,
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
    decoration: BoxDecoration(color: const Color(0xFF34475D),  borderRadius: BorderRadius.circular(20)),
    child: const Text('DEMO', style: TextStyle(color: appAccent, fontSize: 10, fontWeight: FontWeight.bold)));
}

class Frame extends StatelessWidget {
  final Widget child;
  const Frame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: SafeArea(
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180), child: child)),
    ),
  );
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
      final data = await BookingBackend.loadEcmwfWeatherForecast(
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
      AppLog.setIntegration('Weather API', 'ECMWF IFS / OPEN-METEO', 'Bukhara current weather · cached');
      return snapshot;
    } catch (e) {
      AppLog.add('ECMWF forecast недоступен на главном экране · резервный источник', e.toString());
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
        : '${temperature > 0 ? '+' : ''}${temperature}°';
    final emoji = _weather == null
        ? '☁️'
        : weatherEmojiForCode(_weather!.code, isDay: _weather!.isDay);

    // Plain inline weather information: no pill, card, border, fill or highlight.
    return Semantics(
      button: true,
      label: 'Открыть погоду в Бухаре. Температура: $temperatureLabel',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(width: 132, child: Stack(alignment: Alignment.center, children: [
          Positioned(left: 0, child: Text(emoji, style: const TextStyle(
            fontSize: 26,
            shadows: [Shadow(color: Color(0xAA000000), blurRadius: 8, offset: Offset(0, 2))],
          ))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 72, child: Text(temperatureLabel, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white,
                shadows: [Shadow(color: Color(0xAA000000), blurRadius: 8, offset: Offset(0, 2))],))),
            const Text('Бухара', style: TextStyle(
              color: Colors.white, fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w600,
              shadows: [Shadow(color: Color(0xAA000000), blurRadius: 6, offset: Offset(0, 1))],
            )),
          ]),
        ])), 
      ),
    );
  }
}

class GuestPage extends StatelessWidget {
  final bool wide;
  final ValueChanged<Stay> onBook;
  final ValueChanged<Stay> onQuickBook;
  final List<Stay> items;
  final bool loading;
  final VoidCallback onWeatherTap;

  const GuestPage({
    super.key,
    required this.wide,
    required this.items,
    required this.loading,
    required this.onBook,
    required this.onQuickBook,
    required this.onWeatherTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 390;
    return Frame(
      child: LayoutBuilder(
        builder: (context, viewport) {
          final horizontalPadding = compact ? 15.0 : 20.0;
          final contentWidth = (viewport.maxWidth - horizontalPadding * 2).clamp(0.0, double.infinity).toDouble();
          final columns = contentWidth < 340 ? 1 : 2;
          final tileWidth = columns == 1 ? contentWidth : (contentWidth - 10) / 2;
          final tileHeight = columns == 1 ? tileWidth / 1.15 : tileWidth;
          return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 12),
          child: ConstrainedBox(
            // Reserve the area occupied by the floating Liquid Glass bottom capsule.
            // This keeps the last apartment cards fully visible above navigation.
            constraints: BoxConstraints(minHeight: viewport.maxHeight - MediaQuery.viewPaddingOf(context).bottom - 19),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                   SizedBox(height: viewport.maxHeight * 0.18),
                  Center(
                    // Weather is positioned relative to the viewport/background proportion, not a fixed device pixel offset.
                    child: HomeWeatherChip(onTap: onWeatherTap),
                  ),
                  const Spacer(),
                  if (loading) const Padding(padding: EdgeInsets.only(bottom: 10), child: LinearProgressIndicator()),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: items.map((stay) => SizedBox(
                      width: tileWidth,
                      height: tileHeight,
                      child: RepaintBoundary(
                        child: StayCard(
                        stay: stay,
                        onTap: () {
                          AppLog.userAction('Нажатие карточки квартиры', stay.title);
                          onBook(stay);
                        },
                        onBook: () => onQuickBook(stay),
                        ),
                      ),
                    )).toList(growable: false),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          );
        },
      ),
    );
  }
}
class _PhotoAction extends StatelessWidget {
  final IconData icon; final VoidCallback onTap; final bool active;
  const _PhotoAction({required this.icon, required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => CNButton.icon(
    customIcon: icon,
    semanticLabel: active ? 'Убрать из избранного' : 'Действие с фотографией',
    config: const CNButtonConfig(style: CNButtonStyle.glass, customIconSize: 19),
    onPressed: onTap,
  );

}

class _AmenityIcon extends StatelessWidget {
  final IconData icon; final String label;
  const _AmenityIcon(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 64, height: 64, decoration: BoxDecoration(
      color: const Color(0x66313D54), borderRadius: BorderRadius.circular(18),
      ),
      child: Icon(icon, size: 28, color: Colors.white)),
    const SizedBox(height: 4),
    SizedBox(width: 64, child: Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 8, color: Colors.white70))),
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
    Navigator.of(context).push(BookingPageRoute<void>(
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
                  itemBuilder: (context, index) => InkWell(
                    onTap: () => _openPhotoGallery(gallery, index),
                    child: Image(image: ResizeImage(
                      _apartmentImageProvider(gallery[index]),
                      width: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(),
                    ), fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: panel,
                      child: const Center(child: Icon(CupertinoIcons.building_2_fill, size: 56, color: muted))),
                    ),
                  ),
                ),
                IgnorePointer(child: DecoratedBox(decoration: const BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0x55000000), Color(0x00000000), Color(0xD9000000)],
                  stops: [0, .42, 1],
                )))),
                Positioned(left: 8, right: 8, top: 4, child: Row(children: [
                  _PhotoAction(icon: CupertinoIcons.back, onTap: () => Navigator.maybePop(context)),
                  const Spacer(),
                  _PhotoAction(icon: favorite ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                    onTap: () => setState(() => favorite = !favorite), active: favorite),
                  const SizedBox(width: 7),
                  _PhotoAction(icon: CupertinoIcons.share, onTap: () => Share.share('${widget.stay.title} · ${widget.stay.place}')),
                ])),
                Positioned(left: 17, right: 17, bottom: 17, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.stay.title, style: const TextStyle(fontFamily: null, fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 5),
                    if (widget.stay.details.isNotEmpty)
                      Row(children: [
                        const Icon(CupertinoIcons.star_fill, color: Color(0xFFFFC84A), size: 16),
                        const SizedBox(width: 4),
                        Text(widget.stay.details, style: const TextStyle(color: Colors.white, fontSize: 11)),
                      ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(CupertinoIcons.location, color: Colors.white70, size: 14),
                      const SizedBox(width: 4),
                      Text(widget.stay.place, style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ]),
                  ],
                )),
              ]),
            ),
          )),
          SliverPadding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
            sliver: SliverList(delegate: SliverChildListDelegate([
              LiquidGlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                radius: 19, blur: 15,
                child: Center(child: Wrap(
                  alignment: WrapAlignment.center, runAlignment: WrapAlignment.center,
                  spacing: 0, runSpacing: 10,
                  children: widget.stay.amenities.isNotEmpty
                    ? widget.stay.amenities.map((item) => _AmenityIcon(
                        _amenityIconFor(item['key'] ?? ''), item['label'] ?? 'Удобства',
                      )).toList(growable: false)
                    : widget.stay.backendId == null
                      ? const [
                          _AmenityIcon(CupertinoIcons.wifi, 'Wi-Fi'),
                          _AmenityIcon(CupertinoIcons.car, 'Парковка'),
                          _AmenityIcon(CupertinoIcons.snow, 'Кондиционер'),
                          _AmenityIcon(CupertinoIcons.tv, 'ТВ'),
                          _AmenityIcon(CupertinoIcons.paw, 'Удобства'),
                        ]
                      : const [Text('Удобства пока не указаны', style: TextStyle(color: muted, fontSize: 11))],
                )),
              ),
              const SizedBox(height: 18),
              const Text('Галерея', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SizedBox(height: 92, child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gallery.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) => InkWell(
                  onTap: () => _openPhotoGallery(gallery, index),
                  borderRadius: BorderRadius.circular(13),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: AspectRatio(aspectRatio: 1.35, child: Image(image: ResizeImage(
                      _apartmentImageProvider(gallery[index]),
                      width: (92 * MediaQuery.devicePixelRatioOf(context)).round(),
                    ), fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: panel,
                        child: const Icon(CupertinoIcons.photo, color: muted)))),
                  ),
                ),
              )),
              const SizedBox(height: 22),
              const Text('Описание', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              LiquidGlassSurface(
                padding: const EdgeInsets.all(15), radius: 18, blur: 15,
                child: Text(widget.stay.description.isNotEmpty
                    ? widget.stay.description
                    : widget.stay.backendId == null
                      ? 'Частные апартаменты в Бухаре. Подробные сведения об объекте уточняются.'
                      : 'Описание квартиры пока не добавлено владельцем.',
                  style: const TextStyle(color: muted, height: 1.55)),
              ),
              const SizedBox(height: 20),
              const Text('Отзывы', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              InfoPanel('Рейтинг', widget.stay.backendId != null
                  ? 'Средняя оценка и количество отзывов загружены из серверного каталога. Подробные отзывы доступны в отдельном разделе.'
                  : 'Демонстрационный рейтинг для локальной карточки. Реальные отзывы появятся после подключения серверного каталога.'),
              LiquidGlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                radius: 22,
                blur: 16,
                tint: const Color(0x99242F43),
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  minimumSize: const Size(0, 40),
                  onPressed: () => Navigator.push(context, BookingPageRoute(
                    builder: (_) => ApartmentReviewsPage(stay: widget.stay))),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(CupertinoIcons.star, size: 17),
                    SizedBox(width: 7),
                    Text('Открыть отзывы'),
                  ]),
                ),
              ),
            ]))),
        ]))),
        Positioned(left: 16, right: 16, bottom: 8, child: SafeArea(top: false, child: LiquidGlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13), radius: 30, blur: 22,
          tint: const Color(0xCC141D2B),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('от ' + widget.stay.displayPrice, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const Text('за ночь', style: TextStyle(color: muted, fontSize: 11)),
            ])),
            LiquidGlassActionSurface(
              child: FilledButton(onPressed: widget.onBook,
                style: FilledButton.styleFrom(backgroundColor: appAccent, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15)),
                child: const Text('Забронировать')),
            ),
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
  int? _dismissPointer;
  double _dismissDrag = 0;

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
    body: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _dismissPointer = event.pointer;
        _dismissDrag = 0;
      },
      onPointerMove: (event) {
        if (event.pointer == _dismissPointer) _dismissDrag += event.delta.dy;
      },
      onPointerUp: (event) {
        if (event.pointer != _dismissPointer) return;
        final shouldDismiss = _dismissDrag > 120;
        _dismissPointer = null;
        _dismissDrag = 0;
        if (shouldDismiss && mounted) Navigator.of(context).maybePop();
      },
      onPointerCancel: (event) {
        if (event.pointer == _dismissPointer) {
          _dismissPointer = null;
          _dismissDrag = 0;
        }
      },
      child: SafeArea(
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
                LiquidGlassActionSurface(
                  child: CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Icon(CupertinoIcons.back, color: Colors.white, size: 23),
                  ),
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
      final draft = await showCupertinoDialog<ReviewDraft>(
        context: context,        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => CupertinoAlertDialog(
            title: const Text('Оставить отзыв'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Ваша оценка', style: TextStyle(color: muted, fontSize: 12)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                LiquidGlassIconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setDialogState(() => rating = index + 1),
                  icon: Icon(CupertinoIcons.star_fill, color: index < rating ? const Color(0xFFFFC84A) : Colors.white24, size: 28),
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
              CupertinoDialogAction(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
              CupertinoDialogAction(
                isDefaultAction: true,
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
            LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back, size: 20)),
            const Expanded(child: Text('Отзывы', textAlign: TextAlign.center,
              style: TextStyle(fontFamily: null, fontSize: 16, fontWeight: FontWeight.w700))),
            LiquidGlassIconButton(onPressed: _loadReviews, tooltip: 'Обновить', icon: const Icon(CupertinoIcons.refresh)),
          ]),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) InfoPanel('Не удалось загрузить отзывы', _error!),
          const SizedBox(height: 10),
          LiquidGlassCard(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
            decoration: BoxDecoration(color: const Color(0x77242F43),
              borderRadius: BorderRadius.circular(18),
              ),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(CupertinoIcons.star_fill, color: Color(0xFFFFC84A), size: 27),
                const SizedBox(width: 7),
                Text(average, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              ]),
              Text(_reviews.isEmpty ? 'Демонстрационный рейтинг · $count' : 'на основе $count',
                style: const TextStyle(color: muted, fontSize: 10)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (index) =>
                Icon(CupertinoIcons.star, color: index < (_reviews.isEmpty ? 5 : double.tryParse(average)!.round())
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 19))),
            ]),
          ),
          const SizedBox(height: 14),
          if (_reviews.isEmpty) LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0x77242F43),
              borderRadius: BorderRadius.circular(16),
              ),
            child: Column(children: [
              const Icon(CupertinoIcons.star, size: 32, color: muted),
              const SizedBox(height: 9),
              const Text('Отзывы гостей', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Пока нет опубликованных комментариев. Демонстрационные звёзды сохраняются для тестирования; вымышленные имена и отзывы не показываются.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 10, height: 1.45)),
            ]),
          ) else ..._reviews.map((review) => LiquidGlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0x77242F43),
              borderRadius: BorderRadius.circular(15),
              ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(review['guest_display_name']?.toString() ?? 'Гость',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                Text(review['created_at']?.toString().split('T').first ?? '',
                  style: const TextStyle(color: muted, fontSize: 9)),
              ]),
              const SizedBox(height: 4),
              Row(children: List.generate(5, (index) => Icon(CupertinoIcons.star_fill,
                color: index < ((review['rating'] as num?)?.toInt() ?? 0)
                  ? const Color(0xFFFFC84A) : Colors.white24, size: 14))),
              const SizedBox(height: 7),
              Text(review['comment']?.toString() ?? '', style: const TextStyle(fontSize: 11, height: 1.45)),
            ]),
          )),
        ])),
        LiquidGlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          radius: 0,
          blur: 22,
          tint: const Color(0xCC151E2D),
          child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
            onPressed: _canReview ? _openReviewForm : () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Отзыв доступен после завершённого проживания и входа в аккаунт.'))),
            style: FilledButton.styleFrom(backgroundColor: appAccent, foregroundColor: Colors.white,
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
  Widget build(BuildContext context) => LiquidGlassSurface(
    padding: const EdgeInsets.all(17),
    radius: 22,
    blur: 18,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('НАЙТИ ЖИЛЬЁ', style: TextStyle(color: appAccent, fontSize: 10, letterSpacing: 1.6)),
      const SizedBox(height: 14),
      const SearchInfo(CupertinoIcons.location, 'Город', 'Бухара, Узбекистан'),
      const Divider(color: Colors.white12, height: 24),
      const Wrap(spacing: 26, runSpacing: 14, children: [
        SearchInfo(CupertinoIcons.calendar, 'Заезд', 'Выбрать дату'),
        SearchInfo(CupertinoIcons.calendar, 'Выезд', 'Выбрать дату'),
        SearchInfo(CupertinoIcons.person_2, 'Гости', '2 взрослых'),
      ]),
      const SizedBox(height: 15),
      LiquidGlassActionSurface(
        child: FilledButton.icon(onPressed: () { AppLog.userAction('Поиск квартир', 'Нажата кнопка Найти квартиру'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Показаны тестовые квартиры'))); },
          icon: const Icon(CupertinoIcons.search), label: const Text('Найти квартиру'),
          style: FilledButton.styleFrom(backgroundColor: appAccent, foregroundColor: bg, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15))),
      ),
    ]),
  );
}

class SearchInfo extends StatelessWidget {
  final IconData icon; final String title, value;
  const SearchInfo(this.icon, this.title, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: appAccent, size: 19), const SizedBox(width: 9),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 10)),
      Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  ]);
}

class StayCard extends StatelessWidget {
  final Stay stay;
  final VoidCallback onTap;
  final VoidCallback onBook;
  const StayCard({super.key, required this.stay, required this.onTap, required this.onBook});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(0.8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0x668FB9E8),
          Color(0x228FB9E8),
          Color(0x116B8FBF),
          Color(0x448FB9E8),
        ],
        stops: [0, 0.32, 0.72, 1],
      ),
      boxShadow: [
        BoxShadow(color: const Color(0x227FA8D8), blurRadius: 18, spreadRadius: 0.3),
        BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 9, offset: const Offset(0, 4)),
      ],
    ),
    child: ClipRRect(
    borderRadius: BorderRadius.circular(21.2),
    child: Material(
      color: const Color(0xAA1A2232),
      child: InkWell(
        onTap: onTap,
        child: Stack(fit: StackFit.expand, children: [
          Image(
            image: ResizeImage(
              _apartmentImageProvider(
                stay.photoUrls.isNotEmpty ? stay.photoUrls.first : stay.imageAsset,
              ),
              width: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: stay.color),
          ),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x08000000), Color(0x30000000), Color(0xF0000000)],
              stops: [0, .40, 1]),
          )),
          Positioned(
            top: 10,
            right: 10,
            child: LiquidGlassContainer(
              config: const LiquidGlassConfig(
                effect: CNGlassEffect.regular,
                shape: CNGlassEffectShape.capsule,
                interactive: true,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onBook,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(CupertinoIcons.calendar, size: 13, color: Colors.white),
                    SizedBox(width: 5),
                    Text('Забронировать', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ),
          Positioned(left: 9, right: 9, bottom: 9, child: LiquidGlassContainer(
            config: const LiquidGlassConfig(
              effect: CNGlassEffect.regular,
              shape: CNGlassEffectShape.rect,
              cornerRadius: 17,
              tint: Color(0x161A2232),
              interactive: true,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(stay.title.replaceFirst('Апартаменты ', 'Апартаменты\n'),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 14, height: 1.08, fontWeight: FontWeight.w800, letterSpacing: -.2)),
                  const SizedBox(height: 8),
                  Row(children: [
                    if (stay.details.isNotEmpty) ...[
                      Icon(CupertinoIcons.star_fill, color: guestAccent, size: 12),
                      const SizedBox(width: 4),
                      Expanded(child: Text(stay.details, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500))),
                      const SizedBox(width: 5),
                    ] else
                      const Expanded(child: Text('Рейтинг и отзывы',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 10))),
                    Flexible(child: LiquidGlassContainer(
                      config: const LiquidGlassConfig(effect: CNGlassEffect.regular, shape: CNGlassEffectShape.capsule, interactive: true),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        child: Text('от ${stay.displayPrice}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                      ),
                    )),
                  ]),
                ],
              ),
            ),
          )),
        ]),
      ),
    ),
    ),
  );
}
class BookingPage extends StatefulWidget {
  final Stay stay;
  final ValueChanged<String> onSave;
  final bool returnToDetails;
  const BookingPage({
    super.key,
    required this.stay,
    required this.onSave,
    this.returnToDetails = true,
  });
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
        : 'Выбранные дополнительные услуги: ${services.join(', ')}';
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
              serviceResult = 'услуги сохранены в составе заказа';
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
                  ? 'продукты добавлены в заказ'
                  : '$serviceResult; корзина продуктов добавлена';
              AppLog.add('Создан запрос продуктов', 'Заказ: $orderId · Бронь: $reservationId');
              try {
                final agent = await BookingBackend.runShoppingPriceAgent(
                  reservationId: reservationId,
                  items: items,
                );
                final estimate = agent['estimated_customer_total'];
                final confidence = agent['confidence'];
                if (estimate is num) {
                  serviceResult = '$serviceResult; агент подготовил ориентировочную корзину: ${_groupThousands(estimate.toInt())} UZS';
                  AppLog.add('Ориентировочная корзина агента',
                    'Итог: $estimate UZS · confidence: $confidence% · ориентировочная цена');
                } else {
                  serviceIssues.add('Агент не подтвердил цены по всем позициям; повторный поиск цены требуется.');
                  AppLog.add('Агент закупок: неполная оценка', 'Бронь: $reservationId · результат: ${agent['status']}');
                }
              } catch (agentError) {
                serviceIssues.add('Агент цен пока недоступен; список сохранён, агентскую цену нужно пересчитать.');
                AppLog.add('Ошибка агента закупок', agentError.toString());
              }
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
        widget.onSave('DEMO · ${widget.stay.title} · ${_shortDate(selectedDates.start)} — ${_shortDate(selectedDates.end)} · Ночей: $nights · Гостей: $guests · Итого: ${_groupThousands(total)} UZS${services.isEmpty ? '' : ' · Услуги: ${services.join(', ')}'}' +
          (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
      }
      if (!mounted) return;
      Navigator.pop(context);
      if (widget.returnToDetails) Navigator.pop(context);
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
    return LiquidGlassSurface(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
      radius: 19,
      blur: 16,
      tint: const Color(0xAA202D40),
      child: Column(children: [
        Row(children: [
          const Expanded(child: Text('Выберите даты',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: null, fontSize: 13, fontWeight: FontWeight.w700))),
          LiquidGlassIconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month - 1)),
            icon: const Icon(CupertinoIcons.chevron_left, size: 18),
          ),
          Text(_monthName(visibleMonth), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          LiquidGlassIconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => visibleMonth = DateTime(visibleMonth.year, visibleMonth.month + 1)),
            icon: const Icon(CupertinoIcons.chevron_right, size: 18),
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
              color: start || end ? appAccent : inRange ? const Color(0x554078F8) : unavailable ? const Color(0x553B4658) : Colors.transparent,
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
    LiquidGlassSurface(
      margin: const EdgeInsets.only(bottom: 7), padding: EdgeInsets.zero,
      radius: 16, blur: 15,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(color: const Color(0x553D67B8), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 9)),
            ],
          )),
          CupertinoSwitch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: appAccent,
          ),
        ]),
      ),
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 18), children: [
        Row(children: [
          LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back, size: 20)),
          const Expanded(child: Text('Бронирование', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: null, fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 8),
        _calendar(),
        const SizedBox(height: 9),
        LiquidGlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          radius: 15,
          blur: 14,
          child: Row(children: [
            const Text('Гости', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            LiquidGlassIconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests > 1 ? () => setState(() => guests--) : null,
              icon: const Icon(CupertinoIcons.minus_circle, size: 21),
            ),
            Text('$guests ${guests == 1 ? 'гость' : 'гостей'}', style: const TextStyle(fontSize: 11)),
            LiquidGlassIconButton(
              visualDensity: VisualDensity.compact,
              onPressed: guests < widget.stay.maxGuests ? () => setState(() => guests++) : null,
              icon: const Icon(CupertinoIcons.add_circled, size: 21),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Дополнительные услуги', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        _serviceTile('Магазин', 'Продукты и товары к приезду', CupertinoIcons.cart,
          selected.contains('Продукты к приезду'), (v) => setState(() => v ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду'))),
        _serviceTile('Водитель', 'Трансфер и поездки по городу', selected.contains('Автомобиль с водителем') ? CupertinoIcons.car : CupertinoIcons.car,
          selected.contains('Встреча и трансфер') || selected.contains('Автомобиль с водителем'), (v) => setState(() {
            if (v) { selected.add('Встреча и трансфер'); }
            else { selected.remove('Встреча и трансфер'); selected.remove('Обратный трансфер'); selected.remove('Автомобиль с водителем'); }
          })),
        _serviceTile('Гид', 'Экскурсии по Бухаре', CupertinoIcons.map,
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
      LiquidGlassSurface(
        padding: const EdgeInsets.fromLTRB(17, 10, 17, 10),
        radius: 0, blur: 22, tint: const Color(0xCC151E2D),
        child: SizedBox(width: double.infinity, height: 48, child: FilledButton(
          onPressed: () {
            AppLog.userAction('Переход к деталям сервиса',
              'Объект: ${widget.stay.title}; заезд: ${selectedDates.start}; выезд: ${selectedDates.end}; ночей: $nights; гостей: $guests');
            Navigator.push(context, BookingPageRoute(builder: (_) => ServiceDetailsPage(
              stay: widget.stay,
              selectedServices: Set<String>.from(selected),
              initialProductNotes: wishes.text,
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
  final String initialProductNotes;
  final ValueChanged<ServiceSelection> onDone;
  const ServiceDetailsPage({
    super.key,
    required this.stay,
    required this.selectedServices,
    this.initialProductNotes = '',
    required this.onDone,
  });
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
    _productNotes.text = widget.initialProductNotes;
  }

  @override
  void dispose() {
    _driverNotes.dispose();
    _productNotes.dispose();
    super.dispose();
  }

  Future<void> _chooseDate({required bool returning}) async {
    final now = DateTime.now();
    final initialValue = returning
        ? (_returnDate ?? _pickupDate ?? now.add(const Duration(days: 1)))
        : (_pickupDate ?? now.add(const Duration(days: 1)));
    final minimum = DateTime(now.year, now.month, now.day);
    final maximum = DateTime(now.year + 2, now.month, now.day);
    final initial = initialValue.isBefore(minimum)
        ? minimum
        : initialValue.isAfter(maximum)
            ? maximum
            : initialValue;
    var selected = initial;

    final value = await showCupertinoModalPopup<DateTime>(
      context: context,
      builder: (pickerContext) => CupertinoActionSheet(
        title: const Text('Выберите дату'),
        actions: [
          SizedBox(
            height: 216,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              initialDateTime: initial,
              minimumDate: minimum,
              maximumDate: maximum,
              onDateTimeChanged: (date) {
                selected = DateTime(date.year, date.month, date.day);
              },
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(pickerContext, selected),
            child: const Text('Готово'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(pickerContext),
          child: const Text('Отмена'),
        ),
      ),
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
    final current = returning
        ? (_returnTime ?? TimeOfDay.now())
        : (_pickupTime ?? TimeOfDay.now());
    final now = DateTime.now();
    final initial = DateTime(now.year, now.month, now.day, current.hour, current.minute);    var selected = current;

    final value = await showCupertinoModalPopup<TimeOfDay>(
      context: context,
      builder: (pickerContext) => CupertinoActionSheet(
        title: const Text('Выберите время'),
        actions: [
          SizedBox(
            height: 216,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              initialDateTime: initial,
              use24hFormat: false,
              onDateTimeChanged: (date) {
                selected = TimeOfDay(hour: date.hour, minute: date.minute);
              },
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(pickerContext, selected),
            child: const Text('Готово'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(pickerContext),
          child: const Text('Отмена'),
        ),
      ),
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
    return LiquidGlassSurface(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      radius: 15,
      blur: 14,
      tint: active ? const Color(0xAA2F5687) : const Color(0x99242F43),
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
        CupertinoSwitch(value: active, onChanged: (v) => setState(() {
          if (v) { selected.add(keyName); } else { selected.remove(keyName); }
        }), activeTrackColor: appAccent),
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
      Expanded(child: LiquidGlassSurface(
        radius: 14,
        blur: 14,
        tint: const Color(0x99242F43),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
          minimumSize: const Size(0, 44),
          onPressed: onDate,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(CupertinoIcons.calendar, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(child: Text(_dateLabel(date), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Colors.white))),
          ]),
        ),
      )),
      const SizedBox(width: 7),
      Expanded(child: LiquidGlassSurface(
        radius: 14,
        blur: 14,
        tint: const Color(0x99242F43),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
          minimumSize: const Size(0, 44),
          onPressed: onTime,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(CupertinoIcons.clock, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(child: Text(_timeLabel(time), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Colors.white))),
          ]),
        ),
      )),
    ]),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(15, 6, 15, 16), children: [
        Row(children: [
          LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back, size: 20)),
          const Expanded(child: Text('Детали сервиса', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: null, fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 44),
        ]),
        const SizedBox(height: 7),
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF34465F), Color(0xFF182233)]),
            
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
        _service(CupertinoIcons.car, 'Трансфер', 'Аэропорт, железнодорожный или автовокзал', 'Встреча и трансфер'),
        _service(CupertinoIcons.car, 'Водитель по городу', 'Автомобиль с водителем на выбранное время', 'Автомобиль с водителем'),
        _service(CupertinoIcons.person, 'Гид', 'Экскурсии по Бухаре', 'Поиск гида'),
        _service(CupertinoIcons.cart, 'Магазин', 'Продукты и товары к приезду', 'Продукты к приезду'),
        if (_driverSelected) Container(
          margin: const EdgeInsets.only(top: 3, bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0x77242F43), borderRadius: BorderRadius.circular(14),
            ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Данные для водителя', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _CupertinoChoiceField(
              title: 'Тип поездки',
              value: _tripType,
              choices: const ['Аэропорт', 'Железнодорожный вокзал', 'Автовокзал', 'Поездка по городу'],
              onChanged: (value) => setState(() => _tripType = value),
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
            Material(color: Colors.transparent, child: SwitchListTile.adaptive(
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
          decoration: BoxDecoration(color: const Color(0x77242F43), borderRadius: BorderRadius.circular(14),
            ),
          child: Column(
            children: [
              _CupertinoChoiceField(
                title: 'Предпочтение по полу гида',
                value: _guideGender,
                choices: const ['Без предпочтения', 'Мужчина', 'Женщина'],
                onChanged: (value) => setState(() => _guideGender = value),
              ),
              const SizedBox(height: 10),
              Row(children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _guideGender = 'Мужчина'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    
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
              child: InkWell(
                onTap: () => setState(() => _guideGender = 'Женщина'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 115,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    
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
          decoration: BoxDecoration(color: const Color(0x77242F43), borderRadius: BorderRadius.circular(15),
            ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Выбранные услуги', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 9),
            if (selected.isEmpty)
              const Text('Пока ничего не выбрано', style: TextStyle(color: muted, fontSize: 10))
            else ...selected.map((name) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(CupertinoIcons.check_mark_circled, color: Color(0xFF4DBB83), size: 16),
                const SizedBox(width: 7),
                Expanded(child: Text(name, style: const TextStyle(fontSize: 10))),
              ]),
            )),
            const SizedBox(height: 5),
            const Text('До оплаты ценовой агент рассчитывает итог по выбранным услугам и товарам. После полной оплаты владелец получает заказ для исполнения.',
              style: TextStyle(color: muted, fontSize: 9, height: 1.4)),
          ]),
        ),
      ])),
      LiquidGlassSurface(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        radius: 0,
        blur: 22,
        tint: const Color(0xCC151E2D),
        child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: appAccent, foregroundColor: Colors.white,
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
  List<Map<String, dynamic>> _events = const [];
  String? _eventsError;
  List<Map<String, dynamic>> _tasks = const [];
  List<Map<String, dynamic>> _apartments = const [];
  List<int> _reviewRatings = const [];
  List<Map<String, dynamic>> _groceryOrders = const [];
  StreamSubscription<dynamic>? _authSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _eventSubscription;
  final Set<String> _seenEventIds = <String>{};
  bool _ignoreInitialAuthEvent = true;
  bool _hasInitialEventSnapshot = false;
  String? _activeOwnerUserId;

  @override
  void initState() {
    super.initState();
    if (BookingBackend.isInitialized) {
      _authSubscription = BookingBackend.client.auth.onAuthStateChange.listen((_) {
        if (_ignoreInitialAuthEvent) {
          _ignoreInitialAuthEvent = false;
          return;
        }
        final nextUserId = BookingBackend.currentUser?.id;
        if (nextUserId == _activeOwnerUserId) return;
        _eventSubscription?.cancel();
        _eventSubscription = null;
        _seenEventIds.clear();
        _hasInitialEventSnapshot = false;
        _activeOwnerUserId = null;
        if (nextUserId == null) {
          if (mounted) setState(() {
            _rows = const [];
            _events = const [];
            _tasks = const [];
            _apartments = const [];
            _reviewRatings = const [];
            _groceryOrders = const [];
            _error = 'Войдите в аккаунт владельца, чтобы загрузить реальные задачи.';
            _eventsError = null;
            _loading = false;
          });
        } else {
          _load();
        }
      });
    }
    _load();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _eventSubscription?.cancel();
    super.dispose();
  }

  Future<void> _subscribeToOwnerEvents(String userId) async {
    if (_eventSubscription != null) return;
    try {
      final stream = await BookingBackend.watchOwnerReservationEvents();
      if (!mounted || BookingBackend.currentUser?.id != userId) return;
      _eventSubscription = stream.listen((events) {
        if (!mounted || BookingBackend.currentUser?.id != userId) return;
        final unseen = events.where((event) {
          final id = event['id']?.toString() ?? '';
          return id.isNotEmpty && !_seenEventIds.contains(id);
        }).toList(growable: false);
        for (final event in events) {
          final id = event['id']?.toString() ?? '';
          if (id.isNotEmpty) _seenEventIds.add(id);
        }
        if (!_hasInitialEventSnapshot) {
          _hasInitialEventSnapshot = true;
          return;
        }
        if (unseen.isEmpty) return;
        final actionable = unseen.where((event) =>
          const {'payment_confirmed', 'grocery_order_requested', 'services_selected'}
            .contains(event['event_type']?.toString())).toList(growable: false);
        if (actionable.isNotEmpty) {
          final event = actionable.first;
          final label = ownerReservationEventLabel(event['event_type']);
          final detail = event['message']?.toString() ?? '';
          AppLog.add('Уведомление владельцу', '$label · $detail');
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(detail.isEmpty ? 'Новое событие: $label' : 'Новое событие: $label · $detail'),
            duration: const Duration(seconds: 4),
          ));
        }
        unawaited(_load());
      }, onError: (Object error) {
        AppLog.add('Ошибка realtime-уведомлений владельца', error.toString());
      });
    } catch (e) {
      AppLog.add('Ошибка подключения realtime-уведомлений владельца', e.toString());
    }
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized) {
      if (mounted) setState(() => _error = 'Сервер не настроен. Реальные заявки и задачи пока недоступны.');
      return;
    }
    final userId = BookingBackend.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца, чтобы загрузить реальные задачи.');
      return;
    }
    setState(() { _loading = true; _error = null; _eventsError = null; });
    try {
      await BookingBackend.requireOwnerAccount();
      if (!mounted || BookingBackend.currentUser?.id != userId) return;
      _activeOwnerUserId = userId;
      final results = await Future.wait<dynamic>([
        BookingBackend.loadOwnerReservations(),
        BookingBackend.loadOwnerTasks(),
        BookingBackend.loadOwnerApartments(),
        BookingBackend.loadOwnerReviewRatings(),
        BookingBackend.loadOwnerGroceryOrders(),
      ]);
      if (!mounted || BookingBackend.currentUser?.id != userId) return;
      final reservations = (results[0] as List).cast<Map<String, dynamic>>();
      final tasks = (results[1] as List).cast<Map<String, dynamic>>();
      final paidReservations = reservations
          .where((reservation) => reservation['payment_status'] == 'paid')
          .toList(growable: false);
      final paidIds = paidReservations.map((reservation) => reservation['id'].toString()).toSet();
      _rows = reservations;
      try {
        _events = await BookingBackend.loadOwnerReservationEvents(
          reservationIds: paidIds.toList(growable: false),
        );
      } catch (eventError) {
        _events = const [];
        _eventsError = eventError.toString();
        AppLog.add('Ошибка загрузки событий бронирований владельца', _eventsError!);
      }
      _tasks = tasks
          .where((task) => paidIds.contains(task['reservation_id']?.toString()))
          .toList(growable: false);
      _apartments = (results[2] as List).cast<Map<String, dynamic>>();
      final rawRatings = results[3] as List;
      _reviewRatings = rawRatings.map<int?>((value) {
        if (value is num) {
          if (!value.isFinite || value < 0 || value > 5) return null;
          return value.round();
        }
        final parsed = int.tryParse(value?.toString() ?? '');
        return parsed != null && parsed >= 0 && parsed <= 5 ? parsed : null;
      }).whereType<int>().toList(growable: false);
      if (_reviewRatings.length != rawRatings.length) {
        AppLog.add('Некорректные оценки Owner',
          'Пропущено значений: ${rawRatings.length - _reviewRatings.length}');
      }
      _groceryOrders = (results[4] as List).cast<Map<String, dynamic>>();
      AppLog.setIntegration('Owner dashboard', 'LIVE · ${_rows.length} RESERVATIONS · ${_tasks.where((task) => task['status'] != 'done').length} OPEN TASKS');
      unawaited(_subscribeToOwnerEvents(userId));
    } catch (e) {
      if (BookingBackend.currentUser?.id == userId) {
        _error = e.toString();
        AppLog.setIntegration('Owner dashboard', 'LOAD ERROR', _error!);
        AppLog.add('Ошибка загрузки кабинета владельца', _error!);
      }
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
    BuildContext context, IconData icon, String title, String subtitle, {
    required VoidCallback onTap,
  }) => LiquidGlassSurface(
    margin: const EdgeInsets.only(bottom: 8), padding: EdgeInsets.zero,
    radius: 15, blur: 15,
    child: Material(color: Colors.transparent, child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          Container(width: 38, height: 38,
            decoration: BoxDecoration(color: ownerAppleGreen.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: ownerAppleGreen, size: 19)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: muted, fontSize: 12, height: 1.35)),
          ])),
          const Icon(CupertinoIcons.chevron_right, color: muted, size: 19),
        ]),
      ),
    )),
  );

  Widget _menu(BuildContext context, IconData icon, String title, VoidCallback onTap) =>
    LiquidGlassSurface(
      margin: const EdgeInsets.only(bottom: 7), padding: EdgeInsets.zero,
      radius: 17, blur: 16,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        minimumSize: const Size(0, 50), onPressed: onTap,
        child: Row(children: [
          Icon(icon, size: 18, color: Colors.white70), const SizedBox(width: 10),
          Expanded(child: Text(title, style: const TextStyle(
            fontFamily: null, fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white))),
          const Icon(CupertinoIcons.chevron_right, color: muted, size: 18),
        ]),
      ),
    );

  Widget _quickAction(IconData icon, String title, VoidCallback onTap) => LiquidGlassSurface(
    padding: EdgeInsets.zero, radius: 18, blur: 17,
    child: Material(color: Colors.transparent, child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Row(children: [
          Icon(icon, color: Colors.white, size: 19), const SizedBox(width: 9),
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: null, fontSize: 12, height: 1.25, fontWeight: FontWeight.w600))),
          const Icon(CupertinoIcons.chevron_right, color: Colors.white70, size: 13),
        ]),
      ),
    )),
  );

  Widget _ownerStat(String label, String value, IconData icon) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: ownerAppleGreen, size: 20),
      const SizedBox(height: 5),
      Text(value, style: const TextStyle(fontFamily: null, fontSize: 22, fontWeight: FontWeight.w800)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 10, height: 1.2)),
    ],
  );

  void _openReservations(String source) {
    AppLog.userAction('Кабинет владельца', 'Открыта очередь заявок: $source');
    Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerReservationsPage()));
  }

  void _openEvents() {
    AppLog.userAction('Кабинет владельца', 'Открыта история событий бронирований');
    Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerEventsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final newBookings = _rows.where((row) {
      final created = _localDate(row['created_at']);
      return created != null && created.year == today.year &&
          created.month == today.month && created.day == today.day;
    }).toList();
    bool isActiveReservation(Map<String, dynamic> row) =>
      row['status'] == 'confirmed' || row['status'] == 'preparing' ||
      row['status'] == 'ready_for_arrival' || row['status'] == 'checked_in';
    final activeReservations = _rows.where(isActiveReservation).toList();
    final arrivals = activeReservations.where((row) => _isTomorrow(row['check_in'])).toList();
    final departures = activeReservations.where((row) => _isTomorrow(row['check_out'])).toList();
    bool reservationHasService(Map<String, dynamic> reservation, List<String> tokens) {
      final services = (reservation['reservation_services'] as List? ?? const [])
          .whereType<Map>();
      return services.any((service) {
        final text = '${service['service_name'] ?? ''} ${service['guest_details'] ?? ''}'.toLowerCase();
        return tokens.any((token) => text.contains(token));
      });
    }
    final transport = activeReservations.where((row) =>
      reservationHasService(row, ['трансфер', 'водитель', 'автомобиль', 'transfer', 'driver'])).toList();
    final guideRequests = activeReservations.where((row) =>
      reservationHasService(row, ['гид', 'guide'])).toList();
    final groceryReservationIds = _groceryOrders
        .map((order) => order['reservation_id']?.toString())
        .whereType<String>()
        .toSet();
    final productRequests = activeReservations.where((row) =>
      groceryReservationIds.contains(row['id']?.toString())).toList();
    // Dashboard metrics use actual owner inventory, reservation timestamps and review rows.
    // Missing server values are displayed as unavailable rather than fabricated.
    final monthBookings = _rows.where((row) {
      final date = _localDate(row['created_at']);
      return date != null && date.year == today.year && date.month == today.month;
    }).length;
    final averageRating = _reviewRatings.isEmpty
        ? '—'
        : (_reviewRatings.reduce((a, b) => a + b) / _reviewRatings.length).toStringAsFixed(1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final monthlyBookings = List<int>.generate(daysInMonth, (index) {
      final day = DateTime(today.year, today.month, index + 1);
      return _rows.where((row) {
        final date = _localDate(row['created_at']);
        return date != null && date.year == day.year && date.month == day.month && date.day == day.day;
      }).length;
    });

    return Frame(child: Container(
      color: Colors.transparent,
      child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: const Color(0x55303A4D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: .14)),
                ),
                child: const Icon(CupertinoIcons.house, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 10),
              const SizedBox(width: 154, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('BOOKING HOME', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: null, fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
                SizedBox(height: 3),
                Text('КАБИНЕТ ВЛАДЕЛЬЦА', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w600)),
              ])),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              LiquidGlassContainer(
                config: const LiquidGlassConfig(effect: CNGlassEffect.regular, shape: CNGlassEffectShape.capsule, interactive: true),
                child: Container(
                  decoration: const BoxDecoration(color: Color(0x100D1625)),
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    minimumSize: const Size(0, 35),
                    onPressed: () {
                      AppLog.userAction('Кабинет владельца', 'Открыт OptoGo и заказы товаров');
                      Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerGroceryOrdersPage()));
                    },
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(CupertinoIcons.cart, color: ownerOptoYellow, size: 16),
                      SizedBox(width: 5),
                      Text('OptoGo', style: TextStyle(color: ownerOptoYellow, fontFamily: null, fontSize: 11, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              LiquidGlassIconButton(onPressed: _openEvents, tooltip: 'События',
                icon: const Icon(CupertinoIcons.bell, size: 20)),
              if (_loading) const SizedBox(width: 15, height: 15, child: CupertinoActivityIndicator(radius: 7)),
              LiquidGlassIconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить данные',
                icon: const Icon(CupertinoIcons.refresh, size: 19)),
            ]),
          ],
        ),
        const SizedBox(height: 15),
        Text('Кабинет владельца', style: const TextStyle(fontFamily: null, fontSize: 23, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -.3)),
        const SizedBox(height: 6),
        const Text('Ваши апартаменты и сервисы под контролем', style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 17),
        LiquidGlassSurface(
          padding: const EdgeInsets.all(14), radius: 22, blur: 19,
          child: LayoutBuilder(builder: (context, constraints) {
            final values = [
              ('Апартаменты', _error == null && !_loading ? '${_apartments.length}' : '—', CupertinoIcons.house_fill),
              ('Брони в этом месяце', _error == null && !_loading ? '$monthBookings' : '—', CupertinoIcons.calendar),
              ('Рейтинг гостей', _error == null && !_loading ? '$averageRating' : '—', CupertinoIcons.star),
            ];
            if (constraints.maxWidth < 380) {
              return Column(children: values.map((item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Icon(item.$3, color: ownerAppleGreen, size: 19),
                  const SizedBox(width: 10),
                  Expanded(child: Text(item.$1, style: const TextStyle(color: Colors.white70, fontSize: 11))),
                  Text(item.$2, style: const TextStyle(fontFamily: null, fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
              )).toList());
            }
            return Row(children: [
              Expanded(child: _ownerStat(values[0].$1, values[0].$2, values[0].$3)),
              Container(width: 1, height: 55, color: Colors.white24),
              Expanded(child: _ownerStat(values[1].$1, values[1].$2, values[1].$3)),
              Container(width: 1, height: 55, color: Colors.white24),
              Expanded(child: _ownerStat(values[2].$1, values[2].$2, values[2].$3)),
            ]);
          }),
        ),
        const SizedBox(height: 16),
        LiquidGlassSurface(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
          radius: 22, blur: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(CupertinoIcons.chart_bar, color: Colors.white, size: 20), const SizedBox(width: 9), const Expanded(child: Text('Статистика', style: TextStyle(fontFamily: null, fontSize: 15, fontWeight: FontWeight.w800))), Text('Этот месяц', style: TextStyle(color: Colors.white.withValues(alpha: .72), fontSize: 10))]),
            const SizedBox(height: 12),
            SizedBox(
              height: 108, width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: OwnerTrendPainter(_error == null && !_loading ? monthlyBookings : const [])),
                if (_loading)
                  const Center(child: Text('Загрузка…',
                    style: TextStyle(color: Colors.white54, fontSize: 10)))
                else if (_error != null)
                  const Center(child: Text('Нет данных',
                    style: TextStyle(color: Colors.white54, fontSize: 10))),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        LiquidGlassSurface(
          padding: const EdgeInsets.all(14), radius: 17, blur: 15,
          child: Row(children: [
            Container(width: 43, height: 43,
              decoration: BoxDecoration(color: ownerAppleGreen.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
              child: const Icon(CupertinoIcons.calendar, color: ownerAppleGreen, size: 23)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Новые брони', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(_error != null || _loading ? '—' : '${newBookings.length}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ])),
            const Icon(CupertinoIcons.chevron_right, color: Colors.white70),
          ]),
        ),
        const SizedBox(height: 13),
        const Text('БЫСТРЫЕ ДЕЙСТВИЯ', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 9,
          mainAxisSpacing: 9,
          childAspectRatio: MediaQuery.sizeOf(context).width < 360 ? 2.55 : 3.15,
          children: [
            _quickAction(CupertinoIcons.calendar, 'Управление бронированиями', () => _openReservations('все оплаченные бронирования')),
            _quickAction(CupertinoIcons.cube_box, 'Услуги и товары', () => Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerGroceryOrdersPage()))),
            _quickAction(CupertinoIcons.chart_bar, 'Посмотреть отчёт', () => Navigator.push(context, BookingPageRoute(builder: (_) => const DiagnosticsPage()))),
            _quickAction(CupertinoIcons.gear, 'Настройки', () => Navigator.push(context, BookingPageRoute(builder: (_) => const ProfilePage()))),
          ],
        ),
        const SizedBox(height: 13),
        Row(children: [
          const Expanded(child: Text('Последние события', style: TextStyle(fontFamily: null, fontSize: 15, fontWeight: FontWeight.w800))),
          LiquidGlassActionSurface(
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 30),
              onPressed: _openEvents,
              child: const Text('Все события', style: TextStyle(fontSize: 10, color: Colors.white70)),
            ),
          ),
        ]),
        if (_error != null) const InfoPanel('События недоступны', 'Подключите сервер и войдите в аккаунт владельца, чтобы загрузить историю.'),
        if (_eventsError != null) InfoPanel('История событий недоступна', _eventsError!),
        if (_error == null && _eventsError == null && !_loading && _events.isEmpty)
          const InfoPanel('Пока нет событий', 'События оплаченных бронирований появятся здесь после синхронизации с сервером.'),
        if (_error == null && _eventsError == null) ..._events.take(3).map((event) {
          final reservationId = event['reservation_id']?.toString() ?? '';
          final reservation = _rows.firstWhere(
            (row) => row['id']?.toString() == reservationId,
            orElse: () => const <String, dynamic>{},
          );
          final apartment = reservation['apartments'];
          final apartmentName = apartment is Map
              ? apartment['title']?.toString() ?? 'Апартаменты'
              : 'Апартаменты';
          final created = _localDate(event['created_at']);
          final eventTime = created == null ? 'Дата не указана' :
            '${created.day.toString().padLeft(2, '0')}.${created.month.toString().padLeft(2, '0')}.${created.year} · ${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
          final message = event['message']?.toString() ?? '';
          return _task(context, CupertinoIcons.bell,
            ownerReservationEventLabel(event['event_type']),
            '$apartmentName · $eventTime${message.isEmpty ? '' : ' · $message'}',
            onTap: _openEvents);
        }),
        const SizedBox(height: 17),
        const Text('ЗАДАЧИ И НАПОМИНАНИЯ',
          style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (_error != null) InfoPanel('Нет данных сервера', _error!),
        if (_error == null && !_loading && newBookings.isEmpty && arrivals.isEmpty &&
            departures.isEmpty && transport.isEmpty && guideRequests.isEmpty &&
            productRequests.isEmpty)
          const InfoPanel('Предстоящих задач нет',
            'Когда появятся серверные бронирования, здесь отобразятся новые заявки, заезды, выезды и запросы на транспорт.'),
        if (newBookings.isNotEmpty) _task(context, CupertinoIcons.envelope,
          'Новые бронирования сегодня', '${newBookings.length} оплаченных и подтверждённых бронирований',
          onTap: () => _openReservations('новые заявки')),
        if (arrivals.isNotEmpty) _task(context, CupertinoIcons.lock,
          'Заезд завтра', '${arrivals.length} подтверждённых заездов · проверьте готовность квартир',
          onTap: () => _openReservations('заезды завтра')),
        if (departures.isNotEmpty) _task(context, CupertinoIcons.sparkles,
          'Выезд и уборка завтра', '${departures.length} выездов · подготовьте уборку после гостей',
          onTap: () => _openReservations('выезды и уборка')),
        if (transport.isNotEmpty) _task(context, CupertinoIcons.car,
          'Транспортные запросы', '${transport.length} активных заявок содержат запрос водителя или трансфера',
          onTap: () => _openReservations('транспорт')),
        if (guideRequests.isNotEmpty) _task(context, CupertinoIcons.map,
          'Запросы гида', '${guideRequests.length} активных заявок содержат пожелания по гиду',
          onTap: () => _openReservations('гид')),
        if (productRequests.isNotEmpty) _task(context, CupertinoIcons.cart,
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
            return OwnerGlassCard(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: const Color(0x99242F43),
                borderRadius: BorderRadius.circular(13),
                ),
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
                CupertinoCheckbox(
                  value: false,
                  activeColor: ownerAppleGreen,
                  onChanged: _loading ? null : (value) {
                    if (value == true) _completeTask(task['id'].toString());
                  },
                ),
              ]),
            );
          }),
        ],
        const SizedBox(height: 13),
        const Text('РАЗДЕЛЫ УПРАВЛЕНИЯ', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _menu(context, CupertinoIcons.house, 'Мои апартаменты', () {
          AppLog.userAction('Кабинет владельца', 'Открыт раздел Мои апартаменты');
          Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerApartmentsPage()));
        }),
        _menu(context, CupertinoIcons.calendar, 'Календарь', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const CalendarPage()));
        }),
        _menu(context, CupertinoIcons.calendar, 'Оплаченные бронирования', () {
          _openReservations('полный список');
        }),
        _menu(context, CupertinoIcons.cube_box, 'Услуги', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerServicesPage()));
        }),
        _menu(context, CupertinoIcons.star, 'Отзывы гостей', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerReviewsPage()));
        }),
        _menu(context, CupertinoIcons.bag, 'Заказы продуктов', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const OwnerGroceryOrdersPage()));
        }),
        _menu(context, CupertinoIcons.tag, 'Мониторинг рынка', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const MarketMonitorPage()));
        }),
        _menu(context, CupertinoIcons.chart_bar, 'Отчёты', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const ReportsPage()));
        }),
        _menu(context, CupertinoIcons.gear, 'Настройки', () {
          Navigator.push(context, BookingPageRoute(builder: (_) => const ProfilePage()));
        }),
      ],
      ),
    ));
  }
}

class OwnerReviewsPage extends StatefulWidget {
  const OwnerReviewsPage({super.key});

  @override
  State<OwnerReviewsPage> createState() => _OwnerReviewsPageState();
}

class _OwnerReviewsPageState extends State<OwnerReviewsPage> {
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _reviews = const [];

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
      await BookingBackend.requireOwnerAccount();
      _reviews = await BookingBackend.loadOwnerReviews();
      AppLog.setIntegration('Owner reviews', 'LIVE · ${_reviews.length} REVIEWS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner reviews', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки отзывов владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _dateLabel(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Дата не указана';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final validRatings = _reviews
        .map((review) {
          final value = review['rating'];
          return value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');
        })
        .whereType<double>()
        .where((value) => value.isFinite && value >= 0 && value <= 5)
        .toList(growable: false);
    final average = validRatings.isEmpty
        ? '—'
        : (validRatings.reduce((a, b) => a + b) / validRatings.length).toStringAsFixed(1);
    return Frame(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Row(children: [
          LiquidGlassIconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(CupertinoIcons.back),
          ),
          const Expanded(child: Text('Отзывы гостей', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: null, fontSize: 17, fontWeight: FontWeight.w800))),
          LiquidGlassIconButton(
            onPressed: _loading ? null : _load,
            tooltip: 'Обновить',
            icon: const Icon(CupertinoIcons.refresh),
          ),
        ]),
        if (_loading) const Center(child: Padding(
          padding: EdgeInsets.all(12), child: CupertinoActivityIndicator())),
        if (_error != null) InfoPanel('Отзывы недоступны', _error!),
        if (_error == null && !_loading)
          LiquidGlassSurface(
            margin: const EdgeInsets.only(top: 10, bottom: 12),
            padding: const EdgeInsets.all(15),
            radius: 18, blur: 16,
            child: Row(children: [
              const Icon(CupertinoIcons.star_fill, color: Color(0xFFFFD36A), size: 28),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(average, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Text('${_reviews.length} отзывов по вашим апартаментам',
                  style: const TextStyle(color: muted, fontSize: 10)),
              ])),
            ]),
          ),
        if (_error == null && !_loading && _reviews.isEmpty)
          const InfoPanel('Отзывов пока нет',
            'Отзывы гостей появятся здесь после завершения проживания и публикации отзыва.'),
        ..._reviews.map((review) {
          final rawRating = review['rating'];
          final parsedRating = rawRating is num
              ? rawRating.toDouble()
              : double.tryParse(rawRating?.toString() ?? '');
          final rating = (parsedRating != null && parsedRating.isFinite
              ? parsedRating.round().clamp(0, 5)
              : 0).toInt();
          final apartment = review['apartments'];
          final apartmentName = apartment is Map
              ? apartment['title']?.toString() ?? 'Апартаменты'
              : 'Апартаменты';
          final comment = review['comment']?.toString().trim() ?? '';
          return OwnerGlassCard(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(apartmentName,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                Text(_dateLabel(review['created_at']),
                  style: const TextStyle(color: muted, fontSize: 9)),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                ...List.generate(5, (index) => Icon(
                  index < rating ? CupertinoIcons.star_fill : CupertinoIcons.star,
                  size: 15, color: const Color(0xFFFFD36A))),
                const SizedBox(width: 7),
                Text('$rating/5', style: const TextStyle(color: muted, fontSize: 10)),
              ]),
              const SizedBox(height: 7),
              Text(review['guest_display_name']?.toString() ?? 'Гость',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(comment.isEmpty ? 'Гость оставил оценку без комментария.' : comment,
                style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
            ]),
          );
        }),
      ],
    ));
  }
}

class OwnerEventsPage extends StatefulWidget {
  const OwnerEventsPage({super.key});

  @override
  State<OwnerEventsPage> createState() => _OwnerEventsPageState();
}

class _OwnerEventsPageState extends State<OwnerEventsPage> {
  bool _loading = false;
  String? _error;
  String _query = '';
  List<Map<String, dynamic>> _reservations = const [];
  List<Map<String, dynamic>> _events = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) {
        setState(() => _error = 'Войдите в аккаунт владельца и подключите сервер. Журнал не подменяется демо-событиями.');
      }
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await BookingBackend.requireOwnerAccount();
      _reservations = await BookingBackend.loadOwnerReservations();
      final reservationIds = _reservations
          .map((reservation) => reservation['id'].toString())
          .toList(growable: false);
      _events = await BookingBackend.loadOwnerReservationEvents(
        reservationIds: reservationIds,
      );
      AppLog.setIntegration('Owner event journal', 'LIVE · ${_events.length} EVENTS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner event journal', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки истории событий владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filtered = _events.where((event) {
      final reservationId = event['reservation_id']?.toString() ?? '';
      final reservation = _reservations.firstWhere(
        (row) => row['id']?.toString() == reservationId,
        orElse: () => const <String, dynamic>{},
      );
      final apartment = reservation['apartments'];
      final apartmentName = apartment is Map
          ? apartment['title']?.toString() ?? 'Апартаменты'
          : 'Апартаменты';
      final searchable = [
        ownerReservationEventLabel(event['event_type']),
        event['message']?.toString() ?? '',
        apartmentName,
        reservationId,
      ].join(' ').toLowerCase();
      return query.isEmpty || searchable.contains(query);
    }).toList(growable: false);

    return Frame(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Row(children: [
          LiquidGlassIconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(CupertinoIcons.back),
          ),
          const Expanded(child: Text('История событий', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: null, fontSize: 17, fontWeight: FontWeight.w800))),
          LiquidGlassIconButton(
            onPressed: _loading ? null : _load,
            tooltip: 'Обновить',
            icon: const Icon(CupertinoIcons.refresh),
          ),
        ]),
        const SizedBox(height: 10),
        LiquidGlassSurface(
          radius: 16,
          blur: 14,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: CupertinoSearchTextField(
            placeholder: 'Поиск по событию, квартире или брони',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        const SizedBox(height: 12),
        if (_loading) const Center(child: CupertinoActivityIndicator()),
        if (_error != null) InfoPanel('Журнал событий недоступен', _error!),
        if (!_loading && _error == null && filtered.isEmpty)
          InfoPanel(
            query.isEmpty ? 'Событий пока нет' : 'Ничего не найдено',
            query.isEmpty
                ? 'Здесь появится история изменений оплаченных бронирований.'
                : 'Попробуйте изменить поисковый запрос.',
          ),
        ...filtered.map((event) {
          final reservationId = event['reservation_id']?.toString() ?? '';
          final reservation = _reservations.firstWhere(
            (row) => row['id']?.toString() == reservationId,
            orElse: () => const <String, dynamic>{},
          );
          final apartment = reservation['apartments'];
          final apartmentName = apartment is Map
              ? apartment['title']?.toString() ?? 'Апартаменты'
              : 'Апартаменты';
          final created = DateTime.tryParse(event['created_at']?.toString() ?? '')?.toLocal();
          final eventTime = created == null ? 'Дата не указана'
              : '${created.day.toString().padLeft(2, '0')}.${created.month.toString().padLeft(2, '0')}.${created.year} · ${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
          return OwnerGlassCard(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ownerReservationEventLabel(event['event_type']),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('$apartmentName · $eventTime',
                style: const TextStyle(color: muted, fontSize: 10)),
              if ((event['message']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(event['message'].toString(),
                  style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
              ],
              const SizedBox(height: 5),
              SelectableText('Бронь: $reservationId',
                style: const TextStyle(color: muted, fontSize: 9)),
            ]),
          );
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
  List<Map<String, dynamic>> _agentRuns = const [];
  List<Map<String, dynamic>> _reservations = const [];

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
      await BookingBackend.requireOwnerAccount();
      final results = await Future.wait([
        BookingBackend.loadOwnerGroceryOrders(),
        BookingBackend.loadOwnerShoppingAgentRuns(),
        BookingBackend.loadOwnerReservations(),
      ]);
      // Owner fulfillment records are filtered to fully paid reservations.
      _reservations = results[2]
          .where((reservation) => reservation['payment_status'] == 'paid')
          .cast<Map<String, dynamic>>()
          .toList(growable: false);
      final paidReservationIds = _reservations
          .map((reservation) => reservation['id'].toString())
          .toSet();
      _orders = results[0]
          .where((order) => paidReservationIds.contains(order['reservation_id']?.toString()))
          .toList(growable: false);
      _agentRuns = results[1]
          .where((run) => paidReservationIds.contains(run['reservation_id']?.toString()))
          .toList(growable: false);
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка загрузки заказов продуктов владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
    children: [
      Row(children: [
        LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context),
          icon: const Icon(CupertinoIcons.back)),
        const Expanded(child: Text('Заказы продуктов', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: null, fontSize: 18, fontWeight: FontWeight.w800))),
        LiquidGlassIconButton(onPressed: _loading ? null : _load,
          icon: const Icon(CupertinoIcons.refresh)),
      ]),
      const InfoPanel('Заказы после полной оплаты',
        'Здесь отображаются только полностью оплаченные бронирования. Просмотрите выбранные гостем продукты и услуги и выполните заказ. Агентская цена — ориентир для гостя, согласование цены владельцем не требуется.'),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Заказы недоступны', _error!),
      if (!_loading && _error == null && _orders.isEmpty)
        const InfoPanel('Новых заказов нет', 'Запросы продуктов от гостей появятся здесь после оформления бронирования.'),
      ..._orders.map((order) {
        final reservation = _reservations.firstWhere(
          (entry) => entry['id']?.toString() == order['reservation_id']?.toString(),
          orElse: () => const <String, dynamic>{},
        );
        final apartment = reservation['apartments'];
        final apartmentName = apartment is Map
            ? apartment['title']?.toString() ?? 'Апартаменты'
            : 'Апартаменты';
        final items = (order['items'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => '${item['name']} × ${item['quantity']}')
            .join(' · ');
        final run = _agentRuns.firstWhere(
          (entry) => entry['reservation_id']?.toString() == order['reservation_id']?.toString(),
          orElse: () => const <String, dynamic>{},
        );
        final estimate = run['customer_estimate_total'] is num
            ? '${_groupThousands((run['customer_estimate_total'] as num).toInt())} UZS'
            : 'ориентир агента отсутствует';
        final supplierSubtotal = run['supplier_subtotal'] is num
            ? '${_groupThousands((run['supplier_subtotal'] as num).toInt())} UZS'
            : 'нет полного расчёта';
        final supplierValue = run['supplier_subtotal'] is num ? (run['supplier_subtotal'] as num).toDouble() : null;
        final guestValue = run['customer_estimate_total'] is num ? (run['customer_estimate_total'] as num).toDouble() : null;
        final expectedGuestValue = supplierValue == null ? null : (supplierValue * 1.30).roundToDouble();
        final actualMarkupPercent = supplierValue == null || supplierValue <= 0 || guestValue == null
            ? null : ((guestValue - supplierValue) / supplierValue) * 100;
        final markupMatchesThirty = expectedGuestValue != null && guestValue != null &&
            (expectedGuestValue - guestValue).abs() <= 1;
        final marginAmount = supplierValue != null && guestValue != null
            ? '${_groupThousands((guestValue - supplierValue).round())} UZS' : 'не рассчитана';
        final markupStatus = markupMatchesThirty ? '30% · подтверждено расчётом'
            : actualMarkupPercent == null ? '30% · нет данных для проверки'
            : 'Отклонение · фактически ${actualMarkupPercent.toStringAsFixed(1)}%';
        final findings = (run['source_summary'] as List? ?? const [])
            .whereType<Map>()
            .toList(growable: false);
        return OwnerGlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(17),
            ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Оплаченный заказ · $apartmentName',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 3),
            Text(
              'Бронь ${order['reservation_id']} · ${reservation['check_in'] ?? '—'} — ${reservation['check_out'] ?? '—'} · гостей ${reservation['guest_count'] ?? '—'}',
              style: const TextStyle(color: muted, fontSize: 11, height: 1.4),
            ),
            const SizedBox(height: 8),
            Text(items, style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
            const SizedBox(height: 10),
            const Text('ЗАКУПОЧНАЯ ЦЕНА И ИСТОЧНИКИ ПО ПОЗИЦИЯМ',
              style: TextStyle(color: muted, fontSize: 10, letterSpacing: .7, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (findings.isEmpty)
              const Text('Агент ещё не сохранил подтверждения источников по товарам.',
                style: TextStyle(color: muted, fontSize: 10)),
            ...findings.map((finding) {
              final selected = finding['selected'];
              final selectedMap = selected is Map ? selected : const <String, dynamic>{};
              final candidates = (finding['candidates'] as List? ?? const [])
                  .whereType<Map>()
                  .toList(growable: false);
              final selectedPrice = selectedMap['unit_price'];
              final source = candidates.firstWhere(
                (candidate) => candidate['price'] == selectedPrice && candidate['source_url'] != null,
                orElse: () => const <String, dynamic>{},
              );
              final sourceName = source['source']?.toString() ?? 'Источник не подтверждён';
              final sourceUrl = source['source_url']?.toString() ?? '';
              final confidence = selectedMap['confidence'];
              final lineTotal = selectedMap['line_total'];
              final unitPrice = selectedPrice is num
                  ? '${_groupThousands(selectedPrice.toInt())} UZS / ед.'
                  : 'Цена не найдена';
              final totalLabel = lineTotal is num
                  ? '${_groupThousands(lineTotal.toInt())} UZS за позицию'
                  : 'Сумма позиции не рассчитана';
              return OwnerGlassCard(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0x55303A4D),
                  borderRadius: BorderRadius.circular(11),
                  
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${finding['requested_name'] ?? 'Товар'} × ${finding['quantity'] ?? '—'}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(unitPrice, style: const TextStyle(color: ownerAppleGreen, fontSize: 12, fontWeight: FontWeight.w700)),
                  Text(totalLabel, style: const TextStyle(color: muted, fontSize: 11)),
                  Text('Источник: $sourceName · уверенность: ${confidence is num ? confidence.toStringAsFixed(0) : '—'}%',
                    style: const TextStyle(color: muted, fontSize: 10, height: 1.35)),
                  if (sourceUrl.isNotEmpty)
                    SelectableText(sourceUrl, style: const TextStyle(color: Color(0xFFB9D6FF), fontSize: 9)),
                  if ((finding['estimate_type']?.toString() ?? '').contains('approximate'))
                    const Text('Приблизительная рыночная оценка, не подтверждение наличия или точной цены.',
                      style: TextStyle(color: Color(0xFFFFC46B), fontSize: 9)),
                ]),
              );
            }),
            const SizedBox(height: 8),
            Text('Закупочная сумма: $supplierSubtotal', style: const TextStyle(color: muted, fontSize: 12)),
            Text('Наценка / разница: $marginAmount', style: const TextStyle(color: muted, fontSize: 12)),
            Text('Проверка наценки: $markupStatus',
              style: TextStyle(color: markupMatchesThirty ? ownerAppleGreen : const Color(0xFFFFC46B),
                fontSize: 11, fontWeight: FontWeight.w700)),
            Text('Итог гостя: $estimate', style: const TextStyle(color: ownerAppleGreen, fontSize: 13, fontWeight: FontWeight.w800)),
            Text('Статус: ${ownerGroceryOrderStatusLabel(order['status'])}',
              style: const TextStyle(color: Color(0xFF70D6A0), fontWeight: FontWeight.w700, fontSize: 10)),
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
      await BookingBackend.requireOwnerAccount();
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
    final result = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => CupertinoAlertDialog(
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
            CupertinoDialogAction(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
            CupertinoDialogAction(
              isDefaultAction: true,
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
      final saved = await showCupertinoDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => CupertinoAlertDialog(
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
                  Wrap(spacing: 8, runSpacing: 8, children: photos.asMap().entries.map((entry) {
                    final photo = entry.value;
                    final photoIndex = entry.key;
                    return SizedBox(
                      width: 92, height: 92,
                      child: Stack(fit: StackFit.expand, children: [
                        ClipRRect(borderRadius: BorderRadius.circular(10),
                          child: Image.network(photo['url'].toString(), fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: panel, child: Icon(CupertinoIcons.photo, color: muted)))),
                        Positioned(right: 2, top: 2, child: LiquidGlassIconButton(
                          visualDensity: VisualDensity.compact,
                          glassTint: const Color(0xAA101010),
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
                              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Не удалось удалить фото: $e')),
                              );
                            }
                          },
                          icon: const Icon(CupertinoIcons.xmark, size: 15, color: Colors.white),
                        )),
                        Positioned(left: 1, bottom: 1, child: Row(mainAxisSize: MainAxisSize.min, children: [
                          LiquidGlassIconButton(
                            visualDensity: VisualDensity.compact,
                            glassTint: const Color(0xAA101010),
                            onPressed: busy || photoIndex == 0 ? null : () async {
                              setDialogState(() => busy = true);
                              try {
                                final reordered = List<Map<String, dynamic>>.from(photos);
                                final moved = reordered.removeAt(photoIndex);
                                reordered.insert(photoIndex - 1, moved);
                                await BookingBackend.reorderOwnerApartmentPhotos(
                                  apartmentId: apartmentId,
                                  photoIds: reordered.map((item) => item['id'].toString()).toList(),
                                );
                                photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                                setDialogState(() => busy = false);
                                AppLog.add('Владелец изменил порядок фото', apartmentId);
                              } catch (e) {
                                setDialogState(() => busy = false);
                                AppLog.add('Ошибка изменения порядка фото', e.toString());
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Не удалось изменить порядок фото: $e')),
                                );
                              }
                            },
                            icon: const Icon(CupertinoIcons.arrow_up, size: 13, color: Colors.white),
                          ),
                          LiquidGlassIconButton(
                            visualDensity: VisualDensity.compact,
                            glassTint: const Color(0xAA101010),
                            onPressed: busy || photoIndex == photos.length - 1 ? null : () async {
                              setDialogState(() => busy = true);
                              try {
                                final reordered = List<Map<String, dynamic>>.from(photos);
                                final moved = reordered.removeAt(photoIndex);
                                reordered.insert(photoIndex + 1, moved);
                                await BookingBackend.reorderOwnerApartmentPhotos(
                                  apartmentId: apartmentId,
                                  photoIds: reordered.map((item) => item['id'].toString()).toList(),
                                );
                                photos = await BookingBackend.loadApartmentPhotos(apartmentId);
                                setDialogState(() => busy = false);
                                AppLog.add('Владелец изменил порядок фото', apartmentId);
                              } catch (e) {
                                setDialogState(() => busy = false);
                                AppLog.add('Ошибка изменения порядка фото', e.toString());
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Не удалось изменить порядок фото: $e')),
                                );
                              }
                            },
                            icon: const Icon(CupertinoIcons.arrow_down, size: 13, color: Colors.white),
                          ),
                        ])),
                      ]),
                    );
                  }).toList()),
                  const SizedBox(height: 10),
                  LiquidGlassActionSurface(
  child: OutlinedButton.icon(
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
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Не удалось загрузить фото: $e')),
                        );
                      }
                    },
                    icon: const Icon(CupertinoIcons.photo),
                    label: const Text('Добавить фото'),
                  )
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
              CupertinoDialogAction(onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Закрыть')),
              CupertinoDialogAction(
                isDefaultAction: true,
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
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Не удалось сохранить удобства: $e')),
                    );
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
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
    children: [
      Row(children: [
        LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back)),
        const Expanded(child: Text('Мои апартаменты', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: null, fontSize: 18, fontWeight: FontWeight.w800))),
        LiquidGlassIconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(CupertinoIcons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Каталог владельца недоступен', _error!),
      if (!_loading && _error == null && _apartments.isEmpty)
        const InfoPanel('Апартаменты не найдены', 'У этого аккаунта пока нет квартир, доступных для управления.'),
      ..._apartments.map((apartment) {
        final isActive = apartment['active'] == true;
        return OwnerGlassCard(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(apartment['title']?.toString() ?? 'Апартаменты',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.2)),
            const SizedBox(height: 9),
            Row(children: [
              Icon(
                isActive ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.eye_slash,
                size: 15,
                color: isActive ? ownerAppleGreen : muted,
              ),
              const SizedBox(width: 6),
              Text(
                isActive ? 'Опубликована' : 'Скрыта от гостей',
                style: TextStyle(
                  color: isActive ? ownerAppleGreen : muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ]),
            const SizedBox(height: 7),
            Text(
              'Цена: ${apartment['nightly_price']} ${apartment['currency']}  ·  Максимум гостей: ${apartment['max_guests']}',
              style: const TextStyle(color: muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
              LiquidGlassActionSurface(
                child: TextButton.icon(
                  onPressed: () => _edit(apartment),
                  icon: const Icon(CupertinoIcons.pencil, size: 16),
                  label: const Text('Изменить данные', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
              LiquidGlassActionSurface(
                child: TextButton.icon(
                  onPressed: () => _manageMedia(apartment),
                  icon: const Icon(CupertinoIcons.photo_on_rectangle, size: 16),
                  label: const Text('Фото и удобства', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ]),
        );
      }),
      const InfoPanel('Фотографии, удобства и публикация',
        'Здесь отображается фактический статус публикации, полученный от сервера. Изменение статуса публикации пока не подключено на стороне backend. Фотографии и удобства доступны для управления при настроенном Supabase Storage и применённой миграции 013.'),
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
      AppLog.add('Ошибка загрузки чата бронирования', 'Бронирование ${widget.reservationId} · $e');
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
      appBar: CupertinoNavigationBar(
        middle: Text(widget.title, style: const TextStyle(fontFamily: null, fontSize: 16)),
        backgroundColor: bg.withValues(alpha: .88),
        border: const Border(bottom: BorderSide(color: Colors.white12)),
        leading: const CupertinoNavigationBarBackButton(color: Colors.white),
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
                      child: LiquidGlassSurface(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        radius: 16, blur: 14,
                        tint: mine ? const Color(0xAA245EAD) : const Color(0xAA29374D),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Align(alignment: Alignment.centerLeft,
                            child: Text(message['body']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 13))),
                          const SizedBox(height: 4),
                          Text(message['created_at']?.toString() ?? '',
                            style: const TextStyle(color: Colors.white70, fontSize: 8)),
                        ]),
                        ),
                      ),
                    );
                  },
                );
              },
            )),
        LiquidGlassSurface(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          radius: 0, blur: 22, tint: const Color(0xCC151E2D),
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
            LiquidGlassIconButton(
              onPressed: _sending || _error != null ? null : _send,
              icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(radius: 7))
                : const Icon(CupertinoIcons.paperplane, color: appAccent),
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
  final Set<String> _updatingReservationIds = <String>{};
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
      await BookingBackend.requireOwnerAccount();
      _rows = await BookingBackend.loadOwnerReservations();
      AppLog.setIntegration('Owner reservation queue', 'LIVE · ${_rows.length} RESERVATIONS / REQUESTS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner reservation queue', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки очереди бронирований владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _nextStatus(Object? status) => switch (status?.toString()) {
    'confirmed' => 'preparing',
    'preparing' => 'ready_for_arrival',
    'ready_for_arrival' => 'checked_in',
    'checked_in' => 'checked_out',
    _ => null,
  };

  String? _nextStatusLabel(Object? status) => switch (status?.toString()) {
    'confirmed' => 'Начать подготовку',
    'preparing' => 'Готово к заезду',
    'ready_for_arrival' => 'Заселить гостя',
    'checked_in' => 'Завершить проживание',
    _ => null,
  };

  Future<void> _advanceStatus(Map<String, dynamic> reservation) async {
    final next = _nextStatus(reservation['status']);
    final reservationId = reservation['id'].toString();
    if (next == null || _loading || _updatingReservationIds.contains(reservationId)) return;
    setState(() => _updatingReservationIds.add(reservationId));
    try {
      await BookingBackend.updateReservationStatus(
        reservationId: reservationId,
        status: next,
      );
      AppLog.add('Владелец изменил статус бронирования', '$reservationId → $next');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения статуса бронирования', '$reservationId · $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить статус: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingReservationIds.remove(reservationId));
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
    children: [
      Row(children: [
        LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back)),
        const Expanded(child: Text('Бронирования', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: null, fontSize: 18, fontWeight: FontWeight.w700))),
        LiquidGlassIconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(CupertinoIcons.refresh)),
      ]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) InfoPanel('Очередь заявок недоступна', _error!),
      if (!_loading && _error == null && _rows.isEmpty)
        const InfoPanel('Бронирований пока нет', 'Здесь отображаются только полностью оплаченные и подтверждённые бронирования.'),
      ..._rows.map((row) {
        final apartment = row['apartments'];
        final apartmentName = apartment is Map ? apartment['title']?.toString() ?? 'Апартаменты' : 'Апартаменты';
        final id = row['id'].toString();
        final selectedServices = (row['reservation_services'] as List? ?? const [])
            .whereType<Map>()
            .map((service) {
              final price = service['unit_price'] is num
                  ? '${_groupThousands((service['unit_price'] as num).toInt())} UZS'
                  : 'цена не указана';
              final details = service['guest_details']?.toString() ?? '';
              return '${service['service_name'] ?? 'Услуга'} × ${service['quantity'] ?? 1} · $price${details.isEmpty ? '' : ' · $details'}';
            }).join('\n');
        return OwnerGlassCard(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
            ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(apartmentName, style: const TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w800)), 
            const SizedBox(height: 6),
            Text('Статус: ${ownerReservationStatusLabel(row['status'])}\nОплата: ${ownerPaymentStatusLabel(row['payment_status'])}\nЗаезд: ${row['check_in']}\nВыезд: ${row['check_out']}\nГостей: ${row['guest_count']}\nСумма: ${row['total']} ${row['currency']}',
              style: const TextStyle(color: muted, fontSize: 12, height: 1.5)), 
            if (selectedServices.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 7),
                child: Text('Услуги и детали:\n$selectedServices',
                  style: const TextStyle(color: muted, fontSize: 11, height: 1.45))),
            if ((row['guest_note']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 7),
                child: Text('Пожелания гостя: ${row['guest_note']}', style: const TextStyle(fontSize: 12, height: 1.4))),
            Wrap(spacing: 7, runSpacing: 4, children: [
              if (_nextStatusLabel(row['status']) != null)
                LiquidGlassActionSurface(
  child: OutlinedButton(
                  onPressed: _loading || _updatingReservationIds.contains(id)
                      ? null
                      : () => _advanceStatus(row),
                  child: _updatingReservationIds.contains(id)
                      ? const CupertinoActivityIndicator(radius: 8)
                      : Text(_nextStatusLabel(row['status'])!),
                )
),
              LiquidGlassActionSurface(
  child: OutlinedButton(
                onPressed: () => Navigator.push(context, BookingPageRoute(
                  builder: (_) => ReservationChatPage(reservationId: id, title: apartmentName))),
                child: const Text('Чат с гостем'),
              )
),
            ]),
          ]),
        );
      }),
    ],
  ));
}

class OwnerTrendPainter extends CustomPainter {
  final List<int> values;
  OwnerTrendPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final grid = Paint()..color = Colors.white.withValues(alpha: .12)..strokeWidth = 1;
    final line = Paint()..color = ownerAppleGreen..strokeWidth = 3..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = ownerAppleGreen.withValues(alpha: .12)..style = PaintingStyle.fill;
    final chart = Rect.fromLTWH(28, 5, size.width - 32, size.height - 22);
    final maxValue = values.fold<int>(1, (a, b) => b > a ? b : a).toDouble();
    final yAxis = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < 4; i++) {
      final y = chart.top + chart.height * i / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
      final value = values.isEmpty ? '' : (i == 0 ? maxValue.round()
          : i == 1 ? (maxValue * 2 / 3).round()
          : i == 2 ? (maxValue / 3).round()
          : 0).toString();
      yAxis.text = TextSpan(text: value, style: const TextStyle(color: Colors.white70, fontSize: 9));
      yAxis.layout();
      yAxis.paint(canvas, Offset(0, y - yAxis.height / 2));
    }
    if (values.isEmpty) return;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = chart.left + chart.width * i / (values.length - 1);
      final y = chart.bottom - (values[i] / maxValue) * (chart.height * .82) - chart.height * .08;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1], current = points[i];
      final middle = (previous.dx + current.dx) / 2;
      path.cubicTo(middle, previous.dy, middle, current.dy, current.dx, current.dy);
    }
    final area = Path.from(path)..lineTo(chart.right, chart.bottom)..lineTo(chart.left, chart.bottom)..close();
    canvas.drawPath(area, fill);
    canvas.drawPath(path, line);
    final dot = Paint()..color = ownerAppleGreen;
    for (final point in points) canvas.drawCircle(point, 3.2, dot);
    final label = TextPainter(textDirection: TextDirection.ltr);
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final labelDays = <int>{1, 7, 14, 21, daysInMonth}.toList()..sort();
    for (final day in labelDays) {
      final index = (day - 1).clamp(0, values.length - 1);
      final x = chart.left + chart.width * index / (values.length - 1);
      label.text = TextSpan(text: '$day.${now.month}', style: const TextStyle(color: Colors.white70, fontSize: 9));
      label.layout();
      label.paint(canvas, Offset(x - label.width / 2, size.height - label.height));
    }
  }

  @override
  bool shouldRepaint(covariant OwnerTrendPainter oldDelegate) => oldDelegate.values != values;
}

class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 145,
    child: LiquidGlassSurface(
      padding: const EdgeInsets.all(15),
      radius: 18,
      blur: 14,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: appAccent),
        const SizedBox(height: 9),
        Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
        Text(title, style: const TextStyle(color: muted, fontSize: 11)),
      ]),
    ),
  );
}
class InfoPanel extends StatelessWidget {
  final String title, body;
  const InfoPanel(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => LiquidGlassSurface(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    radius: 21,
    blur: 16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.5)),
      ],
    ),
  );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  bool _loading = false;
  String? _error;  List<Map<String, dynamic>> _apartments = const [];
  List<Map<String, dynamic>> _blockedRanges = const [];
  List<Map<String, dynamic>> _bookedRanges = const [];
  String? _selectedApartmentId;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца и подключите сервер. Календарь не подменяется демо-датами.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await BookingBackend.requireOwnerAccount();
      _apartments = await BookingBackend.loadOwnerApartments();
      _selectedApartmentId ??= _apartments.isEmpty ? null : _apartments.first['id'].toString();
      await _loadCalendarData();
      AppLog.setIntegration('Owner availability calendar', 'LIVE · ${_apartments.length} LISTINGS · ${_blockedRanges.length} BLOCKED RANGES');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner availability calendar', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки календаря владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCalendarData() async {
    final apartmentId = _selectedApartmentId;
    if (apartmentId == null) {
      _blockedRanges = const [];
      _bookedRanges = const [];
      return;
    }
    final results = await Future.wait([
      BookingBackend.loadOwnerBlockedDates(apartmentId),
      BookingBackend.loadOwnerUnavailablePeriods(apartmentId),
    ]);
    _blockedRanges = results[0];
    _bookedRanges = results[1];
  }

  Future<void> _selectApartment() async {
    if (_apartments.isEmpty) return;
    final selected = await showCupertinoModalPopup<String>(
      context: context,
      builder: (popupContext) => CupertinoActionSheet(
        title: const Text('Выберите апартаменты'),
        actions: _apartments.map((apartment) => CupertinoActionSheetAction(
          isDefaultAction: apartment['id']?.toString() == _selectedApartmentId,
          onPressed: () => Navigator.pop(popupContext, apartment['id'].toString()),
          child: Text(apartment['title']?.toString() ?? 'Апартаменты'),
        )).toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(popupContext),
          child: const Text('Отмена'),
        ),
      ),
    );
    if (selected == null || selected == _selectedApartmentId) return;
    setState(() { _selectedApartmentId = selected; _loading = true; _error = null; });
    try {
      await _loadCalendarData();
      AppLog.userAction('Календарь владельца', 'Выбран объект $selected');
    } catch (e) {
      _error = e.toString();
      AppLog.add('Ошибка переключения календаря', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  DateTime? _date(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  DateTime? _blockedStart(Map<String, dynamic> range) {
    final value = range['start_date']?.toString();
    return value == null ? null : DateTime.tryParse(value);
  }

  DateTime? _blockedEnd(Map<String, dynamic> range) {
    final value = range['end_date']?.toString();
    return value == null ? null : DateTime.tryParse(value);
  }

  bool _isBlocked(DateTime day) => _blockedRanges.any((range) {
    final start = _blockedStart(range), end = _blockedEnd(range);
    return start != null && end != null && !day.isBefore(start) && day.isBefore(end);
  });

  bool _isBooked(DateTime day) => _bookedRanges.any((range) {
    final start = _date(range['check_in']), end = _date(range['check_out']);
    if (start == null || end == null) return false;
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    return !day.isBefore(startDay) && day.isBefore(endDay);
  });

  bool _isPast(DateTime day) {
    final now = DateTime.now();
    return day.isBefore(DateTime(now.year, now.month, now.day));
  }

  Future<void> _toggleDate(DateTime day) async {
    if (_loading || _selectedApartmentId == null || _isBooked(day) || _isPast(day)) return;
    final existing = _blockedRanges.firstWhere(
      (range) {
        final start = _blockedStart(range), end = _blockedEnd(range);
        return start != null && end != null && !day.isBefore(start) && day.isBefore(end);
      },
      orElse: () => const <String, dynamic>{},
    );
    setState(() => _loading = true);
    try {
      if (existing.isNotEmpty) {
        await BookingBackend.removeOwnerBlockedDateRange(existing['id'].toString());
        AppLog.userAction('Календарь владельца', 'Открыт диапазон ${existing['start_date']} — ${existing['end_date']}');
      } else {
        await BookingBackend.addOwnerBlockedDateRange(
          apartmentId: _selectedApartmentId!,
          startDate: day,
          endDate: day.add(const Duration(days: 1)),
        );
        AppLog.userAction('Календарь владельца', 'Закрыта дата ${day.year}-${day.month}-${day.day}');
      }
      await _loadCalendarData();
    } catch (e) {
      AppLog.add('Ошибка изменения доступности даты', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить дату: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday - 1;
    final apartment = _apartments.firstWhere(
      (item) => item['id']?.toString() == _selectedApartmentId,
      orElse: () => const <String, dynamic>{},
    );
    final monthLabel = '${_month.month.toString().padLeft(2, '0')}.${_month.year}';

    return Frame(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Row(children: [
          LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back)),
          const Expanded(child: Text('Календарь доступности', textAlign: TextAlign.center,
            style: TextStyle(fontFamily: null, fontSize: 17, fontWeight: FontWeight.w800))),
          LiquidGlassIconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить',
            icon: const Icon(CupertinoIcons.refresh)),
        ]),
        if (_loading) const Center(child: CupertinoActivityIndicator()),
        if (_error != null) InfoPanel('Календарь недоступен', _error!),
        if (_error == null && _apartments.isEmpty)
          const InfoPanel('Апартаменты не найдены', 'Добавьте апартаменты в кабинете владельца. Календарь не создаёт тестовые объекты.'),
        if (_error == null && _apartments.isNotEmpty) ...[
          LiquidGlassActionSurface(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 44),
              onPressed: _loading ? null : _selectApartment,
              child: Row(children: [
                const Icon(CupertinoIcons.house, color: ownerAppleGreen, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(apartment['title']?.toString() ?? 'Выбрать апартаменты',
                  style: const TextStyle(fontFamily: null, fontSize: 12, fontWeight: FontWeight.w700))),
                const Icon(CupertinoIcons.chevron_down, color: muted, size: 15),
              ]),
            ),
          ),
          LiquidGlassSurface(
            padding: const EdgeInsets.all(12), radius: 20, blur: 17,
            child: Column(children: [
              Row(children: [
                LiquidGlassIconButton(onPressed: _loading ? null : () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                  icon: const Icon(CupertinoIcons.chevron_left, size: 18)),
                Expanded(child: Text(monthLabel, textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: null, fontSize: 15, fontWeight: FontWeight.w800))),
                LiquidGlassIconButton(onPressed: _loading ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                  icon: const Icon(CupertinoIcons.chevron_right, size: 18)),
              ]),
              const SizedBox(height: 6),
              const Row(children: [
                Expanded(child: Center(child: Text('Пн', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Вт', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Ср', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Чт', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Пт', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Сб', style: TextStyle(color: muted, fontSize: 10)))),
                Expanded(child: Center(child: Text('Вс', style: TextStyle(color: muted, fontSize: 10)))),
              ]),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 4,
                mainAxisSpacing: 5,
                childAspectRatio: .9,
                children: List.generate(firstWeekday + daysInMonth, (index) {
                  if (index < firstWeekday) return const SizedBox.shrink();
                  final dayNumber = index - firstWeekday + 1;
                  final date = DateTime(_month.year, _month.month, dayNumber);
                  final booked = _isBooked(date);
                  final blocked = _isBlocked(date);
                  final past = _isPast(date);
                  final surface = booked
                      ? const Color(0x66F07862)
                      : blocked
                          ? const Color(0x667D8797)
                          : ownerAppleGreen.withValues(alpha: .12);
                  return InkWell(
                    onTap: booked || past || _loading ? null : () => _toggleDate(date),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(10),
                        
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('$dayNumber', style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: past ? Colors.white38 : Colors.white,
                        )),
                        const SizedBox(height: 3),
                        Icon(
                          booked ? CupertinoIcons.calendar : blocked ? CupertinoIcons.lock : CupertinoIcons.check_mark,
                          size: 10,
                          color: booked ? terracotta : blocked ? muted : ownerAppleGreen,
                        ),
                      ]),
                    ),
                  );
                }),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          const Wrap(spacing: 12, runSpacing: 7, children: [
            Text('● Забронировано', style: TextStyle(color: terracotta, fontSize: 10)),
            Text('● Закрыто владельцем', style: TextStyle(color: muted, fontSize: 10)),
            Text('● Свободно', style: TextStyle(color: ownerAppleGreen, fontSize: 10)),
          ]),
          const SizedBox(height: 10),
          const InfoPanel('Управление доступностью', 'Нажмите на свободную будущую дату, чтобы закрыть её. Нажмите на закрытую дату, чтобы открыть. Подтверждённые бронирования менять нельзя. Изменения сохраняются на сервере и учитываются в гостевом календаре.'),
          if (_blockedRanges.isNotEmpty) ...[
            const Text('Закрытые диапазоны', style: TextStyle(fontFamily: null, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            ..._blockedRanges.map((range) => LiquidGlassSurface(
              margin: const EdgeInsets.only(bottom: 7),
              padding: EdgeInsets.zero, radius: 14, blur: 15,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                onPressed: () async {
                  final confirmed = await showCupertinoDialog<bool>(
                    context: context,
                    builder: (dialogContext) => CupertinoAlertDialog(
                      title: const Text('Открыть даты?'),
                      content: Text('${range['start_date']} — ${range['end_date']}'),
                      actions: [
                        CupertinoDialogAction(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
                        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Открыть')),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    try {
                      await BookingBackend.removeOwnerBlockedDateRange(range['id'].toString());
                      await _loadCalendarData();
                      if (mounted) setState(() {});
                    } catch (e) {
                      final rangeId = range['id']?.toString() ?? 'unknown';
                      AppLog.add('Ошибка открытия диапазона', '$rangeId · $e');
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Не удалось открыть даты: $e')),
                      );
                    }
                  }
                },
                child: Row(children: [
                  const Icon(CupertinoIcons.lock, color: muted, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${range['start_date']} — ${range['end_date']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    Text(range['reason']?.toString() ?? 'Закрыто владельцем', style: const TextStyle(color: muted, fontSize: 10)),
                  ])),
                  const Icon(CupertinoIcons.chevron_right, color: muted, size: 16),
                ]),
              ),
            )),
          ],
        ],
      ],
    ));
  }
}

class OwnerServicesPage extends StatefulWidget {
  const OwnerServicesPage({super.key});
  @override
  State<OwnerServicesPage> createState() => _OwnerServicesPageState();
}

class _OwnerServicesPageState extends State<OwnerServicesPage> {
  bool _loading = false;
  String? _error;
  final Set<String> _updatingServiceIds = <String>{};
  List<Map<String, dynamic>> _services = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца и подключите сервер. Каталог не подменяется демо-данными.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await BookingBackend.requireOwnerAccount();
      _services = await BookingBackend.loadOwnerServices();
      AppLog.setIntegration('Owner service catalog', 'LIVE · ${_services.length} SERVICES');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner service catalog', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки услуг владельца', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? service]) async {
    final name = TextEditingController(text: service?['name']?.toString() ?? '');
    final description = TextEditingController(text: service?['description']?.toString() ?? '');
    final price = TextEditingController(text: service?['price']?.toString() ?? '');
    var enabled = service?['enabled'] == true;
    String? validationError;
    final result = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => CupertinoAlertDialog(
          title: Text(service == null ? 'Добавить услугу' : 'Редактировать услугу'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 100,
              decoration: const InputDecoration(labelText: 'Название услуги')),
            TextField(controller: description, minLines: 2, maxLines: 4, maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Описание')),
            TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Цена · UZS')),
            if (service != null) Row(children: [
              const Expanded(child: Text('Доступна гостям', style: TextStyle(fontSize: 12))),
              CupertinoSwitch(value: enabled, onChanged: (value) => setDialogState(() => enabled = value)),
            ]),
            if (validationError != null)
              Text(validationError!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11)),
          ])),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                final parsedPrice = int.tryParse(price.text.trim());
                if (name.text.trim().length < 2 || parsedPrice == null || parsedPrice < 0 ||
                    parsedPrice > 1000000000 || description.text.trim().length > 2000) {
                  setDialogState(() => validationError = 'Проверьте название, описание и цену услуги.');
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
        if (service == null) {
          await BookingBackend.createOwnerService(
            name: name.text,
            description: description.text,
            price: int.parse(price.text.trim()),
          );
          AppLog.add('Владелец добавил услугу', name.text.trim());
        } else {
          await BookingBackend.updateOwnerService(
            serviceId: service['id'].toString(),
            name: name.text,
            description: description.text,
            price: int.parse(price.text.trim()),
            enabled: enabled,
          );
          AppLog.add('Владелец изменил услугу', service['id'].toString());
        }
        await _load();
      } catch (e) {
        AppLog.add('Ошибка сохранения услуги владельца', e.toString());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось сохранить услугу: $e')),
        );
      }
    }
    name.dispose();
    description.dispose();
    price.dispose();
  }

  Future<void> _toggle(Map<String, dynamic> service, bool enabled) async {
    final serviceId = service['id'].toString();
    if (_loading || _updatingServiceIds.contains(serviceId)) return;
    setState(() => _updatingServiceIds.add(serviceId));
    try {
      final rawPrice = service['price'];
      final parsedPrice = rawPrice is num
          ? (rawPrice.isFinite && rawPrice >= 0 ? rawPrice.toInt() : null)
          : int.tryParse(rawPrice?.toString() ?? '');
      if (parsedPrice == null) {
        throw const FormatException('У услуги некорректная цена. Исправьте её перед изменением доступности.');
      }
      await BookingBackend.updateOwnerService(
        serviceId: serviceId,
        name: service['name']?.toString() ?? '',
        description: service['description']?.toString() ?? '',
        price: parsedPrice,
        enabled: enabled,
      );
      AppLog.userAction('Услуги владельца', '${service['name']}: ${enabled ? 'включена' : 'выключена'}');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка изменения доступности услуги', '$serviceId · $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить услугу: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingServiceIds.remove(serviceId));
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
    children: [
      Row(children: [
        LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back)),
        const Expanded(child: Text('Услуги владельца', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: null, fontSize: 18, fontWeight: FontWeight.w800))),
        LiquidGlassIconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить',
          icon: const Icon(CupertinoIcons.refresh)),
      ]),
      const Text('Управляйте предложениями для гостей', style: TextStyle(color: muted, fontSize: 12, height: 1.4)),
      const SizedBox(height: 12),
      if (_loading) const Center(child: CupertinoActivityIndicator()),
      if (_error != null) InfoPanel('Каталог услуг недоступен', _error!),
      if (!_loading && _error == null && _services.isEmpty)
        const InfoPanel('Ваших услуг пока нет', 'Добавьте услуги, трансфер, водителя, гида или другие предложения. Они будут сохранены на сервере и появятся у гостей после включения.'),
      ..._services.map((service) => OwnerGlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: const Color(0x77303A4D),
          borderRadius: BorderRadius.circular(18),
          
        ),
        child: Row(children: [
          Container(width: 39, height: 39,
            decoration: BoxDecoration(color: ownerAppleGreen.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
            child: const Icon(CupertinoIcons.sparkles, color: ownerAppleGreen, size: 19)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(service['name']?.toString() ?? 'Услуга', style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w800)),
            if ((service['description']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 3),
                child: Text(service['description'].toString(), style: const TextStyle(color: muted, fontSize: 12, height: 1.4))),
            Padding(padding: const EdgeInsets.only(top: 5),
              child: Builder(builder: (context) {
                final rawPrice = service['price'];
                final parsedPrice = rawPrice is num
                    ? (rawPrice.isFinite ? rawPrice.toDouble() : null)
                    : double.tryParse(rawPrice?.toString() ?? '');
                return Text(
                  parsedPrice == null || parsedPrice < 0
                      ? 'Цена не указана'
                      : '${_groupThousands(parsedPrice.round())} UZS',
                  style: const TextStyle(color: ownerAppleGreen, fontSize: 13, fontWeight: FontWeight.w800),
                );
              })),
          ])),
          CupertinoSwitch(
            value: service['enabled'] == true,
            onChanged: _loading || _updatingServiceIds.contains(service['id'].toString())
                ? null
                : (value) => _toggle(service, value),
          ),
          LiquidGlassIconButton(onPressed: () => _edit(service), tooltip: 'Редактировать',
            icon: const Icon(CupertinoIcons.pencil, size: 18)),
        ]),
      )),
      const SizedBox(height: 8),
      LiquidGlassActionSurface(
        child: CupertinoButton.filled(
          onPressed: _loading || _error != null ? null : () => _edit(),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(CupertinoIcons.plus, size: 17),
            SizedBox(width: 7),
            Text('Добавить услугу'),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      const InfoPanel('Источник данных', 'Этот список загружается из service_catalog для текущего владельца. Если сервер не настроен, приложение показывает состояние подключения и не придумывает услуги.'),
    ],
  ));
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
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel,  borderRadius: BorderRadius.circular(17)), child: Material(color: Colors.transparent, child: SwitchListTile.adaptive(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.userAction('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeThumbColor: appAccent, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(CupertinoIcons.tray, color: appAccent)))))),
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

  Future<void> _showCityChoices() async {
    final selected = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Выберите город'),
        actions: cities.keys.map((name) => CupertinoActionSheetAction(
          isDefaultAction: name == city,
          onPressed: () => Navigator.of(context).pop(name),
          child: Text(name),
        )).toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
      ),
    );
    if (selected == null || selected == city || !mounted) return;
    setState(() {
      city = selected; currentTemp = null; currentCode = null; days = [];
      feelsLike = null; humidity = null; windSpeed = null; pressure = null;
      loading = true; error = null;
    });
    await _load();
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
          payload = await BookingBackend.loadEcmwfWeatherForecast(
            latitude: coordinates[0],
            longitude: coordinates[1],
            days: weatherForecastDays,
          );
          provider = 'ECMWF IFS / OPEN-METEO';
        } catch (e) {
          AppLog.add('ECMWF forecast недоступен · переход на резервный источник', '$city | $e');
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
      Expanded(child: Text('Погода · $city', style: const TextStyle(fontFamily: null, fontSize: 17, fontWeight: FontWeight.w700))),
      if (refreshing) const SizedBox(width: 15, height: 15, child: CupertinoActivityIndicator(radius: 7)),
      LiquidGlassIconButton(onPressed: loading || refreshing ? null : () => _load(), icon: const Icon(CupertinoIcons.refresh, size: 19), tooltip: 'Обновить прогноз'),
    ]),
    Row(children: [
      const Icon(CupertinoIcons.location, size: 14, color: muted),
      const SizedBox(width: 4),
      const Text('Узбекистан', style: TextStyle(color: muted, fontSize: 10)),
      const Spacer(),
      LiquidGlassActionSurface(
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          minimumSize: const Size(0, 32),
          onPressed: () => _showCityChoices(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(city, style: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 11)),
            const SizedBox(width: 5),
            const Icon(CupertinoIcons.chevron_down, size: 12, color: muted),
          ]),
        ),
      ),
    ]),
    const SizedBox(height: 10),
    if (loading && currentTemp == null)
      const Center(child: Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator(radius: 14)))
    else if (error != null && currentTemp == null)
      InfoPanel('Нет соединения', error!)
    else if (currentTemp != null) Padding(
      // Weather is rendered directly over the app's single shared background.
      // There is deliberately no second image-backed card or panel here.
      padding: const EdgeInsets.fromLTRB(8, 24, 8, 16),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(weatherEmojiForCode(currentCode ?? 0, isDay: isDay),
            style: const TextStyle(fontSize: 76, height: 1,
              shadows: [Shadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 6))])), 
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${currentTemp! > 0 ? '+' : ''}${currentTemp!}°C',
              style: const TextStyle(fontFamily: null, fontSize: 42, height: 1, fontWeight: FontWeight.w800, color: Colors.white,
                shadows: [Shadow(color: Color(0xCC000000), blurRadius: 16, offset: Offset(0, 5))])), 
            const SizedBox(height: 7),
            Text(_description(currentCode ?? 0),
              style: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Color(0xCC000000), blurRadius: 10, offset: Offset(0, 3))])), 
            Text('Ощущается как ${feelsLike ?? currentTemp}°',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600,
                shadows: [Shadow(color: Color(0xCC000000), blurRadius: 9, offset: Offset(0, 2))])), 
          ]),
        ]),
        const SizedBox(height: 34),
        Row(children: [
          Expanded(child: _WeatherMetric('Влажность', '${humidity ?? '—'}%', CupertinoIcons.drop)),
          Expanded(child: _WeatherMetric('Ветер', '${windSpeed?.toStringAsFixed(0) ?? '—'} м/с', CupertinoIcons.wind)),
          Expanded(child: _WeatherMetric('Давление', '${pressure?.toStringAsFixed(0) ?? '—'} мм', CupertinoIcons.speedometer)),
        ]),
      ]),
    ),
    const SizedBox(height: 17),
    const Text('ПРОГНОЗ НА 7 ДНЕЙ', style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    SizedBox(height: 108, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: days.length,
      separatorBuilder: (_, __) => const SizedBox(width: 7),
      itemBuilder: (context, index) {
        final d = days[index];
        return LiquidGlassCard(width: 62, height: 108,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          decoration: BoxDecoration(color: const Color(0x55233042), borderRadius: BorderRadius.circular(15)),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_weekday(d['date'] as String), style: const TextStyle(color: muted, fontSize: 9)),
            Text(weatherEmojiForCode((d['code'] as num).toInt()), style: const TextStyle(fontSize: 22, height: 1,
              shadows: [Shadow(color: Color(0xAA000000), blurRadius: 8, offset: Offset(0, 2))])), 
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
    Container(width: 34, height: 34, alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: .13),
        border: Border.all(color: Colors.white.withValues(alpha: .22)),
        boxShadow: const [BoxShadow(color: Color(0x77000000), blurRadius: 12, offset: Offset(0, 4))]),
      child: Icon(icon, size: 18, color: Colors.white)), 
    const SizedBox(height: 5),
    Text(label, style: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600,
      shadows: [Shadow(color: Color(0xAA000000), blurRadius: 7, offset: Offset(0, 2))])), 
    const SizedBox(height: 3),
    Text(value, style: const TextStyle(fontFamily: null, color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800,
      shadows: [Shadow(color: Color(0xCC000000), blurRadius: 9, offset: Offset(0, 3))])), 
  ]);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(size: size);
    final bookings = AppLog.events.where((e) => e.contains('Создание DEMO-брони')).length;
    return Frame(child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
      const Center(child: Text('Посмотреть отчёт',
        style: TextStyle(fontFamily: null, fontSize: 16, fontWeight: FontWeight.w700))),
      const SizedBox(height: 18),
      LiquidGlassSurface(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
        radius: 20, blur: 20, tint: const Color(0xAA29374D),
        child: Column(children: [
          Container(width: 76, height: 76,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
              ),
            child: const Stack(alignment: Alignment.center, children: [
              Icon(CupertinoIcons.doc_text, size: 51, color: Color(0xFFB9C7DC)),
              Positioned(bottom: 1, right: 0, child: Icon(CupertinoIcons.check_mark_circled, size: 27, color: Color(0xFF4DBB83))),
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
          SizedBox(width: double.infinity, height: 42, child: LiquidGlassSurface(
            radius: 21, blur: 16, tint: const Color(0xAA59677F),
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: const Size(0, 42),
              onPressed: () {
                AppLog.userAction('Открыт отчёт', 'Открыт журнал диагностики');
                Navigator.of(context).push(BookingPageRoute(builder: (_) => const DiagnosticsPage()));
              },
              child: const Text('Открыть отчёт', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          )),
          const SizedBox(height: 7),
          SizedBox(width: double.infinity, height: 40, child: LiquidGlassActionSurface(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              minimumSize: const Size(0, 40),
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
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(CupertinoIcons.mail, size: 16, color: Colors.white),
                SizedBox(width: 7),
                Text('Отправить отчёт', style: TextStyle(color: Colors.white, fontSize: 10)),
              ]),
            ),
          )),
        ]),
      ),
      const SizedBox(height: 18),
      const Text('Последние события', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty)
        const Text('Событий пока нет.', style: TextStyle(color: muted, fontSize: 10))
      else ...AppLog.events.take(3).map((event) => LiquidGlassSurface(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        radius: 13, blur: 13,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(CupertinoIcons.check_mark_circled, color: Color(0xFF4DBB83), size: 15),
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

class MarketMonitorPage extends StatefulWidget {
  const MarketMonitorPage({super.key});
  @override
  State<MarketMonitorPage> createState() => _MarketMonitorPageState();
}

class _MarketMonitorPageState extends State<MarketMonitorPage> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _sources = const [];
  List<Map<String, dynamic>> _observations = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized || BookingBackend.currentUser == null) {
      if (mounted) setState(() => _error = 'Войдите в аккаунт владельца и подключите Supabase для мониторинга.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await BookingBackend.requireOwnerAccount();
      final results = await Future.wait([
        BookingBackend.loadOwnerMarketSources(),
        BookingBackend.loadOwnerMarketObservations(),
      ]);
      _sources = results[0];
      _observations = results[1];
      AppLog.setIntegration('Owner market monitor',
        'LIVE · ${_sources.length} SOURCES · ${_observations.length} OBSERVATIONS');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Owner market monitor', 'LOAD ERROR', _error!);
      AppLog.add('Ошибка загрузки мониторинга рынка', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addSource() async {
    final name = _name.text.trim();
    final url = _url.text.trim();
    if (name.isEmpty || !url.startsWith('https://')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Укажи название конкурента и публичную HTTPS-ссылку на объявление.')));
      return;
    }
    setState(() => _loading = true);
    try {
      await BookingBackend.addMarketListingSource(sourceName: name, listingUrl: url);
      _name.clear();
      _url.clear();
      AppLog.userAction('Мониторинг рынка', 'Добавлен источник: $name · $url');
      await _load();
    } catch (e) {
      AppLog.add('Ошибка добавления источника рынка', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить источник: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Map<String, dynamic> source) async {
    setState(() => _loading = true);
    try {
      final result = await BookingBackend.runMarketPriceMonitor(source['id'].toString());
      AppLog.add('Агент мониторинга рынка проверил объявление',
        '${source['source_name']} · цена: ${(result['observation'] as Map?)?['observed_price'] ?? 'не найдена'}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Объявление проверено. Сверь период аренды и цену вручную.')));
      await _load();
    } catch (e) {
      AppLog.add('Ошибка агента мониторинга рынка', e.toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось проверить источник: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(18), children: [
    Row(children: [
      LiquidGlassIconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(CupertinoIcons.back)),
      const Expanded(child: Text('Агент мониторинга рынка', textAlign: TextAlign.center,
        style: TextStyle(fontFamily: null, fontSize: 17, fontWeight: FontWeight.w700))),
      LiquidGlassIconButton(onPressed: _loading ? null : _load, tooltip: 'Обновить', icon: const Icon(CupertinoIcons.refresh)),
    ]),
    const InfoPanel('Как работает агент',
      'Сохраняешь публичные объявления конкурентов, агент проверяет страницу и фиксирует найденную цену с датой, ссылкой и фрагментом доказательства. Он не меняет тарифы автоматически. Цена за сутки, вместимость и наличие требуют подтверждения, если источник не указывает их явно.'),
    const Text('ДОБАВИТЬ ОБЪЯВЛЕНИЕ', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    TextField(controller: _name, decoration: const InputDecoration(labelText: 'Название конкурента / площадки')),
    const SizedBox(height: 8),
    TextField(controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Публичная HTTPS-ссылка на объявление')),
    const SizedBox(height: 8),
    LiquidGlassActionSurface(
  child: FilledButton.icon(onPressed: _loading ? null : _addSource,
      icon: const Icon(CupertinoIcons.link), label: const Text('Сохранить источник'))
),
    const SizedBox(height: 15),
    const Text('ИСТОЧНИКИ ДЛЯ ПРОВЕРКИ', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
    if (_loading) const LinearProgressIndicator(),
    if (_error != null) InfoPanel('Мониторинг недоступен', _error!),
    if (_sources.isEmpty && !_loading) const InfoPanel('Источники пока не добавлены',
      'Добавь ссылку на публичное объявление квартиры/отеля. Автоматический поиск по всем сайтам без источников не запускается.'),
    ..._sources.map((source) => OwnerGlassCard(
      margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(source['source_name']?.toString() ?? 'Объявление', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        SelectableText(source['listing_url']?.toString() ?? '',
           maxLines: 2,
           style: const TextStyle(color: muted, fontSize: 9, height: 1.35)),
        Align(alignment: Alignment.centerRight, child: LiquidGlassActionSurface(
  child: OutlinedButton.icon(
          onPressed: _loading ? null : () => _run(source),
          icon: const Icon(CupertinoIcons.search, size: 15), label: const Text('Проверить сейчас'))
)),
      ]),
    )),
    const SizedBox(height: 15),
    const Text('ИСТОРИЯ НАБЛЮДЕНИЙ', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
    if (_observations.isEmpty) const InfoPanel('Наблюдений нет',
      'После проверки источника здесь появится зафиксированная цена, время, статус парсинга и доказательный фрагмент страницы.'),
    ..._observations.map((row) => OwnerGlassCard(
      margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(row['listing_title']?.toString() ?? 'Объявление',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        Text(row['observed_price'] is num
          ? '${_groupThousands((row['observed_price'] as num).toInt())} ${row['currency']} · период: ${row['price_period']}'
          : 'Цена не распознана · требуется ручная проверка',
          style: const TextStyle(color: muted, fontSize: 10)),
        Text('Достоверность парсинга: ${row['confidence']}% · ${row['observed_at']}',
          style: const TextStyle(color: muted, fontSize: 9)),
        if ((row['evidence_text']?.toString() ?? '').isNotEmpty)
          SelectableText('Фрагмент: ${row['evidence_text']}',
            style: const TextStyle(color: muted, fontSize: 9, height: 1.35)),
        if ((row['source_url']?.toString() ?? '').isNotEmpty)
          SelectableText(row['source_url'].toString(),
            maxLines: 2,
            style: const TextStyle(color: Color(0xFFB9D6FF), fontSize: 9, height: 1.35)),
      ]),
    )),
    const SizedBox(height: 10),
    const Text('Результаты автоматического извлечения — ориентировочные. Для сопоставления рынка нужно дополнительно нормализовать локацию, число гостей, даты, тип жилья, уборку и период аренды. Рекомендация по цене и автоприменение тарифа пока не включены.',
      style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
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
  List<Map<String, dynamic>> _agentRuns = const [];
  List<Map<String, dynamic>> _groceryOrders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.isInitialized) return;
    if (BookingBackend.currentUser == null) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Войдите в аккаунт в разделе «Профиль», чтобы загрузить серверные бронирования.';
      });
      AppLog.setIntegration('Guest reservations', 'AUTHENTICATION REQUIRED');
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        BookingBackend.loadMyReservations(),
        BookingBackend.loadGuestGroceryOrders(),
        BookingBackend.loadGuestShoppingAgentRuns(),
      ]);
      _remote = results[0];
      _groceryOrders = results[1];
      _agentRuns = results[2];
      AppLog.setIntegration('Guest reservations', 'LIVE · ${_remote.length} BOOKINGS · ${_groceryOrders.length} PRODUCT BASKETS · ${_agentRuns.length} PRICE ESTIMATES');
    } catch (e) {
      _error = e.toString();
      AppLog.setIntegration('Guest reservations', 'LOAD ERROR', _error!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    Row(children: [
      const Expanded(child: Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold))),
      LiquidGlassIconButton(onPressed: _load, tooltip: 'Обновить', icon: const Icon(CupertinoIcons.refresh)),
    ]),
    if (_loading) const LinearProgressIndicator(),
    if (_error != null) InfoPanel('Не удалось загрузить бронирования', _error!),
    if (_remote.isNotEmpty) ..._remote.map((row) {
      final total = row['total'] ?? '—';
      final currency = row['currency'] ?? '';
      final id = row['id'].toString();
      final apartment = row['apartments'];
      final apartmentName = apartment is Map
          ? apartment['title']?.toString() ?? 'Апартаменты'
          : 'Апартаменты';
      final services = (row['reservation_services'] as List? ?? const [])
          .whereType<Map>()
          .map((service) {
            final price = service['unit_price'] is num
                ? ' · ${_groupThousands((service['unit_price'] as num).toInt())} UZS'
                : '';
            final details = service['guest_details']?.toString() ?? '';
            return '${service['service_name'] ?? 'Услуга'} × ${service['quantity'] ?? 1}$price${details.isEmpty ? '' : '\n$details'}';
          }).toList(growable: false);
      final order = _groceryOrders.firstWhere(
        (entry) => entry['reservation_id']?.toString() == id,
        orElse: () => const <String, dynamic>{},
      );
      final productItems = (order['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => '${item['name']} × ${item['quantity']}')
          .join(' · ');
      final run = _agentRuns.firstWhere(
        (entry) => entry['reservation_id']?.toString() == id,
        orElse: () => const <String, dynamic>{},
      );
      final estimate = run['customer_estimate_total'] is num
          ? '${_groupThousands((run['customer_estimate_total'] as num).toInt())} UZS'
          : null;
      return LiquidGlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(apartmentName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 5),
          Text('Статус: ${ownerReservationStatusLabel(row['status'])}\nОплата: ${ownerPaymentStatusLabel(row['payment_status'])}\nЗаезд: ${row['check_in'] ?? '—'}\nВыезд: ${row['check_out'] ?? '—'}\nГостей: ${row['guest_count'] ?? '—'}\nИтого: $total $currency',
            style: const TextStyle(color: muted, fontSize: 11, height: 1.45)),
          if ((row['guest_note']?.toString() ?? '').trim().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 7),
              child: Text('Пожелания: ${row['guest_note']}',
                style: const TextStyle(color: muted, fontSize: 10, height: 1.4))),
          if (services.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8),
              child: Text('Дополнительные услуги:\n${services.join('\n')}',
                style: const TextStyle(color: muted, fontSize: 10, height: 1.4))),
          if (productItems.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8),
              child: Text('Магазин: $productItems${estimate == null ? '' : '\nОриентир по корзине: $estimate'}',
                style: const TextStyle(color: muted, fontSize: 10, height: 1.4))),
          if (row['payment_deadline_at'] != null && row['payment_status'] != 'paid')
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('Оплатить до: ${row['payment_deadline_at']} · срок 15 минут',
                style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 10, fontWeight: FontWeight.w600)),
            ),
          if (row['payment_status'] == 'paid')
            Align(alignment: Alignment.centerRight, child: LiquidGlassActionSurface(
  child: TextButton.icon(
              onPressed: () => Navigator.push(context, BookingPageRoute(
                builder: (_) => ReservationChatPage(reservationId: id, title: 'Чат с владельцем'))),
              icon: const Icon(CupertinoIcons.chat_bubble, size: 16),
              label: const Text('Чат с владельцем'),
            )
))
          else
            const Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Чат станет доступен после подтверждения оплаты',
                  style: TextStyle(color: muted, fontSize: 9)),
              ),
            ),
        ]),
      );
    }),
    if (_remote.isEmpty && widget.items.isEmpty && !_loading && _error == null)
      const InfoPanel('Бронирований пока нет', 'Выберите квартиру в разделе «Поиск». После оформления все бронирования и дополнительные услуги появятся здесь.'),
    if (widget.items.isNotEmpty) ...widget.items.map((entry) => InfoPanel(
      'Локальное бронирование · DEMO',
      entry,
    )),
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
    final changed = await showCupertinoDialog<bool>(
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
      LiquidGlassCard(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16),
          ),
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
            ? LiquidGlassActionSurface(
                child: FilledButton.icon(
                  onPressed: _openAuthentication,
                  icon: const Icon(CupertinoIcons.person),
                  label: const Text('Войти / Создать аккаунт'),
                ),
              )
            : LiquidGlassActionSurface(
  child: OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(CupertinoIcons.arrow_right_square),
                label: const Text('Выйти из аккаунта'),
              )
)),
        ]),
      ),
      const SizedBox(height: 12),
      ...(isOwnerBuild ? ['Тема оформления', 'Конфиденциальность'] : ['Личные данные', 'Избранные квартиры', 'Уведомления', 'Язык приложения', 'Тема оформления', 'Конфиденциальность', 'Поддержка']).map((e) => LiquidGlassCard(
        margin: const EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(16),
          
        ),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          minimumSize: const Size(0, 54),
          onPressed: e == 'Тема оформления'
            ? () => AppearanceController.showChooser(context)
            : e == 'Конфиденциальность'
              ? () => Navigator.of(context).push(BookingPageRoute(builder: (_) => const PrivacyPolicyPage()))
              : () => showCupertinoDialog<void>(context: context, builder: (dialogContext) => CupertinoAlertDialog(
                title: Text(e),
                content: Text(e == 'Язык приложения' ? 'Русский язык выбран. Дополнительные языки будут добавлены отдельно.' : e == 'Избранные квартиры' ? 'Синхронизация избранного ещё не подключена.' : e == 'Личные данные' ? 'Редактирование личных данных будет доступно после подключения профиля к форме настроек.' : e == 'Уведомления' ? 'Push-уведомления ещё не подключены.' : 'Связь с поддержкой будет доступна после настройки сервиса.'),
                actions: [CupertinoDialogAction(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))])),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e, style: const TextStyle(fontFamily: null, fontSize: 12,
                fontWeight: FontWeight.w600, color: Colors.white)),
              if (e == 'Тема оформления') ValueListenableBuilder<ThemeMode>(
                valueListenable: AppearanceController.mode,
                builder: (_, mode, __) => Text(
                  mode == ThemeMode.dark ? 'Тёмная' : mode == ThemeMode.light ? 'Светлая' : 'Как на устройстве',
                  style: const TextStyle(fontFamily: null, color: muted, fontSize: 10)),
              ),
            ])),
            const Icon(CupertinoIcons.chevron_right, color: muted, size: 17),
          ]),
        ),
      )),
      ValueListenableBuilder<bool>(
        valueListenable: AppLog.usageConsent,
        builder: (context, enabled, _) => LiquidGlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          radius: 16,
          child: Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
          value: enabled,
          onChanged: (value) => AppLog.setUsageConsent(value),
          secondary: const Icon(CupertinoIcons.lock_shield),
          title: const Text('Журнал действий'),
          subtitle: const Text('Запись действий приложения для диагностики. Включается только с вашего согласия; координаты касаний и нажатия клавиш не собираются.', style: TextStyle(color: muted, fontSize: 11)),
        )),
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: AppLog.automaticEmailConsent,
        builder: (context, enabled, _) => LiquidGlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          radius: 16,
          child: Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
          value: enabled,
          onChanged: (value) => AppLog.setAutomaticEmailConsent(value),
          secondary: const Icon(CupertinoIcons.envelope_badge),
          title: const Text('Автоматически отправлять отчёты'),
          subtitle: const Text('Не чаще одного раза в 24 часа после входа в аккаунт. Отправка на amiran.khalilov@yandex.com; можно отключить в любой момент.', style: TextStyle(color: muted, fontSize: 11)),
        )),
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
  StreamSubscription<AuthState>? _authSubscription;
  bool _awaitingEmailConfirmation = false;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  bool _showResendConfirmation = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _authSubscription = BookingBackend.client.auth.onAuthStateChange.listen((state) {
      if (!_awaitingEmailConfirmation ||
          state.event != AuthChangeEvent.signedIn ||
          state.session == null) {
        return;
      }
      _awaitingEmailConfirmation = false;
      AppLog.add(
        'Подтверждение email',
        'Supabase сообщил об успешном входе после возврата по ссылке; окно регистрации закрывается.',
      );
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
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
    setState(() {
      _busy = true;
      _error = null;
      _showResendConfirmation = false;
      _awaitingEmailConfirmation = false;
    });
    try {
      if (_createAccount) {
        final response = await BookingBackend.signUp(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
        );
        if (response.user?.identities?.isEmpty == true && response.session == null) {
          // Supabase returns an obfuscated user with no identities for an
          // already-registered, confirmed email. Do not claim that a new
          // account was created or that a fresh confirmation email was sent.
          setState(() {
            _awaitingEmailConfirmation = false;
            _error = 'Этот email уже зарегистрирован. Нажмите «Уже есть аккаунт» и войдите. Если пароль забыли, используйте восстановление пароля.';
            _showResendConfirmation = false;
          });
          return;
        }
        if (response.session == null) {
          setState(() {
            _awaitingEmailConfirmation = true;
            _error = 'Аккаунт создан. Подтвердите email по ссылке из письма. После подтверждения приложение выполнит вход автоматически.';
            _showResendConfirmation = true;
          });
          return;
        }
        if (isOwnerBuild) {
          final profile = await BookingBackend.loadCurrentProfile();
          if (profile == null || !const {'owner', 'admin'}.contains(profile.role)) {
            await BookingBackend.signOut();
            throw StateError('Сервер не подтвердил роль владельца. Доступ в Owner закрыт.');
          }
        }
      } else {
        await BookingBackend.signIn(email: _email.text, password: _password.text);
        if (isOwnerBuild) {
          try {
            final profile = await BookingBackend.loadCurrentProfile();
            if (profile == null || !const {'owner', 'admin'}.contains(profile.role)) {
              await BookingBackend.signOut();
              throw StateError('Этот аккаунт не имеет серверной роли владельца. Войдите с почтой владельца Booking Home.');
            }
          } catch (e) {
            if (BookingBackend.currentUser != null) await BookingBackend.signOut();
            rethrow;
          }
        }
      }
      AppLog.add('Авторизация', _createAccount ? 'Создан аккаунт' : 'Вход выполнен');
      unawaited(AppLog.sendAutomaticReportIfDue());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      final invalidCredentials =
          e.toString().toLowerCase().contains('invalid login credentials');
      setState(() {
        _error = e.toString().contains('серверной роли владельца')
            ? e.toString().replaceFirst('Bad state: ', '')
            : invalidCredentials
                ? 'Неверная электронная почта или пароль. Проверьте адрес, раскладку клавиатуры и регистр пароля.'
                : 'Ошибка авторизации: $e';
        _showResendConfirmation = false;
      });
      AppLog.add('Ошибка авторизации', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Сначала укажите электронную почту.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await BookingBackend.resendSignupConfirmation(email: email);
      setState(() {
        _error = 'Если для этого адреса ожидается подтверждение, новое письмо уже запрошено. Проверьте входящие и папку «Спам».';
        _showResendConfirmation = false;
      });
      AppLog.add('Повторное письмо подтверждения', 'Запрос отправлен');
    } catch (e) {
      setState(() => _error = 'Не удалось отправить письмо: $e');
      AppLog.add('Ошибка повторной отправки подтверждения', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
    child: LiquidGlassSurface(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      radius: 28,
      blur: 24,
      tint: const Color(0xE6253247),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * .78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(width: 36),
                Expanded(
                  child: Text(
                    _createAccount
                        ? (isOwnerBuild ? 'Регистрация владельца' : 'Создать аккаунт')
                        : isOwnerBuild ? 'Вход владельца Booking Home' : 'Вход гостя Booking Home',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: null,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    tooltip: 'Закрыть',
                    padding: EdgeInsets.zero,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(CupertinoIcons.xmark_circle_fill,
                      color: Color(0xBFFFFFFF), size: 24),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_createAccount) ...[
                      TextField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Имя'),
                      ),
                      const SizedBox(height: 9),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textCapitalization: TextCapitalization.none,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Электронная почта'),
                    ),
                    const SizedBox(height: 9),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      textCapitalization: TextCapitalization.none,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [_createAccount ? AutofillHints.newPassword : AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Пароль'),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 12)),
                      ),
                    if (_showResendConfirmation)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _busy ? null : _resendConfirmation,
                          icon: const Icon(CupertinoIcons.mail, size: 16),
                          label: const Text('Отправить письмо ещё раз'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  onPressed: _busy ? null : () => setState(() {
                    _createAccount = !_createAccount;
                    _error = null;
                    _showResendConfirmation = false;
                    _awaitingEmailConfirmation = false;
                  }),
                  child: Text(
                    _createAccount ? 'Уже есть аккаунт' : 'Создать аккаунт',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                LiquidGlassActionSurface(
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                      ? const SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(radius: 7))
                      : Text(_createAccount ? 'Зарегистрироваться' : 'Войти'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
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
        InfoPanel('Текущий режим приложения', 'Доступность серверных функций зависит от настроек Supabase и активной сессии. Если сервер не настроен, приложение показывает офлайн/демо-состояния. Реальная платёжная интеграция и push-уведомления не подтверждены; не вводите платёжные реквизиты в тестовой версии.'),
        InfoPanel('Журнал действий', 'Сбор пользовательских действий выключен по умолчанию. Он включается только переключателем «Журнал действий» в профиле. Сохраняются понятные действия внутри приложения, а не координаты касаний или сырые нажатия клавиш. Вы можете отключить сбор в любой момент.'),
        InfoPanel('Техническая диагностика', 'Технические ошибки сохраняются локально. Автоматическая отправка на amiran.khalilov@yandex.com выключена по умолчанию и включается отдельным переключателем. При включении отчёт отправляется не чаще раза в 24 часа после входа в аккаунт и только при доступном сервере; журнал действий добавляется только при отдельном согласии.'),
        InfoPanel('Данные и удаление', 'В приложении предусмотрена регистрация и вход через Supabase Auth при настроенном backend. Удаление аккаунта и связанных данных ещё не реализовано; перед выпуском потребуется отдельный безопасный процесс с учётом обязательного хранения записей.'),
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
  static const _emailConsentKey = 'booking_home_automatic_email_consent_v1';
  static const _emailLastSentKey = 'booking_home_automatic_email_last_sent_v1';
  static final ValueNotifier<bool> usageConsent = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> automaticEmailConsent = ValueNotifier<bool>(false);
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static final Map<String, String> integrations = {
    'Weather API': 'ECMWF IFS VIA OPEN-METEO · NO WEATHER API KEY',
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
      automaticEmailConsent.value = prefs.getBool(_emailConsentKey) ?? false;
    } catch (_) {}
  }
  static Future<void> setAutomaticEmailConsent(bool enabled) async {
    automaticEmailConsent.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_emailConsentKey, enabled);
      add('Согласие на автоматическую почту', enabled
          ? 'Пользователь разрешил автоматическую отправку отчётов'
          : 'Автоматическая отправка отключена');
      if (enabled) await sendAutomaticReportIfDue();
    } catch (e) {
      add('Ошибка сохранения согласия на автоматическую почту', e.toString());
    }
  }

  static Future<void> sendAutomaticReportIfDue() async {
    if (!automaticEmailConsent.value ||
        !BookingBackend.isInitialized ||
        BookingBackend.currentUser == null ||
        events.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final lastSent = prefs.getInt(_emailLastSentKey);
      if (lastSent != null &&
          now.millisecondsSinceEpoch - lastSent < const Duration(hours: 24).inMilliseconds) {
        return;
      }
      final views = WidgetsBinding.instance.platformDispatcher.views;
      final view = views.isEmpty ? null : views.first;
      final size = view == null ? Size.zero : Size(
        view.physicalSize.width / view.devicePixelRatio,
        view.physicalSize.height / view.devicePixelRatio,
      );
      final emailId = await BookingBackend.sendDiagnosticReport(report(size: size));
      await prefs.setInt(_emailLastSentKey, now.millisecondsSinceEpoch);
      add('Автоматический диагностический отчёт отправлен',
          'Адрес: $diagnosticsEmail · id=${emailId ?? 'not returned'}');
      setIntegration('Email delivery', 'AUTOMATIC REPORT ACCEPTED',
          'Maximum cadence: once per 24 hours.');
    } catch (e) {
      add('Ошибка автоматической отправки диагностического отчёта', e.toString());
      setIntegration('Email delivery', 'AUTOMATIC SEND ERROR', e.toString());
    }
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
      ..writeln('Automatic email consent: ${automaticEmailConsent.value ? 'ON' : 'OFF'}')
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
    return b.toString();  }
}

class GlobalDiagnosticsInput extends StatelessWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});

  // Raw pointer coordinates and key presses are deliberately not collected.
  // User activity is recorded only as meaningful in-app actions after consent.
  @override
  Widget build(BuildContext context) => child;
}

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  String _query = '';
  String _filter = 'all';

  bool _matchesFilter(String event) {
    if (_filter == 'all') return true;
    final lower = event.toLowerCase();
    if (_filter == 'errors') {
      return RegExp(r'ошибка|error|failed|exception|timeout').hasMatch(lower);
    }
    if (_filter == 'integrations') return lower.contains('integration status');
    return !RegExp(r'ошибка|error|failed|exception|timeout').hasMatch(lower) &&
        !lower.contains('integration status');
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final visibleEvents = isOwnerBuild
        ? AppLog.events.where((event) =>
            _matchesFilter(event) && event.toLowerCase().contains(_query.trim().toLowerCase()))
            .take(1000).toList(growable: false)
        : AppLog.events.take(40).toList(growable: false);

    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      Row(children: [
        const Expanded(child: Text('Отчёты и диагностика',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold))),
        if (isOwnerBuild)
          LiquidGlassIconButton(
            onPressed: () => setState(() {}),
            tooltip: 'Обновить журнал',
            icon: const Icon(CupertinoIcons.refresh),
          ),
      ]),
      const Text('Технический журнал Booking Home', style: TextStyle(color: muted)),
      const SizedBox(height: 16),
      InfoPanel('Устройство', AppLog.platformLabel),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Контекст приложения', 'Записываются версия ОС, локаль, роль сборки, размер экрана, интеграционные статусы и ошибки Flutter. Визуальное и производительное тестирование выполняется отдельно на iPhone и iPad.'),
      const SizedBox(height: 12),
      LiquidGlassActionSurface(
        child: FilledButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: AppLog.report(size: size)));
            AppLog.userAction('Экспорт отчёта', 'Отчёт скопирован в буфер обмена');
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.')),
            );
          },
          icon: const Icon(CupertinoIcons.doc_on_doc),
          label: const Text('Скопировать отчёт'),
          style: FilledButton.styleFrom(
            backgroundColor: appAccent, foregroundColor: bg, padding: const EdgeInsets.all(15)),
        ),
      ),
      const SizedBox(height: 9),
      LiquidGlassActionSurface(
        child: OutlinedButton.icon(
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
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Не удалось открыть почту: $e')));
            }
          },
          icon: const Icon(CupertinoIcons.mail),
          label: const Text('Отправить отчёт на почту'),
        ),
      ),
      const SizedBox(height: 12),
      const Text('Автоматическая отправка на amiran.khalilov@yandex.com выполняется не чаще раза в 24 часа только при отдельном согласии, активной учётной записи, подключённом сервере и настроенном почтовом провайдере. Кнопка ниже позволяет отправить отчёт вручную.',
        style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text(isOwnerBuild ? 'Журнал действий' : 'Последние действия',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
        if (isOwnerBuild)
          Text('${visibleEvents.length} / ${AppLog.events.length}',
            style: const TextStyle(color: muted, fontSize: 10)),
      ]),
      if (isOwnerBuild) ...[
        const SizedBox(height: 9),
        CupertinoSearchTextField(
          placeholder: 'Поиск по действию, ID или ошибке',
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 9),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: _filter,
            children: const {
              'all': Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('Все')),
              'errors': Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('Ошибки')),
              'other': Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('Действия')),
              'integrations': Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('Интеграции')),
            },
            onValueChanged: (value) {
              if (value != null) setState(() => _filter = value);
            },
          ),
        ),
      ],
      const SizedBox(height: 8),
      if (visibleEvents.isEmpty)
        Text(isOwnerBuild ? 'По выбранному фильтру событий нет.' : 'Событий пока нет.',
          style: const TextStyle(color: muted))
      else ...visibleEvents.map((event) => LiquidGlassSurface(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        radius: 13, blur: 12,
        child: Text(event, style: const TextStyle(color: muted, fontSize: 10, height: 1.35)),
      )),
    ]));
  }
}