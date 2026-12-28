import 'package:cloud_firestore/cloud_firestore.dart';

class AvailabilityModel {
  final String id;
  final String hallId;
  final String ownerId;
  final DateTime date;
  final String status;
  final String? bookingId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AvailabilityModel({
    required this.id,
    required this.hallId,
    required this.ownerId,
    required this.date,
    required this.status,
    this.bookingId,
    this.createdAt,
    this.updatedAt,
  });

  factory AvailabilityModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};

    DateTime date = DateTime.now();

    final dateData = data['date'];

    if (dateData is Timestamp) {
      date = dateData.toDate();
    } else if (dateData is DateTime) {
      date = dateData;
    }

    DateTime? createdAt;
    final createdData = data['createdAt'];

    if (createdData is Timestamp) {
      createdAt = createdData.toDate();
    }

    DateTime? updatedAt;
    final updatedData = data['updatedAt'];

    if (updatedData is Timestamp) {
      updatedAt = updatedData.toDate();
    }

    return AvailabilityModel(
      id: document.id,
      hallId: data['hallId']?.toString() ?? '',
      ownerId: data['ownerId']?.toString() ?? '',
      date: date,
      status: data['status']?.toString() ?? 'Available',
      bookingId: data['bookingId']?.toString(),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'hallId': hallId,
      'ownerId': ownerId,
      'date': Timestamp.fromDate(date),
      'status': status,
      if (bookingId != null) 'bookingId': bookingId,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
    };
  }
}
