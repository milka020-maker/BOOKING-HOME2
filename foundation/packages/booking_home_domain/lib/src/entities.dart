import 'dart:collection';

enum UserRole { guest, owner, admin }

enum ReservationStatus {
  requested,
  quoted,
  confirmed,
  preparing,
  readyForArrival,
  checkedIn,
  checkedOut,
  cancelled,
  declined,
  expired,
}

enum PaymentStatus {
  notRequired,
  unpaid,
  pending,
  paid,
  failed,
  refunded,
  partiallyRefunded,
}

enum ServiceCategory { transfer, driver, guide, cleaning, other }

enum ApprovalStatus { requested, approved, declined, completed }

enum QuoteStatus { draft, sent, accepted, rejected, expired, cancelled }

enum OwnerTaskStatus { pending, inProgress, done, blocked }

class Money {
  const Money({required this.amount, this.currency = 'UZS'})
      : assert(amount >= 0),
        assert(currency != '');

  /// Integer amount in the currency's configured display unit (UZS for this app).
  final int amount;
  final String currency;

  Money operator +(Money other) {
    _sameCurrency(other);
    return Money(amount: amount + other.amount, currency: currency);
  }

  Money operator -(Money other) {
    _sameCurrency(other);
    if (other.amount > amount) {
      throw ArgumentError('Money total cannot become negative.');
    }
    return Money(amount: amount - other.amount, currency: currency);
  }

  void _sameCurrency(Money other) {
    if (currency != other.currency) {
      throw ArgumentError('Currency mismatch: $currency / ${other.currency}');
    }
  }
}

class StayPeriod {
  StayPeriod({required this.checkIn, required this.checkOut}) {
    if (!checkOut.isAfter(checkIn)) {
      throw ArgumentError('Check-out must be after check-in.');
    }
  }

  final DateTime checkIn;
  final DateTime checkOut;

  int get nights => DateTime.utc(checkOut.year, checkOut.month, checkOut.day)
      .difference(DateTime.utc(checkIn.year, checkIn.month, checkIn.day))
      .inDays;

  bool overlaps(StayPeriod other) =>
      checkIn.isBefore(other.checkOut) && other.checkIn.isBefore(checkOut);
}

class ApartmentPhoto {
  const ApartmentPhoto({
    required this.id,
    required this.storagePath,
    required this.position,
    this.caption = '',
  });

  final String id;
  final String storagePath;
  final int position;
  final String caption;
}

class Apartment {
  Apartment({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.city,
    required this.description,
    required this.nightlyPrice,
    required this.maxGuests,
    required List<ApartmentPhoto> photos,
    this.address,
    this.isActive = false,
    List<String> amenities = const [],
    this.ratingAverage = 0,
    this.reviewCount = 0,
  })  : photos = UnmodifiableListView(List<ApartmentPhoto>.of(photos)),
        amenities = UnmodifiableListView(List<String>.of(amenities)) {
    if (id.isEmpty || ownerId.isEmpty || title.trim().isEmpty) {
      throw ArgumentError('Apartment identity and title are required.');
    }
    if (maxGuests < 1) throw ArgumentError('maxGuests must be positive.');
    if (ratingAverage < 0 || ratingAverage > 5 || reviewCount < 0) {
      throw ArgumentError('Invalid apartment rating aggregate.');
    }
  }

  final String id;
  final String ownerId;
  final String title;
  final String city;
  final String description;
  final String? address;
  final Money nightlyPrice;
  final int maxGuests;
  final bool isActive;
  final List<ApartmentPhoto> photos;
  final List<String> amenities;
  final double ratingAverage;
  final int reviewCount;
}

class BookingDraft {
  const BookingDraft({
    required this.apartmentId,
    required this.period,
    required this.guestCount,
    this.guestNote = '',
  });

  final String apartmentId;
  final StayPeriod period;
  final int guestCount;
  final String guestNote;
}

class BookingPriceSnapshot {
  const BookingPriceSnapshot({
    required this.nightlyRate,
    required this.nights,
    required this.accommodationTotal,
    required this.servicesTotal,
    required this.grandTotal,
    required this.createdAt,
  });

  final Money nightlyRate;
  final int nights;
  final Money accommodationTotal;
  final Money servicesTotal;
  final Money grandTotal;
  final DateTime createdAt;
}

class Booking {
  const Booking({
    required this.id,
    required this.apartmentId,
    required this.guestId,
    required this.period,
    required this.guestCount,
    required this.status,
    required this.paymentStatus,
    required this.price,
    required this.createdAt,
    this.ownerNote = '',
    this.guestNote = '',
    this.paymentDeadline,
  });

  final String id;
  final String apartmentId;
  final String guestId;
  final StayPeriod period;
  final int guestCount;
  final ReservationStatus status;
  final PaymentStatus paymentStatus;
  final BookingPriceSnapshot price;
  final DateTime createdAt;
  final DateTime? paymentDeadline;
  final String guestNote;
  final String ownerNote;
}

class OwnerQuote {
  const OwnerQuote({
    required this.id,
    required this.bookingId,
    required this.ownerId,
    required this.amount,
    required this.status,
    required this.expiresAt,
    required this.createdAt,
    this.note = '',
  });

  final String id;
  final String bookingId;
  final String ownerId;
  final Money amount;
  final QuoteStatus status;
  final DateTime expiresAt;
  final DateTime createdAt;
  final String note;

  bool get isExpired => !DateTime.now().isBefore(expiresAt);
}

class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.bookingId,
    required this.category,
    required this.status,
    required this.createdAt,
    this.scheduledAt,
    this.pickupLocation,
    this.destination,
    this.providerGenderPreference,
    this.details = '',
    this.price,
  });

  final String id;
  final String bookingId;
  final ServiceCategory category;
  final ApprovalStatus status;
  final DateTime createdAt;
  final DateTime? scheduledAt;
  final String? pickupLocation;
  final String? destination;
  final String? providerGenderPreference;
  final String details;
  final Money? price;
}

class ProductQuote {
  const ProductQuote({
    required this.id,
    required this.bookingId,
    required this.customerTotal,
    required this.status,
    required this.expiresAt,
    required this.includedInBooking,
  });

  final String id;
  final String bookingId;

  /// Guest-safe amount only. Supplier/base cost and markup are deliberately
  /// excluded from this domain projection.
  final Money customerTotal;
  final QuoteStatus status;
  final DateTime expiresAt;
  final bool includedInBooking;
}

class ApartmentReview {
  const ApartmentReview({
    required this.id,
    required this.apartmentId,
    required this.guestId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  }) : assert(rating >= 1 && rating <= 5);

  final String id;
  final String apartmentId;
  final String guestId;
  final int rating;
  final String comment;
  final DateTime createdAt;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.attachmentPath,
    this.readAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final String? attachmentPath;
  final DateTime? readAt;
}

class OwnerTask {
  const OwnerTask({
    required this.id,
    required this.bookingId,
    required this.ownerId,
    required this.title,
    required this.dueAt,
    required this.status,
    this.details = '',
  });

  final String id;
  final String bookingId;
  final String ownerId;
  final String title;
  final DateTime dueAt;
  final OwnerTaskStatus status;
  final String details;
}

class DiagnosticEvent {
  const DiagnosticEvent({
    required this.id,
    required this.eventName,
    required this.occurredAt,
    required this.outcome,
    required this.appVersion,
    required this.platform,
    this.userId,
    this.screen,
    this.correlationId,
    this.errorCode,
    this.message,
    this.context = const {},
  });

  final String id;
  final String eventName;
  final DateTime occurredAt;
  final String outcome;
  final String appVersion;
  final String platform;
  final String? userId;
  final String? screen;
  final String? correlationId;
  final String? errorCode;
  final String? message;
  final Map<String, Object?> context;
}
