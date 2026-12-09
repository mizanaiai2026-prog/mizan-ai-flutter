import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:share_plus/share_plus.dart';

import '../core/models/finance_engine.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/theme/app_theme.dart';
import '../widgets/finance_tiles.dart';

/// Multi-Wallets & Internal Transfers Screen matching Figma `15:640` (Screens 15 & 38).
class WalletsScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const WalletsScreen({
    super.key,
    required this.state,
    required this.onUpdateState,
  });

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  late Map<String, dynamic> _s;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void didUpdateWidget(covariant WalletsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  void _save(Map<String, dynamic> next) {
    setState(() => _s = next);
    widget.onUpdateState(next);
  }

  void _showAddOrEditWallet({Map<String, dynamic>? existing}) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final nameCtrl = TextEditingController(
      text: (existing?['name'] ?? '').toString(),
    );
    final balCtrl = TextEditingController(
      text: existing != null
          ? FinanceEngine.asDouble(existing['balance']).toStringAsFixed(0)
          : '',
    );
    var type = (existing?['type'] ?? 'cash').toString();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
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
                    existing != null
                        ? (isAr ? 'تعديل المحفظة' : 'Edit Wallet')
                        : (isAr ? 'إضافة محفظة جديدة' : 'Add New Wallet'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      hintText: isAr
                          ? 'مثال: فودافون كاش / بنك CIB'
                          : 'e.g. Bank Card / Mobile Wallet',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: balCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      hintText: isAr ? 'الرصيد الحالي' : 'Current Balance',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in [
                        MapEntry('cash', isAr ? 'نقدي' : 'Cash'),
                        MapEntry('bank', isAr ? 'بنك / فيزا' : 'Bank / Card'),
                        MapEntry('mobile', isAr ? 'محفظة موبايل' : 'Mobile'),
                        MapEntry('savings', isAr ? 'ادخار' : 'Savings'),
                      ])
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: type == entry.key,
                          selectedColor: MizanColors.royalPrimary,
                          labelStyle: TextStyle(
                            color: type == entry.key
                                ? Colors.white
                                : ctx.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) => setSheet(() => type = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final bal = FinanceEngine.asDouble(balCtrl.text);
                      final list = (_s['wallets'] as List)
                          .map((e) => Map<String, dynamic>.from(e as Map))
                          .toList();
                      if (existing != null) {
                        final idx = list
                            .indexWhere((w) => w['id'] == existing['id']);
                        if (idx >= 0) {
                          list[idx] = <String, dynamic>{
                            ...list[idx],
                            'name': name,
                            'balance': bal,
                            'type': type,
                          };
                        }
                      } else {
                        list.add(<String, dynamic>{
                          'id': 'w_${DateTime.now().millisecondsSinceEpoch}',
                          'name': name,
                          'type': type,
                          'balance': bal,
                          'isPrimary': list.isEmpty,
                        });
                      }
                      _save(<String, dynamic>{..._s, 'wallets': list});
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
                      isAr ? 'حفظ المحفظة ✓' : 'Save Wallet ✓',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showTransferSheet() {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final wallets = (_s['wallets'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (wallets.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'أضف محفظة ثانية أولاً للتحويل بين المحافظ.'
                : 'Add at least two wallets to transfer between them.',
          ),
        ),
      );
      return;
    }

    var fromId = wallets.first['id'].toString();
    var toId = wallets[1]['id'].toString();
    final amtCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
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
                    isAr ? '⇄ تحويل رصيد بين المحافظ' : '⇄ Transfer Between Wallets',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: fromId,
                    decoration: InputDecoration(
                      labelText: isAr ? 'من محفظة' : 'From Wallet',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem<String>(
                            value: w['id'].toString(),
                            child: Text((w['name'] ?? '').toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheet(() => fromId = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: toId,
                    decoration: InputDecoration(
                      labelText: isAr ? 'إلى محفظة' : 'To Wallet',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem<String>(
                            value: w['id'].toString(),
                            child: Text((w['name'] ?? '').toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheet(() => toId = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      hintText: isAr ? 'المبلغ المراد تحويله' : 'Amount to transfer',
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
                      final amt = FinanceEngine.asDouble(amtCtrl.text);
                      if (amt <= 0 || fromId == toId) return;
                      for (final w in wallets) {
                        if (w['id'].toString() == fromId) {
                          w['balance'] =
                              FinanceEngine.asDouble(w['balance']) - amt;
                        } else if (w['id'].toString() == toId) {
                          w['balance'] =
                              FinanceEngine.asDouble(w['balance']) + amt;
                        }
                      }
                      _save(<String, dynamic>{..._s, 'wallets': wallets});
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
                      isAr ? 'تنفيذ التحويل فوراً ✓' : 'Complete Transfer ✓',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final blurred = _s['privacyBlur'] == true;
    final currency = (_s['currency'] ?? 'EGP').toString();
    final wallets = (_s['wallets'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final total = FinanceEngine.totalLiquidity(_s);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr ? 'المحافظ والحسابات' : 'Wallets & Accounts',
              heroCard: FrostedGlassBox(
                child: Column(
                  children: [
                    Text(
                      isAr
                          ? 'إجمالي السيولة في ${wallets.length} محافظ'
                          : 'Total Liquidity Across ${wallets.length} Wallets',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PrivacyBlur(
                      enabled: blurred,
                      child: Text(
                        FinanceEngine.formatCurrency(total, currency, isAr),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '+ إضافة محفظة' : '+ Add Wallet',
                            onTap: () => _showAddOrEditWallet(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '⇄ تحويل رصيد' : '⇄ Transfer',
                            onTap: _showTransferSheet,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                itemCount: wallets.length,
                itemBuilder: (ctx, idx) {
                  final w = wallets[idx];
                  final type = (w['type'] ?? 'cash').toString();
                  final isPrimary = w['isPrimary'] == true;
                  final icon = type == 'bank'
                      ? Icons.account_balance_rounded
                      : type == 'mobile'
                          ? Icons.phone_android_rounded
                          : type == 'savings'
                              ? Icons.savings_rounded
                              : Icons.account_balance_wallet_rounded;

                  return SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    onTap: () => _showAddOrEditWallet(existing: w),
                    child: Row(
                      children: [
                        GlossyIconBadge(icon: icon, size: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      FinanceEngine.translateWalletName(
                                        (w['name'] ?? '').toString(),
                                        isAr,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  WalletTypeBadge(
                                    type: type,
                                    isPrimary: isPrimary,
                                    isAr: isAr,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              PrivacyBlur(
                                enabled: blurred,
                                child: Text(
                                  FinanceEngine.formatCurrency(
                                    FinanceEngine.asDouble(w['balance']),
                                    currency,
                                    isAr,
                                  ),
                                  style: const TextStyle(
                                    color: MizanColors.royalPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (wallets.length > 1)
                          IconButton(
                            onPressed: () {
                              wallets.removeAt(idx);
                              _save(<String, dynamic>{..._s, 'wallets': wallets});
                            },
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: context.textMuted,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recurring Subscriptions & Monthly Installments Screen (Screens 16 & 40).
class ObligationsScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const ObligationsScreen({
    super.key,
    required this.state,
    required this.onUpdateState,
  });

  @override
  State<ObligationsScreen> createState() => _ObligationsScreenState();
}

class _ObligationsScreenState extends State<ObligationsScreen> {
  late Map<String, dynamic> _s;
  bool _showInstallments = false;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void didUpdateWidget(covariant ObligationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  void _save(Map<String, dynamic> next) {
    setState(() => _s = next);
    widget.onUpdateState(next);
  }

  void _openAddSubscriptionSheet({RegionalSubscriptionPreset? preset}) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final nameCtrl = TextEditingController(
      text: preset != null ? preset.name(isAr) : '',
    );
    final amtCtrl = TextEditingController(
      text: preset != null ? preset.defaultEgp.toStringAsFixed(0) : '',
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
              isAr ? 'إضافة اشتراك شهري' : 'Add Monthly Subscription',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                hintText: isAr ? 'اسم الاشتراك' : 'Subscription Name',
                filled: true,
                fillColor: ctx.chipColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amtCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: isAr ? 'القيمة الشهرية' : 'Monthly Price',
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
                final name = nameCtrl.text.trim();
                final amt = FinanceEngine.asDouble(amtCtrl.text);
                if (name.isEmpty || amt <= 0) return;
                final subs = (_s['subscriptions'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
                subs.add(<String, dynamic>{
                  'id': 'sub_${DateTime.now().millisecondsSinceEpoch}',
                  'name': name,
                  'amount': amt,
                  'active': true,
                  'color': (preset?.brandColor ?? MizanColors.royalPrimary)
                      .toARGB32(),
                });
                _save(<String, dynamic>{..._s, 'subscriptions': subs});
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
                isAr ? 'حفظ الاشتراك ✓' : 'Save Subscription ✓',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddInstallmentSheet() {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final titleCtrl = TextEditingController();
    final monthlyCtrl = TextEditingController();
    final monthsCtrl = TextEditingController(text: '12');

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
              isAr ? 'إضافة قسط شهري' : 'Add Monthly Installment',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                hintText: isAr ? 'مثال: قسط لابتوب / سيارة' : 'e.g. Laptop Installment',
                filled: true,
                fillColor: ctx.chipColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: monthlyCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      hintText: isAr ? 'القسط الشهري' : 'Monthly Amount',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: monthsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: isAr ? 'عدد الأشهر' : 'Total Months',
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                final title = titleCtrl.text.trim();
                final amt = FinanceEngine.asDouble(monthlyCtrl.text);
                final totalM =
                    FinanceEngine.asInt(monthsCtrl.text, 12).clamp(1, 240);
                if (title.isEmpty || amt <= 0) return;
                final list = (_s['installments'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
                list.add(<String, dynamic>{
                  'id': 'inst_${DateTime.now().millisecondsSinceEpoch}',
                  'title': title,
                  'monthlyAmount': amt,
                  'totalMonths': totalM,
                  'paidMonths': 0,
                });
                _save(<String, dynamic>{..._s, 'installments': list});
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
                isAr ? 'حفظ القسط ✓' : 'Save Installment ✓',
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
    final currency = (_s['currency'] ?? 'EGP').toString();
    final blurred = _s['privacyBlur'] == true;
    final totalCommitments = FinanceEngine.monthlyCommitments(_s);
    final subs = (_s['subscriptions'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final insts = (_s['installments'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr ? 'الالتزامات والأقساط' : 'Subscriptions & Installments',
              heroCard: FrostedGlassBox(
                child: Column(
                  children: [
                    Text(
                      isAr
                          ? 'إجمالي الالتزامات الشهرية المخصومة من المتاح للصرف'
                          : 'Fixed Monthly Commitments Deducted from Safe-to-Spend',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PrivacyBlur(
                      enabled: blurred,
                      child: Text(
                        FinanceEngine.formatCurrency(
                          totalCommitments,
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '+ اشتراك جديد' : '+ Subscription',
                            onTap: () => _openAddSubscriptionSheet(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '+ قسط شهري' : '+ Installment',
                            onTap: _openAddInstallmentSheet,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr
                            ? 'الاشتراكات (${subs.length})'
                            : 'Subscriptions (${subs.length})',
                        active: !_showInstallments,
                        onTap: () => setState(() => _showInstallments = false),
                      ),
                    ),
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr
                            ? 'الأقساط (${insts.length})'
                            : 'Installments (${insts.length})',
                        active: _showInstallments,
                        onTap: () => setState(() => _showInstallments = true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: !_showInstallments
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      children: [
                        // Quick 1-Tap Presets Strip
                        SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'إضافة سريعة لأشهر الاشتراكات ⚡'
                                    : '1-Tap Popular Subscriptions ⚡',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: FinanceEngine.subscriptionPresets
                                    .map(
                                      (p) => ActionChip(
                                        backgroundColor: context.chipColor,
                                        label: Text(
                                          '+ ${p.name(isAr)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        onPressed: () =>
                                            _openAddSubscriptionSheet(
                                          preset: p,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ),
                        ),
                        ...List.generate(subs.length, (i) {
                          final sub = subs[i];
                          final active = sub['active'] != false;
                          final colorInt = FinanceEngine.asInt(
                            sub['color'],
                            MizanColors.royalPrimary.toARGB32(),
                          );
                          return SurfaceCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                SubscriptionMonogram(
                                  name: (sub['name'] ?? '').toString(),
                                  color: Color(colorInt),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (sub['name'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        FinanceEngine.formatCurrency(
                                          FinanceEngine.asDouble(sub['amount']),
                                          currency,
                                          isAr,
                                        ),
                                        style: const TextStyle(
                                          color: MizanColors.royalPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: active,
                                  activeColor: MizanColors.royalPrimary,
                                  onChanged: (v) {
                                    subs[i]['active'] = v;
                                    _save(<String, dynamic>{
                                      ..._s,
                                      'subscriptions': subs,
                                    });
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: context.textMuted,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    subs.removeAt(i);
                                    _save(<String, dynamic>{
                                      ..._s,
                                      'subscriptions': subs,
                                    });
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      itemCount: insts.length,
                      itemBuilder: (ctx, i) {
                        final inst = insts[i];
                        final paid = FinanceEngine.asInt(inst['paidMonths']);
                        final totalM =
                            FinanceEngine.asInt(inst['totalMonths'], 12);
                        final monthlyAmt =
                            FinanceEngine.asDouble(inst['monthlyAmount']);
                        final progress =
                            (paid / (totalM > 0 ? totalM : 1)).clamp(0.0, 1.0);

                        return SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      (inst['title'] ?? '').toString(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${FinanceEngine.formatCurrency(monthlyAmt, currency, isAr)} / ${isAr ? 'شهر' : 'mo'}',
                                    style: const TextStyle(
                                      color: MizanColors.royalPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(99),
                                backgroundColor: context.chipColor,
                                color: paid >= totalM
                                    ? MizanColors.emerald
                                    : MizanColors.royalPrimary,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    isAr
                                        ? 'تم سداد $paid من $totalM قسط'
                                        : 'Paid $paid of $totalM months',
                                    style: TextStyle(
                                      color: context.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (paid < totalM)
                                    TextButton(
                                      onPressed: () {
                                        insts[i]['paidMonths'] = paid + 1;
                                        _save(<String, dynamic>{
                                          ..._s,
                                          'installments': insts,
                                        });
                                      },
                                      child: Text(
                                        isAr
                                            ? 'سداد قسط +1 ✓'
                                            : 'Mark +1 Paid ✓',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Savings Goals & Gam'eya Circles Screen (Screens 17 & 40).
class SavingsAndGameyaScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const SavingsAndGameyaScreen({
    super.key,
    required this.state,
    required this.onUpdateState,
  });

  @override
  State<SavingsAndGameyaScreen> createState() => _SavingsAndGameyaScreenState();
}

class _SavingsAndGameyaScreenState extends State<SavingsAndGameyaScreen> {
  late Map<String, dynamic> _s;
  bool _showGameya = false;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void didUpdateWidget(covariant SavingsAndGameyaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  void _save(Map<String, dynamic> next) {
    setState(() => _s = next);
    widget.onUpdateState(next);
  }

  void _addGoalSheet() {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();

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
              isAr ? 'هدف ادخار جديد 🎯' : 'New Savings Goal 🎯',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                hintText: isAr
                    ? 'مثال: صندوق الطوارئ / سفر / شراء ذهب'
                    : 'e.g. Emergency Fund / Travel',
                filled: true,
                fillColor: ctx.chipColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: isAr ? 'المبلغ المستهدف' : 'Target Amount',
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
                final t = titleCtrl.text.trim();
                final target = FinanceEngine.asDouble(targetCtrl.text);
                if (t.isEmpty || target <= 0) return;
                final goals = (_s['goals'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
                goals.add(<String, dynamic>{
                  'id': 'goal_${DateTime.now().millisecondsSinceEpoch}',
                  'title': t,
                  'targetAmount': target,
                  'savedAmount': 0.0,
                });
                _save(<String, dynamic>{..._s, 'goals': goals});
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
                isAr ? 'إنشاء الهدف ✓' : 'Create Goal ✓',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addGameyaSheet() {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final titleCtrl = TextEditingController();
    final shareCtrl = TextEditingController();
    final totalPayoutCtrl = TextEditingController();
    var payoutDate = DateTime.now().add(const Duration(days: 90));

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
                isAr ? 'إضافة جمعية جديدة 🤝' : 'Add Gam\'eya Circle 🤝',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  hintText: isAr ? 'اسم الجمعية' : 'Circle Name',
                  filled: true,
                  fillColor: ctx.chipColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: shareCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: isAr ? 'القسط الشهري' : 'Monthly Share',
                        filled: true,
                        fillColor: ctx.chipColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: totalPayoutCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: isAr ? 'إجمالي القبض' : 'Total Payout',
                        filled: true,
                        fillColor: ctx.chipColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: payoutDate,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2032),
                  );
                  if (picked != null) {
                    setSheet(() => payoutDate = picked);
                  }
                },
                icon: const Icon(Icons.event_rounded),
                label: Text(
                  isAr
                      ? 'موعد القبض: ${DateFormat('yyyy-MM-dd').format(payoutDate)}'
                      : 'Payout Date: ${DateFormat('yyyy-MM-dd').format(payoutDate)}',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  final t = titleCtrl.text.trim();
                  final share = FinanceEngine.asDouble(shareCtrl.text);
                  final payout = FinanceEngine.asDouble(totalPayoutCtrl.text);
                  if (t.isEmpty || share <= 0) return;
                  final list = (_s['gameyas'] as List)
                      .map((e) => Map<String, dynamic>.from(e as Map))
                      .toList();
                  list.add(<String, dynamic>{
                    'id': 'gam_${DateTime.now().millisecondsSinceEpoch}',
                    'title': t,
                    'monthlyShare': share,
                    'totalPayout': payout > 0 ? payout : share * 10,
                    'payoutDate': payoutDate.toIso8601String(),
                    'completed': false,
                  });
                  _save(<String, dynamic>{..._s, 'gameyas': list});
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
                  isAr ? 'حفظ الجمعية ✓' : 'Save Circle ✓',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final currency = (_s['currency'] ?? 'EGP').toString();
    final blurred = _s['privacyBlur'] == true;
    final goals = (_s['goals'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final gameyas = (_s['gameyas'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    var totalSaved = 0.0;
    for (final g in goals) {
      totalSaved += FinanceEngine.asDouble(g['savedAmount']);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr ? 'الادخار والجمعيات' : 'Savings Goals & Circles',
              heroCard: FrostedGlassBox(
                child: Column(
                  children: [
                    Text(
                      isAr
                          ? 'إجمالي المدخرات في الأهداف النشطة'
                          : 'Total Saved Across Active Goals',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PrivacyBlur(
                      enabled: blurred,
                      child: Text(
                        FinanceEngine.formatCurrency(totalSaved, currency, isAr),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '+ هدف ادخار' : '+ New Goal',
                            onTap: _addGoalSheet,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _frostedPillBtn(
                            label: isAr ? '+ جمعية جديدة' : '+ Gam\'eya',
                            onTap: _addGameyaSheet,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr
                            ? 'أهداف الادخار (${goals.length})'
                            : 'Savings Goals (${goals.length})',
                        active: !_showGameya,
                        onTap: () => setState(() => _showGameya = false),
                      ),
                    ),
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr
                            ? 'الجمعيات (${gameyas.length})'
                            : 'Circles (${gameyas.length})',
                        active: _showGameya,
                        onTap: () => setState(() => _showGameya = true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: !_showGameya
                  ? ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      itemCount: goals.length,
                      itemBuilder: (ctx, i) {
                        final g = goals[i];
                        final saved =
                            FinanceEngine.asDouble(g['savedAmount']);
                        final target =
                            FinanceEngine.asDouble(g['targetAmount'], 1);
                        final pct = (saved / target).clamp(0.0, 1.0);
                        return SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      (g['title'] ?? '').toString(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${(pct * 100).round()}%',
                                    style: const TextStyle(
                                      color: MizanColors.emerald,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: pct,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(99),
                                backgroundColor: context.chipColor,
                                color: MizanColors.emerald,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  PrivacyBlur(
                                    enabled: blurred,
                                    child: Text(
                                      '${FinanceEngine.formatCurrency(saved, currency, isAr)} / ${FinanceEngine.formatCurrency(target, currency, isAr)}',
                                      style: TextStyle(
                                        color: context.textMuted,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      final step = (target * 0.1)
                                          .clamp(50.0, 5000.0)
                                          .roundToDouble();
                                      goals[i]['savedAmount'] = saved + step;
                                      _save(<String, dynamic>{
                                        ..._s,
                                        'goals': goals,
                                      });
                                    },
                                    child: Text(
                                      isAr ? '+ إيداع سريع' : '+ Quick Deposit',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      itemCount: gameyas.length,
                      itemBuilder: (ctx, i) {
                        final g = gameyas[i];
                        final share =
                            FinanceEngine.asDouble(g['monthlyShare']);
                        final payout =
                            FinanceEngine.asDouble(g['totalPayout']);
                        final dt = FinanceEngine.parseTxDate(g['payoutDate']);
                        final done = g['completed'] == true;

                        return SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              const GlossyIconBadge(
                                icon: Icons.groups_2_rounded,
                                baseColor: MizanColors.emerald,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (g['title'] ?? '').toString(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      isAr
                                          ? 'القسط: ${FinanceEngine.formatCurrency(share, currency, true)} · القبض: ${FinanceEngine.formatCurrency(payout, currency, true)} (${DateFormat('yyyy/MM').format(dt)})'
                                          : 'Share: ${FinanceEngine.formatCurrency(share, currency, false)} · Payout: ${FinanceEngine.formatCurrency(payout, currency, false)}',
                                      style: TextStyle(
                                        color: context.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Checkbox(
                                value: done,
                                activeColor: MizanColors.emerald,
                                onChanged: (v) {
                                  gameyas[i]['completed'] = v ?? false;
                                  _save(<String, dynamic>{
                                    ..._s,
                                    'gameyas': gameyas,
                                  });
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Debts Ledger & AI Receipt Bill Splitter Screen (Screens 18, 19 & 40).
class DebtsAndBillSplitScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final bool startOnSplitTab;
  final ValueChanged<Map<String, dynamic>> onUpdateState;

  const DebtsAndBillSplitScreen({
    super.key,
    required this.state,
    this.startOnSplitTab = false,
    required this.onUpdateState,
  });

  @override
  State<DebtsAndBillSplitScreen> createState() =>
      _DebtsAndBillSplitScreenState();
}

class _DebtsAndBillSplitScreenState extends State<DebtsAndBillSplitScreen> {
  late Map<String, dynamic> _s;
  late bool _splitTab;

  // Bill split state
  final _billTotalCtrl = TextEditingController();
  final _taxPctCtrl = TextEditingController(text: '14');
  int _peopleCount = 3;
  bool _scanningReceipt = false;

  @override
  void initState() {
    super.initState();
    _s = FinanceEngine.normalizeState(widget.state);
    _splitTab = widget.startOnSplitTab;
  }

  @override
  void didUpdateWidget(covariant DebtsAndBillSplitScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _s = FinanceEngine.normalizeState(widget.state);
  }

  @override
  void dispose() {
    _billTotalCtrl.dispose();
    _taxPctCtrl.dispose();
    super.dispose();
  }

  void _save(Map<String, dynamic> next) {
    setState(() => _s = next);
    widget.onUpdateState(next);
  }

  void _openAddDebtSheet() {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final personCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    var direction = 'owed_to_me'; // 'owed_to_me' | 'i_owe'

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
                isAr ? 'تسجيل دين أو سلفة' : 'Record Debt / Loan',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Text(isAr ? 'فلوس لي عند شخص' : 'Owed to Me'),
                      selected: direction == 'owed_to_me',
                      selectedColor: MizanColors.emerald,
                      labelStyle: TextStyle(
                        color: direction == 'owed_to_me'
                            ? Colors.white
                            : ctx.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) =>
                          setSheet(() => direction = 'owed_to_me'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(isAr ? 'فلوس عليّ لشخص' : 'I Owe Someone'),
                      selected: direction == 'i_owe',
                      selectedColor: MizanColors.rose,
                      labelStyle: TextStyle(
                        color: direction == 'i_owe'
                            ? Colors.white
                            : ctx.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setSheet(() => direction = 'i_owe'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: personCtrl,
                decoration: InputDecoration(
                  hintText: isAr ? 'اسم الشخص' : 'Person Name',
                  filled: true,
                  fillColor: ctx.chipColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: isAr ? 'المبلغ' : 'Amount',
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
                  final p = personCtrl.text.trim();
                  final amt = FinanceEngine.asDouble(amtCtrl.text);
                  if (p.isEmpty || amt <= 0) return;
                  final debts = (_s['debts'] as List)
                      .map((e) => Map<String, dynamic>.from(e as Map))
                      .toList();
                  debts.add(<String, dynamic>{
                    'id': 'debt_${DateTime.now().millisecondsSinceEpoch}',
                    'person': p,
                    'amount': amt,
                    'direction': direction,
                    'settled': false,
                  });
                  _save(<String, dynamic>{..._s, 'debts': debts});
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
                  isAr ? 'حفظ السجل ✓' : 'Save Record ✓',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _scanBillWithAi(bool isAr) async {
    try {
      final picker = ImagePicker();
      final img = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1200,
        imageQuality: 78,
      );
      if (img == null) return;
      setState(() => _scanningReceipt = true);
      final b64 = base64Encode(await img.readAsBytes());
      final parsed = await CloudSyncService.instance.parseSmartTransaction(
        base64Image: b64,
        isAr: isAr,
      );
      if (!mounted) return;
      setState(() {
        _billTotalCtrl.text =
            FinanceEngine.asDouble(parsed['amount']).toStringAsFixed(0);
        _scanningReceipt = false;
      });
    } catch (_) {
      if (mounted) setState(() => _scanningReceipt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_s['lang'] ?? 'ar') == 'ar';
    final currency = (_s['currency'] ?? 'EGP').toString();
    final debts = (_s['debts'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    var owedToMe = 0.0;
    var iOwe = 0.0;
    for (final d in debts) {
      if (d['settled'] == true) continue;
      if (d['direction'] == 'owed_to_me') {
        owedToMe += FinanceEngine.asDouble(d['amount']);
      } else {
        iOwe += FinanceEngine.asDouble(d['amount']);
      }
    }

    final rawBill = FinanceEngine.asDouble(_billTotalCtrl.text);
    final taxPct = FinanceEngine.asDouble(_taxPctCtrl.text);
    final grandBill = rawBill * (1 + (taxPct / 100));
    final sharePerPerson =
        _peopleCount > 0 ? grandBill / _peopleCount : grandBill;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            RoyalHeroHeader(
              title: isAr
                  ? 'الديون وتقسيم الفاتورة'
                  : 'Debts & Smart Bill Split',
              heroCard: FrostedGlassBox(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(
                          isAr ? 'فلوس لي عند الغير' : 'Owed to Me',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          FinanceEngine.formatCurrency(
                            owedToMe,
                            currency,
                            isAr,
                          ),
                          style: const TextStyle(
                            color: MizanColors.emeraldBright,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                    Column(
                      children: [
                        Text(
                          isAr ? 'فلوس عليّ للغير' : 'I Owe Others',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          FinanceEngine.formatCurrency(iOwe, currency, isAr),
                          style: const TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr ? 'دفتر الديون' : 'Debts Ledger',
                        active: !_splitTab,
                        onTap: () => setState(() => _splitTab = false),
                      ),
                    ),
                    Expanded(
                      child: _tabChip(
                        context,
                        label: isAr ? 'تقسيم فاتورة AI' : 'Bill Split OCR',
                        active: _splitTab,
                        onTap: () => setState(() => _splitTab = true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: !_splitTab
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openAddDebtSheet,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MizanColors.royalPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            isAr ? 'إضافة دين أو سلفة جديدة' : 'Add Debt / Loan',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(debts.length, (i) {
                          final d = debts[i];
                          final isMine = d['direction'] == 'owed_to_me';
                          final settled = d['settled'] == true;
                          return SurfaceCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                GlossyIconBadge(
                                  icon: isMine
                                      ? Icons.call_received_rounded
                                      : Icons.call_made_rounded,
                                  baseColor: isMine
                                      ? MizanColors.emerald
                                      : MizanColors.rose,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (d['person'] ?? '').toString(),
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          decoration: settled
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      Text(
                                        '${isMine ? (isAr ? 'لي عنده' : 'Owes me') : (isAr ? 'عليّ له' : 'I owe')} · ${FinanceEngine.formatCurrency(FinanceEngine.asDouble(d['amount']), currency, isAr)}',
                                        style: TextStyle(
                                          color: isMine
                                              ? MizanColors.emerald
                                              : MizanColors.rose,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!settled)
                                  TextButton(
                                    onPressed: () {
                                      debts[i]['settled'] = true;
                                      _save(<String, dynamic>{
                                        ..._s,
                                        'debts': debts,
                                      });
                                    },
                                    child: Text(
                                      isAr ? 'تسوية ✓' : 'Settle ✓',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _scanningReceipt
                                  ? null
                                  : () => _scanBillWithAi(isAr),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: Text(
                                _scanningReceipt
                                    ? (isAr
                                        ? 'جاري قراءة الفاتورة...'
                                        : 'Scanning receipt...')
                                    : (isAr
                                        ? 'تصوير الفاتورة واستخراج الإجمالي بالـ AI'
                                        : 'Scan Receipt Total via AI'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _billTotalCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: isAr
                                    ? 'قيمة الفاتورة قبل الضريبة/الخدمة'
                                    : 'Bill Subtotal',
                                filled: true,
                                fillColor: context.chipColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _taxPctCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: isAr
                                          ? 'ضريبة وخدمة %'
                                          : 'Tax & Service %',
                                      filled: true,
                                      fillColor: context.chipColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () {
                                        if (_peopleCount > 2) {
                                          setState(() => _peopleCount--);
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                    ),
                                    Text(
                                      '$_peopleCount 👤',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          setState(() => _peopleCount++),
                                      icon:
                                          const Icon(Icons.add_circle_outline),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: MizanColors.royalSoftTint,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    isAr
                                        ? 'نصيب الفرد الواحد شامل الضريبة والخدمة'
                                        : 'Each Person\'s Share (incl. Tax & Tip)',
                                    style: const TextStyle(
                                      color: MizanColors.royalNavy,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    FinanceEngine.formatCurrency(
                                      sharePerPerson,
                                      currency,
                                      isAr,
                                    ),
                                    style: const TextStyle(
                                      color: MizanColors.royalPrimary,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: grandBill <= 0
                                  ? null
                                  : () {
                                      final msg = isAr
                                          ? 'تقسيمة الفاتورة من ميزان AI 🧾\nالإجمالي شامل الضريبة: ${FinanceEngine.formatCurrency(grandBill, currency, true)}\nعدد الأفراد: $_peopleCount\nنصيب كل فرد: ${FinanceEngine.formatCurrency(sharePerPerson, currency, true)}'
                                          : 'Mizan AI Bill Split 🧾\nGrand Total: ${FinanceEngine.formatCurrency(grandBill, currency, false)}\nPeople: $_peopleCount\nPer Person: ${FinanceEngine.formatCurrency(sharePerPerson, currency, false)}';
                                      Share.share(msg);
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.emerald,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 18),
                              label: Text(
                                isAr
                                    ? 'مشاركة التقسيمة عبر واتساب'
                                    : 'Share Split Summary',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _frostedPillBtn({
  required String label,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

Widget _tabChip(
  BuildContext context, {
  required String label,
  required bool active,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: active ? MizanColors.inkNavy : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: active ? Colors.white : context.textMuted,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
