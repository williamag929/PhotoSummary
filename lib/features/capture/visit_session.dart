import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../domain/capture.dart';
import '../../domain/trade_words.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';

enum Talking { no, dictating, recording }

/// The visit being captured or reviewed. Every change is on the phone before the screen says so.
class VisitSession extends ChangeNotifier {
  VisitSession(this._services, this._visit);

  final AppServices _services;
  Visit _visit;
  Future<void> _saving = Future.value();
  Timer? _saveSoon;

  Talking _talking = Talking.no;
  String _talkPointId = '';
  String _beforeTalk = '';
  String? _audioId;
  bool _disposed = false;

  Visit get visit => _visit;
  Talking get talking => _talking;
  String get talkingPointId => _talkPointId;
  Point get openPoint => _visit.points.last;

  /// Puts back photos and audios that were kept just before the app was killed.
  Future<void> recover() async {
    final known = {for (final point in _visit.points) ...point.media.map((m) => m.fileName)};
    final lost = await _services.files.withoutRow(_visit.id, known);
    for (final name in lost) {
      final isAudio = p.extension(name) == '.m4a';
      final file = _services.files.fileOf(_visit.id, name);
      _visit = addMedia(
        _visit,
        Media(
          id: p.basenameWithoutExtension(name),
          kind: isAudio ? MediaKind.audio : MediaKind.photo,
          fileName: name,
          takenAt: (await file.lastModified()).toUtc(),
          needsWriting: isAudio,
        ),
      );
    }
    if (lost.isNotEmpty) await _keep();
  }

  Future<void> addPhoto(File shot, {String? toPointId}) async {
    // The point that was open when the photo was taken, even if another opens while it is copied.
    final pointId = toPointId ?? openPoint.id;
    final id = _services.newId();
    final takenAt = _services.now().toUtc();
    final name = await _services.files.keep(visitId: _visit.id, mediaId: id, from: shot);
    final media = Media(id: id, kind: MediaKind.photo, fileName: name, takenAt: takenAt);
    await change((v) => changePoint(v, pointId, (point) => point.copyWith(media: [...point.media, media])));
  }

  /// Starts listening for a point. Falls back to recording when the phone can't write what it hears.
  Future<bool> startTalking({String? pointId}) async {
    if (_talking != Talking.no) return true;
    _talkPointId = pointId ?? openPoint.id;
    _beforeTalk = _point(_talkPointId).text;
    _talking = Talking.dictating;
    notifyListeners();
    final projects = await _services.projects.active();
    _audioId = _services.newId();
    final to = File(p.join(Directory.systemTemp.path, '$_audioId.m4a'));
    final heard = await _services.dictation.start(
      language: _services.settings.dictationLanguage,
      words: wordsToExpect(own: _services.settings.ownWords, projects: projects.map((p) => p.name)),
      voice: to,
      onText: (text) {
        if (_talking == Talking.dictating) _write(text);
      },
    );
    if (heard) return true;

    if (await _services.recorder.start(to)) {
      _talking = Talking.recording;
      notifyListeners();
      return true;
    }
    _talking = Talking.no;
    notifyListeners();
    return false;
  }

  Future<void> stopTalking() async {
    final was = _talking;
    if (was == Talking.no) return;
    if (was == Talking.dictating) {
      final heard = await _services.dictation.stop();
      _write(heard.text);
      _talking = Talking.no;
      await _keep();
      if (heard.voiceKept) await _keepVoice(needsWriting: heard.text.trim().isEmpty);
      return;
    }
    _talking = Talking.no;
    await _services.recorder.stop();
    await _keepVoice(needsWriting: true);
  }

  Future<void> _keepVoice({required bool needsWriting}) async {
    final pointId = _talkPointId;
    final id = _audioId!;
    final recorded = File(p.join(Directory.systemTemp.path, '$id.m4a'));
    final name = await _services.files.keep(visitId: _visit.id, mediaId: id, from: recorded);
    final media = Media(
      id: id,
      kind: MediaKind.audio,
      fileName: name,
      takenAt: _services.now().toUtc(),
      needsWriting: needsWriting,
    );
    await change((v) => changePoint(v, pointId, (point) => point.copyWith(media: [...point.media, media])));
  }

  Future<void> goToNextPoint() async {
    await stopTalking();
    await change((v) => nextPoint(v, _services.newId()));
  }

  Future<void> close({DateTime? at}) async {
    await stopTalking();
    await change((v) => closeVisit(v, at ?? _services.now().toUtc(), estimated: at != null));
  }

  Future<void> change(Visit Function(Visit) how) {
    _visit = how(_visit);
    return _keep();
  }

  Point _point(String id) => _visit.points.firstWhere((point) => point.id == id);

  void _write(String words) {
    final said = words.trim();
    if (said.isEmpty) return;
    final text = _beforeTalk.isEmpty ? said : '$_beforeTalk $said';
    if (text == _point(_talkPointId).text) return;
    _visit = changePoint(
      _visit,
      _talkPointId,
      (point) => point.copyWith(text: text, notedAt: _services.now().toUtc()),
    );
    if (!_disposed) notifyListeners();
    // While somebody talks the text changes several times a second.
    _saveSoon ??= Timer(const Duration(seconds: 2), () {
      _saveSoon = null;
      unawaited(_keep());
    });
  }

  Future<void> _keep() {
    _saveSoon?.cancel();
    _saveSoon = null;
    final now = _visit;
    // One after another, so an older state never lands on top of a newer one.
    final done = _saving.then((_) => _services.visits.save(now));
    _saving = done.catchError((_) {});
    if (!_disposed) notifyListeners();
    return done;
  }

  @override
  void dispose() {
    _disposed = true;
    if (_saveSoon != null) unawaited(_keep());
    super.dispose();
  }
}
