import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:zustand/zustand.dart';

// Stands in for flutter_zustand's StoreScope in widget tests. StoreScope disposes every store when
// it's torn down, but that cleanup is asynchronous and never finishes under a test's fake clock, so
// the next test would get closed stores back. This provides the same store locator to widgets that
// select() from stores, without disposing anything, so stores carry over between tests (set them
// up at the start of each one, e.g. with FakeBackend.install).
class TestStoreScope extends StatelessWidget {
  const TestStoreScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InheritedProvider<StoreLocator>.value(
      value: StoreLocator(),
      startListening: (element, locator) => locator.changes.listen((_) => element.markNeedsNotifyDependents()).cancel,
      lazy: false,
      child: child,
    );
  }
}
