import 'package:booking_home/main.dart';
import 'package:booking_home/backend/booking_backend.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('booking RPC date serialization uses Tashkent midnight independent of device timezone', () {
    final localCalendarDate = DateTime(2027, 1, 10);
    final utcCalendarDate = DateTime.utc(2027, 1, 10);
    final expectedTashkentMidnightUtc = DateTime.utc(2027, 1, 9, 19);
    expect(bookingDateAtTashkentMidnightUtc(localCalendarDate), expectedTashkentMidnightUtc);
    expect(bookingDateAtTashkentMidnightUtc(utcCalendarDate), expectedTashkentMidnightUtc);
  });

  test('guest calendar allows today but rejects past dates regardless of current time', () {
    final now = DateTime(2027, 1, 10, 16, 45);
    expect(bookingDateIsSelectable(DateTime(2027, 1, 10), now), isTrue);
    expect(bookingDateIsSelectable(DateTime(2027, 1, 9), now), isFalse);
    expect(bookingDateIsSelectable(DateTime(2027, 1, 11), now), isTrue);
  });

  test('guest booking date range is limited to 30 nights in the calendar', () {
    final checkIn = DateTime(2027, 1, 1);
    expect(bookingStayWithinMaximumNights(checkIn, DateTime(2027, 1, 2)), isTrue);
    expect(bookingStayWithinMaximumNights(checkIn, DateTime(2027, 1, 31)), isTrue);
    expect(bookingStayWithinMaximumNights(checkIn, DateTime(2027, 2, 1)), isFalse);
    expect(bookingStayWithinMaximumNights(checkIn, checkIn), isFalse);
    expect(bookingStayWithinMaximumNights(DateTime(2027, 1,2), checkIn), isFalse);
  });

  test('owner realtime notifications are restricted to loaded paid reservations', () {
    const paidReservationIds = {'paid-owner-booking'};
    expect(ownerRealtimeEventIsVisible({
      'id': 'evt-paid',
      'reservation_id': 'paid-owner-booking',
    }, paidReservationIds), isTrue);
    expect(ownerRealtimeEventIsVisible({
      'id': 'evt-unpaid',
      'reservation_id': 'unpaid-booking',
    }, paidReservationIds), isFalse);
    expect(ownerRealtimeEventIsVisible({
      'id': 'evt-missing-reservation',
    }, paidReservationIds), isFalse);
    expect(ownerRealtimeEventIsVisible({
      'reservation_id': 'paid-owner-booking',
    }, paidReservationIds), isFalse);
  });

  test('owner grocery fulfillment event uses a readable journal label', () {
    expect(
      ownerReservationEventLabel('grocery_fulfillment_status_changed'),
      'Статус выполнения заказа продуктов обновлён',
    );
  });

  test('owner reservation event types use readable labels', () {
    expect(ownerReservationEventLabel('payment_confirmed'), 'Оплата подтверждена');
    expect(ownerReservationEventLabel('owner_status_changed'), 'Статус бронирования обновлён');
    expect(ownerReservationEventLabel('unknown_event'), 'unknown_event');
  });

  testWidgets('owner event journal shows an explicit offline state', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OwnerEventsPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('История событий'), findsOneWidget);
    expect(find.text('Журнал событий недоступен'), findsOneWidget);
    expect(find.textContaining('не подменяется демо-событиями'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('owner grocery fulfillment action only advances valid workflow states', () {
    expect(ownerGroceryFulfillmentNextStatus('pending'), 'preparing');
    expect(ownerGroceryFulfillmentNextStatus('preparing'), 'completed');
    expect(ownerGroceryFulfillmentNextStatus('completed'), isNull);
    expect(ownerGroceryFulfillmentNextStatus(null), isNull);
    expect(ownerGroceryFulfillmentNextStatus('unknown'), isNull);
  });

  test('owner grocery fulfillment status labels map to persisted workflow states', () {
    expect(ownerGroceryFulfillmentStatusLabel('pending'), 'Ожидает выполнения');
    expect(ownerGroceryFulfillmentStatusLabel('preparing'), 'В работе');
    expect(ownerGroceryFulfillmentStatusLabel('completed'), 'Выполнено');
    expect(ownerGroceryFulfillmentStatusLabel(null), 'Статус выполнения не указан');
  });

  test('owner grocery order status reflects the persisted backend state', () {
    expect(ownerGroceryOrderStatusLabel('requested'), 'К исполнению');
    expect(ownerGroceryOrderStatusLabel('cancelled'), 'Отменено');
    expect(ownerGroceryOrderStatusLabel('expired'), 'Истёк срок');
    expect(ownerGroceryOrderStatusLabel('unknown'), 'Статус не указан');
  });

  testWidgets('owner dashboard does not invent operational tasks without backend data',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OwnerPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('OptoGo'), findsOneWidget);
    expect(find.text('Кабинет владельца'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.house), findsAtLeastNWidgets(1));
    expect(find.text('Апартаменты'), findsOneWidget);
    expect(find.text('Брони в этом месяце'), findsOneWidget);
    expect(find.text('Рейтинг гостей'), findsOneWidget);
    expect(find.text('—'), findsAtLeastNWidgets(3));
    expect(find.text('Нет данных'), findsOneWidget);
    expect(find.text('БЫСТРЫЕ ДЕЙСТВИЯ'), findsOneWidget);
    expect(find.text('Заезд завтра'), findsNothing);
    expect(find.text('Выезд и уборка завтра'), findsNothing);
    expect(find.text('Транспортные запросы'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Мои апартаменты'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Мои апартаменты'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Последние события'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Последние события'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('ЗАДАЧИ И НАПОМИНАНИЯ'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Нет данных сервера').evaluate().isNotEmpty ||
          find.text('Предстоящих задач нет').evaluate().isNotEmpty,
      isTrue,
      reason: 'The task section must explain unavailable or empty live owner data.',
    );

    await tester.scrollUntilVisible(
      find.text('Мониторинг рынка'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Мониторинг рынка'), findsOneWidget);
  });

  testWidgets('owner reviews screen shows an explicit offline state without demo reviews',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OwnerReviewsPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Отзывы гостей'), findsOneWidget);
    expect(find.text('Отзывы недоступны'), findsOneWidget);
    expect(find.textContaining('Войдите в аккаунт владельца'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner service catalog never substitutes demo services for server data',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OwnerServicesPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Каталог услуг недоступен'), findsOneWidget);
    expect(find.textContaining('сервер'), findsAtLeastNWidgets(1));
    expect(find.text('Встреча и трансфер'), findsNothing);
    expect(find.text('Добавить услугу'), findsOneWidget);
  });

  testWidgets('owner calendar does not display fixed demo dates without backend',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: CalendarPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Календарь недоступен'), findsOneWidget);
    expect(find.textContaining('Календарь не подменяется демо-датами'), findsOneWidget);
    expect(find.text('Декабрь 2026 · DEMO'), findsNothing);
  });
}
