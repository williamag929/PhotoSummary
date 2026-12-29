import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/main_button.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';

/// Adds or changes a project. Returns it once it is saved.
class ProjectScreen extends StatefulWidget {
  const ProjectScreen({super.key, this.project});

  final Project? project;

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  late final AppServices _services = context.read<AppServices>();
  late final _name = TextEditingController(text: widget.project?.name);
  late final _address = TextEditingController(text: widget.project?.address);
  late final _company = TextEditingController(text: widget.project?.procoreCompanyId);
  late final _number = TextEditingController(text: widget.project?.procoreProjectId);
  late double? _latitude = widget.project?.latitude;
  late double? _longitude = widget.project?.longitude;
  bool _finding = false;

  @override
  void dispose() {
    for (final field in [_name, _address, _company, _number]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _place() async {
    setState(() => _finding = true);
    final fix = await _services.locator.current();
    if (!mounted) return;
    setState(() {
      _finding = false;
      _latitude = fix?.latitude ?? _latitude;
      _longitude = fix?.longitude ?? _longitude;
    });
    if (fix == null) say(context, S.of(context).noPlace);
  }

  Future<void> _save({bool archive = false}) async {
    final s = S.of(context);
    final company = _company.text.trim();
    final number = _number.text.trim();
    if (_name.text.trim().isEmpty) return say(context, s.nameNeeded);
    if (company.isEmpty != number.isEmpty) return say(context, s.bothProcore);
    final project = Project(
      id: widget.project?.id ?? _services.newId(),
      name: _name.text.trim(),
      address: _address.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      procoreCompanyId: company.isEmpty ? null : company,
      procoreProjectId: number.isEmpty ? null : number,
      archivedAt: archive ? _services.now().toUtc() : null,
    );
    await _services.projects.save(project);
    if (mounted) Navigator.of(context).pop(archive ? null : project);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget field(TextEditingController text, String label, {bool digits = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextField(
        controller: text,
        style: Theme.of(context).textTheme.bodyLarge,
        keyboardType: digits ? TextInputType.number : TextInputType.streetAddress,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
      ),
    );
    return Screen(
      canGoBack: true,
      title: widget.project?.name ?? s.newProject,
      actions: [
        MainButton(label: s.save, icon: Icons.check, onPressed: _save),
        if (widget.project != null) QuietButton(label: s.archive, onPressed: () => _save(archive: true)),
      ],
      children: [
        field(_name, s.projectName),
        field(_address, s.fullAddress),
        QuietButton(
          label: _finding
              ? s.looking
              : _latitude == null
              ? s.useThisPlace
              : s.placeSaved,
          icon: _latitude == null ? Icons.my_location : Icons.check,
          onPressed: _place,
        ),
        const SizedBox(height: 20),
        field(_company, s.procoreCompany, digits: true),
        field(_number, s.procoreProject, digits: true),
      ],
    );
  }
}
