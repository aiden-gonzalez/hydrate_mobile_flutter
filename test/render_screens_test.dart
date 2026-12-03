// Renders screens to PNGs at phone sizes, for checking layouts without a device. Skipped unless an
// output folder is given; run it with tool/render_screens.sh, which writes to build/screenshots/.
//
// Screens are drawn by Flutter's real renderer, with the Roboto and Material Icons fonts loaded so
// text looks as it does on Android (tests otherwise draw every character as a box). Plugins and the
// network aren't available: screens that load data get it from FakeBackend (signed in as alice), and
// map tiles and photos don't load.
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/localization/app_localizations.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_detail_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/map/open_map_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/profile_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/login_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/reset_password_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/signup_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/welcome_screen.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_store_scope.dart';

const outputDir = String.fromEnvironment('RENDER_OUT');

// Physical pixels and pixel ratio of each device to render at
const devices = {
  'phone': (size: Size(1080, 2340), pixelRatio: 2.625), // 411x891, a typical Android phone
  'small': (size: Size(720, 1280), pixelRatio: 2.0), // 360x640, a small or older phone
};

// Images drawn as backgrounds (DecorationImage) rather than Image widgets, which have to be loaded
// up front to show up in a render
const backgroundImages = ['assets/images/home.jpg'];

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);

// Screens to render, and whether to be signed in (as alice) for them
Map<String, ({bool signedIn, Widget Function() build})> screens(SettingsController settings) => {
  'welcome': (signedIn: false, build: () => WelcomeScreen(settingsController: settings, camera: camera)),
  'login': (signedIn: false, build: () => LoginScreen(settingsController: settings, camera: camera)),
  'signup': (signedIn: false, build: () => SignupScreen(settingsController: settings, camera: camera)),
  'reset_password': (signedIn: false, build: () => const ResetPasswordScreen(email: 'you@example.com')),
  'map': (signedIn: true, build: () => OpenMapView(settingsController: settings, camera: camera)),
  'fountain_details': (signedIn: true,
      build: () => FobDetailView(settingsController: settings, camera: camera, fobId: 'fount_1')),
  'bathroom_details': (signedIn: true,
      build: () => FobDetailView(settingsController: settings, camera: camera, fobId: 'bath_1')),
  'profile': (signedIn: true, build: () => ProfileView(settingsController: settings, camera: camera)),
};

// What the data screens above load
FakeBackend fakeBackend() {
  final fountain = fountainJson();
  final bathroom = bathroomJson(creator: 'dana');
  return FakeBackend()
    ..on('GET', 'fobs', [fountain, bathroom])
    ..on('GET', 'fobs/fount_1/details', fobDetailsJson(fountain, ratings: [
      fountainRatingJson(rater: 'bob'),
      fountainRatingJson(id: 'fountrate_2', rater: 'carol', pressure: 3, taste: 4, temperature: 5),
    ]))
    // Its creator has deleted their account
    ..on('GET', 'fobs/bath_1/details', fobDetailsJson(bathroom, creatorDeleted: true, ratings: [bathroomRatingJson()]))
    ..on('GET', 'me/contributions', contributionsJson(
      fobs: [fountain, bathroomJson(id: 'bath_2', name: 'Gym locker room')],
      ratings: [fountainRatingJson(id: 'fountrate_3', rater: 'alice')],
    ));
}

Future<void> loadFont(String family, List<String> files) async {
  final fontsDir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(File('$fontsDir/$file').readAsBytes().then((bytes) => ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Future<void> renderScreen(WidgetTester tester, Widget screen, Size size, double pixelRatio, String path) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);

  // Same app setup as main.dart / app.dart
  await tester.pumpWidget(TestStoreScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', '')],
      home: RepaintBoundary(key: const Key('screen'), child: screen),
    ),
  ));

  // Image decoding happens outside the test clock, so wait for it before rendering
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(const Key('screen')));
    for (final image in backgroundImages) {
      await precacheImage(AssetImage(image), context);
    }
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  // Let requests and animations finish. Not pumpAndSettle, since loading spinners never settle.
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }

  // With --update-goldens this writes the PNG instead of comparing against it
  await expectLater(find.byKey(const Key('screen')), matchesGoldenFile(Uri.file(path)));
}

void main() {
  final settings = SettingsController(SettingsService());

  setUpAll(() async {
    await loadFont('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
    await loadFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  group('render screens', () {
    for (final MapEntry(key: screenName, value: screen) in screens(settings).entries) {
      for (final MapEntry(key: deviceName, value: device) in devices.entries) {
        testWidgets('$screenName ($deviceName)', (tester) async {
          fakeBackend().install(username: screen.signedIn ? 'alice' : null);
          await renderScreen(
              tester, screen.build(), device.size, device.pixelRatio, '$outputDir/${screenName}_$deviceName.png');
        });
      }
    }
  }, skip: outputDir.isEmpty ? 'Run tool/render_screens.sh to render screens' : false);
}
