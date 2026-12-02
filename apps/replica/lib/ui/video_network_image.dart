import 'package:flutter/material.dart';

class VideoNetworkImage extends StatelessWidget {
  const VideoNetworkImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.errorBuilder,
  });

  final String url;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width;
      final pixels = width * MediaQuery.devicePixelRatioOf(context);
      final decodeWidth = ((pixels / 64).ceil() * 64).clamp(64, 2048);
      return Image.network(
        url,
        fit: fit,
        cacheWidth: decodeWidth,
        filterQuality: FilterQuality.low,
        errorBuilder: errorBuilder,
      );
    },
  );
}
