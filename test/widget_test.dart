import 'package:material_ui/material_ui.dart';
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
      await tester.pumpWidget(BookingApp(key: ValueKey(size)));
      await tester.pumpAndSettle();

      if (!isOwnerBuild) {
        expect(find.byType(WelcomeStartPage), findsOneWidget);
        expect(find.text('Продолжить'), findsOneWidget);
        await tester.tap(find.text('Продолжить'));
        await tester.pumpAndSettle();
        expect(find.text('Поиск'), findsOneWidget);
      } else {
        expect(find.text('Профиль'), findsOneWidget);
      }

      expect(tester.takeException(), isNull, reason: 'Layout error at $size');
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
