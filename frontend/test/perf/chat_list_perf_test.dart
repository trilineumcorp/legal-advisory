// Rendering budget for long chats: opening a conversation with hundreds of
// loaded messages builds only the bubbles on screen (the list is lazy).
// 200 keeps the fake response under Dio's 50 KB limit for decoding JSON on a
// background isolate, which cannot finish inside a widget test's fake clock.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/chat/chat_screens_test.dart' as chat;
import '../helpers/chat_fixtures.dart';
import '../helpers/fake_api.dart';

void main() {
  testWidgets('a 200-message chat builds only what is visible', (tester) async {
    final start = DateTime.utc(2026, 10, 1, 9);
    final messages = [
      for (var i = 199; i >= 0; i--)
        chatMessageJson(
          id: 'm-$i',
          role: i.isEven ? 'CLIENT' : 'LAWYER',
          body: 'Message number $i about the agreement and the next hearing.',
          at: start.add(Duration(minutes: i)),
        ),
    ];
    final watch = Stopwatch()..start();
    await chat.openChat(tester, FakeApi(), messages: messages);
    watch.stop();

    final built = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('msg-'),
    );
    final count = built.evaluate().length;
    // ignore: avoid_print
    print(
      'chat with 200 messages: $count bubbles built, opened in ${watch.elapsedMilliseconds} ms',
    );
    expect(find.byKey(const ValueKey('msg-m-199')), findsOneWidget, reason: 'the newest is shown');
    expect(count, lessThan(40), reason: 'only the visible bubbles (and a small cache) are built');

    // Scrolling back still reaches the oldest loaded message.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('msg-m-0')),
      2000,
      scrollable: find
          .descendant(of: find.byKey(const Key('chatMessages')), matching: find.byType(Scrollable))
          .first,
      maxScrolls: 200,
    );
    expect(find.byKey(const ValueKey('msg-m-0')), findsOneWidget);
    await chat.closeChat(tester);
  });
}
