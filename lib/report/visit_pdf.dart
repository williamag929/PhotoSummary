import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/job_data.dart';
import '../domain/naming.dart';
import '../domain/visit.dart';

class PdfFonts {
  PdfFonts({required ByteData regular, required ByteData bold, required ByteData title})
    : regular = pw.Font.ttf(regular),
      bold = pw.Font.ttf(bold),
      title = pw.Font.ttf(title);

  final pw.Font regular;
  final pw.Font bold;
  final pw.Font title;
}

const _next = PdfColor.fromInt(0xFFFF6A13);
const _ink = PdfColor.fromInt(0xFF1E2725);
const _muted = PdfColor.fromInt(0xFF55605C);
const _surface = PdfColor.fromInt(0xFFE8ECEA);

const photoGap = 12.0;

/// Letter, less the margins and the column of the point's number.
const _photosWidth = 612.0 - 48 * 2 - 36;

double _ratio(pw.MemoryImage? image) {
  final width = image?.width, height = image?.height;
  return width == null || height == null || height == 0 ? 4 / 3 : width / height;
}

/// Photos in order, as large as the page allows: three upright ones side by side, otherwise two.
List<({List<int> photos, double height})> photoRows(List<double> ratios, {required double width}) {
  final rows = <({List<int> photos, double height})>[];
  var i = 0;
  while (i < ratios.length) {
    final next = ratios.skip(i).take(3).toList();
    final count = next.length == 3 && next.every((r) => r < 1) ? 3 : min(2, next.length);
    final wide = next.take(count).reduce((a, b) => a + b);
    rows.add((
      photos: [for (var n = i; n < i + count; n++) n],
      height: min(330, (width - photoGap * (count - 1)) / wide),
    ));
    i += count;
  }
  return rows;
}

Future<Uint8List> buildVisitPdf({
  required Visit visit,
  required Project project,
  required String personName,
  required int number,
  required int revision,
  required File Function(String fileName) fileOf,
  required PdfFonts fonts,
}) {
  final document = pw.Document(title: 'Service visit report, ${project.name}, ${visit.localDay}');
  final text = pw.TextStyle(
    font: fonts.regular,
    fontBold: fonts.bold,
    fontSize: 12,
    color: _ink,
    lineSpacing: 2,
  );
  final strong = text.copyWith(fontWeight: pw.FontWeight.bold);
  // copyWith keeps the first font, so the titles need a style of their own.
  pw.TextStyle title(double size, [PdfColor color = _ink]) =>
      pw.TextStyle(font: fonts.title, fontBold: fonts.title, fontSize: size, color: color);
  final quiet = text.copyWith(color: _muted);
  final kind = visit.kind == VisitKind.call ? 'Call' : 'Visit';
  final arrival = clockTime(visit.startedAt, visit.utcOffsetMinutes);
  final actions = [
    for (final (index, point) in visit.points.indexed)
      if (point.pendingAction.trim().isNotEmpty) (number: index + 1, point: point),
  ];

  pw.Widget header() => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Service visit report', style: quiet.copyWith(fontSize: 13)),
            pw.Text(project.name, style: title(36), maxLines: 3),
            if (project.address.trim().isNotEmpty) pw.Text(project.address.trim(), style: quiet),
          ],
        ),
      ),
      pw.SizedBox(width: 24),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(_longDay(visit.localDay), style: strong.copyWith(fontSize: 13)),
          if (visit.kind == VisitKind.site && visit.endedAt != null)
            pw.Text(
              '$arrival to ${clockTime(visit.endedAt!, visit.utcOffsetMinutes)}'
              '${visit.endEstimated ? ' (estimated)' : ''}',
              style: quiet,
            )
          else
            pw.Text(arrival, style: quiet),
          pw.Text('$personName, ${kind.toLowerCase()} $number', style: quiet),
          if (visit.contactName.trim().isNotEmpty)
            pw.Text('Call from ${visit.contactName.trim()}', style: quiet),
        ],
      ),
    ],
  );

  pw.Widget actionBand() => pw.Container(
    color: _next,
    padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Text(
            actions.length == 1 ? '1 action required' : '${actions.length} actions required',
            style: title(18),
          ),
        ),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final action in actions.take(12))
                pw.Text('Point ${action.number}: ${_action(action.point)}', style: strong),
              if (actions.length > 12) pw.Text('And ${actions.length - 12} more below.', style: strong),
            ],
          ),
        ),
      ],
    ),
  );

  final quantities = jobDataOf(visit);

  pw.Widget quantityTable() => pw.Container(
    color: _surface,
    padding: const pw.EdgeInsets.fromLTRB(18, 12, 18, 6),
    child: pw.Column(
      children: [
        for (final MapEntry(key: kind, value: items) in quantities.entries)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(width: 150, child: pw.Text(jobKindName(kind), style: strong)),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      for (final item in items.take(10))
                        pw.Text('Point ${item.point}: ${item.words}', style: text),
                      if (items.length > 10) pw.Text('And ${items.length - 10} more below.', style: text),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  // Null when it is gone or damaged: the report says so instead of hiding it or failing.
  pw.MemoryImage? picture(Media media) {
    try {
      return pw.MemoryImage(fileOf(media.fileName).readAsBytesSync());
    } on Object {
      return null;
    }
  }

  pw.Widget photo(Media media, pw.MemoryImage? image, double width, double height) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (image != null)
        pw.Image(image, width: width, height: height)
      else
        pw.Container(
          width: width,
          height: height,
          color: _surface,
          alignment: pw.Alignment.center,
          child: pw.Text('Photo not available', style: quiet),
        ),
      pw.SizedBox(height: 3),
      pw.Text(clockTime(media.takenAt, visit.utcOffsetMinutes), style: quiet),
    ],
  );

  List<pw.Widget> pointRows(int index, Point point) {
    final photos = [
      for (final media in point.media)
        if (media.kind == MediaKind.photo) (media: media, image: picture(media)),
    ];
    // Small pieces, so a long note or many photos can go on to the next page.
    final pieces = _pieces(point.text.trim().isEmpty ? 'No note.' : point.text.trim());
    pw.Widget row(pw.Widget child, {bool first = false, double top = 0}) => pw.Padding(
      padding: pw.EdgeInsets.only(top: top),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(width: 36, child: first ? pw.Text('$index', style: title(22, _muted)) : null),
          pw.Expanded(child: child),
        ],
      ),
    );
    return [
      for (final (i, piece) in pieces.indexed)
        row(
          pw.Text(piece, style: text.copyWith(fontSize: 13)),
          first: i == 0,
          top: i == 0 ? 22 : 0,
        ),
      if (point.pendingAction.trim().isNotEmpty)
        row(pw.Text('Action required: ${_action(point)}', style: strong.copyWith(fontSize: 13)), top: 3),
      for (final line in photoRows([for (final p in photos) _ratio(p.image)], width: _photosWidth))
        row(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final (i, index) in line.photos.indexed) ...[
                if (i > 0) pw.SizedBox(width: photoGap),
                photo(
                  photos[index].media,
                  photos[index].image,
                  line.height * _ratio(photos[index].image),
                  line.height,
                ),
              ],
            ],
          ),
          top: 9,
        ),
    ];
  }

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.fromLTRB(48, 42, 48, 30),
      maxPages: 200,
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('$kind ${visit.code}, version $revision', style: quiet),
            pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: quiet),
          ],
        ),
      ),
      build: (_) => [
        header(),
        if (actions.isNotEmpty) ...[pw.SizedBox(height: 20), actionBand()],
        if (quantities.isNotEmpty) ...[pw.SizedBox(height: actions.isEmpty ? 20 : 8), quantityTable()],
        for (final (index, point) in visit.points.indexed) ...pointRows(index + 1, point),
      ],
    ),
  );
  return document.save();
}

String _action(Point point) =>
    '${point.pendingAction.trim()}${point.assignedTo.trim().isEmpty ? '' : ' (${point.assignedTo.trim()})'}';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _longDay(String localDay) {
  final day = DateTime.parse(localDay);
  return '${_months[day.month - 1]} ${day.day}, ${day.year}';
}

List<String> _pieces(String text) {
  const most = 500;
  final pieces = <String>[];
  var rest = text;
  while (rest.length > most) {
    final space = rest.lastIndexOf(RegExp(r'\s'), most);
    final cut = space > 0 ? space : most;
    pieces.add(rest.substring(0, cut).trim());
    rest = rest.substring(cut).trim();
  }
  return [...pieces, rest];
}
