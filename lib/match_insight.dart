import 'match_detail.dart';

/// What a team's last few matches look like.
class FormSummary {
  /// W, D or L, newest first.
  final List<String> results;
  final int wins;
  final int draws;
  final int losses;

  /// Matches with a readable score, and what those scores show.
  final int scoredGames;
  final int over15;
  final int over25;
  final int btts;
  final double avgGoals;

  const FormSummary({
    required this.results,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.scoredGames,
    required this.over15,
    required this.over25,
    required this.btts,
    required this.avgGoals,
  });

  int get games => results.length;
  int get points => wins * 3 + draws;
  double get pointsPerGame => games == 0 ? 0 : points / games;
}

/// What the earlier meetings of the two teams look like.
class MeetingSummary {
  final int games;
  final int homeWins;
  final int draws;
  final int awayWins;
  final int scoredGames;
  final double avgGoals;
  const MeetingSummary(this.games, this.homeWins, this.draws, this.awayWins,
      this.scoredGames, this.avgGoals);
}

enum InsightKind { goals, bothScore, form, meetings }

/// One plain sentence pair: a short title and a line of numbers behind it.
class InsightLine {
  final InsightKind kind;
  final String title;
  final String detail;
  const InsightLine(this.kind, this.title, this.detail);
}

class MatchInsight {
  final FormSummary home;
  final FormSummary away;
  final MeetingSummary? meetings;
  final List<InsightLine> lines;
  const MatchInsight(this.home, this.away, this.meetings, this.lines);
}

(int, int)? _goalsIn(String score) {
  final m = RegExp(r'(\d+)\s*-\s*(\d+)').firstMatch(score);
  if (m == null) return null;
  final a = int.tryParse(m.group(1) ?? '');
  final b = int.tryParse(m.group(2) ?? '');
  return a == null || b == null ? null : (a, b);
}

FormSummary summariseForm(List<FormGame> games) {
  var w = 0, d = 0, l = 0, scored = 0, o15 = 0, o25 = 0, btts = 0, sum = 0;
  for (final g in games) {
    if (g.result == 'W') w++;
    if (g.result == 'D') d++;
    if (g.result == 'L') l++;
    final s = _goalsIn(g.score);
    if (s == null) continue;
    final total = s.$1 + s.$2;
    scored++;
    sum += total;
    if (total >= 2) o15++;
    if (total >= 3) o25++;
    if (s.$1 > 0 && s.$2 > 0) btts++;
  }
  return FormSummary(
    results: [for (final g in games) g.result],
    wins: w,
    draws: d,
    losses: l,
    scoredGames: scored,
    over15: o15,
    over25: o25,
    btts: btts,
    avgGoals: scored == 0 ? 0 : sum / scored,
  );
}

MeetingSummary? summariseMeetings(List<PastMeeting> meetings) {
  if (meetings.isEmpty) return null;
  var scored = 0, sum = 0;
  for (final m in meetings) {
    if (m.homeScore == null || m.awayScore == null) continue;
    scored++;
    sum += m.homeScore! + m.awayScore!;
  }
  return MeetingSummary(
    meetings.length,
    meetings.where((m) => m.outcome == 1).length,
    meetings.where((m) => m.outcome == 0).length,
    meetings.where((m) => m.outcome == -1).length,
    scored,
    scored == 0 ? 0 : sum / scored,
  );
}

String _f(double x) => x.toStringAsFixed(1);

/// Reads the recent matches of both teams and says, in plain words, what they
/// suggest. It only describes trends: it never names a winner or a score, and
/// every line is a guide from past results, not a promise.
MatchInsight buildInsight(MatchDetail d) {
  final hn = d.match.home.name;
  final an = d.match.away.name;
  final h = summariseForm(d.homeForm);
  final a = summariseForm(d.awayForm);
  final meet = summariseMeetings(d.meetings);
  final lines = <InsightLine>[];

  final goalsOk = h.scoredGames >= 3 && a.scoredGames >= 3;
  if (goalsOk) {
    final avg = (h.avgGoals + a.avgGoals) / 2;
    final title = avg >= 3.0
        ? 'Goals look likely'
        : avg <= 2.0
            ? 'Few goals look likely'
            : 'Goals could go either way';
    lines.add(InsightLine(
      InsightKind.goals,
      title,
      '$hn games average ${_f(h.avgGoals)} goals and $an games average '
          '${_f(a.avgGoals)}. Two or more goals: ${h.over15} of '
          '${h.scoredGames} for $hn, ${a.over15} of ${a.scoredGames} for $an.',
    ));

    final rh = h.btts / h.scoredGames;
    final ra = a.btts / a.scoredGames;
    if (rh >= 0.6 && ra >= 0.6) {
      lines.add(InsightLine(
        InsightKind.bothScore,
        'Both teams scoring has been common',
        'Both teams scored in ${h.btts} of ${h.scoredGames} of $hn matches '
            'and ${a.btts} of ${a.scoredGames} of $an matches.',
      ));
    } else if (rh <= 0.4 && ra <= 0.4) {
      lines.add(InsightLine(
        InsightKind.bothScore,
        'Both teams scoring has been less common',
        'Both teams scored in only ${h.btts} of ${h.scoredGames} of $hn '
            'matches and ${a.btts} of ${a.scoredGames} of $an matches.',
      ));
    }
  }

  if (h.games >= 3 && a.games >= 3) {
    final diff = h.pointsPerGame - a.pointsPerGame;
    final title = diff >= 0.8
        ? '$hn is in better form'
        : diff <= -0.8
            ? '$an is in better form'
            : 'Form is close';
    lines.add(InsightLine(
      InsightKind.form,
      title,
      '$hn: ${h.wins} won, ${h.draws} drawn, ${h.losses} lost. '
          '$an: ${a.wins} won, ${a.draws} drawn, ${a.losses} lost.',
    ));
  }

  if (meet != null && meet.games >= 2) {
    final goals = meet.scoredGames >= 2
        ? ' Those games averaged ${_f(meet.avgGoals)} goals.'
        : '';
    lines.add(InsightLine(
      InsightKind.meetings,
      'Earlier meetings',
      'In the last ${meet.games} meetings $hn won ${meet.homeWins}, '
          '${meet.draws} ${meet.draws == 1 ? 'was' : 'were'} drawn and $an won '
          '${meet.awayWins}.$goals',
    ));
  }

  return MatchInsight(h, a, meet, lines);
}
