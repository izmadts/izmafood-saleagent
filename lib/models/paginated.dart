import '../utils/parsing.dart';

class PageMeta {
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
  final Map<String, dynamic>? summary;

  PageMeta({
    this.currentPage = 1,
    this.lastPage = 1,
    this.perPage = 20,
    this.total = 0,
    this.summary,
  });

  factory PageMeta.fromJson(Map<String, dynamic>? json) {
    if (json == null) return PageMeta();
    return PageMeta(
      currentPage: asInt(json['current_page'], 1),
      lastPage: asInt(json['last_page'], 1),
      perPage: asInt(json['per_page'], 20),
      total: asInt(json['total']),
      summary: json['summary'] as Map<String, dynamic>?,
    );
  }

  bool get hasMore => currentPage < lastPage;
}

class Paginated<T> {
  final List<T> items;
  final PageMeta meta;

  Paginated({required this.items, required this.meta});
}
