import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/ui/channel_post_images.dart';

void main() {
  testWidgets(
    'Post images keep full size, expose neighbours and retain the selected photo',
    (tester) async {
      final storage = PageStorageBucket();
      const images = [
        'https://example.test/1.png',
        'https://example.test/2.png',
      ];
      Widget gallery(List<String> urls) => MaterialApp(
        home: PageStorage(
          bucket: storage,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 360,
              child: ChannelPostImages(
                key: const PageStorageKey('post'),
                images: urls,
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(gallery(images.take(1).toList()));
      await tester.pumpAndSettle();
      final singleSize = tester.getSize(find.byType(Image));
      await tester.pumpWidget(gallery(images));
      await tester.pumpAndSettle();
      final firstPhoto = find.byType(Image).first;
      expect(tester.getSize(firstPhoto), singleSize);
      final pages = find.byType(PageView);
      final secondPhoto = find.byType(Image).last;
      expect(
        tester.getTopLeft(secondPhoto).dx,
        lessThan(tester.getTopRight(pages).dx),
      );
      expect(find.text('1/2').hitTestable(), findsOneWidget);
      await tester.drag(pages, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('2/2').hitTestable(), findsOneWidget);
      expect(tester.widget<PageView>(pages).controller!.page, 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(gallery(images));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        1,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
