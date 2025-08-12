import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/api_key.dart';
import '../api/auth_service.dart';

class ApiKeyService {
  // Use the same base as your AuthService
  static String get base => AuthService.baseUrl + '/api/v1/key';

  /// POST /api/v1/keys/  -> register a new key (or create)
  static Future<ApiKey> registerKey({required String modelType, required String key}) async {
    final uri = Uri.parse('$base/');
    final token = await AuthService.getAccessToken();
    if (token == null) throw Exception('Not authenticated');

    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode({"key": key, "model_type": modelType}),
    );

    if (res.statusCode == 201 || res.statusCode == 200 || res.statusCode == 202) {
      final data = jsonDecode(res.body);
      // routes.py returns {"message":"...","key":res.key,"model_type":res.model_type}
      return ApiKey(
        id: null,
        key: data['key'] ?? key,
        modelType: data['model_type'] ?? modelType,
      );
    } else {
      throw Exception('registerKey failed: ${res.statusCode} ${res.body}');
    }
  }

  /// POST /api/v1/keys/update -> update (or create fallback)
  static Future<ApiKey> updateKey({required String modelType, required String key}) async {
    final uri = Uri.parse('$base/update');
    final token = await AuthService.getAccessToken();
    if (token == null) throw Exception('Not authenticated');

    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode({"key": key, "model_type": modelType}),
    );

    if (res.statusCode == 202 || res.statusCode == 201 || res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return ApiKey(
        id: null,
        key: data['key'] ?? key,
        modelType: data['model_type'] ?? modelType,
      );
    } else {
      throw Exception('updateKey failed: ${res.statusCode} ${res.body}');
    }
  }

  /// GET /api/v1/keys/{model_type}
  /// returns {"key": "...", "model_type": "..."}
  static Future<ApiKey?> getKey(String modelType) async {
    final uri = Uri.parse('$base/$modelType');
    final token = await AuthService.getAccessToken();
    if (token == null) throw Exception('Not authenticated');

    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return ApiKey(key: data['key'], modelType: data['model_type']);
    } else if (res.statusCode == 404) {
      return null; // not found
    } else {
      throw Exception('getKey failed: ${res.statusCode} ${res.body}');
    }
  }

  /// DELETE /api/v1/keys/{model_type}
  static Future<void> deleteKey(String modelType) async {
    final uri = Uri.parse('$base/$modelType');
    final token = await AuthService.getAccessToken();
    if (token == null) throw Exception('Not authenticated');

    final res = await http.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (res.statusCode == 204 || res.statusCode == 200) {
      return;
    } else if (res.statusCode == 404) {
      throw Exception('Key not found');
    } else {
      throw Exception('deleteKey failed: ${res.statusCode} ${res.body}');
    }
  }
}
