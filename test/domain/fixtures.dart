import 'package:service_visits/domain/visit.dart';

final start = DateTime.utc(2026, 12, 29, 14, 10); // 9:10 AM in New York

Media photo(String id, {int minute = 0}) => Media(
  id: id,
  kind: MediaKind.photo,
  fileName: '$id.jpg',
  takenAt: start.add(Duration(minutes: minute)),
);

Media audio(String id, {bool needsWriting = true}) =>
    Media(id: id, kind: MediaKind.audio, fileName: '$id.m4a', takenAt: start, needsWriting: needsWriting);

Visit visit({
  String id = 'v1',
  String? projectId = 'p1',
  VisitKind kind = VisitKind.site,
  VisitStatus status = VisitStatus.capturing,
  DateTime? startedAt,
  int utcOffsetMinutes = -300,
  List<Point>? points,
}) => Visit(
  id: id,
  code: 'PA7K3F',
  projectId: projectId,
  kind: kind,
  startedAt: startedAt ?? start,
  utcOffsetMinutes: utcOffsetMinutes,
  status: status,
  points: points ?? const [Point(id: 'a')],
);

const varick = Project(
  id: 'p1',
  name: '12 Main St',
  latitude: 40.7270,
  longitude: -74.0060,
  procoreCompanyId: '1234567',
  procoreProjectId: '123456',
);
