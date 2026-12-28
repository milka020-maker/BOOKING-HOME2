import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  test('demo catalog keeps visible star ratings for all apartments', () {
    expect(stays.every((item) => item.details.contains('·')), isTrue);
  });

  const stay = Stay(
    'Апартаменты Registan',
    'Бухара · ул. Регистан',
    500000,
    r'$50',
    '4.9 · 124 отзыва',
    Color(0xFF253B5D),
    'assets/apartments/apartment-1-main.JPG',
  );

  testWidgets('Apartment details opens from a listing and exposes booking action', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: ApartmentDetailsPage(stay: stay, onBook: () {}),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Апартаменты Registan'), findsOneWidget);
    expect(find.text('Галерея'), findsOneWidget);
    expect(find.text('Описание'), findsOneWidget);
    expect(find.text('Забронировать'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('apartment photo opens full-screen, swipes within its own gallery and closes', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: ApartmentDetailsPage(stay: stay, onBook: () {}),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();

    expect(find.byType(ApartmentPhotoViewer), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    await tester.drag(find.byType(PageView).last, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 4'), findsOneWidget);

    await tester.drag(find.byType(PageView).last, const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(find.byType(ApartmentPhotoViewer), findsNothing);
    expect(find.text('Забронировать'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Apartment reviews destination does not fabricate review content', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: ApartmentReviewsPage(stay: stay),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Отзывы гостей'), findsOneWidget);
    expect(find.textContaining('вымышленные имена'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Booking flow opens service details and preserves selected driver service', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    String? saved;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: BookingPage(stay: stay, onSave: (value) => saved = value),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Бронирование'), findsOneWidget);
    expect(find.text('Выберите даты'), findsOneWidget);
    expect(find.text('Дополнительные услуги'), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsNWidgets(3));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Продолжить'));
    await tester.pumpAndSettle();
    final servicePage = find.byType(ServiceDetailsPage);
    expect(find.descendant(of: servicePage, matching: find.text('Детали сервиса')), findsOneWidget);
    expect(find.descendant(of: servicePage, matching: find.text('Гид')), findsOneWidget);
    expect(find.descendant(of: servicePage, matching: find.text('Магазин')), findsOneWidget);
    expect(find.descendant(of: servicePage, matching: find.byType(CupertinoSwitch)), findsWidgets);
    expect(find.descendant(of: servicePage, matching: find.byType(Switch)), findsNothing);

    await tester.tap(find.descendant(of: servicePage, matching: find.byType(CupertinoSwitch)).first);
    await tester.pumpAndSettle();
    final pickupDateButton = find.widgetWithText(CupertinoButton, 'Выбрать дату').first;
    // The service form is taller than the test viewport; scroll its content into view.
    await tester.scrollUntilVisible(
      pickupDateButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(pickupDateButton);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(find.widgetWithText(CupertinoActionSheetAction, 'Готово'));
    await tester.pumpAndSettle();
    final pickupTimeButton = find.widgetWithText(CupertinoButton, 'Выбрать время').first;
    await tester.ensureVisible(pickupTimeButton);
    await tester.pumpAndSettle();
    await tester.tap(pickupTimeButton);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(find.widgetWithText(CupertinoActionSheetAction, 'Готово'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved, contains('Встреча и трансфер'));
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Appearance setting exposes exactly the three approved choices', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => AppearanceController.showChooser(context),
          child: const Text('Открыть тему'),
        ),
      )),
    ));
    await tester.tap(find.text('Открыть тему'));
    await tester.pumpAndSettle();

    expect(find.text('Тёмная'), findsOneWidget);
    expect(find.text('Светлая'), findsOneWidget);
    expect(find.text('Как на устройстве'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
