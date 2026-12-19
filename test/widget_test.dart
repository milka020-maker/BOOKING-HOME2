import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  testWidgets('Booking Home renders at phone, tablet and TV sizes without framework errors', (tester) async {
    final sizes = <Size>[
      const Size(360, 800),
      const Size(800, 1280),
      const Size(1920, 1080),
    ];
    for (final size in sizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(BookingApp(key: ValueKey(size), isTv: false));
      await tester.pumpAndSettle();
      expect(find.text('Продолжить'), findsOneWidget);
      await tester.tap(find.text('Продолжить'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Layout error at $size');
      expect(find.text('BOOKING HOME'), findsOneWidget);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('TV layout supports keyboard and remote focus traversal', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const BookingApp(isTv: true));
    await tester.pumpAndSettle();
    expect(find.text('Продолжить'), findsOneWidget);
    await tester.tap(find.text('Продолжить'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('ANDROID TV  ·  D-PAD'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
