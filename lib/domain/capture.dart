import 'visit.dart';

Visit addMedia(Visit visit, Media media) =>
    _changeOpenPoint(visit, (point) => point.copyWith(media: [...point.media, media]));

Visit addNote(Visit visit, String words, DateTime at) {
  _mustBeCapturing(visit);
  final said = words.trim();
  if (said.isEmpty) return visit;
  return _changeOpenPoint(
    visit,
    (point) => point.copyWith(text: point.text.isEmpty ? said : '${point.text} $said', notedAt: at),
  );
}

/// Replaces what a point says, while capturing or in review.
Visit changePoint(Visit visit, String pointId, Point Function(Point) change) =>
    visit.copyWith(points: [for (final point in visit.points) point.id == pointId ? change(point) : point]);

Visit nextPoint(Visit visit, String newPointId) {
  _mustBeCapturing(visit);
  if (visit.points.isNotEmpty && visit.points.last.isEmpty) return visit;
  return visit.copyWith(
    points: [
      ...visit.points,
      Point(id: newPointId),
    ],
  );
}

Visit moveMedia(Visit visit, {required String mediaId, required String toPointId}) {
  final media = visit.points.expand((p) => p.media).where((m) => m.id == mediaId).firstOrNull;
  if (media == null || !visit.points.any((p) => p.id == toPointId)) return visit;
  return visit.copyWith(
    points: [
      for (final point in visit.points)
        point.copyWith(
          media: [...point.media.where((m) => m.id != mediaId), if (point.id == toPointId) media],
        ),
    ],
  );
}

Visit closeVisit(Visit visit, DateTime at, {bool estimated = false}) {
  _mustBeCapturing(visit);
  return visit.copyWith(
    endedAt: at,
    endEstimated: estimated,
    status: VisitStatus.review,
    points: visit.points.where((p) => !p.isEmpty).toList(),
  );
}

/// When the last photo, audio or note was made; the start when there is none.
DateTime lastCaptureAt(Visit visit) => [
  for (final point in visit.points) ...[?point.notedAt, ...point.media.map((m) => m.takenAt)],
].fold(visit.startedAt, (last, at) => at.isAfter(last) ? at : last);

Visit _changeOpenPoint(Visit visit, Point Function(Point) change) {
  _mustBeCapturing(visit);
  return visit.copyWith(points: [...visit.points.take(visit.points.length - 1), change(visit.points.last)]);
}

void _mustBeCapturing(Visit visit) {
  if (visit.status != VisitStatus.capturing) throw StateError('Visit ${visit.code} is closed.');
}
