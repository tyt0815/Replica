import 'package:flutter/material.dart';

class ReplicaButtonSurface extends StatelessWidget {
  const ReplicaButtonSurface({
    super.key,
    required this.child,
    this.color,
    this.shape = const StadiumBorder(),
  });

  final Widget child;
  final Color? color;
  final ShapeBorder shape;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final resolvedColor =
        color ??
        (isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white);
    return Material(
      color: resolvedColor,
      shape: shape,
      elevation: 3,
      shadowColor: isDark ? Colors.black54 : Colors.black26,
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
