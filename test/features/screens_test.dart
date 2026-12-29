import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/app/app.dart';
import 'package:service_visits/app/main_button.dart';
import 'package:service_visits/domain/visit.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

const _here = (latitude: 40.7272, longitude: -74.0060, accuracyMeters: 8.0);

void main() {
  Future<FakePhone> open(WidgetTester tester, {bool located = true, List<Visit> visits = const []}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final phone = await FakePhone.create(fix: located ? _here : null);
    addTearDown(() => phone.folder.deleteSync(recursive: true));
    for (final v in visits) {
      phone.visits.saved[v.id] = v;
    }
    await tester.pumpWidget(ServiceVisitsApp(services: phone.services));
    await tester.pumpAndSettle();
    return phone;
  }

  testWidgets('proposes the project where the phone is and starts there', (tester) async {
    final phone = await open(tester);
    await tester.tap(find.text('Iniciar visita'));
    await tester.pumpAndSettle();
    expect(find.text('¿Estás aquí?'), findsOneWidget);
    expect(find.text(varick.name), findsOneWidget);
    await tester.tap(find.text('Sí, empezar'));
    await tester.pumpAndSettle();
    expect(find.text('Punto 1'), findsOneWidget);
    expect(phone.visits.saved.values.single.projectId, varick.id);
  });

  testWidgets('without a location it shows the projects, and one can be chosen later', (tester) async {
    final phone = await open(tester, located: false);
    await tester.tap(find.text('Iniciar visita'));
    await tester.pumpAndSettle();
    expect(find.text(varick.name), findsOneWidget);
    await tester.tap(find.text('Elegir después'));
    await tester.pumpAndSettle();
    expect(phone.visits.saved.values.single.projectId, isNull);
  });

  testWidgets('with a visit open it continues that one', (tester) async {
    await open(tester, visits: [visit()]);
    expect(find.text('Iniciar visita'), findsNothing);
    await tester.tap(find.text('Continuar visita'));
    await tester.pumpAndSettle();
    expect(find.text('Punto 1'), findsOneWidget);
  });

  testWidgets('talk turns into stop and the photo button stays', (tester) async {
    final phone = await open(tester, visits: [visit()]);
    await tester.tap(find.text('Continuar visita'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hablar'));
    await tester.pump();
    phone.dictation.say('La membrana está levantada');
    await tester.pump();
    expect(find.text('Terminar'), findsOneWidget);
    expect(find.text('Foto'), findsOneWidget);
    expect(find.text('La membrana está levantada'), findsOneWidget);
    await tester.tap(find.text('Terminar'));
    await tester.pumpAndSettle();
    expect(phone.visits.saved['v1']!.points.single.text, 'La membrana está levantada');
  });

  testWidgets('a missing note takes the orange from the main button', (tester) async {
    await open(
      tester,
      visits: [
        visit(
          status: VisitStatus.review,
          points: [
            const Point(id: 'a', text: 'Bien'),
            Point(id: 'b', media: [photo('1')]),
          ],
        ),
      ],
    );
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    expect(find.text('Falta una nota'), findsOneWidget);
    expect(find.text('Aprobar sin esa nota'), findsOneWidget);
    expect(tester.widget<MainButton>(find.byType(MainButton)).isNext, isFalse);
  });

  testWidgets('without a project, approving asks for it', (tester) async {
    await open(
      tester,
      visits: [
        visit(
          projectId: null,
          status: VisitStatus.review,
          points: const [Point(id: 'a', text: 'Bien')],
        ),
      ],
    );
    await tester.tap(find.text('Sin proyecto'));
    await tester.pumpAndSettle();
    expect(find.text('Falta el proyecto'), findsOneWidget);
    await tester.tap(find.text('Aprobar reporte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    expect(find.text('Revisa y aprueba'), findsOneWidget);
  });

  testWidgets('sending writes the email whole and waits for the person to confirm', (tester) async {
    final phone = await open(tester);
    phone.visits.saved['v1'] = visit(
      status: VisitStatus.approved,
      points: const [Point(id: 'a', text: 'Bien')],
    );
    phone.visits.reports.add(
      Report(id: 'r1', visitId: 'v1', revision: 1, number: 1, fileName: 'x.pdf', approvedAt: start),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir el correo'));
    await tester.pumpAndSettle();

    final mail = phone.mail.written.single;
    expect(mail.to, 'reports@example.com');
    expect(mail.subject.split(' | '), hasLength(7));
    // Spoken in Spanish: by email only.
    expect(mail.subject, contains('PC:none'));
    expect(mail.attachment.path, endsWith('v1/x.pdf'));
    expect(phone.visits.reports.single.emailedAt, isNull);

    await tester.tap(find.text('Sí, lo envié'));
    await tester.pumpAndSettle();
    expect(phone.visits.reports.single.emailedAt, isNotNull);
    expect(find.text('Enviado'), findsOneWidget);
  });

  final spoken = visit(
    status: VisitStatus.review,
    points: const [
      Point(id: 'a', text: 'Falta sellar 18 pies', pendingAction: 'Traer sellador', assignedTo: 'Rosa'),
    ],
  );

  testWidgets('the English is shown to correct before anything is approved', (tester) async {
    final phone = await open(tester, visits: [spoken]);
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aprobar reporte'));
    await tester.pumpAndSettle();
    expect(find.text('Revisa el inglés'), findsOneWidget);
    // The name is not sent to translate, and the words of the trade go in English.
    expect(phone.translator.asked.single, ['Falta sellar 18 pies', 'Traer sealant']);
    expect(find.text('Falta sellar 18 pies'), findsOneWidget);
    expect(phone.visits.reports, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'EN Falta sellar 18 pies'), 'Seal 81 feet');
    await tester.pumpAndSettle();
    expect(find.text('Revisa las cifras: no coinciden.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Seal 81 feet'), 'Seal 18 feet');
    await tester.pumpAndSettle();
    expect(find.text('Revisa las cifras: no coinciden.'), findsNothing);
    final point = phone.visits.saved['v1']!.points.single;
    expect(point.english!.text, 'Seal 18 feet');
    expect(point.text, 'Falta sellar 18 pies');

    await tester.enterText(find.widgetWithText(TextFormField, 'Seal 18 feet'), '');
    await tester.tap(find.text('Aprobar reporte'));
    await tester.pumpAndSettle();
    expect(find.text('Revisa el inglés'), findsOneWidget);
  });

  testWidgets('when it can not translate it says so and can try again', (tester) async {
    final phone = await open(tester, visits: [spoken]);
    phone.translator.works = false;
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aprobar reporte'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo traducir'), findsOneWidget);
    phone.translator.works = true;
    await tester.tap(find.text('Intentar otra vez'));
    await tester.pumpAndSettle();
    expect(find.text('EN Traer sealant'), findsOneWidget);
  });

  testWidgets('an English report sends an English email that may go into Procore', (tester) async {
    final phone = await open(tester);
    phone.visits.saved['v1'] = visit(
      status: VisitStatus.approved,
      points: const [
        Point(
          id: 'a',
          text: 'Bien',
          english: EnglishNote(text: 'All good'),
        ),
      ],
    );
    phone.visits.reports.add(
      Report(
        id: 'r1',
        visitId: 'v1',
        revision: 1,
        number: 1,
        fileName: 'x.pdf',
        approvedAt: start,
        inEnglish: true,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.text(varick.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir el correo'));
    await tester.pumpAndSettle();
    final mail = phone.mail.written.single;
    expect(mail.subject, contains('PC:1234567:123456'));
    expect(mail.body, contains('1. All good'));
    expect(mail.body, isNot(contains('Bien')));
  });
}
