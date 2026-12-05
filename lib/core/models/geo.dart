/// Mirrors `GeoDtos` — geo risk assessment and nearby safe places.
library;

class RiskFactor {
  const RiskFactor({
    required this.type,
    required this.label,
    required this.riskLevel,
    required this.distanceMeters,
  });

  final String type;
  final String label;
  final String riskLevel;
  final double distanceMeters;

  factory RiskFactor.fromJson(Map<String, dynamic> json) => RiskFactor(
        type: json['type'] as String? ?? '',
        label: json['label'] as String? ?? '',
        riskLevel: json['riskLevel'] as String? ?? 'LOW',
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      );
}

class RiskAssessment {
  const RiskAssessment({
    required this.latitude,
    required this.longitude,
    required this.penalty,
    required this.riskLevel,
    required this.factors,
  });

  final double latitude;
  final double longitude;
  final double penalty;
  final String riskLevel;
  final List<RiskFactor> factors;

  factory RiskAssessment.fromJson(Map<String, dynamic> json) => RiskAssessment(
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        penalty: (json['penalty'] as num?)?.toDouble() ?? 0,
        riskLevel: json['riskLevel'] as String? ?? 'LOW',
        factors: (json['factors'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RiskFactor.fromJson)
            .toList(growable: false),
      );
}

class SafePlace {
  const SafePlace({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    this.address,
    this.phone,
    required this.open24h,
    required this.distanceMeters,
  });

  final String id;
  final String name;
  final String category;
  final double latitude;
  final double longitude;
  final String? address;
  final String? phone;
  final bool open24h;
  final double distanceMeters;

  factory SafePlace.fromJson(Map<String, dynamic> json) => SafePlace(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        address: json['address'] as String?,
        phone: json['phone'] as String?,
        open24h: json['open24h'] as bool? ?? false,
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      );
}
