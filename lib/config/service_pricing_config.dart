/// Central launch configuration for Mopster pricing, advance payment, and QR settings.
///
/// ITEMS MARKED `TODO (OWNER CONFIGURATION)` MUST BE SET BEFORE PUBLIC LAUNCH
/// rather than relying on placeholder values.
class ServicePricingConfig {
  /// Standard pre-booking advance required to confirm a booking.
  static const double advanceBookingAmount = 100.0;

  /// Exact cancellation and refund policy shown before booking confirmation.
  static const String cancellationPolicyText =
      '₹100 advance payment is required to confirm the booking. '
      'The advance is non-refundable if the customer cancels. '
      'Genuine exceptional reasons may be reviewed by Mopster.';

  /// Payment verification transparency notice (no false automatic claims).
  static const String paymentVerificationMethod = 'Manual Verification';
  static const String paymentVerificationNotice =
      'Advance payment via QR is manually verified by the Mopster team '
      'against your UPI reference/receipt. Your booking advance will remain '
      'pending verification until confirmed by the owner.';

  /// TODO (OWNER CONFIGURATION):
  /// Add your official Mopster UPI payment QR image to `assets/images/`
  /// (for example: `'assets/images/mopster_payment_qr.png'`), ensure it is
  /// included under `flutter: assets:` in `pubspec.yaml`, and set that path here.
  /// Leave empty (`''`) to show the labelled QR configuration placeholder.
  static const String paymentQrAssetPath = '';

  static bool get hasConfiguredQrAsset => paymentQrAssetPath.trim().isNotEmpty;

  /// TODO (OWNER CONFIGURATION):
  /// Configure base prices (in ₹) and estimated durations for Car Washing
  /// subcategories and Solar Cleaning below (or manage them in Supabase `services`).
  /// Leaving `0.0` marks the rate as "To be confirmed by Mopster" without
  /// inventing placeholder prices.
  static const double carWashExternalBasePrice = 0.0;
  static const String carWashExternalDuration = 'To be confirmed';

  static const double carWashDeepBasePrice = 0.0;
  static const String carWashDeepDuration = 'To be confirmed';

  static const double solarCleaningBasePrice = 0.0;
  static const String solarCleaningDuration = 'To be confirmed';
}
