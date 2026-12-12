import 'dart:async';

import '/design_system/dawa_interactions.dart';
import '/features/feedback/dawa_feedback.dart';
import 'baby_celebration.dart';
import 'baby_theme.dart';
import '/localization/dawa_localized_material.dart';
import 'package:flutter/services.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_page_scaffold.dart';
import '/features/child_health/data/child_health_repository.dart';
import '/features/child_health/domain/child_records.dart';
import 'baby_dates.dart';

/// Opens the birth-details sheet. Returns the saved child id, or null.
Future<String?> showDawaRecordBirthSheet(
  BuildContext context, {
  ChildHealthRepository? repository,
  ChildProfile? editing,
}) async {
  String? savedName;
  final id = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (_) => DawaRecordBirthSheet(
      repository: repository,
      editing: editing,
      onSaved: (name) => savedName = name,
    ),
  );
  if (id != null && editing == null && savedName != null && context.mounted) {
    await showBabyCelebration(context, childId: id, name: savedName!);
  }
  return id;
}

class DawaRecordBirthSheet extends StatefulWidget {
  const DawaRecordBirthSheet({super.key, this.repository, this.editing, this.onSaved});

  final ChildHealthRepository? repository;
  final ChildProfile? editing;

  /// Called with the child's name once the save is confirmed.
  final ValueChanged<String>? onSaved;

  @override
  State<DawaRecordBirthSheet> createState() => _DawaRecordBirthSheetState();
}

class _DawaRecordBirthSheetState extends State<DawaRecordBirthSheet> {
  late final TextEditingController _name;
  late final TextEditingController _weight;
  late final TextEditingController _length;
  late final TextEditingController _place;
  ChildSex? _sex;
  DateTime? _dateOfBirth;
  bool _saving = false;
  bool _done = false;
  String? _error;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final child = widget.editing;
    _name = TextEditingController(text: child?.name ?? '');
    _weight = TextEditingController(text: _format(child?.birthWeightKg));
    _length = TextEditingController(text: _format(child?.birthLengthCm));
    _place = TextEditingController(text: child?.placeOfBirth ?? '');
    _sex = child?.sex;
    _dateOfBirth = child?.dateOfBirth;
  }

  @override
  void dispose() {
    _name.dispose();
    _weight.dispose();
    _length.dispose();
    _place.dispose();
    super.dispose();
  }

  static String _format(double? value) {
    if (value == null) return '';
    final text = value.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static double? _parse(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? today,
      firstDate: DateTime(today.year - 5, today.month, today.day + 1),
      lastDate: today,
      helpText: context.tr('Date of birth'),
      cancelText: context.tr('Cancel'),
      confirmText: context.tr('Save'),
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final details = ChildBirthDetails(
      name: _name.text,
      sex: _sex,
      dateOfBirth: _dateOfBirth,
      birthWeightKg: _parse(_weight.text),
      birthLengthCm: _length.text.trim().isEmpty ? null : _parse(_length.text),
      placeOfBirth: _place.text,
    );
    final problem = details.validate(DateTime.now());
    if (_length.text.trim().isNotEmpty && details.birthLengthCm == null) {
      setState(() => _error = 'Birth length must be a number in cm.');
      return;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = widget.repository ?? ChildHealthRepository();
      final id = _editing
          ? (await repository.updateBirth(widget.editing!.id, details)
              .then((_) => widget.editing!.id))
          : await repository.recordBirth(details);
      if (!mounted) return;
      widget.onSaved?.call(details.name.trim());
      unawaited(DawaFeedback.success());
      // The button becomes a check for a moment before the sheet slides away.
      setState(() => _done = true);
      await Future<void>.delayed(
          DawaMotion.resolve(context, const Duration(milliseconds: 650)));
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } on ChildHealthException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error =
            'Your baby’s details could not be saved. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DawaBottomSheetFrame(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: SingleChildScrollView(
            child: Column(
              key: const ValueKey('record-birth-sheet'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    DawaIconBadge(
                      icon: Icons.child_care_rounded,
                      color: DawaColors.orange,
                      background: DawaColors.softOrange,
                    ),
                    const SizedBox(width: DawaSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              _editing ? 'Birth details' : 'Your baby has arrived',
                              style: context.dawaTitle,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _editing
                                ? 'Correct the details you entered.'
                                : 'Add a few details to start the vaccination card and growth chart.',
                            style: context.dawaCaption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DawaSpacing.lg),
                DawaFormField(
                  key: const ValueKey('birth-name'),
                  label: 'Baby’s name',
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  prefixIcon: Icons.badge_outlined,
                ),
                const SizedBox(height: DawaSpacing.md),
                Text('Sex', style: context.dawaCaption),
                const SizedBox(height: DawaSpacing.xxs),
                DawaSegmentedControl(
                  keyPrefix: 'birth-sex',
                  selectedIndex: switch (_sex) {
                    ChildSex.female => 0,
                    ChildSex.male => 1,
                    null => -1,
                  },
                  onSelected: (index) => setState(
                    () => _sex = index == 0 ? ChildSex.female : ChildSex.male,
                  ),
                  items: const [
                    DawaSegmentedItem(label: 'Girl', id: 'female'),
                    DawaSegmentedItem(label: 'Boy', id: 'male'),
                  ],
                ),
                const SizedBox(height: DawaSpacing.md),
                DawaCard(
                  padding: EdgeInsets.zero,
                  radius: DawaRadii.small,
                  child: DawaActionRow(
                    key: const ValueKey('birth-date'),
                    icon: Icons.cake_outlined,
                    color: DawaColors.orange,
                    title: 'Date of birth',
                    subtitle: _dateOfBirth == null
                        ? 'Choose a date'
                        : localizations.babyDate(_dateOfBirth!),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(height: DawaSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('birth-weight'),
                        controller: _weight,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        decoration: InputDecoration(
                          labelText: context.tr('Birth weight'),
                          suffixText: 'kg',
                        ),
                      ),
                    ),
                    const SizedBox(width: DawaSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('birth-length'),
                        controller: _length,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        decoration: InputDecoration(
                          labelText: context.tr('Length (optional)'),
                          suffixText: 'cm',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DawaSpacing.md),
                DawaFormField(
                  label: 'Place of birth (optional)',
                  controller: _place,
                  prefixIcon: Icons.local_hospital_outlined,
                  textInputAction: TextInputAction.done,
                ),
                if (_error != null) ...[
                  const SizedBox(height: DawaSpacing.md),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: context.dawaCaption.copyWith(
                        color: DawaColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: DawaSpacing.lg),
                AnimatedSwitcher(
                  duration: DawaMotion.resolve(context, DawaMotion.standard),
                  child: _done
                      ? Container(
                          key: const ValueKey('birth-saved-check'),
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BabyPalette.current.leafSoft,
                            borderRadius: BorderRadius.circular(DawaRadii.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const DrawnCheck(size: 28),
                              const SizedBox(width: DawaSpacing.xs),
                              Text(
                                _editing ? 'Saved' : 'Baby mode is ready',
                                style: context.dawaSectionTitle.copyWith(color: BabyPalette.current.leaf),
                              ),
                            ],
                          ),
                        )
                      : DawaPrimaryButton(
                          key: const ValueKey('birth-save'),
                          label: _editing ? 'Save changes' : 'Start baby mode',
                          icon: Icons.check_rounded,
                          busy: _saving,
                          onPressed: _saving ? null : _save,
                        ),
                ),
                const SizedBox(height: DawaSpacing.xs),
                Text(
                  'Your clinic records vaccines and growth. You can always see them here.',
                  textAlign: TextAlign.center,
                  style: context.dawaCaption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
