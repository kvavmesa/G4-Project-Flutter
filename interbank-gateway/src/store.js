export const MINOR_FACTOR = 100;

export function majorToMinor(amount) {
  return Math.round(Number(amount || 0) * MINOR_FACTOR);
}

export function minorToMajor(amountMinor) {
  return Number((Number(amountMinor || 0) / MINOR_FACTOR).toFixed(2));
}

export function cleanAccountNo(raw) {
  return String(raw || '').replace(/\s+/g, '').trim();
}

export function isValidAccountNo(accountNo) {
  return /^\d{9}$/.test(accountNo);
}

export function normalizeCurrency(raw) {
  const cur = String(raw || '').trim().toUpperCase();
  if (cur === 'USD' || cur === 'KHR') return cur;
  return null;
}

/**
 * Locate an account in `accounts` collection, with fallback to `users` collection
 * (`accountNumber` for USD, `accountNumberKhr` for KHR).
 */
export async function locateAccountRefs(db, accountNo) {
  const clean = cleanAccountNo(accountNo);
  if (!clean) return null;

  const accSnap = await db
    .collection('accounts')
    .where('accountNo', '==', clean)
    .limit(1)
    .get();

  if (!accSnap.empty) {
    const doc = accSnap.docs[0];
    const data = doc.data();
    const userRef = data.userId ? db.collection('users').doc(data.userId) : null;
    return {
      accountRef: doc.ref,
      accountExists: true,
      userRef,
      fallbackCurrency: data.currency || 'USD',
    };
  }

  const usdUserSnap = await db
    .collection('users')
    .where('accountNumber', '==', clean)
    .limit(1)
    .get();

  if (!usdUserSnap.empty) {
    const userDoc = usdUserSnap.docs[0];
    return {
      accountRef: db.collection('accounts').doc(clean),
      accountExists: false,
      userRef: userDoc.ref,
      fallbackCurrency: 'USD',
    };
  }

  const khrUserSnap = await db
    .collection('users')
    .where('accountNumberKhr', '==', clean)
    .limit(1)
    .get();

  if (!khrUserSnap.empty) {
    const userDoc = khrUserSnap.docs[0];
    return {
      accountRef: db.collection('accounts').doc(clean),
      accountExists: false,
      userRef: userDoc.ref,
      fallbackCurrency: 'KHR',
    };
  }

  return null;
}

/**
 * Normalize account state from `accounts` and/or `users` document snapshots.
 */
export function buildAccountSnapshotState({
  accountSnap,
  userSnap,
  accountNo,
  fallbackCurrency,
}) {
  const accData = accountSnap?.exists ? accountSnap.data() : null;
  const userData = userSnap?.exists ? userSnap.data() : null;

  if (!accData && !userData) return null;

  const currency =
    normalizeCurrency(accData?.currency) ||
    normalizeCurrency(fallbackCurrency) ||
    'USD';
  const userBalanceField = currency === 'KHR' ? 'balanceKhr' : 'balance';

  let balanceMinor;
  let availableBalanceMinor;

  if (accData && typeof accData.balanceMinor === 'number') {
    balanceMinor = accData.balanceMinor;
    availableBalanceMinor =
      typeof accData.availableBalanceMinor === 'number'
        ? accData.availableBalanceMinor
        : accData.balanceMinor;
  } else {
    const major = Number(userData?.[userBalanceField] ?? 0);
    balanceMinor = majorToMinor(major);
    availableBalanceMinor = balanceMinor;
  }

  const status = accData?.status || 'active';
  const ownerName = (
    accData?.ownerName ||
    userData?.fullName ||
    'My Bank Customer'
  )
    .toString()
    .trim();
  const userId = (accData?.userId || userSnap?.id || '').toString();

  return {
    accountId: accountSnap?.id || accountNo,
    accountNo: accData?.accountNo || accountNo,
    userId,
    ownerName,
    currency,
    balanceMinor,
    availableBalanceMinor,
    status,
    userBalanceField,
  };
}

/**
 * Seed partner bank document in `banks/DEMOBANK` if missing.
 */
export async function seedPartnerBanks(db, serverTimestamp) {
  await db
    .collection('banks')
    .doc('DEMOBANK')
    .set(
      {
        code: 'DEMOBANK',
        nameEn: 'Demo Bank',
        nameKh: 'ធនាគារសាកល្បង (Demo Bank)',
        khqrGui: 'demobank@khqr',
        isActive: true,
        updatedAt: serverTimestamp,
      },
      { merge: true }
    );
}
