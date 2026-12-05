import '../../../core/models/api_page.dart';
import '../../../core/models/emergency.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

/// Request payload for raising an incident — mirrors `EmergencyDtos.RaiseRequest`.
class RaiseIncidentRequest {
  const RaiseIncidentRequest({
    required this.triggerType,
    required this.silent,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.locationTimestamp,
    this.batteryLevel,
    this.networkType,
    this.note,
  });

  final String triggerType;
  final bool silent;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final DateTime? locationTimestamp;
  final int? batteryLevel;
  final String? networkType;
  final String? note;

  Map<String, dynamic> toJson() => {
        'triggerType': triggerType,
        'silent': silent,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'locationTimestamp': locationTimestamp?.toUtc().toIso8601String(),
        'batteryLevel': batteryLevel,
        'networkType': networkType,
        'note': note,
      };
}

class EmergencyRepository {
  EmergencyRepository(this._api);

  final ApiClient _api;

  Future<Incident> raise(RaiseIncidentRequest request) async {
    final data = await _api.post('/emergency/incidents', data: request.toJson())
        as Map<String, dynamic>;
    return Incident.fromJson(data);
  }

  /// Returns the open incident, or null when the backend reports none.
  Future<Incident?> active() async {
    try {
      final data = await _api.get('/emergency/incidents/active');
      if (data is Map<String, dynamic>) return Incident.fromJson(data);
      return null;
    } on ApiException catch (e) {
      if (e.code == 'NO_ACTIVE_INCIDENT' || e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<ApiPage<Incident>> history({int page = 0, int size = 20}) async {
    final data = await _api.get('/emergency/incidents', query: {'page': page, 'size': size})
        as Map<String, dynamic>;
    return ApiPage.fromJson(data, Incident.fromJson);
  }

  Future<IncidentDetail> detail(String id) async {
    final data = await _api.get('/emergency/incidents/$id') as Map<String, dynamic>;
    return IncidentDetail.fromJson(data);
  }

  Future<IncidentPing> addPing(
    String id, {
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    final data = await _api.post('/emergency/incidents/$id/location', data: {
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
    }) as Map<String, dynamic>;
    return IncidentPing.fromJson(data);
  }

  Future<Incident> reportRecording(String id, String recordingStatus) async {
    final data = await _api.post('/emergency/incidents/$id/recording', data: {
      'recordingStatus': recordingStatus,
    }) as Map<String, dynamic>;
    return Incident.fromJson(data);
  }

  Future<Incident> cancel(String id) =>
      _close(id, 'cancel');

  Future<Incident> resolve(String id) =>
      _close(id, 'resolve');

  Future<Incident> falseAlarm(String id) =>
      _close(id, 'false-alarm');

  Future<Incident> _close(String id, String action) async {
    final data = await _api.post('/emergency/incidents/$id/$action') as Map<String, dynamic>;
    return Incident.fromJson(data);
  }

  Future<IncidentNotification> reportNotificationStatus(
    String incidentId,
    String notificationId, {
    required String status,
    String? detail,
  }) async {
    final data = await _api.post(
      '/emergency/incidents/$incidentId/notifications/$notificationId/status',
      data: {'status': status, 'detail': detail},
    ) as Map<String, dynamic>;
    return IncidentNotification.fromJson(data);
  }
}
