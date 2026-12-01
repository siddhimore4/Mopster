import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking_model.dart';
import '../services/ratings_service.dart';

/// Central Booking Repository for Mopster.
/// Coordinates between Supabase Cloud Database and device SharedPreferences for offline capability.
/// Strictly enforces genuine customer data: no fake seed bookings, no default customer information.
class BookingStorage extends ChangeNotifier {
  static final BookingStorage _instance = BookingStorage._internal();
  factory BookingStorage() => _instance;
  BookingStorage._internal();

  static const String _storageKey = 'mopster_user_bookings_v2';
  static const String _legacyStorageKey = 'mopster_user_bookings_v1';
  static const String _myBookingIdsKey = 'mopster_my_booking_ids_v1';
  static const String _pendingSyncKey = 'mopster_pending_cloud_sync_v1';
  static const String _userLocationKey = 'mopster_selected_locality';
  static const String _userNameKey = 'mopster_user_name';
  static const String _userPhoneKey = 'mopster_user_phone';
  static const String _userAddressKey = 'mopster_user_address';
  static const String _userCustomerIdKey = 'mopster_user_customer_id';

  List<BookingModel> _bookings = [];
  List<String> _myBookingIds = [];
  List<String> _pendingSyncIds = [];
  bool _isInitialized = false;
  bool _isSyncing = false;

  // New customers start completely blank. No hardcoded or dummy names/phones/addresses!
  String _currentLocality = 'Deopur, Dhule';
  String _customerName = '';
  String _customerPhone = '';
  String _customerAddress = '';
  String _customerId = '';

  List<BookingModel> get bookings => List.unmodifiable(_bookings);
  List<BookingModel> get upcomingBookings =>
      _bookings.where((b) => b.isUpcoming).toList();
  List<BookingModel> get inProgressBookings =>
      _bookings.where((b) => b.isInProgress).toList();
  List<BookingModel> get pastBookings =>
      _bookings.where((b) => !b.isUpcoming && !b.isInProgress).toList();

  bool get hasAnyBookings => _bookings.isNotEmpty;
  int get pendingCloudSyncCount => _pendingSyncIds.length;

  String get currentLocality => _currentLocality;
  String get customerName => _customerName;
  String get customerPhone => _customerPhone;
  String get customerAddress => _customerAddress;
  String get customerId => _customerId;
  bool get isInitialized => _isInitialized;
  bool get isSyncing => _isSyncing;

  bool _lastCloudSyncSuccess = true;
  String? _lastCloudError;
  RealtimeChannel? _realtimeChannel;

  bool get lastCloudSyncSuccess => _lastCloudSyncSuccess;
  String? get lastCloudError => _lastCloudError;

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length == 12) {
      return digits.substring(2);
    }
    if (digits.startsWith('0') && digits.length == 11) {
      return digits.substring(1);
    }
    return digits;
  }

  /// Find a booking in memory by ID
  BookingModel? getById(String bookingId) {
    try {
      return _bookings.firstWhere((b) => b.id == bookingId);
    } catch (_) {
      return null;
    }
  }

  /// Detect and eliminate any dummy, sample, or test bookings
  static bool isDummyBooking(BookingModel b) {
    final id = b.id.toUpperCase().trim();
    final name = b.customerName.toLowerCase().trim();
    final phone = b.customerPhone
        .replaceAll(' ', '')
        .replaceAll('+91', '')
        .replaceAll('-', '')
        .trim();
    final address = b.fullAddress.toLowerCase();

    // 1. Check ID patterns
    if (id == 'MOP-DHU-8102' ||
        id == 'MOP-DHU-7954' ||
        id == 'MOP-DHU-5506' ||
        id.startsWith('MOP-TEST') ||
        id.startsWith('MOP-INSPECT') ||
        id.contains('TEST') ||
        id.contains('DUMMY') ||
        id.contains('SAMPLE')) {
      return true;
    }

    // 2. Check customer name patterns
    if (name == 'rohan patil' ||
        name == 'rohit patel' ||
        name == 'rohan patel' ||
        name == 'inspect' ||
        name == 'test sync' ||
        name == 'test customer' ||
        name == 'test user' ||
        name == 'dummy user' ||
        name == 'sample customer' ||
        name == 'sample user' ||
        name == 'test') {
      return true;
    }

    // 3. Check dummy test phone numbers
    if (phone.contains('9822144556') ||
        phone.contains('9822100000') ||
        phone.contains('9876543210') ||
        phone.contains('0000000000') ||
        phone == '1234567890') {
      return true;
    }

    // 4. Check dummy addresses
    if (address.contains('row house 14') || address.contains('test street')) {
      return true;
    }

    return false;
  }

  /// Initialize and load saved bookings from disk and synchronize with Supabase
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      _currentLocality =
          prefs.getString(_userLocationKey) ?? 'Deopur, Dhule';
      _customerName = prefs.getString(_userNameKey) ?? '';
      _customerPhone = prefs.getString(_userPhoneKey) ?? '';
      _customerAddress = prefs.getString(_userAddressKey) ?? '';
      _customerId = prefs.getString(_userCustomerIdKey) ?? '';

      // Purge any legacy dummy/sample customer profile data
      final lowerName = _customerName.toLowerCase().trim();
      final cleanPhone = _customerPhone.replaceAll(' ', '').trim();
      if (lowerName == 'rohan patil' ||
          lowerName == 'rohit patel' ||
          lowerName == 'rohan patel') {
        _customerName = '';
        await prefs.remove(_userNameKey);
      }
      if (cleanPhone.contains('9822144556')) {
        _customerPhone = '';
        await prefs.remove(_userPhoneKey);
      }
      if (_customerAddress.contains('Row House 14, Anand Nagar')) {
        _customerAddress = '';
        await prefs.remove(_userAddressKey);
      }

      // Load IDs of bookings created by this customer on this device & pending cloud queue
      _myBookingIds = prefs.getStringList(_myBookingIdsKey) ?? [];
      _pendingSyncIds = prefs.getStringList(_pendingSyncKey) ?? [];

      // Load bookings from local storage
      final String? jsonString =
          prefs.getString(_storageKey) ?? prefs.getString(_legacyStorageKey);
      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(jsonString);
        _bookings = decoded
            .map((item) => BookingModel.fromJson(item as Map<String, dynamic>))
            .where((b) => !isDummyBooking(b))
            .toList();

        // Remove legacy seed storage if found
        if (prefs.containsKey(_legacyStorageKey)) {
          await prefs.remove(_legacyStorageKey);
          await _persistToDisk(prefs);
        }

        // Ingest any genuine customer reviews in local bookings
        RatingsService().syncReviewsFromBookings(_bookings);
      } else {
        _bookings = [];
      }
    } catch (e) {
      debugPrint('Error loading local bookings: $e');
      _bookings = [];
    }

    _isInitialized = true;
    notifyListeners();

    // Trigger cloud synchronization and realtime updates
    refreshFromCloud();
    _setupRealtimeSubscription();
  }

  /// Retry uploading any locally-saved bookings that failed initial cloud insertion
  Future<void> _flushPendingSyncQueue() async {
    if (_pendingSyncIds.isEmpty) return;
    try {
      final supabase = Supabase.instance.client;
      final remainingPending = <String>[];
      for (final id in List<String>.from(_pendingSyncIds)) {
        final booking = getById(id);
        if (booking == null) continue;
        try {
          await supabase
              .from('bookings')
              .upsert(booking.toSupabaseMap(includeCustomerId: false), onConflict: 'id');
          debugPrint('Synced previously offline booking $id to Supabase.');
        } catch (e) {
          debugPrint('Pending sync retry failed for $id: $e');
          remainingPending.add(id);
        }
      }
      _pendingSyncIds = remainingPending;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pendingSyncKey, _pendingSyncIds);
    } catch (e) {
      debugPrint('Note: Pending sync flush skipped: $e');
    }
  }

  /// Fetch genuine customer bookings from Supabase and merge with local store.
  /// Customers only see their own bookings (matching device IDs, phone number, or customerId).
  Future<void> refreshFromCloud() async {
    await _flushPendingSyncQueue();

    final customerPhoneClean = normalizePhone(_customerPhone);
    final currentCustId = _customerId.trim();

    // Do not query bookings table if there is no active customer identity or local booking IDs
    if (customerPhoneClean.isEmpty &&
        currentCustId.isEmpty &&
        _myBookingIds.isEmpty) {
      return;
    }

    try {
      _isSyncing = true;
      notifyListeners();

      final supabase = Supabase.instance.client;
      const int pageSize = 500;
      int offset = 0;
      final List<dynamic> allRecords = [];

      while (true) {
        final response = await supabase
            .from('bookings')
            .select()
            .order('created_at', ascending: false)
            .range(offset, offset + pageSize - 1);

        final page = response as List<dynamic>;
        allRecords.addAll(page);
        if (page.length < pageSize) break;
        offset += pageSize;
      }

      if (allRecords.isNotEmpty) {
        final List<BookingModel> remoteBookings = allRecords
            .map((row) =>
                BookingModel.fromSupabaseMap(row as Map<String, dynamic>))
            .where((b) => !isDummyBooking(b))
            .toList();

        // Filter: strictly retain only bookings belonging to the current customer
        final myRemoteBookings = remoteBookings.where((b) {
          final isMineById = _myBookingIds.contains(b.id);
          final bookingPhoneClean = normalizePhone(b.customerPhone);
          final isMineByPhone = customerPhoneClean.isNotEmpty &&
              bookingPhoneClean.isNotEmpty &&
              bookingPhoneClean == customerPhoneClean;
          final isMineByCustId = currentCustId.isNotEmpty &&
              b.customerId != null &&
              b.customerId == currentCustId;
          return isMineById || isMineByPhone || isMineByCustId;
        }).toList();

        // Ingest genuine customer reviews from completed bookings
        RatingsService().syncReviewsFromBookings(myRemoteBookings);

        // Merge local and remote
        final Map<String, BookingModel> mergedMap = {};
        for (final b in _bookings) {
          if (!isDummyBooking(b)) {
            mergedMap[b.id] = b;
          }
        }
        for (final b in myRemoteBookings) {
          mergedMap[b.id] = b; // Remote supersedes local
          if (!_myBookingIds.contains(b.id)) {
            _myBookingIds.add(b.id);
          }
        }

        _bookings = mergedMap.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_myBookingIdsKey, _myBookingIds);
        await _persistToDisk(prefs);
      }
    } catch (e) {
      debugPrint('Note: Supabase sync skipped or offline: $e');
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Set up Supabase Realtime subscription so customer app receives live updates
  void _setupRealtimeSubscription() {
    if (_realtimeChannel != null) return;
    try {
      final supabase = Supabase.instance.client;
      _realtimeChannel = supabase.channel('customer_bookings_live_sync')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          callback: (payload) {
            debugPrint('Realtime customer booking change: ${payload.eventType}');
            refreshFromCloud();
          },
        )
        ..subscribe();
    } catch (e) {
      debugPrint('Note: Realtime subscription in BookingStorage: $e');
    }
  }

  /// Create a new booking with Pending Approval status and synchronize with Supabase Cloud
  Future<bool> addBooking(BookingModel newBooking) async {
    try {
      final preparedBooking = newBooking.copyWith(
        specialInstructions: newBooking.buildEncodedSpecialInstructions(),
      );

      // 1. Add locally first for instant user feedback and offline capability
      _bookings.insert(0, preparedBooking);
      if (!_myBookingIds.contains(preparedBooking.id)) {
        _myBookingIds.add(preparedBooking.id);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_myBookingIdsKey, _myBookingIds);
      await _persistToDisk(prefs);
      notifyListeners();

      // 2. Persist to Supabase Cloud Database using guaranteed schema columns
      try {
        final supabase = Supabase.instance.client;
        await supabase
            .from('bookings')
            .insert(preparedBooking.toSupabaseMap(includeCustomerId: false));
        _lastCloudSyncSuccess = true;
        _lastCloudError = null;
        _pendingSyncIds.remove(preparedBooking.id);
        await prefs.setStringList(_pendingSyncKey, _pendingSyncIds);
        debugPrint(
            'Booking ${preparedBooking.id} successfully saved to Supabase Cloud.');
      } catch (cloudErr) {
        debugPrint('Supabase cloud insert warning (queued for retry): $cloudErr');
        _lastCloudSyncSuccess = false;
        _lastCloudError = cloudErr.toString();
        if (!_pendingSyncIds.contains(preparedBooking.id)) {
          _pendingSyncIds.add(preparedBooking.id);
          await prefs.setStringList(_pendingSyncKey, _pendingSyncIds);
        }
      }

      return true;
    } catch (e) {
      debugPrint('Error saving booking: $e');
      return false;
    }
  }

  /// Update an existing booking's status in Supabase and locally
  Future<bool> updateBookingStatus(String bookingId, String newStatus) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index != -1) {
      final updated = _bookings[index].copyWith(
        bookingStatus: newStatus,
      );
      _bookings[index] = updated;
      final prefs = await SharedPreferences.getInstance();
      await _persistToDisk(prefs);
      notifyListeners();

      try {
        final supabase = Supabase.instance.client;
        await supabase
            .from('bookings')
            .update({'booking_status': newStatus}).eq('id', bookingId);
      } catch (cloudErr) {
        debugPrint('Supabase status update warning (saved locally): $cloudErr');
      }

      return true;
    }
    return false;
  }

  /// Update an existing booking's payment status in Supabase and locally
  Future<bool> updatePaymentStatus(
      String bookingId, String newPaymentStatus) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index != -1) {
      final updated = _bookings[index].copyWith(
        paymentStatus: newPaymentStatus,
      );
      _bookings[index] = updated;
      final prefs = await SharedPreferences.getInstance();
      await _persistToDisk(prefs);
      notifyListeners();

      try {
        final supabase = Supabase.instance.client;
        await supabase
            .from('bookings')
            .update({'payment_status': newPaymentStatus}).eq('id', bookingId);
      } catch (cloudErr) {
        debugPrint(
            'Supabase payment status update warning (saved locally): $cloudErr');
      }

      return true;
    }
    return false;
  }

  /// Update advance payment status and/or remaining payment status cleanly
  Future<bool> updatePaymentBreakdown(
    String bookingId, {
    String? advanceStatus,
    String? paymentStatus,
  }) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index != -1) {
      final current = _bookings[index];
      final next = current.copyWith(
        advanceStatus: advanceStatus ?? current.advanceStatus,
        paymentStatus: paymentStatus ?? current.paymentStatus,
      );
      final encodedInstructions = next.buildEncodedSpecialInstructions();
      final finalBooking =
          next.copyWith(specialInstructions: encodedInstructions);

      _bookings[index] = finalBooking;
      final prefs = await SharedPreferences.getInstance();
      await _persistToDisk(prefs);
      notifyListeners();

      try {
        final supabase = Supabase.instance.client;
        await supabase.from('bookings').update({
          'payment_status': finalBooking.paymentStatus,
          'special_instructions': encodedInstructions,
        }).eq('id', bookingId);
      } catch (cloudErr) {
        debugPrint('Supabase advance payment update warning: $cloudErr');
      }
      return true;
    }
    return false;
  }

  /// Cancel an existing booking with customer cancellation reason & refund review status
  Future<bool> cancelBookingWithReason(
    String bookingId, {
    required String reason,
    bool requestExceptionalReview = false,
  }) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index == -1) return false;

    final b = _bookings[index];
    if (!b.canCancel) {
      debugPrint(
          'Cancellation rejected for ${b.id}: status is "${b.bookingStatus}".');
      return false;
    }

    final trimmedReason = reason.trim().isNotEmpty
        ? reason.trim()
        : 'Cancelled by customer';

    String nextRefundStatus;
    if (b.isAdvanceVerified || b.isAdvancePendingVerification) {
      nextRefundStatus = requestExceptionalReview
          ? 'Under Review (Exceptional Reason Submitted)'
          : 'Non-Refundable (Policy Applies)';
    } else {
      nextRefundStatus = 'No Advance Paid (₹0 Refund Due)';
    }

    final next = b.copyWith(
      bookingStatus: 'Cancelled',
      cancellationReason: trimmedReason,
      refundStatus: nextRefundStatus,
    );
    final encodedInstructions = next.buildEncodedSpecialInstructions();
    final updated = next.copyWith(specialInstructions: encodedInstructions);

    _bookings[index] = updated;
    final prefs = await SharedPreferences.getInstance();
    await _persistToDisk(prefs);
    notifyListeners();

    try {
      final supabase = Supabase.instance.client;
      await supabase.from('bookings').update({
        'booking_status': 'Cancelled',
        'special_instructions': encodedInstructions,
      }).eq('id', bookingId);
    } catch (cloudErr) {
      debugPrint('Supabase cancel update warning (saved locally): $cloudErr');
    }

    return true;
  }

  /// Backwards-compatible cancel method
  Future<bool> cancelBooking(String bookingId) async {
    return cancelBookingWithReason(
      bookingId,
      reason: 'Cancelled by customer',
      requestExceptionalReview: false,
    );
  }

  /// Owner reviews a cancelled booking's refund request
  Future<bool> updateRefundDecision(
    String bookingId, {
    required String refundStatus,
    String reviewNote = '',
  }) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index == -1) return false;

    final current = _bookings[index];
    final nextAdvanceStatus = refundStatus.toLowerCase().contains('processed')
        ? 'Refunded (₹${current.advanceAmount.toStringAsFixed(0)} Returned)'
        : current.advanceStatus;

    final next = current.copyWith(
      refundStatus: refundStatus,
      refundReviewNote: reviewNote.trim(),
      advanceStatus: nextAdvanceStatus,
    );
    final encoded = next.buildEncodedSpecialInstructions();
    final updated = next.copyWith(specialInstructions: encoded);

    _bookings[index] = updated;
    final prefs = await SharedPreferences.getInstance();
    await _persistToDisk(prefs);
    notifyListeners();

    try {
      final supabase = Supabase.instance.client;
      await supabase.from('bookings').update({
        'special_instructions': encoded,
      }).eq('id', bookingId);
    } catch (cloudErr) {
      debugPrint('Supabase refund review update warning: $cloudErr');
    }
    return true;
  }

  /// Owner assigns/updates worker details (full name, phone, verified status)
  Future<bool> assignWorkerDetails(
    String bookingId, {
    required String workerName,
    required String workerPhone,
    required bool isBackgroundVerified,
  }) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index == -1) return false;

    final cleanName = workerName.trim();
    final cleanPhone = workerPhone.trim();
    final current = _bookings[index];
    final next = current.copyWith(
      workerName: cleanName,
      workerPhone: cleanPhone,
      workerBackgroundVerified: cleanName.isNotEmpty ? isBackgroundVerified : false,
      assignedStaff: cleanName.isNotEmpty ? cleanName : 'Unassigned',
    );
    final encoded = next.buildEncodedSpecialInstructions();
    final updated = next.copyWith(specialInstructions: encoded);

    _bookings[index] = updated;
    final prefs = await SharedPreferences.getInstance();
    await _persistToDisk(prefs);
    notifyListeners();

    try {
      final supabase = Supabase.instance.client;
      await supabase.from('bookings').update({
        'assigned_staff': updated.assignedStaff,
        'special_instructions': encoded,
      }).eq('id', bookingId);
    } catch (cloudErr) {
      debugPrint('Supabase worker assignment warning: $cloudErr');
    }
    return true;
  }

  /// Sync specialInstructions locally (e.g. after review submission)
  Future<void> updateLocalSpecialInstructions(
      String bookingId, String updatedInstructions) async {
    final index = _bookings.indexWhere((b) => b.id == bookingId);
    if (index != -1) {
      _bookings[index] =
          _bookings[index].copyWith(specialInstructions: updatedInstructions);
      final prefs = await SharedPreferences.getInstance();
      await _persistToDisk(prefs);
      notifyListeners();
    }
  }

  /// Update customer locality
  Future<void> updateLocality(String locality) async {
    _currentLocality = locality;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userLocationKey, locality);
    notifyListeners();
  }

  /// Update customer profile information
  Future<void> updateProfile({
    required String name,
    required String phone,
    required String address,
    String? customerId,
  }) async {
    _customerName = name;
    _customerPhone = phone;
    _customerAddress = address;
    if (customerId != null) {
      _customerId = customerId;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, name);
    await prefs.setString(_userPhoneKey, phone);
    await prefs.setString(_userAddressKey, address);
    if (customerId != null) {
      await prefs.setString(_userCustomerIdKey, customerId);
    }
    notifyListeners();

    if (_customerPhone.isNotEmpty || _customerId.isNotEmpty) {
      refreshFromCloud();
    }
  }

  /// Completely wipe local customer state and cached bookings on logout
  Future<void> clearCustomerProfile() async {
    _customerName = '';
    _customerPhone = '';
    _customerAddress = '';
    _customerId = '';
    _bookings = [];
    _myBookingIds = [];
    _pendingSyncIds = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userNameKey);
    await prefs.remove(_userPhoneKey);
    await prefs.remove(_userAddressKey);
    await prefs.remove(_userCustomerIdKey);
    await prefs.remove(_myBookingIdsKey);
    await prefs.remove(_pendingSyncKey);
    await prefs.remove(_storageKey);
    notifyListeners();
  }

  Future<void> _persistToDisk(SharedPreferences prefs) async {
    final List<Map<String, dynamic>> rawList =
        _bookings.map((b) => b.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(rawList));
  }
}
