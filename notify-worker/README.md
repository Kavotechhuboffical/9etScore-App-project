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
  `a_match_end`, `a_goal`, `a_lineups`, `a_end_of_half`, `a_red_card`, `a_yellow_card`, `a_tips`

A message goes to people with (home team OR away team) AND that alert type.

## Notification channels the app should create
`goals`, `match_events`, `cards`, `lineups`, `reminders`, `tips_v2` (Tips alert)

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

## Tips (daily tips with a won or lost record)
`tips.js` is the Tips engine. A second timer (every 5 minutes) runs it.
- From 12:00am Nigeria time (23:00 UTC) it reads each match's last 5 results and last meetings (one ESPN summary per match, 20 per pass),
  runs simple checks, and keeps at most 3 Safe tips (Over 1.5, Under 3.5, Double chance) and 2 Bold tips
  (Over 2.5, Both teams to score). It publishes once a day, when every match is read or 45 minutes after the first pass.
- A tip is locked when saved. When the match ends it is marked won, lost or void (postponed). Nobody edits it.
- When the day's tips are saved, first one push goes to EVERYONE who has `a_tips` on: "Today's tips are ready", body "3 Safe tips and 2 Bold tips. Tap to see them." Then one push per tip goes to people who follow either team AND have `a_tips` on: "New tip: Napoli v Torino", body "Both teams to score. Tap to see why." Each is sent once, never repeated.
- When a tip is settled, one result push goes to the same followers: "Won: Over 1.5 goals" with body "Napoli 3-1 Torino. Full time." or "Lost: ..." (the body then adds that every result stays in the track record). A match that was called off sends "Tip void: ...". A tip voided only because it stayed open for 48 hours sends nothing. The result push has its own tag, so it does not replace the "New tip" notification. It is sent by the pass that really changed the row, so nobody gets it twice. The result comes up to 5 minutes after full time (the Tips timer).
- `/tips` now also gives `locked` for every tip: the time it was saved, always before kick-off. The app shows it as "Locked before kick-off" with the time.
- No odds are used or shown.
- `/tips` (public) gives the app today's and recent tips plus the 30 day record.
- `/tips/run?key=KEY&dry=1` shows what would be saved, nothing is written. `dry=0` runs a real pass.
- Tables: `tips`, `tip_scan`, `tip_days`, `tips_switch` (created by schema.sql).
- Off switch for the whole Tips feature (in case Google Play objects): open `/tips/switch?key=KEY&on=0` in the phone browser. `/tips` then answers `enabled:false` with no tips, the app hides the Tips tab the next time it loads, and the Worker makes no new tips and sends no tip pushes. `on=1` turns it back on, no `on=` only shows the state. A Worker variable `TIPS_ENABLED=0` does the same.
- Cloudflare's free plan allows only a few timers per account. This Worker now uses two.
