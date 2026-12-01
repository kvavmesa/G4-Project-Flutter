# My Bank — Admin Web Dashboard

ផ្ទាំងគ្រប់គ្រងប្រព័ន្ធធនាគារឌីជីថលពេលជាក់ស្តែង (**Admin Portal**) បង្កើតឡើងដោយ **React + Vite** និងភ្ជាប់ផ្ទាល់ជាមួយ **Firebase Authentication** និង **Cloud Firestore** សម្រាប់គ្រប់គ្រងគណនីអតិថិជន ប្រតិបត្តិការហិរញ្ញវត្ថុ និងសេចក្តីប្រកាសទៅកាន់កម្មវិធីទូរសព្ទ **My Bank (Flutter App)**។

---

## មុខងារសំខាន់ៗ (Key Features)

### ១. ប្រព័ន្ធសុវត្ថិភាព និងកំណត់សិទ្ធិ Admin (`role: 'admin'`)
- **ការត្រួតពិនិត្យសិទ្ធិស្វ័យប្រវត្តិ (Admin Role Gate)៖** ផ្ទៀងផ្ទាត់ឯកសារ `users/{uid}` ក្នុង Firestore រាល់ពេល Login ឬ Refresh ទំព័រ។
- **ការការពារការចូលប្រើ៖** រារាំង និងចាកចេញ (Sign Out) ដោយស្វ័យប្រវត្តិចំពោះគណនីអតិថិជនធម្មតាដែលគ្មាន `role: "admin"`។
- **ការគ្រប់គ្រងសិទ្ធិអ្នកប្រើប្រាស់៖** អាចតម្លើង ឬដកសិទ្ធិ Admin ជូនគណនីផ្សេងទៀតបានផ្ទាល់ពីផ្ទាំងព័ត៌មានសុវត្ថិភាពរបស់អតិថិជន។

### ២. ទិដ្ឋភាពទូទៅ និងក្រាហ្វិកវិភាគ (Analytics & Overview Dashboard)
- **កាតសង្ខេបពេលជាក់ស្តែង (KPI Cards)៖** បង្ហាញចំនួនគណនីអតិថិជនសរុប សមតុល្យប្រាក់ដុល្លារសរុប (`USD $`) សមតុល្យប្រាក់រៀលសរុប (`KHR ៛`) និងចំនួនប្រតិបត្តិការសរុប។
- **វិភាគប្រតិបត្តិការតាមប្រភេទ៖** បង្ហាញសមាមាត្រភាគរយ និងទំហំទឹកប្រាក់តាមប្រភេទនីមួយៗ រួមមាន៖
  - ផ្ទេរប្រាក់ (`Transfer`) និង ដាក់ប្រាក់ (`Deposit`)
  - ដកប្រាក់ (`Withdraw`) និង ប្តូរប្រាក់ (`FX Exchange`)
  - ទូទាត់វិក្កយបត្រ (`Bill`) និង បញ្ចូលកាតទូរសព្ទ (`Top-Up`)
  - ប្រាក់ត្រឡប់វិញ (`Cashback`), ប្រាក់បញ្ញើមានកាលកំណត់ (`Fixed Deposit`) និង ទូទាត់តាមកាត (`Card Payment`)
- **សកម្មភាព ៧ ថ្ងៃចុងក្រោយ និងសមាមាត្ររូបិយប័ណ្ណ៖** បង្ហាញក្រាហ្វិកសរុបប្រចាំថ្ងៃរយៈពេល ៧ ថ្ងៃចុងក្រោយ ព្រមទាំងរបារប្រៀបធៀបការប្រើប្រាស់ `USD / KHR / FX`។

### ៣. ការតាមដានប្រតិបត្តិការផ្ទាល់ និងទាញយក Excel (Live Monitoring & Export)
- **ទិន្នន័យពេលជាក់ស្តែង៖** ធ្វើបច្ចុប្បន្នភាពភ្លាមៗពី Collection `transactions` ក្នុង Firestore។
- **ការចម្រោះ និងស្វែងរក៖** អាចចម្រោះប្រតិបត្តិការតាមរូបិយប័ណ្ណ (`ALL`, `USD`, `KHR`) ឬស្វែងរកតាមឈ្មោះអ្នកផ្ញើ-អ្នកទទួល លេខគណនី ប្រភេទប្រតិបត្តិការ ឬកំណត់ចំណាំ។
- **ទាញយកឯកសារ Excel (`.xlsx`)៖** ទាញយកទិន្នន័យប្រតិបត្តិការដែលបានចម្រោះចេញជាឯកសារ `.xlsx` ស្អាត និងគាំទ្រអក្សរខ្មែរ Unicode ពេញលេញតាមរយៈ **SheetJS (`xlsx`)**។

### ៤. ការគ្រប់គ្រងអតិថិជន និងជំនួយគណនី (Customer Management & Support)
- **បញ្ជីគណនីអតិថិជន៖** ស្វែងរកអតិថិជនតាមឈ្មោះ លេខទូរសព្ទ លេខគណនី `USD/KHR` ឬកូដណែនាំ ព្រមទាំងអាចទាញយកបញ្ជីអតិថិជនទាំងអស់ជាឯកសារ `.xlsx`។
- **ដាក់ប្រាក់រហ័ស (Quick Deposit)៖** បញ្ចូលទឹកប្រាក់ `USD` ឬ `KHR` ជូនអតិថិជន ដោយកត់ត្រាប្រវត្តិប្រតិបត្តិការចូលក្នុង `transactions` ដោយស្វ័យប្រវត្តិ។
- **ផ្ទាំងព័ត៌មានលម្អិត និងសុវត្ថិភាពអតិថិជន៖**
  - **ប្រវត្តិការចូលគណនី (`login_history`)៖** ពិនិត្យមើលប្រវត្តិ Login ១៥ លើកចុងក្រោយ រួមមានម៉ូឌែលទូរសព្ទ ប្រព័ន្ធប្រតិបត្តិការ និងថ្ងៃម៉ោង។
  - **កំណត់លេខ PIN ឡើងវិញ (`Reset PIN`)៖** លុបលេខ PIN ចាស់ (`pin: ""`) និងបិទ `appLockEnabled` បណ្តោះអាសន្ន ដើម្បីឱ្យអតិថិជនអាចកំណត់ PIN ថ្មីលើ App ទូរសព្ទពេលភ្លេច។
  - **បង្កក ឬបើកកាតនិម្មិត (`Freeze / Unfreeze Card`)៖** បិទ ឬបើកដំណើរការកាតរបស់អតិថិជនភ្លាមៗ (`virtualCardFrozen`)។
  - **ដកប្រាក់ / កែតម្រូវសមតុល្យ (`Admin Withdraw`)៖** កាត់ទឹកប្រាក់ពីគណនី `USD` ឬ `KHR` ដោយមានការផ្ទៀងផ្ទាត់សមតុល្យ និងកំណត់ចំណាំត្រឹមត្រូវ។

### ៥. ប្រព័ន្ធបង្ហោះសេចក្តីប្រកាស (Mobile App Announcements Publisher)
- បង្ហោះសេចក្តីប្រកាស ប្រូម៉ូសិន មុខងារថ្មី ឬការថែទាំប្រព័ន្ធ (ភាសាខ្មែរ និងអង់គ្លេស) ទៅកាន់ Collection `announcements` ដើម្បីបង្ហាញលើកម្មវិធីទូរសព្ទ **My Bank** ភ្លាមៗ។

---

## បច្ចេកវិទ្យាប្រើប្រាស់ (Tech Stack)

| ផ្នែក (Layer) | បច្ចេកវិទ្យា (Technology) |
| :--- | :--- |
| **Frontend Framework** | React 19 + Vite |
| **Authentication** | Firebase Authentication (Email/Password) |
| **Database** | Cloud Firestore (Real-time `onSnapshot`) |
| **Icons** | Lucide React (`lucide-react`) |
| **Excel Export** | SheetJS (`xlsx`) |

---

## រចនាសម្ព័ន្ធថតឯកសារ (Project Structure)

```text
bank-admin-web/
├── public/
│   ├── favicon.svg
│   └── icons.svg
├── src/
│   ├── App.jsx          # ផ្ទាំងគ្រប់គ្រងទាំង ៤ ទំព័រ និងមុខងារសុវត្ថិភាព Admin
│   ├── firebase.js      # ការកំណត់ការភ្ជាប់ Firebase Auth & Firestore
│   ├── index.css        # រចនាបថ Layout (Fixed Header/Tabs, Modal, Charts)
│   └── main.jsx         # ចំណុចចាប់ផ្តើមកម្មវិធី React
├── index.html
├── package.json
└── vite.config.js
```

---

## ការដំឡើង និងដំណើរការ (Setup & Run)

### ១. ដំឡើងកញ្ចប់បណ្ណាល័យ (Install Dependencies)
```bash
cd bank-admin-web
npm install
```

### ២. បើកដំណើរការក្នុងម៉ាស៊ីន (Development Server)
```bash
npm run dev
```
បើក Browser រួចចូលទៅកាន់ **`http://localhost:5173`**។

### ៣. កំណត់សិទ្ធិគណនី Admin ក្នុង Firestore
1. ចូលទៅកាន់ **Firebase Console → Firestore Database → `users` Collection**។
2. បើក Document នៃគណនីដែលត្រូវធ្វើជា Admin រួចបន្ថែម Field៖
   - **Field:** `role`
   - **Type:** `string`
   - **Value:** `admin`

### ៤. បង្កើតឯកសារសម្រាប់ Deploy (Production Build)
```bash
npm run build
```
