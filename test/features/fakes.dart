import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:service_visits/data/media_files.dart';
import 'package:service_visits/data/project_store.dart';
import 'package:service_visits/data/visit_store.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:service_visits/services/services.dart';
import 'package:service_visits/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/fixtures.dart';

class FakeVisits implements VisitStore {
  final saved = <String, Visit>{};
  final reports = <Report>[];
  int saves = 0;

  @override
  Future<void> save(Visit visit) async {
    saves++;
    saved[visit.id] = visit;
  }

  @override
  Future<Visit?> byId(String id) async => saved[id];

  @override
  Future<Visit?> open() async => saved.values.where((v) => v.status == VisitStatus.capturing).firstOrNull;

  @override
  Future<List<Visit>> onDay(String localDay) async =>
      saved.values.where((v) => v.localDay == localDay).toList();

  @override
  Future<List<Visit>> approvedOn({required String projectId, required String localDay}) async => saved.values
      .where(
        (v) => v.projectId == projectId && v.localDay == localDay && reports.any((r) => r.visitId == v.id),
      )
      .toList();

  @override
  Future<void> addReport(Report report) async => reports.add(report);

  @override
  Future<void> markEmailed(String reportId, DateTime at) async {
    final i = reports.indexWhere((r) => r.id == reportId);
    final r = reports[i];
    reports[i] = Report(
      id: r.id,
      visitId: r.visitId,
      revision: r.revision,
      number: r.number,
      fileName: r.fileName,
      approvedAt: r.approvedAt,
      inEnglish: r.inEnglish,
      emailedAt: at,
    );
  }

  @override
  Future<List<Report>> reportsOf(String visitId) async =>
      reports.where((r) => r.visitId == visitId).toList()..sort((a, b) => b.revision - a.revision);

  @override
  Future<List<VisitReport>> waitingToSend() async => [
    for (final visit in saved.values)
      if ((await reportsOf(visit.id)).firstOrNull case final report? when report.emailedAt == null)
        (visit: visit, report: report),
  ];
}

class FakeProjects implements ProjectStore {
  FakeProjects([List<Project> projects = const [varick]]) : all = {for (final p in projects) p.id: p};

  final Map<String, Project> all;

  @override
  Future<List<Project>> active() async => all.values.where((p) => p.archivedAt == null).toList();

  @override
  Future<Project?> byId(String id) async => all[id];

  @override
  Future<void> save(Project project) async => all[project.id] = project;
}

class FakeLocator implements Locator {
  FakeLocator(this.fix);

  final Fix? fix;

  @override
  Future<Fix?> current() async => fix;
}

class FakeDictation implements Dictation {
  bool works = true;
  bool keepsVoice = false;
  List<String> expected = const [];
  void Function(String)? onText;
  String _said = '';

  void say(String everythingSoFar) => onText?.call(_said = everythingSoFar);

  @override
  Future<bool> start({
    required String language,
    required List<String> words,
    required File voice,
    required void Function(String) onText,
  }) async {
    _said = '';
    expected = words;
    if (keepsVoice) voice.writeAsBytesSync([4, 5]);
    this.onText = onText;
    return works;
  }

  @override
  Future<({String text, bool voiceKept})> stop() async => (text: _said, voiceKept: keepsVoice);
}

class FakeRecorder implements VoiceRecorder {
  bool works = true;
  File? _to;

  @override
  Future<bool> start(File to) async {
    if (works) _to = to;
    return works;
  }

  @override
  Future<void> stop() async => _to!.writeAsBytesSync([1, 2, 3]);
}

class FakeCamera implements PhotoCamera {
  FakeCamera(this.folder);

  final Directory folder;
  bool works = true;
  int shots = 0;

  @override
  Future<bool> open() async => works;

  @override
  Widget preview() => const SizedBox.expand();

  @override
  Future<File> take() async => File('${folder.path}/shot${shots++}.jpg')..writeAsBytesSync([9, 9]);

  @override
  Future<void> close() async {}
}

class FakeMail implements MailComposer {
  bool works = true;
  final written = <({String to, String subject, String body, File attachment})>[];
  final shared = <File>[];

  @override
  Future<bool> open({
    required String to,
    required String subject,
    required String body,
    required File attachment,
  }) async {
    if (works) written.add((to: to, subject: subject, body: body, attachment: attachment));
    return works;
  }

  @override
  Future<void> share({required File file, required String subject}) async => shared.add(file);
}

class FakeTranslator implements Translator {
  bool works = true;
  final asked = <List<String>>[];

  @override
  Future<bool> available() async => true;

  @override
  Future<List<String>> toEnglish(List<String> texts) async {
    asked.add(texts);
    if (!works) throw Exception('no signal');
    return [for (final text in texts) 'EN $text'];
  }
}

class FakePhone {
  FakePhone._(this.folder, this.settings, this.locator, this.projects)
    : camera = FakeCamera(folder),
      files = MediaFiles(Directory('${folder.path}/app'));

  static Future<FakePhone> create({Fix? fix, FakeProjects? projects}) async {
    SharedPreferences.setMockInitialValues({'personName': 'Luis', 'reportEmail': 'reports@example.com'});
    return FakePhone._(
      Directory.systemTemp.createTempSync('phone'),
      Settings(await SharedPreferences.getInstance()),
      FakeLocator(fix),
      projects ?? FakeProjects(),
    );
  }

  final Directory folder;
  final Settings settings;
  final FakeLocator locator;
  final FakeProjects projects;
  final MediaFiles files;
  final FakeCamera camera;
  final visits = FakeVisits();
  final dictation = FakeDictation();
  final recorder = FakeRecorder();
  final mail = FakeMail();
  final translator = FakeTranslator();
  DateTime time = start;
  int _ids = 0;

  late final services = AppServices(
    projects: projects,
    visits: visits,
    files: files,
    settings: settings,
    locator: locator,
    dictation: dictation,
    recorder: recorder,
    camera: camera,
    mail: mail,
    translator: translator,
    newId: () => 'id${_ids++}',
    now: () => time,
    random: Random(1),
  );
}
