import 'package:auto_cell/core/market.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('a guest can browse a seller auction without acquiring ownership', () {
    final client = SupabaseClient('https://example.supabase.co', 'test');
    addTearDown(client.dispose);
    final vehicle = fromListing({
      'id': 'u_vehicle',
      'owner_id': 'seller',
      'created_at': '2026-12-16T00:00:00Z',
      'price': 14000.50,
      'auction': true,
      'details': {
        'brand': 'Volvo',
        'model': 'V60',
        'name': 'Seller',
        'images': ['seller/vehicle/0'],
        'year': 2020,
        'mileage': 12500,
      },
    }, client);
    expect(vehicle.isUserListing, isFalse);
    expect(vehicle.isAuction, isTrue);
    expect(vehicle.seller.id, 'seller');
    expect(vehicle.fullTitle, 'Volvo V60');
    expect(vehicle.images.single, endsWith('/auto-photos/seller/vehicle/0'));
    expect(vehicle.price, 14000.50);
  });
}
