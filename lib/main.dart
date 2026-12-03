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
import 'widgets/mizan_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: EnvConfig.supabaseUrl, anonKey: EnvConfig.supabaseAnonKey);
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
  bool _loading = true;
  bool _locked = false;
  bool _hasPendingSync = false;
  Map<String, dynamic> _globalSettings = {};
  List<Map<String, dynamic>> _adminNotifications = [];
  Map<String, dynamic>? _profile;
  Map<String, dynamic> _appData = MizanState.createDefault();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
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
      MizanBackend.flushOfflineQueue().then((ok) async {
        final pending = await MizanBackend.hasPendingOfflineSync();
        if (mounted) setState(() => _hasPendingSync = pending);
      });
    }
  }

  Future<void> _bootstrap() async {
    setState(() => _loading = true);
    final settings = await MizanBackend.fetchGlobalSettings();
    final notifs = await MizanBackend.fetchAdminNotifications();
    final profile = await MizanBackend.fetchProfile();
    final data = await MizanBackend.loadAppData();
    final pending = await MizanBackend.hasPendingOfflineSync();
    final lockOn = data['settings']?['appLockEnabled'] == true && MizanBackend.currentUser != null;
    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted) {
      setState(() {
        _globalSettings = settings;
        _adminNotifications = notifs;
        _profile = profile;
        _appData = data;
        _hasPendingSync = pending;
        _locked = lockOn;
        _loading = false;
      });
    }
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
    final isDark = (s['theme'] ?? 'dark') == 'dark';
    final isAr = (s['lang'] ?? 'ar') == 'ar';
    final loggedIn = MizanBackend.currentUser != null;
    final isAdmin = _profile?['role'] == 'admin';
    final inMaintenance = _globalSettings['maintenance_mode'] == true && !isAdmin;
    final forceUpdate = MizanState.needsForceUpdate(_globalSettings, EnvConfig.appVersion) && !isAdmin;
    final suspended = _profile?['account_status'] == 'banned' || _profile?['account_status'] == 'suspended';
    final needsConsent = loggedIn && (_profile?['accepted_terms_at'] == null);
    final needsOnboarding = loggedIn && !needsConsent && s['onboardingCompleted'] != true;

    Widget home;
    if (_loading) {
      home = const Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MizanLogo(height: 36, isDark: true, isAr: true),
              SizedBox(height: 14),
              Text('فلوسك أوضح، قراراتك أهدى.', style: TextStyle(fontSize: 13, color: MizanColors.mutedDark)),
              SizedBox(height: 6),
              Text('توازن واضح', style: TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    } else if (inMaintenance) {
      final msg = (_globalSettings['maintenance_message'] ?? 'بنرتّب لك تجربة أفضل.\nالتطبيق في صيانة مؤقتة.').toString();
      home = Scaffold(backgroundColor: MizanColors.charcoal, body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)))));
    } else if (forceUpdate) {
      home = const Scaffold(backgroundColor: MizanColors.charcoal, body: Center(child: Padding(padding: EdgeInsets.all(24), child: Text('تحديث مهم متاح الآن!\nيرجى تحميل أحدث إصدار من ميزان AI للمتابعة.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)))));
    } else if (!loggedIn) {
      home = LoginScreen(onSuccess: _bootstrap, allowSignups: _globalSettings['allow_new_signups'] != false);
    } else if (suspended) {
      home = const Scaffold(backgroundColor: MizanColors.charcoal, body: Center(child: Padding(padding: EdgeInsets.all(24), child: Text('حسابك موقوف مؤقتاً.\nتواصل مع الدعم.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)))));
    } else if (needsConsent) {
      home = ConsentGateScreen(onAccepted: _bootstrap);
    } else if (needsOnboarding) {
      home = OnboardingScreen(data: _appData, onComplete: _saveData);
    } else if (_locked) {
      home = LockScreen(
        userName: (_profile?['full_name'] ?? 'عمر').toString().split(' ').first,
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
        onSaveData: _saveData,
        onRefreshProfile: _bootstrap,
        onSignedOut: () => setState(() {}),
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
