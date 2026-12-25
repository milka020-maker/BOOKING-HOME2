import 'package:booking_home/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('weather forecast covers a full seven-day week', () {
    expect(weatherForecastDays, 7);
  });

  group('weatherEmojiForCode', () {
    test('maps clear weather to day and night symbols', () {
      expect(weatherEmojiForCode(0), '☀️');
      expect(weatherEmojiForCode(0, isDay: false), '🌙');
    });

    test('maps clouds and fog', () {
      expect(weatherEmojiForCode(1), '🌤️');
      expect(weatherEmojiForCode(2), '🌥️');
      expect(weatherEmojiForCode(3), '☁️');
      expect(weatherEmojiForCode(45), '🌫️');
      expect(weatherEmojiForCode(48), '🌫️');
    });

    test('maps drizzle, rain, snow and thunderstorms', () {
      expect(weatherEmojiForCode(51), '🌦️');
      expect(weatherEmojiForCode(61), '🌧️');
      expect(weatherEmojiForCode(82), '🌧️');
      expect(weatherEmojiForCode(71), '🌨️');
      expect(weatherEmojiForCode(86), '🌨️');
      expect(weatherEmojiForCode(95), '⛈️');
      expect(weatherEmojiForCode(99), '⛈️');
    });

    test('uses a safe cloud fallback for unknown codes', () {
      expect(weatherEmojiForCode(999), '☁️');
    });
  });
}
