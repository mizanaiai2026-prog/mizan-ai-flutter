import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/mizan_state.dart';

class ExportService {
  static Future<void> exportCsv(Map<String, dynamic> data) async {
    final txs = List<Map<String, dynamic>>.from(data['transactions'] ?? []);
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final buf = StringBuffer('Date,Type,Category,Amount,Currency,Wallet,Notes\n');
    for (final t in txs) {
      final notes = '${t['notes'] ?? ''}'.replaceAll(',', ' ');
      buf.writeln('${t['date']},${t['type']},${t['category']},${t['amount']},${t['currency'] ?? cur},${t['walletName'] ?? 'Cash'},$notes');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mizan_ai_statement_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buf.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'Mizan AI Financial Statement (CSV)');
  }

  static Future<void> exportProPdf(Map<String, dynamic> data, {String userName = 'User'}) async {
    final doc = pw.Document();
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final txs = List<Map<String, dynamic>>.from(data['transactions'] ?? []);
    final totalBal = MizanState.totalBalance(data);
    final safeBal = MizanState.safeToSpend(data);
    final exp = MizanState.monthlyExpenses(data);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Mizan AI - Financial Statement', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                pw.Text(DateTime.now().toIso8601String().substring(0, 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Account Holder: $userName'),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(children: [pw.Text('Total Liquidity'), pw.Text('${totalBal.toStringAsFixed(2)} $cur', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))]),
                pw.Column(children: [pw.Text('Safe to Spend'), pw.Text('${safeBal.toStringAsFixed(2)} $cur', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))]),
                pw.Column(children: [pw.Text('Monthly Spent'), pw.Text('${exp.toStringAsFixed(2)} $cur', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))]),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Recent Transactions (${txs.length})', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Type', 'Amount', 'Category / Note'],
            data: txs.take(100).map((t) => [
              '${t['date'] ?? ''}',
              '${t['type'] ?? ''}',
              '${t['type'] == 'income' ? '+' : '-'}${t['amount']} $cur',
              '${t['notes'] ?? t['category'] ?? ''}',
            ]).toList(),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mizan_ai_pro_report_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await file.writeAsBytes(await doc.save());
    await Share.shareXFiles([XFile(file.path)], text: 'Mizan AI Pro Financial Report (PDF)');
  }
}
