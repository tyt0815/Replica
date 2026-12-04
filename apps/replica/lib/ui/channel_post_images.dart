import 'package:flutter/material.dart';

class ChannelPostImages extends StatefulWidget {
  const ChannelPostImages({super.key, required this.images});

  final List<String> images;

  @override
  State<ChannelPostImages> createState() => _ChannelPostImagesState();
}

class _ChannelPostImagesState extends State<ChannelPostImages> {
  ImageStream? _imageStream;
  late final ImageStreamListener _imageListener;
  String? _resolvedUrl;
  int? _resolvedDecodeWidth;
  double _aspectRatio = 1;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _imageListener = ImageStreamListener((image, synchronousCall) {
      final ratio = image.image.width / image.image.height;
      image.dispose();
      if (ratio == _aspectRatio || !mounted) return;
      if (synchronousCall) {
        _aspectRatio = ratio;
      } else {
        setState(() => _aspectRatio = ratio);
      }
    }, onError: (error, stackTrace) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _index = PageStorage.maybeOf(context)?.readState(context) as int? ?? 0;
  }

  @override
  void didUpdateWidget(ChannelPostImages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images.firstOrNull != widget.images.firstOrNull) {
      _aspectRatio = 1;
      _resolvedUrl = null;
      _resolvedDecodeWidth = null;
      _imageStream?.removeListener(_imageListener);
      _imageStream = null;
    }
    if (_index >= widget.images.length) _index = 0;
  }

  ImageProvider _imageProvider(String url, int decodeWidth) =>
      ResizeImage(NetworkImage(url), width: decodeWidth);

  void _ensureResolved(BuildContext context, String url, int decodeWidth) {
    if (_resolvedUrl == url && _resolvedDecodeWidth == decodeWidth) return;
    _resolvedUrl = url;
    _resolvedDecodeWidth = decodeWidth;
    _imageStream?.removeListener(_imageListener);
    _imageStream = _imageProvider(
      url,
      decodeWidth,
    ).resolve(createLocalImageConfiguration(context));
    _imageStream?.addListener(_imageListener);
  }

  @override
  void dispose() {
    _imageStream?.removeListener(_imageListener);
    super.dispose();
  }

  Widget _image(String url, int decodeWidth) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Image(
      image: _imageProvider(url, decodeWidth),
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) =>
          const Center(child: Icon(Icons.broken_image_outlined)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageWidth = (constraints.maxWidth - 28).clamp(
          1.0,
          double.infinity,
        );
        final decodeWidth = (((imageWidth * dpr) / 64).ceil() * 64).clamp(
          128,
          2048,
        );
        _ensureResolved(context, widget.images.first, decodeWidth);
        return SizedBox(
          height: imageWidth / _aspectRatio,
          child: widget.images.length == 1
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _image(widget.images.first, decodeWidth),
                )
              : _ImagePages(
                  key: ValueKey(constraints.maxWidth),
                  viewportFraction:
                      (constraints.maxWidth - 20) / constraints.maxWidth,
                  initialPage: _index,
                  onPageChanged: (index) {
                    setState(() => _index = index);
                    PageStorage.maybeOf(context)?.writeState(context, index);
                  },
                  children: [
                    for (var index = 0; index < widget.images.length; index++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _image(widget.images[index], decodeWidth),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    '${index + 1}/${widget.images.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _ImagePages extends StatefulWidget {
  const _ImagePages({
    super.key,
    required this.viewportFraction,
    required this.initialPage,
    required this.onPageChanged,
    required this.children,
  });

  final double viewportFraction;
  final int initialPage;
  final ValueChanged<int> onPageChanged;
  final List<Widget> children;

  @override
  State<_ImagePages> createState() => _ImagePagesState();
}

class _ImagePagesState extends State<_ImagePages> {
  late final PageController _controller = PageController(
    viewportFraction: widget.viewportFraction,
    initialPage: widget.initialPage,
    keepPage: false,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView(
    controller: _controller,
    onPageChanged: widget.onPageChanged,
    children: widget.children,
  );
}
