import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/config/app_config.dart';
import '../core/models/finance_engine.dart';
import '../core/theme/app_theme.dart';
import 'brand_logo.dart';

class TransactionRowTile extends StatelessWidget {
  final Map<String, dynamic> tx;
  final String currency;
  final bool isAr;
  final bool privacyBlur;
  final VoidCallback? onTap;

  const TransactionRowTile({
    super.key,
    required this.tx,
    required this.currency,
    required this.isAr,
    required this.privacyBlur,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = (tx['type'] ?? 'expense').toString() == 'income';
    final spec = isIncome
        ? FinanceEngine.findCategory('income')
        : FinanceEngine.findCategory((tx['category'] ?? 'other').toString());
    final title = (tx['title'] ?? '').toString().trim().isNotEmpty
        ? tx['title'].toString().trim()
        : spec.label(isAr);
    final dt = FinanceEngine.parseTxDate(tx['date'] ?? tx['createdAt']);
    final amount = FinanceEngine.asDouble(tx['amount']);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: spec.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                spec.emoji,
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${spec.label(isAr)} · ${DateFormat('MM/dd · HH:mm').format(dt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            PrivacyBlur(
              enabled: privacyBlur,
              child: Text(
                '${isIncome ? '+' : '−'}${FinanceEngine.formatCurrency(amount, currency, isAr)}',
                style: TextStyle(
                  color: isIncome ? MizanColors.emerald : context.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WalletTypeBadge extends StatelessWidget {
  final String type;
  final bool isPrimary;
  final bool isAr;

  const WalletTypeBadge({
    super.key,
    required this.type,
    required this.isPrimary,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    Color color;
    if (isPrimary) {
      color = MizanColors.royalPrimary;
    } else {
      switch (type.toLowerCase()) {
        case 'bank':
          color = MizanColors.violet;
          break;
        case 'mobile':
          color = MizanColors.rose;
          break;
        case 'savings':
          color = MizanColors.gold;
          break;
        default:
          color = MizanColors.emerald;
      }
    }

    final label =
        FinanceEngine.walletTypeLabel(type, isAr, isPrimary: isPrimary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class SubscriptionMonogram extends StatelessWidget {
  final String name;
  final Color color;

  const SubscriptionMonogram({
    super.key,
    required this.name,
    this.color = MizanColors.royalPrimary,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter =
        trimmed.isNotEmpty ? trimmed.characters.first.toUpperCase() : 'S';
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: color,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Full-screen system gate for Maintenance Mode, Force Update, or Suspended Account (Screen 27).
class SystemGateView extends StatelessWidget {
  final String mode; // 'maintenance' | 'force_update' | 'suspended'
  final bool isAr;
  final String? customMessage;
  final VoidCallback onRetry;
  final VoidCallback? onSignOut;

  const SystemGateView({
    super.key,
    required this.mode,
    required this.isAr,
    this.customMessage,
    required this.onRetry,
    this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.build_circle_rounded;
    String title = isAr ? 'التطبيق في صيانة مؤقتة' : 'Scheduled Maintenance';
    String body = customMessage ??
        (isAr
            ? 'نجري حالياً تحسينات سريعة على خوادم ميزان AI لخدمتك بشكل أفضل. بياناتك المحلية محفوظة بالكامل.'
            : 'We are performing quick upgrades on Mizan AI servers. Your local data remains completely safe.');

    if (mode == 'force_update') {
      icon = Icons.system_update_rounded;
      title = isAr ? 'يتوفر تحديث إلزامي هام' : 'Mandatory Update Required';
      body = customMessage ??
          (isAr
              ? 'يرجى تحديث تطبيق ميزان AI من متجر Google Play لمواصلة المزامنة بأمان (الإصدار الحالي v${AppConfig.appVersion}).'
              : 'Please update Mizan AI on Google Play Store to continue syncing safely (Current v${AppConfig.appVersion}).');
    } else if (mode == 'suspended') {
      icon = Icons.lock_person_rounded;
      title = isAr ? 'الحساب موقوف مؤقتاً' : 'Account Suspended';
      body = customMessage ??
          (isAr
              ? 'تم إيقاف هذا الحساب مؤقتاً من قِبل الإدارة. تواصل مع الدعم لمزيد من التفاصيل.'
              : 'This account is temporarily suspended by administration. Please contact support.');
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              MizanColors.royalDarkest,
              MizanColors.royalNavy,
              MizanColors.royalPrimary,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MizanLogo(size: 72),
              const SizedBox(height: 24),
              FrostedGlassBox(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(icon, color: MizanColors.goldSoft, size: 48),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13.5,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: onRetry,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: MizanColors.royalNavy,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 19),
                        label: Text(
                          isAr ? 'إعادة التحقق الآن' : 'Check Again',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (onSignOut != null) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: onSignOut,
                        child: Text(
                          isAr ? 'تسجيل الخروج' : 'Sign Out',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
