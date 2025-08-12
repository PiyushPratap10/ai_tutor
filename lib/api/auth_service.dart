import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user.dart';

class AuthService {
  static const String baseUrl = "http://127.0.0.1:8000";
  static const storage = FlutterSecureStorage();

  // Keys for secure storage
  static const String _accessTokenKey = "access_token";
  static const String _refreshTokenKey = "refresh_token";

  // Save tokens
  static Future<void> saveTokens(String access, String refresh) async {
    await storage.write(key: _accessTokenKey, value: access);
    await storage.write(key: _refreshTokenKey, value: refresh);
  }

  // Get access token
  static Future<String?> getAccessToken() => storage.read(key: _accessTokenKey);

  // Clear tokens
  static Future<void> clearTokens() async {
    await storage.delete(key: _accessTokenKey);
    await storage.delete(key: _refreshTokenKey);
  }

  /// ---------- Signup ----------
  static Future<void> signup({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    final url = Uri.parse("$baseUrl/api/v1/auth/signup");
    final body = jsonEncode({
      "username": username,
      "first_name": firstName,
      "last_name": lastName,
      "email": email,
      "password": password
    });

    final res = await http.post(url, body: body, headers: {"Content-Type": "application/json"});
    if (res.statusCode != 201) {
      throw Exception("Signup failed: ${res.body}");
    }
  }

  /// ---------- Login ----------
  static Future<User> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse("$baseUrl/api/v1/auth/login");
    final res = await http.post(
      url,
      body: jsonEncode({"email": email, "password": password}),
      headers: {"Content-Type": "application/json"},
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      await saveTokens(data["access_token"], data["refresh_token"]);
      return User.fromJson(data["user"]);
    } else {
      throw Exception("Login failed: ${res.body}");
    }
  }

  /// ---------- Get Current User ----------
  static Future<User> getCurrentUser() async {
    final res = await _authorizedRequest(
      endpoint: "/auth/me",
      method: "GET",
    );
    return User.fromJson(jsonDecode(res.body));
  }

  /// ---------- Logout ----------
  static Future<void> logout() async {
    await _authorizedRequest(endpoint: "/auth/logout", method: "GET");
    await clearTokens();
  }

  /// ---------- Generic Authorized Request ----------
  static Future<http.Response> _authorizedRequest({
    required String endpoint,
    String method = "GET",
    Map<String, dynamic>? body,
  }) async {
    String? token = await getAccessToken();
    if (token == null) {
      throw Exception("Not logged in");
    }

    final url = Uri.parse("$baseUrl$endpoint");
    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };

    http.Response res;
    switch (method) {
      case "POST":
        res = await http.post(url, headers: headers, body: jsonEncode(body));
        break;
      case "PUT":
        res = await http.put(url, headers: headers, body: jsonEncode(body));
        break;
      case "DELETE":
        res = await http.delete(url, headers: headers);
        break;
      default:
        res = await http.get(url, headers: headers);
    }

    if (res.statusCode == 401) {
      // Token expired → logout immediately
      await clearTokens();
      throw Exception("Session expired. Please log in again.");
    }

    return res;
  }
}
