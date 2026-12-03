import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'l10n.dart';

const configuredApiUrl = String.fromEnvironment('API_URL');

String get apiBaseUrl => configuredApiUrl.isNotEmpty
    ? configuredApiUrl
    : (kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000');

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() {
    switch (message) {
      case 'Invalid credentials':
        return tr('invalidCredentials');
      case 'Email already registered':
        return tr('emailRegistered');
      case 'This account uses Google Sign-In. Continue with Google instead.':
      case 'This account uses Google Sign-In':
        return tr('useGoogleInstead');
      case 'Current password is incorrect':
        return tr('wrongCurrentPassword');
      case 'Current password is required':
        return tr('currentPasswordRequired');
      case 'New password must be at least 6 characters':
        return tr('passwordTooShort');
      case 'Enter a valid email address':
        return tr('invalidEmail');
      case 'Full name cannot be empty':
        return tr('fieldRequired');
      default:
        return message;
    }
  }
}

/// Converts any thrown value into a user-facing, localized message.
String errorMessage(Object error) =>
    error is ApiException ? error.toString() : tr('networkError');

class Api {
  static Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'DELETE' => await http.delete(uri, headers: headers),
      'PUT' => await http.put(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      ),
      'PATCH' => await http.patch(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      ),
      _ => await http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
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
}
