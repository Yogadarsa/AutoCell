import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';

class WonAuctionsScreen extends ConsumerWidget {
  const WonAuctionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserIdProvider);
    final states = ref.watch(auctionStatesProvider);
    final shared = ref.watch(bidRepositoryProvider).isShared;
    final wonVehicles = ref.watch(vehiclesProvider).where((vehicle) {
      final auction = states.valueOrNull?[vehicle.id];
      return vehicle.isAuction &&
          auction?.status == 'closed' &&
          auction?.winnerId == userId;
    }).toList();

    Widget body;
    if (shared && userId == 'Guest') {
      body = EmptyState(
        icon: Icons.lock_outline,
        title: 'Sign in to see your wins',
        buttonText: 'Sign in',
        onButtonTap: () => context.push('/login'),
      );
    } else if (states.hasError) {
      body = ErrorStateWidget(
        message:
            'Could not load auction results. Check your connection and try again.',
        onRetry: () => ref.invalidate(auctionStatesProvider),
      );
    } else if (states.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (wonVehicles.isEmpty) {
      body = EmptyState(
        icon: Icons.emoji_events_outlined,
        title: 'No won auctions yet',
        subtitle:
            'Confirmed wins appear here after an auction closes and its reserve is met.',
        buttonText: 'Explore auctions',
        onButtonTap: () => context.go('/search'),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: wonVehicles.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final vehicle = wonVehicles[index];
          final auction = states.valueOrNull![vehicle.id]!;
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      color: AppColors.accent,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        vehicle.fullTitle,
                        style: GoogleFonts.inter(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  shared ? 'Winner confirmed' : 'Demo winner confirmed',
                  style: GoogleFonts.inter(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  auction.endsAt == null
                      ? vehicle.location
                      : '${DateFormat.yMMMd().add_jm().format(auction.endsAt!.toLocal())} · ${vehicle.location}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Divider(height: 28),
                Text(
                  'Winning bid',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                PriceText(
                  price: auction.currentBid,
                  decimalDigits: 2,
                  fontSize: 26,
                ),
                const SizedBox(height: 12),
                Text(
                  'Seller: ${vehicle.seller.name}',
                  style: GoogleFonts.inter(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your winning bid is recorded. Payment and pickup have not been arranged through the app.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => context.push('/auction/${vehicle.id}'),
                  icon: const Icon(Icons.gavel, size: 18),
                  label: const Text('View auction result'),
                ),
              ],
            ),
          );
        },
      );
    }
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Won Auctions',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      body: body,
    );
  }
}
