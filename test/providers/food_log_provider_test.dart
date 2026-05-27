import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealmind/models/food_log.dart';
import 'package:mealmind/providers/food_log_provider.dart';

/// Test helper: creates a FoodLog with sensible defaults
FoodLog _makeLog({
  required String id,
  required String foodName,
  int? calories,
  DateTime? loggedAt,
}) {
  final now = DateTime.now();
  return FoodLog(
    id: id,
    userId: 'test-user',
    foodName: foodName,
    calories: calories,
    source: 'manual',
    loggedAt: loggedAt ?? now,
    createdAt: now,
  );
}

void main() {
  group('todaysCaloriesProvider', () {
    test('sums calories from all logs', () async {
      final logs = [
        _makeLog(id: '1', foodName: 'Breakfast', calories: 350),
        _makeLog(id: '2', foodName: 'Lunch',     calories: 600),
        _makeLog(id: '3', foodName: 'Snack',     calories: 150),
      ];

      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith((ref) async => logs),
        ],
      );
      addTearDown(container.dispose);

      // Wait for the FutureProvider to complete
      await container.read(todaysFoodLogsProvider.future);

      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 1100); // 350 + 600 + 150
    });

    test('treats null calories as 0', () async {
      final logs = [
        _makeLog(id: '1', foodName: 'Water',  calories: null),
        _makeLog(id: '2', foodName: 'Coffee', calories: 80),
        _makeLog(id: '3', foodName: 'Fruit',  calories: null),
      ];

      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith((ref) async => logs),
        ],
      );
      addTearDown(container.dispose);

      await container.read(todaysFoodLogsProvider.future);

      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 80);
    });

    test('returns 0 when log list is empty', () async {
      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith((ref) async => <FoodLog>[]),
        ],
      );
      addTearDown(container.dispose);

      await container.read(todaysFoodLogsProvider.future);

      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 0);
    });

    test('returns 0 when all calories are null', () async {
      final logs = [
        _makeLog(id: '1', foodName: 'Water', calories: null),
        _makeLog(id: '2', foodName: 'Tea',   calories: null),
      ];

      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith((ref) async => logs),
        ],
      );
      addTearDown(container.dispose);

      await container.read(todaysFoodLogsProvider.future);

      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 0);
    });

    test('sums correctly for high-calorie foods', () async {
      final logs = [
        _makeLog(id: '1', foodName: 'Steak',      calories: 800),
        _makeLog(id: '2', foodName: 'Pizza',      calories: 1200),
        _makeLog(id: '3', foodName: 'Soda',       calories: 140),
        _makeLog(id: '4', foodName: 'Ice Cream',  calories: 250),
      ];

      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith((ref) async => logs),
        ],
      );
      addTearDown(container.dispose);

      await container.read(todaysFoodLogsProvider.future);

      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 2390); // 800 + 1200 + 140 + 250
    });
  });

  // ─── Loading / error state ─────────────────────────────────────

  group('todaysCaloriesProvider - loading and error states', () {
    test('returns 0 while todaysFoodLogsProvider is still loading', () async {
      final container = ProviderContainer(
        overrides: [
          todaysFoodLogsProvider.overrideWith(
            (ref) => Future.delayed(
              const Duration(seconds: 999),
              () => <FoodLog>[],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Reading before the future completes → valueOrNull is null → returns 0
      final calories = container.read(todaysCaloriesProvider);
      expect(calories, 0);
    });
  });

  // ─── Calorie fold logic unit tests ────────────────────────────

  group('calorie fold logic', () {
    test('fold sums a list of calorie values', () {
      final logs = [
        _makeLog(id: '1', foodName: 'A', calories: 100),
        _makeLog(id: '2', foodName: 'B', calories: 200),
        _makeLog(id: '3', foodName: 'C', calories: 300),
      ];

      final total = logs.fold<int>(0, (sum, log) => sum + (log.calories ?? 0));
      expect(total, 600);
    });

    test('fold treats null calories as 0', () {
      final logs = [
        _makeLog(id: '1', foodName: 'A', calories: 100),
        _makeLog(id: '2', foodName: 'B', calories: null),
        _makeLog(id: '3', foodName: 'C', calories: 50),
      ];

      final total = logs.fold<int>(0, (sum, log) => sum + (log.calories ?? 0));
      expect(total, 150);
    });
  });
}
