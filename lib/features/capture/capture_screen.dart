import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';
import '../review/review_screen.dart';
import 'visit_session.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, required this.session});

  final VisitSession session;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with WidgetsBindingObserver {
  late final AppServices _services = context.read<AppServices>();
  late final VisitSession _session = widget.session;
  String? _project;

  /// Null while the camera opens.
  bool? _hasCamera;
  bool _shooting = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_openCamera());
    unawaited(_nameProject());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_services.camera.close());
    unawaited(_session.stopTalking());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_session.stopTalking());
      unawaited(_services.camera.close());
      setState(() => _hasCamera = null);
    } else if (state == AppLifecycleState.resumed && _hasCamera != true) {
      unawaited(_openCamera());
    }
  }

  Future<void> _openCamera() async {
    final works = await _services.camera.open();
    if (mounted) setState(() => _hasCamera = works);
  }

  Future<void> _nameProject() async {
    final id = _session.visit.projectId;
    final project = id == null ? null : await _services.projects.byId(id);
    if (mounted) setState(() => _project = project?.name);
  }

  /// Runs an action and says so when what it had to keep could not be kept.
  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      if (mounted) say(context, S.of(context).notSaved);
    }
  }

  Future<void> _shoot() async {
    if (_shooting || _hasCamera != true) return;
    setState(() => _shooting = true);
    await _try(() async {
      final pointId = _session.openPoint.id;
      await _session.addPhoto(await _services.camera.take(), toPointId: pointId);
      unawaited(HapticFeedback.mediumImpact());
    });
    if (mounted) setState(() => _shooting = false);
  }

  Future<void> _talk() => _try(() async {
    if (_session.talking != Talking.no) {
      await _session.stopTalking();
      unawaited(HapticFeedback.mediumImpact());
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    if (!await _session.startTalking() && mounted) say(context, S.of(context).noMicrophone);
  });

  Future<void> _write() async {
    await _session.stopTalking();
    if (!mounted) return;
    await editPoint(context, _session, _session.openPoint, onlyNote: true);
  }

  Future<void> _close() => _try(() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _session.close();
    } finally {
      _leaving = false;
    }
    if (!mounted) return;
    await Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => ReviewScreen(session: _session)));
  });

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: AppColors.ink,
      body: ListenableBuilder(listenable: _session, builder: (context, _) => _screen(context)),
    ),
  );

  Widget _screen(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white);
    final point = _session.openPoint;
    final photos = point.media.where((m) => m.kind == MediaKind.photo).toList();
    final talking = _session.talking != Talking.no;
    final words = switch (_session.talking) {
      Talking.recording => s.recording,
      Talking.dictating => point.text.isEmpty ? s.listening : point.text,
      Talking.no => '',
    };
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _project ?? s.noProject,
                        style: text.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(s.point(_session.visit.points.length), style: text.displayMedium),
                    ],
                  ),
                ),
                QuietButton(label: s.closeVisit, color: Colors.white, onPressed: _close),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_hasCamera == true)
                  _services.camera.preview()
                else if (_hasCamera == false)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(s.noCamera, style: text.bodyLarge),
                    ),
                  ),
                if (talking)
                  Align(
                    alignment: Alignment.topCenter,
                    child: ColoredBox(
                      color: AppColors.ink,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 130, minWidth: double.infinity),
                          // The newest words stay in sight.
                          child: SingleChildScrollView(
                            reverse: true,
                            child: Text(words, style: text.bodyLarge!.copyWith(fontSize: 22)),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (photos.isNotEmpty || point.text.isNotEmpty)
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 16,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final photo in photos.skip(photos.length > 2 ? photos.length - 2 : 0))
                          PhotoThumb(visitId: _session.visit.id, photo: photo, border: true),
                        Flexible(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.ink,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: Text(
                                s.captured(photos.length, point.text.isNotEmpty),
                                style: text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: _BigButton(
                    label: s.photo,
                    icon: Icons.photo_camera_outlined,
                    color: AppColors.next,
                    onPressed: _hasCamera == true ? _shoot : null,
                  ),
                ),
                Expanded(
                  child: _BigButton(
                    label: talking ? s.stop : s.talk,
                    icon: talking ? Icons.graphic_eq : Icons.mic_none,
                    color: Colors.white,
                    onPressed: _talk,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: QuietButton(label: s.write, color: Colors.white, onPressed: _write),
                ),
                Expanded(
                  flex: 3,
                  child: QuietButton(
                    label: s.nextPoint,
                    icon: Icons.chevron_right,
                    iconAfter: true,
                    color: Colors.white,
                    onPressed: () => _try(_session.goToNextPoint),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.icon, required this.color, required this.onPressed});

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: AppColors.ink,
      disabledBackgroundColor: AppColors.muted,
      minimumSize: const Size.fromHeight(144),
      padding: const EdgeInsets.all(8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: Theme.of(context).textTheme.headlineLarge,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Icon(icon, size: 52),
        FittedBox(child: Text(label)),
      ],
    ),
  );
}
