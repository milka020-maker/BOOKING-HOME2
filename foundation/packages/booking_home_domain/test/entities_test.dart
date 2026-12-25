import 'package:booking_home_domain/booking_home_domain.dart';
import 'package:test/test.dart';

void main() {
  group('StayPeriod', () {
    final start = DateTime.utc(2027, 1, 10);
    final middle = DateTime.utc(2027, 1, 12);
    final end = DateTime.utc(2027, 1, 14);

    test('calculates nights and detects overlapping periods', () {
      final first = StayPeriod(checkIn: start, checkOut: end);
      final second = StayPeriod(checkIn: middle, checkOut: DateTime.utc(2027, 1, 16));
      final adjacent = StayPeriod(checkIn: end, checkOut: DateTime.utc(2027, 1, 16));

      expect(first.nights, 4);
      expect(first.overlaps(second), isTrue);
      expect(first.overlaps(adjacent), isFalse);
    });

    test('rejects zero-length and reversed stays', () {
      expect(
        () => StayPeriod(checkIn: start, checkOut: start),
        throwsArgumentError,
      );
      expect(
        () => StayPeriod(checkIn: end, checkOut: start),
        throwsArgumentError,
      );
    });
  });

  group('Money', () {
    test('adds only matching currencies', () {
      final total = const Money(amount: 100000) + const Money(amount: 25000);
      expect(total.amount, 125000);
      expect(total.currency, 'UZS');
      expect(
        () => const Money(amount: 100, currency: 'UZS') +
            const Money(amount: 100, currency: 'USD'),
        throwsArgumentError,
      );
    });

    test('does not permit a negative total', () {
      expect(
        () => const Money(amount: 10) - const Money(amount: 11),
        throwsArgumentError,
      );
    });
  });

  test('Apartment exposes immutable photo and amenity collections', () {
    final sourcePhotos = <ApartmentPhoto>[
      const ApartmentPhoto(id: 'p1', storagePath: 'apartments/a/p1.jpg', position: 0),
    ];
    final sourceAmenities = <String>['Wi-Fi'];
    final apartment = Apartment(
      id: 'a1',
      ownerId: 'owner1',
      title: 'Courtyard apartment',
      city: 'Bukhara',
      description: 'Test',
      nightlyPrice: const Money(amount: 500000),
      maxGuests: 2,
      photos: sourcePhotos,
      amenities: sourceAmenities,
    );

    sourcePhotos.clear();
    sourceAmenities.add('Pool');

    expect(apartment.photos, hasLength(1));
    expect(apartment.amenities, ['Wi-Fi']);
    expect(
      () => apartment.photos.add(
        const ApartmentPhoto(id: 'p2', storagePath: 'apartments/a/p2.jpg', position: 1),
      ),
      throwsUnsupportedError,
    );
  });
}
