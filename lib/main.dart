import 'dart:async';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/background_picker_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/splash_screen.dart';
import 'services/app_settings.dart';
import 'services/app_strings.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const BankApp());
}

class BankApp extends StatelessWidget {
  const BankApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppSettings.themeMode,
      builder: (context, mode, _) {
        return ValueListenableBuilder<AppBackgroundState>(
          valueListenable: AppSettings.background,
          builder: (context, bg, _) {
            return ValueListenableBuilder<String>(
              valueListenable: AppSettings.language,
              builder: (context, lang, _) {
                final hasBg = bg.hasBackground;

                return MaterialApp(
                  title: 'My Bank App',
                  debugShowCheckedModeBanner: false,
                  themeMode: mode,
                  theme: ThemeData(
                    useMaterial3: true,
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: const Color(0xFF005B96),
                      primary: const Color(0xFF005B96),
                      brightness: Brightness.light,
                    ),
                    scaffoldBackgroundColor: hasBg
                        ? Colors.transparent
                        : const Color(0xFFF4F7FB),
                    appBarTheme: AppBarTheme(
                      backgroundColor: hasBg
                          ? Colors.white.withValues(alpha: 0.88)
                          : Colors.white,
                      foregroundColor: const Color(0xFF0F2942),
                      elevation: 0,
                      scrolledUnderElevation: 1,
                      centerTitle: false,
                    ),
                    cardTheme: CardThemeData(
                      color: hasBg
                          ? Colors.white.withValues(alpha: 0.90)
                          : Colors.white,
                    ),
                  ),
                  darkTheme: ThemeData(
                    useMaterial3: true,
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: const Color(0xFF0088CC),
                      primary: const Color(0xFF38BDF8),
                      brightness: Brightness.dark,
                      surface: const Color(0xFF152033),
                    ),
                    scaffoldBackgroundColor: hasBg
                        ? Colors.transparent
                        : const Color(0xFF0B1320),
                    appBarTheme: AppBarTheme(
                      backgroundColor: hasBg
                          ? const Color(0xFF152033).withValues(alpha: 0.88)
                          : const Color(0xFF152033),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      scrolledUnderElevation: 1,
                      centerTitle: false,
                    ),
                    cardTheme: CardThemeData(
                      color: hasBg
                          ? const Color(0xFF152033).withValues(alpha: 0.88)
                          : const Color(0xFF152033),
                    ),
                  ),
                  builder: (context, child) {
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    return AppLanguageScope(
                      lang: lang,
                      child: _PrivacyShieldWrapper(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (hasBg)
                              AppBackgroundLayer(
                                bgType: bg.bgType,
                                bgPresetId: bg.bgPresetId,
                                bgCustomBase64: bg.bgCustomBase64,
                                isDark: isDark,
                                isGlobal: true,
                              ),
                            if (child != null) child,
                          ],
                        ),
                      ),
                    );
                  },
                  home: const SplashScreen(nextScreen: _AuthWrapper()),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// បាំងអេក្រង់ការពារភាពឯកជនដោយស្វ័យប្រវត្តិពេលប្តូរ App (Recent Apps)
class _PrivacyShieldWrapper extends StatefulWidget {
  final Widget child;

  const _PrivacyShieldWrapper({required this.child});

  @override
  State<_PrivacyShieldWrapper> createState() => _PrivacyShieldWrapperState();
}

class _PrivacyShieldWrapperState extends State<_PrivacyShieldWrapper>
    with WidgetsBindingObserver {
  bool _isObscured = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final shouldHide =
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused;
    if (_isObscured != shouldHide && mounted) {
      setState(() => _isObscured = shouldHide);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_isObscured)
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF001F3F).withValues(alpha: 0.92),
                        const Color(0xFF004E89).withValues(alpha: 0.92),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.shield_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'My Bank',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isEn
                                ? 'Privacy Shield Active'
                                : 'បានបាំងអេក្រង់ការពារភាពឯកជន',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AuthWrapper extends StatefulWidget {
  const _AuthWrapper();

  @override
  State<_AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<_AuthWrapper> {
  StreamSubscription<User?>? _authSub;
  User? _currentUser;
  bool _checkingAuth = true;

  @override
  void initState() {
    super.initState();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        AppSettings.setDarkMode(false);
        AppSettings.resetBackground();
      }
      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _checkingAuth = false;
      });
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingAuth) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_currentUser != null) {
      final uid = _currentUser!.uid;
      return _AppLockGate(key: ValueKey(uid), uid: uid);
    }
    return const LoginScreen();
  }
}

class _AppLockGate extends StatefulWidget {
  final String uid;

  const _AppLockGate({super.key, required this.uid});

  @override
  State<_AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<_AppLockGate>
    with WidgetsBindingObserver {
  StreamSubscription<dynamic>? _userSub;
  bool _initialized = false;
  bool _isLocked = false;
  bool _appLockEnabled = false;
  bool _wasPaused = false;
  String _savedPin = '';
  String _fullName = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppSettings.forceLock.addListener(_onForceLock);

    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .snapshots()
        .listen((doc) {
          if (!mounted) return;
          final data = doc.data() ?? {};
          final isDark = data['darkMode'] == true;
          final lockEnabled = data['appLockEnabled'] == true;
          final pin = (data['pin'] ?? '').toString();
          final name = (data['fullName'] ?? '').toString();
          final bgType = (data['bgType'] ?? 'none').toString();
          final bgPresetId = (data['bgPresetId'] ?? '').toString();
          final bgCustomBase64 = (data['bgCustomBase64'] ?? '').toString();
          final lang = (data['language'] ?? 'km').toString();

          AppSettings.setDarkMode(isDark);
          AppSettings.setLanguage(lang);
          AppSettings.setBackground(
            bgType: bgType,
            bgPresetId: bgPresetId,
            bgCustomBase64: bgCustomBase64,
          );

          setState(() {
            _appLockEnabled = lockEnabled;
            _savedPin = pin;
            _fullName = name;
            if (!_initialized) {
              _initialized = true;
              if (lockEnabled && pin.length == 4) {
                _isLocked = true;
              }
            }
          });
        });
  }

  void _onForceLock() {
    if (!AppSettings.forceLock.value) return;
    AppSettings.forceLock.value = false;
    if (mounted && _savedPin.length == 4) {
      setState(() => _isLocked = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasPaused = true;
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      if (_appLockEnabled && _savedPin.length == 4 && mounted) {
        setState(() => _isLocked = true);
      }
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    AppSettings.forceLock.removeListener(_onForceLock);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_isLocked) {
      return PinLockScreen(
        fullName: _fullName,
        correctPin: _savedPin,
        onUnlocked: () {
          if (mounted) setState(() => _isLocked = false);
        },
      );
    }

    return const HomeScreen();
  }
}
