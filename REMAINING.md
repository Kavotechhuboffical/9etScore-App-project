# 9etScore - progress and remaining work

## LATEST: 26 Dec 2026 (web admin step 2). Read this first.
WRITTEN, not built or tried on a phone: install count, ads on/off and minutes between full screen ads, force update,
received and opened counts. New: notify-worker/app.js, lib/remote.dart, lib/widgets/update_required.dart.
Server tests pass. Turn force update on only after the app is on Google Play.
Then added: Mark as read for feedback, Force update on/off switch (notify Worker only). About page shows the build number.
Then added: tapping the owner's notification can open a tab, Google Play or a web link (outside the app, the owner asked for this).

## LATEST: 25 Dec 2026 (app changes and web admin plan). Read this first.
App changes written: cover behind the match header and status bar, no second date under the kick off time, match
tabs follow the finger, Scores jumps past empty days and fades them, followed team chips open the team page,
"Following >" opens a page with "Next 3 days" and "All Following" (All Following first).
Files: lib/screens/match_screen.dart, lib/screens/scores_screen.dart, lib/screens/favorites_screen.dart,
lib/widgets/match_cover.dart (new). Send Claude any red build text.

### Web admin STEP 1 BUILT (26 Dec): notify-worker/admin.js at /admin (sign in, feedback, send to all).
STEP 2 NOT built: install count, ads on/off and timing, force update, received and opened results (need app code).

### Web admin plan
A website where only the owner signs in and controls the app while people use it. Dark, professional, native
Android look in 9etScore teal and gold. Keep it light on the server. A screen prototype was made (other account may
not open it, so upload screenshots).

Screens:
1. Sign in: password and a 6 digit code from the phone.
2. Overview: total installs, new today, ads on or off, latest version, unread feedback, last notification opens.
3. Feedback: read and mark as read. Users may leave a WhatsApp number or email if they want a reply.
4. Controls: ads on or off, minutes between full screen ads, force old versions to update. Confirm before saving.
5. Send notification: title, message, preview, send to everyone.
6. Results: Sent, Received and Opened for each notification.

Rules:
- No accounts, email or password from users. Count installs with a random ID made by the app.
- No messaging one single person. Users send feedback instead.
- Secret keys stay on the server. The server checks the admin sign in. The app must work if the server is down.
- Security: build with Flutter obfuscate. Add Play Integrity after the app is on Google Play.
- Privacy policy and Play Console Data safety must mention the random ID, notification reports and feedback contacts.

Claude's suggestions for the build (check first): reuse notify-worker (it already has a D1 database, FCM sending and
the "system" topic for messages to everyone). Received counts may be lower than real on phones that stop background
work. Ask the owner before each big step.

## LATEST: 22 Dec 2026 (lineup positions and overlap). Read this first.
Avatar build worked on his phone. FIXED, not built yet: lineup lines now come from player positions (ESPN place
numbers are not in line order), pitch is at least 660 tall (owner agreed to scroll). Next: look at TheSportsDB photos.

## LATEST: 22 Dec 2026 (player page and avatars). Read this first.
WRITTEN, not built or tested yet: player page header centered, new lib/widgets/player_photo.dart shows the photo or a
drawn avatar on the player page, player search, lineup pitch (number now before the name) and substitutes.
Check the pitch on his phone for overlapping players.

## LATEST: 22 Dec 2026 (new search). Read this first.
WRITTEN, not built or tested yet: tabs All, Teams, Leagues under the search box. Playing today is now a list with a
follow star on each team. Football only, owner said no basketball for now.
Players tab WRITTEN (api.searchPlayers), built from a real ESPN search answer. Not tested.
Live count: the all scoreboard only carries what ESPN puts in it (5 of 5 matched). por.2 and egy.1 gave error 400.

## LATEST: 17 Dec 2026 (match page changes, before part 2). Read this first.
Part 1 TESTED by the owner (total of both games not seen yet, no match to try).
WRITTEN, not built yet: swipe between match tabs, Form split into home, away and Meetings,
header shrinks with the finger. Seen on his phone, not fixed yet: "End Delay" rows fill Key events.
Part 2 comes next.

## LATEST: 17 Dec 2026 (12 new ideas, part 1). Read this first.
The seven ideas are TESTED by the owner. He then asked for all 12 new ideas.
PART 1 written, not built yet: goal and card marks on the lineup, stadium and referee, total of both games,
red card mark on the score list, small match rows (switch on the Theme screen). Feed fields NOT verified live.
PART 2 still to do: bell on one match (needs notify Worker), live table, form dots, squad list, player search,
share the table, weekly recap.

## LATEST: 17 Dec 2026 (seven ideas built). Read this first.
Animations, day buttons, Stats bars and tap-tab-to-top are TESTED by the owner.
WRITTEN, not built or tested yet: soft tab fade, loading shine, follow star bounce and message, kickoff countdown on
the match page, saved scores bar on Scores, Black theme, app icon shortcuts (new package quick_actions).
New file: lib/widgets/extras.dart. If the build fails on quick_actions, check its version in pubspec.yaml first.

## LATEST: 17 Dec 2026 (animations and Scores day buttons). Read this first.

Flutter is not installed in the Claude workspace, so none of this was compiled by Claude. The owner builds in GitHub.
Owner rules still apply: simple words, no dashes in text written to him, one zip with ONLY the changed files,
no Odds tab, nothing that opens the browser or another app, do not work on the home-screen widget.
The owner is on a phone with a message limit. Keep answers short and ask before big steps.

### Done and TESTED by the owner on his phone
- Tips animations. New file lib/widgets/tip_motion.dart holds all of them:
  - WonStamp: green Won pill pops in, one small confetti burst (overlay, CustomPainter). Plays when a tip turns Won
    while on screen, and the first time a Won tip of TODAY is seen in the session. Two bursts never within 1.5 s.
  - CountUp: numbers count up from 0 (Track record percent, Won, Lost, Win streak). Keys on the Positioned items in
    _RecordHeader (tips_screen.dart) stop a replay while scrolling.
  - SlideIn: first 7 tip rows rise and fade in one after another, once per tip per session.
  - SoftPress: tip rows (Tips list and Track record) shrink a little while the finger is down (uses InkWell onHighlightChanged).
  - showPopDialog: share card rises with a dark backdrop (0xE6000000). Used by tip_share_card.dart and share_card.dart.
    This also fixed the hard to read "Close".
  - All of them are skipped when the phone has "remove animations" on.

### WRITTEN on 17 Dec, NOT built or tested yet
1. Scores day buttons (lib/screens/scores_screen.dart, _filterRow, _dayButton, _calendarButton, _goDay).
   Everything sits at the LEFT of one row, close to the status tags. Weekday names with a chevron.
   - Today: All, Live, FT, HT, then "< Wed", "Fri >". The calendar icon STAYS in the header (top right) on Today,
     because the row is full.
   - Not today: the header calendar slides down (AnimatedSwitcher) and ONE teal button in the row shows the calendar
     icon and the date, like "Wed 16 Dec". The header then only has Search and Settings (no date tag, no second calendar).
   - Yesterday: All, FT, "< Tue", "Today >", calendar. Tomorrow (no status tags): "< Today", "Sat >", calendar.
   - Two or more days away: "< Mon", "Today" (no arrow), "Wed >", calendar. Calendar is always LAST.
     (The owner once wrote "calendar, Tue, Today" for yesterday. Claude kept calendar last everywhere. Ask if he wants it moved.)
   - 30 days back and 30 days ahead only, the button greys out at the limit. Whole row is in a FittedBox
     (scaleDown), so a narrow phone shrinks it a little. The TODAY row is the tightest, check it first.
   - lib/widgets/day_slide.dart: DaySlide wraps the list, it slides in from the right (later day) or left (earlier day).
2. Match Stats tab (lib/widgets/match_tabs.dart): bars grow from the middle and the colours settle into their share
   (_bar, two TweenAnimationBuilders). Possession percent and the whole numbers in the rows count up (CountUp from
   tip_motion.dart). Non whole values like "55.5" are shown as they are.
3. Tap the open bottom tab again: it slides that tab's list to the top (lib/main.dart, _scrollTabToTop, one GlobalKey
   per tab, finds the first vertical ScrollableState). Light haptic, bottom bar comes back if hidden.

Spots most likely to fail the first build, check these first if it does:
- main.dart: ScrollableState lookup through Element.visitChildren, GlobalKey on KeyedSubtree.
- tip_motion.dart: OverlayEntry remove then dispose in _burstConfetti; num.clamp results used as double or int.
- scores_screen.dart: FittedBox around a Row (Row must stay mainAxisSize.min), AnimatedSwitcher keys in the header.

### Ideas the owner has NOT chosen yet (from a list of 10, he picked 3, 5 and 8 so far)
1. Soft fade when changing bottom tabs (today IndexedStack cuts instantly).
2. Nicer loading: shine on skeleton boxes, fade from skeleton to the real list.
4. Follow star bounce on the team page, plus a short message "You are following X. We will remind you before the match."
   Long press follow in Tables and Competitions should show the same message (today it only buzzes).
6. Kick off countdown "Starts in 2h 15m" on the match page, ticks each minute.
7. Offline bar "You are offline. These are saved scores." and an "Updated 2 min ago" line. No new package needed.
9. Pure black theme as a 4th choice in Settings > Theme (lib/screens/theme_screen.dart, lib/theme.dart palette).
10. Icon shortcuts (long press the app icon: Live now, Tips, Favorites). Needs the quick_actions package and a small
    setup step in the workflow. Riskiest one.
Claude's advice order: 1, 2, 4, 7 first (safe, visible), then 6, 9. Do 10 last.

### Still open from before (see the older sections below)
- Check the goal effect during a real live goal, one build with build_aab ticked, AdMob gambling block check,
  Top scorers and Player page feeds with live data, crash reports and update popup and rating popup tests,
  Google Play account and the Remove ads purchase.

16 Dec 2026, WRITTEN, not built yet: animated tutorial (lib/screens/tutorial_screen.dart), ad-free page follows
the theme (no gradients), no launch ad on first run, home-screen widget back on WITHOUT the home_widget plugin.

Hand this file to Claude in a new chat together with this zip and say
"continue from REMAINING.md, one step at a time".

## LATEST (updated 10 Dec 2026). Read this first. It replaces the older "Work order" below.

### Done today
- AAB option: "Build APK" workflow has tick boxes build_apk (default on) and build_aab (for Google Play, also tick live_ads).
- Score style: font Chakra Petch (downloaded by the workflow into assets/fonts), home goals teal, away goals gold,
  ":" between them on the match page. On a live goal only the scoring side flips and grows, GOAL tag in its colour.
- Europe/UK ad consent popup (lib/ads/ad_service.dart, UMP) and Settings row "Ad privacy choices".
  AdMob message "9etScore Europe" is published (EEA, UK, Switzerland, Do not consent on).
- Match analysis warning now says "9etScore does not offer betting."
- TESTED on the owner's phone: popup (UK VPN), "Ad privacy choices", new score colours on a live match.

### Still to check
- See the goal effect during a real live goal.
- Run one build with build_aab ticked (not yet confirmed).
- AdMob, Blocking controls: confirm gambling ads are blocked.
- The share picture and past match scores still use the old score style.

### Next (one at a time, ask the owner first)
1. Crash reports (Firebase Crashlytics): code WRITTEN 10 Dec, not built yet. Test with the crash_test tick box. Redeploy website.
2. Update popup: WRITTEN 11 Dec (tick update_popup). Can only be tested from Google Play.
3. Rating popup and share link: WRITTEN 11 Dec (tick rating_popup / share_link_on, store_link). lib/store.dart.
   Rating popup shows on the 3rd opening. For the Play release tick all three, REAL ads and AAB.
4. Top scorers: WRITTEN 11 Dec (Tables > Top scorers, lib/widgets/top_scorers.dart). Feed shape NOT verified live.
   Optional still: none from this item.
5. WRITTEN 11 Dec, not built yet: player page (tap Top scorers or Lineups; athlete feed NOT verified live),
   new score style on share picture and past scores, phone text size capped at 1.15.
5. Waiting for a Google Play account: Play upload and the "Remove ads" purchase.

## START HERE (updated 8 Dec 2026, hand-over to the owner's OTHER Claude account)
Read this section first. The owner works ONLY from his phone, no laptop, everything must run on GitHub. He wants
complete ready-to-use files (not diffs), minimal targeted changes, and plain simple explanations (like a primary school
teacher) with exact tap-by-tap steps for anything outside the code. Deliver each step as ONE zip containing only the
files that changed, at their repo paths, and tell him exactly which files to upload. ONE step per "next". Flutter is not
installed in the Claude workspace, so nothing is compiled there: the owner's GitHub build is the first compile. When a
build goes red he sends the red text.

State of the project:
- The app builds and runs on his phone (builds #44 to #47+ opened fine; the old "launch crash after ads" is gone).
- PUSH NOTIFICATIONS are built and working (test push arrived instantly; see "Push progress" at the bottom).
- Website, ad page and notification checks are all DONE (owner confirmed on 9 Dec 2026, see item 47 below).
- NEW FEATURE "Tips" is in progress (owner's idea, 9 Dec 2026). Steps 1 and 2 (the Worker) are written and tested with fake data.
  Read the section "## Tips feature" near the bottom of this file BEFORE doing anything. It has the full design and the next steps.

Work order:
1. TIPS STEP 3 (the app) is WRITTEN (9 Dec 2026, not compiled): lib/tips.dart, lib/screens/tips_screen.dart, main.dart (5 tabs, middle Tips button),
   settings (Tips tab switch), push (tips_v2 channel, a_tips topic), notifications screen (Tips alert), push_open (tap opens Tips). Owner must build it
   and send any red text. Also fixed in the Worker: league names (read from the uid l:ID) and a seasonseries fallback for meetings.
2. TIPS STEP 4: update the privacy page, a switch to turn the whole Tips tab off, and a Google Play rules check.
   Before step 3, ask the owner for the result of the Worker dry run (see "Still unverified" in the Tips section).
3. The one time "Remove ads" purchase (P6) waits until the owner has a Google Play account. It needs the app registered in
   Play Console and an in app product, so it cannot be tested before that. Until then the 30 minute rewarded ad is the ad
   free route. Do not start it until the owner says he has the Play account.
4. Optional old leftovers, only if the owner asks: F (update README.md, check build-apk.yml) and G (final read through of the code).

## Rules from the owner
- Writing style: no dashes in the text written to him (use full stops or commas), very simple words like a primary school teacher.
- Brand: Kavo Tech Hub. Package com.getscore.app (NOT cynofred). App name 9etScore (package com.getscore.app).
- Same setup as Grabit: android/ is generated in GitHub Actions, only the 4 keystore
  secrets (KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD). No API key.
- Theme = Grabit's Kavo theme (lib/theme.dart, done). Status bar must never change
  colour on scroll (no AppBar, transparent status bar, surfaceTint transparent).
- Do it step by step, report briefly, wait for "next" (owner has a message limit).
- Flutter is not installed in the Claude workspace, so code is not compiled there.
  CI runs `flutter test` (fatal), so keep tests simple.
- Data: free ESPN feeds only.
  scoreboard: https://site.api.espn.com/apis/site/v2/sports/soccer/all/scoreboard?dates=YYYYMMDD
  summary:    https://site.api.espn.com/apis/site/v2/sports/soccer/all/summary?event=ID
  standings:  https://site.api.espn.com/apis/v2/sports/soccer/{code}/standings (unverified)
  league name: https://sports.core.api.espn.com/v2/sports/soccer/leagues/{code}

## DONE
1. FT app icon, recoloured to brand (navy #0D2D42, teal #1BB3A6, gold #C89A3A);
   generated in CI with flutter_launcher_icons.
2. lib/theme.dart (Grabit palette, C.* colours, buildTheme, overlayStyle).
3. App shell lib/main.dart: 5-tab bottom bar (Scores, Tables, Highlights, Favorites,
   Settings), light/dark follows phone, fixed status bar.
4. lib/settings.dart (SettingsStore): picksOnly, picks, liveRefresh, recents,
   fabPos, themeMode, all saved with SharedPreferences. lib/services.dart exposes
   api, favorites, settings.
5. lib/api.dart: fixturesByDate uses the single "all" scoreboard, leagueCodeOf()
   in config.dart reads the league code from event links, leagueName() and
   resolveLeagueNames() fetch competition names.

6. Step A done: Scores screen rewritten (lib/screens/scores_screen.dart,
   lib/widgets/match_tile.dart). Status pills, 7-day strip, league chips, grouped
   matches, 30s auto refresh, draggable search button (fx/fy saved in settings.fabPos),
   search (recents, playing today, competitions, Teams and Matches results).
   MatchTile has an `onTap` hook that step B wires to the match detail screen.
7. Step B done: match page (lib/screens/match_screen.dart, lib/widgets/match_tabs.dart,
   lib/match_detail.dart). Tap any match tile to open. Tabs Summary (pulse built from key
   events, key events list), Lineups (pitch from rosters + substitutes), Table (own
   standings feed, both teams highlighted), Stats (possession + boxscore rows).
   api.summary() tries the league feed then the "all" feed. Added test/match_detail_test.dart.
8. Step C done: Highlights screen (lib/screens/highlights_screen.dart, lib/highlights.dart).
   Feed is https://raw.githubusercontent.com/Kavotechhuboffical/grabit-feed/main/highlights.json
   (public; items have id, title, competition, thumbnail, url, date, videos[]). Vertical PageView,
   competition chips from the feed, banner ad placeholder on page 1, up/down pill with counter,
   tap opens the ScoreBat link with url_launcher. Competition chips here are NOT tied to
   Settings picks (feed uses names, picks use ESPN codes).
9. Fixes after first APK test: team logos and highlight thumbnails use cached_network_image
   (memory + disk cache, no flash on scroll). api.fixturesByDate now finds each event's
   competition from the event links, then league/uid (l:ID) against the feed's `leagues`
   list (before, many matches landed under one "Football" group). UNVERIFIED against live
   ESPN data: if groups still say "Football", ask the owner for one raw event from
   https://site.api.espn.com/apis/site/v2/sports/soccer/all/scoreboard
10. Step D done: Settings (lib/screens/settings_screen.dart) and Choose competitions
   (lib/screens/competitions_screen.dart). All available / My picks, picks grid with search,
   Select all, Clear, Save picks (saving turns My picks on), live refresh toggle, theme sheet,
   version (appVersion in config.dart). Popular list = popularCompetitions in config.dart; other
   competitions come from matches seen today and tomorrow. settings.allows() shows everything
   while no picks are saved. Goal alerts row from the mock is NOT built (no notifications yet).
11. Speed and size pass (after owner testing): disk cache (lib/disk_cache.dart, path_provider) with
   stale-first loading in Scores, Highlights, match page and match Table tab (saved data shows at
   once, fresh data loads quietly; "Showing saved scores" note if refresh fails). Skeleton
   placeholders in lib/widgets/skeleton.dart. api._get retries once on a fresh connection, 5xx
   counts as failure, match summary gets 30s/45s timeouts (big payload on slow networks was why
   the match page could fail repeatedly). Fonts subset to Latin (2.0MB to 0.5MB). Workflow builds
   with --obfuscate --split-debug-info and uploads symbols. Tables and Favorites screens still
   use the old spinner (step E).
12. Highlights now play IN the app: lib/screens/highlight_player_screen.dart (webview_flutter).
   Loads each clip's player page (src of the feed's embed iframe, kept in Highlight.videos);
   clip chips when an entry has several clips, full screen button (landscape + immersive),
   open in browser button as a fallback. Links that leave scorebat.com open in the browser.
13. Build fix: Android lint ("lintVitalAnalyzeRelease") crashed inside webview_flutter_android on JDK 17
   (NoSuchMethodError List.removeLast). Workflow now writes a Gradle init script that disables
   lintVital tasks. Do not remove it unless the workflow moves to JDK 21.
14. Slow network fix: api._fetch streams the download with an IDLE timeout (wait for the next
   data, not the whole answer; 3 min cap) so slow-but-steady connections finish. Failure messages
   now say why (slow / no internet). Scores retries by itself twice (3s apart) before showing
   the error.
15. Step E done + fixes: Tables (lib/screens/tables_screen.dart, lib/widgets/standings_table.dart)
   follows My picks, stale-first + skeleton, favourites tinted gold, long press follows. Favorites
   screen rebuilt (logo chips, Next 3 days with captions, stale-first, skeleton). Screens own
   their titles now (HomeShell no longer adds one). THEME BUG fixed: colours come from static C.*,
   so main.dart marks every element dirty (_repaintAll) when settings or the phone theme change.
   DNS: api._fetch falls back to DNS-over-HTTPS (1.1.1.1 then 8.8.8.8) plus HttpClient
   connectionFactory when the phone says "Failed host lookup" (errno 7 seen on owner's network).
   Standings errors are friendly text. UNVERIFIED: connectionFactory TLS upgrade for https.
16. RULE (owner has repeated it many times): the app must NEVER send users out of the app. Highlight
   player has no open-in-browser button; pages (incl. YouTube, reached via ScoreBat's "Play on
   YouTube") load inside the same WebView, app links (intent://, youtube://) are blocked, back button
   goes back inside the player first. url_launcher was removed from pubspec. Do not add launchUrl.
17. Splash screen (lib/screens/splash_screen.dart) copied from Grabit's style: Flutter screen, C.bg,
   104px rounded logo tile (FT drawn by a painter, no image asset), name, tagline, sliding bar,
   1.5 s minimum; main.dart _Root shows it and warms today's scores in the background.
18. Highlight player: tapping ScoreBat's "Play on YouTube" is caught (onNavigationRequest), the video
   id is read from the address and played in youtube-nocookie.com/embed inside the same WebView
   (loadHtmlString with baseUrl scorebat.com so YouTube accepts the embed). If the owner blocks
   embedding, the full YouTube page opens in the same view (still in the app).
19. RELAY: owner's phone often cannot reach site.api.espn.com (errno 7 host lookup; his own browser
   prototype failed too). worker/worker.js (Cloudflare Worker "9etscore-relay", deployed by
   .github/workflows/deploy-relay.yml, secrets CF_API_TOKEN and CF_ACCOUNT_ID) proxies ESPN. api._get
   asks relayBase (config.dart) first (12 s, one try), then ESPN directly (and the DNS-over-HTTPS
   fallback); relay is skipped for 2 minutes after a failure. Relay non-JSON replies count as failure.
   Error messages no longer blame the user's connection (owner asked for this).
20. Owner rules (from his other account, do not undo): (a) one friendly error text for every load
   failure, config.dart busyMessage ("This is taking longer than usual. Please tap Try again."; the owner
   changed it on 6 Dec 2026 because the old "System error... heavy traffic" text made the app look
   unreliable; never use words like system error, server busy or heavy traffic); (b) never show technical
   or internal wording to users, so the "Showing saved scores" note is gone and the ad placeholder
   has no sizes; (c) on any day except today the Live and HT pills are hidden (only All and FT);
   (d) match details have a Form tab (last 5 results per team from boxscore.form, W/D/L badges, own
   design). Tabs are now Summary, Lineups, Form, Table, Stats.

## REMAINING (do in this order, one per "next")
A. (DONE, see 6 above) Scores screen rewrite (lib/screens/scores_screen.dart, widgets/match_tile.dart):
   header "Scores" with All/Live/FT/HT pills on the right (default All); date
   strip; league chips built from the matches of the day (respect settings.allows);
   matches grouped by league; pull to refresh; auto refresh every ~30s when
   settings.liveRefresh; draggable floating search button bottom-right (snaps to
   edges, remembers settings.fabPos); tapping it replaces the date strip with a
   search bar (recent searches, "Playing today" team chips, competition chips;
   results split into Teams and Matches; PopScope closes search first).
   Use C.* colours (old files use Theme.of(context).colorScheme; recolour them).
B. (DONE, see 7 above) Match detail screen (tap a match): tabs Summary (match pulse sound-wave
   CustomPainter + key events from summary keyEvents), Lineups (pitch from
   rosters), Table, Stats (boxscore.teams stats). Favorite star for teams.
C. (DONE, see 8 above) Highlights screen: vertical PageView, one clip per page, first page has a big
   banner ad slot (dashed border placeholder), up/down chevron pill with counter,
   swipe scroll, open clip with url_launcher. Source repo:
   https://github.com/Kavotechhuboffical/grabit-feed.git - NOT readable by Claude;
   ask the owner for one sample entry and the file name. Until then leave
   highlightsFeedUrl empty and show a friendly "coming soon" state.
D. (DONE, see 10 above) Settings screen: Competitions segmented (All available / My picks) + "Choose
   competitions" grid screen (search, Select all/Clear, star toggles, "Save
   picks"), live refresh switch, theme (system/light/dark), version. Do NOT show
   technical rows like "Scores data: ESPN" or "Highlights feed".
E. (DONE, see 15 above) Tables and Favorites screens: recolour with C.*, remove temporary titles in
   main.dart (_titles) once each screen owns its header; Tables should list all
   competitions (use settings picks) and handle standings feed gaps.
F. Update test/models_test.dart if model signatures change; update README.md;
   verify .github/workflows/build-apk.yml still matches; re-zip.
G. Final review pass by reading all code carefully (no compiler available).
21. Calendar update (owner request, mock approved): date strip removed. Scores header now has the title
   and a calendar button (lib/widgets/date_sheet.dart, bottom sheet, 30 days back/ahead, "Back to today").
   After picking another day the button shows that date. Status pills sit under the title: today All, Live,
   FT, HT; past days All, FT; future days no row. Match page: tabs are built from the data, Form is hidden
   when the match has no form; a missing Table shows "The table is not available for this competition
   yet" instead of the system error; match details that fail to load say "Match details are not available
   right now" (the system error text is only for Scores, Tables and Highlights when nothing loads).
   README now has a step-by-step roadmap: tick a step there and add a line here when it is done.
22. Last meetings (roadmap step 1): MatchDetail.meetings reads summary.headToHeadGames (PastMeeting,
   newest first, max 5, outcome counted from this fixture's home/away side). Shown as a "Last meetings"
   card under the form cards on the Form tab (tally, bar, list). The Form tab shows when there is form OR
   meetings (MatchDetail.hasFormTab). UNVERIFIED against live ESPN data: if the card never appears, send
   one raw summary JSON (look for "headToHeadGames").
23. My teams (roadmap step 1): Scores pins matches of followed teams (favorites store) at the top under a
   "My teams" band, each tile captioned with its competition; they are moved out of the competition groups
   (not duplicated). Only when the All chip is selected; picking a competition shows it unchanged. The list
   rebuilds when you follow or unfollow a team (ListenableBuilder on favorites).
24. Skeletons (roadmap step 1): Tables, Favorites, Highlights, match page and Scores already had skeleton
   placeholders; the last two plain spinners (search "Playing today" and search results) now use
   SearchRowsSkeleton (lib/widgets/skeleton.dart). No CircularProgressIndicator is left in lib/.
25. Live score animations (roadmap step 1): MatchTile (lib/widgets/match_tile.dart) is now stateful. When a
   refresh brings a higher score for a live match that is already on screen, the tile flashes gold for
   about 2 s and the scoring side's number pops. The live minute pulses (not at HT). Both are skipped when
   the phone has reduced motion on. Tiles in Scores have ValueKeys (m-ID, mine-ID) so each keeps its own
   animation state. goalsOf() is a small helper with a test (test/match_tile_test.dart). Not compiled
   here; UNVERIFIED on device.
26. Team pages (roadmap step 1): tap a crest on a match tile, in the match page header, or on a search team
   result to open lib/screens/team_screen.dart (openTeam(context, team, leagueCode); ignored when the
   competition is unknown). Header: crest, name, competition, league position chip (from the existing
   standings feed, left out if the team is not in it), last-five W/D/L badges. Then Next matches (5) and
   Recent results (8) as normal MatchTiles (teamLinks: false there), follow star top right, stale-first
   with skeleton, pull to refresh. Data: lib/team_data.dart parses ESPN's team schedule feed
   (espnSite/{league}/teams/{id}/schedule, via the same relay path, no worker change needed; scores can be
   {value, displayValue} objects). api.teamSchedule / cachedTeamSchedule. Tests: test/team_data_test.dart.
   UNVERIFIED against live ESPN data: if a team page says "not available", send one raw response of that
   schedule URL. Favorites chips do not open team pages (no competition saved for followed teams).
27. Share a match (roadmap step 1): share icon in the match page top bar opens a preview dialog with the
   score card (lib/widgets/share_card.dart: fixed brand colours, crests on white circles, score or kickoff
   time, status pill, scorers if known, "Live scores on 9etScore" footer) and a Share button. The card is
   captured with RepaintBoundary.toImage (3x), saved as a PNG in the temp folder and handed to the phone's
   share sheet with share_plus (new dependency ^10.1.0, uses Share.shareXFiles; no manifest change
   needed). The share sheet is the system's, opened only when the user taps Share (does not break rule 16).
   Failure shows a SnackBar "Could not share right now. Try again." shareText() has tests
   (test/share_card_test.dart). Not compiled here; UNVERIFIED on device. If `flutter pub get` complains
   about share_plus, relax or bump the version in pubspec.yaml.
28. Home-screen widget (roadmap step 1), Android only. Flutter side: lib/widget_sync.dart builds up to 3
   lines (buildWidgetLines: followed teams' live, then next, then today's results; with no followed teams,
   live matches everywhere, then next kick-offs) and saves them with home_widget (hw_title, hw_line1-3,
   hw_empty), then updateWidget(androidName: 'GetScoreWidgetProvider'). syncHomeWidget() is throttled
   to once per 2 min, fetches today + 2 days, never throws; called at app start (main.dart _Root), after
   each successful Scores load, and when favourites change. Native side lives in tool/android_widget/
   (Kotlin provider extending HomeWidgetProvider, layout, background, appwidget info) and is copied into
   the CI-generated android/ by tool/setup_widget.py (also registers the receiver in the manifest, finds
   the package from MainActivity). Workflow has a new step "Add the home-screen widget" before signing.
   The widget only shows what the app last saved: it does NOT fetch by itself, so it can be stale until
   the app is opened (no background fetching yet; would need WorkManager). New dependency home_widget
   ^0.7.0. Tests: test/widget_sync_test.dart. Not compiled here; UNVERIFIED on device. If the build fails on
   GetScoreWidgetProvider.kt (e.g. HomeWidgetProvider signature), check the home_widget version's README.
29. Match page header: removed the scorers list under the team names (owner: key events already show who
   scored and how). The share card still lists scorers.
30. Build fix: team_screen.dart was missing `import '../config.dart'` (busyMessage), which failed
   `flutter analyze`. Remaining analyze output is only warnings/infos (material.dart deprecation notice,
   unused _loading in tables_screen, an unneeded `!` at api.dart:287); none are fatal.

## Changes on 6 Dec 2026 (owner testing on a weak network)
- Team page now reads ESPN's "all" team feed (`soccer/all/teams/{id}/schedule`, finished matches only; the page never
  shows or asks for the match about to be played, the owner wants form from old matches), which needs no competition code, so it works for every league and cup. Before, it used the
  per-league URL and failed for leagues whose code was a number like "l700".
- Matches not yet played can carry a number code ("l700"). `_knownLeagueIds` turns the big ones into real codes
  and `resolveLeagueSlug` looks up the rest.
- Logos retry quietly (4 times) before the grey shield shows. Favorites "Following" is one sideways row.
- Search: competition names match by every typed word against the short name, ESPN's full name and nicknames
  (`_leagueAliases`). If no day could load, search shows the friendly retry message, not "Nothing found".

## PREMIUM PASS (owner approved on 6 Dec 2026, do in this order, one per "next")
Owner rules for this pass: the home-screen widget stays in the repo but is NOT to be worked on (no
background refresh, no removal). Do not suggest an Odds tab. Do not add anything that opens the browser
or another app.
P1. First-run onboarding.
P2. Kickoff reminders (local notifications, no server).
P3. Competition pages (tap a league name).
P4. In-app goal banner for followed teams.
P5. Polish: light haptics (tab switch, follow star, pull to refresh); screen motion (crest and name glide
    into the team page with Hero, smooth tab indicator, match header that collapses but keeps the score
    visible); fixed-width digits (FontFeature.tabularFigures) for scores, minutes, tables; friendly
    empty states with a small illustration and one line ("no matches today", "no highlights yet");
    themed (monochrome) Android 13+ icon; native splash colour matching the app (no white flash);
    predictive back.
P6. Business: one-time "Remove ads" purchase (keep the existing ad tasteful and rare); language option;
    theme preview in Settings.
P7. Goal alerts as push notifications (needs a small server or feed; its own project).

### Premium pass status
- P1 DONE. First-run onboarding: lib/screens/onboarding_screen.dart (3 steps: competitions, teams, reminders;
  Skip on every step). Competitions are saved as My picks. Teams come from the standings of the chosen
  competitions (first 4, or EPL/La Liga/Serie A/Bundesliga if none), followed with favorites.toggle. Shown once:
  settings.onboarded (SharedPreferences "onboarded"); people who already had picks or followed teams skip it
  (settings.dart load, main.dart _RootState). main.dart _Root shows it after the splash.
- P2 DONE. Kickoff reminders (local notifications, no server): lib/reminder_plan.dart (pure planner, tested),
  lib/reminders.dart (flutter_local_notifications ^18.0.1 + timezone ^0.10.0; schedules 15 min before each
  coming match of a followed team, today + 2 days, max 30; replaces old ones; UTC instants so no timezone
  plugin). Runs at start, on return to the app, when teams are followed/unfollowed, and when the switch
  changes. Settings has a "Kickoff reminders" switch (asks the phone for permission; stays off with a friendly
  note if refused). Onboarding step 3 can turn it on. Android needs desugaring, permissions and two receivers:
  tool/setup_notifications.py, run by the workflow step "Set up kickoff reminders". Not compiled here;
  UNVERIFIED on device. If the build fails on desugaring, check that script against the generated build.gradle.
  Reminders are scheduled with inexact timing, so Android may deliver a few minutes late. Needs the app to have
  been opened (it fetches fixtures when it runs); matches added later are picked up the next time it opens.
- P3 DONE. Competition pages: lib/screens/competition_screen.dart (Matches and Table). Tap a competition name
  band on Scores or the competition name on a team page (openCompetition(context, code)). Matches: Live now,
  Coming up (15), Recent results (15) from api.leagueMatches (competition scoreboard for a week either side,
  falls back to today + 2 days from the all-matches feed). UNVERIFIED against live ESPN data: the date-range
  scoreboard address (api._leagueMatchesUrl); if a page shows no matches, send one raw response of it.
  Top scorers are NOT built (no verified feed).
- P4 DONE. In-app goal banner: lib/goal_watch.dart (compares each refresh of today's matches, tested),
  lib/widgets/goal_banner.dart (GoalBannerHost wraps HomeShell body; slides in 5 s, tap opens the match, swipe
  up closes, queue for several goals, medium haptic). The scorer's name is NOT shown (the matches feed does not
  say who scored); it shows the team, minute and score. Hooked in scores_screen.dart _load for today only.
  Banners only appear while the app is open and the Scores list is refreshing (live refresh on).
- Note: the home-screen widget plugin is switched off in this zip (widget_sync.dart is a stub, workflow does not
  run tool/setup_widget.py, pubspec has no home_widget). The owner wants the widget kept in the repo but not worked on.

## Tables redesign (7 Dec 2026, owner sent a Play Store sample)
31. Tables screen restyled to look premium: lib/widgets/standings_table.dart rewritten. Columns # Team P W D L GD Pts,
   plus F/A when the screen is 380dp or wider and the feed has goals (StandingRow.goalsFor/goalsAgainst read from ESPN
   stats pointsFor/pointsAgainst, UNVERIFIED names: if F/A never shows, send one raw standings entry). Tinted header,
   rounded card, thin row dividers, rounded zone bar, GD green/red, bold Pts, tabular digits, dot legend under the card.
   Tap a row opens the team page, long press follows. Home/Away pills and season dropdown from the sample are NOT built
   (ESPN standings feed only gives the current overall table).
   NOTE: this zip did NOT contain the P5 polish work done in the other account (haptics, tabular digits elsewhere,
   predictive back, empty states, sliding tab indicator, collapsing match header, themed icon, splash colour).
   Merge this change into the newer repo, or ask to redo P5 here.

32. Tables tab is now a full competition page (7 Dec 2026, owner sent a Play Store sample): lib/screens/competition_screen.dart
   rewritten. CompetitionHost (keeps the chosen competition, follows My picks) shows CompetitionView: dark header card with
   league logo (api.resolveLeagueLogo, core league feed `logos`, UNVERIFIED), name, country (countryOf in config.dart) and an
   info icon (replaces the star) that opens the "Table guide" sheet (zone colours + "Tap a team to open it. Long press to follow
   it."); tabs Matches / Table / News; Table tab has the league dropdown (bottom sheet, season label from seasonLabel()) and
   All / Home / Away pills. Home and Away are worked out from the season's finished matches (api.seasonResults, scoreboard
   dates=seasonStart-today&limit=1000, UNVERIFIED; lib/table_split.dart + test/table_split_test.dart). The colour key and
   hint are no longer under the table. News tab shows "News is coming soon" until a feed is chosen. openCompetition() now
   opens the same page on Matches with a back button. tables_screen.dart is a thin wrapper. New widget lib/widgets/league_logo.dart.

33. News tab built (7 Dec 2026). lib/news.dart (NewsItem, parseList, timeAgo; test/news_test.dart), api.news / api.cachedNews
   (ESPN `soccer/{league}/news?limit=25`, falls back to `soccer/all/news` when the league has none; stale-first; UNVERIFIED
   against live ESPN soccer data: if the tab stays empty or fails send one raw response), lib/widgets/news_list.dart (big first
   story with picture, then rows), lib/screens/article_screen.dart (reads the story INSIDE the app with webview_flutter, back
   goes back inside first, app links blocked, no open-in-browser, rule 16), NewsSkeleton in skeleton.dart. worker.js now caches
   /news for 5 min (redeploy the relay by pushing, deploy-relay.yml). Not used: BBC/Guardian RSS (licence not checked).

34. Match page header: removed the round ring and white disc around the team crests (owner: show the logo natively); crests are now 52dp with no frame (match_screen.dart _teamColumn).

35. (7 Dec 2026, owner decision) The big competition page and the News tab were REMOVED. Items 32 and 33 above no longer apply:
   deleted lib/news.dart, lib/table_split.dart, lib/widgets/league_logo.dart, lib/widgets/news_list.dart,
   lib/screens/article_screen.dart, test/news_test.dart, test/table_split_test.dart; api.dart, config.dart, skeleton.dart,
   competition_screen.dart and worker.js are back to their earlier versions. The Tables tab is the earlier layout again
   (title, league chips, table) with an info icon at the top right (opens "Table guide": zone colours + "Tap a team to open it.
   Long press to follow it.") and the columns # Team P W D L GD Pts (tighter widths so team names have room). Tap a row opens
   the team page, long press follows. No Home/Away, no dropdown, no league logo, no F/A. Do not add news or these again unless asked.

36. Glass bar navigation DONE (7 Dec 2026, owner chose the Kavopay look). lib/widgets/glass_nav_bar.dart: floating capsule
   (16dp side margin, 64dp tall, radius 30), BackdropFilter blur 22, translucent fill (dark navy 58% / white 70%), thin
   border, icon + label, active tab teal (C.primary) with a small scale, light selection haptic on tab change. main.dart
   HomeShell now uses a Stack (pages + Positioned GlassNavBar) instead of NavigationBar; theme.dart overlayStyle makes the
   system navigation bar transparent. Lists add bottom space with glassClearance(context) (Scores x3, Tables, Favorites);
   Highlights pads its whole body so the pager and up/down pill stay above the bar. Not compiled here; UNVERIFIED on device.
   Pushed screens (match, team, player) have no bar, as before. P5 list: the "smooth tab indicator" item is dropped (the
   glass bar replaces it); the tab-switch haptic is already in the bar.

37. P5 Polish DONE (7 Dec 2026). Haptics: favorites.toggle gives a selection click (every follow star), HapticRefresh
   (lib/widgets/haptic_refresh.dart) replaces every RefreshIndicator and taps lightly on pull, the glass bar taps on tab change.
   Motion: crest and name Hero from match tiles and the match page header into the team page (tags are (unique object, teamId),
   see MatchTile._heroScope and MatchScreen._heroScope, so tabs never clash); match header collapses to one compact row with the
   score once the page is scrolled (MatchScreen._onScroll, only when there is >200 to scroll). Sliding tab indicator NOT built
   (glass bar replaces it). Digits: main.dart builder merges FontFeature.tabularFigures into every text. Empty states:
   lib/widgets/empty_state.dart (Scores, Favorites, Highlights, competition page). Native: tool/setup_polish.py (workflow step
   "Native polish"): splash colour light/dark incl. Android 12+, predictive back flag; theme uses
   PredictiveBackPageTransitionsBuilder; themed icon via adaptive_icon_monochrome (assets/icon/icon_mono.png, made from the
   foreground's alpha). Not compiled here; UNVERIFIED on device. If the build fails on PredictiveBackPageTransitionsBuilder
   the Flutter version is too old: remove pageTransitionsTheme in theme.dart.

38. Banner ads (7 Dec 2026, same setup as Grabit). lib/ads/ads_config.dart (AdMob app ID ...~6757948526, banner
   ...1505621847; app-open ...8183865787 and interstitial ...6206062992 are saved as kAppOpenLive / kInterstitialLive but NOT
   used yet), lib/ads/ad_service.dart (starts the SDK), lib/widgets/ad_banner.dart (takes no space until an ad loads, nothing
   shown on failure). Placed: Highlights first page (replaces the "Ad space" box, 300x250 with an ADVERTISEMENT label) and the
   empty space under the video on the highlight player (300x250). pubspec has google_mobile_ads (same version as Grabit).
   tool/setup_ads.py (workflow step "Set up ads") writes the app ID into the manifest and keeps minSdk >= 24. Builds show
   Google TEST ads by default; tick "live_ads" when running the workflow for the build you publish (adds
   --dart-define=TEST_ADS=false). Never tap your own real ads. NEXT (owner's rule): interstitial shown on every 4th screen visit,
   then app-open ad. P6 remaining: Remove ads purchase (will hide these), Kavo-style Theme screen. Language option DROPPED.

39. Rewarded ad "No ads for 30 minutes" (7 Dec 2026, owner: 30 min, not Grabit's 1 hour). ads_config.dart: rewarded unit
   ...7633201444 (Google test unit unless live_ads), kAdFreeFor = 30 min. ad_service.dart is now a ChangeNotifier: loads the
   rewarded video after the SDK starts, watchForAdFree() shows it and only grants the reward when watched to the end
   (watching again while it runs adds 30 more), saves the end time ("ad_free_until", SharedPreferences, read in main.dart),
   and tells listeners when it ends. lib/widgets/reward_dialog.dart (showRewardDialog). Entry points: Settings row
   "Remove ads" (shows minutes left) and a "Remove ads" link beside the ADVERTISEMENT label on Highlights. AdBanner hides
   while the reward runs and loads again after. Not compiled here; UNVERIFIED on device.

38. (7 Dec 2026, owner request) Glass bar REMOVED (item 36 no longer applies; lib/widgets/glass_nav_bar.dart deleted). HomeShell uses the
   native Material NavigationBar as Scaffold.bottomNavigationBar, with a small AdBanner right above it. Only the tab bar slides (the banner stays)
   away while the person scrolls down a vertical list (UserScrollNotification, reverse) and returns on scroll up or tab change.
   Highlights: every page now shows its own big ad (was page 1 only). Theme row in Settings opens lib/screens/theme_screen.dart
   (Light / Dark / Device cards, like Kavopay) instead of a bottom sheet. Not compiled here (no Flutter SDK); UNVERIFIED on device.

39. (7 Dec 2026, owner request) EmptyState now shows the app icon (assets/icon/icon.png, 96dp rounded square, declared in pubspec assets)
   instead of the generic ball in rings. UNVERIFIED on device.

29. Ads + search fixes (7 Dec 2026). (a) Scores search "Competitions" is now one full-width row per league: logo
   and name on the left (1 line, "..." when long), chevron on the right (scores_screen.dart). (b) Interstitial every
   4th screen: lib/ads/ad_observer.dart (AdNavObserver in MaterialApp.navigatorObservers) counts pushed pages, and
   HomeShell counts tab switches; AdService.countScreen() shows it (kInterstitialEvery in ads_config.dart); if the ad
   is not ready it tries again on the next screen. (c) App open ad: AdService.showAppOpenOnLaunch() right after the
   splash (waits up to ~6 s for the ad), and AdService.onAppLifecycle() when the app returns after 3+ s away (skipped
   right after another full screen ad). Skipped while the 30 minute no-ads reward runs. (d) Match page now has a banner
   at the bottom (bottomNavigationBar). (e) HomeShell hides its small banner on the Highlights tab (that tab keeps
   its big rectangle). Ads SDK start delay 3 s -> 2 s. tool/ads_stub updated to match. Not compiled here; UNVERIFIED on device.

40. Ad hang guard (7 Dec 2026, owner: a full screen ad sometimes hung on a black screen with only "Test Ad"). Every full
   screen ad (interstitial, app open, rewarded) now goes through AdService._guarded: if it has not opened after
   kAdOpenTimeout (5 s), or opened but no impression came after kAdBlankTimeout (8 s), it is skipped and the stuck ad
   screen is closed through the "getscore/ad_guard" channel (closeAdScreen brings MainActivity back with CLEAR_TOP).
   The native part is written into MainActivity by tool/setup_ad_guard.py (workflow step "Set up ad guard", skipped
   for ads_off). Interstitials older than kAdMaxAge (1 h) are thrown away and loaded again. Also: kInterstitialGap and
   kNoInterstitialAfterInstall were missing from ads_config.dart (analyze errors), now defined; ads_off stub got the
   missing methods. Not compiled here; UNVERIFIED on device.

41. Team page banner (7 Dec 2026, owner request): small AdBanner as Scaffold.bottomNavigationBar in team_screen.dart, same
   setup as the match page. UNVERIFIED on device.

42. Goal animations (7 Dec 2026, owner chose). lib/widgets/goal_score.dart (new) has FlipScore (plain number that flips like an
   airport board, no card box) used by MatchTile on the Scores list, and PopScore (score grows and flashes gold, a gold GOAL tag
   replaces the status line for ~3 s) used in both the full and the collapsed header of lib/screens/match_screen.dart. Both only
   animate for live matches and respect the phone's "remove animations" setting. Shipped as goal_animations.zip (3 files:
   goal_score.dart, match_tile.dart, match_screen.dart). Not compiled here; UNVERIFIED on device.

43. Notification wording (8 Dec 2026, notify-worker/worker.js + test.mjs, deploy "Deploy notify"). Owner disliked "Starts in 15 minutes"
   and showed an Apex Football sample. Server messages now: reminder "Match starting soon" / "A vs B"; lineups "Lineups are
   out" / "A (4-3-3) vs B (4-2-3-1)"; kick-off "Match started" / "A vs B"; half time "Half time" / "A 1-0 B"; full time
   "Full time" / "A 2-1 B". Goals unchanged: title "GOAL! 30'" (30' = minute 30), text "Scorer (assist X), A 2-1 B". Each
   message carries ONE crest as the FCM image (home crest, or the scoring team's on goals). Deployed (Deploy notify #7 green).

44. Notification small icon (8 Dec 2026): the first version (hand-drawn vector) looked like a paw. Now tool/push_icons/
   ic_stat_notify_{mdpi..xxxhdpi}.png (white whistle on transparent, made from assets/icon/icon_mono.png) copied by
   tool/setup_push.py into res/drawable-*/ic_stat_notify.png. Verified on device: the whistle shows in the status bar.

45. Full-screen "No ads" page (8 Dec 2026, owner showed the YouTube Music "Here's another trial" screen; he does NOT want a
   bottom sheet). lib/widgets/ad_free_page.dart (new): showAdFreePage(context) via showGeneralDialog (a dialog route, so
   AdNavObserver does not count it as a screen). Navy to teal gradient with a gold glow, logo + name, gold round close button,
   headline "Enjoy 9etScore, ad-free", two swipeable cards ("Pure scores, no breaks", "How it works") with ticks, dots, gold
   pill button INSIDE each card, footer in the YouTube legal style. lib/ads/ad_offer.dart (auto offer after a full-screen ad,
   closing without watching snoozes it a day) and lib/widgets/reward_dialog.dart (Settings "Remove ads" row and the
   "Remove ads" link beside ADVERTISEMENT) both open it. Owner feedback applied: the banner/subtitle already says 30 minutes, so
   the button is just "Watch ad" (it wrapped onto two lines before), no bullet repeats the 30 minutes, and the footer is
   "By continuing, you confirm that you are at least 18 years old and agree to the Terms of Use and Privacy Policy. Watch
   the video to the end to start. Restrictions apply." (plain text, not links). Not compiled here; the first version was
   seen on the owner's phone and looked right except for those points.

46. Website (8 Dec 2026, owner asked for exactly Grabit's style). website/ = Grabit's style.css, site.js (theme key
   getscore_theme), icons.svg (+ bell, play, star, ball, table), logo.svg (the app icon embedded as a PNG), index.html
   (hero, 6 feature cards, 3 steps, why, FAQ, contact), privacy.html, terms.html (both dated 8 December 2026, written for what
   the app really does: no accounts, ESPN-style public feeds fetched through our Cloudflare relay, Firebase notifications
   with topic subscriptions, ScoreBat/YouTube highlights, AdMob ads, share sheet, 18+). Contact details (WhatsApp +234 903 566
   2790, godstimesunju@gmail.com) were copied from Grabit's site: confirm. .github/workflows/deploy-website.yml deploys the
   folder to Cloudflare Pages project "9etscore" with the existing secrets CF_API_TOKEN and CF_ACCOUNT_ID (manual run).
   Address after deploy: https://9etscore.pages.dev (/privacy, /terms). If the privacy policy changes (new SDKs, permissions),
   update privacy.html and the date. Not deployed yet when this was written.

47. (9 Dec 2026, owner confirmed) Closed: the website is deployed (item 46, privacy and terms links ready for Play Console, contact
   details confirmed), the full screen No ads page is tested and fine (item 45), and the notification checks and wording decisions (N7)
   are finished. These are no longer remaining. The only open item is the Remove ads purchase (P6), waiting for a Google Play account.

48. (9 Dec 2026) Tips feature started. Steps 1 and 2 (Worker engine, tables, timer, /tips address, Tips alert push) are DONE in code.
   Everything else about it is in the section "## Tips feature" at the end of this file.

## Push notifications (7 Dec 2026) - server-only through Firebase (FCM) + Cloudflare Worker
Decision (owner): the SERVER sends finished notifications; the app does NOT build custom notifications (battery savers on
Tecno/Infinix/Oppo kill app code, but the system still shows FCM notifications). Look: title + body + optional picture
(team crest) on Android. D1, NOT KV (KV limits run out). Deploy with Wrangler from GitHub Actions, MANUAL only.

### What exists (done)
- notify-worker/ (worker.js, wrangler.toml, schema.sql, test.mjs, package.json, README.md) and
  .github/workflows/deploy-notify.yml ("Deploy notify", manual: Actions, Deploy notify, Run workflow).
- Worker name 9etscore-notify, address https://9etscore-notify.godstimesampsonsunju.workers.dev (same workers.dev name as the
  relay; lib/config.dart relayBase uses godstimesampsonsunju). Cron every minute. D1 database "9etscore-notify", table matches
  (one row per match: id, kick-off, JSON state; only changed rows are written).
- GitHub secrets already added by the owner: FCM_SERVICE_ACCOUNT (Firebase service-account JSON text), NOTIFY_ADMIN_KEY,
  plus CF_API_TOKEN and CF_ACCOUNT_ID (same as the relay). NEVER commit the service-account JSON.
- Firebase project: name "9etScore Projects", project ID etscore-projects (Spark plan). It has NO apps yet.
- The worker logic is tested (node notify-worker/test.mjs runs in the workflow): reminder 15 min before, lineups (about 90 min
  before, when the feed has them), kick-off, goal with scorer + assist (own goal handled), plain goal when the scorer is not in
  the feed yet, yellow/red card, half time, full time. A match first seen already live is never announced from the middle.
- Endpoints (need ?key=NOTIFY_ADMIN_KEY): /run?key=K (dry run, shows what it would send, plus leaguesSeen), /run?key=K&dry=0
  (real pass), /test?key=K&topic=test (sends one test push to topic "test").
- Deploy runs #3 and #5 of "Deploy notify" were green, #4 red (the owner has not yet opened the /run page to confirm).

### How targeting works (topics the APP must subscribe to)
- t_<espnTeamId> for every followed team (same ids as lib/favorites.dart). A message goes to
  (home team OR away team) AND the alert type.
- a_<alert> for each alert switched on. Worker alert names: match_reminder, match_start, match_end, goal, lineups,
  end_of_half, red_card, yellow_card.
- WATCH OUT: the Notifications screen settings keys are match_start, match_end, goal, lineups, half_time, red_card, yellow_card.
  Map half_time -> topic a_end_of_half. match_reminder has no setNotif key: it is settings.reminders (local reminders today).
- Notification channel ids the worker uses: goals, match_events, cards, lineups, reminders (the app should create them).
- data payload on every push: type, matchId, leagueCode (use it to open the match when tapped).
- Message limits: FCM condition topics max 5 (we use 3). The worker watches ALL competitions unless a LEAGUES variable is set.
- Cloudflare free plan: max 50 outside calls per pass (3 scoreboards + up to 25 match summaries + FCM sends), 10 ms CPU per
  run might be tight; if the cron logs show "exceeded CPU" or "too many subrequests", the fix is Workers Paid or setting LEAGUES.

### Remaining steps (do in order, one per "next")
N1. Confirm the Worker works. Owner opens https://9etscore-notify.godstimesampsonsunju.workers.dev/run?key=HIS_KEY in the phone
   browser. Expected: JSON with tracked, alerts, results and leaguesSeen. If 401: key wrong. If error 1101 or similar: read
   Cloudflare, Workers, 9etscore-notify, Logs. Check Triggers shows the cron "* * * * *" and D1 shows the matches table.
   If a CI step failed, ask which step and read the message (token permission names are in the error).
N2. Firebase for the Android app. In Firebase console (project etscore-projects): Add app, Android, package com.getscore.app,
   nickname 9etScore. Download google-services.json. Put its text in a GitHub secret GOOGLE_SERVICES_JSON (the app workflow
   writes it to android/app/google-services.json, android/ is generated in CI by tool/setup_android.py, so add a small
   tool/setup_push.py step like setup_notifications.py: add the com.google.gms.google-services Gradle plugin, copy the file,
   add POST_NOTIFICATIONS permission and the default channel + small icon meta-data in AndroidManifest.xml).
   Release builds need the app's SHA fingerprints only for sign-in products, not for FCM, so none needed.
N3. Flutter code: pubspec add firebase_core and firebase_messaging (match versions to the Flutter in CI). lib/push.dart:
   init Firebase, ask POST_NOTIFICATIONS permission (reuse the pattern in lib/reminders.dart), create the 5 channels with
   flutter_local_notifications (already a dependency), subscribe/unsubscribe topics, top-level background handler.
   Keep it behind a build flag so the ads_off / crash investigation builds can switch it off.
N4. Topic sync. Subscribe to t_<id> when a team is followed and unsubscribe on unfollow (lib/favorites.dart changes),
   and to a_<alert> when a toggle in lib/screens/notifications_screen.dart is on AND the master "match_alerts" is on (master off =
   unsubscribe all a_*). Re-sync everything on app start (cheap) so topics never drift. For a quick end to end test add a hidden
   or debug subscription to topic "test".
N5. Tap handling: FirebaseMessaging.getInitialMessage and onMessageOpenedApp read data.matchId and open the match page.
   MatchScreen needs a MatchItem: build one from the summary (api.summary(matchId, leagueCode)) or the scoreboard; show the usual
   loading state meanwhile. Foreground pushes: Android does not show them by default; either show them with
   flutter_local_notifications from onMessage, or rely on the existing in-app goal banner (lib/goal_watch.dart).
N6. Decide what to do with the existing LOCAL match reminders (lib/reminders.dart, lib/reminder_plan.dart, settings.reminders):
   either keep them as they are and do not subscribe to a_match_reminder (no double alerts), or move reminders to the server.
   "System notifications" (settings key system) should map to a topic "system"; announcements are sent by hand from the Firebase
   console (Messaging, new campaign, topic "system"); the worker never sends them.
N7. Test on the owner's phone with a real match: follow a team that plays, switch Goal on, wait. Then adjust wording or add
   images. Possible later extras: pitch picture for lineups (needs an app-built notification, not server-only), per competition
   topics for "My picks" users, scorer photos.

### Push progress (8 Dec 2026)
- N1 done (Worker alive). N2 done: tool/setup_push.py (+ tool/push_icons/ whistle PNGs) and a workflow step "Set up push
  notifications" that writes android/app/google-services.json from the GOOGLE_SERVICES_JSON secret, adds the Google
  services Gradle plugin, POST_NOTIFICATIONS, default icon/colour/channel.
- N3 done: pubspec firebase_core ^4.0.0 + firebase_messaging ^16.0.0; lib/push.dart (initPush, 5 channels,
  requestPushPermission, syncPushTopics, background handler; kPushOn flag, build with --dart-define=PUSH=false to switch off).
- N4 done: lib/push_sync.dart (computeTopics, startPushSync, pushResync, toggleTestTopic = long press on the Notifications
  title, no visible feedback; many phones have touch vibration off, so test with /test?key=K&topic=system instead).
  Topics: t_<teamId>, a_<alert> (half_time -> a_end_of_half), system. NOT a_match_reminder.
- N5 done: lib/push_open.dart (tap on a notification opens MatchScreen; finds the match in yesterday/today/tomorrow fixtures).
- N6 decided: keep the LOCAL kick-off reminders (reminders.dart); the server reminder is not subscribed, so no doubles.
  Announcements: Firebase console, Messaging, New campaign, topic "system".
- Verified on device: test push (/test?topic=system) arrives instantly with the whistle status icon. N7 (real match alerts, tap to open) is DONE, owner confirmed 9 Dec 2026. Foreground pushes are not shown (the in-app goal banner covers goals).

## Tips feature (started 9 Dec 2026)
Owner's idea: daily football tips with a professional, practical analysis when a tip is tapped, a Won or Lost mark, and a
notification when a tip involves a team the person follows. NO ODDS are shown or used anywhere (owner agreed). The tips are
made from real numbers only (last 5 results and last meetings), never "sure" or paid tips.

### Decisions the owner made
- Name: the button is "Tips" and the setting is "Tips alert" (not Picks).
- Bottom bar order: Scores, Tables, Tips, Highlights, Favorites. Tips is the middle button, INSIDE the bar on the same row as
  the other buttons (NOT raised above them, NOT exactly like TikTok). Option C: a round button, teal fill #1BB3A6, gold ring
  #C89A3A (2px), navy #0D2D42 target icon (ti target arrow, use Icons.gps_fixed or similar), label "Tips" on the same line as
  the other labels. Settings stays in the top bar of Scores.
- Tips screen: title "Tips", a Safe / Bold segmented control (Safe first), a record card for the chosen tab (last 30 days:
  won and lost counts, big number), then "Today" and "Yesterday" groups of cards. Each card: league and kick-off time (or
  "Full time"), two rows with a small round team crest and name (and the score once finished), a divider, then the tip label
  with strength ("Strong" or "Good") on the left and a status pill on the right: grey "Pending" (clock icon), green "Won"
  (check), red "Lost" (x), grey "Void". Bold tab shows a small amber note: "Bold tips pay more but lose more often."
- Tap a card: analysis screen. Top box shows the tip label and "Passed N of M checks" and the status (when finished a green
  or red banner with the final score and goals). Then "Why we picked it": one row per check with a check icon (ok) or a grey
  minus icon (not ok), a bold title and a grey sentence. Then "Goals in the last 5 matches" for both teams (the `goals` lists).
  Footer on EVERY Tips screen: "Analysis from past results, not a promise. 18+ only." (add "Play responsibly" on the analysis page).
- Safe tips: Over 1.5, Under 3.5, Double chance. Bold tips: Over 2.5, Both teams to score. Over 0.5 and Under 5.5 were rejected
  (every match passes them). Safe and Bold keep SEPARATE records so a bad bold week does not spoil the safe record.
- A tip is checked and marked by the Worker from the final score. Nobody can edit it, including the owner.
- Tips alert push: one push per tip, to people who follow either team AND have Tips alert on.
- Design style: native to the app (same cards, small team circles, status pills, tabular numbers, quiet colours; colour only
  carries meaning: green won, red lost, grey waiting, amber warning). Mockups were drawn in chat; they are described above.

### DONE: Worker (steps 1 and 2), all in notify-worker/
- tips.js: the engine. analyse(match, summary) reads form from summary.boxscore.form (or summary.form) and meetings from
  summary.headToHeadGames, the same ESPN fields the app already reads in lib/match_detail.dart. It needs 5 results for both
  teams. Per market there are 3 checks: team one, team two (BOTH must pass, else no tip) and the meetings check (needs 3 or
  more meetings; it only makes the tip "strong"). strong = all 3 pass, good = the 2 team checks pass. Thresholds: goal
  markets need 4 of the last 5 hits per team and 75 percent of the meetings; Both teams to score needs each team to have
  scored in 4 of 5 and both scored in 60 percent of meetings; Double chance (home) needs the home side unbeaten in 4 of 5
  and the away side winning at most 1 of 5 (away version needs 5 of 5 unbeaten). One best tip per match.
- chooseDaily: at most 3 Safe and 2 Bold per day, strongest first.
- tipsTick: runs from the 5 minute timer (cron "*/5 * * * *", event.cron is checked in worker.js). A tips day starts at
  07:00 UTC. It reads up to 20 match summaries per pass (free plan limit is 50 outside calls), publishes ONCE per day when all
  matches are read or 45 minutes after the day's first pass, and only for matches that kick off at least 30 minutes later.
  Tips are inserted with INSERT OR IGNORE and never changed, only settled (won, lost, void for postponed or cancelled, or
  void after 48 hours). After publishing it sends the Tips alert push (tipAlert: condition
  "('t_<home>' in topics || 't_<away>' in topics) && 'a_tips' in topics", title "New tip: Home v Away", body "<label>. Tap to
  see why.", Android channel tips_v2, data type "tips" and matchId = the tip id = the ESPN match id).
- D1 tables in schema.sql: tips, tip_scan, tip_days. Deploy notify workflow runs both test files first.
- Public address (no key): GET https://9etscore-notify.godstimesampsonsunju.workers.dev/tips . JSON shape:
  { generated, today:{day, published}, record:{safe:{won,lost}, bold:{won,lost}},
    tips:[{ id, kick (ms), day, league, leagueName, home:{id,name,logo}, away:{id,name,logo}, market, tier ("safe"|"bold"),
            label, strength ("strong"|"good"), passed, total, status ("pending"|"won"|"lost"|"void"),
            score:{h,a} or null, reasons:[{ok,title,text}] or null (only for the last 2 days), goals:{home:[..],away:[..]} or null }] }
  Newest kick-off first, last 30 days. Cached for 60 seconds. When today.published is false the tips are not made yet
  (show "Tips come in the morning"); when it is true and there are none for today show "No strong tip today".
- Key protected test address: .../tips/run?key=KEY&dry=1 shows what would be saved, nothing written. dry=0 runs a real pass.

### DONE (written, waits for the first build): step 3, the app (owner works only from his phone, deliver ONE zip with only the changed files)
- lib/tips.dart: models and a loader for GET notifyBase + "/tips" (notifyBase is in lib/config.dart). Use the existing disk
  cache (lib/disk_cache.dart) so the screen opens instantly, refresh on open and on pull down.
- lib/screens/tips_screen.dart (list, tabs, record card) and the analysis screen (can be a second class in the same file).
- lib/main.dart: add the Tips page and the middle bar item (5 slots, middle one custom as described above; keep the status bar
  rules from "Rules from the owner"). The nav bar is a NavigationBar with NavigationDestination items near line 298.
- lib/settings.dart + lib/screens/settings_screen.dart: a setting "tipsEnabled" (default on) that hides the Tips tab.
- lib/push.dart: add the channel tips_v2 to _channels, and the alert type "tips" so the topic a_tips is subscribed when Tips
  alert is on (alertTopic(alert) gives "a_<alert>", team topics are "t_<teamId>"). lib/push_sync.dart handles subscriptions.
  lib/screens/notifications_screen.dart: add the "Tips alert" switch next to the other alert switches.
- lib/push_open.dart: a tapped push with data type "tips" must open the Tips tab (and the analysis for matchId if easy), not the match.
- Add a simple test only if easy (CI runs flutter test and it is fatal). Flutter is NOT installed in the Claude workspace, so
  nothing is compiled there; the owner's GitHub build is the first compile, he sends the red text if it fails.
- Open question for the owner: should the record card show a percent (77 percent) or only counts (17 won, 5 lost)? Default to
  counts plus a small percent only if he says so.

### NEXT after that: step 4
- Update website/privacy.html (and terms if needed): the app now reads public tips from the server and has a Tips alert; no new
  personal data. Mention the 18+ line and that tips are not betting advice or a promise. Redeploy with the Deploy website workflow.
- A switch to turn the whole Tips tab off from the server (for example a Worker variable TIPS_ENABLED=0 that makes /tips
  return enabled:false, and the app hides the tab) in case Google Play objects.
- Owner has NOT yet checked whether Google Play and AdMob allow a tips app. Google's gambling policy is strict near betting.
  Never add odds, bookmaker names or betting links. Ask him to read the "Real money gambling" policy in Play Console help or
  ask Play support before publishing, and mention AdMob limits ads on gambling related content.

### Tips upgrades 1, 2 and 3 (9 Dec 2026, written, not compiled, Worker part tested with node)
- Live tip tracking (app only). lib/tips.dart: liveTipFor(market, match) turns the live score and minute into On track, In danger,
  Already lost or Full time with a plain note ("1 goal so far. Needs 1 more goal"). "In danger" means less time left than about 20
  minutes for each goal still needed (both teams to score: 22). It is a guide, never a promise. TipLiveStore (tipLive) polls
  api.fixturesByDate every 30 s for pending tips from 10 minutes before kick-off to 4 hours after, started and stopped by TipsScreen.
  Tip rows show the live minute, score, pill and note; the analysis page shows a Live now banner. When a match is over but the tip is
  not marked yet, it reloads /tips about once a minute.
- Track record page: tap the "30 days" pill on the Tips screen. TipRecordScreen (in lib/screens/tips_screen.dart) has Safe and Bold,
  win percent (counts only won and lost, void is left out), won, lost, current win streak, a dot for each of the last 20 tips, and every
  finished tip with "Locked before kick-off" and the time. Needs the new `locked` field from /tips (the old saved copy has none and then
  the time is simply left out). tipStats() in lib/tips.dart does the counting.
- Result and morning alerts (Worker): tipResultAlert and tipsReadyAlert in notify-worker/tips.js. Morning push goes to topic a_tips
  (everyone with Tips alert on), so a follower of a tipped team gets it AND the per-tip push. If that feels like too much, drop the morning one.
  buildMessage in worker.js now accepts an optional `tag`. No emoji and no dashes in any push text (owner rule).
- Owner must redeploy the Worker (Deploy notify) AND build the app. The Worker is backward compatible with the old app.

### Tips step 4 (9 Dec 2026, written)
- Wording check: the only betting-like text was "Bold tips pay more but lose more often." Now "Bold tips are riskier and lose more often."
  No odds, bookmaker names, stakes or betting links anywhere in lib/, website/ or the push texts. Terms still say not to rely on the app for betting decisions (kept on purpose).
- website/privacy.html: new Tips section (reads tips from our Cloudflare service, IP like any server, not betting advice, no odds, 18+), Tips alert in Notifications and Permissions. website/terms.html: new Tips section. website/index.html: FAQ "What are Tips?". Dates are 9 December 2026. Redeploy with Deploy website.
- Off switch: notify-worker/worker.js tipsEnabled(), table tips_switch (schema.sql), /tips/switch?key=KEY&on=0 or 1. The app already hides the tab when /tips says enabled:false.
- Still open for the owner: read Google Play's "Real money gambling" policy (or ask Play support) before publishing. Note AdMob may limit ads near gambling content; the Tip analysis page has a banner ad. If unsure, remove that banner first.

### Tips: share, tip of the day, match analysis (9 Dec 2026, written, not compiled)
- Share a tip: share icon at the top right of the Tip analysis page. lib/widgets/tip_share_card.dart (teams, tip, Safe or Bold, Strong or Good,
  lock time or the result with the final score, "not a promise, 18+"). No odds, no money. Settled tips are shared honestly (Won or Lost).
- Tip of the day: tipOfDay() in lib/tips.dart. Strongest SAFE tip of today (Strong first, then more checks passed, then earlier kick-off),
  only when there are at least 2 Safe tips today. A star and label at the top of Today on the Safe tab, no ring or box (owner asked; _FeaturedTip in tips_screen.dart).
  Picked from the whole day, so it does not change after matches start. Bold has none.
- Match analysis: 3 dots menu on the match page, after Share. lib/match_insight.dart reads the Form data the match page already loads
  (last 5 of each team and last meetings) and writes plain lines: goals look likely or few, both teams scoring common or less common,
  who is in better form, earlier meetings. It never names a winner or a score. lib/screens/match_analysis_screen.dart shows it with the
  W D L dots and a warning box (guide not a promise, never risk money you cannot afford to lose, 18+). The menu item follows the Tips
  off switch (tipsStore.enabled), so turning Tips off also hides it. It needs the Form data, so a match without it shows a short message.

- Calendar on the Tips screen: a calendar button at the right end of the Safe and Bold row (_DayButton, _pickDay in tips_screen.dart).
  The list now shows ONE day: today by default, or a past day picked with the calendar (only the last 30 days, only days that have tips are
  selectable). When a past day is picked the button shows that date in teal; pick today to go back.
  Update: the calendar now looks and works exactly like the Scores one: plain icon (no border) and the same bottom sheet (showDateSheet in
  lib/widgets/date_sheet.dart, which got an optional `enabled` day filter; Scores is unchanged), with "Back to today". Older days no longer sit under Today
  in the list (the Track record page still lists every finished tip). tipDayText() in lib/tips.dart writes the yyyy-mm-dd day text.

### Meetings check result (9 Dec 2026)
- /tips/run?key=KEY&dry=1&debug=1 on a real day: 5 of 6 matches gave 5 earlier meetings (through the seasonseries fallback, headToHeadGames is
  never sent by ESPN, so headToHead shows false), 1 match gave 1. So the data source is fine, and "Strong" does happen (two 3 of 3 tips in the preview).
  A tip is Good, not Strong, when the meetings check fails its 75 percent rule (for example Over 1.5 needs 4 of 5 meetings with 2 or more goals). That is the rule working.
- The app only read headToHeadGames, so the Form tab "Last meetings" card and the Match analysis "Earlier meetings" line were empty. Fixed:
  MatchDetail._seasonMeetings in lib/match_detail.dart reads seasonseries the same way as the Worker (test in test/match_detail_test.dart).
  Written from the Worker's reading of the sample, not yet seen against a live app run: if "Earlier meetings" still does not show, send a screenshot.

### Still unverified (important)
- FIRST REAL RESULT (9 Dec 2026): every count was 0 because real ESPN soccer summaries keep the last 5 results in the top level
  field `lastFiveGames` (fields seen: boxscore, format, gameInfo, lastFiveGames, leaders, broadcasts, pickcenter, hasOdds, rosters,
  news, header, seasonseries, meta, standings). `headToHeadGames` was NOT present for those matches, so meetings are often 0 and tips
  will then be "good" with 2 checks (never "strong"). Fixed: formGames now also reads lastFiveGames. The event shape inside it is
  assumed to match the old form shape (gameResult, atVs, homeTeamScore, awayTeamScore, score). VERIFY with
  .../tips/run?key=KEY&dry=1&debug=1 (it now shows formEntryKeys, sampleFormGame and seasonSeries for the first match) and look
  at homeGames and awayGames: they must be 5. If meetings stay 0 everywhere, consider building them from the team schedule feed
  or from seasonseries, or drop the meetings check from the wording ("Passed 2 of 2").
- 9 Dec 2026: after the lastFiveGames fix the dry run came back empty (scanned 0) because the real 5 minute timer had already run with the
  old code and saved today as published with no tips. Added .../tips/reset?key=KEY (only works when today has no tips) and made dry runs
  always scan fresh (ignoring the published flag). Next: owner deploys, opens /tips/reset, then /tips/run?key=KEY&dry=1&debug=1, and /tips later.
- The Worker was tested only with made up ESPN data (no internet in the Claude workspace). The owner was asked to open
  .../tips/run?key=KEY (dry run) after deploying and send the result. If preview is empty it may be that no match passed, or
  that ESPN's summary names fields differently (check boxscore.form, form and headToHeadGames on one real summary).
- The Worker now uses TWO timers ("* * * * *" and "*/5 * * * *"). Cloudflare's free plan allows only a few per account; if the
  deploy complains about timers, tell the owner.
- A finished match is settled with the final score shown by ESPN, which may include extra time in cup games.
- If a Tips alert push fails to send it is not retried (better one missed alert than a double alert).

### Tips engine v2: all markets, goal estimate (11 Dec 2026, Worker tested with node, Dart not compiled)
- Why: tips only ever used Over 1.5, Under 3.5, Over 2.5, BTTS and Home/Away or draw. When one side was clearly better there was no "X to win",
  and goal tips were picked from "4 of the last 5" counts alone (5 games is a small sample).
- notify-worker/tips.js now gives every match a goal estimate (estimate()): each team's last 5 are pulled toward the average team (SHRINK = 8),
  attack is set against the other side's defence, last meetings nudge it. scoreGrid() turns it into the chance of every final score, and the
  chance of each market is the sum of the scores where it wins. A tip needs the form checks (both teams, as before) AND a high enough chance.
- Markets (id, label): home_win "X to win", away_win "X to win", dc_home "X or draw", dc_away "X or draw", dc_12 "Either team to win",
  over15, under35, over25, under25, btts "Both teams to score", btts_no "Both teams to score: No". Old ids are unchanged, so saved tips still work.
- Tier is per match, not per market: MARKETS has `safe` and `bold` minimum chances. A win tip is Safe only when one side is clearly stronger
  (70 percent), Bold from 55 percent. Over 2.5, Under 2.5 and BTTS are Bold only (60 percent). Change the numbers in MARKETS to be stricter or looser.
- One tip per match (the tips table key is the match id). A Safe market beats a Bold one, then the market with the biggest chance compared with an
  average match (p / base) wins. That is why a clearly stronger side now gives "X to win" and a goals-heavy match with no clear side gives Over or BTTS.
- Daily choice still 3 Safe + 2 Bold, "Strong" first, then how far the chance is past that market's own bar (so markets compare fairly).
- Checks: every tip now has one extra check "The numbers agree" with the goal estimate (so "Passed 4 of 4" instead of 3 of 3). "Strong" needs the
  meetings check AND a chance 3 points above the bar. No percent or odds are shown to users; the percent only shows in the owner dry run (`chance`,
  and `chances`, `expectedGoals`, `picked` in debug=1).
- App: liveTipFor in lib/tips.dart knows the 5 new markets (an old app build just shows no live pill for them). No other app change needed.
- Backtest on SIMULATED matches (no real data offline): stated chances matched real hit rates with SHRINK 8 to 9; Safe tips hit about 83 percent vs
  about 80 percent for the old engine, with a mix of wins, double chance, either-team-win, goals and BTTS. Real leagues differ, so watch the track record
  for a week and tell me which tier or market is off, then tune `safe` / `bold` in MARKETS.
- 11 Dec 2026 (later): "Either team to win" (dc_12, the no-draw tip) is now used more: Safe bar 80 to 77 percent and its ranking base 74 to 68 percent
  so it is not always beaten by other markets. Simulated: about 9 percent of Safe tips, about 80 percent hit; the whole Safe tier stays about 83 percent.

### Quick settings tile (13 Dec 2026, not built yet)
- A "9etScore" button for the pull-down quick settings panel. One tap opens the app.
- tool/setup_tile.py (run by the build workflow, like the widget) writes GetScoreTileService.kt and registers the service in AndroidManifest.xml.
- The person must add it once: pull the panel down, tap the pencil (edit), drag "9etScore" into the panel. Android does not let an app add it by itself on old phones.
- The tile icon is the app's whistle drawn as a plain one-colour vector (tool/android_tile/res/drawable/ic_getscore_tile.xml), so the phone shows it like its own icons, with no card behind it. The tile sets its state ACTIVE in onTileAdded/onStartListening (a never-set tile is shown dimmed and cannot be tapped).
- 13 Dec: on the owner's phone the tile went dim after the app was swiped out of recents (the phone blocks background start). Added ACTIVE_TILE meta-data so the tile keeps its last (tappable) look. UNTESTED. If it still dims, the phone's Auto-start / Battery Unrestricted setting for the app must be allowed.
- 13 Dec: Settings has a new row 'Keep 9etScore working' (lib/screens/settings_screen.dart): a sheet that tells the person to allow Battery Unrestricted, Auto-start and lock the app in recents, with a button that opens the phone's Settings page of the app (lib/app_settings_link.dart, new method openAppSettings in MainActivity via tool/setup_ad_guard.py). It does not request the battery-optimisation permission on purpose (Google Play restricts it). Dart not compiled here.
