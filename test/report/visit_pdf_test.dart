import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:service_visits/report/visit_pdf.dart';

import '../domain/fixtures.dart';

void main() {
  ByteData font(String name) => ByteData.sublistView(File('assets/fonts/$name.ttf').readAsBytesSync());
  // The smallest JPEG there is would do; an icon of the app is a real picture that is always here.
  final picture = File('ios/Runner/Assets.xcassets/AppIcon.appiconset').path
      .let((path) => Directory(path).listSync().whereType<File>().firstWhere((f) => f.path.endsWith('.png')));

  Future<Uint8List> make(Visit v, {File Function(String)? fileOf}) => buildVisitPdf(
    visit: v,
    project: varick,
    personName: 'Luis Peña',
    number: 1,
    revision: 1,
    fileOf: fileOf ?? (_) => picture,
    fonts: PdfFonts(
      regular: font('Barlow-Regular'),
      bold: font('Barlow-SemiBold'),
      title: font('BarlowSemiCondensed-Bold'),
    ),
  );

  bool isPdf(Uint8List bytes) => String.fromCharCodes(bytes.take(5)) == '%PDF-';
  Visit withPhotos(int n) => visit(
    points: [
      Point(id: 'a', text: 'Ok', media: [for (var i = 0; i < n; i++) photo('$i')]),
    ],
  );

  test('with no photos, one and thirty', () async {
    for (final n in [0, 1, 30]) {
      expect(isPdf(await make(withPhotos(n))), isTrue);
    }
  });

  test('a photo that is gone or damaged does not stop the report', () async {
    final damaged = File('${Directory.systemTemp.createTempSync().path}/bad.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    expect(isPdf(await make(withPhotos(2), fileOf: (_) => File('/nowhere.jpg'))), isTrue);
    expect(isPdf(await make(withPhotos(2), fileOf: (_) => damaged)), isTrue);
  });

  test('very long notes and many pending actions go on to other pages', () async {
    final v = visit(
      points: [
        Point(id: 'a', text: 'Está levantada la membrana, señor Núñez. ' * 400),
        Point(id: 'b', text: 'x' * 5000),
        for (var i = 0; i < 40; i++) Point(id: '$i', text: 'Punto', pendingAction: 'Reparar “coping” – 18″'),
      ],
    );
    expect(isPdf(await make(v)), isTrue);
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);

  test('photos fill the width, keep their order and are never tiny', () {
    const upright = 9 / 16, wide = 16 / 9;
    List<List<int>> order(List<double> ratios) => [
      for (final row in photoRows(ratios, width: 480)) row.photos,
    ];
    expect(order([upright, upright, upright, upright, upright]), [
      [0, 1, 2],
      [3, 4],
    ]);
    expect(order([upright, wide, wide]), [
      [0, 1],
      [2],
    ]);
    expect(photoRows([upright, upright], width: 480).single.height, 330);
    expect(photoRows([upright, upright, upright], width: 480).single.height, closeTo(270, 1));
    expect(photoRows([wide], width: 480).single.height, closeTo(270, 1));
    expect(photoRows(const [], width: 480), isEmpty);
  });
}
