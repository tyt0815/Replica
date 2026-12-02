import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/thumbnail_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Shared palette extraction reuses decoded results for the same cover',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'replica-palette-',
      );
      final thumbnails = Directory('${directory.path}/thumbnails');
      await thumbnails.create();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
          .drawPaint(ui.Paint()..color = const ui.Color(0xFFFF0035));
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 4);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      await File(
        '${thumbnails.path}/palette_sqhd.jpg',
      ).writeAsBytes([...png!.buffer.asUint8List(), ...List.filled(1600, 0)]);
      final cache = ThumbnailCache.instance;
      addTearDown(() async {
        cache.configure(cacheDir: '', storageDir: '');
        await directory.delete(recursive: true);
      });
      cache.configure(cacheDir: directory.path, storageDir: '');
      final results = await Future.wait([
        for (var i = 0; i < 2; i++)
          cache.extractPalette(
            url: 'https://example.com/palette.jpg',
            itemId: 'palette',
            cacheKey: 'music:palette',
            lowerBandWeight: 2.2,
          ),
      ]);
      expect(results.first, isNotNull);
      expect(results.last, same(results.first));
      expect(cache.lookupPaletteSync('music:palette'), same(results.first));
      expect(
        results.first!.mainColor,
        CoverPalette.fromBase(const ui.Color(0xFFFF0035)).mainColor,
      );
    },
  );

  test(
    'Cached covers resolve asynchronously without downloading again',
    () async {
      final directory = await Directory.systemTemp.createTemp('replica-cover-');
      final thumbnails = Directory('${directory.path}/thumbnails');
      await thumbnails.create();
      final cover = File('${thumbnails.path}/fixture_sqhd.jpg');
      await cover.writeAsBytes(List.filled(1600, 1));
      final cache = ThumbnailCache.instance;
      addTearDown(() async {
        cache.configure(cacheDir: '', storageDir: '');
        await directory.delete(recursive: true);
      });
      cache.configure(cacheDir: directory.path, storageDir: '');
      const url = 'https://example.com/cover.jpg';
      expect(cache.lookupMemory(url, itemId: 'fixture'), isNull);
      final results = await Future.wait([
        cache.fetchAndCache(url, itemId: 'fixture'),
        cache.fetchAndCache(url, itemId: 'fixture'),
      ]);
      expect(results.first, isNotNull);
      expect(
        await FileSystemEntity.identical(results.first!.path, cover.path),
        isTrue,
      );
      expect(results.last, same(results.first));
      expect(cache.lookupMemory(url, itemId: 'fixture'), same(results.first));
    },
  );
}
