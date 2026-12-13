import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const configuredApiUrl = String.fromEnvironment('API_URL');

String get apiBaseUrl => configuredApiUrl.isNotEmpty
    ? configuredApiUrl
    : (kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000');

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class Api {
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('admin_phone_token', token);
  }

  static Future<String?> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('admin_phone_token');
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('admin_phone_token');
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
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'POST' => await http.post(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      ),
      'PUT' => await http.put(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      ),
      'DELETE' => await http.delete(uri, headers: headers),
      _ => throw ArgumentError('Unsupported method: $method'),
    };

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
    }

    if (response.statusCode >= 400) {
      throw ApiException(
        (data['message'] ?? 'Request failed').toString(),
        response.statusCode,
      );
    }

    return data;
  }

  static Future<String> login(String email, String password) async {
    final data = await request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    final token = data['data']?['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Login failed');
    }
    await saveToken(token);
    return token;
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
}
