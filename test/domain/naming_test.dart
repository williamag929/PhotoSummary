import 'package:service_visits/domain/naming.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  group('file name', () {
    String name(String project, {int revision = 1, VisitKind kind = VisitKind.site}) => pdfFileName(
      visit: visit(kind: kind),
      projectName: project,
      number: 1,
      revision: revision,
    );

    test('follows the agreed format', () {
      expect(name('12 Main St'), '2026-12-29_12-Main-St_Visit-1.pdf');
      expect(name('12 Main St', revision: 2), '2026-12-29_12-Main-St_Visit-1_v2.pdf');
      expect(name('12 Main St', kind: VisitKind.call), '2026-12-29_12-Main-St_Call-1.pdf');
    });

    test('survives accents, slashes, pipes and empty names', () {
      expect(name('Peñón / Azotea | Módulo #3'), '2026-12-29_Penon-Azotea-Modulo-3_Visit-1.pdf');
      expect(name('../..'), '2026-12-29_Project_Visit-1.pdf');
      expect(name(''), '2026-12-29_Project_Visit-1.pdf');
      expect(name('A' * 300).length, lessThan(100));
    });
  });

  group('email subject', () {
    String subject({
      Project project = varick,
      bool english = true,
      VisitKind kind = VisitKind.site,
      int revision = 1,
    }) => emailSubject(
      visit: visit(kind: kind),
      project: project,
      number: 1,
      revision: revision,
      notesInEnglish: english,
    );

    test('carries the Procore company and project', () {
      expect(
        subject(),
        'Service Visit | 12 Main St | 2026-12-29 | Visit 1 | v1 | PC:1234567:123456 | PA7K3F',
      );
    });

    test('goes by email only when the text is not English, for calls, and without both Procore ids', () {
      expect(subject(english: false), contains('| PC:none |'));
      expect(subject(kind: VisitKind.call), contains('| Call 1 | v1 | PC:none |'));
      const half = Project(id: 'p', name: 'X', procoreCompanyId: '1');
      expect(subject(project: half), contains('| PC:none |'));
      const words = Project(id: 'p', name: 'X', procoreCompanyId: '1', procoreProjectId: '12:3 | 4');
      expect(subject(project: words), contains('| PC:none |'));
    });

    test('always has seven parts, whatever the project is called', () {
      for (final odd in ['A | B', 'A|B\nC', 'Peñón', '   ', 'x\u2028y']) {
        final text = subject(
          project: Project(id: 'p', name: odd),
        );
        expect(text.split(' | ').length, 7);
        expect(text.contains('\n') || text.contains('\u2028'), isFalse);
      }
    });
  });

  test('the summary reads on its own', () {
    final v = visit(
      points: const [
        Point(id: 'a', text: 'Parapet flashing is in good condition.'),
        Point(
          id: 'b',
          text: 'Membrane is lifted.',
          pendingAction: 'Re-adhere before rain',
          assignedTo: 'Luis',
        ),
        Point(id: 'c'),
      ],
    ).copyWith(endedAt: start.add(const Duration(hours: 3, minutes: 35)));
    expect(summaryText(visit: v, projectName: '12 Main St', number: 1), '''
Service visit report
12 Main St
2026-12-29, 9:10 AM to 12:45 PM
Visit 1, PA7K3F

1. Parapet flashing is in good condition.
2. Membrane is lifted.
   Action required: Re-adhere before rain (Luis)
3. (No note)''');
  });

  test('midnight and noon are written as 12', () {
    expect(clockTime(DateTime.utc(2026, 1, 1, 5), -300), '12:00 AM');
    expect(clockTime(DateTime.utc(2026, 1, 1, 17), -300), '12:00 PM');
  });
}
