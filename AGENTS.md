# Repository agent instructions

## Verification is mandatory

After every action, verify that the intended result actually works. Do not treat editing code,
changing configuration, deploying, or completing a command without errors as sufficient proof.

Choose verification that matches the work, including as applicable:

- build, lint, type-check, and automated test runs;
- reproducing a bug before the fix and confirming it no longer reproduces afterward;
- opening and using the app or website and checking the affected behavior directly;
- simulator or device runs for iOS behavior;
- validation scripts, API reads, logs, screenshots, or production/preview fetches;
- post-deployment checks against the actual deployed destination.

When direct verification is impossible, state exactly what remains unverified and give the user a
short manual check. Never imply that a result was verified when only the implementation was checked.

## Browser and authentication

Whenever a login or interactive authentication step is required, always use Safari. Do not use an
in-app browser, Chrome, Edge, or another browser for authentication. Preserve the user's existing
Safari session and ask them to take over only when credentials, MFA, or explicit consent is needed.

## Phone updates

Always do a normal phone update: build the app and install it over the existing copy. Never uninstall
the app from a phone unless the user explicitly asks to uninstall or wipe it. Uninstalling deletes
local habits, logs, onboarding, and sign-in.

## App Store versions

The live App Store version is **1.0**. New uploads must use a **different marketing version** (not `1.0` / `1.0.0`) and a new build number. An optional in-app **Update available** prompt (`AppStoreUpdateService`) appears only when the store version is newer than the install.

## Firebase hosting safety

Do not deploy or modify the custom domain `dallytasks.app` unless the user explicitly asks for that
specific custom-domain deployment. Prefer a Firebase-provided `web.app` URL, a separate Firebase
Hosting site, or a preview channel, and verify the exact destination before releasing.
