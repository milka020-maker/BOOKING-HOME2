import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/backend/booking_backend.dart';

void main() {
  test('Guest email confirmation redirects to the registered iOS app callback', () {
    final redirect = Uri.parse(BookingBackend.authRedirectUrl);

    expect(redirect.scheme, 'com.bookinghome.app.guest');
    expect(redirect.host, 'login-callback');
    expect(redirect.path, '/');
  });
}
