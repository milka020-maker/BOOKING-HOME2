import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:booking_home/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppLog.events.clear();
    AppLog.usageConsent.value = false;
    await AppLog.init();
    AppLog.events.clear();
  });

  test('semantic user actions are not stored before consent', () {
    AppLog.userAction('Навигация', 'Открыт раздел');
    expect(AppLog.events, isEmpty);
  });

  test('semantic user actions are stored after explicit consent', () async {
    await AppLog.setUsageConsent(true);
    AppLog.userAction('Навигация', 'Открыт раздел');
    expect(AppLog.events.any((event) => event.contains('Навигация')), isTrue);
  });

  test('diagnostic events redact credentials and email addresses', () {
    AppLog.add('Backend error', 'authorization=secret-token Bearer access-token api_key=private-key user@example.com');
    final event = AppLog.events.single;
    expect(event, isNot(contains('secret-token')));
    expect(event, isNot(contains('access-token')));
    expect(event, isNot(contains('private-key')));
    expect(event, isNot(contains('user@example.com')));
    expect(event, contains('[REDACTED]'));
    expect(event, contains('[EMAIL REDACTED]'));
  });

  test('automatic email consent persists independently from action logging consent', () async {
    await AppLog.setUsageConsent(false);
    await AppLog.setAutomaticEmailConsent(true);

    expect(AppLog.usageConsent.value, isFalse);
    expect(AppLog.automaticEmailConsent.value, isTrue);

    await AppLog.init();
    expect(AppLog.automaticEmailConsent.value, isTrue);
  });

  test('consent persists across AppLog initialization', () async {
    await AppLog.setUsageConsent(true);
    AppLog.usageConsent.value = false;
    await AppLog.init();
    expect(AppLog.usageConsent.value, isTrue);
  });
}
