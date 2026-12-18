import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:booking_home/adaptive_layout.dart';
import 'package:booking_home/main.dart';
import 'package:booking_home/weather_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'booking_home_guest_welcome_seen_v1': true});
  });

  test('adaptive policy preserves phone design and separates tablet/TV navigation', () {
    final phone = BookingAdaptiveSpec.from(size: const Size(360, 800), isTv: false);
    expect(phone.formFactor, BookingFormFactor.phone);
    expect(phone.wideContent, isFalse);
    expect(phone.useNavigationRail, isFalse);
    expect(phone.horizontalPageInset, 18);

    final tablet = BookingAdaptiveSpec.from(size: const Size(800, 1280), isTv: false);
    expect(tablet.formFactor, BookingFormFactor.tablet);
    expect(tablet.wideContent, isTrue);
    expect(tablet.useNavigationRail, isFalse);
    expect(tablet.horizontalPageInset, 18);

    final tv = BookingAdaptiveSpec.from(size: const Size(1920, 1080), isTv: true);
    expect(tv.formFactor, BookingFormFactor.tv);
    expect(tv.wideContent, isTrue);
    expect(tv.useNavigationRail, isTrue);
    expect(tv.horizontalPageInset, 48);
    expect(tv.contentMaxWidth, 1180);
  });

  testWidgets('Booking Home renders at phone, tablet and TV sizes without framework errors', (tester) async {
    final sizes = <Size>[
      const Size(360, 800),
      const Size(800, 1280),
      const Size(1920, 1080),
    ];
    for (final size in sizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const BookingApp(isTv: false));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'Layout error at $size');
      expect(find.text('BOOKING HOME'), findsAtLeastNWidgets(1));
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('TV layout exposes D-pad navigation', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const BookingApp(isTv: true));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('ANDROID TV  ·  D-PAD'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('TV remote Select/OK activates the focused control', (tester) async {
    var activated = false;
    await tester.pumpWidget(
      TvRemoteShortcutLayer(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: InkWell(
                autofocus: true,
                onTap: () => activated = true,
                child: const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Remote-select target'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(activated, isTrue);
  });
  test('diagnostic sanitizer removes secrets and contact details', () {
    final sanitized = AppLog.safe(
      'email: guest@example.com; phone: +998 90 123 45 67; token=secret-token; password: hidden',
    );
    expect(sanitized, contains('[EMAIL]'));
    expect(sanitized, contains('[PHONE]'));
    expect(sanitized, isNot(contains('secret-token')));
    expect(sanitized, isNot(contains('hidden')));
  });

  test('weather service maps Open-Meteo weather codes', () {
    expect(OpenMeteoWeatherService.condition(0), 'clear');
    expect(OpenMeteoWeatherService.condition(3), 'overcast');
    expect(OpenMeteoWeatherService.condition(61), 'light-rain');
    expect(OpenMeteoWeatherService.condition(95), 'thunderstorm');
  });

}
