import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  testWidgets('Booking Home Premium renders across iPhone and iPad sizes without framework errors', (tester) async {
    final sizes = <Size>[
      const Size(390, 844),
      const Size(430, 932),
      const Size(1024, 1366),
    ];
    for (final size in sizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const BookingApp(isTv: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Layout error at $size');
      expect(find.text('BOOKING HOME'), findsOneWidget);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
