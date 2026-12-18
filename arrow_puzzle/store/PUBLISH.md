# Publishing to Google Play

## Status

| Item | State |
| --- | --- |
| Package id | `com.arrowpuzzle.beautypuzzle.app` (permanent after first upload) |
| Version | `1.0.0` (versionCode `1`) |
| Release signing | `android/keystore/upload.jks`, wired in `android/app/build.gradle.kts` |
| Signed bundle | `build/app/outputs/bundle/release/app-release.aab` |
| App icon | Character art, source `store/assets/icon-source.jpg`; Android mipmaps + adaptive icon (`#4B0091` background), iOS AppIcon set |
| Store icon 512 | `store/assets/icon-512.png` (character art) |
| Feature graphic | `store/assets/feature-graphic.png` (1024×500, character art); arrow version kept as `feature-graphic-arrows.png` |
| Screenshots | 8 phone shots, 1170×2340 (`store/assets/screenshots/`) |
| Listing copy | `store/listing.md` |
| App content answers | `store/app-content-answers.md` |
| Privacy policy | `store/privacy-policy.html` — live at https://arrow-girls-legal.vercel.app |
| Play Console account | **you** — $25 one-off, identity verification |

Nothing above needs code changes; the rest is console work only you can do.

## Signing key — read this once

- Keystore: `android/keystore/upload.jks`
- Alias: `upload`
- Password: in `android/key.properties` (git-ignored)
- Certificate: `CN=Arrow by Arrow, O=Arrow by Arrow` — no personal name
- SHA-256:
  `CD:4A:AE:C2:17:F5:39:F3:FB:83:82:59:1F:EE:E9:E2:68:71:A6:33:7B:99:0C:FA:90:CF:DE:1C:91:8A:28:90`
- Valid for 10,000 days (~27 years).

The first keystore carried a personal name in the certificate owner, which
ships inside every sideloaded APK. It was replaced before any upload, so
nothing was lost; the old file is kept as
`android/keystore/upload-old-personal.jks` and can be deleted.

**Back up `upload.jks` and its password somewhere you will still have in five
years** (password manager attachment, encrypted backup). Google Play App
Signing protects the app-signing key, but the upload key is what proves updates
are yours. Losing it means a support request and a key reset before you can
ship the next version.

## Publish steps

1. **Create the app**
   - Play Console → All apps → Create app.
   - Name `Arrow Girls: Beauty Puzzle`, default language English (United States), type **App**,
     **Free**.
   - Accept the declarations (no ads, Play policies).

2. **Upload the first bundle**
   - Testing → Internal testing → Create new release.
   - Upload `build/app/outputs/bundle/release/app-release.aab`.
   - Play App Signing: choose **Use Google-generated key** (recommended) and
     keep `upload.jks` as the upload key.
   - Add release notes from `store/listing.md`.
   - Add your own Google account as an internal tester, roll out, install from
     the opt-in link, and play a real online duel on the device before going
     further.

3. **Store listing** (Grow → Store presence → Main store listing)
   - Paste name, short and full description from `store/listing.md`.
   - Upload `icon-512.png`, `feature-graphic.png`, and the 8 screenshots in
     numbered order.
   - Support email `hello@whispercar.com` and privacy URL
     `https://arrow-girls-legal.vercel.app` are already filled in.

4. **App content** (Policy → App content)
   - Work through `store/app-content-answers.md` section by section.
   - The data safety form is the one reviewers check hardest: the app now
     collects anonymous usage and error data through PostHog, plus ad data
     through AdMob. Follow the **Data safety** section in
     `store/app-content-answers.md` and keep it in step with the privacy
     policy.

5. **Host the privacy policy**
   - Upload `store/privacy-policy.html` to any static host and paste the URL.
   - Replace the placeholder email in the file first.

6. **Countries, then production**
   - Choose countries (all is fine).
   - Move the release from internal → closed → production. The first production
     review usually takes a few days.

## Before the first upload, if you want changes

These are free to change now and permanent later:

- **Package id** — now `com.arrowpuzzle.beautypuzzle.app` in `android/app/build.gradle.kts`
  (`namespace`, `applicationId`) and `android/app/src/main/kotlin/com/arrowbyarrow/`.
  No personal name in it, by rule. If you own a domain, `com.yourdomain.arrowbyarrow`
  is the conventional choice — decide before the first upload.
- **App name** — `android:label` in the manifest, plus the store listing title.
- **Version** — `version:` in `pubspec.yaml` (`1.0.0+1` → `1.0.1+2` for updates).

### One risk worth knowing

"Arrow Puzzle" is also the name of existing games on Play (Easybrain and a
DSky Solution title). A generic puzzle name is usually fine, but if either
publisher files a trademark complaint, Play removes the listing. If you want to
avoid that, pick a distinct name before uploading — for example
*Arrow Escape: Clear the Board*, *Lane Break*, or *Arrow Out*. Nothing in the
code depends on the display name.

## Rebuilding

```bash
./tool/build_release.sh               # AAB + APK, obfuscated, path-clean
dart run tool/live_duel_check.dart    # verify the online server, no app needed
python3 tool/make_store_art.py        # regenerate icon + feature graphic
```

Never build straight from your home folder. Dart bakes the source path into
`libapp.so`, so a build under `/Users/<you>/...` carries your account name
inside the shipped APK even when the package id is clean. `build_release.sh`
builds in a copy under `/tmp`, obfuscates, strips debug paths, and copies the
AAB, APK and `build/symbols` back. Keep `build/symbols` private; it is how you
read a crash stack later.

## After launch

- The duel server runs on Railway (project `giving-trust`, service
  `arrow-duel-server`) for roughly a cent a month at current load. If you stop
  paying, online duels stop but the offline game is unaffected.
- Bump the version in `pubspec.yaml` for every upload; Play rejects a reused
  versionCode.
- PostHog analytics and error reporting are wired (`store/analytics.md`); the
  privacy policy and data safety answers were updated on 18 December 2026. If
  you add a ranked ladder that stores match history, update both before that
  build ships.

## iOS

The same codebase builds for iOS and the launcher icon is already generated.
Publishing needs a paid Apple Developer account ($99/year), an App Store
listing, and a build on a Mac with full Xcode — which is not installed on this
machine, so that build is still unverified.

## Name and package id

Decide both before the first upload. The package id cannot be changed after,
and the name is what a trademark complaint would target.

Chosen:

| Field | Value | Limit |
| --- | --- | --- |
| App name | `Arrow Girls: Beauty Puzzle` | 30 chars, 26 used |
| Package id | `com.arrowpuzzle.beautypuzzle.app` | permanent |

**Name collision, accept it knowingly:** `Arrow Girls: Beauty Puzzle` is the
exact title of an existing app, `com.arrow.girls.and`, 50K+ installs. Play does
allow duplicate names, but Google's impersonation and misleading-metadata
policies give the original publisher grounds to report the listing, and a
reviewer can reject a title that promises a theme the screenshots do not show.
The game is currently a plain arrow puzzle with no beauty content, so the name
and the art disagree. Two ways to make it defensible before upload:

1. Add the theme — beauty/makeover framing, character art, before/after reveals
   on the board. Then the title matches the product.
2. Keep the name but differentiate: `Arrow Girls: Beauty Arrows` or
   `Arrow Beauty: Tap & Reveal`. Different enough to argue, still keyword-rich.

Package ids carry no personal name. Use `com.arrowpuzzle.beautypuzzle.app`, or a domain you own.

### Already applied

- `android/app/build.gradle.kts` — `namespace` and `applicationId` = `com.arrowpuzzle.beautypuzzle.app`
- `MainActivity.kt` moved to `android/app/src/main/kotlin/com/arrowbyarrow/`
- iOS bundle id = `com.arrowpuzzle.beautypuzzle.app` in `ios/Runner.xcodeproj/project.pbxproj`
- AAB and APK rebuilt against the new id

The upload keystore and alias stay as they are; only the id changed.

Trademark: Play name collisions were checked; USPTO/EUIPO registrations were
not. A paid search before launch is cheap insurance.

## Store listing translations

Seven locales, the same set the main competitor maintains:

| Locale | Title |
| --- | --- |
| de-DE | Arrow Girls: Pfeilrätsel |
| fr-FR | Arrow Girls : Flèches & Beauté |
| es-ES | Arrow Girls: Puzles y Belleza |
| ru-RU | Arrow Girls: Стрелки и красота |
| ja-JP | Arrow Girls：矢印パズル |
| ko-KR | Arrow Girls: 화살표 퍼즐 |
| zh-TW | Arrow Girls：箭頭解謎 |

Import: Play Console → Grow → Store presence → Main store listing →
Add translations → Import a file, then pick `store/translations.csv`.

- `store/translations.csv` — keeps paragraph breaks (try this first)
- `store/translations-single-line.csv` — same text, one line per field, for
  importers that reject embedded newlines
- Rebuild either with `python3 tool/make_translations.py`, which enforces
  title ≤ 30, short ≤ 80, full ≤ 4000

Both are UTF-8 with BOM. Text is machine-translated and should get a native
read-through before launch; titles deliberately differ from the competitor's
wording so the listings are not confused with theirs.
