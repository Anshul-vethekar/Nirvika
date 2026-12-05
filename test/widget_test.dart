import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/core/constants/app_sizes.dart';
import 'package:nirvika_mobile/core/providers/core_providers.dart';
import 'package:nirvika_mobile/core/services/native_bridge.dart';
import 'package:nirvika_mobile/core/theme/app_theme.dart';
import 'package:nirvika_mobile/features/dashboard/widgets/protection_status_card.dart';

/// Verifies the honesty rule at the widget level: the protection card must show
/// green "Protected" ONLY for a genuinely healthy native status, and must fall back
/// to "Degraded" (with a reason) whenever notifications are disabled.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(NativeBridge.methodChannelName);

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Widget harness() => ProviderScope(
        overrides: [nativeBridgeProvider.overrideWithValue(NativeBridge())],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(AppSizes.gutter),
              child: ProtectionStatusCard(),
            ),
          ),
        ),
      );

  void mockStatus(Map<String, dynamic> value) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'protectionStatus') return value;
      return null;
    });
  }

  testWidgets('never shows green Protected when notifications are disabled',
      (tester) async {
    mockStatus(<String, dynamic>{
      'running': true,
      'sensorsActive': true,
      'microphoneActive': true,
      'volumeKeyActive': true,
      'notificationsEnabled': false,
      'reason': 'Notifications are disabled — alerts may not reach you.',
    });

    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();

    expect(find.text('Protected'), findsNothing);
    expect(find.text('Degraded'), findsWidgets);
  });

  testWidgets('shows Protected only for a fully healthy native status',
      (tester) async {
    mockStatus(<String, dynamic>{
      'running': true,
      'sensorsActive': true,
      'microphoneActive': true,
      'volumeKeyActive': true,
      'notificationsEnabled': true,
    });

    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();

    expect(find.text('Protected'), findsWidgets);
    expect(find.text('Degraded'), findsNothing);
  });

  testWidgets('reports Unavailable when the native channel is missing',
      (tester) async {
    // No mock handler installed ⇒ the bridge reports unavailable.
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();

    expect(find.text('Unavailable'), findsWidgets);
    expect(find.text('Protected'), findsNothing);
  });
}
