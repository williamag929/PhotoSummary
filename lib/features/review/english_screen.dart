import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/capture.dart';
import '../../domain/english.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';
import '../capture/visit_session.dart';

/// Translates the visit and lets the person correct it. Returns true when they approve it.
class EnglishScreen extends StatefulWidget {
  const EnglishScreen({super.key, required this.session});

  final VisitSession session;

  @override
  State<EnglishScreen> createState() => _EnglishScreenState();
}

class _EnglishScreenState extends State<EnglishScreen> {
  late final AppServices _services = context.read<AppServices>();
  bool _translating = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_translate());
  }

  Future<void> _translate() async {
    final points = pointsToTranslate(widget.session.visit);
    // One list for the phone, without the empty ones.
    final texts = [
      for (final point in points) ...[point.text.trim(), point.pendingAction.trim()],
    ];
    final said = texts.where((t) => t.isNotEmpty).toList();
    try {
      final answers = said.isEmpty ? const <String>[] : await _services.translator.toEnglish(said);
      if (!mounted) return;
      var next = 0;
      final english = [for (final text in texts) text.isEmpty ? '' : answers[next++]];
      if (points.isNotEmpty) {
        await widget.session.change((visit) {
          var changed = visit;
          for (final (i, point) in points.indexed) {
            changed = changePoint(
              changed,
              point.id,
              (p) => p.copyWith(
                // A name is not translated: Rosa would become Pink.
                english: EnglishNote(
                  text: english[i * 2],
                  pendingAction: english[i * 2 + 1],
                  assignedTo: p.assignedTo,
                ),
              ),
            );
          }
          return changed;
        });
      }
      if (mounted) setState(() => _translating = false);
    } on Exception {
      if (!mounted) return;
      setState(() {
        _translating = false;
        _failed = true;
      });
    }
  }

  void _again() {
    setState(() {
      _translating = true;
      _failed = false;
    });
    unawaited(_translate());
  }

  void _approve() {
    if (widget.session.visit.points.any(englishIsMissing)) {
      return say(context, S.of(context).englishMissing);
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _change(Point point, EnglishNote Function(EnglishNote now) change) => widget.session.change(
    (visit) => changePoint(
      visit,
      point.id,
      (p) => p.copyWith(english: change(p.english ?? const EnglishNote())),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.session, builder: (context, _) => _screen(context));

  Widget _screen(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final ready = !_translating && !_failed;
    return Screen(
      canGoBack: true,
      title: _translating ? s.translating : s.checkEnglish,
      actions: [
        if (_failed)
          MainButton(label: s.tryAgain, icon: Icons.refresh, onPressed: _again)
        else if (ready)
          MainButton(label: s.approve, icon: Icons.check, onPressed: _approve),
      ],
      children: [
        if (_translating)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator(color: AppColors.ink)),
          ),
        if (_failed) Text(s.notTranslated, style: text.bodyLarge),
        if (ready)
          for (final (index, point) in widget.session.visit.points.indexed)
            if (point.english case final english?)
              Padding(
                key: ValueKey(point.id),
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Text(s.point(index + 1), style: text.titleLarge),
                    if (point.text.trim().isNotEmpty)
                      _Field(
                        original: point.text.trim(),
                        english: english.text,
                        onChanged: (t) => _change(
                          point,
                          (e) => EnglishNote(
                            text: t,
                            pendingAction: e.pendingAction,
                            assignedTo: e.assignedTo,
                          ),
                        ),
                      ),
                    if (point.pendingAction.trim().isNotEmpty)
                      _Field(
                        original: s.pending(point.pendingAction.trim()),
                        english: english.pendingAction,
                        onChanged: (t) => _change(
                          point,
                          (e) => EnglishNote(text: e.text, pendingAction: t, assignedTo: e.assignedTo),
                        ),
                      ),
                    if (point.assignedTo.trim().isNotEmpty)
                      _Field(
                        original: s.assignedLabel,
                        english: english.assignedTo,
                        onChanged: (t) => _change(
                          point,
                          (e) => EnglishNote(text: e.text, pendingAction: e.pendingAction, assignedTo: t),
                        ),
                      ),
                  ],
                ),
              ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.original, required this.english, required this.onChanged});

  final String original;
  final String english;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(original, style: text.bodyMedium!.copyWith(color: AppColors.muted)),
        TextFormField(
          initialValue: english,
          style: text.bodyLarge,
          minLines: 1,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          onChanged: onChanged,
        ),
        if (!keepsFigures(original, english))
          Text(
            S.of(context).checkFigures,
            style: text.bodyMedium!.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
          ),
      ],
    );
  }
}
