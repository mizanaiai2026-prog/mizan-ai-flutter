import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../models/mizan_state.dart';

class MizanBackend {
  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser {
    try {
      return client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static const _cacheKey = 'mizan_flutter_cached_state';

  static Future<Map<String, dynamic>> fetchGlobalSettings() async {
    try {
      final res = await client.from('app_settings').select().limit(1).maybeSingle();
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  static Stream<List<Map<String, dynamic>>> watchGlobalSettings() {
    return client.from('app_settings').stream(primaryKey: ['id']);
  }

  static Future<Map<String, dynamic>?> fetchProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    try {
      return await client.from('profiles').select().eq('id', uid).maybeSingle();
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> loadAppData() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = currentUser?.id;
    if (uid != null) {
      try {
        final row = await client.from('user_app_data').select('data').eq('user_id', uid).maybeSingle();
        if (row != null && row['data'] is Map) {
          final merged = {...MizanState.createDefault(), ...Map<String, dynamic>.from(row['data'])};
          await prefs.setString(_cacheKey, jsonEncode(merged));
          return merged;
        }
      } catch (_) {}
    }
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        return {...MizanState.createDefault(), ...Map<String, dynamic>.from(jsonDecode(cached))};
      } catch (_) {}
    }
    return MizanState.createDefault();
  }

  static Future<void> saveAppData(Map<String, dynamic> data, {Map<String, dynamic>? profilePatch}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(data));
    final uid = currentUser?.id;
    if (uid == null) return;
    try {
      await client.from('user_app_data').upsert({
        'user_id': uid,
        'data': data,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id');
      if (profilePatch != null && profilePatch.isNotEmpty) {
        await client.from('profiles').update(profilePatch).eq('id', uid);
      }
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> fetchLiveRates() async {
    try {
      final res = await http.get(Uri.parse('${EnvConfig.apiBaseUrl}/api/rates'));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json is Map<String, dynamic>) return json;
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> fetchRegionalSubPrices(String country, String currency) async {
    try {
      final uri = Uri.parse(
        '${EnvConfig.apiBaseUrl}/api/subscriptions/prices?country=${Uri.encodeComponent(country)}&currency=$currency',
      );
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final list = (json['items'] as List?) ?? [];
        return list.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [
      {'name': 'Adobe Creative Cloud', 'nameAr': 'أدوبي كريتيف كلاود', 'amount': 450},
      {'name': 'ChatGPT Plus', 'nameAr': 'شات جي بي تي بلس', 'amount': 990},
      {'name': 'Netflix', 'nameAr': 'نتفليكس', 'amount': 165},
      {'name': 'Spotify', 'nameAr': 'سبوتيفاي', 'amount': 70},
      {'name': 'Shahid VIP', 'nameAr': 'شاهد VIP', 'amount': 110},
      {'name': 'YouTube Premium', 'nameAr': 'يوتيوب بريميوم', 'amount': 95},
      {'name': 'Home Internet', 'nameAr': 'إنترنت منزلي', 'amount': 350},
      {'name': 'Gym', 'nameAr': 'اشتراك الجيم', 'amount': 600},
    ];
  }

  static Future<String> askAiAdvisor({
    required String prompt,
    required Map<String, dynamic> contextData,
    String lang = 'ar',
  }) async {
    try {
      final token = client.auth.currentSession?.accessToken;
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/ai/chat'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'prompt': prompt, 'context': contextData, 'lang': lang}),
      );
      final json = jsonDecode(res.body);
      return (json['reply'] ?? json['error'] ?? 'تعذر الاتصال بالمستشار الذكي').toString();
    } catch (_) {
      return 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.';
    }
  }

  static Future<Map<String, dynamic>?> parseAiEntry({
    String? text,
    String? imageBase64,
    String lang = 'ar',
  }) async {
    try {
      final token = client.auth.currentSession?.accessToken;
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/ai/parse'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'text': text ?? '',
          if (imageBase64 != null) 'imageBase64': imageBase64,
          if (imageBase64 != null) 'imageMimeType': 'image/jpeg',
          'lang': lang,
        }),
      );
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final items = json['items'] as List?;
        if (items != null && items.isNotEmpty) {
          return Map<String, dynamic>.from(items.first);
        }
        if (json['parsed'] is Map) {
          return Map<String, dynamic>.from(json['parsed']);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<String> redeemPromo(String code) async {
    try {
      final token = client.auth.currentSession?.accessToken;
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/promo/redeem'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'code': code.trim().toUpperCase()}),
      );
      final json = jsonDecode(res.body);
      return (json['message'] ?? json['error'] ?? 'تمت المعالجة').toString();
    } catch (_) {
      return 'تعذر التحقق من الكود الآن.';
    }
  }
}
