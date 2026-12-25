import 'package:booking_home_domain/booking_home_domain.dart';

abstract interface class AuthRepository {
  Stream<String?> get userIdChanges;
  Future<UserRole?> currentRole();
  Future<void> signInWithEmail(String email, String password);
  Future<void> signOut();
}

abstract interface class ApartmentRepository {
  Future<List<Apartment>> search({
    required String city,
    required StayPeriod period,
    required int guestCount,
  });
  Future<Apartment?> getById(String apartmentId);
  Future<void> save(Apartment apartment);
  Future<void> reorderPhotos(String apartmentId, List<String> photoIds);
}

abstract interface class BookingRepository {
  Future<String> createHold(BookingDraft draft);
  Future<void> releaseHold(String holdId);
  Future<Booking> submitRequest(String holdId);
  Future<void> ownerRespond(String bookingId, bool accept, {String note = ''});
  Future<void> respondToQuote(String quoteId, bool accept);
  Stream<Booking> watchBooking(String bookingId);
  Future<List<Booking>> guestBookings();
  Future<List<Booking>> ownerBookings();
}

abstract interface class ServiceRepository {
  Future<List<ServiceRequest>> requestsForBooking(String bookingId);
  Future<ServiceRequest> createRequest(ServiceRequest request);
  Future<void> ownerSetApproval(String requestId, ApprovalStatus status);
}

abstract interface class ProductProvider {
  Future<ProductQuote> quoteBasket({
    required String bookingId,
    required List<Map<String, Object?>> items,
  });
  Future<bool> isAvailable(String providerProductId);
}

abstract interface class PaymentGateway {
  Future<Uri> createCheckout({
    required String bookingId,
    required Money amount,
    required String idempotencyKey,
  });
  Future<PaymentStatus> refreshStatus(String paymentId);
}

abstract interface class WeatherProvider {
  Future<Map<String, Object?>> forecast({
    required double latitude,
    required double longitude,
    required int days,
  });
}

abstract interface class ReviewRepository {
  Future<List<ApartmentReview>> forApartment(String apartmentId);
  Future<void> submit(ApartmentReview review);
}

abstract interface class ChatRepository {
  Stream<List<ChatMessage>> watchConversation(String conversationId);
  Future<ChatMessage> send(ChatMessage message);
  Future<void> markRead(String conversationId, DateTime through);
}

abstract interface class OwnerTaskRepository {
  Future<List<OwnerTask>> dueTasks({DateTime? from, DateTime? to});
  Future<void> complete(String taskId);
}

abstract interface class DiagnosticsRepository {
  Future<void> record(DiagnosticEvent event);
  Future<String> createReport({DateTime? from, DateTime? to});
  Future<void> requestEmailDelivery(String reportId);
}

abstract interface class MarketPriceRepository {
  Future<List<Map<String, Object?>>> observations({
    required String city,
    required StayPeriod period,
    required int guests,
  });
}
