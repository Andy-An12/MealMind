class UserProfile {
  final String id;
  final int? age;
  final String? gender; // male, female
  final double? heightCm;
  final double? weightKg;
  final String? religion;
  final String? nationality;
  final String? vegetarianType; // e.g. vegan, lacto_ovo, pescatarian, etc.
  final List<String> interestCategories;
  final List<String> foodAllergies;
  final List<String> preferredFoods;
  final bool hasCompletedOnboarding;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    required this.id,
    this.age,
    this.gender,
    this.heightCm,
    this.weightKg,
    this.religion,
    this.nationality,
    this.vegetarianType,
    this.interestCategories = const [],
    this.foodAllergies = const [],
    this.preferredFoods = const [],
    this.hasCompletedOnboarding = false,
    required this.createdAt,
    this.updatedAt,
  });

  /// Target calories based on Harris-Benedict BMR × activity multiplier
  int? get targetCalories {
    if (age == null || heightCm == null || weightKg == null) return null;

    final double bmr;
    if (gender == 'male') {
      bmr = 88.362 + (13.397 * weightKg!) + (4.799 * heightCm!) - (5.677 * age!);
    } else {
      bmr = 447.593 + (9.247 * weightKg!) + (3.098 * heightCm!) - (4.330 * age!);
    }

    // Activity multiplier 1.375 (lightly active)
    double tdee = bmr * 1.375;

    // Adjust based on goal
    if (interestCategories.contains('diet')) {
      tdee -= 300; // Weight loss: -300 kcal
    } else if (interestCategories.contains('muscle')) {
      tdee += 300; // Muscle gain: +300 kcal
    }

    return tdee.round();
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      age: json['age'] as int?,
      gender: json['gender'] as String?,
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      religion: json['religion'] as String?,
      nationality: json['nationality'] as String?,
      vegetarianType: json['vegetarian_type'] as String?,
      interestCategories: (json['interest_categories'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      foodAllergies: (json['food_allergies'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      preferredFoods: (json['preferred_foods'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      hasCompletedOnboarding:
          json['has_completed_onboarding'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'age': age,
      'gender': gender,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'religion': religion,
      'nationality': nationality,
      'vegetarian_type': vegetarianType,
      'interest_categories': interestCategories,
      'food_allergies': foodAllergies,
      'preferred_foods': preferredFoods,
      'has_completed_onboarding': hasCompletedOnboarding,
      'created_at': createdAt.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? religion,
    String? nationality,
    String? vegetarianType,
    bool clearVegetarianType = false,
    List<String>? interestCategories,
    List<String>? foodAllergies,
    List<String>? preferredFoods,
    bool? hasCompletedOnboarding,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      religion: religion ?? this.religion,
      nationality: nationality ?? this.nationality,
      vegetarianType: clearVegetarianType ? null : (vegetarianType ?? this.vegetarianType),
      interestCategories: interestCategories ?? this.interestCategories,
      foodAllergies: foodAllergies ?? this.foodAllergies,
      preferredFoods: preferredFoods ?? this.preferredFoods,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'age': age,
      'gender': gender,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'religion': religion,
      'nationality': nationality,
      'vegetarian_type': vegetarianType,
      'interest_categories': interestCategories,
      'food_allergies': foodAllergies,
      'preferred_foods': preferredFoods,
      'has_completed_onboarding': hasCompletedOnboarding,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }
}
