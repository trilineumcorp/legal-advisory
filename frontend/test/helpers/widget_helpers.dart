import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/router/app_router.dart';

Finder byKey(String key) => find.byKey(Key(key));

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Scrolls the vertical list inside [within] until [target] is built and
/// visible (lists build lazily, and tabs and carousels add other scrollables).
Future<void> scrollTo(WidgetTester tester, Finder target, {required Finder within}) =>
    tester.scrollUntilVisible(
      target,
      250,
      scrollable: find
          .descendant(
            of: within,
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    );

/// Scrolls to [target] inside [within], then taps it.
Future<void> tapIn(WidgetTester tester, Finder target, {required Finder within}) async {
  await scrollTo(tester, target, within: within);
  await tapAndSettle(tester, target);
}

/// A button by its label, whatever kind of Material button it is.
ButtonStyleButton buttonWithText(WidgetTester tester, String label) => tester.widget(
  find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  ),
);

GoRouterLike router(WidgetTester tester) =>
    GoRouterLike(ProviderScope.containerOf(tester.element(find.byType(Navigator).first)));

/// Navigates with the app's router.
class GoRouterLike {
  GoRouterLike(this.container);

  final ProviderContainer container;

  Future<void> go(WidgetTester tester, String location) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, String location) async {
    // Push so detail screens have a back stack, like taps in the app. The
    // future completes only when the page is popped, so it is not awaited.
    unawaited(container.read(appRouterProvider).push<void>(location));
    await tester.pumpAndSettle();
  }

  Future<void> pop(WidgetTester tester) async {
    container.read(appRouterProvider).pop();
    await tester.pumpAndSettle();
  }

  /// The location on top of the stack.
  String get location =>
      container.read(appRouterProvider).routerDelegate.currentConfiguration.last.matchedLocation;
}
