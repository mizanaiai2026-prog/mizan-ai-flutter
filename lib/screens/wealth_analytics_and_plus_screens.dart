import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/config/app_config.dart';
import '../core/models/finance_engine.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/pdf_report_service.dart';
import '../core/services/play_billing_service.dart';
import '../core/theme/app_theme.dart';
import '../widgets/brand_logo.dart';

/// Analytics, Donut Chart, 6-Month Bars, Heatmap & Budget Caps (Screens 07 & 39).
class AnalyticsScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const AnalyticsScreen({
    super.key,
    required this.state,
    required this.onUpdateState,
  });

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late Map<String, dynamic> _s;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void didUpdateWidget(covariant AnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  void _editBudgetCap(CategorySpec spec, bool isAr, String currency) {
    final caps = Map<String, dynamic>.from(_s['budgetCaps'] as Map);
    final current = FinanceEngine.asDouble(caps[spec.id] ?? caps[spec.labelAr]);
    final ctrl = TextEditingController(
      text: current > 0 ? current.toStringAsFixed(0) : '',
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: ctx.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAr
                  ? 'سقف الميزانية الشهري · ${spec.emoji} ${spec.labelAr}'
                  : 'Monthly Budget Cap · ${spec.emoji} ${spec.labelEn}',
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: isAr
                    ? 'اكتب الحد الأقصى الشهري ($currency) أو 0 لإلغائه'
                    : 'Enter monthly limit ($currency) or 0 to clear',
                filled: true,
                fillColor: ctx.chipColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                final val = FinanceEngine.asDouble(ctrl.text);
                if (val <= 0) {
                  caps.remove(spec.id);
                  caps.remove(spec.labelAr);
                } else {
                  caps[spec.id] = val;
                }
                final next = <String, dynamic>{..._s, 'budgetCaps': caps};
                setState(() => _s = next);
                widget.onUpdateState(next);
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: MizanColors.royalPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              child: Text(
                isAr ? 'حفظ السقف الشهري ✓' : 'Save Monthly Cap ✓',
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
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final blurred = _s['privacyBlur'] == true;
    final currency = (_s['currency'] ?? 'EGP').toString();
    final expenses = FinanceEngine.monthlyExpenses(_s);
    final forecast = FinanceEngine.endOfMonthForecast(_s);
    final breakdown = FinanceEngine.categoryBreakdown(_s);
    final sixMonths = FinanceEngine.sixMonthSeries(_s, isAr);
    final heatmap = FinanceEngine.dailySpendingMap(_s);
    final leaks = FinanceEngine.detectSilentLeaks(_s, isAr);
    final caps = Map<String, dynamic>.from(_s['budgetCaps'] as Map);

    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    var maxDaily = 1.0;
    for (final v in heatmap.values) {
      maxDaily = math.max(maxDaily, v);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr
                  ? 'التحليلات وسقف الميزانية'
                  : 'Analytics & Budget Caps',
              heroCard: FrostedGlassBox(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'مصاريف هذا الشهر' : 'Spent This Month',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        PrivacyBlur(
                          enabled: blurred,
                          child: Text(
                            FinanceEngine.formatCurrency(
                              expenses,
                              currency,
                              isAr,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          isAr ? 'توقّع نهاية الشهر' : 'Month-End Forecast',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        PrivacyBlur(
                          enabled: blurred,
                          child: Text(
                            '${forecast >= 0 ? '+' : '−'}${FinanceEngine.formatCurrency(forecast.abs(), currency, isAr)}',
                            style: TextStyle(
                              color: forecast >= 0
                                  ? MizanColors.emeraldBright
                                  : const Color(0xFFFCA5A5),
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                children: [
                  // Silent Leak Detector Card
                  SurfaceCard(
                    color: context.isDark
                        ? MizanColors.inkNavyElevated
                        : MizanColors.royalSoftTint,
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.radar_rounded,
                              color: MizanColors.royalPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAr
                                  ? 'كاشف التسريبات الصامتة بالذكاء الاصطناعي'
                                  : 'AI Silent Leak Detector',
                              style: const TextStyle(
                                color: MizanColors.royalPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...leaks.map(
                          (tip) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• $tip',
                              style: TextStyle(
                                color: context.textPrimary,
                                fontSize: 12.5,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Donut Chart + Category Breakdown
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'توزيع المصروفات وسقف كل فئة (اضغط لتحديد سقف)'
                              : 'Spending Donut & Category Caps (Tap to set cap)',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: SizedBox(
                            width: 150,
                            height: 150,
                            child: CustomPaint(
                              painter: _DonutChartPainter(
                                slices: breakdown,
                                emptyColor: context.chipColor,
                              ),
                              child: Center(
                                child: PrivacyBlur(
                                  enabled: blurred,
                                  child: Text(
                                    FinanceEngine.formatCurrency(
                                      expenses,
                                      currency,
                                      isAr,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ...FinanceEngine.expenseCategories
                            .where((c) => c.id != 'income')
                            .map((spec) {
                          final matching = breakdown
                              .where((e) => e.key.id == spec.id)
                              .toList();
                          final spent =
                              matching.isNotEmpty ? matching.first.value : 0.0;
                          final cap = FinanceEngine.asDouble(
                            caps[spec.id] ?? caps[spec.labelAr],
                          );
                          if (spent <= 0 && cap <= 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: InkWell(
                                onTap: () =>
                                    _editBudgetCap(spec, isAr, currency),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${spec.emoji} ${spec.label(isAr)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        isAr ? '+ تحديد سقف' : '+ Set Cap',
                                        style: const TextStyle(
                                          color: MizanColors.royalPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }

                          final ratio = cap > 0
                              ? (spent / cap).clamp(0.0, 1.0)
                              : (expenses > 0
                                  ? (spent / expenses).clamp(0.05, 1.0)
                                  : 0.0);
                          final over80 = cap > 0 && (spent / cap) >= 0.8;
                          final over100 = cap > 0 && spent > cap;

                          return InkWell(
                            onTap: () => _editBudgetCap(spec, isAr, currency),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${spec.emoji} ${spec.label(isAr)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      PrivacyBlur(
                                        enabled: blurred,
                                        child: Text(
                                          cap > 0
                                              ? '${FinanceEngine.formatCurrency(spent, currency, isAr)} / ${FinanceEngine.formatCurrency(cap, currency, isAr)}'
                                              : FinanceEngine.formatCurrency(
                                                  spent,
                                                  currency,
                                                  isAr,
                                                ),
                                          style: TextStyle(
                                            color: over100
                                                ? MizanColors.rose
                                                : over80
                                                    ? MizanColors.gold
                                                    : context.textMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  LinearProgressIndicator(
                                    value: ratio,
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(99),
                                    backgroundColor: context.chipColor,
                                    color: over100
                                        ? MizanColors.rose
                                        : over80
                                            ? MizanColors.gold
                                            : spec.color,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // 6-Month Dual Bar Chart
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'مقارنة الدخل والمصروفات (آخر 6 أشهر)'
                              : '6-Month Income vs Expenses',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildSixMonthChart(sixMonths, context),
                      ],
                    ),
                  ),

                  // Spending Heatmap Calendar
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'خريطة حرارة الإنفاق اليومي لهذا الشهر'
                              : 'Daily Spending Heatmap',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: List.generate(daysInMonth, (index) {
                            final day = index + 1;
                            final val = heatmap[day] ?? 0.0;
                            final intensity =
                                val <= 0 ? 0.0 : (val / maxDaily).clamp(0.18, 1.0);
                            return Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: val <= 0
                                    ? context.chipColor
                                    : MizanColors.royalPrimary
                                        .withValues(alpha: intensity),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  color: intensity > 0.55
                                      ? Colors.white
                                      : context.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSixMonthChart(
    List<Map<String, dynamic>> series,
    BuildContext context,
  ) {
    var maxVal = 1.0;
    for (final m in series) {
      maxVal = math.max(maxVal, FinanceEngine.asDouble(m['income']));
      maxVal = math.max(maxVal, FinanceEngine.asDouble(m['expense']));
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: series.map((m) {
        final incH =
            ((FinanceEngine.asDouble(m['income']) / maxVal) * 86).clamp(4.0, 86.0);
        final expH =
            ((FinanceEngine.asDouble(m['expense']) / maxVal) * 86).clamp(4.0, 86.0);
        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 10,
                  height: incH,
                  decoration: BoxDecoration(
                    color: MizanColors.emerald,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 10,
                  height: expH,
                  decoration: BoxDecoration(
                    color: MizanColors.royalPrimary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              (m['label'] ?? '').toString(),
              style: TextStyle(
                color: context.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<MapEntry<CategorySpec, double>> slices;
  final Color emptyColor;

  const _DonutChartPainter({
    required this.slices,
    required this.emptyColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 18.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);

    if (slices.isEmpty) {
      final p = Paint()
        ..color = emptyColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawOval(arcRect, p);
      return;
    }

    var total = 0.0;
    for (final s in slices) {
      total += s.value;
    }
    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * (2 * math.pi);
      final paint = Paint()
        ..color = s.key.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(arcRect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) => true;
}

/// Gold 21K/24K & Foreign Currency Portfolio Screen (Screen 20).
class AssetsPortfolioScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const AssetsPortfolioScreen({
    super.key,
    required this.state,
    required this.onUpdateState,
  });

  @override
  State<AssetsPortfolioScreen> createState() => _AssetsPortfolioScreenState();
}

class _AssetsPortfolioScreenState extends State<AssetsPortfolioScreen> {
  late Map<String, dynamic> _s;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void didUpdateWidget(covariant AssetsPortfolioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  void _save(Map<String, dynamic> next) {
    setState(() => _s = next);
    widget.onUpdateState(next);
  }

  void _openEditRatesSheet(bool isAr) {
    final rates = Map<String, dynamic>.from(_s['marketRates'] as Map);
    final g21 = TextEditingController(
      text: FinanceEngine.asDouble(rates['gold21']).toStringAsFixed(0),
    );
    final g24 = TextEditingController(
      text: FinanceEngine.asDouble(rates['gold24']).toStringAsFixed(0),
    );
    final usd = TextEditingController(
      text: FinanceEngine.asDouble(rates['usd']).toStringAsFixed(2),
    );
    final eur = TextEditingController(
      text: FinanceEngine.asDouble(rates['eur']).toStringAsFixed(2),
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: ctx.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAr ? 'تحديث أسعار السوق الحالية' : 'Update Live Market Rates',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _rateField(
                    ctx,
                    isAr ? 'ذهب عيار 21 (جرام)' : 'Gold 21K / g',
                    g21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _rateField(
                    ctx,
                    isAr ? 'ذهب عيار 24 (جرام)' : 'Gold 24K / g',
                    g24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _rateField(ctx, 'USD (\$)', usd),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _rateField(ctx, 'EUR (€)', eur),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                _save(<String, dynamic>{
                  ..._s,
                  'marketRates': <String, dynamic>{
                    'gold21': FinanceEngine.asDouble(g21.text, 3780),
                    'gold24': FinanceEngine.asDouble(g24.text, 4320),
                    'usd': FinanceEngine.asDouble(usd.text, 49.6),
                    'eur': FinanceEngine.asDouble(eur.text, 53.4),
                  },
                });
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: MizanColors.royalPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              child: Text(
                isAr ? 'حفظ الأسعار ✓' : 'Save Rates ✓',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddHoldingSheet(bool isAr) {
    var assetType = 'gold21';
    final qtyCtrl = TextEditingController();
    final buyCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: ctx.surfaceColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAr ? 'إضافة أصل استثماري (ذهب / عملات)' : 'Add Gold / FX Asset',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  MapEntry('gold21', isAr ? 'ذهب 21' : 'Gold 21K'),
                  MapEntry('gold24', isAr ? 'ذهب 24' : 'Gold 24K'),
                  const MapEntry('usd', 'USD \$'),
                  const MapEntry('eur', 'EUR €'),
                ]
                    .map(
                      (e) => ChoiceChip(
                        label: Text(e.value),
                        selected: assetType == e.key,
                        selectedColor: MizanColors.gold,
                        labelStyle: TextStyle(
                          color: assetType == e.key
                              ? Colors.white
                              : ctx.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setSheet(() => assetType = e.key),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              _rateField(
                ctx,
                isAr ? 'الكمية (بالجرام أو بالعملة)' : 'Quantity (Grams / Units)',
                qtyCtrl,
              ),
              const SizedBox(height: 10),
              _rateField(
                ctx,
                isAr ? 'سعر الشراء للوحدة الواحدة' : 'Purchase Unit Price',
                buyCtrl,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  final qty = FinanceEngine.asDouble(qtyCtrl.text);
                  final rates = _s['marketRates'] as Map;
                  final buy = FinanceEngine.asDouble(
                    buyCtrl.text,
                    FinanceEngine.asDouble(rates[assetType]),
                  );
                  if (qty <= 0) return;
                  final assets = (_s['assets'] as List)
                      .map((e) => Map<String, dynamic>.from(e as Map))
                      .toList();
                  assets.add(<String, dynamic>{
                    'id': 'ast_${DateTime.now().millisecondsSinceEpoch}',
                    'assetType': assetType,
                    'quantity': qty,
                    'buyUnitPrice': buy,
                  });
                  _save(<String, dynamic>{..._s, 'assets': assets});
                  Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: MizanColors.royalPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                child: Text(
                  isAr ? 'إضافة للمحفظة الاستثمارية ✓' : 'Add Holding ✓',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rateField(
    BuildContext ctx,
    String label,
    TextEditingController ctrl,
  ) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: ctx.chipColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final blurred = _s['privacyBlur'] == true;
    final currency = (_s['currency'] ?? 'EGP').toString();
    final rates = Map<String, dynamic>.from(_s['marketRates'] as Map);
    final assets = (_s['assets'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final valuation = FinanceEngine.portfolioValuation(_s);
    final pnl = valuation['profitLoss'] ?? 0.0;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr
                  ? 'محفظة الذهب والعملات'
                  : 'Gold & FX Wealth Portfolio',
              heroCard: FrostedGlassBox(
                child: Column(
                  children: [
                    Text(
                      isAr
                          ? 'القيمة السوقية الحالية لأصولك'
                          : 'Current Market Value of Holdings',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.84),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PrivacyBlur(
                      enabled: blurred,
                      child: Text(
                        FinanceEngine.formatCurrency(
                          valuation['currentValue'] ?? 0,
                          currency,
                          isAr,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${pnl >= 0 ? '▲ +' : '▼ −'}${FinanceEngine.formatCurrency(pnl.abs(), currency, isAr)}',
                      style: TextStyle(
                        color: pnl >= 0
                            ? MizanColors.emeraldBright
                            : const Color(0xFFFCA5A5),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                children: [
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAr ? 'نبض أسعار السوق' : 'Market Pulse Rates',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextButton(
                              onPressed: () => _openEditRatesSheet(isAr),
                              child: Text(
                                isAr ? 'تحديث الأسعار' : 'Update Rates',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _ratePill(
                              isAr ? 'ذهب 21' : 'Gold 21K',
                              '${FinanceEngine.asDouble(rates['gold21']).toStringAsFixed(0)}',
                            ),
                            _ratePill(
                              'USD \$',
                              FinanceEngine.asDouble(rates['usd'])
                                  .toStringAsFixed(2),
                            ),
                            _ratePill(
                              'EUR €',
                              FinanceEngine.asDouble(rates['eur'])
                                  .toStringAsFixed(2),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openAddHoldingSheet(isAr),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MizanColors.royalPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      isAr ? 'إضافة ذهب أو عملة أجنبية' : 'Add Gold / FX Holding',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...List.generate(assets.length, (i) {
                    final a = assets[i];
                    final t = (a['assetType'] ?? 'gold21').toString();
                    final qty = FinanceEngine.asDouble(a['quantity']);
                    final live = FinanceEngine.asDouble(rates[t]);
                    final label = t == 'gold21'
                        ? (isAr ? 'ذهب عيار 21' : 'Gold 21K')
                        : t == 'gold24'
                            ? (isAr ? 'ذهب عيار 24' : 'Gold 24K')
                            : t.toUpperCase();

                    return SurfaceCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          const GlossyIconBadge(
                            icon: Icons.diamond_rounded,
                            baseColor: MizanColors.gold,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$label · $qty',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                PrivacyBlur(
                                  enabled: blurred,
                                  child: Text(
                                    FinanceEngine.formatCurrency(
                                      qty * live,
                                      currency,
                                      isAr,
                                    ),
                                    style: const TextStyle(
                                      color: MizanColors.royalPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: context.textMuted,
                            ),
                            onPressed: () {
                              assets.removeAt(i);
                              _save(<String, dynamic>{..._s, 'assets': assets});
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratePill(String title, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.chipColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(color: context.textMuted, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          Text(
            val,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Smart Purchase Decision Simulator Screen (Screen 21).
class PurchaseSimulatorScreen extends StatefulWidget {
  final Map<String, dynamic> state;

  const PurchaseSimulatorScreen({super.key, required this.state});

  @override
  State<PurchaseSimulatorScreen> createState() =>
      _PurchaseSimulatorScreenState();
}

class _PurchaseSimulatorScreenState extends State<PurchaseSimulatorScreen> {
  final _itemCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  int _months = 1; // 1 = Cash, >1 = Installments

  @override
  void dispose() {
    _itemCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final currency = (widget.state['currency'] ?? 'EGP').toString();
    final safe = FinanceEngine.safeToSpend(widget.state);
    final salary = math.max(
      FinanceEngine.monthlyIncome(widget.state),
      FinanceEngine.asDouble(widget.state['monthlySalary']),
    );
    final workHours = FinanceEngine.asInt(widget.state['workDaysPerMonth'], 22) *
        FinanceEngine.asInt(widget.state['workHoursPerDay'], 8);
    final hourlyRate = salary > 0 && workHours > 0 ? salary / workHours : 50.0;

    final price = FinanceEngine.asDouble(_priceCtrl.text);
    final monthlyImpact = _months > 1 ? price / _months : price;
    final hoursNeeded = price > 0 ? (price / hourlyRate).round() : 0;

    Color verdictColor = MizanColors.emerald;
    String verdictText = isAr
        ? 'قرار آمن تماماً ✓ — يستهلك أقل من 35% من رصيدك المتاح للصرف.'
        : 'Safe Purchase ✓ — Uses under 35% of your Safe-to-Spend balance.';
    if (monthlyImpact > safe) {
      verdictColor = MizanColors.rose;
      verdictText = isAr
          ? 'تحذير مالي ⚠️ — القيمة تتجاوز المتاح للصرف بأمان هذا الشهر. يفضّل التأجيل أو التقسيط الأطول.'
          : 'High Risk ⚠️ — Exceeds your Safe-to-Spend balance. Consider delaying or splitting over more months.';
    } else if (monthlyImpact > safe * 0.45) {
      verdictColor = MizanColors.gold;
      verdictText = isAr
          ? 'تروَّ قليلاً ⏳ — الشراء ممكن لكنه سيستهلك أكثر من نصف سيولتك الحرة هذا الشهر.'
          : 'Moderate Impact ⏳ — Affordable, but consumes over 45% of your free liquidity.';
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr ? 'محاكي قرارات الشراء الذكي' : 'Smart Purchase Simulator',
              subtitle: isAr
                  ? 'اختبر تأثير أي مشتريات على توازنك قبل الدفع'
                  : 'Test how a purchase impacts your balance before buying',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _itemCtrl,
                            decoration: InputDecoration(
                              labelText: isAr
                                  ? 'ماذا تفكر أن تشتري؟ (مثال: موبايل جديد)'
                                  : 'What do you want to buy?',
                              filled: true,
                              fillColor: context.chipColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _priceCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText:
                                  isAr ? 'السعر الإجمالي ($currency)' : 'Total Price ($currency)',
                              filled: true,
                              fillColor: context.chipColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isAr ? 'طريقة السداد:' : 'Payment Plan:',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [1, 3, 6, 12, 24].map((m) {
                              final sel = _months == m;
                              return ChoiceChip(
                                label: Text(
                                  m == 1
                                      ? (isAr ? 'كاش فوري' : 'Cash')
                                      : (isAr ? '$m أشهر' : '${m}m'),
                                ),
                                selected: sel,
                                selectedColor: MizanColors.royalPrimary,
                                labelStyle: TextStyle(
                                  color: sel
                                      ? Colors.white
                                      : context.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSelected: (_) => setState(() => _months = m),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    if (price > 0) ...[
                      const SizedBox(height: 14),
                      SurfaceCard(
                        border: Border.all(
                          color: verdictColor.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              verdictText,
                              style: TextStyle(
                                color: verdictColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Divider(height: 22),
                            Text(
                              isAr
                                  ? '• العبء الشهري: ${FinanceEngine.formatCurrency(monthlyImpact, currency, true)}\n• المتبقي من المتاح للصرف: ${FinanceEngine.formatCurrency(math.max(0, safe - monthlyImpact), currency, true)}\n• يعادل من وقت عملك الفعلي: $hoursNeeded ساعة عمل تقريباً.'
                                  : '• Monthly Impact: ${FinanceEngine.formatCurrency(monthlyImpact, currency, false)}\n• Remaining Safe-to-Spend: ${FinanceEngine.formatCurrency(math.max(0, safe - monthlyImpact), currency, false)}\n• Work-time equivalent: ~$hoursNeeded work hours.',
                              style: TextStyle(
                                color: context.textPrimary,
                                fontSize: 13,
                                height: 1.65,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Smart Tools, 2.5% Zakat Calculator & Referral Screen (Screen 22).
class SmartToolsAndZakatScreen extends StatefulWidget {
  final Map<String, dynamic> state;

  const SmartToolsAndZakatScreen({super.key, required this.state});

  @override
  State<SmartToolsAndZakatScreen> createState() =>
      _SmartToolsAndZakatScreenState();
}

class _SmartToolsAndZakatScreenState extends State<SmartToolsAndZakatScreen> {
  final _fxAmountCtrl = TextEditingController(text: '100');

  @override
  void dispose() {
    _fxAmountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final currency = (widget.state['currency'] ?? 'EGP').toString();
    final rates = (widget.state['marketRates'] as Map?) ?? const {};
    final gold24 = FinanceEngine.asDouble(rates['gold24'], 4320);
    final usdRate = FinanceEngine.asDouble(rates['usd'], 49.6);

    final cash = FinanceEngine.totalLiquidity(widget.state);
    final portfolio =
        FinanceEngine.portfolioValuation(widget.state)['currentValue'] ?? 0.0;
    final zakatableWealth = cash + portfolio;
    final nisab = 85.0 * gold24;
    final zakatDue = zakatableWealth >= nisab ? zakatableWealth * 0.025 : 0.0;

    final usdInput = FinanceEngine.asDouble(_fxAmountCtrl.text);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr
                  ? 'الأدوات الذكية وحاسبة الزكاة'
                  : 'Smart Tools & Zakat Calculator',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                children: [
                  // 2.5% Zakat Card
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const GlossyIconBadge(
                              icon: Icons.mosque_rounded,
                              baseColor: MizanColors.emerald,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? 'حاسبة زكاة المال التلقائية (2.5%)'
                                        : 'Automated Zakat Calculator (2.5%)',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    isAr
                                        ? 'نصاب 85 جرام ذهب عيار 24 = ${FinanceEngine.formatCurrency(nisab, currency, true)}'
                                        : '85g 24K Gold Nisab = ${FinanceEngine.formatCurrency(nisab, currency, false)}',
                                    style: TextStyle(
                                      color: context.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                        Text(
                          isAr
                              ? 'إجمالي الوعاء الزكوي (السيولة + الذهب والعملات): ${FinanceEngine.formatCurrency(zakatableWealth, currency, true)}'
                              : 'Total Zakatable Wealth: ${FinanceEngine.formatCurrency(zakatableWealth, currency, false)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: MizanColors.emerald.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            zakatableWealth >= nisab
                                ? (isAr
                                    ? 'مقدار الزكاة المستحقة (عند حولان الحول): ${FinanceEngine.formatCurrency(zakatDue, currency, true)}'
                                    : 'Annual Zakat Due (2.5%): ${FinanceEngine.formatCurrency(zakatDue, currency, false)}')
                                : (isAr
                                    ? 'لم يبلغ إجمالي المال النصاب الشرعي بعد.'
                                    : 'Total wealth is currently below the Nisab threshold.'),
                            style: const TextStyle(
                              color: MizanColors.emerald,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Quick USD Converter
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'محوّل الدولار السريع (1\$ = $usdRate)'
                              : 'Quick USD Converter (1\$ = $usdRate)',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _fxAmountCtrl,
                          onChanged: (_) => setState(() {}),
                          keyboardType:
                              const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: isAr ? 'المبلغ بالدولار (\$)' : 'Amount in USD (\$)',
                            filled: true,
                            fillColor: context.chipColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '= ${FinanceEngine.formatCurrency(usdInput * usdRate, currency, isAr)}',
                          style: const TextStyle(
                            color: MizanColors.royalPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Invite Friends Card
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'شارك تطبيق ميزان AI مع أصدقائك 🚀'
                              : 'Invite Friends to Mizan AI 🚀',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            Share.share(
                              isAr
                                  ? 'جرّب تطبيق ميزان AI (v${AppConfig.appVersion}) لإدارة ميزانيتك ومصاريفك بذكاء ووضوح!'
                                  : 'Check out Mizan AI (v${AppConfig.appVersion}) — Smart & Clear Personal Finance!',
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MizanColors.royalPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: Text(
                            isAr ? 'مشاركة التطبيق الآن' : 'Share Mizan AI',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Monthly Wrapped Story Screen matching Figma Screen 24.
class MonthlyWrappedScreen extends StatelessWidget {
  final Map<String, dynamic> state;

  const MonthlyWrappedScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final isAr = (state['lang'] ?? 'ar') == 'ar';
    final currency = (state['currency'] ?? 'EGP').toString();
    final income = FinanceEngine.monthlyIncome(state);
    final exp = FinanceEngine.monthlyExpenses(state);
    final score = FinanceEngine.balanceScore(state);
    final streak = FinanceEngine.streakDays(state);
    final breakdown = FinanceEngine.categoryBreakdown(state);
    final topCat = breakdown.isNotEmpty
        ? '${breakdown.first.key.emoji} ${breakdown.first.key.label(isAr)}'
        : (isAr ? 'بداية متوازنة ✨' : 'Clean Start ✨');

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                MizanColors.inkNavy,
                MizanColors.royalDarkest,
                MizanColors.royalNavy,
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        isAr ? 'ملخص الشهر القصصي ✨' : 'Monthly Wrapped ✨',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                  const Spacer(),
                  const Center(
                    child: StackedCoinsIllustration(width: 112, height: 96),
                  ),
                  const SizedBox(height: 18),
                  FrostedGlassBox(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Text(
                          isAr ? 'مؤشر توازنك هذا الشهر' : 'Your Monthly Balance Score',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$score / 100',
                          style: const TextStyle(
                            color: MizanColors.emeraldBright,
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Divider(color: Colors.white24, height: 26),
                        _wrappedRow(
                          isAr ? 'إجمالي الدخل' : 'Monthly Income',
                          FinanceEngine.formatCurrency(income, currency, isAr),
                        ),
                        const SizedBox(height: 10),
                        _wrappedRow(
                          isAr ? 'إجمالي المصروفات' : 'Monthly Spending',
                          FinanceEngine.formatCurrency(exp, currency, isAr),
                        ),
                        const SizedBox(height: 10),
                        _wrappedRow(
                          isAr ? 'أعلى فئة إنفاق' : 'Top Category',
                          topCat,
                        ),
                        const SizedBox(height: 10),
                        _wrappedRow(
                          isAr ? 'أيام الالتزام المتتالية' : 'Active Streak',
                          '🔥 $streak',
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () {
                      Share.share(
                        isAr
                            ? 'حققت مؤشر توازن مالي $score/100 هذا الشهر على تطبيق ميزان AI ✨'
                            : 'I achieved a $score/100 Financial Balance Score this month on Mizan AI ✨',
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: MizanColors.royalNavy,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 19),
                    label: Text(
                      isAr ? 'مشاركة بطاقة الإنجاز' : 'Share Wrapped Card',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wrappedRow(String k, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          k,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.76),
            fontSize: 13,
          ),
        ),
        Text(
          v,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// Google Play Automated 3-Column Plus Paywall Screen matching Figma `16:679` (Screen 23).
class GooglePlayPlusScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> remoteSettings;
  final ValueChanged<Map<String, dynamic>> onProfileUpdated;

  const GooglePlayPlusScreen({
    super.key,
    required this.state,
    required this.profile,
    required this.remoteSettings,
    required this.onProfileUpdated,
  });

  @override
  State<GooglePlayPlusScreen> createState() => _GooglePlayPlusScreenState();
}

class _GooglePlayPlusScreenState extends State<GooglePlayPlusScreen> {
  String _selectedSku = AppConfig.skuYearly;
  bool _showPromo = false;
  bool _redeemingPromo = false;
  final _promoCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    PlayBillingService.instance.initialize();
  }

  @override
  void dispose() {
    _promoCtrl.dispose();
    super.dispose();
  }

  Future<void> _buySelected(bool isAr) async {
    final err = await PlayBillingService.instance.buyPlan(
      sku: _selectedSku,
      isAr: isAr,
    );
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
    }
  }

  Future<void> _restore(bool isAr) async {
    final msg = await PlayBillingService.instance.restorePurchases(
      currentProfile: widget.profile,
      isAr: isAr,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _redeemPromo(bool isAr) async {
    final code = _promoCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() => _redeemingPromo = true);
    final res = await CloudSyncService.instance.redeemPromoCode(code);
    if (!mounted) return;
    setState(() => _redeemingPromo = false);
    if (res['ok'] == true) {
      final snap = await CloudSyncService.instance.pullFromCloud(
        currentLocalState: widget.state,
      );
      if (snap.profile != null) {
        widget.onProfileUpdated(snap.profile!);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم تفعيل الكود الترويجي وترقية حسابك إلى Mizan Plus بنجاح 🎉'
                : 'Promo code activated! Welcome to Mizan Plus 🎉',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['error'] ?? '').toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final isPlus = FinanceEngine.isPlusUser(widget.profile);
    final sourceLabel = FinanceEngine.planSourceLabel(widget.profile, isAr);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: AnimatedBuilder(
        animation: PlayBillingService.instance,
        builder: (context, _) {
          final billing = PlayBillingService.instance;
          final monthlyPrice = billing.displayPriceForSku(
            AppConfig.skuMonthly,
            widget.remoteSettings,
            isAr,
          );
          final yearlyPrice = billing.displayPriceForSku(
            AppConfig.skuYearly,
            widget.remoteSettings,
            isAr,
          );
          final lifetimePrice = billing.displayPriceForSku(
            AppConfig.skuLifetime,
            widget.remoteSettings,
            isAr,
          );

          return Scaffold(
            body: Column(
              children: [
                RoyalHeroHeader(
                  title: isAr ? 'باقة Mizan Plus 👑' : 'Mizan Plus 👑',
                  subtitle: isAr
                      ? 'افتح القوة الكاملة للمستشار الذكي بلا حدود وبدون إعلانات'
                      : 'Unlock unlimited AI Advisor, OCR & zero ads',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isPlus)
                          SurfaceCard(
                            margin: const EdgeInsets.only(bottom: 14),
                            border: Border.all(
                              color: MizanColors.emerald,
                              width: 1.5,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  color: MizanColors.emerald,
                                  size: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAr
                                            ? 'اشتراك Mizan Plus مفعّل على حسابك ✓'
                                            : 'Mizan Plus is Active on Your Account ✓',
                                        style: const TextStyle(
                                          color: MizanColors.emerald,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        sourceLabel,
                                        style: TextStyle(
                                          color: context.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // 3 Side-by-Side Vertical Tier Cards (Monthly | Yearly Best Value | Lifetime)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _tierCard(
                                context,
                                sku: AppConfig.skuMonthly,
                                badge: isAr ? 'مرن' : 'Flexible',
                                title: isAr ? 'شهري' : 'Monthly',
                                price: monthlyPrice,
                                period: isAr ? '/ شهر' : '/ month',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _tierCard(
                                context,
                                sku: AppConfig.skuYearly,
                                badge: isAr ? 'الأوفر 37%' : 'Save 37%',
                                title: isAr ? 'سنوي' : 'Annual',
                                price: yearlyPrice,
                                period: isAr ? '/ سنة' : '/ year',
                                featuredDark: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _tierCard(
                                context,
                                sku: AppConfig.skuLifetime,
                                badge: isAr ? 'دفعة واحدة' : 'One-Time',
                                title: isAr ? 'مدى الحياة' : 'Lifetime',
                                price: lifetimePrice,
                                period: isAr ? 'للأبد' : 'forever',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Exclusive Features List Card
                        SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'مميزات Mizan Plus الحصرية ✨'
                                    : 'Exclusive Mizan Plus Features ✨',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (final feat in (isAr
                                  ? const [
                                      'مستشار مالي ذكي (AI Advisor) متصل بأرقامك بلا حدود',
                                      'تصوير الفواتير والإدخال الصوتي الذكي بدون حد يومي',
                                      'تقارير مالية تنفيذية PDF بشعار رسمي وبدون إعلانات نهائياً',
                                      'كاشف التسريبات الصامتة وتوقعات نهاية الشهر اللحظية',
                                    ]
                                  : const [
                                      'Unlimited Smart AI Financial Advisor tailored to your numbers',
                                      'Unlimited Receipt Camera OCR & Voice Dictation',
                                      'Executive 2-Page A4 PDF Statements & 100% Ad-Free experience',
                                      'Proactive Silent Leak Detector & End-of-Month Forecasting',
                                    ]))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: MizanColors.emerald,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          feat,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Official Google Play Billing Card (#00875F)
                        SurfaceCard(
                          border: Border.all(
                            color: MizanColors.royalPrimary
                                .withValues(alpha: 0.35),
                            width: 1.3,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: MizanColors.googlePlayGreen
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Google Play Billing ▶',
                                      style: TextStyle(
                                        color: MizanColors.googlePlayGreen,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    isAr ? 'تفعيل فوري وآمن' : 'Instant & Secure',
                                    style: TextStyle(
                                      color: context.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton(
                                onPressed: billing.isProcessingPurchase
                                    ? null
                                    : () => _buySelected(isAr),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MizanColors.googlePlayGreen,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 15),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                                child: billing.isProcessingPurchase
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        isAr
                                            ? 'اشترك الآن عبر Google Play'
                                            : 'Subscribe Now via Google Play',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: billing.isProcessingPurchase
                                    ? null
                                    : () => _restore(isAr),
                                child: Text(
                                  isAr
                                      ? 'استعادة المشتريات السابقة من Google Play'
                                      : 'Restore Previous Google Play Purchases',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _showPromo = !_showPromo),
                            child: Text(
                              isAr
                                  ? 'هل لديك كود تفعيل ترويجي؟'
                                  : 'Have a promotional code?',
                              style: TextStyle(
                                color: context.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (_showPromo)
                          SurfaceCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _promoCtrl,
                                    decoration: InputDecoration(
                                      hintText:
                                          isAr ? 'أدخل الكود هنا' : 'Enter code',
                                      filled: true,
                                      fillColor: context.chipColor,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: _redeemingPromo
                                      ? null
                                      : () => _redeemPromo(isAr),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: MizanColors.royalPrimary,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(isAr ? 'تفعيل' : 'Apply'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tierCard(
    BuildContext context, {
    required String sku,
    required String badge,
    required String title,
    required String price,
    required String period,
    bool featuredDark = false,
  }) {
    final selected = _selectedSku == sku;
    final bg = featuredDark ? MizanColors.inkNavy : context.surfaceColor;
    final fg = featuredDark ? Colors.white : context.textPrimary;

    return GestureDetector(
      onTap: () => setState(() => _selectedSku = sku),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? (featuredDark ? MizanColors.goldSoft : MizanColors.royalPrimary)
                : context.borderColor,
            width: selected ? 2.2 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: MizanColors.royalPrimary.withValues(alpha: 0.18),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: featuredDark
                    ? MizanColors.gold.withValues(alpha: 0.24)
                    : MizanColors.royalPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                badge,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: featuredDark
                      ? MizanColors.goldSoft
                      : MizanColors.royalPrimary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                color: fg,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              price,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: featuredDark
                    ? MizanColors.goldSoft
                    : MizanColors.royalPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              period,
              style: TextStyle(
                color: featuredDark
                    ? Colors.white70
                    : context.textMuted,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive 2-Page A4 PDF Financial Report Preview & Share Screen (`71:1261` / Screen 46).
class PdfReportPreviewScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final Map<String, dynamic>? profile;

  const PdfReportPreviewScreen({
    super.key,
    required this.state,
    required this.profile,
  });

  @override
  State<PdfReportPreviewScreen> createState() => _PdfReportPreviewScreenState();
}

class _PdfReportPreviewScreenState extends State<PdfReportPreviewScreen> {
  late bool _reportIsAr;
  Uint8List? _cachedBytes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reportIsAr = (widget.state['lang'] ?? 'ar') == 'ar';
  }

  Future<Uint8List> _generatePdf() async {
    final bytes = await PdfReportService.buildExecutiveReportPdf(
      state: widget.state,
      profile: widget.profile,
      isAr: _reportIsAr,
    );
    _cachedBytes = bytes;
    return bytes;
  }

  Future<void> _sharePdf() async {
    setState(() => _busy = true);
    try {
      final bytes = _cachedBytes ?? await _generatePdf();
      await PdfReportService.sharePdfBytes(bytes, isAr: _reportIsAr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uiIsAr = (widget.state['lang'] ?? 'ar') == 'ar';
    return Directionality(
      textDirection: uiIsAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: uiIsAr
                  ? 'معاينة التقرير المالي (A4 PDF)'
                  : 'A4 Financial PDF Report',
              subtitle: uiIsAr
                  ? 'صفحتان جاهزتان للطباعة والمشاركة · الإصدار v${AppConfig.appVersion}'
                  : '2-Page Print-Ready Statement · v${AppConfig.appVersion}',
              heroCard: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _reportIsAr = true;
                        _cachedBytes = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _reportIsAr
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '✓ عربي (RTL PDF)',
                          style: TextStyle(
                            color: _reportIsAr
                                ? MizanColors.royalNavy
                                : Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _reportIsAr = false;
                        _cachedBytes = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: !_reportIsAr
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'English (LTR PDF)',
                          style: TextStyle(
                            color: !_reportIsAr
                                ? MizanColors.royalNavy
                                : Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: PdfPreview(
                    key: ValueKey<bool>(_reportIsAr),
                    build: (_) => _generatePdf(),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    allowPrinting: true,
                    allowSharing: false,
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _sharePdf,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MizanColors.royalPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: Text(
                          uiIsAr
                              ? 'مشاركة وحفظ PDF'
                              : 'Share & Save PDF',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => PdfReportService.exportAndShareCsv(
                          state: widget.state,
                          isAr: uiIsAr,
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        child: const Text(
                          'CSV',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// About Mizan AI & Privacy Policy Screen (Screen 43 — First Release v1.0.0).
class AboutPrivacyScreen extends StatelessWidget {
  final bool isAr;
  final Map<String, dynamic> remoteSettings;

  const AboutPrivacyScreen({
    super.key,
    required this.isAr,
    required this.remoteSettings,
  });

  @override
  Widget build(BuildContext context) {
    final policyText = (remoteSettings['privacy_policy_text'] ??
                (isAr
                    ? remoteSettings['privacy_policy_ar']
                    : remoteSettings['privacy_policy_en']))
            ?.toString()
            .trim() ??
        '';
    final resolvedPolicy = policyText.isNotEmpty
        ? policyText
        : FinanceEngine.defaultPrivacyPolicy(isAr);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr ? 'عن ميزان AI والخصوصية' : 'About Mizan AI & Privacy',
              subtitle: isAr
                  ? 'الإصدار الأول الرسمي · v${AppConfig.appVersion}'
                  : 'Official First Release · v${AppConfig.appVersion}',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                child: Column(
                  children: [
                    SurfaceCard(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        children: [
                          const MizanLogo(size: 68),
                          const SizedBox(height: 12),
                          Text(
                            isAr ? AppConfig.appNameAr : AppConfig.appNameEn,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'الإصدار الأول (v${AppConfig.appVersion})'
                                : 'First Release (v${AppConfig.appVersion})',
                            style: const TextStyle(
                              color: MizanColors.royalPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isAr
                                ? 'رفيقك الذكي لإدارة ميزانيتك الشخصية، تتبع المصروفات والمحافظ والذهب والجمعيات، وبناء عادات ادخار واضحة ومستقرة.'
                                : 'Your smart personal finance companion for budgets, multi-wallets, gold/FX wealth, and clear daily balance.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.textMuted,
                              fontSize: 12.8,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SurfaceCard(
                      child: Text(
                        resolvedPolicy,
                        style: TextStyle(
                          color: context.textPrimary,
                          fontSize: 13,
                          height: 1.75,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
