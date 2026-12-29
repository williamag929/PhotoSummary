import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/data/app_database.dart';
import 'package:service_visits/data/project_store.dart';
import 'package:service_visits/data/visit_store.dart';
import 'package:service_visits/domain/capture.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../domain/fixtures.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late ProjectStore projects;
  late VisitStore visits;

  setUp(() async {
    db = await openAppDatabase(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    projects = ProjectStore(db);
    visits = VisitStore(db);
    await projects.save(varick);
  });
  tearDown(() => db.close());

  Visit named(String id, {VisitStatus status = VisitStatus.review, DateTime? at, String? project = 'p1'}) =>
      Visit(
        id: id,
        code: 'P$id',
        projectId: project,
        startedAt: at ?? start,
        utcOffsetMinutes: -300,
        status: status,
        points: [Point(id: '$id-a')],
      );

  Report report(String visitId, int revision, {DateTime? emailedAt}) => Report(
    id: '$visitId-$revision',
    visitId: visitId,
    revision: revision,
    number: 1,
    fileName: '$visitId-$revision.pdf',
    approvedAt: start.add(Duration(minutes: revision)),
    emailedAt: emailedAt,
  );

  test('a full visit comes back as it was, in order', () async {
    var v = visit();
    for (var i = 0; i < 11; i++) {
      if (i == 4) v = nextPoint(addNote(v, 'Peñón: 18"', start), 'z-second');
      if (i == 8) v = nextPoint(v, 'b-third');
      v = addMedia(v, photo('photo-${20 - i}', minute: i));
    }
    v = addMedia(v, audio('voice'));
    v = closeVisit(v, start.add(const Duration(minutes: 35)), estimated: true);
    await visits.save(v);

    final back = (await visits.byId('v1'))!;
    expect(back.points.map((p) => p.id), v.points.map((p) => p.id));
    expect(
      back.points.map((p) => p.media.map((m) => m.fileName)),
      v.points.map((p) => p.media.map((m) => m.fileName)),
    );
    expect(back.points.first.text, 'Peñón: 18"');
    expect(back.points.first.notedAt, start);
    expect(back.points.last.media.last.needsWriting, isTrue);
    expect(back.startedAt, v.startedAt);
    expect(back.endedAt, v.endedAt);
    expect(back.endEstimated, isTrue);
    expect(back.status, VisitStatus.review);
  });

  test('saving again replaces and does not repeat', () async {
    await visits.save(addMedia(visit(), photo('1')));
    await visits.save(addMedia(addMedia(visit(), photo('1')), photo('2')));
    expect((await visits.byId('v1'))!.points.single.media.length, 2);
    expect(await visits.onDay('2026-12-29'), hasLength(1));
  });

  test('a save that fails leaves what was there', () async {
    await visits.save(addMedia(visit(), photo('1')));
    final repeated = visit(
      points: [
        Point(id: 'a', media: [photo('2'), photo('2')]),
      ],
    );
    await expectLater(visits.save(repeated), throwsA(isA<DatabaseException>()));
    expect((await visits.byId('v1'))!.points.single.media.single.id, '1');
  });

  test('only one visit can be open', () async {
    expect(await visits.open(), isNull);
    await visits.save(named('1', status: VisitStatus.capturing));
    expect((await visits.open())!.id, '1');
    await expectLater(
      visits.save(named('2', status: VisitStatus.capturing)),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('a visit without a project can be saved', () async {
    await visits.save(named('1', project: null));
    expect((await visits.byId('1'))!.projectId, isNull);
  });

  test('the day is the local one, and visits come in order of arrival', () async {
    await visits.save(named('late', at: DateTime.utc(2026, 12, 30, 1)));
    await visits.save(named('early'));
    expect((await visits.onDay('2026-12-29')).map((v) => v.id), ['early', 'late']);
    expect(await visits.onDay('2026-12-30'), isEmpty);
  });

  test('a visit waits to be sent until its newest version goes out', () async {
    await visits.save(named('1', status: VisitStatus.approved));
    await visits.addReport(report('1', 1));
    expect((await visits.waitingToSend()).single.report.revision, 1);

    await visits.markEmailed('1-1', start);
    expect(await visits.waitingToSend(), isEmpty);

    await visits.addReport(report('1', 2));
    expect((await visits.waitingToSend()).single.report.revision, 2);
    expect((await visits.reportsOf('1')).map((r) => r.revision), [2, 1]);
  });

  test('a visit approved once still counts while it is being corrected', () async {
    await visits.save(named('1'));
    expect(await visits.approvedOn(projectId: 'p1', localDay: '2026-12-29'), isEmpty);
    await visits.addReport(report('1', 1));
    expect(await visits.approvedOn(projectId: 'p1', localDay: '2026-12-29'), hasLength(1));
  });

  test('projects: last visited first, archived ones kept but not offered', () async {
    await projects.save(const Project(id: 'p2', name: 'Alpha'));
    await projects.save(Project(id: 'p3', name: 'Old', archivedAt: start));
    expect((await projects.active()).map((p) => p.id), ['p1', 'p2']);
    await visits.save(named('1', project: 'p2'));
    expect((await projects.active()).map((p) => p.id), ['p2', 'p1']);
    expect((await projects.byId('p3'))!.name, 'Old');
    expect((await projects.byId('p1'))!.latitude, varick.latitude);
  });

  test('the English comes back, also in the report', () async {
    await visits.save(
      visit(
        status: VisitStatus.review,
        points: const [
          Point(
            id: 'a',
            text: 'Bien',
            english: EnglishNote(text: 'Good', assignedTo: 'Rosa'),
          ),
          Point(id: 'b', text: 'Mal'),
        ],
      ),
    );
    await visits.addReport(
      Report(
        id: 'r',
        visitId: 'v1',
        revision: 1,
        number: 1,
        fileName: 'x',
        approvedAt: start,
        inEnglish: true,
      ),
    );
    final points = (await visits.byId('v1'))!.points;
    expect(points.first.english!.text, 'Good');
    expect(points.first.english!.assignedTo, 'Rosa');
    expect(points.last.english, isNull);
    expect((await visits.reportsOf('v1')).single.inEnglish, isTrue);
  });

  test('a phone with the first version keeps its visits', () async {
    final folder = Directory.systemTemp.createTempSync('old');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/visits.db';
    final old = await openAppDatabase(factory: databaseFactoryFfiNoIsolate, path: path);
    for (final column in ['englishText', 'englishAction', 'englishAssignedTo']) {
      await old.execute('ALTER TABLE points DROP COLUMN $column');
    }
    await old.execute('ALTER TABLE reports DROP COLUMN inEnglish');
    await old.execute(
      "INSERT INTO visits VALUES ('v1','PA7K3F',NULL,'site','',0,-300,'2026-12-29',NULL,0,NULL,NULL,NULL,'approved')",
    );
    await old.execute("INSERT INTO points VALUES ('a','v1',0,'Bien',NULL,'','')");
    await old.execute("INSERT INTO reports VALUES ('r','v1',1,1,'x.pdf',0,NULL)");
    await old.setVersion(1);
    await old.close();

    final now = await openAppDatabase(factory: databaseFactoryFfiNoIsolate, path: path);
    addTearDown(now.close);
    final store = VisitStore(now);
    expect((await store.byId('v1'))!.points.single.text, 'Bien');
    expect((await store.reportsOf('v1')).single.inEnglish, isFalse);
  });
}
