import 'package:service_visits/domain/approval.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('a visit with a project and a photo can be approved', () {
    final v = visit(
      status: VisitStatus.review,
      points: [
        Point(id: 'a', media: [photo('1')]),
      ],
    );
    expect(approvalBlocks(v), isEmpty);
  });

  test('what is missing is named', () {
    expect(approvalBlocks(visit(projectId: null)), {ApprovalBlock.noProject, ApprovalBlock.nothingCaptured});
  });

  test('an audio nobody wrote down blocks, one already written does not', () {
    Visit withAudio(bool needs) => visit(
      points: [
        Point(
          id: 'a',
          media: [audio('1', needsWriting: needs)],
        ),
      ],
    );
    expect(approvalBlocks(withAudio(true)), {ApprovalBlock.audioNotWritten});
    expect(approvalBlocks(withAudio(false)), {ApprovalBlock.nothingCaptured});
  });

  test('a point with photos and no note only warns, by its number', () {
    final v = visit(
      points: [
        const Point(id: 'a', text: 'Bien'),
        Point(id: 'b', media: [photo('1')]),
      ],
    );
    expect(approvalBlocks(v), isEmpty);
    expect(pointsWithoutNote(v), [2]);
  });

  group('visit number', () {
    Visit approved(String id, {String project = 'p1', DateTime? at, VisitKind kind = VisitKind.site}) =>
        visit(id: id, projectId: project, startedAt: at, kind: kind, status: VisitStatus.approved);

    test('counts the approved visits to that project on that day', () {
      expect(visitNumber(visit(), []), 1);
      expect(visitNumber(visit(), [approved('x'), approved('y', project: 'p2')]), 2);
    });

    test('calls are counted apart', () {
      expect(visitNumber(visit(), [approved('x', kind: VisitKind.call)]), 1);
    });

    test('approving again does not count the visit itself', () {
      expect(visitNumber(visit(id: 'x'), [approved('x')]), 1);
    });

    test('the day is the local day the visit started', () {
      // 8 PM on Dec 29 in New York is already Dec 30 in UTC.
      final evening = DateTime.utc(2026, 12, 30, 1);
      expect(visit(startedAt: evening).localDay, '2026-12-29');
      expect(visitNumber(visit(), [approved('x', at: evening)]), 2);
    });
  });
}
