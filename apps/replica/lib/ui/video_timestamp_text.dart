import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/video_watch_models.dart';

class VideoTimestampText extends StatefulWidget {
  const VideoTimestampText({
    super.key,
    required this.text,
    required this.onSeek,
    this.style,
    this.maxLines,
    this.selectable = true,
  });
  final String text;
  final ValueChanged<int> onSeek;
  final TextStyle? style;
  final int? maxLines;
  final bool selectable;

  @override
  State<VideoTimestampText> createState() => _VideoTimestampTextState();
}

class _VideoTimestampTextState extends State<VideoTimestampText> {
  final _recognizers = <TapGestureRecognizer>[];
  static final _links = RegExp(
    r'(?<![\d:])\d{1,3}:[0-5]\d(?::[0-5]\d)?(?![\d:])|#[^\s#]+',
  );

  List<InlineSpan>? _spans;
  Brightness? _brightness;

  @override
  void didUpdateWidget(VideoTimestampText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _spans = null;
  }

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  List<InlineSpan> _buildSpans(Brightness brightness) {
    _clearRecognizers();
    final spans = <InlineSpan>[];
    var end = 0;
    for (final match in _links.allMatches(widget.text)) {
      if (match.start > end) {
        spans.add(TextSpan(text: widget.text.substring(end, match.start)));
      }
      final text = match.group(0)!;
      final position = videoTimestampMs(text);
      TapGestureRecognizer? recognizer;
      if (position != null) {
        recognizer = TapGestureRecognizer()
          ..onTap = () => widget.onSeek(position);
        _recognizers.add(recognizer);
      }
      spans.add(
        TextSpan(
          text: text,
          style: TextStyle(
            color: brightness == Brightness.dark
                ? const Color(0xFF8AB4F8)
                : const Color(0xFF0655BA),
          ),
          recognizer: recognizer,
        ),
      );
      end = match.end;
    }
    if (end < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(end)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    if (_brightness != brightness) {
      _brightness = brightness;
      _spans = null;
    }
    final span = TextSpan(
      style: widget.style,
      children: _spans ??= _buildSpans(brightness),
    );
    if (!widget.selectable) {
      return Text.rich(
        span,
        maxLines: widget.maxLines,
        overflow: widget.maxLines != null ? TextOverflow.ellipsis : null,
      );
    }
    return SelectableText.rich(span, maxLines: widget.maxLines);
  }
}
