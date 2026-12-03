import 'package:flutter/material.dart';
import '../config/colors.dart';
import '../config/constants.dart';
import '../config/typography.dart';
import '../data/booking_storage.dart';
import '../data/sample_services.dart';
import '../models/service_item.dart';
import '../services/auth_service.dart';
import '../services/ratings_service.dart';
import 'service_detail_screen.dart';
import 'services_list_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onNavigateToBookings;
  final VoidCallback? onNavigateToProfile;

  const HomeScreen({
    super.key,
    this.onNavigateToBookings,
    this.onNavigateToProfile,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(() {
      if (mounted) {
        setState(() {
          _isSearchFocused = _searchFocusNode.hasFocus;
        });
      }
    });
    SampleServices.syncFromCloud();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _showLocalityPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.ivoryCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.lightBeige,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.location_city_rounded,
                            color: AppColors.primaryForestGreen,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Select Dhule Locality',
                          style: AppTypography.headingMedium(
                            color: AppColors.darkCharcoal,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: AppColors.darkCharcoal),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  AppConstants.serviceAvailabilityNote,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.mutedGreyText,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: AppConstants.dhuleLocalities.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, color: AppColors.softBorder),
                    itemBuilder: (ctx, index) {
                      final area = AppConstants.dhuleLocalities[index];
                      final isCurrent =
                          BookingStorage().currentLocality.contains(area);
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 2),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.primaryForestGreen
                                : AppColors.lightBeige,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: isCurrent
                                ? Colors.white
                                : AppColors.mutedGreyText,
                          ),
                        ),
                        title: Text(
                          area,
                          style: TextStyle(
                            fontWeight:
                                isCurrent ? FontWeight.w800 : FontWeight.w600,
                            color: isCurrent
                                ? AppColors.primaryForestGreen
                                : AppColors.darkCharcoal,
                            fontSize: 14.5,
                          ),
                        ),
                        trailing: isCurrent
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySage
                                      .withOpacity(0.28),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'ACTIVE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryForestGreen,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () {
                          BookingStorage().updateLocality('$area, Dhule');
                          setState(() {});
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCategory(ServiceCategory category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ServicesListScreen(category: category),
      ),
    );
  }

  void _openServiceDetail(ServiceItem service) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ServiceDetailScreen(service: service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = BookingStorage();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            storage,
            AuthService(),
            RatingsService(),
            SampleServices.pricingVersion,
          ]),
          builder: (context, _) {
            final auth = AuthService();
            final customerDisplayName =
                auth.currentProfile?.fullName.isNotEmpty == true
                    ? auth.currentProfile!.fullName
                    : storage.customerName.isNotEmpty
                        ? storage.customerName
                        : 'Dhule, Maharashtra';

            final initials = auth.currentProfile?.initials ??
                (storage.customerName.isNotEmpty
                    ? storage.customerName
                        .split(' ')
                        .map((n) => n.isNotEmpty ? n[0] : '')
                        .take(2)
                        .join()
                        .toUpperCase()
                    : 'M');

            final allServices = SampleServices.allServices;
            final query = _searchQuery.toLowerCase();
            final filteredServices = query.isEmpty
                ? allServices
                : allServices.where((s) {
                    return s.title.toLowerCase().contains(query) ||
                        s.categoryName.toLowerCase().contains(query) ||
                        s.shortDescription.toLowerCase().contains(query);
                  }).toList();

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // 1. Compact Top Area (Location & Existing Action Icons) + Search Bar
                SliverToBoxAdapter(
                  child: Container(
                    color: AppColors.ivoryCard,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Location selector (inspired by reference top-left)
                            Expanded(
                              child: InkWell(
                                onTap: _showLocalityPicker,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: AppColors.secondarySage
                                              .withOpacity(0.22),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.location_on_rounded,
                                          size: 18,
                                          color: AppColors.primaryForestGreen,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    storage.currentLocality,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppColors
                                                          .darkCharcoal,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 2),
                                                const Icon(
                                                  Icons
                                                      .keyboard_arrow_down_rounded,
                                                  size: 18,
                                                  color: AppColors.darkCharcoal,
                                                ),
                                              ],
                                            ),
                                            Text(
                                              customerDisplayName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.mutedGreyText,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(width: 10),

                            // Compact existing action buttons (Bookings shortcut + Profile avatar)
                            InkWell(
                              onTap: widget.onNavigateToBookings,
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.softBorder,
                                    width: 1.2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: widget.onNavigateToProfile,
                              borderRadius: BorderRadius.circular(19),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryForestGreen,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.secondarySage,
                                    width: 1.4,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    initials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // 2. Neatly Aligned Search Bar
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _isSearchFocused
                                  ? AppColors.primaryForestGreen
                                  : AppColors.softBorder,
                              width: 1.3,
                            ),
                          ),
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocusNode,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val.trim();
                              });
                            },
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkCharcoal,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Search cleaning, gardening, car wash, solar...',
                              hintStyle: const TextStyle(
                                color: AppColors.mutedGreyText,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: AppColors.mutedGreyText,
                                size: 20,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 18,
                                          color: AppColors.mutedGreyText),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchQuery = '';
                                        });
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Container(
                    height: 1,
                    color: AppColors.softBorder,
                  ),
                ),

                // Main Scrollable Body
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 3. Prominent Clean Mopster Banner (Existing content only)
                        _buildMopsterHeroBanner(),

                        const SizedBox(height: 22),

                        // 4. Service Categories Grid (Matching reference grid hierarchy)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Service Categories',
                              style: AppTypography.headingMedium(
                                color: AppColors.darkCharcoal,
                                fontSize: 18,
                              ),
                            ),
                            InkWell(
                              onTap: () =>
                                  _openCategory(ServiceCategory.cleaning),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Text(
                                      'See all',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.mutedGreyText,
                                      ),
                                    ),
                                    SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: AppColors.mutedGreyText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth >= 520;
                            final crossAxisCount = isWide ? 4 : 2;
                            final aspectRatio = isWide ? 1.0 : 1.55;
                            final categories = [
                              _CategoryTileData(
                                title: 'Home Cleaning',
                                subtitle:
                                    '${SampleServices.cleaningServices.length} Services',
                                icon: Icons.cleaning_services_rounded,
                                category: ServiceCategory.cleaning,
                              ),
                              _CategoryTileData(
                                title: 'Gardening Care',
                                subtitle:
                                    '${SampleServices.gardeningServices.length} Services',
                                icon: Icons.eco_rounded,
                                category: ServiceCategory.gardening,
                              ),
                              _CategoryTileData(
                                title: 'Car Washing',
                                subtitle:
                                    '${SampleServices.carWashingServices.length} Subcategories',
                                icon: Icons.local_car_wash_rounded,
                                category: ServiceCategory.carWashing,
                              ),
                              _CategoryTileData(
                                title: 'Solar Cleaning',
                                subtitle:
                                    '${SampleServices.solarCleaningServices.length} Service',
                                icon: Icons.solar_power_rounded,
                                category: ServiceCategory.solarCleaning,
                              ),
                            ];

                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: categories.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: aspectRatio,
                              ),
                              itemBuilder: (context, index) {
                                final item = categories[index];
                                return _buildCategoryTile(item);
                              },
                            );
                          },
                        ),

                        const SizedBox(height: 24),

                        // 5. Consistently Sized Service Cards Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _searchQuery.isEmpty
                                    ? 'Mopster Services'
                                    : 'Matching Services (${filteredServices.length})',
                                style: AppTypography.headingMedium(
                                  color: AppColors.darkCharcoal,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () =>
                                  _openCategory(ServiceCategory.cleaning),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Text(
                                      'View all',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.mutedGreyText,
                                      ),
                                    ),
                                    SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: AppColors.mutedGreyText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        if (filteredServices.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: AppColors.ivoryCard,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.softBorder),
                            ),
                            child: Column(
                              children: const [
                                Icon(Icons.search_off_rounded,
                                    size: 32, color: AppColors.mutedGreyText),
                                SizedBox(height: 8),
                                Text(
                                  'No services match your search.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.mutedGreyText,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          SizedBox(
                            height: 256,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: filteredServices.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                return _buildCompactServiceCard(
                                    filteredServices[index]);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMopsterHeroBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.primaryForestGreen,
            Color(0xFF102A1E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryForestGreen.withOpacity(0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppConstants.appName} • ${AppConstants.appCity}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondarySage.withOpacity(0.95),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  AppConstants.appTagline,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          _openCategory(ServiceCategory.cleaning),
                      icon: const Icon(Icons.grid_view_rounded, size: 15),
                      label: const Text(
                        'Browse Services',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.ivoryCard,
                        foregroundColor: AppColors.primaryForestGreen,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.onNavigateToBookings,
                      icon: const Icon(Icons.calendar_today_rounded, size: 14),
                      label: const Text(
                        'My Bookings',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withOpacity(0.45),
                          width: 1.2,
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.ivoryCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.secondarySage.withOpacity(0.6),
                width: 1.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTile(_CategoryTileData data) {
    return Material(
      color: AppColors.ivoryCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _openCategory(data.category),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.softBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkCharcoal.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.lightBeige,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  data.icon,
                  color: AppColors.primaryForestGreen,
                  size: 22,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                data.title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.mutedGreyText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactServiceCard(ServiceItem service) {
    final summary = RatingsService().getSummaryForService(service.id);

    return SizedBox(
      width: 204,
      child: Material(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _openServiceDetail(service),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.softBorder, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkCharcoal.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Service Photo (strictly cropped, no fake labels)
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(19)),
                  child: SizedBox(
                    height: 112,
                    width: double.infinity,
                    child: Image.asset(
                      service.imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppColors.lightBeige,
                        child: Center(
                          child: Icon(
                            service.icon,
                            color: AppColors.primaryForestGreen,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Content Body
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'serif',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (summary.hasRatings) ...[
                              const Icon(
                                Icons.star_rounded,
                                size: 13.5,
                                color: Color(0xFFD97706),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${summary.averageRating!.toStringAsFixed(1)} (${summary.totalReviews})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                service.categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.mutedGreyText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                service.formattedPrice,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize:
                                      service.isPriceConfigured ? 15.5 : 12,
                                  fontWeight: FontWeight.w800,
                                  color: service.isPriceConfigured
                                      ? AppColors.primaryForestGreen
                                      : AppColors.mutedGreyText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primaryForestGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Book Now',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTileData {
  final String title;
  final String subtitle;
  final IconData icon;
  final ServiceCategory category;

  const _CategoryTileData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.category,
  });
}
