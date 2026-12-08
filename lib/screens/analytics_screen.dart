import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/models/mizan_state.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'finance_screens.dart';

class AnalyticsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;

  const AnalyticsScreen({
    super.key,
    this.isAr = true,
    required this.data,
    required this.isPlus,
    required this.onRequirePlus,
    required this.onSave,
  });

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String? _selectedCat;
  int? _selectedDay;

  static const _chartColors = [
    MizanColors.royalBlue,
    MizanColors.emerald,
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0284C7),
    Color(0xFFF59E0B),
    MizanColors.danger,
  ];

  void _openSetBudgetDialog(String category, double currentCap) {
    final ar = widget.isAr;
    final ctrl = TextEditingController(text: currentCap > 0 ? currentCap.toStringAsFixed(0) : '');
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(
            ar
                ? 'سقف ميزانية «$category»'
                : 'Monthly Cap for "${MizanState.tCat(category, false)}"',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: ar
                  ? 'الحد الأقصى الشهري (اتركه 0 للإلغاء)'
                  : 'Monthly Limit (0 to clear)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ar ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: MizanColors.royalBlue,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final val = double.tryParse(ctrl.text) ?? 0;
                final next = Map<String, dynamic>.from(widget.data);
                final budgets = Map<String, dynamic>.from(next['categoryBudgets'] ?? {});
                if (val <= 0) {
                  budgets.remove(category);
                } else {
                  budgets[category] = val;
                }
                next['categoryBudgets'] = budgets;
                await widget.onSave(next);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() {});
              },
              child: Text(
                ar ? 'حفظ السقف' : 'Save Cap',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = MizanColors.muted(context);
    final border = MizanColors.border(context);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final catMap = MizanState.monthlyCategoryTotals(widget.data);
    final totalExp = catMap.values.fold(0.0, (a, b) => a + b);
    final entries = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final budgets = Map<String, dynamic>.from(widget.data['categoryBudgets'] ?? {});
    final dailyMap = MizanState.dailySpendCurrentMonth(widget.data);
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final maxDaily = dailyMap.values.isEmpty ? 1.0 : dailyMap.values.reduce(math.max);

    final months = <Map<String, dynamic>>[];
    for (int i = 5; i >= 0; i--) {
      final dt = DateTime(now.year, now.month - i, 1);
      final ym = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      months.add({
        'label': '${dt.month}/${dt.year % 100}',
        'val': MizanState.monthlyExpenses(widget.data, ymOverride: ym),
      });
    }
    final maxMonth = months.map((m) => m['val'] as double).fold(1.0, math.max);

    final forecast = MizanState.endOfMonthForecast(widget.data);
    final leaks = MizanState.detectSilentLeaks(widget.data);
    final budgetCats = ['أكل وشرب', 'قهوة', 'مواصلات', 'مشتريات البيت', 'فواتير', 'تسوق', 'أخرى'];

    return SubPageShell(
      isAr: ar,
      title: ar ? 'التحليلات والميزانية الذكية' : 'Analytics & Smart Budgets',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. End-of-Month Cashflow Forecast
          mizanCard(
            context,
            borderColor: (forecast >= 0 ? MizanColors.emerald : MizanColors.danger).withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ar ? 'توقّع رصيد آخر الشهر' : 'End-of-Month Balance Forecast',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: MizanColors.gold,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'PLUS',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: MizanColors.charcoal,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!widget.isPlus)
                  Text(
                    ar
                        ? 'يحسب معدل صرفك اليومي والتزاماتك القادمة ويتوقع رصيدك يوم 30. متاح لمشتركي Plus.'
                        : 'Projects your day-30 balance based on daily spend pace & bills. Available on Plus.',
                    style: TextStyle(fontSize: 12, color: muted),
                  )
                else ...[
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${forecast.toStringAsFixed(0)} $cur',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: forecast >= 0 ? MizanColors.emerald : MizanColors.danger,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    forecast >= 0
                        ? (ar
                            ? 'معدل صرفك متوازن — متوقع يتبقى معك هذا الرصيد آخر الشهر.'
                            : 'Healthy spending pace — projected remaining balance at month end.')
                        : (ar
                            ? 'تحذير: بمعدل صرفك الحالي قد تحتاج لتهدئة مصاريفك اليومية.'
                            : 'Heads up: Current daily spending pace exceeds your monthly buffer.'),
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Silent Leak Detector
          mizanCard(
            context,
            borderColor: MizanColors.royalBlue.withOpacity(0.32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.water_drop_outlined, size: 18, color: MizanColors.royalBlue),
                        const SizedBox(width: 6),
                        Text(
                          ar ? 'كاشف التسريب المالي' : 'Silent Leak Detector',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: MizanColors.gold,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'PLUS',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: MizanColors.charcoal,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!widget.isPlus)
                  Text(
                    ar
                        ? 'يكشف الاشتراكات المنسية والمصاريف الصغيرة المتكررة وتأثيرها السنوي. متاح لباقة Plus.'
                        : 'Spots recurring subscriptions & small daily habits with annual impact. Plus feature.',
                    style: TextStyle(fontSize: 12, color: muted),
                  )
                else ...[
                  Text(
                    ar
                        ? 'الاشتراكات الشهرية: ${(leaks['subsMonthly'] as double).toStringAsFixed(0)} $cur · القهوة والأكل: ${(leaks['coffeeFoodMonthly'] as double).toStringAsFixed(0)} $cur'
                        : 'Subscriptions: ${(leaks['subsMonthly'] as double).toStringAsFixed(0)} $cur · Coffee & Dining: ${(leaks['coffeeFoodMonthly'] as double).toStringAsFixed(0)} $cur',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ar
                        ? 'الأثر السنوي المتوقع: ${(leaks['yearlyImpact'] as double).toStringAsFixed(0)} $cur / سنة'
                        : 'Projected Annual Impact: ${(leaks['yearlyImpact'] as double).toStringAsFixed(0)} $cur / yr',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: MizanColors.royalBlue,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Interactive Category Donut Chart
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'توزيع مصاريف الشهر (تفاعلي)' : 'Monthly Category Breakdown',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        ar
                            ? 'سجّل مصاريف هذا الشهر لظهور الرسم البياني.'
                            : 'Log expenses this month to view the interactive chart.',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                  )
                else ...[
                  SizedBox(
                    height: 180,
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(165, 165),
                            painter: _DonutChartPainter(
                              values: entries.map((e) => e.value).toList(),
                              colors: List.generate(
                                entries.length,
                                (i) => _chartColors[i % _chartColors.length],
                              ),
                              selectedIndex: _selectedCat == null
                                  ? -1
                                  : entries.indexWhere((e) => e.key == _selectedCat),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _selectedCat != null
                                    ? MizanState.tCat(_selectedCat!, ar)
                                    : (ar ? 'الإجمالي' : 'Total'),
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                              Text(
                                '${(_selectedCat != null ? (catMap[_selectedCat] ?? 0) : totalExp).toStringAsFixed(0)} $cur',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(entries.length, (i) {
                      final e = entries[i];
                      final color = _chartColors[i % _chartColors.length];
                      final pct = totalExp > 0 ? ((e.value / totalExp) * 100).round() : 0;
                      final active = _selectedCat == e.key;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedCat = active ? null : e.key),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: active ? color.withOpacity(0.18) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: active ? color : border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${MizanState.tCat(e.key, ar)} ($pct%)',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. 6-Month Spending Bar Chart
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'مقارنة مصاريف آخر 6 أشهر' : '6-Month Spending Trend',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 130,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: months.map((m) {
                      final val = m['val'] as double;
                      final ratio = (val / maxMonth).clamp(0.06, 1.0);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            val > 0 ? val.toStringAsFixed(0) : '',
                            style: TextStyle(fontSize: 9, color: muted),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 26,
                            height: 85 * ratio,
                            decoration: BoxDecoration(
                              color: m == months.last
                                  ? MizanColors.royalBlue
                                  : MizanColors.royalBlue.withOpacity(0.32),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text('${m['label']}', style: TextStyle(fontSize: 10, color: muted)),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. Spending Heatmap Calendar
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ar ? 'تقويم المصاريف الحراري' : 'Spending Heatmap Calendar',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    if (_selectedDay != null)
                      Text(
                        ar
                            ? 'يوم $_selectedDay: ${(dailyMap[_selectedDay!] ?? 0).toStringAsFixed(0)} $cur'
                            : 'Day $_selectedDay: ${(dailyMap[_selectedDay!] ?? 0).toStringAsFixed(0)} $cur',
                        style: const TextStyle(
                          fontSize: 11,
                          color: MizanColors.royalBlue,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: daysInMonth,
                  itemBuilder: (_, idx) {
                    final day = idx + 1;
                    final spent = dailyMap[day] ?? 0.0;
                    final intensity = spent <= 0 ? 0.0 : (spent / maxDaily).clamp(0.15, 1.0);
                    Color cellColor = isDark ? Colors.white.withOpacity(0.05) : MizanColors.lightBg;
                    if (spent > 0) {
                      if (intensity < 0.4) {
                        cellColor = MizanColors.emerald.withOpacity(0.32);
                      } else if (intensity < 0.75) {
                        cellColor = MizanColors.gold.withOpacity(0.45);
                      } else {
                        cellColor = MizanColors.danger.withOpacity(0.6);
                      }
                    }
                    return GestureDetector(
                      onTap: () => setState(() => _selectedDay = day),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cellColor,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _selectedDay == day ? MizanColors.royalBlue : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: day == now.day ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  ar
                      ? 'أخضر: يوم هادئ · ذهبي: صرف متوسط · أحمر: صرف مرتفع'
                      : 'Green: low spend · Gold: moderate · Red: high spend',
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 6. Smart Category Budget Limits
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'تنبيه الميزانية الذكي (سقف لكل فئة)' : 'Smart Category Budget Caps',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  ar
                      ? 'اضغط على أي فئة لتحديد سقف شهري — يصلك إشعار تلقائي عند 80% و 100%.'
                      : 'Tap any category to set a monthly limit — alerts trigger at 80% & 100%.',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                const SizedBox(height: 12),
                ...budgetCats.map((cat) {
                  final spent = catMap[cat] ?? 0.0;
                  final cap = (num.tryParse('${budgets[cat] ?? 0}') ?? 0).toDouble();
                  final pct = cap > 0 ? (spent / cap).clamp(0.0, 1.0) : 0.0;
                  final barColor = cap > 0 && spent >= cap
                      ? MizanColors.danger
                      : (cap > 0 && spent >= cap * 0.8 ? const Color(0xFFD97706) : MizanColors.emerald);
                  return InkWell(
                    onTap: () => _openSetBudgetDialog(cat, cap),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                MizanState.tCat(cat, ar),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                cap > 0
                                    ? '${spent.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $cur'
                                    : (ar ? 'تحديد سقف +' : 'Set Cap +'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cap > 0 ? barColor : MizanColors.royalBlue,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (cap > 0) ...[
                            const SizedBox(height: 6),
                            LinearProgressIndicator(
                              value: pct,
                              backgroundColor: border,
                              color: barColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final int selectedIndex;

  _DonutChartPainter({
    required this.values,
    required this.colors,
    required this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0.0, (a, b) => a + b);
    if (total <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 16;
    double startAngle = -math.pi / 2;

    for (int i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * 2 * math.pi;
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = (i == selectedIndex) ? 26 : 20
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        math.max(0.02, sweep - 0.03),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) => true;
}
