import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';
import 'auth_provider.dart';

// ─── User Profile Provider ───────────────────────────────────────

final userProfileProvider =
    FutureProvider.autoDispose<UserProfile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final service = SupabaseService.instance;
  return service.getUserProfile(user.id);
});

// ─── Profile Notifier ────────────────────────────────────────────

class ProfileNotifier extends StateNotifier<AsyncValue<UserProfile?>> {
  final Ref _ref;

  ProfileNotifier(this._ref) : super(const AsyncValue.loading()) {
    // Reload profile whenever auth state changes (including OAuth login)
    _ref.listen(authStateProvider, (_, next) {
      _load();
    });
    _load();
  }

  Future<void> _load() async {
    final user = _ref.read(currentUserProvider);
    if (user == null) {
      state = const AsyncValue.data(null);
      return;
    }
    try {
      final service = SupabaseService.instance;
      var profile = await service.getUserProfile(user.id);
      profile ??= await service.createUserProfile(user.id);
      state = AsyncValue.data(profile);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> reload() => _load();

  Future<void> updateProfile(UserProfile profile) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) return;

    try {
      final service = SupabaseService.instance;
      final updated = await service.updateUserProfile(user.id, profile);
      state = AsyncValue.data(updated);
      // Invalidate the futureProvider so it refetches
      _ref.invalidate(userProfileProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> completeOnboarding({
    required List<String> categories,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? religion,
    String? nationality,
    required List<String> allergies,
    required List<String> preferredFoods,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final updated = current.copyWith(
      interestCategories: categories,
      age: age,
      gender: gender,
      heightCm: heightCm,
      weightKg: weightKg,
      religion: religion,
      nationality: nationality,
      foodAllergies: allergies,
      preferredFoods: preferredFoods,
      hasCompletedOnboarding: true,
    );

    await updateProfile(updated);
  }
}

final profileNotifierProvider =
    StateNotifierProvider<ProfileNotifier, AsyncValue<UserProfile?>>(
        (ref) => ProfileNotifier(ref));
