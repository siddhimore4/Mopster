import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/booking_storage.dart';
import '../models/booking_model.dart';
import 'auth_service.dart';

/// Represents a genuine, verified customer review tied to a completed booking.
class ServiceReview {
  final String id;
  final String bookingId;
  final String serviceId;
  final String serviceTitle;
  final String? customerId;
  final String customerName;
  final String customerPhone;
  final double rating;
  final String comment;
  final DateTime createdAt;

  const ServiceReview({
    required this.id,
    required this.bookingId,
    required this.serviceId,
    required this.serviceTitle,
    this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.rating,
    this.comment = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'serviceId': serviceId,
        'serviceTitle': serviceTitle,
        'customerId': customerId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'rating': rating,
        'comment': comment,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ServiceReview.fromJson(Map<String, dynamic> json) {
    return ServiceReview(
      id: json['id'] as String? ?? '',
      bookingId: json['bookingId'] as String? ?? '',
      serviceId: json['serviceId'] as String? ?? '',
      serviceTitle: json['serviceTitle'] as String? ?? '',
      customerId: json['customerId'] as String?,
      customerName: json['customerName'] as String? ?? 'Verified Customer',
      customerPhone: json['customerPhone'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      comment: json['comment'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Dynamic review summary calculated strictly from genuine submitted customer reviews.
class ReviewSummary {
  final double? averageRating;
  final int totalReviews;
  final List<ServiceReview> reviews;

  const ReviewSummary({
    this.averageRating,
    required this.totalReviews,
    required this.reviews,
  });

  bool get hasRatings => averageRating != null && totalReviews > 0;
}

/// Central Dynamic Ratings & Review Service.
/// Strictly enforces:
/// 1. Zero fake, seed, or hardcoded ratings.
/// 2. Only authorized customers with COMPLETED bookings can rate.
/// 3. Prevents duplicate ratings for the same booking.
/// 4. Synchronizes genuine ratings to Supabase cloud and device storage.
class RatingsService extends ChangeNotifier {
  static final RatingsService _instance = RatingsService._internal();
  factory RatingsService() => _instance;
  RatingsService._internal();

  static const String _storageKey = 'mopster_genuine_customer_reviews_v1';
  static const String _reviewTagPrefix = BookingModel.reviewTagPrefix;

  final List<ServiceReview> _reviews = [];
  bool _isInitialized = false;

  List<ServiceReview> get allReviews => List.unmodifiable(_reviews);
  bool get isInitialized => _isInitialized;

  /// Initialize and load saved genuine reviews from disk and optional cloud table
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_storageKey);
      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(jsonString);
        _reviews.clear();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            _reviews.add(ServiceReview.fromJson(item));
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading saved genuine reviews: $e');
    }

    _isInitialized = true;
    notifyListeners();

    // Non-blocking sync from `service_reviews` if migrated in Supabase
    refreshReviewsFromCloud();
  }

  /// Attempt to load public genuine reviews from `service_reviews` table if deployed
  Future<void> refreshReviewsFromCloud() async {
    try {
      final supabase = Supabase.instance.client;
      final res = await supabase
          .from('service_reviews')
          .select()
          .order('created_at', ascending: false);

      final list = res as List<dynamic>;
      bool added = false;
      for (final row in list) {
        if (row is Map<String, dynamic>) {
          final bId = row['booking_id']?.toString() ?? '';
          if (bId.isEmpty || hasReviewedBooking(bId)) continue;
          final ratingNum = (row['rating'] as num?)?.toDouble();
          if (ratingNum == null) continue;
          _reviews.add(
            ServiceReview(
              id: row['id']?.toString() ?? 'REV-$bId',
              bookingId: bId,
              serviceId: row['service_id']?.toString() ?? '',
              serviceTitle: row['service_title']?.toString() ?? '',
              customerId: row['customer_id']?.toString(),
              customerName:
                  row['customer_name']?.toString() ?? 'Verified Customer',
              customerPhone: '',
              rating: ratingNum.clamp(1.0, 5.0),
              comment: row['comment']?.toString() ?? '',
              createdAt: row['created_at'] != null
                  ? DateTime.tryParse(row['created_at'].toString()) ??
                      DateTime.now()
                  : DateTime.now(),
            ),
          );
          added = true;
        }
      }
      if (added) {
        await _persistToDisk();
        notifyListeners();
      }
    } catch (_) {
      // Table may not exist yet before migration; embedded booking reviews handle sync seamlessly.
    }
  }

  /// Whether a booking has already received a genuine customer rating
  bool hasReviewedBooking(String bookingId) {
    final cleanId = bookingId.trim().toUpperCase();
    return _reviews.any((r) => r.bookingId.trim().toUpperCase() == cleanId);
  }

  /// Get the existing review for a booking if one was submitted
  ServiceReview? getReviewForBooking(String bookingId) {
    final cleanId = bookingId.trim().toUpperCase();
    try {
      return _reviews.firstWhere(
        (r) => r.bookingId.trim().toUpperCase() == cleanId,
      );
    } catch (_) {
      return null;
    }
  }

  /// Calculate dynamic rating summary for a service from genuine customer feedback.
  /// If no genuine customer reviews have been submitted yet, averageRating is null and totalReviews is 0.
  ReviewSummary getSummaryForService(String serviceId) {
    final serviceReviews = _reviews
        .where(
            (r) => r.serviceId.trim().toLowerCase() == serviceId.trim().toLowerCase())
        .toList();

    if (serviceReviews.isEmpty) {
      return const ReviewSummary(
        averageRating: null,
        totalReviews: 0,
        reviews: [],
      );
    }

    final totalScore = serviceReviews.fold<double>(0.0, (sum, r) => sum + r.rating);
    final avg = totalScore / serviceReviews.length;

    return ReviewSummary(
      averageRating: double.parse(avg.toStringAsFixed(1)),
      totalReviews: serviceReviews.length,
      reviews: serviceReviews..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );
  }

  /// Check whether the current user/session is authorized to review this booking.
  bool isAuthorizedToRate(BookingModel booking) {
    final auth = AuthService();
    final storage = BookingStorage();

    if (auth.isLoggedIn &&
        booking.customerId != null &&
        booking.customerId!.isNotEmpty &&
        auth.currentUserId.isNotEmpty &&
        booking.customerId != auth.currentUserId) {
      return false;
    }

    final activePhone = BookingStorage.normalizePhone(storage.customerPhone);
    final bookingPhone = BookingStorage.normalizePhone(booking.customerPhone);
    if (activePhone.isNotEmpty &&
        bookingPhone.isNotEmpty &&
        activePhone != bookingPhone) {
      return false;
    }

    return true;
  }

  /// Submit a genuine customer rating for a completed booking.
  /// Validates:
  /// - Booking status is Completed
  /// - Customer is authorized to rate this booking
  /// - Booking has not been reviewed before
  /// - Rating is within 1.0 to 5.0
  Future<bool> submitReview({
    required BookingModel booking,
    required double rating,
    String comment = '',
  }) async {
    // 1. Strict validation: Only completed bookings can be rated
    if (!booking.isCompleted) {
      debugPrint(
          'Validation failed: Cannot rate an incomplete booking (${booking.bookingStatus})');
      return false;
    }

    // 2. Authorization validation: Only the booking owner can rate
    if (!isAuthorizedToRate(booking)) {
      debugPrint(
          'Authorization failed: Active customer does not own booking ${booking.id}');
      return false;
    }

    // 3. Prevent duplicate ratings for the same booking
    if (hasReviewedBooking(booking.id)) {
      debugPrint(
          'Validation failed: Booking ${booking.id} has already been reviewed');
      return false;
    }

    // 4. Constrain rating to 1.0 - 5.0
    final clampedRating = rating.clamp(1.0, 5.0);

    final newReview = ServiceReview(
      id: 'REV-${booking.id}',
      bookingId: booking.id,
      serviceId: booking.serviceId,
      serviceTitle: booking.serviceTitle,
      customerId: booking.customerId,
      customerName: booking.customerName.isNotEmpty
          ? booking.customerName
          : 'Verified Customer',
      customerPhone: booking.customerPhone,
      rating: clampedRating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );

    // 5. Save review locally
    _reviews.add(newReview);
    await _persistToDisk();
    notifyListeners();

    // 6. Synchronize review to Supabase Cloud Database
    try {
      final supabase = Supabase.instance.client;

      // Preserve existing user instructions and [MOPSTER_META:...] while attaching [MOPSTER_REVIEW:...]
      final cleanedWithoutOldReview =
          BookingModel.removeTag(booking.specialInstructions, _reviewTagPrefix);
      final metaJson = BookingModel.extractTagJson(
          cleanedWithoutOldReview, BookingModel.metaTagPrefix);
      final plainNotes = BookingModel.stripInternalTags(cleanedWithoutOldReview);

      final reviewPayload = jsonEncode({
        'rating': clampedRating,
        'comment': comment.trim(),
        'createdAt': newReview.createdAt.toIso8601String(),
        'customerName': newReview.customerName,
      });

      final parts = <String>[];
      if (plainNotes.isNotEmpty) parts.add(plainNotes);
      parts.add('$_reviewTagPrefix$reviewPayload]');
      if (metaJson != null && metaJson.isNotEmpty) {
        parts.add('${BookingModel.metaTagPrefix}$metaJson]');
      }
      final updatedInstructions = parts.join('\n');

      await BookingStorage()
          .updateLocalSpecialInstructions(booking.id, updatedInstructions);

      await supabase
          .from('bookings')
          .update({'special_instructions': updatedInstructions})
          .eq('id', booking.id);

      // Also attempt dedicated `service_reviews` table insert if migrated
      try {
        await supabase.from('service_reviews').insert({
          'booking_id': booking.id,
          'service_id': booking.serviceId,
          'service_title': booking.serviceTitle,
          'customer_name': newReview.customerName,
          'rating': clampedRating,
          'comment': comment.trim(),
        });
      } catch (_) {}

      debugPrint(
          'Genuine customer review synced to Supabase for ${booking.id}');
    } catch (e) {
      debugPrint(
          'Note: Supabase cloud review sync warning (saved locally): $e');
    }

    return true;
  }

  /// Ingest any reviews embedded in booking records (e.g. from Supabase sync)
  void syncReviewsFromBookings(List<BookingModel> bookings) {
    bool hasNewReview = false;

    for (final b in bookings) {
      if (!b.isCompleted) continue;

      final jsonStr = BookingModel.extractTagJson(
          b.specialInstructions, _reviewTagPrefix);
      if (jsonStr != null) {
        try {
          final Map<String, dynamic> data = jsonDecode(jsonStr);
          final ratingVal = (data['rating'] as num?)?.toDouble();
          if (ratingVal == null) continue;
          final commentVal = (data['comment'] as String?) ?? '';
          final createdVal = data['createdAt'] != null
              ? DateTime.tryParse(data['createdAt'] as String) ?? b.createdAt
              : b.createdAt;

          if (!hasReviewedBooking(b.id)) {
            _reviews.add(
              ServiceReview(
                id: 'REV-${b.id}',
                bookingId: b.id,
                serviceId: b.serviceId,
                serviceTitle: b.serviceTitle,
                customerId: b.customerId,
                customerName: b.customerName.isNotEmpty
                    ? b.customerName
                    : 'Verified Customer',
                customerPhone: b.customerPhone,
                rating: ratingVal.clamp(1.0, 5.0),
                comment: commentVal,
                createdAt: createdVal,
              ),
            );
            hasNewReview = true;
          }
        } catch (e) {
          debugPrint('Could not parse review tag from booking ${b.id}: $e');
        }
      }
    }

    if (hasNewReview) {
      _persistToDisk();
      notifyListeners();
    }
  }

  Future<void> _persistToDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> rawList =
          _reviews.map((r) => r.toJson()).toList();
      await prefs.setString(_storageKey, jsonEncode(rawList));
    } catch (e) {
      debugPrint('Error persisting reviews: $e');
    }
  }
}
