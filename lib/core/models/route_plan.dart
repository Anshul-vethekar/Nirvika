/// Mirrors `SafeRouteDtos` — safe route planning.
library;

class LatLngPoint {
  const LatLngPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  factory LatLngPoint.fromJson(Map<String, dynamic> json) => LatLngPoint(
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      );
}

class RouteOption {
  const RouteOption({
    required this.index,
    required this.summary,
    this.distanceMeters,
    this.durationSeconds,
    required this.polyline,
    required this.safetyScore,
    required this.riskLevel,
    required this.riskExplanation,
  });

  final int index;
  final String summary;
  final int? distanceMeters;
  final int? durationSeconds;
  final String polyline;
  final int safetyScore;
  final String riskLevel;
  final String riskExplanation;

  factory RouteOption.fromJson(Map<String, dynamic> json) => RouteOption(
        index: (json['index'] as num?)?.toInt() ?? 0,
        summary: json['summary'] as String? ?? 'Route',
        distanceMeters: (json['distanceMeters'] as num?)?.toInt(),
        durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
        polyline: json['polyline'] as String? ?? '',
        safetyScore: (json['safetyScore'] as num?)?.toInt() ?? 0,
        riskLevel: json['riskLevel'] as String? ?? 'LOW',
        riskExplanation: json['riskExplanation'] as String? ?? '',
      );
}

class RoutePlan {
  const RoutePlan({
    required this.providerConfigured,
    this.providerMessage,
    required this.origin,
    required this.destination,
    required this.routes,
  });

  /// Whether the backend had a Google Directions key configured.
  final bool providerConfigured;
  final String? providerMessage;
  final LatLngPoint origin;
  final LatLngPoint destination;
  final List<RouteOption> routes;

  factory RoutePlan.fromJson(Map<String, dynamic> json) => RoutePlan(
        providerConfigured: json['providerConfigured'] as bool? ?? false,
        providerMessage: json['providerMessage'] as String?,
        origin: LatLngPoint.fromJson(json['origin'] as Map<String, dynamic>),
        destination: LatLngPoint.fromJson(json['destination'] as Map<String, dynamic>),
        routes: (json['routes'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RouteOption.fromJson)
            .toList(growable: false),
      );
}
