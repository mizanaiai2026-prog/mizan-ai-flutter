import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'mizan_backend.dart';

class BillingService {
  static const String skuMonthly = 'mizan_plus_monthly';
  static const String skuYearly = 'mizan_plus_yearly';
  static const String skuLifetime = 'mizan_plus_lifetime';

  static const Set<String> allProductIds = {
    skuMonthly,
    skuYearly,
    skuLifetime,
  };

  static String productIdForCycle(String cycle) {
    switch (cycle) {
      case 'monthly':
        return skuMonthly;
      case 'lifetime':
        return skuLifetime;
      default:
        return skuYearly;
    }
  }

  static String cycleForProductId(String productId) {
    if (productId.contains('monthly')) return 'monthly';
    if (productId.contains('lifetime')) return 'lifetime';
    return 'yearly';
  }

  static Future<(bool, Map<String, ProductDetails>)> loadStoreProducts() async {
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (!available) return (false, <String, ProductDetails>{});

      final response = await InAppPurchase.instance.queryProductDetails(allProductIds);
      final map = <String, ProductDetails>{};
      for (final p in response.productDetails) {
        map[p.id] = p;
      }
      return (true, map);
    } catch (_) {
      return (false, <String, ProductDetails>{});
    }
  }

  static StreamSubscription<List<PurchaseDetails>> listenToPurchaseUpdates({
    required bool isAr,
    required Map<String, dynamic> globalSettings,
    required void Function(bool busy, String? message, bool upgraded) onUpdate,
  }) {
    return InAppPurchase.instance.purchaseStream.listen(
      (purchases) async {
        for (final purchase in purchases) {
          if (purchase.status == PurchaseStatus.pending) {
            onUpdate(
              true,
              isAr ? 'جارٍ إتمام عملية الدفع عبر Google Play...' : 'Processing Google Play payment...',
              false,
            );
          } else if (purchase.status == PurchaseStatus.error) {
            if (purchase.pendingCompletePurchase) {
              try {
                await InAppPurchase.instance.completePurchase(purchase);
              } catch (_) {}
            }
            onUpdate(
              false,
              isAr
                  ? 'لم تكتمل عملية الشراء من متجر Google Play.'
                  : 'Google Play purchase was not completed.',
              false,
            );
          } else if (purchase.status == PurchaseStatus.canceled) {
            onUpdate(
              false,
              isAr ? 'تم إلغاء نافذة الدفع.' : 'Purchase cancelled.',
              false,
            );
          } else if (purchase.status == PurchaseStatus.purchased ||
              purchase.status == PurchaseStatus.restored) {
            onUpdate(
              true,
              isAr ? 'جارٍ توثيق الاشتراك وتفعيل Mizan Plus...' : 'Verifying subscription & activating Plus...',
              false,
            );

            final cycle = cycleForProductId(purchase.productID);
            final fallbackAmount = cycle == 'lifetime'
                ? (num.tryParse('${globalSettings['plus_lifetime_price'] ?? 1499}') ?? 1499)
                : cycle == 'yearly'
                    ? (num.tryParse('${globalSettings['plus_yearly_price'] ?? 599}') ?? 599)
                    : (num.tryParse('${globalSettings['plus_monthly_price'] ?? 79}') ?? 79);

            final token = purchase.verificationData.serverVerificationData.isNotEmpty
                ? purchase.verificationData.serverVerificationData
                : (purchase.purchaseID ?? 'gp_${DateTime.now().millisecondsSinceEpoch}');

            final result = await MizanBackend.verifyGooglePlayPurchase(
              billingCycle: cycle,
              purchaseToken: token,
              productId: purchase.productID,
              amount: fallbackAmount,
              isAr: isAr,
            );

            if (purchase.pendingCompletePurchase) {
              try {
                await InAppPurchase.instance.completePurchase(purchase);
              } catch (_) {}
            }

            onUpdate(false, result.$2, result.$1);
          }
        }
      },
      onError: (_) {
        onUpdate(
          false,
          isAr ? 'تعذر الاتصال بخدمة فوترة Google Play.' : 'Could not connect to Google Play Billing.',
          false,
        );
      },
    );
  }

  static Future<(bool, String?)> startPurchase({
    required String cycle,
    required Map<String, ProductDetails> products,
    required bool isAr,
  }) async {
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (!available) {
        return (
          false,
          isAr
              ? 'متجر Google Play غير متاح على هذا الجهاز حالياً.'
              : 'Google Play Store is not available on this device.'
        );
      }

      final sku = productIdForCycle(cycle);
      var details = products[sku];
      if (details == null) {
        final refreshed = await InAppPurchase.instance.queryProductDetails({sku});
        if (refreshed.productDetails.isNotEmpty) {
          details = refreshed.productDetails.first;
        }
      }

      if (details == null) {
        return (
          false,
          isAr
              ? 'باقة ($sku) قيد التفعيل في Google Play Console — يمكنك أيضاً استخدام كود التفعيل أو التواصل مع الإدارة.'
              : 'Product ($sku) is being configured in Google Play Console — you may also redeem a promo code.'
        );
      }

      final purchaseParam = PurchaseParam(productDetails: details);
      // In Flutter's in_app_purchase plugin, buyNonConsumable handles BOTH subscriptions and lifetime unlocks.
      final launched = await InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);
      if (!launched) {
        return (
          false,
          isAr ? 'تعذر فتح نافذة الدفع في Google Play.' : 'Could not open Google Play payment sheet.'
        );
      }
      return (true, null);
    } catch (_) {
      return (
        false,
        isAr ? 'حدث خطأ أثناء الاتصال بمتجر Google Play.' : 'Error connecting to Google Play.'
      );
    }
  }

  static Future<String> restorePurchases({
    required Map<String, dynamic>? currentProfile,
    required bool isAr,
  }) async {
    // Protect Admin-granted plans so restoring empty Play Store history never downgrades them
    final protectedPlus = await MizanBackend.isProtectedAdminGrant(currentProfile);
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (available) {
        await InAppPurchase.instance.restorePurchases();
      }
    } catch (_) {}

    if (protectedPlus) {
      return isAr
          ? 'باقة Mizan Plus الخاصة بك مفعّلة ونشطة بالفعل ✓'
          : 'Your Mizan Plus plan is already active ✓';
    }
    return isAr
        ? 'تم فحص مشتريات Google Play المرتبطة بحسابك.'
        : 'Checked Google Play purchases linked to your account.';
  }
}
