---
name: Flutter store release builds
description: Builds signed, obfuscated Flutter release artifacts (Android
  AAB/APK and iOS TestFlight IPA) and verifies them before store upload. Use
  when asked to generate an Android release bundle or upload a build to
  TestFlight.
---

## Procedure

1. **Preflight.** Read `version:` in `pubspec.yaml`; run `flutter analyze` and `flutter test`. Stop on failures, since a broken build wastes a store upload slot.
2. **Bump the build number.** Increment the `+N` build number (Android `versionCode` / iOS `CFBundleVersion`), keeping the marketing version in sync across platforms. Do this before every upload, because stores reject a duplicate build number. Commit the bump.
3. **Build Android.** Run `tool/build_release.sh`. Never hand-roll `flutter build appbundle` for release, because the script compiles from a temp copy so no developer home path is embedded in `libapp.so`; a manual build leaks absolute paths into the binary.
4. **Verify every ABI, not just the default.** For each of `arm64-v8a`, `armeabi-v7a`, `x86_64`, extract `base/lib/<abi>/libapp.so` from the AAB and grep the strings for `/Users/` and `/home/`; require zero hits. Checking one ABI misses the others because each ships its own snapshot.
5. **Confirm signing.** Inspect the AAB for the upload certificate (e.g. `META-INF/UPLOAD.RSA`) and confirm it was signed with the project's upload keystore (`android/keystore/upload.jks`, alias `upload`). Play rejects bundles signed with a debug or wrong key.
6. **Preserve symbols.** Keep `build/symbols/` from the obfuscated build and tell the user to retain or upload it; without it, Play crash reports are unreadable.
7. **Build iOS for TestFlight.** Bump the iOS build number, then archive and export a release IPA with the existing App Store distribution profile and export options (`flutter build ipa --release`, or `xcodebuild archive` plus `-exportArchive`). Exporting with a development profile produces an IPA TestFlight will not accept.
8. **Upload iOS.** Upload the IPA with the App Store Connect API key (`xcrun altool --upload-app -f <ipa> -t ios --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER"`; key file lives under the standard private-keys directory). Reference credentials from environment variables, never print them.
9. **Assign testers.** After processing completes, attach the build to the Internal Testers group. Note that external testing requires Beta App Review first.
10. **Report store follow-ups, do not silently skip them.** Mention outstanding Data safety, ads declaration, privacy policy URL, and version-record state (a TestFlight build does not create a public App Store version). These block or delay release even when the binary is fine.

## Result

Return a compact table: artifact, path (project-relative and absolute only if the user asks), size. State package/bundle ID, versionName, versionCode/build number, signing key, symbol location, and the single next action (e.g. upload AAB to a Play track, accept TestFlight invite). If asked for the file, attach the AAB for Play and the APK for sideloading, labelled by purpose. Report Apple's non-blocking warnings (deployment target, SDK) as advisories with their deadlines.

## Check before finishing

- Version and build number are higher than the last uploaded build.
- All ABIs are path-clean and the AAB carries the upload signature.
- Tests and analyzer passed on the committed revision.
- Symbols directory exists and its location is reported.
- Never claim the app was installed or heard on a device; say what was and was not verified.
