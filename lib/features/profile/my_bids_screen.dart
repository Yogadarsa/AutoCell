import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';

class MyBidsScreen extends ConsumerStatefulWidget {
  const MyBidsScreen({super.key});

  @override
  ConsumerState<MyBidsScreen> createState() => _MyBidsScreenState();
}

class _MyBidsScreenState extends ConsumerState<MyBidsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  bool _ended(AuctionState auction) =>
      auction.status == 'closed' ||
      (auction.endsAt != null && !auction.endsAt!.isAfter(DateTime.now()));

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserIdProvider);
    final ids = ref.watch(myAuctionIdsProvider);
    final states = ref.watch(auctionStatesProvider);
    final vehicles = ref.watch(vehiclesProvider);
    final shared = ref.watch(bidRepositoryProvider).isShared;
    final mine = ids.valueOrNull ?? <String>{};
    final auctions = states.valueOrNull ?? <String, AuctionState>{};
    final participating = vehicles
        .where(
          (v) =>
              v.isAuction && mine.contains(v.id) && auctions.containsKey(v.id),
        )
        .toList();
    final leading = participating
        .where(
          (v) =>
              !_ended(auctions[v.id]!) &&
              auctions[v.id]!.highestBidderId == userId,
        )
        .toList();
    final outbid = participating
        .where(
          (v) =>
              !_ended(auctions[v.id]!) &&
              auctions[v.id]!.highestBidderId != userId,
        )
        .toList();
    final ended = participating.where((v) => _ended(auctions[v.id]!)).toList();

    Widget body;
    if (shared && userId == 'Guest') {
      body = EmptyState(
        icon: Icons.lock_outline,
        title: 'Sign in to see your bids',
        subtitle: 'Your bids are linked to your account.',
        buttonText: 'Sign in',
        onButtonTap: () => context.push('/login'),
      );
    } else if (ids.hasError || states.hasError) {
      body = ErrorStateWidget(
        message:
            'Could not load your auctions. Check your connection and try again.',
        onRetry: () {
          ref.invalidate(myAuctionIdsProvider);
          ref.invalidate(auctionStatesProvider);
        },
      );
    } else if (ids.isLoading || states.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = TabBarView(
        controller: _tabController,
        children: [
          _auctionList(leading, auctions, userId, 'No leading bids'),
          _auctionList(outbid, auctions, userId, 'No outbid auctions'),
          _auctionList(ended, auctions, userId, 'No ended auctions'),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'My Bids & Auctions',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          indicatorColor: AppColors.auction,
          tabs: [
            Tab(text: 'Leading (${leading.length})'),
            Tab(text: 'Outbid (${outbid.length})'),
            Tab(text: 'Ended (${ended.length})'),
          ],
        ),
      ),
      body: body,
    );
  }

  Widget _auctionList(
    List<Vehicle> vehicles,
    Map<String, AuctionState> auctions,
    String userId,
    String emptyTitle,
  ) {
    if (vehicles.isEmpty) {
      return EmptyState(
        icon: Icons.gavel_outlined,
        title: emptyTitle,
        subtitle: 'Only auctions you have bid on appear here.',
        buttonText: 'Explore auctions',
        onButtonTap: () => context.go('/search'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: vehicles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        final auction = auctions[vehicle.id]!;
        final ended = _ended(auction);
        final won = auction.status == 'closed' && auction.winnerId == userId;
        final leading = !ended && auction.highestBidderId == userId;
        final status = won
            ? 'Won'
            : ended
            ? auction.status == 'closed'
                  ? 'Closed'
                  : 'Result pending'
            : leading
            ? 'Leading'
            : 'Outbid';
        final color = won || leading ? AppColors.success : AppColors.auction;
        final ownRecent = auction.bidHistory.where(
          (bid) => bid.userId == userId,
        );
        final ownAmount = ownRecent.isEmpty ? null : ownRecent.first.amount;
        final remaining = auction.endsAt?.difference(DateTime.now());
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(won ? Icons.emoji_events : Icons.gavel, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      vehicle.fullTitle,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    status,
                    style: GoogleFonts.inter(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ended
                    ? vehicle.location
                    : '${remaining?.inHours ?? 0}h ${(remaining?.inMinutes ?? 0) % 60}m remaining · ${vehicle.location}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const Divider(height: 24),
              if (ownAmount != null) ...[
                Text(
                  'Your latest bid: €${ownAmount.toStringAsFixed(2)}',
                  style: GoogleFonts.inter(fontSize: 13),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ended ? 'Final highest bid' : 'Current highest bid',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        PriceText(
                          price: auction.currentBid,
                          decimalDigits: 2,
                          fontSize: 18,
                          color: color,
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => context.push('/auction/${vehicle.id}'),
                    child: const Text('View auction'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
