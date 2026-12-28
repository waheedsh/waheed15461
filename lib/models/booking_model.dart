import 'package:cloud_firestore/cloud_firestore.dart';

class BookingModel {
  final String id;
  final String bookingId;
  final String userId;
  final String ownerId;
  final String hallId;

  final String customerName;
  final String customerEmail;
  final String phone;

  final String hallName;
  final String hallPrice;

  final String eventType;
  final String eventTime;
  final int guests;
  final DateTime bookingDate;

  final String packageName;
  final int totalPrice;

  final String status;
  final String paymentStatus;
  final String? paymentId;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BookingModel({
    required this.id,
    required this.bookingId,
    required this.userId,
    required this.ownerId,
    required this.hallId,
    required this.customerName,
    required this.customerEmail,
    required this.phone,
    required this.hallName,
    required this.hallPrice,
    required this.eventType,
    this.eventTime = '',
    required this.guests,
    required this.bookingDate,
    required this.packageName,
    required this.totalPrice,
    required this.status,
    required this.paymentStatus,
    this.paymentId,
    this.createdAt,
    this.updatedAt,
  });

  factory BookingModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};

    // Read bookingDate, with eventDate as fallback.
    final dateData = data['bookingDate'] ?? data['eventDate'];

    DateTime eventDate = DateTime.now();

    if (dateData is Timestamp) {
      eventDate = dateData.toDate();
    } else if (dateData is DateTime) {
      eventDate = dateData;
    }

    DateTime? createdDate;
    final createdAtData = data['createdAt'];

    if (createdAtData is Timestamp) {
      createdDate = createdAtData.toDate();
    } else if (createdAtData is DateTime) {
      createdDate = createdAtData;
    }

    DateTime? updatedDate;
    final updatedAtData = data['updatedAt'];

    if (updatedAtData is Timestamp) {
      updatedDate = updatedAtData.toDate();
    } else if (updatedAtData is DateTime) {
      updatedDate = updatedAtData;
    }

    return BookingModel(
      id: document.id,
      bookingId: data['bookingId']?.toString() ?? document.id,
      userId: data['userId']?.toString() ?? '',
      ownerId: data['ownerId']?.toString() ?? '',
      hallId: data['hallId']?.toString() ?? '',
      customerName: data['customerName']?.toString() ?? '',
      customerEmail: data['customerEmail']?.toString() ?? '',
      phone: data['phone']?.toString() ?? '',
      hallName: data['hallName']?.toString() ?? 'Unknown Hall',
      hallPrice: data['hallPrice']?.toString() ?? '',
      eventType: data['eventType']?.toString() ?? 'Event',
      eventTime: data['eventTime']?.toString() ?? '',
      guests: _toInt(data['guests']),
      bookingDate: eventDate,
      packageName: data['packageName']?.toString() ?? 'Basic Package',
      totalPrice: _toInt(data['totalPrice']),
      status: data['status']?.toString() ?? 'Pending',
      paymentStatus: data['paymentStatus']?.toString() ?? 'Unpaid',
      paymentId: data['paymentId']?.toString(),
      createdAt: createdDate,
      updatedAt: updatedDate,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  Map<String, dynamic> toMap() {
    return {
      'bookingId': bookingId,
      'userId': userId,
      'ownerId': ownerId,
      'hallId': hallId,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'phone': phone,
      'hallName': hallName,
      'hallPrice': hallPrice,
      'eventType': eventType,
      if (eventTime.isNotEmpty) 'eventTime': eventTime,
      'guests': guests,
      'bookingDate': Timestamp.fromDate(bookingDate),
      'packageName': packageName,
      'totalPrice': totalPrice,
      'status': status,
      'paymentStatus': paymentStatus,
      if (paymentId != null) 'paymentId': paymentId,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
    };
  }
}
