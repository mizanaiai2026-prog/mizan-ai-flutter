import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

class CategorySpec {
  final String id;
  final String labelAr;
  final String labelEn;
  final String emoji;
  final IconData icon;
  final Color color;

  const CategorySpec({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.emoji,
    required this.icon,
    required this.color,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;
}

class RegionalSubscriptionPreset {
  final String code;
  final String nameAr;
  final String nameEn;
  final double defaultEgp;
  final Color brandColor;

  const RegionalSubscriptionPreset({
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.defaultEgp,
    required this.brandColor,
  });

  String name(bool isAr) => isAr ? nameAr : nameEn;
}

class FinanceEngine {
  FinanceEngine._();

  static const List<CategorySpec> expenseCategories = [
    CategorySpec(
      id: 'food',
      labelAr: 'أكل ومشروبات',
      labelEn: 'Food & Drinks',
      emoji: '☕',
      icon: Icons.restaurant_rounded,
      color: MizanColors.royalPrimary,
    ),
    CategorySpec(
      id: 'transport',
      labelAr: 'مواصلات وبنزين',
      labelEn: 'Transport & Fuel',
      emoji: '🚕',
      icon: Icons.directions_car_rounded,
      color: MizanColors.emerald,
    ),
    CategorySpec(
      id: 'shopping',
      labelAr: 'تسوق ومشتريات',
      labelEn: 'Shopping',
      emoji: '🛍️',
      icon: Icons.shopping_bag_rounded,
      color: MizanColors.gold,
    ),
    CategorySpec(
      id: 'bills',
      labelAr: 'فواتير وخدمات',
      labelEn: 'Bills & Utilities',
      emoji: '⚡',
      icon: Icons.bolt_rounded,
      color: MizanColors.violet,
    ),
    CategorySpec(
      id: 'groceries',
      labelAr: 'سوبرماركت والبيت',
      labelEn: 'Groceries & Home',
      emoji: '🛒',
      icon: Icons.local_grocery_store_rounded,
      color: Color(0xFF0EA5E9),
    ),
    CategorySpec(
      id: 'health',
      labelAr: 'صحة وأدوية',
      labelEn: 'Health & Pharmacy',
      emoji: '💊',
      icon: Icons.medical_services_rounded,
      color: MizanColors.rose,
    ),
    CategorySpec(
      id: 'entertainment',
      labelAr: 'ترفيه واشتراكات',
      labelEn: 'Entertainment',
      emoji: '🎬',
      icon: Icons.movie_creation_rounded,
      color: Color(0xFFEC4899),
    ),
    CategorySpec(
      id: 'income',
      labelAr: 'دخل وراتب',
      labelEn: 'Salary & Income',
      emoji: '💰',
      icon: Icons.payments_rounded,
      color: MizanColors.emerald,
    ),
    CategorySpec(
      id: 'other',
      labelAr: 'أخرى',
      labelEn: 'Other',
      emoji: '📌',
      icon: Icons.category_rounded,
      color: Color(0xFF64748B),
    ),
  ];

  static const List<RegionalSubscriptionPreset> subscriptionPresets = [
    RegionalSubscriptionPreset(
      code: 'netflix',
      nameAr: 'نتفليكس (Netflix)',
      nameEn: 'Netflix',
      defaultEgp: 165,
      brandColor: Color(0xFFE50914),
    ),
    RegionalSubscriptionPreset(
      code: 'shahid',
      nameAr: 'شاهد VIP',
      nameEn: 'Shahid VIP',
      defaultEgp: 119,
      brandColor: Color(0xFF00C27C),
    ),
    RegionalSubscriptionPreset(
      code: 'spotify',
      nameAr: 'سبوتيفاي (Spotify)',
      nameEn: 'Spotify',
      defaultEgp: 69,
      brandColor: Color(0xFF1DB954),
    ),
    RegionalSubscriptionPreset(
      code: 'youtube',
      nameAr: 'يوتيوب بريميوم',
      nameEn: 'YouTube Premium',
      defaultEgp: 89,
      brandColor: Color(0xFFFF0000),
    ),
    RegionalSubscriptionPreset(
      code: 'anghami',
      nameAr: 'أنغامي بلس',
      nameEn: 'Anghami Plus',
      defaultEgp: 65,
      brandColor: Color(0xFF9333EA),
    ),
    RegionalSubscriptionPreset(
      code: 'watchit',
      nameAr: 'WATCH IT',
      nameEn: 'WATCH IT',
      defaultEgp: 99,
      brandColor: Color(0xFFF59E0B),
    ),
    RegionalSubscriptionPreset(
      code: 'chatgpt',
      nameAr: 'ChatGPT Plus',
      nameEn: 'ChatGPT Plus',
      defaultEgp: 980,
      brandColor: Color(0xFF10A37F),
    ),
    RegionalSubscriptionPreset(
      code: 'icloud',
      nameAr: 'iCloud+ تخزين',
      nameEn: 'iCloud+ Storage',
      defaultEgp: 45,
      brandColor: Color(0xFF2563EB),
    ),
  ];

  static Map<String, dynamic> createInitialState() {
    return <String, dynamic>{
      'theme': 'light',
      'lang': 'ar',
      'currency': 'EGP',
      'privacyBlur': false,
      'shakeToBlur': true,
      'biometricEnabled': false,
      'backupPin': '',
      'dailyReminderEnabled': true,
      'dailyReminderHour': 21,
      'onboardingCompleted': false,
      'acceptedPolicyVersion': 0,
      'userName': '',
      'monthlySalary': 0.0,
      'salaryDay': 1,
      'autoSalaryEnabled': true,
      'lastSalaryCreditedMonth': '',
      'workDaysPerMonth': 22,
      'workHoursPerDay': 8,
      'savingsTargetMonthly': 0.0,
      'noSpendChallengeDate': '',
      'wallets': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'w_cash',
          'name': 'محفظة نقدية (كاش)',
          'type': 'cash',
          'balance': 0.0,
          'isPrimary': true,
        },
        <String, dynamic>{
          'id': 'w_bank',
          'name': 'حساب بنكي / فيزا',
          'type': 'bank',
          'balance': 0.0,
          'isPrimary': false,
        },
      ],
      'transactions': <Map<String, dynamic>>[],
      'quickPresets': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'qp_coffee',
          'emoji': '☕',
          'title': 'قهوة',
          'amount': 65.0,
          'category': 'أكل ومشروبات',
        },
        <String, dynamic>{
          'id': 'qp_uber',
          'emoji': '🚕',
          'title': 'أوبر',
          'amount': 120.0,
          'category': 'مواصلات وبنزين',
        },
        <String, dynamic>{
          'id': 'qp_breakfast',
          'emoji': '🥐',
          'title': 'فطار',
          'amount': 85.0,
          'category': 'أكل ومشروبات',
        },
        <String, dynamic>{
          'id': 'qp_market',
          'emoji': '🛒',
          'title': 'سوبرماركت',
          'amount': 250.0,
          'category': 'سوبرماركت والبيت',
        },
      ],
      'budgetCaps': <String, dynamic>{},
      'subscriptions': <Map<String, dynamic>>[],
      'installments': <Map<String, dynamic>>[],
      'goals': <Map<String, dynamic>>[],
      'gameyas': <Map<String, dynamic>>[],
      'debts': <Map<String, dynamic>>[],
      'assets': <Map<String, dynamic>>[],
      'marketRates': <String, dynamic>{
        'gold21': 3780.0,
        'gold24': 4320.0,
        'usd': 49.60,
        'eur': 53.40,
      },
      'advisorHistory': <Map<String, dynamic>>[],
      'dismissedNotificationIds': <String>[],
    };
  }

  /// Ensures any loaded local or cloud JSON has all expected keys safely typed.
  static Map<String, dynamic> normalizeState(Map<String, dynamic>? raw) {
    final base = createInitialState();
    if (raw == null) return base;

    final merged = <String, dynamic>{...base, ...raw};

    for (final listKey in <String>[
      'wallets',
      'transactions',
      'quickPresets',
      'subscriptions',
      'installments',
      'goals',
      'gameyas',
      'debts',
      'assets',
      'advisorHistory',
    ]) {
      final val = merged[listKey];
      if (val is List) {
        merged[listKey] = val
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        merged[listKey] = base[listKey];
      }
    }

    if ((merged['wallets'] as List).isEmpty) {
      merged['wallets'] = base['wallets'];
    }
    if ((merged['quickPresets'] as List).isEmpty) {
      merged['quickPresets'] = base['quickPresets'];
    }
    if (merged['budgetCaps'] is Map) {
      merged['budgetCaps'] =
          Map<String, dynamic>.from(merged['budgetCaps'] as Map);
    } else {
      merged['budgetCaps'] = <String, dynamic>{};
    }
    if (merged['marketRates'] is Map) {
      merged['marketRates'] = <String, dynamic>{
        ...(base['marketRates'] as Map<String, dynamic>),
        ...Map<String, dynamic>.from(merged['marketRates'] as Map),
      };
    } else {
      merged['marketRates'] = base['marketRates'];
    }
    if (merged['dismissedNotificationIds'] is List) {
      merged['dismissedNotificationIds'] =
          (merged['dismissedNotificationIds'] as List)
              .map((e) => e.toString())
              .toList();
    } else {
      merged['dismissedNotificationIds'] = <String>[];
    }

    final theme = (merged['theme'] ?? 'light').toString();
    merged['theme'] = (theme == 'dark') ? 'dark' : 'light';
    final lang = (merged['lang'] ?? 'ar').toString();
    merged['lang'] = (lang == 'en') ? 'en' : 'ar';

    return merged;
  }

  static double asDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().replaceAll(',', '').trim()) ??
        fallback;
  }

  static int asInt(dynamic value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().trim()) ?? fallback;
  }

  static String currencySymbol(String code, bool isAr) {
    switch (code.toUpperCase()) {
      case 'SAR':
        return isAr ? 'ر.س' : 'SAR';
      case 'AED':
        return isAr ? 'د.إ' : 'AED';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'KWD':
        return isAr ? 'د.ك' : 'KWD';
      default:
        return isAr ? 'ج.م' : 'EGP';
    }
  }

  static String formatCurrency(
    num amount,
    String currencyCode,
    bool isAr, {
    bool showDecimals = false,
  }) {
    final fmt = NumberFormat(showDecimals ? '#,##0.00' : '#,##0', 'en_US');
    final numText = fmt.format(amount);
    final sym = currencySymbol(currencyCode, isAr);
    if (sym == '\$' || sym == '€') {
      return '$sym$numText';
    }
    return '$numText $sym';
  }

  static CategorySpec findCategory(String raw) {
    final lower = raw.trim().toLowerCase();
    for (final c in expenseCategories) {
      if (c.id == lower ||
          c.labelAr.toLowerCase() == lower ||
          c.labelEn.toLowerCase() == lower) {
        return c;
      }
    }
    if (lower.contains('قهو') ||
        lower.contains('أكل') ||
        lower.contains('طعام') ||
        lower.contains('مطعم') ||
        lower.contains('food') ||
        lower.contains('coffee')) {
      return expenseCategories[0];
    }
    if (lower.contains('أوبر') ||
        lower.contains('مواصلات') ||
        lower.contains('بنزين') ||
        lower.contains('uber') ||
        lower.contains('transport')) {
      return expenseCategories[1];
    }
    if (lower.contains('تسوق') || lower.contains('shop')) {
      return expenseCategories[2];
    }
    if (lower.contains('فاتور') ||
        lower.contains('كهرب') ||
        lower.contains('نت') ||
        lower.contains('bill')) {
      return expenseCategories[3];
    }
    if (lower.contains('سوبر') ||
        lower.contains('بقال') ||
        lower.contains('grocer')) {
      return expenseCategories[4];
    }
    if (lower.contains('صح') ||
        lower.contains('دواء') ||
        lower.contains('صيدل') ||
        lower.contains('health')) {
      return expenseCategories[5];
    }
    if (lower.contains('ترفيه') ||
        lower.contains('اشتراك') ||
        lower.contains('سينما')) {
      return expenseCategories[6];
    }
    if (lower.contains('راتب') ||
        lower.contains('دخل') ||
        lower.contains('income') ||
        lower.contains('salary')) {
      return expenseCategories[7];
    }
    return expenseCategories.last;
  }

  static String translateCategory(String raw, bool isAr) {
    return findCategory(raw).label(isAr);
  }

  static String translateWalletName(String raw, bool isAr) {
    if (isAr) return raw;
    if (raw.contains('نقدية') || raw.contains('كاش')) {
      return 'Cash Wallet';
    }
    if (raw.contains('بنك') || raw.contains('فيزا')) {
      return 'Bank / Card';
    }
    if (raw.contains('فودافون')) {
      return 'Vodafone Cash';
    }
    if (raw.contains('إنستاباي')) {
      return 'InstaPay';
    }
    return raw;
  }

  static String walletTypeLabel(String type, bool isAr, {bool isPrimary = false}) {
    if (isPrimary) return isAr ? 'أساسي' : 'Primary';
    switch (type.toLowerCase()) {
      case 'bank':
        return isAr ? 'بنك / كارت' : 'Bank / Card';
      case 'mobile':
        return isAr ? 'محفظة موبايل' : 'Mobile Wallet';
      case 'savings':
        return isAr ? 'ادخار' : 'Savings';
      default:
        return isAr ? 'نقدي' : 'Cash';
    }
  }

  /// Safe arithmetic formula evaluator for Quick-Add Calculator (e.g. "180+65").
  static double? evaluateMathExpression(String expression) {
    final cleaned = expression
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    if (cleaned.isEmpty) return 0;

    // Trim trailing operator while user is typing (e.g. "180+")
    var expr = cleaned;
    while (expr.isNotEmpty && '+-*/.'.contains(expr[expr.length - 1])) {
      expr = expr.substring(0, expr.length - 1);
    }
    if (expr.isEmpty) return 0;

    try {
      final tokens = <String>[];
      final buf = StringBuffer();
      for (var i = 0; i < expr.length; i++) {
        final ch = expr[i];
        final isUnaryMinus =
            ch == '-' && (i == 0 || '+-*/'.contains(expr[i - 1]));
        if ('+-*/'.contains(ch) && !isUnaryMinus) {
          if (buf.isEmpty) return null;
          tokens.add(buf.toString());
          buf.clear();
          tokens.add(ch);
        } else {
          buf.write(ch);
        }
      }
      if (buf.isNotEmpty) tokens.add(buf.toString());
      if (tokens.isEmpty) return 0;

      // Pass 1: * and /
      final pass1 = <String>[tokens.first];
      for (var i = 1; i < tokens.length - 1; i += 2) {
        final op = tokens[i];
        final right = double.tryParse(tokens[i + 1]);
        if (right == null) return null;
        if (op == '*' || op == '/') {
          final left = double.tryParse(pass1.removeLast());
          if (left == null) return null;
          if (op == '/' && right == 0) return 0;
          pass1.add((op == '*' ? left * right : left / right).toString());
        } else {
          pass1.add(op);
          pass1.add(right.toString());
        }
      }

      // Pass 2: + and -
      var total = double.tryParse(pass1.first) ?? 0.0;
      for (var i = 1; i < pass1.length - 1; i += 2) {
        final op = pass1[i];
        final right = double.tryParse(pass1[i + 1]) ?? 0.0;
        total = (op == '+') ? total + right : total - right;
      }
      if (total.isNaN || total.isInfinite) return 0;
      return math.max(0, (total * 100).roundToDouble() / 100);
    } catch (_) {
      return null;
    }
  }

  static double totalLiquidity(Map<String, dynamic> state) {
    final wallets = (state['wallets'] as List?) ?? const [];
    var sum = 0.0;
    for (final w in wallets) {
      if (w is Map) {
        sum += asDouble(w['balance']);
      }
    }
    return sum;
  }

  static DateTime parseTxDate(dynamic raw) {
    if (raw == null) return DateTime.now();
    return DateTime.tryParse(raw.toString())?.toLocal() ?? DateTime.now();
  }

  static double monthlyExpenses(Map<String, dynamic> state, {DateTime? month}) {
    final target = month ?? DateTime.now();
    final txs = (state['transactions'] as List?) ?? const [];
    var sum = 0.0;
    for (final item in txs) {
      if (item is! Map) continue;
      if ((item['type'] ?? 'expense').toString() != 'expense') continue;
      final d = parseTxDate(item['date'] ?? item['createdAt']);
      if (d.year == target.year && d.month == target.month) {
        sum += asDouble(item['amount']);
      }
    }
    return sum;
  }

  static double monthlyIncome(Map<String, dynamic> state, {DateTime? month}) {
    final target = month ?? DateTime.now();
    final txs = (state['transactions'] as List?) ?? const [];
    var sum = 0.0;
    for (final item in txs) {
      if (item is! Map) continue;
      if ((item['type'] ?? 'expense').toString() != 'income') continue;
      final d = parseTxDate(item['date'] ?? item['createdAt']);
      if (d.year == target.year && d.month == target.month) {
        sum += asDouble(item['amount']);
      }
    }
    if (sum == 0) {
      return asDouble(state['monthlySalary']);
    }
    return sum;
  }

  static double monthlyCommitments(Map<String, dynamic> state) {
    var total = 0.0;
    for (final s in ((state['subscriptions'] as List?) ?? const [])) {
      if (s is Map && (s['active'] ?? true) == true) {
        total += asDouble(s['amount']);
      }
    }
    for (final inst in ((state['installments'] as List?) ?? const [])) {
      if (inst is Map) {
        final paid = asInt(inst['paidMonths']);
        final totalM = asInt(inst['totalMonths'], 1);
        if (paid < totalM) {
          total += asDouble(inst['monthlyAmount']);
        }
      }
    }
    for (final g in ((state['gameyas'] as List?) ?? const [])) {
      if (g is Map && (g['completed'] ?? false) != true) {
        total += asDouble(g['monthlyShare']);
      }
    }
    return total;
  }

  static double safeToSpend(Map<String, dynamic> state) {
    final liq = totalLiquidity(state);
    final commitments = monthlyCommitments(state);
    final savingsTarget = asDouble(state['savingsTargetMonthly']);
    final safe = liq - commitments - savingsTarget;
    return math.max(0.0, safe);
  }

  static int balanceScore(Map<String, dynamic> state) {
    final liq = totalLiquidity(state);
    final exp = monthlyExpenses(state);
    final inc = math.max(monthlyIncome(state), liq);
    if (liq <= 0 && exp <= 0) return 75;
    if (inc <= 0) return 50;
    final ratio = exp / inc;
    final raw = (96 - (ratio * 58)).round();
    return raw.clamp(18, 99);
  }

  static double endOfMonthForecast(Map<String, dynamic> state) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsed = math.max(1, now.day);
    final expSoFar = monthlyExpenses(state, month: now);
    final dailyBurn = expSoFar / elapsed;
    final projectedRemainingSpend = dailyBurn * (daysInMonth - elapsed);
    return safeToSpend(state) - projectedRemainingSpend;
  }

  static int streakDays(Map<String, dynamic> state) {
    final txs = (state['transactions'] as List?) ?? const [];
    if (txs.isEmpty) return 1;
    final activeDays = <String>{};
    for (final item in txs) {
      if (item is Map) {
        final d = parseTxDate(item['date'] ?? item['createdAt']);
        activeDays.add('${d.year}-${d.month}-${d.day}');
      }
    }
    return math.max(1, math.min(365, activeDays.length));
  }

  static List<MapEntry<CategorySpec, double>> categoryBreakdown(
    Map<String, dynamic> state, {
    DateTime? month,
  }) {
    final target = month ?? DateTime.now();
    final totals = <String, double>{};
    final txs = (state['transactions'] as List?) ?? const [];
    for (final item in txs) {
      if (item is! Map) continue;
      if ((item['type'] ?? 'expense').toString() != 'expense') continue;
      final d = parseTxDate(item['date'] ?? item['createdAt']);
      if (d.year != target.year || d.month != target.month) continue;
      final spec = findCategory((item['category'] ?? 'other').toString());
      totals[spec.id] = (totals[spec.id] ?? 0.0) + asDouble(item['amount']);
    }

    final entries = <MapEntry<CategorySpec, double>>[];
    for (final spec in expenseCategories) {
      final v = totals[spec.id] ?? 0.0;
      if (v > 0) {
        entries.add(MapEntry(spec, v));
      }
    }
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  static List<Map<String, dynamic>> sixMonthSeries(
    Map<String, dynamic> state,
    bool isAr,
  ) {
    final now = DateTime.now();
    const arMonths = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final list = <Map<String, dynamic>>[];
    for (var offset = 5; offset >= 0; offset--) {
      final m = DateTime(now.year, now.month - offset, 1);
      final inc = monthlyIncome(state, month: m);
      final exp = monthlyExpenses(state, month: m);
      list.add(<String, dynamic>{
        'label': isAr ? arMonths[m.month - 1] : enMonths[m.month - 1],
        'income': inc,
        'expense': exp,
      });
    }
    return list;
  }

  static Map<int, double> dailySpendingMap(
    Map<String, dynamic> state, {
    DateTime? month,
  }) {
    final target = month ?? DateTime.now();
    final map = <int, double>{};
    for (final item in ((state['transactions'] as List?) ?? const [])) {
      if (item is! Map) continue;
      if ((item['type'] ?? 'expense').toString() != 'expense') continue;
      final d = parseTxDate(item['date'] ?? item['createdAt']);
      if (d.year == target.year && d.month == target.month) {
        map[d.day] = (map[d.day] ?? 0.0) + asDouble(item['amount']);
      }
    }
    return map;
  }

  static List<String> detectSilentLeaks(
    Map<String, dynamic> state,
    bool isAr,
  ) {
    final breakdown = categoryBreakdown(state);
    final currency = (state['currency'] ?? 'EGP').toString();
    final tips = <String>[];

    if (breakdown.isNotEmpty) {
      final top = breakdown.first;
      final totalExp = math.max(1.0, monthlyExpenses(state));
      final pct = ((top.value / totalExp) * 100).round();
      if (pct >= 35) {
        tips.add(
          isAr
              ? 'بند "${top.key.labelAr}" يستحوذ على $pct% من مصاريفك (${formatCurrency(top.value, currency, true)}). خفضه بنسبة 15% يوفر ${formatCurrency(top.value * 0.15, currency, true)} شهرياً.'
              : '"${top.key.labelEn}" takes $pct% of your monthly spending (${formatCurrency(top.value, currency, false)}). Trimming 15% saves ${formatCurrency(top.value * 0.15, currency, false)}/mo.',
        );
      }
    }

    final subs = (state['subscriptions'] as List?) ?? const [];
    if (subs.length >= 3) {
      var subSum = 0.0;
      for (final s in subs) {
        if (s is Map && (s['active'] ?? true) == true) {
          subSum += asDouble(s['amount']);
        }
      }
      if (subSum > 0) {
        tips.add(
          isAr
              ? 'لديك ${subs.length} اشتراكات متكررة بقيمة ${formatCurrency(subSum, currency, true)} شهرياً — راجع الاشتراكات غير المستخدمة.'
              : 'You have ${subs.length} active subscriptions totaling ${formatCurrency(subSum, currency, false)}/mo — consider pausing unused ones.',
        );
      }
    }

    if (tips.isEmpty) {
      tips.add(
        isAr
            ? 'توزيع مصروفاتك متوازن هذا الشهر ولا توجد تسريبات مالية حرجة.'
            : 'Your spending pattern is well-balanced this month with no major silent leaks.',
      );
    }
    return tips;
  }

  static Map<String, double> portfolioValuation(Map<String, dynamic> state) {
    final rates = (state['marketRates'] as Map?) ?? const {};
    final assets = (state['assets'] as List?) ?? const [];
    var currentVal = 0.0;
    var costVal = 0.0;

    for (final a in assets) {
      if (a is! Map) continue;
      final type = (a['assetType'] ?? 'gold21').toString();
      final qty = asDouble(a['quantity']);
      final buyPrice = asDouble(a['buyUnitPrice']);
      final liveRate = asDouble(rates[type], buyPrice);
      currentVal += qty * liveRate;
      costVal += qty * buyPrice;
    }

    return <String, double>{
      'currentValue': currentVal,
      'costBasis': costVal,
      'profitLoss': currentVal - costVal,
    };
  }

  static bool isPlusUser(Map<String, dynamic>? profile) {
    if (profile == null) return false;
    final tier =
        (profile['plan_tier'] ?? profile['plan'] ?? 'free').toString().toLowerCase();
    if (tier != 'plus' && tier != 'pro' && tier != 'premium') {
      return false;
    }
    final expRaw = profile['plan_expires_at'];
    if (expRaw == null || expRaw.toString().trim().isEmpty) {
      return true; // Lifetime or open-ended grant
    }
    final exp = DateTime.tryParse(expRaw.toString());
    if (exp == null) return true;
    return exp.isAfter(DateTime.now().toUtc());
  }

  static String planSourceLabel(Map<String, dynamic>? profile, bool isAr) {
    if (!isPlusUser(profile)) {
      return isAr ? 'الباقة المجانية' : 'Free Plan';
    }
    final src = (profile?['plan_source'] ?? 'google_play').toString().toLowerCase();
    if (src == 'admin_grant') {
      return isAr ? 'منح إداري محمي ✓' : 'Protected Admin Grant ✓';
    }
    if (src == 'promo') {
      return isAr ? 'كود ترويجي مفعّل ✓' : 'Promo Activated ✓';
    }
    return isAr ? 'Google Play تلقائي ✓' : 'Google Play Auto ✓';
  }

  static bool isFeatureEnabled(
    Map<String, dynamic>? remoteSettings,
    String key,
  ) {
    if (remoteSettings == null) return true;
    final flags = remoteSettings['feature_flags'];
    if (flags is Map && flags.containsKey(key)) {
      return flags[key] != false;
    }
    return true;
  }

  static bool needsForceUpdate(Map<String, dynamic>? remoteSettings) {
    if (remoteSettings == null) return false;
    final minVer = (remoteSettings['min_app_version'] ??
            remoteSettings['min_required_version'] ??
            '')
        .toString()
        .replaceAll('v', '')
        .trim();
    if (minVer.isEmpty) return false;
    if (remoteSettings['force_update_enabled'] == false &&
        !remoteSettings.containsKey('min_required_version')) {
      return _compareSemver(AppConfig.appVersion, minVer) < 0;
    }
    return _compareSemver(AppConfig.appVersion, minVer) < 0;
  }

  static int _compareSemver(String current, String minimum) {
    final cParts = current
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final mParts = minimum
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    for (var i = 0; i < 3; i++) {
      final cv = i < cParts.length ? cParts[i] : 0;
      final mv = i < mParts.length ? mParts[i] : 0;
      if (cv != mv) return cv.compareTo(mv);
    }
    return 0;
  }

  static String defaultPrivacyPolicy(bool isAr) {
    if (isAr) {
      return '''سياسة الخصوصية وشروط الاستخدام — ميزان AI (الإصدار الأول v1.0.0)

1. ملكية البيانات والخصوصية:
جميع معاملاتك المالية ومحافظك وأهدافك مشفرة ومرتبطة بحسابك الشخصي فقط. تظل صورتك الشخصية محفوظة محلياً على هاتفك فقط ولا يتم رفعها لأي خادم خارجي.

2. العمل بدون إنترنت والمزامنة السحابية:
يعمل ميزان AI بنظام Offline-First؛ حيث تُحفظ بياناتك فوراً على جهازك وتُزامن تلقائياً مع السحابة الآمنة عند توفر الاتصال.

3. اشتراكات Mizan Plus عبر Google Play:
تتم عمليات الاشتراك والترقية واستعادة المشتريات في التطبيق حصرياً وبشكل تلقائي عبر نظام فوترة Google Play الرسمي وفق سياسات متجر Google Play.

4. التحكم الكامل وحذف الحساب:
يمكنك في أي وقت تصدير كافة بياناتك المالية بصيغة PDF أو CSV، أو حذف حسابك وجميع بياناتك السحابية والمحلية نهائياً بضغطة واحدة من إعدادات الخصوصية.''';
    }
    return '''Privacy Policy & Terms of Use — Mizan AI (First Release v1.0.0)

1. Data Ownership & Privacy:
All your financial records, wallets, and savings goals are strictly private to your account. Your profile photo stays stored locally on your device only and is never uploaded to external servers.

2. Offline-First & Secure Cloud Sync:
Mizan AI saves every action immediately on your phone and synchronizes automatically with our secure cloud when you are online.

3. Automated Google Play Subscriptions:
All Mizan Plus upgrades and purchase restorations inside the mobile app are processed automatically through official Google Play Billing.

4. Full Data Export & Account Deletion:
You can export your complete financial statement as A4 PDF or CSV anytime, or permanently delete your account and all cloud/local records directly from Privacy Settings.''';
  }
}
