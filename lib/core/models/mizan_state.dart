class MizanState {
  static Map<String, dynamic> createDefault() {
    return {
      'wallets': [
        {'id': 'w_cash', 'name': 'كاش', 'type': 'cash', 'balance': 0.0, 'currency': 'EGP'},
      ],
      'transactions': <Map<String, dynamic>>[],
      'recurring': <Map<String, dynamic>>[],
      'debts': <Map<String, dynamic>>[],
      'installments': <Map<String, dynamic>>[],
      'subscriptions': <Map<String, dynamic>>[],
      'goals': <Map<String, dynamic>>[],
      'gameyas': <Map<String, dynamic>>[],
      'challenges': <Map<String, dynamic>>[],
      'categoryBudgets': <String, dynamic>{}, // e.g. {'أكل وشرب': 3000}
      'assetsPortfolio': <Map<String, dynamic>>[], // Gold 21K/24K, USD, EUR holdings
      'noSpendDays': <String>[], // ISO dates 'YYYY-MM-DD'
      'quickPresets': [
        {'id': 'qp1', 'label': 'قهوة', 'amount': 65, 'category': 'قهوة'},
        {'id': 'qp2', 'label': 'مواصلات', 'amount': 35, 'category': 'مواصلات'},
        {'id': 'qp3', 'label': 'غدا', 'amount': 120, 'category': 'أكل وشرب'},
      ],
      'marketRates': {
        'gold21Egp': 4650.0,
        'gold24Egp': 5314.0,
        'usdEgp': 50.80,
        'eurEgp': 53.60,
      },
      'prevMarketRates': {
        'gold21Egp': 4650.0,
        'gold24Egp': 5314.0,
        'usdEgp': 50.80,
        'eurEgp': 53.60,
      },
      'settings': {
        'theme': 'light',
        'lang': 'ar',
        'baseCurrency': 'EGP',
        'privacyMode': false,
        'shakeToHideEnabled': true,
        'onboardingCompleted': false,
        'monthlyIncome': 0.0,
        'monthlySavingsGoal': 0.0,
        'monthlyWorkHours': 160,
        'autoSalaryEnabled': false,
        'salaryPayday': 25,
        'salaryWalletId': 'w_cash',
        'lastSalaryConfirmedMonth': '',
        'appLockEnabled': false,
        'appPin': '',
        'notifDailyReminder': true,
        'notifDailyHour': 21,
        'notifBillsReminder': true,
        'notifBudgetAlerts': true,
      },
    };
  }

  static bool isPlusUser(Map<String, dynamic>? profile) {
    if (profile == null) return false;
    final plan = (profile['plan'] ?? 'free').toString().toLowerCase();
    if (plan != 'plus' && plan != 'pro') return false;
    final cycle = (profile['plan_billing_cycle'] ?? '').toString().toLowerCase();
    if (cycle == 'lifetime') return true;
    final exp = profile['plan_expires_at']?.toString();
    if (exp == null || exp.isEmpty) return true;
    try {
      return DateTime.parse(exp).isAfter(DateTime.now());
    } catch (_) {
      return true;
    }
  }

  static String planSource(Map<String, dynamic>? profile) {
    if (profile == null) return 'free';
    final src = (profile['plan_source'] ?? '').toString().trim().toLowerCase();
    if (src.isNotEmpty) return src;
    return isPlusUser(profile) ? 'admin_grant' : 'free';
  }

  static bool isFeatureOn(Map<String, dynamic> globalSettings, String key) {
    if ((key == 'ai_advisor' || key == 'voice_entry' || key == 'receipt_ocr') && globalSettings['ai_enabled_global'] == false) {
      return false;
    }
    if (key == 'live_rates' && globalSettings['live_rates_enabled'] == false) {
      return false;
    }
    if (key == 'referrals' && globalSettings['referrals_enabled'] == false) {
      return false;
    }
    final flags = globalSettings['feature_flags'];
    if (flags is Map && flags.containsKey(key)) return flags[key] != false;
    return true;
  }

  static bool needsForceUpdate(Map<String, dynamic> globalSettings, String currentVersion) {
    if (globalSettings['force_update_enabled'] != true) return false;
    final minV = (globalSettings['min_app_version'] ?? '').toString().trim();
    if (minV.isEmpty) return false;
    List<int> parse(String v) => v.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final cur = parse(currentVersion);
    final req = parse(minV);
    for (int i = 0; i < 3; i++) {
      final a = i < cur.length ? cur[i] : 0;
      final b = i < req.length ? req[i] : 0;
      if (a < b) return true;
      if (a > b) return false;
    }
    return false;
  }

  static double totalBalance(Map<String, dynamic> data) {
    final wallets = (data['wallets'] as List?) ?? [];
    double sum = 0;
    for (final w in wallets) {
      sum += (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble();
    }
    return sum;
  }

  static double monthlyExpenses(Map<String, dynamic> data, {String? ymOverride}) {
    final txs = (data['transactions'] as List?) ?? [];
    final ym = ymOverride ?? DateTime.now().toIso8601String().substring(0, 7);
    double sum = 0;
    for (final t in txs) {
      if (t['type'] == 'expense' && (t['date'] ?? '').toString().startsWith(ym)) {
        sum += (num.tryParse('${t['amount'] ?? 0}') ?? 0).toDouble();
      }
    }
    return sum;
  }

  static double monthlyIncomeActual(Map<String, dynamic> data) {
    final txs = (data['transactions'] as List?) ?? [];
    final ym = DateTime.now().toIso8601String().substring(0, 7);
    double sum = 0;
    for (final t in txs) {
      if (t['type'] == 'income' && (t['date'] ?? '').toString().startsWith(ym)) {
        sum += (num.tryParse('${t['amount'] ?? 0}') ?? 0).toDouble();
      }
    }
    return sum;
  }

  static double monthlyCommitments(Map<String, dynamic> data) {
    final ins = (data['installments'] as List?) ?? [];
    final subs = (data['subscriptions'] as List?) ?? [];
    double commitments = 0;
    for (final i in ins) {
      commitments += (num.tryParse('${i['monthlyAmount'] ?? 0}') ?? 0).toDouble();
    }
    for (final s in subs) {
      commitments += (num.tryParse('${s['amount'] ?? 0}') ?? 0).toDouble();
    }
    return commitments;
  }

  static double safeToSpend(Map<String, dynamic> data) {
    final bal = totalBalance(data);
    final settings = (data['settings'] as Map?) ?? {};
    final reserved = (num.tryParse('${settings['monthlySavingsGoal'] ?? 0}') ?? 0).toDouble();
    return (bal - reserved - monthlyCommitments(data)).clamp(0, double.infinity);
  }

  static int balanceScore(Map<String, dynamic> data) {
    final bal = totalBalance(data);
    final exp = monthlyExpenses(data);
    if (bal <= 0 && exp <= 0) return 78;
    if (bal <= 0) return 35;
    final ratio = exp / (bal + exp);
    return ((1 - ratio) * 100).round().clamp(20, 99);
  }

  /// Category spend map for current month
  static Map<String, double> monthlyCategoryTotals(Map<String, dynamic> data) {
    final txs = (data['transactions'] as List?) ?? [];
    final ym = DateTime.now().toIso8601String().substring(0, 7);
    final map = <String, double>{};
    for (final t in txs) {
      if (t['type'] == 'expense' && (t['date'] ?? '').toString().startsWith(ym)) {
        final cat = '${t['category'] ?? 'أخرى'}';
        map[cat] = (map[cat] ?? 0) + (num.tryParse('${t['amount'] ?? 0}') ?? 0).toDouble();
      }
    }
    return map;
  }

  /// Daily spend map for current month (day 1..31 -> total)
  static Map<int, double> dailySpendCurrentMonth(Map<String, dynamic> data) {
    final txs = (data['transactions'] as List?) ?? [];
    final ym = DateTime.now().toIso8601String().substring(0, 7);
    final map = <int, double>{};
    for (final t in txs) {
      final d = '${t['date'] ?? ''}';
      if (t['type'] == 'expense' && d.startsWith(ym) && d.length >= 10) {
        final day = int.tryParse(d.substring(8, 10)) ?? 0;
        if (day > 0) map[day] = (map[day] ?? 0) + (num.tryParse('${t['amount'] ?? 0}') ?? 0).toDouble();
      }
    }
    return map;
  }

  /// End-of-Month Cashflow Forecast
  static double endOfMonthForecast(Map<String, dynamic> data) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsed = now.day.clamp(1, daysInMonth);
    final remaining = (daysInMonth - elapsed).clamp(0, 31);
    final spentSoFar = monthlyExpenses(data);
    final dailyAvg = spentSoFar / elapsed;
    final projectedRemainingSpend = dailyAvg * remaining;
    return totalBalance(data) - projectedRemainingSpend - monthlyCommitments(data);
  }

  /// Silent Leak Detector (Subscriptions + Small recurring coffee/food/delivery)
  static Map<String, dynamic> detectSilentLeaks(Map<String, dynamic> data) {
    final subs = (data['subscriptions'] as List?) ?? [];
    double subTotal = 0;
    for (final s in subs) {
      subTotal += (num.tryParse('${s['amount'] ?? 0}') ?? 0).toDouble();
    }
    final cats = monthlyCategoryTotals(data);
    final coffeeAndSnacks = (cats['قهوة'] ?? 0) + (cats['أكل وشرب'] ?? 0);
    final totalLeakMonthly = subTotal + (coffeeAndSnacks * 0.35);
    final income = (num.tryParse('${data['settings']?['monthlyIncome'] ?? 0}') ?? 0).toDouble();
    final pct = income > 0 ? (totalLeakMonthly / income) * 100 : 0.0;
    return {
      'subsMonthly': subTotal,
      'coffeeFoodMonthly': coffeeAndSnacks,
      'yearlyImpact': (subTotal + coffeeAndSnacks) * 12,
      'incomePct': pct,
      'isWarning': pct >= 15 || subTotal >= 1000,
    };
  }

  /// Daily Streak Counter (consecutive days with a transaction OR no-spend check-in)
  static int calculateStreak(Map<String, dynamic> data) {
    final activeDates = <String>{};
    for (final t in (data['transactions'] as List?) ?? []) {
      final d = '${t['date'] ?? ''}';
      if (d.length >= 10) activeDates.add(d.substring(0, 10));
    }
    for (final ns in (data['noSpendDays'] as List?) ?? []) {
      activeDates.add('$ns');
    }
    int streak = 0;
    var cursor = DateTime.now();
    for (int i = 0; i < 365; i++) {
      final iso = cursor.toIso8601String().substring(0, 10);
      if (activeDates.contains(iso)) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else if (i == 0) {
        // Allow today not logged yet if yesterday was logged
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  /// Gold & FX Assets Total EGP Value & Profit/Loss
  static Map<String, double> portfolioSummary(Map<String, dynamic> data) {
    final assets = (data['assetsPortfolio'] as List?) ?? [];
    final rates = Map<String, dynamic>.from(data['marketRates'] ?? {});
    final g21 = (num.tryParse('${rates['gold21Egp'] ?? 4650}') ?? 4650).toDouble();
    final g24 = (num.tryParse('${rates['gold24Egp'] ?? 5314}') ?? 5314).toDouble();
    final usd = (num.tryParse('${rates['usdEgp'] ?? 50.8}') ?? 50.8).toDouble();
    final eur = (num.tryParse('${rates['eurEgp'] ?? 53.6}') ?? 53.6).toDouble();

    double currentVal = 0, costVal = 0;
    for (final a in assets) {
      final qty = (num.tryParse('${a['qty'] ?? 0}') ?? 0).toDouble();
      final buyPrice = (num.tryParse('${a['buyPrice'] ?? 0}') ?? 0).toDouble();
      final type = '${a['type']}';
      final unitNow = type == 'gold21' ? g21 : type == 'gold24' ? g24 : type == 'usd' ? usd : eur;
      currentVal += qty * unitNow;
      costVal += qty * (buyPrice > 0 ? buyPrice : unitNow);
    }
    return {'currentValue': currentVal, 'costValue': costVal, 'profit': currentVal - costVal};
  }

  static String tCat(String cat, bool isAr) {
    if (isAr) return cat;
    const map = {
      'أكل وشرب': 'Food & Dining',
      'قهوة': 'Coffee',
      'مواصلات': 'Transport',
      'مشتريات البيت': 'Groceries',
      'فواتير': 'Bills',
      'صحة': 'Health',
      'تسوق': 'Shopping',
      'مرتب شهري': 'Monthly Salary',
      'مكافأة': 'Bonus',
      'أخرى': 'Other',
    };
    return map[cat] ?? cat;
  }

  static String tWallet(String name, bool isAr) {
    if (isAr) return name;
    const map = {
      'كاش': 'Cash',
      'البنك الأهلي المصري': 'National Bank of Egypt (NBE)',
      'بنك مصر': 'Banque Misr',
      'بنك القاهرة': 'Banque du Caire',
      'بنك الإسكندرية': 'AlexBank',
      'فودافون كاش': 'Vodafone Cash',
      'إنستاباي': 'InstaPay',
      'تيلدا': 'Telda',
      'أورنج كاش': 'Orange Cash',
      'اتصالات كاش': 'e& Cash',
    };
    return map[name] ?? name;
  }

  static String defaultPrivacyPolicy(bool isAr) {
    if (isAr) {
      return '''سياسة الخصوصية وشروط الاستخدام — ميزان AI

1. ملكية البيانات والخصوصية:
جميع بياناتك المالية (المحافظ، المعاملات، الأهداف، الديون، والجمعيات) هي ملكك الخاص وحدك. يتم تخزينها محلياً على جهازك ومزامنتها بشكل مشفر مع حسابك الشخصي فقط.

2. الصور الشخصية والمرفقات:
الصورة الشخصية التي تختارها في الإعدادات تُحفظ محلياً على جهازك فقط ولا يتم رفعها إلى أي خادم خارجي. صور الفواتير المرسلة لميزة المسح الذكي (OCR) تُستخدم لاستخراج المبلغ والفئة فقط ولا يتم الاحتفاظ بها.

3. الذكاء الاصطناعي (AI Advisor):
يتم إرسال ملخص أرقامك المالية بشكل آمن ومجهول الهوية لتقديم نصائح مالية مخصصة لك دون مشاركة بياناتك مع أي جهات إعلانية.

4. الأمان والبصمة:
يعتمد التطبيق على مستشعر البصمة الأصلي لجهازك (Android Keystore) لحماية دخولك، ولا يقوم التطبيق بتخزين أو قراءة بيانات بصمتك الحيوية.

5. حذف الحساب والبيانات:
يحق لك في أي وقت تصدير جميع بياناتك (CSV / PDF) أو حذف حسابك وجميع بياناتك نهائياً من قسم "حذف الحساب والبيانات" داخل الإعدادات.

6. التحديثات والإشعارات:
في حال تعديل سياسة الخصوصية من قِبل الإدارة، سيتم إشعارك فوراً ولن يُستكمل الاستخدام إلا بعد اطلاعك وموافقتك الصريحة.''';
    }
    return '''Privacy Policy & Terms of Use — Mizan AI

1. Data Ownership & Privacy:
All your financial data (wallets, transactions, goals, debts, and savings) belongs solely to you. Data is stored locally on your device for offline access and securely synced with your private account.

2. Local Avatar & Receipts:
Your profile photo is stored strictly on your device and never uploaded to external servers. Receipt images scanned via AI OCR are processed solely to extract amounts and categories.

3. AI Financial Advisor:
Anonymized financial summaries are processed securely to provide personalized insights without sharing your data with third-party advertisers.

4. Biometric Security:
App lock uses your device's native biometric hardware. Mizan AI never accesses or stores your biometric credentials.

5. Account & Data Deletion:
You may export your data (CSV / PDF) or permanently delete your account and all associated records at any time from Settings -> Account & Data Deletion.

6. Policy Updates:
Whenever this Privacy Policy is updated by Administration, you will be notified and asked to review and accept the updated terms.''';
  }
}
