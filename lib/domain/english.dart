import 'numbers.dart';
import 'visit.dart';

bool _hasWords(Point point) => point.text.trim().isNotEmpty || point.pendingAction.trim().isNotEmpty;

List<Point> pointsWithWords(Visit visit) => visit.points.where(_hasWords).toList();

List<Point> pointsToTranslate(Visit visit) =>
    visit.points.where((p) => _hasWords(p) && p.english == null).toList();

/// Something was said, and the English report would leave it out.
bool englishIsMissing(Point point) =>
    (point.text.trim().isNotEmpty && (point.english?.text ?? '').trim().isEmpty) ||
    (point.pendingAction.trim().isNotEmpty && (point.english?.pendingAction ?? '').trim().isEmpty);

/// The visit as the English report tells it.
Visit englishVisit(Visit visit) => visit.copyWith(
  points: [
    for (final point in visit.points)
      if (point.english case final english?)
        point.copyWith(
          text: english.text,
          pendingAction: english.pendingAction,
          assignedTo: english.assignedTo,
        )
      else
        point,
  ],
);

/// Whether every figure of the original is still in the translation. A wrong measure costs material.
bool keepsFigures(String original, String translation) {
  List<String> figures(String text) =>
      RegExp(r'\d+')
          .allMatches(withDigits(text).replaceAll(RegExp(r'(?<=\d)[.,](?=\d{3}(?!\d))'), ''))
          .map((m) => m[0]!)
          .toList();
  final left = figures(translation);
  return figures(original).every(left.remove);
}
