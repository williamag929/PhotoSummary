import 'dart:math';

import 'package:service_visits/domain/capture.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:service_visits/domain/visit_code.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('photos before, during and after a note all land in the open point', () {
    var v = addMedia(visit(), photo('1'));
    v = addNote(v, 'La membrana está levantada.', start);
    v = addMedia(v, photo('2'));
    expect(v.points.length, 1);
    expect(v.points.single.media.map((m) => m.id), ['1', '2']);
    expect(v.points.single.text, 'La membrana está levantada.');
  });

  test('speaking again adds to the note', () {
    final v = addNote(addNote(visit(), ' Primera. ', start), 'Segunda.', start);
    expect(v.points.single.text, 'Primera. Segunda.');
  });

  test('silence changes nothing', () {
    final v = visit();
    expect(addNote(v, '   ', start), same(v));
  });

  test('next point sends what follows to the new one', () {
    var v = addMedia(visit(), photo('1'));
    v = nextPoint(v, 'b');
    v = addMedia(v, photo('2'));
    expect(v.points.map((p) => p.media.single.id), ['1', '2']);
  });

  test('next point does nothing while the open one is empty', () {
    final v = visit();
    expect(nextPoint(v, 'b'), same(v));
  });

  test('a photo can be moved to another point', () {
    var v = addMedia(addMedia(visit(), photo('1')), photo('2'));
    v = addNote(nextPoint(v, 'b'), 'Otro punto', start);
    v = moveMedia(v, mediaId: '2', toPointId: 'b');
    expect(v.points[0].media.map((m) => m.id), ['1']);
    expect(v.points[1].media.map((m) => m.id), ['2']);
  });

  test('moving to a point that is not there leaves the photo where it was', () {
    final v = addMedia(visit(), photo('1'));
    expect(moveMedia(v, mediaId: '1', toPointId: 'zz'), same(v));
    expect(moveMedia(v, mediaId: 'zz', toPointId: 'a'), same(v));
  });

  test('closing drops the empty point left open at the end', () {
    var v = nextPoint(addMedia(visit(), photo('1')), 'b');
    v = closeVisit(v, start.add(const Duration(minutes: 35)));
    expect(v.points.length, 1);
    expect(v.status, VisitStatus.review);
    expect(v.endedAt, start.add(const Duration(minutes: 35)));
    expect(v.endEstimated, isFalse);
  });

  test('a forgotten visit is closed at its last capture', () {
    var v = addMedia(visit(), photo('1', minute: 5));
    v = addMedia(v, photo('2', minute: 20));
    expect(lastCaptureAt(v), start.add(const Duration(minutes: 20)));
    expect(lastCaptureAt(visit()), start);
    final spoken = start.add(const Duration(minutes: 30));
    expect(lastCaptureAt(addNote(v, 'Última nota', spoken)), spoken);
    expect(closeVisit(v, lastCaptureAt(v), estimated: true).endEstimated, isTrue);
  });

  test('nothing can be captured once the visit is closed', () {
    final v = closeVisit(addMedia(visit(), photo('1')), start);
    expect(() => addMedia(v, photo('2')), throwsStateError);
    expect(() => addNote(v, 'tarde', start), throwsStateError);
    expect(() => nextPoint(v, 'b'), throwsStateError);
  });

  test('visit codes start with P and avoid look-alike characters', () {
    final random = Random(7);
    final codes = {for (var i = 0; i < 2000; i++) newVisitCode(random)};
    expect(codes.length, greaterThan(1990));
    for (final code in codes) {
      expect(RegExp(r'^P[23456789ABCDEFGHJKMNPQRSTVWXYZ]{5}$').hasMatch(code), isTrue);
    }
  });
}
