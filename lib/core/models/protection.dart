/// Protection-mode models mirroring the native bridge contract.
///
/// These are deliberately explicit: a [ProtectionStatus] can never claim protection
/// unless the native layer reported a running service AND the required capabilities.
library;

/// The set of trigger capabilities the user configures for the protection service.
class ProtectionOptions {
  const ProtectionOptions({
    this.countdownSeconds = 5,
    this.silent = false,
    this.shakeSensitivity = 0.5,
    this.voicePhrase = '',
    this.volumeButtonEnabled = true,
    this.fallDetectionEnabled = false,
    this.recordAudio = true,
    this.recordVideo = false,
    this.smsToContacts = true,
  });

  final int countdownSeconds;
  final bool silent;
  final double shakeSensitivity; // 0..1, higher = more sensitive
  final String voicePhrase;
  final bool volumeButtonEnabled;
  final bool fallDetectionEnabled;
  final bool recordAudio;
  final bool recordVideo;
  final bool smsToContacts;

  Map<String, dynamic> toNativeMap() => {
        'countdownSeconds': countdownSeconds,
        'silent': silent,
        'shakeSensitivity': shakeSensitivity,
        'voicePhrase': voicePhrase,
        'volumeButtonEnabled': volumeButtonEnabled,
        'fallDetectionEnabled': fallDetectionEnabled,
        'recordAudio': recordAudio,
        'recordVideo': recordVideo,
        'smsToContacts': smsToContacts,
      };

  ProtectionOptions copyWith({
    int? countdownSeconds,
    bool? silent,
    double? shakeSensitivity,
    String? voicePhrase,
    bool? volumeButtonEnabled,
    bool? fallDetectionEnabled,
    bool? recordAudio,
    bool? recordVideo,
    bool? smsToContacts,
  }) =>
      ProtectionOptions(
        countdownSeconds: countdownSeconds ?? this.countdownSeconds,
        silent: silent ?? this.silent,
        shakeSensitivity: shakeSensitivity ?? this.shakeSensitivity,
        voicePhrase: voicePhrase ?? this.voicePhrase,
        volumeButtonEnabled: volumeButtonEnabled ?? this.volumeButtonEnabled,
        fallDetectionEnabled: fallDetectionEnabled ?? this.fallDetectionEnabled,
        recordAudio: recordAudio ?? this.recordAudio,
        recordVideo: recordVideo ?? this.recordVideo,
        smsToContacts: smsToContacts ?? this.smsToContacts,
      );

  Map<String, dynamic> toJson() => toNativeMap();

  factory ProtectionOptions.fromJson(Map<String, dynamic> json) => ProtectionOptions(
        countdownSeconds: (json['countdownSeconds'] as num?)?.toInt() ?? 5,
        silent: json['silent'] as bool? ?? false,
        shakeSensitivity: (json['shakeSensitivity'] as num?)?.toDouble() ?? 0.5,
        voicePhrase: json['voicePhrase'] as String? ?? '',
        volumeButtonEnabled: json['volumeButtonEnabled'] as bool? ?? true,
        fallDetectionEnabled: json['fallDetectionEnabled'] as bool? ?? false,
        recordAudio: json['recordAudio'] as bool? ?? true,
        recordVideo: json['recordVideo'] as bool? ?? false,
        smsToContacts: json['smsToContacts'] as bool? ?? true,
      );
}

/// Overall protection state. [platformAvailable] is false when the native channel
/// is missing (desktop/tests), which collapses everything to "not protected".
class ProtectionStatus {
  const ProtectionStatus({
    required this.platformAvailable,
    required this.running,
    required this.sensorsActive,
    required this.microphoneActive,
    required this.volumeKeyActive,
    required this.batteryOptimized,
    required this.notificationsEnabled,
    this.activeCapabilities = const [],
    this.reason,
  });

  final bool platformAvailable;
  final bool running;
  final bool sensorsActive;
  final bool microphoneActive;
  final bool volumeKeyActive;

  /// True when the OS has battery optimisations applied (throttling background work).
  final bool batteryOptimized;
  final bool notificationsEnabled;
  final List<String> activeCapabilities;

  /// A specific, human-readable reason the status is degraded (never null when degraded).
  final String? reason;

  static const ProtectionStatus unavailable = ProtectionStatus(
    platformAvailable: false,
    running: false,
    sensorsActive: false,
    microphoneActive: false,
    volumeKeyActive: false,
    batteryOptimized: false,
    notificationsEnabled: false,
    reason: 'Native protection channel is unavailable on this device/build.',
  );

  /// Only true when the platform is available, the service is running and notifications
  /// are enabled. Everything else is treated as degraded or not protected.
  bool get isProtected => platformAvailable && running && notificationsEnabled;

  bool get isDegraded => platformAvailable && running && !notificationsEnabled;

  bool get isNotProtected => !running;

  String get label {
    if (!platformAvailable) return 'Unavailable';
    if (running && notificationsEnabled) return 'Protected';
    if (running) return 'Degraded';
    return 'Not protected';
  }

  /// Reason string guaranteed to explain a non-protected/degraded state.
  String get statusReason {
    if (reason != null) return reason!;
    if (!platformAvailable) return 'Native protection channel is unavailable.';
    if (!running) return 'Background protection service is not running.';
    if (!notificationsEnabled) {
      return 'Notifications are disabled — alerts may not reach you.';
    }
    return 'Running with all configured capabilities.';
  }

  factory ProtectionStatus.fromNative(Map<dynamic, dynamic> map) {
    bool b(String key) => map[key] as bool? ?? false;
    final caps = (map['activeCapabilities'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    return ProtectionStatus(
      platformAvailable: true,
      running: b('running'),
      sensorsActive: b('sensorsActive'),
      microphoneActive: b('microphoneActive'),
      volumeKeyActive: b('volumeKeyActive'),
      batteryOptimized: b('batteryOptimized'),
      notificationsEnabled: b('notificationsEnabled'),
      activeCapabilities: caps,
      reason: map['reason'] as String?,
    );
  }
}

/// Result of a native SMS send attempt. [status] must be one of the backend
/// delivery states (QUEUED / SUBMITTED / DELIVERED / FAILED / UNKNOWN).
class SmsDispatchResult {
  const SmsDispatchResult({
    required this.contactId,
    required this.recipient,
    required this.status,
    this.detail,
  });

  final String contactId;
  final String recipient;
  final String status;
  final String? detail;

  factory SmsDispatchResult.fromNative(Map<dynamic, dynamic> map) => SmsDispatchResult(
        contactId: map['contactId'] as String? ?? '',
        recipient: map['recipient'] as String? ?? '',
        status: map['status'] as String? ?? 'UNKNOWN',
        detail: map['detail'] as String? ?? map['error'] as String?,
      );
}

/// Outcome of a native action (start/stop protection, start/stop recording).
///
/// [available] is false when the platform channel could not be reached at all — in
/// that case [success] is always false and the caller must present it as unavailable
/// rather than pretending the action worked.
class NativeActionResult {
  const NativeActionResult({
    required this.available,
    required this.success,
    this.status,
    this.message,
  });

  final bool available;
  final bool success;
  final String? status;
  final String? message;

  static const NativeActionResult unavailable = NativeActionResult(
    available: false,
    success: false,
    status: 'UNAVAILABLE',
    message: 'Native layer unavailable on this build.',
  );

  factory NativeActionResult.fromNative(Map<dynamic, dynamic> map) => NativeActionResult(
        available: true,
        success: map['success'] as bool? ?? (map['status'] == 'OK'),
        status: map['status'] as String?,
        message: map['message'] as String?,
      );
}

/// A detection event forwarded from the native EventChannel.
class NativeDetectionEvent {
  const NativeDetectionEvent({required this.type, this.magnitude, this.at});

  final String type; // SHAKE, FALL, VOICE_PHRASE, VOLUME_BUTTON
  final double? magnitude;
  final int? at;

  factory NativeDetectionEvent.from(dynamic payload) {
    final map = (payload as Map).cast<dynamic, dynamic>();
    return NativeDetectionEvent(
      type: map['type'] as String? ?? 'UNKNOWN',
      magnitude: (map['magnitude'] as num?)?.toDouble(),
      at: (map['at'] as num?)?.toInt(),
    );
  }
}
