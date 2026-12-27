import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  test('the active app role uses its approved accent color', () {
    if (isOwnerBuild) {
      expect(appAccent, ownerAppleGreen);
    } else {
      expect(appAccent, guestAccent);
    }
  });
}
