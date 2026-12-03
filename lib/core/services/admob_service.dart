import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdMobService {
  static InterstitialAd? _interstitialAd;
  static Timer? _timer;

  static Future<void> initialize() async {
    try {
      await MobileAds.instance.initialize();
    } catch (_) {}
  }

  static BannerAd createBanner({
    required String adUnitId,
    required void Function() onLoaded,
  }) {
    final unit = adUnitId.trim().isNotEmpty
        ? adUnitId.trim()
        : 'ca-app-pub-3940256099942544/6300978111';
    return BannerAd(
      adUnitId: unit,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => onLoaded(),
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  static void startTimedInterstitial({
    required bool enabled,
    required bool isPlus,
    required int intervalMinutes,
    required String adUnitId,
  }) {
    _timer?.cancel();
    if (!enabled || isPlus) return;

    final unit = adUnitId.trim().isNotEmpty
        ? adUnitId.trim()
        : 'ca-app-pub-3940256099942544/1033173712';

    void loadAd() {
      InterstitialAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => _interstitialAd = ad,
          onAdFailedToLoad: (_) => _interstitialAd = null,
        ),
      );
    }

    loadAd();
    _timer = Timer.periodic(Duration(minutes: intervalMinutes.clamp(1, 60)), (_) {
      if (_interstitialAd != null) {
        _interstitialAd!.show();
        _interstitialAd = null;
        loadAd();
      } else {
        loadAd();
      }
    });
  }

  static void dispose() {
    _timer?.cancel();
    _interstitialAd?.dispose();
  }
}
