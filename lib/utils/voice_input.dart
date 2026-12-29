import 'package:speech_to_text/speech_to_text.dart';

/// Speech-to-text dictation helper for the mobile chat composer.
class VoiceInputController {
  VoiceInputController({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _available = false;

  bool get isListening => _speech.isListening;

  Future<bool> initialize() async {
    if (_available) return true;
    try {
      _available = await _speech.initialize(
        onError: (_) {},
        onStatus: (_) {},
      );
    } catch (_) {
      _available = false;
    }
    return _available;
  }

  Future<bool> start(void Function(String text) onResult) async {
    if (!await initialize()) return false;
    try {
      return await _speech.listen(
        onResult: (result) {
          if (result.finalResult) onResult(result.recognizedWords.trim());
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          partialResults: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {
      // Ignore.
    }
  }
}
