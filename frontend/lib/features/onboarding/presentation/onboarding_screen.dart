import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../application/onboarding_controller.dart';

/// One introduction slide: a full-screen artwork, shown exactly as designed.
class _Slide {
  const _Slide({
    required this.asset,
    required this.size,
    required this.action,
    required this.dashes,
    required this.description,
  });

  final String asset;

  /// Pixel size of [asset].
  final Size size;

  /// Where the artwork draws its "Get Started" button, in image pixels.
  /// Measured from the artwork and widened by 4 px on every side, so the live
  /// button laid over it hides it completely, anti-aliased edges included.
  final Rect action;

  /// Where the artwork draws its three progress dashes (the last one red),
  /// in image pixels, widened by 3 px like [action]. Live dashes cover them.
  final List<Rect> dashes;

  /// The artwork's words, for screen readers.
  final String description;
}

const _slides = [
  _Slide(
    asset: 'assets/images/onboarding/onboarding_01.png',
    size: Size(842, 1867),
    action: Rect.fromLTRB(38, 1681, 805, 1794),
    dashes: [
      Rect.fromLTRB(53, 1630, 123, 1649),
      Rect.fromLTRB(142, 1630, 212, 1649),
      Rect.fromLTRB(231, 1630, 300, 1649),
    ],
    description:
        'Justice for Everyone. Know your rights, understand the laws and get the right '
        'guidance for a fair and just society.',
  ),
  _Slide(
    asset: 'assets/images/onboarding/onboarding_02.png',
    size: Size(841, 1870),
    action: Rect.fromLTRB(41, 1682, 800, 1799),
    dashes: [
      Rect.fromLTRB(52, 1637, 122, 1655),
      Rect.fromLTRB(141, 1637, 211, 1655),
      Rect.fromLTRB(231, 1637, 300, 1655),
    ],
    description:
        "Your Rights Matter. Don't let legal challenges hold you back. Understand your rights "
        'with clear guidance and trusted legal support.',
  ),
  _Slide(
    asset: 'assets/images/onboarding/onboarding_03.png',
    size: Size(842, 1869),
    action: Rect.fromLTRB(37, 1672, 805, 1789),
    dashes: [
      Rect.fromLTRB(52, 1597, 123, 1616),
      Rect.fromLTRB(142, 1597, 214, 1616),
      Rect.fromLTRB(233, 1597, 303, 1616),
    ],
    description:
        "Need Legal Advice? Don't worry! Our legal experts are here to guide you. Get trusted "
        'advice for your legal matters, anytime, anywhere.',
  ),
];

/// Corner radius of the drawn button, in image pixels, widened like
/// [_Slide.action].
const _actionRadius = 32.0;

/// The introduction, shown at every launch while signed out: three
/// full-screen slides. "Get Started" moves to the next slide and, on the
/// last, to sign-in; "Skip" goes straight to sign-in. Either way it is not
/// shown again until the app is next launched.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _transition = Duration(milliseconds: 450);
  static const _curve = Curves.easeInOutCubic;

  final _pages = PageController();
  int _index = 0;
  bool _precached = false;
  bool _leaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decode every slide up front so the next one never appears half-loaded.
    if (_precached) return;
    _precached = true;
    for (final slide in _slides) {
      unawaited(precacheImage(AssetImage(slide.asset), context));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _showSlide(int index) =>
      unawaited(_pages.animateToPage(index, duration: _transition, curve: _curve));

  void _getStarted(int index) {
    if (index == _slides.length - 1) {
      _finish();
    } else {
      _showSlide(index + 1);
    }
  }

  /// Marks the introduction as seen for this launch and moves on to sign-in.
  void _finish() {
    if (_leaving) return;
    _leaving = true;
    ref.read(onboardingSeenProvider.notifier).complete();
    context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light system icons over the artwork's dark edges.
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: PopScope(
        // Back steps through the slides before it leaves the app.
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index > 0) _showSlide(_index - 1);
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                // No overscroll bounce past the first and last slides.
                physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => _SlideView(
                  key: ValueKey('onboardingSlide-$i'),
                  index: i,
                  pages: _pages,
                  onGetStarted: () => _getStarted(i),
                ),
              ),
              // A faint shade under the status bar keeps its icons legible
              // where the artwork is light.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 72,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x59000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: topInset + Gaps.xs,
                right: Gaps.md + Gaps.xs,
                child: _SkipButton(onPressed: _finish),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One slide: the artwork, with the live button and progress dashes exactly
/// over the drawn ones.
class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.index,
    required this.pages,
    required this.onGetStarted,
    super.key,
  });

  final int index;
  final PageController pages;
  final VoidCallback onGetStarted;

  _Slide get slide => _slides[index];

  @override
  Widget build(BuildContext context) {
    final image = AssetImage(slide.asset);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // Clipped so a cropped artwork never spills onto its neighbour mid-swipe.
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = SlideLayout.fit(
            image: slide.size,
            action: slide.action,
            screen: constraints.biggest,
            bottomInset: bottomInset,
          );
          final dashes = [for (final dash in slide.dashes) layout.map(dash)];
          return Stack(
            fit: StackFit.expand,
            children: [
              if (layout.letterboxed) _Backdrop(image: image),
              Positioned.fromRect(
                rect: layout.image,
                child: Image(
                  image: image,
                  // The rect already has the artwork's proportions.
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  semanticLabel: '${slide.description} Page ${index + 1} of ${_slides.length}.',
                  frameBuilder: _fadeIn,
                ),
              ),
              for (final (i, dash) in dashes.indexed)
                Positioned.fromRect(
                  key: ValueKey('onboardingDash-$i'),
                  rect: dash,
                  child: const _Dash(Colors.white),
                ),
              // The blue bar follows the pages as they move, so it slides from
              // dash to dash during a swipe or after "Get Started".
              AnimatedBuilder(
                animation: pages,
                builder: (_, _) => Positioned.fromRect(
                  key: const ValueKey('onboardingProgressBar'),
                  rect: _bar(dashes, (pages.hasClients ? pages.page : null) ?? index.toDouble()),
                  child: const _Dash(AppColors.actionBlue),
                ),
              ),
              Positioned.fromRect(
                rect: layout.action,
                child: _GetStartedButton(
                  radius: _actionRadius * layout.scale,
                  fontSize: (layout.action.height * 0.34).clamp(14.0, 22.0),
                  onPressed: onGetStarted,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The blue bar's place along [dashes] at a (fractional) [page]: on a dash
  /// when a page is settled, between two while the pages move.
  static Rect _bar(List<Rect> dashes, double page) {
    final t = page.clamp(0.0, dashes.length - 1.0);
    final i = math.min(t.floor(), dashes.length - 2);
    return Rect.lerp(dashes[i], dashes[i + 1], t - i)!;
  }

  static Widget _fadeIn(BuildContext _, Widget child, int? frame, bool synchronous) => synchronous
      ? child
      : AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          child: child,
        );
}

/// Where a slide's artwork and its button go on a screen.
///
/// The artwork keeps its proportions. It fills the screen when that crops at
/// most [maxCrop] of its width or height (most current phones); otherwise
/// (16:9 phones, tablets) it is shown whole over a blurred copy of itself.
/// It sits at the bottom, where its text and button are, and is lifted when
/// the button would otherwise sit under the system navigation bar.
@visibleForTesting
class SlideLayout {
  const SlideLayout._(this.image, this.action, this.scale);

  factory SlideLayout.fit({
    required Size image,
    required Rect action,
    required Size screen,
    double bottomInset = 0,
  }) {
    final cover = math.max(screen.width / image.width, screen.height / image.height);
    final contain = math.min(screen.width / image.width, screen.height / image.height);
    final scale = contain / cover >= 1 - maxCrop ? cover : contain;
    final size = image * scale;
    // A cropped artwork loses mostly its top, keeping its text whole.
    var top = size.height > screen.height
        ? (screen.height - size.height) * _cropFromTop
        : screen.height - size.height;
    final overlap = top + action.bottom * scale - (screen.height - bottomInset - Gaps.sm);
    if (overlap > 0) top -= overlap;
    final origin = Offset((screen.width - size.width) / 2, top);
    return SlideLayout._(origin & size, _map(action, origin, scale), scale);
  }

  static Rect _map(Rect rect, Offset origin, double scale) =>
      (origin + rect.topLeft * scale) & rect.size * scale;

  /// The largest share of the artwork's width or height cropped to fill the
  /// screen.
  static const maxCrop = 0.06;

  /// Share of a vertical crop taken from the top of the artwork.
  static const _cropFromTop = 0.7;

  /// Where the artwork is drawn, in screen coordinates.
  final Rect image;

  /// Where the button goes, in screen coordinates.
  final Rect action;

  /// Screen pixels per image pixel.
  final double scale;

  /// Whether the artwork leaves bands at the sides or the top.
  bool get letterboxed => image.left > 0.5 || image.top > 0.5;

  /// Where a rect of the artwork, in image pixels, is on the screen.
  Rect map(Rect rect) => _map(rect, image.topLeft, scale);
}

/// One progress dash, a pill.
class _Dash extends StatelessWidget {
  const _Dash(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
  );
}

/// The artwork enlarged and blurred, filling the bands around it.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.image});

  final ImageProvider image;

  @override
  Widget build(BuildContext context) => ImageFiltered(
    imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.clamp),
    child: Image(
      image: image,
      fit: BoxFit.cover,
      color: const Color(0x40000000),
      colorBlendMode: BlendMode.srcATop,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    ),
  );
}

class _GetStartedButton extends StatelessWidget {
  const _GetStartedButton({required this.radius, required this.fontSize, required this.onPressed});

  final double radius;
  final double fontSize;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    key: const Key('onboardingGetStarted'),
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.actionBlue,
      foregroundColor: Colors.white,
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: Gaps.md),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      textStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, letterSpacing: 0.2),
    ),
    // Large accessibility text shrinks to fit rather than overflowing.
    child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Get Started')),
  );
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    key: const Key('onboardingSkip'),
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.black.withValues(alpha: 0.32),
      minimumSize: const Size(64, 36),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.28))),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.3),
    ),
    child: const Text('Skip'),
  );
}
