/// Mirrors `CommunityDtos` — community safety reporting.
library;

class ReportCategoryOption {
  const ReportCategoryOption({
    required this.value,
    required this.label,
    required this.description,
  });

  final String value;
  final String label;
  final String description;

  factory ReportCategoryOption.fromJson(Map<String, dynamic> json) => ReportCategoryOption(
        value: json['value'] as String,
        label: json['label'] as String? ?? '',
        description: json['description'] as String? ?? '',
      );
}

class CommunityReport {
  const CommunityReport({
    required this.id,
    required this.category,
    required this.label,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.riskLevel,
    required this.status,
    this.moderationNote,
    this.attachmentKey,
    required this.anonymous,
    this.createdAt,
    this.moderatedAt,
  });

  final String id;
  final String category;
  final String label;
  final String description;
  final double latitude;
  final double longitude;
  final String riskLevel;
  final String status;
  final String? moderationNote;
  final String? attachmentKey;
  final bool anonymous;
  final String? createdAt;
  final String? moderatedAt;

  factory CommunityReport.fromJson(Map<String, dynamic> json) => CommunityReport(
        id: json['id'] as String,
        category: json['category'] as String? ?? 'OTHER',
        label: json['label'] as String? ?? '',
        description: json['description'] as String? ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        riskLevel: json['riskLevel'] as String? ?? 'LOW',
        status: json['status'] as String? ?? 'PENDING',
        moderationNote: json['moderationNote'] as String?,
        attachmentKey: json['attachmentKey'] as String?,
        anonymous: json['anonymous'] as bool? ?? false,
        createdAt: json['createdAt'] as String?,
        moderatedAt: json['moderatedAt'] as String?,
      );
}

class CommunityMapMarker {
  const CommunityMapMarker({
    required this.id,
    required this.category,
    required this.label,
    required this.riskLevel,
    required this.latitude,
    required this.longitude,
    this.createdAt,
    this.description,
  });

  final String id;
  final String category;
  final String label;
  final String riskLevel;
  final double latitude;
  final double longitude;
  final String? createdAt;
  final String? description;

  factory CommunityMapMarker.fromJson(Map<String, dynamic> json) => CommunityMapMarker(
        id: json['id'] as String,
        category: json['category'] as String? ?? 'OTHER',
        label: json['label'] as String? ?? '',
        riskLevel: json['riskLevel'] as String? ?? 'LOW',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        createdAt: json['createdAt'] as String?,
        description: json['description'] as String?,
      );
}
