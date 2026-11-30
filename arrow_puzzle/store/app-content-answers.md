# App content answers

Play Console → Policy → App content. Answer each section as below; the reasons
matter if a reviewer asks.

## Privacy policy

Upload `store/privacy-policy.html` somewhere public and paste the URL. A single
static page is enough. GitHub Pages, Cloudflare Pages, or any static host works;
`openbot.site` can host it too if you want a one-click option.

## App access

> All functionality is available without special access.

There is no login, no account and no gated content. The online mode connects
anonymously; a reviewer can open Duel → Online → Quick match and land in a
lobby without any credentials.

## Ads

> Yes, my app contains ads.

Google Mobile Ads SDK (AdMob) is integrated. Formats: banner at bottom of screen,
interstitial between levels, rewarded video for hints/coins, native advanced on home
screen, app open on launch. No personal data collected beyond ad network identifiers
(AAID/GAID). User may opt out of rewarded ads.

Ad formats: banner, interstitial, rewarded, native advanced, app open.

Expected format delivery:
- Banner: bottom of home screen, always visible
- Interstitial: between levels, after loss, before restart
- Rewarded: when user opts in for hints or extra heart after lose
- Native advanced: custom card on home screen
- App open: on app launch and resume

## Content ratings (IARC questionnaire)

- Category: **Game**
- Violence: none
- Sexuality: none
- Language: none
- Controlled substances: none
- Gambling: **no** real-money gambling, no simulated gambling with real value
- User-generated content: **none** (no chat, no profiles, no sharing)
- Shares location: **no**
- Allows users to interact online: **yes** — but only an anonymous race; no
  personal information is exchanged, no free-text communication exists
- Purchases: none

Expected result: **Everyone / PEGI 3 / ESRB E**.

## Target audience

- Age groups: **13+** only.

Choosing 13+ keeps the app out of the Families programme, which would add
requirements (a certified ads SDK, stricter policy review) that do not fit a
game with no ads and no accounts. The content itself is suitable for all ages;
this is a policy-scope choice, not a content one.

## Data safety

> Does your app collect or share any of the required user data types? **Yes.**

What actually happens, and why "yes" is accurate:

- Google Mobile Ads SDK collects advertising ID (AAID/GAID) for ad reporting and
  measurement. User can opt out in device settings.
- Progress, coins, stars, settings and streaks are stored **on the device**
  (local storage). Nothing leaves it.
- Online duels send a random session id, the board seed, and a cleared-arrow
  count to the duel server **in memory only**. The server keeps no database, no
  log of players, and no history; rooms are deleted minutes after they end.
  Under Google's definition, data processed only in memory and not stored is
  not "collected".
- No analytics, no crash reporting beyond what AdMob collects, no advertising ID
  persisted, no location, no contacts, no device identifiers persisted beyond
  what AdMob requires.

If you later add more analytics or change ad networks, this declaration must change.

## News app

> No.

## COVID-19 contact tracing

> No.

## Financial features

> None.

## Government app

> No.

## Advertising ID

> The app uses an advertising ID for ad reporting and measurement.

The app uses the advertising ID for ad reporting and measurement. User can opt
out in device settings.

## Photo/video permissions, health, SMS

`INTERNET` for online duels, `POST_NOTIFICATIONS` and
`RECEIVE_BOOT_COMPLETED` for the opt-in daily reminder at 19:00, and `VIBRATE`
for haptics.

No camera, microphone, location, contacts, storage or advertising ID (beyond what
AdMob requires for ad reporting).

## Notifications

The daily reminder is a **local notification**: the app schedules it on the
device with `flutter_local_notifications` at 19:00, two weeks ahead, and
re-arms it on launch. There is no push service, no Firebase, no token, and no
message from any server. Turning the toggle off cancels the schedule. Because
nothing is transmitted, the data safety answers stay "No data collected".