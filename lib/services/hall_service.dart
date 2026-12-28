import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/hall_model.dart';
import '../models/hall_profile.dart';
import '../models/payment_methods_config.dart';

class HallPage {
  const HallPage({
    required this.halls,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<HallModel> halls;
  final QueryDocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

class HallRecordCounts {
  const HallRecordCounts({
    required this.bookings,
    required this.payments,
  });

  final int bookings;
  final int payments;
}

class HallService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const _bookingContactCollection = 'owner_contact';
  static const _bookingContactDocument = 'whatsapp';
  static const _ownerPaymentMethodsCollection = 'owner_payment_methods';
  static const _bookingPaymentMethodsCollection = 'owner_payment_methods';
  static const _bookingPaymentMethodsDocument = 'current';
  static const _ownerContactBatchSize = 4;

  static String normalizeWhatsappNumber(String phoneNumber) {
    var compact = phoneNumber
        .replaceAll(RegExp(r'[\s().-]'), '')
        .replaceAll('[', '')
        .replaceAll(']', '');
    if (!RegExp(r'^\+?\d+$').hasMatch(compact)) {
      throw ArgumentError('Enter a valid WhatsApp number with country code.');
    }

    if (compact.startsWith('00')) {
      compact = '+${compact.substring(2)}';
    } else if (compact.startsWith('03') && compact.length == 11) {
      compact = '+92${compact.substring(1)}';
    } else if (!compact.startsWith('+')) {
      compact = '+$compact';
    }

    final digits = compact.substring(1);
    if (digits.length < 8 || digits.length > 15 || digits.startsWith('0')) {
      throw ArgumentError('Enter a valid WhatsApp number with country code.');
    }
    return compact;
  }

  // ============================================================
  // CURRENT OWNER ID
  // ============================================================

  String? get currentOwnerId {
    return _auth.currentUser?.uid;
  }

  Future<bool> _isAdmin(String uid) async {
    final profile = await _firestore.collection('users').doc(uid).get();
    return profile.data()?['role']?.toString().toLowerCase() == 'admin';
  }

  DocumentReference<Map<String, dynamic>> _ownerPaymentMethodsReference(
    String ownerId,
  ) =>
      _firestore.collection(_ownerPaymentMethodsCollection).doc(ownerId);

  Future<PaymentMethodsConfig> getOwnerPaymentMethods() async {
    final ownerId = currentOwnerId;
    if (ownerId == null) {
      throw StateError('Please log in as a hall owner.');
    }

    final snapshot = await _ownerPaymentMethodsReference(ownerId).get();
    return PaymentMethodsConfig.fromMap(snapshot.data());
  }

  Future<void> saveOwnerPaymentMethods(PaymentMethodsConfig config) async {
    final ownerId = currentOwnerId;
    if (ownerId == null) {
      throw StateError('Please log in as a hall owner.');
    }
    for (final method in config.methods) {
      if (method.enabled && !method.isConfigured) {
        throw ArgumentError(
          'Complete the account details before enabling ${method.name}.',
        );
      }
    }

    final settingsReference = _ownerPaymentMethodsReference(ownerId);
    late int version;
    await _firestore.runTransaction((transaction) async {
      final settingsSnapshot = await transaction.get(settingsReference);
      final currentVersion =
          (settingsSnapshot.data()?['version'] as num?)?.toInt() ?? 0;
      version = currentVersion + 1;
      transaction.set(settingsReference, {
        ...config.toMap(),
        'version': version,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': ownerId,
      });
    });

    await _syncApprovedBookingPaymentMethods(
      ownerId: ownerId,
      config: config,
      version: version,
    );
  }

  Future<void> _syncApprovedBookingPaymentMethods({
    required String ownerId,
    required PaymentMethodsConfig config,
    required int version,
  }) async {
    final bookings = await _firestore
        .collection('bookings')
        .where('ownerId', isEqualTo: ownerId)
        .get();
    final eligibleBookings = bookings.docs.where((booking) {
      final data = booking.data();
      final status = (data['status'] ?? '').toString().toLowerCase();
      final paymentStatus =
          (data['paymentStatus'] ?? '').toString().toLowerCase();
      final paymentId = (data['paymentId'] ?? '').toString().trim();
      return status == 'approved' &&
          const {'unpaid', 'pending', 'rejected', 'failed'}
              .contains(paymentStatus) &&
          paymentId.isEmpty;
    });

    final bookingDocuments = eligibleBookings.toList();
    for (var start = 0; start < bookingDocuments.length; start += 450) {
      final batch = _firestore.batch();
      final end = (start + 450).clamp(0, bookingDocuments.length).toInt();
      for (final booking in bookingDocuments.sublist(start, end)) {
        batch.set(
          booking.reference
              .collection(_bookingPaymentMethodsCollection)
              .doc(_bookingPaymentMethodsDocument),
          {
            ...config.toMap(),
            'configVersion': version,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }
  }

  Future<void> _requireAdmin() async {
    final userId = currentOwnerId;
    if (userId == null || !await _isAdmin(userId)) {
      throw StateError('Only administrators can manage hall availability.');
    }
  }

  // ============================================================
  // GET OWNER HALLS
  // ============================================================

  Future<List<HallModel>> getOwnerHalls() async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      return <HallModel>[];
    }

    final snapshot = await _firestore
        .collection('halls')
        .where(
          'ownerId',
          isEqualTo: ownerId,
        )
        .get();

    return snapshot.docs
        .map(
          (doc) => HallModel.fromFirestore(doc),
        )
        .toList();
  }

  // ============================================================
  // GET ACTIVE HALLS FOR CUSTOMERS
  // ============================================================

  Future<List<HallModel>> getActiveHalls() async {
    final snapshot = await _firestore
        .collection('halls')
        .where(
          'isActive',
          isEqualTo: true,
        )
        .where('ownerWhatsapp', isEqualTo: '')
        .get();

    final halls = snapshot.docs
        .map(
          (doc) => HallModel.fromFirestore(doc),
        )
        .where((hall) => !hall.isDeleted)
        .toList();

    // Highest rated halls first.
    halls.sort(
      (a, b) => b.rating.compareTo(a.rating),
    );

    return halls;
  }

  // ============================================================
  // SEARCH + FILTER HALLS
  // ============================================================

  Future<HallPage> getActiveHallsPage({
    HallPage? after,
    int limit = 20,
  }) async {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be greater than zero.');
    }

    Query<Map<String, dynamic>> query = _firestore
        .collection('halls')
        .where('isActive', isEqualTo: true)
        .where('ownerWhatsapp', isEqualTo: '')
        .limit(limit);

    final previousDocument = after?.lastDocument;
    if (previousDocument != null) {
      query = query.startAfterDocument(previousDocument);
    }

    final snapshot = await query.get();
    final documents = snapshot.docs;

    return HallPage(
      halls: documents
          .map(HallModel.fromFirestore)
          .where((hall) => !hall.isDeleted)
          .toList(),
      lastDocument: documents.isEmpty ? previousDocument : documents.last,
      hasMore: documents.length == limit,
    );
  }

  // ============================================================
  // GET SINGLE HALL
  // ============================================================

  Future<HallModel?> getHallById(
    String hallId,
  ) async {
    if (hallId.trim().isEmpty) {
      return null;
    }

    final document = await _firestore.collection('halls').doc(hallId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    return HallModel.fromFirestore(
      document,
    );
  }

  Future<String> getOwnerWhatsapp() async {
    final ownerId = currentOwnerId;
    if (ownerId == null) {
      throw StateError('Please log in as a hall owner.');
    }

    final profile = await _firestore.collection('users').doc(ownerId).get();
    return (profile.data()?['ownerWhatsapp'] ?? '').toString().trim();
  }

  Future<String> getOwnerWhatsappForBooking(String bookingId) async {
    final normalizedBookingId = bookingId.trim();
    if (normalizedBookingId.isEmpty) return '';

    final contact = await _firestore
        .collection('bookings')
        .doc(normalizedBookingId)
        .collection(_bookingContactCollection)
        .doc(_bookingContactDocument)
        .get();
    return (contact.data()?['whatsappNumber'] ?? '').toString().trim();
  }

  Future<Set<String>> _clearLegacyHallWhatsapp(String ownerId) async {
    final halls = await _firestore
        .collection('halls')
        .where('ownerId', isEqualTo: ownerId)
        .get();

    for (var start = 0; start < halls.docs.length; start += 450) {
      final batch = _firestore.batch();
      final end = (start + 450).clamp(0, halls.docs.length).toInt();
      var hasUpdates = false;
      for (final hall in halls.docs.sublist(start, end)) {
        if (hall.data()['ownerWhatsapp'] != '') {
          batch.update(hall.reference, {
            'ownerWhatsapp': '',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          hasUpdates = true;
        }
      }
      if (hasUpdates) {
        await batch.commit();
      }
    }
    return halls.docs.map((hall) => hall.id).toSet();
  }

  Future<void> _syncApprovedBookingContacts(
    String ownerId,
    String phoneNumber,
    Set<String> ownedHallIds,
  ) async {
    final bookings = await _firestore
        .collection('bookings')
        .where('ownerId', isEqualTo: ownerId)
        .get();
    final approvedBookings = bookings.docs.where((booking) {
      final data = booking.data();
      final status = (data['status'] ?? '').toString().toLowerCase();
      final hallId = (data['hallId'] ?? '').toString();
      return const {'approved', 'confirmed', 'completed'}.contains(status) &&
          ownedHallIds.contains(hallId);
    }).toList();

    // Keep batches below Firestore Rules' 20-document-access-call limit.
    for (var start = 0;
        start < approvedBookings.length;
        start += _ownerContactBatchSize) {
      final batch = _firestore.batch();
      final end = (start + _ownerContactBatchSize)
          .clamp(0, approvedBookings.length)
          .toInt();
      for (final booking in approvedBookings.sublist(start, end)) {
        batch.set(
          booking.reference
              .collection(_bookingContactCollection)
              .doc(_bookingContactDocument),
          {'whatsappNumber': phoneNumber},
        );
      }
      await batch.commit();
    }
  }

  Future<void> saveOwnerWhatsapp(String phoneNumber) async {
    final ownerId = currentOwnerId;
    if (ownerId == null) {
      throw StateError('Please log in as a hall owner.');
    }

    final normalizedPhone = normalizeWhatsappNumber(phoneNumber);

    final ownerProfile = _firestore.collection('users').doc(ownerId);
    final profileSnapshot = await ownerProfile.get();
    if (!profileSnapshot.exists) {
      throw StateError('Owner profile was not found.');
    }
    await ownerProfile.update({
      'ownerWhatsapp': normalizedPhone,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final ownedHallIds = await _clearLegacyHallWhatsapp(ownerId);
    await _syncApprovedBookingContacts(
      ownerId,
      normalizedPhone,
      ownedHallIds,
    );
  }

  // ============================================================
  // ADD HALL
  // ============================================================

  Future<String> addHall({
    required String name,
    required String location,
    required String city,
    required String description,
    required int capacity,
    required int price,
    String imageUrl = '',
    bool isActive = true,
    HallProfile profile = const HallProfile(),
  }) async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      throw Exception(
        'Please login as a Hall Owner.',
      );
    }

    // ----------------------------------------------------------
    // BASIC VALIDATION
    // ----------------------------------------------------------

    if (name.trim().isEmpty) {
      throw Exception(
        'Hall name is required.',
      );
    }

    if (location.trim().isEmpty) {
      throw Exception(
        'Hall location is required.',
      );
    }

    if (city.trim().isEmpty) {
      throw Exception(
        'Hall city is required.',
      );
    }

    if (capacity <= 0) {
      throw Exception(
        'Hall capacity must be greater than 0.',
      );
    }

    if (price < 0) {
      throw Exception(
        'Hall price cannot be negative.',
      );
    }

    // ----------------------------------------------------------
    // CREATE FIRESTORE DOCUMENT
    // ----------------------------------------------------------

    final document = _firestore.collection('halls').doc();

    final hall = HallModel(
      id: document.id,
      ownerId: ownerId,
      name: name.trim(),
      location: location.trim(),
      city: city.trim(),
      description: description.trim(),
      imageUrl: imageUrl.trim(),
      capacity: capacity,
      price: price,
      rating: 0.0,
      isActive: isActive,
      profile: profile,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await document.set(
      hall.toMap(),
    );

    return document.id;
  }

  // ============================================================
  // UPDATE HALL
  // ============================================================

  Future<void> updateHall({
    required String hallId,
    required String name,
    required String location,
    required String city,
    required String description,
    required int capacity,
    required int price,
    String imageUrl = '',
    required bool isActive,
    HallProfile? profile,
    Set<String> confirmedSections = const {},
  }) async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      throw Exception(
        'Please log in to manage halls.',
      );
    }

    if (hallId.trim().isEmpty) {
      throw Exception(
        'Invalid hall ID.',
      );
    }

    // ----------------------------------------------------------
    // BASIC VALIDATION
    // ----------------------------------------------------------

    if (name.trim().isEmpty) {
      throw Exception(
        'Hall name is required.',
      );
    }

    if (location.trim().isEmpty) {
      throw Exception(
        'Hall location is required.',
      );
    }

    if (city.trim().isEmpty) {
      throw Exception(
        'Hall city is required.',
      );
    }

    if (capacity < 0) {
      throw Exception(
        'Hall capacity cannot be negative.',
      );
    }

    if (price < 0) {
      throw Exception(
        'Hall price cannot be negative.',
      );
    }

    // ----------------------------------------------------------
    // CHECK HALL OWNERSHIP
    // ----------------------------------------------------------

    final hallDocument = await _firestore.collection('halls').doc(hallId).get();

    if (!hallDocument.exists) {
      throw Exception(
        'Hall not found.',
      );
    }

    final hallData = hallDocument.data();

    if (hallData == null) {
      throw Exception(
        'Hall data not found.',
      );
    }

    final hallOwnerId = (hallData['ownerId'] ?? '').toString();

    final isOwner = hallOwnerId == ownerId;
    final isAdmin = !isOwner && await _isAdmin(ownerId);
    if (!isOwner && !isAdmin) {
      throw Exception(
        'You are not allowed to update this hall.',
      );
    }
    if (hallData['isDeleted'] == true) {
      throw StateError('Archived halls cannot be edited.');
    }
    if (isOwner && isActive != (hallData['isActive'] == true)) {
      throw StateError('Only administrators can change hall availability.');
    }

    // ----------------------------------------------------------
    // UPDATE
    // ----------------------------------------------------------

    final updates = <String, dynamic>{
      'name': name.trim(),
      'location': location.trim(),
      'city': city.trim(),
      'description': description.trim(),
      'capacity': capacity,
      'price': price,
      'imageUrl': imageUrl.trim(),
      'ownerWhatsapp': '',
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (profile != null) {
      final oldProfile = hallData['profile'] is Map
          ? Map<String, dynamic>.from(hallData['profile'] as Map)
          : <String, dynamic>{};
      final nextProfile = profile.toMap();
      if (isOwner) {
        nextProfile['verificationSections'] = _updateOwnerSectionSubmissions(
          oldProfile: oldProfile,
          nextProfile: nextProfile,
          oldHallFields: hallData,
          nextHallFields: {
            'name': name.trim(),
            'location': location.trim(),
            'city': city.trim(),
            'description': description.trim(),
          },
          ownerId: ownerId,
          confirmedSections: confirmedSections,
        );
        nextProfile['venueDetailsVerified'] =
            nextProfile['verificationSections']['venueDetails']?['status'] ==
                'owner_confirmed';
        final sections =
            nextProfile['verificationSections'] as Map<String, dynamic>;
        updates['isVerified'] = const [
          'basicInfo',
          'venueDetails',
          'services',
          'pricing',
          'gallery',
        ].every(
            (section) => (sections[section] as Map?)?['status'] == 'verified');
      } else {
        nextProfile['verificationSections'] =
            oldProfile['verificationSections'] ?? const <String, dynamic>{};
        nextProfile['venueDetailsVerified'] =
            oldProfile['venueDetailsVerified'] ?? false;
        nextProfile['serviceCatalog'] = oldProfile['serviceCatalog'] ??
            profile.serviceCatalog.map((item) => item.toMap()).toList();
      }
      updates['profile'] = nextProfile;
    }

    await _firestore.collection('halls').doc(hallId).update(updates);
  }

  Map<String, dynamic> _updateOwnerSectionSubmissions({
    required Map<String, dynamic> oldProfile,
    required Map<String, dynamic> nextProfile,
    required Map<String, dynamic> oldHallFields,
    required Map<String, dynamic> nextHallFields,
    required String ownerId,
    required Set<String> confirmedSections,
  }) {
    const sectionFields = <String, List<String>>{
      'basicInfo': [
        'category',
        'province',
        'country',
        'area',
        'landmark',
        'road',
        'plusCode',
        'phoneNumbers',
        'whatsappNumber',
        'email',
        'facebookUrl',
        'tiktokUrl',
        'venueListingUrl',
        'contactVerified',
      ],
      'venueDetails': [
        'minimumCapacity',
        'maximumCapacity',
        'numberOfHalls',
        'indoorOutdoor',
        'parkingAvailable',
        'parkingCapacity',
        'airConditioning',
        'stageAvailable',
        'stageAvailabilityNote',
        'cateringAvailable',
        'cateringAvailabilityNote',
        'decorationAvailable',
        'openingHours',
      ],
      'services': [
        'services',
        'serviceCatalog',
        'eventTypes',
        'servicesVerified'
      ],
      'pricing': ['pricing', 'cancellationPolicy'],
      'gallery': ['gallery'],
    };
    final oldVerification = oldProfile['verificationSections'] is Map
        ? Map<String, dynamic>.from(oldProfile['verificationSections'] as Map)
        : <String, dynamic>{};
    final updatedVerification = <String, dynamic>{};
    final changedSections = sectionFields.entries
        .where(
          (entry) =>
              entry.value.any(
                (field) =>
                    jsonEncode(oldProfile[field]) !=
                    jsonEncode(nextProfile[field]),
              ) ||
              (entry.key == 'basicInfo' &&
                  const ['name', 'location', 'city', 'description'].any(
                    (field) => oldHallFields[field] != nextHallFields[field],
                  )),
        )
        .map((entry) => entry.key)
        .toSet();
    final hasChanges = changedSections.isNotEmpty;

    for (final entry in sectionFields.entries) {
      final oldSection = oldVerification[entry.key] is Map
          ? Map<String, dynamic>.from(oldVerification[entry.key] as Map)
          : <String, dynamic>{};
      final changed = changedSections.contains(entry.key);
      final oldStatus = (oldSection['status'] ?? 'not_submitted').toString();
      final wasReviewed = const {
        'verified',
        'admin_verification_pending',
        'rejected',
        'needs_correction',
      }.contains(oldStatus);
      if (confirmedSections.contains(entry.key)) {
        updatedVerification[entry.key] = {
          'status': 'admin_verification_pending',
          'ownerId': ownerId,
          'ownerConfirmedAt': FieldValue.serverTimestamp(),
          'adminId': '',
          'decidedAt': null,
          'reason': '',
        };
      } else if (changed ||
          ((hasChanges || confirmedSections.isNotEmpty) &&
              oldStatus == 'verified')) {
        updatedVerification[entry.key] = {
          'status': wasReviewed
              ? 'pending_reconfirmation'
              : 'pending_owner_confirmation',
          'ownerId': ownerId,
          'ownerConfirmedAt': oldSection['ownerConfirmedAt'],
          'adminId': '',
          'decidedAt': null,
          'reason': '',
        };
      } else {
        updatedVerification[entry.key] = oldSection;
      }
    }

    for (final entry in oldVerification.entries) {
      updatedVerification.putIfAbsent(entry.key, () => entry.value);
    }
    return updatedVerification;
  }

  Future<void> reviewHallSection({
    required String hallId,
    required String sectionId,
    required String status,
    String reason = '',
  }) async {
    const sections = {
      'basicInfo',
      'venueDetails',
      'services',
      'pricing',
      'gallery',
    };
    const reviewStatuses = {'verified', 'rejected', 'needs_correction'};
    if (!sections.contains(sectionId)) {
      throw ArgumentError.value(sectionId, 'sectionId', 'Unknown section.');
    }
    if (!reviewStatuses.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Invalid review decision.');
    }
    if (status != 'verified' && reason.trim().isEmpty) {
      throw ArgumentError('Provide a reason for this decision.');
    }
    final adminId = currentOwnerId;
    if (adminId == null || !await _isAdmin(adminId)) {
      throw StateError('Only an authorized Admin can review hall details.');
    }
    final reference = _firestore.collection('halls').doc(hallId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (data == null) throw StateError('Hall record was not found.');
      final profile = data['profile'] is Map
          ? Map<String, dynamic>.from(data['profile'] as Map)
          : <String, dynamic>{};
      final verification = profile['verificationSections'] is Map
          ? Map<String, dynamic>.from(profile['verificationSections'] as Map)
          : <String, dynamic>{};
      final section = verification[sectionId] is Map
          ? Map<String, dynamic>.from(verification[sectionId] as Map)
          : <String, dynamic>{};
      if (section['status'] != 'admin_verification_pending') {
        throw StateError('This section is not awaiting Admin verification.');
      }
      verification[sectionId] = {
        ...section,
        'status': status,
        'adminId': adminId,
        'decidedAt': FieldValue.serverTimestamp(),
        'reason': reason.trim(),
      };
      profile['verificationSections'] = verification;
      final allVerified = const {
        'basicInfo',
        'venueDetails',
        'services',
        'pricing',
        'gallery',
      }.every((id) =>
          verification[id] is Map &&
          (verification[id] as Map)['status'] == 'verified');
      transaction.update(reference, {
        'profile': profile,
        'isVerified': allVerified,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> verifyCompleteHallProfile(String hallId) async {
    final adminId = currentOwnerId;
    if (adminId == null || !await _isAdmin(adminId)) {
      throw StateError('Only an authorized Admin can verify hall profiles.');
    }
    final reference = _firestore.collection('halls').doc(hallId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (data == null) throw StateError('Hall record was not found.');
      final profile = data['profile'] is Map
          ? Map<String, dynamic>.from(data['profile'] as Map)
          : <String, dynamic>{};
      final verification = profile['verificationSections'] is Map
          ? Map<String, dynamic>.from(profile['verificationSections'] as Map)
          : <String, dynamic>{};
      const requiredSections = [
        'basicInfo',
        'venueDetails',
        'services',
        'pricing',
        'gallery',
      ];
      if (!requiredSections.every((id) =>
          verification[id] is Map &&
          (verification[id] as Map)['status'] ==
              'admin_verification_pending')) {
        throw StateError(
          'Every profile section must be submitted and pending review.',
        );
      }
      for (final id in requiredSections) {
        verification[id] = {
          ...Map<String, dynamic>.from(verification[id] as Map),
          'status': 'verified',
          'adminId': adminId,
          'decidedAt': FieldValue.serverTimestamp(),
          'reason': '',
        };
      }
      profile['verificationSections'] = verification;
      transaction.update(reference, {
        'profile': profile,
        'isVerified': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> setHallActiveStatus({
    required String hallId,
    required bool isActive,
  }) async {
    await _requireAdmin();
    final normalizedHallId = hallId.trim();
    if (normalizedHallId.isEmpty) {
      throw ArgumentError.value(hallId, 'hallId', 'Must not be empty.');
    }

    final hallReference = _firestore.collection('halls').doc(normalizedHallId);
    await _firestore.runTransaction((transaction) async {
      final hallSnapshot = await transaction.get(hallReference);
      final hallData = hallSnapshot.data();
      if (!hallSnapshot.exists || hallData == null) {
        throw StateError('Wedding hall not found.');
      }
      if (hallData['isDeleted'] == true) {
        throw StateError('Archived halls cannot be reactivated.');
      }

      transaction.update(hallReference, {
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<HallRecordCounts> getHallRecordCounts(String hallId) async {
    await _requireAdmin();
    final normalizedHallId = hallId.trim();
    if (normalizedHallId.isEmpty) {
      throw ArgumentError.value(hallId, 'hallId', 'Must not be empty.');
    }

    final bookings = await _firestore
        .collection('bookings')
        .where('hallId', isEqualTo: normalizedHallId)
        .get();
    final payments = await _firestore
        .collection('payments')
        .where('hallId', isEqualTo: normalizedHallId)
        .get();
    return HallRecordCounts(
      bookings: bookings.size,
      payments: payments.size,
    );
  }

  Future<void> archiveHall(String hallId) async {
    await _requireAdmin();
    final normalizedHallId = hallId.trim();
    if (normalizedHallId.isEmpty) {
      throw ArgumentError.value(hallId, 'hallId', 'Must not be empty.');
    }

    final hallReference = _firestore.collection('halls').doc(normalizedHallId);
    await _firestore.runTransaction((transaction) async {
      final hallSnapshot = await transaction.get(hallReference);
      final hallData = hallSnapshot.data();
      if (!hallSnapshot.exists || hallData == null) {
        throw StateError('Wedding hall not found.');
      }
      if (hallData['isDeleted'] == true) {
        throw StateError('Wedding hall is already archived.');
      }

      transaction.update(hallReference, {
        'isActive': false,
        'isDeleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
