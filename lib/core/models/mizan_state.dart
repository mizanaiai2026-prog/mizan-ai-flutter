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
        'theme': 'dark',
        'lang': 'ar',
        'baseCurrency': 'EGP',
        'privacyMode': false,
        'monthlyIncome': 0.0,
        'monthlySavingsGoal': 0.0,
        'monthlyWorkHours': 160,
        'autoSalaryEnabled': false,
        'salaryPayday': 25,
        'salaryWalletId': 'w_cash',
        'lastSalaryConfirmedMonth': '',
        'appLockEnabled': false,
        'appPin': '',
      },
    };
  }

  static double totalBalance(Map<String, dynamic> data) {
    final wallets = (data['wallets'] as List?) ?? [];
    double sum = 0;
    for (final w in wallets) {
      sum += (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble();
    }
    return sum;
  }

  static double monthlyExpenses(Map<String, dynamic> data) {
    final txs = (data['transactions'] as List?) ?? [];
    final ym = DateTime.now().toIso8601String().substring(0, 7);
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

  static double safeToSpend(Map<String, dynamic> data) {
    final bal = totalBalance(data);
    final settings = (data['settings'] as Map?) ?? {};
    final reserved = (num.tryParse('${settings['monthlySavingsGoal'] ?? 0}') ?? 0).toDouble();
    final ins = (data['installments'] as List?) ?? [];
    final subs = (data['subscriptions'] as List?) ?? [];
    double commitments = 0;
    for (final i in ins) {
      commitments += (num.tryParse('${i['monthlyAmount'] ?? 0}') ?? 0).toDouble();
    }
    for (final s in subs) {
      commitments += (num.tryParse('${s['amount'] ?? 0}') ?? 0).toDouble();
    }
    return (bal - reserved - commitments).clamp(0, double.infinity);
  }

  static int balanceScore(Map<String, dynamic> data) {
    final bal = totalBalance(data);
    final exp = monthlyExpenses(data);
    if (bal <= 0 && exp <= 0) return 78;
    if (bal <= 0) return 35;
    final ratio = exp / (bal + exp);
    return ((1 - ratio) * 100).round().clamp(20, 99);
  }
}
