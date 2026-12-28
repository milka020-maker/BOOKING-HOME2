import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:booking_home/main.dart';

void main() {
  testWidgets('Guest Home renders the approved Liquid Glass hero, weather and four apartment cards',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: Scaffold(
        body: GuestPage(
          wide: false,
          items: stays,
          loading: false,
          onBook: (_) {},
          onQuickBook: (_) {},
          onWeatherTap: () {},
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Частные апартаменты\nв Узбекистане'), findsOneWidget);
    expect(find.text('Комфортное проживание в Бухаре'), findsOneWidget);
    expect(find.byType(HomeWeatherChip), findsOneWidget);
    expect(find.byType(StayCard), findsNWidgets(4));
    expect(find.text('Забронировать'), findsNWidgets(4));
    expect(find.byType(LiquidGlassContainer), findsAtLeastNWidgets(8));
    expect(find.byType(BackdropFilter), findsNothing,
        reason: 'Guest Home must use native Liquid Glass controls, not a BackdropFilter imitation.');
    expect(tester.takeException(), isNull);
  });
}
