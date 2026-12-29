import 'package:flutter/material.dart';

import 'strings.dart';
import 'theme.dart';

/// One margin, the title at the top left and the actions within reach of the thumb.
class Screen extends StatelessWidget {
  const Screen({
    super.key,
    this.above,
    required this.title,
    required this.children,
    this.actions = const [],
    this.trailing,
    this.canGoBack = false,
    this.titleSize,
  });

  final String? above;
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  final Widget? trailing;
  final bool canGoBack;
  final double? titleSize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                children: [
                  if (canGoBack || trailing != null)
                    Row(
                      children: [
                        if (canGoBack)
                          Transform.translate(
                            offset: const Offset(-12, 0),
                            child: IconButton(
                              tooltip: S.of(context).back,
                              iconSize: 28,
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.ink),
                            ),
                          )
                        else if (above != null)
                          Expanded(child: Text(above!, style: text.bodyMedium)),
                        if (canGoBack) const Spacer(),
                        ?trailing,
                      ],
                    ),
                  if (above != null && (canGoBack || trailing == null)) Text(above!, style: text.bodyMedium),
                  Text(title, style: text.displayLarge!.copyWith(fontSize: titleSize ?? 40)),
                  const SizedBox(height: 28),
                  ...children,
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: actions),
              ),
          ],
        ),
      ),
    );
  }
}

/// A secondary action: words only, still easy to hit.
class QuietButton extends StatelessWidget {
  const QuietButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.iconAfter = false,
  });

  final String label;
  final IconData? icon;
  final bool iconAfter;
  final Color? color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color ?? AppColors.ink,
      minimumSize: const Size(48, 64),
      textStyle: Theme.of(context).textTheme.labelLarge,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null && !iconAfter) ...[Icon(icon, size: 24), const SizedBox(width: 12)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
        if (icon != null && iconAfter) ...[const SizedBox(width: 8), Icon(icon, size: 24)],
      ],
    ),
  );
}
