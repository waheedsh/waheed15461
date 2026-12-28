const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');

const COMMISSION_RATE_PERCENT = 3;

function rupeesToPaise(value) {
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount <= 0) {
    throw new HttpsError('failed-precondition', 'The booking amount is invalid.');
  }
  return Math.round(amount * 100);
}

function splitPaise(amountPaise) {
  const commissionPaise = Math.round((amountPaise * COMMISSION_RATE_PERCENT) / 100);
  return { commissionPaise, ownerSharePaise: amountPaise - commissionPaise };
}

function createCommissionTrigger({ firestore, logger }) {
  return onDocumentUpdated(
    { document: 'payments/{paymentId}', region: 'us-central1' },
    async (event) => {
      const before = event.data?.before?.data();
      const after = event.data?.after?.data();
      if (!after) return;

      const beforeStatus = String(before?.paymentStatus || '').toLowerCase();
      const afterStatus = String(after.paymentStatus || '').toLowerCase();
      if (beforeStatus === 'success' || afterStatus !== 'success') return;
      const ownerId = String(after.ownerId || '');
      if (
        !ownerId ||
        String(after.reviewedBy || '') !== ownerId ||
        !String(after.bookingId || '').trim() ||
        !String(after.paymentMode || '').startsWith('owner_manual_')
      ) {
        return;
      }

      const bookingId = String(after.bookingId);
      const commissionRef = firestore.collection('commissions').doc(bookingId);

      await firestore.runTransaction(async (transaction) => {
        const existing = await transaction.get(commissionRef);
        if (existing.exists) return;

        const bookingRef = firestore.collection('bookings').doc(bookingId);
        const booking = await transaction.get(bookingRef);
        if (!booking.exists) {
          logger.warn('Commission generation skipped: booking missing', { bookingId });
          return;
        }

        const bookingData = booking.data();
        if (
          bookingData.ownerId !== ownerId ||
          bookingData.userId !== after.customerId ||
          bookingData.paymentId !== event.params.paymentId ||
          String(bookingData.status || '').toLowerCase() !== 'confirmed' ||
          String(bookingData.paymentStatus || '').toLowerCase() !== 'paid' ||
          Number(bookingData.totalPrice) !== Number(after.totalAmount)
        ) {
          return;
        }

        const owner = await transaction.get(
          firestore.collection('users').doc(ownerId),
        );
        const amountPaise = rupeesToPaise(bookingData.totalPrice);
        const { commissionPaise, ownerSharePaise } = splitPaise(amountPaise);
        const now = admin.firestore.FieldValue.serverTimestamp();

        transaction.set(commissionRef, {
          bookingId,
          hallId: String(bookingData.hallId || after.hallId || ''),
          ownerId,
          ownerName: String(owner.data()?.name || owner.data()?.displayName || ''),
          customerId: String(bookingData.userId || after.customerId || ''),
          customerName: String(bookingData.customerName || after.customerName || ''),
          hallName: String(bookingData.hallName || after.hallName || ''),
          totalBookingAmount: amountPaise / 100,
          bookingAmountPaise: amountPaise,
          bookingAmount: amountPaise / 100,
          commissionRate: COMMISSION_RATE_PERCENT,
          commissionAmountPaise: commissionPaise,
          commissionAmount: commissionPaise / 100,
          ownerSharePaise,
          ownerShare: ownerSharePaise / 100,
          customerPaymentStatus: 'success',
          status: 'pending',
          commissionStatus: 'pending',
          paymentId: event.params.paymentId,
          createdAt: now,
          updatedAt: now,
        });
      });
    },
  );
}

module.exports = { createCommissionTrigger, rupeesToPaise, splitPaise };
