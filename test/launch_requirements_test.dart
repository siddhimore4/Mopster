import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mopster/config/service_pricing_config.dart';
import 'package:mopster/data/booking_storage.dart';
import 'package:mopster/data/sample_services.dart';
import 'package:mopster/models/booking_model.dart';
import 'package:mopster/models/service_item.dart';
import 'package:mopster/screens/booking_details_screen.dart';
import 'package:mopster/screens/booking_summary_screen.dart';
import 'package:mopster/screens/home_screen.dart';
import 'package:mopster/screens/service_detail_screen.dart';
import 'package:mopster/screens/services_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SampleServices.clearPriceOverrides();
    await BookingStorage().clearCustomerProfile();
    await BookingStorage().init();
  });

  tearDown(() {
    SampleServices.clearPriceOverrides();
  });

  group('Launch Requirements & Home Layout Verification', () {
    testWidgets(
        'HomeScreen displays reference layout structure with Mopster content only and no fake promos/ratings',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Top location + search bar + Mopster hero + 4 categories grid
      expect(find.textContaining('Dhule'), findsWidgets);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Service Categories'), findsOneWidget);
      expect(find.text('Home Cleaning'), findsWidgets);
      expect(find.text('Gardening Care'), findsOneWidget);
      expect(find.text('Car Washing'), findsWidgets);
      expect(find.text('Solar Cleaning'), findsWidgets);

      // No fabricated promotional offers, coupons, trust badges, or default ratings
      expect(find.textContaining('% OFF'), findsNothing);
      expect(find.text('Mopster Dhule Promise'), findsNothing);
      expect(find.text('100% ECO-VERIFIED CARE'), findsNothing);
      expect(find.text('4.8'), findsNothing);
      expect(find.text('4.9'), findsNothing);
      expect(find.text('5.0'), findsNothing);
    });

    testWidgets(
        'Car Washing shows strictly External and Deep Cleaning with "Price not set" before configuration',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ServicesListScreen(category: ServiceCategory.carWashing),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('External'), findsOneWidget);
      expect(find.text('Deep Cleaning'), findsOneWidget);
      expect(find.text('Price not set'), findsNWidgets(2));
      expect(find.text('Doorstep Car Wash & Detailing'), findsNothing);
    });

    testWidgets(
        'Owner live pricing updates Car Washing and Solar Cleaning automatically while preserving existing Home Cleaning prices',
        (WidgetTester tester) async {
      // Attempt to change an existing Home Cleaning price -> must be ignored
      final originalDeepPrice = SampleServices.getById('clean_deep')!.basePrice;
      SampleServices.setLocalPriceOverride('clean_deep', 9999.0);
      expect(SampleServices.getById('clean_deep')!.basePrice, originalDeepPrice);

      // Update configurable Solar Cleaning & Car Washing prices
      SampleServices.setLocalPriceOverride('solar_cleaning', 599.0);
      SampleServices.setLocalPriceOverride('car_wash_external', 349.0);
      SampleServices.setLocalPriceOverride('car_wash_deep', 799.0);

      await tester.pumpWidget(
        const MaterialApp(
          home: ServicesListScreen(category: ServiceCategory.carWashing),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('₹349'), findsOneWidget);
      expect(find.text('₹799'), findsOneWidget);
      expect(find.text('Price not set'), findsNothing);

      // Live update while viewing ServiceDetailScreen for Solar Cleaning
      final solarBefore = SampleServices.getById('solar_cleaning')!;
      await tester.pumpWidget(
        MaterialApp(
          home: ServiceDetailScreen(service: solarBefore),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('₹599'), findsWidgets);

      SampleServices.setLocalPriceOverride('solar_cleaning', 649.0);
      await tester.pumpAndSettle();
      expect(find.text('₹649'), findsWidgets);
    });

    testWidgets(
        'BookingSummaryScreen removes ₹100 advance and displays only Cash after service and QR payment after service with live pricing',
        (WidgetTester tester) async {
      SampleServices.setLocalPriceOverride('solar_cleaning', 550.0);
      final solarService = SampleServices.getById('solar_cleaning')!;

      await tester.pumpWidget(
        MaterialApp(
          home: BookingSummaryScreen(
            service: solarService,
            customerName: 'Aarav Kulkarni',
            customerPhone: '+91 9823011223',
            dhuleArea: 'Deopur',
            fullAddress: 'Plot 5, Deopur, Dhule',
            bookingDate: DateTime.now().add(const Duration(days: 1)),
            timeSlot: '10:30 AM - 12:30 PM (Mid-day)',
            specialInstructions: 'Call on arrival',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Strictly only Cash after service & QR payment after service
      expect(find.text('Cash after service'), findsOneWidget);
      expect(find.text('QR payment after service'), findsOneWidget);
      expect(find.textContaining('₹550'), findsWidgets);

      // ₹100 advance scheme is completely removed
      expect(find.textContaining('₹100'), findsNothing);
      expect(find.textContaining('Advance'), findsNothing);

      // Tap QR payment after service -> displays clearly labelled QR placeholder + verification notice
      await tester.ensureVisible(find.text('QR payment after service'));
      await tester.tap(find.text('QR payment after service'));
      await tester.pumpAndSettle();

      expect(find.text('Mopster Payment QR Placeholder'), findsOneWidget);
      expect(
        find.text(ServicePricingConfig.paymentVerificationNotice),
        findsOneWidget,
      );

      // Live price change while on BookingSummaryScreen updates summary amount immediately
      SampleServices.setLocalPriceOverride('solar_cleaning', 699.0);
      await tester.pumpAndSettle();
      expect(find.textContaining('₹699'), findsWidgets);
    });

    test(
        'Unconfigured service booking displays "Price not set" and QR submission stays Awaiting QR Verification until owner confirms',
        () async {
      final storage = BookingStorage();
      final solarService = SampleServices.getById('solar_cleaning')!;
      expect(solarService.isPriceConfigured, isFalse);
      expect(solarService.formattedPrice, 'Price not set');

      final solarBooking = BookingModel(
        id: 'MOP-SOLAR-001',
        serviceId: solarService.id,
        serviceTitle: solarService.title,
        serviceCategory: solarService.categoryName,
        totalAmount: solarService.basePrice,
        customerName: 'Meera Patil',
        customerPhone: '+91 9823112345',
        dhuleArea: 'Walwadi',
        fullAddress: 'Bungalow 9, Walwadi, Dhule',
        bookingDate: DateTime.now().add(const Duration(days: 2)),
        timeSlot: '08:00 AM - 10:00 AM (Morning)',
        paymentMethod: 'QR payment after service',
        paymentStatus: 'Pending (QR payment after service)',
        specialInstructions: 'Terrace solar array',
      );

      final saved = await storage.addBooking(solarBooking);
      expect(saved, isTrue);

      final stored = storage.getById('MOP-SOLAR-001')!;
      expect(stored.isTotalAmountConfigured, isFalse);
      expect(stored.formattedAmount, 'Price not set');
      expect(stored.isPaymentVerified, isFalse);
      expect(stored.displayInstructions, 'Terrace solar array');

      // Customer submits QR payment reference -> Awaiting QR Verification (never auto-Paid)
      await storage.submitQrPaymentReference(
        'MOP-SOLAR-001',
        reference: '412345678901',
      );
      final awaitingQr = storage.getById('MOP-SOLAR-001')!;
      expect(awaitingQr.paymentReference, '412345678901');
      expect(awaitingQr.paymentStatus, 'Awaiting QR Verification');
      expect(awaitingQr.isQrAwaitingVerification, isTrue);
      expect(awaitingQr.isPaymentVerified, isFalse);

      // Owner verifies QR receipt -> marked Verified & Paid
      await storage.updatePaymentStatus(
        'MOP-SOLAR-001',
        'QR Payment Verified & Paid',
      );
      final verified = storage.getById('MOP-SOLAR-001')!;
      expect(verified.isPaymentVerified, isTrue);
      expect(verified.isQrAwaitingVerification, isFalse);
    });

    test('Booking cancellation records customer reason accurately', () async {
      final storage = BookingStorage();
      final booking = BookingModel(
        id: 'MOP-CANC-001',
        serviceId: 'clean_deep',
        serviceTitle: 'Deep Home Cleaning',
        serviceCategory: 'Home Cleaning',
        totalAmount: 2499.0,
        customerName: 'Sneha Joshi',
        customerPhone: '+91 9823556677',
        dhuleArea: 'Deopur',
        fullAddress: 'Flat 4, Deopur, Dhule',
        bookingDate: DateTime.now().add(const Duration(days: 2)),
        timeSlot: '10:30 AM - 12:30 PM (Mid-day)',
      );
      await storage.addBooking(booking);

      final cancelled = await storage.cancelBookingWithReason(
        'MOP-CANC-001',
        reason: 'Rescheduling to next week',
      );
      expect(cancelled, isTrue);

      final afterCancel = storage.getById('MOP-CANC-001')!;
      expect(afterCancel.isCancelled, isTrue);
      expect(afterCancel.cancellationReason, 'Rescheduling to next week');
    });

    testWidgets(
        'Worker assignment details visibility & background verification badge strictly follow rules',
        (WidgetTester tester) async {
      final storage = BookingStorage();

      // 1. Confirmed booking with NO worker yet
      final unassigned = BookingModel(
        id: 'MOP-WRK-001',
        serviceId: 'clean_bathroom',
        serviceTitle: 'Bathroom Cleaning',
        serviceCategory: 'Home Cleaning',
        totalAmount: 499.0,
        customerName: 'Rutuja Deshmukh',
        customerPhone: '+91 9823998877',
        dhuleArea: 'Pramod Nagar',
        fullAddress: 'House 22, Pramod Nagar, Dhule',
        bookingDate: DateTime.now().add(const Duration(days: 1)),
        timeSlot: '08:00 AM - 10:00 AM (Morning)',
        bookingStatus: 'Confirmed',
      );
      await storage.addBooking(unassigned);

      await tester.pumpWidget(
        MaterialApp(
          home: BookingDetailsScreen(booking: storage.getById('MOP-WRK-001')!),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your service professional will be assigned soon.'),
          findsOneWidget);
      expect(find.text('Background Check Verified'), findsNothing);

      // 2. Owner assigns worker WITHOUT marking background verified
      await storage.assignWorkerDetails(
        'MOP-WRK-001',
        workerName: 'Suresh Jadhav',
        workerPhone: '+91 9822112233',
        isBackgroundVerified: false,
      );
      await tester.pumpAndSettle();

      expect(find.text('Suresh Jadhav'), findsOneWidget);
      expect(find.text('+91 9822112233'), findsOneWidget);
      expect(find.text('Background Check Verified'), findsNothing);

      // 3. Owner confirms background check verification
      await storage.assignWorkerDetails(
        'MOP-WRK-001',
        workerName: 'Suresh Jadhav',
        workerPhone: '+91 9822112233',
        isBackgroundVerified: true,
      );
      await tester.pumpAndSettle();

      expect(find.text('Background Check Verified'), findsOneWidget);
    });
  });
}
