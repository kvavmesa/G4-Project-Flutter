import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class BankCardTheme {
  final String id;
  final String name;
  final String network;
  final String tierLabel;
  final List<Color> colors;
  final Color accentColor;

  const BankCardTheme({
    required this.id,
    required this.name,
    required this.network,
    required this.tierLabel,
    required this.colors,
    required this.accentColor,
  });
}

class BankCardThemes {
  static const List<BankCardTheme> themes = [
    BankCardTheme(
      id: 'visa',
      name: 'VISA Card',
      network: 'VISA',
      tierLabel: 'MY BANK VISA',
      colors: [Color(0xFF0A1F44), Color(0xFF1A3C8B), Color(0xFF1D6CE0)],
      accentColor: Color(0xFF1A3C8B),
    ),
    BankCardTheme(
      id: 'mastercard',
      name: 'Mastercard',
      network: 'MASTERCARD',
      tierLabel: 'MY BANK MASTERCARD',
      colors: [Color(0xFF0F172A), Color(0xFF1F2937), Color(0xFF374151)],
      accentColor: Color(0xFF1F2937),
    ),
  ];

  static BankCardTheme findById(String id) {
    if (id == 'mastercard') return themes[1];
    return themes[0];
  }
}

class CardNetworkLogo extends StatelessWidget {
  final String network;
  final double scale;

  const CardNetworkLogo({super.key, required this.network, this.scale = 1.0});

  @override
  Widget build(BuildContext context) {
    if (network == 'MASTERCARD') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 34 * scale,
            height: 21 * scale,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  child: Container(
                    width: 21 * scale,
                    height: 21 * scale,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFEB001B),
                    ),
                  ),
                ),
                Positioned(
                  left: 13 * scale,
                  child: Container(
                    width: 21 * scale,
                    height: 21 * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFF79E1B).withValues(alpha: 0.90),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 2 * scale),
          Text(
            'mastercard',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 8.5 * scale,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      );
    }

    return Text(
      'VISA',
      style: TextStyle(
        color: Colors.white,
        fontSize: 20 * scale,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        letterSpacing: 1.5,
      ),
    );
  }
}

Future<void> showCardThemePicker(
  BuildContext context, {
  required String currentThemeId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final activeTheme = BankCardThemes.findById(currentThemeId);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.tr(sheetContext, 'choose_card_title'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.tr(sheetContext, 'choose_card_subtitle'),
                style: const TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              Row(
                children: BankCardThemes.themes.map((theme) {
                  final isSelected = theme.id == activeTheme.id;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: theme.id == 'visa' ? 6 : 0,
                        left: theme.id == 'mastercard' ? 6 : 0,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          final uid = FirebaseAuth.instance.currentUser?.uid;
                          if (uid == null) return;
                          Navigator.pop(sheetContext);
                          try {
                            await FirebaseFirestore.instance
                                .collection('users')
                                .doc(uid)
                                .update({'cardThemeId': theme.id});
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${AppStrings.t('card_switched')} ${theme.name}!',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${AppStrings.t('error_prefix')} $e',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                        child: Container(
                          height: 122,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: theme.colors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: isSelected
                                ? Border.all(
                                    color: Colors.amberAccent,
                                    width: 2.8,
                                  )
                                : null,
                            boxShadow: [
                              BoxShadow(
                                color: theme.accentColor.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    theme.network,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  if (isSelected)
                                    const Icon(
                                      Icons.check_circle,
                                      color: Colors.amberAccent,
                                      size: 20,
                                    ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    theme.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  CardNetworkLogo(
                                    network: theme.network,
                                    scale: 0.85,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      );
    },
  );
}
