import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/models/ratings.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_rating_create_view.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);

// Opens the rating screen from a button, and returns what it popped with
Future<Object? Function()> openRatingScreen(WidgetTester tester, {Rating? existingRating}) async {
  Object? result = 'not popped';
  await tester.pumpWidget(TestStoreScope(
    child: MaterialApp(
      home: Builder(builder: (context) => TextButton(
        onPressed: () async {
          result = await Navigator.push(context, MaterialPageRoute(builder: (_) =>
              FobRatingCreateView(camera: camera, fobId: 'fount_1', existingRating: existingRating)));
        },
        child: const Text('open'),
      )),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => result;
}

double sliderValue(WidgetTester tester, String label) {
  final slider = find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first, matching: find.byType(Slider));
  return tester.widget<Slider>(slider).value;
}

Future<void> submit(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.widgetWithText(ElevatedButton, label));
  await tester.tap(find.widgetWithText(ElevatedButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('adds a new rating', (tester) async {
    final backend = FakeBackend()
      ..on('POST', 'fobs/fount_1/ratings', fountainRatingJson(rater: 'alice'), status: 201)
      ..install();

    final result = await openRatingScreen(tester);
    expect(find.text('Add Rating'), findsOneWidget);
    await submit(tester, 'Submit');

    expect(jsonDecode(backend.requestsTo('fobs/fount_1/ratings', method: 'POST').single.body),
        {'pressure': 3, 'taste': 3, 'temperature': 3});
    expect(result(), isTrue);
  });

  testWidgets('edits an existing rating, starting from its values', (tester) async {
    final existing = Rating.fromJson(fountainRatingJson(rater: 'alice', pressure: 2, taste: 5, temperature: 4));
    final backend = FakeBackend()
      ..on('PUT', 'fobs/fount_1/ratings/fountrate_1', fountainRatingJson(rater: 'alice'))
      ..install();

    final result = await openRatingScreen(tester, existingRating: existing);
    expect(find.text('Edit your rating'), findsOneWidget);
    expect(sliderValue(tester, 'Pressure'), 2);
    expect(sliderValue(tester, 'Taste'), 5);
    expect(sliderValue(tester, 'Temperature'), 4);
    await submit(tester, 'Save');

    expect(jsonDecode(backend.requestsTo('fobs/fount_1/ratings/fountrate_1', method: 'PUT').single.body),
        {'pressure': 2, 'taste': 5, 'temperature': 4});
    expect(backend.requestsTo('fobs/fount_1/ratings', method: 'POST'), isEmpty);
    expect(result(), isTrue);
  });

  testWidgets('stays open and says so when saving fails', (tester) async {
    FakeBackend()
      ..on('POST', 'fobs/fount_1/ratings', 'You have already rated this fountain!', status: 400)
      ..install();

    final result = await openRatingScreen(tester);
    await submit(tester, 'Submit');

    expect(find.textContaining('Failed to submit rating'), findsOneWidget);
    expect(result(), 'not popped');
  });
}
