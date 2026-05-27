import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';
import '../models/food_log.dart';

class ClaudeService {
  static const String _baseUrl =
      'https://api.anthropic.com/v1/messages';
  static const String _model = 'claude-sonnet-4-6';

  final String _apiKey;
  final http.Client _client;

  ClaudeService(this._apiKey, {http.Client? client})
      : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'x-api-key': _apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      };

  Future<Map<String, dynamic>> _sendRequest(
      List<Map<String, dynamic>> messages,
      {int maxTokens = 1024}) async {
    final body = jsonEncode({
      'model': _model,
      'max_tokens': maxTokens,
      'messages': messages,
    });

    final response = await _client.post(
      Uri.parse(_baseUrl),
      headers: _headers,
      body: body,
    );

    if (response.statusCode != 200) {
      throw Exception(
          'Claude API error: ${response.statusCode} - ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final content =
        (decoded['content'] as List<dynamic>).first as Map<String, dynamic>;
    final text = content['text'] as String;

    // Extract JSON from response
    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
    if (jsonMatch != null) {
      return jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
    }

    throw Exception('Could not parse JSON from Claude response: $text');
  }

  // ─── Analyze Food Photo ─────────────────────────────────────────

  Future<Map<String, dynamic>> analyzeFoodPhoto(
      Uint8List imageBytes, String imageType) async {
    final base64Image = base64Encode(imageBytes);
    final mediaType = imageType.startsWith('image/')
        ? imageType
        : 'image/jpeg';

    final messages = [
      {
        'role': 'user',
        'content': [
          {
            'type': 'image',
            'source': {
              'type': 'base64',
              'media_type': mediaType,
              'data': base64Image,
            }
          },
          {
            'type': 'text',
            'text': '''Analyse this food photo. Respond ONLY in English using the following JSON format:

{
  "food_name": "Food name",
  "calories": calorie number (integer),
  "description": "Brief description of the food",
  "nutrition": {
    "protein": protein(g) number,
    "carbs": carbohydrates(g) number,
    "fat": fat(g) number
  },
  "meal_suggestion": "Suggestion for the next meal"
}

Return JSON only, no other text.'''
          }
        ]
      }
    ];

    try {
      return await _sendRequest(messages, maxTokens: 1024);
    } catch (e) {
      return {
        'food_name': 'Unknown food',
        'calories': 0,
        'description': 'Photo analysis failed.',
        'nutrition': {'protein': 0, 'carbs': 0, 'fat': 0},
        'meal_suggestion': 'Try a balanced meal.',
      };
    }
  }

  // ─── Analyze Food by Name ───────────────────────────────────────

  Future<Map<String, dynamic>> analyzeFoodByName(String foodName) async {
    final messages = [
      {
        'role': 'user',
        'content': [
          {
            'type': 'text',
            'text': '''Provide nutritional information for the food "$foodName".
Respond ONLY in English using the following JSON format:

{
  "food_name": "Food name (corrected if needed)",
  "calories": calorie number per serving (integer),
  "description": "Brief description of the food",
  "nutrition": {
    "protein": protein(g) number,
    "carbs": carbohydrates(g) number,
    "fat": fat(g) number
  }
}

Return JSON only, no other text.'''
          }
        ]
      }
    ];

    try {
      return await _sendRequest(messages, maxTokens: 512);
    } catch (e) {
      return {
        'food_name': foodName,
        'calories': 0,
        'description': 'Analysis failed.',
        'nutrition': {'protein': 0, 'carbs': 0, 'fat': 0},
      };
    }
  }

  // ─── Parse Email for Food ───────────────────────────────────────

  Future<Map<String, dynamic>> parseEmailForFood(
      String emailContent) async {
    final messages = [
      {
        'role': 'user',
        'content': '''Extract food order information from the following delivery confirmation email. Respond ONLY in English using the following JSON format:

{
  "orders": [
    {
      "food_name": "Food name",
      "description": "Food description (including quantity)",
      "calories_estimate": estimated calories (integer),
      "order_date": "Order date (YYYY-MM-DD format, use today if not found)"
    }
  ]
}

Email content:
$emailContent

Return JSON only, no other text. Return an empty orders array if no food orders are found.'''
      }
    ];

    try {
      return await _sendRequest(messages, maxTokens: 1024);
    } catch (e) {
      return {'orders': []};
    }
  }

  // ─── Get Recipe Recommendations from Fridge Photo ──────────────

  Future<Map<String, dynamic>> getRecipeFromFridgePhoto(
      Uint8List imageBytes,
      String imageType,
      UserProfile profile, {
      String? craving,
    }) async {
    final base64Image = base64Encode(imageBytes);
    final mediaType =
        imageType.startsWith('image/') ? imageType : 'image/jpeg';

    final allergyText =
        profile.foodAllergies.isEmpty ? 'None' : profile.foodAllergies.join(', ');
    final preferredText =
        profile.preferredFoods.isEmpty ? 'None' : profile.preferredFoods.join(', ');
    final targetCal = profile.targetCalories;
    final categoriesText =
        profile.interestCategories.map(_getCategoryKorean).join(', ');
    final vegetarianText = profile.vegetarianType != null
        ? _getVegetarianTypeKorean(profile.vegetarianType!)
        : null;

    final messages = [
      {
        'role': 'user',
        'content': [
          {
            'type': 'image',
            'source': {
              'type': 'base64',
              'media_type': mediaType,
              'data': base64Image,
            }
          },
          {
            'type': 'text',
            'text': '''Analyse this fridge (or ingredients) photo and recommend recipes using the visible ingredients.

[User Information]
- Gender: ${profile.gender == 'male' ? 'Male' : profile.gender == 'female' ? 'Female' : 'Not specified'}
- Age: ${profile.age != null ? '${profile.age} years old' : 'Not specified'}
- Calorie goal: ${targetCal != null ? '${targetCal} kcal/day' : 'Not set'}
- Nationality: ${profile.nationality ?? 'Not specified'}
- Religion: ${profile.religion ?? 'None'}
- Interest categories: $categoriesText
${vegetarianText != null ? '- Diet type: $vegetarianText (recommend only recipes matching this diet)' : ''}
- Food allergies: $allergyText
- Preferred foods: $preferredText
${craving != null ? '- Craving / preferred style today: $craving (prioritise this request)' : ''}

Respond ONLY in English using the following JSON format:

{
  "detected_ingredients": ["ingredient1", "ingredient2", "ingredient3"],
  "recipes": [
    {
      "name": "Recipe name",
      "description": "Brief description",
      "estimated_calories": calorie number (integer),
      "cook_time": "Cooking time (e.g. 20 min)",
      "difficulty": "Difficulty (Easy/Medium/Hard)",
      "ingredients_needed": ["ingredient1", "ingredient2"],
      "steps": ["1. Step one", "2. Step two"],
      "reason": "Why this recipe is recommended (linked to user goals/preferences)"
    }
  ],
  "tips": ["Cooking tip 1", "Cooking tip 2"]
}

Recommend 3 or more recipes. Return JSON only.'''
          }
        ]
      }
    ];

    try {
      return await _sendRequest(messages, maxTokens: 2048);
    } catch (e) {
      return {
        'detected_ingredients': [],
        'recipes': [
          {
            'name': 'Balanced Meal',
            'description': 'Photo analysis failed. Please check ingredients manually.',
            'estimated_calories': 0,
            'cook_time': 'Unknown',
            'difficulty': 'Medium',
            'ingredients_needed': [],
            'steps': [],
            'reason': 'Aim for a balanced intake of nutrients using varied ingredients.',
          }
        ],
        'tips': ['Use fresh ingredients.', 'Consider a balanced nutritional profile.'],
      };
    }
  }

  // ─── Get Personalized Recommendations ──────────────────────────

  Future<Map<String, dynamic>> getRecommendations(
      UserProfile profile,
      List<FoodLog> recentFoodLogs, {
      String? mealType,
      int? todayCalories,
      String? craving,
    }) async {
    final categoriesText = profile.interestCategories
        .map((c) => _getCategoryKorean(c))
        .join(', ');

    final todayLogs = recentFoodLogs.where((log) {
      final now = DateTime.now();
      return log.loggedAt.year == now.year &&
          log.loggedAt.month == now.month &&
          log.loggedAt.day == now.day;
    }).toList();

    final todayLogsText = todayLogs.isEmpty
        ? 'No meals logged today'
        : todayLogs
            .map((log) => '- ${_getMealTypeKorean(log.mealType)}: ${log.foodName} (${log.calories ?? '?'}kcal)')
            .join('\n');

    final recentLogsText = recentFoodLogs.isEmpty
        ? 'No recent meal history'
        : recentFoodLogs
            .take(14)
            .map((log) => '- ${log.foodName} (${_getMealTypeKorean(log.mealType)})')
            .join('\n');

    final allergyText = profile.foodAllergies.isEmpty ? 'None' : profile.foodAllergies.join(', ');
    final preferredText = profile.preferredFoods.isEmpty ? 'None' : profile.preferredFoods.join(', ');
    final targetCal = profile.targetCalories;
    final consumed = todayCalories ?? todayLogs.fold<int>(0, (sum, l) => sum + (l.calories ?? 0));
    final remaining = targetCal != null ? targetCal - consumed : null;
    final mealTypeKorean = mealType != null ? _getMealTypeKorean(mealType) : 'Next Meal';
    final vegetarianText = profile.vegetarianType != null
        ? _getVegetarianTypeKorean(profile.vegetarianType!)
        : null;

    final messages = [
      {
        'role': 'user',
        'content': '''Based on the following user profile and meal history, recommend a personalised "$mealTypeKorean" meal plan. Respond ONLY in English using the following JSON format.

[User Profile]
- Gender: ${profile.gender == 'male' ? 'Male' : profile.gender == 'female' ? 'Female' : 'Not specified'}
- Age: ${profile.age != null ? '${profile.age} years old' : 'Not specified'}
- Height: ${profile.heightCm != null ? '${profile.heightCm} cm' : 'Not specified'}
- Weight: ${profile.weightKg != null ? '${profile.weightKg} kg' : 'Not specified'}
- Calorie goal: ${targetCal != null ? '${targetCal} kcal/day' : 'Not set'}
- Nationality: ${profile.nationality ?? 'Not specified'}
- Religion: ${profile.religion ?? 'None'}
- Interest categories: $categoriesText
${vegetarianText != null ? '- Diet type: $vegetarianText (recommend only foods matching this diet)' : ''}
- Food allergies: $allergyText
- Preferred foods: $preferredText
${craving != null ? '- Craving / preferred food today: $craving (prioritise this request)' : ''}

[Today\'s Meals]
$todayLogsText
- Calories consumed today: ${consumed} kcal${remaining != null ? ' / Remaining: ${remaining} kcal' : ''}

[Recent Meal Pattern (reference)]
$recentLogsText

Target meal: $mealTypeKorean

{
  "recommendations": [
    {
      "type": "meal_suggestion",
      "title": "Recommended food name",
      "description": "Specific menu and portion description (including calories)",
      "reason": "Why this is recommended (linked to user goals/body info)"
    }
  ],
  "daily_summary": "Analysis of today\'s diet and advice for $mealTypeKorean",
  "tips": ["Tip 1", "Tip 2", "Tip 3"]
}

Provide 3 or more recommendations. Return JSON only.'''
      }
    ];

    try {
      return await _sendRequest(messages, maxTokens: 2048);
    } catch (e) {
      return {
        'recommendations': [
          {
            'type': 'meal_suggestion',
            'title': 'Balanced Meal',
            'description': 'Aim for a balanced intake of carbohydrates, protein and fat.',
            'reason': 'A balanced nutrient intake is essential for maintaining good health.'
          }
        ],
        'daily_summary': 'An error occurred while loading today\'s meal data.',
        'tips': ['Drink plenty of water.', 'Keep regular meal times.', 'Include plenty of vegetables and fruit.']
      };
    }
  }

  String _getCategoryKorean(String id) {
    const map = {
      'health': 'Health Management',
      'muscle': 'Muscle Building',
      'diet': 'Weight Loss',
      'vegetarian': 'Vegetarian',
      'preference': 'Food Preferences',
      'suggestion': 'What to Eat?',
    };
    return map[id] ?? id;
  }

  String _getVegetarianTypeKorean(String id) {
    const map = {
      'flexitarian': 'Flexitarian (mostly plant-based, occasional meat allowed)',
      'pescatarian': 'Pescatarian (fish & seafood allowed, no other meat)',
      'lacto_ovo': 'Lacto-Ovo Vegetarian (dairy & eggs allowed, no meat or fish)',
      'lacto': 'Lacto Vegetarian (dairy allowed, no eggs, meat or fish)',
      'ovo': 'Ovo Vegetarian (eggs allowed, no dairy, meat or fish)',
      'vegan': 'Vegan (no animal products of any kind)',
    };
    return map[id] ?? id;
  }

  String _getMealTypeKorean(String? type) {
    const map = {
      'breakfast': 'Breakfast',
      'lunch': 'Lunch',
      'dinner': 'Dinner',
      'snack': 'Snack',
    };
    return map[type] ?? 'Other';
  }
}
