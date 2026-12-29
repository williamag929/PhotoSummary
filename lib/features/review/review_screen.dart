import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/approval.dart';
import '../../domain/capture.dart';
import '../../domain/english.dart';
import '../../domain/job_data.dart';
import '../../domain/naming.dart';
import '../../domain/visit.dart';
import '../../report/report_maker.dart';
import '../../services/services.dart';
import '../capture/visit_session.dart';
import '../send/send_screen.dart';
import '../start/project_picker.dart';
import 'english_screen.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.session});

  final VisitSession session;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final AppServices _services = context.read<AppServices>();
  late final VisitSession _session = widget.session;
  late final _caller = TextEditingController(text: _session.visit.contactName);
  Project? _project;
  bool _approving = false;
  bool _canTranslate = false;

  bool get _spokenInEnglish => _services.settings.dictationLanguage == 'en';
  bool get _translates => _canTranslate && !_spokenInEnglish && _services.settings.reportInEnglish;

  @override
  void initState() {
    super.initState();
    unawaited(_readProject());
    _services.translator.available().then((can) {
      if (mounted) setState(() => _canTranslate = can);
    });
  }

  @override
  void dispose() {
    unawaited(_session.stopTalking());
    _caller.dispose();
    super.dispose();
  }

  Future<void> _readProject() async {
    final id = _session.visit.projectId;
    final project = id == null ? null : await _services.projects.byId(id);
    if (mounted) setState(() => _project = project);
  }

  Future<void> _pickProject() async {
    final picked = await pickProject(context);
    if (picked == null) return;
    await _session.change((visit) => visit.copyWith(projectId: picked.id));
    await _readProject();
  }

  Future<void> _talk(Point point) async {
    if (_session.talking != Talking.no) return _session.stopTalking();
    if (!await _session.startTalking(pointId: point.id) && mounted) say(context, S.of(context).noMicrophone);
  }

  Future<void> _approve() async {
    final s = S.of(context);
    await _session.stopTalking();
    if (!mounted) return;
    final blocks = approvalBlocks(_session.visit);
    if (blocks.contains(ApprovalBlock.noProject)) return _pickProject();
    if (blocks.contains(ApprovalBlock.audioNotWritten)) return say(context, s.writeAudioFirst);
    if (blocks.isNotEmpty) return say(context, s.addSomething);
    final translates = _translates;
    if (translates && pointsWithWords(_session.visit).isNotEmpty) {
      final approved = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => EnglishScreen(session: _session)));
      if (approved != true || !mounted) return;
    }
    setState(() => _approving = true);
    try {
      await _session.change(
        (visit) => visit.copyWith(points: visit.points.where((p) => !p.isEmpty).toList()),
      );
      final report = await approveVisit(_services, _session.visit, inEnglish: translates || _spokenInEnglish);
      if (!mounted) return;
      final visit = _session.visit.copyWith(status: VisitStatus.approved);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SendScreen(visit: visit, report: report),
        ),
      );
    } on Exception {
      if (!mounted) return;
      setState(() => _approving = false);
      say(context, s.notSaved);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _session, builder: (context, _) => _screen(context));

  Widget _screen(BuildContext context) {
    final s = S.of(context);
    final visit = _session.visit;
    final blocks = approvalBlocks(visit);
    final silent = pointsWithoutNote(visit);
    final isCall = visit.kind == VisitKind.call;
    final title = blocks.contains(ApprovalBlock.noProject)
        ? s.projectMissing
        : blocks.contains(ApprovalBlock.audioNotWritten)
        ? s.audioMissing
        : blocks.contains(ApprovalBlock.nothingCaptured)
        ? (isCall ? s.notesMissing(1) : s.nothingYet)
        : silent.isNotEmpty
        ? s.notesMissing(silent.length)
        : s.readyToApprove;
    // Only the first thing missing is orange.
    final needsProject = blocks.contains(ApprovalBlock.noProject);
    final waitingAudio = visit.points.indexWhere((p) => p.media.any((m) => m.needsWriting)) + 1;
    final nextPoint = needsProject
        ? 0
        : waitingAudio > 0
        ? waitingAudio
        : silent.firstOrNull ?? 0;
    final ready = !needsProject && nextPoint == 0 && blocks.isEmpty;
    final time = clockTime(visit.startedAt, visit.utcOffsetMinutes);

    return PopScope(
      canPop: !_approving,
      child: Screen(
        canGoBack: true,
        above: visit.endedAt == null
            ? '${isCall ? s.call : ''} $time'.trim()
            : '$time – ${clockTime(visit.endedAt!, visit.utcOffsetMinutes)}',
        title: title,
        actions: [
          if (_approving)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 16,
              children: [
                const CircularProgressIndicator(color: AppColors.ink),
                Text(s.makingPdf, style: Theme.of(context).textTheme.labelLarge),
              ],
            )
          else
            MainButton(
              label: blocks.isEmpty && silent.isNotEmpty ? s.approveWithout(silent.length) : s.approve,
              icon: Icons.check,
              isNext: ready,
              onPressed: _approve,
            ),
        ],
        children: [
          if (needsProject)
            FilledButton(
              onPressed: _pickProject,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.next,
                foregroundColor: AppColors.ink,
                minimumSize: const Size.fromHeight(64),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: Theme.of(context).textTheme.titleLarge,
              ),
              child: Text(s.chooseProject),
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-12, 0),
                child: QuietButton(
                  label: _project?.name ?? '',
                  icon: Icons.place_outlined,
                  onPressed: _pickProject,
                ),
              ),
            ),
          if (isCall)
            TextField(
              controller: _caller,
              style: Theme.of(context).textTheme.bodyLarge,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.whoCalled),
              onChanged: (name) => _session.change((v) => v.copyWith(contactName: name)),
            ),
          if (_canTranslate && !_spokenInEnglish)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.reportInEnglish, style: Theme.of(context).textTheme.bodyLarge),
              value: _services.settings.reportInEnglish,
              activeTrackColor: AppColors.ink,
              onChanged: (on) => setState(() => _services.settings.reportInEnglish = on),
            ),
          const SizedBox(height: 12),
          for (final (index, point) in visit.points.indexed)
            _PointRow(
              number: index + 1,
              point: point,
              session: _session,
              isNext: index + 1 == nextPoint,
              onTalk: () => _talk(point),
            ),
        ],
      ),
    );
  }
}

class _PointRow extends StatelessWidget {
  const _PointRow({
    required this.number,
    required this.point,
    required this.session,
    required this.isNext,
    required this.onTalk,
  });

  final int number;
  final Point point;
  final VisitSession session;
  final bool isNext;
  final VoidCallback onTalk;

  Future<void> _move(BuildContext context, Media photo) async {
    final s = S.of(context);
    final points = session.visit.points;
    if (points.length < 2) return;
    final to = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Text(s.movePhoto, style: Theme.of(sheet).textTheme.headlineLarge),
            const SizedBox(height: 12),
            for (final (index, other) in points.indexed)
              if (other.id != point.id)
                Align(
                  alignment: Alignment.centerLeft,
                  child: QuietButton(
                    label: s.point(index + 1),
                    onPressed: () => Navigator.pop(sheet, other.id),
                  ),
                ),
          ],
        ),
      ),
    );
    if (to != null) await session.change((v) => moveMedia(v, mediaId: photo.id, toPointId: to));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final talkingHere = session.talking != Talking.no && session.talkingPointId == point.id;
    final silent = point.text.trim().isEmpty;
    final voices = point.media.where((m) => m.kind == MediaKind.audio);
    final data = jobData(point);
    return ColoredBox(
      color: isNext ? AppColors.surface : Colors.transparent,
      child: InkWell(
        onTap: () => editPoint(context, session, point),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 16, horizontal: isNext ? 12 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                child: Text(
                  '$number',
                  style: text.headlineLarge!.copyWith(fontSize: 28, color: AppColors.muted),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Text(
                      silent ? (talkingHere ? s.listening : s.whatDidYouSee) : point.text,
                      style: silent ? text.bodyLarge!.copyWith(fontWeight: FontWeight.w700) : text.bodyLarge,
                    ),
                    if (point.pendingAction.isNotEmpty)
                      Text(
                        s.pending(
                          point.assignedTo.isEmpty
                              ? point.pendingAction
                              : '${point.pendingAction} (${point.assignedTo})',
                        ),
                        style: text.bodyMedium!.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                      ),
                    if (data.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          for (final item in data)
                            Text(
                              item.isWhole
                                  ? '${s.jobData(item.kind)}: ${item.words}'
                                  : s.jobDataMissing(item.kind, item.words),
                              style: text.bodyMedium!.copyWith(
                                color: item.isWhole ? AppColors.muted : AppColors.ink,
                                fontWeight: item.isWhole ? null : FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final photo in point.media.where((m) => m.kind == MediaKind.photo))
                          InkWell(
                            onTap: () => _move(context, photo),
                            child: PhotoThumb(visitId: session.visit.id, photo: photo),
                          ),
                      ],
                    ),
                    for (final audio in voices) _AudioButton(visitId: session.visit.id, audio: audio),
                    if (silent || talkingHere)
                      FilledButton.icon(
                        onPressed: onTalk,
                        icon: Icon(talkingHere ? Icons.graphic_eq : Icons.mic_none, size: 24),
                        label: Text(talkingHere ? s.stop : s.talk),
                        style: FilledButton.styleFrom(
                          backgroundColor: isNext ? AppColors.next : AppColors.surface,
                          foregroundColor: AppColors.ink,
                          minimumSize: const Size(140, 56),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          textStyle: text.titleLarge,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioButton extends StatefulWidget {
  const _AudioButton({required this.visitId, required this.audio});

  final String visitId;
  final Media audio;

  @override
  State<_AudioButton> createState() => _AudioButtonState();
}

class _AudioButtonState extends State<_AudioButton> {
  final _player = AudioPlayer();

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => QuietButton(
    label: S.of(context).listen,
    icon: Icons.play_arrow,
    onPressed: () {
      final file = context.read<AppServices>().files.fileOf(widget.visitId, widget.audio.fileName);
      unawaited(_player.play(DeviceFileSource(file.path)));
    },
  );
}

class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.visitId, required this.photo, this.border = false});

  final String visitId;
  final Media photo;
  final bool border;

  @override
  Widget build(BuildContext context) => Container(
    width: 60,
    height: 60,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(6)),
    foregroundDecoration: border
        ? BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(6),
          )
        : null,
    child: Image.file(
      context.read<AppServices>().files.fileOf(visitId, photo.fileName),
      fit: BoxFit.cover,
      cacheWidth: 180,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    ),
  );
}

/// Writes or corrects a point. Pressing Done says that its audios are written down.
Future<void> editPoint(BuildContext context, VisitSession session, Point point, {bool onlyNote = false}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PointEditor(session: session, point: point, onlyNote: onlyNote),
    );

class _PointEditor extends StatefulWidget {
  const _PointEditor({required this.session, required this.point, required this.onlyNote});

  final VisitSession session;
  final Point point;
  final bool onlyNote;

  @override
  State<_PointEditor> createState() => _PointEditorState();
}

class _PointEditorState extends State<_PointEditor> {
  late final _note = TextEditingController(text: widget.point.text);
  late final _pending = TextEditingController(text: widget.point.pendingAction);
  late final _who = TextEditingController(text: widget.point.assignedTo);

  @override
  void dispose() {
    _note.dispose();
    _pending.dispose();
    _who.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final services = context.read<AppServices>();
    final note = _note.text.trim();
    await widget.session.change(
      (visit) => changePoint(
        visit,
        widget.point.id,
        (point) => point.copyWith(
          text: note,
          notedAt: services.now().toUtc(),
          pendingAction: _pending.text.trim(),
          assignedTo: _who.text.trim(),
          media: [
            for (final m in point.media)
              m.needsWriting && note.isNotEmpty && !widget.onlyNote
                  ? Media(id: m.id, kind: m.kind, fileName: m.fileName, takenAt: m.takenAt)
                  : m,
          ],
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addPhotos() async {
    final picked = await ImagePicker().pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    for (final photo in picked) {
      await widget.session.addPhoto(File(photo.path), toPointId: widget.point.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    Widget field(TextEditingController controller, String label, {int lines = 1, bool focus = false}) =>
        TextField(
          controller: controller,
          autofocus: focus,
          style: text.bodyLarge,
          minLines: lines,
          maxLines: lines == 1 ? 2 : 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          field(_note, s.noteLabel, lines: 3, focus: widget.onlyNote || widget.point.text.isEmpty),
          if (!widget.onlyNote) ...[
            field(_pending, s.pendingLabel),
            field(_who, s.assignedLabel),
            Align(
              alignment: Alignment.centerLeft,
              child: QuietButton(
                label: s.addPhotos,
                icon: Icons.photo_library_outlined,
                onPressed: _addPhotos,
              ),
            ),
          ],
          MainButton(label: s.done, icon: Icons.check, onPressed: _save),
        ],
      ),
    );
  }
}
