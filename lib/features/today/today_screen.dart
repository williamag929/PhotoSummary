import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/capture.dart';
import '../../domain/naming.dart';
import '../../domain/visit.dart';
import '../../domain/visit_code.dart';
import '../../services/services.dart';
import '../capture/capture_screen.dart';
import '../capture/visit_session.dart';
import '../review/review_screen.dart';
import '../send/send_screen.dart';
import '../settings/settings_screen.dart';
import '../start/start_screen.dart';

typedef _Row = ({Visit visit, String project, Report? report});

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with WidgetsBindingObserver {
  late final AppServices _services = context.read<AppServices>();
  List<_Row> _rows = const [];
  int _today = 0;
  Visit? _open;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The phone may have slept through midnight.
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final now = _services.now();
    final day = DateTime(now.year, now.month, now.day).toIso8601String().substring(0, 10);
    final today = await _services.visits.onDay(day);
    final open = await _services.visits.open();
    final waiting = [for (final w in await _services.visits.waitingToSend()) w.visit];
    // Older visits stay in sight until they go out.
    final older = [
      if (open != null && open.localDay != day) open,
      ...waiting.where((v) => v.localDay != day),
    ];
    final rows = <_Row>[];
    for (final visit in [...older, ...today]) {
      final project = visit.projectId == null ? null : await _services.projects.byId(visit.projectId!);
      final report = (await _services.visits.reportsOf(visit.id)).firstOrNull;
      rows.add((visit: visit, project: project?.name ?? '', report: report));
    }
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _today = today.length;
      _open = open;
    });
  }

  Future<void> _go(Widget screen) async {
    await goTo<void>(context, screen);
    await _load();
  }

  Future<void> _continue(Visit visit) async {
    final session = VisitSession(_services, visit);
    await session.recover();
    if (!mounted) return;
    final last = lastCaptureAt(session.visit);
    final forgotten = _services.now().difference(last) > const Duration(hours: 3);
    if (forgotten && await _askToClose(session.visit, last)) {
      await session.close(at: last);
      if (mounted) await _go(ReviewScreen(session: session));
      return;
    }
    if (mounted) await _go(CaptureScreen(session: session));
  }

  Future<bool> _askToClose(Visit visit, DateTime last) async {
    final s = S.of(context);
    final project = visit.projectId == null ? null : await _services.projects.byId(visit.projectId!);
    if (!mounted) return false;
    String time(DateTime at) => clockTime(at, visit.utcOffsetMinutes);
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            content: Text(
              s.leftOpen(project?.name ?? s.noProject, time(visit.startedAt)),
              style: Theme.of(dialog).textTheme.bodyLarge,
            ),
            actionsOverflowDirection: VerticalDirection.down,
            actions: [
              QuietButton(label: s.keepGoing, onPressed: () => Navigator.pop(dialog, false)),
              QuietButton(label: s.closeAt(time(last)), onPressed: () => Navigator.pop(dialog, true)),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _openRow(_Row row) => switch (row.visit.status) {
    VisitStatus.capturing => _continue(row.visit),
    VisitStatus.review => _go(ReviewScreen(session: VisitSession(_services, row.visit))),
    VisitStatus.approved => _go(SendScreen(visit: row.visit, report: row.report!)),
  };

  Future<void> _call() {
    final now = _services.now();
    final call = Visit(
      id: _services.newId(),
      code: newVisitCode(_services.random),
      kind: VisitKind.call,
      startedAt: now.toUtc(),
      utcOffsetMinutes: now.timeZoneOffset.inMinutes,
      status: VisitStatus.review,
      points: [Point(id: _services.newId())],
    );
    return _go(ReviewScreen(session: VisitSession(_services, call)));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final open = _open;
    return Screen(
      above: MaterialLocalizations.of(context).formatFullDate(_services.now()),
      title: s.visitsToday(_today),
      titleSize: 48,
      trailing: IconButton(
        tooltip: s.settings,
        iconSize: 28,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () => _go(const SettingsScreen()),
        icon: const Icon(Icons.menu, color: AppColors.ink),
      ),
      actions: [
        MainButton(
          label: open == null ? s.startVisit : s.continueVisit,
          icon: open == null ? Icons.place_outlined : Icons.arrow_forward,
          onPressed: () => open == null ? _go(const StartScreen()) : _continue(open),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: QuietButton(label: s.callNote, icon: Icons.phone_outlined, onPressed: _call),
        ),
      ],
      children: [
        if (_rows.isEmpty) Text(s.noVisits, style: text.bodyLarge!.copyWith(color: AppColors.muted)),
        for (final row in _rows) _VisitRow(row: row, onTap: () => _openRow(row)),
      ],
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.row, required this.onTap});

  final _Row row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final visit = row.visit;
    final status = switch (visit.status) {
      VisitStatus.capturing => s.inProgress,
      VisitStatus.review => s.toReview,
      VisitStatus.approved => row.report?.emailedAt == null ? s.toSend : s.sent,
    };
    final done = status == s.sent;
    final at = visit.startedAt.toUtc().add(Duration(minutes: visit.utcOffsetMinutes));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              child: Text(
                MaterialLocalizations.of(context)
                    .formatTimeOfDay(TimeOfDay(hour: at.hour, minute: at.minute)),
                style: text.bodyMedium,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(row.project.isEmpty ? s.noProject : row.project, style: text.titleLarge),
                  Row(
                    spacing: 8,
                    children: [
                      if (!done)
                        const SizedBox.square(dimension: 12, child: ColoredBox(color: AppColors.next)),
                      Flexible(
                        child: Text(
                          visit.kind == VisitKind.call ? '${s.call}. $status' : status,
                          style: done
                              ? text.bodyMedium
                              : text.bodyMedium!.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!done) const Icon(Icons.chevron_right, color: AppColors.ink, size: 28),
          ],
        ),
      ),
    );
  }
}
