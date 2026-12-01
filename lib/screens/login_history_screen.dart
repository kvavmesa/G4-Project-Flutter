import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class LoginHistoryScreen extends StatelessWidget {
  const LoginHistoryScreen({super.key});

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatDate(dynamic rawTs) {
    if (rawTs is Timestamp) {
      final dt = rawTs.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/${dt.year} • $h:$min';
    }
    return '';
  }

  IconData _platformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return Icons.phone_android_rounded;
      case 'ios':
        return Icons.phone_iphone_rounded;
      case 'web':
        return Icons.laptop_mac_rounded;
      default:
        return Icons.devices_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'ប្រវត្តិការចូលគណនី', 'Login History')),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('login_history')
            .orderBy('timestamp', descending: true)
            .limit(30)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0077B6).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF0077B6).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.security_rounded,
                            color: Color(0xFF0077B6),
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _txt(
                                isEn,
                                'ប្រសិនបើអ្នកឃើញម៉ូឌែលទូរសព្ទ ឬម៉ោងចូលគណនីដែលមិនស្គាល់ សូមប្តូរពាក្យសម្ងាត់ និងលេខ PIN ភ្លាមៗ។',
                                'If you notice an unrecognized device or login time, change your login password and PIN immediately.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (docs.isEmpty)
                      Card(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            _txt(
                              isEn,
                              'មិនទាន់មានប្រវត្តិការចូលគណនីនៅឡើយទេ\n(ប្រវត្តិនឹងត្រូវកត់ត្រាស្វ័យប្រវត្តិនៅពេល Login បន្ទាប់)',
                              'No login records yet.\n(Future sign-ins will be recorded automatically)',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ...List.generate(docs.length, (index) {
                        final item = docs[index].data() as Map<String, dynamic>;
                        final action = (item['action'] ?? 'login').toString();
                        final device = (item['deviceModel'] ?? 'Unknown Device')
                            .toString();
                        final os = (item['osVersion'] ?? '').toString();
                        final platform = (item['platform'] ?? '').toString();
                        final dateStr = _formatDate(item['timestamp']);

                        final isLatest = index == 0;
                        final isPwdChange = action == 'password_changed';
                        final isRegister = action == 'register';

                        final badgeColor = isPwdChange
                            ? Colors.orange
                            : (isLatest
                                  ? Colors.green
                                  : const Color(0xFF0077B6));

                        final actionLabel = isPwdChange
                            ? _txt(
                                isEn,
                                'បានប្តូរពាក្យសម្ងាត់',
                                'Password Changed',
                              )
                            : (isRegister
                                  ? _txt(
                                      isEn,
                                      'បង្កើតគណនីថ្មី',
                                      'Account Created',
                                    )
                                  : _txt(isEn, 'ចូលគណនីជោគជ័យ', 'Signed In'));

                        return Card(
                          color: cardColor,
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: isLatest
                                ? BorderSide(
                                    color: Colors.green.withValues(alpha: 0.45),
                                  )
                                : BorderSide.none,
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: badgeColor.withValues(
                                alpha: 0.14,
                              ),
                              child: Icon(
                                isPwdChange
                                    ? Icons.key_rounded
                                    : _platformIcon(platform),
                                color: badgeColor,
                                size: 22,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    device,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                if (isLatest)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      _txt(isEn, 'ចុងក្រោយ', 'Latest'),
                                      style: const TextStyle(
                                        color: Colors.green,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 2),
                                Text(
                                  '$actionLabel${os.isNotEmpty ? '  •  $os' : ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isPwdChange
                                        ? Colors.orange
                                        : Colors.grey,
                                    fontWeight: isPwdChange
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                                if (dateStr.isNotEmpty)
                                  Text(
                                    dateStr,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
