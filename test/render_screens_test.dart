// Renders screens to PNGs at phone sizes, for checking layouts without a device. Skipped unless an
// output folder is given; run it with tool/render_screens.sh, which writes to build/screenshots/.
//
// Screens are drawn by Flutter's real renderer, with the Roboto and Material Icons fonts loaded so
// text looks as it does on Android (tests otherwise draw every character as a box). Plugins and the
// network aren't available, so screens that load data need it passed in.
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zustand/flutter_zustand.dart';
import 'package:hydrate_mobile_flutter/src/localization/app_localizations.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_service.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/login_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/reset_password_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/signup_screen.dart';
import 'package:hydrate_mobile_flutter/src/screens/startup/welcome_screen.dart';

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

Map<String, Widget Function()> screens(SettingsController settings) => {
  'welcome': () => WelcomeScreen(settingsController: settings, camera: camera),
  'login': () => LoginScreen(settingsController: settings, camera: camera),
  'signup': () => SignupScreen(settingsController: settings, camera: camera),
  'reset_password': () => const ResetPasswordScreen(email: 'you@example.com'),
};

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
  await tester.pumpWidget(StoreScope(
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
  await tester.pumpAndSettle();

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
    for (final MapEntry(key: screenName, value: buildScreen) in screens(settings).entries) {
      for (final MapEntry(key: deviceName, value: device) in devices.entries) {
        testWidgets('$screenName ($deviceName)', (tester) => renderScreen(
            tester, buildScreen(), device.size, device.pixelRatio, '$outputDir/${screenName}_$deviceName.png'));
      }
    }
  }, skip: outputDir.isEmpty ? 'Run tool/render_screens.sh to render screens' : false);
}
