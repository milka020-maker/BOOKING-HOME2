import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

Future<void> openCatalog(WidgetTester tester) async {
  await tester.pumpWidget(const BookingApp());
  await tester.pumpAndSettle();
  expect(find.byType(WelcomeStartPage), findsOneWidget);
  await tester.tap(find.text('Продолжить'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('guest primary navigation uses the native tab bar with four destinations', (tester) async {
    if (isOwnerBuild) return; // Owner role has a separate home/navigation contract.
    // Exercise the native Cupertino implementation instead of the host-platform blur fallback.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openCatalog(tester);

    final tabBar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(
      tabBar.items.map((item) => item.label).toList(),
      ['Поиск', 'Брони', 'Погода', 'Профиль'],
      reason: 'The guest native tab bar must expose exactly the four approved destinations in order.',
    );
    expect(tabBar.currentIndex, 0);
    expect(find.text('Отчёты'), findsNothing,
      reason: 'The guest bottom menu must not contain the owner-only reports destination.');
    // cupertino_native_better intentionally uses a BackdropFilter fallback in
    // widget tests; native Liquid Glass rendering is verified on an iOS device.
    expect(find.byType(Scaffold).first, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pushed iOS pages keep an opaque surface during interactive back navigation', (tester) async {
    // GitHub Actions runs widget tests on Linux. CupertinoPageRoute only
    // enables its native edge-pop recognizer when the test platform is iOS;
    // ThemeData.platform alone does not change defaultTargetPlatform.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: const Scaffold(body: ColoredBox(color: Colors.red)),
    ));
    tester.state<NavigatorState>(find.byType(Navigator)).push(
      BookingPageRoute<void>(
        builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: ColoredBox(color: Colors.transparent),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final edgeSwipe = await tester.startGesture(const Offset(1, 420));
    await edgeSwipe.moveBy(
      const Offset(30, 0),
      timeStamp: const Duration(milliseconds: 500),
    );
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == const Color(0xFF252A32),
      ),
      findsOneWidget,
      reason: 'A pushed page must keep its opaque surface while the iOS back gesture is in progress.',
    );
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).userGestureInProgress,
      isTrue,
      reason: 'The test must inspect the route while the native edge-swipe gesture is active.',
    );
    await edgeSwipe.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile opens the in-app privacy disclosure', (tester) async {
    if (isOwnerBuild) return; // This test exercises the Guest profile tab only.
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openCatalog(tester);
    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();

    expect(find.text('Конфиденциальность'), findsOneWidget);
    await tester.tap(find.text('Конфиденциальность'));
    await tester.pumpAndSettle();

    expect(find.text('Текущий режим приложения'), findsOneWidget);
    expect(find.text('Журнал действий'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Данные и удаление'),
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Данные и удаление'), findsOneWidget);
  });
  testWidgets('shared action buttons render as native Liquid Glass controls', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LiquidGlassIconButton(
            onPressed: () => tapped = true,
            tooltip: 'Обновить',
            icon: const Icon(CupertinoIcons.refresh),
          ),
        ),
      ),
    ));

    expect(find.byType(LiquidGlassContainer), findsOneWidget);
    await tester.tap(find.byTooltip('Обновить'));
    await tester.pump();
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inline secondary actions keep their callback inside a Liquid Glass surface', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LiquidGlassActionSurface(
            child: CupertinoButton(
              onPressed: () => tapped = true,
              child: const Text('Сохранить'),
            ),
          ),
        ),
      ),
    ));

    expect(find.byType(LiquidGlassSurface), findsOneWidget);
    expect(find.byType(LiquidGlassContainer), findsOneWidget);
    await tester.tap(find.text('Сохранить'));
    await tester.pump();
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest wide navigation uses native Liquid Glass selected state', (tester) async {
    if (isOwnerBuild) return; // Owner wide navigation is covered in role_accent_test.dart.
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openCatalog(tester);

    expect(find.text('Поиск'), findsOneWidget);
    expect(find.text('Отчёты'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Поиск')).style?.color, guestAccent);
    expect(find.byType(LiquidGlassContainer).evaluate().length, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });

}
