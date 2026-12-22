# App Store Connect — Listing for d·ally

Paste into **App Store Connect → Your App → iOS App → version 1.0**.  
Screenshots live in `screenshots/asc/` (iPhone 6.9" / 17 Pro Max, portrait).

Copy below follows the same plain language as the app welcome screen and [dallytasks.app](https://dallytasks.app).

---

## Name (30 max)

```
d·ally
```

Fallback if the middle dot is rejected: `dally`

## Subtitle (30 max)

```
Reminders for everyday tasks
```

## Promotional text (optional, 170 max)

```
Set your daily tasks. Mark what you kept. Track consistency.
```

## Description

```
Reminders for everyday tasks.

Set your daily tasks. Mark what you kept. Track consistency.

• Create tasks you do every day at set times.
• Mark them kept, missed, or skipped as you go.
• See your consistency on the calendar anytime.
• Create Day Bookmarks to remember what you did on a particular date.

A small daily rhythm. No streak pressure. No public feed.

Use it without an account, or sign in with Apple or Google when you want your habits and history on every phone. Everything can stay on this phone if you prefer.

On Sunday, you can review your week in one glance.

Privacy: https://dallytasks.app/privacy
Terms: https://dallytasks.app/terms
```

## Keywords (100 max, commas, no spaces)

```
habit,daily,reminder,consistency,calendar,tasks,routine,tracker,bookmark,review
```

## URLs

| Field | Value |
|---|---|
| Support URL | `https://dallytasks.app` |
| Marketing URL (optional) | `https://dallytasks.app` |
| Privacy Policy URL | `https://dallytasks.app/privacy` |
| Support email | `debraj@theminarnet.com` |

## Category

- Primary: **Productivity**
- Secondary: **Lifestyle**

## Age rating

Complete the questionnaire as a simple personal productivity app (no social feed, no unrestricted web browsing in-app, no mature content).

Expected: **4+**

Day notes and bookmarks are private to the person using the app.

## Copyright

```
2026 Aagen Tech Private Limited
```

## App Review notes

Paste into **App Review Information → Notes** (and into the Resolution Center reply if asked).

```
SCREEN RECORDING
Physical-device recording of a typical flow (launch → welcome/skip → Day → add task → mark kept → Calendar → Settings → Profile sign-in optional → delete account if signed in):
https://youtube.com/shorts/KhtK_07WZ-Q?feature=share

1) PURPOSE AND AUDIENCE
d·ally is a personal daily-task reminder app for adults who want a simple private rhythm: set everyday tasks at set times, mark them kept / skipped / missed, and see consistency on a calendar. It is not a social network, not a game, and not a business/enterprise tool. Target audience: general consumers (US, India, and other App Store regions). Problem solved: lightweight daily reminders and honest day/week history without streak pressure or a public feed.

2) HOW TO ACCESS / DEMO
No demo account is required. Guest mode works immediately.
1. Launch the app. Finish or skip Welcome.
2. Day tab — tap + to add a daily task (time or finish-by). Mark kept or skip.
3. Calendar tab — see which days were kept; optional Day Bookmarks.
4. On Sunday, “Review your week” may appear from Day (weekly glance).
5. Settings — Privacy Policy, website (dallytasks.app), Terms, Support.
6. Optional: Profile — Sign in with Apple or Google to sync habits across devices. Not required for core use.
7. Account deletion (only if signed in): Profile → delete profile / synced data. Guest users have no server account to delete; local data is removed by deleting the app.

3) EXTERNAL SERVICES (core)
- Apple: Sign in with Apple, push notifications (local scheduling), App Store
- Google: Firebase Authentication, Cloud Firestore (sync when signed in), Google Sign-In
- Mixpanel: product analytics (usage events; not used for advertising tracking)
Privacy policy: https://dallytasks.app/privacy
Support: debraj@theminarnet.com

4) REGIONAL DIFFERENCES
The app functions consistently across all regions where it is available. No region-specific features, content packs, or restricted modes.

5) REGULATED INDUSTRY / PROTECTED MATERIAL
Not applicable. d·ally is a personal productivity / reminder app. It does not operate in a highly regulated industry and does not redistribute protected third-party media libraries.

6) OTHER
No in-app purchases. No user-generated public content, feeds, or messaging — day notes and bookmarks are private to the user. No content reporting/blocking UI is applicable. Free app.
```

## Screenshot captions (on the image)

1. **Your day** — Mark what you kept as you go.  
2. **Your calendar** — See which days you kept.  
3. **Your week** — On Sunday, see it in one place.  
4. **Show up every day.** — Reminders for everyday tasks.

## What’s New (1.0)

```
First release.
```

The live store version is **1.0**. The next upload must be a new marketing version (not 1.0 / 1.0.0) plus a new build. After that ships, the in-app **Update available** prompt can appear for people still on 1.0.

## Screenshot files (1320 × 2868, iPhone 6.9")

Framed store shots (upload these, in this order):

| File | What’s on it |
|---|---|
| `screenshots/asc/store-01-day.png` | Dark Day screen, 7 tasks |
| `screenshots/asc/store-02-calendar.png` | Calendar (same art as the website) |
| `screenshots/asc/store-03-week.png` | Weekly review (same art as the website) |
| `screenshots/asc/store-04-welcome.png` | Welcome / first help screen |

Raw captures (if you need to recompose): `screenshots/asc/raw/`  
Recompose: `screenshots/asc/compose_store_shots.sh`

Upload to the **iPhone 6.9"** slot in App Store Connect. Preview video is optional — skip for 1.0.
