---
name: Flutter UI verification loop
description: "Runs the full verification loop for Flutter UI changes: test,
  analyze, then prove the result on an iOS simulator or with off-screen renders
  at three phone sizes. Use after any UI edit that must be shown working and
  looking correct."
---

# Flutter UI verification loop

Run every command from the Flutter project root.

## Procedure

1. **Inspect the target before editing.** Read the widget, its theme/data source, and the relevant tests. Find the existing preview or render harness under `test/`, `tool/`, or `previews/` before creating one.
   - Rule: reuse the existing harness; a second harness diverges from the real widget and produces misleading previews.

2. **Make the UI change in place.** Keep the surrounding structure, naming, and styling conventions. Reuse shared theme values and existing widgets rather than hard-coding one-off values.
   - Rule: change only the requested surface; unrelated refactors make visual regressions hard to isolate.

3. **Run the full test suite.**
   ```sh
   flutter test
   ```
   Expect all existing tests to pass, including the baseline 66. On failure, fix the implementation or update an assertion only when the behavior intentionally changed.
   - Rule: never skip, delete, or weaken a failing test to get green; that hides the regression the suite exists to catch.

4. **Run static analysis on application code.**
   ```sh
   flutter analyze lib
   ```
   Require zero errors. Accept only the known pre-existing `avoid_print` infos; fix every warning or error introduced by the change.
   - Rule: scope analysis to `lib`; analyzing generated or platform folders adds noise unrelated to the UI change.

5. **Choose the verification medium.**
   - **User requested the simulator:** list devices, boot the iPhone 17 simulator, then build and launch.
     ```sh
     flutter devices
     open -a Simulator
     flutter run -d "iPhone 17"
     ```
     If launching from a built app instead:
     ```sh
     flutter build ios --simulator
     xcrun simctl install booted build/ios/iphonesimulator/Runner.app
     xcrun simctl launch booted com.arrowpuzzle.beautypuzzle.app
     ```
     Confirm the app is visibly running before reporting success.
   - **Simulator off-limits, unavailable, or not requested:** before any off-screen render or screenshot test, check for a running `flutter run` session and kill it first (`pgrep -fl "flutter run"`, then `kill <pid>`): that session holds the Flutter tool lock, so the render test hangs 8–10 minutes and dies at its timeout, while the identical render finishes in about a second once the lock is free. Then pump the real widget off-screen at 320×568, 360×640, and 430×932. Render the default state, the changed state, and a representative shaped or milestone level. Save outputs under `previews/`.
   - Rule: never call an off-screen widget render device-verified; it cannot catch platform rendering, safe-area, or simulator-only issues.

6. **Inspect every preview for overflow and fidelity.** Check all three sizes for clipped text, overflowing rows, broken masks, and misplaced overlays. Fix constraints rather than shrinking content arbitrarily.
   - Rule: if the render harness lacks icon fonts or platform assets, state that icons/text are placeholders; otherwise the preview overstates final fidelity.

7. **Commit and push the finished change.**
   ```sh
   git status --short
   git add <changed source and test files>
   git commit -m "<concise UI change>"
   git push
   ```
   Rule: keep generated previews and scratch renders out of the commit unless the user asked for them; temporary artifacts bloat the repository.

8. **Report the result.** Include what changed, the files touched, test and analyzer outcomes, the verification medium, and the commit hash. Attach the previews or confirm the simulator launch.
   - Rule: when previews are off-screen, say plainly that the result is not device-verified; that keeps the evidence honest.

## How the user wants the result

- Lead with the outcome, then a short bullet list of changes.
- Show visual proof: simulator launch when requested, otherwise attached renders at the three standard widths.
- State verification as facts: all tests pass, analyzer has zero errors, previews show no overflow.
- If a reference cannot be reproduced in code, explain the gap directly instead of implying a match.
- Keep temporary files out of the repository and clean scratch renders after use.

## Check before finishing

- [ ] `flutter test` passes, including the full baseline suite.
- [ ] `flutter analyze lib` reports zero errors and only the five pre-existing `avoid_print` infos.
- [ ] Simulator app launched when requested, or previews rendered at 320×568, 360×640, and 430×932.
- [ ] Previews show no overflow and cover the default, changed, and shaped-level states.
- [ ] Off-screen output is labeled not device-verified.
- [ ] Source changes are committed and pushed; the commit hash is reported.
