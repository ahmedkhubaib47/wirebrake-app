import 'package:flutter_tts/flutter_tts.dart';

/// Read-aloud for explanations. Every failure is graceful: if the
/// device has no speech engine, the button simply reports that reading
/// aloud is unavailable and the text stays on screen.
abstract class SpeechService {
  /// Returns true if speech started.
  Future<bool> speak(String text);
  Future<void> stop();
}

class FlutterTtsSpeechService implements SpeechService {
  FlutterTtsSpeechService([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _configured = false;

  @override
  Future<bool> speak(String text) async {
    try {
      if (!_configured) {
        await _tts.setLanguage('en-US');
        await _tts.setSpeechRate(0.45);
        _configured = true;
      }
      final result = await _tts.speak(text);
      return result == 1;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Nothing to stop.
    }
  }
}

/// Speech service that is always unavailable (tests, previews).
class UnavailableSpeechService implements SpeechService {
  const UnavailableSpeechService();

  @override
  Future<bool> speak(String text) async => false;

  @override
  Future<void> stop() async {}
}
