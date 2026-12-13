import 'package:go_router/go_router.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_interactions.dart';
import '/design_system/dawa_page_scaffold.dart';
import '/features/confidential_followup/data/confidential_followup_repository.dart';
import '/localization/dawa_localized_material.dart';

/// The mother's own, optional answer about her HIV status.
///
/// Reached only from a neutral "Private health details" row in Profile, and
/// only when the feature is on. Never prompted. She can change or remove the
/// answer at any time. This is the one screen that names the condition, and
/// only after she chose to open it.
class PrivateHealthDetailsPage extends StatefulWidget {
  const PrivateHealthDetailsPage({super.key, this.repository});

  static const routeName = 'PrivateHealthDetails';
  static const routePath = '/private-health-details';

  final ConfidentialFollowupRepository? repository;

  @override
  State<PrivateHealthDetailsPage> createState() =>
      _PrivateHealthDetailsPageState();
}

class _PrivateHealthDetailsPageState extends State<PrivateHealthDetailsPage> {
  late final ConfidentialFollowupRepository _repository =
      widget.repository ?? ConfidentialFollowupRepository();
  bool _loading = true;
  bool _available = false;
  bool _saving = false;
  String? _saved;
  String? _choice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final available = await _repository.enabled();
      final state = available ? await _repository.load() : null;
      if (!mounted) return;
      setState(() {
        _available = available;
        _saved = state?.selfStatus;
        _choice = _saved;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'This could not be loaded. Please try again.';
      });
    }
  }

  Future<void> _save() async {
    if (_saving || _choice == null || _choice == _saved) return;
    setState(() => _saving = true);
    try {
      await _repository.saveSelfStatus(_choice!);
      if (!mounted) return;
      setState(() {
        _saved = _choice;
        _saving = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved privately.')));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This could not be saved. Please try again.';
      });
    }
  }

  Future<void> _remove() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _repository.removeSelfStatus();
      if (!mounted) return;
      setState(() {
        _saved = null;
        _choice = null;
        _saving = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Removed.')));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This could not be removed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => DawaPageScaffold(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DawaAppHeader(title: 'Private health details', onBack: context.pop),
            const SizedBox(height: DawaSpacing.sm),
            if (_loading)
              const DawaLoadingSkeleton(lines: 3, label: 'Loading')
            else if (!_available)
              DawaErrorState(
                title: 'Not available',
                message: _error ?? 'This section is not available yet.',
                onRetry: _load,
              )
            else
              _form(context),
          ],
        ),
      );

  Widget _form(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DawaCard(
            color: DawaColors.softBlue,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DawaIconBadge(
                  icon: Icons.lock_outline_rounded,
                  color: DawaColors.primary,
                ),
                const SizedBox(width: DawaSpacing.sm),
                Expanded(
                  child: Text(
                    'Only add this if you are comfortable. It is optional, '
                    'only you and your clinic can see it, and you can remove '
                    'it at any time. The app never shows it on your Home '
                    'screen or in notifications.',
                    style: context.dawaBody,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DawaSpacing.md),
          Text('HIV status', style: context.dawaSectionTitle),
          const SizedBox(height: DawaSpacing.xs),
          RadioGroup<String>(
            groupValue: _choice,
            onChanged: (v) => setState(() => _choice = v),
            // Own Material so the options keep their tap ripple on the
            // page's coloured background.
            child: const Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  RadioListTile<String>(
                    key: ValueKey('private-health-positive'),
                    value: 'positive',
                    title: Text('I am living with HIV'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<String>(
                    key: ValueKey('private-health-negative'),
                    value: 'negative',
                    title: Text('I am HIV-negative'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: DawaSpacing.xs),
              child: Text(_error!,
                  style:
                      context.dawaCaption.copyWith(color: DawaColors.danger)),
            ),
          const SizedBox(height: DawaSpacing.sm),
          FilledButton(
            key: const ValueKey('private-health-save'),
            onPressed:
                _choice == null || _choice == _saved || _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
          // A quiet, private confirmation: no celebration, no status named.
          AnimatedSwitcher(
            duration: DawaMotion.resolve(context, DawaMotion.standard),
            child: _saved != null && _choice == _saved && !_saving
                ? Padding(
                    key: const ValueKey('private-health-saved'),
                    padding: const EdgeInsets.only(top: DawaSpacing.xs),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            size: 16, color: DawaColors.greenDark),
                        const SizedBox(width: 6),
                        Text('Saved privately',
                            style: context.dawaCaption.copyWith(
                                color: DawaColors.greenDark,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  )
                : const SizedBox(key: ValueKey('private-health-unsaved')),
          ),
          if (_saved != null)
            TextButton(
              key: const ValueKey('private-health-remove'),
              onPressed: _saving ? null : _remove,
              child: const Text('Remove my answer'),
            ),
        ],
      );
}
