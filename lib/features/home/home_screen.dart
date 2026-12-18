import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/mock/mock_data.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    final featured = vehicles
        .where((v) => v.saleType == SaleType.fixedPrice)
        .take(6)
        .toList();
    final auctions = vehicles
        .where(
          (v) =>
              v.saleType == SaleType.auction &&
              v.auctionStatus != 'closed' &&
              (v.auctionEndTime?.isAfter(DateTime.now()) ?? true),
        )
        .toList();
    final recent = vehicles.reversed.take(5).toList();

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Top header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, ${AppConstants.defaultUserName}',
                          style: GoogleFonts.inter(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Find your next car',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => context.push('/notifications'),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.border.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Stack(
                              children: [
                                const Icon(
                                  Icons.notifications_outlined,
                                  size: 22,
                                  color: AppColors.textPrimary,
                                ),
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.live,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => context.go('/profile'),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.accent.withValues(
                              alpha: 0.1,
                            ),
                            child: Text(
                              'D',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Search bar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: GestureDetector(
                  onTap: () => context.go('/search'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: AppColors.textTertiary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Search BMW, Audi, Toyota...',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.backgroundLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.tune,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // AI Search button
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: GestureDetector(
                  onTap: () => context.push('/ai-search'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.accent,
                          AppColors.accent.withValues(alpha: 0.85),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ask Auto Cell AI',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Describe your ideal car...',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Browse by Brand
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 24),
                  SectionHeader(
                    title: 'Browse by Brand',
                    actionText: 'See All',
                    onAction: () => context.go('/search'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 100,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: MockData.brands.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return BrandCard(
                          brand: MockData.brands[index],
                          onTap: () {
                            ref.read(searchFiltersProvider.notifier).state = {
                              'brand': MockData.brands[index].name,
                            };
                            context.go('/search');
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Featured Cars
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Featured Cars',
                    actionText: 'See All',
                    onAction: () => context.go('/search'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 320,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: featured.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final vehicle = featured[index];
                        return VehicleCard(
                          vehicle: vehicle,
                          onTap: () => context.push('/vehicle/${vehicle.id}'),
                          onFavoriteTap: () {
                            ref
                                .read(vehiclesProvider.notifier)
                                .toggleFavorite(vehicle.id);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Live Auctions
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Live Auctions',
                    actionText: 'View All',
                    onAction: () => context.go('/search'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 290,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: auctions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final vehicle = auctions[index];
                        return AuctionCard(
                          vehicle: vehicle,
                          onTap: () => context.push('/auction/${vehicle.id}'),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Recently Added
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Recently Added',
                    actionText: 'See All',
                    onAction: () => context.go('/search'),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final vehicle = recent[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RecentVehicleTile(
                      vehicle: vehicle,
                      onTap: () {
                        if (vehicle.isAuction) {
                          context.push('/auction/${vehicle.id}');
                        } else {
                          context.push('/vehicle/${vehicle.id}');
                        }
                      },
                      onFavoriteTap: () {
                        ref
                            .read(vehiclesProvider.notifier)
                            .toggleFavorite(vehicle.id);
                      },
                    ),
                  );
                }, childCount: recent.length),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }
}

class _RecentVehicleTile extends StatelessWidget {
  final dynamic vehicle;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;

  const _RecentVehicleTile({
    required this.vehicle,
    this.onTap,
    this.onFavoriteTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            // Image placeholder
            Container(
              width: 90,
              height: 70,
              decoration: BoxDecoration(
                color: AppColors.backgroundLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Icon(
                  Icons.directions_car,
                  size: 32,
                  color: AppColors.textTertiary.withValues(alpha: 0.5),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.fullTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${vehicle.year} · ${vehicle.mileage ~/ 1000}k km · ${vehicle.fuelType}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      PriceText(
                        price: vehicle.isAuction
                            ? (vehicle.currentBid ?? vehicle.price)
                            : vehicle.price,
                        fontSize: 16,
                      ),
                      if (vehicle.isAuction) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.liveLight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'AUCTION',
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColors.live,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: onFavoriteTap,
              child: Icon(
                vehicle.isFavorite ? Icons.favorite : Icons.favorite_border,
                size: 22,
                color: vehicle.isFavorite
                    ? AppColors.favorite
                    : AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
