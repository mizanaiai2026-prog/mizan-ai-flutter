import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../models/mizan_state.dart';
import 'home_widget_service.dart';

class MizanBackend {
  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser {
    try {
      return client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static const _cacheKey = 'mizan_flutter_cached_state_v4';
  static const _pendingSyncKey = 'mizan_flutter_offline_pending_v4';

  static Map<String, String> _authHeaders() {
    final token = client.auth.currentSession?.accessToken;
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<bool> hasPendingOfflineSync() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_pendingSyncKey) == true;
  }

  /// Try flushing queued offline changes to Supabase automatically
  static Future<bool> flushOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_pendingSyncKey) != true) return true;
    final cached = prefs.getString(_cacheKey);
    final uid = currentUser?.id;
    if (cached == null || uid == null) return false;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(cached));
      await client.from('user_app_data').upsert({
        'user_id': uid,
        'data': data,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id');
      await prefs.setBool(_pendingSyncKey, false);
      return true;
    } catch (_) {
      return false;
    }
  }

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

  static Future<List<Map<String, dynamic>>> fetchAdminNotifications() async {
    try {
      final res = await client.from('notifications').select().eq('is_active', true).order('created_at', ascending: false).limit(10);
      return List<Map<String, dynamic>>.from(res);
    } catch (_) {
      return [];
    }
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
    await flushOfflineQueue();
    final prefs = await SharedPreferences.getInstance();
    final uid = currentUser?.id;
    final def = MizanState.createDefault();

    if (uid != null && prefs.getBool(_pendingSyncKey) != true) {
      try {
        final row = await client.from('user_app_data').select('data').eq('user_id', uid).maybeSingle();
        if (row != null && row['data'] is Map) {
          final raw = Map<String, dynamic>.from(row['data']);
          final mergedSettings = {...Map<String, dynamic>.from(def['settings']), ...Map<String, dynamic>.from(raw['settings'] ?? {})};
          final merged = {...def, ...raw, 'settings': mergedSettings};
          await prefs.setString(_cacheKey, jsonEncode(merged));
          await HomeWidgetService.syncWidget(merged);
          return merged;
        }
      } catch (_) {}
    }

    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        final raw = Map<String, dynamic>.from(jsonDecode(cached));
        final mergedSettings = {...Map<String, dynamic>.from(def['settings']), ...Map<String, dynamic>.from(raw['settings'] ?? {})};
        final merged = {...def, ...raw, 'settings': mergedSettings};
        await HomeWidgetService.syncWidget(merged);
        return merged;
      } catch (_) {}
    }
    return def;
  }

  /// Offline-First Save: always saves locally + updates Home Widget, queues sync if offline!
  static Future<bool> saveAppData(Map<String, dynamic> data, {Map<String, dynamic>? profilePatch}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(data));
    await HomeWidgetService.syncWidget(data);

    final uid = currentUser?.id;
    if (uid == null) return false;
    try {
      await client.from('user_app_data').upsert({
        'user_id': uid,
        'data': data,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id');
      if (profilePatch != null && profilePatch.isNotEmpty) {
        await client.from('profiles').update(profilePatch).eq('id', uid);
      }
      await prefs.setBool(_pendingSyncKey, false);
      return true;
    } catch (_) {
      await prefs.setBool(_pendingSyncKey, true);
      return false;
    }
  }

  static Future<bool> acceptTerms() async {
    final uid = currentUser?.id;
    if (uid == null) return false;
    try {
      await client.from('profiles').update({'accepted_terms_at': DateTime.now().toIso8601String()}).eq('id', uid);
      return true;
    } catch (_) {
      return false;
    }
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
      final uri = Uri.parse('${EnvConfig.apiBaseUrl}/api/subscriptions/prices?country=${Uri.encodeComponent(country)}&currency=$currency');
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

  static Future<String> askAiAdvisor({required String prompt, required Map<String, dynamic> contextData, String lang = 'ar'}) async {
    try {
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/ai/chat'),
        headers: _authHeaders(),
        body: jsonEncode({'prompt': prompt, 'context': contextData, 'lang': lang}),
      );
      final json = jsonDecode(res.body);
      return (json['reply'] ?? json['error'] ?? 'تعذر الاتصال بالمستشار الذكي').toString();
    } catch (_) {
      return 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.';
    }
  }

  static Future<Map<String, dynamic>?> parseAiEntry({String? text, String? imageBase64, String lang = 'ar'}) async {
    try {
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/ai/parse'),
        headers: _authHeaders(),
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
        if (items != null && items.isNotEmpty) return Map<String, dynamic>.from(items.first);
        if (json['parsed'] is Map) return Map<String, dynamic>.from(json['parsed']);
      }
    } catch (_) {}
    return null;
  }

  static Future<String> redeemPromo(String code) async {
    try {
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/promo/redeem'),
        headers: _authHeaders(),
        body: jsonEncode({'code': code.trim().toUpperCase()}),
      );
      final json = jsonDecode(res.body);
      return (json['message'] ?? json['error'] ?? 'تمت المعالجة').toString();
    } catch (_) {
      return 'تعذر التحقق من الكود الآن.';
    }
  }

  static Future<String> submitPaymentRequest({required String cycle, required num amount, required String reference}) async {
    final uid = currentUser?.id;
    if (uid == null) return 'سجّل الدخول أولاً';
    try {
      await client.from('payment_requests').insert({
        'user_id': uid,
        'method': 'طلب اشتراك ($cycle)',
        'amount': amount,
        'billing_cycle': cycle,
        'reference_number': reference,
        'status': 'pending',
      });
      return 'تم إرسال طلب الترقية بنجاح! سيتم مراجعته وتفعيله من الإدارة قريباً ✓';
    } catch (_) {
      return 'تعذر إرسال الطلب الآن. حاول مرة أخرى.';
    }
  }

  static Future<bool> cancelSubscription() async {
    final uid = currentUser?.id;
    if (uid == null) return false;
    try {
      await client.from('profiles').update({'plan': 'free', 'plan_billing_cycle': null}).eq('id', uid);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteAccount() async {
    try {
      final res = await http.delete(Uri.parse('${EnvConfig.apiBaseUrl}/api/account/delete'), headers: _authHeaders());
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }
}
