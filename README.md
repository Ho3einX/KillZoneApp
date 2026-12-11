# KILLZONE — Player App

KILLZONE is the Android player app for the KILLZONE Call of Duty: Mobile room and tournament platform. Players sign in with any email address and an emailed six-digit one-time code, browse rooms, pick a seat in the lobby, sit with a teammate through seat invitations or register a whole team, follow results and rankings, manage their wallet (deposits, withdrawals, bank card), manage teams and room invitations, and talk to support through tickets.

The whole interface is Persian and right-to-left. Every screen is backed by the real KILLZONE API v1; the app ships no mock data and no frontend-only features.

## Contents

- [Release v1](#release-v1)
- [Backend requirement](#backend-requirement)
- [Screenshots](#screenshots)
- [Tech stack](#tech-stack)
- [Architecture](#architecture)
- [Install](#install)
- [API configuration](#api-configuration)
- [Run](#run)
- [Tests](#tests)
- [Sign-in flow](#sign-in-flow)
- [Seating and team invitations](#seating-and-team-invitations)
- [Deep links](#deep-links)
- [Release build and signing](#release-build-and-signing)
- [Security hardening](#security-hardening)
- [Asset organization](#asset-organization)
- [Implemented API features](#implemented-api-features)
- [Excluded screens and why](#excluded-screens-and-why)
- [Known limitations](#known-limitations)

## Release v1

Version `1.0.0+1`, tag `v1.0.0`. Signed release APKs per ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`) are attached to the GitHub release **Release v1**.

- Sign-in with any valid email address and a six-digit emailed code, with one-tap paste of the code.
- Lobby seat picker: tap a free seat to register (or move), random seating when no seat is chosen, live seat counts per team slot.
- Lobby redesigned from the Figma Room and Room Multi frames: a player header with the framed avatar, name, copyable UID and the room tagline with its capacity bar; Battle Royale rooms show `TM | n` slot cards with plain square avatars, corner-bracket empty seats, the rank frame only on your own seat and a slightly lighter fill on your own team's card; multiplayer rooms show each slot as a blue or red team panel, five-player teams seated three over two as in the Figma Teammates frame, with the angular VS divider when two teams face each other.
- Sit as a team (multiplayer rooms): invite one player, a team member or anyone else, to the free seat next to you; the invitee accepts or rejects from the invitation inbox, which shows who invited them.
- Step-by-step profile completion after the first sign-in.
- Animated rank badges (wood, bronze, silver, gold, legendary) and a rank ladder: the profile shows your badge big with progress to the next tier and every tier in a strip, «مشاهده همه رتبه‌ها» opens the full ladder (`/ranks`, highest tier first, earned tiers animated, your tier highlighted, higher tiers locked with the points still needed), and the leaderboard shows your badge at the top and a badge on each tier chip. Badges show the still image when the system asks to reduce motion.
- Cupertino icons app-wide with filled icons for the active tab, a 3D skull crosshair launcher icon, adaptive icon and launch screen.
- Banners, the skull avatar, the avatar frame and the background re-exported from the original Figma image fills where they are sharper than the earlier Real-ESRGAN upscales, stored as WebP (quality 90); the background covers the screen instead of tiling.
- Release builds are signed with the KILLZONE release key.

## Backend requirement

This release needs a KILLZONE backend that issues and verifies six-digit email OTPs, supports sign-in and sign-up with any valid email address, and includes the sit-as-a-team invitation changes (inviter and invitee on invitations, sent invitations per room, pending invitations per slot). Backends with a different OTP length, Gmail-only email validation, or without the invitation changes are incompatible. Five-player multiplayer teams (5v5) need a backend that accepts `team_format` `five` (slot size 5); the app lays out whatever `slot_size` the room reports.

## Screenshots

Captured at 360×800 dp against a local backend with seeded data.

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/01_splash.png" width="200" alt="Splash"><br>Splash</td>
    <td align="center"><img src="docs/screenshots/02_login.png" width="200" alt="Login"><br>Login</td>
    <td align="center"><img src="docs/screenshots/03_otp.png" width="200" alt="OTP"><br>OTP</td>
    <td align="center"><img src="docs/screenshots/04_home.png" width="200" alt="Home"><br>Home</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/05_rooms.png" width="200" alt="Rooms"><br>Rooms</td>
    <td align="center"><img src="docs/screenshots/06_room_detail.png" width="200" alt="Room detail"><br>Room detail</td>
    <td align="center"><img src="docs/screenshots/07_wallet.png" width="200" alt="Wallet"><br>Wallet</td>
    <td align="center"><img src="docs/screenshots/08_profile.png" width="200" alt="Profile"><br>Profile</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/09_seat_picker.png" width="200" alt="Seat picker"><br>Multiplayer 5v5 lobby, blue and red teams</td>
    <td align="center"><img src="docs/screenshots/10_br_slots.png" width="200" alt="Battle Royale slots"><br>Battle Royale lobby, TM | n slots</td>
  </tr>
</table>

To capture them again, run `flutter test tool/screenshots_test.dart` with the backend running. It reads a signed-in test user's refresh token from `KZ_SHOT_USER` and a room list from `KZ_SHOT_ROOMS` (the last room is used for Room detail; the `lobby` entry, `KZ_SHOT_LOBBY` or the second room for the multiplayer seat picker; the `br` entry, `KZ_SHOT_BR` or the first room for the Battle Royale slots), uses `KZ_API_BASE_URL` (default `http://127.0.0.1:8080/api/v1`), and writes the PNGs to `docs/screenshots/`.

## Tech stack

| Concern | Choice |
|---|---|
| UI toolkit | Flutter 3.50 (Dart 3.14), Material widgets via `material_ui` |
| Component library | [ForUI](https://forui.dev) 0.28.1 (text fields, switches, sheets, dialogs, toasts, progress) with a custom KILLZONE theme |
| State management | Riverpod 3 (`flutter_riverpod`) |
| Navigation | `go_router` with a stateful shell for the six bottom tabs and a session-driven redirect |
| Networking | `dio` with an envelope parser, a single-flight token refresh interceptor and device headers |
| Secure storage | `flutter_secure_storage` for tokens and the install device id |
| Images | `cached_network_image` for server files, `image_picker` for receipts and ticket attachments |
| Dates | `shamsi_date` for Jalali dates shown in Asia/Tehran |
| Font | Vazirmatn (bundled, OFL) |

## Architecture

```
lib/
├── main.dart                 entry point, ProviderScope
├── app/                      app widget, router, bottom-tab shell, session controller, provider wiring
├── core/
│   ├── config/               compile-time configuration (API base URL, app version, timeouts)
│   ├── format/               Persian digits, Toman amounts, Jalali dates, relative times
│   ├── network/              ApiClient, envelope parsing, ApiException, interceptors, pagination, idempotency keys
│   └── storage/              SessionStore (secure token storage)
├── data/
│   ├── models/               typed models parsed from the API envelopes
│   └── repositories/         one repository per API area (auth, profile, rooms, teams, wallet, uploads, rankings,
│                             notifications, tickets)
├── features/                 one folder per product area; screens, local providers and sheets
└── ui/
    ├── theme.dart            colors, gradients, radii, text styles, ForUI and Material themes
    └── widgets/              design system: glass cards, buttons, fields, chips, headers, states, paged lists, media
```

Data flows one way: **screen → Riverpod provider or controller → repository → `ApiClient` → API**.

- `ApiClient` parses the `{success, message, data, errors, code, request_id}` envelope for every response and turns failures into an `ApiException` with a kind (network, timeout, unauthorized, validation, rate limited, maintenance, server), the Persian `message`, field errors and `Retry-After`.
- `AuthInterceptor` adds the Bearer token, refreshes once on `token_expired` / `token_invalid` (single flight, rotated refresh token stored), replays the request, and reports `session_revoked`, `refresh_invalid` or a banned account to the session controller, which sends the user back to login.
- `IdempotentAction` generates one `Idempotency-Key` per user action and reuses it when the same action is retried (room registration, invitations, deposits, withdrawals, tickets).
- Lists use `PagedController` / `PagedSliverList` for loading, empty, error, retry, pull-to-refresh and infinite paging; single resources use `AsyncSliverBody`, `LoadingView`, `EmptyView` and `ErrorView`.
- Forms validate locally first, map server `errors` onto their fields, and ignore repeated submits while a request is in flight.

## Install

Requirements: Flutter 3.50 or newer with Dart 3.14, JDK 17 and the Android SDK.

```bash
git clone https://github.com/Ho3einX/KillZoneApp.git
cd KillZoneApp
flutter pub get
```

## API configuration

The API base URL is a compile-time value. Pass it with `--dart-define`; it must include the `/api/v1` prefix (a trailing slash is removed).

```bash
--dart-define=API_BASE_URL=https://api.killzone.ir/api/v1
```

Optional:

```bash
--dart-define=APP_VERSION=1.0.0
```

Without `API_BASE_URL` the app opens on the splash screen with a "not configured" notice instead of calling any server.

For a local backend on the development machine, the Android emulator reaches the host as `10.0.2.2`:

```bash
--dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
```

Cleartext HTTP is allowed only in debug builds (`android/app/src/debug/AndroidManifest.xml`); release builds need HTTPS.

## Run

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
flutter build apk --debug --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1
flutter build apk --release --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1
```

Release builds are signed with the key described in [Release build and signing](#release-build-and-signing).

## Tests

```bash
flutter analyze
flutter test
```

`flutter test` runs the unit and widget tests under `test/`:

| Suite | Covers |
|---|---|
| `test/core` | envelope parsing, error classification, token refresh rotation and single flight, device and idempotency headers, Persian formatting |
| `test/data` | model parsing from recorded API responses |
| `test/features/auth_form_test.dart` | login and OTP validation, server field errors, one request per submit while a request is in flight |
| `test/features/app_shell_test.dart` | right-to-left directionality and tab order of the app shell, tab switching, nav bar hidden while the keyboard is open |
| `test/features/keyboard_insets_test.dart` | a focused field stays visible and the form stays scrollable with keyboard insets applied |
| `test/features/support_teams_screens_test.dart` | loading, empty, error and retry, 401, paging, filtering, validation and submit states of the support, ticket, teams, team management, team inbox and settings screens |

A live smoke test drives the app's own repositories against a running backend. It lives in `tool/`, so the default `flutter test` run never touches the network:

```bash
KZ_API_BASE_URL=http://127.0.0.1:8080/api/v1 KZ_MAIL_DIR=/path/to/mail-catcher \
  flutter test tool/live_smoke_test.dart
```

It requests an OTP, reads the six-digit code from the mail catcher's `.eml` files, verifies it (and completes registration for the new address), fetches the profile, rotates the refresh token, lists rooms, reads the wallet balance, lists notifications, lists and creates a ticket, and lists teams, then prints PASS or FAIL per call.

## Sign-in flow

1. Login: the player enters any valid email address. `POST /auth/otp/request` sends a six-digit code; the resend timer follows the server's cooldown.
2. OTP: six responsive, centered boxes, filled by typing or by the paste button, which takes the code from the clipboard. The code is submitted as soon as all six digits are in. The code is valid for five minutes with at most five attempts.
3. `POST /auth/otp/verify` either signs an existing player in or returns a registration token. New players then complete their profile step by step (display name, CODM UID and username, phone) through `POST /auth/register`.

## Seating and team invitations

- The lobby (`/room/{id}/lobby`) shows every team slot with its seats. A free seat is a `+`; taking it registers the player there (`POST /rooms/{id}/register` with `slot_number` and `seat_number`) after a confirmation that shows the entry fee. A registered player taps another free seat to move (`POST /rooms/{id}/slots/move`) until the room locks movement.
- **Random seat** registers without a seat, and the server seats the player in a free seat at random.
- **Sit as a team** (multiplayer rooms only; Battle Royale rooms have no team seating, reserved seats or full-team status) on a slot with at least two free seats (one when the player already sits there): the player picks one invitee, a member of one of their teams or any player by player ID, takes a seat in that slot and sends `POST /rooms/{id}/invitations`. The invitee sees the invitation with the inviter's name in the invitation inbox and accepts or rejects it there; accepting seats them in the same slot.
- **Invite a teammate next to me** on the "my status" card does the same for the player's current slot in multiplayer rooms.
- A team leader can still register the whole team into an empty slot (`POST /rooms/{id}/team-registrations`).

## Deep links

Links open the app on a screen, for example `killzone://room/42` (a room), `killzone://room/42/lobby` (its lobby) or `killzone://settings`. The same paths work as Android App Links under `https://killzone.ir/app/...`, which open the app when it is installed and the website otherwise. A link that arrives before sign-in opens right after it. Only an allowlist of screens can be reached; sign-in screens and query strings never come from a link.

The full path list, the `assetlinks.json` the website must serve for App Links, and `adb` commands for testing are in [docs/DEEP_LINKS.md](docs/DEEP_LINKS.md).

## Release build and signing

`android/app/build.gradle.kts` reads `android/key.properties` (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`) and signs release builds with that keystore; without the file, release builds fall back to the debug key. `key.properties` and `*.jks` are ignored by git and must never be committed.

```bash
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1
flutter build apk --release --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1
apksigner verify --print-certs build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Store builds are obfuscated (`--obfuscate --split-debug-info=build/symbols/...`). Use `tool/build_release.sh appbundle|apk|ipa` or the commands in [docs/BUILD_RELEASE.md](docs/BUILD_RELEASE.md), and archive the symbol files per release.

## Security hardening

Details in [docs/SECURITY.md](docs/SECURITY.md).

- **TLS public-key pinning**, off by default. Turn it on with `--dart-define=PINNING_ENABLED=true --dart-define=API_PINS=sha256/<LIVE_PIN>,sha256/<BACKUP_PIN>` (optional `API_PINNED_HOSTS`, default: the `API_BASE_URL` host). With no valid pin the app keeps normal certificate validation.
- **Proxy detection**: while pinning is active, API calls fail with a Persian error when a system or environment proxy is set (`BLOCK_PROXY=false` allows it).
- **Data at rest**: tokens stay in `flutter_secure_storage` with Android Keystore AES-GCM and iOS `first_unlock_this_device` Keychain options; private attachments are not written to the disk image cache; `EncryptedCache` (AES-256-GCM, key in secure storage) is the path for any future on-disk cache.
- **Obfuscated release builds**: [docs/BUILD_RELEASE.md](docs/BUILD_RELEASE.md).

## Asset organization

```
assets/
├── fonts/vazirmatn/          Vazirmatn Regular, Medium, SemiBold, Bold, ExtraBold and the OFL license
└── images/
    ├── avatars/              the four avatar artworks, the gold and blue rank frames and the empty seat bracket
    ├── background/           the dark pattern drawn behind every screen, scaled to cover it
    ├── banners/              room artwork per game type (battle royale, multiplayer) and team format
    └── ranks/                tier badges: <rank>.webp animated, <rank>.png still, <rank>_locked.png and <rank>_locked.webp
```

The banners, the skull avatar, the gold avatar frame and the background pattern are the original image fills from the Figma file (the banners with Figma's exposure and saturation filters applied), stored as WebP at quality 90. The other three avatars stay as the earlier Real-ESRGAN 3x upscales because Figma only holds 158 px versions of them, and `pattern_blur.webp` is unchanged. `frame_blue.webp` (your own seat) and `seat_empty.webp` (empty Battle Royale seat) come from the Figma Room frame. The rank badges are re-encoded from the 512 px design masters to 256 px lossy animated WebP (30 frames at 80 ms, each frame blending two of the 60 master frames so the loop stays seamless; colour quality 72 with lossless alpha quantised to 64 levels to keep the glow free of banding), 350–500 KB each. A tier maps to its art by `order` 1–5 first, then by name, and unknown tiers get a generic badge; a tier's `icon_file_id`, when set, is shown instead with the bundled art as fallback. Room, banner and badge images uploaded by staff are loaded from `GET /files/{id}`; the bundled banners are the fallback while they load or when a room has no image.

## Implemented API features

| Area | Endpoints | Screens |
|---|---|---|
| System | `GET /system/info` | Splash (maintenance, approved avatars), Settings |
| Auth | `POST /auth/otp/request`, `/auth/otp/verify`, `/auth/register`, `/auth/refresh`, `/auth/logout`, `/auth/logout-all` | Login, OTP, Complete registration, Settings |
| Profile | `GET/PATCH /me`, `PUT /me/privacy`, `PUT /me/avatar`, `GET /me/restrictions`, `GET /me/badges`, `GET /users/{id}/profile` | Profile, Edit profile, Privacy, Settings, Player profile |
| Sessions | `GET /sessions`, `POST /sessions/revoke-others`, `DELETE /sessions/{id}` | Settings |
| Home | `GET /home` | Home |
| Rooms | `GET /rooms`, `GET /rooms/{id}`, `GET /rooms/{id}/slots`, `POST /rooms/{id}/register`, `/leave`, `/slots/move`, `/team-registrations`, `/invitations`, `GET /me/rooms` | Rooms, Tournaments, Room detail, Lobby, My rooms |
| Room invitations | `GET /room-invitations`, `POST /room-invitations/{id}/accept`, `/reject` | Team inbox |
| Teams | `GET/POST /teams`, `POST /teams/join`, `GET/DELETE /teams/{id}`, join requests and approve/reject, invite-code regenerate, transfer leader, remove member, leave, leave requests and approve/reject | My teams, Create team, Join team, Team management |
| Results | `GET /rooms/{id}/results` | Results |
| Rankings and seasons | `GET /rankings/tiers`, `/rankings/tiers/{id}/leaderboard`, `/rankings/me`, `/rankings/score-history`, `/seasons/current`, `/seasons`, `/seasons/{id}/leaderboard` | Leaderboard, Past seasons, Match history, Profile rank section, Rank ladder |
| Wallet | `GET /wallet`, `/wallet/transactions`, `GET/POST /wallet/card`, `GET /deposits/info`, `GET/POST /deposits`, `GET /deposits/{id}`, `GET/POST /withdrawals`, `POST /withdrawals/{id}/cancel` | Wallet, Deposit, Withdraw, Bank card |
| Notifications | `GET /notifications`, `/notifications/unread-count`, `POST /notifications/read-all`, `/notifications/{id}/read` | Notifications, unread badge (polling) |
| Tickets | `GET /ticket-categories`, `GET/POST /tickets`, `GET /tickets/{id}`, `POST /tickets/{id}/messages`, `/cancel`, `/close` | Support, New ticket, Ticket conversation |
| Uploads | `POST /uploads` (`receipt`, `ticket`), `GET /files/{id}` | Deposit receipt, ticket attachments, server images |

The admin and owner endpoints (`/admin/*`, `/owner/*`, `/install`, `/cron/run`) are out of scope: no design covers them and staff tooling does not belong in the player APK. The full endpoint-to-screen map is in [`docs/API_SCREEN_MAP.md`](docs/API_SCREEN_MAP.md).

## Excluded screens and why

Designs or parts of designs that the API cannot back were left out rather than faked:

| Design | Excluded | Reason |
|---|---|---|
| report | whole screen | no player report endpoint |
| rules | whole screen | no rules endpoint; per-room rules are shown in Room detail |
| how_to_join | whole screen | no endpoint; the room code reveal and "ready" check-in do not exist in the API |
| tournament_detail | multi-room tournament page | the API has no tournament entity; tournament rooms open Room detail |
| login, sign_up | phone login, sign-up tab, terms checkbox | players sign in only with an email address and an emailed OTP; the phone is collected at registration |
| edit_profile | photo upload, bio | players can only pick an approved avatar and edit name, CODM username and phone |
| lobby_squad, room_multi | room ID/password card, ready button, team switch | the API never returns lobby credentials and has no check-in |
| my_rooms | payment-deadline banner | no such field |
| results | own result submission, evidence, appeal | results are published by staff only |
| match_history | kills, wins, win rate, game filters | the API exposes score history and match count only |
| leaderboard | teams tab | no team leaderboard |
| player_profile | report button | no report endpoint |
| profile | game-account connect | the CODM UID is fixed at registration |
| settings | notification switch, delete account | no endpoints |
| support | "my reports" tab and shortcuts | no report endpoint; shortcuts duplicate categories |
| new_ticket | related room field | `POST /tickets` has no room field |
| team_manage | merge, move, finalize team, sent invitations list | no endpoints; leadership transfer is implemented |
| team_inbox | merge and "my requests" tabs | no endpoints; room invitations are implemented |
| wallet | pending-approval balance tile | `GET /wallet` returns available, reserved and total only |
| withdraw | several saved Sheba accounts | one registered card plus an optional other card per request |

## Known limitations

- **Design source.** The Figma file could not be read (its public page needs WebGL and the REST API needs a personal access token), so the 31 SVG exports were used as the design reference, rendered to PNG for inspection.
- **Avatars.** The API returns avatar keys (`avatar_01`, `avatar_02`, …) approved by the Owner, but only four avatar artworks exist in the designs. Keys are mapped onto those four by their number, so different keys can share an artwork.
- **No push notifications.** `PUT /sessions/current/push-token` needs Firebase Cloud Messaging, and no Firebase project exists for the app. The unread badge polls `/notifications/unread-count` at the interval the server returns, and pauses while the app is in the background.
- **No device keyboard testing.** Keyboard behaviour was verified with widget tests that apply view insets, not on physical devices or emulators with real input methods.
- **Android only.** The project contains no iOS runner.
