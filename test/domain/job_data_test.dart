import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/domain/job_data.dart';
import 'package:service_visits/domain/naming.dart';
import 'package:service_visits/domain/trade_words.dart';
import 'package:service_visits/domain/visit.dart';

import 'fixtures.dart';

void main() {
  void reads(String said, List<String> found) =>
      test(said, () => expect(jobDataIn(said).map((i) => '$i'), found));

  reads('El hueco mide dieciocho por doce pies.', ['measure: 18 x 12 pies']);
  reads('Son 4 pies por 6 pulgadas', ['measure: 4 pies x 6 pulgadas']);
  reads('Una grieta de cinco pies y tres pulgadas', ['measure: 5 pies 3 pulgadas']);
  reads('Falta sellar 40 pies lineales', ['measure: 40 pies lineales']);
  reads('Plywood de 3/4 de pulgada, 4 x 8 pies', ['measure: 4 x 8 pies', 'measure: 3/4 pulgada']);
  reads("It is 18' x 12'", ["measure: 18' x 12'"]);
  reads('The opening is 18 by 12 feet', ['measure: 18 x 12 feet']);
  reads('El hueco es de 18 por 12', ['measure: 18 x 12 (?)']);

  reads('Necesitamos tres cajas de sellador y dos rollos de membrana', [
    'material: 3 cajas de sellador',
    'material: 2 rollos de membrana',
  ]);
  reads('Traer una cubeta de primer para mañana', ['material: una cubeta de primer']);
  reads('We need three boxes of sealant and 2 rolls of membrane', [
    'material: 3 boxes of sealant',
    'material: 2 rolls of membrane',
  ]);
  reads('Hacen falta 3 cajas', ['material: 3 cajas (?)']);

  reads('Se necesita un crew de cuatro personas por dos días', ['labor: crew de 4 personas, 2 días']);
  reads('Hacen falta tres labors y un ayudante, un día', ['labor: 3 labors, un día']);
  reads('We need a crew of four for two days', ['labor: crew of 4, 2 days']);
  reads('Necesito 5 personas', ['labor: 5 personas']);

  // As the phone writes it: in one breath, with both languages.
  reads(
    'hay un leak que mide como tres por cuatro pies vamos a necesitar dos boxes de tornillos '
    'cinco rolls de TPO y un crew de tres por dos días',
    [
      'material: 2 boxes de tornillos',
      'material: 5 rolls de TPO',
      'measure: como 3 x 4 pies',
      'labor: crew de 3, 2 días',
    ],
  );
  reads('Dos o tres cajas de sellador', ['material: 2 o 3 cajas de sellador']);
  reads('24 by 30 feet 6 inches', ['measure: 24 x 30 feet 6 inches']);
  reads('1,200 square feet of membrane', ['measure: 1,200 square feet']);
  reads('No necesitamos 3 cajas de sellador', []);
  reads('El 50 por ciento del roof', []);
  reads('Piso 14, son 20 pisos', []);

  // Nothing here is a requirement.
  reads('Había 5 personas en la oficina', []);
  reads('Hace dos días que llueve', []);
  reads('Hay dos drenajes tapados en el roof', []);
  reads('Revisado a las 3:30, sin leaks', []);

  test('the report lists only what is whole, with its point', () {
    final v = visit(
      points: const [
        Point(id: 'a', text: 'Todo bien'),
        Point(id: 'b', text: 'Mide 18 por 12 y hace falta', pendingAction: '3 boxes of sealant'),
      ],
    );
    expect(jobDataOf(v), {
      JobKind.material: [(point: 2, words: '3 boxes of sealant')],
    });
    expect(
      summaryText(visit: v, projectName: 'X', number: 1),
      endsWith('Material: 3 boxes of sealant (point 2)'),
    );
  });

  test('the translator gets the words of the trade in English', () {
    expect(withRoofingEnglish('El rufo tiene un liqueo en el techo.'), 'El roof tiene un leak en el techo.');
  });
}
