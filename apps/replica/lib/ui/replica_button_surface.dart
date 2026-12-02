import 'package:flutter/material.dart';

class ReplicaButtonSurface extends StatelessWidget {
  const ReplicaButtonSurface({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.shape = const StadiumBorder(),
  });

  final Widget child;
  final Color color;
  final ShapeBorder shape;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: shape,
    elevation: 3,
    shadowColor: Colors.black26,
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}
