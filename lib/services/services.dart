import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../data/media_files.dart';
import '../data/project_store.dart';
import '../data/visit_store.dart';
import 'settings.dart';

typedef Fix = ({double latitude, double longitude, double accuracyMeters});

abstract class Locator {
  /// Where the phone is, or null when it can't say or may not.
  Future<Fix?> current();
}

abstract class Dictation {
  /// False when this phone can't turn speech into text now. [onText] gets everything said so far.
  /// [words] are the ones to expect, and [voice] is where to keep the voice if this phone can.
  Future<bool> start({
    required String language,
    required List<String> words,
    required File voice,
    required void Function(String text) onText,
  });

  /// Everything that was said, and whether the voice was kept.
  Future<({String text, bool voiceKept})> stop();
}

abstract class VoiceRecorder {
  Future<bool> start(File to);
  Future<void> stop();
}

abstract class PhotoCamera {
  Future<bool> open();
  Widget preview();
  Future<File> take();
  Future<void> close();
}

abstract class Translator {
  /// Whether this phone can translate at all.
  Future<bool> available();

  /// From Spanish, in the same order. Throws when it could not be done.
  Future<List<String>> toEnglish(List<String> texts);
}

abstract class MailComposer {
  /// False when the phone has no mail account to write from.
  Future<bool> open({
    required String to,
    required String subject,
    required String body,
    required File attachment,
  });

  Future<void> share({required File file, required String subject});
}

/// What the screens need from the phone. Tests replace the parts that need a real one.
class AppServices {
  AppServices({
    required this.projects,
    required this.visits,
    required this.files,
    required this.settings,
    required this.locator,
    required this.dictation,
    required this.recorder,
    required this.camera,
    required this.mail,
    required this.translator,
    required this.newId,
    DateTime Function()? now,
    Random? random,
  }) : now = now ?? DateTime.now,
       random = random ?? Random.secure();

  final ProjectStore projects;
  final VisitStore visits;
  final MediaFiles files;
  final Settings settings;
  final Locator locator;
  final Dictation dictation;
  final VoiceRecorder recorder;
  final PhotoCamera camera;
  final MailComposer mail;
  final Translator translator;
  final String Function() newId;
  final DateTime Function() now;
  final Random random;
}
