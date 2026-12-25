import 'package:booking_home/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('owner dashboard does not invent operational tasks without backend data',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OwnerPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Нет данных сервера'), findsOneWidget);
    expect(find.textContaining('Сервер не настроен'), findsOneWidget);
    expect(find.text('Заезд завтра'), findsNothing);
    expect(find.text('Выезд и уборка завтра'), findsNothing);
    expect(find.text('Транспортные запросы'), findsNothing);
    expect(find.text('Мои апартаменты'), findsOneWidget);
    expect(find.text('Мониторинг рынка'), findsOneWidget);
  });
}
