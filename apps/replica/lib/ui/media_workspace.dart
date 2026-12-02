import 'package:flutter/material.dart';

enum PlaybackPresentation {
  single,
  split;

  bool get allowDismiss => this == single;
}

class RetainedTabView extends StatefulWidget {
  const RetainedTabView({
    super.key,
    required this.index,
    required this.builders,
  });

  final int index;
  final List<WidgetBuilder> builders;

  @override
  State<RetainedTabView> createState() => _RetainedTabViewState();
}

class _RetainedTabViewState extends State<RetainedTabView> {
  final List<Widget?> _tabs = [];

  @override
  Widget build(BuildContext context) {
    _tabs.length = widget.builders.length;
    _tabs[widget.index] = widget.builders[widget.index](context);
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          TickerMode(
            enabled: i == widget.index,
            child: _tabs[i] ?? const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class PipSizeController extends ChangeNotifier {
  double? _width;
  double? _startWidth;

  double? get width => _width;

  void begin(double width) => _startWidth = width;

  void update(double scale, {required double min, required double max}) {
    final start = _startWidth;
    if (start == null || !scale.isFinite || scale <= 0) return;
    final next = (start * scale).clamp(min, max);
    if (_width == next) return;
    _width = next;
    notifyListeners();
  }

  void end() => _startWidth = null;

  void reset() {
    _startWidth = null;
    if (_width == null) return;
    _width = null;
    notifyListeners();
  }
}

class MediaWorkspaceDock extends StatelessWidget {
  const MediaWorkspaceDock({
    super.key,
    this.toast,
    this.media,
    this.navigation,
  });

  final Widget? toast;
  final Widget? media;
  final Widget? navigation;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (toast != null) ...[toast!, const SizedBox(height: 12)],
          ?media,
          ?navigation,
        ],
      ),
    ),
  );
}
