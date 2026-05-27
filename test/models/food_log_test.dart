import 'package:flutter_test/flutter_test.dart';
import 'package:mealmind/models/food_log.dart';

void main() {
  group('FoodLog', () {
    final now = DateTime(2024, 6, 1, 12, 0, 0);
    final created = DateTime(2024, 6, 1, 11, 0, 0);

    // ─── Constructor defaults ───────────────────────────────────────

    test('default values: source = manual, aiAnalysis = {}', () {
      final log = FoodLog(
        id: 'id-1',
        userId: 'user-1',
        foodName: 'Apple',
        loggedAt: now,
        createdAt: created,
      );

      expect(log.source, 'manual');
      expect(log.aiAnalysis, isEmpty);
      expect(log.calories, isNull);
      expect(log.description, isNull);
    });

    // ─── fromJson ──────────────────────────────────────────────────

    group('fromJson', () {
      test('parses all fields correctly', () {
        final json = {
          'id': 'id-1',
          'user_id': 'user-1',
          'food_name': 'Bibimbap',
          'description': 'Korean mixed rice bowl with vegetables and beef',
          'calories': 550,
          'meal_type': 'lunch',
          'image_url': 'https://example.com/image.jpg',
          'source': 'photo',
          'logged_at': now.toIso8601String(),
          'ai_analysis': {'protein': 20, 'carbs': 80},
          'created_at': created.toIso8601String(),
        };

        final log = FoodLog.fromJson(json);

        expect(log.id, 'id-1');
        expect(log.userId, 'user-1');
        expect(log.foodName, 'Bibimbap');
        expect(log.description, 'Korean mixed rice bowl with vegetables and beef');
        expect(log.calories, 550);
        expect(log.mealType, 'lunch');
        expect(log.imageUrl, 'https://example.com/image.jpg');
        expect(log.source, 'photo');
        expect(log.loggedAt, now);
        expect(log.aiAnalysis, {'protein': 20, 'carbs': 80});
        expect(log.createdAt, created);
      });

      test('handles missing nullable fields gracefully', () {
        final json = {
          'id': 'id-2',
          'user_id': 'user-2',
          'food_name': 'Water',
          'logged_at': now.toIso8601String(),
          'created_at': created.toIso8601String(),
        };

        final log = FoodLog.fromJson(json);

        expect(log.description, isNull);
        expect(log.calories, isNull);
        expect(log.mealType, isNull);
        expect(log.imageUrl, isNull);
        expect(log.source, 'manual'); // default value
        expect(log.aiAnalysis, isEmpty);
      });
    });

    // ─── toJson ────────────────────────────────────────────────────

    group('toJson', () {
      test('serializes all fields to a Map correctly', () {
        final log = FoodLog(
          id: 'id-3',
          userId: 'user-3',
          foodName: 'Grilled Chicken Salad',
          description: 'Low-calorie healthy meal',
          calories: 300,
          mealType: 'dinner',
          imageUrl: 'https://example.com/salad.jpg',
          source: 'manual',
          loggedAt: now,
          aiAnalysis: {'protein': 40},
          createdAt: created,
        );

        final result = log.toJson();

        expect(result['id'], 'id-3');
        expect(result['user_id'], 'user-3');
        expect(result['food_name'], 'Grilled Chicken Salad');
        expect(result['description'], 'Low-calorie healthy meal');
        expect(result['calories'], 300);
        expect(result['meal_type'], 'dinner');
        expect(result['image_url'], 'https://example.com/salad.jpg');
        expect(result['source'], 'manual');
        expect(result['logged_at'], now.toIso8601String());
        expect(result['ai_analysis'], {'protein': 40});
        expect(result['created_at'], created.toIso8601String());
      });
    });

    // ─── toInsertJson ──────────────────────────────────────────────

    group('toInsertJson', () {
      test('excludes id and created_at fields', () {
        final log = FoodLog(
          id: 'id-4',
          userId: 'user-4',
          foodName: 'Oatmeal',
          calories: 150,
          mealType: 'breakfast',
          source: 'manual',
          loggedAt: now,
          createdAt: created,
        );

        final result = log.toInsertJson();

        expect(result.containsKey('id'), isFalse);
        expect(result.containsKey('created_at'), isFalse);
        expect(result['user_id'], 'user-4');
        expect(result['food_name'], 'Oatmeal');
        expect(result['calories'], 150);
      });
    });

    // ─── copyWith ──────────────────────────────────────────────────

    group('copyWith', () {
      test('updates only specified fields, keeps the rest unchanged', () {
        final original = FoodLog(
          id: 'id-5',
          userId: 'user-5',
          foodName: 'Ramen',
          calories: 500,
          mealType: 'lunch',
          source: 'manual',
          loggedAt: now,
          createdAt: created,
        );

        final updated = original.copyWith(calories: 450, foodName: 'Ramen (small)');

        expect(updated.id, 'id-5');
        expect(updated.userId, 'user-5');
        expect(updated.foodName, 'Ramen (small)');
        expect(updated.calories, 450);
        expect(updated.mealType, 'lunch'); // unchanged
        expect(updated.loggedAt, now);     // unchanged
      });

      test('copyWith with no args preserves all values', () {
        final log = FoodLog(
          id: 'id-6',
          userId: 'user-6',
          foodName: 'Banana',
          calories: 89,
          source: 'manual',
          loggedAt: now,
          createdAt: created,
        );

        final copy = log.copyWith();

        expect(copy.id, log.id);
        expect(copy.foodName, log.foodName);
        expect(copy.calories, log.calories);
      });
    });

    // ─── Round-trip: fromJson → toJson ─────────────────────────────

    test('fromJson → toJson round-trip preserves data', () {
      final json = {
        'id': 'id-round',
        'user_id': 'user-round',
        'food_name': 'Kimchi Stew',
        'description': 'Pork kimchi jjigae',
        'calories': 400,
        'meal_type': 'dinner',
        'image_url': null,
        'source': 'manual',
        'logged_at': now.toIso8601String(),
        'ai_analysis': <String, dynamic>{},
        'created_at': created.toIso8601String(),
      };

      final log = FoodLog.fromJson(json);
      final result = log.toJson();

      expect(result['id'], json['id']);
      expect(result['food_name'], json['food_name']);
      expect(result['calories'], json['calories']);
      expect(result['meal_type'], json['meal_type']);
    });
  });
}
