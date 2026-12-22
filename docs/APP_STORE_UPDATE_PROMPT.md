# Optional App Store update prompt — implement this in another app

Copy this behavior. It is **not** a forced update. Apple still delivers the binary through the App Store. This only **tells** the person a newer listing exists and lets them open the store or dismiss.

Reference implementation in d·ally:

- `DAlly/Services/AppStoreUpdateService.swift`
- Wired in `DAlly/ContentRootView.swift`
- Tests: `AppStoreUpdateServiceTests` in `DAllyTests/DAllyLogicTests.swift`
- UI tests: `AppStoreUpdateUITests` in `DAllyUITests/CalendarFocusUITests.swift`

---

## What it is supposed to do

1. On launch and when the app becomes active, consider checking the live App Store version.
2. Compare that to **this install’s marketing version** (`CFBundleShortVersionString` / `MARKETING_VERSION`), **not** the build number (`CURRENT_PROJECT_VERSION`).
3. If the store version is **numerically newer**, show an alert:
   - Title: **Update available**
   - Body: a newer version is on the App Store; they can update now or stay
   - **Update** → open the App Store listing URL
   - **Not now** → dismiss
4. If versions are the same (treat `1.0` and `1.0.0` as equal), show **nothing**.
5. Not now (or dismissing the alert) remembers that store version. Do **not** show again until the store is newer than the dismissed version (e.g. they dismissed 1.1.0; 1.2.0 may show).
6. Do **not** block the app. Do **not** require the update.

Apple does not push the new binary just because this alert exists. People with auto App Updates on still get the binary from Apple on Apple’s schedule.

---

## When the network check runs

- **Try** the check: every cold launch (`.task`) and every time `scenePhase` becomes `.active`.
- **Actually hit Apple:** at most once every **12 hours** (`minimumCheckInterval`). If last check was sooner, skip (return nil). This is a throttle, not “only check twice a day in the UI.”
- Skip the prompt entirely until first-run onboarding is done, and don’t stack it on other sheets (editor, coach, notification primer, etc.).

---

## How to get the live store version

GET (no auth):

```
https://itunes.apple.com/lookup?id=<NUMERIC_APP_STORE_ID>
```

d·ally uses id `6829776285`. Replace with the other app’s id.

JSON:

```json
{ "resultCount": 1, "results": [{ "version": "1.0", "trackId": 6829776285 }] }
```

Use `results[0].version`. Timeout ~12s. Ignore cache (`reloadIgnoringLocalCacheData`). If the request fails, **fail closed**: no prompt.

Apple’s listing may say `1.0` while Xcode says `1.0.0`. Pad missing numeric parts with `0` so those are **equal**.

---

## Version compare (required)

Split on `.`, parse each part as `Int` (non-numeric → 0). Walk the longer array, missing parts = 0.

- `1.0.1` > `1.0.0` → offer
- `1.1` > `1.0.9` → offer
- `1.0` vs `1.0.0` → **not** newer
- `1.0.0` vs `1.0.1` (store older / same) → no offer

`shouldOffer(store, installed, dismissed)`:

- false if store is not newer than installed
- false if dismissed is set and store is **not** newer than dismissed
- else true

---

## Persistence (UserDefaults)

| Key | Meaning |
|---|---|
| `appStoreUpdate.lastCheckedAt` | `Date` of last **network** lookup |
| `appStoreUpdate.dismissedStoreVersion` | Store version string the user dismissed |

Update both **Update** and **Not now** (and alert dismiss) to set dismissed to the version you showed, so they are not nagged for the same listing.

---

## UI

SwiftUI `.alert` is enough. **Update** opens the public listing URL, e.g. `https://apps.apple.com/app/<slug>/id<ID>`.

Do not use a custom “force update” screen. Do not disable the rest of the app.

---

## Shipping a new binary (so this prompt can fire)

The live d·ally store version is **1.0**. The next upload **must** use a marketing version **other than** `1.0` / `1.0.0` (e.g. `1.0.1` or `1.1.0`) **and** a new build number. Otherwise Connect rejects the binary and the lookup never shows a newer `version`, so the alert never appears.

After Apple **releases** that version, lookup `version` updates (sometimes with a delay). Then phones still on 1.0 can see the prompt on the next check (after the 12h throttle).

---

## Optional analytics

- `update_prompt_shown` — `{ store_version }`
- `update_prompt_result` — `{ result: update | not_now, store_version }`

---

## How to verify in Simulator (cannot 100% fake a real App Store release)

Network lookup cannot be a real “I just published 1.0.1” in Simulator. Inject a fake store version via launch argument:

```
-dally.fakeStoreVersion 9.9.9   → alert must appear
-dally.fakeStoreVersion 1.0.0   → alert must not appear (if installed is 1.0.0)
```

When the fake argument is set, **skip** the 12h throttle and **skip** the network.

Also unit-test compare, dismiss, and JSON parse.

Live sanity check: `curl -sS 'https://itunes.apple.com/lookup?id=<ID>'` and read `results[0].version`.

---

## What not to copy

- Do not compare **build numbers**.
- Do not force-quit or lock the app until they update.
- Do not check on every foreground **network** call; throttle.
- Do not assume Apple auto-updates all devices when you publish.
