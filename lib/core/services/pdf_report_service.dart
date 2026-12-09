import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../models/finance_engine.dart';

class PdfReportService {
  PdfReportService._();

  static const PdfColor _royalNavy = PdfColor.fromInt(0xFF062385);
  static const PdfColor _royalPrimary = PdfColor.fromInt(0xFF2563EB);
  static const PdfColor _royalSoft = PdfColor.fromInt(0xFFEFF6FF);
  static const PdfColor _emerald = PdfColor.fromInt(0xFF059669);
  static const PdfColor _emeraldSoft = PdfColor.fromInt(0xFFECFDF5);
  static const PdfColor _rose = PdfColor.fromInt(0xFFDC2626);
  static const PdfColor _roseSoft = PdfColor.fromInt(0xFFFEF2F2);
  static const PdfColor _amber = PdfColor.fromInt(0xFFD97706);
  static const PdfColor _amberSoft = PdfColor.fromInt(0xFFFFFBEB);
  static const PdfColor _ink = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _muted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _border = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _zebra = PdfColor.fromInt(0xFFF8FAFC);

  /// Generates the 2-page print-ready A4 financial & transactions PDF (`v1.0.0`).
  static Future<Uint8List> buildExecutiveReportPdf({
    required Map<String, dynamic> state,
    required Map<String, dynamic>? profile,
    required bool isAr,
  }) async {
    final fontRegular = await PdfGoogleFonts.alexandriaRegular();
    final fontBold = await PdfGoogleFonts.alexandriaBold();

    final doc = pw.Document(
      title: isAr
          ? 'التقرير المالي وكشف المعاملات — ميزان AI'
          : 'Mizan AI Financial & Transactions Report',
      author: 'Mizan AI v${AppConfig.appVersion}',
    );

    final now = DateTime.now();
    final currency = (state['currency'] ?? 'EGP').toString();
    final userName = ((state['userName'] ?? profile?['full_name'] ?? '')
            .toString()
            .trim()
            .isNotEmpty)
        ? (state['userName'] ?? profile?['full_name']).toString().trim()
        : (isAr ? 'عميل ميزان AI' : 'Mizan AI Member');
    final isPlus = FinanceEngine.isPlusUser(profile);
    final statementId =
        'MZ-${now.year}${now.month.toString().padLeft(2, '0')}-${(now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}';
    final periodLabel = DateFormat('yyyy / MM').format(now);

    final income = FinanceEngine.monthlyIncome(state, month: now);
    final expenses = FinanceEngine.monthlyExpenses(state, month: now);
    final netCashflow = income - expenses;
    final score = FinanceEngine.balanceScore(state);
    final liquidity = FinanceEngine.totalLiquidity(state);
    final safeAmt = FinanceEngine.safeToSpend(state);
    final commitments = FinanceEngine.monthlyCommitments(state);
    final portfolio = FinanceEngine.portfolioValuation(state);
    final breakdown = FinanceEngine.categoryBreakdown(state, month: now);
    final sixMonths = FinanceEngine.sixMonthSeries(state, isAr);
    final insights = FinanceEngine.detectSilentLeaks(state, isAr);
    final wallets = ((state['wallets'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final txs = ((state['transactions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final budgetCaps = (state['budgetCaps'] is Map)
        ? Map<String, dynamic>.from(state['budgetCaps'] as Map)
        : const <String, dynamic>{};

    final direction = isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;
    final theme = pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
    );

    // ==================== PAGE 1: EXECUTIVE OVERVIEW ====================
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        theme: theme,
        build: (context) {
          return pw.Directionality(
            textDirection: direction,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // 1. Royal-Blue Letterhead Banner
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: pw.BoxDecoration(
                    gradient: const pw.LinearGradient(
                      colors: [_royalNavy, _royalPrimary],
                    ),
                    borderRadius: pw.BorderRadius.circular(14),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Row(
                        children: [
                          _buildPdfBrandBadge(),
                          pw.SizedBox(width: 12),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                isAr
                                    ? 'ميزان AI — التقرير المالي التنفيذي'
                                    : 'Mizan AI — Executive Financial Statement',
                                style: pw.TextStyle(
                                  color: PdfColors.white,
                                  fontSize: 14,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.SizedBox(height: 3),
                              pw.Text(
                                isAr
                                    ? 'صاحب الحساب: $userName  |  الفترة: $periodLabel  |  العملة: $currency'
                                    : 'Account: $userName  |  Period: $periodLabel  |  Currency: $currency',
                                style: const pw.TextStyle(
                                  color: PdfColor.fromInt(0xFFDBEAFE),
                                  fontSize: 8.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: pw.BoxDecoration(
                              color: isPlus
                                  ? const PdfColor.fromInt(0xFFF59E0B)
                                  : const PdfColor.fromInt(0xFF1E40AF),
                              borderRadius: pw.BorderRadius.circular(8),
                            ),
                            child: pw.Text(
                              isPlus ? 'MIZAN PLUS' : 'MIZAN v1.0.0',
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 7.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'ID: $statementId',
                            style: const pw.TextStyle(
                              color: PdfColor.fromInt(0xFFBFDBFE),
                              fontSize: 7.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: 12),

                // 2. Four Tinted KPI Cards
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: _kpiBox(
                        title: isAr ? 'إجمالي الدخل الشهري' : 'Monthly Income',
                        value: FinanceEngine.formatCurrency(
                          income,
                          currency,
                          isAr,
                        ),
                        bg: _emeraldSoft,
                        accent: _emerald,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _kpiBox(
                        title: isAr ? 'إجمالي المصروفات' : 'Monthly Expenses',
                        value: FinanceEngine.formatCurrency(
                          expenses,
                          currency,
                          isAr,
                        ),
                        bg: _roseSoft,
                        accent: _rose,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _kpiBox(
                        title: isAr ? 'صافي التدفق / الادخار' : 'Net Cashflow',
                        value:
                            '${netCashflow >= 0 ? '+' : '-'}${FinanceEngine.formatCurrency(netCashflow.abs(), currency, isAr)}',
                        bg: _royalSoft,
                        accent: _royalPrimary,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _kpiBox(
                        title: isAr ? 'مؤشر توازن ميزان' : 'Balance Score',
                        value: '$score / 100',
                        bg: _amberSoft,
                        accent: _amber,
                      ),
                    ),
                  ],
                ),

                pw.SizedBox(height: 12),

                // 3. Middle 2-Column Section: Category Breakdown vs Wallets & Net Worth
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Category Breakdown with Progress Bars
                    pw.Expanded(
                      flex: 6,
                      child: _sectionBox(
                        title: isAr
                            ? 'توزيع المصروفات حسب الفئات وسقف الميزانية'
                            : 'Category Breakdown & Budget Caps',
                        child: breakdown.isEmpty
                            ? pw.Padding(
                                padding:
                                    const pw.EdgeInsets.symmetric(vertical: 14),
                                child: pw.Text(
                                  isAr
                                      ? 'لا توجد مصروفات مسجلة خلال هذا الشهر.'
                                      : 'No expenses recorded this month.',
                                  style: const pw.TextStyle(
                                    color: _muted,
                                    fontSize: 8.5,
                                  ),
                                ),
                              )
                            : pw.Column(
                                children: breakdown.take(5).map((entry) {
                                  final pct = expenses > 0
                                      ? ((entry.value / expenses) * 100).round()
                                      : 0;
                                  final cap = FinanceEngine.asDouble(
                                    budgetCaps[entry.key.id] ??
                                        budgetCaps[entry.key.labelAr],
                                  );
                                  final ratio = cap > 0
                                      ? (entry.value / cap).clamp(0.0, 1.0)
                                      : (pct / 100.0).clamp(0.06, 1.0);
                                  final overCap = cap > 0 && entry.value > cap;

                                  return pw.Padding(
                                    padding:
                                        const pw.EdgeInsets.only(bottom: 7),
                                    child: pw.Column(
                                      crossAxisAlignment:
                                          pw.CrossAxisAlignment.stretch,
                                      children: [
                                        pw.Row(
                                          mainAxisAlignment: pw
                                              .MainAxisAlignment.spaceBetween,
                                          children: [
                                            pw.Text(
                                              '${entry.key.label(isAr)} ($pct%)',
                                              style: pw.TextStyle(
                                                fontSize: 8.5,
                                                fontWeight: pw.FontWeight.bold,
                                                color: _ink,
                                              ),
                                            ),
                                            pw.Text(
                                              cap > 0
                                                  ? '${FinanceEngine.formatCurrency(entry.value, currency, isAr)} / ${FinanceEngine.formatCurrency(cap, currency, isAr)}'
                                                  : FinanceEngine.formatCurrency(
                                                      entry.value,
                                                      currency,
                                                      isAr,
                                                    ),
                                              style: pw.TextStyle(
                                                fontSize: 8,
                                                color:
                                                    overCap ? _rose : _muted,
                                                fontWeight: overCap
                                                    ? pw.FontWeight.bold
                                                    : pw.FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                        pw.SizedBox(height: 3),
                                        pw.Container(
                                          height: 5,
                                          decoration: pw.BoxDecoration(
                                            color: _border,
                                            borderRadius:
                                                pw.BorderRadius.circular(3),
                                          ),
                                          child: pw.Align(
                                            alignment: isAr
                                                ? pw.Alignment.centerRight
                                                : pw.Alignment.centerLeft,
                                            child: pw.FractionallySizedBox(
                                              widthFactor: ratio,
                                              child: pw.Container(
                                                decoration: pw.BoxDecoration(
                                                  color: overCap
                                                      ? _rose
                                                      : _royalPrimary,
                                                  borderRadius:
                                                      pw.BorderRadius.circular(
                                                    3,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    // Wallets & Portfolio Net Worth
                    pw.Expanded(
                      flex: 5,
                      child: _sectionBox(
                        title: isAr
                            ? 'المحافظ، السيولة وصافي الثروة'
                            : 'Wallets, Liquidity & Net Worth',
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: [
                            ...wallets.take(4).map(
                                  (w) => pw.Padding(
                                    padding:
                                        const pw.EdgeInsets.only(bottom: 5),
                                    child: pw.Row(
                                      mainAxisAlignment:
                                          pw.MainAxisAlignment.spaceBetween,
                                      children: [
                                        pw.Text(
                                          FinanceEngine.translateWalletName(
                                            (w['name'] ?? '').toString(),
                                            isAr,
                                          ),
                                          style: const pw.TextStyle(
                                            fontSize: 8.5,
                                            color: _ink,
                                          ),
                                        ),
                                        pw.Text(
                                          FinanceEngine.formatCurrency(
                                            FinanceEngine.asDouble(
                                              w['balance'],
                                            ),
                                            currency,
                                            isAr,
                                          ),
                                          style: pw.TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: pw.FontWeight.bold,
                                            color: _ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            pw.Divider(color: _border, height: 10),
                            _kvLine(
                              isAr ? 'إجمالي السيولة النقدية' : 'Total Liquidity',
                              FinanceEngine.formatCurrency(
                                liquidity,
                                currency,
                                isAr,
                              ),
                              bold: true,
                            ),
                            pw.SizedBox(height: 3),
                            _kvLine(
                              isAr ? 'المتاح للصرف بأمان' : 'Safe to Spend',
                              FinanceEngine.formatCurrency(
                                safeAmt,
                                currency,
                                isAr,
                              ),
                              valueColor: _emerald,
                              bold: true,
                            ),
                            pw.SizedBox(height: 3),
                            _kvLine(
                              isAr
                                  ? 'محفظة الذهب والعملات'
                                  : 'Gold & FX Assets',
                              FinanceEngine.formatCurrency(
                                portfolio['currentValue'] ?? 0,
                                currency,
                                isAr,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            _kvLine(
                              isAr ? 'صافي الثروة الكلي' : 'Total Net Worth',
                              FinanceEngine.formatCurrency(
                                liquidity + (portfolio['currentValue'] ?? 0),
                                currency,
                                isAr,
                              ),
                              valueColor: _royalPrimary,
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                pw.SizedBox(height: 12),

                // 4. 6-Month Dual Bar Chart (Income vs Expense)
                _sectionBox(
                  title: isAr
                      ? 'مقارنة الدخل والمصروفات لآخر 6 أشهر'
                      : '6-Month Income vs Expenses Trend',
                  child: _buildSixMonthBars(sixMonths, isAr),
                ),

                pw.SizedBox(height: 12),

                // 5. AI Insights & Monthly Commitments Summary
                _sectionBox(
                  title: isAr
                      ? 'توصيات مستشار ميزان AI وملخص الالتزامات'
                      : 'Mizan AI Insights & Monthly Obligations',
                  bg: _royalSoft,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      ...insights.take(2).map(
                            (tip) => pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 4),
                              child: pw.Text(
                                '• $tip',
                                style: const pw.TextStyle(
                                  fontSize: 8.3,
                                  color: _ink,
                                ),
                              ),
                            ),
                          ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        isAr
                            ? '• إجمالي الالتزامات الشهرية الثابتة (اشتراكات + أقساط + جمعيات): ${FinanceEngine.formatCurrency(commitments, currency, true)} | إجمالي عدد المعاملات المسجلة: ${txs.length}.'
                            : '• Fixed monthly obligations (Subscriptions + Installments + Circles): ${FinanceEngine.formatCurrency(commitments, currency, false)} | Total recorded transactions: ${txs.length}.',
                        style: pw.TextStyle(
                          fontSize: 8.2,
                          fontWeight: pw.FontWeight.bold,
                          color: _royalNavy,
                        ),
                      ),
                    ],
                  ),
                ),

                pw.Spacer(),

                // Page 1 Footer
                _buildFooter(
                  isAr: isAr,
                  statementId: statementId,
                  pageNumber: 1,
                  totalPages: 2,
                ),
              ],
            ),
          );
        },
      ),
    );

    // ==================== PAGE 2: TRANSACTIONS LEDGER ====================
    final ledgerRows = txs.take(26).toList();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        theme: theme,
        build: (context) {
          return pw.Directionality(
            textDirection: direction,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // Continuation Header
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _royalNavy,
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        isAr
                            ? 'كشف سجل المعاملات التفصيلي — $userName'
                            : 'Detailed Transactions Ledger — $userName',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        isAr
                            ? 'عدد الحركات المعروضة: ${ledgerRows.length} من ${txs.length}'
                            : 'Showing ${ledgerRows.length} of ${txs.length} entries',
                        style: const pw.TextStyle(
                          color: PdfColor.fromInt(0xFFDBEAFE),
                          fontSize: 8,
                        ),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: 10),

                // Table Header
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _royalSoft,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: _border),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 2,
                        child: _th(isAr ? 'التاريخ' : 'Date'),
                      ),
                      pw.Expanded(
                        flex: 4,
                        child: _th(isAr ? 'البيان / الوصف' : 'Description'),
                      ),
                      pw.Expanded(
                        flex: 3,
                        child: _th(isAr ? 'الفئة' : 'Category'),
                      ),
                      pw.Expanded(
                        flex: 2,
                        child: _th(isAr ? 'النوع' : 'Type'),
                      ),
                      pw.Expanded(
                        flex: 3,
                        child: _th(
                          isAr ? 'المبلغ' : 'Amount',
                          alignEnd: true,
                        ),
                      ),
                    ],
                  ),
                ),

                if (ledgerRows.isEmpty)
                  pw.Container(
                    padding: const pw.EdgeInsets.all(22),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      isAr
                          ? 'لا توجد معاملات مسجلة حتى الآن في هذا الكشف.'
                          : 'No transactions recorded yet in this statement.',
                      style: const pw.TextStyle(color: _muted, fontSize: 9.5),
                    ),
                  )
                else
                  ...List.generate(ledgerRows.length, (idx) {
                    final tx = ledgerRows[idx];
                    final isIncome =
                        (tx['type'] ?? 'expense').toString() == 'income';
                    final dt =
                        FinanceEngine.parseTxDate(tx['date'] ?? tx['createdAt']);
                    final amt = FinanceEngine.asDouble(tx['amount']);
                    final catLabel = FinanceEngine.translateCategory(
                      (tx['category'] ?? '').toString(),
                      isAr,
                    );
                    final title = (tx['title'] ?? catLabel).toString();

                    return pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: pw.BoxDecoration(
                        color: idx.isOdd ? _zebra : PdfColors.white,
                        border: const pw.Border(
                          bottom: pw.BorderSide(color: _border, width: 0.5),
                        ),
                      ),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              DateFormat('MM/dd').format(dt),
                              style: const pw.TextStyle(
                                fontSize: 8,
                                color: _muted,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 4,
                            child: pw.Text(
                              title,
                              maxLines: 1,
                              style: pw.TextStyle(
                                fontSize: 8.3,
                                fontWeight: pw.FontWeight.bold,
                                color: _ink,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text(
                              catLabel,
                              maxLines: 1,
                              style: const pw.TextStyle(
                                fontSize: 8,
                                color: _muted,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              isIncome
                                  ? (isAr ? 'دخل +' : 'Income')
                                  : (isAr ? 'مصروف −' : 'Expense'),
                              style: pw.TextStyle(
                                fontSize: 7.8,
                                color: isIncome ? _emerald : _rose,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 3,
                            child: pw.Align(
                              alignment: isAr
                                  ? pw.Alignment.centerLeft
                                  : pw.Alignment.centerRight,
                              child: pw.Text(
                                '${isIncome ? '+' : '-'}${FinanceEngine.formatCurrency(amt, currency, isAr)}',
                                style: pw.TextStyle(
                                  fontSize: 8.3,
                                  fontWeight: pw.FontWeight.bold,
                                  color: isIncome ? _emerald : _ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                pw.Spacer(),

                // Digital Verification Seal + Totals Box
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _zebra,
                    borderRadius: pw.BorderRadius.circular(10),
                    border: pw.Border.all(color: _border),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              isAr
                                  ? 'ختم التحقق الرقمي — ميزان AI (v1.0.0)'
                                  : 'Digital Verification Seal — Mizan AI (v1.0.0)',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: _royalNavy,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              isAr
                                  ? 'تم توليد هذا الكشف محلياً من بياناتك المعتمدة بتاريخ ${DateFormat('yyyy-MM-dd HH:mm').format(now)} · رقم المرجع: $statementId'
                                  : 'Generated locally from verified records on ${DateFormat('yyyy-MM-dd HH:mm').format(now)} · Ref: $statementId',
                              style: const pw.TextStyle(
                                fontSize: 7.5,
                                color: _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 12),
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data:
                            'MIZAN-AI|v${AppConfig.appVersion}|$statementId|NET:$netCashflow',
                        width: 44,
                        height: 44,
                        color: _royalNavy,
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: 10),

                _buildFooter(
                  isAr: isAr,
                  statementId: statementId,
                  pageNumber: 2,
                  totalPages: 2,
                ),
              ],
            ),
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildPdfBrandBadge() {
    return pw.Container(
      width: 34,
      height: 34,
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(9),
      ),
      alignment: pw.Alignment.center,
      child: pw.Text(
        'M',
        style: pw.TextStyle(
          color: _royalNavy,
          fontSize: 18,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _kpiBox({
    required String title,
    required String value,
    required PdfColor bg,
    required PdfColor accent,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _border, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionBox({
    required String title,
    required pw.Widget child,
    PdfColor bg = PdfColors.white,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 9.2,
              fontWeight: pw.FontWeight.bold,
              color: _royalNavy,
            ),
          ),
          pw.SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  static pw.Widget _kvLine(
    String label,
    String value, {
    PdfColor valueColor = _ink,
    bool bold = false,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 8.4,
            color: valueColor,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSixMonthBars(
    List<Map<String, dynamic>> series,
    bool isAr,
  ) {
    var maxVal = 1.0;
    for (final m in series) {
      maxVal = math.max(maxVal, FinanceEngine.asDouble(m['income']));
      maxVal = math.max(maxVal, FinanceEngine.asDouble(m['expense']));
    }

    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: series.map((m) {
            final incH =
                ((FinanceEngine.asDouble(m['income']) / maxVal) * 44).clamp(
              3.0,
              44.0,
            );
            final expH =
                ((FinanceEngine.asDouble(m['expense']) / maxVal) * 44).clamp(
              3.0,
              44.0,
            );
            return pw.Column(
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      width: 9,
                      height: incH,
                      decoration: pw.BoxDecoration(
                        color: _emerald,
                        borderRadius: pw.BorderRadius.circular(2),
                      ),
                    ),
                    pw.SizedBox(width: 3),
                    pw.Container(
                      width: 9,
                      height: expH,
                      decoration: pw.BoxDecoration(
                        color: _royalPrimary,
                        borderRadius: pw.BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  (m['label'] ?? '').toString(),
                  style: const pw.TextStyle(fontSize: 7.2, color: _muted),
                ),
              ],
            );
          }).toList(),
        ),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Container(width: 8, height: 8, color: _emerald),
            pw.SizedBox(width: 4),
            pw.Text(
              isAr ? 'الدخل' : 'Income',
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
            pw.SizedBox(width: 16),
            pw.Container(width: 8, height: 8, color: _royalPrimary),
            pw.SizedBox(width: 4),
            pw.Text(
              isAr ? 'المصروفات' : 'Expenses',
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _th(String text, {bool alignEnd = false}) {
    return pw.Align(
      alignment: alignEnd ? pw.Alignment.centerLeft : pw.Alignment.centerRight,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8.2,
          fontWeight: pw.FontWeight.bold,
          color: _royalNavy,
        ),
      ),
    );
  }

  static pw.Widget _buildFooter({
    required bool isAr,
    required String statementId,
    required int pageNumber,
    required int totalPages,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.7)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            isAr
                ? 'صدر تلقائياً من تطبيق ميزان AI — الإصدار الأول (v${AppConfig.appVersion})'
                : 'Generated automatically by Mizan AI — First Release (v${AppConfig.appVersion})',
            style: const pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
          pw.Text(
            isAr
                ? 'صفحة $pageNumber من $totalPages  |  $statementId'
                : 'Page $pageNumber of $totalPages  |  $statementId',
            style: const pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
        ],
      ),
    );
  }

  static Future<File> writeTempPdfFile(
    Uint8List bytes, {
    required bool isAr,
  }) async {
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final langTag = isAr ? 'AR' : 'EN';
    final file = File('${dir.path}/Mizan_AI_Report_${langTag}_$stamp.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> sharePdfBytes(
    Uint8List bytes, {
    required bool isAr,
  }) async {
    final file = await writeTempPdfFile(bytes, isAr: isAr);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      text: isAr
          ? 'التقرير المالي الشهري وكشف المعاملات من تطبيق ميزان AI (v${AppConfig.appVersion})'
          : 'Monthly Financial & Transactions Report from Mizan AI (v${AppConfig.appVersion})',
    );
  }

  static Future<void> exportAndShareCsv({
    required Map<String, dynamic> state,
    required bool isAr,
  }) async {
    final txs = ((state['transactions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final currency = (state['currency'] ?? 'EGP').toString();

    final buf = StringBuffer('\uFEFF'); // UTF-8 BOM for Arabic Excel support
    buf.writeln('Date,Title,Category,Type,Amount,Currency,Note');
    for (final tx in txs) {
      final dt = DateFormat('yyyy-MM-dd HH:mm')
          .format(FinanceEngine.parseTxDate(tx['date'] ?? tx['createdAt']));
      final title = _escapeCsv((tx['title'] ?? '').toString());
      final cat = _escapeCsv(
        FinanceEngine.translateCategory(
          (tx['category'] ?? '').toString(),
          isAr,
        ),
      );
      final type = (tx['type'] ?? 'expense').toString();
      final amt = FinanceEngine.asDouble(tx['amount']).toStringAsFixed(2);
      final note = _escapeCsv((tx['note'] ?? '').toString());
      buf.writeln('$dt,$title,$cat,$type,$amt,$currency,$note');
    }

    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/Mizan_AI_Transactions_$stamp.csv');
    await file.writeAsBytes(utf8.encode(buf.toString()), flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      text: isAr
          ? 'تصدير سجل المعاملات (CSV) — ميزان AI'
          : 'Mizan AI Transactions Export (CSV)',
    );
  }

  static String _escapeCsv(String raw) {
    final cleaned = raw.replaceAll('"', '""');
    return '"$cleaned"';
  }
}
