import 'package:service_visits/domain/nearby.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  // One thousandth of a degree of latitude is about 111 m.
  Project at(String id, double latitude) =>
      Project(id: id, name: id, latitude: latitude, longitude: -74.0060);

  test('only projects within 200 m, nearest first', () {
    final found = nearbyProjects(
      [at('far', 40.7290), at('second', 40.7280), varick, const Project(id: 'n', name: 'no place')],
      latitude: 40.7271,
      longitude: -74.0060,
    );
    expect(found.map((n) => n.project.id), ['p1', 'second']);
    expect(found.first.meters, inInclusiveRange(9, 13));
  });

  test('nobody near gives an empty list', () {
    expect(nearbyProjects([varick], latitude: 4.6, longitude: -74.0), isEmpty);
  });

  test('archived projects are not offered', () {
    final old = Project(id: 'o', name: 'o', latitude: 40.7270, longitude: -74.0060, archivedAt: start);
    expect(nearbyProjects([old], latitude: 40.7270, longitude: -74.0060), isEmpty);
  });
}
