import 'package:flutter/services.dart';

import '../domain/approval.dart';
import '../domain/english.dart';
import '../domain/naming.dart';
import '../domain/visit.dart';
import '../services/services.dart';
import 'visit_pdf.dart';

/// Approves a visit: freezes this version, makes its PDF and keeps both.
Future<Report> approveVisit(AppServices services, Visit visit, {required bool inEnglish}) async {
  final blocks = approvalBlocks(visit);
  if (blocks.isNotEmpty) throw StateError('Not ready: $blocks');
  final project = (await services.projects.byId(visit.projectId!))!;
  final before = (await services.visits.reportsOf(visit.id)).firstOrNull;
  final number =
      before?.number ??
      visitNumber(
        visit,
        await services.visits.approvedOn(projectId: visit.projectId!, localDay: visit.localDay),
      );
  final revision = (before?.revision ?? 0) + 1;
  final fileName = pdfFileName(visit: visit, projectName: project.name, number: number, revision: revision);
  final pdf = await buildVisitPdf(
    visit: inEnglish ? englishVisit(visit) : visit,
    project: project,
    personName: services.settings.personName,
    number: number,
    revision: revision,
    fileOf: (name) => services.files.fileOf(visit.id, name),
    fonts: PdfFonts(
      regular: await rootBundle.load('assets/fonts/Barlow-Regular.ttf'),
      bold: await rootBundle.load('assets/fonts/Barlow-SemiBold.ttf'),
      title: await rootBundle.load('assets/fonts/BarlowSemiCondensed-Bold.ttf'),
    ),
  );
  final file = services.files.fileOf(visit.id, fileName);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(pdf, flush: true);

  final report = Report(
    id: services.newId(),
    visitId: visit.id,
    revision: revision,
    number: number,
    fileName: fileName,
    approvedAt: services.now().toUtc(),
    inEnglish: inEnglish,
  );
  await services.visits.addReport(report);
  await services.visits.save(visit.copyWith(status: VisitStatus.approved));
  return report;
}
