import '../utils/parsing.dart';

/// Business details printed at the top of the invoice PDF (GET /company).
class CompanyInfo {
  final String name;
  final String? phone;
  final String? address;

  const CompanyInfo({required this.name, this.phone, this.address});

  /// Used if the company endpoint can't be reached (offline, or an older
  /// server without it) - the invoice can still be generated.
  static const CompanyInfo fallback = CompanyInfo(name: 'IZMA Food');

  factory CompanyInfo.fromJson(Map<String, dynamic> json) {
    final name = asString(json['name']).trim();
    final phone = json['phone']?.toString().trim();
    final address = json['address']?.toString().trim();
    return CompanyInfo(
      name: name.isEmpty ? fallback.name : name,
      phone: (phone == null || phone.isEmpty) ? null : phone,
      address: (address == null || address.isEmpty) ? null : address,
    );
  }
}
