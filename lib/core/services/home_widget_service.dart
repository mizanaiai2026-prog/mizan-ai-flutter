import 'package:home_widget/home_widget.dart';
import '../models/mizan_state.dart';

class HomeWidgetService {
  static Future<void> syncWidget(Map<String, dynamic> data) async {
    try {
      final isAr = (data['settings']?['lang'] ?? 'ar') == 'ar';
      final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
      final safe = MizanState.safeToSpend(data);
      final total = MizanState.totalBalance(data);
      final streak = MizanState.calculateStreak(data);
      final txs = List<Map<String, dynamic>>.from(data['transactions'] ?? []);

      await HomeWidget.saveWidgetData<String>('safe_to_spend', '${safe.toStringAsFixed(0)} $cur');
      await HomeWidget.saveWidgetData<String>(
        'total_balance',
        isAr ? 'الإجمالي: ${total.toStringAsFixed(0)} $cur' : 'Total: ${total.toStringAsFixed(0)} $cur',
      );
      await HomeWidget.saveWidgetData<String>(
        'streak_text',
        streak > 0
            ? (isAr ? '🔥 سلسلة التزام: $streak أيام · اضغط للإضافة' : '🔥 Streak: $streak days · Tap to add')
            : (isAr ? 'اضغط لإضافة مصروف سريع' : 'Tap to log a quick expense'),
      );

      for (int i = 0; i < 3; i++) {
        if (i < txs.length) {
          final t = txs[i];
          final sign = t['type'] == 'income' ? '+' : '-';
          final title = (t['notes'] ?? t['category'] ?? '').toString();
          await HomeWidget.saveWidgetData<String>('recent_tx_${i + 1}', '$sign${t['amount']} $cur · $title');
        } else {
          await HomeWidget.saveWidgetData<String>('recent_tx_${i + 1}', i == 0 ? (isAr ? 'لا توجد معاملات بعد' : 'No transactions yet') : '');
        }
      }

      await HomeWidget.updateWidget(androidName: 'MizanWidgetProvider');
      await HomeWidget.updateWidget(androidName: 'MizanRecentWidgetProvider');
    } catch (_) {}
  }
}
