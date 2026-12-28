import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/notification_model.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get currentUserId {
    return _auth.currentUser?.uid;
  }

  // ============================================================
  // USER NOTIFICATIONS COLLECTION
  // ============================================================

  CollectionReference<Map<String, dynamic>> _notificationsCollection(
    String userId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications');
  }

  CollectionReference<Map<String, dynamic>> _adminNotificationsCollection() {
    return _firestore.collection('admin_notifications');
  }

  // ============================================================
  // CREATE NOTIFICATION
  // ============================================================

  Future<void> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    String bookingId = '',
    String hallId = '',
  }) async {
    if (userId.trim().isEmpty) {
      throw Exception(
        'Invalid user ID.',
      );
    }

    await _notificationsCollection(userId).add({
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'bookingId': bookingId,
      'hallId': hallId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // GET CURRENT USER NOTIFICATIONS
  // ============================================================

  Future<List<NotificationModel>> getNotifications({bool admin = false}) async {
    final userId = currentUserId;

    if (userId == null) {
      return <NotificationModel>[];
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    final snapshot = await collection
        .orderBy(
          'createdAt',
          descending: true,
        )
        .get();

    return snapshot.docs
        .map(
          (document) => NotificationModel.fromFirestore(
            document,
          ),
        )
        .toList();
  }

  // ============================================================
  // NOTIFICATIONS STREAM
  // ============================================================

  Stream<List<NotificationModel>> notificationsStream({bool admin = false}) {
    final userId = currentUserId;

    if (userId == null) {
      return Stream.value(
        <NotificationModel>[],
      );
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    return collection
        .orderBy(
          'createdAt',
          descending: true,
        )
        .snapshots()
        .map(
      (snapshot) {
        return snapshot.docs
            .map(
              (document) => NotificationModel.fromFirestore(
                document,
              ),
            )
            .toList();
      },
    );
  }

  // ============================================================
  // UNREAD COUNT
  // ============================================================

  Stream<int> unreadCountStream({bool admin = false}) {
    final userId = currentUserId;

    if (userId == null) {
      return Stream.value(0);
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    return collection
        .where(
          'isRead',
          isEqualTo: false,
        )
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.length,
        );
  }

  // ============================================================
  // MARK ONE AS READ
  // ============================================================

  Future<void> markAsRead(
    String notificationId, {
    bool admin = false,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login first.',
      );
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    await collection.doc(notificationId).update({
      'isRead': true,
    });
  }

  Future<void> markAsUnread(
    String notificationId, {
    bool admin = false,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception('Please login first.');
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    await collection.doc(notificationId).update({
      'isRead': false,
    });
  }

  // ============================================================
  // MARK ALL AS READ
  // ============================================================

  Future<void> markAllAsRead({bool admin = false}) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login first.',
      );
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    final snapshot = await collection
        .where(
          'isRead',
          isEqualTo: false,
        )
        .get();

    if (snapshot.docs.isEmpty) {
      return;
    }

    for (var start = 0; start < snapshot.docs.length; start += 450) {
      final batch = _firestore.batch();
      final end = (start + 450 < snapshot.docs.length)
          ? start + 450
          : snapshot.docs.length;

      for (final document in snapshot.docs.sublist(start, end)) {
        batch.update(document.reference, {'isRead': true});
      }

      await batch.commit();
    }
  }

  // ============================================================
  // DELETE ONE NOTIFICATION
  // ============================================================

  Future<void> deleteNotification(
    String notificationId, {
    bool admin = false,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login first.',
      );
    }

    final collection = admin
        ? _adminNotificationsCollection()
        : _notificationsCollection(userId);
    await collection.doc(notificationId).delete();
  }

  // ============================================================
  // DELETE ALL NOTIFICATIONS
  // ============================================================

  Future<void> deleteAllNotifications() async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login first.',
      );
    }

    final snapshot = await _notificationsCollection(userId).get();

    if (snapshot.docs.isEmpty) {
      return;
    }

    for (var start = 0; start < snapshot.docs.length; start += 450) {
      final batch = _firestore.batch();
      final end = (start + 450 < snapshot.docs.length)
          ? start + 450
          : snapshot.docs.length;

      for (final document in snapshot.docs.sublist(start, end)) {
        batch.delete(document.reference);
      }

      await batch.commit();
    }
  }
}
