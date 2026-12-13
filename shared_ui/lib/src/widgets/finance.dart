import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import 'core.dart';

class CountUpText extends StatelessWidget {
  const CountUpText({
    super.key,
    required this.value,
    this.suffix = ' ETB',
    this.style,
    this.duration = const Duration(milliseconds: 750),
  });

  final double value;
  final String suffix;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, child) => Text(
        '${animated.toStringAsFixed(2)}$suffix',
        style: style ?? Theme.of(context).textTheme.displayMedium,
      ),
    );
  }
}

class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.balance,
    this.subtitle,
    this.actions = const [],
  });

  final double balance;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total balance',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: DidaColors.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUpText(
              value: balance,
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontSize: 40,
                letterSpacing: -1.2,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: DidaColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.data,
    this.height = 34,
    this.color = DidaColors.accent,
  });

  final List<double> data;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final values = data.isEmpty ? <double>[0, 0] : data;
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = math.max(maxValue - minValue, 1);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: math.max(1, values.length - 1).toDouble(),
          minY: minValue - range * 0.25,
          maxY: maxValue + range * 0.2,
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.28,
              color: color,
              barWidth: 2.4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.26),
                    color.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
          titlesData: const FlTitlesData(show: false),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          clipData: const FlClipData.all(),
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.data = const [],
    this.color = DidaColors.accent,
    this.icon,
  });

  final String label;
  final String value;
  final List<double> data;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: DidaColors.textSecondary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Sparkline(data: data, height: 26, color: color),
        ],
      ),
    );
  }
}

class TripTile extends StatelessWidget {
  const TripTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.icon = DidaIcons.bus,
    this.amountColor = DidaColors.error,
    this.onTap,
    this.badgeColor,
  });

  final String title;
  final String subtitle;
  final String amount;
  final IconData icon;
  final Color amountColor;
  final VoidCallback? onTap;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: badgeColor ?? DidaColors.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: DidaColors.border),
              ),
              child: Icon(icon, size: 20, color: DidaColors.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              amount,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: amountColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransitCard extends StatefulWidget {
  const TransitCard({
    super.key,
    required this.nickname,
    required this.uid,
    this.label = 'Standard',
    this.uidLabel = 'CARD UID',
    this.active = true,
    this.onDelete,
    this.onTap,
    this.initiallyExpanded = false,
  });

  final String nickname;
  final String uid;
  final String label;
  final String uidLabel;
  final bool active;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;
  final bool initiallyExpanded;

  @override
  State<TransitCard> createState() => _TransitCardState();
}

class _TransitCardState extends State<TransitCard> {
  late bool _expanded = widget.initiallyExpanded;

  String get _maskedUid {
    final clean = widget.uid
        .replaceAll(RegExp(r'[^0-9a-fA-F]'), '')
        .toUpperCase();
    if (clean.isEmpty) return '•• ----';
    final last = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return '•• $last';
  }

  @override
  Widget build(BuildContext context) {
    final dark = DidaColors.onAccent;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: DidaColors.gradient,
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
        child: InkWell(
          onTap: () {
            setState(() => _expanded = !_expanded);
            widget.onTap?.call();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      widget.label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: dark.withValues(alpha: 0.72),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const Spacer(),
                    if (widget.active)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: dark.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'ACTIVE',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: dark,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                        ),
                      ),
                    if (widget.onDelete != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: widget.onDelete,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: dark.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(DidaIcons.trash, size: 16, color: dark),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(DidaIcons.nfc, size: 22, color: dark),
                    const SizedBox(width: 8),
                    Text(
                      _maskedUid,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: dark,
                        fontSize: 23,
                        letterSpacing: 2.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        widget.nickname.isEmpty ? 'NFC card' : widget.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: dark.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'DiDa',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: dark,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _expanded
                      ? Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: dark.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.uidLabel,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: dark.withValues(alpha: 0.6),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                widget.uid.isEmpty
                                    ? 'No card linked'
                                    : widget.uid,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: dark,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'NICKNAME',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: dark.withValues(alpha: 0.6),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                widget.nickname.isEmpty
                                    ? 'NFC card'
                                    : widget.nickname,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: dark,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Icon(
                    _expanded ? DidaIcons.caretUp : DidaIcons.caretDown,
                    size: 18,
                    color: dark.withValues(alpha: 0.6),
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

class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final keys = <Widget>[
      for (var i = 1; i <= 9; i++) _key(context, '$i', () => onDigit('$i')),
      _key(context, '.', onDecimal),
      _key(context, '0', () => onDigit('0')),
      _key(context, '', onBackspace, icon: DidaIcons.backspace),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.75,
      children: keys,
    );
  }

  Widget _key(
    BuildContext context,
    String label,
    VoidCallback onTap, {
    IconData? icon,
  }) {
    return Material(
      color: DidaColors.surface2,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: icon != null
              ? Icon(icon, size: 22, color: DidaColors.textPrimary)
              : Text(
                  label,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }
}
