import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads text aloud.
abstract interface class Voice {
  /// Ends when everything was said, or at once if this phone cannot speak
  /// English. A new text or [stop] cuts off the old one.
  Future<void> say(String text);
  Future<void> stop();
}

/// The voice that is built into the phone. It needs no download by the app.
class PhoneVoice implements Voice {
  final _tts = FlutterTts();
  Future<bool>? _ready;
  Completer<void>? _saying;

  Future<bool> _setUp() async {
    try {
      _tts
        ..setCompletionHandler(_done)
        ..setErrorHandler((_) => _done());
      final android =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      // A voice that is on the phone already works offline.
      for (final installed in [if (android) true, false]) {
        for (final language in ['en-GB', 'en-US', 'en-IN']) {
          final found = installed
              ? await _tts.isLanguageInstalled(language)
              : await _tts.isLanguageAvailable(language);
          if (found != true) continue;
          await _tts.setLanguage(language);
          // Half is the normal speed on phones, one is in browsers.
          await _tts.setSpeechRate(kIsWeb ? 1 : .5);
          return true;
        }
      }
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
    return false;
  }

  void _done() {
    final saying = _saying;
    _saying = null;
    saying?.complete();
  }

  @override
  Future<void> say(String text) async {
    _done();
    final mine = _saying = Completer<void>();
    // Some phones never report the end.
    final limit = Duration(milliseconds: 6000 + text.length * 130);
    final ready = await (_ready ??= _setUp()).timeout(
      const Duration(seconds: 5),
      onTimeout: () => false,
    );
    if (_saying != mine) return;
    if (!ready) {
      _ready = null; // perhaps the phone's voice was still starting
      return _done();
    }
    try {
      await _tts.stop();
      if (_saying != mine) return;
      if (await _tts.speak(text) != 1 && _saying == mine) return _done();
    } on PlatformException catch (_) {
      if (_saying == mine) return _done();
    }
    await mine.future.timeout(
      limit,
      onTimeout: () {
        if (_saying == mine) _done();
      },
    );
  }

  @override
  Future<void> stop() async {
    _done();
    if (_ready == null) return;
    try {
      await _tts.stop();
    } on PlatformException catch (_) {}
  }
}
