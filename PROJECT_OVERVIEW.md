# MY BANK — ឯកសារសង្ខេបរួមនៃគម្រោង (Full Project Overview)

ឯកសារនេះសង្ខេបរចនាសម្ព័ន្ធ មុខងារ បច្ចេកវិទ្យា មូលដ្ឋានទិន្នន័យ និងប្រព័ន្ធតភ្ជាប់ទាំងអស់នៃគម្រោងធនាគារឌីជីថល **MY BANK** ដែលរួមមាន **កម្មវិធីទូរសព្ទ (Flutter App)**, **ផ្ទាំងគ្រប់គ្រង Admin (React Web Dashboard)** និង **ម៉ាស៊ីនមេឆ្លងធនាគារ (Interbank Gateway Server)**។

---

## ១. តំណភ្ជាប់សំខាន់ៗ (Live Links & Repository)

| ផ្នែក | តំណភ្ជាប់ (URL) | ស្ថានភាព |
| :--- | :--- | :--- |
| **GitHub Repository** | https://github.com/kvavmesa/G4-Project-Flutter | Public (`main` branch) |
| **Admin Web Dashboard** | https://bank-admin-web.vercel.app | Live (Vercel) |
| **MYBANK Interbank Gateway** | https://interbank-gateway.vercel.app | Live (Vercel Serverless) |
| **Partner Bank Gateway (`DEMOBANK`)** | https://rxlluffdibfoclobmsne.supabase.co/functions/v1/interbank_gateway | Partner Live (Supabase Edge Function) |
| **Firebase Project ID** | `my-bank-app-600ec` | Active (Auth + Cloud Firestore) |

---

## ២. រចនាសម្ព័ន្ធគម្រោងទាំងមូល (Architecture)

គម្រោងស្ថិតនៅក្នុងថត `bank_app/` ដែលមានផ្នែកធំៗចំនួន **៣** តភ្ជាប់គ្នា៖

```text
+-----------------------------------+       HTTPS + Firebase ID Token
|   1. Flutter Mobile App           | ----------------------------------+
|   (lib/, assets/, test/)          |                                   |
|   - USD (001...) & KHR (002...)   |                                   v
|   - EMVCo KHQR + Biometric/PIN    |       +-----------------------------------+
+-----------------------------------+       |   2. Interbank Gateway Server     |
         |                                  |   (interbank-gateway/)            |
         | Cloud Firestore + Auth           |   - Node.js + Express + Admin SDK |
         v                                  |   - Atomic Transaction + Refund   |
+-----------------------------------+       +-----------------------------------+
|   Firebase Backend                |                   ^
|   - Firebase Authentication       |                   | Server-to-Server HTTPS
|   - Cloud Firestore               |                   | (x-bank-code + x-interbank-key)
+-----------------------------------+                   v
         ^                                  +-----------------------------------+
         | Firebase Web SDK (Real-time)     |   Partner Bank: DEMOBANK          |
+-----------------------------------+       |   (Supabase Edge Function)        |
|   3. Admin Web Dashboard          |       +-----------------------------------+
|   (bank-admin-web/)               |
|   - React 19 + Vite 8 + xlsx      |
|   - 8 Modules + Excel/PDF Export  |
+-----------------------------------+
```

---

## ៣. កម្មវិធីទូរសព្ទ — Flutter Mobile App (`bank_app/`)

- **បច្ចេកវិទ្យា និង Packages (`pubspec.yaml`)**:
  - Flutter / Dart SDK (`^3.11.4`)
  - **Firebase**: `firebase_core`, `firebase_auth`, `cloud_firestore`
  - **KHQR & Scanner**: `qr_flutter`, `mobile_scanner`, `image_picker`, `gal`
  - **សុវត្ថិភាព និងឧបករណ៍**: `local_auth` (Biometric / Fingerprint), `device_info_plus`
  - **PDF, បណ្តាញ និងការចែករំលែក**: `http`, `pdf`, `path_provider`, `share_plus`

### ក. Services (`lib/services/` — ៧ ឯកសារ)

| ឯកសារ | តួនាទីសំខាន់ៗ |
| :--- | :--- |
| `auth_service.dart` | ចូលគណនី (Login), ចុះឈ្មោះ (Register), បង្កើតលេខកុង 9 ខ្ទង់ (`001xxxxxx` USD និង `002xxxxxx` KHR), កូដណែនាំមិត្តភក្តិ `MYBANK`, កត់ត្រា `login_history` និងកំណត់ PIN/Password |
| `bank_service.dart` | ប្រតិបត្តិការធនាគារក្នុងស្រុក (ដាក់/ដកប្រាក់ ផ្ទេរប្រាក់ផ្ទៃក្នុង កាតនិម្មិត Contact សំណព្វ) និងអត្រាប្តូរប្រាក់ (`usdToKhrRate = 4050.0`, `khrToUsdRate = 4100.0`) |
| `interbank_service.dart` | តភ្ជាប់ទៅ `https://interbank-gateway.vercel.app` សម្រាប់ផ្ទៀងផ្ទាត់ឈ្មោះគណនីដៃគូ (`lookupPartnerAccount`) និងផ្ទេរប្រាក់ឆ្លងធនាគារ (`sendInterbankTransfer`) ដោយប្រើ `amountMinor` (គុណ `100` សម្រាប់ទាំង USD និង KHR) និង `idempotencyKey` (UUID v4) |
| `khqr_codec.dart` | កូដគណនា និងអាន **EMVCo Merchant Presented Mode TLV** ព្រមទាំងផ្ទៀងផ្ទាត់ **CRC-16/CCITT-FALSE** (`0x1021`, init `0xFFFF`) គាំទ្រ GUI `mybank@khqr` និង `demobank@khqr` |
| `statement_pdf_service.dart` | បង្កើតឯកសាររបាយការណ៍ប្រតិបត្តិការធនាគារជាទម្រង់ PDF |
| `app_settings.dart` | គ្រប់គ្រង Dark Mode, ភាសា (ខ្មែរ/English), ផ្ទៃខាងក្រោយ និង App Lock |
| `app_strings.dart` | អត្ថបទបកប្រែពីរភាសា (ខ្មែរ / English) |

### ខ. Widgets (`lib/widgets/` — ៧ ឯកសារ)

- `khqr_card.dart` — កាត KHQR រចនាបថ Bakong (Logo `$` / `៛` នៅចំកណ្តាល)
- `bank_card_themes.dart` — រចនាបថ និងពណ៌កាតធនាគារលើទំព័រដើម
- `favorite_contacts_bar.dart` — របារជ្រើសរើសគណនីផ្ទេរញឹកញាប់
- `connection_status_banner.dart` — ផ្ទាំងជូនដំណឹងពេលបាត់សេវាអ៊ីនធឺណិត
- `success_overlay.dart` — ផ្ទាំង Animation បង្ហាញជោគជ័យក្រោយប្រតិបត្តិការ
- `language_setting_tile.dart` — ប៊ូតុងប្តូរភាសា ខ្មែរ / English
- `forgot_password_button.dart` — ប៊ូតុងជំនួយពេលភ្លេចពាក្យសម្ងាត់

### គ. Screens (`lib/screens/` — ២៦ អេក្រង់)

1. **ការចាប់ផ្តើម ចូលគណនី និងសុវត្ថិភាព (៦ អេក្រង់)**
   - `splash_screen.dart` — អេក្រង់ស្វាគមន៍ដំបូង
   - `login_screen.dart` — ចូលគណនីតាមលេខទូរសព្ទ និងពាក្យសម្ងាត់
   - `register_screen.dart` — បង្កើតគណនីថ្មី + គាំទ្រកូដ Referral
   - `home_screen.dart` — ទំព័រដើមបង្ហាញសមតុល្យ USD/KHR, កាត, សេវាកម្មរហ័ស និងប្រតិបត្តិការថ្មីៗ
   - `notifications_screen.dart` — ប្រអប់ជូនដំណឹង (ប្រតិបត្តិការ / សេចក្តីប្រកាស / ដំណឹងសំខាន់)
   - `pin_lock_screen.dart` — អេក្រង់ PIN 4 ខ្ទង់ (ផ្ទៃខៀវ Gradient) + ស្កេនមេដៃ/មុខ (`local_auth`) សម្រាប់ដោះសោកម្មវិធី និងបញ្ជាក់មុនផ្ទេរប្រាក់
2. **ការផ្ទេរប្រាក់ KHQR និងប្រវត្តិ (៦ អេក្រង់)**
   - `transfer_screen.dart` — ជ្រើសរើសធនាគារ (`MYBANK` ផ្ទៃក្នុង ឬ `DEMOBANK` ឆ្លងធនាគារ), ស្វែងរកឈ្មោះអ្នកទទួល 9 ខ្ទង់ស្វ័យប្រវត្តិ, បញ្ចូល PIN មុនផ្ទេរ
   - `qr_screen.dart` — បង្ហាញ My KHQR (EMVCo TLV + CRC-16), កំណត់ចំនួនប្រាក់, រក្សាទុកចូល Gallery និងចែករំលែក
   - `scan_qr_screen.dart` — ស្កេន KHQR តាមកាមេរ៉ា ឬរើសរូបភាព QR ពី Gallery, ពិនិត្យ CRC-16, បំបែកស្វ័យប្រវត្តិរវាង `mybank@khqr` (ផ្ទៃក្នុង) និង `demobank@khqr` (ឆ្លងធនាគារ)
   - `split_bill_screen.dart` — គណនាចែកវិក្កយបត្រ និងបង្កើត KHQR សម្រាប់មិត្តភក្តិ
   - `history_screen.dart` — ប្រវត្តិប្រតិបត្តិការ ចម្រោះតាម `ALL / USD / KHR`, បង្ហាញស្លាក `DEMOBANK` សម្រាប់ប្រតិបត្តិការឆ្លងធនាគារ និង Export PDF
   - `receipt_screen.dart` — វិក្កយបត្រលម្អិត (E-Receipt)
3. **សេវាកម្មធនាគារ និងផែនការហិរញ្ញវត្ថុ (១០ អេក្រង់)**
   - `exchange_screen.dart` — ប្តូរប្រាក់រវាង USD និង KHR
   - `topup_screen.dart` — បញ្ចូលកាតទូរសព្ទ
   - `bill_payment_screen.dart` — បង់វិក្កយបត្រទឹក ភ្លើង អ៊ីនធឺណិត
   - `virtual_card_screen.dart` — គ្រប់គ្រងកាតនិម្មិត (បើក/បង្កកកាត និងទូទាត់)
   - `savings_goal_screen.dart` — គោលដៅសន្សំប្រាក់
   - `rewards_screen.dart` — ពិន្ទុសន្សំ និងប្តូរ Cashback
   - `budget_screen.dart` — កំណត់ និងតាមដានថវិកាចំណាយប្រចាំខែ
   - `loan_deposit_screen.dart` — គណនាការប្រាក់កម្ចី (Loan Calculator) និងបើកបញ្ញើមានកាលកំណត់ (`users/{uid}/fixed_deposits`)
   - `scheduled_payments_screen.dart` — កាលវិភាគរំលឹកបង់ប្រាក់ប្រចាំខែ
   - `analytics_screen.dart` — វិភាគទិន្នន័យចំណូល-ចំណាយ
4. **គណនី និងការកំណត់ផ្ទាល់ខ្លួន (៤ អេក្រង់)**
   - `profile_screen.dart` — ព័ត៌មានផ្ទាល់ខ្លួន, លេខកុង USD/KHR, ភាសា, Dark Mode, Daily Limit, PIN & Password
   - `login_history_screen.dart` — ប្រវត្តិម៉ូឌែលទូរសព្ទ និងពេលវេលាចូលគណនី
   - `referral_screen.dart` — កូដណែនាំមិត្តភក្តិ និងស្ថិតិរង្វាន់
   - `background_picker_screen.dart` — រើសផ្ទៃខាងក្រោយទំព័រដើម

---

## ៤. ម៉ាស៊ីនមេឆ្លងធនាគារ — Interbank Gateway (`interbank-gateway/`)

បង្កើតឡើងដើម្បីឱ្យ **App ទូរសព្ទមិនភ្ជាប់ផ្ទាល់ទៅ Database របស់ DEMOBANK** ដោយប្រតិបត្តិការឆ្លងធនាគារទាំងអស់ត្រូវឆ្លងកាត់ Server-to-Server HTTPS JSON ប្រកបដោយសុវត្ថិភាព។

- **បច្ចេកវិទ្យា**: Node.js (`type: "module"`), Express `^4.21.2`, `firebase-admin` `^13.1.0`, `cors` `^2.8.5`, `dotenv` `^16.4.7`
- **Endpoints សំខាន់ៗ**:
  - `GET /` និង `GET /health` — ពិនិត្យស្ថានភាព Gateway ថាតើដំណើរការធម្មតាឬអត់
  - `POST /interbank_gateway` — ច្រកទទួលសំណើពីធនាគារដៃគូ (`DEMOBANK`) ដោយផ្ទៀងផ្ទាត់ Header `x-bank-code` និង `x-interbank-key`:
    - `action: "lookup"` — ស្វែងរកគណនី 9 ខ្ទង់ និងរូបិយប័ណ្ណក្នុង Firestore
    - `action: "credit"` — បញ្ចូលទឹកប្រាក់ជូនអតិថិជនក្នុង `runTransaction` ដោយពិនិត្យ `interbank_idempotency` ការពារកុំឱ្យចូលលុយស្ទួន
  - `POST /api/interbank/lookup` — ទាមទារ Firebase ID Token ពីអ្នកប្រើក្នុង App ដើម្បីសួរឈ្មោះគណនីនៅ `DEMOBANK`
  - `POST /api/interbank/transfer` — ទាមទារ Firebase ID Token + PIN 4 ខ្ទង់:
    1. កាត់លុយអ្នកផ្ញើជាបណ្តោះអាសន្ន (`pending`) ក្នុង Firestore Transaction
    2. ផ្ញើសំណើ `credit` ទៅ `DEMOBANK` Gateway
    3. បើជោគជ័យ (`HTTP 200`) -> កត់ត្រា `"success"`; **បើបរាជ័យ ឬ Timeout -> ធ្វើ Refund សងលុយចូលគណនីអ្នកផ្ញើវិញភ្លាមៗដោយស្វ័យប្រវត្តិ (Atomic Rollback)**
  - `POST /api/interbank/seed` និង `npm run seed` (`scripts/seed.js`) — បញ្ចូលទិន្នន័យធនាគារ `DEMOBANK` និង Sync គណនីអតិថិជនទៅ collection `accounts`

---

## ៥. ផ្ទាំងគ្រប់គ្រង Admin Web Dashboard (`bank-admin-web/`)

- **បច្ចេកវិទ្យា (`package.json`)**: React `^19.3.1`, Vite `^8.4.0`, Firebase SDK `^13.4.0`, `lucide-react` `^1.85.0`, `xlsx` `^0.18.5`
- **រចនាបថ & UX**:
  - ពុម្ពអក្សរ `Kantumruy Pro` + `Inter` (`index.html`, `index.css`)
  - គាំទ្រ **Dark Mode / Light Mode** ពេញលេញ
  - ប្រអប់សួរបញ្ជាក់ស្អាតផ្ទាល់ខ្លួន (`dialogState`) រួមទាំងពេលចុច **ចាកចេញ (Logout)**
  - គ្រប់តារាងទាំងអស់មានជួរឈរលេខរៀង (`ល.រ`)

### ផ្នែកទាំង ៨ ក្នុង Sidebar Admin Dashboard (`src/App.jsx`)

| ល.រ | ផ្ទាំង (Tab) | មុខងារសំខាន់ៗ |
| :---: | :--- | :--- |
| ១ | **ទិដ្ឋភាពទូទៅ & វិភាគ** (`analytics`) | សង្ខេបចំនួនអតិថិជន សមតុល្យ USD/KHR សរុប ក្រាហ្វប្រតិបត្តិការ 7 ថ្ងៃ វិភាគតាមប្រភេទ និង Top 5 Customers |
| ២ | **ប្រតិបត្តិការ** (`transactions`) | មើលប្រតិបត្តិការ Real-time, ចម្រោះតាមប្រភេទ កាលបរិច្ឆេទ ស្វែងរក, `ALL / USD / KHR` និងទាញយក **Excel (`.xlsx`)** |
| ៣ | **ឆ្លងធនាគារ** (`interbank`) | តាមដានប្រតិបត្តិការ Interbank Real-time, ពិនិត្យសុខភាព Gateway (`Ping`), បើក/បិទ ឬបន្ថែមធនាគារដៃគូ, ត្រួតពិនិត្យហានិភ័យ (Risk & Fraud Monitor) និងបោះពុម្ពរបាយការណ៍ (**Print / PDF**) |
| ៤ | **បញ្ញើមានកាលកំណត់** (`deposits`) | តាមដានផលប័ត្រ Fixed Deposits របស់អតិថិជន (`users/{uid}/fixed_deposits`) |
| ៥ | **គ្រប់គ្រងអតិថិជន** (`users`) | បំបែកដាច់រវាងកាត **System Administrators** (`Protected Staff Account • No Self-Deposit`, មិនអាចដំឡើងអតិថិជនជា Admin ផ្តេសផ្តាស) និងតារាងអតិថិជន, Quick Filter Chips (KYC / Frozen / Suspended), 1-click **Verify KYC**, ដាក់/ដកប្រាក់, បង្កកកាត, Daily Limit, មើល Login History និង Export Excel |
| ៦ | **សេចក្តីប្រកាស** (`announcements`) | បង្ហោះ និងលុបសេចក្តីប្រកាសពីរភាសាទៅកាន់ App ទូរសព្ទ |
| ៧ | **កំណត់ត្រា Admin** (`audit`) | កំណត់ត្រាសកម្មភាព Admin (Audit Logs) សម្រាប់តាមដានរាល់ការកែប្រែ |
| ៨ | **ការកំណត់** (`settings`) | កំណត់ព័ត៌មានធនាគារ និងបើក/បិទ **Maintenance Mode** |

---

## ៦. រចនាសម្ព័ន្ធទិន្នន័យ Firebase Firestore

- **`users/{uid}`** — ព័ត៌មានអតិថិជន/Admin, លេខកុង USD/KHR, សមតុល្យ, PIN, KYC, Daily Limit, Rewards
  - Subcollections: `login_history`, `scheduled_payments`, `fixed_deposits`, ។ល។
- **`accounts/{accountId}`** — គណនីស្តង់ដារសម្រាប់ប្រព័ន្ធឆ្លងធនាគារ (`userId`, `accountNo` 9 ខ្ទង់, `ownerName`, `currency`, `balanceMinor`, `availableBalanceMinor`, `status`, `createdAt`)
- **`transactions/{txId}`** — កំណត់ត្រាប្រតិបត្តិការទាំងក្នុងស្រុក និងឆ្លងធនាគារ (`direction: "interbank" | "internal"`, `fromBankCode`, `toBankCode`, `amountMinor`, `currency`, `balanceAfterMinor`, `reference`, `status`, `createdAt`)
- **`interbank_idempotency/{idempotencyKey}`** — ការពារប្រតិបត្តិការស្ទួន (`direction`, `fromBankCode`, `toBankCode`, `transferId`, `status`, `amountMinor`, `currency`, `createdAt`)
- **`banks/{bankCode}`** — បញ្ជីធនាគារដៃគូ (រួមមាន `DEMOBANK` ជាមួយ `khqrGui: "demobank@khqr"`, `isActive: true`)
- **`announcements/{docId}`** — សេចក្តីប្រកាសដែលផ្ញើពី Admin Web ទៅ Mobile App

---

## ៧. ការធ្វើតេស្ត និងការបើកដំណើរការក្នុងម៉ាស៊ីន (Run & Test)

### ១) Flutter Mobile App
```powershell
cd bank_app
flutter pub get
flutter test test/khqr_codec_test.dart   # តេស្ត EMVCo KHQR & CRC-16
flutter run
```

### ២) Admin Web Dashboard (`bank-admin-web/`)
```powershell
cd bank_app/bank-admin-web
npm install
npm run dev      # បើកលើ localhost
npm run lint     # ពិនិត្យកូដជាមួយ oxlint
npm run build    # Build ចូល dist/ សម្រាប់ Deploy
```

### ៣) Interbank Gateway (`interbank-gateway/`)
> **ចំណាំសុវត្ថិភាព:** ត្រូវកំណត់ Environment Variables តាមគំរូ `interbank-gateway/.env.example` (ដូចជា `INTERBANK_SHARED_SECRET` និង `FIREBASE_SERVICE_ACCOUNT_JSON`) ហើយ **ហាម** Push ឯកសារ `.env` ឬ `serviceAccountKey.json` ឡើង GitHub ជាដាច់ខាត។

```powershell
cd bank_app/interbank-gateway
npm install
npm test         # តេស្ត Gateway Logic
npm run seed     # Seed ធនាគារ DEMOBANK និង Sync គណនីទៅ Firestore
npm start        # បើកម៉ាស៊ីនមេ Gateway
```
