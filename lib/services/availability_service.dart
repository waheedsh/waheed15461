import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/availability_model.dart';

class AvailabilityService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  // ============================================================
  // CURRENT OWNER ID
  // ============================================================

  String? get currentOwnerId =>
      _auth.currentUser?.uid;

  // ============================================================
  // DATE KEY
  // Example: 2026-09-30
  // ============================================================

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  // ============================================================
  // GET ALL AVAILABILITY FOR OWNER'S HALL
  // ============================================================

  Future<List<AvailabilityModel>> getHallAvailability(
    String hallId,
  ) async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      return <AvailabilityModel>[];
    }

    final snapshot = await _firestore
        .collection('availability')
        .where(
          'hallId',
          isEqualTo: hallId,
        )
        .where(
          'ownerId',
          isEqualTo: ownerId,
        )
        .get();

    return snapshot.docs
        .map(
          (doc) => AvailabilityModel.fromFirestore(doc),
        )
        .toList();
  }

  // ============================================================
  // GET AVAILABILITY FOR ONE DATE
  // ============================================================

  Future<AvailabilityModel?> getAvailabilityForDate({
    required String hallId,
    required DateTime date,
  }) async {
    final documentId =
        '${hallId}_${_dateKey(date)}';

    final document = await _firestore
        .collection('availability')
        .doc(documentId)
        .get();

    if (!document.exists ||
        document.data() == null) {
      return null;
    }

    return AvailabilityModel.fromFirestore(
      document,
    );
  }

  // ============================================================
  // CHECK IF DATE IS AVAILABLE
  // ============================================================

  Future<bool> isDateAvailable({
    required String hallId,
    required DateTime date,
  }) async {
    final availability =
        await getAvailabilityForDate(
      hallId: hallId,
      date: date,
    );

    // If owner has not set any status,
    // consider the date available.
    if (availability == null) {
      return true;
    }

    return availability.status == 'Available';
  }

  // ============================================================
  // SAVE / UPDATE AVAILABILITY
  // ============================================================

  Future<void> saveAvailability({
    required String hallId,
    required DateTime date,
    required String status,
  }) async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      throw Exception(
        'Please login as a Hall Owner.',
      );
    }

    final normalizedDate = DateTime(
      date.year,
      date.month,
      date.day,
    );

    final documentId =
        '${hallId}_${_dateKey(normalizedDate)}';

    final documentReference = _firestore
        .collection('availability')
        .doc(documentId);

    final existingDocument =
        await documentReference.get();

    final availability =
        AvailabilityModel(
      id: documentId,
      hallId: hallId,
      ownerId: ownerId,
      date: normalizedDate,
      status: status,
      createdAt: existingDocument.exists
          ? null
          : DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final data = availability.toMap();

    // Don't overwrite the original createdAt
    // when updating an existing document.
    if (existingDocument.exists) {
      data.remove('createdAt');
    }

    await documentReference.set(
      data,
      SetOptions(
        merge: true,
      ),
    );
  }

  // ============================================================
  // DELETE AVAILABILITY
  // ============================================================

  Future<void> deleteAvailability({
    required String hallId,
    required DateTime date,
  }) async {
    final ownerId = currentOwnerId;

    if (ownerId == null) {
      throw Exception(
        'Please login as a Hall Owner.',
      );
    }

    final documentId =
        '${hallId}_${_dateKey(date)}';

    await _firestore
        .collection('availability')
        .doc(documentId)
        .delete();
  }
}