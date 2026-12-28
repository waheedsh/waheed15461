import 'dart:async';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/payment_model.dart';
import '../models/payment_methods_config.dart';
import '../utils/storage_upload_guard.dart';
import 'commission_service.dart';
import 'notification_service.dart';

enum PaymentSubmissionStage {
  validating,
  uploadingProof,
  savingPayment,
  notifying,
  complete,
}

class PaymentSubmissionException implements Exception {
  const PaymentSubmissionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PaymentService {
  static const Duration _firestoreRequestTimeout = Duration(seconds: 30);

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final NotificationService _notificationService = NotificationService();

  CollectionReference<Map<String, dynamic>> get _paymentsCollection =>
      _firestore.collection('payments');

  CollectionReference<Map<String, dynamic>> get _bookingsCollection =>
      _firestore.collection('bookings');
  DocumentReference<Map<String, dynamic>> get _paymentMethodsDocument =>
      _firestore.collection('system_config').doc('payment_methods');

  // ==========================================
  // CHECK ADMIN ACCESS
  // ==========================================

  Future<void> _checkAdminAccess() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    final adminDoc = await _firestore.collection('users').doc(user.uid).get();

    if (!adminDoc.exists ||
        adminDoc.data()?['role']?.toString().toLowerCase() != 'admin') {
      throw Exception('Access denied. Admin only.');
    }
  }

  Future<PaymentMethodsConfig> getPaymentMethodsConfig() async {
    final snapshot = await _paymentMethodsDocument.get();
    return PaymentMethodsConfig.fromMap(snapshot.data());
  }

  Stream<PaymentMethodsConfig> paymentMethodsConfigStream() {
    return _paymentMethodsDocument.snapshots().map(
          (snapshot) => PaymentMethodsConfig.fromMap(snapshot.data()),
        );
  }

  Stream<PaymentMethodsConfig> ownerPaymentMethodsConfigStream(
    String bookingId,
  ) {
    return _bookingsCollection
        .doc(bookingId)
        .collection('owner_payment_methods')
        .doc('current')
        .snapshots()
        .map((snapshot) => PaymentMethodsConfig.fromMap(snapshot.data()));
  }

  Future<void> savePaymentMethodsConfig(
    PaymentMethodsConfig config,
  ) async {
    await _checkAdminAccess();
    await _paymentMethodsDocument.set({
      ...config.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': _auth.currentUser!.uid,
    });
  }

  // ==========================================
  // SUBMIT MANUAL PAYMENT PROOF
  // ==========================================

  Future<String> submitManualPayment({
    required String bookingId,
    required String ownerId,
    required String paymentMethodId,
    String transactionReference = '',
    Uint8List? proofBytes,
    String? contentType,
    void Function(double progress)? onUploadProgress,
    void Function(PaymentSubmissionStage stage)? onStageChanged,
  }) async {
    onStageChanged?.call(PaymentSubmissionStage.validating);
    final user = _auth.currentUser;
    if (user == null) {
      throw const PaymentSubmissionException(
        'Please log in again before submitting payment proof.',
      );
    }
    if (bookingId.trim().isEmpty || ownerId.trim().isEmpty) {
      throw const PaymentSubmissionException(
        'Booking ID and hall owner are required.',
      );
    }
    final trimmedReference = transactionReference.trim();
    if (trimmedReference.length > 120) {
      throw const PaymentSubmissionException(
        'Transaction reference must be 120 characters or fewer.',
      );
    }
    const allowedContentTypes = {
      'image/jpeg',
      'image/png',
      'image/webp',
    };
    if ((proofBytes == null) != (contentType == null)) {
      throw const PaymentSubmissionException(
        'Payment proof image data is incomplete.',
      );
    }
    if (proofBytes != null &&
        (!allowedContentTypes.contains(contentType) ||
            proofBytes.isEmpty ||
            proofBytes.length > 5 * 1024 * 1024 ||
            !_matchesImageSignature(proofBytes, contentType!))) {
      throw const PaymentSubmissionException(
        'Choose a valid JPG, PNG, or WEBP image smaller than 5 MB.',
      );
    }

    final config = await _withFirestoreTimeout(
      getPaymentMethodsConfig(),
      'Loading payment method settings',
    );
    final method = config.methodById(paymentMethodId);
    if (method == null || !method.isAvailable) {
      throw const PaymentSubmissionException(
        'This payment method is not currently available. Choose another method.',
      );
    }

    final bookingReference = _bookingsCollection.doc(bookingId);
    final bookingSnapshot = await _withFirestoreTimeout(
      bookingReference.get(),
      'Checking the booking',
    );
    final bookingData = bookingSnapshot.data();
    if (!bookingSnapshot.exists || bookingData == null) {
      throw const PaymentSubmissionException('Booking not found.');
    }
    if (bookingData['userId'] != user.uid) {
      throw const PaymentSubmissionException(
        'You cannot submit payment for another customer booking.',
      );
    }
    if (bookingData['ownerId'] != ownerId) {
      throw const PaymentSubmissionException('The hall owner does not match.');
    }
    final bookingStatus = bookingData['status']?.toString().toLowerCase();
    final bookingPaymentStatus =
        bookingData['paymentStatus']?.toString().toLowerCase();
    if (bookingStatus != 'approved' ||
        !{'pending', 'unpaid'}.contains(bookingPaymentStatus)) {
      throw const PaymentSubmissionException(
        'Only an approved, unpaid booking can be paid.',
      );
    }
    final amountValue = bookingData['totalPrice'];
    final totalAmount = amountValue is num
        ? amountValue.toDouble()
        : double.tryParse('$amountValue');
    if (totalAmount == null || totalAmount <= 0) {
      throw const PaymentSubmissionException('Booking amount is invalid.');
    }

    // Prevent duplicate pending or successful requests.
    final existingPayments = await _withFirestoreTimeout(
      _paymentsCollection
          .where('bookingId', isEqualTo: bookingId)
          .where('customerId', isEqualTo: user.uid)
          .get(),
      'Checking for an existing payment',
    );

    for (final doc in existingPayments.docs) {
      final data = doc.data();
      final status = data['paymentStatus']?.toString().toLowerCase();
      if (status == 'success' ||
          status == 'paid' ||
          status == 'pending_verification' ||
          status == 'pending verification') {
        throw const PaymentSubmissionException(
          'A payment request already exists for this booking.',
        );
      }
    }

    final split = CommissionService.calculateSplit(totalAmount);
    final paymentRef = _paymentsCollection.doc();
    final storagePath = 'payment_proofs/${user.uid}/${paymentRef.id}/proof';
    final proofReference =
        proofBytes == null ? null : _storage.ref(storagePath);
    if (proofBytes != null && proofReference != null) {
      final uploadTask = proofReference.putData(
        proofBytes,
        SettableMetadata(
          contentType: contentType,
          cacheControl: 'private, max-age=0, no-transform',
        ),
      );
      onStageChanged?.call(PaymentSubmissionStage.uploadingProof);
      final progressSubscription = uploadTask.snapshotEvents.listen(
        (snapshot) {
          final totalBytes = snapshot.totalBytes;
          if (totalBytes > 0) {
            onUploadProgress?.call(snapshot.bytesTransferred / totalBytes);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          developer.log(
            'Payment proof upload progress stream failed.',
            name: 'PaymentService',
            error: error,
            stackTrace: stackTrace,
          );
        },
      );
      try {
        final uploadedSnapshot = await awaitStorageUpload(
          upload: uploadTask,
          cancel: uploadTask.cancel,
        );
        if (uploadedSnapshot.state != TaskState.success) {
          throw const PaymentSubmissionException(
            'Firebase Storage did not finish saving the payment proof.',
          );
        }
      } on FirebaseException catch (error, stackTrace) {
        final configuredBucket =
            Firebase.app().options.storageBucket ?? '(not configured)';
        developer.log(
          'Payment proof Storage upload failed. '
          'bucket=$configuredBucket, contentType=$contentType, '
          'bytes=${proofBytes.length}, plugin=${error.plugin}, '
          'code=${error.code}, message=${error.message}, raw=$error',
          name: 'PaymentService',
          error: error,
          stackTrace: stackTrace,
        );
        throw PaymentSubmissionException(
          _firebaseFailureMessage(error, storage: true),
        );
      } finally {
        await progressSubscription.cancel();
      }
    }

    onStageChanged?.call(PaymentSubmissionStage.savingPayment);
    final payment = PaymentModel(
      id: paymentRef.id,
      bookingId: bookingId,
      customerId: user.uid,
      ownerId: ownerId,
      totalAmount: split['totalAmount']!,
      commissionAmount: split['commissionAmount']!,
      ownerAmount: split['ownerAmount']!,
      paymentMethod: method.name,
      paymentStatus: 'pending_verification',
      createdAt: DateTime.now(),
      paymentMode: 'manual_${method.id}',
      customerName: (bookingData['customerName'] ?? '').toString(),
      hallName: (bookingData['hallName'] ?? '').toString(),
      transactionReference: trimmedReference.isEmpty ? null : trimmedReference,
      proofStoragePath: proofBytes == null ? null : storagePath,
      submittedAt: DateTime.now(),
    );

    try {
      await _withFirestoreTimeout(
        _firestore.runTransaction((transaction) async {
          final latestBookingSnapshot = await transaction.get(bookingReference);
          final latestBooking = latestBookingSnapshot.data();
          if (!latestBookingSnapshot.exists || latestBooking == null) {
            throw const PaymentSubmissionException('Booking no longer exists.');
          }

          final latestBookingStatus =
              latestBooking['status']?.toString().toLowerCase();
          final latestPaymentStatus =
              latestBooking['paymentStatus']?.toString().toLowerCase();
          if (latestBooking['userId'] != user.uid ||
              latestBooking['ownerId'] != ownerId ||
              latestBookingStatus != 'approved' ||
              !{'pending', 'unpaid'}.contains(latestPaymentStatus)) {
            throw const PaymentSubmissionException(
              'This booking is no longer available for payment.',
            );
          }

          final latestAmountValue = latestBooking['totalPrice'];
          final latestAmount = latestAmountValue is num
              ? latestAmountValue.toDouble()
              : double.tryParse('$latestAmountValue');
          if (latestAmount != totalAmount) {
            throw const PaymentSubmissionException(
              'The booking amount changed. Please try again.',
            );
          }

          transaction.set(paymentRef, {
            ...payment.toMap(),
            'createdAt': FieldValue.serverTimestamp(),
            'submittedAt': FieldValue.serverTimestamp(),
          });
          transaction.update(bookingReference, {
            'paymentStatus': 'Pending Verification',
            'paymentId': paymentRef.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }),
        'Saving the payment record',
      );
    } catch (error, stackTrace) {
      if (proofReference != null) {
        try {
          await proofReference.delete().timeout(const Duration(seconds: 10));
        } catch (cleanupError, cleanupStackTrace) {
          developer.log(
            'Could not remove an unlinked bank transfer proof.',
            name: 'PaymentService',
            error: cleanupError,
            stackTrace: cleanupStackTrace,
          );
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    onStageChanged?.call(PaymentSubmissionStage.notifying);
    unawaited(_notifyPaymentParticipants(
      customerId: user.uid,
      ownerId: ownerId,
      bookingId: bookingId,
      hallId: (bookingData['hallId'] ?? '').toString(),
      title: 'Payment Proof Submitted',
      message:
          'A ${method.name} payment proof was submitted for ${bookingData['hallName'] ?? 'your hall'}.',
      type: 'payment_submitted',
    ));

    onStageChanged?.call(PaymentSubmissionStage.complete);
    return paymentRef.id;
  }

  Future<String> submitOwnerPaymentRequest({
    required String bookingId,
    required String ownerId,
    required String paymentMethodId,
    required String senderNumber,
    required String transactionReference,
    String paymentNote = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const PaymentSubmissionException(
        'Please log in again before submitting a payment request.',
      );
    }
    if (bookingId.trim().isEmpty || ownerId.trim().isEmpty) {
      throw const PaymentSubmissionException(
        'Booking ID and hall owner are required.',
      );
    }

    final normalizedSender = senderNumber.trim();
    final senderDigits = normalizedSender.replaceAll(RegExp(r'\D'), '');
    if (senderDigits.length < 8 || senderDigits.length > 15) {
      throw const PaymentSubmissionException(
        'Enter a valid sender mobile/account number.',
      );
    }
    final normalizedReference = transactionReference.trim();
    if (normalizedReference.isEmpty) {
      throw const PaymentSubmissionException(
        'Enter the transaction reference.',
      );
    }
    if (normalizedReference.length > 120) {
      throw const PaymentSubmissionException(
        'Transaction reference must be 120 characters or fewer.',
      );
    }
    final normalizedNote = paymentNote.trim();
    if (normalizedNote.length > 500) {
      throw const PaymentSubmissionException(
        'Payment note must be 500 characters or fewer.',
      );
    }
    final bookingPaymentMethods = await _withFirestoreTimeout(
      _bookingsCollection
          .doc(bookingId)
          .collection('owner_payment_methods')
          .doc('current')
          .get(),
      'Loading the hall owner payment accounts',
    );
    if (!bookingPaymentMethods.exists) {
      throw const PaymentSubmissionException(
        'The hall owner has not configured a payment account for this booking.',
      );
    }
    final config = PaymentMethodsConfig.fromMap(bookingPaymentMethods.data());
    final method = config.methodById(paymentMethodId);
    if (method == null || !method.isAvailable) {
      throw const PaymentSubmissionException(
        'This owner payment method is not currently available.',
      );
    }

    final bookingReference = _bookingsCollection.doc(bookingId);
    final bookingSnapshot = await _withFirestoreTimeout(
      bookingReference.get(),
      'Checking the booking',
    );
    final bookingData = bookingSnapshot.data();
    if (!bookingSnapshot.exists || bookingData == null) {
      throw const PaymentSubmissionException('Booking not found.');
    }
    if (bookingData['userId'] != user.uid ||
        bookingData['ownerId'] != ownerId) {
      throw const PaymentSubmissionException(
        'This booking does not belong to your account or the selected hall owner.',
      );
    }

    final bookingStatus = bookingData['status']?.toString().toLowerCase();
    final bookingPaymentStatus =
        bookingData['paymentStatus']?.toString().toLowerCase();
    if (bookingStatus != 'approved' ||
        !{'unpaid', 'pending', 'rejected', 'failed'}
            .contains(bookingPaymentStatus) ||
        (bookingData['paymentId']?.toString().trim().isNotEmpty ?? false)) {
      throw const PaymentSubmissionException(
        'Only an approved booking without an active payment request can be paid.',
      );
    }

    final amountValue = bookingData['totalPrice'];
    final totalAmount = amountValue is num
        ? amountValue.toDouble()
        : double.tryParse('$amountValue');
    if (totalAmount == null || totalAmount <= 0) {
      throw const PaymentSubmissionException('Booking amount is invalid.');
    }

    final existingPayments = await _withFirestoreTimeout(
      _paymentsCollection
          .where('bookingId', isEqualTo: bookingId)
          .where('customerId', isEqualTo: user.uid)
          .get(),
      'Checking existing payment requests',
    );
    if (existingPayments.docs.any((document) {
      final status = document.data()['paymentStatus']?.toString().toLowerCase();
      return status == 'pending_verification' || status == 'success';
    })) {
      throw const PaymentSubmissionException(
        'A payment request is already awaiting review for this booking.',
      );
    }

    final splitPaise = CommissionService.calculateSplitPaise(totalAmount);
    final paymentReference = _paymentsCollection.doc();
    final bookingDateValue =
        bookingData['bookingDate'] ?? bookingData['eventDate'];
    final eventDate = bookingDateValue is Timestamp
        ? bookingDateValue.toDate()
        : bookingDateValue is DateTime
            ? bookingDateValue
            : null;
    final payment = PaymentModel(
      id: paymentReference.id,
      bookingId: bookingId,
      customerId: user.uid,
      ownerId: ownerId,
      totalAmount: splitPaise['totalAmountPaise']! / 100,
      commissionAmount: splitPaise['commissionAmountPaise']! / 100,
      ownerAmount: splitPaise['ownerSharePaise']! / 100,
      paymentMethod: method.name,
      paymentStatus: 'pending_verification',
      paymentMode: 'owner_manual_${method.id}',
      customerName: (bookingData['customerName'] ?? '').toString(),
      customerPhone: (bookingData['phone'] ?? '').toString(),
      hallId: (bookingData['hallId'] ?? '').toString(),
      hallName: (bookingData['hallName'] ?? '').toString(),
      eventDate: eventDate,
      senderNumber: normalizedSender,
      transactionReference: normalizedReference,
      paymentNote: normalizedNote.isEmpty ? null : normalizedNote,
      createdAt: DateTime.now(),
      submittedAt: DateTime.now(),
    );

    await _withFirestoreTimeout(
      _firestore.runTransaction((transaction) async {
        final latestBookingSnapshot = await transaction.get(bookingReference);
        final latestBooking = latestBookingSnapshot.data();
        if (!latestBookingSnapshot.exists || latestBooking == null) {
          throw const PaymentSubmissionException('Booking no longer exists.');
        }
        final latestPaymentStatus =
            latestBooking['paymentStatus']?.toString().toLowerCase();
        if (latestBooking['userId'] != user.uid ||
            latestBooking['ownerId'] != ownerId ||
            latestBooking['status']?.toString().toLowerCase() != 'approved' ||
            !{'unpaid', 'pending', 'rejected', 'failed'}
                .contains(latestPaymentStatus) ||
            (latestBooking['paymentId']?.toString().trim().isNotEmpty ??
                false)) {
          throw const PaymentSubmissionException(
            'This booking is no longer available for payment.',
          );
        }
        final latestAmountValue = latestBooking['totalPrice'];
        final latestAmount = latestAmountValue is num
            ? latestAmountValue.toDouble()
            : double.tryParse('$latestAmountValue');
        if (latestAmount != totalAmount) {
          throw const PaymentSubmissionException(
            'The booking amount changed. Please try again.',
          );
        }

        final paymentData = payment.toMap()
          ..remove('commissionAmount')
          ..remove('ownerAmount')
          ..addAll(splitPaise);
        transaction.set(paymentReference, {
          ...paymentData,
          'createdAt': FieldValue.serverTimestamp(),
          'submittedAt': FieldValue.serverTimestamp(),
        });
        transaction.update(bookingReference, {
          'paymentStatus': 'Verification Pending',
          'paymentId': paymentReference.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }),
      'Submitting the payment request',
    );

    unawaited(_notifyPaymentParticipants(
      customerId: user.uid,
      ownerId: ownerId,
      bookingId: bookingId,
      hallId: (bookingData['hallId'] ?? '').toString(),
      title: 'Payment Verification Requested',
      message:
          '${method.name} payment details were submitted for ${bookingData['hallName'] ?? 'your hall'}.',
      type: 'payment_submitted',
    ));

    return paymentReference.id;
  }

  Future<String> getOwnerPaymentProofUrl(PaymentModel payment) async {
    final owner = _auth.currentUser;
    final expectedPath =
        'payment_proofs/${payment.customerId}/${payment.id}/proof';
    if (owner == null || owner.uid != payment.ownerId) {
      throw const PaymentSubmissionException(
        'Only the hall owner can view this payment proof.',
      );
    }
    if (payment.proofStoragePath != expectedPath) {
      throw const PaymentSubmissionException('Payment proof path is invalid.');
    }
    return _storage.ref(expectedPath).getDownloadURL();
  }

  Stream<List<PaymentModel>> getOwnerPaymentRequests() {
    final owner = _auth.currentUser;
    if (owner == null) {
      return Stream.error('Please log in as the hall owner.');
    }

    return _paymentsCollection
        .where('ownerId', isEqualTo: owner.uid)
        .snapshots()
        .map((snapshot) {
      final requests = snapshot.docs
          .map((document) => PaymentModel.fromMap(document.data(), document.id))
          .where(_isOwnerPaymentRequest)
          .toList()
        ..sort((first, second) {
          final firstDate = first.submittedAt ?? first.createdAt;
          final secondDate = second.submittedAt ?? second.createdAt;
          return secondDate.compareTo(firstDate);
        });
      return requests;
    });
  }

  Future<void> confirmOwnerPayment(String paymentId) {
    return _reviewOwnerPayment(paymentId: paymentId, confirmed: true);
  }

  Future<void> rejectOwnerPayment({
    required String paymentId,
    required String reason,
  }) {
    final normalizedReason = reason.trim();
    if (normalizedReason.isEmpty || normalizedReason.length > 500) {
      throw ArgumentError('Enter a rejection reason up to 500 characters.');
    }
    return _reviewOwnerPayment(
      paymentId: paymentId,
      confirmed: false,
      rejectionReason: normalizedReason,
    );
  }

  Future<void> _reviewOwnerPayment({
    required String paymentId,
    required bool confirmed,
    String? rejectionReason,
  }) async {
    final owner = _auth.currentUser;
    if (owner == null) {
      throw const PaymentSubmissionException(
        'Please log in as the hall owner.',
      );
    }
    if (paymentId.trim().isEmpty) {
      throw const PaymentSubmissionException('Payment request ID is missing.');
    }

    final paymentReference = _paymentsCollection.doc(paymentId);
    late Map<String, String> notificationData;

    await _withFirestoreTimeout(
      _firestore.runTransaction((transaction) async {
        final paymentSnapshot = await transaction.get(paymentReference);
        final paymentData = paymentSnapshot.data();
        if (!paymentSnapshot.exists || paymentData == null) {
          throw const PaymentSubmissionException(
            'Payment request was not found.',
          );
        }
        if (paymentData['ownerId'] != owner.uid ||
            !_isOwnerPaymentRequestData(paymentData) ||
            paymentData['paymentStatus']?.toString().toLowerCase() !=
                'pending_verification') {
          throw const PaymentSubmissionException(
            'This payment is not awaiting verification by your account.',
          );
        }

        final bookingId = (paymentData['bookingId'] ?? '').toString();
        if (bookingId.isEmpty) {
          throw const PaymentSubmissionException('Booking ID is missing.');
        }
        final bookingReference = _bookingsCollection.doc(bookingId);
        final bookingSnapshot = await transaction.get(bookingReference);
        final bookingData = bookingSnapshot.data();
        if (!bookingSnapshot.exists ||
            bookingData == null ||
            bookingData['ownerId'] != owner.uid ||
            bookingData['paymentId'] != paymentReference.id ||
            bookingData['status']?.toString().toLowerCase() != 'approved' ||
            bookingData['paymentStatus']?.toString().toLowerCase() !=
                'verification pending' ||
            bookingData['userId'] != paymentData['customerId']) {
          throw const PaymentSubmissionException(
            'The related booking is no longer awaiting this payment.',
          );
        }

        final commissionReference =
            _firestore.collection('commissions').doc(bookingId);
        Map<String, dynamic>? commissionData;
        if (confirmed) {
          final commissionSnapshot = await transaction.get(commissionReference);
          if (commissionSnapshot.exists) {
            throw const PaymentSubmissionException(
              'A commission record already exists for this booking.',
            );
          }
          final totalPrice = bookingData['totalPrice'];
          if (totalPrice is! int || totalPrice <= 0) {
            throw const PaymentSubmissionException(
              'The booking amount must be a positive whole number of rupees.',
            );
          }
          final ownerProfile = await transaction.get(
            _firestore.collection('users').doc(owner.uid),
          );
          final totalPaise = totalPrice * 100;
          final commissionPaise =
              CommissionService.calculateCommissionPaise(totalPrice);
          commissionData = {
            'bookingId': bookingId,
            'hallId': (bookingData['hallId'] ?? '').toString(),
            'ownerId': owner.uid,
            'ownerName': (ownerProfile.data()?['name'] ??
                    ownerProfile.data()?['displayName'] ??
                    '')
                .toString(),
            'customerId': (bookingData['userId'] ?? '').toString(),
            'customerName': (bookingData['customerName'] ?? '').toString(),
            'hallName': (bookingData['hallName'] ?? '').toString(),
            'totalBookingAmountPaise': totalPaise,
            'commissionRate': CommissionService.commissionRatePercent,
            'commissionAmountPaise': commissionPaise,
            'ownerSharePaise': totalPaise - commissionPaise,
            'customerPaymentStatus': 'success',
            'status': 'pending',
            'commissionStatus': 'pending',
            'paymentId': paymentReference.id,
            'receivedAmountPaise': 0,
            'pendingSettlementId': '',
            'pendingAmountPaise': 0,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          };
        }

        transaction.update(paymentReference, {
          'paymentStatus': confirmed ? 'success' : 'rejected',
          'reviewedBy': owner.uid,
          'reviewedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          if (!confirmed) 'rejectionReason': rejectionReason,
        });
        transaction.update(bookingReference, {
          'status': confirmed ? 'Confirmed' : 'Approved',
          'paymentStatus': confirmed ? 'Paid' : 'Rejected',
          if (!confirmed) 'paymentId': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (commissionData != null) {
          transaction.set(commissionReference, commissionData);
        }
        notificationData = {
          'customerId': (paymentData['customerId'] ?? '').toString(),
          'ownerId': owner.uid,
          'bookingId': bookingId,
          'hallId': (bookingData['hallId'] ?? '').toString(),
          'hallName': (bookingData['hallName'] ?? 'your hall').toString(),
        };
      }),
      'Updating payment verification',
    );

    unawaited(_notifyPaymentParticipants(
      customerId: notificationData['customerId']!,
      ownerId: notificationData['ownerId']!,
      bookingId: notificationData['bookingId']!,
      hallId: notificationData['hallId']!,
      title: confirmed ? 'Payment Confirmed' : 'Payment Rejected',
      message: confirmed
          ? 'The owner confirmed your payment for ${notificationData['hallName']}.'
          : 'The owner rejected the payment request for ${notificationData['hallName']}: $rejectionReason',
      type: confirmed ? 'payment_verified' : 'payment_rejected',
    ));
  }

  Future<T> _withFirestoreTimeout<T>(
    Future<T> request,
    String operation,
  ) async {
    try {
      return await request.timeout(
        _firestoreRequestTimeout,
        onTimeout: () => throw PaymentSubmissionException(
          '$operation timed out. Check your connection and try again.',
        ),
      );
    } on FirebaseException catch (error) {
      throw PaymentSubmissionException(
        _firebaseFailureMessage(error, storage: false),
      );
    }
  }

  String _firebaseFailureMessage(
    FirebaseException error, {
    required bool storage,
  }) {
    if (storage && error.code == 'unknown') {
      final bucket = Firebase.app().options.storageBucket ?? '(not configured)';
      return 'Firebase Storage returned an unknown error for bucket "$bucket". '
          'Verify that this exact bucket exists and is provisioned in Firebase Console. '
          'Original Firebase error: ${error.message ?? error.toString()}';
    }
    if (error.code == 'unauthenticated') {
      return 'Your session expired. Please log in again and retry.';
    }
    if (storage && error.code == 'unauthorized' ||
        !storage && error.code == 'permission-denied') {
      return storage
          ? 'Firebase Storage denied this upload. Check the payment proof Storage rules and sign-in state.'
          : 'Firebase denied access to the booking or payment record. Check your account and Firestore rules.';
    }
    if (error.code == 'retry-limit-exceeded' ||
        error.code == 'unavailable' ||
        error.code == 'network-request-failed' ||
        error.message?.toLowerCase().contains('network') == true) {
      return 'The network connection failed while submitting payment. Check your connection and retry.';
    }
    if (!storage && error.code == 'failed-precondition') {
      return 'Firestore could not complete the payment request. Check the Firestore query/index configuration and retry.';
    }
    if (error.code == 'bucket-not-found') {
      return 'The Firebase Storage bucket is not configured correctly for this app.';
    }
    return 'Firebase ${storage ? 'Storage' : 'Firestore'} error '
        '(${error.code}): ${error.message ?? 'Please retry.'}';
  }

  Future<Uint8List> downloadPaymentProof(PaymentModel payment) async {
    await _checkAdminAccess();
    return _downloadProof(payment);
  }

  Future<Uint8List> downloadCustomerPaymentProof(
    PaymentModel payment,
  ) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null || userId != payment.customerId) {
      throw Exception('You can only view your own payment proof.');
    }
    return _downloadProof(payment);
  }

  Future<Uint8List> _downloadProof(PaymentModel payment) async {
    final path = payment.proofStoragePath ?? '';
    final expectedPrefix =
        'payment_proofs/${payment.customerId}/${payment.id}/';
    if (!path.startsWith(expectedPrefix)) {
      throw Exception('Payment proof path is invalid.');
    }

    final bytes = await _storage.ref(path).getData(5 * 1024 * 1024);
    if (bytes == null || bytes.isEmpty) {
      throw Exception('Payment proof is unavailable.');
    }
    return bytes;
  }

  Future<void> _notifyPaymentParticipants({
    required String customerId,
    required String ownerId,
    required String bookingId,
    required String hallId,
    required String title,
    required String message,
    required String type,
  }) async {
    for (final recipientId in {customerId, ownerId}) {
      if (recipientId.isEmpty) continue;
      try {
        await _notificationService.createNotification(
          userId: recipientId,
          title: title,
          message: message,
          type: type,
          bookingId: bookingId,
          hallId: hallId,
        );
      } catch (error, stackTrace) {
        developer.log(
          'Could not notify payment participant $recipientId.',
          name: 'PaymentService',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  // ==========================================
  // CUSTOMER PAYMENT HISTORY
  // ==========================================

  Stream<List<PaymentModel>> getCustomerPayments() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.error('Please login first.');
    }

    return _paymentsCollection
        .where('customerId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
      final payments = snapshot.docs.map((doc) {
        return PaymentModel.fromMap(doc.data(), doc.id);
      }).toList();

      payments.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return payments;
    });
  }

  // ==========================================
  // ADMIN: GET ALL PAYMENT REQUESTS
  // ==========================================

  Stream<List<PaymentModel>> getAllPayments() {
    return _paymentsCollection.snapshots().asyncMap((snapshot) async {
      await _checkAdminAccess();

      final payments = snapshot.docs.map((doc) {
        return PaymentModel.fromMap(doc.data(), doc.id);
      }).toList();

      payments.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return payments;
    });
  }

  // ==========================================
  // ADMIN: APPROVE PAYMENT
  // ==========================================

  Future<void> approvePayment(String paymentId) async {
    await _checkAdminAccess();
    final admin = _auth.currentUser;
    if (admin == null) {
      throw Exception('Please login first.');
    }
    final paymentRef = _paymentsCollection.doc(paymentId);
    final paymentBeforeReview = await paymentRef.get();
    final paymentBeforeReviewData = paymentBeforeReview.data();
    if (!paymentBeforeReview.exists || paymentBeforeReviewData == null) {
      throw Exception('Payment request not found.');
    }
    final customerId = (paymentBeforeReviewData['customerId'] ?? '').toString();
    final proofStoragePath =
        (paymentBeforeReviewData['proofStoragePath'] ?? '').toString();
    if (customerId.isEmpty ||
        proofStoragePath != 'payment_proofs/$customerId/$paymentId/proof') {
      throw Exception('Payment proof path is invalid.');
    }
    final proofMetadata = await _storage.ref(proofStoragePath).getMetadata();
    if (proofMetadata.size == null ||
        proofMetadata.size! <= 0 ||
        proofMetadata.size! > 5 * 1024 * 1024 ||
        !{'image/jpeg', 'image/png', 'image/webp'}
            .contains(proofMetadata.contentType)) {
      throw Exception('Payment proof is not a valid supported image.');
    }
    late Map<String, String> notificationData;

    await _firestore.runTransaction((transaction) async {
      final latestPayment = await transaction.get(paymentRef);
      if (!latestPayment.exists || latestPayment.data() == null) {
        throw Exception('Payment request not found.');
      }

      final paymentData = latestPayment.data()!;
      final paymentStatus =
          paymentData['paymentStatus']?.toString().toLowerCase();
      if (paymentStatus != 'pending_verification' ||
          !_isSupportedManualPaymentMode(
            paymentData['paymentMode']?.toString(),
          ) ||
          paymentData['proofStoragePath'] != proofStoragePath) {
        throw Exception(
          'Only a submitted manual payment proof can be verified.',
        );
      }

      final bookingId = (paymentData['bookingId'] ?? '').toString();
      if (bookingId.isEmpty) {
        throw Exception('Booking ID is missing.');
      }
      final bookingRef = _bookingsCollection.doc(bookingId);
      final latestBooking = await transaction.get(bookingRef);
      final bookingData = latestBooking.data();
      if (!latestBooking.exists || bookingData == null) {
        throw Exception('Related booking no longer exists.');
      }
      if (bookingData['paymentId'] != paymentRef.id ||
          bookingData['userId'] != paymentData['customerId'] ||
          bookingData['ownerId'] != paymentData['ownerId'] ||
          bookingData['status']?.toString().toLowerCase() != 'approved' ||
          bookingData['paymentStatus']?.toString().toLowerCase() !=
              'pending verification') {
        throw Exception('Booking is not awaiting this payment verification.');
      }

      transaction.update(paymentRef, {
        'paymentStatus': 'success',
        'reviewedBy': admin.uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(bookingRef, {
        'status': 'Confirmed',
        'paymentStatus': 'Paid',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      notificationData = {
        'customerId': (paymentData['customerId'] ?? '').toString(),
        'ownerId': (paymentData['ownerId'] ?? '').toString(),
        'bookingId': bookingId,
        'hallId': (bookingData['hallId'] ?? '').toString(),
        'hallName': (bookingData['hallName'] ?? 'your hall').toString(),
      };
    });

    await _notifyPaymentParticipants(
      customerId: notificationData['customerId']!,
      ownerId: notificationData['ownerId']!,
      bookingId: notificationData['bookingId']!,
      hallId: notificationData['hallId']!,
      title: 'Payment Verified',
      message:
          'The payment for ${notificationData['hallName']} was verified. Your booking is confirmed.',
      type: 'payment_verified',
    );
  }

  // ==========================================
  // ADMIN: REJECT PAYMENT
  // ==========================================

  Future<void> rejectPayment({
    required String paymentId,
    String reason = 'Rejected by admin',
  }) async {
    await _checkAdminAccess();
    final admin = _auth.currentUser;
    if (admin == null) {
      throw Exception('Please login first.');
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty || trimmedReason.length > 500) {
      throw Exception('Enter a valid rejection reason.');
    }
    final paymentRef = _paymentsCollection.doc(paymentId);
    late Map<String, String> notificationData;

    await _firestore.runTransaction((transaction) async {
      final paymentSnapshot = await transaction.get(paymentRef);
      final paymentData = paymentSnapshot.data();
      if (!paymentSnapshot.exists || paymentData == null) {
        throw Exception('Payment request not found.');
      }
      final status = paymentData['paymentStatus']?.toString().toLowerCase();
      if (status != 'pending_verification' ||
          !_isSupportedManualPaymentMode(
            paymentData['paymentMode']?.toString(),
          ) ||
          (paymentData['proofStoragePath'] ?? '').toString().trim().isEmpty ||
          (paymentData['bookingId'] ?? '').toString().trim().isEmpty) {
        throw Exception('This manual payment is not awaiting verification.');
      }

      final bookingId = (paymentData['bookingId'] ?? '').toString();
      final bookingRef = _bookingsCollection.doc(bookingId);
      final bookingSnapshot = await transaction.get(bookingRef);
      final bookingData = bookingSnapshot.data();
      if (!bookingSnapshot.exists ||
          bookingData == null ||
          bookingData['paymentId'] != paymentRef.id ||
          bookingData['userId'] != paymentData['customerId'] ||
          bookingData['ownerId'] != paymentData['ownerId'] ||
          bookingData['status']?.toString().toLowerCase() != 'approved' ||
          bookingData['paymentStatus']?.toString().toLowerCase() !=
              'pending verification') {
        throw Exception('Booking is not awaiting this payment verification.');
      }

      transaction.update(paymentRef, {
        'paymentStatus': 'failed',
        'rejectionReason': trimmedReason,
        'reviewedBy': admin.uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(bookingRef, {
        'paymentStatus': 'Pending',
        'paymentId': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      notificationData = {
        'customerId': (paymentData['customerId'] ?? '').toString(),
        'ownerId': (paymentData['ownerId'] ?? '').toString(),
        'bookingId': bookingId,
        'hallId': (bookingData['hallId'] ?? '').toString(),
        'hallName': (bookingData['hallName'] ?? 'your hall').toString(),
      };
    });

    await _notifyPaymentParticipants(
      customerId: notificationData['customerId']!,
      ownerId: notificationData['ownerId']!,
      bookingId: notificationData['bookingId']!,
      hallId: notificationData['hallId']!,
      title: 'Payment Proof Needs Correction',
      message:
          'The payment proof for ${notificationData['hallName']} was rejected: $trimmedReason',
      type: 'payment_rejected',
    );
  }

  // ==========================================
  // GET PAYMENT FOR A BOOKING
  // ==========================================

  Future<PaymentModel?> getBookingPayment(
    String bookingId, {
    String? customerId,
  }) async {
    Query<Map<String, dynamic>> query =
        _paymentsCollection.where('bookingId', isEqualTo: bookingId);
    if (customerId != null) {
      final normalizedCustomerId = customerId.trim();
      if (normalizedCustomerId.isEmpty) return null;
      query = query.where('customerId', isEqualTo: normalizedCustomerId);
    }

    final snapshot = await query.limit(1).get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final doc = snapshot.docs.first;

    return PaymentModel.fromMap(doc.data(), doc.id);
  }

  // ==========================================
  // GET PAYMENT BY ID
  // ==========================================

  Future<PaymentModel?> getPaymentById(String paymentId) async {
    final doc = await _paymentsCollection.doc(paymentId).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return PaymentModel.fromMap(doc.data()!, doc.id);
  }

  bool _isSupportedManualPaymentMode(String? mode) {
    return const {
      'manual_bank_transfer',
      'manual_easypaisa',
      'manual_jazzcash',
    }.contains(mode);
  }

  bool _isOwnerPaymentRequest(PaymentModel payment) {
    return _isOwnerPaymentRequestMode(payment.paymentMode);
  }

  bool _isOwnerPaymentRequestData(Map<String, dynamic> data) {
    return _isOwnerPaymentRequestMode(data['paymentMode']?.toString());
  }

  bool _isOwnerPaymentRequestMode(String? mode) {
    return const {
      'owner_manual_bank_transfer',
      'owner_manual_easypaisa',
      'owner_manual_jazzcash',
    }.contains(mode);
  }

  bool _matchesImageSignature(Uint8List bytes, String contentType) {
    if (contentType == 'image/jpeg') {
      return bytes.length >= 3 &&
          bytes[0] == 0xFF &&
          bytes[1] == 0xD8 &&
          bytes[2] == 0xFF;
    }
    if (contentType == 'image/png') {
      const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
      if (bytes.length < signature.length) return false;
      for (var index = 0; index < signature.length; index++) {
        if (bytes[index] != signature[index]) return false;
      }
      return true;
    }
    if (contentType == 'image/webp') {
      return bytes.length >= 12 &&
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    }
    return false;
  }
}
