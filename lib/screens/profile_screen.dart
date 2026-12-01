import 'dart:convert';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../services/auth_service.dart';
import '../services/bank_service.dart';
import '../widgets/language_setting_tile.dart';
import 'help_center_screen.dart';
import 'login_history_screen.dart';
import 'referral_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  final _oldPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _isUpdatingName = false;
  bool _isUpdatingPin = false;
  bool _isUpdatingPhoto = false;
  bool _nameInitialized = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Uint8List? _decodePhoto(String base64Str) {
    if (base64Str.isEmpty) return null;
    try {
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  Future<String> _compressPhotoToBase64(Uint8List rawBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(rawBytes, targetWidth: 220);
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();

      if (byteData != null) {
        return base64Encode(byteData.buffer.asUint8List());
      }
    } catch (_) {}

    if (rawBytes.length > 400 * 1024) {
      throw Exception(
        _txt(
          AppSettings.isEnglish,
          'រូបភាពធំពេក សូមជ្រើសរើសរូបភាពដែលមានទំហំតូចជាងនេះ',
          'Image is too large, please select a smaller image',
        ),
      );
    }
    return base64Encode(rawBytes);
  }

  Future<void> _pickAndUploadPhoto() async {
    if (_isUpdatingPhoto) return;

    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 75,
      );
      if (file == null) return;

      setState(() => _isUpdatingPhoto = true);

      final rawBytes = await file.readAsBytes();
      final base64Photo = await _compressPhotoToBase64(rawBytes);

      if (base64Photo.length > 700000) {
        throw Exception(
          _txt(
            AppSettings.isEnglish,
            'រូបភាពធំពេក សូមជ្រើសរើសរូបភាពផ្សេងទៀត',
            'Image is too large, please choose another image',
          ),
        );
      }

      await AuthService().updateProfilePhoto(base64Photo);
      _showMessage(
        _txt(
          AppSettings.isEnglish,
          'បានផ្លាស់ប្តូររូបភាព Profile រួចរាល់!',
          'Profile photo updated!',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    if (_isUpdatingPhoto) return;
    setState(() => _isUpdatingPhoto = true);
    try {
      await AuthService().removeProfilePhoto();
      _showMessage(
        _txt(
          AppSettings.isEnglish,
          'បានលុបរូបភាព Profile រួចរាល់',
          'Profile photo removed',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingPhoto = false);
    }
  }

  Future<void> _saveName() async {
    setState(() => _isUpdatingName = true);
    try {
      await AuthService().updateFullName(_nameController.text);
      _showMessage(
        _txt(
          AppSettings.isEnglish,
          'បានរក្សាទុកឈ្មោះថ្មីរួចរាល់!',
          'Full name updated!',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingName = false);
    }
  }

  Future<void> _savePin(bool hasExistingPin) async {
    final isEn = AppSettings.isEnglish;
    final oldPin = _oldPinController.text.trim();
    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (hasExistingPin && oldPin.length != 4) {
      _showMessage(
        _txt(
          isEn,
          'សូមបញ្ចូលលេខ PIN ចាស់ឱ្យគ្រប់ 4 ខ្ទង់',
          'Please enter your current 4-digit PIN',
        ),
        isError: true,
      );
      return;
    }
    if (newPin.length != 4) {
      _showMessage(
        _txt(
          isEn,
          'សូមបញ្ចូលលេខ PIN ថ្មីឱ្យគ្រប់ 4 ខ្ទង់',
          'Please enter a new 4-digit PIN',
        ),
        isError: true,
      );
      return;
    }
    if (newPin != confirmPin) {
      _showMessage(
        _txt(
          isEn,
          'លេខ PIN ថ្មី និងការបញ្ជាក់មិនដូចគ្នាទេ',
          'New PIN and confirmation do not match',
        ),
        isError: true,
      );
      return;
    }

    setState(() => _isUpdatingPin = true);
    try {
      await AuthService().changePin(oldPin: oldPin, newPin: newPin);
      _oldPinController.clear();
      _newPinController.clear();
      _confirmPinController.clear();
      _showMessage(
        _txt(
          AppSettings.isEnglish,
          'បានផ្លាស់ប្តូរលេខ PIN ដោយជោគជ័យ!',
          'PIN updated successfully!',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingPin = false);
    }
  }

  Future<void> _showChangePasswordSheet(bool isEn) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscureCur = true;
    bool obscureNew = true;
    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _txt(
                    isEn,
                    'ប្តូរពាក្យសម្ងាត់ចូលគណនី',
                    'Change Login Password',
                  ),
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: currentCtrl,
                  obscureText: obscureCur,
                  decoration: InputDecoration(
                    labelText: _txt(
                      isEn,
                      'ពាក្យសម្ងាត់ចាស់',
                      'Current Password',
                    ),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureCur ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () =>
                          setSheetState(() => obscureCur = !obscureCur),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newCtrl,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: _txt(
                      isEn,
                      'ពាក្យសម្ងាត់ថ្មី (យ៉ាងតិច 6 តួអក្សរ)',
                      'New Password (min 6 chars)',
                    ),
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureNew ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () =>
                          setSheetState(() => obscureNew = !obscureNew),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: _txt(
                      isEn,
                      'បញ្ជាក់ពាក្យសម្ងាត់ថ្មីម្តងទៀត',
                      'Confirm New Password',
                    ),
                    prefixIcon: const Icon(Icons.check_circle_outline),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final cur = currentCtrl.text;
                          final next = newCtrl.text;
                          final conf = confirmCtrl.text;

                          if (cur.isEmpty || next.length < 6) {
                            _showMessage(
                              _txt(
                                isEn,
                                'សូមបញ្ចូលពាក្យសម្ងាត់ចាស់ និងថ្មីឱ្យត្រឹមត្រូវ',
                                'Please enter current and new password (6+ chars)',
                              ),
                              isError: true,
                            );
                            return;
                          }
                          if (next != conf) {
                            _showMessage(
                              _txt(
                                isEn,
                                'ពាក្យសម្ងាត់ថ្មី និងការបញ្ជាក់មិនដូចគ្នាទេ',
                                'New passwords do not match',
                              ),
                              isError: true,
                            );
                            return;
                          }

                          setSheetState(() => isSaving = true);
                          try {
                            await AuthService().changePassword(
                              currentPassword: cur,
                              newPassword: next,
                            );
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            _showMessage(
                              _txt(
                                isEn,
                                'បានផ្លាស់ប្តូរពាក្យសម្ងាត់ចូលគណនីជោគជ័យ!',
                                'Login password updated successfully!',
                              ),
                            );
                          } catch (e) {
                            setSheetState(() => isSaving = false);
                            _showMessage(
                              e.toString().replaceFirst('Exception: ', ''),
                              isError: true,
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _txt(
                            isEn,
                            'រក្សាទុកពាក្យសម្ងាត់ថ្មី',
                            'Update Password',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showDailyLimitDialog(
    String uid,
    double currentLimit,
    bool isEn,
  ) async {
    final ctrl = TextEditingController(
      text: currentLimit > 0 ? currentLimit.toStringAsFixed(0) : '',
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _txt(
            isEn,
            'កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (USD)',
            'Daily Transfer Limit',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _txt(
                isEn,
                'កំណត់ទឹកប្រាក់អតិបរមាដែលអាចផ្ទេរចេញក្នុង ១ ថ្ងៃដើម្បីសុវត្ថិភាព',
                'Set maximum outgoing transfer amount per day for safety',
              ),
              style: const TextStyle(fontSize: 12.5, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['100', '500', '1000', '2000']
                  .map(
                    (val) => ActionChip(
                      label: Text('\$$val'),
                      onPressed: () => ctrl.text = val,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _txt(
                  isEn,
                  'កម្រិតប្រចាំថ្ងៃ (\$)',
                  'Daily Limit (\$)',
                ),
                hintText: '500',
                prefixIcon: const Icon(Icons.shield_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          if (currentLimit > 0)
            TextButton(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .set({'dailyTransferLimitUsd': 0}, SetOptions(merge: true));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                _showMessage(
                  _txt(
                    isEn,
                    'បានបិទកម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ',
                    'Daily transfer limit disabled',
                  ),
                );
              },
              child: Text(
                _txt(isEn, 'បិទកម្រិត', 'Turn Off'),
                style: const TextStyle(color: Colors.red),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim());
              if (val == null || val <= 0) {
                _showMessage(
                  _txt(
                    isEn,
                    'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
                    'Please enter an amount greater than 0',
                  ),
                  isError: true,
                );
                return;
              }
              await FirebaseFirestore.instance.collection('users').doc(uid).set(
                {'dailyTransferLimitUsd': val},
                SetOptions(merge: true),
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              _showMessage(
                _txt(
                  isEn,
                  'បានកំណត់កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ \$${val.toStringAsFixed(0)}!',
                  'Daily transfer limit set to \$${val.toStringAsFixed(0)}!',
                ),
              );
            },
            child: Text(_txt(isEn, 'រក្សាទុក', 'Save')),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountChip({
    required String currency,
    required String accNumber,
    required Color color,
    required bool isEn,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: accNumber.isEmpty
          ? null
          : () {
              Clipboard.setData(ClipboardData(text: accNumber));
              HapticFeedback.lightImpact();
              _showMessage(
                _txt(
                  isEn,
                  'បានចម្លងលេខគណនី $currency ($accNumber)!',
                  'Copied $currency Account ($accNumber)!',
                ),
              );
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                currency,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              accNumber.isNotEmpty ? accNumber : '...',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.copy_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'គណនី និងសុវត្ថិភាព', 'Profile & Settings')),
      ),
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
          final accountNumber = (data['accountNumber'] ?? '').toString();
          final accountNumberKhr = (data['accountNumberKhr'] ?? '').toString();
          final referralCode = (data['referralCode'] ?? '').toString();
          final phone = (data['phone'] ?? '').toString();
          final hasPin = (data['pin']?.toString() ?? '').length == 4;
          final isDarkMode = data['darkMode'] == true;
          final appLockEnabled = data['appLockEnabled'] == true;
          final dailyTransferLimit =
              ((data['dailyTransferLimitUsd'] ?? 0) as num).toDouble();
          final photoBase64 = (data['photoBase64'] ?? '').toString();
          final photoBytes = _decodePhoto(photoBase64);

          if (!_nameInitialized) {
            _nameController.text = fullName;
            _nameInitialized = true;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // កាតព័ត៌មានគណនី និងលេខគណនី USD / KHR ទាំង ២
                    Card(
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _isUpdatingPhoto
                                  ? null
                                  : _pickAndUploadPhoto,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 48,
                                    backgroundColor: const Color(0xFF005B96),
                                    backgroundImage: photoBytes != null
                                        ? MemoryImage(photoBytes)
                                        : null,
                                    child: photoBytes == null
                                        ? Text(
                                            fullName.isNotEmpty
                                                ? fullName[0].toUpperCase()
                                                : 'U',
                                            style: const TextStyle(
                                              fontSize: 34,
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          )
                                        : null,
                                  ),
                                  if (_isUpdatingPhoto)
                                    Container(
                                      width: 96,
                                      height: 96,
                                      decoration: const BoxDecoration(
                                        color: Colors.black45,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 3,
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF005B96),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: _isUpdatingPhoto
                                      ? null
                                      : _pickAndUploadPhoto,
                                  icon: const Icon(
                                    Icons.photo_library,
                                    size: 18,
                                  ),
                                  label: Text(
                                    photoBytes == null
                                        ? _txt(
                                            isEn,
                                            'ដាក់រូបភាព Profile',
                                            'Add Profile Photo',
                                          )
                                        : _txt(
                                            isEn,
                                            'ប្តូររូបភាព',
                                            'Change Photo',
                                          ),
                                  ),
                                ),
                                if (photoBytes != null)
                                  TextButton.icon(
                                    onPressed: _isUpdatingPhoto
                                        ? null
                                        : _removePhoto,
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: Colors.red,
                                    ),
                                    label: Text(
                                      _txt(isEn, 'លុបរូប', 'Remove'),
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              fullName,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_txt(isEn, 'លេខទូរសព្ទ៖', 'Phone:')} $phone',
                              style: TextStyle(color: Colors.grey[500]),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                _buildAccountChip(
                                  currency: 'USD',
                                  accNumber: accountNumber,
                                  color: const Color(0xFF0077B6),
                                  isEn: isEn,
                                ),
                                _buildAccountChip(
                                  currency: 'KHR',
                                  accNumber: accountNumberKhr,
                                  color: const Color(0xFFE1232E),
                                  isEn: isEn,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // កាតការកំណត់ សុវត្ថិភាព និងណែនាំមិត្តភក្តិ
                    Card(
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          // ណែនាំមិត្តភក្តិទទួលរង្វាន់ (Referral Code)
                          ListTile(
                            leading: const Icon(
                              Icons.card_giftcard_rounded,
                              color: Color(0xFF7C3AED),
                            ),
                            title: Text(
                              _txt(
                                isEn,
                                'ណែនាំមិត្តភក្តិទទួលរង្វាន់',
                                'Invite & Earn (\$5 + 200 pts)',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              referralCode.isNotEmpty
                                  ? '${_txt(isEn, 'កូដរបស់អ្នក៖', 'Your Code:')} $referralCode'
                                  : _txt(
                                      isEn,
                                      'ចែករំលែកកូដដើម្បីទទួលប្រាក់រង្វាន់',
                                      'Share code to earn instant bonus',
                                    ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ReferralScreen(),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                          const LanguageSettingTile(),
                          const Divider(height: 1),
                          SwitchListTile(
                            secondary: Icon(
                              isDarkMode
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              color: isDarkMode ? Colors.amber : Colors.orange,
                            ),
                            title: Text(
                              _txt(isEn, 'ផ្ទៃងងឹត (Dark Mode)', 'Dark Mode'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _txt(
                                isEn,
                                'ប្តូរពណ៌កម្មវិធីសម្រាប់ប្រើពេលយប់',
                                'Switch app appearance for night use',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: isDarkMode,
                            onChanged: (val) async {
                              AppSettings.setDarkMode(val);
                              await BankService().updateAppSettings(
                                darkMode: val,
                              );
                            },
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            secondary: Icon(
                              appLockEnabled
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              color: const Color(0xFF005B96),
                            ),
                            title: Text(
                              _txt(
                                isEn,
                                'ចាក់សោកម្មវិធីដោយ PIN (App Lock)',
                                'PIN / Biometric App Lock',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _txt(
                                isEn,
                                'ទាមទារ PIN 4 ខ្ទង់ ឬក្រយៅដៃរាល់ពេលបើកកម្មវិធី',
                                'Require 4-digit PIN or fingerprint on open',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: appLockEnabled,
                            onChanged: (val) async {
                              if (val && !hasPin) {
                                _showMessage(
                                  _txt(
                                    isEn,
                                    'សូមកំណត់លេខ PIN 4 ខ្ទង់ខាងក្រោមជាមុនសិន',
                                    'Please set a 4-digit PIN below first',
                                  ),
                                  isError: true,
                                );
                                return;
                              }
                              await BankService().updateAppSettings(
                                appLockEnabled: val,
                              );
                              _showMessage(
                                val
                                    ? _txt(
                                        isEn,
                                        'បានបើកការចាក់សោកម្មវិធីដោយ PIN រួចរាល់!',
                                        'App Lock enabled!',
                                      )
                                    : _txt(
                                        isEn,
                                        'បានបិទការចាក់សោកម្មវិធីរួចរាល់',
                                        'App Lock disabled',
                                      ),
                              );
                            },
                          ),
                          if (appLockEnabled && hasPin) ...[
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(
                                Icons.phonelink_lock_rounded,
                                color: Colors.teal,
                              ),
                              title: Text(
                                _txt(
                                  isEn,
                                  'សាកល្បងចាក់សោឥឡូវនេះ (Lock Now)',
                                  'Lock App Now',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => AppSettings.lockNow(),
                            ),
                          ],
                          const Divider(height: 1),
                          // ប្តូរពាក្យសម្ងាត់ចូលគណនី (Change Login Password)
                          ListTile(
                            leading: const Icon(
                              Icons.key_rounded,
                              color: Color(0xFFD97706),
                            ),
                            title: Text(
                              _txt(
                                isEn,
                                'ប្តូរពាក្យសម្ងាត់ចូលគណនី',
                                'Change Login Password',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _txt(
                                isEn,
                                'ផ្លាស់ប្តូរពាក្យសម្ងាត់សម្រាប់ Login ចូលកម្មវិធី',
                                'Update your account login password',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _showChangePasswordSheet(isEn),
                          ),
                          const Divider(height: 1),
                          // ប្រវត្តិការចូលគណនី (Login History)
                          ListTile(
                            leading: const Icon(
                              Icons.devices_rounded,
                              color: Color(0xFF0077B6),
                            ),
                            title: Text(
                              _txt(isEn, 'ប្រវត្តិការចូលគណនី', 'Login History'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _txt(
                                isEn,
                                'ពិនិត្យថ្ងៃម៉ោង និងម៉ូឌែលទូរសព្ទដែលបានចូល',
                                'Check login dates and phone models',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LoginHistoryScreen(),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              Icons.shield_outlined,
                              color: Color(0xFF0EA5E9),
                            ),
                            title: Text(
                              _txt(
                                isEn,
                                'កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ',
                                'Daily Transfer Limit',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              dailyTransferLimit > 0
                                  ? '\$${dailyTransferLimit.toStringAsFixed(0)} USD / ${_txt(isEn, 'ថ្ងៃ', 'day')}'
                                  : _txt(
                                      isEn,
                                      'គ្មានកម្រិតកំណត់',
                                      'No limit set',
                                    ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _showDailyLimitDialog(
                              uid,
                              dailyTransferLimit,
                              isEn,
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              Icons.help_outline_rounded,
                              color: Color(0xFF10B981),
                            ),
                            title: Text(
                              _txt(
                                isEn,
                                'មជ្ឈមណ្ឌលជំនួយ & FAQ',
                                'Help Center & FAQ',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _txt(
                                isEn,
                                'ទំនាក់ទំនងធនាគារ អត្រាប្តូរប្រាក់ និងសំណួរញឹកញាប់',
                                'Support contacts, exchange rates & FAQs',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const HelpCenterScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // កែប្រែឈ្មោះ
                    Text(
                      _txt(isEn, 'កែប្រែព័ត៌មានផ្ទាល់ខ្លួន', 'Personal Info'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'ឈ្មោះពេញ (Full Name)',
                          'Full Name',
                        ),
                        prefixIcon: const Icon(Icons.person),
                        filled: true,
                        fillColor: cardColor,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _isUpdatingName ? null : _saveName,
                      child: _isUpdatingName
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_txt(isEn, 'រក្សាទុកឈ្មោះថ្មី', 'Save Name')),
                    ),
                    const Divider(height: 36),

                    // ប្តូរ ឬកំណត់លេខ PIN 4 ខ្ទង់
                    Text(
                      hasPin
                          ? _txt(
                              isEn,
                              'ប្តូរលេខសម្ងាត់ PIN (4 ខ្ទង់)',
                              'Change 4-Digit PIN',
                            )
                          : _txt(
                              isEn,
                              'កំណត់លេខសម្ងាត់ PIN (4 ខ្ទង់)',
                              'Set 4-Digit PIN',
                            ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (hasPin) ...[
                      TextField(
                        controller: _oldPinController,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: _txt(isEn, 'លេខ PIN ចាស់', 'Current PIN'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          filled: true,
                          fillColor: cardColor,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    TextField(
                      controller: _newPinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'លេខ PIN ថ្មី (4 ខ្ទង់)',
                          'New PIN (4 digits)',
                        ),
                        prefixIcon: const Icon(Icons.pin),
                        filled: true,
                        fillColor: cardColor,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _confirmPinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'បញ្ជាក់លេខ PIN ថ្មីម្តងទៀត',
                          'Confirm New PIN',
                        ),
                        prefixIcon: const Icon(Icons.check_circle_outline),
                        filled: true,
                        fillColor: cardColor,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _isUpdatingPin ? null : () => _savePin(hasPin),
                      child: _isUpdatingPin
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              hasPin
                                  ? _txt(isEn, 'ផ្លាស់ប្តូរ PIN', 'Update PIN')
                                  : _txt(isEn, 'កំណត់ PIN ថ្មី', 'Set PIN'),
                            ),
                    ),
                    const SizedBox(height: 24),

                    // ប៊ូតុងចាកចេញ
                    OutlinedButton.icon(
                      icon: const Icon(Icons.logout, color: Colors.red),
                      label: Text(
                        _txt(isEn, 'ចាកចេញពីគណនី (Logout)', 'Logout'),
                        style: const TextStyle(color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: cardColor,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        AppSettings.setDarkMode(false);
                        AppSettings.resetBackground();
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                        await AuthService().logout();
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
