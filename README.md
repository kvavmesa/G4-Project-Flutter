# My Bank — Flutter Mobile Banking App

កម្មវិធីធនាគារឌីជីថល **My Bank** អភិវឌ្ឍន៍ដោយ **Flutter** និង **Firebase** ដែលគាំទ្រគណនីពីររូបិយប័ណ្ណ (**USD** និង **KHR**) ប្រព័ន្ធ **KHQR រចនាបថ Bakong** ការផ្ទេរប្រាក់ សុវត្ថិភាព PIN/App Lock និងរបាយការណ៍ PDF។

---

## មុខងារសំខាន់ៗ (Core Features)

- **គណនីពីររូបិយប័ណ្ណ (Dual Currency Accounts):** លេខគណនីដាច់ដោយឡែកសម្រាប់ប្រាក់ដុល្លារ (`001xxxxxx`) និងប្រាក់រៀល (`002xxxxxx`) ព្រមទាំងការប្តូរប្រាក់ (Exchange)។
- **Bakong-Style KHQR & Split Bill:** បង្កើតកាត KHQR មាន Logo `$` / `៛` នៅចំកណ្តាល រក្សាទុកចូល Gallery ចែករំលែក ស្កេនពីកាមេរ៉ា ឬ Upload រូប QR ពីទូរសព្ទ និងចែកវិក្កយបត្រជាមួយមិត្តភក្តិ។
- **ផ្ទេរប្រាក់ និងទូទាត់សេវាកម្ម:** ផ្ទេរប្រាក់តាមលេខគណនី/QR ដាក់-ដកប្រាក់ បញ្ចូលកាតទូរសព្ទ បង់វិក្កយបត្រ និងគ្រប់គ្រងកាតនិម្មិត (Virtual Card)។
- **គ្រប់គ្រងហិរញ្ញវត្ថុផ្ទាល់ខ្លួន:** គោលដៅសន្សំប្រាក់ (Savings Goals) ពិន្ទុសន្សំប្តូរជា Cashback (Rewards) កំណត់ថវិកាប្រចាំខែ (Budget) គណនាកម្ចី និងបញ្ញើមានកាលកំណត់ (Loan & FD) កាលវិភាគរំលឹកបង់ប្រាក់ និងវិភាគចំណូល-ចំណាយ (Analytics)។
- **ប្រវត្តិ វិក្កយបត្រ និងប្រអប់ជូនដំណឹង:** ចម្រោះប្រតិបត្តិការតាមរូបិយប័ណ្ណ (**ALL / USD / KHR**) ទាញយករបាយការណ៍ **PDF Statement** វិក្កយបត្រ **E-Receipt** និងប្រអប់ជូនដំណឹង ៣ ផ្នែក (**ប្រតិបត្តិការ / សេចក្តីប្រកាស / ដំណឹងសំខាន់**)។
- **សុវត្ថិភាព និងប្រព័ន្ធណែនាំមិត្តភក្តិ:** ចាក់សោកម្មវិធី (PIN / Biometric App Lock) កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (Daily Transfer Limit) ប្រវត្តិការចូលគណនីតាមម៉ូឌែលទូរសព្ទ (Login History) ប្តូរពាក្យសម្ងាត់ និងកូដណែនាំមិត្តភក្តិ (Referral Code)។
- **ការកំណត់ និងរចនាបថ:** គាំទ្រភាសា **ខ្មែរ / English**, **Dark Mode**, ប្តូរម៉ូដកាតធនាគារ និងផ្ទៃខាងក្រោយទំព័រដើម។

---

## បច្ចេកវិទ្យាដែលប្រើ (Tech Stack)

| ផ្នែក | បច្ចេកវិទ្យា / Packages |
| :--- | :--- |
| **Framework & Language** | Flutter, Dart |
| **Backend & Database** | Firebase Authentication, Cloud Firestore |
| **QR & Scanner** | `qr_flutter`, `mobile_scanner`, `gal`, `image_picker` |
| **PDF & Sharing** | `pdf`, `path_provider`, `share_plus` |
| **Device & Security** | `device_info_plus`, PIN & Biometric App Lock |

---

## រចនាសម្ព័ន្ធគម្រោង (Project Structure)

```text
bank_app/
├── android/                  # កូដ និងការកំណត់សម្រាប់ Android (Manifest, Gradle, google-services.json)
├── assets/                   # រូបភាព និង App Icon របស់កម្មវិធី
├── ios/                      # កូដ និងការកំណត់សម្រាប់ iOS
├── lib/
│   ├── main.dart             # ចំណុចចាប់ផ្តើមកម្មវិធី Theme ភាសា និង Auth Gate
│   ├── firebase_options.dart # ការកំណត់ភ្ជាប់ Firebase (បង្កើតដោយ FlutterFire CLI)
│   ├── screens/              # អេក្រង់ទាំងអស់របស់កម្មវិធី
│   ├── services/             # Logic ភ្ជាប់ Firebase, Auth, Bank, Settings និង PDF
│   └── widgets/              # UI Components ដែលប្រើឡើងវិញលើច្រើនអេក្រង់
├── test/                     # ឯកសារតេស្តកម្មវិធី
├── firebase.json             # ការកំណត់ Firebase Project
├── pubspec.yaml              # បញ្ជី Packages, Assets និងការកំណត់ App
└── README.md                 # ឯកសារណែនាំគម្រោង
```

---

## តួនាទីឯកសារនីមួយៗក្នុង `lib/`

### 1. Services (`lib/services/`)

| ឯកសារ | តួនាទី |
| :--- | :--- |
| `auth_service.dart` | ចូលគណនី (Login) ចុះឈ្មោះ (Register) បង្កើតលេខកុង USD/KHR កូដណែនាំមិត្តភក្តិ កត់ត្រា Login History និងប្តូរ PIN/Password |
| `bank_service.dart` | ដំណើរការប្រតិបត្តិការធនាគារ (ដាក់-ដកប្រាក់ ប្តូរប្រាក់ ទូទាត់ និងអាប់ដេតការកំណត់) |
| `statement_pdf_service.dart` | រៀបចំ និងបង្កើតឯកសាររបាយការណ៍ធនាគារជាទម្រង់ PDF |
| `app_settings.dart` | គ្រប់គ្រងស្ថានភាព Dark Mode ភាសា Background និង App Lock ទូទាំងកម្មវិធី |
| `app_strings.dart` | រក្សាទុកអត្ថបទបកប្រែពីរភាសា (ខ្មែរ / English) |

### 2. Widgets (`lib/widgets/`)

| ឯកសារ | តួនាទី |
| :--- | :--- |
| `khqr_card.dart` | កាត KHQR រចនាបថ Bakong ក្បាលក្រហមកាត់ជ្រុង និង Logo `$` / `៛` នៅចំកណ្តាល QR |
| `bank_card_themes.dart` | ជម្រើសពណ៌ និងរចនាបថកាតធនាគារលើទំព័រដើម |
| `favorite_contacts_bar.dart` | របារបញ្ជីគណនីដែលផ្ទេរញឹកញាប់សម្រាប់ជ្រើសរើសរហ័ស |
| `connection_status_banner.dart` | ពិនិត្យ និងបង្ហាញផ្ទាំងដាស់តឿនពេលទូរសព្ទគ្មានសេវាអ៊ីនធឺណិត |
| `success_overlay.dart` | ផ្ទាំងបង្ហាញជោគជ័យ (Animation) ក្រោយផ្ទេរប្រាក់ ឬដាក់-ដកប្រាក់ |
| `language_setting_tile.dart` | ប៊ូតុងប្តូរភាសា ខ្មែរ / English ក្នុងទំព័រ Profile |
| `forgot_password_button.dart` | មុខងារជំនួយពេលភ្លេចពាក្យសម្ងាត់លើអេក្រង់ Login |

### 3. Screens (`lib/screens/`)

#### ការចូលគណនី និងទំព័រដើម
| ឯកសារ | តួនាទី |
| :--- | :--- |
| `login_screen.dart` | អេក្រង់ចូលគណនីដោយប្រើលេខទូរសព្ទ និងពាក្យសម្ងាត់ |
| `register_screen.dart` | អេក្រង់បង្កើតគណនីថ្មី (ទទួលប្រាក់ស្វាគមន៍ `$100` + គាំទ្រកូដ Referral) |
| `home_screen.dart` | ទំព័រដើមបង្ហាញកាតសមតុល្យ USD/KHR សេវាកម្មរហ័ស និងប្រតិបត្តិការថ្មីៗ |
| `notifications_screen.dart` | ប្រអប់ជូនដំណឹង ៣ Tab (ប្រតិបត្តិការ / សេចក្តីប្រកាស / ដំណឹងសំខាន់) |

#### ការផ្ទេរប្រាក់ QR និងប្រវត្តិ
| ឯកសារ | តួនាទី |
| :--- | :--- |
| `transfer_screen.dart` | ផ្ទេរប្រាក់រវាងគណនី ស្គាល់ទាំងកុង USD និង KHR ព្រមទាំងពិនិត្យ Daily Limit & PIN |
| `qr_screen.dart` | បង្ហាញ My KHQR កំណត់ចំនួនទឹកប្រាក់ រក្សាទុកចូល Gallery និងចែករំលែក |
| `scan_qr_screen.dart` | ស្កេន KHQR តាមកាមេរ៉ា ឬរើសរូបភាព QR ពី Gallery ក្នុងទូរសព្ទ |
| `split_bill_screen.dart` | គណនាចែកវិក្កយបត្រតាមចំនួនមនុស្ស និងបង្កើត KHQR សម្រាប់ផ្ញើឱ្យមិត្តភក្តិ |
| `history_screen.dart` | ប្រវត្តិប្រតិបត្តិការពេញលេញ ចម្រោះតាម ALL/USD/KHR ស្វែងរក និង Export PDF |
| `receipt_screen.dart` | បង្ហាញវិក្កយបត្រលម្អិត (E-Receipt) សម្រាប់ប្រតិបត្តិការនីមួយៗ |

#### សេវាធនាគារ និងផែនការហិរញ្ញវត្ថុ
| ឯកសារ | តួនាទី |
| :--- | :--- |
| `exchange_screen.dart` | ប្តូរប្រាក់រវាងគណនី USD និង KHR |
| `topup_screen.dart` | បញ្ចូលកាតទូរសព្ទតាមប្រព័ន្ធទូរសព្ទនានា |
| `bill_payment_screen.dart` | ទូទាត់វិក្កយបត្រទឹក ភ្លើង អ៊ីនធឺណិត និងសេវាផ្សេងៗ |
| `virtual_card_screen.dart` | គ្រប់គ្រងកាតនិម្មិត បើក/បង្កកកាត និងសាកល្បងទូទាត់អនឡាញ |
| `savings_goal_screen.dart` | បង្កើតគោលដៅសន្សំប្រាក់ ដាក់បន្ថែម និងដកប្រាក់សន្សំ |
| `rewards_screen.dart` | មើលពិន្ទុសន្សំ Claim ពិន្ទុពីប្រតិបត្តិការ និងប្តូរពិន្ទុជា Cashback |
| `budget_screen.dart` | កំណត់កម្រិតចំណាយប្រចាំខែ និងតាមដានភាគរយនៃការចំណាយ |
| `loan_deposit_screen.dart` | គណនាការប្រាក់កម្ចី និងបើក/គ្រប់គ្រងបញ្ញើមានកាលកំណត់ (Fixed Deposit) |
| `scheduled_payments_screen.dart` | កត់ត្រាកាលវិភាគបង់ប្រាក់ប្រចាំខែ និងដាស់តឿនមុនថ្ងៃកំណត់ |
| `analytics_screen.dart` | វិភាគទិន្នន័យចំណូល-ចំណាយតាមប្រភេទប្រតិបត្តិការ |

#### គណនី សុវត្ថិភាព និងការកំណត់
| ឯកសារ | តួនាទី |
| :--- | :--- |
| `profile_screen.dart` | គ្រប់គ្រងព័ត៌មានផ្ទាល់ខ្លួន រូបភាព Profile លេខកុង USD/KHR Dark Mode ភាសា App Lock កម្រិតផ្ទេរប្រាក់ PIN និង Password |
| `login_history_screen.dart` | បង្ហាញប្រវត្តិការចូលគណនី (ម៉ូឌែលទូរសព្ទ OS ថ្ងៃម៉ោង និងប្រវត្តិប្តូរពាក្យសម្ងាត់) |
| `referral_screen.dart` | បង្ហាញកូដណែនាំមិត្តភក្តិ ចម្លង/ចែករំលែក ស្ថិតិរង្វាន់ និងបញ្ជីមិត្តភក្តិ |
| `background_picker_screen.dart` | ជ្រើសរើសផ្ទៃខាងក្រោយទំព័រដើម (Theme កម្ពុជា/VIP ឬរូបភាពផ្ទាល់ខ្លួន) |
| `help_center_screen.dart` | មជ្ឈមណ្ឌលជំនួយ លេខទំនាក់ទំនង អត្រាប្តូរប្រាក់ និងសំណួរញឹកញាប់ (FAQ) |

---

## រចនាសម្ព័ន្ធទិន្នន័យ Firebase Firestore

- **`users/{uid}`** — រក្សាទុកឈ្មោះ លេខទូរសព្ទ `accountNumber` (USD), `accountNumberKhr` (KHR), `balance`, `balanceKhr`, `pin`, `referralCode`, `rewardPoints`, `monthlyBudgetUsd`, `dailyTransferLimitUsd` និងការកំណត់កម្មវិធី។
  - **`users/{uid}/login_history`** — កំណត់ត្រាម៉ូឌែលទូរសព្ទ និងពេលវេលាចូលគណនី។
  - **`users/{uid}/scheduled_payments`** — កាលវិភាគរំលឹកបង់ប្រាក់ប្រចាំខែ។
  - **Subcollections ផ្សេងៗ** — Favorite Contacts និង Savings Goals។
- **`transactions/{txId}`** — កំណត់ត្រាប្រតិបត្តិការទាំងអស់ (ផ្ទេរ ដាក់-ដក ប្តូរប្រាក់ បង់វិក្កយបត្រ បញ្ចូលកាត កាតនិម្មិត សន្សំ Cashback និងបញ្ញើមានកាលកំណត់)។
- **`announcements/{docId}`** — សេចក្តីប្រកាសពីធនាគារដែលបង្ហាញក្នុងផ្ទាំងជូនដំណឹង។

---

## របៀបទាញយក និងដំណើរការគម្រោង (Setup & Run)

តម្រូវការជាមុន៖ ត្រូវមាន **Flutter SDK** ដំឡើងស្រាប់លើកុំព្យូទ័រ។

```powershell
# 1. ទាញយកកូដគម្រោងពី GitHub
git clone [https://github.com/kvavmesa/G4-Project-Flutter.git](https://github.com/kvavmesa/G4-Project-Flutter.git)
cd G4-Project-Flutter

# 2. ទាញយក Packages ទាំងអស់
flutter pub get

# 3. ដំណើរការលើទូរសព្ទ ឬ Emulator
flutter run
```

### បង្កើតឯកសារ Android APK (Release Build)

```powershell
flutter build apk --release --split-per-abi
```