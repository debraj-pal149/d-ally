# Analytics event catalog

This is the source of truth for d·ally analytics. Update it whenever an app or website event is
added, removed, or renamed. Event payloads must never include habit names, notes, or other user text.

## Shared conventions

- Event names use lowercase `snake_case`.
- iOS debug builds and localhost use the Mixpanel development project.
- App Store/release builds and public website domains use the production project.
- Website events include `event_source=website`, `environment`, `page_path`, `page_title`, `referrer_host`,
  `device_category`, and available `utm_source`, `utm_medium`, `utm_campaign`, and `utm_content`.
- iOS events include `event_source=ios_app`, `app_version`, `build_config`, and `auth_state` as
  super-properties.
- Mixpanel **user count is identity count, not people count**. One person can appear as several
  Mixpanel users: the install UUID while signed out, the Firebase uid after sign-in, a new install
  UUID after reinstall, and a second Firebase uid if Apple and Google were never linked.

## iOS identity

The app has two Mixpanel identities.

1. **Guest / local:** a UUID created on first launch and stored in `analytics.installUUID`. This is
   `distinct_id` while signed out.
2. **Account:** the Firebase uid after Apple or Google sign-in.

Rules:

- Cold launch identifies with the Firebase uid when a session is restored. Otherwise it identifies
  with the install UUID.
- Super property `auth_state` is `account` or `local`.
- Sign-in calls Mixpanel `identify` with the Firebase uid. Later events must not keep the install UUID.
- Sign-out or account delete calls Mixpanel `reset()`, then `identify` with the same install UUID.
  `auth_state` returns to `local`.
- The install UUID is kept across sign-out. A new guest id is minted only after reinstall.
- People properties may store `auth_uid` after sign-in. Do not use email as the Mixpanel id. Apple
  Hide My Email can be a private relay address.
- The app identifies. It does not alias, and it does not auto-link Apple and Google accounts.
- Website Mixpanel profiles use a browser id and are separate from the iOS identities.

## Website events

| Event | When | Event-specific properties |
|---|---|---|
| `web_page_view` | Each HTML page load | Shared website properties |
| `web_app_store_clicked` | App Store CTA clicked | `cta_location`, `destination_url` |
| `web_engaged_time` | Every 15 focused, visible seconds | `seconds`, `session_engaged_seconds` |
| `web_scroll_depth` | First reach of each depth per page | `percent` (25, 50, 75, 100) |
| `web_section_viewed` | A main page section becomes at least 50% visible | `section` |
| `web_outbound_link_clicked` | Non-App-Store external link clicked | `destination_host`, `link_text` |

Development verification may emit `web_verifier_ping` with `verifier_run_id`. It is not a product
event and should be excluded from product dashboards.

## iOS app events

Development verification may emit `app_verifier_ping` with `verifier_run_id`. It is not a product
event and should be excluded from product dashboards.

### Lifecycle and navigation

| Event | When | Properties |
|---|---|---|
| `app_opened` | Cold launch or meaningful return from background | `trigger` (`launch`, `foreground`) |
| `tab_selected` | Main tab changes | `tab` |
| `deeplink_opened` | A `dally://` URL is handled | `host` |
| `calendar_day_opened` | Calendar day detail opens | — |
| `calendar_mode_changed` | Calendar display mode changes | `mode` |

### Onboarding and coaching

| Event | When | Properties |
|---|---|---|
| `welcome_continued` | Welcome CTA tapped | — |
| `onboarding_completed` | Initial profile step completes | `auth_state` (`account` or `local`) |
| `notif_priming_result` | Notification primer resolves | `result` (`allowed`, `denied`, `not_now`) |
| `day_coach_started` | Day coach begins | — |
| `day_coach_completed` | Day coach completes | `step` |
| `day_coach_highlight_tapped` | Highlighted coach target is tapped | `step` |

### Habits and daily activity

| Event | When | Properties |
|---|---|---|
| `habit_marked_kept` | A scheduled habit is marked kept | `source`, `day_kind` |
| `habit_skipped` | A scheduled habit is skipped | `source`, `day_kind` |
| `habit_log_cleared` | A kept/skipped status is cleared | `source`, `day_kind` |
| `day_note_saved` | A day note is saved | `source`, `day_kind` |
| `day_note_cleared` | A day note is removed | `source`, `day_kind` |
| `habit_editor_opened` | Habit editor appears | `mode` |
| `habit_editor_saved` | Habit is created or edited | `mode`, `repeat` |
| `habit_editor_deleted` | Habit is soft-deleted | — |
| `habit_editor_stopped` | Habit is stopped | Optional `source` |
| `habit_editor_restored` | Stopped habit is restored | — |
| `bookmark_saved` | Bookmark is created or edited | `mode` |
| `bookmark_deleted` | Bookmark is deleted | — |

### Weekly review

| Event | When | Properties |
|---|---|---|
| `week_review_banner_tapped` | Sunday review banner is tapped | — |
| `week_review_opened` | Weekly review sheet opens | `source` |
| `week_review_closed` | Weekly review sheet closes | `source` |

### Account and data

| Event | When | Properties |
|---|---|---|
| `sign_in_succeeded` | Apple or Google sign-in completes | `provider` |
| `sign_in_failed` | Sign-in fails | `reason` |
| `sign_out` | User signs out | `keep_local` |
| `account_deleted` | Account deletion completes | — |
| `history_exported` | History export is requested | — |
| `update_prompt_shown` | Optional App Store update alert appears | `store_version` |
| `update_prompt_result` | User taps Update or Not now | `result` (`update`, `not_now`), `store_version` |

## iOS user profile properties

| Property | Meaning |
|---|---|
| `auth_state` | `account` or `local` |
| `auth_provider` | Authentication provider, or `none` |
| `auth_uid` | Firebase uid after sign-in. Never email. |
| `app_version` | Installed app version |
| `build_config` | `debug` or `release` |
| `habit_count_live` | Current live habit count |
| `bookmark_count_live` | Current live bookmark count |
| `notifications_master_on` | Whether the app-level alerts switch is enabled |
| `activated` / `activated_at` | First kept or skipped action and timestamp |
| `last_action_at` | Most recent kept/skipped action timestamp |
| `lifetime_kept` | Incrementing kept-action count |
| `lifetime_skipped` | Incrementing skipped-action count |
| `lifetime_habits_created` | Incrementing created-habit count |
