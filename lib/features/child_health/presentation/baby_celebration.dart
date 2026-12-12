import 'dart:async';

import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/design_system/dawa_design_tokens.dart';
import '/features/feedback/dawa_feedback.dart';
import '/localization/dawa_localized_material.dart';
import 'baby_theme.dart';

/// The "baby has arrived" moment: a full-screen welcome with confetti that
/// plays once per child on this phone, then fades into baby mode.
Future<void> showBabyCelebration(
  BuildContext context, {
  required String childId,
  required String name,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final key = 'dawa_baby_celebrated:$childId';
  if (prefs.getBool(key) == true || !context.mounted) return;
  await prefs.setBool(key, true);
  unawaited(DawaFeedback.milestone());
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: babyReducedMotion(context) ? Duration.zero : const Duration(milliseconds: 320),
    pageBuilder: (context, _, __) => BabyCelebration(name: name),
    transitionBuilder: (context, a, _, child) => FadeTransition(opacity: a, child: child),
  );
}

class BabyCelebration extends StatefulWidget {
  const BabyCelebration({super.key, required this.name});

  final String name;

  @override
  State<BabyCelebration> createState() => _BabyCelebrationState();
}

class _BabyCelebrationState extends State<BabyCelebration> {
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    _auto = Timer(const Duration(milliseconds: 4200), _close);
  }

  void _close() {
    _auto?.cancel();
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final still = babyReducedMotion(context);
    return Material(
      color: Colors.transparent,
      child: GestureDetector(
        key: const ValueKey('baby-celebration'),
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.sunSoft, p.apricotSoft, p.sky],
            ),
          ),
          child: Stack(
            children: [
              if (!still)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Lottie.asset('assets/lotties/Confetti.json', repeat: false, fit: BoxFit.cover),
                  ),
                ),
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(DawaSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: still ? 1 : .4, end: 1),
                          duration: still ? Duration.zero : const Duration(milliseconds: 700),
                          curve: Curves.easeOutBack,
                          builder: (context, v, child) => Transform.scale(scale: v, child: child),
                          child: const BabyFaceSun(size: 168),
                        ),
                        const SizedBox(height: DawaSpacing.lg),
                        Text(
                          '${context.tr('Welcome')}, ${widget.name}! 🎉',
                          textAlign: TextAlign.center,
                          style: context.dawaTitle.copyWith(fontSize: 30, color: p.ink, height: 1.15),
                        ),
                        const SizedBox(height: DawaSpacing.sm),
                        Text(
                          'Baby mode is ready. Your clinic will add vaccines and growth here, and you can always see what is due next.',
                          textAlign: TextAlign.center,
                          style: context.dawaBody.copyWith(color: p.inkSoft),
                        ),
                        const SizedBox(height: DawaSpacing.xl),
                        FilledButton(
                          key: const ValueKey('baby-celebration-continue'),
                          style: FilledButton.styleFrom(
                            backgroundColor: p.apricot,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(220, 52),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _close,
                          child: Text('${context.tr('See')} ${widget.name}${context.tr('’s card')}'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
