import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/review_model.dart';
import 'admin_notification_service.dart';

class ReviewService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final AdminNotificationService _adminNotificationService =
      AdminNotificationService();

  String? get currentUserId {
    return _auth.currentUser?.uid;
  }

  Future<bool> _isAdmin(String userId) async {
    final profile = await _firestore.collection('users').doc(userId).get();
    return profile.data()?['role']?.toString().toLowerCase() == 'admin';
  }

  CollectionReference<Map<String, dynamic>> _reviewsCollection() {
    return _firestore.collection('reviews');
  }

  // ------------------------------------------------------------
  // ADD REVIEW + ADMIN NOTIFICATION
  // ------------------------------------------------------------

  Future<void> addReview({
    required String hallId,
    required String bookingId,
    required double rating,
    required String review,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    if (hallId.trim().isEmpty) {
      throw Exception('Invalid hall ID.');
    }

    if (bookingId.trim().isEmpty) {
      throw Exception('Invalid booking ID.');
    }

    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5.');
    }

    if (review.trim().isEmpty) {
      throw Exception('Please write a review.');
    }

    if (review.trim().length < 5) {
      throw Exception(
        'Review must contain at least 5 characters.',
      );
    }

    // Check whether this booking already has a review.
    final existingReview = await _reviewsCollection()
        .where('bookingId', isEqualTo: bookingId)
        .where('userId', isEqualTo: user.uid)
        .limit(1)
        .get();

    if (existingReview.docs.isNotEmpty) {
      throw Exception(
        'You have already reviewed this booking.',
      );
    }

    // Get customer name.
    String userName = 'Customer';

    try {
      final userDocument =
          await _firestore.collection('users').doc(user.uid).get();

      final userData = userDocument.data();

      if (userData != null) {
        final name = userData['name'];

        if (name != null && name.toString().trim().isNotEmpty) {
          userName = name.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('Could not load customer name: $e');
    }

    // Create review model.
    final reviewModel = ReviewModel(
      id: '',
      userId: user.uid,
      userName: userName,
      hallId: hallId,
      bookingId: bookingId,
      rating: rating,
      review: review.trim(),
      createdAt: DateTime.now(),
    );

    // Save review in Firestore.
    final reviewDocument = await _reviewsCollection().add(
      reviewModel.toMap(),
    );

    // Update hall rating.
    await _updateHallRating(hallId);

    // Send notification to Admin.
    try {
      final hallDocument =
          await _firestore.collection('halls').doc(hallId).get();

      final hallData = hallDocument.data() ?? {};

      final hallName = (hallData['hallName'] ??
              hallData['name'] ??
              hallData['title'] ??
              'Wedding Hall')
          .toString();

      await _adminNotificationService.newReview(
        customerName: userName,
        hallName: hallName,
        reviewId: reviewDocument.id,
        customerUid: user.uid,
      );

      debugPrint('Admin review notification sent successfully.');
    } catch (e) {
      // Review remains saved if admin notification fails.
      debugPrint('Admin review notification failed: $e');
    }
  }

  // ------------------------------------------------------------
  // GET HALL REVIEWS
  // ------------------------------------------------------------

  Future<List<ReviewModel>> getHallReviews(
    String hallId,
  ) async {
    if (hallId.trim().isEmpty) {
      return <ReviewModel>[];
    }

    final snapshot =
        await _reviewsCollection().where('hallId', isEqualTo: hallId).get();

    final reviews = snapshot.docs
        .map(
          (document) => ReviewModel.fromFirestore(document),
        )
        .toList();

    reviews.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return reviews;
  }

  // ------------------------------------------------------------
  // HALL REVIEWS STREAM
  // ------------------------------------------------------------

  Stream<List<ReviewModel>> hallReviewsStream(
    String hallId,
  ) {
    if (hallId.trim().isEmpty) {
      return Stream.value(<ReviewModel>[]);
    }

    return _reviewsCollection()
        .where('hallId', isEqualTo: hallId)
        .snapshots()
        .map((snapshot) {
      final reviews = snapshot.docs
          .map(
            (document) => ReviewModel.fromFirestore(document),
          )
          .toList();

      reviews.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        return bDate.compareTo(aDate);
      });

      return reviews;
    });
  }

  // ------------------------------------------------------------
  // CHECK EXISTING REVIEW
  // ------------------------------------------------------------

  Future<bool> hasReviewedBooking(
    String bookingId,
  ) async {
    final userId = currentUserId;

    if (userId == null || bookingId.trim().isEmpty) {
      return false;
    }

    final snapshot = await _reviewsCollection()
        .where('bookingId', isEqualTo: bookingId)
        .where('userId', isEqualTo: userId)
        .limit(1)
        .get();

    return snapshot.docs.isNotEmpty;
  }

  // ------------------------------------------------------------
  // GET USER REVIEW FOR BOOKING
  // ------------------------------------------------------------

  Future<ReviewModel?> getBookingReview(
    String bookingId,
  ) async {
    final userId = currentUserId;

    if (userId == null || bookingId.trim().isEmpty) {
      return null;
    }

    final snapshot = await _reviewsCollection()
        .where('bookingId', isEqualTo: bookingId)
        .where('userId', isEqualTo: userId)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    return ReviewModel.fromFirestore(
      snapshot.docs.first,
    );
  }

  // ------------------------------------------------------------
  // UPDATE REVIEW
  // ------------------------------------------------------------

  Future<void> updateReview({
    required String reviewId,
    required String hallId,
    required double rating,
    required String review,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception('Please login first.');
    }

    if (reviewId.trim().isEmpty) {
      throw Exception('Invalid review ID.');
    }

    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5.');
    }

    if (review.trim().length < 5) {
      throw Exception(
        'Review must contain at least 5 characters.',
      );
    }

    final reviewReference = _reviewsCollection().doc(reviewId);

    final existingDocument = await reviewReference.get();

    if (!existingDocument.exists) {
      throw Exception('Review not found.');
    }

    final existingData = existingDocument.data() ?? {};

    final ownerId = (existingData['userId'] ?? '').toString();

    if (ownerId != userId) {
      throw Exception(
        'You can only edit your own review.',
      );
    }

    await reviewReference.update({
      'rating': rating,
      'review': review.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _updateHallRating(hallId);
  }

  // ------------------------------------------------------------
  // DELETE REVIEW
  // ------------------------------------------------------------

  Future<void> deleteReview({
    required String reviewId,
    required String hallId,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception('Please login first.');
    }

    if (reviewId.trim().isEmpty) {
      throw Exception('Invalid review ID.');
    }

    final reviewReference = _reviewsCollection().doc(reviewId);

    final existingDocument = await reviewReference.get();

    if (!existingDocument.exists) {
      throw Exception('Review not found.');
    }

    final existingData = existingDocument.data() ?? {};

    final ownerId = (existingData['userId'] ?? '').toString();

    if (ownerId != userId && !await _isAdmin(userId)) {
      throw Exception(
        'You are not allowed to delete this review.',
      );
    }

    await reviewReference.delete();

    await _updateHallRating(hallId);
  }

  // ------------------------------------------------------------
  // CALCULATE AND UPDATE HALL RATING
  // ------------------------------------------------------------

  Future<void> _updateHallRating(
    String hallId,
  ) async {
    if (hallId.trim().isEmpty) {
      return;
    }

    final snapshot =
        await _reviewsCollection().where('hallId', isEqualTo: hallId).get();

    double totalRating = 0;

    for (final document in snapshot.docs) {
      final data = document.data();
      final value = data['rating'];

      if (value is num) {
        totalRating += value.toDouble();
      } else {
        totalRating += double.tryParse(value?.toString() ?? '') ?? 0;
      }
    }

    final reviewCount = snapshot.docs.length;

    final averageRating = reviewCount == 0 ? 0.0 : totalRating / reviewCount;

    await _firestore.collection('halls').doc(hallId).update({
      'rating': double.parse(
        averageRating.toStringAsFixed(1),
      ),
      'reviewCount': reviewCount,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
