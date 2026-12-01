import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/widgets/preview_image.dart';

void main() {
  testWidgets('a preview decodes at twice the screen width, not the upload size', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: PreviewImage(url: 'https://storage.test/doc.jpg?X-Amz-Signature=x')),
    );
    final image = tester.widget<Image>(find.byType(Image)).image;
    expect(image, isA<ResizeImage>());
    final resized = image as ResizeImage;
    // 1080 physical pixels wide: decoded at 2160 at most (4 bytes a pixel),
    // whatever the camera produced.
    expect(resized.width, 2160);
    expect(resized.height, isNull, reason: 'the aspect ratio is kept');
    expect(resized.imageProvider, isA<NetworkImage>());
  });
}
