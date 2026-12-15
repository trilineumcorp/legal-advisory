import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/onboarding/presentation/onboarding_screen.dart';

// The first slide's artwork and its drawn button, in image pixels.
const _image = Size(842, 1867);
const _action = Rect.fromLTRB(38, 1681, 805, 1794);

SlideLayout _fit(Size screen, {double bottomInset = 0}) =>
    SlideLayout.fit(image: _image, action: _action, screen: screen, bottomInset: bottomInset);

const _phones = [
  Size(390, 844), // iPhone 14
  Size(430, 932), // iPhone 15 Pro Max
  Size(412, 915), // Pixel 7
  Size(360, 800), // 20:9 Android
  Size(360, 840), // 21:9
];

const _letterboxed = [
  Size(375, 667), // iPhone SE (16:9)
  Size(360, 740), // 18.5:9
  Size(820, 1180), // iPad Air
];

void main() {
  test('keeps the artwork undistorted and the button exactly on the drawn one', () {
    for (final screen in [..._phones, ..._letterboxed]) {
      final layout = _fit(screen, bottomInset: 24);
      final image = layout.image;
      expect(image.width / image.height, closeTo(_image.aspectRatio, 1e-9), reason: '$screen');
      expect(layout.action.left, closeTo(image.left + _action.left * layout.scale, 1e-9));
      expect(layout.action.top, closeTo(image.top + _action.top * layout.scale, 1e-9));
      expect(layout.action.width, closeTo(_action.width * layout.scale, 1e-9));
      expect(layout.action.height, closeTo(_action.height * layout.scale, 1e-9));
    }
  });

  test('fills phone screens, cropping at most a sliver', () {
    for (final screen in _phones) {
      final layout = _fit(screen);
      final image = layout.image;
      expect(layout.letterboxed, isFalse, reason: '$screen');
      expect(image.left, lessThanOrEqualTo(1e-9));
      expect(image.top, lessThanOrEqualTo(1e-9));
      expect(image.right, greaterThanOrEqualTo(screen.width - 1e-9));
      expect(image.bottom, greaterThanOrEqualTo(screen.height - 1e-9));
      final cropped = 1 - (screen.width * screen.height) / (image.width * image.height);
      expect(cropped, lessThanOrEqualTo(SlideLayout.maxCrop), reason: '$screen');
    }
  });

  test('shows the whole artwork where filling would crop too much', () {
    for (final screen in _letterboxed) {
      final layout = _fit(screen);
      final image = layout.image;
      expect(layout.letterboxed, isTrue, reason: '$screen');
      expect(image.left, greaterThanOrEqualTo(-1e-9));
      expect(image.top, greaterThanOrEqualTo(-1e-9));
      expect(image.right, lessThanOrEqualTo(screen.width + 1e-9));
      expect(image.bottom, lessThanOrEqualTo(screen.height + 1e-9));
    }
  });

  test('keeps the button clear of the system navigation bar', () {
    for (final screen in [..._phones, ..._letterboxed]) {
      for (final inset in [0.0, 24.0, 34.0, 48.0]) {
        final layout = _fit(screen, bottomInset: inset);
        expect(
          layout.action.bottom,
          lessThanOrEqualTo(screen.height - inset - 8 + 1e-9),
          reason: '$screen inset $inset',
        );
      }
    }
  });
}
