/// Mirrors `EvidenceDtos.MetadataResponse` — evidence vault metadata.
class EvidenceItem {
  const EvidenceItem({
    required this.id,
    this.incidentId,
    required this.type,
    this.mimeType,
    this.sizeBytes,
    this.durationSeconds,
    this.checksumSha256,
    this.capturedAt,
    this.latitude,
    this.longitude,
    required this.uploadStatus,
    this.retentionUntil,
    this.createdAt,
  });

  final String id;
  final String? incidentId;
  final String type;
  final String? mimeType;
  final int? sizeBytes;
  final int? durationSeconds;
  final String? checksumSha256;
  final String? capturedAt;
  final double? latitude;
  final double? longitude;
  final String uploadStatus;
  final String? retentionUntil;
  final String? createdAt;

  factory EvidenceItem.fromJson(Map<String, dynamic> json) => EvidenceItem(
        id: json['id'] as String,
        incidentId: json['incidentId'] as String?,
        type: json['type'] as String? ?? 'AUDIO',
        mimeType: json['mimeType'] as String?,
        sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
        durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
        checksumSha256: json['checksumSha256'] as String?,
        capturedAt: json['capturedAt'] as String?,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        uploadStatus: json['uploadStatus'] as String? ?? 'PENDING',
        retentionUntil: json['retentionUntil'] as String?,
        createdAt: json['createdAt'] as String?,
      );
}
