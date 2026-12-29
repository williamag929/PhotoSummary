import 'package:flutter/material.dart';

import 'theme.dart';

/// The one main action of a screen: same shape, same place, at the bottom.
class MainButton extends StatelessWidget {
  const MainButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isNext = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  /// False when something above is what comes next, so the color moves there.
  final bool isNext;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: isNext ? AppColors.next : Colors.white,
      foregroundColor: AppColors.ink,
      minimumSize: Size.fromHeight(isNext ? 104 : 72),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isNext ? BorderSide.none : const BorderSide(color: AppColors.ink, width: 2),
      ),
      textStyle: Theme.of(context).textTheme.headlineLarge!.copyWith(fontSize: isNext ? 32 : 24),
    ),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Icon(icon, size: 36),
      ],
    ),
  );
}
