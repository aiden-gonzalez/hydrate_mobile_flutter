import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Location is a plugin, which doesn't exist in widget tests, and its calls never complete under a
// test's fake clock. This answers them as if location services were turned off, so screens take
// their no-location path (the map stays on its default center).
void fakeLocationServicesOff() {
  for (final channel in ['flutter.baseflow.com/geolocator', 'flutter.baseflow.com/geolocator_android']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel(channel),
      (call) async => call.method == 'isLocationServiceEnabled' ? false : null,
    );
  }
}
