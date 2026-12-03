import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/screens/map/open_map_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';

import 'support/fake_backend.dart';
import 'support/fake_location.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);

// Lets the map load and sheets animate (not pumpAndSettle, since the map's tiles keep it busy)
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('filters the places on the map', (tester) async {
    var results = [fountainJson(), bathroomJson()];
    final backend = FakeBackend()
      ..onRequest('GET', 'fobs', (_) => FakeResponse(200, results))
      ..install();
    fakeLocationServicesOff();

    await tester.pumpWidget(TestStoreScope(
        child: MaterialApp(home: Scaffold(
            body: OpenMapView(settingsController: SettingsController(SettingsService()), camera: camera)))));
    await settle(tester);
    expect(find.text('Library 2nd floor fountain'), findsOneWidget);
    expect(backend.requestsTo('fobs').last.url.queryParameters.containsKey('type'), isFalse);

    // Only bathrooms for women with a baby changer, which matches nothing here
    results = [];
    await tester.tap(find.byTooltip('Filter places'));
    await settle(tester);
    await tester.tap(find.text('Bathrooms'));
    await settle(tester);
    await tester.tap(find.text('Any'));
    await settle(tester);
    await tester.tap(find.text('Female').last);
    await settle(tester);
    await tester.tap(find.text('Has a baby changer'));
    await tester.tap(find.text('Apply'));
    await settle(tester);

    final query = backend.requestsTo('fobs').last.url.queryParameters;
    expect(query, containsPair('type', 'bathroom'));
    expect(query, containsPair('gender', 'female'));
    expect(query, containsPair('baby_changer', 'true'));
    expect(query.containsKey('sanitary_products'), isFalse);
    expect(find.text('No places here match your filters'), findsOneWidget);

    // Clearing goes back to everything
    results = [fountainJson()];
    await tester.tap(find.byTooltip('Filter places'));
    await settle(tester);
    await tester.tap(find.text('Clear'));
    await settle(tester);
    expect(backend.requestsTo('fobs').last.url.queryParameters.containsKey('type'), isFalse);
    expect(find.text('Library 2nd floor fountain'), findsOneWidget);
  });
}
