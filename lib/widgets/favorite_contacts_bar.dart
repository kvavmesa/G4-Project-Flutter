import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class FavoriteContactsBar extends StatelessWidget {
  final void Function(String accountNumber, String name) onSelect;
  final String currentAccount;

  const FavoriteContactsBar({
    super.key,
    required this.onSelect,
    this.currentAccount = '',
  });

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  Future<void> _showAddContactDialog(BuildContext context, bool isEn) async {
    final nameCtrl = TextEditingController();
    final accCtrl = TextEditingController(text: currentAccount.trim());
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            _txt(isEn, 'រក្សាទុកអ្នកទទួលប្រាក់ប្រចាំ', 'Save Favorite Contact'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: _txt(isEn, 'ឈ្មោះ (ឧ. ម៉ាក់, សុខា)', 'Name'),
                  prefixIcon: const Icon(Icons.person_outline),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: accCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _txt(isEn, 'លេខគណនី', 'Account Number'),
                  prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final acc = accCtrl.text.trim();
                if (name.isEmpty || acc.isEmpty) return;

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('favorites')
                    .doc(acc)
                    .set({
                      'name': name,
                      'accountNumber': acc,
                      'createdAt': FieldValue.serverTimestamp(),
                    });

                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _txt(
                          isEn,
                          'បានរក្សាទុក "$name" ក្នុងបញ្ជីប្រចាំ!',
                          'Saved "$name" to favorites!',
                        ),
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: Text(_txt(isEn, 'រក្សាទុក', 'Save')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    bool isEn,
    String uid,
    String docId,
    String name,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_txt(isEn, 'លុបចេញពីបញ្ជីប្រចាំ?', 'Remove Favorite?')),
        content: Text(
          _txt(
            isEn,
            'តើអ្នកចង់លុប "$name" ចេញពីបញ្ជីអ្នកទទួលប្រាក់ប្រចាំមែនទេ?',
            'Remove "$name" from your saved contacts?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('favorites')
                  .doc(docId)
                  .delete();
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(_txt(isEn, 'លុប', 'Delete')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _txt(
                  isEn,
                  'អ្នកទទួលប្រាក់ប្រចាំ (Favorites)',
                  'Saved Contacts',
                ),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                _txt(isEn, 'ចុចឱ្យជាប់ដើម្បីលុប', 'Hold to delete'),
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('favorites')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];

                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: docs.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showAddContactDialog(context, isEn),
                        child: SizedBox(
                          width: 64,
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: const Color(
                                  0xFF0077B6,
                                ).withValues(alpha: 0.14),
                                child: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  color: Color(0xFF0077B6),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _txt(isEn, 'បន្ថែម', 'Add'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final doc = docs[index - 1];
                    final data = doc.data() as Map<String, dynamic>;
                    final name = (data['name'] ?? '').toString();
                    final acc = (data['accountNumber'] ?? '').toString();

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onSelect(acc, name),
                      onLongPress: () =>
                          _confirmDelete(context, isEn, uid, doc.id, name),
                      child: SizedBox(
                        width: 66,
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: const Color(0xFF005B96),
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
