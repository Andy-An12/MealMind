import 'dart:io';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../models/food_log.dart';

class SupabaseService {
  final SupabaseClient _client;

  SupabaseService(this._client);

  static SupabaseService get instance =>
      SupabaseService(Supabase.instance.client);

  // ─── User Profile ───────────────────────────────────────────────

  Future<UserProfile?> getUserProfile(String userId) async {
    final response = await _client
        .from('user_profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return UserProfile.fromJson(response);
  }

  Future<UserProfile> updateUserProfile(
      String userId, UserProfile profile) async {
    final data = profile.toUpdateJson();
    final response = await _client
        .from('user_profiles')
        .update(data)
        .eq('id', userId)
        .select()
        .single();

    return UserProfile.fromJson(response);
  }

  Future<UserProfile> createUserProfile(String userId) async {
    final response = await _client
        .from('user_profiles')
        .insert({'id': userId})
        .select()
        .single();

    return UserProfile.fromJson(response);
  }

  // ─── Food Logs ──────────────────────────────────────────────────

  Future<FoodLog> addFoodLog(FoodLog log) async {
    final response = await _client
        .from('food_logs')
        .insert(log.toInsertJson())
        .select()
        .single();

    return FoodLog.fromJson(response);
  }

  Future<List<FoodLog>> getFoodLogs(
    String userId, {
    int limit = 20,
    int offset = 0,
    DateTime? date,
  }) async {
    var query =
        _client.from('food_logs').select().eq('user_id', userId);

    if (date != null) {
      final start = DateTime(date.year, date.month, date.day);
      final end = start.add(const Duration(days: 1));
      query = query
          .gte('logged_at', start.toIso8601String())
          .lt('logged_at', end.toIso8601String());
    }

    final response = await query
        .order('logged_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (response as List<dynamic>)
        .map((e) => FoodLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<FoodLog>> getTodayFoodLogs(String userId) async {
    return getFoodLogs(userId, date: DateTime.now());
  }

  Future<List<FoodLog>> getRecentFoodLogs(String userId,
      {int days = 7}) async {
    final since = DateTime.now().subtract(Duration(days: days));
    final response = await _client
        .from('food_logs')
        .select()
        .eq('user_id', userId)
        .gte('logged_at', since.toIso8601String())
        .order('logged_at', ascending: false);

    return (response as List<dynamic>)
        .map((e) => FoodLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteFoodLog(String id) async {
    await _client.from('food_logs').delete().eq('id', id);
  }

  // ─── Recommendations ────────────────────────────────────────────

  Future<Map<String, dynamic>> addRecommendation(
      Map<String, dynamic> rec) async {
    final response = await _client
        .from('recommendations')
        .insert(rec)
        .select()
        .single();

    return response;
  }

  Future<List<Map<String, dynamic>>> getRecommendations(
    String userId, {
    int limit = 10,
  }) async {
    final response = await _client
        .from('recommendations')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);

    return (response as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .toList();
  }

  // ─── Storage ────────────────────────────────────────────────────

  Future<String> uploadFoodImage(
      String userId, Uint8List imageBytes, String fileName) async {
    final path = '$userId/$fileName';
    await _client.storage
        .from('food-images')
        .uploadBinary(path, imageBytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'));

    final url =
        _client.storage.from('food-images').getPublicUrl(path);
    return url;
  }

  Future<String> uploadFoodImageFile(
      String userId, File imageFile) async {
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path = '$userId/$fileName';
    await _client.storage
        .from('food-images')
        .upload(path, imageFile,
            fileOptions: const FileOptions(contentType: 'image/jpeg'));

    final url =
        _client.storage.from('food-images').getPublicUrl(path);
    return url;
  }
}
