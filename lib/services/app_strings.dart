import 'package:flutter/widgets.dart';
import 'app_settings.dart';

class AppLanguageScope extends InheritedWidget {
  final String lang;

  const AppLanguageScope({super.key, required this.lang, required super.child});

  static String of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
            ?.lang ??
        AppSettings.language.value;
  }

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) => lang != oldWidget.lang;
}

class AppStrings {
  static String tr(BuildContext context, String key) {
    final lang = AppLanguageScope.of(context);
    return _lookup(lang, key);
  }

  static String t(String key) {
    return _lookup(AppSettings.language.value, key);
  }

  static String _lookup(String lang, String key) {
    final map = lang == 'en' ? _en : _km;
    return map[key] ?? _km[key] ?? key;
  }

  static const Map<String, String> _km = {
    'greeting': 'សួស្តី!',
    'edit_home_screen': 'កែអេក្រង់ដើម',
    'language': 'ភាសា',
    'select_language': 'ជ្រើសរើសភាសា',
    'notifications_tooltip': 'ប្រអប់ជូនដំណឹង',
    'lang_switched': 'បានប្តូរភាសាទៅជា ភាសាខ្មែរ!',
    'show': 'បង្ហាញ',
    'hide': 'លាក់',
    'usd_label': 'ប្រាក់ដុល្លារ (USD)',
    'khr_label': 'ប្រាក់រៀល (KHR)',
    'account_prefix': 'គណនី៖',
    'copied_account': 'បានចម្លងលេខគណនីរួចរាល់!',
    'transfer': 'ផ្ទេរប្រាក់',
    'deposit': 'ដាក់ប្រាក់',
    'withdraw': 'ដកប្រាក់',
    'exchange': 'ប្តូរប្រាក់',
    'topup': 'បញ្ចូលកាត',
    'bills': 'វិក្កយបត្រ',
    'virtual_card': 'កាតនិម្មិត',
    'savings': 'សន្សំប្រាក់',
    'analytics_title': 'ក្រាហ្វិកវិភាគចំណាយ (Spending Analytics)',
    'analytics_subtitle': 'តាមដានការចំណាយតាមប្រភេទ និងប្រៀបធៀបចំណូល/ចំណាយ',
    'recent_tx': 'ប្រវត្តិប្រតិបត្តិការថ្មីៗ',
    'see_all': 'មើលទាំងអស់',
    'money_in_usd': 'ប្រាក់ចូល (USD)',
    'money_out_usd': 'ប្រាក់ចេញ (USD)',
    'filter_all': 'ទាំងអស់',
    'filter_in': 'ប្រាក់ចូល',
    'filter_out': 'ប្រាក់ចេញ',
    'no_tx': 'មិនទាន់មានប្រតិបត្តិការនៅឡើយទេ',
    'error_prefix': 'មានបញ្ហា៖',
    'nav_home': 'ទំព័រដើម',
    'nav_history': 'ប្រវត្តិ',
    'nav_qr': 'My QR',
    'nav_profile': 'គណនី',
    'scan_qr_tooltip': 'ស្កេន QR បង់ប្រាក់',
    'deposit_title': 'ដាក់ប្រាក់ចូលគណនី (Deposit)',
    'withdraw_title': 'ដកប្រាក់ពីគណនី (Withdraw)',
    'amount_usd': 'ចំនួនទឹកប្រាក់ (\$)',
    'amount_khr': 'ចំនួនទឹកប្រាក់ (៛)',
    'hint_usd_deposit': 'ឧ. 50',
    'hint_khr_deposit': 'ឧ. 100000',
    'hint_usd_withdraw': 'ឧ. 20',
    'hint_khr_withdraw': 'ឧ. 50000',
    'enter_pin': 'បញ្ចូល PIN 4 ខ្ទង់',
    'cancel': 'បោះបង់',
    'ok': 'យល់ព្រម',
    'confirm': 'បញ្ជាក់',
    'invalid_amount': 'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
    'invalid_pin_len': 'សូមបញ្ចូល PIN ឱ្យគ្រប់ 4 ខ្ទង់',
    'deposit_success': 'ដាក់ប្រាក់បានជោគជ័យ!',
    'withdraw_success': 'ដកប្រាក់បានជោគជ័យ!',
    'tx_exchange': 'ប្តូរប្រាក់',
    'tx_deposit': 'ដាក់ប្រាក់ចូលគណនី',
    'tx_withdraw': 'ដកប្រាក់ពីគណនី',
    'tx_topup': 'បញ្ចូលកាត',
    'tx_bill': 'បង់វិក្កយបត្រ',
    'tx_card_pay': 'ទូទាត់កាត៖',
    'tx_savings_in': 'សន្សំចូល៖',
    'tx_savings_out': 'ដកពីសន្សំ៖',
    'tx_transfer_to': 'ផ្ទេរទៅ៖',
    'tx_received_from': 'ទទួលពី៖',
    'choose_card_title': 'ជ្រើសរើសប្រភេទកាតធនាគារ',
    'choose_card_subtitle': 'ជ្រើសរើសរវាង VISA និង Mastercard',
    'card_switched': 'បានប្តូរទៅកាត',
    'pin_prompt_bio': 'វាយលេខ PIN 4 ខ្ទង់ ឬស្កេនក្រយៅដៃដើម្បីដោះសោ',
    'pin_prompt_only': 'សូមវាយលេខ PIN 4 ខ្ទង់ដើម្បីដោះសោ',
    'bio_reason': 'ស្កេនក្រយៅដៃ ឬផ្ទៃមុខ ដើម្បីដោះសោកម្មវិធី My Bank',
    'bio_error': 'មិនអាចស្កេនក្រយៅដៃបានទេ សូមវាយលេខ PIN',
    'pin_wrong': 'លេខ PIN មិនត្រឹមត្រូវទេ សូមសាកល្បងម្តងទៀត',
    'bio_tooltip': 'ដោះសោដោយក្រយៅដៃ',
    'delete_tooltip': 'លុប',
    'use_bio_btn': 'ប្រើក្រយៅដៃ ឬស្កេនមុខ',
  };

  static const Map<String, String> _en = {
    'greeting': 'Hello!',
    'edit_home_screen': 'Edit Home Screen',
    'language': 'Language',
    'select_language': 'Select Language',
    'notifications_tooltip': 'Notifications',
    'lang_switched': 'Language switched to English!',
    'show': 'Show',
    'hide': 'Hide',
    'usd_label': 'US Dollar (USD)',
    'khr_label': 'Khmer Riel (KHR)',
    'account_prefix': 'Account:',
    'copied_account': 'Account number copied!',
    'transfer': 'Transfer',
    'deposit': 'Deposit',
    'withdraw': 'Withdraw',
    'exchange': 'Exchange',
    'topup': 'Top Up',
    'bills': 'Bills',
    'virtual_card': 'Virtual Card',
    'savings': 'Savings',
    'analytics_title': 'Spending Analytics',
    'analytics_subtitle': 'Track expenses by category & compare income/expense',
    'recent_tx': 'Recent Transactions',
    'see_all': 'See All',
    'money_in_usd': 'Income (USD)',
    'money_out_usd': 'Expense (USD)',
    'filter_all': 'All',
    'filter_in': 'Income',
    'filter_out': 'Expense',
    'no_tx': 'No transactions yet',
    'error_prefix': 'Error:',
    'nav_home': 'Home',
    'nav_history': 'History',
    'nav_qr': 'My QR',
    'nav_profile': 'Profile',
    'scan_qr_tooltip': 'Scan QR to Pay',
    'deposit_title': 'Deposit Money',
    'withdraw_title': 'Withdraw Money',
    'amount_usd': 'Amount (\$)',
    'amount_khr': 'Amount (៛)',
    'hint_usd_deposit': 'e.g. 50',
    'hint_khr_deposit': 'e.g. 100000',
    'hint_usd_withdraw': 'e.g. 20',
    'hint_khr_withdraw': 'e.g. 50000',
    'enter_pin': 'Enter 4-digit PIN',
    'cancel': 'Cancel',
    'ok': 'Confirm',
    'confirm': 'Confirm',
    'invalid_amount': 'Please enter an amount greater than 0',
    'invalid_pin_len': 'Please enter a 4-digit PIN',
    'deposit_success': 'Deposit successful!',
    'withdraw_success': 'Withdrawal successful!',
    'tx_exchange': 'Exchange',
    'tx_deposit': 'Account Deposit',
    'tx_withdraw': 'Account Withdrawal',
    'tx_topup': 'Mobile Top-up',
    'tx_bill': 'Bill Payment',
    'tx_card_pay': 'Card Payment:',
    'tx_savings_in': 'Saved to:',
    'tx_savings_out': 'Withdrawn from:',
    'tx_transfer_to': 'Transfer to:',
    'tx_received_from': 'Received from:',
    'choose_card_title': 'Select Bank Card Type',
    'choose_card_subtitle': 'Choose between VISA and Mastercard',
    'card_switched': 'Switched card to',
    'pin_prompt_bio': 'Enter 4-digit PIN or scan biometrics to unlock',
    'pin_prompt_only': 'Please enter your 4-digit PIN to unlock',
    'bio_reason': 'Scan fingerprint or face to unlock My Bank',
    'bio_error': 'Biometric authentication failed, please enter PIN',
    'pin_wrong': 'Incorrect PIN, please try again',
    'bio_tooltip': 'Unlock with Biometrics',
    'delete_tooltip': 'Delete',
    'use_bio_btn': 'Use Fingerprint or Face ID',
  };
}
