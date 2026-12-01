import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_strings.dart';
import '../services/auth_service.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  bool _ensuringCode = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  Future<void> _ensureReferralCode(String uid) async {
    if (_ensuringCode) return;
    _ensuringCode = true;
    try {
      final code = AuthService().generateReferralCode();
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'referralCode': code,
      }, SetOptions(merge: true));
    } catch (_) {
      _ensuringCode = false;
    }
  }

  String _formatDate(dynamic rawTs) {
    if (rawTs is Timestamp) {
      final dt = rawTs.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      return '$d/$m/${dt.year}';
    }
    return '';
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
        title: Text(
          _txt(isEn, 'ណែនាំមិត្តភក្តិទទួលរង្វាន់', 'Invite & Earn Rewards'),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, userSnap) {
          if (!userSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = (userSnap.data?.data() as Map<String, dynamic>?) ?? {};
          final referralCode = (data['referralCode'] ?? '').toString();
          final referralCount = ((data['referralCount'] ?? 0) as num).toInt();
          final bonusEarned = ((data['referralBonusEarned'] ?? 0) as num)
              .toDouble();

          if (referralCode.isEmpty && !_ensuringCode) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _ensureReferralCode(uid);
            });
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // កាតប្រូម៉ូសិនណែនាំមិត្តភក្តិ
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFF2563EB)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF4F46E5,
                            ).withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.card_giftcard_rounded,
                              color: Colors.amberAccent,
                              size: 36,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _txt(
                              isEn,
                              'ទទួលបាន \$5.00 + 200 ពិន្ទុ ទាំងសងខាង!',
                              'Get \$5.00 + 200 Points Each!',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _txt(
                              isEn,
                              'ចែករំលែកកូដរបស់អ្នកទៅមិត្តភក្តិ — ពេលពួកគេបង្កើតគណនី My Bank ថ្មី អ្នកទាំងពីរនឹងទទួលបានរង្វាន់ភ្លាមៗ!',
                              'Share your code with friends — when they sign up for My Bank, you both receive instant rewards!',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // ប្រអប់កូដណែនាំផ្ទាល់ខ្លួន
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _txt(
                                          isEn,
                                          'កូដអញ្ជើញរបស់អ្នក',
                                          'YOUR REFERRAL CODE',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          referralCode.isNotEmpty
                                              ? referralCode
                                              : '...',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF4F46E5),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: referralCode.isEmpty
                                      ? null
                                      : () {
                                          Clipboard.setData(
                                            ClipboardData(text: referralCode),
                                          );
                                          HapticFeedback.lightImpact();
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                _txt(
                                                  isEn,
                                                  'បានចម្លងកូដ $referralCode រួចរាល់!',
                                                  'Copied code $referralCode!',
                                                ),
                                              ),
                                              backgroundColor: Colors.green,
                                            ),
                                          );
                                        },
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    _txt(isEn, 'ចម្លង', 'Copy'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.amberAccent,
                                foregroundColor: const Color(0xFF1E1B4B),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: referralCode.isEmpty
                                  ? null
                                  : () {
                                      final msg = _txt(
                                        isEn,
                                        'ចុះឈ្មោះប្រើ My Bank ជាមួយកូដណែនាំរបស់ខ្ញុំ "$referralCode" ដើម្បីទទួលបានប្រាក់រង្វាន់ \$5.00 + 200 ពិន្ទុភ្លាមៗ!',
                                        'Join My Bank using my referral code "$referralCode" to get \$5.00 USD + 200 Rewards points instantly!',
                                      );
                                      SharePlus.instance.share(
                                        ShareParams(text: msg),
                                      );
                                    },
                              icon: const Icon(Icons.share_rounded),
                              label: Text(
                                _txt(
                                  isEn,
                                  'ចែករំលែកកូដទៅមិត្តភក្តិ',
                                  'Share Invite Code',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ស្ថិតិអ្នកដែលបានអញ្ជើញ និងរង្វាន់សរុប
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _txt(
                                      isEn,
                                      'មិត្តភក្តិបានចូលរួម',
                                      'Friends Invited',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$referralCount ${_txt(isEn, 'នាក់', '')}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF4F46E5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Card(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _txt(
                                      isEn,
                                      'រង្វាន់ទទួលបានសរុប',
                                      'Total Earned',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '\$${bonusEarned.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // បញ្ជីមិត្តភក្តិដែលបានចុះឈ្មោះតាមកូដរបស់អ្នក
                    Text(
                      _txt(
                        isEn,
                        'មិត្តភក្តិដែលបានប្រើកូដរបស់អ្នក',
                        'Invited Friends',
                      ),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('users')
                          .where('referredByUid', isEqualTo: uid)
                          .snapshots(),
                      builder: (context, refSnap) {
                        if (!refSnap.hasData) {
                          return const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final friends = refSnap.data!.docs;
                        if (friends.isEmpty) {
                          return Card(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _txt(
                                  isEn,
                                  'មិនទាន់មានមិត្តភក្តិចុះឈ្មោះតាមកូដរបស់អ្នកទេ\nសូមផ្ញើកូដខាងលើទៅមិត្តភក្តិឥឡូវនេះ!',
                                  'No friends have signed up with your code yet.\nShare your invite code above to start earning!',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ),
                          );
                        }

                        return Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: friends.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final f =
                                  friends[index].data() as Map<String, dynamic>;
                              final name = (f['fullName'] ?? 'My Bank User')
                                  .toString();
                              final dateStr = _formatDate(f['createdAt']);

                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: const Color(
                                    0xFF4F46E5,
                                  ).withValues(alpha: 0.14),
                                  child: Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : 'F',
                                    style: const TextStyle(
                                      color: Color(0xFF4F46E5),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  dateStr.isNotEmpty
                                      ? '${_txt(isEn, 'ចូលរួមថ្ងៃ', 'Joined')} $dateStr'
                                      : _txt(
                                          isEn,
                                          'បានចុះឈ្មោះជោគជ័យ',
                                          'Registered',
                                        ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                trailing: const Text(
                                  '+\$5.00',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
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
