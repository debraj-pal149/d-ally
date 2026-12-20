# d·ally website

Short marketing site for the App Store listing (US & India).

## Pages

- `index.html` - home (uses real Day, Calendar, and Sunday review screenshots, plus decorative rhythm art in `assets/`)
- `privacy.html` - Privacy Policy
- `terms.html` - Terms of Use

Replace `assets/app-day.png`, `assets/app-calendar.png`, and `assets/app-week.jpg` anytime with fresher device captures.

## Run locally

```bash
cd website
python3 -m http.server 8765
```

Open http://localhost:8765

Localhost sends events to the Mixpanel development project. Production domains send events to the
production project. Generate the ignored browser configuration from the app's existing token file:

```bash
./scripts/generate-web-mixpanel-config.sh
```

See `docs/ANALYTICS_EVENTS.md` for the complete event and property catalog.

## Production

- Firebase account: **debraj@theminarnet.com** only (project `d-ally-f0f63`)
- Domain: **dallytasks.app** (Namecheap) → Hosting site `d-ally-f0f63`
- Temporary URL: https://d-ally-f0f63.web.app
- Before deploy: run `./scripts/generate-web-mixpanel-config.sh`
- Deploy: `firebase deploy --only hosting` from the repo root (CLI must be logged in as theminarnet)
- App Store Privacy Policy URL: `https://dallytasks.app/privacy`
- Terms: `https://dallytasks.app/terms`

## App Store

- Listing: https://apps.apple.com/app/d-ally/id6829776285
- Confirm `debraj@theminarnet.com` is monitored and matches App Store Connect.
- Privacy Policy URL in App Store Connect: `https://dallytasks.app/privacy`
