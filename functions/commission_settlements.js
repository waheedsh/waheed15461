const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { FieldValue } = require('firebase-admin/firestore');

async function requireOwner(context) {
  if (!context.auth) throw new HttpsError('unauthenticated', 'Authentication required.');
  return context.auth.uid;
}

async function requireAdmin(firestore, context) {
  if (!context.auth) throw new HttpsError('unauthenticated', 'Authentication required.');
  const profile = await firestore.collection('users').doc(context.auth.uid).get();
  if (!profile.exists || String(profile.data()?.role || '').toLowerCase() !== 'admin') {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }
  return context.auth.uid;
}

function paiseFromRequest(value) {
  const amount = Number(value);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new HttpsError('invalid-argument', 'Amount must be a positive integer number of paise.');
  }
  return amount;
}

function createSubmitSettlement({ firestore, storage }) {
  return onCall({ region: 'us-central1' }, async (request) => {
    const ownerId = await requireOwner(request);
    const data = request.data || {};
    const commissionId = String(data.commissionId || '').trim();
    const settlementId = String(data.settlementId || '').trim();
    const amountPaise = paiseFromRequest(data.amountPaise);
    const paymentMethod = String(data.paymentMethod || '').trim();
    const senderAccount = String(data.senderAccount || '').trim();
    const transactionReference = String(data.transactionReference || '').trim();
    const proofStoragePath = String(data.proofStoragePath || '').trim();

    if (!commissionId || !settlementId || !['Easypaisa', 'JazzCash', 'Bank Transfer'].includes(paymentMethod)) {
      throw new HttpsError('invalid-argument', 'Commission, settlement, and valid payment method are required.');
    }
    if (!senderAccount || !transactionReference || !proofStoragePath) {
      throw new HttpsError('invalid-argument', 'Sender account, transaction reference, and payment proof are required.');
    }
    if (senderAccount.length > 40 || transactionReference.length > 120) {
      throw new HttpsError('invalid-argument', 'Sender account or transaction reference is too long.');
    }
    if (proofStoragePath !== `commission_settlement_proofs/${ownerId}/${settlementId}/proof`) {
      throw new HttpsError('invalid-argument', 'Payment proof path is invalid.');
    }

    const methodIds = {
      Easypaisa: 'easypaisa',
      JazzCash: 'jazzcash',
      'Bank Transfer': 'bank_transfer',
    };
    const paymentMethods = await firestore.collection('system_config').doc('payment_methods').get();
    const configuredMethod = paymentMethods.data()?.[methodIds[paymentMethod]];
    if (
      configuredMethod?.enabled !== true ||
      !String(configuredMethod.accountHolder || '').trim() ||
      !String(configuredMethod.accountNumber || '').trim() ||
      (paymentMethod === 'Bank Transfer' && !String(configuredMethod.bankName || '').trim())
    ) {
      throw new HttpsError('failed-precondition', 'This payment method is not currently configured by the administrator.');
    }

    try {
      const [metadata] = await storage.bucket().file(proofStoragePath).getMetadata();
      const size = Number(metadata.size || 0);
      if (
        size <= 0 ||
        size > 5 * 1024 * 1024 ||
        !['image/jpeg', 'image/png', 'image/webp'].includes(metadata.contentType)
      ) {
        throw new HttpsError('invalid-argument', 'Payment proof must be a supported image under 5 MB.');
      }
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      throw new HttpsError('failed-precondition', 'Upload a valid payment proof before submitting.');
    }

    const commissionRef = firestore.collection('commissions').doc(commissionId);
    const settlementRef = firestore.collection('settlements').doc(settlementId);

    await firestore.runTransaction(async (transaction) => {
      const commissionDoc = await transaction.get(commissionRef);
      if (!commissionDoc.exists) throw new HttpsError('not-found', 'Commission record not found.');
      const commission = commissionDoc.data();
      if (commission.ownerId !== ownerId) throw new HttpsError('permission-denied', 'This commission belongs to another owner.');

      const commissionAmountPaise = Number(commission.commissionAmountPaise || 0);
      const receivedAmountPaise = Number(commission.receivedAmountPaise || 0);
      const pendingSettlementId = String(commission.pendingSettlementId || '');
      const pendingAmountPaise = Number(commission.pendingAmountPaise || 0);
      if (
        commission.status === 'submitted' ||
        pendingSettlementId ||
        pendingAmountPaise !== 0
      ) {
        throw new HttpsError('already-exists', 'A settlement is already awaiting verification.');
      }
      if (
        !Number.isSafeInteger(commissionAmountPaise) ||
        !Number.isSafeInteger(receivedAmountPaise) ||
        receivedAmountPaise < 0 ||
        receivedAmountPaise >= commissionAmountPaise ||
        receivedAmountPaise + amountPaise > commissionAmountPaise
      ) {
        throw new HttpsError('failed-precondition', 'Amount exceeds the outstanding commission.');
      }

      const existingSettlement = await transaction.get(settlementRef);
      if (existingSettlement.exists) throw new HttpsError('already-exists', 'Settlement already exists.');

      const now = FieldValue.serverTimestamp();
      transaction.set(settlementRef, {
        settlementId,
        commissionId,
        bookingId: String(commission.bookingId || ''),
        ownerId,
        amountPaise,
        amount: amountPaise / 100,
        paymentMethod,
        senderAccount,
        transactionReference,
        proofStoragePath,
        status: 'pending_verification',
        submittedAt: now,
        createdAt: now,
        updatedAt: now,
      });
      transaction.update(commissionRef, {
        pendingSettlementId: settlementId,
        pendingAmountPaise: amountPaise,
        status: 'submitted',
        commissionStatus: 'submitted',
        updatedAt: now,
      });
    });

    return { settlementId };
  });
}

function createReviewSettlement({ firestore, logger }) {
  const handler = async (request) => {
    const adminId = await requireAdmin(firestore, request);
    const settlementId = String(request.data?.settlementId || '').trim();
    const decision = String(request.data?.decision || '').toLowerCase();
    const reason = String(request.data?.reason || '').trim();
    if (!settlementId || !['approve', 'reject'].includes(decision)) {
      throw new HttpsError('invalid-argument', 'Settlement and valid decision are required.');
    }
    if (decision === 'reject' && !reason) {
      throw new HttpsError('invalid-argument', 'A rejection reason is required.');
    }

    const settlementRef = firestore.collection('settlements').doc(settlementId);
    await firestore.runTransaction(async (transaction) => {
      const settlementDoc = await transaction.get(settlementRef);
      if (!settlementDoc.exists) throw new HttpsError('not-found', 'Settlement not found.');
      const settlement = settlementDoc.data();
      if (settlement.status !== 'pending_verification') {
        throw new HttpsError('failed-precondition', 'Settlement is not awaiting verification.');
      }
      if (decision === 'reject' && reason.length > 500) {
        throw new HttpsError('invalid-argument', 'Rejection reason must be 500 characters or fewer.');
      }

      const commissionRef = firestore.collection('commissions').doc(settlement.commissionId);
      const commissionDoc = await transaction.get(commissionRef);
      if (!commissionDoc.exists) throw new HttpsError('not-found', 'Commission not found.');
      const commission = commissionDoc.data();
      const amountPaise = Number(settlement.amountPaise);
      const receivedAmountPaise = Number(commission.receivedAmountPaise || 0);
      const commissionAmountPaise = Number(commission.commissionAmountPaise || 0);
      const pendingSettlementId = String(commission.pendingSettlementId || '');
      const pendingAmountPaise = Number(commission.pendingAmountPaise || 0);
      const hasCurrentReservation =
        pendingSettlementId === settlementId &&
        pendingAmountPaise === amountPaise;
      const isUnreservedLegacySettlement =
        !pendingSettlementId &&
        pendingAmountPaise === 0 &&
        commission.status === 'submitted';
      if (
        settlement.ownerId !== commission.ownerId ||
        !Number.isSafeInteger(amountPaise) ||
        amountPaise <= 0 ||
        !Number.isSafeInteger(receivedAmountPaise) ||
        !Number.isSafeInteger(commissionAmountPaise) ||
        (!hasCurrentReservation && !isUnreservedLegacySettlement) ||
        receivedAmountPaise + amountPaise > commissionAmountPaise
      ) {
        throw new HttpsError('failed-precondition', 'Settlement no longer matches the outstanding commission.');
      }
      if (isUnreservedLegacySettlement) {
        const relatedSettlements = await transaction.get(
          firestore.collection('settlements').where(
            'commissionId',
            '==',
            settlement.commissionId,
          ),
        );
        const pendingSettlements = relatedSettlements.docs.filter(
          (document) =>
            document.data().status === 'pending_verification',
        );
        if (
          pendingSettlements.length !== 1 ||
          pendingSettlements[0].id !== settlementId
        ) {
          throw new HttpsError(
            'failed-precondition',
            'Legacy settlement state is ambiguous and requires reconciliation.',
          );
        }
      }
      const now = FieldValue.serverTimestamp();

      if (decision === 'reject') {
        transaction.update(settlementRef, {
          status: 'rejected',
          rejectionReason: reason,
          reviewedBy: adminId,
          reviewedAt: now,
          updatedAt: now,
        });
        transaction.update(commissionRef, {
          pendingSettlementId: '',
          pendingAmountPaise: 0,
          status: receivedAmountPaise > 0 ? 'partially_received' : 'pending',
          commissionStatus: receivedAmountPaise > 0 ? 'partially_received' : 'pending',
          updatedAt: now,
        });
        return;
      }

      const receivedPaise = receivedAmountPaise + amountPaise;
      const fullyReceived = receivedPaise === commissionAmountPaise;

      transaction.update(settlementRef, {
        status: 'received',
        reviewedBy: adminId,
        verifiedBy: adminId,
        reviewedAt: now,
        updatedAt: now,
      });
      transaction.update(commissionRef, {
        pendingSettlementId: '',
        pendingAmountPaise: 0,
        status: fullyReceived ? 'received' : 'partially_received',
        commissionStatus: fullyReceived ? 'received' : 'partially_received',
        receivedAmountPaise: receivedPaise,
        ...(fullyReceived
          ? { verifiedBy: adminId, verifiedAt: now }
          : {}),
        updatedAt: now,
      });
    });
    logger.info('Commission settlement reviewed', { settlementId, decision });
  };
  return onCall({ region: 'us-central1' }, handler);
}

module.exports = { createSubmitSettlement, createReviewSettlement };
