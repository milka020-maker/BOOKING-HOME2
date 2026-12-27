import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const requiredAssets = <String>[
    'assets/backgrounds/booking-home-background.jpg',
    'assets/backgrounds/weather-background.jpg',
    'assets/backgrounds/Welcom_gost.JPG',
    'assets/backgrounds/booking-home-background.jpg',
    'assets/services/transfer-car.jpg',
    'assets/services/guide-man.JPG',
    'assets/services/guide-woman.JPG',
    'assets/apartments/apartment-1-main.JPG',
    'assets/apartments/apartment-1-2.JPG',
    'assets/apartments/apartment-1-3.JPG',
    'assets/apartments/apartment-1-interior.JPG',
    'assets/apartments/apartment-2-main.JPG',
    'assets/apartments/apartment-2-2.JPG',
    'assets/apartments/apartment-2-3.JPG',
    'assets/apartments/apartment-2-interior.JPG',
    'assets/apartments/apartment-3-main.JPG',
    'assets/apartments/apartment-3-2.JPG',
    'assets/apartments/apartment-3-3.JPG',
    'assets/apartments/apartment-3-interior.JPG',
    'assets/apartments/apartment-4-main.JPG',
    'assets/apartments/apartment-4-2.JPG',
    'assets/apartments/apartment-4-3.JPG',
    'assets/apartments/apartment-4-interior.JPG',
  ];

  test('all approved original photography assets are bundled with exact case', () async {
    for (final path in requiredAssets) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(0), reason: 'Asset should exist and contain image data: $path');
    }
  });
}
