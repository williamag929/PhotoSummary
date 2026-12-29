enum VisitKind { site, call }

enum VisitStatus { capturing, review, approved }

enum MediaKind { photo, audio }

class Project {
  const Project({
    required this.id,
    required this.name,
    this.address = '',
    this.latitude,
    this.longitude,
    this.procoreCompanyId,
    this.procoreProjectId,
    this.archivedAt,
  });

  final String id;
  final String name;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? procoreCompanyId;
  final String? procoreProjectId;
  final DateTime? archivedAt;
}

class Media {
  const Media({
    required this.id,
    required this.kind,
    required this.fileName,
    required this.takenAt,
    this.needsWriting = false,
  });

  final String id;
  final MediaKind kind;

  /// Only the name: iOS moves the app's folder on every update.
  final String fileName;
  final DateTime takenAt;

  /// An audio whose words are not in the note yet.
  final bool needsWriting;
}

/// What a point says in the English report. The words that were spoken stay in the point.
class EnglishNote {
  const EnglishNote({this.text = '', this.pendingAction = '', this.assignedTo = ''});

  final String text;
  final String pendingAction;
  final String assignedTo;
}

class Point {
  const Point({
    required this.id,
    this.text = '',
    this.notedAt,
    this.pendingAction = '',
    this.assignedTo = '',
    this.english,
    this.media = const [],
  });

  final String id;
  final String text;
  final DateTime? notedAt;
  final String pendingAction;
  final String assignedTo;
  final EnglishNote? english;
  final List<Media> media;

  bool get isEmpty => text.trim().isEmpty && media.isEmpty;

  Point copyWith({
    String? text,
    DateTime? notedAt,
    String? pendingAction,
    String? assignedTo,
    EnglishNote? english,
    List<Media>? media,
  }) => Point(
    id: id,
    text: text ?? this.text,
    notedAt: notedAt ?? this.notedAt,
    pendingAction: pendingAction ?? this.pendingAction,
    assignedTo: assignedTo ?? this.assignedTo,
    // Other words need another translation.
    english:
        english ??
        ((text ?? this.text) == this.text &&
                (pendingAction ?? this.pendingAction) == this.pendingAction &&
                (assignedTo ?? this.assignedTo) == this.assignedTo
            ? this.english
            : null),
    media: List.unmodifiable(media ?? this.media),
  );
}

class Visit {
  const Visit({
    required this.id,
    required this.code,
    required this.startedAt,
    required this.utcOffsetMinutes,
    required this.points,
    this.projectId,
    this.kind = VisitKind.site,
    this.contactName = '',
    this.endedAt,
    this.endEstimated = false,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.status = VisitStatus.capturing,
  });

  final String id;
  final String code;
  final String? projectId;
  final VisitKind kind;
  final String contactName;
  final DateTime startedAt;
  final int utcOffsetMinutes;
  final DateTime? endedAt;
  final bool endEstimated;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final VisitStatus status;

  /// While capturing, the last one is the open point.
  final List<Point> points;

  /// The day the visit started where it happened, as YYYY-MM-DD.
  String get localDay =>
      startedAt.toUtc().add(Duration(minutes: utcOffsetMinutes)).toIso8601String().substring(0, 10);

  Visit copyWith({
    String? projectId,
    String? contactName,
    DateTime? endedAt,
    bool? endEstimated,
    VisitStatus? status,
    List<Point>? points,
  }) => Visit(
    id: id,
    code: code,
    projectId: projectId ?? this.projectId,
    kind: kind,
    contactName: contactName ?? this.contactName,
    startedAt: startedAt,
    utcOffsetMinutes: utcOffsetMinutes,
    endedAt: endedAt ?? this.endedAt,
    endEstimated: endEstimated ?? this.endEstimated,
    latitude: latitude,
    longitude: longitude,
    accuracyMeters: accuracyMeters,
    status: status ?? this.status,
    points: List.unmodifiable(points ?? this.points),
  );
}

/// One approved version of a visit. Correcting the visit makes another one; this stays as it was.
class Report {
  const Report({
    required this.id,
    required this.visitId,
    required this.revision,
    required this.number,
    required this.fileName,
    required this.approvedAt,
    this.inEnglish = false,
    this.emailedAt,
  });

  final String id;
  final String visitId;
  final int revision;

  /// "Visit 2" of that project on that day. Set the first time and kept in later versions.
  final int number;
  final String fileName;
  final DateTime approvedAt;

  /// Only these may go into Procore.
  final bool inEnglish;
  final DateTime? emailedAt;
}
