import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/booking_model.dart';

class ChatService {
  ChatService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchChatRooms({
    required bool isOwner,
  }) {
    final uid = currentUserId;
    if (uid == null) {
      return Stream<QuerySnapshot<Map<String, dynamic>>>.error(
        StateError('Please log in to view chats.'),
      );
    }

    return _firestore
        .collection('chats')
        .where(isOwner ? 'ownerId' : 'customerId', isEqualTo: uid)
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchChatRoom(String chatId) {
    return _firestore.collection('chats').doc(chatId).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> ensureCustomerChat(BookingModel booking) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in to contact the hall owner.');
    }
    if (booking.id.trim().isEmpty ||
        booking.userId != user.uid ||
        booking.ownerId.trim().isEmpty ||
        booking.hallId.trim().isEmpty) {
      throw StateError('This booking cannot be used to start a chat.');
    }

    final bookingRef = _firestore.collection('bookings').doc(booking.id);
    final roomRef = _firestore.collection('chats').doc(booking.id);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);
      if (!bookingSnapshot.exists) {
        throw StateError('The booking could not be found.');
      }

      final bookingData = bookingSnapshot.data() ?? {};
      final customerId = (bookingData['userId'] ?? '').toString();
      final ownerId = (bookingData['ownerId'] ?? '').toString();
      final hallId = (bookingData['hallId'] ?? '').toString();
      if (customerId != user.uid ||
          ownerId != booking.ownerId ||
          hallId != booking.hallId) {
        throw StateError('This booking is no longer available for chat.');
      }

      final roomSnapshot = await transaction.get(roomRef);
      if (roomSnapshot.exists) {
        final room = roomSnapshot.data() ?? {};
        if (room['customerId'] != user.uid ||
            room['ownerId'] != ownerId ||
            room['hallId'] != hallId) {
          throw StateError('This chat does not match the booking.');
        }
        return;
      }

      final customerName =
          (bookingData['customerName'] ?? booking.customerName).toString();
      final hallName = (bookingData['hallName'] ?? booking.hallName).toString();
      transaction.set(roomRef, {
        'bookingId': booking.id,
        'hallId': hallId,
        'hallName': hallName,
        'customerId': customerId,
        'customerName': customerName,
        'ownerId': ownerId,
        'ownerName': 'Hall Owner',
        'participants': [customerId, ownerId],
        'lastMessage': '',
        'lastMessageId': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'unreadCountCustomer': 0,
        'unreadCountOwner': 0,
        'lastReadAtCustomer': FieldValue.serverTimestamp(),
        'lastReadAtOwner': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> sendMessage({
    required String chatId,
    required String text,
  }) async {
    final user = _auth.currentUser;
    final normalizedText = text.trim();
    if (user == null) {
      throw StateError('Please log in to send a message.');
    }
    if (normalizedText.isEmpty) {
      throw ArgumentError('Enter a message before sending.');
    }
    if (normalizedText.length > 4000) {
      throw ArgumentError('Messages cannot exceed 4,000 characters.');
    }

    final roomRef = _firestore.collection('chats').doc(chatId);
    final profileRef = _firestore.collection('users').doc(user.uid);
    final messageRef = roomRef.collection('messages').doc();

    await _firestore.runTransaction((transaction) async {
      final roomSnapshot = await transaction.get(roomRef);
      final profileSnapshot = await transaction.get(profileRef);
      if (!roomSnapshot.exists || !profileSnapshot.exists) {
        throw StateError(
            'The chat or your account profile could not be found.');
      }

      final room = roomSnapshot.data() ?? {};
      final customerId = (room['customerId'] ?? '').toString();
      final ownerId = (room['ownerId'] ?? '').toString();
      final isCustomer = user.uid == customerId;
      final isOwner = user.uid == ownerId;
      if (!isCustomer && !isOwner) {
        throw StateError('You are not a participant in this chat.');
      }

      final recipientId = isCustomer ? ownerId : customerId;
      final senderName =
          (profileSnapshot.data()?['name'] ?? '').toString().trim();
      if (senderName.isEmpty) {
        throw StateError('Your account profile does not have a display name.');
      }

      final unreadCustomer = _toInt(room['unreadCountCustomer']);
      final unreadOwner = _toInt(room['unreadCountOwner']);
      transaction.set(messageRef, {
        'senderId': user.uid,
        'senderName': senderName,
        'recipientId': recipientId,
        'text': normalizedText,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(roomRef, {
        'lastMessage': normalizedText,
        'lastMessageId': messageRef.id,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'unreadCountCustomer': unreadCustomer + (isOwner ? 1 : 0),
        'unreadCountOwner': unreadOwner + (isCustomer ? 1 : 0),
      });
    });
  }

  Future<void> markChatRead(String chatId) async {
    final uid = currentUserId;
    if (uid == null) {
      throw StateError('Please log in to read this chat.');
    }

    final roomRef = _firestore.collection('chats').doc(chatId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(roomRef);
      if (!snapshot.exists) {
        throw StateError('The chat could not be found.');
      }

      final room = snapshot.data() ?? {};
      if (room['customerId'] == uid) {
        transaction.update(roomRef, {
          'unreadCountCustomer': 0,
          'lastReadAtCustomer': FieldValue.serverTimestamp(),
        });
      } else if (room['ownerId'] == uid) {
        transaction.update(roomRef, {
          'unreadCountOwner': 0,
          'lastReadAtOwner': FieldValue.serverTimestamp(),
        });
      } else {
        throw StateError('You are not a participant in this chat.');
      }
    });
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
