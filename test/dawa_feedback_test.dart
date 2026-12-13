import 'package:dawa_mom/features/feedback/dawa_feedback.dart';
import 'package:dawa_mom/features/preferences/dawa_user_preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final played = <(DawaHaptic, String?)>[];

  void usePrefs({bool sound = false, bool haptics = true}) {
    DawaFeedback.debugPreferences = () async => DawaUserPreferences(
          soundEffectsEnabled: sound,
          hapticFeedbackEnabled: haptics,
        );
  }

  setUp(() {
    played.clear();
    DawaFeedback.reset();
    DawaFeedback.debugSink = (h, s) => played.add((h, s));
  });

  tearDown(() {
    DawaFeedback.debugSink = null;
    DawaFeedback.debugPreferences = null;
  });

  test('sound is on by default for a new install, and can be turned off', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await DawaUserPreferencesRepository().load();
    expect(prefs.soundEffectsEnabled, isTrue);
    expect(prefs.hapticFeedbackEnabled, isTrue);
    expect(const DawaUserPreferences().soundEffectsEnabled, isTrue);
  });

  test('each kind maps to its haptic, and only big moments have a sound', () {
    expect(dawaHapticFor(DawaFeedbackKind.tap), DawaHaptic.light);
    expect(dawaHapticFor(DawaFeedbackKind.select), DawaHaptic.selection);
    expect(dawaHapticFor(DawaFeedbackKind.success), DawaHaptic.medium);
    expect(dawaHapticFor(DawaFeedbackKind.milestone), DawaHaptic.medium);
    expect(dawaHapticFor(DawaFeedbackKind.warn), DawaHaptic.light);
    expect(dawaHapticFor(DawaFeedbackKind.error), DawaHaptic.heavy);
    expect(dawaSoundFor(DawaFeedbackKind.tap), isNull);
    expect(dawaSoundFor(DawaFeedbackKind.select), isNull);
    expect(dawaSoundFor(DawaFeedbackKind.warn), isNull);
    expect(dawaSoundFor(DawaFeedbackKind.success), isNotNull);
    expect(dawaSoundFor(DawaFeedbackKind.milestone), isNotNull);
  });

  test('with sound off, a success plays the haptic only', () async {
    usePrefs();
    await DawaFeedback.success();
    expect(played, [(DawaHaptic.medium, null)]);
  });

  test('with sound on, a milestone plays its bundled sound', () async {
    usePrefs(sound: true);
    await DawaFeedback.milestone();
    expect(played.single.$1, DawaHaptic.medium);
    expect(played.single.$2, endsWith('.mp3'));
  });

  test('haptics off and sound off plays nothing', () async {
    usePrefs(haptics: false);
    await DawaFeedback.success();
    expect(played, isEmpty);
  });

  test('rapid repeats are throttled', () async {
    usePrefs();
    await DawaFeedback.tap();
    await DawaFeedback.tap();
    await DawaFeedback.tap();
    expect(played, hasLength(1));
  });
}
