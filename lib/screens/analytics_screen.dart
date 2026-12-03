import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/models/mizan_state.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'finance_screens.dart';

class AnalyticsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;

  const AnalyticsScreen({
    super.key,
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
    MizanColors.emerald,
    MizanColors.royalBlue,
    MizanColors.gold,
    Color(0xFFA78BFA),
    Color(0xFF38BDF8),
    Color(0xFFF59E0B),
    MizanColors.danger,
  ];

  void _openSetBudgetDialog(String category, double currentCap) {
    final ctrl = TextEditingController(text: currentCap > 0 ? currentCap.toStringAsFixed(0) : '');
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('سقف ميزانية «$category»', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'الحد الأقصى الشهري (اتركه 0 للإلغاء)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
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
              child: const Text('حفظ السقف', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final catMap = MizanState.monthlyCategoryTotals(widget.data);
    final totalExp = catMap.values.fold(0.0, (a, b) => a + b);
    final entries = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final budgets = Map<String, dynamic>.from(widget.data['categoryBudgets'] ?? {});
    final dailyMap = MizanState.dailySpendCurrentMonth(widget.data);
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final maxDaily = dailyMap.values.isEmpty ? 1.0 : dailyMap.values.reduce(math.max);

    // 6-Month Spending Trend
    final months = <Map<String, dynamic>>[];
    for (int i = 5; i >= 0; i--) {
      final dt = DateTime(now.year, now.month - i, 1);
      final ym = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      months.add({'label': '${dt.month}/${dt.year % 100}', 'val': MizanState.monthlyExpenses(widget.data, ymOverride: ym)});
    }
    final maxMonth = months.map((m) => m['val'] as double).fold(1.0, math.max);

    // Forecast & Leak Detector
    final forecast = MizanState.endOfMonthForecast(widget.data);
    final leaks = MizanState.detectSilentLeaks(widget.data);

    final budgetCats = ['أكل وشرب', 'قهوة', 'مواصلات', 'مشتريات البيت', 'فواتير', 'تسوق', 'أخرى'];

    return SubPageShell(
      title: 'التحليلات والميزانية الذكية',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. END-OF-MONTH CASHFLOW FORECAST (PLUS)
          mizanCard(
            context,
            borderColor: (forecast >= 0 ? MizanColors.emerald : MizanColors.danger).withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('توقّع رصيد آخر الشهر', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(6)), child: const Text('PLUS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: MizanColors.charcoal))),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!widget.isPlus)
                  const Text('يحسب معدل صرفك اليومي والتزاماتك القادمة ويتوقع رصيدك يوم 30. متاح لمشتركي Plus.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark))
                else ...[
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('${forecast.toStringAsFixed(0)} $cur', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: forecast >= 0 ? MizanColors.emerald : MizanColors.danger)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    forecast >= 0
                        ? 'ماشي بمعدل صرف متوازن — متوقع يتبقى معاك الرصيد ده آخر الشهر.'
                        : 'تحذير: بمعدل صرفك الحالي ممكن تحتاج تقلل مصاريفك اليومية قبل آخر الشهر.',
                    style: const TextStyle(fontSize: 11.5, color: MizanColors.mutedDark),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. SILENT LEAK DETECTOR (PLUS)
          mizanCard(
            context,
            borderColor: (leaks['isWarning'] == true ? MizanColors.gold : MizanColors.darkBorder).withOpacity(0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(children: [Icon(Icons.water_drop_outlined, size: 18, color: MizanColors.gold), SizedBox(width: 6), Text('كاشف التسريب المالي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))]),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(6)), child: const Text('PLUS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: MizanColors.charcoal))),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!widget.isPlus)
                  const Text('يكشف الاشتراكات المنسية والمصاريف الصغيرة المتكررة وتأثيرها السنوي. متاح لباقة Plus.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark))
                else ...[
                  Text('الاشتراكات الشهرية: ${(leaks['subsMonthly'] as double).toStringAsFixed(0)} $cur · القهوة والأكل: ${(leaks['coffeeFoodMonthly'] as double).toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('الأثر السنوي المتوقع: ${(leaks['yearlyImpact'] as double).toStringAsFixed(0)} $cur / سنة', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. INTERACTIVE DONUT CHART (CATEGORY BREAKDOWN)
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('توزيع مصاريف الشهر (رسم تفاعلي)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                if (entries.isEmpty)
                  const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('سجّل مصاريف هذا الشهر لظهور الرسم البياني.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark))))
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
                              colors: List.generate(entries.length, (i) => _chartColors[i % _chartColors.length]),
                              selectedIndex: _selectedCat == null ? -1 : entries.indexWhere((e) => e.key == _selectedCat),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_selectedCat ?? 'الإجمالي', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                              Text(
                                '${(_selectedCat != null ? (catMap[_selectedCat] ?? 0) : totalExp).toStringAsFixed(0)} $cur',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8, runSpacing: 8,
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
                            color: active ? color.withOpacity(0.22) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: active ? color : MizanColors.darkBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                              const SizedBox(width: 6),
                              Text('${e.key} ($pct%)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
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

          // 4. 6-MONTH SPENDING COMPARISON BAR CHART
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مقارنة مصاريف آخر 6 شهور', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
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
                          Text(val > 0 ? val.toStringAsFixed(0) : '', style: const TextStyle(fontSize: 9, color: MizanColors.mutedDark)),
                          const SizedBox(height: 4),
                          Container(
                            width: 26,
                            height: 85 * ratio,
                            decoration: BoxDecoration(
                              color: m == months.last ? MizanColors.emerald : MizanColors.royalBlue.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text('${m['label']}', style: const TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. SPENDING HEATMAP CALENDAR
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('تقويم المصاريف الحراري', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    if (_selectedDay != null)
                      Text('يوم $_selectedDay: ${(dailyMap[_selectedDay!] ?? 0).toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 6, mainAxisSpacing: 6),
                  itemCount: daysInMonth,
                  itemBuilder: (_, idx) {
                    final day = idx + 1;
                    final spent = dailyMap[day] ?? 0.0;
                    final intensity = spent <= 0 ? 0.0 : (spent / maxDaily).clamp(0.15, 1.0);
                    Color cellColor = Colors.white.withOpacity(0.05);
                    if (spent > 0) {
                      if (intensity < 0.4) cellColor = MizanColors.emerald.withOpacity(0.35);
                      else if (intensity < 0.75) cellColor = MizanColors.gold.withOpacity(0.5);
                      else cellColor = MizanColors.danger.withOpacity(0.65);
                    }
                    return GestureDetector(
                      onTap: () => setState(() => _selectedDay = day),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cellColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _selectedDay == day ? Colors.white : Colors.transparent, width: 1.3),
                        ),
                        alignment: Alignment.center,
                        child: Text('$day', style: TextStyle(fontSize: 11, fontWeight: day == now.day ? FontWeight.w700 : FontWeight.w500)),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                const Text('أخضر: يوم هادئ · ذهبي: صرف متوسط · أحمر: صرف مرتفع', style: TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 6. SMART CATEGORY BUDGET LIMITS & ALERTS
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('تنبيه الميزانية الذكي (سقف لكل فئة)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('اضغط على أي فئة لتحديد سقف شهري — يصلك إشعار تلقائي عند 80% و 100%.', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                const SizedBox(height: 12),
                ...budgetCats.map((cat) {
                  final spent = catMap[cat] ?? 0.0;
                  final cap = (num.tryParse('${budgets[cat] ?? 0}') ?? 0).toDouble();
                  final pct = cap > 0 ? (spent / cap).clamp(0.0, 1.0) : 0.0;
                  final barColor = cap > 0 && spent >= cap ? MizanColors.danger : (cap > 0 && spent >= cap * 0.8 ? MizanColors.gold : MizanColors.emerald);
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
                              Text(cat, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              Text(cap > 0 ? '${spent.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $cur' : 'تحديد سقف +', style: TextStyle(fontSize: 11.5, color: cap > 0 ? barColor : MizanColors.emerald, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          if (cap > 0) ...[
                            const SizedBox(height: 6),
                            LinearProgressIndicator(value: pct, backgroundColor: Colors.white12, color: barColor, borderRadius: BorderRadius.circular(8)),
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

  _DonutChartPainter({required this.values, required this.colors, required this.selectedIndex});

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
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, sweep - 0.03, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) => true;
}
