/// Mirrors the backend `PageResponse<T>` envelope used by list endpoints.
class ApiPage<T> {
  const ApiPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalItems,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int size;
  final int totalItems;
  final int totalPages;

  bool get hasMore => page + 1 < totalPages;

  factory ApiPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final rawItems = (json['items'] as List<dynamic>? ?? const []);
    return ApiPage<T>(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(itemFromJson)
          .toList(growable: false),
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? rawItems.length,
      totalItems: (json['totalItems'] as num?)?.toInt() ?? rawItems.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  static ApiPage<T> empty<T>() =>
      ApiPage<T>(items: const [], page: 0, size: 0, totalItems: 0, totalPages: 0);
}
