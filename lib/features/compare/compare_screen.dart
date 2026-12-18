import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  @override
  Widget build(BuildContext context) {
    final allVehicles = ref.watch(vehiclesProvider);
    final selectedVehicles = ref.watch(compareVehiclesProvider);

    // Fallback if empty: take first 2 vehicles
    final vehicles = selectedVehicles.isNotEmpty
        ? selectedVehicles
        : allVehicles.take(2).toList();

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Compare Vehicles',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (vehicles.length < 3)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Add Vehicle to Compare',
              onPressed: () =>
                  _showAddVehicleModal(context, allVehicles, vehicles),
            ),
        ],
      ),
      body: vehicles.isEmpty
          ? EmptyState(
              icon: Icons.compare_arrows,
              title: 'No Vehicles Selected',
              subtitle:
                  'Select 2 or 3 vehicles from the inventory to compare side-by-side.',
              buttonText: 'Browse Vehicles',
              onButtonTap: () => context.go('/search'),
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Header Cards Row
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(width: 100), // Left label space
                        ...vehicles.map(
                          (v) => Expanded(
                            child: _buildVehicleColumnHeader(context, v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),

                  // Comparison Matrix Table
                  _buildSectionHeader('Pricing & Sale Type'),
                  _buildMatrixRow(
                    'Price',
                    vehicles
                        .map(
                          (v) =>
                              '€${(v.isAuction ? (v.currentBid ?? v.price) : v.price).toStringAsFixed(0)}',
                        )
                        .toList(),
                    highlightBest: true,
                    isLowerBetter: true,
                  ),
                  _buildMatrixRow(
                    'Format',
                    vehicles
                        .map(
                          (v) => v.isAuction ? 'Live Auction' : 'Fixed Price',
                        )
                        .toList(),
                  ),

                  _buildSectionHeader('Basic Specifications'),
                  _buildMatrixRow(
                    'Year',
                    vehicles.map((v) => '${v.year}').toList(),
                    highlightBest: true,
                    isLowerBetter: false,
                  ),
                  _buildMatrixRow(
                    'Mileage',
                    vehicles.map((v) => '${v.mileage} km').toList(),
                    highlightBest: true,
                    isLowerBetter: true,
                  ),
                  _buildMatrixRow(
                    'Body Type',
                    vehicles.map((v) => v.bodyType).toList(),
                  ),
                  _buildMatrixRow(
                    'Location',
                    vehicles.map((v) => v.location).toList(),
                  ),

                  _buildSectionHeader('Powertrain & Performance'),
                  _buildMatrixRow(
                    'Fuel Type',
                    vehicles.map((v) => v.fuelType).toList(),
                  ),
                  _buildMatrixRow(
                    'Transmission',
                    vehicles.map((v) => v.transmission).toList(),
                  ),
                  _buildMatrixRow(
                    'Engine',
                    vehicles.map((v) => v.engine).toList(),
                  ),
                  _buildMatrixRow(
                    'Power',
                    vehicles
                        .map(
                          (v) =>
                              '${v.power} kW (${(v.power * 1.36).round()} hp)',
                        )
                        .toList(),
                    highlightBest: true,
                    isLowerBetter: false,
                  ),
                  _buildMatrixRow(
                    'Drivetrain',
                    vehicles.map((v) => v.driveType).toList(),
                  ),

                  _buildSectionHeader('Condition & Service'),
                  _buildMatrixRow(
                    'Exterior',
                    vehicles.map((v) => v.condition.exterior).toList(),
                  ),
                  _buildMatrixRow(
                    'Interior',
                    vehicles.map((v) => v.condition.interior).toList(),
                  ),
                  _buildMatrixRow(
                    'Tyres',
                    vehicles.map((v) => v.condition.tyres).toList(),
                  ),
                  _buildMatrixRow(
                    'Accident History',
                    vehicles.map((v) => v.condition.accidentHistory).toList(),
                  ),
                  _buildMatrixRow(
                    'Service History',
                    vehicles
                        .map(
                          (v) => v.serviceHistoryAvailable
                              ? 'Full Record'
                              : 'Partial',
                        )
                        .toList(),
                  ),

                  _buildSectionHeader('Seller Information'),
                  _buildMatrixRow(
                    'Seller',
                    vehicles.map((v) => v.seller.name).toList(),
                  ),
                  _buildMatrixRow(
                    'Seller Rating',
                    vehicles.map((v) => '★ ${v.seller.rating}').toList(),
                  ),

                  // Bottom Action Buttons Row
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 20,
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 100),
                        ...vehicles.map(
                          (v) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: ElevatedButton(
                                onPressed: () {
                                  if (v.isAuction) {
                                    context.push('/auction/${v.id}');
                                  } else {
                                    context.push('/vehicle/${v.id}');
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                child: Text(
                                  'View Car',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Widget _buildVehicleColumnHeader(BuildContext context, Vehicle v) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          // Image / Icon
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 70,
              width: double.infinity,
              color: AppColors.primary.withValues(alpha: 0.08),
              child: Center(
                child: Icon(
                  Icons.directions_car,
                  size: 32,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            v.brand,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textTertiary,
            ),
          ),
          Text(
            '${v.model} ${v.variant}',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          PriceText(
            price: v.isAuction ? (v.currentBid ?? v.price) : v.price,
            fontSize: 15,
            color: v.isAuction ? AppColors.auction : AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: AppColors.backgroundLight,
      child: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildMatrixRow(
    String label,
    List<String> values, {
    bool highlightBest = false,
    bool isLowerBetter = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ...values.map(
            (val) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  val,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddVehicleModal(
    BuildContext context,
    List<Vehicle> allVehicles,
    List<Vehicle> currentComparing,
  ) {
    final currentIds = currentComparing.map((v) => v.id).toSet();
    final available = allVehicles
        .where((v) => !currentIds.contains(v.id))
        .toList();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Vehicle to Compare',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: available.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final v = available[idx];
                  return ListTile(
                    leading: const Icon(
                      Icons.directions_car,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      v.fullTitle,
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${v.year} · €${v.price.toStringAsFixed(0)}',
                    ),
                    trailing: const Icon(
                      Icons.add_circle_outline,
                      color: AppColors.accent,
                    ),
                    onTap: () {
                      ref.read(compareVehiclesProvider.notifier).state = [
                        ...currentComparing,
                        v,
                      ];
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
  }
}
