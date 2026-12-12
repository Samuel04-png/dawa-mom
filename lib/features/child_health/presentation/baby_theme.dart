import 'dart:math' as math;

import '/localization/dawa_localized_material.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_interactions.dart';

/// Baby mode's own look: "morning sun". Warm gold and apricot for the child,
/// leaf green for growth and done, a sky wash behind it all. Every value has
/// a dark-mode twin so baby mode never glows on a dark phone.
class BabyPalette {
  const BabyPalette._({
    required this.sun,
    required this.sunSoft,
    required this.apricot,
    required this.apricotSoft,
    required this.leaf,
    required this.leafSoft,
    required this.sky,
    required this.skyDeep,
    required this.ink,
    required this.inkSoft,
    required this.card,
    required this.line,
    required this.slate,
    required this.slateSoft,
    required this.skin,
  });

  final Color sun, sunSoft, apricot, apricotSoft, leaf, leafSoft, sky, skyDeep;
  final Color ink, inkSoft, card, line, slate, slateSoft, skin;

  static const light = BabyPalette._(
    sun: Color(0xFFF6B81B),
    sunSoft: Color(0xFFFFF4D6),
    // Darkened for sunlight: 5.5:1 on white, 4.9:1 on apricotSoft.
    apricot: Color(0xFFB04A16),
    apricotSoft: Color(0xFFFFEEE3),
    leaf: Color(0xFF237A37), // 5.4:1 on white
    leafSoft: Color(0xFFE9F6E7),
    sky: Color(0xFFEEF5FF),
    skyDeep: Color(0xFFD9E8FF),
    ink: Color(0xFF13255B),
    inkSoft: Color(0xFF465277),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE6E9F2),
    slate: Color(0xFF485678),
    slateSoft: Color(0xFFF3F5FA),
    skin: Color(0xFF8D5A3B),
  );

  static const dark = BabyPalette._(
    sun: Color(0xFFF8C84A),
    sunSoft: Color(0xFF3A3018),
    apricot: Color(0xFFFF9A66),
    apricotSoft: Color(0xFF3A2619),
    leaf: Color(0xFF7FD68C),
    leafSoft: Color(0xFF1B2E1F),
    sky: Color(0xFF141B2C),
    skyDeep: Color(0xFF1D2740),
    ink: Color(0xFFE8ECF8),
    inkSoft: Color(0xFFB8C0DA),
    card: Color(0xFF1B2132),
    line: Color(0xFF2C3348),
    slate: Color(0xFFB8C0DA),
    slateSoft: Color(0xFF20263A),
    skin: Color(0xFFB07A58),
  );

  static BabyPalette get current => DawaColors.isDark ? dark : light;
}

abstract final class BabyRadii {
  static const card = 26.0;
  static const hero = 30.0;
  static const chip = 999.0;
}

abstract final class BabyShadows {
  static List<BoxShadow> get soft => DawaColors.isDark
      ? const []
      : const [
          BoxShadow(color: Color(0x14E56A2E), blurRadius: 24, offset: Offset(0, 10)),
          BoxShadow(color: Color(0x0A13255B), blurRadius: 6, offset: Offset(0, 2)),
        ];
}

bool babyReducedMotion(BuildContext context) =>
    DawaMotion.resolve(context, const Duration(milliseconds: 1)) == Duration.zero;

/// A rounded, softly shadowed baby-mode surface.
class BabyCard extends StatelessWidget {
  const BabyCard({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(DawaSpacing.md),
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final radius = BorderRadius.circular(BabyRadii.card);
    final body = DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: BabyShadows.soft),
      child: Material(
        color: color ?? p.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor ?? p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: padding,
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
    if (onTap == null) return body;
    return DawaPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      borderRadius: BorderRadius.circular(BabyRadii.card),
      child: body,
    );
  }
}

/// Section title used inside baby mode: a small sun mark, a heading and an
/// optional trailing widget (a ring, a count).
class BabySectionTitle extends StatelessWidget {
  const BabySectionTitle({super.key, required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: p.sun, shape: BoxShape.circle),
        ),
        const SizedBox(width: DawaSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.dawaTitle.copyWith(fontSize: 20, color: p.ink, height: 1.15),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: context.dawaCaption.copyWith(color: p.inkSoft)),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// The baby header's living illustration: a sleepy baby face that blinks
/// every few seconds while a small sun rises and sets behind it. Painted in
/// code (no asset, no licence) and still when motion is reduced.
class BabyFaceSun extends StatefulWidget {
  const BabyFaceSun({super.key, this.size = 96, this.animate = true});

  final double size;
  final bool animate;

  @override
  State<BabyFaceSun> createState() => _BabyFaceSunState();
}

class _BabyFaceSunState extends State<BabyFaceSun> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 7200));
  bool _played = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = !widget.animate || babyReducedMotion(context);
    if (still) {
      _c.stop();
      _c.value = .25;
    } else if (!_c.isAnimating && !_played) {
      // A few calm loops, then the face rests on a gentle frame. Ambient
      // motion should greet, not run all day on the battery.
      _played = true;
      _c.repeat(count: 3).whenComplete(() {
        if (mounted) _c.animateTo(.25, duration: const Duration(milliseconds: 900));
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: widget.size,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                painter: _BabyFaceSunPainter(t: _c.value, palette: BabyPalette.current),
              ),
            ),
          ),
        ),
      );
}

class _BabyFaceSunPainter extends CustomPainter {
  _BabyFaceSunPainter({required this.t, required this.palette});

  final double t;
  final BabyPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s * .58);
    // Sun: a gentle sine path behind the head, with soft rays.
    final rise = math.sin(t * 2 * math.pi);
    final sun = Offset(s * .74, s * .30 - rise * s * .06);
    canvas.drawCircle(sun, s * .17, Paint()..color = palette.sun.withValues(alpha: .22));
    canvas.drawCircle(sun, s * .12, Paint()..color = palette.sun);
    final ray = Paint()
      ..color = palette.sun.withValues(alpha: .75)
      ..strokeWidth = s * .022
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + t * math.pi / 2;
      final from = sun + Offset(math.cos(a), math.sin(a)) * s * .155;
      final to = sun + Offset(math.cos(a), math.sin(a)) * s * .2;
      canvas.drawLine(from, to, ray);
    }
    // Head and a little curl of hair.
    final r = s * .3;
    canvas.drawCircle(c, r, Paint()..color = palette.skin);
    canvas.drawCircle(
      c + Offset(-r * .08, -r * .02),
      r * .96,
      Paint()..color = Color.lerp(palette.skin, Colors.white, .12)!,
    );
    final curl = Path()
      ..moveTo(c.dx - r * .1, c.dy - r * .92)
      ..quadraticBezierTo(c.dx + r * .25, c.dy - r * 1.18, c.dx + r * .18, c.dy - r * .8);
    canvas.drawPath(
      curl,
      Paint()
        ..color = palette.ink.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .03
        ..strokeCap = StrokeCap.round,
    );
    // Cheeks.
    final cheek = Paint()..color = palette.apricot.withValues(alpha: .35);
    canvas.drawCircle(c + Offset(-r * .52, r * .22), r * .16, cheek);
    canvas.drawCircle(c + Offset(r * .52, r * .22), r * .16, cheek);
    // Eyes: open dots most of the time, a closed arc during a blink.
    final phase = t % .5;
    final blink = phase > .46 && phase < .49;
    final eye = Paint()
      ..color = palette.ink
      ..strokeWidth = s * .028
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final dx in [-r * .36, r * .36]) {
      final e = c + Offset(dx, -r * .02);
      if (blink) {
        canvas.drawArc(Rect.fromCenter(center: e, width: r * .3, height: r * .2), 0, math.pi, false, eye);
      } else {
        canvas.drawCircle(e, r * .09, Paint()..color = palette.ink);
        canvas.drawCircle(e + Offset(r * .03, -r * .03), r * .03, Paint()..color = Colors.white);
      }
    }
    // Smile.
    canvas.drawArc(
      Rect.fromCenter(center: c + Offset(0, r * .3), width: r * .42, height: r * .3),
      .15 * math.pi,
      .7 * math.pi,
      false,
      eye,
    );
  }

  @override
  bool shouldRepaint(_BabyFaceSunPainter old) => old.t != t || old.palette != palette;
}

/// A check that draws itself once, inside a filled circle.
class DrawnCheck extends StatelessWidget {
  const DrawnCheck({super.key, this.size = 24, this.color, this.delay = Duration.zero});

  final double size;
  final Color? color;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final still = babyReducedMotion(context);
    final total = const Duration(milliseconds: 420) + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : total,
        builder: (context, v, _) {
          final local = start >= 1 ? v : ((v - start) / (1 - start)).clamp(0.0, 1.0);
          return CustomPaint(
            size: Size.square(size),
            painter: _CheckPainter(
              progress: Curves.easeOutCubic.transform(local),
              color: color ?? p.leaf,
              fill: (color ?? p.leaf).withValues(alpha: .14),
            ),
          );
        },
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color, required this.fill});

  final double progress;
  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    canvas.drawCircle(c, s / 2 * (.7 + .3 * progress), Paint()..color = fill);
    canvas.drawCircle(
      c,
      s / 2 - 1,
      Paint()
        ..color = color.withValues(alpha: .9 * progress)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .08,
    );
    final path = Path()
      ..moveTo(s * .28, s * .52)
      ..lineTo(s * .44, s * .67)
      ..lineTo(s * .73, s * .36);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.progress != progress || old.color != color;
}

/// A gold star that pops in (scale with a small overshoot) the first time
/// it is shown.
class StarPop extends StatelessWidget {
  const StarPop({super.key, this.size = 22, this.delay = Duration.zero});

  final double size;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final still = babyReducedMotion(context);
    final p = BabyPalette.current;
    final total = const Duration(milliseconds: 520) + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : total,
        builder: (context, v, child) {
          final local = ((v - start) / (1 - start)).clamp(0.0, 1.0);
          final scale = Curves.easeOutBack.transform(local);
          return Transform.rotate(
            angle: (1 - local) * -.6,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: Icon(Icons.star_rounded, color: p.sun, size: size),
      ),
    );
  }
}

/// A short twinkle: the star grows, turns and settles. Replays whenever
/// [trigger] changes, so a ticked milestone sparkles once.
class StarTwinkle extends StatelessWidget {
  const StarTwinkle({super.key, required this.trigger, this.size = 18, this.visible = true});

  final Object trigger;
  final double size;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return SizedBox.square(dimension: size);
    final still = babyReducedMotion(context);
    final p = BabyPalette.current;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(trigger),
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : const Duration(milliseconds: 600),
        builder: (context, v, child) {
          final grow = v < .5 ? Curves.easeOut.transform(v * 2) * 1.35 : 1.35 - .35 * Curves.easeIn.transform((v - .5) * 2);
          return Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.rotate(angle: v * math.pi / 2.5, child: Transform.scale(scale: grow, child: child)),
          );
        },
        child: Icon(Icons.auto_awesome_rounded, color: p.sun, size: size),
      ),
    );
  }
}

/// A sprout that grows from the soil: the stem rises, then two leaves open.
class SproutGrow extends StatelessWidget {
  const SproutGrow({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final still = babyReducedMotion(context);
    final p = BabyPalette.current;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          size: Size.square(size),
          painter: _SproutPainter(progress: v, leaf: p.leaf, soil: p.apricot),
        ),
      ),
    );
  }
}

class _SproutPainter extends CustomPainter {
  _SproutPainter({required this.progress, required this.leaf, required this.soil});

  final double progress;
  final Color leaf;
  final Color soil;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final base = Offset(s / 2, s * .86);
    canvas.drawOval(
      Rect.fromCenter(center: base, width: s * .62, height: s * .14),
      Paint()..color = soil.withValues(alpha: .28),
    );
    final stem = (progress / .55).clamp(0.0, 1.0);
    final top = base - Offset(0, s * .5 * stem);
    canvas.drawLine(
      base,
      top,
      Paint()
        ..color = leaf
        ..strokeWidth = s * .07
        ..strokeCap = StrokeCap.round,
    );
    final open = ((progress - .45) / .55).clamp(0.0, 1.0);
    if (open <= 0) return;
    final paint = Paint()..color = leaf;
    for (final dir in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(top.dx, top.dy + s * .06);
      canvas.rotate(dir * (math.pi / 4) * open);
      final leafPath = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(dir * s * .2 * open, -s * .2 * open, dir * s * .3 * open, -s * .05 * open)
        ..quadraticBezierTo(dir * s * .16 * open, s * .04 * open, 0, 0);
      canvas.drawPath(leafPath, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SproutPainter old) => old.progress != progress;
}

/// A progress ring that fills on first show. Shows "given / total" inside.
class BabyProgressRing extends StatelessWidget {
  const BabyProgressRing({
    super.key,
    required this.done,
    required this.total,
    this.size = 76,
    this.caption = 'done',
  });

  final int done;
  final int total;
  final double size;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final value = total == 0 ? 0.0 : done / total;
    final still = babyReducedMotion(context);
    return Semantics(
      label: '$done of $total $caption',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? value : 0, end: value),
          duration: still ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
          builder: (context, v, _) => SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _RingPainter(value: v, track: p.sunSoft, fill: v >= 1 ? p.leaf : p.sun),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(v * total).round()}/$total',
                      style: context.dawaSectionTitle.copyWith(color: p.ink, fontSize: size * .2),
                    ),
                    Text(caption, style: context.dawaCaption.copyWith(color: p.inkSoft, fontSize: size * .13)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.track, required this.fill});

  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .12;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      2 * math.pi * value.clamp(0, 1),
      false,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.fill != fill;
}

/// The woven chitenge-like texture behind baby headers.
class BabyWovenBackdrop extends StatelessWidget {
  const BabyWovenBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BabyRadii.hero),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.sunSoft, p.apricotSoft, p.sky],
          stops: const [0, .55, 1],
        ),
        boxShadow: BabyShadows.soft,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(BabyRadii.hero),
        child: CustomPaint(
          painter: DawaWovenPatternPainter(color: p.apricot, opacity: .07),
          child: child,
        ),
      ),
    );
  }
}
