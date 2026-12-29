import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<Database> openAppDatabase({DatabaseFactory? factory, String? path}) async {
  final databases = factory ?? databaseFactory;
  return databases.openDatabase(
    path ?? p.join(await databases.getDatabasesPath(), 'visits.db'),
    options: OpenDatabaseOptions(
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        for (final statement in [..._schema, ..._english]) {
          await db.execute(statement);
        }
      },
      onUpgrade: (db, from, _) async {
        for (final statement in _english) {
          await db.execute(statement);
        }
      },
    ),
  );
}

const _schema = [
  '''
CREATE TABLE projects (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  address TEXT NOT NULL,
  latitude REAL,
  longitude REAL,
  procoreCompanyId TEXT,
  procoreProjectId TEXT,
  archivedAt INTEGER
)''',
  '''
CREATE TABLE visits (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  projectId TEXT REFERENCES projects(id),
  kind TEXT NOT NULL,
  contactName TEXT NOT NULL,
  startedAt INTEGER NOT NULL,
  utcOffsetMinutes INTEGER NOT NULL,
  localDay TEXT NOT NULL,
  endedAt INTEGER,
  endEstimated INTEGER NOT NULL,
  latitude REAL,
  longitude REAL,
  accuracyMeters REAL,
  status TEXT NOT NULL
)''',
  'CREATE INDEX visits_by_day ON visits(localDay)',
  "CREATE UNIQUE INDEX one_open_visit ON visits(status) WHERE status = 'capturing'",
  '''
CREATE TABLE points (
  id TEXT PRIMARY KEY,
  visitId TEXT NOT NULL REFERENCES visits(id),
  position INTEGER NOT NULL,
  text TEXT NOT NULL,
  notedAt INTEGER,
  pendingAction TEXT NOT NULL,
  assignedTo TEXT NOT NULL
)''',
  'CREATE INDEX points_by_visit ON points(visitId)',
  '''
CREATE TABLE media (
  id TEXT PRIMARY KEY,
  visitId TEXT NOT NULL REFERENCES visits(id),
  pointId TEXT NOT NULL REFERENCES points(id),
  position INTEGER NOT NULL,
  kind TEXT NOT NULL,
  fileName TEXT NOT NULL,
  takenAt INTEGER NOT NULL,
  needsWriting INTEGER NOT NULL
)''',
  'CREATE INDEX media_by_visit ON media(visitId)',
  '''
CREATE TABLE reports (
  id TEXT PRIMARY KEY,
  visitId TEXT NOT NULL REFERENCES visits(id),
  revision INTEGER NOT NULL,
  number INTEGER NOT NULL,
  fileName TEXT NOT NULL,
  approvedAt INTEGER NOT NULL,
  emailedAt INTEGER,
  UNIQUE (visitId, revision)
)''',
];

/// Version 2.
const _english = [
  'ALTER TABLE points ADD COLUMN englishText TEXT',
  'ALTER TABLE points ADD COLUMN englishAction TEXT',
  'ALTER TABLE points ADD COLUMN englishAssignedTo TEXT',
  'ALTER TABLE reports ADD COLUMN inEnglish INTEGER NOT NULL DEFAULT 0',
];

int? toMillis(DateTime? at) => at?.millisecondsSinceEpoch;

DateTime? fromMillis(Object? millis) =>
    millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis as int, isUtc: true);

/// Update first, insert when there was nothing. SQLite's own upsert is missing from Android 8 to 10.
Future<void> saveRow(DatabaseExecutor db, String table, Map<String, Object?> row) async {
  final changed = await db.update(table, row, where: 'id = ?', whereArgs: [row['id']]);
  if (changed == 0) await db.insert(table, row);
}
