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
      case 'This account has no password set. Use "Forgot password" to create one.':
        return tr('noPasswordUseReset');
      case 'Verification code has expired. Request a new one.':
        return tr('codeExpired');
      case 'Too many incorrect attempts. Request a new code.':
        return tr('tooManyOtpAttempts');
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

/// Reads the `userId` claim from a JWT so device-local caches can be scoped to
/// the signed-in passenger. Returns null for opaque or malformed tokens.
String? tokenUserId(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return null;
    final userId = payload['userId'];
    return userId?.toString();
  } catch (_) {
    return null;
  }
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

class Api {
  /// Called with the token that was rejected when an authenticated request
  /// returns 401. The app clears the saved session and returns to login.
  static void Function(String token)? onSessionExpired;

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
    final request = switch (method) {
      'GET' => http.get(uri, headers: headers),
      'DELETE' => http.delete(uri, headers: headers),
      'PUT' => http.put(uri, headers: headers, body: jsonEncode(body ?? {})),
      'PATCH' => http.patch(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      ),
      _ => http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
    };
    final response = await request.timeout(const Duration(seconds: 20));

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
    }

    if (response.statusCode == 401 && token != null) {
      onSessionExpired?.call(token);
    }

    if (response.statusCode >= 400) {
      throw ApiException(
        (data['message'] ?? 'Request failed').toString(),
        response.statusCode,
      );
    }

    return data;
  }

  static Future<Map<String, dynamic>> initializePayment({
    required String token,
    required double amount,
  }) {
    return request(
      'POST',
      '/payments/initialize',
      token: token,
      body: {'amount': amount},
    );
  }

  static Future<Map<String, dynamic>> paymentStatus({
    required String token,
    required String txRef,
  }) {
    return request(
      'GET',
      '/payments/${Uri.encodeComponent(txRef)}/status',
      token: token,
    );
  }
}
