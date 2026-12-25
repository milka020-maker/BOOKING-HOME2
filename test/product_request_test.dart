import 'package:flutter_test/flutter_test.dart';
import 'package:booking_home/main.dart';

void main() {
  test('product request parser splits items and preserves quantities', () {
    expect(
      parseProductRequestItems('Молоко x2, хлеб; яйца х12\nСоль'),
      [
        {'name': 'Молоко', 'quantity': 2},
        {'name': 'хлеб', 'quantity': 1},
        {'name': 'яйца', 'quantity': 12},
        {'name': 'Соль', 'quantity': 1},
      ],
    );
  });

  test('product request parser ignores empty entries', () {
    expect(parseProductRequestItems(' , ; \n '), isEmpty);
  });
}
