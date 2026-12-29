import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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
  final strong = text.copyWith(font: fonts.bold);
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
            pw.Text(
              project.name,
              style: text.copyWith(font: fonts.title, fontSize: 36, lineSpacing: 0),
              maxLines: 3,
            ),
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
            style: text.copyWith(font: fonts.title, fontSize: 18, lineSpacing: 0),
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

  pw.Widget photo(Media media) {
    pw.Widget picture;
    try {
      picture = pw.Image(pw.MemoryImage(fileOf(media.fileName).readAsBytesSync()), fit: pw.BoxFit.contain);
    } on Object {
      // Gone or damaged: the report says so instead of hiding it or failing.
      picture = pw.Center(child: pw.Text('Photo not available', style: quiet));
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(height: 160, width: double.infinity, color: _surface, child: picture),
        pw.SizedBox(height: 3),
        pw.Text(clockTime(media.takenAt, visit.utcOffsetMinutes), style: quiet),
      ],
    );
  }

  List<pw.Widget> pointRows(int index, Point point) {
    final photos = point.media.where((m) => m.kind == MediaKind.photo).toList();
    // Small pieces, so a long note or many photos can go on to the next page.
    final pieces = _pieces(point.text.trim().isEmpty ? 'No note.' : point.text.trim());
    pw.Widget row(pw.Widget child, {bool first = false, double top = 0}) => pw.Padding(
      padding: pw.EdgeInsets.only(top: top),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 36,
            child: first
                ? pw.Text(
                    '$index',
                    style: text.copyWith(font: fonts.title, fontSize: 22, color: _muted),
                  )
                : null,
          ),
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
      for (var i = 0; i < photos.length; i += 2)
        row(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: photo(photos[i])),
              pw.SizedBox(width: 12),
              pw.Expanded(child: i + 1 < photos.length ? photo(photos[i + 1]) : pw.SizedBox()),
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
