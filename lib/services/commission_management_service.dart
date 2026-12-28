import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CommissionManagementService {
  CommissionManagementService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Future<void> submitSettlement({
    required String commissionId,
    required String settlementId,
    required int amountPaise,
    required String paymentMethod,
    required String senderAccount,
    required String transactionReference,
    String paymentNote = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please log in again.');

    final normalizedCommissionId = commissionId.trim();
    final normalizedSettlementId = settlementId.trim();
    final normalizedSender = senderAccount.trim();
    final normalizedReference = transactionReference.trim();
    final normalizedNote = paymentNote.trim();
    if (normalizedCommissionId.isEmpty || normalizedSettlementId.isEmpty) {
      throw ArgumentError('Commission and settlement IDs are required.');
    }
    if (amountPaise <= 0) {
      throw ArgumentError('Enter a positive commission amount.');
    }
    if (!const {'Easypaisa', 'JazzCash', 'Bank Transfer'}
        .contains(paymentMethod)) {
      throw ArgumentError('Choose a supported payment method.');
    }
    if (normalizedSender.length < 8 || normalizedSender.length > 40) {
      throw ArgumentError('Enter a valid sender account or mobile number.');
    }
    if (normalizedReference.isEmpty || normalizedReference.length > 120) {
      throw ArgumentError('Enter a valid transaction reference.');
    }
    if (normalizedNote.length > 500) {
      throw ArgumentError('Payment note must be 500 characters or fewer.');
    }

    final commissionReference =
        _firestore.collection('commissions').doc(normalizedCommissionId);
    final settlementReference =
        _firestore.collection('settlements').doc(normalizedSettlementId);

    await _firestore.runTransaction((transaction) async {
      final commissionSnapshot = await transaction.get(commissionReference);
      final commission = commissionSnapshot.data();
      if (!commissionSnapshot.exists || commission == null) {
        throw StateError('Commission record not found.');
      }
      if (commission['ownerId'] != user.uid) {
        throw StateError('This commission belongs to another owner.');
      }
      final totalPaise =
          (commission['commissionAmountPaise'] as num?)?.toInt() ?? 0;
      final receivedPaise =
          (commission['receivedAmountPaise'] as num?)?.toInt() ?? 0;
      final pendingSettlementId =
          (commission['pendingSettlementId'] ?? '').toString();
      final pendingPaise =
          (commission['pendingAmountPaise'] as num?)?.toInt() ?? 0;
      if (pendingSettlementId.isNotEmpty ||
          pendingPaise != 0 ||
          commission['status'] == 'submitted') {
        throw StateError(
          'A settlement is already pending Admin verification.',
        );
      }
      if (amountPaise > totalPaise - receivedPaise) {
        throw StateError('Amount exceeds the outstanding commission.');
      }

      final now = FieldValue.serverTimestamp();
      transaction.set(settlementReference, {
        'settlementId': normalizedSettlementId,
        'commissionId': normalizedCommissionId,
        'bookingId': (commission['bookingId'] ?? '').toString(),
        'ownerId': user.uid,
        'amountPaise': amountPaise,
        'paymentMethod': paymentMethod,
        'senderAccount': normalizedSender,
        'transactionReference': normalizedReference,
        if (normalizedNote.isNotEmpty) 'paymentNote': normalizedNote,
        'status': 'pending_verification',
        'submittedAt': now,
        'createdAt': now,
        'updatedAt': now,
      });
      transaction.update(commissionReference, {
        'pendingSettlementId': normalizedSettlementId,
        'pendingAmountPaise': amountPaise,
        'status': 'submitted',
        'commissionStatus': 'submitted',
        'updatedAt': now,
      });
    });
  }

  Future<void> reviewSettlement({
    required String settlementId,
    required bool approve,
    String reason = '',
  }) async {
    final admin = _auth.currentUser;
    if (admin == null) throw StateError('Please log in again.');

    final normalizedSettlementId = settlementId.trim();
    final normalizedReason = reason.trim();
    if (normalizedSettlementId.isEmpty) {
      throw ArgumentError('Settlement ID is required.');
    }
    if (!approve &&
        (normalizedReason.isEmpty || normalizedReason.length > 500)) {
      throw ArgumentError('Enter a rejection reason up to 500 characters.');
    }

    final settlementReference =
        _firestore.collection('settlements').doc(normalizedSettlementId);

    await _firestore.runTransaction((transaction) async {
      final settlementSnapshot = await transaction.get(settlementReference);
      final settlement = settlementSnapshot.data();
      if (!settlementSnapshot.exists || settlement == null) {
        throw StateError('Settlement not found.');
      }
      if (settlement['status'] != 'pending_verification') {
        throw StateError('Settlement is not awaiting verification.');
      }
      if (settlement['ownerId'] == admin.uid) {
        throw StateError('An owner cannot approve their own settlement.');
      }

      final commissionId = (settlement['commissionId'] ?? '').toString();
      final commissionReference =
          _firestore.collection('commissions').doc(commissionId);
      final commissionSnapshot = await transaction.get(commissionReference);
      final commission = commissionSnapshot.data();
      if (!commissionSnapshot.exists || commission == null) {
        throw StateError('Commission record not found.');
      }

      final amountPaise =
          (settlement['amountPaise'] as num?)?.toInt() ?? 0;
      final receivedPaise =
          (commission['receivedAmountPaise'] as num?)?.toInt() ?? 0;
      final totalPaise =
          (commission['commissionAmountPaise'] as num?)?.toInt() ?? 0;
      if (commission['pendingSettlementId'] != normalizedSettlementId ||
          commission['pendingAmountPaise'] != amountPaise ||
          amountPaise <= 0 ||
          receivedPaise + amountPaise > totalPaise) {
        throw StateError('Settlement no longer matches the outstanding balance.');
      }

      final now = FieldValue.serverTimestamp();
      final commissionUpdates = <String, dynamic>{
        'pendingSettlementId': '',
        'pendingAmountPaise': 0,
        'updatedAt': now,
      };
      final settlementUpdates = <String, dynamic>{
        'status': approve ? 'received' : 'rejected',
        'reviewedBy': admin.uid,
        'reviewedAt': now,
        'updatedAt': now,
      };

      if (approve) {
        final newReceivedPaise = receivedPaise + amountPaise;
        final isFullyReceived = newReceivedPaise >= totalPaise;
        commissionUpdates.addAll({
          'receivedAmountPaise': newReceivedPaise,
          'status': isFullyReceived
              ? 'received'
              : 'partially_received',
          'commissionStatus': isFullyReceived
              ? 'received'
              : 'partially_received',
          if (isFullyReceived) 'verifiedBy': admin.uid,
          if (isFullyReceived) 'verifiedAt': now,
        });
        settlementUpdates['verifiedBy'] = admin.uid;
      } else {
        commissionUpdates.addAll({
          'status': receivedPaise > 0 ? 'partially_received' : 'pending',
          'commissionStatus':
              receivedPaise > 0 ? 'partially_received' : 'pending',
        });
        settlementUpdates['rejectionReason'] = normalizedReason;
      }

      transaction.update(settlementReference, settlementUpdates);
      transaction.update(commissionReference, commissionUpdates);
    });
  }
}
