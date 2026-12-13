import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '/features/preferences/dawa_user_preferences_repository.dart';

/// What just happened, in the language of feel rather than of a widget.
enum DawaFeedbackKind {
  /// A button, tab or toggle. Haptic only, never a sound.
  tap,

  /// A calendar day, chip, checkbox or child chosen. Haptic only.
  select,

  /// A confirmed save or booking.
  success,

  /// A moment worth marking: baby mode started, a vaccine group finished,
  /// a child back in the expected growth range.
  milestone,

  /// A validation hint the person can fix.
  warn,

  /// A failed save or a destructive confirm.
  error,
}

/// The haptic each kind plays. Public so tests can read the mapping.
enum DawaHaptic { light, selection, medium, heavy }

DawaHaptic dawaHapticFor(DawaFeedbackKind kind) => switch (kind) {
      DawaFeedbackKind.tap || DawaFeedbackKind.warn => DawaHaptic.light,
      DawaFeedbackKind.select => DawaHaptic.selection,
      DawaFeedbackKind.success || DawaFeedbackKind.milestone => DawaHaptic.medium,
      DawaFeedbackKind.error => DawaHaptic.heavy,
    };

/// The bundled sound for a kind, or null when the kind is always silent.
/// Sounds are used sparingly: never for taps, selection or hints.
String? dawaSoundFor(DawaFeedbackKind kind) => switch (kind) {
      DawaFeedbackKind.success => 'assets/audios/sounds/notification_03.mp3',
      DawaFeedbackKind.milestone => 'assets/audios/sounds/notification_05.mp3',
      DawaFeedbackKind.error => 'assets/audios/sounds/error_notification.mp3',
      _ => null,
    };

/// One entry point for haptics and sound across DawaMom.
///
/// Haptics follow the "Haptic feedback" preference (on by default) and sound
/// follows "Sound effects" (off by default). Neither ever blocks the action:
/// web and some phones have no haptics, and audio may be refused.
abstract final class DawaFeedback {
  static DateTime? _lastHaptic;
  static DateTime? _lastSound;
  static const _hapticGap = Duration(milliseconds: 120);
  static const _soundGap = Duration(milliseconds: 600);

  static AudioPlayer? _player;

  /// Tests replace this to record what would have played.
  @visibleForTesting
  static void Function(DawaHaptic haptic, String? sound)? debugSink;

  /// Test hook so preferences need not touch storage.
  @visibleForTesting
  static Future<DawaUserPreferences> Function()? debugPreferences;

  static Future<void> tap() => play(DawaFeedbackKind.tap);
  static Future<void> select() => play(DawaFeedbackKind.select);
  static Future<void> success() => play(DawaFeedbackKind.success);
  static Future<void> milestone() => play(DawaFeedbackKind.milestone);
  static Future<void> warn() => play(DawaFeedbackKind.warn);
  static Future<void> error() => play(DawaFeedbackKind.error);

  static Future<void> play(DawaFeedbackKind kind) async {
    final prefs = await (debugPreferences ?? () => DawaUserPreferencesRepository().load())();
    final haptic = dawaHapticFor(kind);
    final sound = prefs.soundEffectsEnabled ? dawaSoundFor(kind) : null;
    final now = DateTime.now();
    final hapticAllowed = prefs.hapticFeedbackEnabled &&
        (_lastHaptic == null || now.difference(_lastHaptic!) >= _hapticGap);
    final soundAllowed =
        sound != null && (_lastSound == null || now.difference(_lastSound!) >= _soundGap);
    if (hapticAllowed) _lastHaptic = now;
    if (soundAllowed) _lastSound = now;

    final sink = debugSink;
    if (sink != null) {
      if (hapticAllowed || soundAllowed) {
        sink(haptic, soundAllowed ? sound : null);
      }
      return;
    }
    if (hapticAllowed) unawaited(_haptic(haptic, milestone: kind == DawaFeedbackKind.milestone));
    if (soundAllowed) unawaited(_sound(sound));
  }

  /// Clears throttling between tests.
  @visibleForTesting
  static void reset() {
    _lastHaptic = null;
    _lastSound = null;
  }

  static Future<void> _haptic(DawaHaptic haptic, {bool milestone = false}) async {
    try {
      switch (haptic) {
        case DawaHaptic.light:
          await HapticFeedback.lightImpact();
        case DawaHaptic.selection:
          await HapticFeedback.selectionClick();
        case DawaHaptic.medium:
          await HapticFeedback.mediumImpact();
          if (milestone) {
            await Future<void>.delayed(const Duration(milliseconds: 120));
            await HapticFeedback.lightImpact();
          }
        case DawaHaptic.heavy:
          await HapticFeedback.heavyImpact();
      }
    } catch (_) {
      // No haptics on this platform; the visual state already confirms it.
    }
  }

  static Future<void> _sound(String asset) async {
    try {
      final player = _player ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      await player.stop();
      await player.play(AssetSource(asset), volume: .6);
    } catch (_) {
      // Audio is optional and never affects the action.
    }
  }
}
