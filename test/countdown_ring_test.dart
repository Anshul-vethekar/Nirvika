import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/core/theme/app_theme.dart';
import 'package:nirvika_mobile/core/widgets/countdown_ring.dart';

void main() {
  testWidgets('CountdownRing renders the remaining seconds and fires cancel',
      (tester) async {
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CountdownRing(
            totalSeconds: 10,
            remainingSeconds: 7,
            onCancel: () => cancelled = true,
          ),
        ),
      ),
    );

    expect(find.text('7'), findsOneWidget);
    expect(find.text('seconds'), findsOneWidget);
    expect(find.text('Sending emergency alert'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(cancelled, isTrue);
  });

  testWidgets('CountdownRing handles a zero-total without dividing by zero',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CountdownRing(
            totalSeconds: 0,
            remainingSeconds: 0,
            onCancel: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('0'), findsOneWidget);
  });
}
