import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/booking_model.dart';
import '../models/hall_model.dart';
import '../models/payment_methods_config.dart';
import 'hall_service.dart';
import 'notification_service.dart';

class BookingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final NotificationService _notificationService = NotificationService();

  // ============================================================
  // CURRENT USER
  // ============================================================

  String? get currentUserId => _auth.currentUser?.uid;

  // ============================================================
  // DATE HELPERS
  // ============================================================

  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  String _dateKey(DateTime date) {
    final normalizedDate = _normalizeDate(date);

    final year = normalizedDate.year.toString().padLeft(4, '0');
    final month = normalizedDate.month.toString().padLeft(2, '0');
    final day = normalizedDate.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  DateTime? _getEventDate(Map<String, dynamic> data) {
    final value = data['bookingDate'] ?? data['eventDate'];

    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return null;
  }

  bool _hasPendingEdenVenueDetails(
    Map<String, dynamic> hallData,
    Map<String, dynamic> profile,
  ) {
    return HallModel.hasPendingEdenVenueDetails(
      name: (hallData['name'] ?? '').toString(),
      city: (hallData['city'] ?? '').toString(),
      location: (hallData['location'] ?? '').toString(),
      plusCode: (profile['plusCode'] ?? '').toString(),
      venueDetailsVerified: profile['venueDetailsVerified'] == true,
    );
  }

  // ============================================================
  // GET AND VERIFY HALL OWNER
  // ============================================================

  Future<String> _getHallOwnerId(
    String hallId, {
    required int guests,
  }) async {
    final hallDocument = await _firestore.collection('halls').doc(hallId).get();

    if (!hallDocument.exists) {
      throw Exception('Wedding hall not found.');
    }

    final hallData = hallDocument.data()!;

    // Check whether hall is active.
    if (hallData['isActive'] != true || hallData['isDeleted'] == true) {
      throw Exception('This wedding hall is not available for booking.');
    }

    // Check owner-confirmed profile capacity, retaining legacy hall fields.
    final profile = hallData['profile'] is Map
        ? Map<String, dynamic>.from(hallData['profile'] as Map)
        : const <String, dynamic>{};
    final pendingEdenDetails = _hasPendingEdenVenueDetails(hallData, profile);
    final capacityValue = pendingEdenDetails
        ? hallData['capacity']
        : profile['maximumCapacity'] ?? hallData['capacity'];
    final capacity = capacityValue is num
        ? capacityValue.toInt()
        : int.tryParse(capacityValue?.toString() ?? '') ?? 0;
    final minimumValue = pendingEdenDetails ? null : profile['minimumCapacity'];
    final minimumCapacity = minimumValue is num
        ? minimumValue.toInt()
        : int.tryParse(minimumValue?.toString() ?? '');

    if (capacity <= 0) {
      throw Exception('Hall capacity information is invalid.');
    }

    if (guests > capacity ||
        (minimumCapacity != null && guests < minimumCapacity)) {
      throw Exception(
        minimumCapacity != null && guests < minimumCapacity
            ? 'This hall requires at least $minimumCapacity guests.'
            : 'Guest limit exceeded! This hall allows maximum $capacity guests.',
      );
    }

    // Get hall owner.
    final ownerId = (hallData['ownerId'] ?? '').toString();

    if (ownerId.isEmpty) {
      throw Exception('Hall owner information not found.');
    }

    return ownerId;
  }

  // ============================================================
  // CHECK DATE BOOKABLE
  // ============================================================

  Future<bool> isDateBookable({
    required String hallId,
    required DateTime date,
  }) async {
    if (hallId.trim().isEmpty) return false;

    final normalizedDate = _normalizeDate(date);
    final dateKey = _dateKey(normalizedDate);

    final availabilityId = '${hallId}_$dateKey';

    final availabilityDocument =
        await _firestore.collection('availability').doc(availabilityId).get();

    if (availabilityDocument.exists) {
      final availabilityData = availabilityDocument.data();

      final status =
          (availabilityData?['status'] ?? '').toString().toLowerCase();

      if (status != 'available') return false;
    }

    return true;
  }

  // ============================================================
  // GET UNAVAILABLE DATES
  // ============================================================

  Future<Set<DateTime>> getUnavailableDates(String hallId) async {
    final unavailableDates = <DateTime>{};

    if (hallId.trim().isEmpty) return unavailableDates;

    final availabilitySnapshot = await _firestore
        .collection('availability')
        .where('hallId', isEqualTo: hallId)
        .get();

    for (final document in availabilitySnapshot.docs) {
      final data = document.data();

      final status = (data['status'] ?? '').toString().toLowerCase();

      if (status == 'unavailable' ||
          status == 'blocked' ||
          status == 'pending' ||
          status == 'booked') {
        final value = data['date'];

        DateTime? date;

        if (value is Timestamp) date = value.toDate();
        if (value is DateTime) date = value;

        if (date != null) {
          unavailableDates.add(_normalizeDate(date));
        }
      }
    }

    return unavailableDates;
  }

  // ============================================================
  // CREATE BOOKING
  // ============================================================

  Future<String> createBooking({
    required String hallId,
    required String hallName,
    required String hallPrice,
    required String customerName,
    required String customerEmail,
    required String phone,
    required String eventType,
    String eventTime = '',
    required int guests,
    required DateTime bookingDate,
    required String packageName,
    required int totalPrice,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login before booking a hall.');
    }

    if (hallId.trim().isEmpty) {
      throw Exception('Invalid hall ID.');
    }

    if (customerName.trim().isEmpty) {
      throw Exception('Customer name is required.');
    }

    if (!RegExp(r'^03[0-9]{9}$').hasMatch(phone.trim())) {
      throw Exception(
        'Enter a valid 11-digit phone number (03XXXXXXXXX).',
      );
    }

    if (guests <= 0) {
      throw Exception('Number of guests must be greater than 0.');
    }

    if (totalPrice < 0) {
      throw Exception('Invalid booking price.');
    }

    final normalizedDate = _normalizeDate(bookingDate);
    final today = _normalizeDate(DateTime.now());

    if (normalizedDate.isBefore(today)) {
      throw Exception('Booking date cannot be in the past.');
    }

    // Get hall owner.
    final hallOwnerId = await _getHallOwnerId(
      hallId,
      guests: guests,
    );

    // Check availability.
    final bookable = await isDateBookable(
      hallId: hallId,
      date: normalizedDate,
    );

    if (!bookable) {
      throw Exception(
        'This hall is not available on the selected date.',
      );
    }

    final bookingReference = _firestore.collection('bookings').doc();

    final bookingId = bookingReference.id;

    final bookingData = {
      'bookingId': bookingId,
      'userId': user.uid,
      'ownerId': hallOwnerId,
      'hallId': hallId,
      'customerName': customerName.trim(),
      'customerEmail': customerEmail.trim(),
      'phone': phone.trim(),
      'hallName': hallName.trim(),
      'hallPrice': hallPrice.trim(),
      'eventType': eventType.trim(),
      if (eventTime.trim().isNotEmpty) 'eventTime': eventTime.trim(),
      'guests': guests,
      'bookingDate': Timestamp.fromDate(normalizedDate),
      'packageName': packageName.trim(),
      'totalPrice': totalPrice,
      'status': 'Pending',
      'paymentStatus': 'Unpaid',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final hallReference = _firestore.collection('halls').doc(hallId);
    final availabilityReference = _firestore
        .collection('availability')
        .doc('${hallId}_${_dateKey(normalizedDate)}');

    await _firestore.runTransaction((transaction) async {
      final hallSnapshot = await transaction.get(hallReference);
      final availabilitySnapshot = await transaction.get(availabilityReference);

      final hallData = hallSnapshot.data();
      if (!hallSnapshot.exists || hallData == null) {
        throw Exception('Wedding hall not found.');
      }

      final profile = hallData['profile'] is Map
          ? Map<String, dynamic>.from(hallData['profile'] as Map)
          : const <String, dynamic>{};
      final pendingEdenDetails = _hasPendingEdenVenueDetails(hallData, profile);
      final capacityValue = pendingEdenDetails
          ? hallData['capacity']
          : profile['maximumCapacity'] ?? hallData['capacity'];
      final capacity = capacityValue is num
          ? capacityValue.toInt()
          : int.tryParse(capacityValue?.toString() ?? '');
      final minimumValue =
          pendingEdenDetails ? null : profile['minimumCapacity'];
      final minimumCapacity = minimumValue is num
          ? minimumValue.toInt()
          : int.tryParse(minimumValue?.toString() ?? '');
      if (hallData['isActive'] != true ||
          hallData['isDeleted'] == true ||
          hallData['ownerId'] != hallOwnerId ||
          capacity == null ||
          guests > capacity ||
          (minimumCapacity != null && guests < minimumCapacity)) {
        throw Exception('This hall is no longer available for booking.');
      }

      if (availabilitySnapshot.exists &&
          (availabilitySnapshot.data()?['status'] ?? '')
                  .toString()
                  .toLowerCase() !=
              'available') {
        throw Exception('This date is no longer available.');
      }

      transaction.set(bookingReference, bookingData);
      transaction.set(
        availabilityReference,
        {
          'hallId': hallId,
          'ownerId': hallOwnerId,
          'bookingId': bookingId,
          'date': Timestamp.fromDate(normalizedDate),
          'status': 'Pending',
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });

    // Customer notification.
    try {
      await _notificationService.createNotification(
        userId: user.uid,
        title: 'Booking Submitted',
        message:
            'Your booking request for $hallName has been submitted successfully and is waiting for approval.',
        type: 'booking_created',
        bookingId: bookingId,
        hallId: hallId,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Could not notify customer about booking submission.',
        name: 'BookingService',
        error: error,
        stackTrace: stackTrace,
      );
    }

    // Hall Owner notification.
    try {
      await _notificationService.createNotification(
        userId: hallOwnerId,
        title: 'New Booking Request',
        message:
            '${customerName.trim()} has requested a booking for $hallName.',
        type: 'booking_created',
        bookingId: bookingId,
        hallId: hallId,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Could not notify hall owner about booking submission.',
        name: 'BookingService',
        error: error,
        stackTrace: stackTrace,
      );
    }

    return bookingId;
  }

  // ============================================================
  // GET ALL BOOKINGS
  // ============================================================

  Future<List<BookingModel>> getBookings() async {
    final snapshot = await _firestore
        .collection('bookings')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((document) => BookingModel.fromFirestore(document))
        .toList();
  }

  // ============================================================
  // GET CUSTOMER BOOKINGS
  // ============================================================

  Future<List<BookingModel>> getMyBookings() async {
    final userId = currentUserId;

    if (userId == null) return <BookingModel>[];

    final snapshot = await _firestore
        .collection('bookings')
        .where('userId', isEqualTo: userId)
        .get();

    final bookings = snapshot.docs
        .map((document) => BookingModel.fromFirestore(document))
        .toList();

    bookings.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return bookings;
  }

  Future<BookingModel?> getMyBookingById(String bookingId) async {
    final userId = currentUserId;
    final normalizedId = bookingId.trim();
    if (userId == null || normalizedId.isEmpty) return null;

    final document =
        await _firestore.collection('bookings').doc(normalizedId).get();
    final data = document.data();
    if (!document.exists || data == null || data['userId'] != userId) {
      return null;
    }

    return BookingModel.fromFirestore(document);
  }

  // ============================================================
  // GET OWNER BOOKINGS
  // ============================================================

  Future<List<BookingModel>> getOwnerBookings() async {
    final ownerId = currentUserId;

    if (ownerId == null) return <BookingModel>[];

    final hallsSnapshot = await _firestore
        .collection('halls')
        .where('ownerId', isEqualTo: ownerId)
        .get();

    final hallIds = hallsSnapshot.docs.map((document) => document.id).toSet();

    if (hallIds.isEmpty) return <BookingModel>[];

    final bookingsSnapshot = await _firestore
        .collection('bookings')
        .where('ownerId', isEqualTo: ownerId)
        .get();

    final bookings = bookingsSnapshot.docs
        .map((document) => BookingModel.fromFirestore(document))
        .where((booking) => hallIds.contains(booking.hallId))
        .toList();

    bookings.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return bookings;
  }

  // ============================================================
  // UPDATE BOOKING STATUS
  // ============================================================

  Future<void> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    final ownerId = currentUserId;
    if (ownerId == null) {
      throw Exception('Please login as a Hall Owner.');
    }

    final normalizedStatus = status.trim();
    const allowedStatuses = {
      'Approved',
      'Rejected',
      'Completed',
      'Cancelled',
    };
    if (!allowedStatuses.contains(normalizedStatus)) {
      throw Exception('Invalid booking status.');
    }

    final bookingReference = _firestore.collection('bookings').doc(bookingId);
    final ownerProfileReference = _firestore.collection('users').doc(ownerId);
    late Map<String, dynamic> updatedBookingData;

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingReference);
      final bookingData = bookingSnapshot.data();
      if (!bookingSnapshot.exists || bookingData == null) {
        throw Exception('Booking not found.');
      }

      final hallId = (bookingData['hallId'] ?? '').toString();
      final hallReference = _firestore.collection('halls').doc(hallId);
      final hallSnapshot = await transaction.get(hallReference);
      final hallData = hallSnapshot.data();
      if (!hallSnapshot.exists || hallData == null) {
        throw Exception('Wedding hall not found.');
      }
      if (hallData['ownerId'] != ownerId || bookingData['ownerId'] != ownerId) {
        throw Exception('You are not authorized to update this booking.');
      }

      final ownerProfileSnapshot = await transaction.get(ownerProfileReference);
      final savedOwnerWhatsapp =
          ownerProfileSnapshot.data()?['ownerWhatsapp']?.toString().trim() ??
              '';
      DocumentSnapshot<Map<String, dynamic>>? ownerPaymentMethodsSnapshot;
      if (normalizedStatus == 'Approved') {
        ownerPaymentMethodsSnapshot = await transaction.get(
          _firestore.collection('owner_payment_methods').doc(ownerId),
        );
      }
      String? normalizedOwnerWhatsapp;
      if (normalizedStatus == 'Approved' && savedOwnerWhatsapp.isNotEmpty) {
        try {
          normalizedOwnerWhatsapp =
              HallService.normalizeWhatsappNumber(savedOwnerWhatsapp);
        } on ArgumentError {
          normalizedOwnerWhatsapp = null;
        }
      }

      final oldStatus = (bookingData['status'] ?? '').toString().toLowerCase();
      final paymentStatus =
          (bookingData['paymentStatus'] ?? 'Unpaid').toString().toLowerCase();

      if (normalizedStatus == 'Approved' || normalizedStatus == 'Rejected') {
        if (oldStatus != 'pending') {
          throw Exception('Only pending booking requests can be reviewed.');
        }
      } else if (normalizedStatus == 'Completed') {
        if (oldStatus != 'confirmed' || paymentStatus != 'paid') {
          throw Exception(
            'Only a confirmed, paid booking can be completed.',
          );
        }
      } else if (oldStatus == 'cancelled' ||
          oldStatus == 'rejected' ||
          oldStatus == 'completed' ||
          paymentStatus == 'paid' ||
          paymentStatus == 'pending verification') {
        throw Exception('This booking cannot be cancelled.');
      }

      final bookingDate = _getEventDate(bookingData);
      DocumentReference<Map<String, dynamic>>? availabilityReference;
      DocumentSnapshot<Map<String, dynamic>>? availabilitySnapshot;
      if (hallId.isNotEmpty && bookingDate != null) {
        availabilityReference = _firestore
            .collection('availability')
            .doc('${hallId}_${_dateKey(bookingDate)}');
        availabilitySnapshot = await transaction.get(availabilityReference);
      }

      if (normalizedStatus == 'Approved' &&
          availabilitySnapshot != null &&
          availabilitySnapshot.exists) {
        final availabilityData = availabilitySnapshot.data() ?? {};
        final availabilityStatus =
            (availabilityData['status'] ?? '').toString().toLowerCase();
        final reservedBookingId =
            (availabilityData['bookingId'] ?? '').toString();
        final isThisPendingReservation =
            availabilityStatus == 'pending' && reservedBookingId == bookingId;
        final isLegacyAvailableSlot = availabilityStatus == 'available' &&
            (reservedBookingId.isEmpty || reservedBookingId == bookingId);
        if (!isThisPendingReservation && !isLegacyAvailableSlot) {
          throw Exception('This date is no longer available.');
        }
      }

      final updates = <String, dynamic>{
        'status': normalizedStatus,
        'ownerId': ownerId,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (normalizedStatus == 'Approved') {
        updates['paymentStatus'] = 'Pending';
      }
      transaction.update(bookingReference, updates);

      final ownerPaymentMethods = ownerPaymentMethodsSnapshot?.data();
      final paymentMethodsVersion =
          (ownerPaymentMethods?['version'] as num?)?.toInt() ?? 0;
      if (normalizedStatus == 'Approved' &&
          ownerPaymentMethods != null &&
          paymentMethodsVersion > 0) {
        transaction.set(
          bookingReference.collection('owner_payment_methods').doc('current'),
          {
            ...PaymentMethodsConfig.fromMap(ownerPaymentMethods).toMap(),
            'configVersion': paymentMethodsVersion,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }

      if (normalizedOwnerWhatsapp != null) {
        if (normalizedOwnerWhatsapp != savedOwnerWhatsapp) {
          transaction.update(ownerProfileReference, {
            'ownerWhatsapp': normalizedOwnerWhatsapp,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        transaction.set(
          bookingReference.collection('owner_contact').doc('whatsapp'),
          {'whatsappNumber': normalizedOwnerWhatsapp},
        );
      }

      if (availabilityReference != null &&
          availabilitySnapshot != null &&
          normalizedStatus == 'Approved') {
        transaction.set(
          availabilityReference,
          {
            'hallId': hallId,
            'ownerId': ownerId,
            'bookingId': bookingId,
            'date': Timestamp.fromDate(_normalizeDate(bookingDate!)),
            'status': 'Booked',
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } else if (availabilityReference != null &&
          availabilitySnapshot != null &&
          availabilitySnapshot.exists &&
          (normalizedStatus == 'Rejected' || normalizedStatus == 'Cancelled')) {
        final availabilityData = availabilitySnapshot.data() ?? {};
        final reservedBookingId =
            (availabilityData['bookingId'] ?? '').toString();
        final availabilityStatus =
            (availabilityData['status'] ?? '').toString().toLowerCase();
        final releasePending = oldStatus == 'pending' &&
            availabilityStatus == 'pending' &&
            reservedBookingId == bookingId;
        final releaseBooked =
            (oldStatus == 'approved' || oldStatus == 'confirmed') &&
                availabilityStatus == 'booked' &&
                reservedBookingId == bookingId;
        if (releasePending || releaseBooked) {
          transaction.set(
            availabilityReference,
            {
              'hallId': hallId,
              'ownerId': ownerId,
              'bookingId': FieldValue.delete(),
              'date': Timestamp.fromDate(_normalizeDate(bookingDate!)),
              'status': 'Available',
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
      }

      updatedBookingData = {
        ...bookingData,
        'hallId': hallId,
        'status': normalizedStatus,
      };
    });

    final customerUserId = (updatedBookingData['userId'] ?? '').toString();
    if (customerUserId.isEmpty) return;

    final hallId = (updatedBookingData['hallId'] ?? '').toString();
    final hallName = (updatedBookingData['hallName'] ?? '').toString();
    final notification = switch (normalizedStatus) {
      'Approved' => (
          'Booking Approved',
          'Your booking for $hallName was approved. Payment is now pending.',
          'booking_approved',
        ),
      'Rejected' => (
          'Booking Rejected',
          'Your booking for $hallName has been rejected.',
          'booking_rejected',
        ),
      'Completed' => (
          'Booking Completed',
          'Your booking for $hallName has been marked as completed.',
          'booking_completed',
        ),
      _ => (
          'Booking Cancelled',
          'Your booking for $hallName has been cancelled.',
          'booking_cancelled',
        ),
    };

    final ownerNotification = (
      notification.$1,
      'Booking $bookingId for $hallName was ${normalizedStatus.toLowerCase()}.',
      notification.$3,
    );
    for (final recipient in {
      customerUserId: notification,
      ownerId: ownerNotification,
    }.entries) {
      try {
        await _notificationService.createNotification(
          userId: recipient.key,
          title: recipient.value.$1,
          message: recipient.value.$2,
          type: recipient.value.$3,
          bookingId: bookingId,
          hallId: hallId,
        );
      } catch (error, stackTrace) {
        developer.log(
          'Could not notify booking participant ${recipient.key}.',
          name: 'BookingService',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  // ============================================================
  // CUSTOMER CANCEL BOOKING
  // ============================================================

  Future<void> cancelCustomerBooking({
    required String bookingId,
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      throw Exception('Please login first.');
    }

    final bookingReference = _firestore.collection('bookings').doc(bookingId);
    late String hallId;
    late String hallName;
    late String ownerId;
    late String customerName;

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingReference);
      final bookingData = bookingSnapshot.data();
      if (!bookingSnapshot.exists || bookingData == null) {
        throw Exception('Booking not found.');
      }
      if (bookingData['userId'] != userId) {
        throw Exception('You are not authorized to cancel this booking.');
      }

      final currentStatus =
          (bookingData['status'] ?? '').toString().toLowerCase();
      final paymentStatus =
          (bookingData['paymentStatus'] ?? 'Unpaid').toString().toLowerCase();
      if (currentStatus == 'cancelled' ||
          currentStatus == 'rejected' ||
          currentStatus == 'completed' ||
          paymentStatus == 'paid' ||
          paymentStatus == 'pending verification') {
        throw Exception('This booking cannot be cancelled.');
      }

      hallId = (bookingData['hallId'] ?? '').toString();
      hallName = (bookingData['hallName'] ?? '').toString();
      customerName = (bookingData['customerName'] ?? 'Customer').toString();
      ownerId = (bookingData['ownerId'] ?? '').toString();

      final bookingDate = _getEventDate(bookingData);
      DocumentReference<Map<String, dynamic>>? availabilityReference;
      DocumentSnapshot<Map<String, dynamic>>? availabilitySnapshot;
      if (hallId.isNotEmpty && bookingDate != null) {
        availabilityReference = _firestore
            .collection('availability')
            .doc('${hallId}_${_dateKey(bookingDate)}');
        availabilitySnapshot = await transaction.get(availabilityReference);
      }

      transaction.update(bookingReference, {
        'status': 'Cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (availabilityReference != null &&
          availabilitySnapshot != null &&
          availabilitySnapshot.exists) {
        final availabilityData = availabilitySnapshot.data() ?? {};
        final availabilityStatus =
            (availabilityData['status'] ?? '').toString().toLowerCase();
        final reservationBookingId =
            (availabilityData['bookingId'] ?? '').toString();
        final isThisReservation = reservationBookingId == bookingId ||
            (reservationBookingId.isEmpty &&
                (currentStatus == 'approved' || currentStatus == 'confirmed') &&
                availabilityStatus == 'booked');
        if (isThisReservation &&
            (availabilityStatus == 'pending' ||
                availabilityStatus == 'booked')) {
          transaction.set(
            availabilityReference,
            {
              'hallId': hallId,
              'ownerId': ownerId,
              'bookingId': FieldValue.delete(),
              'date': Timestamp.fromDate(_normalizeDate(bookingDate!)),
              'status': 'Available',
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
      }
    });

    // Customer notification.
    try {
      await _notificationService.createNotification(
        userId: userId,
        title: 'Booking Cancelled',
        message: 'Your booking for $hallName has been cancelled successfully.',
        type: 'booking_cancelled',
        bookingId: bookingId,
        hallId: hallId,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Could not notify customer about booking cancellation.',
        name: 'BookingService',
        error: error,
        stackTrace: stackTrace,
      );
    }

    // Hall Owner notification with customer name.
    if (ownerId.isNotEmpty) {
      try {
        await _notificationService.createNotification(
          userId: ownerId,
          title: 'Booking Cancelled by Customer',
          message: '$customerName has cancelled the booking for $hallName.',
          type: 'booking_cancelled',
          bookingId: bookingId,
          hallId: hallId,
        );
      } catch (error, stackTrace) {
        developer.log(
          'Could not notify hall owner about booking cancellation.',
          name: 'BookingService',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Future<void> deleteAdminBooking({
    required String documentId,
  }) async {
    final admin = _auth.currentUser;
    if (admin == null) {
      throw Exception('Please login first.');
    }

    final adminProfile =
        await _firestore.collection('users').doc(admin.uid).get();
    if (adminProfile.data()?['role']?.toString().toLowerCase() != 'admin') {
      throw Exception('Access denied. Admin only.');
    }

    final bookingReference = _firestore.collection('bookings').doc(documentId);
    final bookingSnapshot = await bookingReference.get();
    final bookingData = bookingSnapshot.data();
    if (!bookingSnapshot.exists || bookingData == null) {
      throw Exception('Booking not found.');
    }

    final bookingId =
        (bookingData['bookingId'] ?? bookingSnapshot.id).toString();
    final relatedPayments = await _firestore
        .collection('payments')
        .where('bookingId', isEqualTo: bookingId)
        .limit(1)
        .get();
    if (relatedPayments.docs.isNotEmpty) {
      throw Exception(
        'This booking has payment records. Delete is blocked to protect financial history.',
      );
    }

    const removableStatuses = {
      'completed',
      'cancelled',
      'canceled',
      'rejected',
    };
    final paymentStatus =
        (bookingData['paymentStatus'] ?? '').toString().trim().toLowerCase();
    if (!['', 'unpaid', 'failed', 'rejected', 'cancelled']
        .contains(paymentStatus)) {
      throw Exception(
        'This booking has a payment status that requires its financial record to be preserved.',
      );
    }

    await _firestore.runTransaction((transaction) async {
      final latestBooking = await transaction.get(bookingReference);
      final latestData = latestBooking.data();
      if (!latestBooking.exists || latestData == null) {
        throw Exception('Booking no longer exists.');
      }

      final latestStatus =
          (latestData['status'] ?? '').toString().trim().toLowerCase();
      if (!removableStatuses.contains(latestStatus)) {
        throw Exception(
          'Only completed, cancelled, or rejected bookings can be deleted.',
        );
      }

      final latestPaymentStatus =
          (latestData['paymentStatus'] ?? '').toString().trim().toLowerCase();
      if (!['', 'unpaid', 'failed', 'rejected', 'cancelled']
          .contains(latestPaymentStatus)) {
        throw Exception(
          'This booking has a payment status that requires its financial record to be preserved.',
        );
      }

      final hallId = (latestData['hallId'] ?? '').toString();
      final bookingDate = _getEventDate(latestData);
      if (hallId.isNotEmpty && bookingDate != null) {
        final availabilityReference = _firestore
            .collection('availability')
            .doc('${hallId}_${_dateKey(bookingDate)}');
        final availability = await transaction.get(availabilityReference);
        final availabilityStatus =
            (availability.data()?['status'] ?? '').toString().toLowerCase();
        if (availabilityStatus == 'booked') {
          throw Exception(
            'This booking still blocks its date. Update hall availability before deleting it.',
          );
        }
      }

      transaction.delete(bookingReference);
    });
  }
}
