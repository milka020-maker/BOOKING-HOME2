import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

/// Supabase REST client. Only the public anon key is shipped in the app.
class BookingBackend {
  BookingBackend._();
  static final instance = BookingBackend._();
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anon = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const accessKey = 'booking_home_access_token';
  static const refreshKey = 'booking_home_refresh_token';
  static void Function(String action, String details)? onDiagnostic;
  void _log(String action, String details) { onDiagnostic?.call(action, details); }
  static void diagnosticEvent(String action, String details) { onDiagnostic?.call(action, details); }
  String? accessToken, refreshToken;
  bool get configured => url.isNotEmpty && anon.isNotEmpty;
  bool get signedIn => accessToken?.isNotEmpty == true;
  String get root => url.replaceFirst(RegExp(r'/+$'), '');
  Future<void> restore() async {
    if (!configured) return;
    final p = await SharedPreferences.getInstance();
    accessToken = p.getString(accessKey); refreshToken = p.getString(refreshKey);
    if (accessToken == null && refreshToken != null) { try { await _refresh(); } catch (_) { await signOut(); } }
  }
  Future<void> _save(Map<String,dynamic> d) async {
    accessToken = d['access_token']?.toString(); refreshToken = d['refresh_token']?.toString();
    final p = await SharedPreferences.getInstance();
    if (accessToken != null) await p.setString(accessKey, accessToken!);
    if (refreshToken != null) await p.setString(refreshKey, refreshToken!);
  }
  Future<void> _refresh() async {
    if (refreshToken == null) throw Exception('Сессия истекла');
    final d = await _request('POST','/auth/v1/token?grant_type=refresh_token',body:{'refresh_token':refreshToken},auth:false);
    await _save(Map<String,dynamic>.from(d));
  }
  Future<dynamic> _request(String method,String path,{Map<String,dynamic>? body,bool auth=true,bool retry=true}) async {
    final endpoint = path.split('?').first;
    final timer = Stopwatch()..start();
    _log('BACKEND · ПОПЫТКА', '$method $endpoint');
    if (!configured) {
      _log('BACKEND · НЕ ВЫПОЛНЕНО', '$method $endpoint · Supabase не настроен');
      throw Exception('Supabase не настроен');
    }
    final c=HttpClient()..connectionTimeout=const Duration(seconds:15);
    try {
      final q=await c.openUrl(method,Uri.parse('$root$path'));
      q.headers.set('apikey',anon);
      q.headers.set(HttpHeaders.authorizationHeader,auth && accessToken!=null?'Bearer $accessToken':'Bearer $anon');
      q.headers.set(HttpHeaders.acceptHeader,'application/json');
      if(body!=null){q.headers.contentType=ContentType.json;q.write(jsonEncode(body));}
      final r=await q.close(); final raw=await r.transform(utf8.decoder).join();
      if(r.statusCode==401 && auth && retry && refreshToken!=null){
        _log('BACKEND · ПОВТОР', '$method $endpoint · обновление сессии');
        await _refresh(); return await _request(method,path,body:body,auth:auth,retry:false);
      }
      dynamic d; if(raw.isNotEmpty){try{d=jsonDecode(raw);}catch(_){d=raw;}}
      if(r.statusCode<200||r.statusCode>=300){
        _log('BACKEND · ОШИБКА', '$method $endpoint · HTTP ${r.statusCode} · ${timer.elapsedMilliseconds} ms');
        final m=d is Map?(d['msg']??d['message']??d['error']??'Server error'):'Server error';
        throw Exception('HTTP ${r.statusCode}: $m');
      }
      _log('BACKEND · УСПЕХ', '$method $endpoint · HTTP ${r.statusCode} · ${timer.elapsedMilliseconds} ms');
      return d;
    } catch(e) {
      if (!e.toString().contains('HTTP ')) {
        _log('BACKEND · СЕТЕВАЯ ОШИБКА', '$method $endpoint · ${e.runtimeType} · ${timer.elapsedMilliseconds} ms');
      }
      rethrow;
    } finally { timer.stop(); c.close(force:true); }
  }
  Future<void> signUp(String email,String password,String name,String phone) async {
    final d=await _request('POST','/auth/v1/signup',auth:false,body:{'email':email.trim(),'password':password,'data':{'display_name':name.trim(),'phone':phone.trim()}});
    if(d is Map && d['access_token']!=null) await _save(Map<String,dynamic>.from(d));
  }
  Future<void> signIn(String email,String password) async {
    final d=await _request('POST','/auth/v1/token?grant_type=password',auth:false,body:{'email':email.trim(),'password':password});
    await _save(Map<String,dynamic>.from(d));
  }
  Future<void> signOut() async {
    try{if(signedIn) await _request('POST','/auth/v1/logout',body:{});}catch(_){}
    accessToken=null;refreshToken=null;final p=await SharedPreferences.getInstance();await p.remove(accessKey);await p.remove(refreshKey);
  }
  Future<Map<String,dynamic>> profile() async {
    final d=await _request('GET','/rest/v1/profiles?select=id,role,display_name,phone,guest_category&limit=1');
    if(d is! List||d.isEmpty) throw Exception('Профиль не найден');return Map<String,dynamic>.from(d.first);
  }
  Future<Map<String,dynamic>> authUser() async {
    final d=await _request('GET','/auth/v1/user');
    return Map<String,dynamic>.from(d as Map);
  }
  Future<Map<String,dynamic>> yandexWeather(String city,{required double latitude,required double longitude}) async {
    final d=await _request('POST','/functions/v1/yandex-weather',body:{
      'city':city,'lat':latitude,'lon':longitude,
    });
    return Map<String,dynamic>.from(d as Map);
  }
  Future<List<Map<String,dynamic>>> apartments({String? city}) async {
    var path='/rest/v1/apartments?select=*&active=eq.true&demo_listing=eq.false&archived=eq.false&order=created_at.desc';
    if(city!=null&&city.isNotEmpty) path+='&city=ilike.*${Uri.encodeQueryComponent(city)}*';
    final d=await _request('GET',path,auth:false);return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<String> createBooking(String apartmentId,DateTime start,DateTime end,int guests,{String note=''}) async {
    final d=await _request('POST','/rest/v1/rpc/create_booking',body:{'p_apartment_id':apartmentId,'p_check_in':start.toUtc().toIso8601String(),'p_check_out':end.toUtc().toIso8601String(),'p_guest_count':guests,'p_guest_note':note});
    return d.toString().replaceAll('"','');
  }
  Future<void> setBookingStatus(String id,String status,{String note=''}) async { await _request('POST','/rest/v1/rpc/update_booking_status',body:{'p_reservation_id':id,'p_new_status':status,'p_note':note}); }
  Future<String> addReservationService(String reservationId,String serviceId,{int quantity=1,String details=''}) async {
    final d=await _request('POST','/rest/v1/rpc/add_reservation_service',body:{'p_reservation_id':reservationId,'p_service_id':serviceId,'p_quantity':quantity,'p_guest_details':details});
    return d.toString().replaceAll('"','');
  }
  Future<List<Map<String,dynamic>>> availableServices() async {
    final d=await _request('GET','/rest/v1/service_catalog?select=*&enabled=eq.true&order=name.asc',auth:false);
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> bookings() async {
    final d=await _request('GET','/rest/v1/reservations?select=*,apartments(title,city)&order=created_at.desc');return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> messages(String id) async {
    final d=await _request('GET','/rest/v1/reservation_messages?select=*&reservation_id=eq.$id&order=created_at.asc');return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> sendMessage(String reservationId,String senderId,String body) async { await _request('POST','/rest/v1/reservation_messages',body:{'reservation_id':reservationId,'sender_id':senderId,'body':body.trim()}); }
  Future<List<Map<String,dynamic>>> ownerApartments() async {
    final me = await profile();
    final id = Uri.encodeQueryComponent(me['id'].toString());
    final d = await _request('GET','/rest/v1/apartments?select=*&owner_id=eq.$id&archived=eq.false&order=created_at.desc');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<String> createApartment({required String title,required String city,required String address,required String description,required int nightlyPrice,required int maxGuests,List<String> imageUrls=const [],List<String> amenities=const []}) async {
    final me = await profile();
    final d = await _request('POST','/rest/v1/apartments?select=id',body:{
      'owner_id':me['id'],'title':title.trim(),'city':city.trim(),'address':address.trim(),
      'description':description.trim(),'currency':'UZS','nightly_price':nightlyPrice,
      'max_guests':maxGuests,'image_urls':imageUrls,'amenities':amenities,'active':false,'demo_listing':false
    });
    return (d as List).first['id'].toString();
  }
  Future<void> updateApartment(String id,Map<String,dynamic> changes) async {
    await _request('PATCH','/rest/v1/apartments?id=eq.${Uri.encodeQueryComponent(id)}',body:changes);
  }
  Future<void> deleteApartment(String id) async {
    await _request('PATCH','/rest/v1/apartments?id=eq.${Uri.encodeQueryComponent(id)}',body:{'active':false,'archived':true});
  }
  Future<List<Map<String,dynamic>>> busyDates(String apartmentId,DateTime start,DateTime end) async {
    final d = await _request('POST','/rest/v1/rpc/get_apartment_busy_dates',auth:false,body:{
      'p_apartment_id':apartmentId,'p_start':start.toUtc().toIso8601String(),'p_end':end.toUtc().toIso8601String()
    });
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> ownerServices() async {
    final me=await profile();
    final d=await _request('GET','/rest/v1/service_catalog?select=*&owner_id=eq.${Uri.encodeQueryComponent(me['id'].toString())}&order=created_at.desc');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> saveService({String? id,required String name,required String description,required int price,required bool enabled}) async {
    final me=await profile();
    final body={'owner_id':me['id'],'name':name.trim(),'description':description.trim(),'price':price,'currency':'UZS','enabled':enabled,'requires_owner_approval':true};
    if(id==null){await _request('POST','/rest/v1/service_catalog',body:body);}
    else {await _request('PATCH','/rest/v1/service_catalog?id=eq.${Uri.encodeQueryComponent(id)}',body:body);}
  }
  Future<void> deleteService(String id) async {
    await _request('DELETE','/rest/v1/service_catalog?id=eq.${Uri.encodeQueryComponent(id)}');
  }
  Future<String> submitListingReport(String apartmentId,String reason) async {
    final d=await _request('POST','/rest/v1/rpc/submit_listing_report',body:{'p_apartment_id':apartmentId,'p_reason':reason});
    return d.toString().replaceAll('"','');
  }
  Future<List<Map<String,dynamic>>> competitorSources({String? city}) async {
    var path='/rest/v1/market_competitor_sources?select=*&order=created_at.desc';
    if(city!=null&&city.isNotEmpty) path+='&city=eq.${Uri.encodeQueryComponent(city)}';
    final d=await _request('GET',path);
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> addCompetitorSource({required String city,required String label,required String url}) async {
    final me=await profile();
    await _request('POST','/rest/v1/market_competitor_sources',body:{
      'owner_id':me['id'],'city':city.trim(),'label':label.trim(),'source_url':url.trim(),'source_kind':'public_listing','active':true
    });
  }
  Future<void> removeCompetitorSource(String id) async {
    await _request('DELETE','/rest/v1/market_competitor_sources?id=eq.${Uri.encodeQueryComponent(id)}');
  }
  Future<Map<String,dynamic>> runMarketAgent({String? city,DateTime? checkIn,DateTime? checkOut,int guests=2}) async {
    final d=await _request('POST','/functions/v1/market-agent',body:{
      if(city!=null)'city':city,
      if(checkIn!=null)'check_in':checkIn.toIso8601String().substring(0,10),
      if(checkOut!=null)'check_out':checkOut.toIso8601String().substring(0,10),
      'guests':guests
    });
    return Map<String,dynamic>.from(d as Map);
  }
  Future<Map<String,dynamic>> analyzeMarketPrice(String apartmentId,DateTime checkIn,DateTime checkOut,int guests) async {
    final d=await _request('POST','/rest/v1/rpc/analyze_market_price',body:{
      'p_apartment_id':apartmentId,'p_check_in':checkIn.toIso8601String().substring(0,10),
      'p_check_out':checkOut.toIso8601String().substring(0,10),'p_guests':guests
    });
    return Map<String,dynamic>.from(d as Map);
  }
  Future<List<Map<String,dynamic>>> marketRecommendations() async {
    final d=await _request('GET','/rest/v1/market_price_recommendations?select=*&order=created_at.desc&limit=50');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> availabilityBlocks(String apartmentId,DateTime start,DateTime end) async {
    final d=await _request('GET','/rest/v1/apartment_availability_blocks?select=*&apartment_id=eq.${Uri.encodeQueryComponent(apartmentId)}&start_date=lt.${end.toIso8601String().substring(0,10)}&end_date=gt.${start.toIso8601String().substring(0,10)}&order=start_date.asc');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> setAvailabilityBlock(String apartmentId,DateTime start,DateTime end,bool blocked,{String reason=''}) async {
    await _request('POST','/rest/v1/rpc/set_availability_block',body:{
      'p_apartment_id':apartmentId,'p_start':start.toIso8601String().substring(0,10),
      'p_end':end.toIso8601String().substring(0,10),'p_blocked':blocked,'p_reason':reason
    });
  }
  Future<void> setApartmentRate(String apartmentId,DateTime date,int? price) async {
    await _request('POST','/rest/v1/rpc/set_apartment_rate',body:{
      'p_apartment_id':apartmentId,'p_stay_date':date.toIso8601String().substring(0,10),'p_nightly_price':price
    });
  }
  Future<List<Map<String,dynamic>>> apartmentRateOverrides(String apartmentId,DateTime start,DateTime end) async {
    final d=await _request('GET','/rest/v1/apartment_rate_overrides?select=*&apartment_id=eq.${Uri.encodeQueryComponent(apartmentId)}&stay_date=gte.${start.toIso8601String().substring(0,10)}&stay_date=lt.${end.toIso8601String().substring(0,10)}&order=stay_date.asc');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> ownerPayouts() async {
    final d=await _request('GET','/rest/v1/owner_payouts?select=*&order=created_at.desc');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<String> requestOwnerPayout(String reservationId) async {
    final d=await _request('POST','/rest/v1/rpc/owner_request_payout',body:{'p_reservation_id':reservationId});
    return d.toString().replaceAll('"','');
  }
  Future<List<Map<String,dynamic>>> adminPayments() async {
    final d=await _request('POST','/rest/v1/rpc/admin_list_payments',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<Map<String,dynamic>> adminRefundPayme(String reservationId) async {
    final d=await _request('POST','/functions/v1/payme-refund',body:{'reservation_id':reservationId});
    return Map<String,dynamic>.from(d as Map);
  }
  Future<List<Map<String,dynamic>>> adminPayouts() async {
    final d=await _request('POST','/rest/v1/rpc/admin_list_payouts',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<int?> adminGetCommission() async {
    final d=await _request('POST','/rest/v1/rpc/admin_get_platform_commission',body:{});
    return d==null?null:(d as num).toInt();
  }
  Future<void> adminSetCommission(int bps) async {
    await _request('POST','/rest/v1/rpc/admin_set_platform_commission',body:{'p_commission_bps':bps});
  }
  Future<void> adminUpdatePayout(String id,String status,{String reference=''}) async {
    await _request('POST','/rest/v1/rpc/admin_update_payout',body:{'p_payout_id':id,'p_status':status,'p_reference':reference});
  }
  Future<List<Map<String,dynamic>>> adminProfiles() async {
    final d=await _request('POST','/rest/v1/rpc/admin_list_profiles',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> adminSetUserRole(String userId,String role) async {
    await _request('POST','/rest/v1/rpc/admin_set_user_role',body:{'p_user_id':userId,'p_role':role});
  }
  Future<void> adminSetGuestCategory(String userId,String category) async {
    await _request('POST','/rest/v1/rpc/admin_set_guest_category',body:{
      'p_guest_id':userId,'p_category':category,
    });
  }
  Future<List<Map<String,dynamic>>> adminApartments() async {
    final d=await _request('POST','/rest/v1/rpc/admin_list_apartments',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> adminSetListingActive(String id,bool active) async {
    await _request('POST','/rest/v1/rpc/admin_set_listing_active',body:{'p_apartment_id':id,'p_active':active});
  }
  Future<List<Map<String,dynamic>>> adminReports() async {
    final d=await _request('POST','/rest/v1/rpc/admin_list_reports',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> adminResolveReport(String id,String status) async {
    await _request('POST','/rest/v1/rpc/admin_resolve_listing_report',body:{'p_report_id':id,'p_status':status});
  }
  Future<Map<String,dynamic>> createPaymeCheckout(String reservationId) async {
    final d=await _request('POST','/functions/v1/payme-checkout',body:{'reservation_id':reservationId});
    return Map<String,dynamic>.from(d as Map);
  }

  Future<Map<String,dynamic>> sendDiagnosticReport({
    required String report,
    required String sessionId,
    required String appRole,
    required Map<String,dynamic> deviceContext,
  }) async {
    final d=await _request('POST','/functions/v1/send-diagnostic-report',body:{
      'report':report,
      'session_id':sessionId,
      'app_role':appRole,
      'device_context':deviceContext,
    });
    return Map<String,dynamic>.from(d as Map);
  }
  Future<void> setMarketRecommendationStatus(String id,String status) async {
    await _request('POST','/rest/v1/rpc/set_market_recommendation_status',body:{'p_recommendation_id':id,'p_status':status});
  }
  Future<List<Map<String,dynamic>>> marketHistory({required String city,int days=30}) async {
    final since=DateTime.now().subtract(Duration(days:days)).toUtc().toIso8601String();
    final d=await _request('GET','/rest/v1/market_price_observations?select=*&city=eq.${Uri.encodeQueryComponent(city)}&observed_at=gte.${Uri.encodeQueryComponent(since)}&order=observed_at.desc&limit=250',auth:false);
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  /// Server-calculated customer-facing final quote for accommodation plus confirmed add-ons.
  /// The RPC never returns supplier procurement costs or internal markup details.
  Future<Map<String,dynamic>> guestGetFinalOrderQuote(String reservationId) async {
    final d=await _request('POST','/rest/v1/rpc/guest_get_final_order_quote',body:{
      'p_reservation_id':reservationId
    });
    return Map<String,dynamic>.from(d as Map);
  }

  /// Explicitly confirms a still-current server quote before checkout/payment.
  Future<Map<String,dynamic>> guestConfirmFinalOrderQuote(String quoteId) async {
    final d=await _request('POST','/rest/v1/rpc/guest_confirm_final_order_quote',body:{
      'p_quote_id':quoteId
    });
    return Map<String,dynamic>.from(d as Map);
  }

  Future<String> createGroceryOrder(String reservationId,List<Map<String,dynamic>> items,{DateTime? deadline,int? budget}) async {
    final d=await _request('POST','/rest/v1/rpc/create_grocery_order',body:{
      'p_reservation_id':reservationId,'p_items':items,
      'p_deadline':deadline?.toUtc().toIso8601String(),'p_budget':budget
    });
    return d.toString().replaceAll('"','');
  }
  Future<List<Map<String,dynamic>>> ownerGroceryOrders() async {
    final d=await _request('GET','/rest/v1/reservation_grocery_orders?select=*,apartments(title,city),reservations(check_in,check_out,guest_count)&order=created_at.desc&limit=100');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> ownerSubmitGroceryQuoteItems(String id,List<Map<String,dynamic>> products,{required DateTime checkedAt,int serviceFee=0,String note=''}) async {
    await _request('POST','/rest/v1/rpc/owner_submit_grocery_quote_items',body:{
      'p_order_id':id,'p_products':products,
      'p_source_checked_at':checkedAt.toUtc().toIso8601String(),
      'p_service_fee':serviceFee,'p_owner_note':note
    });
  }
  Future<void> ownerSubmitGroceryQuote(String id,int optogoCost,{required DateTime checkedAt,int serviceFee=0,String note=''}) async {
    await _request('POST','/rest/v1/rpc/owner_submit_grocery_quote',body:{
      'p_order_id':id,'p_optogo_cost_total':optogoCost,
      'p_source_checked_at':checkedAt.toUtc().toIso8601String(),
      'p_service_fee':serviceFee,'p_owner_note':note
    });
  }
  Future<void> ownerAdvanceGroceryOrder(String id,String status) async {
    await _request('POST','/rest/v1/rpc/owner_advance_grocery_order',body:{'p_order_id':id,'p_status':status});
  }
  Future<void> guestSelectGroceryQuote(String id,bool selected) async {
    await _request('POST','/rest/v1/rpc/guest_select_grocery_quote',body:{'p_order_id':id,'p_selected':selected});
  }
  Future<void> guestDecideGroceryQuote(String id,bool accept) async {
    await _request('POST','/rest/v1/rpc/guest_decide_grocery_quote',body:{'p_order_id':id,'p_accept':accept});
  }
  Future<String> createGrocerySupportRequest(String reservationId,String product,{String quantity='1',String details=''}) async {
    final d=await _request('POST','/rest/v1/rpc/create_grocery_support_request',body:{
      'p_reservation_id':reservationId,'p_product_name':product,
      'p_quantity':quantity,'p_details':details
    });
    return d.toString().replaceAll('"','');
  }
  Future<List<Map<String,dynamic>>> grocerySupportRequests({bool owner=false}) async {
    final d=await _request('GET','/rest/v1/grocery_support_requests?select=*&order=created_at.desc&limit=100');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> ownerReplyGrocerySupportRequest(String id,String reply) async {
    await _request('POST','/rest/v1/rpc/owner_reply_grocery_support_request',body:{'p_request_id':id,'p_reply':reply});
  }
  Future<void> adminSetBookingHomeSupportContact(String phone,{String whatsappUrl='',String telegramUrl=''}) async {
    await _request('POST','/rest/v1/rpc/admin_set_booking_home_support_contact',body:{
      'p_phone':phone,'p_whatsapp_url':whatsappUrl,'p_telegram_url':telegramUrl
    });
  }
  Future<Map<String,dynamic>> bookingHomeSupportContact() async {
    final d=await _request('POST','/rest/v1/rpc/get_booking_home_support_contact',body:{},auth:false);
    return Map<String,dynamic>.from(d as Map);
  }
  Future<List<Map<String,dynamic>>> guestGroceryOrders() async {
    final d=await _request('POST','/rest/v1/rpc/guest_list_grocery_orders',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> ownerNotifications() async {
    final d=await _request('GET','/rest/v1/owner_notification_queue?select=*&due_at=lte.${Uri.encodeQueryComponent(DateTime.now().toUtc().toIso8601String())}&acknowledged_at=is.null&order=due_at.asc&limit=100');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> acknowledgeOwnerNotification(String id) async {
    await _request('POST','/rest/v1/rpc/acknowledge_owner_notification',body:{'p_notification_id':id});
  }


  Future<void> createGeneralWish(String reservationId,String message) async {
    await _request('POST','/rest/v1/rpc/guest_create_general_wish',body:{
      'p_reservation_id':reservationId,'p_message':message.trim()
    });
  }
  Future<List<Map<String,dynamic>>> ownerGeneralWishes() async {
    final d=await _request('POST','/rest/v1/rpc/owner_list_general_wishes',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  Future<void> createWishRequests(String reservationId,List<Map<String,dynamic>> requests) async {
    await _request('POST','/rest/v1/rpc/guest_create_wish_requests',body:{
      'p_reservation_id':reservationId,'p_requests':requests
    });
  }
  Future<List<Map<String,dynamic>>> guestWishRequests(String reservationId) async {
    final d=await _request('POST','/rest/v1/rpc/guest_list_wish_requests',body:{'p_reservation_id':reservationId});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  /// Explicit guest decision for a price quoted by the apartment owner.
  Future<void> guestDecideWishQuote(String id,bool accept) async {
    await _request('POST','/rest/v1/rpc/guest_decide_wish_quote',body:{
      'p_request_id':id,'p_accept':accept
    });
  }

  Future<void> guestSelectWishRequest(String id,bool selected) async {
    await _request('POST','/rest/v1/rpc/guest_select_wish_request',body:{'p_request_id':id,'p_selected':selected});
  }
  Future<List<Map<String,dynamic>>> ownerWishRequests() async {
    final d=await _request('POST','/rest/v1/rpc/owner_list_wish_requests',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> ownerQuoteWishRequest(String id,int price) async {
    await _request('POST','/rest/v1/rpc/owner_quote_wish_request',body:{'p_request_id':id,'p_price':price});
  }

  Future<String> uploadApartmentPhoto(String apartmentId,List<int> bytes,String filename) async {
    final me=await profile();
    final safe=filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'),'_');
    final objectPath='${me['id']}/$apartmentId/${DateTime.now().microsecondsSinceEpoch}_$safe';
    final c=HttpClient()..connectionTimeout=const Duration(seconds:30);
    try{
      final q=await c.putUrl(Uri.parse('$root/storage/v1/object/apartment-photos/$objectPath'));
      q.headers.set('apikey',anon);
      q.headers.set(HttpHeaders.authorizationHeader,'Bearer ${accessToken??anon}');
      final lower=safe.toLowerCase();
      final mime=lower.endsWith('.png')?'image/png':(lower.endsWith('.webp')?'image/webp':'image/jpeg');
      q.headers.set(HttpHeaders.contentTypeHeader,mime);
      q.headers.set('x-upsert','false');
      q.add(bytes);
      final r=await q.close();final raw=await r.transform(utf8.decoder).join();
      if(r.statusCode<200||r.statusCode>=300)throw Exception('Не удалось загрузить фото: HTTP ${r.statusCode} $raw');
      return '$root/storage/v1/object/public/apartment-photos/$objectPath';
    } finally {c.close(force:true);}
  }
  Future<void> deleteApartmentPhoto(String publicUrl) async {
    final uri=Uri.tryParse(publicUrl);if(uri==null)throw Exception('Некорректная ссылка фото');
    final marker='/storage/v1/object/public/apartment-photos/';
    final index=uri.path.indexOf(marker);if(index<0)return;
    final path=uri.path.substring(index+marker.length);
    await _request('DELETE','/storage/v1/object/apartment-photos',body:{'prefixes':[Uri.decodeComponent(path)]});
  }


  Future<List<Map<String,dynamic>>> ownerTasks() async {
    final d=await _request('GET','/rest/v1/reservation_tasks?select=*&status=neq.done&order=due_at.asc.nullslast&limit=100');
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> completeOwnerTask(String id) async {
    await _request('PATCH','/rest/v1/reservation_tasks?id=eq.${Uri.encodeQueryComponent(id)}',body:{'status':'done','completed_at':DateTime.now().toUtc().toIso8601String()});
  }



  /// Public per-apartment aggregates are computed by PostgreSQL triggers, never by device-local caches.
  Future<List<Map<String,dynamic>>> apartmentReviewStats(List<String> apartmentIds) async {
    if(apartmentIds.isEmpty)return [];
    final d=await _request('POST','/rest/v1/rpc/get_public_apartment_review_stats',auth:false,body:{'p_apartment_ids':apartmentIds});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> apartmentReviews(String apartmentId) async {
    final id=Uri.encodeQueryComponent(apartmentId);
    final d=await _request('GET','/rest/v1/apartment_reviews?select=id,rating,body,created_at,owner_reply,owner_replied_at&apartment_id=eq.$id&status=eq.published&order=created_at.desc&limit=50',auth:false);
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<String?> guestReviewForReservation(String reservationId) async {
    final id=Uri.encodeQueryComponent(reservationId);
    final d=await _request('GET','/rest/v1/apartment_reviews?select=id&reservation_id=eq.$id&limit=1');
    if(d is List && d.isNotEmpty)return d.first['id']?.toString();
    return null;
  }
  Future<void> submitApartmentReview(String reservationId,int rating,String body) async {
    await _request('POST','/rest/v1/rpc/guest_submit_apartment_review',body:{
      'p_reservation_id':reservationId,'p_rating':rating,'p_body':body.trim()
    });
  }
  Future<List<Map<String,dynamic>>> ownerApartmentReviews() async {
    final d=await _request('POST','/rest/v1/rpc/owner_list_apartment_reviews',body:{});
    return (d as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> ownerReplyApartmentReview(String reviewId,String reply) async {
    await _request('POST','/rest/v1/rpc/owner_reply_apartment_review',body:{'p_review_id':reviewId,'p_reply':reply.trim()});
  }

}
