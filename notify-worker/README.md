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
     The token must also have "Workers KV Storage: Edit". Add that permission
     to the same token in Cloudflare if it is missing.
3. Actions, "Deploy notify", Run workflow. It runs the logic checks first.
4. Open in the phone browser (same workers.dev name as the relay):
   `https://9etscore-notify.<your-workers-subdomain>.workers.dev/run?key=YOUR_KEY`
   It shows what it would send right now, nothing is sent or saved. The
   `leaguesSeen` part lists the competition codes it can see.
5. To test a real push once the app is subscribed to topic `test`:
   `.../test?key=YOUR_KEY&topic=test`

## Topics the app must subscribe to
- `t_<teamId>` for each followed team (ESPN team id, the same id the app uses for favourites)
- `a_<alert>` for each alert switched on: `a_match_reminder`, `a_match_start`,
  `a_match_end`, `a_goal`, `a_lineups`, `a_end_of_half`, `a_red_card`, `a_yellow_card`

A message goes to people with (home team OR away team) AND that alert type.

## Notification channels the app should create
`goals`, `match_events`, `cards`, `lineups`, `reminders`

## Which competitions
By default it watches the big leagues and cups listed at the top of
`worker.js`. Set a `LEAGUES` text variable (comma-separated codes, or `*` for
all) to change that. Cloudflare's free KV allows about 1000 writes a day, so a
short list is safer than `*` on the free plan.

## Good to know
- It checks once a minute, so an alert can be up to about a minute late.
- A goal alert names the scorer when ESPN's match details have it; if not yet,
  it sends the plain score and does not send a second one later.
- A match the Worker meets already in play is never announced from the middle.
