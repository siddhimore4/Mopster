import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/colors.dart';
import '../config/service_pricing_config.dart';
import '../config/typography.dart';
import '../data/booking_storage.dart';
import '../data/sample_services.dart';
import '../models/booking_model.dart';
import '../models/service_item.dart';
import '../services/auth_service.dart';
import '../widgets/custom_button.dart';
import 'booking_confirmation_screen.dart';

class BookingSummaryScreen extends StatefulWidget {
  final ServiceItem service;
  final String customerName;
  final String customerPhone;
  final String dhuleArea;
  final String fullAddress;
  final DateTime bookingDate;
  final String timeSlot;
  final String specialInstructions;

  const BookingSummaryScreen({
    super.key,
    required this.service,
    required this.customerName,
    required this.customerPhone,
    required this.dhuleArea,
    required this.fullAddress,
    required this.bookingDate,
    required this.timeSlot,
    required this.specialInstructions,
  });

  @override
  State<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends State<BookingSummaryScreen> {
  String _selectedPaymentMethod = 'cash'; // 'cash' or 'direct_upi' for remaining balance
  bool _advancePaidSubmitted = false;
  final TextEditingController _upiRefController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _upiRefController.dispose();
    super.dispose();
  }

  String _generateBookingId() {
    final randomDigits = 100000 + Random().nextInt(900000);
    return 'MOP-DHU-$randomDigits';
  }

  Future<void> _handleConfirmBooking() async {
    if (_isSubmitting) return;

    if (widget.customerName.trim().isEmpty ||
        widget.customerPhone.trim().isEmpty ||
        widget.fullAddress.trim().isEmpty ||
        widget.service.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: AppColors.statusCancelled,
          content: const Text(
            'Please fill in all required customer details (name, phone, address).',
          ),
        ),
      );
      return;
    }

    final verifiedService = SampleServices.allServices.firstWhere(
      (s) => s.id == widget.service.id,
      orElse: () => widget.service,
    );

    if (_advancePaidSubmitted &&
        ServicePricingConfig.hasConfiguredQrAsset &&
        _upiRefController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: AppColors.statusPending,
          content: const Text(
            'Please enter your UPI Reference / Transaction ID so Mopster can verify your ₹100 advance.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final currentUid = AuthService().currentUserId;
    const double advanceAmt = ServicePricingConfig.advanceBookingAmount;
    final String advRef = _upiRefController.text.trim();

    // Advance is NEVER automatically marked as Paid until manually verified by owner.
    final String advanceStatus = _advancePaidSubmitted
        ? 'Pending Manual Verification'
        : 'Unpaid (₹100 Due)';

    final double remainingAmt = verifiedService.basePrice > advanceAmt
        ? (verifiedService.basePrice - advanceAmt)
        : 0.0;
    final String balanceText = verifiedService.isPriceConfigured
        ? '₹${remainingAmt.toStringAsFixed(0)} Pending'
        : 'Pending Quote';

    final String paymentMethodLabel = _selectedPaymentMethod == 'cash'
        ? '₹100 Advance (QR) + Cash after service'
        : '₹100 Advance (QR) + Direct UPI after service';

    final String paymentStatusSummary =
        'Advance: $advanceStatus | Balance: $balanceText';

    final newBooking = BookingModel(
      id: _generateBookingId(),
      customerId: currentUid.isNotEmpty ? currentUid : null,
      serviceId: verifiedService.id,
      serviceTitle: verifiedService.title,
      serviceCategory: verifiedService.categoryName,
      totalAmount: verifiedService.basePrice,
      customerName: widget.customerName.trim(),
      customerPhone: widget.customerPhone.trim(),
      dhuleArea: widget.dhuleArea.trim(),
      fullAddress: widget.fullAddress.trim(),
      bookingDate: widget.bookingDate,
      timeSlot: widget.timeSlot,
      specialInstructions: widget.specialInstructions.trim(),
      paymentMethod: paymentMethodLabel,
      paymentStatus: paymentStatusSummary,
      bookingStatus: 'Pending Approval',
      assignedStaff: 'Unassigned',
      createdAt: DateTime.now(),
      advanceAmount: advanceAmt,
      advanceStatus: advanceStatus,
      advanceReference: advRef,
      workerName: '',
      workerPhone: '',
      workerBackgroundVerified: false,
    );

    final success = await BookingStorage().addBooking(newBooking);

    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
    });

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              BookingConfirmationScreen(booking: newBooking),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: AppColors.statusCancelled,
          content: const Text(
            'Failed to save booking. Please check your network and try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormatted =
        DateFormat('EEEE, dd MMMM yyyy').format(widget.bookingDate);
    const double advanceAmt = ServicePricingConfig.advanceBookingAmount;
    final bool hasPrice = widget.service.isPriceConfigured;
    final double remainingBalance = hasPrice && widget.service.basePrice > advanceAmt
        ? widget.service.basePrice - advanceAmt
        : 0.0;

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
          'Booking Summary',
          style: AppTypography.headingMedium(
            color: AppColors.darkCharcoal,
            fontSize: 18,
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
              // 1. Service Review Card
              _buildSectionTitle('Selected Service'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.softBorder, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkCharcoal.withOpacity(0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: Image.asset(
                          widget.service.imagePath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                            decoration: BoxDecoration(
                              color: AppColors.lightBeige,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.softBorder),
                            ),
                            child: Icon(
                              widget.service.icon,
                              color: AppColors.primaryForestGreen,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.service.title,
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
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${widget.service.categoryName} • ${widget.service.duration}',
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.lightBeige,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.softBorder),
                      ),
                      child: Text(
                        widget.service.formattedPrice,
                        style: AppTypography.headingSmall(
                          color: AppColors.primaryForestGreen,
                          fontSize: hasPrice ? 16 : 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. Schedule & Location Details
              _buildSectionTitle('Appointment & Dhule Address'),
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
                      icon: Icons.access_time_filled_rounded,
                      label: 'Preferred Slot',
                      value: widget.timeSlot,
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.person_rounded,
                      label: 'Customer',
                      value: '${widget.customerName} • ${widget.customerPhone}',
                    ),
                    const Divider(height: 24, color: AppColors.softBorder),
                    _buildDetailRow(
                      icon: Icons.location_on_rounded,
                      label: 'Service Address',
                      value:
                          '${widget.fullAddress}\nLocality: ${widget.dhuleArea}, Dhule',
                    ),
                    if (widget.specialInstructions.isNotEmpty) ...[
                      const Divider(height: 24, color: AppColors.softBorder),
                      _buildDetailRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Notes',
                        value: widget.specialInstructions,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 3. Pre-Booking ₹100 Advance & QR Payment Card
              _buildSectionTitle('Pre-Booking Advance Payment (₹100)'),
              const SizedBox(height: 10),
              _buildAdvancePaymentQrCard(),

              const SizedBox(height: 24),

              // 4. Remaining Balance Payment Method
              _buildSectionTitle('Remaining Balance Payment Method'),
              const SizedBox(height: 4),
              const Text(
                'Choose how you will pay the remaining balance after service completion:',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedGreyText,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),

              _buildPaymentOption(
                value: 'cash',
                title: 'Cash After Service',
                subtitle:
                    'Pay the remaining balance in cash directly to your service specialist upon completion.',
                icon: Icons.payments_rounded,
              ),

              const SizedBox(height: 10),

              _buildPaymentOption(
                value: 'direct_upi',
                title: 'Direct UPI After Service',
                subtitle:
                    'Pay the remaining balance via UPI upon service completion.',
                icon: Icons.qr_code_2_rounded,
              ),

              const SizedBox(height: 24),

              // 5. Price Breakdown
              _buildSectionTitle('Bill Details'),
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
                    _buildBillRow(
                      'Service Total',
                      hasPrice
                          ? widget.service.formattedPrice
                          : 'To be confirmed by Mopster',
                    ),
                    const SizedBox(height: 10),
                    _buildBillRow(
                      'Booking Advance Due Now',
                      '₹${advanceAmt.toStringAsFixed(0)}',
                      isGreen: true,
                    ),
                    const SizedBox(height: 10),
                    _buildBillRow(
                      'Remaining Balance (After Service)',
                      hasPrice
                          ? '₹${remainingBalance.toStringAsFixed(0)}'
                          : 'Confirmed rate minus ₹100',
                    ),
                    const Divider(height: 26, color: AppColors.softBorder),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Advance Status Upon Submit',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.lightBeige,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.softBorder),
                          ),
                          child: Text(
                            _advancePaidSubmitted
                                ? 'Pending Verification'
                                : 'Unpaid (₹100 Due)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.statusPending,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 6. Cancellation & Refund Policy Banner (Required verbatim notice)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(
                      Icons.policy_outlined,
                      color: Color(0xFFB45309),
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Booking & Cancellation Policy',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            ServicePricingConfig.cancellationPolicyText,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF78350F),
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Approval Required Notice
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lightBeige,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.softBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(
                      Icons.hourglass_top_rounded,
                      color: AppColors.accentOlive,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Approval Required: This booking request will be saved as "Pending Approval". The business owner will review your booking and advance payment before confirming.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.darkCharcoal,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // Submit Request Button
              CustomButton(
                text: 'Submit Booking Request',
                icon: Icons.arrow_forward_rounded,
                isLoading: _isSubmitting,
                onPressed: _isSubmitting ? null : _handleConfirmBooking,
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdvancePaymentQrCard() {
    final bool hasQr = ServicePricingConfig.hasConfiguredQrAsset;

    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Scan Mopster QR to Pay ₹100',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lightBeige,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'MANUAL VERIFY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryForestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // QR Image or Clearly Labelled Placeholder Slot
          Center(
            child: Container(
              width: 210,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: hasQr
                      ? AppColors.primaryForestGreen
                      : AppColors.softBorderStrong,
                  width: 1.5,
                ),
              ),
              child: hasQr
                  ? Column(
                      children: [
                        Image.asset(
                          ServicePricingConfig.paymentQrAssetPath,
                          height: 165,
                          width: 165,
                          fit: BoxFit.contain,
                          errorBuilder: (ctx, error, stackTrace) =>
                              _buildQrPlaceholderInner(),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Official Mopster Payment QR',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryForestGreen,
                          ),
                        ),
                      ],
                    )
                  : _buildQrPlaceholderInner(),
            ),
          ),

          const SizedBox(height: 14),

          // Manual verification transparency note
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightBeige,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.softBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Icon(Icons.verified_user_outlined,
                    size: 16, color: AppColors.primaryForestGreen),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ServicePricingConfig.paymentVerificationNotice,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.darkCharcoal,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              value: _advancePaidSubmitted,
              onChanged: (val) {
                setState(() {
                  _advancePaidSubmitted = val ?? false;
                });
              },
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primaryForestGreen,
              title: const Text(
                'I have paid ₹100 advance via QR (submit for owner manual verification)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ),
          ),

          if (_advancePaidSubmitted) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _upiRefController,
              decoration: InputDecoration(
                labelText: 'UPI Reference / Transaction ID (UTR)',
                hintText: 'e.g. 12-digit UPI Ref No. for owner verification',
                labelStyle: const TextStyle(
                    fontSize: 12, color: AppColors.mutedGreyText),
                hintStyle: const TextStyle(
                    fontSize: 12, color: AppColors.mutedGreyText),
                prefixIcon: const Icon(Icons.receipt_long_rounded,
                    size: 18, color: AppColors.primaryForestGreen),
                filled: true,
                fillColor: AppColors.lightBeige.withOpacity(0.5),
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
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQrPlaceholderInner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            color: AppColors.lightBeige,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.softBorder),
          ),
          child: const Icon(
            Icons.qr_code_2_rounded,
            size: 68,
            color: AppColors.primaryForestGreen,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Mopster UPI QR Placeholder',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Official payment QR will appear here once uploaded by Mopster.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.mutedGreyText,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedPaymentMethod == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = value;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.ivoryCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                isSelected ? AppColors.primaryForestGreen : AppColors.softBorder,
            width: isSelected ? 2.0 : 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primaryForestGreen.withOpacity(0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.lightBeige,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected
                    ? AppColors.primaryForestGreen
                    : AppColors.mutedGreyText,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? AppColors.primaryForestGreen
                          : AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.mutedGreyText,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? AppColors.primaryForestGreen
                      : AppColors.softBorder,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryForestGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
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
          width: 95,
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

  Widget _buildBillRow(String label, String value, {bool isGreen = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.mutedGreyText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color:
                isGreen ? AppColors.primaryForestGreen : AppColors.darkCharcoal,
          ),
        ),
      ],
    );
  }
}
