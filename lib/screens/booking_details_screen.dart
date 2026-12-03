import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/colors.dart';
import '../config/service_pricing_config.dart';
import '../config/typography.dart';
import '../data/booking_storage.dart';
import '../models/booking_model.dart';
import '../services/ratings_service.dart';
import '../widgets/custom_button.dart';

class BookingDetailsScreen extends StatefulWidget {
  final BookingModel booking;

  const BookingDetailsScreen({
    super.key,
    required this.booking,
  });

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  late BookingModel _currentBooking;
  bool _isCancelling = false;
  double _selectedRating = 5.0;
  final TextEditingController _reviewCommentController = TextEditingController();
  final TextEditingController _qrRefController = TextEditingController();
  bool _isSubmittingReview = false;
  bool _isSubmittingQrRef = false;

  @override
  void initState() {
    super.initState();
    _currentBooking = widget.booking;
    _qrRefController.text = widget.booking.paymentReference;
    BookingStorage().addListener(_syncFromStorage);
  }

  void _syncFromStorage() {
    if (!mounted) return;
    final latest = BookingStorage().getById(_currentBooking.id);
    if (latest != null) {
      setState(() {
        _currentBooking = latest;
      });
    }
  }

  @override
  void dispose() {
    BookingStorage().removeListener(_syncFromStorage);
    _reviewCommentController.dispose();
    _qrRefController.dispose();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase().trim()) {
      case 'confirmed':
        return const Color(0xFF15803D);
      case 'in progress':
        return const Color(0xFF7C3AED);
      case 'completed':
        return const Color(0xFF2563EB);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFDC2626);
      case 'pending approval':
      case 'pending':
      default:
        return const Color(0xFFD97706);
    }
  }

  Color _getStatusBg(String status) {
    switch (status.toLowerCase().trim()) {
      case 'confirmed':
        return const Color(0xFFDCFCE7);
      case 'in progress':
        return const Color(0xFFEDE9FE);
      case 'completed':
        return const Color(0xFFDBEAFE);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFFEE2E2);
      case 'pending approval':
      case 'pending':
      default:
        return const Color(0xFFFEF3C7);
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase().trim()) {
      case 'confirmed':
        return Icons.check_circle_rounded;
      case 'in progress':
        return Icons.autorenew_rounded;
      case 'completed':
        return Icons.task_alt_rounded;
      case 'rejected':
      case 'cancelled':
        return Icons.cancel_rounded;
      case 'pending approval':
      case 'pending':
      default:
        return Icons.hourglass_top_rounded;
    }
  }

  Future<void> _callWorker(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  void _showCancelDialog() {
    final reasonController = TextEditingController();
    String? errorMsg;

    final quickReasons = [
      'Schedule conflict',
      'Family / Medical emergency',
      'Weather / Unforeseen issue',
      'Service no longer needed',
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text(
                'Cancel Booking Request?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.deepCharcoal,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Are you sure you want to cancel booking ${_currentBooking.id} for ${_currentBooking.serviceTitle}?',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.mutedGrey,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Reason for cancellation *',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.deepCharcoal,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickReasons.map((r) {
                        return ActionChip(
                          label: Text(r, style: const TextStyle(fontSize: 11)),
                          backgroundColor: AppColors.lightBeige,
                          side: const BorderSide(color: AppColors.softBorder),
                          onPressed: () {
                            setDialogState(() {
                              reasonController.text = r;
                              errorMsg = null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      onChanged: (_) {
                        if (errorMsg != null) {
                          setDialogState(() => errorMsg = null);
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Enter reason for cancelling...',
                        hintStyle: const TextStyle(
                            fontSize: 12, color: AppColors.mutedGreyText),
                        filled: true,
                        fillColor: AppColors.lightBeige.withOpacity(0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.softBorder),
                        ),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: Color(0xFFDC2626),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actionsPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Keep Booking',
                    style: TextStyle(
                      color: AppColors.deepCharcoal,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final reason = reasonController.text.trim();
                    if (reason.isEmpty) {
                      setDialogState(() {
                        errorMsg = 'Please provide a cancellation reason.';
                      });
                      return;
                    }
                    Navigator.pop(ctx);
                    await _performCancel(reason: reason);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  child: const Text(
                    'Confirm Cancellation',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _performCancel({required String reason}) async {
    setState(() {
      _isCancelling = true;
    });

    final success = await BookingStorage().cancelBookingWithReason(
      _currentBooking.id,
      reason: reason,
    );

    if (!mounted) return;

    final updated = BookingStorage().getById(_currentBooking.id);
    setState(() {
      _isCancelling = false;
      if (success && updated != null) {
        _currentBooking = updated;
      }
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: AppColors.forestGreen,
          content: const Text('Booking request cancelled.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: const Color(0xFFDC2626),
          content: const Text('Could not cancel booking. Please try again.'),
        ),
      );
    }
  }

  Future<void> _submitQrReference() async {
    final ref = _qrRefController.text.trim();
    if (ref.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.statusPending,
          content: Text('Please enter your UPI transaction / reference ID.'),
        ),
      );
      return;
    }

    setState(() => _isSubmittingQrRef = true);
    final ok = await BookingStorage().submitQrPaymentReference(
      _currentBooking.id,
      reference: ref,
    );
    if (!mounted) return;
    setState(() => _isSubmittingQrRef = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primaryForestGreen,
          content: Text(
              'QR reference submitted. Status is Awaiting Verification until confirmed by owner.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(_currentBooking.bookingStatus);
    final statusBg = _getStatusBg(_currentBooking.bookingStatus);
    final dateFormatted =
        DateFormat('EEEE, dd MMMM yyyy').format(_currentBooking.bookingDate);
    final cleanNotes = _currentBooking.displayInstructions;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.ivoryCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.softBorder),
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.darkCharcoal,
                  size: 16,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ),
        title: Text(
          _currentBooking.id,
          style: AppTypography.headingSmall(
            color: AppColors.darkCharcoal,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status Banner Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.softBorder, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkCharcoal.withOpacity(0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CURRENT STATUS',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.mutedGreyText,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _currentBooking.bookingStatus,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: statusColor.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _getStatusIcon(_currentBooking.bookingStatus),
                                size: 14,
                                color: statusColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _currentBooking.bookingStatus,
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    _buildStatusExplanationBox(),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Service & Price
              _buildSectionTitle('Service Info'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.softBorder, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkCharcoal.withOpacity(0.03),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _currentBooking.serviceTitle,
                            style: AppTypography.headingSmall(
                              color: AppColors.darkCharcoal,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lightBeige,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _currentBooking.serviceCategory,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryForestGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _currentBooking.formattedAmount,
                      style: AppTypography.headingMedium(
                        color: _currentBooking.isTotalAmountConfigured
                            ? AppColors.primaryForestGreen
                            : AppColors.mutedGreyText,
                        fontSize:
                            _currentBooking.isTotalAmountConfigured ? 20 : 14,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Schedule & Appointment Details
              _buildSectionTitle('Requested Schedule & Address'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.softBorder, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkCharcoal.withOpacity(0.03),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      icon: Icons.calendar_month_rounded,
                      label: 'Preferred Date',
                      value: dateFormatted,
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.access_time_rounded,
                      label: 'Preferred Slot',
                      value: _currentBooking.timeSlot,
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Customer',
                      value:
                          '${_currentBooking.customerName}\n${_currentBooking.customerPhone}',
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.location_on_rounded,
                      label: 'Dhule Address',
                      value:
                          '${_currentBooking.fullAddress}\nLocality: ${_currentBooking.dhuleArea}, Dhule',
                    ),
                    if (cleanNotes.isNotEmpty) ...[
                      const Divider(height: 24, color: AppColors.softBorder),
                      _buildDetailRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Instructions',
                        value: cleanNotes,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Assigned Professional Section
              _buildSectionTitle('Assigned Service Professional'),
              const SizedBox(height: 10),
              _buildAssignedWorkerCard(),

              const SizedBox(height: 24),

              // Payment Details (Full Amount After Service)
              _buildSectionTitle('Payment Details'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.softBorder, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkCharcoal.withOpacity(0.03),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      icon: Icons.currency_rupee_rounded,
                      label: 'Service Total',
                      value: _currentBooking.formattedAmount,
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.payments_outlined,
                      label: 'Payment Option',
                      value: _currentBooking.paymentMethod,
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.receipt_rounded,
                      label: 'Payment Status',
                      value: _currentBooking.paymentStatus,
                    ),
                    if (_currentBooking.paymentReference.isNotEmpty) ...[
                      const Divider(height: 24, color: AppColors.softBorder),
                      _buildDetailRow(
                        icon: Icons.tag_rounded,
                        label: 'QR Reference',
                        value: _currentBooking.paymentReference,
                      ),
                    ],
                  ],
                ),
              ),

              if (_currentBooking.isQrPaymentMethod &&
                  !_currentBooking.isPaymentVerified &&
                  !_currentBooking.isCancelled &&
                  !_currentBooking.isRejected) ...[
                const SizedBox(height: 16),
                _buildQrPaymentCard(),
              ],

              const SizedBox(height: 28),

              // Cancellation Action (Allowed only when Pending Approval or Confirmed)
              if (_currentBooking.canCancel)
                CustomButton(
                  text: 'Cancel This Booking',
                  isOutlined: true,
                  icon: Icons.cancel_outlined,
                  isLoading: _isCancelling,
                  onPressed: _showCancelDialog,
                ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrPaymentCard() {
    final bool hasQr = ServicePricingConfig.hasConfiguredQrAsset;
    final bool awaiting = _currentBooking.isQrAwaitingVerification;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.softBorderStrong, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'QR Payment After Service',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: awaiting
                      ? const Color(0xFFFEF3C7)
                      : AppColors.lightBeige,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  awaiting ? 'Awaiting Verification' : 'Pending Service',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: awaiting
                        ? const Color(0xFF92400E)
                        : AppColors.primaryForestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 200,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.softBorderStrong),
              ),
              child: hasQr
                  ? Image.asset(
                      ServicePricingConfig.paymentQrAssetPath,
                      height: 155,
                      width: 155,
                      fit: BoxFit.contain,
                      errorBuilder: (ctx, error, stackTrace) =>
                          _buildQrPlaceholderInner(),
                    )
                  : _buildQrPlaceholderInner(),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            ServicePricingConfig.paymentVerificationNotice,
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.mutedGreyText,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _qrRefController,
            decoration: InputDecoration(
              labelText: 'UPI Transaction ID / Reference (after payment)',
              hintText: 'Enter UPI Ref ID after paying',
              isDense: true,
              filled: true,
              fillColor: AppColors.lightBeige.withOpacity(0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.softBorder),
              ),
            ),
          ),
          const SizedBox(height: 10),
          CustomButton(
            text: _isSubmittingQrRef
                ? 'Submitting...'
                : 'Submit QR Reference for Verification',
            isLoading: _isSubmittingQrRef,
            onPressed: _isSubmittingQrRef ? null : _submitQrReference,
          ),
        ],
      ),
    );
  }

  Widget _buildQrPlaceholderInner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(
          Icons.qr_code_2_rounded,
          size: 64,
          color: AppColors.primaryForestGreen,
        ),
        SizedBox(height: 6),
        Text(
          'Mopster Payment QR Placeholder',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'QR image will appear here once uploaded by Mopster.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            color: AppColors.mutedGreyText,
          ),
        ),
      ],
    );
  }

  Widget _buildAssignedWorkerCard() {
    if (_currentBooking.canShowWorkerDetailsToCustomer) {
      final workerName = _currentBooking.effectiveWorkerName;
      final workerPhone = _currentBooking.workerPhone.trim();
      final isVerified = _currentBooking.workerBackgroundVerified;

      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.ivoryCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.secondarySage.withOpacity(0.6),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkCharcoal.withOpacity(0.03),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primaryForestGreen,
                  child: Text(
                    workerName.isNotEmpty ? workerName[0].toUpperCase() : 'M',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workerName,
                        style: AppTypography.headingSmall(
                          color: AppColors.darkCharcoal,
                          fontSize: 16,
                        ),
                      ),
                      if (workerPhone.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          workerPhone,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryForestGreen,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (workerPhone.isNotEmpty)
                  IconButton(
                    onPressed: () => _callWorker(workerPhone),
                    tooltip: 'Call Professional',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.lightBeige,
                    ),
                    icon: const Icon(
                      Icons.call_rounded,
                      color: AppColors.primaryForestGreen,
                      size: 20,
                    ),
                  ),
              ],
            ),
            if (isVerified) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF15803D).withOpacity(0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.verified_user_rounded,
                      size: 15,
                      color: Color(0xFF15803D),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Background Check Verified',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (_currentBooking.isCancelled || _currentBooking.isRejected) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.ivoryCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.softBorder, width: 1.2),
        ),
        child: const Text(
          'No service professional is assigned for this booking.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.mutedGreyText,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.softBorder, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.lightBeige,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.person_search_rounded,
              color: AppColors.primaryForestGreen,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Your service professional will be assigned soon.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.darkCharcoal,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusExplanationBox() {
    if (_currentBooking.isPendingApproval) {
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.lightBeige,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.softBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.hourglass_top_rounded,
                color: AppColors.statusPending, size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Awaiting Owner Approval: Your booking request is being reviewed by the Mopster business owner. Once approved, the status will update to Confirmed.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.darkCharcoal,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (_currentBooking.isConfirmed) {
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.lightBeige,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.secondarySage.withOpacity(0.5),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.check_circle_rounded,
                color: AppColors.primaryForestGreen, size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Booking Confirmed: The business owner has approved your appointment. Our Dhule team will arrive at your requested time slot.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.primaryForestGreen,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (_currentBooking.isInProgress) {
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.lightBeige,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.softBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.build_circle_rounded,
                color: AppColors.accentOlive, size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Service In Progress: Our specialist is currently executing the service at your address.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.darkCharcoal,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (_currentBooking.isRejected) {
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.cancel_rounded, color: Color(0xFFDC2626), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Request Declined: The business owner was unable to accommodate this request. Please contact support or book another slot.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF991B1B),
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (_currentBooking.isCompleted) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightBeige,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.softBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Icon(Icons.task_alt_rounded,
                    color: AppColors.primaryForestGreen, size: 18),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Service Completed: Thank you for trusting Mopster for your home in Dhule!',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.primaryForestGreen,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildRatingCard(),
        ],
      );
    } else if (_currentBooking.isCancelled) {
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded,
                color: Color(0xFFDC2626), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This booking was cancelled. No charges were incurred.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF991B1B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_currentBooking.cancellationReason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Reason: ${_currentBooking.cancellationReason}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF991B1B),
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildRatingCard() {
    return ListenableBuilder(
      listenable: RatingsService(),
      builder: (context, _) {
        final hasReviewed =
            RatingsService().hasReviewedBooking(_currentBooking.id);
        final existingReview =
            RatingsService().getReviewForBooking(_currentBooking.id);

        if (hasReviewed && existingReview != null) {
          return Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.ivoryCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.softBorder, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.stars_rounded,
                            color: Color(0xFFD97706), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Your Service Rating',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: List.generate(
                        5,
                        (index) => Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: index < existingReview.rating.round()
                              ? const Color(0xFFD97706)
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ],
                ),
                if (existingReview.comment.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '"${existingReview.comment}"',
                    style: const TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: AppColors.mutedGreyText,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: const [
                    Icon(Icons.verified_rounded,
                        size: 14, color: AppColors.primaryForestGreen),
                    SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Verified Customer Feedback • Recorded in Mopster',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryForestGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        if (!RatingsService().isAuthorizedToRate(_currentBooking)) {
          return const SizedBox.shrink();
        }

        return Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.ivoryCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.softBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkCharcoal.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Rate Your Experience',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Help fellow Dhule residents by sharing your verified rating.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedGreyText,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starVal = index + 1.0;
                  final isSelected = starVal <= _selectedRating;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedRating = starVal;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.star_rounded,
                        size: 34,
                        color: isSelected
                            ? const Color(0xFFD97706)
                            : Colors.grey.shade300,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reviewCommentController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText:
                      'Share details about staff punctuality & cleaning quality (optional)...',
                  hintStyle: const TextStyle(
                      fontSize: 12, color: AppColors.mutedGreyText),
                  contentPadding: const EdgeInsets.all(12),
                  filled: true,
                  fillColor: AppColors.lightBeige,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.softBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.softBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: AppColors.primaryForestGreen, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              CustomButton(
                text: _isSubmittingReview
                    ? 'Submitting...'
                    : 'Submit Genuine Rating',
                icon: Icons.check_circle_outline_rounded,
                onPressed: _isSubmittingReview
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _isSubmittingReview = true);
                        final success = await RatingsService().submitReview(
                          booking: _currentBooking,
                          rating: _selectedRating,
                          comment: _reviewCommentController.text,
                        );
                        if (!mounted) return;
                        setState(() => _isSubmittingReview = false);
                        if (success) {
                          messenger.showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.primaryForestGreen,
                              content: Text(
                                'Thank you! Your verified rating was submitted and service rating updated.',
                              ),
                            ),
                          );
                        }
                      },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.accentOlive,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: AppTypography.headingSmall(
            color: AppColors.darkCharcoal,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.lightBeige,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: AppColors.primaryForestGreen),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.mutedGreyText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.darkCharcoal,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
