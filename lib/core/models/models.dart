import 'dart:typed_data';

const _unsetAuctionValue = Object();

/// Vehicle data model for Auto Cell
class Vehicle {
  final String id;
  final String brand;
  final String model;
  final String variant;
  final int year;
  final double price;
  final int mileage;
  final String fuelType;
  final String transmission;
  final String engine;
  final int power; // kW
  final String bodyType;
  final String color;
  final String driveType;
  final String location;
  final String description;
  final List<String> images;
  final VehicleCondition condition;
  bool isFavorite;
  final SaleType saleType;
  final Seller seller;

  // Auction fields
  final double? currentBid;
  final int? bidCount;
  final DateTime? auctionEndTime;
  final double? minimumIncrement;
  final double? reservePrice;
  final bool? reserveMet;
  final List<BidEntry>? bidHistory;
  final String auctionStatus;
  final String? highestBidderId;
  final String? winnerId;

  // Service history
  final bool serviceHistoryAvailable;
  final String? lastServiceDate;

  /// Captured/uploaded photos (camera or gallery) for user-created listings.
  final List<Uint8List>? photos;

  /// True when this listing was created in-app by the current user (Sell flow).
  final bool isUserListing;

  Vehicle({
    required this.id,
    required this.brand,
    required this.model,
    this.variant = '',
    required this.year,
    required this.price,
    required this.mileage,
    required this.fuelType,
    required this.transmission,
    required this.engine,
    required this.power,
    required this.bodyType,
    required this.color,
    this.driveType = 'FWD',
    required this.location,
    required this.description,
    required this.images,
    required this.condition,
    this.isFavorite = false,
    required this.saleType,
    required this.seller,
    this.currentBid,
    this.bidCount,
    this.auctionEndTime,
    this.minimumIncrement,
    this.reservePrice,
    this.reserveMet,
    this.bidHistory,
    this.auctionStatus = 'open',
    this.highestBidderId,
    this.winnerId,
    this.serviceHistoryAvailable = true,
    this.lastServiceDate,
    this.photos,
    this.isUserListing = false,
  });

  String get fullTitle =>
      '$brand $model${variant.isNotEmpty ? ' $variant' : ''}';

  bool get isAuction => saleType == SaleType.auction;

  bool get hasPhotos => photos != null && photos!.isNotEmpty;

  Vehicle copyWith({
    bool? isFavorite,
    double? currentBid,
    int? bidCount,
    List<BidEntry>? bidHistory,
    bool? reserveMet,
    DateTime? auctionEndTime,
    double? minimumIncrement,
    String? auctionStatus,
    Object? highestBidderId = _unsetAuctionValue,
    Object? winnerId = _unsetAuctionValue,
  }) {
    return Vehicle(
      id: id,
      brand: brand,
      model: model,
      variant: variant,
      year: year,
      price: price,
      mileage: mileage,
      fuelType: fuelType,
      transmission: transmission,
      engine: engine,
      power: power,
      bodyType: bodyType,
      color: color,
      driveType: driveType,
      location: location,
      description: description,
      images: images,
      condition: condition,
      isFavorite: isFavorite ?? this.isFavorite,
      saleType: saleType,
      seller: seller,
      currentBid: currentBid ?? this.currentBid,
      bidCount: bidCount ?? this.bidCount,
      auctionEndTime: auctionEndTime ?? this.auctionEndTime,
      minimumIncrement: minimumIncrement ?? this.minimumIncrement,
      reservePrice: reservePrice,
      reserveMet: reserveMet ?? this.reserveMet,
      bidHistory: bidHistory ?? this.bidHistory,
      auctionStatus: auctionStatus ?? this.auctionStatus,
      highestBidderId: identical(highestBidderId, _unsetAuctionValue)
          ? this.highestBidderId
          : highestBidderId as String?,
      winnerId: identical(winnerId, _unsetAuctionValue)
          ? this.winnerId
          : winnerId as String?,
      serviceHistoryAvailable: serviceHistoryAvailable,
      lastServiceDate: lastServiceDate,
      photos: photos,
      isUserListing: isUserListing,
    );
  }
}

enum SaleType { fixedPrice, auction }

enum FuelType { petrol, diesel, hybrid, electric }

enum TransmissionType { automatic, manual }

class VehicleCondition {
  final String exterior;
  final String interior;
  final String engine;
  final String tyres; // percentage string e.g. "70%"
  final String accidentHistory;

  const VehicleCondition({
    required this.exterior,
    required this.interior,
    required this.engine,
    required this.tyres,
    required this.accidentHistory,
  });
}

class Seller {
  final String id;
  final String name;
  final double rating;
  final int memberSince;
  final bool isVerified;
  final String? avatarUrl;

  const Seller({
    required this.id,
    required this.name,
    required this.rating,
    required this.memberSince,
    this.isVerified = false,
    this.avatarUrl,
  });
}

class BidEntry {
  final String id;
  final String userId;
  final double amount;
  final DateTime timestamp;

  const BidEntry({
    required this.id,
    required this.userId,
    required this.amount,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'amount': amount,
    'timestamp': timestamp.millisecondsSinceEpoch,
  };

  factory BidEntry.fromMap(Map<String, dynamic> map) => BidEntry(
    id: (map['id'] ?? '').toString(),
    userId: (map['user_id'] ?? map['userId'] ?? 'Unknown').toString(),
    amount: _auctionNumber(map['amount']),
    timestamp:
        _auctionDate(map['created_at'] ?? map['timestamp']) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
}

/// Shared, mutable auction state for a single vehicle.
///
/// This is the part of an auction that must be *common to every viewer*:
/// the current highest bid, how many bids have been placed, whether the
/// reserve has been met, and the recent bid history. Supabase retains the
/// complete immutable history separately and streams changes to all viewers.
class AuctionState {
  final String vehicleId;
  final double currentBid;
  final int bidCount;
  final bool reserveMet;
  final List<BidEntry> bidHistory;
  final DateTime? endsAt;
  final double minimumIncrement;
  final String status;
  final String? highestBidderId;
  final String? winnerId;

  const AuctionState({
    required this.vehicleId,
    required this.currentBid,
    required this.bidCount,
    required this.reserveMet,
    required this.bidHistory,
    this.endsAt,
    this.minimumIncrement = 250,
    this.status = 'open',
    this.highestBidderId,
    this.winnerId,
  });

  AuctionState copyWith({
    double? currentBid,
    int? bidCount,
    bool? reserveMet,
    List<BidEntry>? bidHistory,
    DateTime? endsAt,
    double? minimumIncrement,
    String? status,
    Object? highestBidderId = _unsetAuctionValue,
    Object? winnerId = _unsetAuctionValue,
  }) {
    return AuctionState(
      vehicleId: vehicleId,
      currentBid: currentBid ?? this.currentBid,
      bidCount: bidCount ?? this.bidCount,
      reserveMet: reserveMet ?? this.reserveMet,
      bidHistory: bidHistory ?? this.bidHistory,
      endsAt: endsAt ?? this.endsAt,
      minimumIncrement: minimumIncrement ?? this.minimumIncrement,
      status: status ?? this.status,
      highestBidderId: identical(highestBidderId, _unsetAuctionValue)
          ? this.highestBidderId
          : highestBidderId as String?,
      winnerId: identical(winnerId, _unsetAuctionValue)
          ? this.winnerId
          : winnerId as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'vehicleId': vehicleId,
    'currentBid': currentBid,
    'bidCount': bidCount,
    'reserveMet': reserveMet,
    'bidHistory': bidHistory.map((b) => b.toMap()).toList(),
    'endsAt': endsAt?.toUtc().toIso8601String(),
    'minimumIncrement': minimumIncrement,
    'status': status,
    'highestBidderId': highestBidderId,
    'winnerId': winnerId,
  };

  factory AuctionState.fromMap(String vehicleId, Map<String, dynamic> map) {
    final history =
        ((map['bid_history'] ?? map['bidHistory']) as List?)
            ?.map((e) => BidEntry.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList() ??
        <BidEntry>[];
    history.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final status = (map['status'] ?? 'open').toString();
    if (status != 'open' && status != 'closed') {
      throw const FormatException('Unknown auction status');
    }
    return AuctionState(
      vehicleId: vehicleId,
      currentBid: _auctionNumber(map['current_bid'] ?? map['currentBid']),
      bidCount: _auctionNumber(
        map['bid_count'] ?? map['bidCount'],
        fallback: history.length.toDouble(),
      ).toInt(),
      reserveMet: (map['reserve_met'] ?? map['reserveMet']) as bool? ?? true,
      bidHistory: history,
      endsAt: _auctionDate(map['ends_at'] ?? map['endsAt']),
      minimumIncrement: _auctionNumber(
        map['minimum_increment'] ?? map['minimumIncrement'],
        fallback: 250,
      ),
      status: status,
      highestBidderId:
          (map['highest_bidder_id'] ?? map['highestBidderId']) as String?,
      winnerId: (map['winner_id'] ?? map['winnerId']) as String?,
    );
  }

  /// Build the initial shared state from the catalog's seed [Vehicle].
  factory AuctionState.seed(Vehicle v) => AuctionState(
    vehicleId: v.id,
    currentBid: v.currentBid ?? v.price,
    bidCount: v.bidCount ?? (v.bidHistory?.length ?? 0),
    reserveMet: v.reserveMet ?? true,
    bidHistory: List<BidEntry>.from(v.bidHistory ?? const []),
    endsAt: v.auctionEndTime,
    minimumIncrement: v.minimumIncrement ?? 250,
    status: v.auctionStatus,
    highestBidderId: v.highestBidderId,
    winnerId: v.winnerId,
  );
}

double _auctionNumber(Object? value, {double fallback = 0}) {
  if (value == null) return fallback;
  final number = value is num ? value.toDouble() : double.tryParse('$value');
  if (number == null || !number.isFinite) {
    throw const FormatException('Invalid auction amount');
  }
  return number;
}

DateTime? _auctionDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);
  }
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) throw const FormatException('Invalid auction date');
  return parsed;
}

class Brand {
  final String name;
  final String logoPlaceholder; // Icon codepoint or letter

  const Brand({required this.name, required this.logoPlaceholder});
}

class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime timestamp;
  final NotificationType type;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.type,
    this.isRead = false,
  });
}

enum NotificationType { bid, auction, message, favorite, listing, general }

class ChatMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final List<String>? activeFilters;
  final List<Vehicle>? matchedVehicles;

  /// Sentiment detected in the user's message that this AI reply responds to:
  /// 'positive' | 'neutral' | 'negative'. Null for user messages.
  final String? sentiment;

  /// A short mood word (e.g. "excited", "frustrated", "curious").
  final String? mood;

  const ChatMessage({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    this.activeFilters,
    this.matchedVehicles,
    this.sentiment,
    this.mood,
  });
}
