import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../services/auth_service.dart';
import '../widgets/forgot_password_button.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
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

  Future<void> _login() async {
    final isEn = AppSettings.isEnglish;
    final phone = _phoneController.text.replaceAll(RegExp(r'\s+'), '').trim();
    final password = _passwordController.text;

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
          'សូមបញ្ចូលពាក្យសម្ងាត់យ៉ាងតិច 6 តួអក្សរ',
          'Please enter a password with at least 6 characters',
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await AuthService().login(phone, password);
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'user-not-found':
        case 'invalid-credential':
        case 'wrong-password':
          msg = _txt(
            isEn,
            'លេខទូរសព្ទ ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ',
            'Incorrect phone number or password',
          );
          break;
        case 'too-many-requests':
          msg = _txt(
            isEn,
            'ព្យាយាមចូលច្រើនដងពេក សូមរង់ចាំបន្តិចសិន',
            'Too many attempts, please try again later',
          );
          break;
        default:
          msg = e.message ?? _txt(isEn, 'ការចូលគណនីបរាជ័យ', 'Login failed');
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
    _phoneController.dispose();
    _passwordController.dispose();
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
              // ប៊ូតុងប្តូរភាសា ខ្មែរ / EN នៅជ្រុងខាងលើស្តាំ
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: InkWell(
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
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        children: [
                          // ឡូហ្គោធនាគារ My Bank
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
                              Icons.account_balance_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'My Bank',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _txt(
                              isEn,
                              'ធនាគារឌីជីថលសុវត្ថិភាព និងទាន់សម័យ',
                              'Smart & Secure Digital Banking',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 26),

                          // ផ្ទាំងបំពេញព័ត៌មានចូលគណនី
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
                                  _txt(isEn, 'ចូលគណនី', 'Sign In'),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _txt(
                                    isEn,
                                    'សូមបញ្ចូលលេខទូរសព្ទ និងពាក្យសម្ងាត់របស់អ្នក',
                                    'Enter your phone number and password to continue',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // ប្រអប់លេខទូរសព្ទ
                                TextField(
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => setState(() {}),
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
                                const SizedBox(height: 16),

                                // ប្រអប់ពាក្យសម្ងាត់
                                TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!_isLoading) _login();
                                  },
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
                                const SizedBox(height: 4),

                                // ប៊ូតុងភ្លេចលេខសម្ងាត់
                                ForgotPasswordButton(
                                  initialPhone: _phoneController.text,
                                ),
                                const SizedBox(height: 12),

                                // ប៊ូតុងចូលគណនីពណ៌ Gradient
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
                                      onTap: _isLoading ? null : _login,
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
                                                  'ចូលគណនី',
                                                  'Sign In',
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
                                const SizedBox(height: 16),

                                // ភ្ជាប់ទៅទំព័រចុះឈ្មោះបង្កើតគណនីថ្មី
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _txt(
                                        isEn,
                                        'មិនទាន់មានគណនីមែនទេ?',
                                        "Don't have an account?",
                                      ),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const RegisterScreen(),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        _txt(isEn, 'បង្កើតគណនីថ្មី', 'Sign Up'),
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
