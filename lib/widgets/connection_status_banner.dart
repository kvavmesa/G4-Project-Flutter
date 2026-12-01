import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class ConnectionStatusBanner extends StatefulWidget {
  const ConnectionStatusBanner({super.key});

  static final ValueNotifier<bool> isOffline = ValueNotifier(false);
  static bool _isChecking = false;

  static Future<bool> checkNow() async {
    if (kIsWeb) {
      isOffline.value = false;
      return true;
    }
    if (_isChecking) return !isOffline.value;
    _isChecking = true;
    try {
      final result = await InternetAddress.lookup(
        'dns.google',
      ).timeout(const Duration(seconds: 3));
      final online = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
      isOffline.value = !online;
      return online;
    } catch (_) {
      isOffline.value = true;
      return false;
    } finally {
      _isChecking = false;
    }
  }

  @override
  State<ConnectionStatusBanner> createState() => _ConnectionStatusBannerState();
}

class _ConnectionStatusBannerState extends State<ConnectionStatusBanner>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _wasOffline = false;
  bool _showBackOnline = false;
  Timer? _backOnlineTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConnectionStatusBanner.isOffline.addListener(_onStatusChanged);
    ConnectionStatusBanner.checkNow();
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => ConnectionStatusBanner.checkNow(),
    );
  }

  void _onStatusChanged() {
    final offline = ConnectionStatusBanner.isOffline.value;
    if (!offline && _wasOffline && mounted) {
      setState(() => _showBackOnline = true);
      _backOnlineTimer?.cancel();
      _backOnlineTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _showBackOnline = false);
      });
    }
    _wasOffline = offline;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ConnectionStatusBanner.checkNow();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _backOnlineTimer?.cancel();
    ConnectionStatusBanner.isOffline.removeListener(_onStatusChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';

    return ValueListenableBuilder<bool>(
      valueListenable: ConnectionStatusBanner.isOffline,
      builder: (context, offline, _) {
        if (!offline && !_showBackOnline) {
          return const SizedBox.shrink();
        }

        final bgColor = offline ? Colors.red.shade700 : Colors.green.shade600;
        final icon = offline ? Icons.wifi_off_rounded : Icons.wifi_rounded;
        final text = offline
            ? (isEn
                  ? 'No internet connection. Please check your network.'
                  : 'គ្មានសេវាអ៊ីនធឺណិតទេ សូមពិនិត្យការភ្ជាប់របស់អ្នក។')
            : (isEn ? 'Back online!' : 'បានភ្ជាប់អ៊ីនធឺណិតឡើងវិញហើយ!');

        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: double.infinity,
          color: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (offline)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => ConnectionStatusBanner.checkNow(),
                  child: Text(
                    isEn ? 'Retry' : 'សាកម្តងទៀត',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      decoration: TextDecoration.underline,
                      decorationColor: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
