import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'services.dart';

/// The iPhone's speech recognition through our own code (ios/Runner/Listener.swift):
/// it knows the words of the trade and keeps the voice.
class IPhoneDictation implements Dictation {
  static const _channel = MethodChannel('service_visits/listener');

  File? _voice;

  @override
  Future<bool> start({
    required String language,
    required List<String> words,
    required File voice,
    required void Function(String text) onText,
  }) async {
    _voice = voice;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'heard') onText(call.arguments as String);
    });
    try {
      return await _channel.invokeMethod<bool>('start', {
            'language': language,
            'words': words,
            'voice': voice.path,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<({String text, bool voiceKept})> stop() async {
    final heard = await _channel.invokeMapMethod<String, Object?>('stop');
    final text = heard?['text'] as String? ?? '';
    final seconds = heard?['seconds'] as double? ?? 0;
    // A slip of the finger is not worth keeping.
    final worth = text.isNotEmpty || seconds > 2;
    return (text: text, voiceKept: worth && seconds > 0 && (_voice?.existsSync() ?? false));
  }
}

/// Android's speech recognition. It stops by itself in every long pause,
/// so while the person is still talking this starts it again and joins the pieces.
class PhoneDictation implements Dictation {
  final _speech = SpeechToText();

  void Function(String)? _onText;
  String _localeId = '';
  String _done = '';
  String _now = '';
  bool _wanted = false;
  bool _starting = false;
  int _failures = 0;

  @override
  Future<bool> start({
    required String language,
    required List<String> words,
    required File voice,
    required void Function(String text) onText,
  }) async {
    _onText = onText;
    _done = '';
    _now = '';
    _failures = 0;
    try {
      final ready = await _speech.initialize(onStatus: _onStatus, onError: (_) => _failures++);
      if (!ready) return false;
      final locales = await _speech.locales();
      final same = locales.where((l) => l.localeId.toLowerCase().startsWith(language)).toList();
      if (same.isEmpty) return false;
      const near = {
        'es': ['es_US', 'es_MX', 'es_CO', 'es_419'],
        'en': ['en_US'],
      };
      _localeId = (near[language] ?? const [])
          .map((id) => same.where((l) => l.localeId.replaceAll('-', '_') == id).firstOrNull?.localeId)
          .firstWhere((id) => id != null, orElse: () => same.first.localeId)!;
      _wanted = true;
      await _listen();
      return true;
    } on Exception {
      _wanted = false;
      return false;
    }
  }

  @override
  Future<({String text, bool voiceKept})> stop() async {
    _wanted = false;
    if (_speech.isListening) {
      await _speech.stop();
      // The last words arrive a moment after stopping.
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    _close();
    return (text: _done, voiceKept: false);
  }

  Future<void> _listen() async {
    if (_starting) return;
    _starting = true;
    try {
      await _speech.listen(
        onResult: (result) {
          _now = result.recognizedWords;
          _failures = 0;
          _onText?.call(_all);
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(minutes: 5),
          pauseFor: const Duration(seconds: 30),
          localeId: _localeId,
          listenMode: ListenMode.dictation,
          partialResults: true,
          autoPunctuation: true,
        ),
      );
    } finally {
      _starting = false;
    }
  }

  void _onStatus(String status) {
    if (status != SpeechToText.doneStatus || !_wanted) return;
    _close();
    // Nothing but errors: stop trying, what was said is already kept.
    if (_failures > 20) return;
    Timer(const Duration(milliseconds: 150), () {
      if (_wanted && !_speech.isListening) unawaited(_listen());
    });
  }

  String get _all => [_done, _now.trim()].where((part) => part.isNotEmpty).join(' ');

  void _close() {
    _done = _all;
    _now = '';
  }
}
