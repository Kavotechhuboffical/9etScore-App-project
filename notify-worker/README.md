# 9etScore alerts Worker

Every minute it reads ESPN's free feeds and sends push notifications through
Firebase (FCM). The phone only shows what arrives, so it works even when the
app is closed or a battery saver is on.

## Set up (GitHub only, no computer needed)
1. Firebase console, Project settings, Service accounts, "Generate new private key".
   Open the downloaded .json file and copy ALL of its text.
2. In the repo go to Settings, Secrets and variables, Actions, and add:
   - `FCM_SERVICE_ACCOUNT`: the text you copied
   - `NOTIFY_ADMIN_KEY`: any long random text (keep it private)
   - `CF_API_TOKEN` and `CF_ACCOUNT_ID`: the ones the relay already uses.
     The token needs Workers Scripts: Edit and D1: Edit.
3. Actions, "Deploy notify", Run workflow. It checks the logic, creates the D1 database and table with Wrangler, deploys, and saves the secrets.
4. Open in the phone browser :
   `https://9etscore-notify.godstimesampsonsunju.workers.dev/run?key=YOUR_KEY`
   It shows what it would send right now, nothing is sent or saved. The
   `leaguesSeen` part lists the competition codes it can see.
5. To test a real push once the app is subscribed to topic `test`:
   `https://9etscore-notify.godstimesampsonsunju.workers.dev/test?key=YOUR_KEY&topic=test`

## Topics the app must subscribe to
- `t_<teamId>` for each followed team (ESPN team id, the same id the app uses for favourites)
- `a_<alert>` for each alert switched on: `a_match_reminder`, `a_match_start`,
  `a_match_end`, `a_goal`, `a_lineups`, `a_end_of_half`, `a_red_card`, `a_yellow_card`

A message goes to people with (home team OR away team) AND that alert type.

## Notification channels the app should create
`goals`, `match_events`, `cards`, `lineups`, `reminders`

## Which competitions
All of them by default. Set a `LEAGUES` text variable (comma-separated codes,
like `eng.1,esp.1`) to watch only some. What it has already sent is kept in a
D1 database (`9etscore-notify`), one row per match, and only changed rows are
written.

## Good to know
- On Cloudflare's free plan a pass may make at most 50 outside calls, so on a very busy day some live matches may not get their scorer's name or cards checked that minute. Goals still send, with the plain score.
- It checks once a minute, so an alert can be up to about a minute late.
- A goal alert names the scorer when ESPN's match details have it; if not yet,
  it sends the plain score and does not send a second one later.
- A match the Worker meets already in play is never announced from the middle.
