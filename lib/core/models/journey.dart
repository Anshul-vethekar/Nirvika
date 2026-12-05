/// Mirrors `JourneyDtos` — Journey Guardian sessions.
library;

class TrustedContact {
  const TrustedContact({required this.id, required this.name, required this.phone});

  final String id;
  final String name;
  final String phone;

  factory TrustedContact.fromJson(Map<String, dynamic> json) => TrustedContact(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );
}

class JourneyCheckIn {
  const JourneyCheckIn({
    required this.id,
    this.latitude,
    this.longitude,
    required this.source,
    this.note,
    this.checkedInAt,
  });

  final String id;
  final double? latitude;
  final double? longitude;
  final String source;
  final String? note;
  final String? checkedInAt;

  factory JourneyCheckIn.fromJson(Map<String, dynamic> json) => JourneyCheckIn(
        id: json['id'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        source: json['source'] as String? ?? 'MANUAL',
        note: json['note'] as String?,
        checkedInAt: json['checkedInAt'] as String?,
      );
}

class Journey {
  const Journey({
    required this.id,
    this.originLabel,
    this.originLatitude,
    this.originLongitude,
    this.destinationLabel,
    this.destinationLatitude,
    this.destinationLongitude,
    this.routePolyline,
    this.routeDistanceMeters,
    this.routeDurationSeconds,
    this.safetyScore,
    required this.status,
    this.expectedArrivalAt,
    required this.checkInIntervalMinutes,
    this.lastCheckInAt,
    this.nextCheckInAt,
    this.lastLatitude,
    this.lastLongitude,
    this.deviationMeters,
    this.startedAt,
    this.endedAt,
    required this.trustedContacts,
  });

  final String id;
  final String? originLabel;
  final double? originLatitude;
  final double? originLongitude;
  final String? destinationLabel;
  final double? destinationLatitude;
  final double? destinationLongitude;
  final String? routePolyline;
  final int? routeDistanceMeters;
  final int? routeDurationSeconds;
  final int? safetyScore;
  final String status;
  final String? expectedArrivalAt;
  final int checkInIntervalMinutes;
  final String? lastCheckInAt;
  final String? nextCheckInAt;
  final double? lastLatitude;
  final double? lastLongitude;
  final int? deviationMeters;
  final String? startedAt;
  final String? endedAt;
  final List<TrustedContact> trustedContacts;

  bool get isOpen => const {'ACTIVE', 'OVERDUE', 'DEVIATED', 'EMERGENCY'}.contains(status);

  factory Journey.fromJson(Map<String, dynamic> json) => Journey(
        id: json['id'] as String,
        originLabel: json['originLabel'] as String?,
        originLatitude: (json['originLatitude'] as num?)?.toDouble(),
        originLongitude: (json['originLongitude'] as num?)?.toDouble(),
        destinationLabel: json['destinationLabel'] as String?,
        destinationLatitude: (json['destinationLatitude'] as num?)?.toDouble(),
        destinationLongitude: (json['destinationLongitude'] as num?)?.toDouble(),
        routePolyline: json['routePolyline'] as String?,
        routeDistanceMeters: (json['routeDistanceMeters'] as num?)?.toInt(),
        routeDurationSeconds: (json['routeDurationSeconds'] as num?)?.toInt(),
        safetyScore: (json['safetyScore'] as num?)?.toInt(),
        status: json['status'] as String? ?? 'ACTIVE',
        expectedArrivalAt: json['expectedArrivalAt'] as String?,
        checkInIntervalMinutes: (json['checkInIntervalMinutes'] as num?)?.toInt() ?? 10,
        lastCheckInAt: json['lastCheckInAt'] as String?,
        nextCheckInAt: json['nextCheckInAt'] as String?,
        lastLatitude: (json['lastLatitude'] as num?)?.toDouble(),
        lastLongitude: (json['lastLongitude'] as num?)?.toDouble(),
        deviationMeters: (json['deviationMeters'] as num?)?.toInt(),
        startedAt: json['startedAt'] as String?,
        endedAt: json['endedAt'] as String?,
        trustedContacts: (json['trustedContacts'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrustedContact.fromJson)
            .toList(growable: false),
      );
}

class JourneyDetail {
  const JourneyDetail({required this.journey, required this.checkIns});

  final Journey journey;
  final List<JourneyCheckIn> checkIns;

  factory JourneyDetail.fromJson(Map<String, dynamic> json) => JourneyDetail(
        journey: Journey.fromJson(json['journey'] as Map<String, dynamic>),
        checkIns: (json['checkIns'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(JourneyCheckIn.fromJson)
            .toList(growable: false),
      );
}
