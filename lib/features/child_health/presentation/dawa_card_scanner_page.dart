import '/localization/dawa_localized_material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobile_scanner/mobile_scanner.dart';

import '/features/child_health/domain/child_health_id.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/feedback/dawa_feedback.dart';

/// What the scanner hands back: a Child Health ID, or a request to type it.
sealed class CardScanResult {
  const CardScanResult();
}

class CardScanFound extends CardScanResult {
  const CardScanFound(this.childHealthId);
  final String childHealthId;
}

class CardScanTypeInstead extends CardScanResult {
  const CardScanTypeInstead();
}

/// Builds the live camera view. Swapped out in tests (no camera there).
typedef CardCameraBuilder = Widget Function(
  BuildContext context,
  void Function(String? raw) onCode,
  Widget Function(BuildContext context) unavailable,
);

/// Full-screen camera that reads the QR on the mother's printed health card.
/// Only the ID is read; matching happens against her own children afterwards.
class DawaCardScannerPage extends StatefulWidget {
  const DawaCardScannerPage({super.key, this.cameraBuilder});

  final CardCameraBuilder? cameraBuilder;

  /// Opens the scanner, or goes straight to typing where there is no camera
  /// support (web). Returns null if she backs out.
  static Future<CardScanResult?> open(BuildContext context, {CardCameraBuilder? cameraBuilder}) {
    if (kIsWeb && cameraBuilder == null) {
      return Future.value(const CardScanTypeInstead());
    }
    return Navigator.of(context).push(MaterialPageRoute<CardScanResult>(
      fullscreenDialog: true,
      builder: (_) => DawaCardScannerPage(cameraBuilder: cameraBuilder),
    ));
  }

  @override
  State<DawaCardScannerPage> createState() => _DawaCardScannerPageState();
}

class _DawaCardScannerPageState extends State<DawaCardScannerPage> {
  bool _done = false;

  void _onCode(String? raw) {
    if (_done) return;
    final id = ChildHealthId.normalize(raw);
    if (id == null) return; // Some other QR code: keep looking.
    _done = true;
    DawaFeedback.success();
    Navigator.of(context).pop(CardScanFound(id));
  }

  void _typeInstead() => Navigator.of(context).pop(const CardScanTypeInstead());

  Widget _unavailable(BuildContext context) => Center(
        key: const ValueKey('card-scan-unavailable'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white, size: 40),
              const SizedBox(height: 16),
              Text(
                context.tr('The camera isn’t available. You can type the ID printed under the QR instead.'),
                textAlign: TextAlign.center,
                style: context.dawaBody.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('card-scan-type-fallback'),
                onPressed: _typeInstead,
                child: Text(context.tr('Type the ID')),
              ),
            ],
          ),
        ),
      );

  Widget _camera(BuildContext context) {
    final custom = widget.cameraBuilder;
    if (custom != null) return custom(context, _onCode, _unavailable);
    return MobileScanner(
      onDetect: (capture) {
        for (final code in capture.barcodes) {
          _onCode(code.rawValue);
          if (_done) return;
        }
      },
      errorBuilder: (context, error) => _unavailable(context),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('card-scanner'),
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(context.tr('Scan your baby’s card')),
        ),
        body: Stack(
          children: [
            Positioned.fill(child: _camera(context)),
            IgnorePointer(child: Center(child: _Frame())),
            Positioned(
              left: 24,
              right: 24,
              bottom: 28,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('Hold the QR on your baby’s health card inside the frame.'),
                      textAlign: TextAlign.center,
                      style: context.dawaBody.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      key: const ValueKey('card-scan-type-instead'),
                      onPressed: _typeInstead,
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: Text(context.tr('Type the ID instead')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

/// Soft rounded frame so it is clear where the card goes.
class _Frame extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 240,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white, width: 3),
        ),
      );
}
