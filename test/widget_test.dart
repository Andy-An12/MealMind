// Widget integration tests require Supabase and .env initialisation.
// The project currently focuses on unit tests — see the files below:
//
//   test/models/food_log_test.dart             — FoodLog serialisation & copyWith
//   test/models/user_profile_test.dart         — UserProfile serialisation & BMR calculation
//   test/providers/food_log_provider_test.dart — todaysCaloriesProvider
//   test/services/claude_service_test.dart     — ClaudeService with HTTP mocking
//
// When adding widget integration tests, use ProviderScope.overrides to replace
// the Supabase-backed providers with mock implementations.

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('placeholder — see test/ subdirectories for unit tests', () {
    expect(true, isTrue);
  });
}
