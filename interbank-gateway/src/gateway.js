import crypto from 'node:crypto';
import {
  buildAccountSnapshotState,
  cleanAccountNo,
  isValidAccountNo,
  locateAccountRefs,
  minorToMajor,
  normalizeCurrency,
  seedPartnerBanks,
} from './store.js';

class GatewayHttpError extends Error {
  constructor(statusCode, code, message) {
    super(message || code);
    this.statusCode = statusCode;
    this.code = code;
  }
}

function safeEqual(a, b) {
  const bufA = Buffer.from(String(a || ''), 'utf8');
  const bufB = Buffer.from(String(b || ''), 'utf8');
  if (bufA.length !== bufB.length || bufA.length === 0) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function generateReference() {
  return `IBK-${crypto.randomBytes(3).toString('hex').toUpperCase()}`;
}

export function createGatewayHandlers({
  db,
  auth,
  serverTimestamp,
  fetchImpl = globalThis.fetch,
  config,
}) {
  function verifyPartnerHeaders(req) {
    const incomingKey = req.header('x-interbank-key') || '';
    const incomingBank = String(req.header('x-bank-code') || '')
      .trim()
      .toUpperCase();

    if (!safeEqual(incomingKey, config.interbankSecret)) {
      throw new GatewayHttpError(401, 'INVALID_INTERBANK_KEY', 'Invalid x-interbank-key');
    }

    if (!incomingBank || incomingBank !== config.partnerBankCode) {
      throw new GatewayHttpError(403, 'UNAUTHORIZED_BANK', 'Unauthorized x-bank-code');
    }

    return incomingBank;
  }

  async function verifyFirebaseUser(req) {
    const authHeader = req.header('authorization') || '';
    const match = authHeader.match(/^Bearer\s+(.+)$/i);
    if (!match) {
      throw new GatewayHttpError(401, 'MISSING_AUTH_TOKEN', 'Missing Firebase ID token');
    }
    try {
      return await auth.verifyIdToken(match[1].trim());
    } catch {
      throw new GatewayHttpError(401, 'INVALID_AUTH_TOKEN', 'Invalid or expired Firebase ID token');
    }
  }

  async function resolvePartnerGatewayUrl(bankCode) {
    const upper = String(bankCode || '').trim().toUpperCase();
    const bankSnap = await db.collection('banks').doc(upper).get();
    if (bankSnap.exists) {
      const data = bankSnap.data();
      if (data?.isActive === false) {
        throw new GatewayHttpError(400, 'BANK_INACTIVE', `${upper} is currently inactive`);
      }
      if (data?.gatewayUrl) {
        return String(data.gatewayUrl).trim();
      }
    }
    if (upper === config.partnerBankCode) {
      return config.partnerGatewayUrl;
    }
    throw new GatewayHttpError(404, 'BANK_NOT_FOUND', `Unknown partner bank: ${upper}`);
  }

  /**
   * Partner-facing unified endpoint: POST /interbank_gateway
   * Supports action: "lookup" | "credit"
   */
  async function handlePartnerGateway(req, res) {
    try {
      const callerBankCode = verifyPartnerHeaders(req);
      const body = req.body || {};
      const action = String(body.action || '').trim().toLowerCase();

      if (action === 'lookup') {
        const accountNo = cleanAccountNo(body.accountNo);
        const requestedCurrency = body.currency ? normalizeCurrency(body.currency) : null;
        if (body.currency && !requestedCurrency) {
          return res.status(400).json({ exists: false, error: 'INVALID_CURRENCY' });
        }
        if (!isValidAccountNo(accountNo)) {
          return res.status(404).json({ exists: false, error: 'ACCOUNT_NOT_FOUND' });
        }

        const refs = await locateAccountRefs(db, accountNo);
        if (!refs) {
          return res.status(404).json({ exists: false, error: 'ACCOUNT_NOT_FOUND' });
        }

        const [accountSnap, userSnap] = await Promise.all([
          refs.accountRef ? refs.accountRef.get() : Promise.resolve(null),
          refs.userRef ? refs.userRef.get() : Promise.resolve(null),
        ]);

        const account = buildAccountSnapshotState({
          accountSnap,
          userSnap,
          accountNo,
          fallbackCurrency: refs.fallbackCurrency,
        });

        if (!account || account.status !== 'active') {
          return res.status(404).json({ exists: false, error: 'ACCOUNT_NOT_FOUND' });
        }

        if (requestedCurrency && account.currency !== requestedCurrency) {
          return res.status(400).json({ exists: false, error: 'CURRENCY_MISMATCH' });
        }

        return res.status(200).json({
          exists: true,
          bankCode: config.bankCode,
          accountNo: account.accountNo,
          ownerName: account.ownerName,
          currency: account.currency,
        });
      }

      if (action === 'credit') {
        const idempotencyKey = String(body.idempotencyKey || '').trim();
        const fromBankCode = String(body.fromBankCode || callerBankCode)
          .trim()
          .toUpperCase();
        const fromAccountNo = cleanAccountNo(body.fromAccountNo);
        const fromOwnerName = String(body.fromOwnerName || 'Partner Customer').trim();
        const toAccountNo = cleanAccountNo(body.toAccountNo);
        const amountMinor = Number(body.amountMinor);
        const currency = normalizeCurrency(body.currency);
        const note = body.note ? String(body.note).trim() : null;
        const reference = String(body.reference || generateReference()).trim();

        if (!idempotencyKey) {
          return res.status(400).json({ status: 'failed', error: 'MISSING_IDEMPOTENCY_KEY' });
        }
        if (!isValidAccountNo(toAccountNo)) {
          return res.status(404).json({ status: 'failed', error: 'ACCOUNT_NOT_FOUND' });
        }
        if (!currency) {
          return res.status(400).json({ status: 'failed', error: 'INVALID_CURRENCY' });
        }
        if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
          return res.status(400).json({ status: 'failed', error: 'INVALID_AMOUNT_MINOR' });
        }

        const refs = await locateAccountRefs(db, toAccountNo);
        if (!refs) {
          return res.status(404).json({ status: 'failed', error: 'ACCOUNT_NOT_FOUND' });
        }

        const idempRef = db.collection('interbank_idempotency').doc(idempotencyKey);

        const result = await db.runTransaction(async (tx) => {
          const idempSnap = await tx.get(idempRef);
          if (idempSnap.exists) {
            const existing = idempSnap.data();
            if (existing.status === 'success') {
              return {
                duplicate: true,
                status: 'success',
                transactionId: existing.transferId,
                recipientName: existing.recipientName || 'Customer',
                balanceAfterMinor: existing.balanceAfterMinor ?? 0,
              };
            }
          }

          const accountSnap = await tx.get(refs.accountRef);
          const userSnap = refs.userRef ? await tx.get(refs.userRef) : null;

          const account = buildAccountSnapshotState({
            accountSnap,
            userSnap,
            accountNo: toAccountNo,
            fallbackCurrency: refs.fallbackCurrency,
          });

          if (!account) {
            throw new GatewayHttpError(404, 'ACCOUNT_NOT_FOUND', 'Recipient account not found');
          }
          if (account.status !== 'active') {
            throw new GatewayHttpError(400, 'ACCOUNT_INACTIVE', 'Recipient account is not active');
          }
          if (account.currency !== currency) {
            throw new GatewayHttpError(
              400,
              'CURRENCY_MISMATCH',
              `Account currency is ${account.currency}, expected ${currency}`
            );
          }

          const newBalanceMinor = account.balanceMinor + amountMinor;
          const newAvailableMinor = account.availableBalanceMinor + amountMinor;
          const now = serverTimestamp();

          tx.set(
            refs.accountRef,
            {
              userId: account.userId,
              accountNo: account.accountNo,
              ownerName: account.ownerName,
              currency: account.currency,
              balanceMinor: newBalanceMinor,
              availableBalanceMinor: newAvailableMinor,
              status: 'active',
              ...(accountSnap.exists ? {} : { createdAt: now }),
              updatedAt: now,
            },
            { merge: true }
          );

          if (refs.userRef && userSnap?.exists) {
            tx.update(refs.userRef, {
              [account.userBalanceField]: minorToMajor(newBalanceMinor),
            });
          }

          const txRef = db.collection('transactions').doc();
          tx.set(txRef, {
            // Standardized Interbank Schema
            accountId: refs.accountRef.id,
            userId: account.userId,
            type: 'transfer_in',
            direction: 'interbank',
            fromBankCode,
            toBankCode: config.bankCode,
            counterpartyAccount: fromAccountNo,
            counterpartyName: fromOwnerName,
            amountMinor,
            currency,
            balanceAfterMinor: newBalanceMinor,
            reference,
            note,
            status: 'success',
            createdAt: now,
            // Existing bank_app & bank-admin-web compatibility fields
            amount: minorToMajor(amountMinor),
            senderId: fromBankCode,
            senderName: fromOwnerName,
            senderAccount: fromAccountNo,
            receiverId: account.userId,
            receiverName: account.ownerName,
            receiverAccount: account.accountNo,
            participants: account.userId ? [account.userId] : [],
            timestamp: now,
          });

          tx.set(idempRef, {
            direction: 'inbound',
            fromBankCode,
            toBankCode: config.bankCode,
            transferId: txRef.id,
            status: 'success',
            amountMinor,
            currency,
            recipientName: account.ownerName,
            balanceAfterMinor: newBalanceMinor,
            createdAt: now,
          });

          return {
            duplicate: false,
            status: 'success',
            transactionId: txRef.id,
            recipientName: account.ownerName,
            balanceAfterMinor: newBalanceMinor,
          };
        });

        return res.status(200).json(result);
      }

      return res.status(400).json({ error: 'UNSUPPORTED_ACTION' });
    } catch (err) {
      if (err instanceof GatewayHttpError) {
        return res.status(err.statusCode).json({
          status: 'failed',
          exists: false,
          error: err.code,
          message: err.message,
        });
      }
      return res.status(500).json({
        status: 'failed',
        error: 'INTERNAL_SERVER_ERROR',
        message: err?.message || 'Unexpected error',
      });
    }
  }

  /**
   * App-facing partner account lookup: POST /api/interbank/lookup
   */
  async function handleOutboundLookup(req, res) {
    try {
      await verifyFirebaseUser(req);
      const body = req.body || {};
      const bankCode = String(body.bankCode || config.partnerBankCode)
        .trim()
        .toUpperCase();
      const accountNo = cleanAccountNo(body.accountNo);
      const currency = body.currency ? normalizeCurrency(body.currency) : null;

      if (!isValidAccountNo(accountNo)) {
        return res.status(400).json({ exists: false, error: 'INVALID_ACCOUNT_NUMBER' });
      }
      if (body.currency && !currency) {
        return res.status(400).json({ exists: false, error: 'INVALID_CURRENCY' });
      }

      const gatewayUrl = await resolvePartnerGatewayUrl(bankCode);

      const response = await fetchImpl(gatewayUrl, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-bank-code': config.bankCode,
          'x-interbank-key': config.interbankSecret,
        },
        body: JSON.stringify({
          action: 'lookup',
          accountNo,
          ...(currency ? { currency } : {}),
        }),
        signal: AbortSignal.timeout(12000),
      });

      const text = await response.text();
      let data = {};
      try {
        data = text ? JSON.parse(text) : {};
      } catch {
        data = { exists: false, error: 'INVALID_PARTNER_RESPONSE' };
      }

      return res.status(response.status).json(data);
    } catch (err) {
      if (err instanceof GatewayHttpError) {
        return res.status(err.statusCode).json({ exists: false, error: err.code, message: err.message });
      }
      return res.status(502).json({
        exists: false,
        error: 'PARTNER_UNREACHABLE',
        message: err?.message || 'Unable to reach partner bank',
      });
    }
  }

  /**
   * App-facing outbound transfer: POST /api/interbank/transfer
   * Step 1: Atomic debit & pending record in Firestore
   * Step 2: HTTPS call to DEMOBANK interbank_gateway (action: credit)
   * Step 3a: Mark success on HTTP 200
   * Step 3b: Atomic compensating refund on ANY error/timeout
   */
  async function handleOutboundTransfer(req, res) {
    try {
      const decodedToken = await verifyFirebaseUser(req);
      const uid = decodedToken.uid;
      const body = req.body || {};

      const toBankCode = String(body.toBankCode || config.partnerBankCode)
        .trim()
        .toUpperCase();
      const toAccountNo = cleanAccountNo(body.toAccountNo);
      const currency = normalizeCurrency(body.currency);
      const amountMinor = Number(body.amountMinor);
      const pin = String(body.pin || '').trim();
      const note = body.note ? String(body.note).trim() : null;
      const isQrPayment = Boolean(body.isQrPayment);
      const counterpartyNameHint = String(body.toOwnerName || `${toBankCode} Customer`).trim();
      const idempotencyKey = String(body.idempotencyKey || crypto.randomUUID()).trim();
      const requestedFromAccountNo = cleanAccountNo(body.fromAccountNo);

      if (!isValidAccountNo(toAccountNo)) {
        return res.status(400).json({ status: 'failed', error: 'INVALID_RECIPIENT_ACCOUNT' });
      }
      if (!currency) {
        return res.status(400).json({ status: 'failed', error: 'INVALID_CURRENCY' });
      }
      if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
        return res.status(400).json({ status: 'failed', error: 'INVALID_AMOUNT_MINOR' });
      }
      if (pin.length !== 4) {
        return res.status(400).json({ status: 'failed', error: 'INVALID_PIN_FORMAT' });
      }

      const gatewayUrl = await resolvePartnerGatewayUrl(toBankCode);

      // Resolve sender account number from users/{uid} if not explicitly supplied
      const userRef = db.collection('users').doc(uid);
      const preUserSnap = await userRef.get();
      if (!preUserSnap.exists) {
        return res.status(404).json({ status: 'failed', error: 'SENDER_NOT_FOUND' });
      }
      const preUserData = preUserSnap.data();
      const savedPin = String(preUserData.pin || '').trim();
      if (savedPin.length !== 4) {
        return res.status(400).json({ status: 'failed', error: 'PIN_NOT_CONFIGURED' });
      }
      if (!safeEqual(savedPin, pin)) {
        return res.status(403).json({ status: 'failed', error: 'INCORRECT_PIN' });
      }

      const defaultAccNo =
        currency === 'KHR'
          ? cleanAccountNo(preUserData.accountNumberKhr || preUserData.accountNumber)
          : cleanAccountNo(preUserData.accountNumber);

      const fromAccountNo = requestedFromAccountNo || defaultAccNo;
      if (!isValidAccountNo(fromAccountNo)) {
        return res.status(400).json({ status: 'failed', error: 'INVALID_SENDER_ACCOUNT' });
      }

      const refs = await locateAccountRefs(db, fromAccountNo);
      const senderAccountRef = refs?.accountRef || db.collection('accounts').doc(fromAccountNo);
      const idempRef = db.collection('interbank_idempotency').doc(idempotencyKey);
      const reference = generateReference();

      // STEP 1: Atomic debit & pending state
      const step1 = await db.runTransaction(async (tx) => {
        const idempSnap = await tx.get(idempRef);
        if (idempSnap.exists) {
          const existing = idempSnap.data();
          if (existing.status === 'success') {
            return {
              alreadySucceeded: true,
              transactionId: existing.transferId,
              reference: existing.reference || reference,
              balanceAfterMinor: existing.balanceAfterMinor ?? 0,
              recipientName: existing.recipientName || counterpartyNameHint,
              senderAccountNo: fromAccountNo,
              senderName: preUserData.fullName || 'My Bank Customer',
            };
          }
          if (existing.status === 'pending') {
            throw new GatewayHttpError(409, 'TRANSFER_IN_PROGRESS', 'Transfer already in progress');
          }
          if (existing.status === 'failed') {
            throw new GatewayHttpError(409, 'DUPLICATE_FAILED_KEY', 'Idempotency key already failed');
          }
        }

        const accountSnap = await tx.get(senderAccountRef);
        const userSnap = await tx.get(userRef);

        const account = buildAccountSnapshotState({
          accountSnap,
          userSnap,
          accountNo: fromAccountNo,
          fallbackCurrency: currency,
        });

        if (!account || account.userId !== uid) {
          throw new GatewayHttpError(403, 'ACCOUNT_OWNERSHIP_ERROR', 'Sender does not own this account');
        }
        if (account.status !== 'active') {
          throw new GatewayHttpError(400, 'ACCOUNT_INACTIVE', 'Sender account is frozen or closed');
        }
        if (account.currency !== currency) {
          throw new GatewayHttpError(400, 'CURRENCY_MISMATCH', 'Sender account currency mismatch');
        }
        if (account.availableBalanceMinor < amountMinor) {
          throw new GatewayHttpError(400, 'INSUFFICIENT_FUNDS', 'Insufficient available balance');
        }

        const newBalanceMinor = account.balanceMinor - amountMinor;
        const newAvailableMinor = account.availableBalanceMinor - amountMinor;
        const now = serverTimestamp();

        tx.set(
          senderAccountRef,
          {
            userId: uid,
            accountNo: account.accountNo,
            ownerName: account.ownerName,
            currency: account.currency,
            balanceMinor: newBalanceMinor,
            availableBalanceMinor: newAvailableMinor,
            status: account.status,
            ...(accountSnap.exists ? {} : { createdAt: now }),
            updatedAt: now,
          },
          { merge: true }
        );

        tx.update(userRef, {
          [account.userBalanceField]: minorToMajor(newBalanceMinor),
        });

        const txRef = db.collection('transactions').doc();
        tx.set(txRef, {
          accountId: senderAccountRef.id,
          userId: uid,
          type: isQrPayment ? 'qr_payment' : 'transfer_out',
          direction: 'interbank',
          fromBankCode: config.bankCode,
          toBankCode,
          counterpartyAccount: toAccountNo,
          counterpartyName: counterpartyNameHint,
          amountMinor,
          currency,
          balanceAfterMinor: newBalanceMinor,
          reference,
          note,
          status: 'pending',
          createdAt: now,
          // Compatibility fields for bank_app UI
          amount: minorToMajor(amountMinor),
          senderId: uid,
          senderName: account.ownerName,
          senderAccount: account.accountNo,
          receiverId: `${toBankCode}:${toAccountNo}`,
          receiverName: counterpartyNameHint,
          receiverAccount: toAccountNo,
          participants: [uid],
          timestamp: now,
        });

        tx.set(idempRef, {
          direction: 'outbound',
          fromBankCode: config.bankCode,
          toBankCode,
          transferId: txRef.id,
          reference,
          status: 'pending',
          amountMinor,
          currency,
          createdAt: now,
        });

        return {
          alreadySucceeded: false,
          txRef,
          transactionId: txRef.id,
          senderAccountNo: account.accountNo,
          senderName: account.ownerName,
          userBalanceField: account.userBalanceField,
          balanceAfterMinor: newBalanceMinor,
        };
      });

      if (step1.alreadySucceeded) {
        return res.status(200).json({
          status: 'success',
          duplicate: true,
          transactionId: step1.transactionId,
          reference: step1.reference,
          amountMinor,
          currency,
          balanceAfterMinor: step1.balanceAfterMinor,
          recipientName: step1.recipientName,
        });
      }

      // STEP 2: Call Partner Gateway credit endpoint
      let partnerOk = false;
      let partnerData = {};
      let failureReason = 'PARTNER_CREDIT_FAILED';

      try {
        const partnerRes = await fetchImpl(gatewayUrl, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-bank-code': config.bankCode,
            'x-interbank-key': config.interbankSecret,
          },
          body: JSON.stringify({
            action: 'credit',
            idempotencyKey,
            fromBankCode: config.bankCode,
            fromAccountNo: step1.senderAccountNo,
            fromOwnerName: step1.senderName,
            toAccountNo,
            amountMinor,
            currency,
            note: note || '',
            reference,
          }),
          signal: AbortSignal.timeout(15000),
        });

        const text = await partnerRes.text();
        try {
          partnerData = text ? JSON.parse(text) : {};
        } catch {
          partnerData = {};
        }

        if (partnerRes.status === 200 && partnerData?.status === 'success') {
          partnerOk = true;
        } else {
          failureReason =
            partnerData?.message ||
            partnerData?.error ||
            `Partner returned HTTP ${partnerRes.status}`;
        }
      } catch (networkErr) {
        failureReason = networkErr?.message || 'Partner gateway timeout or network error';
      }

      // STEP 3a: Finalize success
      if (partnerOk) {
        const finalRecipientName = String(
          partnerData.recipientName || counterpartyNameHint
        ).trim();
        const partnerTxId = partnerData.transactionId ? String(partnerData.transactionId) : null;
        const now = serverTimestamp();

        await db.runTransaction(async (tx) => {
          tx.update(step1.txRef, {
            status: 'success',
            counterpartyName: finalRecipientName,
            receiverName: finalRecipientName,
            ...(partnerTxId ? { partnerTransactionId: partnerTxId } : {}),
            updatedAt: now,
          });
          tx.update(idempRef, {
            status: 'success',
            recipientName: finalRecipientName,
            balanceAfterMinor: step1.balanceAfterMinor,
            ...(partnerTxId ? { partnerTransactionId: partnerTxId } : {}),
            updatedAt: now,
          });
        });

        return res.status(200).json({
          status: 'success',
          transactionId: step1.transactionId,
          partnerTransactionId: partnerTxId,
          reference,
          amountMinor,
          currency,
          balanceAfterMinor: step1.balanceAfterMinor,
          senderAccountNo: step1.senderAccountNo,
          senderName: step1.senderName,
          toBankCode,
          toAccountNo,
          recipientName: finalRecipientName,
        });
      }

      // STEP 3b: Compensating atomic refund on failure
      const refundedBalanceMinor = await db.runTransaction(async (tx) => {
        const accountSnap = await tx.get(senderAccountRef);
        const userSnap = await tx.get(userRef);

        const account = buildAccountSnapshotState({
          accountSnap,
          userSnap,
          accountNo: step1.senderAccountNo,
          fallbackCurrency: currency,
        });

        const restoredBalanceMinor = (account?.balanceMinor ?? 0) + amountMinor;
        const restoredAvailableMinor = (account?.availableBalanceMinor ?? 0) + amountMinor;
        const now = serverTimestamp();

        tx.set(
          senderAccountRef,
          {
            balanceMinor: restoredBalanceMinor,
            availableBalanceMinor: restoredAvailableMinor,
            updatedAt: now,
          },
          { merge: true }
        );

        if (userSnap.exists) {
          tx.update(userRef, {
            [step1.userBalanceField]: minorToMajor(restoredBalanceMinor),
          });
        }

        tx.update(step1.txRef, {
          status: 'failed',
          failureReason,
          balanceAfterMinor: restoredBalanceMinor,
          updatedAt: now,
        });

        tx.update(idempRef, {
          status: 'failed',
          failureReason,
          updatedAt: now,
        });

        return restoredBalanceMinor;
      });

      return res.status(502).json({
        status: 'failed',
        error: 'PARTNER_CREDIT_FAILED',
        message: failureReason,
        refunded: true,
        balanceAfterMinor: refundedBalanceMinor,
        transactionId: step1.transactionId,
      });
    } catch (err) {
      if (err instanceof GatewayHttpError) {
        return res.status(err.statusCode).json({
          status: 'failed',
          error: err.code,
          message: err.message,
        });
      }
      return res.status(500).json({
        status: 'failed',
        error: 'INTERNAL_SERVER_ERROR',
        message: err?.message || 'Unexpected error',
      });
    }
  }

  /**
   * Optional helper endpoint (protected by x-interbank-key) to seed `banks/DEMOBANK`
   */
  async function handleSeedBanks(req, res) {
    try {
      const incomingKey = req.header('x-interbank-key') || '';
      if (!safeEqual(incomingKey, config.interbankSecret)) {
        return res.status(401).json({ error: 'INVALID_INTERBANK_KEY' });
      }
      await seedPartnerBanks(db, serverTimestamp());
      return res.status(200).json({ status: 'seeded', banks: ['DEMOBANK'] });
    } catch (err) {
      return res.status(500).json({ error: err?.message || 'Seed failed' });
    }
  }

  return {
    handlePartnerGateway,
    handleOutboundLookup,
    handleOutboundTransfer,
    handleSeedBanks,
  };
}
