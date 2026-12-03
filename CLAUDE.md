# hydRate mobile app

Flutter app for the hydRate backend (`../hydrate-backend`, github.com/aiden-gonzalez/hydrate-backend).

## Toolchain

Flutter, JDK 17 and the Android SDK live in `~/development` and may not be on `PATH`:

```
export JAVA_HOME=~/development/jdk17 ANDROID_HOME=~/development/android-sdk
export PATH=~/development/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH
```

CI uses the same Flutter version (see `.github/workflows/ci.yml`).

## Checks

- `flutter analyze` and `flutter test` before every PR; CI runs both and builds the Android bundle.
- Widget tests use the fake backend in `test/support/` (`FakeBackend`, `fixtures.dart`,
  `TestStoreScope`, `fakeLocationServicesOff`) rather than the network or plugins.
- `test/api_contract_test.dart` runs the app's real API client against a running backend. Run it when
  a change touches the API client or a backend endpoint the app uses:
  `flutter test test/api_contract_test.dart --dart-define=BACKEND_API_URL=http://localhost:3000`
  (backend started with `NODE_ENV=test PORT=3000 RATE_LIMIT_DISABLED=true`).

## Screens and screenshots

- `tool/render_screens.sh [name]` renders the screens listed in `test/render_screens_test.dart` to
  PNGs in `build/screenshots/`, at a typical and a small phone size, without a device. Use it to check
  layouts while working. Add new screens, sheets and dialogs to that list (an entry can tap through
  the screen first with `interact`).
- **Standard practice: every PR that changes what users see gets before/after screenshots.** After
  opening or updating the PR, run `tool/pr_screenshots.sh <PR number>`. It renders the base and head
  branches, pushes the images of changed and new screens to the `pr-screenshots` branch, and adds (or
  updates) a before/after comment on the PR. Check the comment's images before asking for review.

## Wording

- Say "period products" in anything users see (not "sanitary" or "menstrual" products). The backend's
  field is still called `sanitary_products`; that name is internal and stays.
- Feature labels use the same sentence-case phrasing when creating, editing and filtering: "Has a
  bottle filler", "Has period products", "Has a baby changer".
