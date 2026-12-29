import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/data/media_files.dart';

void main() {
  late Directory temp;
  late MediaFiles files;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('visits');
    files = MediaFiles(Directory('${temp.path}/app'));
  });
  tearDown(() => temp.delete(recursive: true));

  Future<File> shot(int bytes) => File('${temp.path}/CAP1.JPG').writeAsBytes(List.filled(bytes, 7));

  test('the photo stays whole when the camera deletes its own', () async {
    final from = await shot(300000);
    final name = await files.keep(visitId: 'v1', mediaId: 'm1', from: from);
    await from.delete();
    expect(name, 'm1.jpg');
    expect(await files.fileOf('v1', name).length(), 300000);
  });

  test('a copy that fails leaves nothing that looks finished', () async {
    final missing = File('${temp.path}/gone.jpg');
    await expectLater(
      files.keep(visitId: 'v1', mediaId: 'm1', from: missing),
      throwsA(isA<FileSystemException>()),
    );
    expect(files.fileOf('v1', 'm1.jpg').existsSync(), isFalse);
    expect(await files.withoutRow('v1', {}), isEmpty);
  });

  test('files with no row are found and left in place', () async {
    final from = await shot(10);
    await files.keep(visitId: 'v1', mediaId: 'm1', from: from);
    await files.keep(visitId: 'v1', mediaId: 'm2', from: from);
    await files.fileOf('v1', 'report.pdf').writeAsBytes([1]);
    expect(await files.withoutRow('v1', {'m1.jpg'}), ['m2.jpg']);
    expect(files.fileOf('v1', 'm2.jpg').existsSync(), isTrue);
  });

  test('a visit with no folder has nothing to recover', () async {
    expect(await files.withoutRow('nobody', {}), isEmpty);
  });
}
