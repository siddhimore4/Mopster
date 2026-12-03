/// Central configuration for Mopster service pricing and QR payment display.
///
/// ITEMS MARKED `TODO (OWNER CONFIGURATION)` CAN BE SET HERE OR UPDATED
/// LIVE BY THE OWNER IN THE BUSINESS OWNER PORTAL (stored in Supabase `services`).
class ServicePricingConfig {
  /// Payment verification transparency notice for QR payment after service.
  static const String paymentVerificationNotice =
      'QR payments are verified manually by the Mopster owner after service '
      'completion. Payment status remains "Awaiting Verification" until confirmed.';

  /// TODO (OWNER CONFIGURATION):
  /// Add your official Mopster UPI payment QR image to `assets/images/`
  /// (for example: `'assets/images/mopster_payment_qr.png'`), ensure it is
  /// declared in `pubspec.yaml`, and set that path here.
  /// Leave empty (`''`) to display the clearly labelled QR placeholder.
  static const String paymentQrAssetPath = '';

  static bool get hasConfiguredQrAsset => paymentQrAssetPath.trim().isNotEmpty;

  /// TODO (OWNER CONFIGURATION):
  /// Default prices for Car Washing (External & Deep Cleaning) and Solar Cleaning.
  /// Leaving `0.0` shows "Price not set" until configured here or updated via
  /// the Business Owner Portal.
  static const double carWashExternalBasePrice = 0.0;
  static const String carWashExternalDuration = 'Time not set';

  static const double carWashDeepBasePrice = 0.0;
  static const String carWashDeepDuration = 'Time not set';

  static const double solarCleaningBasePrice = 0.0;
  static const String solarCleaningDuration = 'Time not set';
}
