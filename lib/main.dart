import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/models/finance_engine.dart';
import 'core/services/cloud_sync_service.dart';
import 'core/services/device_services.dart';
import 'core/services/play_billing_service.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth_and_onboarding_screens.dart';
import 'screens/main_navigation_shell.dart';
import 'widgets/brand_logo.dart';
import 'widgets/finance_tiles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  } catch (_) {}

  unawaited(LocalAlertService.initialize());
  unawaited(_initMobileAdsSafely());

  runApp(const MizanAiRootApp());
}

Future<void> _initMobileAdsSafely() async {
  try {
    await MobileAds.instance.initialize();
  } catch (_) {}
}

class MizanAiRootApp extends StatefulWidget {
  const MizanAiRootApp({super.key});

  @override
  State<MizanAiRootApp> createState() => _MizanAiRootAppState();
}

class _MizanAiRootAppState extends State<MizanAiRootApp> {
  bool _bootstrapping = true;
  bool _unlockedSession = false;
  bool _hasPendingSync = false;

  Map<String, dynamic> _state = FinanceEngine.createInitialState();
  Map<String, dynamic>? _profile;
  Map<String, dynamic> _remoteSettings = const <String, dynamic>{};
  String? _localAvatarPath;

  StreamSubscription<AuthState>? _authSub;
  RealtimeChannel? _settingsChannel;

  @override
  void initState() {
    super.initState();
    PlayBillingService.instance.onProfileUpgraded = (updatedProfile) {
      if (mounted) {
        setState(() => _profile = updatedProfile);
      }
    };
    _bootstrap();
    _listenAuthAndRealtime();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    if (_settingsChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_settingsChannel!);
      } catch (_) {}
    }
    super.dispose();
  }

  Future<void> _bootstrap() async {
    // 1. Load instant offline cache (0ms network wait)
    final localSnap = await CloudSyncService.instance.loadLocalSnapshot();
    if (!mounted) return;
    setState(() {
      _state = localSnap.state;
      _profile = localSnap.profile;
      _remoteSettings = localSnap.remoteSettings;
      _localAvatarPath = localSnap.localAvatarPath;
      _hasPendingSync = localSnap.hasPendingSync;
      _unlockedSession = _state['biometricEnabled'] != true;
    });

    // Brief polished splash reveal on cold start
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() => _bootstrapping = false);

    // 2. Background cloud sync + Android Home Widgets update
    await _refreshCloudInBackground();
  }

  Future<void> _refreshCloudInBackground() async {
    final cloudSnap = await CloudSyncService.instance.pullFromCloud(
      currentLocalState: _state,
    );
    if (!mounted) return;
    setState(() {
      _state = cloudSnap.state;
      _profile = cloudSnap.profile;
      _remoteSettings = cloudSnap.remoteSettings;
      _localAvatarPath = cloudSnap.localAvatarPath;
      _hasPendingSync = cloudSnap.hasPendingSync;
    });
    unawaited(AndroidWidgetSync.updateWidgets(_state));
  }

  void _listenAuthAndRealtime() {
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
        if (mounted) {
          _refreshCloudInBackground();
        }
      });

      _settingsChannel = Supabase.instance.client
          .channel('mizan_v1_live_settings')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'app_settings',
            callback: (payload) {
              if (!mounted) return;
              final nextRecord = payload.newRecord;
              if (nextRecord.isNotEmpty) {
                setState(() {
                  _remoteSettings = <String, dynamic>{
                    ..._remoteSettings,
                    ...nextRecord,
                  };
                });
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> _handleStateChanged(Map<String, dynamic> updatedState) async {
    final normalized = FinanceEngine.normalizeState(updatedState);
    setState(() => _state = normalized);
    unawaited(AndroidWidgetSync.updateWidgets(normalized));
    final synced =
        await CloudSyncService.instance.saveStateOfflineFirst(normalized);
    if (mounted) {
      setState(() => _hasPendingSync = !synced);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_state['lang'] ?? 'ar') == 'ar';
    final isDark = (_state['theme'] ?? 'light') == 'dark';

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: isAr ? AppConfig.appNameAr : AppConfig.appNameEn,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      theme: MizanTheme.buildLight(),
      darkTheme: MizanTheme.buildDark(),
      locale: Locale(isAr ? 'ar' : 'en'),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _buildActiveScreen(isAr),
    );
  }

  Widget _buildActiveScreen(bool isAr) {
    if (_bootstrapping) {
      return MotionSplashView(isAr: isAr);
    }

    // 1. System Gates (Maintenance Mode / Force Update)
    final isSuperAdmin =
        (_profile?['role'] ?? '').toString().toLowerCase() == 'admin' ||
            (_profile?['is_admin'] == true);
    if (_remoteSettings['maintenance_mode'] == true && !isSuperAdmin) {
      return SystemGateView(
        mode: 'maintenance',
        isAr: isAr,
        customMessage: (_remoteSettings['maintenance_message'] ??
                (isAr
                    ? _remoteSettings['maintenance_message_ar']
                    : _remoteSettings['maintenance_message_en']))
            ?.toString(),
        onRetry: _refreshCloudInBackground,
      );
    }
    if (FinanceEngine.needsForceUpdate(_remoteSettings)) {
      return SystemGateView(
        mode: 'force_update',
        isAr: isAr,
        onRetry: _refreshCloudInBackground,
      );
    }

    // 2. Authentication Gate
    final activeUser = CloudSyncService.instance.currentUser;
    if (activeUser == null) {
      return AuthScreen(
        isAr: isAr,
        onToggleLanguage: () {
          _handleStateChanged(<String, dynamic>{
            ..._state,
            'lang': isAr ? 'en' : 'ar',
          });
        },
        onAuthenticated: _refreshCloudInBackground,
      );
    }

    // 3. Suspended Account Gate
    if (_profile?['is_suspended'] == true || _profile?['is_banned'] == true) {
      return SystemGateView(
        mode: 'suspended',
        isAr: isAr,
        onRetry: _refreshCloudInBackground,
        onSignOut: () async {
          await CloudSyncService.instance.signOut();
          if (mounted) {
            setState(() => _profile = null);
          }
        },
      );
    }

    // 4. Mandatory Privacy Policy Version Consent Gate
    final requiredPolicyVer =
        FinanceEngine.asInt(_remoteSettings['privacy_policy_version'], 1);
    final acceptedLocal =
        FinanceEngine.asInt(_state['acceptedPolicyVersion'], 0);
    final acceptedProfile =
        FinanceEngine.asInt(_profile?['accepted_policy_version'], 0);
    final maxAccepted =
        acceptedLocal > acceptedProfile ? acceptedLocal : acceptedProfile;

    if (maxAccepted < requiredPolicyVer) {
      return PolicyConsentScreen(
        isAr: isAr,
        requiredVersion: requiredPolicyVer,
        remotePolicyText: (_remoteSettings['privacy_policy_text'] ??
                (isAr
                    ? _remoteSettings['privacy_policy_ar']
                    : _remoteSettings['privacy_policy_en']))
            ?.toString(),
        onAccepted: () async {
          await CloudSyncService.instance
              .recordPolicyConsent(requiredPolicyVer);
          if (_profile != null) {
            _profile = <String, dynamic>{
              ..._profile!,
              'accepted_policy_version': requiredPolicyVer,
            };
          }
          await _handleStateChanged(<String, dynamic>{
            ..._state,
            'acceptedPolicyVersion': requiredPolicyVer,
          });
        },
        onSignOut: () async {
          await CloudSyncService.instance.signOut();
          if (mounted) {
            setState(() => _profile = null);
          }
        },
      );
    }

    // 5. First-Time 30-Second Wallet Onboarding
    final hasAnyTx = ((_state['transactions'] as List?) ?? const []).isNotEmpty;
    if (_state['onboardingCompleted'] != true && !hasAnyTx) {
      return QuickOnboardingScreen(
        state: _state,
        onFinish: _handleStateChanged,
      );
    }

    // 6. Biometric / 4-Digit Backup PIN App Lock
    if (_state['biometricEnabled'] == true && !_unlockedSession) {
      return AppLockScreen(
        isAr: isAr,
        backupPin: (_state['backupPin'] ?? '').toString(),
        onUnlocked: () => setState(() => _unlockedSession = true),
      );
    }

    // 7. Main App Navigation Shell
    return MainNavigationShell(
      state: _state,
      profile: _profile,
      remoteSettings: _remoteSettings,
      localAvatarPath: _localAvatarPath,
      hasPendingSync: _hasPendingSync,
      onUpdateState: _handleStateChanged,
      onProfileUpdated: (prof) => setState(() => _profile = prof),
      onUpdateAvatar: (path) => setState(() => _localAvatarPath = path),
      onSignedOut: () => setState(() {
        _profile = null;
      }),
    );
  }
}
