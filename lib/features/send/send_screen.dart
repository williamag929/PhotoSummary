import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/english.dart';
import '../../domain/naming.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';
import '../capture/visit_session.dart';
import '../review/review_screen.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({super.key, required this.visit, required this.report});

  final Visit visit;
  final Report report;

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  late final AppServices _services = context.read<AppServices>();
  Project? _project;

  Visit get _visit => widget.visit;
  Report get _report => widget.report;

  @override
  void initState() {
    super.initState();
    _services.projects.byId(_visit.projectId!).then((project) {
      if (mounted) setState(() => _project = project);
    });
  }

  String _subject(Project project) => emailSubject(
    visit: _visit,
    project: project,
    number: _report.number,
    revision: _report.revision,
    notesInEnglish: _report.inEnglish,
  );

  Future<void> _send() async {
    final project = _project;
    if (project == null) return;
    final opened = await _services.mail.open(
      to: _services.settings.reportEmail,
      subject: _subject(project),
      body: summaryText(
        visit: _report.inEnglish ? englishVisit(_visit) : _visit,
        projectName: project.name,
        number: _report.number,
      ),
      attachment: _services.files.fileOf(_visit.id, _report.fileName),
    );
    if (!mounted) return;
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: _subject(project)));
      if (!mounted) return;
      final s = S.of(context);
      final share = await _ask(s.noMail, yes: s.sharePdf, no: s.cancel);
      if (!share) return;
      await _share();
    }
    await _confirm();
  }

  Future<void> _share() async {
    final project = _project;
    if (project == null) return;
    await _services.mail.share(
      file: _services.files.fileOf(_visit.id, _report.fileName),
      subject: _subject(project),
    );
  }

  /// The phone never says whether the email went out, so the person does.
  Future<void> _confirm() async {
    if (!mounted) return;
    final s = S.of(context);
    if (!await _ask(s.didYouSend, yes: s.yesSent, no: s.notYet)) return;
    await _services.visits.markEmailed(_report.id, _services.now().toUtc());
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _ask(String question, {required String yes, required String no}) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(question, style: Theme.of(dialog).textTheme.bodyLarge),
          actions: [
            QuietButton(label: no, onPressed: () => Navigator.pop(dialog, false)),
            QuietButton(label: yes, onPressed: () => Navigator.pop(dialog, true)),
          ],
        ),
      ) ??
      false;

  Future<void> _fix() async {
    final session = VisitSession(_services, _visit);
    await session.change((visit) => visit.copyWith(status: VisitStatus.review));
    if (!mounted) return;
    await Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => ReviewScreen(session: session)));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final project = _project;
    final toProcore = project != null && !_subject(project).contains('PC:none');
    final sent = _report.emailedAt != null;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(label, style: text.bodyLarge!.copyWith(color: AppColors.muted)),
          ),
          Expanded(child: Text(value, style: text.labelLarge)),
        ],
      ),
    );
    return Screen(
      above: project?.name ?? '',
      title: sent ? s.sent : s.reportReady,
      canGoBack: true,
      actions: [
        MainButton(label: s.openMail, icon: Icons.mail_outline, isNext: !sent, onPressed: _send),
        QuietButton(label: sent ? s.back : s.sendLater, onPressed: () => Navigator.of(context).pop()),
      ],
      children: [
        Semantics(
          button: true,
          label: s.sharePdf,
          child: GestureDetector(onTap: _share, child: const _PdfPicture()),
        ),
        const SizedBox(height: 28),
        line(s.to, _services.settings.reportEmail),
        line(s.language, _report.inEnglish ? s.english : s.spanish),
        line('Procore', toProcore ? s.goesToProcore : s.emailOnly),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            QuietButton(label: s.fix, icon: Icons.edit_outlined, onPressed: _fix),
            QuietButton(label: s.sharePdf, icon: Icons.ios_share, onPressed: _share),
          ],
        ),
      ],
    );
  }
}

/// A sketch of the first page, not the page itself.
class _PdfPicture extends StatelessWidget {
  const _PdfPicture();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height, Color color) => SizedBox(
      width: width,
      height: height,
      child: ColoredBox(color: color),
    );
    const line = Color(0xFFCBD2CF);
    return Container(
      height: 200,
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 190,
        height: 176,
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            bar(110, 14, AppColors.ink),
            bar(80, 6, line),
            bar(158, 22, AppColors.next),
            bar(140, 6, line),
            Expanded(
              child: Row(
                spacing: 6,
                children: [
                  Expanded(child: Container(color: const Color(0xFFB4BDB9))),
                  Expanded(child: Container(color: const Color(0xFF8F9A96))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
