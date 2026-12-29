import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/screen.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../domain/visit.dart';
import '../../services/services.dart';
import '../settings/project_screen.dart';

Future<Project?> pickProject(BuildContext context) => goTo<Project>(
  context,
  Builder(
    builder: (context) => Screen(
      canGoBack: true,
      title: S.of(context).chooseProject,
      children: [ProjectList(onPick: (project) => Navigator.of(context).pop(project))],
    ),
  ),
);

/// Active projects, the last visited first, and a way to add one.
class ProjectList extends StatefulWidget {
  const ProjectList({super.key, required this.onPick});

  final void Function(Project) onPick;

  @override
  State<ProjectList> createState() => _ProjectListState();
}

class _ProjectListState extends State<ProjectList> {
  late Future<List<Project>> _projects = context.read<AppServices>().projects.active();

  Future<void> _add() async {
    final added = await goTo<Project>(context, const ProjectScreen());
    if (!mounted) return;
    if (added != null) return widget.onPick(added);
    setState(() => _projects = context.read<AppServices>().projects.active());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _projects,
    builder: (context, found) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final project in found.data ?? const <Project>[])
          ProjectTile(project: project, detail: project.address, onTap: () => widget.onPick(project)),
        QuietButton(label: S.of(context).newProject, icon: Icons.add, onPressed: _add),
      ],
    ),
  );
}

class ProjectTile extends StatelessWidget {
  const ProjectTile({super.key, required this.project, required this.detail, required this.onTap});

  final Project project;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(project.name, style: text.titleLarge),
                  if (detail.isNotEmpty) Text(detail, style: text.bodyMedium),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink, size: 28),
          ],
        ),
      ),
    );
  }
}
