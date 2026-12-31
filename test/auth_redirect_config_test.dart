import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/backend/booking_backend.dart';

void main() {
  test('email confirmation redirects to the callback registered for the active app role', () {
    final redirect = Uri.parse(BookingBackend.authRedirectUrl);
    final expectedScheme = BookingBackend.isOwnerBuildRedirect
        ? 'com.bookinghome.app.owner'
        : 'com.bookinghome.app.guest';

    expect(redirect.scheme, expectedScheme);
    expect(redirect.host, 'login-callback');
    expect(redirect.path, '/');
  });
}
