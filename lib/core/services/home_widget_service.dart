import 'package:home_widget/home_widget.dart';
import '../models/mizan_state.dart';

class HomeWidgetService {
  static Future<void> syncWidget(Map<String, dynamic> data) async {
    try {
      final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
      final safe = MizanState.safeToSpend(data);
      final streak = MizanState.calculateStreak(data);
      await HomeWidget.saveWidgetData<String>('safe_to_spend', '${safe.toStringAsFixed(0)} $cur');
      await HomeWidget.saveWidgetData<String>(
        'streak_text',
        streak > 0 ? '🔥 سلسلة التزام: $streak أيام · اضغط للإضافة' : 'اضغط لإضافة مصروف سريع',
      );
      await HomeWidget.updateWidget(androidName: 'MizanWidgetProvider');
    } catch (_) {}
  }
}
