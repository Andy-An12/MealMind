import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/food_log.dart';
import '../services/supabase_service.dart';
import '../services/claude_service.dart';
import 'auth_provider.dart';
import 'profile_provider.dart';

// ─── Food Logs Provider ──────────────────────────────────────────

final foodLogsProvider =
    FutureProvider.autoDispose<List<FoodLog>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];

  final service = SupabaseService.instance;
  return service.getFoodLogs(user.id);
});

// ─── Today's Food Logs Provider ──────────────────────────────────

final todaysFoodLogsProvider =
    FutureProvider.autoDispose<List<FoodLog>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];

  final service = SupabaseService.instance;
  return service.getTodayFoodLogs(user.id);
});

// ─── Recommendations Provider ────────────────────────────────────

final recommendationsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return {};

  final profileAsync = ref.watch(profileNotifierProvider);
  final profile = profileAsync.valueOrNull;
  if (profile == null) return {};

  final service = SupabaseService.instance;
  final recentLogs = await service.getRecentFoodLogs(user.id);

  final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
  final claude = ClaudeService(apiKey);
  return claude.getRecommendations(profile, recentLogs);
});

// ─── Food Log Notifier ───────────────────────────────────────────

class FoodLogNotifier extends StateNotifier<AsyncValue<List<FoodLog>>> {
  final Ref _ref;

  FoodLogNotifier(this._ref) : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    final user = _ref.read(currentUserProvider);
    if (user == null) {
      state = const AsyncValue.data([]);
      return;
    }
    try {
      final service = SupabaseService.instance;
      final logs = await service.getFoodLogs(user.id);
      state = AsyncValue.data(logs);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> reload() => _load();

  Future<FoodLog> addLog(FoodLog log) async {
    try {
      final service = SupabaseService.instance;
      final saved = await service.addFoodLog(log);
      state = AsyncValue.data([saved, ...state.valueOrNull ?? []]);
      _ref.invalidate(foodLogsProvider);
      _ref.invalidate(todaysFoodLogsProvider);
      return saved;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> deleteLog(String id) async {
    try {
      final service = SupabaseService.instance;
      await service.deleteFoodLog(id);
      final updated =
          state.valueOrNull?.where((l) => l.id != id).toList() ?? [];
      state = AsyncValue.data(updated);
      _ref.invalidate(foodLogsProvider);
      _ref.invalidate(todaysFoodLogsProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final foodLogNotifierProvider =
    StateNotifierProvider<FoodLogNotifier, AsyncValue<List<FoodLog>>>(
        (ref) => FoodLogNotifier(ref));

// ─── Today's Calorie Provider ────────────────────────────────────

final todaysCaloriesProvider = Provider.autoDispose<int>((ref) {
  final logsAsync = ref.watch(todaysFoodLogsProvider);
  final logs = logsAsync.valueOrNull ?? [];
  return logs.fold(0, (sum, log) => sum + (log.calories ?? 0));
});
