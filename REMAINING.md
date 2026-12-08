# 9etScore - progress and remaining work

Hand this file to Claude in a new chat together with this zip and say
"continue from REMAINING.md, one step at a time".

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
- Latest zip delivered (update_8dec.zip, items 43 to 46 below): the full-screen "No ads" page (button now "Watch ad"),
  the 9etScore website (website/ + deploy-website.yml) and this file. The owner may or may not have uploaded it yet.

Work order, ONE step per "next":
1. Website (item 46): owner uploads website/ and .github/workflows/deploy-website.yml, then runs Actions, Deploy website.
   If it fails, read the red text (usually the Cloudflare token needs the permission "Cloudflare Pages: Edit", or the
   project name 9etscore is taken: change it in the workflow, two places). Then give him the two links
   (https://9etscore.pages.dev/privacy and /terms) for the Play Console. Confirm the WhatsApp number and email on the
   site (copied from Grabit) are the ones he wants.
2. Ad page (item 45): he tests the new full-screen page (Settings, Remove ads) and sends a screenshot; adjust. The
   "Terms of Use and Privacy Policy" words in its footer are plain text on purpose (rule 16: nothing may open the browser).
   Later, once the site is live, an in-app WebView page could open them (same idea as lib/screens/highlight_player_screen.dart).
3. N7: tell him what real match notifications looked like (goal, half time, full time, tap opens the match). Open
   decisions: (a) he has NOT answered whether goals should change to the clearer form (title "GOAL! Sevilla 2-1 Malaga",
   text "Gabriel Suazo 30' (assist Juan Iglesias)"); (b) crest picture: one crest (done) vs both crests joined like his
   Apex Football sample (probably too heavy for the free Cloudflare plan, offered, not chosen). Wording lives in
   notify-worker/worker.js; deploy with Actions, Deploy notify (manual).
4. LATER, when he has a Google Play account: the one-time "Remove ads" purchase (P6). Needs the app registered in Play
   Console and an in-app product; not testable before that. Until then the 30 minute rewarded ad is the ad-free route.
5. Nothing else is open on the Premium list (theme screen with Light/Dark/Device cards and the rewarded ad already exist).

## Rules from the owner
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
- Verified on device: test push (/test?topic=system) arrives instantly with the whistle status icon. Tap-to-open and real
  match alerts still to be seen (N7). Foreground pushes are not shown (the in-app goal banner covers goals).
