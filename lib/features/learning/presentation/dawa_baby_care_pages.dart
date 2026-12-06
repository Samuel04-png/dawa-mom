import '/localization/dawa_localized_material.dart';
import 'package:go_router/go_router.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_page_scaffold.dart';
import '/features/learning/domain/dawa_baby_care_guides.dart';

/// A short list of baby-care guides, used on the Baby tab and in Learn.
class DawaBabyCareGuideList extends StatelessWidget {
  const DawaBabyCareGuideList({super.key, this.guides = DawaBabyCareGuides.all});

  final List<DawaBabyCareGuide> guides;

  @override
  Widget build(BuildContext context) => DawaCard(
        key: const ValueKey('baby-care-guides'),
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < guides.length; i++) ...[
              if (i > 0) Divider(height: 1, color: DawaColors.line),
              DawaActionRow(
                key: ValueKey('baby-care-${guides[i].id}'),
                icon: guides[i].icon,
                color: guides[i].id == 'danger-signs'
                    ? DawaColors.danger
                    : DawaColors.orange,
                title: guides[i].title,
                subtitle: '${guides[i].summary} · ${guides[i].minutes} min read',
                onTap: () => context.push(guides[i].route),
              ),
            ],
          ],
        ),
      );
}

/// One baby-care guide: short, plain sections and a clear "go to the clinic"
/// panel. Original copy based on WHO/UNICEF IMCI key family practices,
/// pending clinical review.
class DawaBabyCareGuidePage extends StatelessWidget {
  const DawaBabyCareGuidePage({super.key, required this.guideId});

  static const routeName = 'BabyCareGuide';
  static const routePath = '/learn/baby-care/:guideId';

  final String guideId;

  @override
  Widget build(BuildContext context) {
    final guide = DawaBabyCareGuides.byId(guideId);
    if (guide == null) {
      return DawaPageScaffold(
        child: Column(children: [
          DawaAppHeader(title: 'Baby care', onBack: () => context.pop()),
          const DawaEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Guide not found',
            message: 'Go back and choose a guide from the list.',
          ),
        ]),
      );
    }
    final others = DawaBabyCareGuides.all.where((g) => g.id != guide.id).toList();
    return DawaPageScaffold(
      maxWidth: 760,
      child: Column(
        key: ValueKey('baby-care-page-${guide.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DawaAppHeader(
            title: 'Baby care',
            onBack: () => context.canPop() ? context.pop() : context.go('/learn'),
          ),
          const SizedBox(height: DawaSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(guide.title,
                          style: context.dawaDisplay.copyWith(fontSize: 26)),
                    ),
                    const SizedBox(height: DawaSpacing.xs),
                    Text('${guide.minutes} min read', style: context.dawaCaption),
                  ],
                ),
              ),
              const SizedBox(width: DawaSpacing.sm),
              ExcludeSemantics(
                child: Image.asset(
                  guide.artwork,
                  width: 96,
                  height: 112,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => DawaIconBadge(
                    icon: guide.icon,
                    color: DawaColors.orange,
                    size: 56,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DawaSpacing.md),
          Text(guide.introduction, style: context.dawaBody.copyWith(fontSize: 16, height: 1.55)),
          for (final section in guide.sections) ...[
            const SizedBox(height: DawaSpacing.xl),
            Semantics(
              header: true,
              child: Text(section.heading, style: context.dawaTitle.copyWith(fontSize: 18)),
            ),
            const SizedBox(height: DawaSpacing.sm),
            for (final point in section.points) _Point(text: point, warning: section.warning),
          ],
          const SizedBox(height: DawaSpacing.xl),
          _ClinicPanel(guide: guide),
          const SizedBox(height: DawaSpacing.lg),
          Text(
            'Written from WHO and UNICEF family health practices. Every baby is different: ask your health worker about yours.',
            style: context.dawaCaption,
          ),
          const SizedBox(height: DawaSpacing.xl),
          Text('More baby-care guides', style: context.dawaSectionTitle),
          const SizedBox(height: DawaSpacing.sm),
          DawaBabyCareGuideList(guides: others),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.text, this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: DawaSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: warning
                  ? Icon(Icons.error_outline_rounded, size: 18, color: DawaColors.danger)
                  : Icon(Icons.check_rounded, size: 18, color: DawaColors.greenDark),
            ),
            const SizedBox(width: DawaSpacing.xs),
            Expanded(
              child: Text(text, style: context.dawaBody.copyWith(fontSize: 15, height: 1.5)),
            ),
          ],
        ),
      );
}

class _ClinicPanel extends StatelessWidget {
  const _ClinicPanel({required this.guide});

  final DawaBabyCareGuide guide;

  @override
  Widget build(BuildContext context) => DawaCard(
        key: const ValueKey('baby-care-clinic-panel'),
        color: DawaColors.dangerSurface,
        borderColor: DawaColors.danger.withValues(alpha: .35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_hospital_outlined, color: DawaColors.danger),
                const SizedBox(width: DawaSpacing.xs),
                Expanded(
                  child: Text(
                    guide.id == 'danger-signs'
                        ? 'Go to the clinic today'
                        : 'Go to the clinic today if',
                    style: context.dawaSectionTitle.copyWith(color: DawaColors.danger),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DawaSpacing.sm),
            for (final sign in guide.goToClinic)
              Padding(
                padding: const EdgeInsets.only(bottom: DawaSpacing.xs),
                child: Text(sign, style: context.dawaBody.copyWith(fontSize: 15, height: 1.5)),
              ),
            const SizedBox(height: DawaSpacing.xs),
            Wrap(
              spacing: DawaSpacing.xs,
              runSpacing: DawaSpacing.xs,
              children: [
                DawaCompactButton(
                  label: 'Find care',
                  icon: Icons.health_and_safety_outlined,
                  filled: true,
                  onPressed: () => context.go('/care'),
                ),
                if (guide.id != 'danger-signs')
                  DawaCompactButton(
                    label: 'All danger signs',
                    icon: Icons.local_hospital_outlined,
                    onPressed: () => context.push('/learn/baby-care/danger-signs'),
                  ),
              ],
            ),
          ],
        ),
      );
}
