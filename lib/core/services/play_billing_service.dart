import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../config/app_config.dart';
import '../models/finance_engine.dart';
import 'cloud_sync_service.dart';

class PlayBillingService extends ChangeNotifier {
  PlayBillingService._();
  static final PlayBillingService instance = PlayBillingService._();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool isStoreAvailable = false;
  bool isLoadingProducts = false;
  bool isProcessingPurchase = false;
  String? statusMessage;
  final Map<String, ProductDetails> productsById = <String, ProductDetails>{};

  void Function(Map<String, dynamic> updatedProfile)? onProfileUpgraded;

  Future<void> initialize() async {
    if (_subscription != null) return;
    try {
      isStoreAvailable = await _iap.isAvailable();
      _subscription = _iap.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object err) {
          isProcessingPurchase = false;
          statusMessage = err.toString();
          notifyListeners();
        },
      );
      if (isStoreAvailable) {
        await loadProducts();
      }
    } catch (_) {
      isStoreAvailable = false;
    }
  }

  Future<void> loadProducts() async {
    isLoadingProducts = true;
    notifyListeners();
    try {
      final response =
          await _iap.queryProductDetails(AppConfig.allPlaySkus);
      productsById.clear();
      for (final p in response.productDetails) {
        productsById[p.id] = p;
      }
    } catch (_) {
    } finally {
      isLoadingProducts = false;
      notifyListeners();
    }
  }

  String displayPriceForSku(
    String sku,
    Map<String, dynamic> remoteSettings,
    bool isAr,
  ) {
    final prod = productsById[sku];
    if (prod != null && prod.price.trim().isNotEmpty) {
      return prod.price;
    }
    final sym = isAr ? 'ج.م' : 'EGP';
    if (sku == AppConfig.skuMonthly) {
      final p = FinanceEngine.asInt(
        remoteSettings['plus_monthly_price'] ??
            remoteSettings['plus_monthly_egp'],
        79,
      );
      return '$p $sym';
    }
    if (sku == AppConfig.skuYearly) {
      final p = FinanceEngine.asInt(
        remoteSettings['plus_yearly_price'] ??
            remoteSettings['plus_yearly_egp'],
        599,
      );
      return '$p $sym';
    }
    final p = FinanceEngine.asInt(
      remoteSettings['plus_lifetime_price'] ??
          remoteSettings['plus_lifetime_egp'],
      1499,
    );
    return '$p $sym';
  }

  Future<String?> buyPlan({
    required String sku,
    required bool isAr,
  }) async {
    statusMessage = null;
    if (!isStoreAvailable) {
      await initialize();
    }
    if (!isStoreAvailable) {
      return isAr
          ? 'خدمة Google Play Billing غير متاحة على هذا الجهاز حالياً. تأكد من تسجيل الدخول بحساب Google Play وتثبيت النسخة الرسمية.'
          : 'Google Play Billing is not available on this device right now. Please sign in to Google Play Store.';
    }

    if (!productsById.containsKey(sku)) {
      await loadProducts();
    }

    final product = productsById[sku];
    if (product == null) {
      return isAr
          ? 'جاري تفعيل الباقة ($sku) على متجر Google Play. يرجى المحاولة لاحقاً أو استخدام كود التفعيل.'
          : 'Product ($sku) is not yet active on Google Play Console. Please try again shortly.';
    }

    try {
      isProcessingPurchase = true;
      notifyListeners();
      final param = PurchaseParam(productDetails: product);
      await _iap.buyNonConsumable(purchaseParam: param);
      return null;
    } catch (e) {
      isProcessingPurchase = false;
      notifyListeners();
      return e.toString();
    }
  }

  /// Restores Google Play purchases while strictly protecting Admin-granted Plus accounts.
  Future<String> restorePurchases({
    required Map<String, dynamic>? currentProfile,
    required bool isAr,
  }) async {
    isProcessingPurchase = true;
    notifyListeners();

    try {
      // 1. Check Admin Grant Protection FIRST so manual Super Admin upgrades are NEVER overwritten
      final protectedProf =
          await CloudSyncService.instance.checkProtectedAdminGrant();
      if (protectedProf != null) {
        onProfileUpgraded?.call(protectedProf);
        isProcessingPurchase = false;
        notifyListeners();
        return isAr
            ? 'باقة Mizan Plus الخاصة بك مفعّلة ومحمية بمنح إداري مباشر ✓'
            : 'Your Mizan Plus plan is active and protected via Admin Grant ✓';
      }

      if (currentProfile != null &&
          FinanceEngine.isPlusUser(currentProfile) &&
          (currentProfile['plan_source'] ?? '').toString() == 'admin_grant') {
        isProcessingPurchase = false;
        notifyListeners();
        return isAr
            ? 'باقة Mizan Plus الخاصة بك مفعّلة ومحمية بمنح إداري مباشر ✓'
            : 'Your Mizan Plus plan is active and protected via Admin Grant ✓';
      }

      if (!isStoreAvailable) {
        isProcessingPurchase = false;
        notifyListeners();
        return isAr
            ? 'متجر Google Play غير متاح حالياً لاستعادة المشتريات.'
            : 'Google Play Store is unavailable right now.';
      }

      await _iap.restorePurchases();
      isProcessingPurchase = false;
      notifyListeners();
      return isAr
          ? 'تم إرسال طلب استعادة المشتريات من Google Play بنجاح ✓'
          : 'Google Play restore purchases check initiated ✓';
    } catch (e) {
      isProcessingPurchase = false;
      notifyListeners();
      return isAr
          ? 'تعذرت استعادة المشتريات حالياً: $e'
          : 'Could not restore purchases: $e';
    }
  }

  Future<void> _handlePurchaseUpdates(
    List<PurchaseDetails> purchaseDetailsList,
  ) async {
    for (final purchase in purchaseDetailsList) {
      if (purchase.status == PurchaseStatus.pending) {
        isProcessingPurchase = true;
        notifyListeners();
        continue;
      }

      if (purchase.status == PurchaseStatus.error ||
          purchase.status == PurchaseStatus.canceled) {
        isProcessingPurchase = false;
        if (purchase.error != null) {
          statusMessage = purchase.error!.message;
        }
        if (purchase.pendingCompletePurchase) {
          try {
            await _iap.completePurchase(purchase);
          } catch (_) {}
        }
        notifyListeners();
        continue;
      }

      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        final token = purchase.verificationData.serverVerificationData.isNotEmpty
            ? purchase.verificationData.serverVerificationData
            : purchase.purchaseID ?? 'gp_${DateTime.now().millisecondsSinceEpoch}';

        final updated =
            await CloudSyncService.instance.verifyGooglePlayPurchase(
          productId: purchase.productID,
          purchaseToken: token,
          orderId: purchase.purchaseID,
        );

        if (purchase.pendingCompletePurchase) {
          try {
            await _iap.completePurchase(purchase);
          } catch (_) {}
        }

        isProcessingPurchase = false;
        if (updated != null) {
          onProfileUpgraded?.call(updated);
        }
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
