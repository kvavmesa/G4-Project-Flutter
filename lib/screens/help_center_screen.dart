import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_strings.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _copyValue(BuildContext context, bool isEn, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _txt(isEn, 'បានចម្លង $label ($value)!', 'Copied $label ($value)!'),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    final faqs = [
      (
        _txt(
          isEn,
          'តើធ្វើដូចម្តេចដើម្បីបើកសោក្រយៅដៃ ឬប្តូរលេខ PIN?',
          'How do I enable Fingerprint Lock or change my PIN?',
        ),
        _txt(
          isEn,
          'ចូលទៅ Tab "គណនី (Profile)" → កំណត់លេខ PIN 4 ខ្ទង់ជាមុនសិន → បន្ទាប់មកបើកកុងតាក់ "ចាក់សោកម្មវិធីដោយ PIN"។ កម្មវិធីនឹងស្គាល់ក្រយៅដៃលើទូរសព្ទរបស់អ្នកដោយស្វ័យប្រវត្តិ។',
          'Go to Profile → set your 4-digit PIN first → toggle "PIN / Biometric App Lock" on. The app will automatically support your device fingerprint or face unlock.',
        ),
      ),
      (
        _txt(
          isEn,
          'តើ Dynamic KHQR និង Split Bill ប្រើប្រាស់យ៉ាងដូចម្តេច?',
          'How do Dynamic KHQR and Split Bill work?',
        ),
        _txt(
          isEn,
          'ចូល Tab "My QR" ដើម្បីកំណត់ចំនួនទឹកប្រាក់ទារប្រាក់ ឬចុច "ចែកវិក្កយបត្រ (Split Bill)" ដើម្បីបំបែកចំណែកម្នាក់ៗ។ ពេលមិត្តភក្តិស្កេន QR នោះ លេខគណនី និងទឹកប្រាក់នឹងបំពេញស្វ័យប្រវត្តិ។',
          'Open the "My QR" tab to set an exact payment amount or tap "Split Bill with Friends" to divide a bill equally. When scanned, account and amount auto-fill immediately.',
        ),
      ),
      (
        _txt(
          isEn,
          'តើធ្វើដូចម្តេចដើម្បីសន្សំពិន្ទុ និងប្តូរយក Cashback?',
          'How do I earn and redeem Rewards Cashback?',
        ),
        _txt(
          isEn,
          'រាល់ការផ្ទេរប្រាក់ បង់វិក្កយបត្រ បញ្ចូលកាតទូរសព្ទ និងទូទាត់កាត អ្នកនឹងទទួលបាន 10 ពិន្ទុ រាល់ \$1។ ចូល "ពិន្ទុសន្សំ (Rewards)" លើទំព័រដើម → ចុច "ទទួល (Claim)" រួចប្តូរពិន្ទុជាប្រាក់ USD (100 ពិន្ទុ = \$1.00)។',
          'You earn 10 points per \$1 spent on transfers, bills, top-ups, and card payments. Open "Rewards" on Home → tap "Claim" → redeem points directly into your USD balance (100 pts = \$1.00).',
        ),
      ),
      (
        _txt(
          isEn,
          'តើអាចទាញយករបាយការណ៍ធនាគារ PDF និងវិក្កយបត្រ PNG នៅឯណា?',
          'Where can I download PDF Bank Statements and PNG E-Receipts?',
        ),
        _txt(
          isEn,
          'សម្រាប់របាយការណ៍ PDF សូមចូល Tab "ប្រវត្តិ" រួចចុចប៊ូតុង "PDF" នៅជ្រុងខាងលើស្តាំ។ សម្រាប់វិក្កយបត្រ PNG សូមចុចលើប្រតិបត្តិការណាមួយ ហើយចុច "រក្សាទុក / ចែករំលែកវិក្កយបត្រ (PNG)"។',
          'For PDF Statements, go to the "History" tab and tap "PDF" at the top-right. For PNG E-Receipts, tap any transaction and press "Save / Share E-Receipt (PNG)".',
        ),
      ),
      (
        _txt(
          isEn,
          'តើកម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ និងថវិកាប្រចាំខែខុសគ្នាដូចម្តេច?',
          'What is the difference between Daily Limit and Monthly Budget?',
        ),
        _txt(
          isEn,
          'កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (ក្នុង Profile) នឹងទប់ស្កាត់មិនឱ្យផ្ទេរប្រាក់លើសកម្រិតក្នុង ១ ថ្ងៃដើម្បីសុវត្ថិភាព។ ចំណែកថវិកាប្រចាំខែ (ក្នុង Budget) ជួយតាមដាន និងដាស់តឿនពេលចំណាយខែនេះដល់ 80% ឬលើស 100%។',
          'Daily Transfer Limit (in Profile) blocks outgoing transfers above your daily cap for security. Monthly Budget (in Budget) tracks spending and alerts you at 80% and 100%.',
        ),
      ),
      (
        _txt(
          isEn,
          'តើខ្ញុំគួរធ្វើដូចម្តេចបើចង់បិទ ឬបង្កកកាតនិម្មិតជាបណ្តោះអាសន្ន?',
          'How do I temporarily freeze my Virtual Card?',
        ),
        _txt(
          isEn,
          'ចូល "កាតនិម្មិត (Virtual Card)" លើទំព័រដើម រួចចុចប៊ូតុង "បង្កកកាត (Freeze)"។ ការទូទាត់អនឡាញតាមកាតនឹងត្រូវបិទភ្លាមៗ ហើយអ្នកអាចចុច "បើកកាត (Unfreeze)" ឡើងវិញបានគ្រប់ពេល។',
          'Open "Virtual Card" from the Home screen and tap "Freeze". Online card payments will be blocked immediately, and you can tap "Unfreeze" anytime.',
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'មជ្ឈមណ្ឌលជំនួយ & FAQ', 'Help Center & FAQ')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ប័ណ្ណស្វាគមន៍សេវាបម្រើអតិថិជន 24/7
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF002E5D), Color(0xFF0077B6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _txt(
                                isEn,
                                'សេវាបម្រើអតិថិជន 24/7',
                                '24/7 Customer Support',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _txt(
                                isEn,
                                'ចុចលើព័ត៌មានទំនាក់ទំនងខាងក្រោមដើម្បីចម្លង',
                                'Tap any contact detail below to copy',
                              ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // ព័ត៌មានទំនាក់ទំនងធនាគារ
                Card(
                  color: cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x2210B981),
                          child: Icon(
                            Icons.call_rounded,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        title: Text(_txt(isEn, 'លេខទូរសព្ទបន្ទាន់', 'Hotline')),
                        subtitle: const Text('023 999 888  •  24/7'),
                        trailing: const Icon(Icons.copy_rounded, size: 18),
                        onTap: () => _copyValue(
                          context,
                          isEn,
                          _txt(isEn, 'លេខទូរសព្ទ', 'Hotline'),
                          '023 999 888',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x220EA5E9),
                          child: Icon(
                            Icons.send_rounded,
                            color: Color(0xFF0EA5E9),
                          ),
                        ),
                        title: const Text('Telegram Support'),
                        subtitle: const Text('@MyBankSupportKH'),
                        trailing: const Icon(Icons.copy_rounded, size: 18),
                        onTap: () => _copyValue(
                          context,
                          isEn,
                          'Telegram',
                          '@MyBankSupportKH',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x22A855F7),
                          child: Icon(
                            Icons.email_outlined,
                            color: Color(0xFFA855F7),
                          ),
                        ),
                        title: Text(_txt(isEn, 'អ៊ីមែល', 'Email')),
                        subtitle: const Text('support@mybank.com.kh'),
                        trailing: const Icon(Icons.copy_rounded, size: 18),
                        onTap: () => _copyValue(
                          context,
                          isEn,
                          'Email',
                          'support@mybank.com.kh',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // អត្រាប្តូរប្រាក់ប្រចាំថ្ងៃ
                Card(
                  color: cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.currency_exchange_rounded,
                              color: Color(0xFF06B6D4),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _txt(
                                isEn,
                                'អត្រាប្តូរប្រាក់ផ្លូវការ',
                                'Official Exchange Rate',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF06B6D4,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'USD → KHR', 'USD → KHR'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      '1 USD = 4,000 ៛',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'ការប្រាក់បញ្ញើ', 'FD Rate'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '4.5% - 7.5% / ${_txt(isEn, 'ឆ្នាំ', 'yr')}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // សំណួរញឹកញាប់ (FAQ)
                Text(
                  _txt(
                    isEn,
                    'សំណួរញឹកញាប់ (FAQ)',
                    'Frequently Asked Questions',
                  ),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  color: cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: List.generate(faqs.length, (index) {
                      final item = faqs[index];
                      return Column(
                        children: [
                          ExpansionTile(
                            shape: const Border(),
                            collapsedShape: const Border(),
                            title: Text(
                              item.$1,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              14,
                            ),
                            children: [
                              Text(
                                item.$2,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          if (index < faqs.length - 1) const Divider(height: 1),
                        ],
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 18),

                Center(
                  child: Text(
                    'My Bank Mobile  •  v1.0.0',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
