import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmind/models/food_log.dart';
import 'package:mealmind/models/user_profile.dart';
import 'package:mealmind/services/claude_service.dart';

// ─── MockClient helpers ─────────────────────────────────────────

/// Returns a MockClient that responds with the given JSON body (status 200)
MockClient _mockClientWithBody(Map<String, dynamic> jsonBody) {
  return MockClient((request) async {
    final responseBody = jsonEncode({
      'content': [
        {'text': jsonEncode(jsonBody)}
      ]
    });
    return http.Response(responseBody, 200);
  });
}

/// Returns a MockClient that responds with an HTTP error
MockClient _mockClientWithError({
  int statusCode = 500,
  String body = 'Internal Server Error',
}) {
  return MockClient((request) async {
    return http.Response(body, statusCode);
  });
}

/// Returns a MockClient whose response text wraps JSON with surrounding text
/// (simulates real AI output that includes extra prose around the JSON)
MockClient _mockClientWithTextWrappedJson(String text) {
  return MockClient((request) async {
    final responseBody = jsonEncode({
      'content': [
        {'text': text}
      ]
    });
    return http.Response(responseBody, 200);
  });
}

void main() {
  const testApiKey = 'test-api-key-1234';
  final now = DateTime.now();

  group('ClaudeService - analyzeFoodByName', () {
    test('returns correct data on successful response', () async {
      final expectedResponse = {
        'food_name': 'Apple',
        'calories': 52,
        'description': 'A fresh red apple',
        'nutrition': {'protein': 0.3, 'carbs': 14.0, 'fat': 0.2},
      };

      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithBody(expectedResponse),
      );

      final result = await service.analyzeFoodByName('apple');

      expect(result['food_name'], 'Apple');
      expect(result['calories'], 52);
      expect(result['description'], 'A fresh red apple');
      expect(result['nutrition'], isA<Map>());
    });

    test('returns fallback data on HTTP error', () async {
      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithError(statusCode: 500),
      );

      final result = await service.analyzeFoodByName('pizza');

      expect(result['food_name'], 'pizza'); // original input preserved
      expect(result['calories'], 0);
      expect(result['description'], 'Analysis failed.');
      expect(result['nutrition'], isA<Map>());
    });

    test('includes the API key in the request header', () async {
      String? capturedApiKey;

      final mockClient = MockClient((request) async {
        capturedApiKey = request.headers['x-api-key'];
        return http.Response(
          jsonEncode({
            'content': [
              {
                'text': jsonEncode({
                  'food_name': 'Test',
                  'calories': 100,
                  'description': 'Test food',
                  'nutrition': {'protein': 5, 'carbs': 10, 'fat': 2},
                })
              }
            ]
          }),
          200,
        );
      });

      final service = ClaudeService(testApiKey, client: mockClient);
      await service.analyzeFoodByName('test food');

      expect(capturedApiKey, testApiKey);
    });

    test('sends request to the correct API endpoint', () async {
      Uri? capturedUri;

      final mockClient = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'content': [
              {
                'text': jsonEncode({
                  'food_name': 'Test',
                  'calories': 50,
                  'description': '-',
                  'nutrition': {},
                })
              }
            ]
          }),
          200,
        );
      });

      final service = ClaudeService(testApiKey, client: mockClient);
      await service.analyzeFoodByName('banana');

      expect(capturedUri?.host, 'api.anthropic.com');
      expect(capturedUri?.path, '/v1/messages');
    });

    test('extracts JSON from response text that has surrounding prose', () async {
      // Real AI responses sometimes include explanatory text before/after the JSON
      const wrappedText =
          'Here is the nutritional info:\n'
          '{"food_name":"Banana","calories":89,"description":"Yellow fruit",'
          '"nutrition":{"protein":1.1,"carbs":23.0,"fat":0.3}}\n'
          'Hope this helps!';

      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithTextWrappedJson(wrappedText),
      );

      final result = await service.analyzeFoodByName('banana');

      expect(result['food_name'], 'Banana');
      expect(result['calories'], 89);
    });
  });

  group('ClaudeService - parseEmailForFood', () {
    test('parses order data from email successfully', () async {
      final expectedResponse = {
        'orders': [
          {
            'food_name': 'Pepperoni Pizza',
            'description': '12-inch pizza x1',
            'calories_estimate': 1200,
            'order_date': '2024-06-01',
          }
        ]
      };

      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithBody(expectedResponse),
      );

      final result = await service.parseEmailForFood(
        'Your order of Pepperoni Pizza has been confirmed.',
      );

      expect(result['orders'], isA<List>());
      expect((result['orders'] as List).length, 1);
      expect((result['orders'] as List).first['food_name'], 'Pepperoni Pizza');
    });

    test('returns empty orders list on API error', () async {
      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithError(statusCode: 401, body: 'Unauthorized'),
      );

      final result = await service.parseEmailForFood('Some email content');

      expect(result['orders'], isA<List>());
      expect((result['orders'] as List), isEmpty);
    });
  });

  group('ClaudeService - getRecommendations', () {
    final testProfile = UserProfile(
      id: 'u-test',
      age: 30,
      gender: 'male',
      heightCm: 175.0,
      weightKg: 70.0,
      interestCategories: ['health'],
      createdAt: DateTime(2024),
    );

    final testLogs = [
      FoodLog(
        id: '1',
        userId: 'u-test',
        foodName: 'Oatmeal',
        calories: 400,
        mealType: 'breakfast',
        source: 'manual',
        loggedAt: now,
        createdAt: now,
      ),
    ];

    test('returns recommendation results on success', () async {
      final expectedResponse = {
        'recommendations': [
          {
            'type': 'meal_suggestion',
            'title': 'Grilled Chicken Salad',
            'description': 'Lean protein with vegetables, ~350 kcal',
            'reason': 'Good protein source for health goals',
          }
        ],
        'daily_summary': 'You are on track with your nutrition goals.',
        'tips': ['Drink more water', 'Eat more vegetables'],
      };

      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithBody(expectedResponse),
      );

      final result = await service.getRecommendations(testProfile, testLogs);

      expect(result['recommendations'], isA<List>());
      expect(
        (result['recommendations'] as List).first['title'],
        'Grilled Chicken Salad',
      );
      expect(result['daily_summary'], isA<String>());
      expect(result['tips'], isA<List>());
    });

    test('returns fallback recommendations on API error', () async {
      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithError(statusCode: 503),
      );

      final result = await service.getRecommendations(testProfile, testLogs);

      expect(result['recommendations'], isA<List>());
      expect((result['recommendations'] as List), isNotEmpty);
      expect(result.containsKey('daily_summary'), isTrue);
      expect(result.containsKey('tips'), isTrue);
    });

    test('handles empty log list without error', () async {
      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithBody({
          'recommendations': [],
          'daily_summary': 'No data yet.',
          'tips': [],
        }),
      );

      final result = await service.getRecommendations(testProfile, []);

      expect(result, isA<Map>());
    });

    test('includes the mealType in the request body', () async {
      String? capturedBody;

      final mockClient = MockClient((request) async {
        capturedBody = request.body;
        return http.Response(
          jsonEncode({
            'content': [
              {
                'text': jsonEncode({
                  'recommendations': [],
                  'daily_summary': '-',
                  'tips': [],
                })
              }
            ]
          }),
          200,
        );
      });

      final service = ClaudeService(testApiKey, client: mockClient);
      await service.getRecommendations(
        testProfile,
        testLogs,
        mealType: 'dinner',
      );

      // _getMealTypeKorean converts 'dinner' → 'Dinner' before inserting into prompt
      expect(capturedBody, contains('Dinner'));
    });
  });

  group('ClaudeService - JSON parsing edge cases', () {
    test('parses nested JSON objects correctly', () async {
      final nestedJson = {
        'food_name': 'Bibimbap',
        'calories': 550,
        'description': 'Korean mixed rice',
        'nutrition': {
          'protein': 25,
          'carbs': 80,
          'fat': 12,
          'fiber': 5,
        },
      };

      final service = ClaudeService(
        testApiKey,
        client: _mockClientWithBody(nestedJson),
      );

      final result = await service.analyzeFoodByName('bibimbap');
      final nutrition = result['nutrition'] as Map<String, dynamic>;

      expect(nutrition['protein'], 25);
      expect(nutrition['carbs'], 80);
      expect(nutrition['fiber'], 5);
    });
  });
}
