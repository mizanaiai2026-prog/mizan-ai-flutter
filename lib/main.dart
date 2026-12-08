import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/env.dart';
import 'core/models/mizan_state.dart';
import 'core/services/admob_service.dart';
import 'core/services/mizan_backend.dart';
import 'core/services/notification_service.dart';
import 'core/theme/mizan_theme.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'widgets/motion_intro.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: EnvConfig.supabaseUrl, anonKey: EnvConfig.supabaseAnonKey).timeout(const Duration(seconds: 4));
  } catch (_) {}
  runApp(const MizanApp());
  Future.delayed(const Duration(seconds: 2), () {
    AdMobService.initialize();
    NotificationService.initialize();
  });
}

class MizanApp extends StatefulWidget {
  const MizanApp({super.key});

  @override
  State<MizanApp> createState() => _MizanAppState();
}

class _MizanAppState extends State<MizanApp> with WidgetsBindingObserver {
  bool _showIntro = true;
  bool _locked = false;
  bool _hasPendingSync = false;
  String? _localAvatarPath;
  int _acceptedPolicyVer = 0;

  Map<String, dynamic> _globalSettings = {};
  List<Map<String, dynamic>> _adminNotifications = [];
  Map<String, dynamic>? _profile;
  Map<String, dynamic> _appData = MizanState.createDefault();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrapOfflineFirst();
    try {
      MizanBackend.watchGlobalSettings().listen((rows) {
        if (rows.isNotEmpty && mounted) setState(() => _globalSettings = rows.first);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      MizanBackend.flushOfflineQueue().then((_) async {
        final pending = await MizanBackend.hasPendingOfflineSync();
        if (mounted) setState(() => _hasPendingSync = pending);
      });
    }
  }

  /// TRUE Offline-First: loads local cache IMMEDIATELY so app works 100% offline, then syncs in background!
  Future<void> _bootstrapOfflineFirst() async {
    final cachedData = await MizanBackend.loadCachedDataImmediate();
    final cachedProfile = await MizanBackend.loadCachedProfileImmediate();
    final cachedGlobal = await MizanBackend.loadCachedGlobalImmediate();
    final localLock = await MizanBackend.getLocalLockEnabled();
    final localAvatar = await MizanBackend.getLocalAvatarPath();
    final acceptedVer = await MizanBackend.getAcceptedPolicyVersion();
    final pending = await MizanBackend.hasPendingOfflineSync();

    if (mounted) {
      setState(() {
        _appData = cachedData;
        _profile = cachedProfile;
        _globalSettings = cachedGlobal;
        _localAvatarPath = localAvatar;
        _acceptedPolicyVer = acceptedVer;
        _hasPendingSync = pending;
        _locked = localLock && (MizanBackend.currentUser != null || cachedProfile != null);
      });
    }

    // Background cloud sync (never blocks offline startup)
    try {
      final results = await Future.wait([
        MizanBackend.fetchGlobalSettings(),
        MizanBackend.fetchAdminNotifications(),
        MizanBackend.fetchProfile(),
        MizanBackend.loadAppData(),
      ]);
      final stillPending = await MizanBackend.hasPendingOfflineSync();
      if (mounted) {
        setState(() {
          _globalSettings = results[0] as Map<String, dynamic>;
          _adminNotifications = results[1] as List<Map<String, dynamic>>;
          _profile = (results[2] as Map<String, dynamic>?) ?? _profile;
          _appData = results[3] as Map<String, dynamic>;
          _hasPendingSync = stillPending;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveData(Map<String, dynamic> next, {Map<String, dynamic>? profilePatch}) async {
    setState(() => _appData = next);
    final synced = await MizanBackend.saveAppData(next, profilePatch: profilePatch);
    if (profilePatch != null && profilePatch.isNotEmpty && mounted) {
      final updatedProfile = await MizanBackend.fetchProfile();
      if (updatedProfile != null) setState(() => _profile = updatedProfile);
    }
    if (mounted) setState(() => _hasPendingSync = !synced);
  }

  @override
  Widget build(BuildContext context) {
    final s = Map<String, dynamic>.from(_appData['settings'] ?? {});
    final isDark = (s['theme'] ?? 'light') == 'dark';
    final isAr = (s['lang'] ?? 'ar') == 'ar';
    final loggedIn = MizanBackend.currentUser != null || _profile != null;
    final isAdmin = _profile?['role'] == 'admin';
    final inMaintenance = _globalSettings['maintenance_mode'] == true && !isAdmin;
    final forceUpdate = MizanState.needsForceUpdate(_globalSettings, EnvConfig.appVersion) && !isAdmin;
    final suspended = _profile?['account_status'] == 'banned' || _profile?['account_status'] == 'suspended';

    final remotePolicyVer = (num.tryParse('${_globalSettings['privacy_policy_version'] ?? 1}') ?? 1).toInt();
    final needsPolicyUpdate = loggedIn && _acceptedPolicyVer > 0 && remotePolicyVer > _acceptedPolicyVer;
    final needsConsent = loggedIn && ((_profile?['accepted_terms_at'] == null && _acceptedPolicyVer == 0) || needsPolicyUpdate);
    final needsOnboarding = loggedIn && !needsConsent && s['onboardingCompleted'] != true;

    Widget home;
    if (_showIntro) {
      home = MotionIntroScreen(isDark: isDark, isAr: isAr, onFinished: () => setState(() => _showIntro = false));
    } else if (inMaintenance) {
      final msg = (_globalSettings['maintenance_message'] ?? (isAr ? 'بنرتّب لك تجربة أفضل.\nالتطبيق في صيانة مؤقتة.' : 'We are improving your experience.\nApp is under brief maintenance.')).toString();
      home = Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)))));
    } else if (forceUpdate) {
      final updateUrl = (_globalSettings['force_update_url'] ?? '').toString().trim();
      home = Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.system_update_rounded, size: 54, color: MizanColors.emerald),
                const SizedBox(height: 16),
                Text(isAr ? 'تحديث مهم متاح الآن!\nيرجى تحميل أحدث إصدار من ميزان AI للمتابعة.' : 'Important update available!\nPlease update Mizan AI to continue.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                if (updateUrl.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SelectableText(updateUrl, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: MizanColors.emerald)),
                ],
              ],
            ),
          ),
        ),
      );
    } else if (!loggedIn) {
      home = LoginScreen(onSuccess: _bootstrapOfflineFirst, allowSignups: _globalSettings['allow_new_signups'] != false);
    } else if (suspended) {
      home = Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(isAr ? 'حسابك موقوف مؤقتاً.\nتواصل مع الدعم.' : 'Your account is temporarily suspended.\nContact support.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)))));
    } else if (needsConsent) {
      home = ConsentGateScreen(
        isAr: isAr,
        customPolicyText: _globalSettings['privacy_policy_text']?.toString(),
        policyVersion: remotePolicyVer,
        isUpdate: needsPolicyUpdate,
        onAccepted: () {
          setState(() => _acceptedPolicyVer = remotePolicyVer);
          _bootstrapOfflineFirst();
        },
      );
    } else if (needsOnboarding) {
      home = OnboardingScreen(isAr: isAr, data: _appData, onComplete: _saveData);
    } else if (_locked) {
      home = LockScreen(
        isAr: isAr,
        userName: (_profile?['full_name'] ?? (isAr ? 'عمر' : 'User')).toString().split(' ').first,
        expectedPin: (s['appPin'] ?? '').toString(),
        onUnlocked: () => setState(() => _locked = false),
      );
    } else {
      home = HomeShell(
        isDark: isDark,
        isAr: isAr,
        onToggleTheme: () {
          final next = Map<String, dynamic>.from(_appData);
          final ns = Map<String, dynamic>.from(next['settings'] ?? {});
          ns['theme'] = isDark ? 'light' : 'dark';
          next['settings'] = ns;
          _saveData(next);
        },
        onToggleLang: () {
          final next = Map<String, dynamic>.from(_appData);
          final ns = Map<String, dynamic>.from(next['settings'] ?? {});
          ns['lang'] = isAr ? 'en' : 'ar';
          next['settings'] = ns;
          _saveData(next);
        },
        globalSettings: _globalSettings,
        adminNotifications: _adminNotifications,
        profile: _profile,
        appData: _appData,
        hasPendingSync: _hasPendingSync,
        localAvatarPath: _localAvatarPath,
        onAvatarChanged: (p) => setState(() => _localAvatarPath = p),
        onSaveData: _saveData,
        onRefreshProfile: _bootstrapOfflineFirst,
        onSignedOut: () => setState(() { _profile = null; }),
      );
    }

    return MaterialApp(
      title: 'Mizan AI',
      debugShowCheckedModeBanner: false,
      theme: MizanTheme.lightTheme(),
      darkTheme: MizanTheme.darkTheme(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    );
  }
}
