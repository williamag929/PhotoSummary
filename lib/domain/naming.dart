import 'job_data.dart';
import 'visit.dart';

const _plain = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ñ': 'n', 'ç': 'c', //
};

String pdfFileName({
  required Visit visit,
  required String projectName,
  required int number,
  required int revision,
}) {
  final version = revision > 1 ? '_v$revision' : '';
  return '${visit.localDay}_${_fileSafe(projectName)}_${_kind(visit)}-$number$version.pdf';
}

/// Zapier reads this line. Its seven parts and their order are a contract with the Zap and with Loqzen.
String emailSubject({
  required Visit visit,
  required Project project,
  required int number,
  required int revision,
  required bool notesInEnglish,
}) => [
  'Service Visit',
  _onePart(project.name),
  visit.localDay,
  '${_kind(visit)} $number',
  'v$revision',
  _procore(visit, project, notesInEnglish),
  visit.code,
].join(' | ');

String summaryText({required Visit visit, required String projectName, required int number}) {
  final arrival = clockTime(visit.startedAt, visit.utcOffsetMinutes);
  final departure = visit.kind == VisitKind.site && visit.endedAt != null
      ? ' to ${clockTime(visit.endedAt!, visit.utcOffsetMinutes)}'
      : '';
  return [
    'Service visit report',
    projectName,
    '${visit.localDay}, $arrival$departure',
    '${_kind(visit)} $number, ${visit.code}',
    '',
    for (final (index, point) in visit.points.indexed) ...[
      '${index + 1}. ${point.text.trim().isEmpty ? '(No note)' : point.text.trim()}',
      if (point.pendingAction.trim().isNotEmpty)
        '   Action required: ${point.pendingAction.trim()}'
            '${point.assignedTo.trim().isEmpty ? '' : ' (${point.assignedTo.trim()})'}',
    ],
    if (jobDataOf(visit) case final data when data.isNotEmpty) ...[
      '',
      for (final MapEntry(key: kind, value: items) in data.entries)
        '${jobKindName(kind)}: ${items.map((item) => '${item.words} (point ${item.point})').join('; ')}',
    ],
  ].join('\n');
}

/// In the report, always in English.
String jobKindName(JobKind kind) => switch (kind) {
  JobKind.measure => 'Measurements',
  JobKind.material => 'Material',
  JobKind.labor => 'Labor',
};

String clockTime(DateTime at, int utcOffsetMinutes) {
  final local = at.toUtc().add(Duration(minutes: utcOffsetMinutes));
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour < 12 ? 'AM' : 'PM'}';
}

String _kind(Visit visit) => visit.kind == VisitKind.call ? 'Call' : 'Visit';

String _procore(Visit visit, Project project, bool notesInEnglish) {
  final digits = RegExp(r'^\d+$');
  final company = project.procoreCompanyId ?? '';
  final id = project.procoreProjectId ?? '';
  final goes =
      notesInEnglish && visit.kind == VisitKind.site && digits.hasMatch(company) && digits.hasMatch(id);
  return goes ? 'PC:$company:$id' : 'PC:none';
}

String _onePart(String name) {
  final clean = name.replaceAll(RegExp(r'[|\s\u0085]+'), ' ').trim();
  return clean.isEmpty ? 'Project' : clean;
}

String _fileSafe(String name) {
  final plain = name.split('').map((c) {
    final lower = c.toLowerCase();
    final to = _plain[lower];
    return to == null ? c : (c == lower ? to : to.toUpperCase());
  }).join();
  var clean = plain.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
  if (clean.length > 60) clean = clean.substring(0, 60);
  clean = clean.replaceAll(RegExp(r'^-+|-+$'), '');
  return clean.isEmpty ? 'Project' : clean;
}
