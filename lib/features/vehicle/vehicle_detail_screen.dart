
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/market.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class VehicleDetailScreen extends ConsumerWidget {
  final String vehicleId;

  const VehicleDetailScreen({super.key, required this.vehicleId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    if (!vehicles.any((v) => v.id == vehicleId)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Listing unavailable')),
      );
    }
    final vehicle = vehicles.firstWhere(
      (v) => v.id == vehicleId,
      orElse: () => vehicles.first,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          // Image carousel
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: Colors.white,
            leading: GestureDetector(
              onTap: () => context.pop(),
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            actions: [
              GestureDetector(
                onTap: () {
                  ref
                      .read(vehiclesProvider.notifier)
                      .toggleFavorite(vehicle.id);
                },
                child: Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    vehicle.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: vehicle.isFavorite
                        ? AppColors.favorite
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          'Auto Cell · ${vehicle.fullTitle} · ${vehicle.location} · ID ${vehicle.id}',
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vehicle details copied')),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.share, color: AppColors.textPrimary),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _ImageCarousel(
                urls: vehicle.id.startsWith("u_") ? vehicle.images : <String>[],
                imageCount: vehicle.images.length,
                brand: vehicle.brand,
                photos: vehicle.photos,
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title & Price
                  Text(
                    vehicle.fullTitle,
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${vehicle.year}',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PriceText(price: vehicle.price, fontSize: 24),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        vehicle.location,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                  // Specifications grid
                  Text(
                    'Specifications',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.2,
                    children: [
                      SpecificationTile(
                        icon: Icons.speed,
                        label: 'Mileage',
                        value: '${_formatNumber(vehicle.mileage)} km',
                      ),
                      SpecificationTile(
                        icon: Icons.local_gas_station,
                        label: 'Fuel',
                        value: vehicle.fuelType,
                      ),
                      SpecificationTile(
                        icon: Icons.settings,
                        label: 'Transmission',
                        value: vehicle.transmission,
                      ),
                      SpecificationTile(
                        icon: Icons.engineering,
                        label: 'Engine',
                        value: vehicle.engine,
                      ),
                      SpecificationTile(
                        icon: Icons.bolt,
                        label: 'Power',
                        value: '${vehicle.power} kW',
                      ),
                      SpecificationTile(
                        icon: Icons.directions_car,
                        label: 'Body',
                        value: vehicle.bodyType,
                      ),
                      SpecificationTile(
                        icon: Icons.palette,
                        label: 'Color',
                        value: vehicle.color,
                      ),
                      SpecificationTile(
                        icon: Icons.all_out,
                        label: 'Drive',
                        value: vehicle.driveType,
                      ),
                    ],
                  ),

                  // Description
                  const SizedBox(height: 24),
                  Text(
                    'Description',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vehicle.description,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),

                  // Service History
                  if (vehicle.serviceHistoryAvailable) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Service History',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified,
                            color: AppColors.success,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Service History Available',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                                if (vehicle.lastServiceDate != null)
                                  Text(
                                    'Last Service: ${vehicle.lastServiceDate}',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Vehicle Condition
                  const SizedBox(height: 24),
                  Text(
                    'Vehicle Condition',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  _conditionRow('Exterior', vehicle.condition.exterior),
                  _conditionRow('Interior', vehicle.condition.interior),
                  _conditionRow('Engine', vehicle.condition.engine),
                  _conditionRow('Tyres', vehicle.condition.tyres),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vehicle.condition.accidentHistory,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Seller
                  const SizedBox(height: 24),
                  Text(
                    'Seller',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  SellerCardWidget(
                    seller: vehicle.seller,
                    onMessage: () => contact(context, vehicle),
                    onCall: () =>
                        contact(context, vehicle, 'Could we arrange a call?'),
                    onTestDrive: () => contact(
                      context,
                      vehicle,
                      'I would like to request a test drive. My preferred date and time are ',
                    ),
                  ),

                  // Compare button
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref.read(compareVehiclesProvider.notifier).update((
                          state,
                        ) {
                          if (state.length < 3 &&
                              !state.any((v) => v.id == vehicle.id)) {
                            return [...state, vehicle];
                          }
                          return state;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Added to compare'),
                            action: SnackBarAction(
                              label: 'Compare',
                              onPressed: () => context.push('/compare'),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.compare_arrows),
                      label: const Text('Add to Compare'),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
      // Contact bottom bar
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Price',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  PriceText(price: vehicle.price, fontSize: 20),
                ],
              ),
            ),
            Expanded(
              child: ElevatedButton(
                onPressed: () => contact(context, vehicle),
                child: const Text('Contact Seller'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conditionRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _getConditionColor(value).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _getConditionColor(value),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getConditionColor(String condition) {
    if (condition.contains('Excellent') || condition.contains('Very Good')) {
      return AppColors.success;
    }
    if (condition.contains('Good') || condition.contains('%')) {
      return AppColors.accent;
    }
    if (condition.contains('Fair')) return AppColors.warning;
    return AppColors.textSecondary;
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }
}

class _ImageCarousel extends StatefulWidget {
  final List<String> urls;
  final int imageCount;
  final String brand;
  final List<Uint8List>? photos;

  const _ImageCarousel({
    required this.urls,
    required this.imageCount,
    required this.brand,
    this.photos,
  });

  @override
  State<_ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<_ImageCarousel> {
  int _currentIndex = 0;

  Color _getBrandColor() {
    switch (widget.brand) {
      case 'BMW':
        return const Color(0xFF0066B1);
      case 'Audi':
        return const Color(0xFFBB0A30);
      case 'Mercedes-Benz':
        return const Color(0xFF333333);
      case 'Toyota':
        return const Color(0xFFEB0A1E);
      case 'Volkswagen':
        return const Color(0xFF1A3E72);
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhotos = widget.photos != null && widget.photos!.isNotEmpty;
    final count = hasPhotos
        ? widget.photos!.length
        : widget.imageCount.clamp(1, 100);
    return Stack(
      children: [
        PageView.builder(
          itemCount: count,
          onPageChanged: (index) => setState(() => _currentIndex = index),
          itemBuilder: (context, index) {
            if (widget.urls.isNotEmpty) {
              return Image.network(
                widget.urls[index],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
              );
            }
            if (hasPhotos) {
              return Image.memory(
                widget.photos![index],
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              );
            }
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _getBrandColor().withValues(alpha: 0.1),
                    _getBrandColor().withValues(alpha: 0.05),
                  ],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.directions_car,
                      size: 80,
                      color: _getBrandColor().withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Photo ${index + 1}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: _getBrandColor().withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        Positioned(
          bottom: 16,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              count,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _currentIndex == index ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _currentIndex == index
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
