import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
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
  testWidgets('guest primary navigation contains the five approved destinations in the glass capsule', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openCatalog(tester);

    // The approved guest navigation is now a custom glass capsule, not
    // Flutter's legacy CupertinoTabBar. Verify the actual rendered capsule.
    for (final label in ['Поиск', 'Погода', 'Брони', 'Профиль', 'Отчёты']) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(BackdropFilter)),
        findsOneWidget,
        reason: '$label must be rendered inside the glass navigation capsule',
      );
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(CupertinoContextMenu)),
        findsOneWidget,
        reason: '$label must expose the native iOS long-press glass menu',
      );
    }

    final capsule = find.ancestor(
      of: find.text('Поиск'),
      matching: find.byType(BackdropFilter),
    );
    expect(capsule, findsOneWidget);
    for (final icon in [
      CupertinoIcons.search,
      CupertinoIcons.cloud_sun,
      CupertinoIcons.calendar,
      CupertinoIcons.person,
      CupertinoIcons.doc_text,
    ]) {
      expect(
        find.descendant(of: capsule, matching: find.byIcon(icon)),
        findsOneWidget,
        reason: '$icon must be the navigation icon, not an action icon elsewhere on the page',
      );
    }
    expect(find.text('Диагностика'), findsNothing);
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
}
