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
  String _selectedPaymentMethod = 'cash'; // 'cash' or 'qr'
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    SampleServices.syncFromCloud();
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

    // Always read the latest configured price so booking matches owner updates
    final verifiedService = SampleServices.getById(widget.service.id) ?? widget.service;

    setState(() {
      _isSubmitting = true;
    });

    final currentUid = AuthService().currentUserId;
    final bool isQr = _selectedPaymentMethod == 'qr';

    final String paymentMethodLabel =
        isQr ? 'QR payment after service' : 'Cash after service';

    // Never mark a payment as completed unless genuinely verified by owner
    final String initialPaymentStatus = isQr
        ? 'Pending (QR payment after service)'
        : 'Pending (Cash after service)';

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
      paymentStatus: initialPaymentStatus,
      bookingStatus: 'Pending Approval',
      assignedStaff: 'Unassigned',
      createdAt: DateTime.now(),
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

    return ValueListenableBuilder<int>(
      valueListenable: SampleServices.pricingVersion,
      builder: (context, _, _) {
        final activeService =
            SampleServices.getById(widget.service.id) ?? widget.service;
        final bool hasPrice = activeService.isPriceConfigured;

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
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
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
                      border:
                          Border.all(color: AppColors.softBorder, width: 1.2),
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
                              activeService.imagePath,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                decoration: BoxDecoration(
                                  color: AppColors.lightBeige,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: AppColors.softBorder),
                                ),
                                child: Icon(
                                  activeService.icon,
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
                                activeService.title,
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
                                  '${activeService.categoryName} • ${activeService.duration}',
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
                            activeService.formattedPrice,
                            style: AppTypography.headingSmall(
                              color: hasPrice
                                  ? AppColors.primaryForestGreen
                                  : AppColors.mutedGreyText,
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
                      border:
                          Border.all(color: AppColors.softBorder, width: 1.2),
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
                          value:
                              '${widget.customerName} • ${widget.customerPhone}',
                        ),
                        const Divider(height: 24, color: AppColors.softBorder),
                        _buildDetailRow(
                          icon: Icons.location_on_rounded,
                          label: 'Service Address',
                          value:
                              '${widget.fullAddress}\nLocality: ${widget.dhuleArea}, Dhule',
                        ),
                        if (widget.specialInstructions.isNotEmpty) ...[
                          const Divider(
                              height: 24, color: AppColors.softBorder),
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

                  // 3. Payment Method (Strictly Cash after service OR QR payment after service)
                  _buildSectionTitle('Payment Method'),
                  const SizedBox(height: 4),
                  const Text(
                    'Pay the full service amount after the service is completed:',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.mutedGreyText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),

                  _buildPaymentOption(
                    value: 'cash',
                    title: 'Cash after service',
                    subtitle:
                        'Pay the full service amount in cash after completion.',
                    icon: Icons.payments_rounded,
                  ),

                  const SizedBox(height: 10),

                  _buildPaymentOption(
                    value: 'qr',
                    title: 'QR payment after service',
                    subtitle:
                        'Scan the Mopster payment QR after completion. Owner verifies QR receipt manually.',
                    icon: Icons.qr_code_2_rounded,
                  ),

                  if (_selectedPaymentMethod == 'qr') ...[
                    const SizedBox(height: 12),
                    _buildQrPreviewCard(),
                  ],

                  const SizedBox(height: 24),

                  // 4. Price Breakdown
                  _buildSectionTitle('Bill Details'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.ivoryCard,
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: AppColors.softBorder, width: 1.2),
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
                          'Service Rate',
                          activeService.formattedPrice,
                        ),
                        const SizedBox(height: 10),
                        _buildBillRow(
                          'Payment Schedule',
                          'Pay after service completion',
                          isGreen: true,
                        ),
                        const Divider(height: 24, color: AppColors.softBorder),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Payable After Service',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                            Text(
                              activeService.formattedPrice,
                              style: AppTypography.headingLarge(
                                color: hasPrice
                                    ? AppColors.primaryForestGreen
                                    : AppColors.mutedGreyText,
                                fontSize: hasPrice ? 20 : 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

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
                            'Approval Required: This booking request will be saved as "Pending Approval". The business owner will review your requested time and address before confirming.',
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
      },
    );
  }

  Widget _buildQrPreviewCard() {
    final bool hasQr = ServicePricingConfig.hasConfiguredQrAsset;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.softBorderStrong, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mopster Payment QR',
                style: TextStyle(
                  fontSize: 14,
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
                  'PAY AFTER SERVICE',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryForestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 210,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: hasQr
                      ? AppColors.primaryForestGreen
                      : AppColors.softBorderStrong,
                  width: 1.4,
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
          const SizedBox(height: 12),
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
        ],
      ),
    );
  }

  Widget _buildQrPlaceholderInner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.lightBeige,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.softBorder),
          ),
          child: const Icon(
            Icons.qr_code_2_rounded,
            size: 62,
            color: AppColors.primaryForestGreen,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Mopster Payment QR Placeholder',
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
