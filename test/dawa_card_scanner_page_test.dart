import 'package:dawa_mom/features/child_health/presentation/dawa_card_scanner_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<CardScanResult?> run(WidgetTester tester, CardCameraBuilder camera,
      Future<void> Function() act) async {
    CardScanResult? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await DawaCardScannerPage.open(context, cameraBuilder: camera),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('card-scanner')), findsOneWidget);
    await act();
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('reads the Child Health ID from the card QR and ignores other codes', (tester) async {
    late void Function(String?) code;
    final result = await run(tester, (context, onCode, _) {
      code = onCode;
      return const ColoredBox(color: Colors.black);
    }, () async {
      code('https://example.com/not-a-card');
      code('dawa-child:DWC-7KQM-X3PA');
      code('dawa-child:DWC-AAAA-BBBB');
    });
    expect(result, isA<CardScanFound>());
    expect((result! as CardScanFound).childHealthId, 'DWC-7KQM-X3PA');
  });

  testWidgets('camera denied: offers typing the ID instead', (tester) async {
    final result = await run(tester, (context, _, unavailable) => unavailable(context), () async {
      expect(find.byKey(const ValueKey('card-scan-unavailable')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('card-scan-type-fallback')));
    });
    expect(result, isA<CardScanTypeInstead>());
  });

  testWidgets('"Type the ID instead" is always there', (tester) async {
    final result = await run(tester, (context, _, __) => const ColoredBox(color: Colors.black), () async {
      await tester.tap(find.byKey(const ValueKey('card-scan-type-instead')));
    });
    expect(result, isA<CardScanTypeInstead>());
  });
}
