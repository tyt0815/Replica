import 'replica_button_surface.dart';

import 'package:flutter/material.dart';

class ReplicaBackButton extends StatelessWidget {
  const ReplicaBackButton({
    super.key,
    required this.onPressed,
    this.tooltip = '뒤로',
    this.size = 42,
    this.iconSize = 26,
  });

  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFFF0035);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final button = SizedBox.square(
      dimension: size,
      child: ReplicaButtonSurface(
        shape: CircleBorder(
          side: BorderSide(
            color: isDark ? theme.colorScheme.outline : const Color(0x14000000),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Icon(
            Icons.chevron_left_rounded,
            size: iconSize,
            color: onPressed == null
                ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
                : accent,
          ),
        ),
      ),
    );
    if (tooltip == null) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

class ReplicaFloatingBackOverlay extends StatelessWidget {
  const ReplicaFloatingBackOverlay({
    super.key,
    this.buttonKey,
    required this.onBack,
    required this.child,
    this.tooltip = '뒤로',
    this.includeTopSafeArea = false,
  });

  final Key? buttonKey;
  final VoidCallback? onBack;
  final Widget child;
  final String tooltip;
  final bool includeTopSafeArea;

  @override
  Widget build(BuildContext context) {
    final top =
        (includeTopSafeArea ? MediaQuery.paddingOf(context).top : 0.0) + 12.0;
    return Stack(
      children: [
        child,
        Positioned(
          top: top,
          left: 16,
          child: ReplicaBackButton(
            key: buttonKey,
            tooltip: tooltip,
            onPressed: onBack,
          ),
        ),
      ],
    );
  }
}
