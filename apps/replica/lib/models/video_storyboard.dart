import 'dart:ui';

class VideoStoryboardLevel {
  const VideoStoryboardLevel({
    required this.index,
    required this.width,
    required this.height,
    required this.frameCount,
    required this.cols,
    required this.rows,
    required this.intervalMs,
    required this.name,
    required this.sigh,
  });

  final int index;
  final int width;
  final int height;
  final int frameCount;
  final int cols;
  final int rows;
  final int intervalMs;
  final String name;
  final String sigh;
}

class StoryboardFrame {
  const StoryboardFrame({
    required this.sheetUrl,
    required this.sourceRect,
    required this.width,
    required this.height,
  });

  final String sheetUrl;
  final Rect sourceRect;
  final int width;
  final int height;
}

class VideoStoryboard {
  const VideoStoryboard({required this.baseUrl, required this.level});

  final String baseUrl;
  final VideoStoryboardLevel level;

  static VideoStoryboard? parse(String? rawSpec) {
    final spec = rawSpec?.trim() ?? '';
    if (spec.isEmpty) return null;
    final parts = spec.split('|');
    if (parts.length < 2) return null;
    final baseUrl = parts.first.trim();
    if (!baseUrl.startsWith('http://') && !baseUrl.startsWith('https://')) {
      return null;
    }
    final levels = <VideoStoryboardLevel>[];
    for (var i = 1; i < parts.length; i++) {
      final fields = parts[i].split('#');
      if (fields.length < 8) continue;
      final width = int.tryParse(fields[0]) ?? 0;
      final height = int.tryParse(fields[1]) ?? 0;
      final frameCount = int.tryParse(fields[2]) ?? 0;
      final cols = int.tryParse(fields[3]) ?? 0;
      final rows = int.tryParse(fields[4]) ?? 0;
      final intervalMs = int.tryParse(fields[5]) ?? 0;
      final name = fields[6].trim();
      final sigh = fields[7].trim();
      if (width <= 0 ||
          height <= 0 ||
          frameCount <= 0 ||
          cols <= 0 ||
          rows <= 0 ||
          name.isEmpty) {
        continue;
      }
      levels.add(
        VideoStoryboardLevel(
          index: i - 1,
          width: width,
          height: height,
          frameCount: frameCount,
          cols: cols,
          rows: rows,
          intervalMs: intervalMs,
          name: name,
          sigh: sigh,
        ),
      );
    }
    if (levels.isEmpty) return null;
    final preferred = levels
        .where((l) => l.width >= 120 && l.width <= 240)
        .lastOrNull;
    return VideoStoryboard(baseUrl: baseUrl, level: preferred ?? levels.last);
  }

  StoryboardFrame? frameAt(int positionMs, {required int durationMs}) {
    if (level.frameCount <= 0 || level.cols <= 0 || level.rows <= 0) {
      return null;
    }
    final clampedMs = positionMs < 0 ? 0 : positionMs;
    final double stepMs = level.intervalMs > 0
        ? level.intervalMs.toDouble()
        : (durationMs > 0 ? durationMs / level.frameCount : 1000.0);
    if (stepMs <= 0) return null;
    final frameIndex = (clampedMs / stepMs).floor().clamp(
      0,
      level.frameCount - 1,
    );
    final perSheet = level.cols * level.rows;
    final sheetIndex = frameIndex ~/ perSheet;
    final indexInSheet = frameIndex % perSheet;
    final col = indexInSheet % level.cols;
    final row = indexInSheet ~/ level.cols;
    final resolvedName = level.name.replaceAll(r'$M', '$sheetIndex');
    var url = baseUrl
        .replaceAll(r'$L', '${level.index}')
        .replaceAll(r'$N', resolvedName);
    if (level.sigh.isNotEmpty) {
      final separator = url.contains('?') ? '&' : '?';
      url = '$url${separator}sigh=${Uri.encodeQueryComponent(level.sigh)}';
    }
    return StoryboardFrame(
      sheetUrl: url,
      sourceRect: Rect.fromLTWH(
        (col * level.width).toDouble(),
        (row * level.height).toDouble(),
        level.width.toDouble(),
        level.height.toDouble(),
      ),
      width: level.width,
      height: level.height,
    );
  }
}
