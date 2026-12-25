import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  testWidgets('guest primary navigation contains the five approved destinations', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BookingApp(isTv: false));
    await tester.pump();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Поиск'), findsOneWidget);
    expect(find.text('Погода'), findsOneWidget);
    expect(find.text('Брони'), findsOneWidget);
    expect(find.text('Профиль'), findsOneWidget);
    expect(find.text('Отчёты'), findsOneWidget);
    expect(find.text('Диагностика'), findsNothing);
  });

  testWidgets('profile opens the in-app privacy disclosure', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BookingApp(isTv: false));
    await tester.pump();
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
