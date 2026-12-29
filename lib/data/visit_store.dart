import 'package:sqflite/sqflite.dart';

import '../domain/visit.dart';
import 'app_database.dart';

typedef VisitReport = ({Visit visit, Report report});

class VisitStore {
  VisitStore(this._db);

  final Database _db;

  /// All or nothing: a visit is never left with half of its points.
  Future<void> save(Visit visit) => _db.transaction((txn) async {
    await saveRow(txn, 'visits', {
      'id': visit.id,
      'code': visit.code,
      'projectId': visit.projectId,
      'kind': visit.kind.name,
      'contactName': visit.contactName,
      'startedAt': toMillis(visit.startedAt),
      'utcOffsetMinutes': visit.utcOffsetMinutes,
      'localDay': visit.localDay,
      'endedAt': toMillis(visit.endedAt),
      'endEstimated': visit.endEstimated ? 1 : 0,
      'latitude': visit.latitude,
      'longitude': visit.longitude,
      'accuracyMeters': visit.accuracyMeters,
      'status': visit.status.name,
    });
    await txn.delete('media', where: 'visitId = ?', whereArgs: [visit.id]);
    await txn.delete('points', where: 'visitId = ?', whereArgs: [visit.id]);
    final batch = txn.batch();
    for (final (position, point) in visit.points.indexed) {
      batch.insert('points', {
        'id': point.id,
        'visitId': visit.id,
        'position': position,
        'text': point.text,
        'notedAt': toMillis(point.notedAt),
        'pendingAction': point.pendingAction,
        'assignedTo': point.assignedTo,
        'englishText': point.english?.text,
        'englishAction': point.english?.pendingAction,
        'englishAssignedTo': point.english?.assignedTo,
      });
      for (final (order, media) in point.media.indexed) {
        batch.insert('media', {
          'id': media.id,
          'visitId': visit.id,
          'pointId': point.id,
          'position': order,
          'kind': media.kind.name,
          'fileName': media.fileName,
          'takenAt': toMillis(media.takenAt),
          'needsWriting': media.needsWriting ? 1 : 0,
        });
      }
    }
    await batch.commit(noResult: true);
  });

  Future<Visit?> byId(String id) async => (await _visits('id = ?', [id])).firstOrNull;

  /// The visit being captured now, if any.
  Future<Visit?> open() async => (await _visits('status = ?', [VisitStatus.capturing.name])).firstOrNull;

  Future<List<Visit>> onDay(String localDay) => _visits('localDay = ?', [localDay]);

  Future<List<Visit>> approvedOn({required String projectId, required String localDay}) => _visits(
    'projectId = ? AND localDay = ? AND id IN (SELECT visitId FROM reports)',
    [projectId, localDay],
  );

  Future<void> addReport(Report report) => _db.insert('reports', {
    'id': report.id,
    'visitId': report.visitId,
    'revision': report.revision,
    'number': report.number,
    'fileName': report.fileName,
    'approvedAt': toMillis(report.approvedAt),
    'inEnglish': report.inEnglish ? 1 : 0,
    'emailedAt': toMillis(report.emailedAt),
  });

  Future<void> markEmailed(String reportId, DateTime at) =>
      _db.update('reports', {'emailedAt': toMillis(at)}, where: 'id = ?', whereArgs: [reportId]);

  /// Every version of a visit, the newest first.
  Future<List<Report>> reportsOf(String visitId) async => (await _db.query(
    'reports',
    where: 'visitId = ?',
    whereArgs: [visitId],
    orderBy: 'revision DESC',
  )).map(_report).toList();

  /// Visits whose newest version has not been sent, the oldest first.
  Future<List<VisitReport>> waitingToSend() async {
    final rows = await _db.rawQuery('''
SELECT r.* FROM reports r
WHERE r.emailedAt IS NULL
  AND r.revision = (SELECT MAX(revision) FROM reports WHERE visitId = r.visitId)
ORDER BY r.approvedAt
''');
    return [for (final report in rows.map(_report)) (visit: (await byId(report.visitId))!, report: report)];
  }

  Future<List<Visit>> _visits(String where, List<Object?> args) async {
    final rows = await _db.query('visits', where: where, whereArgs: args, orderBy: 'startedAt, id');
    return [for (final row in rows) await _visit(row)];
  }

  Future<Visit> _visit(Map<String, Object?> row) async {
    final id = row['id']! as String;
    final media = await _db.query('media', where: 'visitId = ?', whereArgs: [id], orderBy: 'position');
    final points = await _db.query('points', where: 'visitId = ?', whereArgs: [id], orderBy: 'position');
    return Visit(
      id: id,
      code: row['code']! as String,
      projectId: row['projectId'] as String?,
      kind: VisitKind.values.byName(row['kind']! as String),
      contactName: row['contactName']! as String,
      startedAt: fromMillis(row['startedAt'])!,
      utcOffsetMinutes: row['utcOffsetMinutes']! as int,
      endedAt: fromMillis(row['endedAt']),
      endEstimated: row['endEstimated'] == 1,
      latitude: row['latitude'] as double?,
      longitude: row['longitude'] as double?,
      accuracyMeters: row['accuracyMeters'] as double?,
      status: VisitStatus.values.byName(row['status']! as String),
      points: [
        for (final point in points)
          Point(
            id: point['id']! as String,
            text: point['text']! as String,
            notedAt: fromMillis(point['notedAt']),
            pendingAction: point['pendingAction']! as String,
            assignedTo: point['assignedTo']! as String,
            english: point['englishText'] == null
                ? null
                : EnglishNote(
                    text: point['englishText']! as String,
                    pendingAction: point['englishAction']! as String,
                    assignedTo: point['englishAssignedTo']! as String,
                  ),
            media: [
              for (final item in media)
                if (item['pointId'] == point['id'])
                  Media(
                    id: item['id']! as String,
                    kind: MediaKind.values.byName(item['kind']! as String),
                    fileName: item['fileName']! as String,
                    takenAt: fromMillis(item['takenAt'])!,
                    needsWriting: item['needsWriting'] == 1,
                  ),
            ],
          ),
      ],
    );
  }

  static Report _report(Map<String, Object?> row) => Report(
    id: row['id']! as String,
    visitId: row['visitId']! as String,
    revision: row['revision']! as int,
    number: row['number']! as int,
    fileName: row['fileName']! as String,
    approvedAt: fromMillis(row['approvedAt'])!,
    inEnglish: row['inEnglish'] == 1,
    emailedAt: fromMillis(row['emailedAt']),
  );
}
