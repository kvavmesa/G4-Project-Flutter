import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class ForgotPasswordButton extends StatelessWidget {
  final String initialPhone;

  const ForgotPasswordButton({super.key, this.initialPhone = ''});

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: () {
          showDialog<void>(
            context: context,
            builder: (_) => _ForgotPasswordDialog(initialPhone: initialPhone),
          );
        },
        child: Text(
          isEn ? 'Forgot Password?' : 'ភ្លេចលេខសម្ងាត់?',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  final String initialPhone;

  const _ForgotPasswordDialog({required this.initialPhone});

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _phoneController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialPhone.trim());
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  Future<void> _submit(bool isEn) async {
    final phone = _phoneController.text.replaceAll(RegExp(r'\s+'), '').trim();
    if (phone.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _txt(
              isEn,
              'សូមបញ្ចូលលេខទូរសព្ទឱ្យបានត្រឹមត្រូវ',
              'Please enter a valid phone number',
            ),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _txt(
            isEn,
            'សំណើកំណត់លេខសម្ងាត់ឡើងវិញសម្រាប់លេខ $phone ត្រូវបានទទួល។ សូមទាក់ទងសេវាបម្រើអតិថិជន 023 999 888។',
            'Reset request received for $phone. Please contact My Bank Support at 023 999 888.',
          ),
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';

    return AlertDialog(
      title: Text(_txt(isEn, 'ភ្លេចលេខសម្ងាត់?', 'Reset Password')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _txt(
              isEn,
              'បញ្ចូលលេខទូរសព្ទគណនីរបស់អ្នក ដើម្បីស្នើសុំកំណត់លេខសម្ងាត់ឡើងវិញ។',
              'Enter your registered phone number to request a password reset.',
            ),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: _txt(isEn, 'លេខទូរសព្ទ (Phone)', 'Phone Number'),
              hintText: '012 345 678',
              prefixIcon: const Icon(Icons.phone_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : () => _submit(isEn),
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_txt(isEn, 'បញ្ជាក់', 'Submit')),
        ),
      ],
    );
  }
}
