import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app.js';

function createMemoryFirestore(initialData = {}) {
  const store = new Map();

  for (const [colName, docs] of Object.entries(initialData)) {
    const colMap = new Map();
    for (const [id, data] of Object.entries(docs)) {
      colMap.set(id, structuredClone(data));
    }
    store.set(colName, colMap);
  }

  function ensureCol(colName) {
    if (!store.has(colName)) store.set(colName, new Map());
    return store.get(colName);
  }

  function makeDocRef(colName, docId) {
    return {
      id: docId,
      path: `${colName}/${docId}`,
      async get() {
        const data = ensureCol(colName).get(docId);
        return {
          id: docId,
          ref: this,
          exists: data !== undefined,
          data: () => (data !== undefined ? structuredClone(data) : undefined),
        };
      },
      async set(data, opts = {}) {
        const col = ensureCol(colName);
        if (opts.merge && col.has(docId)) {
          col.set(docId, { ...col.get(docId), ...structuredClone(data) });
        } else {
          col.set(docId, structuredClone(data));
        }
      },
      async update(data) {
        const col = ensureCol(colName);
        if (!col.has(docId)) throw new Error(`Missing doc ${colName}/${docId}`);
        col.set(docId, { ...col.get(docId), ...structuredClone(data) });
      },
    };
  }

  let autoCounter = 0;

  return {
    _store: store,
    collection(colName) {
      return {
        doc(docId) {
          const id = docId || `auto_${++autoCounter}`;
          return makeDocRef(colName, id);
        },
        where(field, op, value) {
          assert.equal(op, '==');
          return {
            limit(n) {
              return {
                async get() {
                  const col = ensureCol(colName);
                  const matches = [];
                  for (const [id, data] of col.entries()) {
                    if (data[field] === value) {
                      matches.push({
                        id,
                        ref: makeDocRef(colName, id),
                        exists: true,
                        data: () => structuredClone(data),
                      });
                    }
                    if (matches.length >= n) break;
                  }
                  return { empty: matches.length === 0, docs: matches };
                },
              };
            },
          };
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        async get(ref) {
          return ref.get();
        },
        set(ref, data, opts) {
          return ref.set(data, opts);
        },
        update(ref, data) {
          return ref.update(data);
        },
      };
      return fn(tx);
    },
  };
}

async function startTestServer(app) {
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  return {
    baseUrl: `http://127.0.0.1:${addr.port}`,
    close: () => new Promise((resolve) => server.close(resolve)),
  };
}

test('Partner gateway enforces auth headers, lookup, credit, and idempotency', async () => {
  const db = createMemoryFirestore({
    users: {
      uid_dara: {
        fullName: 'Dara Vong',
        accountNumber: '001123456',
        accountNumberKhr: '002123456',
        balance: 50.0,
        balanceKhr: 100000,
        pin: '1234',
      },
    },
  });

  const auth = { async verifyIdToken() { return { uid: 'uid_dara' }; } };
  const config = {
    bankCode: 'MYBANK',
    bankName: 'My Bank',
    khqrGui: 'mybank@khqr',
    interbankSecret: 'SECRET_123',
    partnerBankCode: 'DEMOBANK',
    partnerGatewayUrl: 'https://partner.example/interbank_gateway',
  };

  const app = createApp({
    db,
    auth,
    serverTimestamp: () => 'SERVER_TS',
    config,
  });
  const srv = await startTestServer(app);

  try {
    // 1. Unauthorized key
    const unauthRes = await fetch(`${srv.baseUrl}/interbank_gateway`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-bank-code': 'DEMOBANK',
        'x-interbank-key': 'WRONG',
      },
      body: JSON.stringify({ action: 'lookup', accountNo: '001123456' }),
    });
    assert.equal(unauthRes.status, 401);

    // 2. Valid lookup (fallback from users)
    const lookupRes = await fetch(`${srv.baseUrl}/interbank_gateway`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-bank-code': 'DEMOBANK',
        'x-interbank-key': 'SECRET_123',
      },
      body: JSON.stringify({ action: 'lookup', accountNo: '001123456', currency: 'USD' }),
    });
    assert.equal(lookupRes.status, 200);
    const lookupJson = await lookupRes.json();
    assert.deepEqual(lookupJson, {
      exists: true,
      bankCode: 'MYBANK',
      accountNo: '001123456',
      ownerName: 'Dara Vong',
      currency: 'USD',
    });

    // 3. Currency mismatch -> 400
    const mismatchRes = await fetch(`${srv.baseUrl}/interbank_gateway`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-bank-code': 'DEMOBANK',
        'x-interbank-key': 'SECRET_123',
      },
      body: JSON.stringify({ action: 'lookup', accountNo: '001123456', currency: 'KHR' }),
    });
    assert.equal(mismatchRes.status, 400);
    assert.equal((await mismatchRes.json()).error, 'CURRENCY_MISMATCH');

    // 4. Credit +$15.00 (1500 minor units)
    const creditPayload = {
      action: 'credit',
      idempotencyKey: 'idem-inbound-1',
      fromBankCode: 'DEMOBANK',
      fromAccountNo: '111222333',
      fromOwnerName: 'Sokha M.',
      toAccountNo: '001123456',
      amountMinor: 1500,
      currency: 'USD',
      note: 'Dinner',
      reference: 'IBK-8F21A9',
    };

    const creditRes1 = await fetch(`${srv.baseUrl}/interbank_gateway`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-bank-code': 'DEMOBANK',
        'x-interbank-key': 'SECRET_123',
      },
      body: JSON.stringify(creditPayload),
    });
    assert.equal(creditRes1.status, 200);
    const creditJson1 = await creditRes1.json();
    assert.equal(creditJson1.status, 'success');
    assert.equal(creditJson1.duplicate, false);
    assert.equal(creditJson1.balanceAfterMinor, 6500); // $50.00 + $15.00 = $65.00
    assert.equal(db._store.get('users').get('uid_dara').balance, 65);
    assert.equal(db._store.get('accounts').get('001123456').balanceMinor, 6500);

    // 5. Duplicate credit with same idempotencyKey -> no double credit
    const creditRes2 = await fetch(`${srv.baseUrl}/interbank_gateway`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-bank-code': 'DEMOBANK',
        'x-interbank-key': 'SECRET_123',
      },
      body: JSON.stringify(creditPayload),
    });
    assert.equal(creditRes2.status, 200);
    const creditJson2 = await creditRes2.json();
    assert.equal(creditJson2.duplicate, true);
    assert.equal(creditJson2.transactionId, creditJson1.transactionId);
    assert.equal(db._store.get('users').get('uid_dara').balance, 65);
  } finally {
    await srv.close();
  }
});

test('Outbound transfer commits on partner 200 and refunds atomically on partner failure', async () => {
  const db = createMemoryFirestore({
    users: {
      uid_sender: {
        fullName: 'Bora Keo',
        accountNumber: '001654321',
        balance: 100.0,
        pin: '4321',
      },
    },
  });

  const auth = { async verifyIdToken() { return { uid: 'uid_sender' }; } };
  const config = {
    bankCode: 'MYBANK',
    bankName: 'My Bank',
    khqrGui: 'mybank@khqr',
    interbankSecret: 'SECRET_123',
    partnerBankCode: 'DEMOBANK',
    partnerGatewayUrl: 'https://partner.example/interbank_gateway',
  };

  let partnerShouldFail = false;
  const mockFetch = async (url, init) => {
    if (url === 'https://partner.example/interbank_gateway') {
      const body = JSON.parse(init.body);
      assert.equal(body.action, 'credit');
      assert.equal(init.headers['x-bank-code'], 'MYBANK');
      assert.equal(init.headers['x-interbank-key'], 'SECRET_123');
      if (partnerShouldFail) {
        return new Response(JSON.stringify({ status: 'failed', error: 'PARTNER_DOWN' }), {
          status: 500,
        });
      }
      return new Response(
        JSON.stringify({
          status: 'success',
          transactionId: 'demo-tx-99',
          recipientName: 'Sokha M.',
          balanceAfterMinor: 9000,
        }),
        { status: 200 }
      );
    }
    throw new Error(`Unexpected fetch URL: ${url}`);
  };

  const app = createApp({
    db,
    auth,
    serverTimestamp: () => 'SERVER_TS',
    fetchImpl: mockFetch,
    config,
  });
  const srv = await startTestServer(app);

  try {
    // 1. Successful outbound transfer of $12.50 (1250 minor)
    const okRes = await fetch(`${srv.baseUrl}/api/interbank/transfer`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: 'Bearer valid-token',
      },
      body: JSON.stringify({
        toBankCode: 'DEMOBANK',
        toAccountNo: '987654321',
        amountMinor: 1250,
        currency: 'USD',
        pin: '4321',
        note: 'Lunch',
        idempotencyKey: 'idem-out-1',
      }),
    });
    assert.equal(okRes.status, 200);
    const okJson = await okRes.json();
    assert.equal(okJson.status, 'success');
    assert.equal(okJson.balanceAfterMinor, 8750);
    assert.equal(db._store.get('users').get('uid_sender').balance, 87.5);
    assert.equal(db._store.get('accounts').get('001654321').balanceMinor, 8750);

    // 2. Partner failure -> atomic refund back to $87.50 (8750 minor)
    partnerShouldFail = true;
    const failRes = await fetch(`${srv.baseUrl}/api/interbank/transfer`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: 'Bearer valid-token',
      },
      body: JSON.stringify({
        toBankCode: 'DEMOBANK',
        toAccountNo: '987654321',
        amountMinor: 2000,
        currency: 'USD',
        pin: '4321',
        note: 'Should refund',
        idempotencyKey: 'idem-out-2',
      }),
    });
    assert.equal(failRes.status, 502);
    const failJson = await failRes.json();
    assert.equal(failJson.status, 'failed');
    assert.equal(failJson.refunded, true);
    assert.equal(failJson.balanceAfterMinor, 8750);
    assert.equal(db._store.get('users').get('uid_sender').balance, 87.5);
    assert.equal(db._store.get('accounts').get('001654321').balanceMinor, 8750);
    assert.equal(db._store.get('interbank_idempotency').get('idem-out-2').status, 'failed');
  } finally {
    await srv.close();
  }
});
