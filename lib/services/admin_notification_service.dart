
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminNotificationService {
  AdminNotificationService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<void> send({
    required String title,
    required String message,
    required String type,
    String? relatedId,
    String? actorUid,
  }) async {
    await _firestore.collection('admin_notifications').add({
      'title': title,
      'message': message,
      'type': type,
      'relatedId': relatedId,
      'actorUid': actorUid,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> newBooking({
    required String bookingId,
    required String customerName,
    required String hallName,
    String? actorUid,
  }) async {
    await send(
      title: 'New Booking Received',
      message: '$customerName submitted a booking for $hallName.',
      type: 'booking',
      relatedId: bookingId,
      actorUid: actorUid,
    );
  }

  Future<void> newUser({
    required String userName,
    required String role,
    required String userUid,
  }) async {
    await send(
      title: 'New User Registered',
      message: '$userName registered as $role.',
      type: 'user',
      relatedId: userUid,
      actorUid: userUid,
    );
  }

  Future<void> newHall({
    required String hallName,
    required String hallId,
    String? ownerUid,
  }) async {
    await send(
      title: 'New Wedding Hall Added',
      message: '$hallName was added to the system.',
      type: 'hall',
      relatedId: hallId,
      actorUid: ownerUid,
    );
  }

  Future<void> newReview({
    required String customerName,
    required String hallName,
    required String reviewId,
    String? customerUid,
  }) async {
    await send(
      title: 'New Customer Review',
      message: '$customerName submitted a review for $hallName.',
      type: 'review',
      relatedId: reviewId,
      actorUid: customerUid,
    );
  }

  Future<void> paymentUpdated({
    required String bookingId,
    required String paymentStatus,
    String? actorUid,
  }) async {
    await send(
      title: 'Payment Status Updated',
      message:
          'Booking $bookingId payment status changed to $paymentStatus.',
      type: 'payment',
      relatedId: bookingId,
      actorUid: actorUid,
    );
  }

  Future<void> bookingStatusUpdated({
    required String bookingId,
    required String hallName,
    required String status,
    String? actorUid,
  }) async {
    await send(
      title: 'Booking Status Updated',
      message: 'Booking for $hallName has been $status.',
      type: 'booking',
      relatedId: bookingId,
      actorUid: actorUid,
    );
  }

  Future<void> bookingCancelled({
    required String bookingId,
    required String customerName,
    required String hallName,
    String? actorUid,
  }) async {
    await send(
      title: 'Booking Cancelled',
      message: '$customerName cancelled the booking for $hallName.',
      type: 'booking',
      relatedId: bookingId,
      actorUid: actorUid,
    );
  }
}
