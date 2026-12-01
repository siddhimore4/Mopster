import 'dart:convert';
import '../config/service_pricing_config.dart';

class BookingModel {
  static const String metaTagPrefix = '[MOPSTER_META:';
  static const String reviewTagPrefix = '[MOPSTER_REVIEW:';

  final String id;
  final String? customerId;
  final String serviceId;
  final String serviceTitle;
  final String serviceCategory;
  final double totalAmount;
  final String customerName;
  final String customerPhone;
  final String dhuleArea;
  final String fullAddress;
  final DateTime bookingDate;
  final String timeSlot;
  final String specialInstructions;
  final String paymentMethod;
  final String paymentStatus;
  final String bookingStatus; // 'Pending Approval', 'Confirmed', 'In Progress', 'Completed', 'Rejected', 'Cancelled'
  final String assignedStaff;
  final DateTime createdAt;

  // Pre-booking ₹100 advance & balance tracking (Requirement 6)
  final double advanceAmount;
  final String advanceStatus;
  final String advanceReference;

  // Cancellation reason & exceptional refund review (Requirement 7)
  final String cancellationReason;
  final String refundStatus;
  final String refundReviewNote;

  // Structured cleaner / gardener assignment & privacy-safe verification (Requirement 10)
  final String workerName;
  final String workerPhone;
  final bool workerBackgroundVerified;

  BookingModel({
    required this.id,
    this.customerId,
    required this.serviceId,
    required this.serviceTitle,
    required this.serviceCategory,
    required this.totalAmount,
    required this.customerName,
    required this.customerPhone,
    required this.dhuleArea,
    required this.fullAddress,
    required this.bookingDate,
    required this.timeSlot,
    this.specialInstructions = '',
    this.paymentMethod = '₹100 Advance (QR) + Cash after service',
    this.paymentStatus = 'Advance: Pending Verification | Balance: Pending',
    this.bookingStatus = 'Pending Approval',
    this.assignedStaff = '',
    DateTime? createdAt,
    this.advanceAmount = ServicePricingConfig.advanceBookingAmount,
    this.advanceStatus = 'Unpaid (₹100 Due)',
    this.advanceReference = '',
    this.cancellationReason = '',
    this.refundStatus = '',
    this.refundReviewNote = '',
    this.workerName = '',
    this.workerPhone = '',
    this.workerBackgroundVerified = false,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isPendingApproval =>
      bookingStatus.toLowerCase() == 'pending approval' ||
      bookingStatus.toLowerCase() == 'pending';

  bool get isConfirmed => bookingStatus.toLowerCase() == 'confirmed';

  bool get isInProgress => bookingStatus.toLowerCase() == 'in progress';

  bool get isCompleted => bookingStatus.toLowerCase() == 'completed';

  bool get isRejected => bookingStatus.toLowerCase() == 'rejected';

  bool get isCancelled => bookingStatus.toLowerCase() == 'cancelled';

  // Upcoming bookings are those awaiting approval or confirmed
  bool get isUpcoming => isPendingApproval || isConfirmed;

  // Customers can cancel as long as it's not yet in progress, completed, or already rejected/cancelled
  bool get canCancel => isPendingApproval || isConfirmed;

  bool get isTotalAmountConfigured => totalAmount > 0;

  double get remainingBalance =>
      totalAmount > advanceAmount ? (totalAmount - advanceAmount) : 0.0;

  String get formattedAmount => isTotalAmountConfigured
      ? '₹${totalAmount.toStringAsFixed(0)}'
      : 'To be confirmed';

  String get formattedAdvanceAmount => '₹${advanceAmount.toStringAsFixed(0)}';

  String get formattedRemainingBalance => isTotalAmountConfigured
      ? '₹${remainingBalance.toStringAsFixed(0)}'
      : 'To be confirmed (after ₹${advanceAmount.toStringAsFixed(0)} adv.)';

  bool get isAdvanceVerified {
    final s = advanceStatus.toLowerCase();
    return s.contains('paid') || s.contains('verified');
  }

  bool get isAdvancePendingVerification {
    final s = advanceStatus.toLowerCase();
    return s.contains('pending') && s.contains('verification');
  }

  bool get isRemainingPaid {
    final s = paymentStatus.toLowerCase();
    return s.contains('balance: paid') ||
        (s.startsWith('paid') && !s.contains('pending'));
  }

  static const Set<String> _unassignedPlaceholders = {
    '',
    'unassigned',
    'awaiting owner approval',
    'unassigned / pending team allocation',
    'unassigned / pending allocation',
    'mopster dhule specialist team',
    'owner fulfilled (self)',
  };

  /// Effective worker name (prefers structured workerName; falls back to real legacy assignedStaff).
  String get effectiveWorkerName {
    if (workerName.trim().isNotEmpty) return workerName.trim();
    final staffTrim = assignedStaff.trim();
    if (!_unassignedPlaceholders.contains(staffTrim.toLowerCase())) {
      return staffTrim;
    }
    return '';
  }

  bool get hasAssignedWorker => effectiveWorkerName.isNotEmpty;

  /// Only show assigned worker details to the booking customer once accepted/active/completed and assigned.
  bool get canShowWorkerDetailsToCustomer =>
      hasAssignedWorker && (isConfirmed || isInProgress || isCompleted);

  /// Clean customer-visible instructions (never exposes internal [MOPSTER_META:...] or [MOPSTER_REVIEW:...] payloads).
  String get displayInstructions => stripInternalTags(specialInstructions);

  /// Balanced-brace extractor for tagged JSON blocks inside `special_instructions`.
  static String? extractTagJson(String raw, String prefix) {
    final startIdx = raw.indexOf(prefix);
    if (startIdx == -1) return null;
    final jsonStart = startIdx + prefix.length;
    if (jsonStart >= raw.length || raw[jsonStart] != '{') return null;

    int depth = 0;
    bool inString = false;
    bool escaped = false;
    for (int i = jsonStart; i < raw.length; i++) {
      final ch = raw[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == '\\' && inString) {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inString = !inString;
        continue;
      }
      if (!inString) {
        if (ch == '{') depth++;
        if (ch == '}') {
          depth--;
          if (depth == 0) {
            return raw.substring(jsonStart, i + 1);
          }
        }
      }
    }
    return null;
  }

  static String removeTag(String raw, String prefix) {
    String result = raw;
    while (true) {
      final startIdx = result.indexOf(prefix);
      if (startIdx == -1) break;
      final jsonStr = extractTagJson(result, prefix);
      if (jsonStr == null) break;
      int endIdx = startIdx + prefix.length + jsonStr.length;
      if (endIdx < result.length && result[endIdx] == ']') {
        endIdx++;
      }
      final before = result.substring(0, startIdx).trimRight();
      final after = result.substring(endIdx).trimLeft();
      if (before.isEmpty) {
        result = after;
      } else if (after.isEmpty) {
        result = before;
      } else {
        result = '$before\n$after';
      }
    }
    return result.trim();
  }

  static String stripInternalTags(String raw) {
    String cleaned = removeTag(raw, metaTagPrefix);
    cleaned = removeTag(cleaned, reviewTagPrefix);
    return cleaned.trim();
  }

  /// Preserves user instructions + any review tag, and appends updated [MOPSTER_META:{...}].
  String buildEncodedSpecialInstructions() {
    final reviewJson = extractTagJson(specialInstructions, reviewTagPrefix);
    final userNote = stripInternalTags(specialInstructions);

    final metaPayload = jsonEncode({
      'advAmt': advanceAmount,
      'advSt': advanceStatus,
      if (advanceReference.trim().isNotEmpty) 'advRef': advanceReference.trim(),
      if (cancellationReason.trim().isNotEmpty)
        'cReason': cancellationReason.trim(),
      if (refundStatus.trim().isNotEmpty) 'refSt': refundStatus.trim(),
      if (refundReviewNote.trim().isNotEmpty) 'refNote': refundReviewNote.trim(),
      if (workerName.trim().isNotEmpty) 'wName': workerName.trim(),
      if (workerPhone.trim().isNotEmpty) 'wPhone': workerPhone.trim(),
      'wVer': workerBackgroundVerified,
    });

    final parts = <String>[];
    if (userNote.isNotEmpty) parts.add(userNote);
    if (reviewJson != null && reviewJson.isNotEmpty) {
      parts.add('$reviewTagPrefix$reviewJson]');
    }
    parts.add('$metaTagPrefix$metaPayload]');
    return parts.join('\n');
  }

  BookingModel copyWith({
    String? customerId,
    String? specialInstructions,
    String? paymentMethod,
    String? bookingStatus,
    String? paymentStatus,
    String? assignedStaff,
    double? advanceAmount,
    String? advanceStatus,
    String? advanceReference,
    String? cancellationReason,
    String? refundStatus,
    String? refundReviewNote,
    String? workerName,
    String? workerPhone,
    bool? workerBackgroundVerified,
  }) {
    return BookingModel(
      id: id,
      customerId: customerId ?? this.customerId,
      serviceId: serviceId,
      serviceTitle: serviceTitle,
      serviceCategory: serviceCategory,
      totalAmount: totalAmount,
      customerName: customerName,
      customerPhone: customerPhone,
      dhuleArea: dhuleArea,
      fullAddress: fullAddress,
      bookingDate: bookingDate,
      timeSlot: timeSlot,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      bookingStatus: bookingStatus ?? this.bookingStatus,
      assignedStaff: assignedStaff ?? this.assignedStaff,
      createdAt: createdAt,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      advanceStatus: advanceStatus ?? this.advanceStatus,
      advanceReference: advanceReference ?? this.advanceReference,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      refundStatus: refundStatus ?? this.refundStatus,
      refundReviewNote: refundReviewNote ?? this.refundReviewNote,
      workerName: workerName ?? this.workerName,
      workerPhone: workerPhone ?? this.workerPhone,
      workerBackgroundVerified:
          workerBackgroundVerified ?? this.workerBackgroundVerified,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'serviceId': serviceId,
      'serviceTitle': serviceTitle,
      'serviceCategory': serviceCategory,
      'totalAmount': totalAmount,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'dhuleArea': dhuleArea,
      'fullAddress': fullAddress,
      'bookingDate': bookingDate.toIso8601String(),
      'timeSlot': timeSlot,
      'specialInstructions': specialInstructions,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
      'bookingStatus': bookingStatus,
      'assignedStaff': assignedStaff,
      'createdAt': createdAt.toIso8601String(),
      'advanceAmount': advanceAmount,
      'advanceStatus': advanceStatus,
      'advanceReference': advanceReference,
      'cancellationReason': cancellationReason,
      'refundStatus': refundStatus,
      'refundReviewNote': refundReviewNote,
      'workerName': workerName,
      'workerPhone': workerPhone,
      'workerBackgroundVerified': workerBackgroundVerified,
    };
  }

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'] as String,
      customerId: json['customerId'] as String?,
      serviceId: json['serviceId'] as String,
      serviceTitle: json['serviceTitle'] as String,
      serviceCategory: json['serviceCategory'] as String,
      totalAmount: (json['totalAmount'] as num).toDouble(),
      customerName: json['customerName'] as String? ?? '',
      customerPhone: json['customerPhone'] as String? ?? '',
      dhuleArea: json['dhuleArea'] as String? ?? 'Dhule Central',
      fullAddress: json['fullAddress'] as String? ?? '',
      bookingDate: DateTime.parse(json['bookingDate'] as String),
      timeSlot: json['timeSlot'] as String,
      specialInstructions: json['specialInstructions'] as String? ?? '',
      paymentMethod: json['paymentMethod'] as String? ??
          '₹100 Advance (QR) + Cash after service',
      paymentStatus: json['paymentStatus'] as String? ??
          'Advance: Unpaid (₹100 Due) | Balance: Pending',
      bookingStatus: json['bookingStatus'] as String? ?? 'Pending Approval',
      assignedStaff: json['assignedStaff'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      advanceAmount: (json['advanceAmount'] as num?)?.toDouble() ??
          ServicePricingConfig.advanceBookingAmount,
      advanceStatus: json['advanceStatus'] as String? ?? 'Unpaid (₹100 Due)',
      advanceReference: json['advanceReference'] as String? ?? '',
      cancellationReason: json['cancellationReason'] as String? ?? '',
      refundStatus: json['refundStatus'] as String? ?? '',
      refundReviewNote: json['refundReviewNote'] as String? ?? '',
      workerName: json['workerName'] as String? ?? '',
      workerPhone: json['workerPhone'] as String? ?? '',
      workerBackgroundVerified:
          json['workerBackgroundVerified'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toSupabaseMap({bool? includeCustomerId}) {
    final encodedInstructions = buildEncodedSpecialInstructions();
    final staffDisplay = workerName.trim().isNotEmpty
        ? workerName.trim()
        : (assignedStaff.trim().isNotEmpty ? assignedStaff.trim() : 'Unassigned');

    final map = <String, dynamic>{
      'id': id,
      'service_id': serviceId,
      'service_title': serviceTitle,
      'service_category': serviceCategory,
      'total_amount': totalAmount,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'dhule_area': dhuleArea,
      'full_address': fullAddress,
      'booking_date': bookingDate.toUtc().toIso8601String(),
      'time_slot': timeSlot,
      'special_instructions': encodedInstructions,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'booking_status': bookingStatus,
      'assigned_staff': staffDisplay,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
    final shouldIncludeCustId =
        includeCustomerId ?? (customerId != null && customerId!.isNotEmpty);
    if (shouldIncludeCustId && customerId != null && customerId!.isNotEmpty) {
      map['customer_id'] = customerId;
    }
    return map;
  }

  factory BookingModel.fromSupabaseMap(Map<String, dynamic> json) {
    final rawInstructions = json['special_instructions'] as String? ?? '';
    Map<String, dynamic> meta = {};
    final metaJson = extractTagJson(rawInstructions, metaTagPrefix);
    if (metaJson != null) {
      try {
        final decoded = jsonDecode(metaJson);
        if (decoded is Map<String, dynamic>) {
          meta = decoded;
        }
      } catch (_) {}
    }

    final legacyPaymentStatus =
        json['payment_status'] as String? ?? 'Pending (Pay upon completion)';

    // Prefer native columns if SQL migration has been run; otherwise read [MOPSTER_META]
    final advAmount = (json['advance_amount'] as num?)?.toDouble() ??
        (meta['advAmt'] as num?)?.toDouble() ??
        ServicePricingConfig.advanceBookingAmount;
    final advStatus = json['advance_status'] as String? ??
        meta['advSt'] as String? ??
        (legacyPaymentStatus.toLowerCase().contains('paid')
            ? 'Paid (₹100 Verified)'
            : 'Unpaid (₹100 Due)');
    final advRef = json['advance_reference'] as String? ??
        meta['advRef'] as String? ??
        '';
    final cReason = json['cancellation_reason'] as String? ??
        meta['cReason'] as String? ??
        '';
    final refStatus =
        json['refund_status'] as String? ?? meta['refSt'] as String? ?? '';
    final refNote = json['refund_review_note'] as String? ??
        meta['refNote'] as String? ??
        '';
    final wName =
        json['worker_name'] as String? ?? meta['wName'] as String? ?? '';
    final wPhone =
        json['worker_phone'] as String? ?? meta['wPhone'] as String? ?? '';
    final wVerified = (json['worker_background_verified'] as bool?) ??
        (meta['wVer'] as bool?) ??
        false;

    return BookingModel(
      id: json['id'] as String,
      customerId: json['customer_id'] as String?,
      serviceId: json['service_id'] as String? ?? '',
      serviceTitle: json['service_title'] as String? ?? 'Home Service',
      serviceCategory: json['service_category'] as String? ?? 'Home Cleaning',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      dhuleArea: json['dhule_area'] as String? ?? 'Dhule Central',
      fullAddress: json['full_address'] as String? ?? '',
      bookingDate: json['booking_date'] != null
          ? DateTime.parse(json['booking_date'] as String)
          : DateTime.now(),
      timeSlot: json['time_slot'] as String? ?? '10:00 AM - 12:00 PM',
      specialInstructions: rawInstructions,
      paymentMethod: json['payment_method'] as String? ?? 'Cash on Delivery',
      paymentStatus: legacyPaymentStatus,
      bookingStatus: json['booking_status'] as String? ?? 'Pending Approval',
      assignedStaff: json['assigned_staff'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      advanceAmount: advAmount,
      advanceStatus: advStatus,
      advanceReference: advRef,
      cancellationReason: cReason,
      refundStatus: refStatus,
      refundReviewNote: refNote,
      workerName: wName,
      workerPhone: wPhone,
      workerBackgroundVerified: wVerified,
    );
  }
}
