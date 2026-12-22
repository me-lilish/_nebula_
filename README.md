# _nebula_
jounior astronunt mission

## Phone apps (Android and iPhone)

The phone apps are the same LÖVE game as on the PC, running on LÖVE's official
native engine for Android and iOS (not a web page). Same code, art, sound and
saves; touch controls are on from the start, Read Aloud is PC & web only.

**Android** (`.apk`), built on Windows:

    python tools/build_android.py build/JuniorAstronaut.apk

Needs Java, Android SDK build-tools 34, LÖVE's `love-11.5-android-embed-norecording.apk`
and apktool (paths at the top of the script). Signed with a local test key;
a store release needs its own key (`NEBULA_KEYSTORE`, `NEBULA_KEY_PASS`).

**iPhone / iPad**: built on a GitHub cloud Mac by `.github/workflows/ios.yml`
(run it from the Actions tab). It builds for the iPhone simulator, runs the
game there and saves a screenshot. Installing on real iPhones or the App Store
needs an Apple Developer account for signing.
