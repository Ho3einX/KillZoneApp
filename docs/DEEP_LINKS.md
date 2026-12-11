# Deep links

KILLZONE opens two kinds of links straight into a screen:

| Form | Example | Notes |
| --- | --- | --- |
| Custom scheme | `killzone://room/42` | Works as soon as the app is installed. Opens only from apps that pass the link on (chats, browsers that ask first). |
| App Link | `https://killzone.ir/app/room/42` | Opens the app directly once the domain is verified (below); without the app, the browser shows the page. Only `/app` paths belong to the app, so the rest of the website is untouched. |

`killzone:///room/42` and `killzone://app/room/42` are accepted too. Paths are case-insensitive; query strings are ignored.

## Supported paths

| Path | Screen |
| --- | --- |
| *(empty)*, `home` | Home tab |
| `rooms` (`room`) | Rooms tab |
| `room/<id>` | Room details |
| `room/<id>/lobby` (`room/<id>/join`) | Room lobby (pick a seat) |
| `room/<id>/results` | Room results |
| `my-rooms` | My rooms |
| `tournaments` (`tournament`) | Tournaments |
| `leaderboard` (`ranking`, `rankings`) | Leaderboard tab |
| `season/<number>` | Season leaderboard |
| `ranks` | Rank ladder |
| `wallet` | Wallet tab |
| `deposit`, `withdraw`, `bank-card` | Wallet screens |
| `notifications` | Notifications tab |
| `profile` | Profile tab |
| `edit-profile`, `privacy`, `match-history` | Profile screens |
| `player/<id>` | A player's public profile |
| `settings` | Settings |
| `support` (`tickets`) | Support tickets |
| `support/new` | New ticket |
| `ticket/<id>` | A ticket |
| `teams` | Teams |
| `team/<id>` | A team |
| `team-inbox` (`invitations`, `invites`) | Team invitations |

Ids are 1 to 64 characters of `A-Z a-z 0-9 _ -`; season numbers are digits. Anything else, and the sign-in screens (`login`, `otp`, `register`, `splash`), is ignored, so a link can never pre-fill a form or skip a step.

## Behaviour

- A link that arrives while the app boots, or while the player is signed out, is kept. After sign-in the app opens it on top of the Home tab, so Back returns to Home.
- Tabs (`home`, `rooms`, `leaderboard`, `wallet`, `notifications`, `profile`) switch tab; every other screen is pushed on top of the current one.
- Opening the screen that is already on top does nothing, so a double tap does not stack it twice.
- Reopening the app from Recents does not replay the link it was launched with.
- Screens still check access themselves: a room link for a room the player cannot see shows the screen's normal error.

## Sharing links from the app

`DeepLinks.room(id)`, `DeepLinks.team(id)`, `DeepLinks.player(id)` and `DeepLinks.web('settings')` build the App Link form (`https://killzone.ir/app/...`), which opens the app when installed and the website otherwise.

## Verifying the domain (App Links)

Android only opens `https://killzone.ir/app/...` directly in the app after it verifies the domain. Serve this file at `https://killzone.ir/.well-known/assetlinks.json` (and on `www.killzone.ir`), over HTTPS, with `Content-Type: application/json` and no redirect:

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "ir.killzone.killzone",
      "sha256_cert_fingerprints": ["<RELEASE KEY SHA-256>"]
    }
  }
]
```

Get the fingerprint from the release keystore:

```bash
keytool -list -v -keystore <release.jks> -alias <alias> | grep SHA256
```

Add the debug key's fingerprint too while testing debug builds. Check verification on a device:

```bash
adb shell pm verify-app-links --re-verify ir.killzone.killzone
adb shell pm get-app-links ir.killzone.killzone
```

Until the file is live, App Links still work after the player picks KILLZONE in the "Open with" prompt, and `killzone://` links work regardless.

## Testing on a device

```bash
adb shell am start -W -a android.intent.action.VIEW -d "killzone://room/42" ir.killzone.killzone
adb shell am start -W -a android.intent.action.VIEW -d "killzone://settings" ir.killzone.killzone
adb shell am start -W -a android.intent.action.VIEW -d "https://killzone.ir/app/room/42/lobby" ir.killzone.killzone
```

## Code

| File | Role |
| --- | --- |
| `lib/core/deeplink/deep_links.dart` | Which link opens which route (allowlist), and share-link builders |
| `lib/core/deeplink/deep_link_platform.dart` | Launch link and live links from Android |
| `lib/app/deep_link_controller.dart` | Holds a link until the player is in the app, then navigates |
| `android/.../MainActivity.kt` | Channels `ir.killzone/deep_links` and `ir.killzone/deep_links/events` |
| `AndroidManifest.xml` | Intent filters; Flutter's built-in deep linking is turned off so the link's host reaches Dart intact |

Tests: `test/core/deep_links_test.dart`, `test/app/deep_link_controller_test.dart`.
