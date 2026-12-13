import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const configuredApiUrl = String.fromEnvironment('API_URL');

String get defaultApiBaseUrl {
  if (configuredApiUrl.isNotEmpty) return normalizeBaseUrl(configuredApiUrl);
  return kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000';
}

/// Trims the URL and adds a scheme when the admin leaves it out.
String normalizeBaseUrl(String value) {
  var url = value.trim();
  if (url.isEmpty) return url;
  if (!url.contains('://')) url = 'http://$url';
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// True when a JWT has passed its `exp` claim. Opaque or malformed tokens are
/// left for the server to validate.
bool isTokenExpired(
  String token, {
  Duration clockSkew = const Duration(seconds: 30),
}) {
  final parts = token.split('.');
  if (parts.length != 3) return false;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return false;
    final exp = payload['exp'];
    if (exp is! num) return false;
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().add(clockSkew).isAfter(expiresAt);
  } catch (_) {
    return false;
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final Map<String, dynamic> user;

  String get name => user['fullName']?.toString().trim().isNotEmpty == true
      ? user['fullName'].toString().trim()
      : 'Administrator';

  String get email => user['email']?.toString() ?? '';

  String get role => user['role']?.toString() ?? 'admin';
}

class Api {
  static const _tokenKey = 'admin_phone_token';
  static const _userKey = 'admin_phone_user';
  static const _baseUrlKey = 'admin_phone_base_url';

  static String _baseUrl = defaultApiBaseUrl;

  static String get baseUrl => _baseUrl;

  /// Loads the server address saved from the login screen, if any.
  static Future<void> loadBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_baseUrlKey);
    if (saved != null && saved.trim().isNotEmpty) {
      _baseUrl = normalizeBaseUrl(saved);
    }
  }

  static Future<void> setBaseUrl(String value) async {
    final normalized = normalizeBaseUrl(value);
    final uri = Uri.tryParse(normalized);
    final valid =
        normalized.isNotEmpty &&
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!valid) {
      throw const ApiException(
        'Enter a server address such as https://dida-api.onrender.com',
      );
    }
    _baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
  }

  static Future<void> resetBaseUrl() async {
    _baseUrl = defaultApiBaseUrl;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_baseUrlKey);
  }

  static Future<void> saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setString(_userKey, jsonEncode(session.user));
  }

  static Future<AuthSession?> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final rawUser = prefs.getString(_userKey);
    if (token == null || rawUser == null) return null;

    Map<String, dynamic>? user;
    try {
      final decoded = jsonDecode(rawUser);
      if (decoded is Map<String, dynamic>) user = decoded;
    } catch (_) {
      user = null;
    }

    if (user == null || isTokenExpired(token)) {
      await clearSession();
      return null;
    }
    return AuthSession(token: token, user: user);
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  static Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$_baseUrl$path');

    http.Response response;
    try {
      final request = switch (method) {
        'GET' => http.get(uri, headers: headers),
        'POST' => http.post(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        ),
        'PUT' => http.put(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        ),
        'DELETE' => http.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported method: $method'),
      };
      response = await request.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw ApiException(
        'The server at $_baseUrl took too long to respond. Try again.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        'Cannot reach the server at $_baseUrl. Check your internet '
        'connection and the server address.',
      );
    }

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
    }

    if (response.statusCode >= 400) {
      throw ApiException(
        (data['message'] ?? 'Request failed (${response.statusCode})')
            .toString(),
        response.statusCode,
      );
    }

    return data;
  }

  static Future<AuthSession> login(String email, String password) async {
    final data = await request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );

    final payload = data['data'];
    final token = payload is Map ? payload['token'] : null;
    final user = payload is Map ? payload['user'] : null;

    if (token is! String || token.isEmpty || user is! Map) {
      throw const ApiException(
        'The server did not return a session. Check the server address and '
        'try again.',
      );
    }

    final userMap = Map<String, dynamic>.from(user);
    final role = userMap['role']?.toString();
    if (role != 'admin') {
      throw ApiException(
        'This account is signed in as ${role ?? 'an unknown role'}. '
        'Use an administrator account for the admin app.',
        403,
      );
    }

    final session = AuthSession(token: token, user: userMap);
    await saveSession(session);
    return session;
  }

  static Future<List<Map<String, dynamic>>> getNfcCards(String token) async {
    final data = await request('GET', '/api/admin/nfc-cards', token: token);
    final cards = data['data'];
    if (cards is! List) return <Map<String, dynamic>>[];
    return cards.whereType<Map<String, dynamic>>().toList();
  }

  static Future<Map<String, dynamic>> createNfcCard(
    String token,
    Map<String, dynamic> cardData,
  ) async {
    final data = await request(
      'POST',
      '/api/admin/nfc-cards',
      body: cardData,
      token: token,
    );
    final card = data['data'];
    if (card is! Map<String, dynamic>) {
      throw const ApiException('Failed to create the card');
    }
    return card;
  }

  static Future<Map<String, dynamic>> updateNfcCard(
    String token,
    String id,
    Map<String, dynamic> cardData,
  ) async {
    final data = await request(
      'PUT',
      '/api/admin/nfc-cards/$id',
      body: cardData,
      token: token,
    );
    final card = data['data'];
    if (card is! Map<String, dynamic>) {
      throw const ApiException('Failed to update the card');
    }
    return card;
  }

  static Future<void> deleteNfcCard(String token, String id) async {
    await request('DELETE', '/api/admin/nfc-cards/$id', token: token);
  }

  static Future<Map<String, dynamic>> getDashboardStats(String token) async {
    final data = await request(
      'GET',
      '/api/admin/dashboard-stats',
      token: token,
    );
    final stats = data['data'];
    return stats is Map<String, dynamic>
        ? stats
        : <String, dynamic>{};
  }
}
