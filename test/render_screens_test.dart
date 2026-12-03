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
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_history_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/map/open_map_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/profile_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/login_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/reset_password_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/signup_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/welcome_screen.dart';

import 'support/fake_backend.dart';
import 'support/fake_location.dart';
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
const backgroundImages = ['assets/images/home.jpg', 'assets/images/flutter_logo.png'];

const camera = CameraDescription(name: 'none', lensDirection: CameraLensDirection.back, sensorOrientation: 0);

class ScreenToRender {
  const ScreenToRender(this.build, {this.signedIn = true, this.interact});

  final Widget Function() build;
  // Whether to be signed in (as alice)
  final bool signedIn;
  // Taps etc. before rendering, to show menus, dialogs and sheets
  final Future<void> Function(WidgetTester tester)? interact;
}

// Taps the item in a screen's popup menu (e.g. the fob detail screen's options)
Future<void> Function(WidgetTester) tapMenuItem(String item) => (tester) async {
  await tester.tap(find.byType(PopupMenuButton<String>));
  await settle(tester);
  await tester.tap(find.text(item));
  await settle(tester);
};

Map<String, ScreenToRender> screens(SettingsController settings) {
  fountainDetails() => FobDetailView(settingsController: settings, camera: camera, fobId: 'fount_1');
  bathroomDetails() => FobDetailView(settingsController: settings, camera: camera, fobId: 'bath_1');
  return {
    'welcome': ScreenToRender(() => WelcomeScreen(settingsController: settings, camera: camera), signedIn: false),
    'login': ScreenToRender(() => LoginScreen(settingsController: settings, camera: camera), signedIn: false),
    'signup': ScreenToRender(() => SignupScreen(settingsController: settings, camera: camera), signedIn: false),
    'reset_password': ScreenToRender(() => const ResetPasswordScreen(email: 'you@example.com'), signedIn: false),
    'map': ScreenToRender(() => OpenMapView(settingsController: settings, camera: camera)),
    'map_filters': ScreenToRender(() => OpenMapView(settingsController: settings, camera: camera),
        interact: (tester) async {
          await tester.tap(find.byTooltip('Filter places'));
          await settle(tester);
          await tester.tap(find.text('Bathrooms'));
          await settle(tester);
        }),
    'fountain_details': ScreenToRender(fountainDetails),
    'fountain_details_menu': ScreenToRender(fountainDetails, interact: (tester) async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await settle(tester);
    }),
    'fountain_edit_details': ScreenToRender(fountainDetails, interact: tapMenuItem('Edit details')),
    'fountain_rename': ScreenToRender(fountainDetails, interact: tapMenuItem('Rename')),
    'fountain_history': ScreenToRender(() => const FobHistoryView(fobId: 'fount_1')),
    // alice has rated this one
    'fountain_rated_details': ScreenToRender(
        () => FobDetailView(settingsController: settings, camera: camera, fobId: 'fount_2')),
    'bathroom_details': ScreenToRender(bathroomDetails),
    'bathroom_edit_details': ScreenToRender(bathroomDetails, interact: tapMenuItem('Edit details')),
    'profile': ScreenToRender(() => ProfileView(settingsController: settings, camera: camera)),
    'profile_ratings': ScreenToRender(() => ProfileView(settingsController: settings, camera: camera),
        interact: (tester) async {
          await tester.tap(find.widgetWithIcon(Tab, Icons.star));
          await settle(tester);
        }),
    'other_profile': ScreenToRender(() => ProfileView(settingsController: settings, camera: camera, username: 'dana')),
  };
}

int ago(Duration duration) => DateTime.now().subtract(duration).millisecondsSinceEpoch;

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
    ..on('GET', 'fobs/fount_2/details', fobDetailsJson(fountainJson(id: 'fount_2', name: 'Gym fountain', creator: 'bob'),
        ratings: [fountainRatingJson(id: 'fountrate_9', fobId: 'fount_2', rater: 'alice', pressure: 2)]))
    ..on('GET', 'fobs/fount_1/changes', [
      fobChangeJson(1, {'action': 'create', 'name': 'Library fountain', 'location': locationJson(),
          'info': {'bottle_filler': false}}, changedAt: ago(const Duration(days: 12))),
      fobChangeJson(2, {'action': 'update_info', 'from': {'bottle_filler': false}, 'to': {'bottle_filler': true}},
          username: 'bob', changedAt: ago(const Duration(days: 3))),
      fobChangeJson(3, {'action': 'rename', 'from': 'Library fountain', 'to': 'Library 2nd floor fountain'},
          changedAt: ago(const Duration(hours: 5))),
    ])
    ..on('GET', 'profiles/alice', {'full_name': 'Alice Smith', 'picture_link': 'https://i.imgur.com/JGmoHaP.jpeg'})
    ..on('GET', 'profiles/dana', {'full_name': '', 'picture_link': 'https://i.imgur.com/JGmoHaP.jpeg'})
    ..on('GET', 'profiles/dana/contributions', contributionsJson(fobs: [bathroom]))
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

// Lets requests and animations finish. Not pumpAndSettle, since loading spinners never settle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> renderScreen(WidgetTester tester, ScreenToRender screen, Size size, double pixelRatio, String path) async {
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
      // The boundary is above the Navigator, so dialogs and sheets are included in the render
      builder: (context, child) => RepaintBoundary(key: const Key('screen'), child: child),
      home: screen.build(),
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
  await settle(tester);
  if (screen.interact != null) {
    await screen.interact!(tester);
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
          fakeLocationServicesOff();
          await renderScreen(
              tester, screen, device.size, device.pixelRatio, '$outputDir/${screenName}_$deviceName.png');
        });
      }
    }
  }, skip: outputDir.isEmpty ? 'Run tool/render_screens.sh to render screens' : false);
}
