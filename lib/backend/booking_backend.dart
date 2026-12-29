import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase boundary for Booking Home Premium.
///
/// Configure at launch with:
/// --dart-define=SUPABASE_URL=https://<project>.supabase.co
/// --dart-define=SUPABASE_ANON_KEY=<public-anon-key>
///
/// Never put a service-role key, payment secret, or provider credential in the app.
/// Converts a calendar date to the UTC instant representing midnight in
/// the app's fixed booking timezone (Asia/Tashkent, UTC+05:00). This avoids
/// shifting the requested stay dates when the device timezone differs.
DateTime bookingDateAtTashkentMidnightUtc(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).subtract(const Duration(hours: 5));

class BookingBackend {
  BookingBackend._();

  static const String _urlOverride = String.fromEnvironment('SUPABASE_URL');
  static final String _url = _urlOverride.isNotEmpty
      ? _urlOverride
      : 'https://qgzgihycyvqgltnbfyte.supabase.co';
  static const String _anonKeyOverride = String.fromEnvironment('SUPABASE_ANON_KEY');
  static final String _anonKey = _anonKeyOverride.isNotEmpty
      ? _anonKeyOverride
      : 'sb_publishable_Q_IG2wDGsQn9MiRTr0Qyeg_TdnObX1v';

  static bool _initialized = false;
  static bool _initializationAttempted = false;

  static bool get isConfigured => _url.startsWith('https://') && _anonKey.isNotEmpty;
  static bool get isInitialized => _initialized;
  static User? get currentUser =>
      _initialized ? Supabase.instance.client.auth.currentUser : null;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError('Booking Home backend is not initialized.');
    }
    return Supabase.instance.client;
  }

  /// Returns false when deployment configuration is absent or initialization fails.
  /// The caller must keep the app in clearly labelled demo/offline mode in that case.
  static Future<bool> initialize() async {
    if (_initialized) return true;
    if (_initializationAttempted) return false;
    _initializationAttempted = true;
    if (!isConfigured) return false;

    try {
      await Supabase.initialize(url: _url, anonKey: _anonKey);
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    _requireInitialized();
    return client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static const String authRedirectUrl =
      'com.bookinghome.app.guest://login-callback/';

  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String displayName,
  }) {
    _requireInitialized();
    return client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: authRedirectUrl,
      data: {'display_name': displayName.trim()},
    );
  }

  static Future<void> resendSignupConfirmation({
    required String email,
  }) async {
    _requireInitialized();
    await client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
      emailRedirectTo: authRedirectUrl,
    );
  }

  static Future<String?> sendDiagnosticReport(String report) async {
    _requireAuthenticated();
    final response = await client.functions.invoke(
      'send-diagnostic-report',
      body: {'report': report, 'consent': true},
    );
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Diagnostic email function returned HTTP ${response.status}.');
    }
    final data = response.data;
    if (data is! Map || data['sent'] != true) {
      throw StateError('Email provider did not confirm report delivery.');
    }
    return data['email_id'] as String?;
  }

  static Future<void> signOut() async {
    _requireInitialized();
    await client.auth.signOut();
  }

  static Future<Map<String, dynamic>> loadEcmwfWeatherForecast({
    required double latitude,
    required double longitude,
    int days = 7,
  }) async {
    _requireInitialized();
    final response = await client.functions.invoke(
      'yandex-weather',
      body: {'latitude': latitude, 'longitude': longitude, 'days': days},
    );
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('ECMWF forecast returned HTTP ${response.status}.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['source'] != 'ecmwf' || data['current'] is! num || data['days'] is! List) {
      throw StateError('ECMWF forecast returned an invalid forecast payload.');
    }
    return data;
  }

  static Future<List<BookingApartment>> loadActiveApartments() async {
    _requireInitialized();
    final rows = await client
        .from('apartments')
        .select('id, owner_id, title, description, nightly_price, currency, max_guests, apartment_reviews(rating), apartment_photos(storage_path, sort_order), apartment_amenities(amenity_key, label)')
        .eq('active', true)
        .order('title');
    return (rows as List<dynamic>)
        .map((row) => BookingApartment.fromMap(row as Map<String, dynamic>))
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadApartmentUnavailablePeriods({
    required String apartmentId,
    required DateTime from,
    required DateTime to,
  }) async {
    _requireInitialized();
    String dateOnly(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final rows = await client.rpc('guest_list_apartment_unavailable_periods', params: {
      'p_apartment_id': apartmentId,
      'p_from': dateOnly(from),
      'p_to': dateOnly(to),
    });
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadApartmentPhotos(String apartmentId) async {
    _requireInitialized();
    final rows = await client
        .from('apartment_photos')
        .select('id, storage_path, sort_order')
        .eq('apartment_id', apartmentId)
        .order('sort_order')
        .order('created_at');
    return (rows as List<dynamic>).map((row) {
      final item = Map<String, dynamic>.from(row as Map);
      item['url'] = client.storage.from('booking-home-apartments')
          .getPublicUrl(item['storage_path'] as String);
      return item;
    }).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadApartmentAmenities(String apartmentId) async {
    _requireInitialized();
    final rows = await client
        .from('apartment_amenities')
        .select('amenity_key, label')
        .eq('apartment_id', apartmentId)
        .order('label');
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<String> uploadOwnerApartmentPhoto({
    required String apartmentId,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    await requireOwnerAccount();
    if (bytes.isEmpty || bytes.length > 12 * 1024 * 1024) {
      throw ArgumentError('Фото должно быть не пустым и не превышать 12 МБ.');
    }
    if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(contentType)) {
      throw ArgumentError('Поддерживаются только JPEG, PNG и WebP.');
    }
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$apartmentId/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    final storage = client.storage.from('booking-home-apartments');
    await storage.uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false));
    try {
      await client.from('apartment_photos').insert({
        'apartment_id': apartmentId,
        'storage_path': path,
        'sort_order': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {
      await storage.remove([path]);
      rethrow;
    }
    return storage.getPublicUrl(path);
  }

  static Future<void> deleteOwnerApartmentPhoto({
    required String photoId,
    required String storagePath,
  }) async {
    await requireOwnerAccount();
    await client.storage.from('booking-home-apartments').remove([storagePath]);
    await client.from('apartment_photos').delete().eq('id', photoId);
  }

  static Future<int> reorderOwnerApartmentPhotos({
    required String apartmentId,
    required List<String> photoIds,
  }) async {
    await requireOwnerAccount();
    final result = await client.rpc('owner_reorder_apartment_photos', params: {
      'p_apartment_id': apartmentId,
      'p_photo_ids': photoIds,
    });
    if (result is! num) throw StateError('Photo order update returned an invalid result.');
    return result.toInt();
  }

  static Future<int> replaceOwnerApartmentAmenities({
    required String apartmentId,
    required List<Map<String, String>> amenities,
  }) async {
    await requireOwnerAccount();
    final result = await client.rpc('owner_replace_apartment_amenities', params: {
      'p_apartment_id': apartmentId,
      'p_amenities': amenities,
    });
    if (result is! num) {
      throw StateError('The amenity update returned an invalid result.');
    }
    return result.toInt();
  }

  static Future<String> createGroceryOrder({
    required String reservationId,
    required List<Map<String, Object?>> items,
  }) async {
    _requireAuthenticated();
    final result = await client.rpc('guest_create_grocery_order', params: {
      'p_reservation_id': reservationId,
      'p_items': items,
    });
    if (result is! String) throw StateError('Product request returned an invalid ID.');
    return result;
  }

  static Future<List<Map<String, dynamic>>> loadGuestGroceryOrders() async {
    _requireAuthenticated();
    final rows = await client.rpc('guest_list_grocery_orders');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerGroceryOrders() async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_grocery_orders');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<String> updateOwnerGroceryFulfillmentStatus({
    required String orderId,
    required String status,
  }) async {
    await requireOwnerAccount();
    if (!const {'pending', 'preparing', 'completed'}.contains(status)) {
      throw ArgumentError('Недопустимый статус выполнения заказа.');
    }
    final result = await client.rpc('owner_update_grocery_fulfillment_status', params: {
      'p_order_id': orderId,
      'p_status': status,
    });
    if (result is! String || result != status) {
      throw StateError('Сервер не подтвердил изменение статуса заказа.');
    }
    return result;
  }

  static Future<Map<String, dynamic>> runShoppingPriceAgent({
    required String reservationId,
    required String groceryOrderId,
    required List<Map<String, Object?>> items,
  }) async {
    _requireAuthenticated();
    final response = await client.functions.invoke('booking-home-price-agent', body: {
      'mode': 'shopping',
      'reservation_id': reservationId,
      'grocery_order_id': groceryOrderId,
      'items': items,
    });
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('Shopping agent returned HTTP ${response.status}.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    return data;
  }

  static Future<List<Map<String, dynamic>>> loadGuestShoppingAgentRuns() async {
    _requireAuthenticated();
    final rows = await client.rpc('guest_list_shopping_agent_runs');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerShoppingAgentRuns() async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_shopping_agent_runs');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<String> addMarketListingSource({
    required String sourceName,
    required String listingUrl,
    String? apartmentId,
  }) async {
    await requireOwnerAccount();
    final result = await client.rpc('owner_add_market_listing_source', params: {
      'p_source_name': sourceName,
      'p_listing_url': listingUrl,
      'p_apartment_id': apartmentId,
    });
    if (result is! String) throw StateError('Market source was not saved.');
    return result;
  }

  static Future<Map<String, dynamic>> runMarketPriceMonitor(String sourceId) async {
    await requireOwnerAccount();
    final response = await client.functions.invoke('booking-home-price-agent', body: {
      'mode': 'monitor',
      'source_id': sourceId,
    });
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('Market monitor returned HTTP ${response.status}.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerMarketSources() async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_market_sources');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerMarketObservations() async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_market_observations');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<BookingService>> loadAvailableServices(String ownerId) async {
    _requireInitialized();
    final rows = await client
        .from('service_catalog')
        .select('id, name, price')
        .eq('enabled', true)
        .or('owner_id.is.null,owner_id.eq.$ownerId');
    return (rows as List<dynamic>)
        .map((row) => BookingService.fromMap(row as Map<String, dynamic>))
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadApartmentReviews(String apartmentId) async {
    _requireInitialized();
    final rows = await client
        .from('apartment_reviews')
        .select('id, rating, comment, guest_display_name, created_at')
        .eq('apartment_id', apartmentId)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<bool> canReviewApartment(String apartmentId) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'guest_can_review_apartment',
      params: {'p_apartment_id': apartmentId},
    );
    return result == true;
  }

  static Future<String?> reviewableReservationId(String apartmentId) async {
    _requireAuthenticated();
    final reservations = await client
        .from('reservations')
        .select('id')
        .eq('apartment_id', apartmentId)
        .eq('guest_id', currentUser!.id)
        .eq('status', 'checked_out')
        .order('check_out', ascending: false);
    final submitted = await client
        .from('apartment_reviews')
        .select('reservation_id')
        .eq('guest_id', currentUser!.id);
    final reviewedIds = (submitted as List<dynamic>)
        .map((row) => (row as Map<String, dynamic>)['reservation_id'].toString())
        .toSet();
    for (final row in reservations as List<dynamic>) {
      final id = (row as Map<String, dynamic>)['id'].toString();
      if (!reviewedIds.contains(id)) return id;
    }
    return null;
  }

  static Future<String> submitApartmentReview({
    required String reservationId,
    required int rating,
    required String comment,
  }) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'guest_submit_apartment_review',
      params: {
        'p_reservation_id': reservationId,
        'p_rating': rating,
        'p_comment': comment.trim(),
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('The review service returned no review ID.');
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> loadMyReservations() async {
    _requireAuthenticated();
    final rows = await client
        .from('reservations')
        .select('id, apartment_id, check_in, check_out, guest_count, status, total, currency, payment_status, payment_deadline_at, guest_note, apartments(title), reservation_services(service_name, quantity, unit_price, guest_details)')
        .eq('guest_id', currentUser!.id)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<void> requireOwnerAccount() async {
    _requireAuthenticated();
    final row = await client
        .from('profiles')
        .select('role')
        .eq('id', currentUser!.id)
        .maybeSingle();
    if (row == null || !const {'owner', 'admin'}.contains(row['role'])) {
      throw StateError('Для кабинета владельца требуется аккаунт с серверной ролью owner или admin.');
    }
  }

  static Future<BookingProfile?> loadCurrentProfile() async {
    _requireAuthenticated();
    final row = await client
        .from('profiles')
        .select('id, role, display_name, phone')
        .eq('id', currentUser!.id)
        .maybeSingle();
    return row == null ? null : BookingProfile.fromMap(row);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerApartments() async {
    await requireOwnerAccount();
    final rows = await client
        .from('apartments')
        .select('id, title, description, nightly_price, currency, max_guests, active')
        .eq('owner_id', currentUser!.id)
        .order('title');
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerServices() async {
    await requireOwnerAccount();
    final rows = await client
        .from('service_catalog')
        .select('id, owner_id, name, description, price, currency, enabled, created_at')
        .eq('owner_id', currentUser!.id)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<String> createOwnerService({
    required String name,
    required String description,
    required int price,
  }) async {
    await requireOwnerAccount();
    if (name.trim().length < 2 || name.trim().length > 100 ||
        description.trim().length > 2000 || price < 0 || price > 1000000000) {
      throw ArgumentError('Проверьте название, описание и цену услуги.');
    }
    final row = await client.from('service_catalog').insert({
      'owner_id': currentUser!.id,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'currency': 'UZS',
      'enabled': true,
    }).select('id').single();
    return row['id'].toString();
  }

  static Future<void> updateOwnerService({
    required String serviceId,
    required String name,
    required String description,
    required int price,
    required bool enabled,
  }) async {
    await requireOwnerAccount();
    if (name.trim().length < 2 || name.trim().length > 100 ||
        description.trim().length > 2000 || price < 0 || price > 1000000000) {
      throw ArgumentError('Проверьте название, описание и цену услуги.');
    }
    final rows = await client.from('service_catalog').update({
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'enabled': enabled,
    }).eq('id', serviceId).eq('owner_id', currentUser!.id).select('id');
    if (rows.isEmpty) {
      throw StateError('Услуга не найдена или не принадлежит владельцу.');
    }
  }

  static Future<List<Map<String, dynamic>>> loadOwnerUnavailablePeriods(String apartmentId) async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_apartment_unavailable_periods', params: {
      'p_apartment_id': apartmentId,
    });
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerBlockedDates(String apartmentId) async {
    await requireOwnerAccount();
    final rows = await client.rpc('owner_list_apartment_blocked_dates', params: {
      'p_apartment_id': apartmentId,
    });
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  static Future<String> addOwnerBlockedDateRange({
    required String apartmentId,
    required DateTime startDate,
    required DateTime endDate,
    String reason = 'Закрыто владельцем',
  }) async {
    await requireOwnerAccount();
    String dateOnly(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final result = await client.rpc('owner_add_apartment_blocked_dates', params: {
      'p_apartment_id': apartmentId,
      'p_start_date': dateOnly(startDate),
      'p_end_date': dateOnly(endDate),
      'p_reason': reason,
    });
    if (result is! String || result.isEmpty) throw StateError('Blocked date range was not saved.');
    return result;
  }

  static Future<void> removeOwnerBlockedDateRange(String blockId) async {
    await requireOwnerAccount();
    await client.rpc('owner_remove_apartment_blocked_dates', params: {
      'p_block_id': blockId,
    });
  }

  static Future<void> updateOwnerApartment({
    required String apartmentId,
    required String title,
    required String description,
    required int nightlyPrice,
    required int maxGuests,
  }) async {
    await requireOwnerAccount();
    await client.rpc(
      'owner_update_apartment_listing_details',
      params: {
        'p_apartment_id': apartmentId,
        'p_title': title.trim(),
        'p_description': description.trim(),
        'p_nightly_price': nightlyPrice,
        'p_max_guests': maxGuests,
      },
    );
  }

  static Future<List<int>> loadOwnerReviewRatings() async {
    await requireOwnerAccount();
    final rows = await client
        .from('apartment_reviews')
        .select('rating, apartments!inner(owner_id)')
        .eq('apartments.owner_id', currentUser!.id);
    return (rows as List<dynamic>)
        .map((row) => (row as Map<String, dynamic>)['rating'] as int)
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerReviews() async {
    await requireOwnerAccount();
    final rows = await client
        .from('apartment_reviews')
        .select('id, reservation_id, guest_display_name, rating, comment, created_at, apartments!inner(title, owner_id)')
        .eq('apartments.owner_id', currentUser!.id)
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerReservations() async {
    await requireOwnerAccount();
    final rows = await client
        .from('reservations')
        .select('id, apartment_id, guest_id, created_at, check_in, check_out, guest_count, status, payment_status, total, currency, guest_note, apartments!inner(title, owner_id), reservation_services(service_name, quantity, unit_price, guest_details)')
        .eq('apartments.owner_id', currentUser!.id)
        .eq('payment_status', 'paid')
        .inFilter('status', ['confirmed', 'preparing', 'ready_for_arrival', 'checked_in', 'checked_out'])
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerReservationEvents({
    required List<String> reservationIds,
  }) async {
    await requireOwnerAccount();
    if (reservationIds.isEmpty) return const [];
    final rows = await client
        .from('reservation_events')
        .select('id, reservation_id, actor_id, event_type, message, created_at')
        .inFilter('reservation_id', reservationIds.take(200).toList(growable: false))
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<Stream<List<Map<String, dynamic>>>> watchOwnerReservationEvents() async {
    await requireOwnerAccount();
    return client
        .from('reservation_events')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }

  static Future<List<Map<String, dynamic>>> loadOwnerTasks() async {
    await requireOwnerAccount();
    final rows = await client
        .from('reservation_tasks')
        .select('id, reservation_id, title, details, due_at, status, completed_at')
        .eq('owner_id', currentUser!.id)
        .order('due_at');
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  static Future<void> completeOwnerTask(String taskId) async {
    await requireOwnerAccount();
    await client.rpc('owner_complete_reservation_task', params: {
      'p_task_id': taskId,
    });
  }

  static Future<String> createReservation({
    required String apartmentId,
    required DateTime checkIn,
    required DateTime checkOut,
    required int guestCount,
    String guestNote = '',
  }) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'guest_create_reservation',
      params: {
        'p_apartment_id': apartmentId,
        'p_check_in': bookingDateAtTashkentMidnightUtc(checkIn).toIso8601String(),
        'p_check_out': bookingDateAtTashkentMidnightUtc(checkOut).toIso8601String(),
        'p_guest_count': guestCount,
        'p_guest_note': guestNote.trim(),
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('The booking service returned no reservation ID.');
    }
    return result;
  }

  static Future<String> createReservationWithServices({
    required String apartmentId,
    required DateTime checkIn,
    required DateTime checkOut,
    required int guestCount,
    String guestNote = '',
    required List<Map<String, dynamic>> items,
  }) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'guest_create_reservation_with_services',
      params: {
        'p_apartment_id': apartmentId,
        'p_check_in': bookingDateAtTashkentMidnightUtc(checkIn).toIso8601String(),
        'p_check_out': bookingDateAtTashkentMidnightUtc(checkOut).toIso8601String(),
        'p_guest_count': guestCount,
        'p_guest_note': guestNote.trim(),
        'p_items': items,
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('The atomic booking service returned no reservation ID.');
    }
    return result;
  }

  static Future<int> selectReservationServices({
    required String reservationId,
    required List<Map<String, dynamic>> items,
  }) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'guest_select_reservation_services',
      params: {'p_reservation_id': reservationId, 'p_items': items},
    );
    if (result is! num) {
      throw StateError('The service selection returned an invalid total.');
    }
    return result.toInt();
  }

  static Future<void> updateReservationStatus({
    required String reservationId,
    required String status,
    String? ownerNote,
  }) async {
    await requireOwnerAccount();
    await client.rpc(
      'owner_update_reservation_status',
      params: {
        'p_reservation_id': reservationId,
        'p_status': status,
        'p_owner_note': ownerNote,
      },
    );
  }

  static Future<String> sendReservationMessage({
    required String reservationId,
    required String body,
  }) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'reservation_send_message',
      params: {'p_reservation_id': reservationId, 'p_body': body.trim()},
    );
    if (result is! String || result.isEmpty) {
      throw StateError('The chat service returned no message ID.');
    }
    return result;
  }

  static Future<int> markConversationRead(String conversationId) async {
    _requireAuthenticated();
    final result = await client.rpc(
      'reservation_mark_messages_read',
      params: {'p_conversation_id': conversationId},
    );
    if (result is! num) {
      throw StateError('The chat service returned an invalid read count.');
    }
    return result.toInt();
  }

  static Stream<List<Map<String, dynamic>>> watchConversationMessages(
    String conversationId,
  ) {
    _requireAuthenticated();
    return client
        .from('reservation_messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at');
  }

  static Future<Map<String, dynamic>?> loadConversation(
    String reservationId,
  ) async {
    _requireAuthenticated();
    return client
        .from('reservation_conversations')
        .select('id, reservation_id, guest_id, owner_id, created_at, last_message_at')
        .eq('reservation_id', reservationId)
        .maybeSingle();
  }

  static void _requireInitialized() {
    if (!_initialized) {
      throw StateError(
        'Сервер Booking Home не настроен. Нужны SUPABASE_URL и SUPABASE_ANON_KEY.',
      );
    }
  }

  static void _requireAuthenticated() {
    _requireInitialized();
    if (currentUser == null) {
      throw StateError('Для этой операции необходимо войти в аккаунт.');
    }
  }
}

class BookingService {
  final String id;
  final String name;
  final int price;

  const BookingService({
    required this.id,
    required this.name,
    required this.price,
  });

  factory BookingService.fromMap(Map<String, dynamic> row) => BookingService(
        id: row['id'] as String,
        name: row['name'] as String? ?? '',
        price: (row['price'] as num?)?.round() ?? 0,
      );
}

class BookingApartment {
  final String id;
  final String title;
  final String description;
  final String ownerId;
  final int nightlyPrice;
  final String currency;
  final int maxGuests;
  final double? rating;
  final int reviewCount;
  final List<String> photoUrls;
  final List<Map<String, String>> amenities;

  const BookingApartment({
    required this.id,
    required this.title,
    required this.description,
    required this.ownerId,
    required this.nightlyPrice,
    required this.currency,
    required this.maxGuests,
    this.rating,
    this.reviewCount = 0,
    this.photoUrls = const [],
    this.amenities = const [],
  });

  factory BookingApartment.fromMap(Map<String, dynamic> row) {
    final reviews = (row['apartment_reviews'] as List<dynamic>?) ?? const [];
    final ratings = reviews
        .whereType<Map>()
        .map((review) => review['rating'])
        .whereType<num>()
        .toList(growable: false);
    final average = ratings.isEmpty
        ? null
        : ratings.fold<double>(0, (sum, value) => sum + value.toDouble()) / ratings.length;
    final photos = (row['apartment_photos'] as List<dynamic>?) ?? const [];
    final amenities = (row['apartment_amenities'] as List<dynamic>?) ?? const [];
    final sortedPhotos = photos.whereType<Map>().toList()
      ..sort((a, b) => ((a['sort_order'] as num?)?.toInt() ?? 0)
          .compareTo((b['sort_order'] as num?)?.toInt() ?? 0));
    return BookingApartment(
      id: row['id'] as String,
      title: row['title'] as String? ?? 'Апартаменты',
      description: row['description'] as String? ?? '',
      ownerId: row['owner_id'] as String,
      nightlyPrice: (row['nightly_price'] as num?)?.round() ?? 0,
      currency: row['currency'] as String? ?? 'UZS',
      maxGuests: (row['max_guests'] as num?)?.toInt() ?? 1,
      rating: average,
      reviewCount: ratings.length,
      photoUrls: sortedPhotos.map((photo) => BookingBackend.client.storage
          .from('booking-home-apartments')
          .getPublicUrl(photo['storage_path'] as String)).toList(growable: false),
      amenities: amenities.whereType<Map>().map((item) => <String, String>{
        'key': item['amenity_key']?.toString() ?? '',
        'label': item['label']?.toString() ?? '',
      }).toList(growable: false),
    );
  }
}

class BookingProfile {
  final String id;
  final String role;
  final String displayName;
  final String? phone;

  const BookingProfile({
    required this.id,
    required this.role,
    required this.displayName,
    this.phone,
  });

  factory BookingProfile.fromMap(Map<String, dynamic> row) => BookingProfile(
        id: row['id'] as String,
        role: row['role'] as String? ?? 'guest',
        displayName: row['display_name'] as String? ?? '',
        phone: row['phone'] as String?,
      );
}
