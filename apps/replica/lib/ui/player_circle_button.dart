import 'package:flutter/material.dart';

class PlayerCircleButton extends StatelessWidget {
  const PlayerCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.size = 42,
    this.iconSize = 22,
    this.showBorder = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool selected;
  final double size;
  final double iconSize;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    const foreground = Colors.black87;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        selected: selected,
        child: Material(
          color: Colors.white,
          shape: CircleBorder(
            side: !showBorder
                ? BorderSide.none
                : BorderSide(color: const Color(0x22000000), width: 0.8),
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
                    : selected
                    ? const Color(0xFFFF0035)
                    : foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
