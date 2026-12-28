const test = require('node:test');
const assert = require('node:assert/strict');
const {
  createSubmitSettlement,
  createReviewSettlement,
} = require('./commission_settlements');

function createFirestore(seed = {}) {
  const documents = new Map(Object.entries(seed));
  const reference = (collection, id) => {
    const path = `${collection}/${id}`;
    return {
      path,
      async get() {
        const value = documents.get(path);
        return {
          exists: value !== undefined,
          data: () => value,
        };
      },
    };
  };
  const firestore = {
    collection(name) {
      return {
        doc(id) {
          return reference(name, id);
        },
        where(field, operator, value) {
          return {
            isQuery: true,
            collection: name,
            field,
            operator,
            value,
          };
        },
      };
    },
    async runTransaction(callback) {
      const writes = [];
      const transaction = {
        async get(ref) {
          if (ref.isQuery) {
            const docs = [...documents.entries()]
              .filter(([path, value]) =>
                path.startsWith(`${ref.collection}/`) &&
                value[ref.field] === ref.value)
              .map(([path, value]) => ({
                id: path.slice(ref.collection.length + 1),
                data: () => value,
              }));
            return { docs };
          }
          const value = documents.get(ref.path);
          return {
            exists: value !== undefined,
            data: () => value,
          };
        },
        set(ref, value) {
          writes.push({ type: 'set', path: ref.path, value });
        },
        update(ref, value) {
          writes.push({ type: 'update', path: ref.path, value });
        },
      };
      const result = await callback(transaction);
      for (const write of writes) {
        if (write.type === 'set') {
          documents.set(write.path, write.value);
        } else {
          const current = documents.get(write.path);
          if (current === undefined) throw new Error(`Missing ${write.path}`);
          documents.set(write.path, { ...current, ...write.value });
        }
      }
      return result;
    },
  };
  return { firestore, documents };
}

function commissionFixture(overrides = {}) {
  return {
    bookingId: 'booking1',
    ownerId: 'owner1',
    commissionAmountPaise: 153000,
    ownerSharePaise: 4947000,
    totalBookingAmountPaise: 5100000,
    receivedAmountPaise: 0,
    pendingSettlementId: '',
    pendingAmountPaise: 0,
    status: 'pending',
    commissionStatus: 'pending',
    ...overrides,
  };
}

function settlementRequest(settlementId, amountPaise = 50000) {
  return {
    auth: { uid: 'owner1' },
    data: {
      commissionId: 'booking1',
      settlementId,
      amountPaise,
      paymentMethod: 'Easypaisa',
      senderAccount: '03001234567',
      transactionReference: `TXN-${settlementId}`,
      proofStoragePath:
        `commission_settlement_proofs/owner1/${settlementId}/proof`,
    },
  };
}

function adminReviewRequest(settlementId, decision = 'approve') {
  return {
    auth: { uid: 'admin1' },
    data: { settlementId, decision },
  };
}

function configuredMethods() {
  return {
    easypaisa: {
      enabled: true,
      accountHolder: 'Platform Admin',
      accountNumber: '03000000000',
    },
    jazzcash: {
      enabled: true,
      accountHolder: 'Platform Admin',
      accountNumber: '03000000001',
    },
    bank_transfer: {
      enabled: true,
      accountHolder: 'Platform Admin',
      accountNumber: '000012345678',
      bankName: 'Test Bank',
    },
  };
}

function createStorage() {
  return {
    bucket: () => ({
      file: () => ({
        getMetadata: async () => [
          { size: '100', contentType: 'image/png' },
        ],
      }),
    }),
  };
}

test('callable submission reserves a single outstanding amount', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture(),
    'system_config/payment_methods': configuredMethods(),
  });
  const submit = createSubmitSettlement({
    firestore,
    storage: createStorage(),
  });

  await submit.run(settlementRequest('settlement1'));
  assert.equal(
    documents.get('commissions/booking1').pendingSettlementId,
    'settlement1',
  );
  assert.equal(
    documents.get('commissions/booking1').pendingAmountPaise,
    50000,
  );
  await assert.rejects(
    submit.run(settlementRequest('settlement2', 1)),
    { code: 'already-exists' },
  );
});

test('callable approval clears the reservation and cannot credit twice', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture({
      pendingSettlementId: 'settlement1',
      pendingAmountPaise: 50000,
      status: 'submitted',
      commissionStatus: 'submitted',
    }),
    'settlements/settlement1': {
      settlementId: 'settlement1',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 50000,
      status: 'pending_verification',
    },
    'users/admin1': { role: 'admin' },
  });
  const review = createReviewSettlement({
    firestore,
    logger: { info: () => {} },
  });

  await review.run(adminReviewRequest('settlement1'));
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise,
    50000,
  );
  assert.equal(
    documents.get('commissions/booking1').pendingSettlementId,
    '',
  );
  assert.equal(
    documents.get('commissions/booking1').pendingAmountPaise,
    0,
  );
  assert.equal(
    documents.get('commissions/booking1').status,
    'partially_received',
  );
  assert.equal(
    documents.get('settlements/settlement1').status,
    'received',
  );
  await assert.rejects(
    review.run(adminReviewRequest('settlement1')),
    { code: 'failed-precondition' },
  );
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise,
    50000,
  );
});

test('callable rejection clears the reservation without recording receipt', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture({
      pendingSettlementId: 'settlement1',
      pendingAmountPaise: 50000,
      status: 'submitted',
      commissionStatus: 'submitted',
    }),
    'settlements/settlement1': {
      settlementId: 'settlement1',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 50000,
      status: 'pending_verification',
    },
    'users/admin1': { role: 'admin' },
  });
  const review = createReviewSettlement({
    firestore,
    logger: { info: () => {} },
  });

  await review.run({
    ...adminReviewRequest('settlement1', 'reject'),
    data: {
      settlementId: 'settlement1',
      decision: 'reject',
      reason: 'Transfer not found.',
    },
  });
  assert.equal(
    documents.get('commissions/booking1').pendingSettlementId,
    '',
  );
  assert.equal(
    documents.get('commissions/booking1').pendingAmountPaise,
    0,
  );
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise,
    0,
  );
  assert.equal(documents.get('commissions/booking1').status, 'pending');
});

test('callable review accepts a direct-Firestore settlement reservation', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture({
      pendingSettlementId: 'direct-settlement',
      pendingAmountPaise: 153000,
      status: 'submitted',
      commissionStatus: 'submitted',
    }),
    'settlements/direct-settlement': {
      settlementId: 'direct-settlement',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 153000,
      status: 'pending_verification',
    },
    'users/admin1': { role: 'admin' },
  });
  const review = createReviewSettlement({
    firestore,
    logger: { info: () => {} },
  });

  await review.run(adminReviewRequest('direct-settlement'));
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise,
    153000,
  );
  assert.equal(
    documents.get('commissions/booking1').pendingSettlementId,
    '',
  );
  assert.equal(documents.get('commissions/booking1').status, 'received');
});

test('callable review safely handles a legacy settlement without reservation fields', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture({
      status: 'submitted',
      commissionStatus: 'submitted',
    }),
    'settlements/legacy-settlement': {
      settlementId: 'legacy-settlement',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 50000,
      status: 'pending_verification',
    },
    'users/admin1': { role: 'admin' },
  });
  const review = createReviewSettlement({
    firestore,
    logger: { info: () => {} },
  });

  await review.run(adminReviewRequest('legacy-settlement'));
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise,
    50000,
  );
  assert.equal(
    documents.get('commissions/booking1').pendingSettlementId,
    '',
  );
  assert.equal(
    documents.get('commissions/booking1').pendingAmountPaise,
    0,
  );
});

test('callable review rejects ambiguous legacy pending settlements', async () => {
  const { firestore, documents } = createFirestore({
    'commissions/booking1': commissionFixture({
      status: 'submitted',
      commissionStatus: 'submitted',
    }),
    'settlements/legacy-settlement': {
      settlementId: 'legacy-settlement',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 50000,
      status: 'pending_verification',
    },
    'settlements/duplicate-settlement': {
      settlementId: 'duplicate-settlement',
      commissionId: 'booking1',
      ownerId: 'owner1',
      amountPaise: 50000,
      status: 'pending_verification',
    },
    'users/admin1': { role: 'admin' },
  });
  const review = createReviewSettlement({
    firestore,
    logger: { info: () => {} },
  });

  await assert.rejects(
    review.run(adminReviewRequest('legacy-settlement')),
    { code: 'failed-precondition' },
  );
  assert.equal(
    documents.get('commissions/booking1').receivedAmountPaise || 0,
    0,
  );
  assert.equal(
    documents.get('settlements/legacy-settlement').status,
    'pending_verification',
  );
});
