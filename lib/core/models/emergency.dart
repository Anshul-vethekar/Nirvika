/// Mirrors the emergency DTOs (`EmergencyDtos`). String enums are kept as the raw
/// backend names so nothing is lost in translation.
library;

/// Mirrors `EmergencyDtos.IncidentResponse`.
class Incident {
  const Incident({
    required this.id,
    required this.incidentCode,
    required this.triggerType,
    required this.status,
    required this.silent,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.locationTimestamp,
    this.batteryLevel,
    this.networkType,
    required this.recordingStatus,
    required this.notificationStatus,
    this.note,
    this.activatedAt,
    this.cancelledAt,
    this.resolvedAt,
  });

  final String id;
  final String incidentCode;
  final String triggerType;
  final String status;
  final bool silent;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final String? locationTimestamp;
  final int? batteryLevel;
  final String? networkType;
  final String recordingStatus;
  final String notificationStatus;
  final String? note;
  final String? activatedAt;
  final String? cancelledAt;
  final String? resolvedAt;

  bool get isOpen => const {'CREATED', 'COUNTDOWN', 'ACTIVE', 'ACKNOWLEDGED', 'ESCALATED'}
      .contains(status);

  factory Incident.fromJson(Map<String, dynamic> json) => Incident(
        id: json['id'] as String,
        incidentCode: json['incidentCode'] as String? ?? '',
        triggerType: json['triggerType'] as String? ?? 'MANUAL',
        status: json['status'] as String? ?? 'CREATED',
        silent: json['silent'] as bool? ?? false,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        accuracy: (json['accuracy'] as num?)?.toDouble(),
        locationTimestamp: json['locationTimestamp'] as String?,
        batteryLevel: (json['batteryLevel'] as num?)?.toInt(),
        networkType: json['networkType'] as String?,
        recordingStatus: json['recordingStatus'] as String? ?? 'NONE',
        notificationStatus: json['notificationStatus'] as String? ?? 'QUEUED',
        note: json['note'] as String?,
        activatedAt: json['activatedAt'] as String?,
        cancelledAt: json['cancelledAt'] as String?,
        resolvedAt: json['resolvedAt'] as String?,
      );
}

/// Mirrors `EmergencyDtos.PingResponse`.
class IncidentPing {
  const IncidentPing({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracy;
  final String? recordedAt;

  factory IncidentPing.fromJson(Map<String, dynamic> json) => IncidentPing(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracy: (json['accuracy'] as num?)?.toDouble(),
        recordedAt: json['recordedAt'] as String?,
      );
}

/// Mirrors `EmergencyDtos.NotificationResponse`. [status] is a [DeliveryStatus].
class IncidentNotification {
  const IncidentNotification({
    required this.id,
    required this.channel,
    required this.status,
    this.recipient,
    this.detail,
    required this.attemptCount,
    this.sentAt,
    this.acknowledgedAt,
    this.acknowledgedBy,
  });

  final String id;
  final String channel;
  final String status;
  final String? recipient;
  final String? detail;
  final int attemptCount;
  final String? sentAt;
  final String? acknowledgedAt;
  final String? acknowledgedBy;

  factory IncidentNotification.fromJson(Map<String, dynamic> json) => IncidentNotification(
        id: json['id'] as String,
        channel: json['channel'] as String? ?? 'SMS',
        status: json['status'] as String? ?? 'UNKNOWN',
        recipient: json['recipient'] as String?,
        detail: json['detail'] as String?,
        attemptCount: (json['attemptCount'] as num?)?.toInt() ?? 0,
        sentAt: json['sentAt'] as String?,
        acknowledgedAt: json['acknowledgedAt'] as String?,
        acknowledgedBy: json['acknowledgedBy'] as String?,
      );
}

/// Mirrors `EmergencyDtos.IncidentDetailResponse`.
class IncidentDetail {
  const IncidentDetail({
    required this.incident,
    required this.pings,
    required this.notifications,
  });

  final Incident incident;
  final List<IncidentPing> pings;
  final List<IncidentNotification> notifications;

  factory IncidentDetail.fromJson(Map<String, dynamic> json) => IncidentDetail(
        incident: Incident.fromJson(json['incident'] as Map<String, dynamic>),
        pings: (json['pings'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(IncidentPing.fromJson)
            .toList(growable: false),
        notifications: (json['notifications'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(IncidentNotification.fromJson)
            .toList(growable: false),
      );
}

/// The set of per-recipient SMS delivery states the app must never conflate.
abstract final class DeliveryStatus {
  static const String queued = 'QUEUED';
  static const String submitted = 'SUBMITTED';
  static const String delivered = 'DELIVERED';
  static const String failed = 'FAILED';
  static const String unknown = 'UNKNOWN';
  static const String acknowledged = 'ACKNOWLEDGED';
}
