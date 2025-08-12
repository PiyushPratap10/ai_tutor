class ApiKey {
  final String? id; // backend does not always return id — optional
  final String key;
  final String modelType;

  ApiKey({this.id, required this.key, required this.modelType});

  factory ApiKey.fromJson(Map<String, dynamic> json) {
    return ApiKey(
      id: json['id']?.toString(),
      key: json['key'] ?? json['key'],
      modelType: json['model_type'] ?? json['model_type'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "key": key,
      "model_type": modelType,
    };
  }
}
