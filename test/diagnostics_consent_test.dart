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

  test('consent persists across AppLog initialization', () async {
    await AppLog.setUsageConsent(true);
    AppLog.usageConsent.value = false;
    await AppLog.init();
    expect(AppLog.usageConsent.value, isTrue);
  });
}
