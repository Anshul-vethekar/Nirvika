import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/core/models/protection.dart';
import 'package:nirvika_mobile/core/services/native_bridge.dart';

/// The native bridge must never fabricate success. When the platform channel is
/// absent (tests / desktop) every call has to report "unavailable", and an SMS send
/// must report UNKNOWN per recipient rather than a fake DELIVERED.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(NativeBridge.methodChannelName);

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('missing channel ⇒ protection status is unavailable', () async {
    final bridge = NativeBridge();
    final status = await bridge.protectionStatus();
    expect(status.platformAvailable, isFalse);
    expect(status.isProtected, isFalse);
  });

  test('missing channel ⇒ actions report unavailable, not success', () async {
    final bridge = NativeBridge();
    final result = await bridge.startProtectionService(const ProtectionOptions());
    expect(result.available, isFalse);
    expect(result.success, isFalse);
  });

  test('missing channel ⇒ SMS reports UNKNOWN for each recipient', () async {
    final bridge = NativeBridge();
    final results = await bridge.sendSms(
      incidentId: 'inc-1',
      message: 'help',
      contacts: const [(id: 'c1', phone: '+919000000001')],
    );
    expect(results, hasLength(1));
    expect(results.first.status, 'UNKNOWN');
  });

  test('a native map result is parsed into a successful action', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startProtectionService') {
        return <String, dynamic>{'status': 'OK', 'success': true, 'message': 'started'};
      }
      return null;
    });

    final result = await NativeBridge().startProtectionService(const ProtectionOptions());
    expect(result.available, isTrue);
    expect(result.success, isTrue);
    expect(result.status, 'OK');
  });

  test('native per-recipient SMS status is passed through verbatim', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'sendSms') {
        return <dynamic>[
          <String, dynamic>{
            'contactId': 'c1',
            'recipient': '+919000000001',
            'status': 'SUBMITTED',
          },
        ];
      }
      return null;
    });

    final results = await NativeBridge().sendSms(
      incidentId: 'inc-1',
      message: 'help',
      contacts: const [(id: 'c1', phone: '+919000000001')],
    );
    expect(results.first.status, 'SUBMITTED');
    expect(results.first.recipient, '+919000000001');
  });
}
