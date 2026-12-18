import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/models.dart';
import 'providers/auth_providers.dart';

typedef RowData = Map<String, dynamic>;
final marketClient = Provider<SupabaseClient?>((ref) {
  ref.watch(authStateProvider);
  final a = ref.watch(authServiceProvider);
  return a.isDemo || a.unavailableMessage != null
      ? null
      : Supabase.instance.client;
});
final listingsFeed = StreamProvider<List<RowData>>(
  (ref) =>
      ref
          .watch(marketClient)
          ?.from('market_listings')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false) ??
      Stream.value([]),
);
final savedFeed = StreamProvider<Set<String>>((ref) {
  final c = ref.watch(marketClient);
  final uid = c?.auth.currentUser?.id;
  if (c == null || uid == null) return Stream.value({});
  return c
      .from('market_saved')
      .stream(primaryKey: ['user_id', 'vehicle_id'])
      .eq('user_id', uid)
      .map((rows) => rows.map((r) => r['vehicle_id'] as String).toSet());
});
final chatFeed = StreamProvider.autoDispose<List<RowData>>((ref) {
  final c = ref.watch(marketClient);
  if (c == null || c.auth.currentUser == null) return Stream.value([]);
  return c
      .from('market_messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(500);
});
final listingChatFeed = StreamProvider.autoDispose.family<List<RowData>, String>((ref, listing) {
  final c = ref.watch(marketClient);
  if (c == null || c.auth.currentUser == null) return Stream.value([]);
  return c.from('market_messages').stream(primaryKey: ['id'])
      .eq('listing', listing).order('created_at', ascending: false);
});
Future<void> publish(SupabaseClient c, Vehicle v, int days, String id) async {
  final user = c.auth.currentUser!;
  // A lost response can leave the draft already published on the server.
  final existing = await c.from('market_listings').select('id')
      .eq('id', 'u_$id').eq('owner_id', user.id).maybeSingle();
  if (existing != null) return;
  final paths = <String>[];
  for (final photo in v.photos ?? []) {
    final path = '${user.id}/$id/${paths.length}';
    if (photo.length < 12 || photo.length > 5242880) {
      throw const FormatException('Choose photos under 5 MB.');
    }
    final mime = switch (photo[0]) {
      255 => 'image/jpeg',
      137 => 'image/png',
      82 => 'image/webp',
      _ => throw const FormatException('Use JPEG, PNG or WebP photos.'),
    };
    await c.storage
        .from('auto-photos')
        .uploadBinary(path, photo, fileOptions: FileOptions(contentType: mime, upsert: true));
    paths.add(path);
  }
  if (c.auth.currentUser?.id != user.id) {
    throw const FormatException('Sign in again.');
  }
  await c.rpc(
    'publish_vehicle',
    params: {
      'p_id': id,
      'p_price': v.price,
      'p_days': v.isAuction ? days : 0,
      'p_increment': v.minimumIncrement,
      'p_reserve': v.reservePrice,
      'p_details': {
        'name': user.userMetadata?['full_name'] ?? 'Seller',
        'brand': v.brand,
        'model': v.model,
        'year': v.year,
        'mileage': v.mileage,
        'fuel': v.fuelType,
        'transmission': v.transmission,
        'power': v.power,
        'body': v.bodyType,
        'location': v.location,
        'description': v.description,
        'condition': v.condition.exterior,
        'images': paths,
      },
    },
  );
}

Vehicle fromListing(RowData r, SupabaseClient c) {
  final d = r['details'] as Map;
  String field(String key) => d[key]?.toString() ?? '';
  int number(String key) => int.tryParse(field(key)) ?? 0;
  final condition = field('condition');
  return Vehicle(
    id: r['id'],
    brand: field('brand'),
    model: field('model'),
    year: number('year'),
    price: (r['price'] as num).toDouble(),
    mileage: number('mileage'),
    fuelType: field('fuel'),
    transmission: field('transmission'),
    engine: '${number("power")} kW',
    power: number('power'),
    bodyType: field('body'),
    color: 'Unspecified',
    driveType: 'Unspecified',
    location: field('location'),
    description: field('description'),
    images: [
      for (final p in d['images'])
        c.storage.from('auto-photos').getPublicUrl(p),
    ],
    condition: VehicleCondition(
      exterior: condition,
      interior: condition,
      engine: condition,
      tyres: 'Unknown',
      accidentHistory: 'Unknown',
    ),
    saleType: r['auction'] ? SaleType.auction : SaleType.fixedPrice,
    seller: Seller(
      id: r['owner_id'],
      name: field('name'),
      rating: 0,
      memberSince: DateTime.parse(r['created_at']).year,
    ),
    isUserListing: r['owner_id'] == c.auth.currentUser?.id,
    serviceHistoryAvailable: false,
  );
}

void contact(BuildContext context, Vehicle v, [String initial = '']) {
  if (!v.id.startsWith('u_') || v.seller.id == 'me') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This sample listing has no contactable seller.'),
      ),
    );
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Messages(
        listing: v.id,
        peer: v.isUserListing ? null : v.seller.id,
        initial: initial,
      ),
    ),
  );
}

class Messages extends ConsumerStatefulWidget {
  final String? listing, peer;
  final String initial;
  const Messages({super.key, this.listing, this.peer, this.initial = ''});
  @override
  ConsumerState<Messages> createState() => _MessagesState();
}

class _MessagesState extends ConsumerState<Messages> {
  late final input = TextEditingController(text: widget.initial);
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(marketClient);
    final uid = c?.auth.currentUser?.id;
    final thread = widget.peer != null;
    final feed = thread && widget.listing != null
        ? ref.watch(listingChatFeed(widget.listing!))
        : ref.watch(chatFeed);
    final listings = ref.watch(listingsFeed).valueOrNull ?? [];
    String other(RowData r) =>
        r['sender'] == uid ? r['recipient'] : r['sender'];
    bool owns(String id) => listings.any((r) => r['id'] == id && r['owner_id'] == uid);
    String peerLabel(String id, String peer) => owns(id)
        ? 'Buyer · ${peer.substring(0, 8)}'
        : 'Seller';
    String title(String id) {
      final row = listings.where((r) => r['id'] == id).firstOrNull;
      return row == null
          ? 'Vehicle'
          : '${row["details"]["brand"]} ${row["details"]["model"]}';
    }

    final seen = <String>{};
    final rows = (feed.valueOrNull ?? [])
        .where(
          (r) =>
              (r['sender'] == uid || r['recipient'] == uid) &&
              (widget.listing == null || r['listing'] == widget.listing) &&
              (thread
                  ? other(r) == widget.peer
                  : seen.add('${r["listing"]}:${other(r)}')),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.listing == null ? 'Messages' : title(widget.listing!),
        ),
      ),
      body: uid == null
          ? Center(child: FilledButton(
              onPressed: () => context.push('/login'),
              child: const Text('Sign in to exchange messages'),
            ))
          : Column(
              children: [
                Expanded(
                  child: feed.hasError
                      ? Center(
                          child: TextButton(
                            onPressed: () {
                              if (thread && widget.listing != null) {
                                ref.invalidate(listingChatFeed(widget.listing!));
                              } else {
                                ref.invalidate(chatFeed);
                              }
                            },
                            child: const Text('Reconnect messages'),
                          ),
                        )
                      : feed.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : rows.isEmpty
                      ? Center(
                          child: Text(
                            thread
                                ? 'Arrange a viewing, payment or pickup here.'
                                : 'No conversations yet',
                          ),
                        )
                      : ListView.builder(
                          reverse: thread,
                          itemCount: rows.length,
                          itemBuilder: (_, i) {
                            final r = rows[i];
                            return ListTile(
                              title: Text(
                                thread
                                    ? (r['sender'] == uid
                                        ? 'You'
                                        : (owns(r['listing']) ? 'Buyer' : 'Seller'))
                                    : '${title(r['listing'])} · ${peerLabel(r['listing'], other(r))}',
                              ),
                              subtitle: Text(r['body']),
                              trailing: Text(
                                DateTime.parse(
                                  r['created_at'],
                                ).toLocal().toString().substring(5, 16),
                              ),
                              onTap: thread
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Messages(
                                          listing: r['listing'],
                                          peer: other(r),
                                        ),
                                      ),
                                    ),
                            );
                          },
                        ),
                ),
                if (thread)
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: input,
                              maxLength: 1500,
                              maxLines: 3,
                              minLines: 1,
                              decoration: const InputDecoration(
                                hintText: 'Write a message',
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.send),
                            onPressed: busy
                                ? null
                                : () async {
                                    final body = input.text.trim();
                                    if (body.isEmpty) return;
                                    setState(() => busy = true);
                                    try {
                                      await c!.from('market_messages').insert({
                                        'listing': widget.listing,
                                        'recipient': widget.peer,
                                        'body': body,
                                      });
                                      if (mounted) input.clear();
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Message could not be sent.',
                                            ),
                                          ),
                                        );
                                      }
                                    } finally {
                                      if (mounted) setState(() => busy = false);
                                    }
                                  },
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
