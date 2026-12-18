import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  String _sortBy = 'Recommended';
  final List<String> _activeChips = [];
  String _searchQuery = '';

  final List<String> _defaultChips = [
    'BMW',
    'Automatic',
    'Under €20k',
    'Diesel',
    'Auction',
  ];

  List<Vehicle> _getFilteredVehicles(List<Vehicle> vehicles) {
    final f = ref.watch(searchFiltersProvider);
    var result = ref
        .read(vehiclesProvider.notifier)
        .filterVehicles(
          brand: f['brand'],
          minPrice: f['minPrice'],
          maxPrice: f['maxPrice'],
          yearFrom: f['yearFrom'],
          yearTo: f['yearTo'],
          maxMileage: f['maxMileage'],
          fuelType: f['fuelType'],
          transmission: f['transmission'],
          bodyType: f['bodyType'],
          location: f['location'],
          saleType: f['saleType'] == null
              ? null
              : f['saleType'] == 'Auction'
              ? SaleType.auction
              : SaleType.fixedPrice,
        )
        .where(
          (v) => v.model.toLowerCase().contains(
            (f['model'] ?? '').toString().toLowerCase(),
          ),
        )
        .toList();

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((v) {
        return v.id.toLowerCase() == q ||
            v.brand.toLowerCase().contains(q) ||
            v.model.toLowerCase().contains(q) ||
            v.variant.toLowerCase().contains(q) ||
            v.bodyType.toLowerCase().contains(q) ||
            v.fuelType.toLowerCase().contains(q);
      }).toList();
    }

    for (final chip in _activeChips) {
      if (chip == 'Automatic') {
        result = result.where((v) => v.transmission == 'Automatic').toList();
      } else if (chip == 'Under €20k') {
        result = result.where((v) {
          final price = v.isAuction ? (v.currentBid ?? v.price) : v.price;
          return price <= 20000;
        }).toList();
      } else if (chip == 'Diesel') {
        result = result.where((v) => v.fuelType == 'Diesel').toList();
      } else if (chip == 'Auction') {
        result = result.where((v) => v.saleType == SaleType.auction).toList();
      } else {
        result = result.where((v) => v.brand == chip).toList();
      }
    }

    // Sort
    switch (_sortBy) {
      case 'Newest':
        result.sort((a, b) => b.year.compareTo(a.year));
        break;
      case 'Price Low to High':
        result.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'Price High to Low':
        result.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'Mileage Low to High':
        result.sort((a, b) => a.mileage.compareTo(b.mileage));
        break;
      case 'Year Newest':
        result.sort((a, b) => b.year.compareTo(a.year));
        break;
    }

    return result;
  }

  void _showSortSheet() {
    final options = [
      'Recommended',
      'Newest',
      'Price Low to High',
      'Price High to Low',
      'Mileage Low to High',
      'Year Newest',
      'Auction Ending Soon',
    ];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Sort by', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            ...options.map(
              (option) => ListTile(
                title: Text(option),
                trailing: _sortBy == option
                    ? const Icon(Icons.check, color: AppColors.accent)
                    : null,
                onTap: () {
                  setState(() => _sortBy = option);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider);
    final filtered = _getFilteredVehicles(vehicles);

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                },
                decoration: InputDecoration(
                  hintText: 'Search vehicles',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            // Filter & Sort buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        final f = await context.push<Map<String, dynamic>>(
                          '/filter',
                        );
                        if (mounted && f != null) {
                          ref.read(searchFiltersProvider.notifier).state = f;
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.tune,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              ref.watch(searchFiltersProvider).isEmpty
                                  ? 'Filter'
                                  : 'Filtered',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _showSortSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.sort,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _sortBy,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (ref.watch(searchFiltersProvider).isNotEmpty)
              ActionChip(
                label: const Text('Clear advanced filters'),
                onPressed: () =>
                    ref.read(searchFiltersProvider.notifier).state = {},
              ),
            // Filter chips
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _defaultChips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final chip = _defaultChips[index];
                    final isSelected = _activeChips.contains(chip);
                    return FilterChipWidget(
                      label: chip,
                      isSelected: isSelected,
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _activeChips.remove(chip);
                          } else {
                            _activeChips.add(chip);
                          }
                        });
                      },
                      onRemove: isSelected
                          ? () {
                              setState(() => _activeChips.remove(chip));
                            }
                          : null,
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Results count
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    '${filtered.length} vehicles found',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Results list
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      icon: Icons.search_off,
                      title: 'No Search Results',
                      subtitle: 'Try adjusting your filters or search terms.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final vehicle = filtered[index];
                        return _SearchResultTile(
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
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final Vehicle vehicle;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;

  const _SearchResultTile({
    required this.vehicle,
    this.onTap,
    this.onFavoriteTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            // Image
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(14),
                  ),
                  child: Container(
                    height: 160,
                    width: double.infinity,
                    color: AppColors.backgroundLight,
                    child: Center(
                      child: Icon(
                        Icons.directions_car,
                        size: 56,
                        color: AppColors.textTertiary.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                ),
                if (vehicle.isAuction)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.live,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'LIVE',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onFavoriteTap,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        vehicle.isFavorite
                            ? Icons.favorite
                            : Icons.favorite_border,
                        size: 20,
                        color: vehicle.isFavorite
                            ? AppColors.favorite
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          vehicle.fullTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      PriceText(
                        price: vehicle.isAuction
                            ? (vehicle.currentBid ?? vehicle.price)
                            : vehicle.price,
                        fontSize: 16,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _infoChip(Icons.calendar_today, '${vehicle.year}'),
                      const SizedBox(width: 8),
                      _infoChip(Icons.speed, '${vehicle.mileage ~/ 1000}k km'),
                      const SizedBox(width: 8),
                      _infoChip(Icons.local_gas_station, vehicle.fuelType),
                      const SizedBox(width: 8),
                      _infoChip(
                        Icons.settings,
                        vehicle.transmission == 'Automatic' ? 'Auto' : 'Manual',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        vehicle.location,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textTertiary,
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
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textTertiary),
        const SizedBox(width: 3),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
