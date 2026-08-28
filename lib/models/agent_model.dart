import '../utils/parsing.dart';

/// The logged-in sales agent (`/me`, and the `agent` object returned by
/// `/login`).
class Agent {
  final int id;
  final String name;
  final String email;
  final String? employeeId;
  final String? phone;
  final String? cnic;
  final String? address;
  final String? city;
  final String? whatsappNumber;
  final String? personalPhoto;
  /// 'wholesale', 'retail', 'both', or null (unrestricted - treated the same
  /// as 'both'). Set by admin at approval; restricts which customers and
  /// products this agent's own API calls return - already enforced
  /// server-side, this is just for any UI that wants to reflect it (e.g. a
  /// "Wholesale only" badge, or hiding the customer-group picker entirely).
  final String? channel;
  final double commissionRateCash;
  final double commissionRateCredit;
  final String? payoutAccountType;
  final String? payoutAccountTitle;
  final String? payoutAccountNumber;
  final String? payoutAccountProvider;
  final bool isActive;
  final String? approvedAt;
  final String? lastLoginAt;

  Agent({
    required this.id,
    required this.name,
    required this.email,
    this.employeeId,
    this.phone,
    this.cnic,
    this.address,
    this.city,
    this.whatsappNumber,
    this.personalPhoto,
    this.channel,
    this.commissionRateCash = 0,
    this.commissionRateCredit = 0,
    this.payoutAccountType,
    this.payoutAccountTitle,
    this.payoutAccountNumber,
    this.payoutAccountProvider,
    this.isActive = true,
    this.approvedAt,
    this.lastLoginAt,
  });

  factory Agent.fromJson(Map<String, dynamic> json) {
    return Agent(
      id: asInt(json['id']),
      name: asString(json['name']),
      email: asString(json['email']),
      employeeId: json['employee_id']?.toString(),
      phone: json['phone']?.toString(),
      cnic: json['cnic']?.toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      whatsappNumber: json['whatsapp_number']?.toString(),
      personalPhoto: json['personal_photo']?.toString(),
      channel: json['channel']?.toString(),
      commissionRateCash: asDouble(json['commission_rate_cash']),
      commissionRateCredit: asDouble(json['commission_rate_credit']),
      payoutAccountType: json['payout_account_type']?.toString(),
      payoutAccountTitle: json['payout_account_title']?.toString(),
      payoutAccountNumber: json['payout_account_number']?.toString(),
      payoutAccountProvider: json['payout_account_provider']?.toString(),
      isActive: asBool(json['is_active'], true),
      approvedAt: json['approved_at']?.toString(),
      lastLoginAt: json['last_login_at']?.toString(),
    );
  }

  Agent copyWith({
    String? name,
    String? email,
    String? phone,
    String? address,
    String? city,
    String? whatsappNumber,
    String? payoutAccountType,
    String? payoutAccountTitle,
    String? payoutAccountNumber,
    String? payoutAccountProvider,
  }) {
    return Agent(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      employeeId: employeeId,
      phone: phone ?? this.phone,
      cnic: cnic,
      address: address ?? this.address,
      city: city ?? this.city,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      personalPhoto: personalPhoto,
      channel: channel,
      commissionRateCash: commissionRateCash,
      commissionRateCredit: commissionRateCredit,
      payoutAccountType: payoutAccountType ?? this.payoutAccountType,
      payoutAccountTitle: payoutAccountTitle ?? this.payoutAccountTitle,
      payoutAccountNumber: payoutAccountNumber ?? this.payoutAccountNumber,
      payoutAccountProvider: payoutAccountProvider ?? this.payoutAccountProvider,
      isActive: isActive,
      approvedAt: approvedAt,
      lastLoginAt: lastLoginAt,
    );
  }
}
