# Android build

The GitHub Actions workflow in `.github/workflows/android-build.yml` validates the Godot project and attempts an Android debug export whenever code is pushed to `main`.

The APK is published as a short-lived GitHub Actions artifact named `gta-kashmir-android-debug` when the export succeeds.

This is a development/debug APK, not a signed Play Store release. The build must pass in CI and the APK must be installed and tested on a real Android device before the project can be called playable or complete.

Target architecture: ARM64. The final download size is measured from the exported artifact; the under-300-MB goal is not guaranteed until then.
