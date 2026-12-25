import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  testWidgets('guest primary navigation contains the five approved destinations', (tester) async {
    await tester.view.setPhysicalSize(const Size(1170, 2532));
    await tester.view.setDevicePixelRatio(3);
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
}
