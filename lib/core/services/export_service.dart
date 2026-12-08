import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../models/mizan_state.dart';
import '../theme/mizan_theme.dart';

class ExportService {
  static Future<void> exportCsv(Map<String, dynamic> data) async {
    final txs = List<Map<String, dynamic>>.from(data['transactions'] ?? []);
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final buf = StringBuffer('\uFEFFDate,Type,Category,Amount,Currency,Wallet,Notes\n');
    for (final t in txs) {
      final notes = '${t['notes'] ?? ''}'.replaceAll(',', ' ');
      buf.writeln(
        '${t['date']},${t['type']},${t['category']},${t['amount']},${t['currency'] ?? cur},${t['walletName'] ?? 'Cash'},$notes',
      );
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mizan_ai_statement_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buf.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'Mizan AI Financial Statement (CSV)');
  }

  /// Generates the 2-Page A4 Print-Ready Executive Financial & Transactions Statement (Arabic RTL & English LTR)
  static Future<Uint8List> buildProPdfBytes(
    Map<String, dynamic> data, {
    String userName = 'مستخدم ميزان',
    String userCode = 'MZ-USER',
    bool? isArOverride,
  }) async {
    final isAr = isArOverride ?? ((data['settings']?['lang'] ?? 'ar') == 'ar');
    pw.Font regFont;
    pw.Font boldFont;
    try {
      regFont = await PdfGoogleFonts.alexandriaRegular();
      boldFont = await PdfGoogleFonts.alexandriaBold();
    } catch (_) {
      regFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
    }

    final doc = pw.Document(
      title: isAr ? 'تقرير ميزان AI المالي' : 'Mizan AI Financial Report',
      author: 'Mizan AI',
    );

    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final txs = List<Map<String, dynamic>>.from(data['transactions'] ?? []);
    final wallets = List<Map<String, dynamic>>.from(data['wallets'] ?? []);
    final totalBal = MizanState.totalBalance(data);
    final safeBal = MizanState.safeToSpend(data);
    final inc = MizanState.monthlyIncomeActual(data);
    final exp = MizanState.monthlyExpenses(data);
    final score = MizanState.balanceScore(data);
    final forecast = MizanState.endOfMonthForecast(data);
    final leaks = MizanState.detectSilentLeaks(data);
    final portfolio = MizanState.portfolioSummary(data);

    final catMap = MizanState.monthlyCategoryTotals(data);
    final sortedCats = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final totalCatExp = catMap.values.fold(0.0, (a, b) => a + b);

    final now = DateTime.now();
    final issueDate = now.toIso8601String().substring(0, 10);
    final periodLabel = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // 6-Month Spending Trend
    final months = <Map<String, dynamic>>[];
    for (int i = 5; i >= 0; i--) {
      final dt = DateTime(now.year, now.month - i, 1);
      final ym = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      months.add({
        'label': '${dt.month}/${dt.year % 100}',
        'val': MizanState.monthlyExpenses(data, ymOverride: ym),
      });
    }
    final maxMonth = months.map((m) => m['val'] as double).fold(1.0, math.max);

    const royalDark = PdfColor.fromInt(0xFF0A2E9E);
    const royalBlue = PdfColor.fromInt(0xFF2563EB);
    const emerald = PdfColor.fromInt(0xFF10B981);
    const emeraldDark = PdfColor.fromInt(0xFF065F46);
    const danger = PdfColor.fromInt(0xFFD94E4E);
    const ink = PdfColor.fromInt(0xFF0B1220);
    const muted = PdfColor.fromInt(0xFF64748B);
    const slateBg = PdfColor.fromInt(0xFFF4F6FA);
    const borderCol = PdfColor.fromInt(0xFFE2E8F0);

    final pdfTheme = pw.ThemeData.withFont(base: regFont, bold: boldFont);
    final dir = isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    pw.Widget buildKpiBox(String label, String val, String sub, PdfColor accent) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: slateBg,
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: borderCol, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label, style: const pw.TextStyle(fontSize: 8.5, color: muted)),
              pw.SizedBox(height: 4),
              pw.Text(
                val,
                textDirection: pw.TextDirection.ltr,
                style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: accent),
              ),
              pw.SizedBox(height: 2),
              pw.Text(sub, style: const pw.TextStyle(fontSize: 7.5, color: muted)),
            ],
          ),
        ),
      );
    }

    // ==================== PAGE 1: EXECUTIVE MONTHLY SUMMARY ====================
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pdfTheme,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => pw.Directionality(
          textDirection: dir,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Royal-Blue Letterhead Banner
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: pw.BoxDecoration(
                  gradient: const pw.LinearGradient(
                    colors: [royalDark, royalBlue],
                    begin: pw.Alignment.topRight,
                    end: pw.Alignment.bottomLeft,
                  ),
                  borderRadius: pw.BorderRadius.circular(14),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          children: [
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                borderRadius: pw.BorderRadius.circular(6),
                              ),
                              child: pw.Text(
                                'MIZAN AI',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: royalDark,
                                ),
                              ),
                            ),
                            pw.SizedBox(width: 8),
                            pw.Text(
                              isAr ? 'التقرير المالي الشهري التنفيذي' : 'Monthly Executive Financial Report',
                              style: pw.TextStyle(
                                fontSize: 15,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          isAr
                              ? 'صاحب الحساب: $userName  ·  الكود: $userCode'
                              : 'Account Holder: $userName  ·  ID: $userCode',
                          style: const pw.TextStyle(fontSize: 9.5, color: PdfColor.fromInt(0xFFDBEAFE)),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          isAr ? 'الفترة: $periodLabel' : 'Period: $periodLabel',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          isAr ? 'تاريخ الإصدار: $issueDate' : 'Issued: $issueDate',
                          style: const pw.TextStyle(fontSize: 8.5, color: PdfColor.fromInt(0xFFDBEAFE)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 4 KPI Summary Cards
              pw.Row(
                children: [
                  buildKpiBox(
                    isAr ? 'إجمالي السيولة' : 'Total Liquidity',
                    '${totalBal.toStringAsFixed(0)} $cur',
                    isAr ? '${wallets.length} محافظ نشطة' : '${wallets.length} active wallets',
                    ink,
                  ),
                  pw.SizedBox(width: 8),
                  buildKpiBox(
                    isAr ? 'المتاح للصرف بأمان' : 'Safe to Spend',
                    '${safeBal.toStringAsFixed(0)} $cur',
                    isAr ? 'بعد الادخار والالتزامات' : 'After bills & savings',
                    royalBlue,
                  ),
                  pw.SizedBox(width: 8),
                  buildKpiBox(
                    isAr ? 'دخل الشهر' : 'Monthly Income',
                    '+${inc.toStringAsFixed(0)} $cur',
                    isAr ? 'التدفقات الداخلة' : 'Total inflows',
                    emeraldDark,
                  ),
                  pw.SizedBox(width: 8),
                  buildKpiBox(
                    isAr ? 'مصاريف الشهر' : 'Monthly Spent',
                    '-${exp.toStringAsFixed(0)} $cur',
                    isAr ? 'مؤشر التوازن: $score/100' : 'Balance Score: $score/100',
                    danger,
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // Two-Column Section: Category Spending + Wallets & Net Worth
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Category Breakdown
                  pw.Expanded(
                    flex: 6,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        borderRadius: pw.BorderRadius.circular(12),
                        border: pw.Border.all(color: borderCol),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            isAr ? 'توزيع المصاريف حسب الفئة' : 'Spending by Category',
                            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: ink),
                          ),
                          pw.SizedBox(height: 10),
                          if (sortedCats.isEmpty)
                            pw.Text(
                              isAr ? 'لا توجد مصاريف مسجلة في هذا الشهر.' : 'No expenses recorded this month.',
                              style: const pw.TextStyle(fontSize: 9, color: muted),
                            )
                          else
                            ...sortedCats.take(6).map((e) {
                              final pct = totalCatExp > 0 ? (e.value / totalCatExp).clamp(0.0, 1.0) : 0.0;
                              return pw.Padding(
                                padding: const pw.EdgeInsets.only(bottom: 8),
                                child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Row(
                                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                      children: [
                                        pw.Text(
                                          MizanState.tCat(e.key, isAr),
                                          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                                        ),
                                        pw.Text(
                                          '${e.value.toStringAsFixed(0)} $cur (${(pct * 100).round()}%)',
                                          textDirection: pw.TextDirection.ltr,
                                          style: const pw.TextStyle(fontSize: 8.5, color: muted),
                                        ),
                                      ],
                                    ),
                                    pw.SizedBox(height: 3),
                                    pw.Container(
                                      height: 5,
                                      decoration: pw.BoxDecoration(
                                        color: slateBg,
                                        borderRadius: pw.BorderRadius.circular(3),
                                      ),
                                      child: pw.Align(
                                        alignment: isAr ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
                                        child: pw.FractionallySizedBox(
                                          widthFactor: pct <= 0 ? 0.02 : pct,
                                          child: pw.Container(
                                            decoration: pw.BoxDecoration(
                                              color: royalBlue,
                                              borderRadius: pw.BorderRadius.circular(3),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 12),

                  // Wallets & Assets Net Worth
                  pw.Expanded(
                    flex: 5,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        borderRadius: pw.BorderRadius.circular(12),
                        border: pw.Border.all(color: borderCol),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            isAr ? 'أرصدة المحافظ والأصول' : 'Wallets & Portfolio',
                            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: ink),
                          ),
                          pw.SizedBox(height: 8),
                          ...wallets.take(5).map((w) {
                            final b = (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble();
                            return pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
                              child: pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    MizanState.tWallet('${w['name']}', isAr),
                                    style: const pw.TextStyle(fontSize: 9, color: ink),
                                  ),
                                  pw.Text(
                                    '${b.toStringAsFixed(0)} ${w['currency'] ?? cur}',
                                    textDirection: pw.TextDirection.ltr,
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                      color: royalDark,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          pw.Divider(color: borderCol, height: 14),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                isAr ? 'قيمة الذهب والعملات' : 'Gold & FX Assets',
                                style: const pw.TextStyle(fontSize: 8.5, color: muted),
                              ),
                              pw.Text(
                                '${(portfolio['currentValue'] ?? 0).toStringAsFixed(0)} EGP',
                                textDirection: pw.TextDirection.ltr,
                                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: emeraldDark),
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 4),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                isAr ? 'صافي الثروة الكلي' : 'Total Net Worth',
                                style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: ink),
                              ),
                              pw.Text(
                                '${(totalBal + (portfolio['currentValue'] ?? 0)).toStringAsFixed(0)} $cur',
                                textDirection: pw.TextDirection.ltr,
                                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: royalBlue),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 14),

              // 6-Month Trend Bar Chart
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: slateBg,
                  borderRadius: pw.BorderRadius.circular(12),
                  border: pw.Border.all(color: borderCol),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      isAr ? 'اتجاه المصاريف خلال آخر 6 أشهر' : '6-Month Spending Trend',
                      style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: ink),
                    ),
                    pw.SizedBox(height: 10),
                    pw.SizedBox(
                      height: 82,
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                        children: months.map((m) {
                          final val = m['val'] as double;
                          final ratio = (val / maxMonth).clamp(0.08, 1.0);
                          final isCurrent = m == months.last;
                          return pw.Column(
                            mainAxisAlignment: pw.MainAxisAlignment.end,
                            children: [
                              pw.Text(
                                val > 0 ? val.toStringAsFixed(0) : '0',
                                style: const pw.TextStyle(fontSize: 7.5, color: muted),
                              ),
                              pw.SizedBox(height: 3),
                              pw.Container(
                                width: 26,
                                height: 52 * ratio,
                                decoration: pw.BoxDecoration(
                                  color: isCurrent ? royalBlue : const PdfColor.fromInt(0xFF93C5FD),
                                  borderRadius: pw.BorderRadius.circular(4),
                                ),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text('${m['label']}', style: const pw.TextStyle(fontSize: 8, color: muted)),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // AI Executive Recommendations & Forecast Box
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFFEFF6FF),
                  borderRadius: pw.BorderRadius.circular(12),
                  border: pw.Border.all(color: const PdfColor.fromInt(0xFFBFDBFE)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      isAr ? 'ملخص المستشار الذكي وتوقعات نهاية الشهر (AI Insights)' : 'AI Executive Forecast & Insights',
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: royalDark),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      isAr
                          ? '• الرصيد المتوقع نهاية الشهر بناءً على معدل صرفك الحالي: ${forecast.toStringAsFixed(0)} $cur.\n'
                            '• إجمالي الاشتراكات الشهرية الثابتة: ${(leaks['subsMonthly'] as double).toStringAsFixed(0)} $cur (أثر سنوي ${(leaks['yearlyImpact'] as double).toStringAsFixed(0)} $cur).'
                          : '• Projected end-of-month balance at current daily pace: ${forecast.toStringAsFixed(0)} $cur.\n'
                            '• Recurring monthly subscriptions: ${(leaks['subsMonthly'] as double).toStringAsFixed(0)} $cur (annual impact ${(leaks['yearlyImpact'] as double).toStringAsFixed(0)} $cur).',
                      style: const pw.TextStyle(fontSize: 8.8, color: ink, lineSpacing: 3),
                    ),
                  ],
                ),
              ),

              pw.Spacer(),
              pw.Divider(color: borderCol),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    isAr
                        ? 'مستند رسمي مُصدّر من تطبيق ميزان AI — صفحة 1 (الملخص التنفيذي)'
                        : 'Official Statement generated by Mizan AI — Page 1 (Executive Summary)',
                    style: const pw.TextStyle(fontSize: 8, color: muted),
                  ),
                  pw.Text('mizan-ai-app.vercel.app', style: const pw.TextStyle(fontSize: 8, color: royalBlue)),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    // ==================== PAGE 2+: DETAILED TRANSACTIONS STATEMENT ====================
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pdfTheme,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Directionality(
          textDirection: dir,
          child: pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 12),
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: pw.BoxDecoration(
              color: royalDark,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  isAr
                      ? 'ميزان AI · كشف المعاملات التفصيلي (${txs.length} معاملة)'
                      : 'Mizan AI · Detailed Transactions Statement (${txs.length} items)',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                ),
                pw.Text(
                  '$userName · $issueDate',
                  style: const pw.TextStyle(fontSize: 8.5, color: PdfColor.fromInt(0xFFDBEAFE)),
                ),
              ],
            ),
          ),
        ),
        footer: (ctx) => pw.Directionality(
          textDirection: dir,
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  isAr
                      ? 'صفحة ${ctx.pageNumber} من ${ctx.pagesCount} · جميع البيانات المالية مشفرة ومحفوظة لحسابك'
                      : 'Page ${ctx.pageNumber} of ${ctx.pagesCount} · Encrypted Personal Financial Statement',
                  style: const pw.TextStyle(fontSize: 8, color: muted),
                ),
                pw.Text('Mizan AI v2.0', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: royalBlue)),
              ],
            ),
          ),
        ),
        build: (ctx) => [
          pw.Directionality(
            textDirection: dir,
            child: txs.isEmpty
                ? pw.Container(
                    padding: const pw.EdgeInsets.all(24),
                    decoration: pw.BoxDecoration(
                      color: slateBg,
                      borderRadius: pw.BorderRadius.circular(10),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        isAr ? 'لا توجد معاملات مسجلة في هذه الفترة.' : 'No transactions recorded in this period.',
                        style: const pw.TextStyle(fontSize: 10, color: muted),
                      ),
                    ),
                  )
                : pw.Table(
                    border: pw.TableBorder.symmetric(
                      outside: const pw.BorderSide(color: borderCol, width: 0.8),
                      inside: const pw.BorderSide(color: borderCol, width: 0.5),
                    ),
                    columnWidths: isAr
                        ? {
                            0: const pw.FlexColumnWidth(1.4),
                            1: const pw.FlexColumnWidth(1.3),
                            2: const pw.FlexColumnWidth(1.4),
                            3: const pw.FlexColumnWidth(2.3),
                            4: const pw.FlexColumnWidth(1.2),
                          }
                        : {
                            0: const pw.FlexColumnWidth(1.2),
                            1: const pw.FlexColumnWidth(2.3),
                            2: const pw.FlexColumnWidth(1.4),
                            3: const pw.FlexColumnWidth(1.3),
                            4: const pw.FlexColumnWidth(1.4),
                          },
                    children: [
                      // Table Header
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: slateBg),
                        children: (isAr
                                ? ['المبلغ', 'المحفظة', 'الفئة', 'البيان / الملاحظة', 'التاريخ']
                                : ['Date', 'Description / Note', 'Category', 'Wallet', 'Amount'])
                            .map(
                              (h) => pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                                child: pw.Text(
                                  h,
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: ink),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      // Table Data Rows (up to 150 items)
                      ...List.generate(txs.take(150).length, (idx) {
                        final t = txs[idx];
                        final isInc = t['type'] == 'income';
                        final amtStr =
                            '${isInc ? '+' : '-'}${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(0)} ${t['currency'] ?? cur}';
                        final walletStr = MizanState.tWallet('${t['walletName'] ?? 'كاش'}', isAr);
                        final catStr = MizanState.tCat('${t['category'] ?? 'أخرى'}', isAr);
                        final noteStr = '${t['notes'] ?? catStr}';
                        final dateStr = '${t['date'] ?? ''}';

                        final cells = isAr
                            ? [amtStr, walletStr, catStr, noteStr, dateStr]
                            : [dateStr, noteStr, catStr, walletStr, amtStr];

                        return pw.TableRow(
                          decoration: pw.BoxDecoration(
                            color: idx.isEven ? PdfColors.white : const PdfColor.fromInt(0xFFFAFBFD),
                          ),
                          children: List.generate(cells.length, (cIdx) {
                            final isAmtCol = (isAr && cIdx == 0) || (!isAr && cIdx == 4);
                            return pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: pw.Text(
                                cells[cIdx],
                                textDirection: isAmtCol ? pw.TextDirection.ltr : dir,
                                style: pw.TextStyle(
                                  fontSize: 8.2,
                                  fontWeight: isAmtCol ? pw.FontWeight.bold : pw.FontWeight.normal,
                                  color: isAmtCol ? (isInc ? emeraldDark : danger) : ink,
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                    ],
                  ),
          ),
          pw.SizedBox(height: 16),

          // Closing Verification Stamp & QR Code
          pw.Directionality(
            textDirection: dir,
            child: pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: slateBg,
                borderRadius: pw.BorderRadius.circular(10),
                border: pw.Border.all(color: borderCol),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          isAr ? 'ختم التوثيق الرقمي — Mizan AI Verified Statement' : 'Mizan AI Digital Verification Seal',
                          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: royalDark),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          isAr
                              ? 'تم إنشاء هذا الكشف آلياً من سجلاتك المالية المشفرة على تطبيق ميزان AI. الرصيد الختامي: ${totalBal.toStringAsFixed(2)} $cur.'
                              : 'Automatically generated from your encrypted Mizan AI ledger. Closing liquidity: ${totalBal.toStringAsFixed(2)} $cur.',
                          style: const pw.TextStyle(fontSize: 8, color: muted),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: 'https://mizan-ai-app.vercel.app/?ref=$userCode&date=$issueDate',
                    width: 44,
                    height: 44,
                    color: royalDark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> exportProPdf(
    Map<String, dynamic> data, {
    String userName = 'User',
    String userCode = 'MZ-USER',
    bool? isArOverride,
  }) async {
    final bytes = await buildProPdfBytes(
      data,
      userName: userName,
      userCode: userCode,
      isArOverride: isArOverride,
    );
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mizan_ai_report_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], text: 'Mizan AI Executive Financial Report (PDF)');
  }
}

/// In-App A4 PDF Report Preview & Share Screen (Matches Figma Screen 46)
class PdfReportPreviewScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final String userName;
  final String userCode;
  final bool initialIsAr;

  const PdfReportPreviewScreen({
    super.key,
    required this.data,
    required this.userName,
    this.userCode = 'MZ-USER',
    required this.initialIsAr,
  });

  @override
  State<PdfReportPreviewScreen> createState() => _PdfReportPreviewScreenState();
}

class _PdfReportPreviewScreenState extends State<PdfReportPreviewScreen> {
  late bool _reportAr;

  @override
  void initState() {
    super.initState();
    _reportAr = widget.initialIsAr;
  }

  @override
  Widget build(BuildContext context) {
    final uiAr = widget.initialIsAr;
    return Directionality(
      textDirection: uiAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: MizanColors.royalBlueDark,
          foregroundColor: Colors.white,
          title: Text(
            uiAr ? 'معاينة التقرير المالي (A4 PDF)' : 'Financial Report Preview (A4 PDF)',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => setState(() => _reportAr = !_reportAr),
                child: Text(
                  _reportAr ? 'نسخة EN' : 'نسخة عربي',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        body: PdfPreview(
          key: ValueKey('pdf_lang_$_reportAr'),
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          pdfFileName: 'Mizan_AI_Statement_${DateTime.now().toIso8601String().substring(0, 10)}.pdf',
          build: (_) => ExportService.buildProPdfBytes(
            widget.data,
            userName: widget.userName,
            userCode: widget.userCode,
            isArOverride: _reportAr,
          ),
        ),
      ),
    );
  }
}
