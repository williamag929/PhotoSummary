import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/nearby.dart';
import '../../domain/visit.dart';
import '../../domain/visit_code.dart';
import '../../services/services.dart';
import '../capture/capture_screen.dart';
import '../capture/visit_session.dart';
import 'project_picker.dart';
import 'roof_sketch.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final AppServices _services = context.read<AppServices>();
  Fix? _fix;
  List<NearbyProject>? _near;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    final fix = await _services.locator.current();
    final near = fix == null
        ? const <NearbyProject>[]
        : nearbyProjects(await _services.projects.active(), latitude: fix.latitude, longitude: fix.longitude);
    if (!mounted) return;
    setState(() {
      _fix = fix;
      _near = near;
    });
  }

  Future<void> _start(Project? project) async {
    if (_starting) return;
    _starting = true;
    final now = _services.now();
    final session = VisitSession(
      _services,
      Visit(
        id: _services.newId(),
        code: newVisitCode(_services.random),
        projectId: project?.id,
        startedAt: now.toUtc(),
        utcOffsetMinutes: now.timeZoneOffset.inMinutes,
        latitude: _fix?.latitude,
        longitude: _fix?.longitude,
        accuracyMeters: _fix?.accuracyMeters,
        points: [Point(id: _services.newId())],
      ),
    );
    await session.change((visit) => visit);
    if (!mounted) return;
    await Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => CaptureScreen(session: session)));
  }

  Future<void> _pick() async {
    final project = await pickProject(context);
    if (project != null) await _start(project);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final near = _near;
    final later = QuietButton(label: s.chooseLater, onPressed: () => _start(null));

    if (near == null) {
      return Screen(
        canGoBack: true,
        title: s.looking,
        actions: [
          QuietButton(label: s.otherProject, onPressed: _pick),
          later,
        ],
        children: const [LinearProgressIndicator(color: AppColors.ink, backgroundColor: AppColors.surface)],
      );
    }
    if (near.length == 1) {
      final here = near.single;
      return Screen(
        canGoBack: true,
        above: s.hereQuestion,
        title: here.project.name,
        titleSize: 48,
        actions: [
          MainButton(label: s.yesStart, icon: Icons.arrow_forward, onPressed: () => _start(here.project)),
          Row(
            children: [
              Expanded(
                child: QuietButton(label: s.otherProject, onPressed: _pick),
              ),
              Expanded(child: later),
            ],
          ),
        ],
        children: [
          Text(s.away(here.meters.round()), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 28),
          const RoofSketch(),
        ],
      );
    }
    return Screen(
      canGoBack: true,
      title: s.whereQuestion,
      actions: [later],
      children: [
        if (near.isEmpty)
          ProjectList(onPick: _start)
        else ...[
          for (final (:project, :meters) in near)
            ProjectTile(project: project, detail: s.away(meters.round()), onTap: () => _start(project)),
          QuietButton(label: s.otherProject, onPressed: _pick),
        ],
      ],
    );
  }
}
