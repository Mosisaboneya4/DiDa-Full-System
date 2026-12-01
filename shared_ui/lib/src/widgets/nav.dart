import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

class DidaNavItem {
  const DidaNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

class DidaBottomNav extends StatelessWidget {
  const DidaBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.onCenterTap,
    this.centerIcon = DidaIcons.plus,
    this.centerLabel = 'Pay',
  });

  final List<DidaNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCenterTap;
  final IconData centerIcon;
  final String centerLabel;

  bool get _hasCenter => onCenterTap != null;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final split = _hasCenter ? (items.length / 2).ceil() : items.length;

    for (var i = 0; i < items.length; i++) {
      if (_hasCenter && i == split) {
        children.add(_centerButton(context));
      }
      children.add(_navItem(context, i));
    }
    if (_hasCenter && split >= items.length) {
      children.add(_centerButton(context));
    }

    return Container(
      decoration: const BoxDecoration(
        color: DidaColors.surface,
        border: Border(top: BorderSide(color: DidaColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(height: 78, child: Row(children: children)),
      ),
    );
  }

  Widget _navItem(BuildContext context, int index) {
    final item = items[index];
    final selected = index == selectedIndex;
    final color = selected ? DidaColors.accent : DidaColors.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: () => onSelected(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(item.icon, size: 23, color: color),
            const SizedBox(height: 4),
            Text(
              item.label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _centerButton(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onCenterTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: const Offset(0, -10),
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: DidaColors.accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: DidaColors.accent.withValues(alpha: 0.26),
                      blurRadius: 22,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(centerIcon, size: 26, color: DidaColors.onAccent),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Text(
                centerLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: DidaColors.accent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
