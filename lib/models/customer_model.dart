import '../utils/parsing.dart';
import 'sale_model.dart';

class CustomerGroup {
  final int id;
  final String name;
  final String priceField;
  final double discountPercent;
  final bool isDefault;

  CustomerGroup({
    required this.id,
    required this.name,
    required this.priceField,
    this.discountPercent = 0,
    this.isDefault = false,
  });

  factory CustomerGroup.fromJson(Map<String, dynamic> json) {
    return CustomerGroup(
      id: asInt(json['id']),
      name: asString(json['name']),
      priceField: asString(json['price_field'], 'sale_price'),
      discountPercent: asDouble(json['discount_percent']),
      isDefault: asBool(json['is_default']),
    );
  }
}

class Customer {
  final int id;
  final String code;
  final String name;
  final String? email;
  final String? phone;
  final String? mobile;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? postalCode;
  final String? cnic;
  final String? ntn;
  final double openingBalance;
  final double creditLimit;
  final int creditDays;
  final double balance;
  final String? notes;
  final bool isActive;
  final int orderCount;
  final CustomerGroup? customerGroup;
  final String? membershipLevel;
  final int loyaltyPoints;
  final bool otpVerified;
  final String? createdAt;
  final List<Sale> recentSales;

  Customer({
    required this.id,
    required this.code,
    required this.name,
    this.email,
    this.phone,
    this.mobile,
    this.address,
    this.city,
    this.state,
    this.country,
    this.postalCode,
    this.cnic,
    this.ntn,
    this.openingBalance = 0,
    this.creditLimit = 0,
    this.creditDays = 0,
    this.balance = 0,
    this.notes,
    this.isActive = true,
    this.orderCount = 0,
    this.customerGroup,
    this.membershipLevel,
    this.loyaltyPoints = 0,
    this.otpVerified = false,
    this.createdAt,
    this.recentSales = const [],
  });

  factory Customer.fromJson(Map<String, dynamic> json) {
    final groupJson = json['customer_group'];
    return Customer(
      id: asInt(json['id']),
      code: asString(json['code']),
      name: asString(json['name']),
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      mobile: json['mobile']?.toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      country: json['country']?.toString(),
      postalCode: json['postal_code']?.toString(),
      cnic: json['cnic']?.toString(),
      ntn: json['ntn']?.toString(),
      openingBalance: asDouble(json['opening_balance']),
      creditLimit: asDouble(json['credit_limit']),
      creditDays: asInt(json['credit_days']),
      balance: asDouble(json['balance']),
      notes: json['notes']?.toString(),
      isActive: asBool(json['is_active'], true),
      orderCount: asInt(json['order_count']),
      customerGroup: groupJson is Map<String, dynamic> ? CustomerGroup.fromJson(groupJson) : null,
      membershipLevel: json['membership_level']?.toString(),
      loyaltyPoints: asInt(json['loyalty_points']),
      otpVerified: asBool(json['otp_verified']),
      createdAt: json['created_at']?.toString(),
      recentSales: (json['recent_sales'] as List? ?? const [])
          .map((e) => Sale.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Body for POST/PUT /customers - matches the docs' documented fields.
  Map<String, dynamic> toRequestJson({int? customerGroupId}) {
    return {
      'name': name,
      if (code.isNotEmpty) 'code': code,
      if (email != null && email!.isNotEmpty) 'email': email,
      if (phone != null && phone!.isNotEmpty) 'phone': phone,
      if (mobile != null && mobile!.isNotEmpty) 'mobile': mobile,
      if (address != null && address!.isNotEmpty) 'address': address,
      if (city != null && city!.isNotEmpty) 'city': city,
      if (state != null && state!.isNotEmpty) 'state': state,
      if (country != null && country!.isNotEmpty) 'country': country,
      if (postalCode != null && postalCode!.isNotEmpty) 'postal_code': postalCode,
      if (cnic != null && cnic!.isNotEmpty) 'cnic': cnic,
      if (ntn != null && ntn!.isNotEmpty) 'ntn': ntn,
      'opening_balance': openingBalance,
      'credit_limit': creditLimit,
      'credit_days': creditDays,
      if (notes != null && notes!.isNotEmpty) 'notes': notes,
      'is_active': isActive,
      'customer_group_id': ?customerGroupId,
    };
  }
}
