import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_history_view.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

void main() {
  testWidgets('shows who changed what, newest first', (tester) async {
    final backend = FakeBackend()
      ..on('GET', 'fobs/bath_1/changes', [
        fobChangeJson(1, {
          'action': 'create', 'name': 'Restroom', 'location': locationJson(),
          'info': {'gender': 'male', 'sanitary_products': false, 'baby_changer': false},
        }, fobId: 'bath_1', username: 'alice'),
        fobChangeJson(2, {
          'action': 'update_info',
          'from': {'gender': 'male', 'sanitary_products': false, 'baby_changer': false},
          'to': {'gender': 'all-gender', 'sanitary_products': true, 'baby_changer': false},
        }, fobId: 'bath_1', username: 'bob'),
        fobChangeJson(3, {'action': 'rename', 'from': 'Restroom', 'to': 'Union restroom'},
            fobId: 'bath_1', username: 'alice'),
        // A user who has since deleted their account
        fobChangeJson(4, {
          'action': 'update_info',
          'from': {'gender': 'all-gender', 'sanitary_products': true, 'baby_changer': false},
          'to': {'gender': 'all-gender', 'sanitary_products': true, 'baby_changer': true},
        }, fobId: 'bath_1', username: null),
      ])
      ..install(); // as alice

    await tester.pumpWidget(const TestStoreScope(child: MaterialApp(home: FobHistoryView(fobId: 'bath_1'))));
    await tester.pump();

    final titles = tester.widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => (tile.title as Text).data).toList();
    expect(titles, [
      'A deleted user updated the details',
      'You renamed it',
      'bob updated the details',
      'You added this place',
    ]);
    // Only the fields that changed
    expect(find.textContaining('Gender: Male to All gender'), findsOneWidget);
    expect(find.textContaining('Period products: No to Yes'), findsOneWidget);
    expect(find.textContaining('Baby changer: No to Yes'), findsOneWidget);
    expect(find.textContaining('Baby changer: No to No'), findsNothing);
    expect(find.textContaining('from “Restroom” to “Union restroom”'), findsOneWidget);
    expect(backend.requestsTo('fobs/bath_1/changes'), hasLength(1));
  });

  testWidgets('says when the history fails to load', (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/bath_1/changes', 'Server error', status: 500)
      ..install();

    await tester.pumpWidget(const TestStoreScope(child: MaterialApp(home: FobHistoryView(fobId: 'bath_1'))));
    await tester.pump();

    expect(find.text("Couldn't load this place's history"), findsOneWidget);
  });
}
