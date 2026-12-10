# KILLZONE API → Screen Map

Source of truth: `KillZoneBackEnd/api.md` and `docs/openapi.json` (212 endpoints, API v1).
Design source: 31 SVG exports in `KillZoneUI/Ui /`. The Figma file could not be read (the public page needs WebGL and the REST API needs a personal access token, which is not available), so the SVG exports are the only design reference.

Rules applied:

- Every screen in the app is backed by real endpoints. There is no mock data, no invented endpoint and no frontend-only feature.
- A designed element whose data or action does not exist in the API is left out, and listed below.
- An API feature without a design gets a screen built from the same design system (glass cards, blue gradient buttons, Vazirmatn, RTL).

## 1. Scope: player app only, admin panel excluded

The API has three audiences: players (email OTP), Admins and the Owner (username + password, permission based). All 31 designs are player screens: there is no admin login, no review queue, no settings console and no finance report in them. The admin and owner endpoints (`/api/v1/admin/*`, `/api/v1/owner/*`, `/install`, `/cron/run`, 126 of the 212 endpoints) are therefore out of scope. Building them would mean inventing a whole second product without a design, and shipping staff tooling inside the player APK would widen the attack surface for no user benefit.

Shared endpoints that admins also use (`/sessions`, `/uploads`, `/files`, `/rankings/tiers`, `/seasons`, `/ticket-categories`, `/users/{id}/profile`) are used by the player app where a player screen needs them.

## 2. Endpoint groups → screens

| Endpoint group | Endpoints used | Screen(s) | Design |
|---|---|---|---|
| System | `GET /system/info` | Splash (maintenance flag, approved avatar keys), Edit profile (avatar picker), Settings (about) | splash |
| Auth | `POST /auth/otp/request`, `POST /auth/otp/verify`, `POST /auth/register`, `POST /auth/refresh`, `POST /auth/logout`, `POST /auth/logout-all` | Login (Gmail address), OTP, Complete registration, silent refresh in the API client, Settings | login, otp, sign_up, settings |
| Profile | `GET /me`, `PATCH /me`, `PUT /me/privacy`, `PUT /me/avatar`, `GET /me/restrictions`, `GET /users/{id}/profile` | Profile, Edit profile, Privacy (new), Restrictions section in Settings (new), Player profile | profile, edit_profile, player_profile |
| Sessions | `GET /sessions`, `POST /sessions/revoke-others`, `DELETE /sessions/{id}` | Settings → devices and sessions | settings |
| Home | `GET /home` (profile, wallet, unread count, banners, announcements, top players, latest deposits, my active rooms, available rooms grouped by game and format) | Home | home |
| Banners / announcements | delivered inside `GET /home` | Home banner strip, announcement cards | home (story strip reused for banners) |
| Rooms | `GET /rooms`, `GET /rooms/{id}`, `GET /rooms/{id}/slots`, `POST /rooms/{id}/register`, `POST /rooms/{id}/leave`, `POST /rooms/{id}/slots/move`, `POST /rooms/{id}/team-registrations`, `POST /rooms/{id}/invitations`, `GET /me/rooms` | Rooms list (search, filters, paging), Room detail, Lobby (slots/seats, join, move seat, leave, team registration, invite a member), My active rooms | rooms, room, room_multi, lobby_squad, my_rooms |
| Tournaments | `GET /rooms?kind=tournament` | Tournaments list (tournament rooms), opens Room detail | tournaments |
| Room invitations | `GET /room-invitations`, `POST /room-invitations/{id}/accept`, `POST /room-invitations/{id}/reject` | Team inbox | team_inbox |
| Teams | `GET /teams`, `POST /teams`, `POST /teams/join`, `GET /teams/{id}`, `DELETE /teams/{id}`, `GET /teams/{id}/join-requests`, approve/reject join request, `POST /teams/{id}/invite-code/regenerate`, `POST /teams/{id}/transfer-leader`, `DELETE /teams/{id}/members/{uid}`, `POST /teams/{id}/leave`, `GET /teams/{id}/leave-requests`, approve/reject leave request | My teams (new), Create team (new sheet), Join by invite code (new sheet), Team management | team_manage |
| Results | `GET /rooms/{id}/results` | Results | results |
| Rankings | `GET /rankings/tiers`, `GET /rankings/tiers/{id}/leaderboard`, `GET /rankings/me`, `GET /rankings/score-history` | Leaderboard (current season, per tier, your badge on top), Match history (score history), Profile rank chip and rank section, Rank ladder (`/ranks`, tiers + me) | leaderboard, match_history |
| Seasons | `GET /seasons/current`, `GET /seasons`, `GET /seasons/{id}/leaderboard` | Leaderboard header (season name and dates), Past seasons tab and archived leaderboard (new) | leaderboard |
| Badges | `GET /me/badges` | Profile achievements | profile |
| Wallet | `GET /wallet`, `GET /wallet/transactions` | Wallet (balances, ledger with type filter and paging) | wallet |
| Bank card | `GET /wallet/card`, `POST /wallet/card` | Bank card (new), Withdraw destination | withdraw |
| Deposits | `GET /deposits/info`, `GET /deposits`, `POST /deposits`, `GET /deposits/{id}` | Deposit request, Wallet → requests tab | deposit, wallet |
| Withdrawals | `GET /withdrawals`, `POST /withdrawals`, `POST /withdrawals/{id}/cancel` | Withdraw request, Wallet → requests tab (cancel pending) | withdraw, wallet |
| Notifications | `GET /notifications`, `GET /notifications/unread-count`, `POST /notifications/read-all`, `POST /notifications/{id}/read` | Notifications (all / unread, deep links), unread badge in the nav bar | notifications |
| Tickets | `GET /ticket-categories`, `GET /tickets`, `POST /tickets`, `GET /tickets/{id}`, `POST /tickets/{id}/messages`, `POST /tickets/{id}/cancel`, `POST /tickets/{id}/close` | Support (ticket list), New ticket, Ticket conversation | support, new_ticket, ticket_detail |
| Uploads | `POST /uploads` (purpose `receipt`, `ticket`), `GET /files/{id}` | Deposit receipt, ticket attachments, room/banner/badge images | deposit, new_ticket, ticket_detail |

Not used even though they are player-reachable:

| Endpoint | Reason |
|---|---|
| `PUT /sessions/current/push-token` | Needs Firebase Cloud Messaging; the backend ships with the `push` module off and no Firebase project exists for the app. Notifications work by polling `/notifications/unread-count` instead, as the API documents. |
| `GET /system/health` | Liveness probe for operators; the app reads `/system/info` instead. |
| `GET /badges` | Catalog of all badges; the design only shows the player's own badges (`/me/badges`). |
| `GET /banners`, `GET /announcements` | The same lists arrive inside `GET /home`. |
| `GET /home/latest-deposits`, `GET /home/top-players`, `GET /home/rooms` | Same data is already in `GET /home`. |
| `GET /files/{id}/link` | Signed links are for sharing private files; the app streams files with the Bearer token. |

## 3. Designed screens and elements excluded (no API support)

| Design | What is excluded | Why |
|---|---|---|
| report | Whole screen (report a player, evidence upload) | No report/abuse endpoint for players. |
| rules | Whole screen | No rules endpoint; the copy describes policies (appeals, reports) the API does not offer. Per-room rules (`room.rules`) are shown in Room detail. |
| how_to_join | Whole screen | No endpoint; steps 5 and 6 (room code/password reveal, "ready" check-in) do not exist in the API. |
| tournament_detail | Tournament grouping several rooms | The API has no tournament entity; a tournament is a room with `kind=tournament`. Tournament rooms open the regular Room detail. |
| login, sign_up | Phone number login, sign-up tab, terms checkbox | Players log in only with a Gmail address and an emailed OTP. The phone number is collected in the registration form after the OTP. No terms endpoint exists. |
| otp | "Edit number" link | Becomes "edit email" (back to login). |
| edit_profile | Photo upload (JPG/PNG/WebP), bio | The API only lets a player pick one of the Owner-approved avatar keys and edit display name, CODM username and phone. |
| home | "Rules" and "How to join" story circles | Those screens are excluded; the story strip shows API banners instead. |
| lobby_squad, room_multi | Room ID/password card, "ready" button, team switch button | The API never returns game-lobby credentials and has no check-in endpoint. Seat moves use `slots/move`. |
| my_rooms | Payment-deadline banner | No payment-deadline field in the API. |
| results | "My submitted result", add evidence, appeal | No player result-submission or appeal endpoint; results are published by staff. |
| match_history | Kills, wins, win-rate tiles and game filters | The API exposes score history and completed-match count, not per-match kills or wins. |
| leaderboard | "Teams" tab | No team leaderboard endpoint. |
| player_profile | "Report player" button | No report endpoint. |
| profile | Game-account "connect" button | CODM UID is set once at registration and cannot be changed by the player. |
| settings | App notification switch, delete account | No notification-preference or account-deletion endpoint. |
| support | "My reports" tab and quick shortcuts | No report endpoint; shortcuts duplicate category selection in New ticket. |
| new_ticket | Related room field | `POST /tickets` has no room field. |
| team_manage | Merge team, move to another team, finalize team, sent invitations list | No endpoints for merging, finalizing or listing sent invitations. Leadership transfer is implemented. |
| team_inbox | Merge tab, "my requests" tab | No endpoints. Room invitations are implemented. |
| wallet | "Pending approval" balance tile | `GET /wallet` returns available, reserved and total only. |
| withdraw | Several saved Sheba accounts | The API stores one registered card and accepts an optional other card per request. |

## 4. API features built without a design (same design system)

| Screen | Endpoints |
|---|---|
| Complete registration (sign_up layout) | `POST /auth/register` |
| My teams, Create team sheet, Join team sheet | `GET /teams`, `POST /teams`, `POST /teams/join` |
| Bank card | `GET /wallet/card`, `POST /wallet/card` |
| Privacy | `PUT /me/privacy` |
| Account restrictions (settings section) | `GET /me/restrictions` |
| Past seasons and archived leaderboard | `GET /seasons`, `GET /seasons/{id}/leaderboard` |
| Wallet requests tab (deposits and withdrawals, cancel) | `GET /deposits`, `GET /withdrawals`, `POST /withdrawals/{id}/cancel` |
| Invite a team member to a room (lobby sheet) | `POST /rooms/{id}/invitations` |
| Team leave requests (team management section) | `GET /teams/{id}/leave-requests` and approve/reject |

## 5. Conventions honoured by the client

- Envelope `{success, message, data, errors, code, request_id}` parsed for every JSON response; `message` is shown to the user (Persian), `errors` is mapped onto form fields.
- `Authorization: Bearer` access token (15 min). On 401 `token_expired`/`token_invalid` the client calls `/auth/refresh` once (single flight), stores the rotated refresh token and replays the request. `refresh_invalid`, `refresh_token_reused` or `session_revoked` clear the session and send the user to login.
- `X-Device-Id`: a random install id kept in secure storage.
- `Idempotency-Key`: generated per user action and reused on a retry of that same action. Sent on `rooms/register`, `rooms/leave`, `team-registrations`, `room-invitations/accept`, `deposits`, `withdrawals`, `withdrawals/cancel` and `tickets` (optional there).
- `Retry-After` on 429 is shown as a countdown (OTP resend).
- Money is integer Toman, shown with Persian digits and thousands separators. Timestamps are UTC ISO 8601, shown in Asia/Tehran with Jalali dates.
