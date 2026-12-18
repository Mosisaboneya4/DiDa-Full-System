import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'format.dart';
import 'l10n.dart';

/// Lists every bus route published by the transport authority, with the
/// start/end stops, intermediate stops, and fare (UC-22).
class RoutesPage extends StatefulWidget {
  const RoutesPage({super.key, required this.token});

  final String token;

  @override
  State<RoutesPage> createState() => _RoutesPageState();
}

class _RoutesPageState extends State<RoutesPage> {
  List<dynamic> _routes = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await Api.request(
        'GET',
        '/api/passenger/routes',
        token: widget.token,
      );
      if (!mounted) return;
      setState(() {
        _routes = List<dynamic>.from(result['data'] as List? ?? const []);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: DidaColors.accent,
          backgroundColor: DidaColors.surface,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              AppTopBar(
                title: tr('busRoutes'),
                subtitle: tr('busRoutesSubtitle'),
                leading: CircleIconButton(
                  icon: DidaIcons.arrowLeft,
                  onTap: () => Navigator.of(context).pop(),
                  tooltip: tr('back'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildBody(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 60),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: DidaColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: DidaColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    DidaIcons.warning,
                    color: DidaColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: DidaColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(DidaIcons.refresh),
              label: Text(tr('tryAgain')),
            ),
          ],
        ),
      );
    }

    if (_routes.isEmpty) {
      return EmptyState(
        icon: DidaIcons.route,
        title: tr('noRoutesAvailable'),
        message: tr('noRoutesMessage'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final route in _routes) ...[
          _RouteCard(route: route),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route});

  final dynamic route;

  @override
  Widget build(BuildContext context) {
    final map = route is Map ? route : const {};
    final name = map['routeName']?.toString() ?? '';
    final start = map['startStop']?.toString() ?? '';
    final end = map['endStop']?.toString() ?? '';
    final stops = List<dynamic>.from(map['stops'] as List? ?? const []);
    final fare = map['fareAmount'];

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: DidaColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  DidaIcons.route,
                  size: 20,
                  color: DidaColors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$start → $end',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: DidaColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${moneyText(fare)} ${tr('etb')}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: DidaColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (stops.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            Text(
              tr('stops'),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: DidaColors.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              stops.map((stop) => stop.toString()).join(' • '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
