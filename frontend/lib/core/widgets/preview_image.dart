import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A zoomable full-screen preview of an image behind a short-lived link.
///
/// The image is decoded at twice the screen width at most (enough to zoom),
/// not at the size it was uploaded: a 12-megapixel photo would otherwise take
/// about 48 MB, and every preview link is new, so nothing is ever reused from
/// the image cache. The decoded image is also evicted when the preview closes.
class PreviewImage extends StatefulWidget {
  const PreviewImage({super.key, required this.url});

  final String url;

  /// Decoded width for a screen: twice its physical width.
  static int decodeWidth(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 2).round();

  @override
  State<PreviewImage> createState() => _PreviewImageState();
}

class _PreviewImageState extends State<PreviewImage> {
  ImageProvider? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _image ??= ResizeImage.resizeIfNeeded(
      PreviewImage.decodeWidth(context),
      null,
      NetworkImage(widget.url),
    );
  }

  @override
  void dispose() {
    // The link expires in minutes; keeping its pixels cached helps nobody.
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    child: Image(
      image: _image!,
      errorBuilder: (_, _, _) => const Padding(
        padding: EdgeInsets.all(Gaps.lg),
        child: Text('The image could not be loaded.'),
      ),
    ),
  );
}
