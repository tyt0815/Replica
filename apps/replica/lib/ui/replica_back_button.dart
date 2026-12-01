import 'dart:ui' as ui;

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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const accent = Color(0xFFFF0035);
    final button = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.11),
            blurRadius: 16,
            spreadRadius: -2,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xBA26262C), Color(0xAD18181D)]
                    : const [Color(0xC9FFFFFF), Color(0xB3F4F4F8)],
              ),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.black.withValues(alpha: 0.08),
                width: 0.9,
              ),
            ),
            alignment: Alignment.center,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: iconSize,
                    color: onPressed == null
                        ? theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.4,
                          )
                        : accent,
                  ),
                ),
              ),
            ),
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
