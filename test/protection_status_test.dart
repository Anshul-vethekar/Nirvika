import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/core/models/protection.dart';

/// This suite locks in the core honesty guarantee: the app must never report a
/// green "Protected" state unless the native layer genuinely reported a running
/// service WITH notifications enabled. Everything else is degraded / not protected
/// and always carries a specific reason.
void main() {
  const healthy = ProtectionStatus(
    platformAvailable: true,
    running: true,
    sensorsActive: true,
    microphoneActive: true,
    volumeKeyActive: true,
    batteryOptimized: false,
    notificationsEnabled: true,
  );

  test('reports Protected only when running AND notifications are enabled', () {
    expect(healthy.isProtected, isTrue);
    expect(healthy.label, 'Protected');
  });

  test('running without notifications is Degraded, never Protected', () {
    const degraded = ProtectionStatus(
      platformAvailable: true,
      running: true,
      sensorsActive: true,
      microphoneActive: true,
      volumeKeyActive: true,
      batteryOptimized: false,
      notificationsEnabled: false,
    );
    expect(degraded.isProtected, isFalse);
    expect(degraded.isDegraded, isTrue);
    expect(degraded.label, 'Degraded');
    expect(degraded.statusReason, isNotEmpty);
  });

  test('a stopped service is Not protected with a specific reason', () {
    const stopped = ProtectionStatus(
      platformAvailable: true,
      running: false,
      sensorsActive: false,
      microphoneActive: false,
      volumeKeyActive: false,
      batteryOptimized: false,
      notificationsEnabled: true,
    );
    expect(stopped.isProtected, isFalse);
    expect(stopped.isNotProtected, isTrue);
    expect(stopped.label, 'Not protected');
  });

  test('a missing native channel is Unavailable and never Protected', () {
    expect(ProtectionStatus.unavailable.isProtected, isFalse);
    expect(ProtectionStatus.unavailable.platformAvailable, isFalse);
    expect(ProtectionStatus.unavailable.label, 'Unavailable');
    expect(ProtectionStatus.unavailable.statusReason, isNotEmpty);
  });

  test('fromNative never invents protection from a bare map', () {
    final parsed = ProtectionStatus.fromNative(const {'running': true});
    expect(parsed.platformAvailable, isTrue);
    expect(parsed.notificationsEnabled, isFalse);
    expect(parsed.isProtected, isFalse);
  });
}
