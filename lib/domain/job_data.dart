import 'numbers.dart';
import 'visit.dart';

enum JobKind { measure, material, labor }

/// A measure, a quantity or a crew that somebody said, in their own words with the numbers as digits.
class JobItem {
  const JobItem(this.kind, this.words, {this.isWhole = true});

  final JobKind kind;
  final String words;

  /// False when the unit, or what the quantity is of, was not said. It is asked, never filled in.
  final bool isWhole;

  @override
  bool operator ==(Object other) =>
      other is JobItem && other.kind == kind && other.words == words && other.isWhole == isWhole;

  @override
  int get hashCode => Object.hash(kind, words, isWhole);

  @override
  String toString() => '${kind.name}: $words${isWhole ? '' : ' (?)'}';
}

List<JobItem> jobData(Point point) => {...jobDataIn(point.text), ...jobDataIn(point.pendingAction)}.toList();

/// By kind and with the point each one comes from, only what is whole. For the report.
Map<JobKind, List<({int point, String words})>> jobDataOf(Visit visit) {
  final all = <JobKind, List<({int point, String words})>>{};
  for (final kind in JobKind.values) {
    final found = [
      for (final (index, point) in visit.points.indexed)
        for (final item in jobData(point))
          if (item.kind == kind && item.isWhole) (point: index + 1, words: item.words),
    ];
    if (found.isNotEmpty) all[kind] = found;
  }
  return all;
}

RegExp _any(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

const _end = r'(?![\p{L}\d])';
const _start = r'(?<![\p{L}\d.,/])';
const _number = r'\d+(?:[.,]\d+)?(?: \d+/\d+)?(?:/\d+)?';
const _unit =
    '(?:pies cuadrados|pies lineales|square feet|linear feet|sq\\.? ?ft|pies?|pulgadas?|yardas?|metros?'
    '|cent[ií]metros?|mil[ií]metros?|feet|foot|ft|inch(?:es)?|yards?|meters?|cm|mm)$_end|[\'’′"”″]';

const _about = '(?:(unos|unas|casi|como|aproximadamente|about|around|almost|approximately) )?';
const _times = 'd[ií]as?|horas?|semanas?|turnos?|days?|hours?|weeks?|shifts?';

final _size = _any(
  '$_start$_about($_number)(?: ?($_unit))? ?(?:x|×|por|by) ?($_number)(?: ?($_unit))?'
  '(?: ?(?:x|×|por|by) ?($_number)(?: ?($_unit))?)?'
  '(?: ($_number) ?(pulgadas?|inches|inch)$_end)?(?![\\d/%])(?! ?(?:$_times|$_holders|por)$_end)',
);
final _length = _any('$_start$_about($_number)(?: de)? ?($_unit)(?: ?(?:y|and|con)? ?($_number) ?($_unit))?');

const _holders =
    'cajas?|rollos?|cubetas?|pailas?|baldes?|tubos?|gal[oó]n(?:es)?|bolsas?|sacos?|l[aá]minas?|planchas?'
    '|piezas?|paquetes?|latas?|libras?|palets?|box(?:es)?|rolls?|buckets?|pails?|tubes?|gallons?|bags?'
    '|sheets?|pieces?|bundles?|packs?|cans?|pounds?|pallets?|squares?(?! (?:feet|foot|ft))';
const _stops =
    'y|and|para|for|en|in|on|at|con|with|que|that|to|por|by|m[aá]s|the|al|then|luego|tambi[eé]n|also|is|are'
    '|need(?:ed|s)?|required|requerid[oa]s?|necesari[oa]s?|necesit\\p{L}+|hay|est[aá]n?|se|son|hace|hacen';
final _material = _any(
  '$_start$_about((?:\\d+ (?:o|a|or|to) )?\\d+(?:[.,]\\d+)?|una?|an?|medi[oa]|half an?) ($_holders)$_end'
  '(?: (?:de|of) ((?!(?:$_stops)$_end)[\\p{L}\\d./-]+(?: (?!(?:$_stops)$_end)[\\p{L}][\\p{L}-]*){0,3}))?',
);

const _workers =
    'trabajador(?:es)?|obreros?|ayudantes?|hombres?|techeros?|mec[aá]nicos?|labors?|laborers?|workers?'
    '|men|man|roofers?|mechanics?|helpers?';
final _crew = _any(
  '$_start(?:'
  '(?:crew|cuadrilla|equipo|team) (?:de|of) \\d+(?: (?:personas|people|$_workers))?'
  '|\\d+[ -](?:man|person) crew'
  '|\\d+ (?:$_workers)'
  ')$_end',
);
final _people = _any('$_start\\d+ (?:personas?|people)$_end');
final _needs = _any(r'necesit|requ|hacen? falta|need|crew|cuadrilla');
final _notNeeded = _any(
  r"\bno (?:se |nos |me )?(?:necesit|requ|hacen? falta|need)|(?:don'?t|doesn'?t|not) need",
);
final _time = _any('(?<!hace )$_start(?:\\d+|una?|an?) (?:$_times)$_end(?! ago)');

/// Reads it from the words. Where the words are not clear it finds nothing: the note always says it whole.
List<JobItem> jobDataIn(String note) {
  final items = <JobItem>[];
  for (final part in withDigits(note).split(_any(r'(?<=[.;!?])\s+|\n'))) {
    final sentence = part.replaceAll(RegExp(r'\s+'), ' ');

    // What was already read is blanked, so "3 pies" is not read again out of "2 por 3 pies".
    var rest = sentence;
    void take(RegExpMatch m) => rest = rest.replaceRange(m.start, m.end, '\u0000' * (m.end - m.start));

    final needed = !_notNeeded.hasMatch(sentence);
    for (final m in needed ? _material.allMatches(sentence) : const <RegExpMatch>[]) {
      final of = m[4]?.replaceAll(_any(r'(?: (?:de|of|a|la|el|los|las))+$'), '').trim();
      items.add(
        JobItem(
          JobKind.material,
          of == null ? m[0]! : m[0]!.substring(0, m[0]!.length - m[4]!.length) + of,
          isWhole: of != null || _any('^squares?\$').hasMatch(m[3]!),
        ),
      );
    }
    for (final m in _size.allMatches(sentence)) {
      final sides = [(m[2]!, m[3]), (m[4]!, m[5]), if (m[6] != null) (m[6]!, m[7])];
      items.add(
        JobItem(
          JobKind.measure,
          [
            ?m[1],
            sides.map((side) => _withUnit(side.$1, side.$2)).join(' x '),
            if (m[8] != null) _withUnit(m[8]!, m[9]),
          ].join(' '),
          isWhole: sides.any((side) => side.$2 != null),
        ),
      );
      take(m);
    }
    for (final m in _length.allMatches(rest)) {
      items.add(
        JobItem(
          JobKind.measure,
          [?m[1], _withUnit(m[2]!, m[3]), if (m[4] != null) _withUnit(m[4]!, m[5])].join(' '),
        ),
      );
    }

    if (!needed) continue;
    final crews = [
      ..._crew.allMatches(sentence),
      if (_needs.hasMatch(sentence) && !_crew.hasMatch(sentence)) ..._people.allMatches(sentence),
    ];
    for (final (i, m) in crews.indexed) {
      final until = i + 1 < crews.length ? crews[i + 1].start : sentence.length;
      final time = _time.firstMatch(sentence.substring(m.end, until));
      items.add(JobItem(JobKind.labor, [m[0]!, ?time?[0]].join(', ')));
    }
  }
  return items;
}

String _withUnit(String number, String? unit) => switch (unit) {
  null => number,
  '"' || '”' || '″' || "'" || '’' || '′' => '$number$unit',
  _ => '$number $unit',
};
