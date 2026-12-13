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

class _DawaCardScannerPageState extends State<DawaCardScannerPage>
    with SingleTickerProviderStateMixin {
  bool _done = false;
  bool _cameraUnavailable = false;

  /// Plays once when the card is read: the brackets turn green and a check
  /// draws in, then the scanner closes. She sees that it worked.
  late final AnimationController _found = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void dispose() {
    _found.dispose();
    super.dispose();
  }

  Future<void> _onCode(String? raw) async {
    if (_done) return;
    final id = ChildHealthId.normalize(raw);
    if (id == null) return; // Some other QR code: keep looking.
    _done = true;
    DawaFeedback.success();
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _found.value = 1;
    } else {
      await _found.forward();
    }
    if (mounted) Navigator.of(context).pop(CardScanFound(id));
  }

  void _typeInstead() => Navigator.of(context).pop(const CardScanTypeInstead());

  Widget _unavailable(BuildContext context) {
    if (!_cameraUnavailable) {
      // Hide the frame and the "hold the QR" hint: there is no camera to aim.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_cameraUnavailable) setState(() => _cameraUnavailable = true);
      });
    }
    return Center(
      key: const ValueKey('card-scan-unavailable'),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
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
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(context.tr('Type the ID')),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
          iconTheme: const IconThemeData(color: Colors.white),
          // The app theme's title style is navy; on black it must be white.
          titleTextStyle: context.dawaSectionTitle.copyWith(color: Colors.white),
          title: Text(context.tr('Scan your baby’s card')),
        ),
        body: Stack(
          children: [
            Positioned.fill(child: _camera(context)),
            if (!_cameraUnavailable) ...[
              Center(child: _Viewfinder(found: _found)),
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
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.white, minimumSize: const Size(0, 48)),
                        child: Text(context.tr('Type the ID instead')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Corner brackets with a slow sweep line while the camera looks, so it is
/// clear where the card goes. Matches the clinic app's viewfinder. The sweep
/// stops after a few passes (or never starts under reduced motion).
class _Viewfinder extends StatefulWidget {
  const _Viewfinder({required this.found});

  final Animation<double> found;

  @override
  State<_Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<_Viewfinder> with SingleTickerProviderStateMixin {
  static const _sweeps = 6;
  late final AnimationController _sweep =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (reduce) {
      _sweep.stop();
    } else if (!_started) {
      _started = true;
      _runSweeps();
    }
  }

  Future<void> _runSweeps() async {
    for (var i = 0; i < _sweeps && mounted; i++) {
      try {
        await _sweep.forward(from: 0).orCancel;
        if (!mounted) return;
        await _sweep.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          width: 248,
          height: 248,
          child: AnimatedBuilder(
            animation: Listenable.merge([_sweep, widget.found]),
            builder: (context, _) => CustomPaint(
              painter: _ViewfinderPainter(
                sweep: Curves.easeInOut.transform(_sweep.value),
                showSweep: _sweep.isAnimating,
                found: Curves.easeOutCubic.transform(widget.found.value),
                foundColor: DawaColors.green,
              ),
            ),
          ),
        ),
      );
}

class _ViewfinderPainter extends CustomPainter {
  _ViewfinderPainter({
    required this.sweep,
    required this.showSweep,
    required this.found,
    required this.foundColor,
  });

  final double sweep;
  final bool showSweep;
  final double found;
  final Color foundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final corner = Paint()
      ..color = Color.lerp(Colors.white, foundColor, found)!
      ..strokeWidth = 4 + found
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const l = 36.0, r = 20.0;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (w, 0.0, -1.0, 1.0),
      (0.0, h, 1.0, -1.0),
      (w, h, -1.0, -1.0),
    ]) {
      final path = Path()
        ..moveTo(x, y + l * dy)
        ..lineTo(x, y + r * dy)
        ..quadraticBezierTo(x, y, x + r * dx, y)
        ..lineTo(x + l * dx, y);
      canvas.drawPath(path, corner);
    }
    if (showSweep && found == 0) {
      final y = 20 + (h - 40) * sweep;
      final line = Paint()
        ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0xCCFFFFFF), Color(0x00FFFFFF)])
            .createShader(Rect.fromLTWH(20, y, w - 40, 2));
      canvas.drawRect(Rect.fromLTWH(20, y, w - 40, 2), line);
    }
    if (found > 0) {
      // A check drawn from left to right in the middle of the frame.
      final c = Offset(w / 2, h / 2);
      final points = [c + const Offset(-26, 0), c + const Offset(-8, 18), c + const Offset(28, -20)];
      final first = (points[1] - points[0]).distance, second = (points[2] - points[1]).distance;
      final drawn = (first + second) * found;
      final check = Path()..moveTo(points[0].dx, points[0].dy);
      if (drawn <= first) {
        final p = Offset.lerp(points[0], points[1], drawn / first)!;
        check.lineTo(p.dx, p.dy);
      } else {
        final p = Offset.lerp(points[1], points[2], (drawn - first) / second)!;
        check
          ..lineTo(points[1].dx, points[1].dy)
          ..lineTo(p.dx, p.dy);
      }
      canvas.drawCircle(c, 44, Paint()..color = foundColor.withValues(alpha: 0.9 * found));
      canvas.drawPath(
          check,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) =>
      old.sweep != sweep || old.showSweep != showSweep || old.found != found;
}
