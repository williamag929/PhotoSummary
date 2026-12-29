import 'package:sqflite/sqflite.dart';

import '../domain/visit.dart';
import 'app_database.dart';

class ProjectStore {
  ProjectStore(this._db);

  final Database _db;

  Future<void> save(Project project) => saveRow(_db, 'projects', {
    'id': project.id,
    'name': project.name,
    'address': project.address,
    'latitude': project.latitude,
    'longitude': project.longitude,
    'procoreCompanyId': project.procoreCompanyId,
    'procoreProjectId': project.procoreProjectId,
    'archivedAt': toMillis(project.archivedAt),
  });

  /// Archived ones too: old visits still need their name.
  Future<Project?> byId(String id) async =>
      (await _db.query('projects', where: 'id = ?', whereArgs: [id])).map(_project).firstOrNull;

  /// Active projects, the last visited first and then by name.
  Future<List<Project>> active() async => (await _db.rawQuery('''
SELECT p.* FROM projects p
LEFT JOIN (SELECT projectId, MAX(startedAt) AS lastVisit FROM visits GROUP BY projectId) v ON v.projectId = p.id
WHERE p.archivedAt IS NULL
ORDER BY v.lastVisit IS NULL, v.lastVisit DESC, p.name COLLATE NOCASE
''')).map(_project).toList();

  static Project _project(Map<String, Object?> row) => Project(
    id: row['id']! as String,
    name: row['name']! as String,
    address: row['address']! as String,
    latitude: row['latitude'] as double?,
    longitude: row['longitude'] as double?,
    procoreCompanyId: row['procoreCompanyId'] as String?,
    procoreProjectId: row['procoreProjectId'] as String?,
    archivedAt: fromMillis(row['archivedAt']),
  );
}
