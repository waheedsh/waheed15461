import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRoomModel {
  const ChatRoomModel({
    required this.id,
    required this.bookingId,
    required this.hallId,
    required this.hallName,
    required this.customerId,
    required this.customerName,
    required this.ownerId,
    required this.lastMessage,
    required this.unreadCountCustomer,
    required this.unreadCountOwner,
    this.lastMessageAt,
    this.lastReadAtCustomer,
    this.lastReadAtOwner,
  });

  final String id;
  final String bookingId;
  final String hallId;
  final String hallName;
  final String customerId;
  final String customerName;
  final String ownerId;
  final String lastMessage;
  final int unreadCountCustomer;
  final int unreadCountOwner;
  final DateTime? lastMessageAt;
  final DateTime? lastReadAtCustomer;
  final DateTime? lastReadAtOwner;

  factory ChatRoomModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};
    return ChatRoomModel(
      id: document.id,
      bookingId: (data['bookingId'] ?? document.id).toString(),
      hallId: (data['hallId'] ?? '').toString(),
      hallName: (data['hallName'] ?? 'Wedding Hall').toString(),
      customerId: (data['customerId'] ?? '').toString(),
      customerName: (data['customerName'] ?? 'Customer').toString(),
      ownerId: (data['ownerId'] ?? '').toString(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      unreadCountCustomer: _toInt(data['unreadCountCustomer']),
      unreadCountOwner: _toInt(data['unreadCountOwner']),
      lastMessageAt: _toDateTime(data['lastMessageAt']),
      lastReadAtCustomer: _toDateTime(data['lastReadAtCustomer']),
      lastReadAtOwner: _toDateTime(data['lastReadAtOwner']),
    );
  }

  int unreadCountFor(String uid) {
    if (uid == customerId) return unreadCountCustomer;
    if (uid == ownerId) return unreadCountOwner;
    return 0;
  }

  DateTime? lastReadAtFor(String uid) {
    if (uid == customerId) return lastReadAtCustomer;
    if (uid == ownerId) return lastReadAtOwner;
    return null;
  }

  DateTime? lastReadAtForOther(String uid) {
    if (uid == customerId) return lastReadAtOwner;
    if (uid == ownerId) return lastReadAtCustomer;
    return null;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
