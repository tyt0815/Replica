import 'package:flutter/material.dart';

class VideoNetworkImage extends StatelessWidget {
  const VideoNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.errorBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  Widget _buildImage(BuildContext context, double logicalWidth) {
    final pixels = logicalWidth * MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = ((pixels / 64).ceil() * 64).clamp(64, 2048);
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: decodeWidth,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: errorBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fixedWidth = width;
    if (fixedWidth != null && fixedWidth.isFinite && fixedWidth > 0) {
      return _buildImage(context, fixedWidth);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return _buildImage(context, logicalWidth);
      },
    );
  }
}
