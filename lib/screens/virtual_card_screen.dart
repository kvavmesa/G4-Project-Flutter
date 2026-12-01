import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bank_service.dart';
import 'receipt_screen.dart';

class VirtualCardScreen extends StatefulWidget {
  const VirtualCardScreen({super.key});

  @override
  State<VirtualCardScreen> createState() => _VirtualCardScreenState();
}

class _VirtualCardScreenState extends State<VirtualCardScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;

  bool _isFront = true;
  bool _showSensitive = false;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _flipAnimation = Tween<double>(begin: 0, end: pi).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOutBack),
    );
    BankService().ensureVirtualCard();
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _flipCard() {
    if (_isFront) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
    setState(() => _isFront = !_isFront);
  }

  String _formatCardNumber(String number, bool reveal) {
    final clean = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length < 16) return clean;
    if (!reveal) {
      return '${clean.substring(0, 4)}   ••••   ••••   ${clean.substring(12, 16)}';
    }
    return '${clean.substring(0, 4)}   ${clean.substring(4, 8)}   ${clean.substring(8, 12)}   ${clean.substring(12, 16)}';
  }

  Future<void> _toggleRevealDetails() async {
    if (_showSensitive) {
      setState(() => _showSensitive = false);
      return;
    }

    final pinController = TextEditingController();
    final enteredPin = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('ផ្ទៀងផ្ទាត់ PIN 4 ខ្ទង់'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'សូមបញ្ចូលលេខសម្ងាត់ PIN ដើម្បីបង្ហាញលេខកាត និងលេខ CVV',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, letterSpacing: 12),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'បញ្ចូល PIN 4 ខ្ទង់',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('បោះបង់'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, pinController.text.trim());
              },
              child: const Text('បញ្ជាក់'),
            ),
          ],
        );
      },
    );

    if (enteredPin == null || enteredPin.isEmpty) return;

    try {
      await BankService().verifyUserPin(enteredPin);
      if (mounted) {
        setState(() => _showSensitive = true);
      }
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _handleToggleFreeze(bool freeze) async {
    setState(() => _isBusy = true);
    try {
      await BankService().toggleCardFreeze(freeze);
      _showMessage(
        freeze
            ? 'បានចាក់សោកាតបណ្តោះអាសន្ន (Frozen) រួចរាល់'
            : 'បានបើកដំណើរការកាតឡើងវិញ (Active) រួចរាល់',
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleSwitchBrand(String currentBrand) async {
    final nextBrand = currentBrand == 'VISA' ? 'MASTERCARD' : 'VISA';
    setState(() {
      _isBusy = true;
      _showSensitive = false;
    });
    try {
      await BankService().switchCardBrand(nextBrand);
      _showMessage('បានប្តូរទៅកាត $nextBrand ថ្មីរួចរាល់!');
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showTestOnlinePaymentDialog(bool isFrozen) async {
    if (isFrozen) {
      _showMessage(
        'កាតកំពុងត្រូវបានចាក់សោ (Frozen)! សូមចុច Unfreeze Card ជាមុនសិន',
        isError: true,
      );
      return;
    }

    final merchantController = TextEditingController(text: 'Amazon Online');
    final amountController = TextEditingController(text: '15');
    final pinController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('សាកល្បងទូទាត់អនឡាញ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: merchantController,
                decoration: const InputDecoration(
                  labelText: 'ឈ្មោះហាង / គេហទំព័រ',
                  prefixIcon: Icon(Icons.shopping_bag_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'ចំនួនទឹកប្រាក់ (\$)',
                  prefixIcon: Icon(Icons.attach_money),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'បញ្ចូល PIN 4 ខ្ទង់',
                  prefixIcon: Icon(Icons.pin),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('បោះបង់'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('ទូទាត់ឥឡូវនេះ'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final merchant = merchantController.text.trim();
    final amount = double.tryParse(amountController.text.trim()) ?? 0;
    final pin = pinController.text.trim();

    if (merchant.isEmpty || amount <= 0 || pin.length != 4) {
      _showMessage(
        'សូមបំពេញឈ្មោះហាង ចំនួនទឹកប្រាក់ និង PIN 4 ខ្ទង់ឱ្យគ្រប់',
        isError: true,
      );
      return;
    }

    setState(() => _isBusy = true);
    try {
      final result = await BankService().payWithVirtualCard(
        merchant: merchant,
        amount: amount,
        pin: pin,
      );
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReceiptScreen(
              txId: result['txId'].toString(),
              tx: Map<String, dynamic>.from(result['tx']),
              currentUid: result['uid'].toString(),
            ),
          ),
        );
      }
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Widget _buildCardFront({
    required String fullName,
    required String cardNumber,
    required String expiry,
    required String brand,
    required bool isFrozen,
  }) {
    final gradientColors = isFrozen
        ? [const Color(0xFF334155), const Color(0xFF475569)]
        : brand == 'MASTERCARD'
        ? [
            const Color(0xFF1E1B4B),
            const Color(0xFF7F1D1D),
            const Color(0xFFB91C1C),
          ]
        : [
            const Color(0xFF0A192F),
            const Color(0xFF004E89),
            const Color(0xFF0088CC),
          ];

    return Container(
      height: 215,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned(
              right: -35,
              top: -35,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              left: -25,
              bottom: -45,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ជួរលើ៖ ឈ្មោះធនាគារ + Logo VISA / Mastercard
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'MY BANK VIRTUAL',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                      if (brand == 'MASTERCARD')
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEB001B),
                                shape: BoxShape.circle,
                              ),
                            ),
                            Transform.translate(
                              offset: const Offset(-8, 0),
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFF79E1B,
                                  ).withValues(alpha: 0.9),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        const Text(
                          'VISA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            fontStyle: FontStyle.italic,
                            letterSpacing: 1.5,
                          ),
                        ),
                    ],
                  ),

                  // ឈីបមាស EMV + Contactless
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 32,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFDE68A), Color(0xFFD97706)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.memory,
                          color: Color(0xFF78350F),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.contactless_outlined,
                        color: Colors.white70,
                        size: 26,
                      ),
                    ],
                  ),

                  // លេខកាត 16 ខ្ទង់
                  Text(
                    _formatCardNumber(cardNumber, _showSensitive),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.4,
                    ),
                  ),

                  // ជួរក្រោម៖ ឈ្មោះម្ចាស់កាត + ថ្ងៃផុតកំណត់
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CARD HOLDER',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 9,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fullName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'VALID THRU',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 9,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            expiry,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ផ្ទាំងបង្ហាញពេលកាតត្រូវបានចាក់សោ (Frozen)
            if (isFrozen)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade700,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.ac_unit, color: Colors.white, size: 18),
                        SizedBox(width: 6),
                        Text(
                          'កាតត្រូវបានចាក់សោ (FROZEN)',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardBack({
    required String cardNumber,
    required String cvv,
    required String brand,
    required bool isFrozen,
  }) {
    final gradientColors = isFrozen
        ? [const Color(0xFF334155), const Color(0xFF475569)]
        : brand == 'MASTERCARD'
        ? [const Color(0xFF1E1B4B), const Color(0xFF7F1D1D)]
        : [const Color(0xFF0A192F), const Color(0xFF004E89)];

    return Container(
      height: 215,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 22),
          // ឆ្នូតម៉ាញេទិកខ្មៅខាងក្រោយកាត
          Container(height: 42, width: double.infinity, color: Colors.black87),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AUTHORIZED SIGNATURE / CVV',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 38,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _formatCardNumber(cardNumber, _showSensitive),
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 68,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _showSensitive ? cvv : '•••',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'ប្រើសម្រាប់ទូទាត់ទំនិញ និងសេវាកម្មអនឡាញទូទាំងពិភពលោក។ សូមរក្សាលេខ CVV ជាការសម្ងាត់។',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('កាតធនាគារនិម្មិត (Virtual Card)')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final fullName = (data['fullName'] ?? '').toString();
          final cardNumber = (data['cardNumber'] ?? '').toString();
          final expiry = (data['cardExpiry'] ?? '11/30').toString();
          final cvv = (data['cardCvv'] ?? '000').toString();
          final brand = (data['cardBrand'] ?? 'VISA').toString();
          final isFrozen = data['cardFrozen'] == true;
          final balanceUsd = ((data['balance'] ?? 0) as num).toDouble();

          if (cardNumber.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // កាតឌីជីថល 3D អាចចុចបង្វិលបាន
                    GestureDetector(
                      onTap: _flipCard,
                      child: AnimatedBuilder(
                        animation: _flipAnimation,
                        builder: (context, child) {
                          final angle = _flipAnimation.value;
                          final showFront = angle <= pi / 2;

                          return Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.001)
                              ..rotateY(angle),
                            child: showFront
                                ? _buildCardFront(
                                    fullName: fullName,
                                    cardNumber: cardNumber,
                                    expiry: expiry,
                                    brand: brand,
                                    isFrozen: isFrozen,
                                  )
                                : Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()..rotateY(pi),
                                    child: _buildCardBack(
                                      cardNumber: cardNumber,
                                      cvv: cvv,
                                      brand: brand,
                                      isFrozen: isFrozen,
                                    ),
                                  ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        onPressed: _flipCard,
                        icon: const Icon(Icons.flip_camera_android, size: 18),
                        label: Text(
                          _isFront
                              ? 'ចុចលើកាត ឬទីនេះដើម្បីបង្វិលមើលខ្នងកាត (CVV)'
                              : 'បង្វិលត្រឡប់ទៅផ្ទៃខាងមុខកាត',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // ប៊ូតុងបង្ហាញ/លាក់ លេខកាត & CVV និង Copy លេខកាត
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _toggleRevealDetails,
                            icon: Icon(
                              _showSensitive
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            label: Text(
                              _showSensitive
                                  ? 'លាក់លេខកាត / CVV'
                                  : 'មើលលេខកាត / CVV',
                            ),
                          ),
                        ),
                        if (_showSensitive) ...[
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: cardNumber),
                              );
                              _showMessage('បានចម្លងលេខកាត 16 ខ្ទង់រួចរាល់!');
                            },
                            icon: const Icon(Icons.copy),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 14,
                              ),
                            ),
                            label: const Text('Copy'),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ផ្ទាំងគ្រប់គ្រងសុវត្ថិភាពកាត (Freeze / Unfreeze)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: CircleAvatar(
                              backgroundColor: isFrozen
                                  ? Colors.red.withValues(alpha: 0.12)
                                  : Colors.green.withValues(alpha: 0.12),
                              child: Icon(
                                isFrozen ? Icons.lock : Icons.lock_open,
                                color: isFrozen ? Colors.red : Colors.green,
                              ),
                            ),
                            title: Text(
                              isFrozen
                                  ? 'កាតត្រូវបានចាក់សោ (Frozen)'
                                  : 'កាតកំពុងដំណើរការ (Active)',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              isFrozen
                                  ? 'បិទរាល់ការទូទាត់អនឡាញជាបណ្តោះអាសន្ន'
                                  : 'បើកសិទ្ធិសម្រាប់ទូទាត់អនឡាញ (សមតុល្យ \$${balanceUsd.toStringAsFixed(2)})',
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: isFrozen,
                            onChanged: _isBusy ? null : _handleToggleFreeze,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(
                                0xFF005B96,
                              ).withValues(alpha: 0.1),
                              child: const Icon(
                                Icons.credit_card,
                                color: Color(0xFF005B96),
                              ),
                            ),
                            title: Text(
                              'ប្តូរទៅកាត ${brand == 'VISA' ? 'Mastercard' : 'VISA'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: const Text(
                              'បង្កើតលេខកាតនិម្មិតថ្មីភ្លាមៗ',
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _isBusy
                                ? null
                                : () => _handleSwitchBrand(brand),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.orange.withValues(
                                alpha: 0.12,
                              ),
                              child: const Icon(
                                Icons.shopping_cart_checkout,
                                color: Colors.orange,
                              ),
                            ),
                            title: const Text(
                              'សាកល្បងទូទាត់អនឡាញ (Test Card Pay)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: const Text(
                              'តេស្តកាត់ប្រាក់តាមកាតនិម្មិត និងពិនិត្យមុខងារ Freeze',
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _isBusy
                                ? null
                                : () => _showTestOnlinePaymentDialog(isFrozen),
                          ),
                        ],
                      ),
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
