import 'package:flutter_test/flutter_test.dart';
import 'package:mealmind/models/user_profile.dart';

void main() {
  final now = DateTime(2024, 1, 1);

  group('UserProfile', () {
    // ─── Constructor defaults ───────────────────────────────────────

    test('default values: empty lists, hasCompletedOnboarding = false', () {
      final profile = UserProfile(id: 'u-1', createdAt: now);

      expect(profile.interestCategories, isEmpty);
      expect(profile.foodAllergies, isEmpty);
      expect(profile.preferredFoods, isEmpty);
      expect(profile.hasCompletedOnboarding, isFalse);
      expect(profile.targetCalories, isNull); // null when body info is missing
    });

    // ─── fromJson ──────────────────────────────────────────────────

    group('fromJson', () {
      test('parses all fields correctly', () {
        final json = {
          'id': 'u-2',
          'age': 28,
          'gender': 'female',
          'height_cm': 165.0,
          'weight_kg': 58.0,
          'religion': 'none',
          'nationality': 'Korean',
          'vegetarian_type': 'lacto_ovo',
          'interest_categories': ['health', 'diet'],
          'food_allergies': ['peanuts', 'shellfish'],
          'preferred_foods': ['rice', 'kimchi'],
          'has_completed_onboarding': true,
          'created_at': now.toIso8601String(),
          'updated_at': null,
        };

        final profile = UserProfile.fromJson(json);

        expect(profile.id, 'u-2');
        expect(profile.age, 28);
        expect(profile.gender, 'female');
        expect(profile.heightCm, 165.0);
        expect(profile.weightKg, 58.0);
        expect(profile.religion, 'none');
        expect(profile.nationality, 'Korean');
        expect(profile.vegetarianType, 'lacto_ovo');
        expect(profile.interestCategories, ['health', 'diet']);
        expect(profile.foodAllergies, ['peanuts', 'shellfish']);
        expect(profile.preferredFoods, ['rice', 'kimchi']);
        expect(profile.hasCompletedOnboarding, isTrue);
        expect(profile.updatedAt, isNull);
      });

      test('handles missing nullable fields with defaults', () {
        final json = {
          'id': 'u-3',
          'created_at': now.toIso8601String(),
        };

        final profile = UserProfile.fromJson(json);

        expect(profile.age, isNull);
        expect(profile.gender, isNull);
        expect(profile.heightCm, isNull);
        expect(profile.weightKg, isNull);
        expect(profile.interestCategories, isEmpty);
        expect(profile.foodAllergies, isEmpty);
        expect(profile.preferredFoods, isEmpty);
        expect(profile.hasCompletedOnboarding, isFalse);
      });

      test('converts int height_cm and weight_kg to double', () {
        final json = {
          'id': 'u-4',
          'height_cm': 180, // int from JSON
          'weight_kg': 75,  // int from JSON
          'created_at': now.toIso8601String(),
        };

        final profile = UserProfile.fromJson(json);

        expect(profile.heightCm, isA<double>());
        expect(profile.weightKg, isA<double>());
        expect(profile.heightCm, 180.0);
        expect(profile.weightKg, 75.0);
      });
    });

    // ─── toJson ────────────────────────────────────────────────────

    group('toJson', () {
      test('serializes all fields to a Map correctly', () {
        final profile = UserProfile(
          id: 'u-5',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          religion: 'none',
          nationality: 'Korean',
          interestCategories: ['health'],
          foodAllergies: ['gluten'],
          preferredFoods: ['steak'],
          hasCompletedOnboarding: true,
          createdAt: now,
        );

        final result = profile.toJson();

        expect(result['id'], 'u-5');
        expect(result['age'], 30);
        expect(result['gender'], 'male');
        expect(result['height_cm'], 175.0);
        expect(result['weight_kg'], 70.0);
        expect(result['interest_categories'], ['health']);
        expect(result['food_allergies'], ['gluten']);
        expect(result['preferred_foods'], ['steak']);
        expect(result['has_completed_onboarding'], isTrue);
        expect(result.containsKey('created_at'), isTrue);
      });
    });

    // ─── targetCalories (BMR calculation) ─────────────────────────

    group('targetCalories', () {
      test('returns null when age, height, or weight is missing', () {
        final profile = UserProfile(id: 'u-null', createdAt: now);
        expect(profile.targetCalories, isNull);
      });

      test('returns null when only age is provided', () {
        final profile = UserProfile(id: 'u-age', age: 25, createdAt: now);
        expect(profile.targetCalories, isNull);
      });

      test('calculates male BMR correctly (activity multiplier x1.375)', () {
        // BMR(male) = 88.362 + 13.397*70 + 4.799*175 - 5.677*30
        //           = 88.362 + 937.79 + 839.825 - 170.31 = 1695.667
        // TDEE = 1695.667 * 1.375 ≈ 2331.55 → rounded to 2332
        final profile = UserProfile(
          id: 'u-male',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          createdAt: now,
        );

        final bmr = 88.362 + (13.397 * 70) + (4.799 * 175) - (5.677 * 30);
        final expected = (bmr * 1.375).round();

        expect(profile.targetCalories, expected);
      });

      test('calculates female BMR correctly (activity multiplier x1.375)', () {
        // BMR(female) = 447.593 + 9.247*58 + 3.098*165 - 4.330*28
        //             = 447.593 + 536.326 + 511.17 - 121.24 = 1373.849
        // TDEE = 1373.849 * 1.375 ≈ 1889.04 → rounded to 1889
        final profile = UserProfile(
          id: 'u-female',
          age: 28,
          gender: 'female',
          heightCm: 165.0,
          weightKg: 58.0,
          createdAt: now,
        );

        final bmr = 447.593 + (9.247 * 58) + (3.098 * 165) - (4.330 * 28);
        final expected = (bmr * 1.375).round();

        expect(profile.targetCalories, expected);
      });

      test('uses female formula when gender is null', () {
        final profileNoGender = UserProfile(
          id: 'u-ng',
          age: 28,
          heightCm: 165.0,
          weightKg: 58.0,
          createdAt: now,
        );
        final profileFemale = UserProfile(
          id: 'u-f',
          age: 28,
          gender: 'female',
          heightCm: 165.0,
          weightKg: 58.0,
          createdAt: now,
        );

        expect(profileNoGender.targetCalories, profileFemale.targetCalories);
      });

      test('subtracts 300 kcal from TDEE for diet category', () {
        final base = UserProfile(
          id: 'u-base',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          createdAt: now,
        );
        final diet = base.copyWith(interestCategories: ['diet']);

        expect(diet.targetCalories, base.targetCalories! - 300);
      });

      test('adds 300 kcal to TDEE for muscle category', () {
        final base = UserProfile(
          id: 'u-base2',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          createdAt: now,
        );
        final muscle = base.copyWith(interestCategories: ['muscle']);

        expect(muscle.targetCalories, base.targetCalories! + 300);
      });

      test('applies diet adjustment (-300) when both diet and muscle are set', () {
        final base = UserProfile(
          id: 'u-both',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          createdAt: now,
        );
        final both = base.copyWith(interestCategories: ['diet', 'muscle']);

        // diet is checked first with contains(), so -300 is applied
        expect(both.targetCalories, base.targetCalories! - 300);
      });

      test('uses plain TDEE when no diet or muscle category is set', () {
        final profile = UserProfile(
          id: 'u-no-cat',
          age: 30,
          gender: 'male',
          heightCm: 175.0,
          weightKg: 70.0,
          interestCategories: ['health'],
          createdAt: now,
        );

        final bmr = 88.362 + (13.397 * 70) + (4.799 * 175) - (5.677 * 30);
        final expected = (bmr * 1.375).round();

        expect(profile.targetCalories, expected);
      });
    });

    // ─── copyWith ──────────────────────────────────────────────────

    group('copyWith', () {
      test('updates only specified fields', () {
        final original = UserProfile(
          id: 'u-copy',
          age: 25,
          gender: 'male',
          heightCm: 170.0,
          weightKg: 65.0,
          createdAt: now,
          interestCategories: ['health'],
          vegetarianType: 'vegan',
        );

        final updated = original.copyWith(age: 26, weightKg: 63.0);

        expect(updated.id, 'u-copy');      // unchanged
        expect(updated.age, 26);           // updated
        expect(updated.weightKg, 63.0);    // updated
        expect(updated.gender, 'male');    // unchanged
        expect(updated.heightCm, 170.0);   // unchanged
        expect(updated.vegetarianType, 'vegan'); // unchanged
      });

      test('sets vegetarianType to null when clearVegetarianType = true', () {
        final original = UserProfile(
          id: 'u-veg',
          vegetarianType: 'vegan',
          createdAt: now,
        );

        final cleared = original.copyWith(clearVegetarianType: true);

        expect(cleared.vegetarianType, isNull);
      });

      test('preserves vegetarianType when clearVegetarianType = false (default)', () {
        final original = UserProfile(
          id: 'u-veg2',
          vegetarianType: 'lacto_ovo',
          createdAt: now,
        );

        final copy = original.copyWith();

        expect(copy.vegetarianType, 'lacto_ovo');
      });
    });

    // ─── Round-trip: fromJson → toJson ─────────────────────────────

    test('fromJson → toJson round-trip preserves key fields', () {
      final json = {
        'id': 'u-round',
        'age': 32,
        'gender': 'male',
        'height_cm': 178.0,
        'weight_kg': 75.0,
        'interest_categories': ['health', 'muscle'],
        'food_allergies': <dynamic>[],
        'preferred_foods': <dynamic>[],
        'has_completed_onboarding': true,
        'created_at': now.toIso8601String(),
      };

      final profile = UserProfile.fromJson(json);
      final result = profile.toJson();

      expect(result['id'], 'u-round');
      expect(result['age'], 32);
      expect(result['interest_categories'], ['health', 'muscle']);
      expect(result['has_completed_onboarding'], isTrue);
    });
  });
}
