import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Plain words as tabs (no boxes), with a line that slides under the chosen
/// one. Used on Tables and on Tips.
class SlideTitles extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final double big;
  final double small;
  const SlideTitles({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.big = 26,
    this.small = 19,
  });

  static const double _gap = 28;
  static const _slide = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    TextStyle style(bool on) => DefaultTextStyle.of(context).style.merge(
        TextStyle(
            fontSize: on ? big : small,
            fontWeight: FontWeight.w800,
            color: on ? C.ink : C.muted));

    final widths = <double>[
      for (var i = 0; i < labels.length; i++)
        () {
          final painter = TextPainter(
            text: TextSpan(text: labels[i], style: style(i == index)),
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final w = painter.width.ceilToDouble() + 1;
          painter.dispose();
          return w;
        }(),
    ];
    var left = 0.0;
    for (var i = 0; i < index; i++) {
      left += widths[i] + _gap;
    }

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: _gap),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (i == index) return;
                    HapticFeedback.selectionClick();
                    onChanged(i);
                  },
                  child: AnimatedContainer(
                    duration: _slide,
                    curve: Curves.easeOut,
                    width: widths[i],
                    child: AnimatedDefaultTextStyle(
                      duration: _slide,
                      curve: Curves.easeOut,
                      style: style(i == index),
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      child: Text(labels[i]),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        AnimatedPositioned(
          duration: _slide,
          curve: Curves.easeOut,
          left: left,
          width: widths[index],
          bottom: 0,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: C.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }
}
