import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';

class LanguageSettingTile extends StatelessWidget {
  const LanguageSettingTile({super.key});

  Future<void> _selectLanguage(
    BuildContext context,
    BuildContext sheetContext,
    String langCode,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    AppSettings.setLanguage(langCode);
    Navigator.pop(sheetContext);

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'language': langCode,
        });
      } catch (_) {}
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(AppStrings.t('lang_switched')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openLanguagePicker(BuildContext context) {
    final currentLang = AppLanguageScope.of(context);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.tr(sheetContext, 'select_language'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF005B96),
                    child: Text(
                      'ខ្មែរ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: const Text(
                    'ភាសាខ្មែរ',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Khmer'),
                  trailing: currentLang == 'km'
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                  onTap: () => _selectLanguage(context, sheetContext, 'km'),
                ),
                const SizedBox(height: 6),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF0077B6),
                    child: Text(
                      'EN',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: const Text(
                    'English',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('អង់គ្លេស'),
                  trailing: currentLang == 'en'
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                  onTap: () => _selectLanguage(context, sheetContext, 'en'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = AppLanguageScope.of(context);
    return ListTile(
      leading: const Icon(Icons.translate_rounded, color: Color(0xFF0077B6)),
      title: Text(AppStrings.tr(context, 'language')),
      subtitle: Text(currentLang == 'en' ? 'English' : 'ភាសាខ្មែរ'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => _openLanguagePicker(context),
    );
  }
}
