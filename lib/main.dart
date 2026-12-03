import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/env.dart';
import 'core/models/mizan_state.dart';
import 'core/services/admob_service.dart';
import 'core/services/mizan_backend.dart';
import 'core/theme/mizan_theme.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'widgets/mizan_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      anonKey: EnvConfig.supabaseAnonKey,
    );
  } catch (_) {}
  runApp(const MizanApp());
  Future.delayed(const Duration(seconds: 2), () {
    AdMobService.initialize();
  });
}

class MizanApp extends StatefulWidget {
  const MizanApp({super.key});

  @override
  State<MizanApp> createState() => _MizanAppState();
}

class _MizanAppState extends State<MizanApp> {
  bool _loading = true;
  bool _locked = false;
  Map<String, dynamic> _globalSettings = {};
  Map<String, dynamic>? _profile;
  Map<String, dynamic> _appData = MizanState.createDefault();

  @override
  void initState() {
    super.initState();
    _bootstrap();
    try {
      MizanBackend.watchGlobalSettings().listen((rows) {
        if (rows.isNotEmpty && mounted) {
          setState(() => _globalSettings = rows.first);
        }
      });
    } catch (_) {}
  }

  Future<void> _bootstrap() async {
    setState(() => _loading = true);
    final settings = await MizanBackend.fetchGlobalSettings();
    final profile = await MizanBackend.fetchProfile();
    final data = await MizanBackend.loadAppData();
    final lockOn = data['settings']?['appLockEnabled'] == true && MizanBackend.currentUser != null;
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {
        _globalSettings = settings;
        _profile = profile;
        _appData = data;
        _locked = lockOn;
        _loading = false;
      });
    }
  }

  Future<void> _saveData(Map<String, dynamic> next) async {
    setState(() => _appData = next);
    await MizanBackend.saveAppData(next);
  }

  @override
  Widget build(BuildContext context) {
    final s = Map<String, dynamic>.from(_appData['settings'] ?? {});
    final isDark = (s['theme'] ?? 'dark') == 'dark';
    final isAr = (s['lang'] ?? 'ar') == 'ar';
    final loggedIn = MizanBackend.currentUser != null;
    final inMaintenance = _globalSettings['maintenance_mode'] == true && (_profile?['role'] != 'admin');
    final suspended = _profile?['account_status'] == 'banned' || _profile?['account_status'] == 'suspended';

    Widget home;
    if (_loading) {
      home = Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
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
      home = const Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('بنرتّب لك تجربة أفضل.\nالتطبيق في صيانة مؤقتة.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          ),
        ),
      );
    } else if (!loggedIn) {
      home = LoginScreen(onSuccess: _bootstrap);
    } else if (suspended) {
      home = const Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('حسابك موقوف مؤقتاً.\nتواصل مع الدعم.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          ),
        ),
      );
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
        profile: _profile,
        appData: _appData,
        onSaveData: _saveData,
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
