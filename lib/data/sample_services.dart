import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/service_pricing_config.dart';
import '../models/service_item.dart';

/// Central reusable data source for Mopster services.
/// NOTE: Configurable for Dhule city. Ratings and reviews are dynamically populated
/// from genuine customer reviews; no fake default ratings or seed scores are displayed.
class SampleServices {
  static final Map<String, Map<String, dynamic>> _cloudOverrides = {};

  /// Notifies customer UI screens whenever owner updates service prices in Supabase.
  static final ValueNotifier<int> pricingVersion = ValueNotifier<int>(0);
  static RealtimeChannel? _servicesRealtimeChannel;

  static const List<ServiceItem> _baseServices = [
    // ==========================================
    // 1. CLEANING SERVICES (Dhule Home Services)
    // ==========================================
    ServiceItem(
      id: 'clean_deep',
      title: 'Deep Home Cleaning',
      category: ServiceCategory.cleaning,
      shortDescription:
          'Intensive whole-home scrub, degreasing, and sanitization for total freshness.',
      fullDescription:
          'Complete end-to-end deep cleaning for your house in Dhule. Our trained staff handles hard-water stains, floor scrubbing with safe eco-friendly agents, ceiling fan wiping, cobweb removal, and switchboard care. Perfect before festivals, house warmings, or seasonal cleanups.',
      basePrice: 2499.0,
      duration: '4 - 5 hours',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Floor mechanical scrubbing & wet mop',
        'Ceiling fans, light fixtures & switchboards dusting',
        'Doors, windows & glass pane washing',
        'Cabinet exterior & under-furniture dusting',
        'Full bathroom and kitchen sanitization',
      ],
      exclusions: [
        'Wall repainting or heavy repair work',
        'Appliance repair (refrigerator / AC mechanical repairs)',
      ],
      icon: Icons.cleaning_services_rounded,
      tag: 'Most Popular',
      isPopular: true,
      imageAsset: 'assets/images/services/clean_deep.jpg',
    ),

    ServiceItem(
      id: 'clean_bathroom',
      title: 'Bathroom Cleaning',
      category: ServiceCategory.cleaning,
      shortDescription:
          'Descaling, tile stain removal, mirror polishing, and germ sanitization.',
      fullDescription:
          'Thorough cleaning and descaling of bathroom tiles, toilet bowl, taps, shower heads, and mirrors. Eliminates yellow stains, water marks, mold, and unpleasant odors, leaving your bathroom hygienic and fresh.',
      basePrice: 499.0,
      duration: '60 - 75 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Tile scrubbing & hard-water stain removal',
        'Toilet bowl, washbasin & shower descaling',
        'Mirror & glass partition streak-free wipe',
        'Drain declog inspection & deodorization',
      ],
      exclusions: [
        'Plumbing pipe replacement',
        'Grout replacement / re-tiling',
      ],
      icon: Icons.bathtub_rounded,
      tag: 'Best Value',
      isPopular: true,
      imageAsset: 'assets/images/services/clean_bathroom.jpg',
    ),

    ServiceItem(
      id: 'clean_kitchen',
      title: 'Kitchen Cleaning',
      category: ServiceCategory.cleaning,
      shortDescription:
          'Degreasing stovetop, chimney surface, countertop, sink & cabinet wiping.',
      fullDescription:
          'Specialized kitchen cleaning designed for Indian cooking residues. Removes grease, oil splatters, and stubborn stains from the stove, chimney exteriors, tiled backsplash, and stainless steel sinks.',
      basePrice: 899.0,
      duration: '90 - 120 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Stovetop & gas burner degreasing',
        'Chimney outer surface wipe & filter rinse',
        'Tile backsplash scrub & oil removal',
        'Sink descaling & faucet shine',
        'Kitchen cabinet exterior wipe down',
      ],
      exclusions: [
        'Chimney motor dismantling / repairs',
        'Pest control chemical spraying',
      ],
      icon: Icons.countertops_rounded,
      tag: 'Kitchen Hero',
      isPopular: true,
      imageAsset: 'assets/images/services/clean_kitchen.jpg',
    ),

    ServiceItem(
      id: 'clean_fullhome',
      title: 'Full-Home Cleaning',
      category: ServiceCategory.cleaning,
      shortDescription:
          'Standard comprehensive cleaning of living rooms, bedrooms, and common areas.',
      fullDescription:
          'A reliable, thorough cleaning service covering all living rooms, bedrooms, balconies, and entryways. Ideal for regular monthly hygiene maintenance for families across Dhule.',
      basePrice: 1699.0,
      duration: '3 - 4 hours',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Living room & bedrooms sweeping & wet mopping',
        'Furniture surface dusting & vacuuming',
        'Balcony floor washing & railing wipe',
        'Doors, grilles & window sill dusting',
        'Trash disposal and freshener spray',
      ],
      exclusions: [
        'Terrace waterproofing',
        'Heavy furniture relocation outside the house',
      ],
      icon: Icons.home_work_rounded,
      tag: 'Family Favorite',
      isPopular: false,
      imageAsset: 'assets/images/services/clean_fullhome.jpg',
    ),

    ServiceItem(
      id: 'clean_dusting',
      title: 'Dusting & General Cleaning',
      category: ServiceCategory.cleaning,
      shortDescription:
          'Quick touch-up cleaning: fan dusting, cobwebs, dry vacuuming, and mopping.',
      fullDescription:
          'Need your home spruced up before guests arrive? This express general cleaning takes care of ceiling cobwebs, dry dust on furniture, curtain dusting, and aromatic floor mopping.',
      basePrice: 599.0,
      duration: '90 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Ceiling cobweb removal from all rooms',
        'Sofa & upholstery dry dusting',
        'Fan blade and photo frame wipe down',
        'Fragrant disinfectant floor mop',
      ],
      exclusions: [
        'Wet shampooing of carpets or mattresses',
        'Deep chemical scrubbing',
      ],
      icon: Icons.dry_cleaning_rounded,
      tag: 'Express',
      isPopular: false,
      imageAsset: 'assets/images/services/clean_dusting.jpg',
    ),

    // ==========================================
    // 2. GARDENING SERVICES (Dhule Garden & Plant Care)
    // ==========================================
    ServiceItem(
      id: 'garden_care',
      title: 'Plant Care & Nourishment',
      category: ServiceCategory.gardening,
      shortDescription:
          'Nutrient feeding, organic pest spray, leaf wiping, and health diagnosis.',
      fullDescription:
          'Expert care for your balcony and terrace potted plants. Our Dhule gardening specialist inspects plant health, removes yellowing foliage, loosens topsoil, applies organic vermicompost, and sprays neem oil to prevent insects.',
      basePrice: 449.0,
      duration: '60 - 90 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Topsoil aeration (khurpi khodai)',
        'Organic compost / vermicompost top dressing',
        'Organic neem oil pest protection spray',
        'Dead leaves trimming & gentle leaf wash',
      ],
      exclusions: [
        'Purchase cost of newly added exotic plants',
        'Major drip irrigation pipe installation',
      ],
      icon: Icons.eco_rounded,
      tag: 'Top Rated',
      isPopular: true,
      imageAsset: 'assets/images/services/garden_care.jpg',
    ),

    ServiceItem(
      id: 'garden_cleanup',
      title: 'Garden Cleanup & Debris Removal',
      category: ServiceCategory.gardening,
      shortDescription:
          'Complete cleanup of dry leaves, weed removal, walkway clearing & garden tidying.',
      fullDescription:
          'Transforms overgrown and messy garden yards into clean, peaceful outdoor spaces. We pull out stubborn wild weeds, rake dry fallen leaves, edge stone pathways, and bag up organic yard waste neatly.',
      basePrice: 799.0,
      duration: '2 - 3 hours',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Manual removal of wild weeds and thorny shrubs',
        'Dry leaf raking and courtyard sweeping',
        'Trimming runaway creepers and vines',
        'Collection and bagging of plant debris',
      ],
      exclusions: [
        'Tree felling (cutting down mature tree trunks)',
        'Construction debris / cement removal',
      ],
      icon: Icons.yard_rounded,
      tag: 'High Demand',
      isPopular: true,
      imageAsset: 'assets/images/services/garden_cleanup.jpg',
    ),

    ServiceItem(
      id: 'garden_pruning',
      title: 'Plant & Shrub Pruning',
      category: ServiceCategory.gardening,
      shortDescription:
          'Artful shaping of shrubs, rose bushes, hedges, and flowering plants.',
      fullDescription:
          'Proper pruning stimulates fresh blooms and healthy branches. Handled with sterilized pruning shears, we shape your garden hedges, trim rose bushes for winter/spring flowering, and remove diseased stems safely.',
      basePrice: 599.0,
      duration: '90 - 120 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Hedge clipping & geometric shaping',
        'Rose bush deadheading and cut sealing',
        'Removal of deadwood and infected twigs',
        'Application of antifungal paste on cut edges',
      ],
      exclusions: [
        'Tall tree branch climbing beyond 10 feet',
        'Electrified power pole clearances',
      ],
      icon: Icons.content_cut_rounded,
      tag: 'Craftsman',
      isPopular: false,
      imageAsset: 'assets/images/services/garden_pruning.jpg',
    ),

    ServiceItem(
      id: 'garden_lawn',
      title: 'Lawn Maintenance & Mowing',
      category: ServiceCategory.gardening,
      shortDescription:
          'Uniform lawn mowing, edge border trimming, aeration, and grass fertilization.',
      fullDescription:
          'Keep your Dhule bungalow or society lawn green, soft, and uniformly cut. Includes grass cutting with calibrated mowers, precision border trimming near flower beds, and organic lawn feed application.',
      basePrice: 999.0,
      duration: '2 - 3 hours',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Uniform grass mowing (up to 1,000 sq ft)',
        'Edging along sidewalks and flower borders',
        'Raking up grass clippings',
        'Lawn fertilizer application',
      ],
      exclusions: [
        'New lawn sod turf laying',
        'Excavator leveling',
      ],
      icon: Icons.grass_rounded,
      tag: 'Estate Favorite',
      isPopular: false,
      imageAsset: 'assets/images/services/garden_lawn.jpg',
    ),

    ServiceItem(
      id: 'garden_potting',
      title: 'Plant Potting & Repotting',
      category: ServiceCategory.gardening,
      shortDescription:
          'Transfer root-bound plants to fresh soil mix, terracotta pots, or planters.',
      fullDescription:
          'Plants stop growing when their roots choke in old, compacted soil. We prepare a premium potting mix (soil, coco peat, vermicompost, perlite), untangle root balls, and transplant your favorite plants into larger planters.',
      basePrice: 499.0,
      duration: '60 - 90 mins',
      rating: null,
      reviewCount: 0,
      inclusions: [
        'Repotting up to 5 medium planters (labor & soil mixing)',
        'Root inspection & root rot treatment',
        'Drainage gravel layer addition',
        'Initial watering with seaweed extract tonic',
      ],
      exclusions: [
        'Supply of ceramic/designer pots (customer provides or pays separately)',
        'Purchase cost of exotic plant specimens',
      ],
      icon: Icons.local_florist_rounded,
      tag: 'Plant Health',
      isPopular: false,
      imageAsset: 'assets/images/services/garden_potting.jpg',
    ),

    // ==========================================
    // 3. CAR WASHING SUBCATEGORIES
    // ==========================================
    ServiceItem(
      id: 'car_wash_external',
      title: 'External',
      category: ServiceCategory.carWashing,
      shortDescription: '',
      fullDescription: '',
      basePrice: ServicePricingConfig.carWashExternalBasePrice,
      duration: ServicePricingConfig.carWashExternalDuration,
      rating: null,
      reviewCount: 0,
      inclusions: [],
      exclusions: [],
      icon: Icons.local_car_wash_rounded,
      tag: '',
      isPopular: false,
      imageAsset: 'assets/images/services/car_wash.jpg',
    ),

    ServiceItem(
      id: 'car_wash_deep',
      title: 'Deep Cleaning',
      category: ServiceCategory.carWashing,
      shortDescription: '',
      fullDescription: '',
      basePrice: ServicePricingConfig.carWashDeepBasePrice,
      duration: ServicePricingConfig.carWashDeepDuration,
      rating: null,
      reviewCount: 0,
      inclusions: [],
      exclusions: [],
      icon: Icons.directions_car_filled_rounded,
      tag: '',
      isPopular: false,
      imageAsset: 'assets/images/services/car_wash_deep.jpg',
    ),

    // ==========================================
    // 4. SOLAR CLEANING
    // ==========================================
    ServiceItem(
      id: 'solar_cleaning',
      title: 'Solar Cleaning',
      category: ServiceCategory.solarCleaning,
      shortDescription: '',
      fullDescription: '',
      basePrice: ServicePricingConfig.solarCleaningBasePrice,
      duration: ServicePricingConfig.solarCleaningDuration,
      rating: null,
      reviewCount: 0,
      inclusions: [],
      exclusions: [],
      icon: Icons.solar_power_rounded,
      tag: '',
      isPopular: false,
      imageAsset: 'assets/images/services/solar_cleaning.jpg',
    ),
  ];

  static const Set<String> ownerEditablePriceIds = {
    'car_wash_external',
    'car_wash_deep',
    'solar_cleaning',
  };

  /// All configured services, applying live owner pricing overrides for configurable
  /// services (Car Washing External/Deep Cleaning and Solar Cleaning) without changing
  /// other service prices or importing fake ratings.
  static List<ServiceItem> get allServices {
    if (_cloudOverrides.isEmpty) return _baseServices;
    return _baseServices.map((s) {
      final override = _cloudOverrides[s.id];
      if (override == null) return s;
      // Strictly preserve existing prices for Home Cleaning and Gardening
      final double resolvedPrice = ownerEditablePriceIds.contains(s.id)
          ? ((override['base_price'] as num?)?.toDouble() ?? s.basePrice)
          : s.basePrice;
      final cloudDesc = override['short_description'] as String?;
      final cloudFull = override['full_description'] as String?;
      final cloudDuration = override['duration'] as String?;
      return s.copyWith(
        basePrice: resolvedPrice,
        shortDescription: (cloudDesc != null && cloudDesc.trim().isNotEmpty)
            ? cloudDesc
            : s.shortDescription,
        fullDescription: (cloudFull != null && cloudFull.trim().isNotEmpty)
            ? cloudFull
            : s.fullDescription,
        duration:
            (cloudDuration != null && cloudDuration.trim().isNotEmpty)
                ? cloudDuration
                : s.duration,
      );
    }).toList();
  }

  /// Apply an immediate in-memory price override (e.g. right after owner updates or in tests)
  static void setLocalPriceOverride(String serviceId, double newPrice) {
    if (!ownerEditablePriceIds.contains(serviceId)) return;
    _cloudOverrides[serviceId] = {
      ...(_cloudOverrides[serviceId] ?? {}),
      'id': serviceId,
      'base_price': newPrice,
    };
    pricingVersion.value++;
  }

  static void clearPriceOverrides() {
    _cloudOverrides.clear();
    pricingVersion.value++;
  }

  /// Fetch owner-configured service rates from Supabase `services` table
  /// and subscribe to live updates. Strictly ignores `rating` and `review_count`.
  static Future<void> syncFromCloud() async {
    try {
      final supabase = Supabase.instance.client;
      final res = await supabase
          .from('services')
          .select('id, base_price, duration, short_description, full_description');
      final list = res as List<dynamic>;
      bool changed = false;
      for (final row in list) {
        if (row is Map<String, dynamic>) {
          final id = row['id']?.toString();
          if (id != null && id.isNotEmpty) {
            _cloudOverrides[id] = row;
            changed = true;
          }
        }
      }
      if (changed) {
        pricingVersion.value++;
      }
      _setupRealtimeSubscription();
    } catch (e) {
      debugPrint('Note: Service pricing cloud sync skipped: $e');
    }
  }

  static void _setupRealtimeSubscription() {
    if (_servicesRealtimeChannel != null) return;
    try {
      final supabase = Supabase.instance.client;
      _servicesRealtimeChannel = supabase.channel('public_services_pricing_sync')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'services',
          callback: (payload) {
            syncFromCloud();
          },
        )
        ..subscribe();
    } catch (_) {}
  }

  /// Get cleaning services only
  static List<ServiceItem> get cleaningServices =>
      allServices.where((s) => s.category == ServiceCategory.cleaning).toList();

  /// Get gardening services only
  static List<ServiceItem> get gardeningServices =>
      allServices.where((s) => s.category == ServiceCategory.gardening).toList();

  /// Get car washing subcategories only (strictly External & Deep Cleaning)
  static List<ServiceItem> get carWashingServices =>
      allServices.where((s) => s.category == ServiceCategory.carWashing).toList();

  /// Get solar cleaning services only
  static List<ServiceItem> get solarCleaningServices =>
      allServices.where((s) => s.category == ServiceCategory.solarCleaning).toList();

  /// Get popular services
  static List<ServiceItem> get popularServices =>
      allServices.where((s) => s.isPopular).toList();

  /// Find service by ID
  static ServiceItem? getById(String id) {
    try {
      return allServices.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }
}
