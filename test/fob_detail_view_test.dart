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
      home: FobDetailView(settingsController: SettingsController(SettingsService()), camera: camera, fobId: fobId),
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
}
