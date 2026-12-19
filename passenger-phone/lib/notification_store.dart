import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_settings.dart';

/// Notifications as known on this device, including work that still has to be
/// sent to the server once the connection is back.
class NotificationSnapshot {
  const NotificationSnapshot({
    required this.items,
    required this.unreadCount,
    required this.pendingRead,
    this.pendingReadIds = const [],
    required this.offline,
    this.updatedAt,
  });

  final List<dynamic> items;
  final int unreadCount;
  final bool pendingRead;
  final List<String> pendingReadIds;
  final bool offline;
  final DateTime? updatedAt;

  bool get hasCache => items.isNotEmpty || updatedAt != null;
  bool get hasQueuedReads => pendingRead || pendingReadIds.isNotEmpty;
}

/// Offline-first notification store (UC-08).
///
/// The server always stores notifications, so events created while the device
/// is offline stay queued there. This store keeps the latest inbox on the
/// device so the passenger can read it offline, delivers queued notifications
/// on the next successful sync, and replays read actions when the device
/// reconnects. Push is attempted by the server when a provider is configured;
/// without one the sync below is the delivery channel.
class NotificationStore {
  const NotificationStore._();

  static const _cachePrefix = 'notifications_cache_';
  static const _unreadPrefix = 'notifications_unread_';
  static const _pendingReadPrefix = 'notifications_pending_read_';
  static const _pendingReadIdsPrefix = 'notifications_pending_read_ids_';
  static const _updatedPrefix = 'notifications_updated_';
  static const _deviceIdKey = 'notification_device_id';
  static const _deviceStateKey = 'notification_device_state';

  static String _scope(String token) => tokenUserId(token) ?? 'session';

  static String _cacheKey(String scope) => '$_cachePrefix$scope';
  static String _unreadKey(String scope) => '$_unreadPrefix$scope';
  static String _pendingReadKey(String scope) => '$_pendingReadPrefix$scope';
  static String _pendingReadIdsKey(String scope) =>
      '$_pendingReadIdsPrefix$scope';
  static String _updatedKey(String scope) => '$_updatedPrefix$scope';

  static List<dynamic> _decodeItems(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? List<dynamic>.from(decoded) : const [];
    } catch (_) {
      return const [];
    }
  }

  static List<dynamic> _markItemsRead(List<dynamic> items) {
    return items.map((item) {
      if (item is! Map) return item;
      return Map<String, dynamic>.from(item)..['isRead'] = true;
    }).toList();
  }

  static List<dynamic> _markItemsReadIds(
    List<dynamic> items,
    Set<String> ids,
  ) {
    return items.map((item) {
      if (item is! Map) return item;
      final id = item['_id']?.toString();
      if (id == null || !ids.contains(id) || item['isRead'] == true) {
        return item;
      }
      return Map<String, dynamic>.from(item)..['isRead'] = true;
    }).toList();
  }

  static Future<NotificationSnapshot> loadCached(String token) async {
    final scope = _scope(token);
    final prefs = await SharedPreferences.getInstance();
    final items = _decodeItems(prefs.getString(_cacheKey(scope)));
    final savedUnread = prefs.getInt(_unreadKey(scope));
    final unread = savedUnread ??
        items.where((item) => item is Map && item['isRead'] != true).length;
    final updatedAtRaw = prefs.getString(_updatedKey(scope));

    return NotificationSnapshot(
      items: items,
      unreadCount: unread,
      pendingRead: prefs.getBool(_pendingReadKey(scope)) ?? false,
      pendingReadIds:
          prefs.getStringList(_pendingReadIdsKey(scope)) ?? const [],
      offline: false,
      updatedAt: updatedAtRaw == null ? null : DateTime.tryParse(updatedAtRaw),
    );
  }

  static Future<void> _save(
    SharedPreferences prefs,
    String scope,
    List<dynamic> items,
    int unread,
    bool pendingRead,
    List<String> pendingReadIds,
  ) async {
    await prefs.setString(_cacheKey(scope), jsonEncode(items));
    await prefs.setInt(_unreadKey(scope), unread);
    await prefs.setBool(_pendingReadKey(scope), pendingRead);
    await prefs.setStringList(_pendingReadIdsKey(scope), pendingReadIds);
    await prefs.setString(
      _updatedKey(scope),
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  static Future<void> _ackDelivered(String token, List<String> ids) async {
    try {
      await Api.request(
        'PUT',
        '/api/passenger/notifications/delivered',
        token: token,
        body: {'ids': ids},
      );
    } catch (_) {
      // The notifications stay queued on the server until the next sync.
    }
  }

  static String _platformName() {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'unknown';
  }

  // Registers the install id (or updates its notification preference) so the
  // server can address this device. Retried automatically on every sync.
  static Future<void> _ensureDevice(
    String token,
    SharedPreferences prefs,
  ) async {
    var deviceId = prefs.getString(_deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      final random = Random.secure();
      deviceId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await prefs.setString(_deviceIdKey, deviceId);
    }

    final enabled = appSettings.pushNotifications;
    final state = '$deviceId:${enabled ? 'on' : 'off'}';
    if (prefs.getString(_deviceStateKey) == state) return;

    try {
      await Api.request(
        'POST',
        '/api/passenger/devices',
        token: token,
        body: {
          'token': deviceId,
          'platform': _platformName(),
          'notificationsEnabled': enabled,
        },
      );
      await prefs.setString(_deviceStateKey, state);
    } catch (_) {
      // Try again on the next sync when the connection is back.
    }
  }

  /// Fetches notifications from the server, flushes queued read actions,
  /// acknowledges delivery, and refreshes the local cache. When the network is
  /// unavailable the cached snapshot is returned with [offline] set.
  static Future<NotificationSnapshot> sync(String token) async {
    final scope = _scope(token);
    final prefs = await SharedPreferences.getInstance();
    final cached = await loadCached(token);
    await _ensureDevice(token, prefs);

    var items = cached.items;
    var unread = cached.unreadCount;
    var pendingRead = cached.pendingRead;
    var pendingIds = [...cached.pendingReadIds];

    if (pendingRead) {
      try {
        await Api.request(
          'PUT',
          '/api/passenger/notifications/read',
          token: token,
        );
        pendingRead = false;
        pendingIds = [];
        unread = 0;
        items = _markItemsRead(items);
        await _save(prefs, scope, items, 0, false, const []);
      } catch (_) {
        // Still offline: keep the queued read and replay on the next sync.
      }
    } else if (pendingIds.isNotEmpty) {
      try {
        await Api.request(
          'PUT',
          '/api/passenger/notifications/read',
          token: token,
          body: {'ids': pendingIds},
        );
        pendingIds = [];
        await _save(prefs, scope, items, unread, false, const []);
      } catch (_) {
        // Still offline: keep the queued ids for the next sync.
      }
    }

    try {
      final result = await Api.request(
        'GET',
        '/api/passenger/notifications',
        token: token,
      );
      var freshItems = List<dynamic>.from(result['data'] as List? ?? const []);
      var freshUnread = (result['unreadCount'] as num?)?.toInt() ?? 0;

      if (pendingRead) {
        freshItems = _markItemsRead(freshItems);
        freshUnread = 0;
      } else if (pendingIds.isNotEmpty) {
        freshItems = _markItemsReadIds(freshItems, pendingIds.toSet());
        freshUnread = freshItems
            .where((item) => item is Map && item['isRead'] != true)
            .length;
      }

      final ids = freshItems
          .whereType<Map>()
          .map((item) => item['_id']?.toString())
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
      if (ids.isNotEmpty) {
        unawaited(_ackDelivered(token, ids));
      }

      await _save(
        prefs,
        scope,
        freshItems,
        freshUnread,
        pendingRead,
        pendingIds,
      );
      return NotificationSnapshot(
        items: freshItems,
        unreadCount: freshUnread,
        pendingRead: pendingRead,
        pendingReadIds: pendingIds,
        offline: false,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      return NotificationSnapshot(
        items: items,
        unreadCount: unread,
        pendingRead: pendingRead,
        pendingReadIds: pendingIds,
        offline: true,
        updatedAt: cached.updatedAt,
      );
    }
  }

  /// Marks every notification as read locally right away. If the server is
  /// unreachable the action is queued and replayed by the next sync.
  static Future<NotificationSnapshot> markAllRead(
    String token,
    NotificationSnapshot current,
  ) async {
    final scope = _scope(token);
    final prefs = await SharedPreferences.getInstance();
    final readItems = _markItemsRead(current.items);

    await _save(prefs, scope, readItems, 0, true, const []);

    try {
      await Api.request(
        'PUT',
        '/api/passenger/notifications/read',
        token: token,
      );
      await _save(prefs, scope, readItems, 0, false, const []);
      return NotificationSnapshot(
        items: readItems,
        unreadCount: 0,
        pendingRead: false,
        offline: false,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      return NotificationSnapshot(
        items: readItems,
        unreadCount: 0,
        pendingRead: true,
        offline: true,
        updatedAt: current.updatedAt,
      );
    }
  }

  /// Marks one notification as read, queuing the update when offline.
  static Future<NotificationSnapshot> markRead(
    String token,
    NotificationSnapshot current,
    String id,
  ) async {
    var changed = false;
    final items = current.items.map((item) {
      if (item is! Map || item['_id']?.toString() != id) return item;
      if (item['isRead'] == true) return item;
      changed = true;
      return Map<String, dynamic>.from(item)..['isRead'] = true;
    }).toList();

    if (!changed) return current;

    final scope = _scope(token);
    final prefs = await SharedPreferences.getInstance();
    final unread = current.unreadCount > 0 ? current.unreadCount - 1 : 0;
    final pendingIds = {...current.pendingReadIds, id}.toList();

    await _save(
      prefs,
      scope,
      items,
      unread,
      current.pendingRead,
      pendingIds,
    );

    if (current.pendingRead) {
      return NotificationSnapshot(
        items: items,
        unreadCount: unread,
        pendingRead: true,
        pendingReadIds: pendingIds,
        offline: current.offline,
        updatedAt: current.updatedAt,
      );
    }

    try {
      await Api.request(
        'PUT',
        '/api/passenger/notifications/read',
        token: token,
        body: {'ids': [id]},
      );
      final remaining = pendingIds.where((value) => value != id).toList();
      await _save(prefs, scope, items, unread, false, remaining);
      return NotificationSnapshot(
        items: items,
        unreadCount: unread,
        pendingRead: false,
        pendingReadIds: remaining,
        offline: false,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      return NotificationSnapshot(
        items: items,
        unreadCount: unread,
        pendingRead: false,
        pendingReadIds: pendingIds,
        offline: true,
        updatedAt: current.updatedAt,
      );
    }
  }

  /// Removes this install from the passenger's server-side devices and clears
  /// the local notification cache (used when signing out or deleting account).
  static Future<void> reset(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    final deviceId = prefs.getString(_deviceIdKey);

    if (token != null) {
      final scope = _scope(token);
      await prefs.remove(_cacheKey(scope));
      await prefs.remove(_unreadKey(scope));
      await prefs.remove(_pendingReadKey(scope));
      await prefs.remove(_pendingReadIdsKey(scope));
      await prefs.remove(_updatedKey(scope));
    }
    await prefs.remove(_deviceStateKey);

    if (token != null && deviceId != null && deviceId.isNotEmpty) {
      try {
        await Api.request(
          'DELETE',
          '/api/passenger/devices/${Uri.encodeComponent(deviceId)}',
          token: token,
        );
      } catch (_) {
        // Best effort; the account/session is going away anyway.
      }
    }
  }
}
