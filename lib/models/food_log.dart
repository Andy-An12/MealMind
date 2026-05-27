class FoodLog {
  final String id;
  final String userId;
  final String foodName;
  final String? description;
  final int? calories;
  final String? mealType;
  final String? imageUrl;
  final String source; // manual, photo, email
  final DateTime loggedAt;
  final Map<String, dynamic> aiAnalysis;
  final DateTime createdAt;

  const FoodLog({
    required this.id,
    required this.userId,
    required this.foodName,
    this.description,
    this.calories,
    this.mealType,
    this.imageUrl,
    this.source = 'manual',
    required this.loggedAt,
    this.aiAnalysis = const {},
    required this.createdAt,
  });

  factory FoodLog.fromJson(Map<String, dynamic> json) {
    return FoodLog(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      foodName: json['food_name'] as String,
      description: json['description'] as String?,
      calories: json['calories'] as int?,
      mealType: json['meal_type'] as String?,
      imageUrl: json['image_url'] as String?,
      source: json['source'] as String? ?? 'manual',
      loggedAt: DateTime.parse(json['logged_at'] as String),
      aiAnalysis:
          (json['ai_analysis'] as Map<String, dynamic>?) ?? {},
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'food_name': foodName,
      'description': description,
      'calories': calories,
      'meal_type': mealType,
      'image_url': imageUrl,
      'source': source,
      'logged_at': loggedAt.toIso8601String(),
      'ai_analysis': aiAnalysis,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'user_id': userId,
      'food_name': foodName,
      'description': description,
      'calories': calories,
      'meal_type': mealType,
      'image_url': imageUrl,
      'source': source,
      'logged_at': loggedAt.toIso8601String(),
      'ai_analysis': aiAnalysis,
    };
  }

  FoodLog copyWith({
    String? id,
    String? userId,
    String? foodName,
    String? description,
    int? calories,
    String? mealType,
    String? imageUrl,
    String? source,
    DateTime? loggedAt,
    Map<String, dynamic>? aiAnalysis,
    DateTime? createdAt,
  }) {
    return FoodLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      foodName: foodName ?? this.foodName,
      description: description ?? this.description,
      calories: calories ?? this.calories,
      mealType: mealType ?? this.mealType,
      imageUrl: imageUrl ?? this.imageUrl,
      source: source ?? this.source,
      loggedAt: loggedAt ?? this.loggedAt,
      aiAnalysis: aiAnalysis ?? this.aiAnalysis,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
