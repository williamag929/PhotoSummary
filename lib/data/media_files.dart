import 'dart:io';

import 'package:path/path.dart' as p;

/// Photos and audios of the visits, in the app's own folder. Nothing here deletes a finished file.
class MediaFiles {
  MediaFiles(this.root);

  final Directory root;

  static const _unfinished = '.part';

  /// Keeps a copy and returns its name. The name appears only once the whole file is on disk,
  /// so a phone that dies halfway leaves no photo that looks finished and is not.
  Future<String> keep({required String visitId, required String mediaId, required File from}) async {
    final name = '$mediaId${p.extension(from.path).toLowerCase()}';
    final to = fileOf(visitId, name);
    await to.parent.create(recursive: true);
    final part = File('${to.path}$_unfinished');
    final out = await part.open(mode: FileMode.write);
    try {
      await for (final bytes in from.openRead()) {
        await out.writeFrom(bytes);
      }
      await out.flush();
    } finally {
      await out.close();
    }
    await part.rename(to.path);
    return name;
  }

  File fileOf(String visitId, String fileName) => File(p.join(root.path, 'visits', visitId, fileName));

  /// Files that were kept but whose row was never written, by name.
  Future<List<String>> withoutRow(String visitId, Set<String> known) async {
    final directory = Directory(p.join(root.path, 'visits', visitId));
    if (!directory.existsSync()) return const [];
    final names = await directory
        .list()
        .where((entry) => entry is File)
        .map((entry) => p.basename(entry.path))
        .where((name) => !name.endsWith(_unfinished) && p.extension(name) != '.pdf' && !known.contains(name))
        .toList();
    return names..sort();
  }
}
