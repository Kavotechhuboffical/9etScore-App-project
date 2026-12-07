import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Height of the glass bar itself.
const double kGlassBarHeight = 64;

/// Space the bar takes at the bottom of the screen (bar + the gap under it,
/// without the phone's own gesture inset). Scrolling lists add this as bottom
/// padding so the last row can be scrolled clear of the bar.
const double kGlassBarClearance = kGlassBarHeight + 8 + 16;

/// Bottom space to leave under a scrolling list: the bar plus the phone's inset.
double glassClearance(BuildContext context) =>
    kGlassBarClearance + MediaQuery.of(context).padding.bottom;

class GlassNavItem {
  const GlassNavItem(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating, rounded "glass" bottom bar (same look as the Kavopay app):
/// blurred translucent capsule with a thin border, icon + label per tab, and
/// the active tab in the brand teal. Content scrolls underneath it.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<GlassNavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = C.dark;
    final inset = MediaQuery.of(context).padding.bottom;
    final fill = dark
        ? const Color(0xFF0B2440).withValues(alpha: 0.58)
        : Colors.white.withValues(alpha: 0.70);
    final edge = dark
        ? Colors.white.withValues(alpha: 0.12)
        : C.ink.withValues(alpha: 0.10);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + inset),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            height: kGlassBarHeight,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: edge, width: 1),
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _Tab(
                      item: items[i],
                      selected: i == index,
                      onTap: () {
                        if (i != index) {
                          HapticFeedback.selectionClick();
                          onChanged(i);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});

  final GlassNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? C.primary : C.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        splashColor: C.primary.withValues(alpha: 0.10),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: Icon(selected ? item.selectedIcon : item.icon,
                  size: 24, color: color),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
              child: Text(item.label, maxLines: 1),
            ),
          ],
        ),
      ),
    );
  }
}
