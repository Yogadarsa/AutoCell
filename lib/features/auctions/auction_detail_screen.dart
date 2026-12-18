import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/market.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/services/bid_repository.dart';
import '../../core/widgets/widgets.dart';

class AuctionDetailScreen extends ConsumerStatefulWidget {
  final String vehicleId;

  const AuctionDetailScreen({super.key, required this.vehicleId});

  @override
  ConsumerState<AuctionDetailScreen> createState() =>
      _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends ConsumerState<AuctionDetailScreen> {
  final TextEditingController _customBidController = TextEditingController();
  Timer? _timer;
  DateTime _now = DateTime.now();
  BidRequest? _pendingBid;
  String? _pendingUserId;
  bool _needsConfirmation = false;
  int _submissionGeneration = 0;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      // Recompute from the deadline; revisiting or resuming cannot reset it.
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _customBidController.dispose();
    super.dispose();
  }

  bool _submitting = false;

  bool _isEnded(Vehicle vehicle) =>
      vehicle.auctionStatus == 'closed' ||
      vehicle.auctionEndTime == null ||
      !vehicle.auctionEndTime!.isAfter(DateTime.now());

  bool _canBid(Vehicle vehicle) {
    final states = ref.read(auctionStatesProvider);
    return !_submitting &&
        !_isEnded(vehicle) &&
        !states.isLoading &&
        !states.hasError &&
        states.valueOrNull?.containsKey(vehicle.id) == true;
  }

  Future<void> _submitBid(
    Vehicle vehicle,
    double amount, {
    bool checkPrevious = false,
  }) async {
    if (_submitting) return;
    final actor = ref.read(currentUserIdProvider);
    final repository = ref.read(bidRepositoryProvider);
    if (repository.isShared && actor == 'Guest') {
      context.push('/login');
      return;
    }
    // Checking an existing request is safe after closing or while the live
    // stream is unavailable. The server replays its immutable request ID.
    if (checkPrevious) {
      final pending = _pendingBid;
      if (!_needsConfirmation ||
          _pendingUserId != actor ||
          pending == null ||
          pending.vehicleId != vehicle.id ||
          pending.userId != actor) {
        return;
      }
      amount = pending.amount;
    } else if (!_canBid(vehicle)) {
      return;
    }
    if (!amount.isFinite ||
        amount <= 0 ||
        amount > 999999999999.99 ||
        (amount * 100 - (amount * 100).round()).abs() > 0.000001) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a positive amount with at most two decimal places.',
          ),
        ),
      );
      return;
    }
    final previous = _pendingBid;
    final request =
        previous != null &&
            _pendingUserId == actor &&
            previous.vehicleId == vehicle.id &&
            previous.amount == amount
        ? previous
        : BidRequest(
            vehicleId: vehicle.id,
            amount: amount,
            userId: actor,
            minIncrement: vehicle.minimumIncrement ?? 250,
            reservePrice: vehicle.reservePrice,
            seed: AuctionState.seed(vehicle),
            requestId: const Uuid().v4(),
          );
    final generation = ++_submissionGeneration;
    setState(() {
      _pendingBid = request;
      _pendingUserId = actor;
      _needsConfirmation = checkPrevious;
      _submitting = true;
    });
    late BidResult result;
    try {
      result = await repository.placeBid(request);
    } catch (_) {
      result = const BidResult.failure(
        'Could not confirm your bid. Reconnect and retry the same amount to check it safely.',
      );
    } finally {
      if (mounted && generation == _submissionGeneration) {
        setState(() => _submitting = false);
      }
    }
    if (!mounted ||
        widget.vehicleId != vehicle.id ||
        generation != _submissionGeneration ||
        actor != ref.read(currentUserIdProvider)) {
      return;
    }

    if (!result.success) {
      setState(() => _needsConfirmation = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    _pendingBid = null;
    _pendingUserId = null;
    _needsConfirmation = false;
    // Realtime is the catalog authority. An RPC reply may predate a newer bid
    // or a closed result already delivered by the auction stream.
    _customBidController.clear();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                size: 48,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Bid Placed Successfully!',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Your bid of €${request.amount.toStringAsFixed(2)} is recorded. The final auction result determines the winner.',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Great!'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(currentUserIdProvider, (previous, next) {
      if (previous == next) return;
      setState(() {
        _pendingBid = null;
        _pendingUserId = null;
        _needsConfirmation = false;
        _submissionGeneration++;
        _submitting = false;
        _customBidController.clear();
      });
    });
    final vehicles = ref.watch(vehiclesProvider);
    final matches = vehicles.where(
      (v) => v.id == widget.vehicleId && v.isAuction,
    );
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Auction')),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Auction not found',
        ),
      );
    }
    final auctionStates = ref.watch(auctionStatesProvider);
    final liveState = auctionStates.valueOrNull?[widget.vehicleId];
    final catalogVehicle = matches.first;
    final vehicle = liveState == null
        ? catalogVehicle
        : catalogVehicle.copyWith(
            currentBid: liveState.currentBid,
            bidCount: liveState.bidCount,
            bidHistory: liveState.bidHistory,
            reserveMet: liveState.reserveMet,
            auctionEndTime: liveState.endsAt,
            minimumIncrement: liveState.minimumIncrement,
            auctionStatus: liveState.status,
            highestBidderId: liveState.highestBidderId,
            winnerId: liveState.winnerId,
          );
    final userId = ref.watch(currentUserIdProvider);
    final isShared = ref.watch(bidRepositoryProvider).isShared;
    final hasAuctionData =
        !isShared ||
        (!auctionStates.isLoading &&
            !auctionStates.hasError &&
            liveState != null);
    final pendingBid = _pendingBid;
    final canCheckPrevious =
        _needsConfirmation &&
        pendingBid != null &&
        pendingBid.vehicleId == vehicle.id &&
        _pendingUserId == userId &&
        (!isShared || userId != 'Guest');
    final ended = _isEnded(vehicle);
    final canBid = _canBid(vehicle);
    final endTime = vehicle.auctionEndTime;
    final remaining = endTime?.difference(_now) ?? Duration.zero;
    final remainingTime = remaining.isNegative ? Duration.zero : remaining;

    final currentBid = vehicle.currentBid ?? vehicle.price;
    final minIncrement = vehicle.minimumIncrement ?? 250;
    final hours = remainingTime.inHours;
    final minutes = remainingTime.inMinutes % 60;
    final seconds = remainingTime.inSeconds % 60;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          hasAuctionData ? 'Live Auction' : 'Auction',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(
              vehicle.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: vehicle.isFavorite
                  ? AppColors.favorite
                  : AppColors.primary,
            ),
            onPressed: () {
              ref.read(vehiclesProvider.notifier).toggleFavorite(vehicle.id);
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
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
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildConnectionStatus(
              auctionStates,
              liveState,
              vehicle,
              isShared,
              userId,
            ),
            if (canCheckPrevious)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Check the status of your previous bid before placing another.',
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _submitBid(
                              vehicle,
                              pendingBid.amount,
                              checkPrevious: true,
                            ),
                      icon: const Icon(Icons.refresh),
                      label: Text(
                        _submitting
                            ? 'Checking previous bid…'
                            : 'Check previous bid',
                      ),
                    ),
                  ],
                ),
              ),
            // Vehicle Hero Header with countdown & live beacon
            _buildHeroImage(vehicle),

            // Live Auction Status Card
            if (hasAuctionData)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Timer & Live Badge Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.live,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  ended ? 'AUCTION ENDED' : 'LIVE AUCTION',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Countdown clock
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.backgroundLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.timer_outlined,
                                  size: 16,
                                  color: AppColors.auction,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${hours.toString().padLeft(2, '0')}h ${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}s',
                                  style: GoogleFonts.robotoMono(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24, color: AppColors.border),

                      // Current Bid & Reserve status
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Highest Bid',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                PriceText(
                                  price: currentBid,
                                  decimalDigits: 2,
                                  fontSize: 32,
                                  color: AppColors.auction,
                                ),
                                Text(
                                  '${vehicle.bidCount ?? 0} bids placed',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (vehicle.reserveMet ?? true)
                                      ? AppColors.successLight
                                      : AppColors.warningLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      (vehicle.reserveMet ?? true)
                                          ? Icons.check_circle
                                          : Icons.info_outline,
                                      size: 14,
                                      color: (vehicle.reserveMet ?? true)
                                          ? AppColors.success
                                          : AppColors.warning,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      (vehicle.reserveMet ?? true)
                                          ? 'Reserve Met'
                                          : 'Reserve Not Met',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: (vehicle.reserveMet ?? true)
                                            ? AppColors.success
                                            : AppColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Min increment: +€${minIncrement.toStringAsFixed(2)}',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Quick Bidding Buttons
                      Text(
                        'Quick Bid',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _quickBidButton(
                              vehicle,
                              '+€${minIncrement.toStringAsFixed(2)}',
                              currentBid + minIncrement,
                              enabled: canBid,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _quickBidButton(
                              vehicle,
                              '+€${(minIncrement * 2).toStringAsFixed(2)}',
                              currentBid + minIncrement * 2,
                              enabled: canBid,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _quickBidButton(
                              vehicle,
                              '+€${(minIncrement * 4).toStringAsFixed(2)}',
                              currentBid + minIncrement * 4,
                              enabled: canBid,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Custom Bid Row
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.backgroundLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: TextField(
                                enabled: canBid,
                                controller: _customBidController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  prefixText: '€ ',
                                  prefixStyle: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                  hintText: 'Custom amount',
                                  hintStyle: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: AppColors.textTertiary,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: !canBid
                                ? null
                                : () {
                                    final val = double.tryParse(
                                      _customBidController.text.trim(),
                                    );
                                    if (val != null) {
                                      _submitBid(vehicle, val);
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Please enter a valid bid amount',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.auction,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              _submitting
                                  ? 'Submitting…'
                                  : (isShared && userId == 'Guest'
                                        ? 'Sign in to bid'
                                        : 'Place Bid'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            // Vehicle Title & Overview
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.fullTitle,
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${vehicle.location} · Lot #${vehicle.id.toUpperCase()}',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Specifications Grid
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Key Specifications',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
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
                        icon: Icons.calendar_today_outlined,
                        label: 'Year',
                        value: '${vehicle.year}',
                      ),
                      SpecificationTile(
                        icon: Icons.speed_outlined,
                        label: 'Mileage',
                        value: '${vehicle.mileage} km',
                      ),
                      SpecificationTile(
                        icon: Icons.local_gas_station_outlined,
                        label: 'Fuel Type',
                        value: vehicle.fuelType,
                      ),
                      SpecificationTile(
                        icon: Icons.settings_outlined,
                        label: 'Transmission',
                        value: vehicle.transmission,
                      ),
                      SpecificationTile(
                        icon: Icons.flash_on_outlined,
                        label: 'Power',
                        value:
                            '${vehicle.power} kW (${(vehicle.power * 1.36).round()} hp)',
                      ),
                      SpecificationTile(
                        icon: Icons.airline_seat_recline_normal_outlined,
                        label: 'Body Type',
                        value: vehicle.bodyType,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Bid History
            if (hasAuctionData)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recent Bid History',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            '${vehicle.bidCount ?? 0} bids total',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      if (vehicle.bidHistory != null &&
                          vehicle.bidHistory!.isNotEmpty)
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: vehicle.bidHistory!.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 16,
                            color: AppColors.borderLight,
                          ),
                          itemBuilder: (context, idx) {
                            final bid = vehicle.bidHistory![idx];
                            final isHighest = idx == 0;
                            return Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isHighest
                                        ? AppColors.auction.withValues(
                                            alpha: 0.1,
                                          )
                                        : AppColors.backgroundLight,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Icon(
                                      isHighest
                                          ? Icons.gavel
                                          : Icons.person_outline,
                                      size: 16,
                                      color: isHighest
                                          ? AppColors.auction
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            bid.userId == userId
                                                ? 'You'
                                                : 'Bidder ${bid.userId.length > 8 ? bid.userId.substring(0, 8) : bid.userId}',
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          if (isHighest) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.auctionLight,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'Highest',
                                                style: GoogleFonts.inter(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.auction,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        '${bid.timestamp.hour.toString().padLeft(2, '0')}:${bid.timestamp.minute.toString().padLeft(2, '0')} today',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColors.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PriceText(
                                  price: bid.amount,
                                  decimalDigits: 2,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: isHighest
                                      ? AppColors.auction
                                      : AppColors.primary,
                                ),
                              ],
                            );
                          },
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              'No bids yet. Be the first to bid!',
                              style: GoogleFonts.inter(
                                color: AppColors.textTertiary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Seller section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SellerCardWidget(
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
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionStatus(
    AsyncValue<Map<String, AuctionState>> states,
    AuctionState? auction,
    Vehicle vehicle,
    bool isShared,
    String userId,
  ) {
    String message;
    if (states.hasError) {
      message = 'Live bidding is unavailable. Reconnect before placing a bid.';
    } else if (states.isLoading) {
      message = 'Connecting to the auction…';
    } else if (auction == null) {
      message = 'This vehicle is not available for online bidding yet.';
    } else if (_isEnded(vehicle)) {
      message = vehicle.auctionStatus != 'closed'
          ? 'Bidding has ended. Confirming the final result…'
          : vehicle.winnerId == userId
          ? 'Auction closed. You won this auction.'
          : vehicle.winnerId == null
          ? 'Auction closed without a winning bid.'
          : 'This auction has closed.';
    } else if (isShared && userId == 'Guest') {
      message =
          'Sign in to place bids. Accepted bids update live for everyone.';
    } else if (isShared) {
      message = 'Live bidding · accepted bids are saved and shared.';
    } else {
      message =
          'Demo bidding on this device only. Bids are not saved or shared.';
    }
    return Container(
      width: double.infinity,
      color: states.hasError ? AppColors.errorLight : AppColors.auctionLight,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            states.hasError ? Icons.cloud_off : Icons.info_outline,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: GoogleFonts.inter(fontSize: 12)),
          ),
          if (states.hasError || (!states.isLoading && auction == null))
            TextButton(
              onPressed: () => ref.invalidate(auctionStatesProvider),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  Widget _quickBidButton(
    Vehicle vehicle,
    String label,
    double amount, {
    required bool enabled,
  }) {
    return OutlinedButton(
      onPressed: enabled ? () => _submitBid(vehicle, amount) : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          Text(
            '€${amount.toStringAsFixed(2)}',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroImage(Vehicle vehicle) {
    return Container(
      height: 240,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
        ),
      ),
      child: Stack(
        children: [
          if (vehicle.hasPhotos)
            Positioned.fill(
              child: Image.memory(vehicle.photos!.first, fit: BoxFit.cover),
            ),
          if (vehicle.id.startsWith("u_") && vehicle.images.isNotEmpty)
            Positioned.fill(
              child: Image.network(
                vehicle.images.first,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
              ),
            )
          else if (!vehicle.hasPhotos)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.directions_car_filled,
                    size: 80,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vehicle.fullTitle,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Verified Auction Item',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.photo_library,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '1/${vehicle.hasPhotos ? vehicle.photos!.length : vehicle.images.length} photos',
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
