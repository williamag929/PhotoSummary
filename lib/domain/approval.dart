import 'visit.dart';

enum ApprovalBlock { noProject, nothingCaptured, audioNotWritten }

Set<ApprovalBlock> approvalBlocks(Visit visit) {
  final media = visit.points.expand((p) => p.media);
  final waiting = media.any((m) => m.needsWriting);
  final hasContent =
      media.any((m) => m.kind == MediaKind.photo) || visit.points.any((p) => p.text.trim().isNotEmpty);
  return {
    if (visit.projectId == null) ApprovalBlock.noProject,
    if (waiting) ApprovalBlock.audioNotWritten else if (!hasContent) ApprovalBlock.nothingCaptured,
  };
}

/// The numbers a person sees, from 1.
List<int> pointsWithoutNote(Visit visit) => [
  for (final (index, point) in visit.points.indexed)
    if (point.text.trim().isEmpty) index + 1,
];

int visitNumber(Visit visit, Iterable<Visit> approved) =>
    1 +
    approved
        .where(
          (other) =>
              other.id != visit.id &&
              other.kind == visit.kind &&
              other.projectId == visit.projectId &&
              other.localDay == visit.localDay,
        )
        .length;
