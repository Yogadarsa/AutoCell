import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/market.dart';
import '../../core/providers/providers.dart';

class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});

  Future<void> _withdraw(
    BuildContext context,
    WidgetRef ref,
    String id, {
    required bool isAuction,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAuction ? 'Delete auction?' : 'Delete listing?'),
        content: Text(
          isAuction
              ? 'This permanently deletes the auction and its listing. '
                    'Past messages stay in your inbox. Auctions with bids are protected.'
              : 'This removes the listing from the marketplace. Past messages stay in your inbox.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(marketClient)!
          .rpc('withdraw_vehicle', params: {'p_id': id});
      if (!context.mounted) return;
      ref.invalidate(listingsFeed);
      if (isAuction) ref.invalidate(auctionStatesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAuction ? 'Auction deleted.' : 'Listing deleted.'),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().contains('Auctions with bids')
                  ? 'An auction with bids cannot be deleted.'
                  : 'Could not delete the listing. Check your connection.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenContext = context;
    final c = ref.watch(marketClient);
    final stream = ref.watch(listingsFeed);
    final auctions = ref.watch(auctionStatesProvider).valueOrNull;
    final rows = stream.valueOrNull ?? [];
    final ownerId = c?.auth.currentUser?.id;
    final ownRows = rows.where(
      (row) => ownerId != null && row['owner_id'] == ownerId,
    );
    final mine = c == null
        ? ref.watch(vehiclesProvider).where((v) => v.isUserListing).toList()
        : [
            for (final row in ownRows)
              if (row['deleted_at'] == null) fromListing(row, c),
          ];
    final previouslyRemoved = [
      if (c != null)
        for (final row in ownRows)
          if (row['auction'] == true && row['deleted_at'] != null)
            fromListing(row, c),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('My listings')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/sell'),
        child: const Icon(Icons.add),
      ),
      body: stream.hasError
          ? Center(
              child: TextButton(
                onPressed: () => ref.invalidate(listingsFeed),
                child: const Text('Retry loading listings'),
              ),
            )
          : stream.isLoading
          ? const Center(child: CircularProgressIndicator())
          : mine.isEmpty && previouslyRemoved.isEmpty
          ? const Center(
              child: Text('Your published vehicles will appear here.'),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                for (final v in mine)
                  Builder(
                    builder: (context) {
                      final sold = rows.any(
                        (r) => r['id'] == v.id && r['sold'] == true,
                      );
                      final a = auctions?[v.id];
                      return Card(
                        margin: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(v.fullTitle),
                              subtitle: Text(
                                sold
                                    ? 'Sold'
                                    : v.isAuction
                                    ? 'Auction · ${a?.status ?? "Loading"} · ${a?.bidCount ?? 0} bids'
                                    : '€${v.price.toStringAsFixed(2)}',
                              ),
                              onTap: sold
                                  ? null
                                  : () => context.push(
                                      v.isAuction
                                          ? '/auction/${v.id}'
                                          : '/vehicle/${v.id}',
                                    ),
                            ),
                            Wrap(
                              children: [
                                if (c != null)
                                  TextButton(
                                    onPressed: () => contact(context, v),
                                    child: const Text('Messages'),
                                  ),
                                if (c != null && a?.winnerId != null)
                                  TextButton(
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Messages(
                                          listing: v.id,
                                          peer: a!.winnerId,
                                          initial:
                                              'You won the auction. Let’s arrange payment and pickup.',
                                        ),
                                      ),
                                    ),
                                    child: const Text('Contact winner'),
                                  ),
                                if (c != null)
                                  TextButton.icon(
                                    onPressed: () => _withdraw(
                                      screenContext,
                                      ref,
                                      v.id,
                                      isAuction: v.isAuction,
                                    ),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Delete'),
                                  ),
                                if (!sold && !v.isAuction && c != null)
                                  for (final action in [
                                    'Change price',
                                    'Mark sold',
                                  ])
                                    TextButton(
                                      onPressed: () async {
                                        final selling = action == 'Mark sold';
                                        String value = '';
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: Text(action),
                                            content: selling
                                                ? const Text(
                                                    'This removes the vehicle from sale.',
                                                  )
                                                : TextField(
                                                    keyboardType:
                                                        TextInputType.number,
                                                    onChanged: (s) => value = s,
                                                    decoration:
                                                        const InputDecoration(
                                                          labelText:
                                                              'New price in euros',
                                                        ),
                                                  ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const Text('Confirm'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok != true || !context.mounted) {
                                          return;
                                        }
                                        final price = double.tryParse(value);
                                        try {
                                          if (!selling &&
                                              (price == null ||
                                                  !price.isFinite ||
                                                  price <= 0)) {
                                            throw const FormatException();
                                          }
                                          await c
                                              .from('market_listings')
                                              .update(
                                                selling
                                                    ? {'sold': true}
                                                    : {'price': price},
                                              )
                                              .eq('id', v.id)
                                              .select()
                                              .single();
                                          if (context.mounted) {
                                            ref.invalidate(listingsFeed);
                                          }
                                        } catch (_) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Could not update listing. Check the price and connection.',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      child: Text(action),
                                    ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                if (previouslyRemoved.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.all(12),
                    child: ExpansionTile(
                      key: const PageStorageKey('previously-removed-auctions'),
                      title: const Text('Previously removed auctions'),
                      children: [
                        for (final vehicle in previouslyRemoved)
                          ListTile(
                            title: Text(vehicle.fullTitle),
                            trailing: TextButton(
                              onPressed: () => _withdraw(
                                screenContext,
                                ref,
                                vehicle.id,
                                isAuction: true,
                              ),
                              child: const Text('Delete permanently'),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
