import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  String _sortBy = 'Recently Saved';
  final Set<String> _selectedForCompare = {};

  @override
  Widget build(BuildContext context) {
    final rawFavorites = ref.watch(favoritesProvider);
    final favorites = List<Vehicle>.from(rawFavorites);
    if (_sortBy == 'Price: Low to High') {
      favorites.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortBy == 'Price: High to Low') {
      favorites.sort((a, b) => b.price.compareTo(a.price));
    } else if (_sortBy == 'Year: Newest') {
      favorites.sort((a, b) => b.year.compareTo(a.year));
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Saved Vehicles',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (favorites.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.sort),
              tooltip: 'Sort favorites',
              onSelected: (val) => setState(() => _sortBy = val),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'Recently Saved',
                  child: Text('Recently Saved'),
                ),
                const PopupMenuItem(
                  value: 'Price: Low to High',
                  child: Text('Price: Low to High'),
                ),
                const PopupMenuItem(
                  value: 'Price: High to Low',
                  child: Text('Price: High to Low'),
                ),
                const PopupMenuItem(
                  value: 'Year: Newest',
                  child: Text('Year: Newest'),
                ),
              ],
            ),
        ],
      ),
      body: favorites.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'No Saved Vehicles',
              subtitle:
                  'Tap the heart icon on any listing to save vehicles you are interested in.',
              buttonText: 'Browse Vehicles',
              onButtonTap: () => context.go('/search'),
            )
          : Column(
              children: [
                // Header bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  color: Colors.white,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${favorites.length} vehicles saved',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (favorites.length >= 2)
                        TextButton.icon(
                          onPressed: () {
                            // If vehicles selected, compare selected; otherwise compare first 2
                            final vehiclesToCompare =
                                _selectedForCompare.isNotEmpty
                                ? favorites
                                      .where(
                                        (v) =>
                                            _selectedForCompare.contains(v.id),
                                      )
                                      .toList()
                                : favorites.take(2).toList();
                            ref.read(compareVehiclesProvider.notifier).state =
                                vehiclesToCompare;
                            context.push('/compare');
                          },
                          icon: const Icon(Icons.compare_arrows, size: 18),
                          label: Text(
                            _selectedForCompare.isNotEmpty
                                ? 'Compare (${_selectedForCompare.length})'
                                : 'Compare Top 2',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                // Vehicle List
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: favorites.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final vehicle = favorites[index];
                      final isSelected = _selectedForCompare.contains(
                        vehicle.id,
                      );

                      return _buildFavoriteCard(vehicle, isSelected);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFavoriteCard(Vehicle vehicle, bool isSelected) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? AppColors.accent : AppColors.border,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (vehicle.isAuction) {
            context.push('/auction/${vehicle.id}');
          } else {
            context.push('/vehicle/${vehicle.id}');
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vehicle thumbnail placeholder
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 96,
                  height: 96,
                  color: AppColors.primary.withValues(alpha: 0.08),
                  child: Stack(
                    children: [
                      Center(
                        child: Icon(
                          Icons.directions_car,
                          size: 36,
                          color: AppColors.primary.withValues(alpha: 0.6),
                        ),
                      ),
                      if (vehicle.isAuction)
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.live,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'LIVE',
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            vehicle.fullTitle,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            ref
                                .read(vehiclesProvider.notifier)
                                .toggleFavorite(vehicle.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${vehicle.fullTitle} removed from saved',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          child: const Icon(
                            Icons.favorite,
                            color: AppColors.favorite,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${vehicle.year} · ${vehicle.mileage ~/ 1000}k km · ${vehicle.fuelType}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        PriceText(
                          price: vehicle.isAuction
                              ? (vehicle.currentBid ?? vehicle.price)
                              : vehicle.price,
                          fontSize: 17,
                          color: vehicle.isAuction
                              ? AppColors.auction
                              : AppColors.primary,
                        ),
                        // Compare selection checkbox
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedForCompare.remove(vehicle.id);
                              } else {
                                if (_selectedForCompare.length < 3) {
                                  _selectedForCompare.add(vehicle.id);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'You can compare up to 3 cars at once',
                                      ),
                                    ),
                                  );
                                }
                              }
                            });
                          },
                          child: Row(
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank,
                                size: 18,
                                color: isSelected
                                    ? AppColors.accent
                                    : AppColors.textTertiary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Compare',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: isSelected
                                      ? AppColors.accent
                                      : AppColors.textSecondary,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
