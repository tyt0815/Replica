import 'package:flutter/material.dart';

class PlayerCircleButton extends StatelessWidget {
  const PlayerCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.onMedia = false,
    this.selected = false,
    this.size = 42,
    this.iconSize = 22,
    this.mediaOpacity = 0.54,
    this.showBorder = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool onMedia;
  final bool selected;
  final double size;
  final double iconSize;
  final double mediaOpacity;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = onMedia ? Colors.white : colors.onSurface;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        selected: selected,
        child: Material(
          color: onMedia
              ? Colors.black.withValues(alpha: mediaOpacity)
              : selected
              ? colors.primaryContainer
              : colors.surfaceContainer,
          shape: CircleBorder(
            side: !showBorder
                ? BorderSide.none
                : BorderSide(
                    color: onMedia
                        ? Colors.white.withValues(alpha: 0.26)
                        : colors.outlineVariant.withValues(alpha: 0.5),
                    width: 0.8,
                  ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                icon,
                size: iconSize,
                color: onTap == null
                    ? foreground.withValues(alpha: 0.35)
                    : selected && !onMedia
                    ? colors.onPrimaryContainer
                    : foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
