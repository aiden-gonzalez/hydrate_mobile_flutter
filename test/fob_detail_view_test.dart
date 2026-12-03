import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_detail_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);

Future<void> showDetails(WidgetTester tester, String fobId) async {
  await tester.pumpWidget(TestStoreScope(
    child: MaterialApp(
      // Keyed by fob, so showing another place builds a new screen instead of reusing this one
      home: FobDetailView(
          key: ValueKey(fobId), settingsController: SettingsController(SettingsService()), camera: camera, fobId: fobId),
    ),
  ));
  await tester.pump(); // let the details load
}

void main() {
  testWidgets('shows a place with its creator and ratings', (tester) async {
    final fountain = fountainJson();
    final backend = FakeBackend()
      ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountain, ratings: [
        fountainRatingJson(rater: 'bob'),
        fountainRatingJson(id: 'fountrate_2', rater: 'carol'),
      ]))
      ..install();

    await showDetails(tester, 'fount_1');

    expect(find.text('Library 2nd floor fountain'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('4.3 stars'), findsOneWidget);
    expect(find.text('bob'), findsOneWidget);
    expect(find.text('carol'), findsOneWidget);
    expect(backend.requestsTo('fobs/fount_1/details'), hasLength(1));
    expect(backend.requestsTo('fobs/fount_1/details').single.headers['Authorization'], 'fake-access-token');
  });

  testWidgets('shows "Deleted user" when the creator deleted their account', (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/bath_1/details', fobDetailsJson(bathroomJson(creator: 'dana'), creatorDeleted: true))
      ..install();

    await showDetails(tester, 'bath_1');

    expect(find.text('Union ground floor restroom'), findsOneWidget);
    expect(find.text('Deleted user'), findsOneWidget);
    expect(find.text('No ratings available'), findsOneWidget);
  });

  testWidgets("shows a fountain's and a bathroom's info", (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountainJson(bottleFiller: false)))
      ..on('GET', 'fobs/bath_1/details', fobDetailsJson(bathroomJson(gender: 'female', babyChanger: true)))
      ..install();

    await showDetails(tester, 'fount_1');
    expect(find.text('No bottle filler'), findsOneWidget);

    await showDetails(tester, 'bath_1');
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Period products'), findsOneWidget);
    expect(find.text('Baby changer'), findsOneWidget);
  });

  testWidgets('anyone can edit the details, which saves and reloads', (tester) async {
    var bottleFiller = false;
    final backend = FakeBackend()
      // The creator is bob, so alice isn't the creator
      ..onRequest('GET', 'fobs/fount_1/details',
          (_) => FakeResponse(200, fobDetailsJson(fountainJson(creator: 'bob', bottleFiller: bottleFiller))))
      ..onRequest('PUT', 'fobs/fount_1', (request) {
        bottleFiller = jsonDecode(request.body)['bottle_filler'];
        return FakeResponse(200, fountainJson(creator: 'bob', bottleFiller: bottleFiller));
      })
      ..install();

    await showDetails(tester, 'fount_1');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing, reason: "only the creator can rename");
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();

    // Nothing to save until something changes
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);
    await tester.tap(find.text('Has a bottle filler'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.requestsTo('fobs/fount_1', method: 'PUT').single.body), {'bottle_filler': true});
    expect(find.text('Bottle filler'), findsOneWidget);
    expect(backend.requestsTo('fobs/fount_1/details'), hasLength(2));
  });

  testWidgets('the creator can rename, and the name is trimmed', (tester) async {
    var name = 'Library 2nd floor fountain';
    final backend = FakeBackend()
      ..onRequest('GET', 'fobs/fount_1/details', (_) => FakeResponse(200, fobDetailsJson(fountainJson(name: name))))
      ..onRequest('PUT', 'fobs/fount_1/name', (request) {
        name = jsonDecode(request.body)['name'];
        return FakeResponse(200, fountainJson(name: name));
      })
      ..install(); // as alice, the creator

    await showDetails(tester, 'fount_1');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();

    // Blank names can't be saved
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save')).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '  Library fountain by the stairs ');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.requestsTo('fobs/fount_1/name').single.body), {'name': 'Library fountain by the stairs'});
    expect(find.text('Library fountain by the stairs'), findsOneWidget);
  });

  testWidgets('going back after an edit tells the map to refresh', (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountainJson()))
      ..on('PUT', 'fobs/fount_1/name', fountainJson(name: 'New name'))
      ..install();

    Object? result = 'not popped';
    await tester.pumpWidget(TestStoreScope(
      child: MaterialApp(
        home: Builder(builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.push(context, MaterialPageRoute(builder: (_) => FobDetailView(
                settingsController: SettingsController(SettingsService()), camera: camera, fobId: 'fount_1')));
          },
          child: const Text('open'),
        )),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('offers to edit your rating once you have rated the place', (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountainJson(creator: 'bob'), ratings: [fountainRatingJson(rater: 'carol')]))
      ..on('GET', 'fobs/fount_2/details', fobDetailsJson(fountainJson(id: 'fount_2', creator: 'bob'), ratings: [
        fountainRatingJson(rater: 'carol'),
        fountainRatingJson(id: 'fountrate_2', fobId: 'fount_2', rater: 'alice', pressure: 2),
      ]))
      ..install(); // as alice

    await showDetails(tester, 'fount_1');
    expect(find.text('Add Rating'), findsOneWidget);

    await showDetails(tester, 'fount_2');
    expect(find.text('Edit your rating'), findsOneWidget);
    await tester.tap(find.text('Edit your rating'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Edit your rating'), findsOneWidget);
  });
}
