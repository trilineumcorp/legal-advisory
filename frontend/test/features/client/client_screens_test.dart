import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/features/bookings/presentation/booking_details_screen.dart';
import 'package:legal_advisory/features/bookings/presentation/bookings_screen.dart';
import 'package:legal_advisory/features/home/presentation/client_home_screen.dart';
import 'package:legal_advisory/features/lawyers/presentation/filters_sheet.dart';
import 'package:legal_advisory/features/lawyers/presentation/search_screen.dart';
import 'package:legal_advisory/features/profile/presentation/profile_screen.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/widget_helpers.dart';

const _category = {'id': 'c1', 'slug': 'family-law', 'name': 'Family Law', 'description': null};

/// Scrolls the home list back up until [target] is built and visible.
Future<void> scrollBackTo(WidgetTester tester, Finder target) => tester.scrollUntilVisible(
  target,
  -250,
  scrollable: find
      .descendant(
        of: find.byType(ClientHomeScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .first,
);

void main() {
  group('home', () {
    testWidgets('shows greeting, search, categories, next booking, lawyers and actions', (
      tester,
    ) async {
      final api = FakeApi();
      stubClientHome(
        api,
        categories: [_category],
        lawyers: [lawyerJson()],
        bookings: [bookingJson()],
      );
      await pumpClient(tester, api);

      expect(find.byType(ClientHomeScreen), findsOneWidget);
      expect(find.textContaining('Asha'), findsWidgets);
      expect(byKey('homeSearch'), findsOneWidget);
      expect(find.text('You are just in\nthe right place!'), findsOneWidget);
      expect(find.text('Choose your location'), findsOneWidget);
      for (final action in ['Book Now', 'Schedule', 'My Bookings', 'Support']) {
        expect(find.text(action), findsOneWidget, reason: action);
      }
      expect(byKey('upcomingBooking'), findsOneWidget);
      await scrollTo(tester, byKey('category-family-law'), within: find.byType(ClientHomeScreen));
      await scrollTo(
        tester,
        find.byKey(const ValueKey('lawyer-tile-lw-1')),
        within: find.byType(ClientHomeScreen),
      );
      expect(find.text('Adv. Meera Iyer'), findsWidgets);

      final lawyers = api.sent('/lawyers', method: 'GET').single;
      expect(lawyers.query, {'sort': 'recommended', 'limit': '10'});
      final bookings = api.sent('/bookings', method: 'GET').single;
      expect(
        bookings.query['status'],
        'PENDING,PAYMENT_PENDING,CONFIRMED,ACCEPTED,RESCHEDULE_REQUESTED,IN_PROGRESS',
      );
      expect(bookings.query['order'], 'asc');
    });

    testWidgets('empty sections explain themselves; failures can be retried', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply('GET', '/lawyers', 500, apiError('INTERNAL_ERROR', 'boom'));
      await pumpClient(tester, api);

      expect(byKey('upcomingBooking'), findsNothing);
      await scrollTo(tester, find.text('No categories yet'), within: find.byType(ClientHomeScreen));
      await scrollTo(
        tester,
        find.text('Service unavailable'),
        within: find.byType(ClientHomeScreen),
      );
      expect(find.textContaining('boom'), findsNothing);

      api.reply('GET', '/lawyers', 200, ok(page([])));
      await tapAndSettle(tester, find.text('Try again'));
      expect(find.text('No lawyers available yet'), findsOneWidget);
    });

    testWidgets('a category opens search filtered by it', (tester) async {
      final api = FakeApi();
      stubClientHome(api, categories: [_category]);
      await pumpClient(tester, api);
      await scrollTo(tester, byKey('category-family-law'), within: find.byType(ClientHomeScreen));
      await tapAndSettle(tester, byKey('category-family-law'));
      expect(find.byType(SearchScreen), findsOneWidget);
      expect(api.requests.last.query['category'], 'family-law');
      expect(find.widgetWithText(InputChip, 'Family Law'), findsOneWidget);
    });

    testWidgets('the chosen location filters recommendations and searches from home', (
      tester,
    ) async {
      final api = FakeApi();
      stubClientHome(api, lawyers: [lawyerJson()]);
      await pumpClient(tester, api);

      await tapAndSettle(tester, byKey('homeLocation'));
      await tester.enterText(byKey('cityField'), 'pu'); // narrows the list
      await tester.pumpAndSettle();
      expect(byKey('city-Mumbai'), findsNothing);
      await tapAndSettle(tester, byKey('city-Pune'));
      expect(
        find.descendant(of: byKey('homeLocation'), matching: find.text('Pune')),
        findsOneWidget,
      );
      await scrollTo(
        tester,
        find.text('Recommended in Pune'),
        within: find.byType(ClientHomeScreen),
      );
      await tester.pumpAndSettle();
      expect(api.sent('/lawyers', method: 'GET').last.query, {
        'sort': 'recommended',
        'limit': '10',
        'city': 'Pune',
      });

      await scrollBackTo(tester, find.text('Book Now'));
      await tapAndSettle(tester, find.text('Book Now'));
      expect(find.byType(SearchScreen), findsOneWidget);
      expect(api.requests.last.query['city'], 'Pune');
      expect(find.widgetWithText(InputChip, 'Pune'), findsOneWidget);
    });

    testWidgets('a typed city can be used, and Anywhere clears it', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpClient(tester, api);

      await tapAndSettle(tester, byKey('homeLocation'));
      await tester.enterText(byKey('cityField'), 'Nagpur');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.text('Recommended in Nagpur'),
        within: find.byType(ClientHomeScreen),
      );
      await tester.pumpAndSettle();
      expect(api.sent('/lawyers', method: 'GET').last.query['city'], 'Nagpur');

      await scrollBackTo(tester, byKey('homeLocation'));
      await tapAndSettle(tester, byKey('homeLocation'));
      await tapAndSettle(tester, byKey('cityAnywhere'));
      expect(find.text('Choose your location'), findsOneWidget);
      await scrollTo(
        tester,
        find.text('Recommended lawyers'),
        within: find.byType(ClientHomeScreen),
      );
      await tester.pumpAndSettle();
      expect(api.sent('/lawyers', method: 'GET').last.query.containsKey('city'), isFalse);
    });

    testWidgets('Schedule opens the next booking; My Bookings opens the list', (tester) async {
      final api = FakeApi();
      stubClientHome(api, bookings: [bookingJson()]);
      api.reply('GET', '/bookings/bk-1', 200, ok(bookingJson()));
      await pumpClient(tester, api);

      await tapAndSettle(tester, find.text('Schedule'));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tapAndSettle(tester, find.text('My Bookings'));
      expect(find.byType(BookingsScreen), findsOneWidget);
    });
  });

  group('search', () {
    testWidgets('lawyer cards show every field, and pages load on scroll', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.on('GET', '/lawyers', (r) {
        if (r.query['sort'] == 'recommended' && r.query['limit'] == '10') {
          return FakeResponse(200, ok(page([])));
        }
        return r.query['cursor'] == 'c2'
            ? FakeResponse(200, ok(page([lawyerJson(id: 'lw-3', name: 'Adv. Ravi Menon')])))
            : FakeResponse(
                200,
                ok(
                  page([lawyerJson(), lawyerJson(id: 'lw-2', name: 'Adv. Sara Khan')], next: 'c2'),
                ),
              );
      });
      await pumpClient(tester, api);
      await tapAndSettle(tester, find.text('Search').last);

      final card = find.byKey(const ValueKey('lawyer-lw-1'));
      expect(card, findsOneWidget);
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('Adv. Meera Iyer')), findsOneWidget);
      expect(inCard(find.byIcon(Icons.verified_rounded)), findsOneWidget);
      expect(inCard(find.text('12 years exp.')), findsOneWidget);
      expect(inCard(find.text('Family Law')), findsOneWidget);
      expect(inCard(find.text('English · Hindi · Marathi')), findsOneWidget);
      expect(inCard(find.text('4.6')), findsOneWidget);
      expect(inCard(find.text('₹1,500')), findsOneWidget);
      expect(inCard(find.byIcon(Icons.videocam_outlined)), findsOneWidget);
      expect(inCard(find.byIcon(Icons.call_outlined)), findsOneWidget);

      await scrollTo(
        tester,
        find.byKey(const ValueKey('lawyer-lw-3')),
        within: find.byType(SearchScreen),
      );
      expect(api.requests.where((r) => r.query['cursor'] == 'c2'), hasLength(1));
    });

    testWidgets('typing searches after a pause; filters are sent to the server', (tester) async {
      final api = FakeApi();
      stubClientHome(api, lawyers: [lawyerJson()]);
      await pumpClient(tester, api);
      await tapAndSettle(tester, byKey('homeSearch'));

      await tester.enterText(byKey('searchField'), 'divorce');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(api.requests.last.query['q'], 'divorce');

      await tapAndSettle(tester, byKey('openFilters'));
      await tapIn(
        tester,
        find.widgetWithText(FilterChip, 'Video'),
        within: find.byType(FiltersSheet),
      );
      await tapIn(
        tester,
        find.widgetWithText(ChoiceChip, '10+ years'),
        within: find.byType(FiltersSheet),
      );
      await tapAndSettle(tester, byKey('applyFilters'));
      final q = api.requests.last.query;
      expect(q['mode'], 'VIDEO');
      expect(q['min_experience'], '10');
      expect(q['q'], 'divorce');

      // Removing a chip searches again without it.
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.widgetWithText(InputChip, 'Video'),
          matching: find.byIcon(Icons.clear),
        ),
      );
      expect(api.requests.last.query.containsKey('mode'), isFalse);
    });

    testWidgets('no results offers to clear the search', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpClient(tester, api);
      await tapAndSettle(tester, byKey('homeSearch'));
      await tester.enterText(byKey('searchField'), 'zzzz');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('No lawyers match'), findsOneWidget);
      await tapAndSettle(tester, find.text('Clear search'));
      expect(api.requests.last.query.containsKey('q'), isFalse);
    });
  });

  group('bookings', () {
    testWidgets('upcoming and past tabs; cancel from the details', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api
        ..on('GET', '/bookings', (r) {
          final past = r.query['status']!.startsWith('COMPLETED');
          return FakeResponse(
            200,
            ok(
              page([
                past ? bookingJson(id: 'bk-old', status: 'COMPLETED', actions: []) : bookingJson(),
              ]),
            ),
          );
        })
        ..reply('GET', '/bookings/bk-1', 200, ok(bookingJson()))
        ..reply(
          'POST',
          '/bookings/bk-1/cancel',
          200,
          ok(bookingJson(status: 'REFUND_PENDING', actions: [], refund: 150000)),
        );
      await pumpClient(tester, api);
      await tapAndSettle(tester, find.text('Bookings').last);
      expect(find.byKey(const ValueKey('booking-bk-1')), findsOneWidget);

      await tapAndSettle(tester, find.text('Past'));
      expect(find.byKey(const ValueKey('booking-bk-old')), findsOneWidget);
      await tapAndSettle(tester, find.text('Upcoming'));

      await tapAndSettle(tester, find.byKey(const ValueKey('booking-bk-1')));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      expect(find.text('You are all set'), findsOneWidget);

      await tapAndSettle(tester, byKey('cancelBooking'));
      await tester.enterText(find.byType(TextField).last, 'Travelling that day');
      await tapAndSettle(tester, byKey('confirmCancel'));
      expect(api.sent('/bookings/bk-1/cancel').single.body, {'reason': 'Travelling that day'});
      expect(find.text('Booking cancelled'), findsOneWidget);
    });

    // A paid booking that ends goes straight to a refund; the banner keeps
    // saying why, with the reason given.
    Map<String, Object?> ended(
      String status, {
      Map<String, Object?>? cancellation,
      String? rejection,
    }) => {
      ...bookingJson(status: status, actions: [], refund: 150000),
      'cancellation': ?cancellation,
      'rejection_reason': rejection,
    };
    Map<String, Object?> by(String who, String? reason) => {
      'by': who,
      'reason': reason,
      'at': '2026-10-02T10:00:00Z',
    };
    final refundCases = {
      'The lawyer cancelled this booking. "Called to court." A refund of ₹1,500': ended(
        'REFUND_PENDING',
        cancellation: by('LAWYER', 'Called to court.'),
      ),
      'The lawyer declined this booking. "Conflict of interest." ₹1,500 was refunded': ended(
        'REFUNDED',
        rejection: 'Conflict of interest.',
      ),
      'The booking was cancelled automatically. A refund of ₹1,500': ended(
        'REFUND_PENDING',
        cancellation: by('SYSTEM', null),
      ),
      'You cancelled this booking. ₹1,500 was refunded': ended(
        'REFUNDED',
        cancellation: by('CLIENT', null),
      ),
      '₹1,500 was refunded': ended('REFUNDED'),
    };
    for (final MapEntry(key: banner, value: booking) in refundCases.entries) {
      testWidgets('refund banner: "$banner"', (tester) async {
        final api = FakeApi();
        stubClientHome(api);
        api.reply('GET', '/bookings/bk-1', 200, ok(booking));
        await pumpClient(tester, api);
        await router(tester).push(tester, '/client/bookings/bk-1');
        final text = tester.widget<Text>(
          find.descendant(of: byKey('bookingNext'), matching: find.textContaining('₹1,500')),
        );
        expect(text.data, startsWith(banner));
      });
    }

    testWidgets('a reschedule proposed by the lawyer can be accepted', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      final proposed = slotStart(3, 7);
      api
        ..reply(
          'GET',
          '/bookings/bk-1',
          200,
          ok({
            ...bookingJson(
              status: 'RESCHEDULE_REQUESTED',
              actions: ['cancel', 'respond_reschedule'],
            ),
            'reschedule': {
              'start_at': proposed.toIso8601String(),
              'end_at': proposed.add(const Duration(minutes: 30)).toIso8601String(),
              'requested_by': 'LAWYER',
              'requested_at': '2026-10-09T10:00:00Z',
              'reason': 'Court hearing moved',
            },
          }),
        )
        ..reply('POST', '/bookings/bk-1/reschedule', 200, ok(bookingJson()));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-1');
      expect(byKey('rescheduleCard'), findsOneWidget);
      expect(find.text('"Court hearing moved"'), findsOneWidget);
      await tapAndSettle(tester, byKey('acceptReschedule'));
      expect(api.sent('/bookings/bk-1/reschedule').single.body, {'response': 'accept'});
    });
  });

  group('account', () {
    testWidgets('profile edits are saved with the version they were based on', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api
        ..on('GET', '/me', (_) => FakeResponse(200, ok(meJson()), headers: {'etag': '"v1"'}))
        ..on(
          'PUT',
          '/me',
          (_) => FakeResponse(
            412,
            apiError('PRECONDITION_FAILED', 'Your profile changed on another device.'),
          ),
        );
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/account/profile');
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.enterText(byKey('profileName'), 'Asha R. Rao');
      // Close the keyboard, as a user would, so the caret stops pinning the scroll.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tapIn(tester, byKey('saveProfile'), within: find.byType(ProfileScreen));
      final put = api.sent('/me', method: 'PUT').single;
      expect(put.headers['If-Match'], '"v1"');
      expect(put.body?['full_name'], 'Asha R. Rao');
      final address = (put.body?['profile'] as Map)['address'] as Map;
      expect(address['city'], 'Pune');
      expect(address['state'], 'Maharashtra');
      expect(find.text('Your profile changed on another device.'), findsOneWidget);
      expect(find.text('Load latest'), findsOneWidget);
    });

    testWidgets('notification settings are saved, and reverted on failure', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      var fail = false;
      api.on('PUT', '/me/notification-preferences', (r) {
        if (fail) return FakeResponse(503, apiError('SERVICE_UNAVAILABLE', 'Later.'));
        return FakeResponse(200, ok(r.body));
      });
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/account/settings');

      await tapAndSettle(tester, byKey('notify-sms'));
      expect(api.sent('/me/notification-preferences', method: 'PUT').single.body, {
        'push': true,
        'email': true,
        'sms': true,
        'marketing': false,
      });
      expect(tester.widget<SwitchListTile>(byKey('notify-sms')).value, isTrue);

      fail = true;
      await tapAndSettle(tester, byKey('notify-sms'));
      expect(tester.widget<SwitchListTile>(byKey('notify-sms')).value, isTrue, reason: 'reverted');
    });

    testWidgets('support shows only configured contact channels', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/account/support');
      expect(byKey('supportUnconfigured'), findsOneWidget);
      expect(byKey('supportEmail'), findsNothing);
    });

    testWidgets('support email comes from the build configuration', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpClient(
        tester,
        api,
        config: AppConfig.validated(
          environment: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:8080',
          supportEmail: 'help@example.test',
        ),
      );
      await router(tester).push(tester, '/client/account/support');
      expect(byKey('supportEmail'), findsOneWidget);
      expect(find.text('help@example.test'), findsOneWidget);
    });
  });

  testWidgets('wide screens use a navigation rail and lay results out in columns', (tester) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    stubClientHome(
      api,
      lawyers: [
        lawyerJson(),
        lawyerJson(id: 'lw-2', name: 'Adv. Sara Khan'),
      ],
    );
    await pumpClient(tester, api);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await router(tester).go(tester, '/client/search');
    final a = tester.getTopLeft(find.byKey(const ValueKey('lawyer-lw-1')));
    final b = tester.getTopLeft(find.byKey(const ValueKey('lawyer-lw-2')));
    expect(a.dy, b.dy, reason: 'side by side');
  });
}
