import '../../../core/models/api_page.dart';
import '../../../core/models/journey.dart';
import '../../../core/network/api_client.dart';

/// Request for creating a Journey Guardian session — mirrors `JourneyDtos.CreateRequest`.
class CreateJourneyRequest {
  const CreateJourneyRequest({
    this.originLabel,
    this.originLat,
    this.originLng,
    this.destinationLabel,
    this.destinationLat,
    this.destinationLng,
    this.routePolyline,
    this.routeDistanceMeters,
    this.routeDurationSeconds,
    this.safetyScore,
    this.expectedArrivalAt,
    this.checkInIntervalMinutes,
    this.trustedContactIds = const [],
  });

  final String? originLabel;
  final double? originLat;
  final double? originLng;
  final String? destinationLabel;
  final double? destinationLat;
  final double? destinationLng;
  final String? routePolyline;
  final int? routeDistanceMeters;
  final int? routeDurationSeconds;
  final int? safetyScore;
  final DateTime? expectedArrivalAt;
  final int? checkInIntervalMinutes;
  final List<String> trustedContactIds;

  Map<String, dynamic> toJson() => {
        'originLabel': originLabel,
        'originLat': originLat,
        'originLng': originLng,
        'destinationLabel': destinationLabel,
        'destinationLat': destinationLat,
        'destinationLng': destinationLng,
        'routePolyline': routePolyline,
        'routeDistanceMeters': routeDistanceMeters,
        'routeDurationSeconds': routeDurationSeconds,
        'safetyScore': safetyScore,
        'expectedArrivalAt': expectedArrivalAt?.toUtc().toIso8601String(),
        'checkInIntervalMinutes': checkInIntervalMinutes,
        'trustedContactIds': trustedContactIds,
      };
}

class JourneyRepository {
  JourneyRepository(this._api);

  final ApiClient _api;

  Future<Journey> create(CreateJourneyRequest request) async {
    final data = await _api.post('/journeys', data: request.toJson()) as Map<String, dynamic>;
    return Journey.fromJson(data);
  }

  Future<List<Journey>> active() async {
    final data = await _api.get('/journeys/active') as List<dynamic>;
    return data.whereType<Map<String, dynamic>>().map(Journey.fromJson).toList(growable: false);
  }

  Future<ApiPage<Journey>> history({int page = 0, int size = 20}) async {
    final data = await _api.get('/journeys', query: {'page': page, 'size': size})
        as Map<String, dynamic>;
    return ApiPage.fromJson(data, Journey.fromJson);
  }

  Future<JourneyDetail> detail(String id) async {
    final data = await _api.get('/journeys/$id') as Map<String, dynamic>;
    return JourneyDetail.fromJson(data);
  }

  Future<Journey> checkIn(String id, {double? latitude, double? longitude, String? note}) async {
    final data = await _api.post('/journeys/$id/check-in', data: {
      'latitude': latitude,
      'longitude': longitude,
      'note': note,
    }) as Map<String, dynamic>;
    return Journey.fromJson(data);
  }

  Future<Journey> updateLocation(String id, {required double latitude, required double longitude}) async {
    final data = await _api.post('/journeys/$id/location', data: {
      'latitude': latitude,
      'longitude': longitude,
    }) as Map<String, dynamic>;
    return Journey.fromJson(data);
  }

  Future<Journey> arrive(String id) async {
    final data = await _api.post('/journeys/$id/arrive') as Map<String, dynamic>;
    return Journey.fromJson(data);
  }

  Future<Journey> cancel(String id) async {
    final data = await _api.post('/journeys/$id/cancel') as Map<String, dynamic>;
    return Journey.fromJson(data);
  }
}
