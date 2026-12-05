import '../../../core/models/geo.dart';
import '../../../core/models/route_plan.dart';
import '../../../core/network/api_client.dart';

/// Combines the `/geo` and `/routes` endpoints (both surface risk assessment).
class SafeRouteRepository {
  SafeRouteRepository(this._api);

  final ApiClient _api;

  Future<RoutePlan> plan({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String? destLabel,
  }) async {
    final data = await _api.post('/routes/plan', data: {
      'originLat': originLat,
      'originLng': originLng,
      'destLat': destLat,
      'destLng': destLng,
      'destLabel': destLabel,
    }) as Map<String, dynamic>;
    return RoutePlan.fromJson(data);
  }

  Future<RiskAssessment> risk(double latitude, double longitude) async {
    final data = await _api.get('/geo/risk', query: {
      'latitude': latitude,
      'longitude': longitude,
    }) as Map<String, dynamic>;
    return RiskAssessment.fromJson(data);
  }

  Future<List<SafePlace>> safePlaces({
    required double latitude,
    required double longitude,
    double radiusMeters = 2000,
  }) async {
    final data = await _api.get('/geo/safe-places', query: {
      'latitude': latitude,
      'longitude': longitude,
      'radiusMeters': radiusMeters,
    }) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(SafePlace.fromJson)
        .toList(growable: false);
  }
}
