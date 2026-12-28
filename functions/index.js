const admin = require('firebase-admin');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const logger = require('firebase-functions/logger');

const { createDeleteUserAccountHandler } = require('./user_deletion');
const { createCommissionTrigger } = require('./commissions');
const { createSubmitSettlement, createReviewSettlement } = require('./commission_settlements');

admin.initializeApp();

exports.deleteUserAccount = onCall(
  { region: 'us-central1' },
  createDeleteUserAccountHandler({
    auth: admin.auth(),
    firestore: admin.firestore(),
    HttpsError,
    logger,
  }),
);

exports.generateVerifiedPaymentCommission = createCommissionTrigger({
  firestore: admin.firestore(),
  logger,
});

exports.submitCommissionSettlement = createSubmitSettlement({
  firestore: admin.firestore(),
  storage: admin.storage(),
});

exports.reviewCommissionSettlement = createReviewSettlement({
  firestore: admin.firestore(),
  logger,
});
