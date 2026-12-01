import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/app_strings.dart';

class KhqrCard extends StatelessWidget {
  final String qrData;
  final String fullName;
  final String accountNumber;
  final String currency; // 'USD' ឬ 'KHR'
  final String? amountDisplay;
  final String subtitle;
  final String note;
  final String headerLabel;
  final double qrSize;

  const KhqrCard({
    super.key,
    required this.qrData,
    required this.fullName,
    required this.accountNumber,
    required this.currency,
    this.amountDisplay,
    this.subtitle = '',
    this.note = '',
    this.headerLabel = 'KHQR',
    this.qrSize = 225,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final isKhr = currency == 'KHR';
    final hasAmount = amountDisplay != null && amountDisplay!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ក្បាលពណ៌ក្រហមបែប Bakong KHQR កាត់ជ្រុងក្រោមស្តាំ
            ClipPath(
              clipper: _KhqrHeaderClipper(),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 15, 20, 18),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFC8102E), Color(0xFFE1232E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      headerLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'MY BANK',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ឈ្មោះគណនី និងចំនួនទឹកប្រាក់
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isNotEmpty ? fullName.toUpperCase() : 'MY BANK',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasAmount)
                      Text(
                        amountDisplay!,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    else
                      Text(
                        isEn
                            ? 'Scan to pay this account'
                            : 'ស្កេនដើម្បីផ្ទេរប្រាក់ចូលគណនីនេះ',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12.5,
                        ),
                      ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF005B96),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${isEn ? 'Note:' : 'ចំណាំ៖'} $note',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // បន្ទាត់ដាច់ៗបែប Bakong KHQR
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: _DashedDivider(),
            ),

            // កូដ QR ជាមួយ Logo រូបិយប័ណ្ណ Bakong នៅចំកណ្តាល
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                children: [
                  SizedBox(
                    width: qrSize,
                    height: qrSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        QrImageView(
                          data: qrData,
                          version: QrVersions.auto,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                          size: qrSize,
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.all(6),
                        ),
                        // Logo នៅចំកណ្តាល QR ដូច Bakong KHQR ពិតៗ
                        _BakongCenterLogo(isKhr: isKhr),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$accountNumber  •  $currency',
                      style: const TextStyle(
                        color: Color(0xFF0F2942),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo រង្វង់កណ្តាល QR បែប Bakong ($ សម្រាប់ USD, ៛ សម្រាប់ KHR)
class _BakongCenterLogo extends StatelessWidget {
  final bool isKhr;

  const _BakongCenterLogo({required this.isKhr});

  @override
  Widget build(BuildContext context) {
    final badgeColor = isKhr
        ? const Color(0xFFE1232E) // ក្រហម Bakong សម្រាប់ប្រាក់រៀល ៛
        : const Color(0xFF111827); // ខ្មៅ KHQR សម្រាប់ប្រាក់ដុល្លារ $

    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(4),
      child: Container(
        decoration: BoxDecoration(
          color: badgeColor,
          shape: BoxShape.circle,
          border: Border.all(
            color: isKhr
                ? const Color(0xFFFCA5A5).withValues(alpha: 0.55)
                : const Color(0xFFE1232E).withValues(alpha: 0.85),
            width: 1.6,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          isKhr ? '៛' : '\$',
          style: TextStyle(
            color: Colors.white,
            fontSize: isKhr ? 23 : 22,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

/// កាត់ជ្រុងក្រោមស្តាំនៃក្បាល KHQR
class _KhqrHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const cut = 22.0;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - cut)
      ..lineTo(size.width - cut, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// បន្ទាត់ដាច់ៗខណ្ឌចែកផ្នែកខាងលើ និងកូដ QR
class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 6.0;
        const dashGap = 5.0;
        final count = (constraints.maxWidth / (dashWidth + dashGap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(
              width: dashWidth,
              height: 1.3,
              color: const Color(0xFFCBD5E1),
            ),
          ),
        );
      },
    );
  }
}
