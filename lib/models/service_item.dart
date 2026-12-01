import 'package:flutter/material.dart';

enum ServiceCategory { cleaning, gardening, carWashing, solarCleaning }

class ServiceItem {
  final String id;
  final String title;
  final ServiceCategory category;
  final String shortDescription;
  final String fullDescription;
  final double basePrice;
  final String duration;
  final double? rating;
  final int reviewCount;
  final List<String> inclusions;
  final List<String> exclusions;
  final IconData icon;
  final String tag;
  final bool isPopular;
  final String? imageAsset;

  const ServiceItem({
    required this.id,
    required this.title,
    required this.category,
    required this.shortDescription,
    required this.fullDescription,
    required this.basePrice,
    required this.duration,
    this.rating,
    this.reviewCount = 0,
    required this.inclusions,
    required this.exclusions,
    required this.icon,
    this.tag = '',
    this.isPopular = false,
    this.imageAsset,
  });

  bool get isPriceConfigured => basePrice > 0;

  String get formattedPrice =>
      isPriceConfigured ? '₹${basePrice.toStringAsFixed(0)}' : 'Price on Request';

  bool get hasRatings => rating != null && reviewCount > 0;

  String get categoryName {
    switch (category) {
      case ServiceCategory.cleaning:
        return 'Home Cleaning';
      case ServiceCategory.gardening:
        return 'Gardening Care';
      case ServiceCategory.carWashing:
        return 'Car Washing';
      case ServiceCategory.solarCleaning:
        return 'Solar Cleaning';
    }
  }

  /// Resolved local asset path for this service's photo
  String get imagePath =>
      (imageAsset != null && imageAsset!.isNotEmpty)
          ? imageAsset!
          : 'assets/images/services/$id.jpg';

  ServiceItem copyWith({
    String? shortDescription,
    String? fullDescription,
    double? basePrice,
    String? duration,
    List<String>? inclusions,
    List<String>? exclusions,
  }) {
    return ServiceItem(
      id: id,
      title: title,
      category: category,
      shortDescription: shortDescription ?? this.shortDescription,
      fullDescription: fullDescription ?? this.fullDescription,
      basePrice: basePrice ?? this.basePrice,
      duration: duration ?? this.duration,
      rating: rating,
      reviewCount: reviewCount,
      inclusions: inclusions ?? this.inclusions,
      exclusions: exclusions ?? this.exclusions,
      icon: icon,
      tag: tag,
      isPopular: isPopular,
      imageAsset: imageAsset,
    );
  }
}
