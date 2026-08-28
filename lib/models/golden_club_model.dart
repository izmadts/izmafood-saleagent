import '../utils/parsing.dart';

class GoldenClubDashboard {
  final int totalCustomers;
  final int verified;
  final int pendingVerification;
  final int silver;
  final int gold;
  final int platinum;
  final int totalPointsIssued;
  final int totalLuckyDrawEntries;

  GoldenClubDashboard({
    this.totalCustomers = 0,
    this.verified = 0,
    this.pendingVerification = 0,
    this.silver = 0,
    this.gold = 0,
    this.platinum = 0,
    this.totalPointsIssued = 0,
    this.totalLuckyDrawEntries = 0,
  });

  factory GoldenClubDashboard.fromJson(Map<String, dynamic> json) {
    return GoldenClubDashboard(
      totalCustomers: asInt(json['total_customers']),
      verified: asInt(json['verified']),
      pendingVerification: asInt(json['pending_verification']),
      silver: asInt(json['silver']),
      gold: asInt(json['gold']),
      platinum: asInt(json['platinum']),
      totalPointsIssued: asInt(json['total_points_issued']),
      totalLuckyDrawEntries: asInt(json['total_lucky_draw_entries']),
    );
  }
}

/// The docs don't publish an example reward payload (the catalog was empty
/// at integration time), so this parses defensively across the field-name
/// variants an admin-configurable rewards table is likely to use.
class Reward {
  final int id;
  final String name;
  final String? description;
  final String? image;
  final int pointsRequired;
  final int stock;
  final bool isActive;
  // 'lucky_draw_entry' rewards deliver instantly on redemption (no admin
  // approval step) - every other type lands as pending. Screens that want
  // to set the right expectation before the API call returns can check
  // this; the response message from redeemReward() is still the actual
  // source of truth for what happened.
  final String rewardType;

  Reward({
    required this.id,
    required this.name,
    this.description,
    this.image,
    this.pointsRequired = 0,
    this.stock = 0,
    this.isActive = true,
    this.rewardType = 'gift',
  });

  factory Reward.fromJson(Map<String, dynamic> json) {
    return Reward(
      id: asInt(json['id']),
      name: asString(json['name'], asString(json['title'])),
      description: json['description']?.toString(),
      image: json['image']?.toString(),
      pointsRequired: asInt(json['points_required'], asInt(json['points'])),
      stock: asInt(json['stock'], asInt(json['quantity'])),
      isActive: asBool(json['is_active'], true),
      rewardType: asString(json['reward_type'], 'gift'),
    );
  }

  bool get inStock => stock > 0;
  bool get isInstantDelivery => rewardType == 'lucky_draw_entry';
}
