import 'dotenv/config';
import { getFirebaseServices } from '../src/firebase.js';
import {
  cleanAccountNo,
  isValidAccountNo,
  majorToMinor,
  seedPartnerBanks,
} from '../src/store.js';

async function main() {
  const { db, FieldValue } = getFirebaseServices();
  const now = FieldValue.serverTimestamp();

  await seedPartnerBanks(db, now);
  console.log('Seeded banks/DEMOBANK');

  // Sync existing `users` docs into `accounts` collection so schema matches spec
  const usersSnap = await db.collection('users').get();
  let synced = 0;
  let sampleUsd = null;
  let sampleKhr = null;

  for (const userDoc of usersSnap.docs) {
    const data = userDoc.data();
    const uid = userDoc.id;
    const ownerName = String(data.fullName || 'My Bank Customer').trim();

    const usdAcc = cleanAccountNo(data.accountNumber);
    if (isValidAccountNo(usdAcc)) {
      if (!sampleUsd) sampleUsd = `${usdAcc} (${ownerName})`;
      const usdMinor = majorToMinor(data.balance || 0);
      await db
        .collection('accounts')
        .doc(usdAcc)
        .set(
          {
            userId: uid,
            accountNo: usdAcc,
            ownerName,
            currency: 'USD',
            balanceMinor: usdMinor,
            availableBalanceMinor: usdMinor,
            status: 'active',
            createdAt: data.createdAt || now,
            updatedAt: now,
          },
          { merge: true }
        );
      synced++;
    }

    const khrAcc = cleanAccountNo(data.accountNumberKhr);
    if (isValidAccountNo(khrAcc)) {
      if (!sampleKhr) sampleKhr = `${khrAcc} (${ownerName})`;
      const khrMinor = majorToMinor(data.balanceKhr || 0);
      await db
        .collection('accounts')
        .doc(khrAcc)
        .set(
          {
            userId: uid,
            accountNo: khrAcc,
            ownerName,
            currency: 'KHR',
            balanceMinor: khrMinor,
            availableBalanceMinor: khrMinor,
            status: 'active',
            createdAt: data.createdAt || now,
            updatedAt: now,
          },
          { merge: true }
        );
      synced++;
    }
  }

  console.log(`Synced ${synced} account(s) from users -> accounts`);
  if (sampleUsd) console.log(`Sample MYBANK USD test account: ${sampleUsd}`);
  if (sampleKhr) console.log(`Sample MYBANK KHR test account: ${sampleKhr}`);
}

main().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
