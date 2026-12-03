import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_detail_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/profile_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);
final settings = SettingsController(SettingsService());

Map<String, dynamic> profileJson(String fullName) => {'full_name': fullName, 'picture_link': 'https://example.com/me.jpg'};

Future<void> showScreen(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(TestStoreScope(child: MaterialApp(home: screen)));
  await tester.pump();
}

void main() {
  testWidgets("shows your own profile, with your name and contributions", (tester) async {
    final backend = FakeBackend()
      ..on('GET', 'profiles/alice', profileJson('Alice Smith'))
      ..on('GET', 'me/contributions', contributionsJson(
        fobs: [fountainJson()],
        ratings: [fountainRatingJson(id: 'fountrate_3', fobId: 'fount_9', rater: 'alice')],
      ))
      ..install(); // as alice

    await showScreen(tester, ProfileView(settingsController: settings, camera: camera));

    expect(find.text('Alice Smith'), findsOneWidget);
    expect(find.text('@alice'), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    expect(find.text('Library 2nd floor fountain'), findsOneWidget);
    expect(find.text('Added Nov 1, 2026'), findsOneWidget);
    expect(backend.requestsTo('profiles/alice/contributions'), isEmpty);

    await tester.tap(find.widgetWithIcon(Tab, Icons.star));
    await tester.pumpAndSettle();
    expect(find.text('Fountain rating'), findsOneWidget);
    expect(find.text('Nov 1, 2026'), findsOneWidget);
    expect(find.textContaining('fount_9'), findsNothing, reason: 'no raw ids');
  });

  testWidgets("shows other users' profiles, without settings or editing", (tester) async {
    final backend = FakeBackend()
      ..on('GET', 'profiles/bob', profileJson(''))
      ..on('GET', 'profiles/bob/contributions', contributionsJson(fobs: [bathroomJson(creator: 'bob')]))
      ..install(); // as alice

    await showScreen(tester, ProfileView(settingsController: settings, camera: camera, username: 'bob'));

    // No full name, so just the username
    expect(find.widgetWithText(AppBar, 'bob'), findsOneWidget);
    expect(find.text('@bob'), findsNothing);
    expect(find.byIcon(Icons.settings), findsNothing);
    expect(find.byTooltip('Edit your name'), findsNothing);
    expect(backend.requestsTo('profiles/bob/contributions'), hasLength(1));
    expect(backend.requestsTo('me/contributions'), isEmpty);
  });

  testWidgets('edits your name', (tester) async {
    final backend = FakeBackend()
      ..on('GET', 'profiles/alice', profileJson(''))
      ..onRequest('PUT', 'profiles/alice', (request) => FakeResponse(200, jsonDecode(request.body)))
      ..on('GET', 'me/contributions', contributionsJson())
      ..install();

    await showScreen(tester, ProfileView(settingsController: settings, camera: camera));
    expect(find.text('alice'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit your name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Alice Smith ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.requestsTo('profiles/alice', method: 'PUT').single.body),
        {'full_name': 'Alice Smith', 'picture_link': 'https://example.com/me.jpg'});
    expect(find.text('Alice Smith'), findsOneWidget);
    expect(find.text('@alice'), findsOneWidget);
  });

  testWidgets("a place's creator links to their profile", (tester) async {
    FakeBackend()
      ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountainJson(creator: 'bob')))
      ..on('GET', 'profiles/bob', profileJson('Bob Jones'))
      ..on('GET', 'profiles/bob/contributions', contributionsJson(fobs: [fountainJson(creator: 'bob')]))
      ..install(); // as alice

    await showScreen(tester, FobDetailView(settingsController: settings, camera: camera, fobId: 'fount_1'));
    await tester.tap(find.text('bob'));
    await tester.pumpAndSettle();

    expect(find.text('Bob Jones'), findsOneWidget);
    expect(find.text('@bob'), findsOneWidget);
  });
}
