import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../services/app_strings.dart';

class PinLockScreen extends StatefulWidget {
  final String fullName;
  final String? subtitle;
  final String correctPin;
  final VoidCallback onUnlocked;
  final bool showCloseButton;
  final bool autoPromptBiometrics;
  final IconData headerIcon;

  const PinLockScreen({
    super.key,
    required this.fullName,
    this.subtitle,
    required this.correctPin,
    required this.onUnlocked,
    this.showCloseButton = false,
    this.autoPromptBiometrics = true,
    this.headerIcon = Icons.lock_outline_rounded,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  String _enteredPin = '';
  String _errorMessage = '';
  bool _canUseBiometrics = false;
  bool _isAuthenticating = false;

  @override
  void initState() {
    super.initState();
    _initBiometrics();
  }

  Future<void> _initBiometrics() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      final available = await _localAuth.getAvailableBiometrics();

      final ready = isSupported && (canCheck || available.isNotEmpty);
      if (!mounted) return;

      setState(() => _canUseBiometrics = ready);
      if (ready && widget.autoPromptBiometrics) {
        await Future.delayed(const Duration(milliseconds: 350));
        if (mounted) {
          await _authenticateWithBiometrics();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _canUseBiometrics = false);
      }
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    if (_isAuthenticating || !_canUseBiometrics) return;
    setState(() {
      _isAuthenticating = true;
      _errorMessage = '';
    });

    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: AppStrings.t('bio_reason'),
      );
      if (!mounted) return;
      if (didAuthenticate) {
        widget.onUnlocked();
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = AppStrings.t('bio_error');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  void _onNumberTap(String digit) {
    if (_enteredPin.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = '';
      _enteredPin += digit;
    });

    if (_enteredPin.length == 4) {
      if (_enteredPin == widget.correctPin) {
        HapticFeedback.mediumImpact();
        widget.onUnlocked();
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _errorMessage = AppStrings.t('pin_wrong');
        });
        Future.delayed(const Duration(milliseconds: 450), () {
          if (mounted) {
            setState(() => _enteredPin = '');
          }
        });
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    setState(() {
      _errorMessage = '';
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Widget _buildKeyButton(String number) {
    return InkWell(
      onTap: () => _onNumberTap(number),
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 74,
        height: 74,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Text(
          number,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback? onTap,
    String? tooltip,
  }) {
    final disabled = onTap == null;
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 74,
          height: 74,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: disabled
                ? Colors.transparent
                : Colors.white.withValues(alpha: 0.12),
          ),
          child: Icon(
            icon,
            color: disabled
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white,
            size: 28,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF001F3F), Color(0xFF004E89), Color(0xFF0088CC)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              if (widget.showCloseButton)
                Positioned(
                  top: 8,
                  left: 8,
                  child: IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
              Column(
                children: [
                  const Spacer(),
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.headerIcon,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      widget.fullName.isNotEmpty ? widget.fullName : 'My Bank',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (widget.subtitle != null &&
                      widget.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        widget.subtitle!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    AppStrings.tr(
                      context,
                      _canUseBiometrics ? 'pin_prompt_bio' : 'pin_prompt_only',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _enteredPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? Colors.white : Colors.transparent,
                      border: Border.all(
                        color: _errorMessage.isNotEmpty
                            ? Colors.redAccent
                            : Colors.white,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 22,
                child: _errorMessage.isNotEmpty
                    ? Text(
                        _errorMessage,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 280,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildKeyButton('1'),
                        _buildKeyButton('2'),
                        _buildKeyButton('3'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildKeyButton('4'),
                        _buildKeyButton('5'),
                        _buildKeyButton('6'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildKeyButton('7'),
                        _buildKeyButton('8'),
                        _buildKeyButton('9'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildActionButton(
                          icon: Icons.fingerprint_rounded,
                          tooltip: AppStrings.tr(context, 'bio_tooltip'),
                          onTap: _canUseBiometrics
                              ? _authenticateWithBiometrics
                              : null,
                        ),
                        _buildKeyButton('0'),
                        _buildActionButton(
                          icon: Icons.backspace_outlined,
                          tooltip: AppStrings.tr(context, 'delete_tooltip'),
                          onTap: _onBackspace,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_canUseBiometrics) ...[
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: _authenticateWithBiometrics,
                  icon: const Icon(
                    Icons.fingerprint_rounded,
                    color: Colors.white,
                  ),
                  label: Text(
                    AppStrings.tr(context, 'use_bio_btn'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const Spacer(),
            ],
          ),
            ],
          ),
        ),
      ),
    );
  }
}
