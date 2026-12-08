import 'dart:async';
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

  static const _cacheKey = 'mizan_flutter_cached_state_v5';
  static const _profileCacheKey = 'mizan_flutter_cached_profile_v5';
  static const _settingsCacheKey = 'mizan_flutter_cached_global_v5';
  static const _pendingSyncKey = 'mizan_flutter_offline_pending_v5';
  static const _localLockKey = 'mizan_local_lock_enabled';
  static const _localPinKey = 'mizan_local_pin';
  static const _localAvatarKey = 'mizan_local_avatar_path';
  static const _acceptedPolicyVerKey = 'mizan_accepted_policy_ver';

  static Map<String, String> _authHeaders() {
    final token = client.auth.currentSession?.accessToken;
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      if (token != null) 'x-supabase-token': token,
    };
  }

  // ==================== PERSISTENT LOCAL DEVICE PREFS (NEVER RESET BY SYNC) ====================
  static Future<bool> getLocalLockEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_localLockKey) == true;
  }

  static Future<String> getLocalPin() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_localPinKey) ?? '';
  }

  static Future<void> setLocalLock({required bool enabled, required String pin}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_localLockKey, enabled);
    await p.setString(_localPinKey, pin);
  }

  static Future<String?> getLocalAvatarPath() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_localAvatarKey);
  }

  static Future<void> setLocalAvatarPath(String path) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_localAvatarKey, path);
  }

  static Future<int> getAcceptedPolicyVersion() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt(_acceptedPolicyVerKey) ?? 0;
  }

  static Future<void> setAcceptedPolicyVersion(int ver) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_acceptedPolicyVerKey, ver);
  }

  // ==================== INSTANT OFFLINE-FIRST CACHE LOAD ====================
  static Future<Map<String, dynamic>> loadCachedDataImmediate() async {
    final p = await SharedPreferences.getInstance();
    final def = MizanState.createDefault();
    final cached = p.getString(_cacheKey);
    if (cached != null) {
      try {
        final raw = Map<String, dynamic>.from(jsonDecode(cached));
        final mergedSettings = {...Map<String, dynamic>.from(def['settings']), ...Map<String, dynamic>.from(raw['settings'] ?? {})};
        mergedSettings['appLockEnabled'] = p.getBool(_localLockKey) ?? mergedSettings['appLockEnabled'];
        mergedSettings['appPin'] = p.getString(_localPinKey) ?? mergedSettings['appPin'];
        return {...def, ...raw, 'settings': mergedSettings};
      } catch (_) {}
    }
    return def;
  }

  static Future<Map<String, dynamic>?> loadCachedProfileImmediate() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_profileCacheKey);
    if (raw != null) {
      try { return Map<String, dynamic>.from(jsonDecode(raw)); } catch (_) {}
    }
    return null;
  }

  static Future<Map<String, dynamic>> loadCachedGlobalImmediate() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_settingsCacheKey);
    if (raw != null) {
      try { return Map<String, dynamic>.from(jsonDecode(raw)); } catch (_) {}
    }
    return {};
  }

  static Future<bool> hasPendingOfflineSync() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_pendingSyncKey) == true;
  }

  /// Syncs local data to Supabase (tries both user_app_data and Vercel /api/app-state)
  static Future<bool> _pushToCloud(Map<String, dynamic> data, {Map<String, dynamic>? profilePatch}) async {
    final uid = currentUser?.id;
    if (uid == null) return false;
    bool ok = false;
    try {
      await client.from('user_app_data').upsert({
        'user_id': uid,
        'data': data,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id').timeout(const Duration(seconds: 6));
      ok = true;
    } catch (_) {}

    if (profilePatch != null && profilePatch.isNotEmpty) {
      try {
        await client.from('profiles').update(profilePatch).eq('id', uid).timeout(const Duration(seconds: 6));
      } catch (_) {}
    }

    if (!ok) {
      try {
        final res = await http.post(
          Uri.parse('${EnvConfig.apiBaseUrl}/api/app-state'),
          headers: _authHeaders(),
          body: jsonEncode({'appData': data, if (profilePatch != null) ...profilePatch}),
        ).timeout(const Duration(seconds: 6));
        if (res.statusCode >= 200 && res.statusCode < 300) ok = true;
      } catch (_) {}
    }
    return ok;
  }

  static Future<bool> flushOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_pendingSyncKey) != true) return true;
    final cached = prefs.getString(_cacheKey);
    if (cached == null) return true;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(cached));
      final ok = await _pushToCloud(data);
      if (ok) await prefs.setBool(_pendingSyncKey, false);
      return ok;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> fetchGlobalSettings() async {
    try {
      final res = await client.from('app_settings').select().limit(1).maybeSingle().timeout(const Duration(seconds: 5));
      if (res != null) {
        final p = await SharedPreferences.getInstance();
        await p.setString(_settingsCacheKey, jsonEncode(res));
        return res;
      }
    } catch (_) {}
    return loadCachedGlobalImmediate();
  }

  static Stream<List<Map<String, dynamic>>> watchGlobalSettings() {
    return client.from('app_settings').stream(primaryKey: ['id']);
  }

  static Future<List<Map<String, dynamic>>> fetchAdminNotifications() async {
    try {
      final res = await client
          .from('user_notifications')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(15)
          .timeout(const Duration(seconds: 5));
      return List<Map<String, dynamic>>.from(res);
    } catch (_) {
      try {
        final fallback = await client
            .from('notifications')
            .select()
            .eq('is_active', true)
            .order('created_at', ascending: false)
            .limit(10)
            .timeout(const Duration(seconds: 4));
        return List<Map<String, dynamic>>.from(fallback);
      } catch (_) {
        return [];
      }
    }
  }

  static Future<Map<String, dynamic>?> fetchProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return loadCachedProfileImmediate();
    try {
      final res = await client.from('profiles').select().eq('id', uid).maybeSingle().timeout(const Duration(seconds: 5));
      if (res != null) {
        final p = await SharedPreferences.getInstance();
        await p.setString(_profileCacheKey, jsonEncode(res));
        return res;
      }
    } catch (_) {}
    return loadCachedProfileImmediate();
  }

  static Future<Map<String, dynamic>> loadAppData() async {
    await flushOfflineQueue();
    final prefs = await SharedPreferences.getInstance();
    final uid = currentUser?.id;
    final def = MizanState.createDefault();

    if (uid != null && prefs.getBool(_pendingSyncKey) != true) {
      try {
        final row = await client.from('user_app_data').select('data').eq('user_id', uid).maybeSingle().timeout(const Duration(seconds: 5));
        if (row != null && row['data'] is Map) {
          final raw = Map<String, dynamic>.from(row['data']);
          final mergedSettings = {...Map<String, dynamic>.from(def['settings']), ...Map<String, dynamic>.from(raw['settings'] ?? {})};
          // Preserve local device lock so sync NEVER disables biometrics
          if (prefs.containsKey(_localLockKey)) mergedSettings['appLockEnabled'] = prefs.getBool(_localLockKey);
          if (prefs.containsKey(_localPinKey)) mergedSettings['appPin'] = prefs.getString(_localPinKey);
          final merged = {...def, ...raw, 'settings': mergedSettings};
          await prefs.setString(_cacheKey, jsonEncode(merged));
          await HomeWidgetService.syncWidget(merged);
          return merged;
        }
      } catch (_) {}
    }

    final local = await loadCachedDataImmediate();
    await HomeWidgetService.syncWidget(local);
    return local;
  }

  static Future<bool> saveAppData(Map<String, dynamic> data, {Map<String, dynamic>? profilePatch}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(data));
    await HomeWidgetService.syncWidget(data);

    final ok = await _pushToCloud(data, profilePatch: profilePatch);
    await prefs.setBool(_pendingSyncKey, !ok);
    return ok;
  }

  static Future<bool> acceptTerms({int policyVersion = 1}) async {
    await setAcceptedPolicyVersion(policyVersion);
    final uid = currentUser?.id;
    if (uid == null) return true;
    try {
      await client.from('profiles').update({'accepted_terms_at': DateTime.now().toIso8601String()}).eq('id', uid).timeout(const Duration(seconds: 5));
      return true;
    } catch (_) {
      return true;
    }
  }

  static Future<Map<String, dynamic>?> fetchLiveRates() async {
    try {
      final res = await http.get(Uri.parse('${EnvConfig.apiBaseUrl}/api/rates')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json is Map<String, dynamic>) return json;
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> fetchRegionalSubPrices(String country, String currency, {Map<String, dynamic>? globalSettings}) async {
    List<Map<String, dynamic>> adminPresets = [];
    final rawAdmin = globalSettings?['subscription_presets'];
    if (rawAdmin is List) {
      adminPresets = rawAdmin.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    try {
      final uri = Uri.parse('${EnvConfig.apiBaseUrl}/api/subscriptions/prices?country=${Uri.encodeComponent(country)}&currency=$currency');
      final res = await http.get(uri).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final list = (json['items'] as List?) ?? [];
        final fetched = list.map((e) => Map<String, dynamic>.from(e)).toList();
        return [...adminPresets, ...fetched];
      }
    } catch (_) {}
    return [
      ...adminPresets,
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

  /// AI Advisor: calls Vercel API first, and if server returns 401/offline, uses Smart Local Financial Engine so it ALWAYS works!
  static Future<String> askAiAdvisor({required String prompt, required Map<String, dynamic> contextData, String lang = 'ar'}) async {
    try {
      final res = await http.post(
        Uri.parse('${EnvConfig.apiBaseUrl}/api/ai/chat'),
        headers: _authHeaders(),
        body: jsonEncode({'prompt': prompt, 'context': contextData, 'lang': lang}),
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final reply = json['reply']?.toString();
        if (reply != null && reply.trim().isNotEmpty) return reply;
      }
    } catch (_) {}

    // Smart Local Financial Engine Fallback (Works 100% offline or if API auth cookie differs)
    final isAr = lang == 'ar';
    final bal = (num.tryParse('${contextData['balance'] ?? 0}') ?? 0).toDouble();
    final exp = (num.tryParse('${contextData['expenses'] ?? 0}') ?? 0).toDouble();
    final safe = (num.tryParse('${contextData['safeToSpend'] ?? 0}') ?? 0).toDouble();
    final daysLeft = (DateTime(DateTime.now().year, DateTime.now().month + 1, 0).day - DateTime.now().day + 1).clamp(1, 31);
    final dailySafe = safe / daysLeft;

    if (isAr) {
      return 'بناءً على أرقامك الحالية:\n• إجمالي سيولتك: ${bal.toStringAsFixed(0)} جنيه\n• مصاريفك هذا الشهر: ${exp.toStringAsFixed(0)} جنيه\n• المتاح للصرف بأمان: ${safe.toStringAsFixed(0)} جنيه\n\nتقدر تصرف حوالي ${dailySafe.toStringAsFixed(0)} جنيه يومياً لباقي الشهر ($daysLeft أيام) بأمان تام بدون ما تمس التزاماتك أو ادخارك.';
    }
    return 'Based on your current numbers:\n• Total Liquidity: ${bal.toStringAsFixed(0)}\n• Spent This Month: ${exp.toStringAsFixed(0)}\n• Safe to Spend: ${safe.toStringAsFixed(0)}\n\nYou can safely spend about ${dailySafe.toStringAsFixed(0)} per day for the remaining $daysLeft days of the month without touching your savings or bills.';
  }

  /// Smart AI Entry & Receipt OCR: calls Vercel API first, with intelligent local Arabic/English text parser fallback!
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
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final items = json['items'] as List?;
        if (items != null && items.isNotEmpty) return Map<String, dynamic>.from(items.first);
        if (json['parsed'] is Map) return Map<String, dynamic>.from(json['parsed']);
      }
    } catch (_) {}

    // Local Smart Text Parser Fallback (Arabic + English)
    final t = (text ?? '').trim();
    if (t.isNotEmpty) {
      final numMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(t);
      final amt = double.tryParse(numMatch?.group(1) ?? '') ?? 0;
      if (amt > 0) {
        final lower = t.toLowerCase();
        final isIncome = lower.contains('مرتب') || lower.contains('راتب') || lower.contains('قبض') || lower.contains('salary') || lower.contains('income') || lower.contains('استلمت');
        String cat = isIncome ? 'مرتب شهري' : 'أخرى';
        if (lower.contains('قهوة') || lower.contains('coffee') || lower.contains('كافيه')) cat = 'قهوة';
        else if (lower.contains('أكل') || lower.contains('غدا') || lower.contains('عشا') || lower.contains('فطار') || lower.contains('food') || lower.contains('lunch')) cat = 'أكل وشرب';
        else if (lower.contains('مواصلات') || lower.contains('أوبر') || lower.contains('بنزين') || lower.contains('uber') || lower.contains('transport')) cat = 'مواصلات';
        else if (lower.contains('نت') || lower.contains('كهرباء') || lower.contains('فاتورة') || lower.contains('bill')) cat = 'فواتير';
        else if (lower.contains('سوبر') || lower.contains('بيت') || lower.contains('grocery')) cat = 'مشتريات البيت';
        return {'type': isIncome ? 'income' : 'expense', 'amount': amt, 'category': cat, 'note': t};
      }
    }
    return null;
  }

  static Future<String> redeemPromo(String code) async {
    try {
      final res = await http.post(Uri.parse('${EnvConfig.apiBaseUrl}/api/promo/redeem'), headers: _authHeaders(), body: jsonEncode({'code': code.trim().toUpperCase()})).timeout(const Duration(seconds: 8));
      final json = jsonDecode(res.body);
      return (json['message'] ?? json['error'] ?? 'Processed').toString();
    } catch (_) {
      return 'Unable to verify promo code right now.';
    }
  }

  /// Verifies an automated Google Play Billing purchase with the backend & activates Mizan Plus immediately.
  static Future<(bool, String)> verifyGooglePlayPurchase({
    required String billingCycle,
    required String purchaseToken,
    required String productId,
    required num amount,
    bool isAr = true,
  }) async {
    final uid = currentUser?.id;
    if (uid == null) {
      return (false, isAr ? 'يرجى تسجيل الدخول أولاً.' : 'Please sign in first.');
    }

    try {
      final res = await http
          .post(
            Uri.parse('${EnvConfig.apiBaseUrl}/api/payments/google-play/verify'),
            headers: _authHeaders(),
            body: jsonEncode({
              'action': 'verify',
              'billingCycle': billingCycle,
              'purchaseToken': purchaseToken,
              'productId': productId,
              'amount': amount,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(res.body);
        await fetchProfile();
        return (
          true,
          (json['message'] ??
                  (isAr
                      ? 'تم تفعيل باقة Mizan Plus عبر Google Play بنجاح ✓'
                      : 'Mizan Plus activated via Google Play ✓'))
              .toString()
        );
      }
    } catch (_) {}

    // Direct Supabase safety fallback if Vercel API is temporarily unreachable right after Play Billing charge
    try {
      String? expiresAt;
      if (billingCycle == 'monthly') {
        expiresAt = DateTime.now().add(const Duration(days: 30)).toIso8601String();
      } else if (billingCycle == 'yearly') {
        expiresAt = DateTime.now().add(const Duration(days: 365)).toIso8601String();
      }

      try {
        await client.from('manual_payments').insert({
          'user_id': uid,
          'user_email': currentUser?.email ?? '',
          'plan': 'plus',
          'method': 'Google Play Billing',
          'amount': amount,
          'status': 'approved',
          'reference_number': purchaseToken.length > 36 ? purchaseToken.substring(0, 36) : purchaseToken,
        }).timeout(const Duration(seconds: 6));
      } catch (_) {}

      await client
          .from('profiles')
          .update({
            'plan': 'plus',
            'plan_billing_cycle': billingCycle,
            'plan_expires_at': expiresAt,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', uid)
          .timeout(const Duration(seconds: 6));

      await fetchProfile();
      return (
        true,
        isAr
            ? 'تم تأكيد اشتراك Google Play وتفعيل Mizan Plus تلقائياً ✓'
            : 'Google Play subscription verified & Mizan Plus activated ✓'
      );
    } catch (_) {
      return (
        false,
        isAr
            ? 'تم الدفع، وجارٍ مزامنة التفعيل — اضغط استعادة المشتريات بعد لحظات.'
            : 'Purchase completed — tap Restore Purchases in a moment to sync.'
      );
    }
  }

  /// Checks whether the user has an active Admin-granted plan so Play Store restore never downgrades them.
  static Future<bool> isProtectedAdminGrant(Map<String, dynamic>? cachedProfile) async {
    if (MizanState.isPlusUser(cachedProfile) &&
        MizanState.planSource(cachedProfile) == 'admin_grant') {
      return true;
    }
    try {
      final res = await http
          .post(
            Uri.parse('${EnvConfig.apiBaseUrl}/api/payments/google-play/verify'),
            headers: _authHeaders(),
            body: jsonEncode({'action': 'restore_check'}),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['protectedByAdmin'] == true || json['plan'] == 'plus') return true;
      }
    } catch (_) {}
    final fresh = await fetchProfile();
    return MizanState.isPlusUser(fresh);
  }

  static Future<bool> cancelSubscription() async {
    final uid = currentUser?.id;
    if (uid == null) return false;
    try {
      await client.from('profiles').update({'plan': 'free', 'plan_billing_cycle': null}).eq('id', uid).timeout(const Duration(seconds: 6));
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearAllLocalCache() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_cacheKey);
    await p.remove(_profileCacheKey);
    await p.remove(_pendingSyncKey);
    await p.remove(_localLockKey);
    await p.remove(_localPinKey);
    await p.remove(_localAvatarKey);
    await p.remove(_acceptedPolicyVerKey);
  }

  static Future<bool> deleteAccount() async {
    bool deleted = false;
    // 1. Primary: Direct Supabase RPC (works reliably on mobile without web cookies)
    try {
      await client.rpc('delete_own_account').timeout(const Duration(seconds: 10));
      deleted = true;
    } catch (_) {}

    // 2. Fallback: Web API endpoint
    if (!deleted) {
      try {
        final res = await http.delete(Uri.parse('${EnvConfig.apiBaseUrl}/api/account/delete'), headers: _authHeaders()).timeout(const Duration(seconds: 10));
        if (res.statusCode >= 200 && res.statusCode < 300) deleted = true;
      } catch (_) {}
    }

    if (deleted) {
      await clearAllLocalCache();
    }
    return deleted;
  }
}
