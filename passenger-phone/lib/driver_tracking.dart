import 'dart:async';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'l10n.dart';

/// How long a driver's location is considered fresh before it is hidden
/// from the live map.
const Duration kDriverStaleAfter = Duration(seconds: 45);

/// How often the passenger app refreshes the online-driver list.
const Duration kDriverPollInterval = Duration(seconds: 8);

/// Marker/camera animation duration for smooth movement between updates.
const Duration kDriverMarkerAnimation = Duration(milliseconds: 450);

/// Default map center (Addis Ababa) and zoom used before driver data arrives.
final LatLng kDefaultMapCenter = LatLng(9.005, 38.74);
const double kDefaultMapZoom = 13.0;

/// Single map tile endpoint. Swap this constant to change tile providers
/// (MapTiler, Stadia, etc.) without touching the map UI.
const String kTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// A driver that is currently online and reporting a live location.
class OnlineDriver {
  const OnlineDriver({
    required this.id,
    required this.name,
    required this.plate,
    required this.routeName,
    required this.fareAmount,
    required this.latitude,
    required this.longitude,
    required this.lastLocationUpdate,
  });

  factory OnlineDriver.fromJson(Map<String, dynamic> json) {
    return OnlineDriver(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      plate: json['plate']?.toString() ?? '',
      routeName: json['routeName']?.toString() ?? '',
      fareAmount: (json['fareAmount'] as num?)?.toDouble() ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      lastLocationUpdate: json['lastLocationUpdate'] == null
          ? null
          : DateTime.tryParse(json['lastLocationUpdate'].toString()),
    );
  }

  final String id;
  final String name;
  final String plate;
  final String routeName;
  final double fareAmount;
  final double latitude;
  final double longitude;
  final DateTime? lastLocationUpdate;

  bool get isStale {
    if (lastLocationUpdate == null) return true;
    return DateTime.now().difference(lastLocationUpdate!).abs() >
        kDriverStaleAfter;
  }
}

/// Data source for the passenger live-driver map. Kept separate from the map
/// UI so the polling implementation can later be swapped for WebSockets without
/// touching the map widget.
class DriverTrackingService {
  static Future<List<OnlineDriver>> fetchOnlineDrivers({
    required String token,
  }) async {
    final result = await Api.request(
      'GET',
      '/api/drivers/online',
      token: token,
    );
    final data = result['data'];
    if (data is! List) return const <OnlineDriver>[];
    return data
        .map(
          (entry) =>
              OnlineDriver.fromJson(Map<String, dynamic>.from(entry as Map)),
        )
        .where((driver) => driver.latitude != 0 && driver.longitude != 0)
        .where((driver) => !driver.isStale)
        .toList();
  }
}

/// Full-screen live driver map for the passenger app.
///
/// Shows every online driver as a bus marker, polls the backend for updates,
/// animates marker movement, supports follow mode and recenter-on-me. The data
/// layer is isolated in [DriverTrackingService] so a future WebSocket can be
/// swapped in without touching the map UI.
class DriverTrackingMap extends StatefulWidget {
  const DriverTrackingMap({
    super.key,
    required this.token,
    this.followDriverId,
  });

  final String token;
  final String? followDriverId;

  @override
  State<DriverTrackingMap> createState() => _DriverTrackingMapState();
}

class _DriverTrackingMapState extends State<DriverTrackingMap>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final AnimationController _animController = AnimationController(
    vsync: this,
    duration: kDriverMarkerAnimation,
  );
  final Map<String, OnlineDriver> _targets = <String, OnlineDriver>{};
  Map<String, LatLng> _animated = <String, LatLng>{};

  List<OnlineDriver> _drivers = const <OnlineDriver>[];
  OnlineDriver? _selected;
  bool _follow = false;
  bool _loading = true;
  String? _error;
  LatLng _center = kDefaultMapCenter;
  double _zoom = kDefaultMapZoom;
  String? _followDriverId;

  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _followDriverId = widget.followDriverId;
    _follow = widget.followDriverId != null;
    _animController.addListener(_onAnimTick);
    _animController.addStatusListener(_onAnimStatus);
    _refresh();
    _pollTimer = Timer.periodic(kDriverPollInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _animController.removeListener(_onAnimTick);
    _animController.removeStatusListener(_onAnimStatus);
    _animController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onAnimTick() {
    if (!_animController.isAnimating) return;
    final t = _animController.value;
    setState(() {
      _animated = <String, LatLng>{
        for (final entry in _targets.entries)
          entry.key: LatLng(
            (_animated[entry.key]?.latitude ?? entry.value.latitude) +
                ((entry.value.latitude -
                        (_animated[entry.key]?.latitude ??
                            entry.value.latitude)) *
                    t),
            (_animated[entry.key]?.longitude ?? entry.value.longitude) +
                ((entry.value.longitude -
                        (_animated[entry.key]?.longitude ??
                            entry.value.longitude)) *
                    t),
          ),
      };
    });
  }

  void _onAnimStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _animController
      ..stop()
      ..reset();
  }

  Future<void> _refresh() async {
    try {
      final drivers = await DriverTrackingService.fetchOnlineDrivers(
        token: widget.token,
      );
      if (!mounted) return;
      setState(() {
        _drivers = drivers;
        _loading = false;
        _error = null;
      });
      _syncMarkers(drivers);
      _syncFollow();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _syncMarkers(List<OnlineDriver> drivers) {
    _targets
      ..clear()
      ..addAll({for (final driver in drivers) driver.id: driver});

    final targetIds = _targets.keys.toSet();
    var changed = _animated.length != targetIds.length;
    _animated.forEach((key, value) {
      if (!targetIds.contains(key)) changed = true;
    });
    if (!changed) {
      for (final entry in _targets.entries) {
        final current = _animated[entry.key];
        if (current == null ||
            current.latitude != entry.value.latitude ||
            current.longitude != entry.value.longitude) {
          changed = true;
          break;
        }
      }
    }
    if (!changed) return;

    _animController
      ..stop()
      ..reset();
    _animController.forward(from: 0);
  }

  void _syncFollow() {
    if (!_follow || _followDriverId == null) return;
    final driver = _drivers
        .where((candidate) => candidate.id == _followDriverId)
        .firstOrNull;
    if (driver == null) return;
    _moveTo(LatLng(driver.latitude, driver.longitude), 14);
  }

  Future<bool> _moveTo(LatLng center, double zoom) async {
    _center = center;
    _zoom = zoom;
    return _mapController.move(center, zoom);
  }

  Future<void> _recenterOnMe() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        ),
      );
      await _moveTo(LatLng(position.latitude, position.longitude), 15);
    } catch (_) {
      // Location is best effort.
    }
  }

  void _selectDriver(OnlineDriver driver) {
    setState(() => _selected = driver);
    if (_followDriverId == null) {
      setState(() {
        _followDriverId = driver.id;
        _follow = true;
      });
      _moveTo(LatLng(driver.latitude, driver.longitude), 14);
    }
  }

  String _timeAgoText(OnlineDriver driver) {
    final date = driver.lastLocationUpdate;
    if (date == null) return tr('updatedUnknown');
    final seconds = DateTime.now().difference(date).abs().inSeconds;
    if (seconds < 5) return tr('justNow');
    if (seconds < 60) return '${seconds}s ago';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '${minutes}min ago';
    return '${minutes ~/ 60}hr ago';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: _zoom,
              onMapEvent: (event) {
                if (event is MapEventMoveEnd) {
                  setState(() => _follow = false);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: kTileUrlTemplate,
                subdomains: const <String>['a', 'b', 'c'],
              ),
              MarkerLayer(
                markers: [
                  for (final driver in _drivers)
                    Marker(
                      key: ValueKey(driver.id),
                      point:
                          _animated[driver.id] ??
                          LatLng(driver.latitude, driver.longitude),
                      width: 46,
                      height: 46,
                      child: _busMarker(),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_loading)
          const Positioned.fill(
            child: Center(
              child: CircularProgressIndicator(color: DidaColors.accent),
            ),
          ),
        if (_error != null)
          Positioned.fill(
            child: Center(
              child: AppCard(
                padding: const EdgeInsets.all(20),
                child: Text(tr('errorGeneric'), textAlign: TextAlign.center),
              ),
            ),
          ),
        if (!_loading && _error == null && _drivers.isEmpty)
          Positioned.fill(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    DidaIcons.bus,
                    size: 46,
                    color: DidaColors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('noDriversOnline'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('ridesShowHere'),
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        if (_selected != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: _driverCard(_selected!),
          ),
        Positioned(
          bottom: 18,
          right: 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FloatingActionButton.small(
                heroTag: 'driver_tracking_recenter',
                backgroundColor: DidaColors.surface2,
                foregroundColor: DidaColors.accent,
                onPressed: _recenterOnMe,
                tooltip: tr('recenterOnMe'),
                child: const Icon(Icons.my_location),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'driver_tracking_refresh',
                backgroundColor: DidaColors.surface2,
                foregroundColor: DidaColors.accent,
                onPressed: _refresh,
                tooltip: tr('refresh'),
                child: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _busMarker() {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: DidaColors.accent,
        shape: BoxShape.circle,
        border: Border.all(color: DidaColors.background, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(DidaIcons.bus, size: 24, color: DidaColors.background),
    );
  }

  Widget _driverCard(OnlineDriver driver) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: DidaColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DidaColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(DidaIcons.bus, color: DidaColors.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  driver.name.isEmpty ? tr('passenger') : driver.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              PillBadge(
                label: driver.isStale ? tr('stale') : tr('live'),
                color: driver.isStale ? DidaColors.warning : DidaColors.accent,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${tr('plate')} ${driver.plate}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (driver.routeName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              driver.routeName,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: DidaColors.textSecondary),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  _timeAgoText(driver),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: DidaColors.textSecondary,
                  ),
                ),
              ),
              if (_follow && _followDriverId == driver.id) ...[
                TextButton.icon(
                  onPressed: () => setState(() => _follow = false),
                  icon: const Icon(Icons.navigation, size: 17),
                  label: Text(tr('stopFollow')),
                ),
              ],
              FilledButton.icon(
                onPressed: () => _selectDriver(driver),
                icon: const Icon(Icons.navigation),
                label: Text(tr('follow')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
