# Analytics: events and funnels

PostHog project `734680` (host `https://us.i.posthog.com`), wired in
`lib/services/analytics.dart`. Players are identified only by a random id kept
in device storage; there is no account, name or email in an event.

- Switch: **Settings → Usage analytics**. Off means the SDK is never started on
  the next launch, and turning it off sends one final `analytics_opted_out`
  event before the SDK is silenced.
- Debug builds print every event in the console (prefix `analytics:`) and carry
  `build_mode = debug`, so test runs can be filtered out in PostHog.
- Uncaught Flutter and platform errors arrive as `$exception` events with
  `handled = false` and `source = flutter_framework` or `uncaught`.

## Automatic PostHog events

`$app_installed`, `$app_updated`, `$app_opened` (every foreground),
`$app_backgrounded`, plus `$screen` for every screen view (property
`$screen_name`: `home`, `game`, `world`, `daily`, `cast`, `duel_hub`,
`duel_bot`, `duel_online`).

## Events

### Lifecycle and navigation

| Event | Fired when | Key properties |
|---|---|---|
| `game_launched` | once per cold start | `first_open`, `platform`, `locale`, `build_mode` |
| `settings_opened` | Settings sheet opens | — |
| `rules_opened` | Full rules sheet opens | — |
| `setting_changed` | a toggle actually changes | `setting` (`sound`, `music`, `haptics`, `reminders`), `value` |
| `progress_reset` | Reset progress confirmed | `levels_cleared`, `coins`, `cast_owned` |

### Tutorial (How to play)

| Event | Fired when | Key properties |
|---|---|---|
| `tutorial_started` | sheet opens | `source` (`auto`, `settings`) |
| `tutorial_step_viewed` | a coach step appears | `step` (0-3), `step_name`, `attempt` |
| `tutorial_step_completed` | first arrow cleared | `step = 0`, `attempt` |
| `tutorial_mistake` | first blocked tap | `step`, `mistakes`, `attempt` |
| `tutorial_completed` | board cleared | `mistakes`, `moves`, `attempt` |
| `tutorial_failed` | three hearts gone | `mistakes`, `moves`, `arrows_remaining`, `attempt` |
| `tutorial_restarted` | Again / Try again | `attempt`, `reason` |
| `tutorial_closed` | Got it / Start playing / close icon | `outcome` (`completed`, `skipped`, `failed`), `step`, `attempt` |

### Level play

All level events carry the board facts: `level`, `mode` (`level` or `daily`),
`is_daily`, `world`, `world_name`, `daily_date`, `board_size`, `board_shape`,
`arrows_total`, `arrows_cleared`, `lives_start`, `hints_start`, `difficulty`,
`has_cracked`, `has_double_headed`, `stones`.

| Event | Fired when | Extra properties |
|---|---|---|
| `level_started` | game screen opens | `entry` (`home`, `world`, `daily`, `next`, `direct`), `attempt` |
| `level_completed` | board cleared and reward paid | `stars`, `mistakes`, `moves`, `arrows_remaining`, `time_ms`, `hints_used`, `undos_used`, `revived`, `coins_earned`, `hints_earned`, `first_clear`, `crown`, `new_best`, `streak`, `levels_cleared_total`, `entry`, `attempt` |
| `world_completed` | the 100th level of a world is first cleared | `world`, `world_name`, `levels_cleared_total`, `time_ms` |
| `level_failed` | all hearts lost | `mistakes`, `moves`, `arrows_remaining`, `progress_pct`, `time_ms`, `hints_used`, `undos_used`, `revived`, `entry`, `attempt` |
| `level_revived` | rewarded video granted 2 hearts | `hearts`, `time_ms`, `attempt` |
| `level_restarted` | Restart, Try again or Replay | `reason` (`in_game_restart`, `retry_after_loss`, `replay`), `attempt`, `arrows_remaining`, `mistakes`, `time_ms`, `hints_used` |
| `level_abandoned` | back / system back while still playing | `entry`, `attempt`, `moves`, `mistakes`, `arrows_remaining`, `progress_pct`, `time_ms`, `hints_used`, `undos_used`, `revived` |
| `hint_used` | a hint reveals a safe arrow | `source` (`free`, `wallet`), `hints_left`, `wallet_hints_left`, `arrows_remaining`, `time_ms` |
| `undo_used` | undo steps a move back | `undos_left`, `arrows_remaining`, `mistakes`, `time_ms` |
| `mechanic_intro_shown` | first board of cracked / double-headed / stones | `mechanic`, `level` |

### Economy and progression

| Event | Fired when | Key properties |
|---|---|---|
| `login_reward_claimed` | daily login ladder collected | `day` (1-7), `coins`, `hints`, `coins_after`, `hints_after`, `streak` |
| `daily_challenge_completed` | today's daily first cleared | `date`, `stars`, `time_ms`, `streak`, `coins`, `hints`, `daily_solved` |
| `mission_completed` | a daily mission reaches its target | `index`, `kind`, `target`, `reward` |
| `mission_claimed` | mission reward collected | `index`, `kind`, `target`, `reward`, `coins_after` |
| `character_purchased` | a cast member bought with coins | `cast_id`, `name`, `cost`, `coins_before`, `coins_after`, `owned_count`, `total_cast` |
| `character_equipped` | a cast member (or world mascot, `cast_id = -1`) worn | `cast_id`, `name`, `is_default_mascot`, `owned_count` |
| `character_locked_tapped` | locked portrait tapped | `cast_id`, `name`, `reason` (`gate` or `coins`), `cost`, `coins`, `gate` / `short_by` |
| `coins_spent` | reserved: only if a coin sink is added | `amount`, `coins_after` |
| `streak_freeze_used` | weekly freeze bridges a missed daily | `missed_day` |
| `analytics_opted_out` / `analytics_opted_in` | Usage analytics toggle changes | — |

### Duels

| Event | Fired when | Key properties |
|---|---|---|
| `duel_started` | bot countdown ends / online race begins | `mode` (`bot` or `online`), `arrows_total`, `attempt` (bot) or `action` (online) |
| `duel_matchmaking_started` | Quick match, create room or join room tapped | `action` (`quick`, `create`, `join`) |
| `duel_matched` | room entered | `action`, `opponent_ready` |
| `duel_error` | join / connection / room stream fails | `action`, `error` (truncated to 160 chars) |
| `duel_abandoned` | player confirms leaving a live online race | `mode = online` |
| `duel_finished` | reward recorded (bot or online) | `mode`, `won`, `time_ms`, `coins_earned`, `duel_wins` (bot) or `online_wins`, `online_losses` (online) |

### Ads

| Event | Key properties |
|---|---|
| `ads_init_failed` | `error` |
| `ad_banner_loaded` / `ad_banner_failed` | `placement = game_screen`, `error_code`, `error` |
| `ad_rewarded_loaded` / `ad_rewarded_load_failed` | `placement = extra_hearts`, `error_code`, `error` |
| `ad_rewarded_unavailable` | `placement`, `reason` (`busy`, `not_loaded`) |
| `ad_rewarded_shown` | `placement` |
| `ad_rewarded_earned` | `placement` |
| `ad_rewarded_dismissed` | `placement`, `earned` |
| `ad_rewarded_failed_to_show` | `placement`, `error_code`, `error` |

## Funnels to build in PostHog

Open **Product analytics → New insight → Funnel**, then paste the steps in
order. Use a 1-day conversion window for a single session, 7 days for
returning-player funnels.

1. **New-player activation** (does a first launch become a cleared level?)
   `game_launched` (filter `first_open = true`) → `tutorial_started` →
   `tutorial_completed` → `level_started` → `level_completed`
2. **Tutorial drop-off by step** (where they quit the tutorial)
   `tutorial_started` → `tutorial_step_viewed` (break down by `step_name`) →
   `tutorial_completed`, then compare with `tutorial_closed` broken down by
   `outcome` and `step`.
3. **Level funnel by difficulty** (which boards players quit or fail)
   `level_started` → `level_completed`, break down by `level` (or `world`,
   `board_shape`, `mode`). Add a second funnel `level_started` → `level_failed`
   broken down by `level` and `board_shape` to see stuck points. Filter
   `mode = level` to keep the daily out.
4. **Daily challenge habit**
   `game_launched` → `level_started` (filter `mode = daily`) →
   `daily_challenge_completed`, breakdown by `streak`. Retention insight on
   `daily_challenge_completed` (or `game_launched`) shows daily return.
5. **Rewarded-video revive**
   `level_failed` → `ad_rewarded_shown` (filter `placement = extra_hearts`) →
   `ad_rewarded_earned` → `level_completed`. Ad health funnel:
   `ad_rewarded_loaded` → `ad_rewarded_shown` → `ad_rewarded_earned`.
6. **Cast collection**
   `$screen` (filter `$screen_name = cast`) → `character_locked_tapped` →
   `character_purchased` → `character_equipped`. Use
   `character_locked_tapped` broken down by `reason` to see whether coins or
   gates are the blocker.
7. **Hints and undo**
   Trends of `hint_used` (break down by `source`) and `undo_used` against
   `level_completed`, to see whether free hints run out too early.
8. **Errors** — Trends of `$exception`, broken down by `source`.

## Not pre-built

The PostHog connection available in the build environment is read-only for
insights and dashboards, so these funnels are documented rather than saved on
the project. If the project is connected with write access later, save the
funnels above as insights on one "Arrow Girls — Funnels" dashboard.
