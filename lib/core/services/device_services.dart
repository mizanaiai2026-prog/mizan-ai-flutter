import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:home_widget/home_widget.dart';
import 'package:local_auth/local_auth.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../config/app_config.dart';
import '../models/finance_engine.dart';

class BiometricAuthService {
  BiometricAuthService._();
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isSupported() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      return canCheck || supported;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(bool isAr) async {
    try {
      return await _auth.authenticate(
        localizedReason: isAr
            ? 'افتح قفل ميزان AI لحماية بياناتك المالية'
            : 'Unlock Mizan AI to view your financial balance',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

class LocalAlertService {
  LocalAlertService._();
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {}
  }

  static Future<void> syncDailyReminder({
    required bool enabled,
    required int hour,
    required bool isAr,
  }) async {
    await initialize();
    try {
      await _plugin.cancel(101);
      if (!enabled) return;

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour.clamp(0, 23),
        0,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'mizan_daily_channel',
          'Mizan Daily Reminders',
          channelDescription: 'Daily expense logging reminder',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );

      await _plugin.zonedSchedule(
        101,
        isAr ? 'ميزان AI · سجّل مصاريف اليوم ⚡' : 'Mizan AI · Daily Check-in ⚡',
        isAr
            ? 'ثوانٍ معدودة لتسجيل مصروفاتك تحافظ على دقة رصيدك المتاح للصرف.'
            : 'Log today\'s expenses in seconds to keep your Safe-to-Spend accurate.',
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  static Future<void> triggerBudgetAlert({
    required String categoryLabel,
    required int percentage,
    required bool isAr,
  }) async {
    await initialize();
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'mizan_budget_alerts',
          'Mizan Budget Alerts',
          channelDescription: 'Category budget threshold alerts',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _plugin.show(
        202,
        isAr ? 'تنبيه سقف الميزانية ⚠️' : 'Budget Cap Alert ⚠️',
        isAr
            ? 'وصلت إلى $percentage% من السقف المحدد لبند "$categoryLabel".'
            : 'You have reached $percentage% of your "$categoryLabel" budget cap.',
        details,
      );
    } catch (_) {}
  }
}

class AndroidWidgetSync {
  AndroidWidgetSync._();

  static Future<void> updateWidgets(Map<String, dynamic> state) async {
    try {
      final isAr = (state['lang'] ?? 'ar') == 'ar';
      final blurred = state['privacyBlur'] == true;
      final currency = (state['currency'] ?? 'EGP').toString();
      final safe = FinanceEngine.safeToSpend(state);
      final total = FinanceEngine.totalLiquidity(state);
      final streak = FinanceEngine.streakDays(state);

      final safeText = blurred
          ? '••••••'
          : FinanceEngine.formatCurrency(safe, currency, isAr);
      final totalText = blurred
          ? (isAr ? 'الإجمالي: ••••••' : 'Total: ••••••')
          : (isAr
              ? 'الإجمالي: ${FinanceEngine.formatCurrency(total, currency, true)}'
              : 'Total: ${FinanceEngine.formatCurrency(total, currency, false)}');
      final streakText = isAr
          ? '🔥 التزام $streak يوم · اضغط للإضافة'
          : '🔥 $streak-day streak · Tap to add';

      final txs = ((state['transactions'] as List?) ?? const [])
          .whereType<Map>()
          .take(3)
          .toList();

      String formatTxLine(int index) {
        if (index >= txs.length) return index == 0 ? (isAr ? 'لا توجد معاملات بعد' : 'No recent entries') : '';
        final item = txs[index];
        final title = (item['title'] ?? '').toString();
        if (blurred) return '• $title — ••••';
        final amt = FinanceEngine.formatCurrency(
          FinanceEngine.asDouble(item['amount']),
          currency,
          isAr,
        );
        return '• $title — $amt';
      }

      await HomeWidget.saveWidgetData<String>('safe_to_spend', safeText);
      await HomeWidget.saveWidgetData<String>('total_balance', totalText);
      await HomeWidget.saveWidgetData<String>('streak_text', streakText);
      await HomeWidget.saveWidgetData<String>('recent_tx_1', formatTxLine(0));
      await HomeWidget.saveWidgetData<String>('recent_tx_2', formatTxLine(1));
      await HomeWidget.saveWidgetData<String>('recent_tx_3', formatTxLine(2));

      await HomeWidget.updateWidget(androidName: 'MizanWidgetProvider');
      await HomeWidget.updateWidget(androidName: 'MizanRecentWidgetProvider');
    } catch (_) {}
  }
}

class FreeTierAdBanner extends StatefulWidget {
  final bool isPlus;
  final Map<String, dynamic> remoteSettings;

  const FreeTierAdBanner({
    super.key,
    required this.isPlus,
    required this.remoteSettings,
  });

  @override
  State<FreeTierAdBanner> createState() => _FreeTierAdBannerState();
}

class _FreeTierAdBannerState extends State<FreeTierAdBanner> {
  BannerAd? _bannerAd;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _maybeLoadAd();
  }

  @override
  void didUpdateWidget(covariant FreeTierAdBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlus && _bannerAd != null) {
      _bannerAd?.dispose();
      _bannerAd = null;
      _loaded = false;
    } else if (!widget.isPlus && _bannerAd == null) {
      _maybeLoadAd();
    }
  }

  bool get _adsAllowed =>
      widget.remoteSettings['ads_enabled_global'] != false &&
      widget.remoteSettings['ads_banner_enabled'] != false &&
      widget.remoteSettings['ads_enabled'] != false;

  void _maybeLoadAd() {
    if (widget.isPlus) return;
    if (!_adsAllowed) return;

    final remoteUnit =
        (widget.remoteSettings['admob_banner_id'] ?? '').toString().trim();
    final adUnitId = remoteUnit.isNotEmpty
        ? remoteUnit
        : AppConfig.defaultAndroidBannerUnitId;

    try {
      final ad = BannerAd(
        adUnitId: adUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) {
              setState(() => _loaded = true);
            }
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _bannerAd = null;
                _loaded = false;
              });
            }
          },
        ),
      );
      _bannerAd = ad;
      ad.load();
    } catch (_) {}
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isPlus || !_adsAllowed || !_loaded || _bannerAd == null) {
      return const SizedBox.shrink();
    }
    return Container(
      alignment: Alignment.center,
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      margin: const EdgeInsets.only(bottom: 6),
      child: AdWidget(ad: _bannerAd!),
    );
  }
}
