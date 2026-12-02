import 'package:flutter/material.dart';

class ReplicaButtonSurface extends StatelessWidget {
  const ReplicaButtonSurface({
    super.key,
    required this.child,
    this.shape = const StadiumBorder(),
  });

  final Widget child;
  final ShapeBorder shape;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: shape,
    elevation: 3,
    shadowColor: Colors.black26,
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}
