import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';
import '../start/project_picker.dart';
import 'project_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.isFirst = false});

  /// The first time, before any visit.
  final bool isFirst;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AppServices _services = context.read<AppServices>();
  late final _name = TextEditingController(text: _services.settings.personName);
  late final _email = TextEditingController(text: _services.settings.reportEmail);
  late final _words = TextEditingController(text: _services.settings.ownWords);
  late String _language = _services.settings.dictationLanguage;
  int _version = 0;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _words.dispose();
    super.dispose();
  }

  void _save() {
    final settings = _services.settings;
    settings.dictationLanguage = _language;
    settings.reportEmail = _email.text;
    settings.ownWords = _words.text;
    settings.personName = _name.text;
    if (!widget.isFirst) Navigator.of(context).pop();
  }

  Future<void> _edit(Project project) async {
    await goTo<Project>(context, ProjectScreen(project: project));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    return Screen(
      canGoBack: !widget.isFirst,
      title: widget.isFirst ? s.welcome : s.settings,
      actions: [MainButton(label: s.save, icon: Icons.check, onPressed: _save)],
      children: [
        TextField(
          controller: _name,
          style: text.bodyLarge,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: s.yourName),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _email,
          style: text.bodyLarge,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(labelText: s.reportEmail),
        ),
        const SizedBox(height: 28),
        Text(s.spokenLanguage, style: text.bodyMedium),
        const SizedBox(height: 8),
        SegmentedButton(
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, 56),
            textStyle: const TextStyle(fontFamily: 'Barlow', fontSize: 19, fontWeight: FontWeight.w600),
            foregroundColor: AppColors.ink,
            selectedForegroundColor: Colors.white,
            selectedBackgroundColor: AppColors.ink,
          ),
          segments: [
            ButtonSegment(value: 'es', label: Text(s.spanish)),
            ButtonSegment(value: 'en', label: Text(s.english)),
          ],
          selected: {_language},
          onSelectionChanged: (picked) => setState(() => _language = picked.single),
        ),
        if (!widget.isFirst) ...[
          const SizedBox(height: 28),
          TextField(
            controller: _words,
            style: text.bodyLarge,
            minLines: 2,
            maxLines: 6,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: s.ownWords,
              helperText: s.ownWordsHelp,
              helperMaxLines: 3,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 36),
          Text(s.projects, style: text.headlineLarge),
          ProjectList(key: ValueKey(_version), onPick: _edit),
        ],
      ],
    );
  }
}
