"""Writes lib/league_ids.dart: ESPN league number -> code and name.

A match that has not started may only give its competition as a number (776),
and ESPN cannot look a league up by number. So the build reads every league
once and bakes the table into the app. If ESPN does not answer, the file in
the repo is kept and the build goes on.
"""
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

BASE = os.environ.get('LEAGUES_URL',
                      'https://sports.core.api.espn.com/v2/sports/soccer/leagues')
OUT = 'lib/league_ids.dart'
MIN_LEAGUES = 50


def get(url):
    url = url.replace('http://', 'https://') if 'espn' in url else url
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.load(r)
        except Exception:
            if attempt == 2:
                raise


def league(ref):
    try:
        j = get(ref)
        number, slug = str(j.get('id', '')), str(j.get('slug', ''))
        name = str(j.get('name') or j.get('shortName') or '')
        return (number, slug, name) if number.isdigit() and slug and name else None
    except Exception:
        return None


def text(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


def main():
    refs, page, pages = [], 1, 1
    while page <= pages:
        j = get(f'{BASE}?limit=500&page={page}')
        pages = j.get('pageCount', 1)
        refs += [i['$ref'] for i in j.get('items', []) if '$ref' in i]
        page += 1
    with ThreadPoolExecutor(8) as pool:
        found = sorted(filter(None, pool.map(league, refs)), key=lambda x: int(x[0]))
    if len(found) < MIN_LEAGUES:
        print(f'::warning::Only {len(found)} leagues read. Keeping the old {OUT}.')
        return
    lines = ['// Written by tool/league_ids.py during the APK build. Do not edit.', '',
             '/// ESPN league number -> league code.',
             'const Map<String, String> espnLeagueSlugs = {']
    lines += [f'  {text(n)}: {text(s)},' for n, s, _ in found]
    lines += ['};', '', '/// League code -> ESPN name.',
              'const Map<String, String> espnLeagueNames = {']
    lines += [f'  {text(s)}: {text(name)},' for s, name in sorted({s: nm for _, s, nm in found}.items())]
    lines += ['};', '']
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines))
    print(f'Wrote {len(found)} leagues to {OUT}. 776 = {dict((n, s) for n, s, _ in found).get("776")}')


if __name__ == '__main__':
    try:
        main()
    except Exception as e:
        print(f'::warning::League list not read ({e}). Keeping the old {OUT}.')
    sys.exit(0)
