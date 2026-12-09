import 'package:flutter/material.dart';

import '../theme.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekHeads = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Opens the date picker as a bottom sheet. Returns the chosen day, or null
/// if the sheet was closed without choosing. Days outside [first]..[last]
/// are greyed out and cannot be picked. [enabled] can grey out more days
/// inside that range (Tips uses it for days that have no tips).
Future<DateTime?> showDateSheet(
  BuildContext context, {
  required DateTime selected,
  required DateTime today,
  required DateTime first,
  required DateTime last,
  bool Function(DateTime day)? enabled,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: C.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _DateSheet(
      selected: _dateOnly(selected),
      today: _dateOnly(today),
      first: _dateOnly(first),
      last: _dateOnly(last),
      enabled: enabled,
    ),
  );
}

class _DateSheet extends StatefulWidget {
  final DateTime selected;
  final DateTime today;
  final DateTime first;
  final DateTime last;
  final bool Function(DateTime day)? enabled;
  const _DateSheet({
    required this.selected,
    required this.today,
    required this.first,
    required this.last,
    this.enabled,
  });

  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late DateTime _month; // first day of the month on show

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.selected.year, widget.selected.month);
  }

  bool get _canGoBack =>
      _month.isAfter(DateTime(widget.first.year, widget.first.month));
  bool get _canGoForward =>
      _month.isBefore(DateTime(widget.last.year, widget.last.month));

  void _shift(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  bool _allowed(DateTime d) =>
      !d.isBefore(widget.first) &&
      !d.isAfter(widget.last) &&
      (widget.enabled?.call(d) ?? true);

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = _month.weekday - 1; // blanks before the 1st (Monday first)
    final cells = <DateTime?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= daysInMonth; d++) DateTime(_month.year, _month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final rows = cells.length ~/ 7;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: C.switchOff,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text('Select date',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: C.ink)),
                ),
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: _canGoBack ? () => _shift(-1) : null,
                  icon: Icon(Icons.chevron_left,
                      color: _canGoBack ? C.ink : C.switchOff),
                ),
                Text('${_monthNames[_month.month - 1]} ${_month.year}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: C.muted)),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: _canGoForward ? () => _shift(1) : null,
                  icon: Icon(Icons.chevron_right,
                      color: _canGoForward ? C.ink : C.switchOff),
                ),
              ],
            ),
            Row(
              children: [
                for (final w in _weekHeads)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(w,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: C.muted)),
                    ),
                  ),
              ],
            ),
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var c = 0; c < 7; c++) _cell(cells[r * 7 + c]),
                ],
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(widget.today),
                style: OutlinedButton.styleFrom(
                  foregroundColor: C.ink,
                  side: BorderSide(color: C.border),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Back to today',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(DateTime? d) {
    if (d == null) return const Expanded(child: SizedBox(height: 46));
    final ok = _allowed(d);
    final isSel = d == widget.selected;
    final isToday = d == widget.today;
    return Expanded(
      child: SizedBox(
        height: 46,
        child: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: ok ? () => Navigator.of(context).pop(d) : null,
            child: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSel ? C.primary : Colors.transparent,
                border: isToday && !isSel
                    ? Border.all(color: C.primary, width: 1.5)
                    : null,
              ),
              child: Text('${d.day}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                    color: !ok
                        ? C.switchOff
                        : isSel
                            ? C.onPrimary
                            : isToday
                                ? C.primary
                                : C.ink,
                  )),
            ),
          ),
        ),
      ),
    );
  }
}
