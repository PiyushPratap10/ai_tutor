import 'package:ai_tutor_frontend/api/api_key_service.dart';
import 'package:flutter/material.dart';

class ApiKeyProvider with ChangeNotifier {
  // Map: modelType -> key string
  final Map<String, String> _keys = {};
  bool _isLoading = false;

  bool get isLoading => _isLoading;
  Map<String, String> get keys => Map.unmodifiable(_keys);

  void _setLoading(bool v) {
    _isLoading = v;
    notifyListeners();
  }

  /// load a single key (by model type) from server and store it
  Future<void> loadKey(String modelType) async {
    _setLoading(true);
    try {
      final res = await ApiKeyService.getKey(modelType);
      if (res != null) {
        _keys[modelType] = res.key;
      } else {
        _keys.remove(modelType);
      }
    } finally {
      _setLoading(false);
    }
  }

  /// register (create) a key
  Future<void> registerKey(String modelType, String key) async {
    _setLoading(true);
    try {
      final res = await ApiKeyService.registerKey(
        modelType: modelType,
        key: key,
      );
      _keys[modelType] = res.key;
    } finally {
      _setLoading(false);
    }
  }

  /// update existing key
  Future<void> updateKey(String modelType, String key) async {
    _setLoading(true);
    try {
      final res = await ApiKeyService.updateKey(modelType: modelType, key: key);
      _keys[modelType] = res.key;
    } finally {
      _setLoading(false);
    }
  }

  /// delete key
  Future<void> deleteKey(String modelType) async {
    _setLoading(true);
    try {
      await ApiKeyService.deleteKey(modelType);
      _keys.remove(modelType);
    } finally {
      _setLoading(false);
    }
  }
  void removeKeyLocally(String modelType) {
  final mutableCopy = Map<String, String>.from(_keys);
  mutableCopy.remove(modelType);

  _keys
    ..clear()
    ..addAll(mutableCopy);

  notifyListeners();
}
  /// Clear all loaded keys (call on logout)
  void clearKeys() {
    _keys.clear();
    notifyListeners();
  }

  /// helper: get key for a model type (null if not set)
  String? getKey(String modelType) => _keys[modelType];
}
