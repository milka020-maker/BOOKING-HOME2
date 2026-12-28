import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:booking_home/main.dart';

void main() {
  test('the active app role uses its approved accent color', () {
    if (isOwnerBuild) {
      expect(appAccent, ownerAppleGreen);
    } else {
      expect(appAccent, guestAccent);
    }
  });

  testWidgets('the owner navigation renders its selected destination in green', (tester) async {
    if (!isOwnerBuild) return;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BookingApp());
    await tester.pumpAndSettle();

    final bar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(bar.tint, ownerAppleGreen);
    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Брони'), findsOneWidget);
    expect(find.text('Сервисы'), findsOneWidget);
    expect(find.text('Отчёты'), findsOneWidget);
    expect(find.text('Профиль'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('owner wide navigation uses native Liquid Glass selected state', (tester) async {
    if (!isOwnerBuild) return;
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BookingApp());
    await tester.pumpAndSettle();

    expect(find.text('Главная'), findsOneWidget);
    expect(find.byType(CNTabBar), findsNothing);
    expect(find.byType(LiquidGlassContainer), findsWidgets);
    expect(
      find.byWidgetPredicate((widget) =>
          widget is Icon &&
          widget.icon == CupertinoIcons.house &&
          widget.color == ownerAppleGreen),
      findsAtLeastNWidgets(1),
    );
    expect(tester.takeException(), isNull);
  });

}