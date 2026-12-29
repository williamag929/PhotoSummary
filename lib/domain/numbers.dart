const _values = {
  // Spanish. "un" counts only inside a number: alone it is an article.
  'cero': 0, 'un': 1, 'uno': 1, 'una': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6,
  'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10, 'once': 11, 'doce': 12, 'trece': 13, 'catorce': 14,
  'quince': 15, 'dieciséis': 16, 'dieciseis': 16, 'diecisiete': 17, 'dieciocho': 18, 'diecinueve': 19,
  'veinte': 20, 'veintiún': 21, 'veintiuno': 21, 'veintiuna': 21, 'veintidós': 22, 'veintidos': 22,
  'veintitrés': 23, 'veintitres': 23, 'veinticuatro': 24, 'veinticinco': 25, 'veintiséis': 26,
  'veintiseis': 26, 'veintisiete': 27, 'veintiocho': 28, 'veintinueve': 29, 'treinta': 30,
  'cuarenta': 40, 'cincuenta': 50, 'sesenta': 60, 'setenta': 70, 'ochenta': 80, 'noventa': 90,
  'cien': 100, 'ciento': 100, 'doscientos': 200, 'doscientas': 200, 'trescientos': 300,
  'trescientas': 300, 'cuatrocientos': 400, 'cuatrocientas': 400, 'quinientos': 500, 'quinientas': 500,
  'seiscientos': 600, 'seiscientas': 600, 'setecientos': 700, 'setecientas': 700, 'ochocientos': 800,
  'ochocientas': 800, 'novecientos': 900, 'novecientas': 900,
  // English
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8,
  'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
  'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20, 'thirty': 30,
  'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  'hundred': 100, //
};

final _word = RegExp(r'\p{L}+', unicode: true);
final _joined = RegExp(r'^(\s+|-)$');

/// The same text with its numbers as digits, in Spanish and English: "dieciocho por doce" is "18 por 12".
String withDigits(String text) {
  final words = _word.allMatches(text).toList();
  final out = StringBuffer();
  var copied = 0;
  var i = 0;
  while (i < words.length) {
    final found = _numberAt(text, words, i);
    if (found == null) {
      i++;
      continue;
    }
    out
      ..write(text.substring(copied, words[i].start))
      ..write(found.value);
    copied = words[found.last].end;
    i = found.last + 1;
  }
  out.write(text.substring(copied));
  return _fractions('$out');
}

({int value, int last})? _numberAt(String text, List<RegExpMatch> words, int first) {
  String at(int i) => words[i][0]!.toLowerCase();
  bool touches(int i) => _joined.hasMatch(text.substring(words[i - 1].end, words[i].start));
  const articles = {'un', 'una'};
  if (articles.contains(at(first))) return null;
  if (at(first) == 'ciento' && first > 0 && at(first - 1) == 'por') return null;

  var thousands = 0;
  var current = 0;
  // The size of what may still be added: after "treinta" only 1 to 9.
  var room = 1000;
  var last = -1;
  for (var i = first; i < words.length; i++) {
    if (i > first && !touches(i)) break;
    final word = at(i);
    if ((word == 'mil' || word == 'thousand') && thousands == 0) {
      thousands = (current == 0 ? 1 : current) * 1000;
      current = 0;
      room = 1000;
      last = i;
      continue;
    }
    if (word == 'hundred' && current > 0 && current < 10) {
      current *= 100;
      room = 100;
      last = i;
      continue;
    }
    final joins = word == 'y' && room == 10 || word == 'and' && room == 100;
    if (joins && last == i - 1 && i + 1 < words.length && touches(i + 1)) {
      final next = _values[at(i + 1)];
      if (next != null && next > 0 && next < room) continue;
      break;
    }
    final value = _values[word];
    if (value == null || value >= room || (value == 0 && i > first)) break;
    current += value;
    room = value >= 100 ? 100 : (value >= 20 && value % 10 == 0 ? 10 : 1);
    last = i;
  }
  return last < 0 ? null : (value: thousands + current, last: last);
}

/// "3 cuartos de pulgada" is 3/4, "2 pies y medio" is 2.5 pies.
String _fractions(String text) {
  const lengths = r'pies?|pulgadas?|yardas?|metros?|feet|foot|inch(?:es)?|yards?|meters?';
  RegExp any(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);
  return text
      .replaceAllMapped(any('(\\d+) ($lengths) (?:y medi[oa]|and a half)\\b'), (m) => '${m[1]}.5 ${m[2]}')
      .replaceAllMapped(any('(\\d+) and a half ($lengths)\\b'), (m) => '${m[1]}.5 ${m[2]}')
      .replaceAllMapped(any('\\b(\\d+) cuartos de ($lengths)\\b'), (m) => '${m[1]}/4 de ${m[2]}')
      .replaceAllMapped(any('\\b(\\d+) quarters of an? ($lengths)\\b'), (m) => '${m[1]}/4 ${m[2]}')
      .replaceAllMapped(any('\\bun cuarto de ($lengths)\\b'), (m) => '1/4 de ${m[1]}')
      .replaceAllMapped(any('\\ba quarter of an? ($lengths)\\b'), (m) => '1/4 ${m[1]}')
      .replaceAllMapped(any('\\bmedi[oa] ($lengths)\\b'), (m) => '1/2 ${m[1]}')
      .replaceAllMapped(any('\\bhalf an? ($lengths)\\b'), (m) => '1/2 ${m[1]}');
}
