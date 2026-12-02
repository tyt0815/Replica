import 'package:flutter/material.dart';

class CancelableRefreshIndicator extends StatefulWidget {
  const CancelableRefreshIndicator({
    super.key,
    this.indicatorKey,
    required this.onRefresh,
    required this.child,
    this.edgeOffset = 0.0,
    this.color,
  });

  final Key? indicatorKey;
  final Future<void> Function() onRefresh;
  final Widget child;
  final double edgeOffset;
  final Color? color;

  @override
  State<CancelableRefreshIndicator> createState() =>
      _CancelableRefreshIndicatorState();
}

class _CancelableRefreshIndicatorState
    extends State<CancelableRefreshIndicator> {
  double? _startY;
  double? _maxDownY;
  bool _canceledByUpwardDrag = false;

  void _reset() {
    _startY = null;
    _maxDownY = null;
    _canceledByUpwardDrag = false;
  }

  void _onPointerDown(PointerDownEvent event) {
    _startY = event.position.dy;
    _maxDownY = event.position.dy;
    _canceledByUpwardDrag = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _startY;
    if (start == null) return;
    final y = event.position.dy;
    final maxDown = _maxDownY ?? y;
    if (y > maxDown) {
      _maxDownY = y;
      _canceledByUpwardDrag = false;
    } else if (maxDown - start >= 40.0 && maxDown - y >= 24.0) {
      _canceledByUpwardDrag = true;
    }
  }

  Future<void> _handleRefresh() async {
    final canceled = _canceledByUpwardDrag;
    _reset();
    if (canceled) return;
    await widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerCancel: (_) => _reset(),
      child: RefreshIndicator(
        key: widget.indicatorKey,
        edgeOffset: widget.edgeOffset,
        color: widget.color,
        onRefresh: _handleRefresh,
        child: widget.child,
      ),
    );
  }
}
