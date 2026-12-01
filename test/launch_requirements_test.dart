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
import 'package:mopster/screens/services_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await BookingStorage().clearCustomerProfile();
    await BookingStorage().init();
  });

  group('Launch Requirements End-to-End Verification', () {
    testWidgets('Home page shows ONLY the 4 service categories without extra promo sections',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Categories present
      expect(find.text('Home Cleaning'), findsOneWidget);
      expect(find.text('Gardening Care'), findsOneWidget);
      expect(find.text('Car Washing'), findsOneWidget);
      expect(find.text('Solar Cleaning'), findsOneWidget);

      // Extra promotional sections / featured lists removed
      expect(find.text('Popular in Dhule'), findsNothing);
      expect(find.text('Mopster Dhule Promise'), findsNothing);
      expect(find.text('100% ECO-VERIFIED CARE'), findsNothing);
    });

    testWidgets('Car Washing shows exactly External and Deep Cleaning subcategories',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ServicesListScreen(category: ServiceCategory.carWashing),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('External'), findsOneWidget);
      expect(find.text('Deep Cleaning'), findsOneWidget);
      expect(find.text('Doorstep Car Wash & Detailing'), findsNothing);
      // No fake rating stars shown
      expect(find.text('4.5'), findsNothing);
      expect(find.text('4.8'), findsNothing);
      expect(find.text('4.9'), findsNothing);
      expect(find.text('5.0'), findsNothing);
    });

    testWidgets(
        'BookingSummaryScreen displays ₹100 advance, QR placeholder, manual verification, and exact cancellation policy',
        (WidgetTester tester) async {
      final kitchenService = SampleServices.getById('clean_kitchen')!;

      await tester.pumpWidget(
        MaterialApp(
          home: BookingSummaryScreen(
            service: kitchenService,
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

      expect(find.textContaining('₹100'), findsWidgets);
      expect(find.textContaining('₹799'), findsWidgets); // 899 - 100
      expect(find.text('Mopster UPI QR Placeholder'), findsOneWidget);
      expect(find.text('MANUAL VERIFY'), findsOneWidget);
      expect(find.text(ServicePricingConfig.cancellationPolicyText),
          findsOneWidget);
      // Advance starts as Unpaid unless customer submits ref and owner verifies manually
      expect(find.text('Unpaid (₹100 Due)'), findsOneWidget);
    });

    test('Solar Cleaning booking works with unconfigured rate without negative balance',
        () async {
      final storage = BookingStorage();
      final solarService = SampleServices.getById('solar_cleaning')!;
      expect(solarService.isPriceConfigured, isFalse);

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
        advanceStatus: 'Pending Manual Verification',
        advanceReference: '412345678901',
        specialInstructions: 'Terrace solar array',
      );

      final saved = await storage.addBooking(solarBooking);
      expect(saved, isTrue);

      final stored = storage.getById('MOP-SOLAR-001')!;
      expect(stored.isTotalAmountConfigured, isFalse);
      expect(stored.remainingBalance, 0.0); // Never negative
      expect(stored.formattedAmount, 'To be confirmed');
      expect(stored.formattedRemainingBalance, contains('To be confirmed'));
      expect(stored.isAdvanceVerified, isFalse); // Not auto-marked Paid!
      expect(stored.isAdvancePendingVerification, isTrue);
      expect(stored.displayInstructions, 'Terrace solar array');
    });

    test('Cancellation reason & owner exceptional refund review lifecycle works',
        () async {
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
        advanceStatus: 'Paid (₹100 Verified)',
      );
      await storage.addBooking(booking);

      final cancelled = await storage.cancelBookingWithReason(
        'MOP-CANC-001',
        reason: 'Hospital emergency in family',
        requestExceptionalReview: true,
      );
      expect(cancelled, isTrue);

      final afterCancel = storage.getById('MOP-CANC-001')!;
      expect(afterCancel.isCancelled, isTrue);
      expect(afterCancel.cancellationReason, 'Hospital emergency in family');
      expect(afterCancel.refundStatus, contains('Under Review'));

      // Owner reviews and approves + processes refund
      await storage.updateRefundDecision(
        'MOP-CANC-001',
        refundStatus: 'Refund Processed (₹100 Returned)',
        reviewNote: 'Verified medical emergency; ₹100 refunded via UPI.',
      );

      final afterReview = storage.getById('MOP-CANC-001')!;
      expect(afterReview.refundStatus, 'Refund Processed (₹100 Returned)');
      expect(afterReview.refundReviewNote,
          'Verified medical emergency; ₹100 refunded via UPI.');
      expect(afterReview.advanceStatus, contains('Refunded'));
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
