import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/domain/english.dart';
import 'package:service_visits/domain/visit.dart';

import 'fixtures.dart';

void main() {
  const done = Point(
    id: 'a',
    text: 'Bien',
    english: EnglishNote(text: 'Good'),
  );

  test('the English report leaves the spoken words alone', () {
    final v = visit(
      points: const [
        done,
        Point(id: 'b'),
      ],
    );
    expect(englishVisit(v).points.first.text, 'Good');
    expect(v.points.first.text, 'Bien');
  });

  test('only what has words and no English is translated', () {
    final v = visit(
      points: const [
        done,
        Point(id: 'b'),
        Point(id: 'c', pendingAction: 'Volver'),
      ],
    );
    expect(pointsToTranslate(v).map((p) => p.id), ['c']);
  });

  test('changing the words drops the old translation, adding a photo does not', () {
    expect(done.copyWith(text: 'Mal').english, isNull);
    expect(done.copyWith(pendingAction: 'Volver').english, isNull);
    expect(done.copyWith(text: 'Bien', media: [photo('1')]).english, isNotNull);
  });

  test('figures', () {
    expect(keepsFigures('3 por 12 pies', '3 by 12 feet'), isTrue);
    expect(keepsFigures('dos drenajes', '2 drains'), isTrue);
    expect(keepsFigures('2,5 pulgadas', '2.5 inches'), isTrue);
    expect(keepsFigures('18 pies y 18 pies', '18 feet'), isFalse);
    expect(keepsFigures('18 pies', '81 feet'), isFalse);
    expect(keepsFigures('tres cajas', 'three boxes'), isTrue);
    expect(keepsFigures('tres cajas', 'thirteen boxes'), isFalse);
    expect(keepsFigures('dos mil pies', '2,000 feet'), isTrue);
  });
}
