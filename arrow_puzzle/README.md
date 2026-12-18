# Arrow Girls: Beauty Puzzle

A calm, offline-first Flutter puzzle game: 10 worlds, 1,000 levels, shaped
boards, daily challenges, coins, stars, crowns, a bot duel and real online 1v1.
Tap arrows out of the grid — an arrow only escapes when nothing blocks its
straight path to the edge. A blocked tap costs a heart.

Built as a fuller Flutter take on the "tap away the arrows" genre, with
Dsky Solution's *Arrow Puzzle* as the feature reference. The store
title is `Arrow Girls: Beauty Puzzle`; the game content is unchanged by the
name.

## Play

```bash
flutter pub get
flutter run -d chrome        # or: flutter run -d macos / android device
```

Web build:

```bash
flutter build web --release
python3 -m http.server 8088 --directory build/web
```

Android APK: `flutter build apk --release` →
`build/app/outputs/flutter-apk/app-release.apk`

## Rules

- Every board cell starts with an arrow pointing up, right, down or left.
- An arrow can leave when every cell between it and the board edge is empty.
- Tap a clear arrow to slide it off the board.
- Tap a blocked arrow and you lose one of three hearts.
- Clear all arrows to win.
- Stars: 3 for no blocked taps, 2 for one, 1 for two or more.
- A **golden crown** is awarded for clearing a level on the first attempt with
  no blocked taps. It is never taken away.
- **Undo** steps back up to three successful moves per attempt.
- A **hint** highlights a safe arrow. Each level starts with 2 free hints
  (3 on the first ten); after that a hint costs a wallet hint or 40 coins.
- Running out of hearts offers one **extra heart for 40 coins** per attempt.

### Special arrows

The basic board is one tap per arrow, but three ideas join in as the worlds
go on:

| From level | Mechanic | How it reads |
| --- | --- | --- |
| 15 | **Cracked** | Two taps. The first chips it and never costs a heart. |
| 45 | **Double-headed** | It also leaves through the direction behind it. |
| 105 | **Stones** | Grey blocks that never move and never leave. Work around them. |

Each one is introduced by the world mascot's speech bubble on the exact board
where it first appears. Boards are still generated from the same reverse-order
construction, so every board stays clearable with stones accounted for.

## Content

- **10 worlds × 100 levels.** Grids grow from 4×4 to 9×9 across the worlds.
- **Shaped milestone boards** every 10th level: heart, crown, skull, diamond,
  cross, ring and star.
- **Daily challenge:** 6×6 date-seeded board, a streak calendar, +20 coins and
  a wallet hint on the first solve each day.
- **Seven-day reward ladder:** a Collect button on home pays 20 → 30 → 40 → 50 →
  60 → 70 → 120 coins, with a hint on days 3, 6 and the two-hint day 7; a
  missed day resets it.
- **Daily reminder:** opt-in local notification at 19:00, scheduled two weeks
  ahead, no push service and no account.
- **Duel:** two flavours. **Online** is a real 1v1 — quick match against a
  stranger, or a private room with a six-digit code a friend types in. **Bot
  practice** is offline and instant. Both pay 30 coins for a win.
- **Coins:** level clear = 5 + 5 per star + 10 for a new crown; daily = 20;
  duel = 30; missions = 50–100. Replaying a cleared level pays nothing.
- **The Cast:** 20 collectible characters. Buy one with coins, equip her, and
  she becomes the avatar in the game header, the speech bubble and the win
  screen. A few are gated behind worlds or crown counts.
- **Daily missions:** three goals rotate every day and pay coins. They reset at
  local midnight.
- **Streak freeze:** one free save per week. A single missed daily day is
  bridged automatically instead of ending the streak.
- **Share:** the win screen renders itself to an image and opens the system
  share sheet.
- **Music:** a generated ambient loop, toggled separately from sound effects.
- **Settings:** sound effects, music, haptics, reset progress.
- **Tutorial:** a first-run rules sheet plus the same sheet from Settings.

## What is in the box

| Piece | File |
| --- | --- |
| Board, arrows, escape animation, shake, hearts | `lib/ui/board_view.dart` |
| Rules, taps, hints, undo, revive, stars | `lib/game/game_controller.dart` |
| 10 worlds, level specs, daily and duel seeds | `lib/game/levels.dart` |
| Board silhouettes and masks | `lib/game/shapes.dart` |
| Guaranteed-solvable generator | `lib/game/puzzle_generator.dart` |
| Coins, records, streak, settings (JSON) | `lib/services/app_state.dart` |
| Sound effects and haptics | `lib/services/sound_service.dart`, `feedback_service.dart` |
| Home, world map, daily calendar, duel hub, bot race, game | `lib/screens/` |
| Online lobby and race | `lib/screens/online_duel_screen.dart` |
| Backend-agnostic duel API | `lib/services/online/duel_transport.dart` |
| WebSocket client | `lib/services/online/ws_duel_transport.dart` |
| Duel server (deployed on Railway) | `server/duel_server.ts` |
| Live client check against the server | `tool/live_duel_check.dart` |
| Shared controls and shape preview | `lib/ui/controls.dart`, `shape_preview.dart` |

## Online 1v1

The backend is one small Bun server that speaks WebSocket, deployed on Railway
as a single-file Function. Rooms live in memory; there is no database, no
account and no key in the app.

```
phone A ──┐                                  ┌── room snapshot ... progress
          ├── wss://…/ws  ──►  duel server ──┤
phone B ──┘   (Railway, one process)         └── room snapshot ... winner
```

- **One socket per player.** On connect the server sends a `welcome` with the
  player id; every later message is JSON with a `type`.
- **Quick match:** `quick` joins the queue and pairs with the next waiting
  player. The waiting player's seed and size are kept, so both get one board.
- **Friend room:** `create` returns a six-digit code; the friend sends `join`
  with it. Codes are unique among open rooms and die with the room.
- **Both play the same board** because the seed is stored on the room, not in
  either client.
- **Progress:** `progress` carries cleared count and hearts and is broadcast to
  both players, which is what drives the live "Them" counter.
- **First to finish wins:** `finish` keeps the first claim. `resign` (or losing
  all hearts, which the app treats the same way) hands the win to the opponent.
- **Drops:** a socket that goes away has 10 seconds to come back; after that the
  opponent wins. A waiting room closes when its host leaves.
- **No ranking:** W/L counts are local to the device. The server keeps no
  history, which is also why a restart only drops races in progress.

### The server

`server/duel_server.ts` is the whole thing — one file, no build step, no
dependencies. Routes: `/ws` (the duel protocol) and `/health` (JSON counts).

Deployed at `wss://arrow-duel-server-production.up.railway.app/ws` in the
Railway project `giving-trust`, service `arrow-duel-server` (region `sfo`).
To redeploy after editing the file, update the Function's source in the Railway
dashboard or with the Railway MCP `update-function-source-code` call; there is
no repo to push.

### Point the app somewhere else

The deployed URL is the built-in default, so a plain build has online play.
To use a local server:

```bash
# terminal 1
bun run server/duel_server.ts          # listens on :8080

# terminal 2
flutter run -d chrome --dart-define=DUEL_WS_URL=ws://127.0.0.1:8080/ws
```

### Live check

`dart run tool/live_duel_check.dart` signs in two real clients against the
deployed server and walks create → join → progress → finish, printing each
step. Pass a URL to test a local server instead.

## Publishing

`store/` holds everything for the Google Play listing: `listing.md` (copy),
`app-content-answers.md` (data safety, content rating), `privacy-policy.html`,
`PUBLISH.md` (the step-by-step console checklist), and the graphics in
`store/assets/` — 512 icon, 1024×500 feature graphic, eight 1170×2340 phone
screenshots. The release keystore lives in `android/keystore/` with its
passwords in `android/key.properties`; both are git-ignored and both must be
backed up. Bundle: `flutter build appbundle --release`.

## Level generation

Boards are built backwards from a solution rather than filled randomly: cells
are placed from the centre outwards, and every arrow gets a direction whose ray
to the edge is still empty at placement time. Removing arrows in the reverse
order therefore always clears the board. Because a legal removal only ever
frees space, any legal order also works — so a generated board can never
dead-end.

The same proof holds for shaped boards: cells outside the mask are simply empty
from the start, so a masked cell still has a clear lane toward its nearest
border when it is placed. Shaped boards therefore generate exactly the cells in
their silhouette and stay solvable.

## Tests

```bash
flutter test
```

53 tests cover escape rules, solvability for every shape at 7×7 and 9×9,
determinism, the 1,000-level roadmap, mask silhouettes, taps, hearts, hints,
undo, revive, rewards, crowns, daily streaks, persistence, small-phone layout
for home, world, daily, game and duel, and the online duel: pairing, room codes,
one-claim wins, resign, online coins, and the lobby-to-race flow.

## Notes

- Progress is stored locally with `shared_preferences` as one JSON blob; there
  is no account or login. Ads go through AdMob. Anonymous usage events and
  error reports go to PostHog (`lib/services/analytics.dart`) and can be turned
  off in Settings → Usage analytics. Online duels send only the board seed,
  progress counters and the winner. See `store/analytics.md` for every event.
- The display name "Arrow Girls: Beauty Puzzle" lives in
  (`android:label`, `web/index.html`, `ios/Runner/Info.plist`).
- Sound effects are generated WAV files in `assets/sounds/`, played with
  `audioplayers`.
