class AppConfig {
  AppConfig._();

  static const String appNameAr = 'ميزان AI';
  static const String appNameEn = 'Mizan AI';
  static const String appVersion = '1.0.0';
  static const int appBuildNumber = 1;

  static const String supabaseUrl = 'https://uhqpjzydbhmvwszkdaty.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_KHN-RnEUZ4VXe9rVMfz5tQ_8awFVOVY';
  static const String backendApiUrl = 'https://mizan-ai-app.vercel.app';

  // Google Play Billing Product IDs
  static const String skuMonthly = 'mizan_plus_monthly';
  static const String skuYearly = 'mizan_plus_yearly';
  static const String skuLifetime = 'mizan_plus_lifetime';

  static const Set<String> allPlaySkus = <String>{
    skuMonthly,
    skuYearly,
    skuLifetime,
  };

  // Fallback AdMob test unit ID when remote ID is not configured
  static const String defaultAndroidBannerUnitId =
      'ca-app-pub-3940256099942544/6300978111';
}
