# 9etScore relay

A tiny Cloudflare Worker. The app asks it for ESPN football data first, so scores
still load when a phone cannot reach ESPN's own address. If the relay does not
answer, the app goes to ESPN directly.

## Put it online (GitHub only, no computer needed)
1. In the repo go to Settings, Secrets and variables, Actions, and add two secrets:
   - `CF_API_TOKEN`: a Cloudflare API token with the permission "Workers Scripts: Edit".
   - `CF_ACCOUNT_ID`: your Cloudflare account id.
2. Go to Actions, choose "Deploy relay", press "Run workflow".
3. Open this in your phone browser. It should show data, not an error:
   `https://9etscore-relay.<your-workers-subdomain>.workers.dev/site/apis/site/v2/sports/soccer/all/scoreboard?dates=20261205`
4. If your workers.dev name is not `godstimesunju`, change `relayBase` in `lib/config.dart`.

## What it serves
- `/site/...` goes to site.api.espn.com
- `/core/...` goes to sports.core.api.espn.com
Nothing else is forwarded. Scoreboards and match details are kept for 20 seconds,
tables for 10 minutes, competition names for a day.
