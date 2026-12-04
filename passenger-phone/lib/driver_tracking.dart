import 'dart:async';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'l10n.dart';

/// Age after which a driver's last position update is flagged in the detail
/// card. Online drivers stay visible regardless of this value: only the
/// backend's online flag controls whether they are listed at all.
const Duration kDriverStaleAfter = Duration(seconds: 45);

/// How often the passenger app refreshes the online-driver list.
const Duration kDriverPollInterval = Duration(seconds: 8);

/// Blue used for the passenger's own position marker, distinct from the
/// accent-coloured bus markers.
const Color kMyLocationColor = Color(0xFF4C8DFF);

/// Marker/camera animation duration for smooth movement between updates.
const Duration kDriverMarkerAnimation = Duration(milliseconds: 450);

/// Default map center (Addis Ababa) and zoom used before driver data arrives.
final LatLng kDefaultMapCenter = LatLng(9.005, 38.74);
const double kDefaultMapZoom = 13.0;

/// Single map tile endpoint. Swap this constant to change tile providers
/// (MapTiler, Stadia, etc.) without touching the map UI.
const String kTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Best-effort current passenger position used by the distance labels and the
/// "my location" marker. Permission is only requested when [requestPermission]
/// is true and Android still allows the prompt.
Future<Position?> getPassengerPosition({bool requestPermission = false}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (_) {
      return await Geolocator.getLastKnownPosition();
    }
  } catch (_) {
    return null;
  }
}

/// Formats a distance in metres for the driver list and detail card.
String formatDistance(double meters) {
  if (!meters.isFinite || meters < 0) return '';
  if (meters < 1000) {
    final value = meters < 10
        ? meters.toStringAsFixed(1)
        : meters.round().toString();
    return tr('distanceMeters', {'distance': value});
  }
  final kilometres = meters / 1000;
  final value = kilometres >= 10
      ? kilometres.round().toString()
      : kilometres.toStringAsFixed(1);
  return tr('distanceKilometers', {'distance': value});
}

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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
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
  bool _driversLoaded = false;
  bool _didInitialFit = false;
  bool _didFitWithLocation = false;
  bool _userMovedMap = false;
  Position? _myPosition;
  StreamSubscription<Position>? _locationSub;
  bool _locationDenied = false;
  bool _locationServiceDisabled = false;
  bool _startingLocation = false;
  String? _error;
  LatLng _center = kDefaultMapCenter;
  double _zoom = kDefaultMapZoom;
  String? _followDriverId;

  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _followDriverId = widget.followDriverId;
    _follow = widget.followDriverId != null;
    _animController.addListener(_onAnimTick);
    _animController.addStatusListener(_onAnimStatus);
    unawaited(_startMyLocation());
    _refresh();
    _pollTimer = Timer.periodic(kDriverPollInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _locationSub?.cancel();
    _animController.removeListener(_onAnimTick);
    _animController.removeStatusListener(_onAnimStatus);
    _animController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_myPosition == null) {
      unawaited(_startMyLocation(requestPermission: false));
    }
    unawaited(_refresh());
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
        _driversLoaded = true;
        _loading = false;
        _error = null;
        final selectedId = _selected?.id;
        if (selectedId != null) {
          _selected = drivers
              .where((driver) => driver.id == selectedId)
              .firstOrNull;
        }
        if (_followDriverId != null) {
          final followed = drivers
              .where((driver) => driver.id == _followDriverId)
              .firstOrNull;
          if (followed == null) {
            _follow = false;
          } else {
            _selected = followed;
          }
        }
      });
      _syncMarkers(drivers);
      _syncFollow();
      _fitInitialView(drivers);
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

  void _fitInitialView(List<OnlineDriver> drivers) {
    if (_didInitialFit || _follow) return;
    if (_userMovedMap) {
      _didInitialFit = true;
      _didFitWithLocation = true;
      return;
    }
    final points = _mapPoints(drivers);
    if (points.isEmpty) return;
    _didInitialFit = true;
    if (_myPosition != null) _didFitWithLocation = true;
    _fitPoints(points);
  }

  void _fitWithMyLocation() {
    if (_myPosition == null ||
        _didFitWithLocation ||
        !_driversLoaded ||
        _follow ||
        _userMovedMap) {
      return;
    }
    _didFitWithLocation = true;
    _didInitialFit = true;
    _fitPoints(_mapPoints(_drivers));
  }

  List<LatLng> _mapPoints(List<OnlineDriver> drivers) {
    return <LatLng>[
      for (final driver in drivers) LatLng(driver.latitude, driver.longitude),
      if (_myPosition != null)
        LatLng(_myPosition!.latitude, _myPosition!.longitude),
    ];
  }

  void _fitPoints(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      unawaited(_moveTo(points.first, 15));
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.fromLTRB(56, 128, 56, 190),
        maxZoom: 15,
      ),
    );
  }

  Future<bool> _moveTo(LatLng center, double zoom) async {
    _center = center;
    _zoom = zoom;
    return _mapController.move(center, zoom);
  }

  Future<void> _startMyLocation({bool requestPermission = true}) async {
    if (_startingLocation) return;
    _startingLocation = true;
    _locationDenied = false;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _locationServiceDisabled = true;
          _locationDenied = true;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        if (!mounted) return;
        setState(() {
          _locationServiceDisabled = false;
          _locationDenied = true;
        });
        return;
      }

      Position? lastKnown;
      try {
        lastKnown = await Geolocator.getLastKnownPosition();
      } catch (_) {
        lastKnown = null;
      }
      if (lastKnown != null && mounted) {
        setState(() {
          _myPosition = lastKnown;
          _locationServiceDisabled = false;
          _locationDenied = false;
        });
        _fitWithMyLocation();
      }

      await _locationSub?.cancel();
      _locationSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 5,
            ),
          ).listen(
            (position) {
              if (!mounted) return;
              setState(() {
                _myPosition = position;
                _locationServiceDisabled = false;
                _locationDenied = false;
              });
              _fitWithMyLocation();
            },
            onError: (_) {
              if (!mounted) return;
              setState(() => _locationDenied = true);
            },
          );
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationDenied = true);
    } finally {
      _startingLocation = false;
    }
  }

  Future<void> _openLocationSettings() async {
    try {
      if (_locationServiceDisabled) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {
      // Settings are best effort.
    }
  }

  Future<void> _recenterOnMe() async {
    if (_myPosition == null) {
      await _startMyLocation();
    }
    final position = _myPosition;
    if (position == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('locationPermissionNeeded'))));
      return;
    }
    await _moveTo(LatLng(position.latitude, position.longitude), 15);
  }

  void _selectDriver(OnlineDriver driver) {
    setState(() => _selected = driver);
  }

  void _followDriver(OnlineDriver driver) {
    setState(() {
      _selected = driver;
      _followDriverId = driver.id;
      _follow = true;
    });
    _moveTo(LatLng(driver.latitude, driver.longitude), 14);
  }

  String _timeAgoText(OnlineDriver driver) {
    final date = driver.lastLocationUpdate;
    if (date == null) return tr('updatedUnknown');
    final seconds = DateTime.now().difference(date).abs().inSeconds;
    final value = seconds < 5
        ? tr('justNow')
        : seconds < 60
        ? '${seconds}s'
        : seconds < 3600
        ? '${seconds ~/ 60}min'
        : '${seconds ~/ 3600}hr';
    return tr('updatedAgo', {'time': value});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: _zoom,
                  onMapEvent: (event) {
                    if (event.source == MapEventSource.dragStart ||
                        event.source ==
                            MapEventSource.multiFingerGestureStart ||
                        event.source == MapEventSource.scrollWheel) {
                      _userMovedMap = true;
                      if (_follow) setState(() => _follow = false);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: kTileUrlTemplate,
                    subdomains: const <String>['a', 'b', 'c'],
                    userAgentPackageName: 'com.dida.passenger_phone',
                  ),
                  if (_myPosition != null)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: LatLng(
                            _myPosition!.latitude,
                            _myPosition!.longitude,
                          ),
                          radius: _myPosition!.accuracy
                              .clamp(12, 120)
                              .toDouble(),
                          useRadiusInMeter: true,
                          color: kMyLocationColor.withValues(alpha: 0.12),
                          borderColor: kMyLocationColor.withValues(alpha: 0.35),
                          borderStrokeWidth: 1,
                        ),
                      ],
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
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _selectDriver(driver),
                            child: _busMarker(
                              selected: _selected?.id == driver.id,
                            ),
                          ),
                        ),
                      if (_myPosition != null)
                        Marker(
                          key: const ValueKey('passenger_location'),
                          point: LatLng(
                            _myPosition!.latitude,
                            _myPosition!.longitude,
                          ),
                          width: 34,
                          height: 34,
                          child: IgnorePointer(child: _myLocationMarker()),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                    tooltip: tr('back'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: DidaColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: DidaColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            DidaIcons.mapPin,
                            size: 18,
                            color: DidaColors.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tr('liveTracking'),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          Text(
                            '${_drivers.length}',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: DidaColors.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_locationDenied && _myPosition == null)
              Positioned(
                top: MediaQuery.of(context).padding.top + 76,
                left: 16,
                right: 72,
                child: GestureDetector(
                  onTap: _openLocationSettings,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: DidaColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: DidaColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_off,
                          size: 16,
                          color: DidaColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('locationOffMap'),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tr('errorGeneric'), textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                          label: Text(tr('tryAgain')),
                        ),
                      ],
                    ),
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
                        tr('driversShowHere'),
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
              top: MediaQuery.of(context).padding.top + 76,
              right: 16,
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
        ),
      ),
    );
  }

  Widget _busMarker({bool selected = false}) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: DidaColors.accent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? DidaColors.textPrimary : DidaColors.background,
          width: selected ? 4 : 3,
        ),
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

  Widget _myLocationMarker() {
    return Container(
      decoration: BoxDecoration(
        color: kMyLocationColor,
        shape: BoxShape.circle,
        border: Border.all(color: DidaColors.textPrimary, width: 3),
        boxShadow: [
          BoxShadow(
            color: kMyLocationColor.withValues(alpha: 0.45),
            blurRadius: 12,
            spreadRadius: 2,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: DidaColors.textPrimary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  double _distanceTo(OnlineDriver driver) {
    final me = _myPosition!;
    return Geolocator.distanceBetween(
      me.latitude,
      me.longitude,
      driver.latitude,
      driver.longitude,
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
                  driver.name.isEmpty ? tr('driverLabel') : driver.name,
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
          if (_myPosition != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.near_me, size: 14, color: DidaColors.accent),
                const SizedBox(width: 6),
                Text(
                  '${formatDistance(_distanceTo(driver))} ${tr('fromYou')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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
              if (_follow && _followDriverId == driver.id)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _follow = false;
                    _followDriverId = null;
                  }),
                  icon: const Icon(Icons.navigation, size: 17),
                  label: Text(tr('stopFollow')),
                )
              else
                FilledButton.icon(
                  onPressed: () => _followDriver(driver),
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
