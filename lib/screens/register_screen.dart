import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../services/auth_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _referralController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  InputDecoration _inputStyle({
    required String label,
    required IconData icon,
    required bool isDark,
    String? hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      prefixIcon: Icon(icon, color: const Color(0xFF0077B6)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0077B6), width: 1.8),
      ),
    );
  }

  Future<void> _register() async {
    final isEn = AppSettings.isEnglish;
    final fullName = _nameController.text.trim();
    final phone = _phoneController.text.replaceAll(RegExp(r'\s+'), '').trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final refCode = _referralController.text.trim().toUpperCase();

    if (fullName.length < 2) {
      _showError(
        _txt(isEn, 'សូមបញ្ចូលឈ្មោះពេញរបស់អ្នក', 'Please enter your full name'),
      );
      return;
    }
    if (phone.length < 8) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូលលេខទូរសព្ទឱ្យបានត្រឹមត្រូវ',
          'Please enter a valid phone number',
        ),
      );
      return;
    }
    if (password.length < 6) {
      _showError(
        _txt(
          isEn,
          'ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច 6 តួអក្សរ',
          'Password must be at least 6 characters',
        ),
      );
      return;
    }
    if (password != confirmPassword) {
      _showError(
        _txt(
          isEn,
          'ពាក្យសម្ងាត់ និងការបញ្ជាក់មិនដូចគ្នាទេ',
          'Passwords do not match',
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final referralApplied = await AuthService().register(
        fullName: fullName,
        phone: phone,
        password: password,
        pin: '',
        referralCode: refCode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            referralApplied
                ? _txt(
                    isEn,
                    'បង្កើតគណនីជោគជ័យ! ទទួលបានរង្វាន់កូដណែនាំ +\$5.00 & 200 pts!',
                    'Account created! Referral bonus +\$5.00 & 200 pts credited!',
                  )
                : _txt(
                    isEn,
                    'បង្កើតគណនីបានជោគជ័យ!',
                    'Account created successfully!',
                  ),
          ),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'email-already-in-use':
          msg = _txt(
            isEn,
            'លេខទូរសព្ទនេះត្រូវបានចុះឈ្មោះរួចហើយ',
            'This phone number is already registered',
          );
          break;
        case 'weak-password':
          msg = _txt(
            isEn,
            'ពាក្យសម្ងាត់ខ្សោយពេក សូមប្រើពាក្យសម្ងាត់ខ្លាំងជាងនេះ',
            'Password is too weak',
          );
          break;
        default:
          msg =
              e.message ??
              _txt(isEn, 'ការបង្កើតគណនីបរាជ័យ', 'Registration failed');
      }
      _showError(msg);
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF152033) : Colors.white;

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        AppSettings.setLanguage(isEn ? 'km' : 'en');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.translate_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isEn ? 'EN' : 'ខ្មែរ',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        children: [
                          Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.person_add_alt_1_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _txt(isEn, 'បង្កើតគណនី My Bank', 'Join My Bank'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _txt(
                              isEn,
                              'ចុះឈ្មោះងាយស្រួល ដើម្បីប្រើសេវាធនាគារឌីជីថល',
                              'Create your account in seconds',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 20),

                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _txt(isEn, 'ព័ត៌មានចុះឈ្មោះ', 'Sign Up'),
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                TextField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: _inputStyle(
                                    label: _txt(
                                      isEn,
                                      'ឈ្មោះពេញ (Full Name)',
                                      'Full Name',
                                    ),
                                    icon: Icons.person_outline,
                                    isDark: isDark,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                TextField(
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: _inputStyle(
                                    label: _txt(
                                      isEn,
                                      'លេខទូរសព្ទ (Phone Number)',
                                      'Phone Number',
                                    ),
                                    hintText: '012 345 678',
                                    icon: Icons.phone_outlined,
                                    isDark: isDark,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  decoration: _inputStyle(
                                    label: _txt(
                                      isEn,
                                      'ពាក្យសម្ងាត់ (Password)',
                                      'Password',
                                    ),
                                    icon: Icons.lock_outline,
                                    isDark: isDark,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off
                                            : Icons.visibility,
                                        color: Colors.grey,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),

                                TextField(
                                  controller: _confirmPasswordController,
                                  obscureText: _obscureConfirm,
                                  textInputAction: TextInputAction.next,
                                  decoration: _inputStyle(
                                    label: _txt(
                                      isEn,
                                      'បញ្ជាក់ពាក្យសម្ងាត់ម្តងទៀត',
                                      'Confirm Password',
                                    ),
                                    icon: Icons.check_circle_outline,
                                    isDark: isDark,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscureConfirm
                                            ? Icons.visibility_off
                                            : Icons.visibility,
                                        color: Colors.grey,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _obscureConfirm =
                                              !_obscureConfirm,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // ប្រអប់កូដណែនាំមិត្តភក្តិ (មិនចាំបាច់បំពេញក៏បាន)
                                TextField(
                                  controller: _referralController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!_isLoading) _register();
                                  },
                                  decoration: _inputStyle(
                                    label: _txt(
                                      isEn,
                                      'កូដណែនាំមិត្តភក្តិ (មិនចាំបាច់)',
                                      'Referral Code (Optional)',
                                    ),
                                    hintText: _txt(
                                      isEn,
                                      'ឧ. MYBANK882 (ទទួល +\$5 & 200 pts)',
                                      'e.g. MYBANK882 (Get +\$5 & 200 pts)',
                                    ),
                                    icon: Icons.card_giftcard_rounded,
                                    isDark: isDark,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                Container(
                                  height: 52,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF005B96),
                                        Color(0xFF0088CC),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFF005B96,
                                        ).withValues(alpha: 0.35),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: _isLoading ? null : _register,
                                      child: Center(
                                        child: _isLoading
                                            ? const SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2.5,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : Text(
                                                _txt(
                                                  isEn,
                                                  'បង្កើតគណនីថ្មី',
                                                  'Create Account',
                                                ),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),

                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _txt(
                                        isEn,
                                        'មានគណនីរួចហើយមែនទេ?',
                                        'Already have an account?',
                                      ),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: Text(
                                        _txt(isEn, 'ចូលគណនី', 'Sign In'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
