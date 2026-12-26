import 'package:booking_home/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home weather chip shows the supplied current weather and opens forecast',
      (tester) async {
    var openedForecast = false;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeWeatherChip(
          onTap: () => openedForecast = true,
          loadWeather: () async => const HomeWeatherSnapshot(
            temperature: 18,
            code: 0,
            isDay: true,
          ) as HomeWeatherSnapshot?,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('+18°'), findsOneWidget);
    expect(find.text('Бухара'), findsOneWidget);
    expect(find.text('☀️'), findsOneWidget);

    await tester.tap(find.byWidgetPredicate((widget) =>
        widget is GestureDetector && widget.onTap != null));
    expect(openedForecast, isTrue);
  });

  testWidgets('home weather chip renders a negative temperature correctly',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeWeatherChip(
          onTap: () {},
          loadWeather: () async => const HomeWeatherSnapshot(
            temperature: -3,
            code: 71,
            isDay: true,
          ) as HomeWeatherSnapshot?,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('-3°'), findsOneWidget);
    expect(find.text('🌨️'), findsOneWidget);
  });
}
