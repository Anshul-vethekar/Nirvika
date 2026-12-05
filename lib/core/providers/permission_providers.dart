import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// The capability checks surfaced in onboarding and the permissions dashboard.
enum AppPermission {
  locationForeground,
  locationBackground,
  notification,
  microphone,
  camera,
  sms,
}

class PermissionInfo {
  const PermissionInfo({
    required this.type,
    required this.label,
    required this.why,
    required this.status,
  });

  final AppPermission type;
  final String label;

  /// Plain-language reason shown before we ask — required by design.
  final String why;
  final PermissionStatus status;

  bool get isGranted =>
      status == PermissionStatus.granted ||
      status == PermissionStatus.limited ||
      status == PermissionStatus.provisional;

  String get statusLabel {
    switch (status) {
      case PermissionStatus.granted:
        return 'Granted';
      case PermissionStatus.limited:
        return 'Granted (limited)';
      case PermissionStatus.provisional:
        return 'Granted (provisional)';
      case PermissionStatus.denied:
        return 'Denied';
      case PermissionStatus.permanentlyDenied:
        return 'Denied permanently';
      case PermissionStatus.restricted:
        return 'Restricted';
    }
  }

  Permission get permission => type.permission;
}

/// Maps an [AppPermission] to the concrete `permission_handler` permission.
extension AppPermissionMapping on AppPermission {
  Permission get permission {
    switch (this) {
      case AppPermission.locationForeground:
        return Permission.location;
      case AppPermission.locationBackground:
        return Permission.locationAlways;
      case AppPermission.notification:
        return Permission.notification;
      case AppPermission.microphone:
        return Permission.microphone;
      case AppPermission.camera:
        return Permission.camera;
      case AppPermission.sms:
        return Permission.sms;
    }
  }
}

/// Ordered list of permission descriptors with their explanations.
const List<({AppPermission type, String label, String why})> permissionCatalog = [
  (
    type: AppPermission.locationForeground,
    label: 'Location (while using)',
    why: 'To place your live position in an alert and find nearby safe places.',
  ),
  (
    type: AppPermission.locationBackground,
    label: 'Location (in background)',
    why: 'To keep updating your position during an emergency or a guarded journey.',
  ),
  (
    type: AppPermission.notification,
    label: 'Notifications',
    why: 'To warn you when protection has stopped or an alert needs attention.',
  ),
  (
    type: AppPermission.microphone,
    label: 'Microphone',
    why: 'To capture audio evidence and listen for your voice trigger phrase.',
  ),
  (
    type: AppPermission.camera,
    label: 'Camera',
    why: 'To capture photo/video evidence during an incident.',
  ),
  (
    type: AppPermission.sms,
    label: 'SMS',
    why: 'To send your emergency alert text messages to trusted contacts.',
  ),
];

/// Reads the *actual* permission status for every catalog entry.
final permissionsProvider =
    FutureProvider.autoDispose<List<PermissionInfo>>((ref) async {
  final result = <PermissionInfo>[];
  for (final entry in permissionCatalog) {
    PermissionStatus status;
    try {
      status = await entry.type.permission.status;
    } catch (_) {
      status = PermissionStatus.denied;
    }
    result.add(PermissionInfo(
      type: entry.type,
      label: entry.label,
      why: entry.why,
      status: status,
    ));
  }
  return result;
});

/// Requests a single permission and returns the resulting status.
Future<PermissionStatus> requestAppPermission(AppPermission type) async {
  try {
    return await type.permission.request();
  } catch (_) {
    return PermissionStatus.denied;
  }
}
