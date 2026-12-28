import 'package:cloud_firestore/cloud_firestore.dart';

class ReviewModel {
  final String id;
  final String userId;
  final String userName;
  final String hallId;
  final String bookingId;
  final double rating;
  final String review;
  final DateTime? createdAt;

  ReviewModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.hallId,
    required this.bookingId,
    required this.rating,
    required this.review,
    this.createdAt,
  });

  factory ReviewModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};
    final userName =
        (data['userName'] ?? data['customerName'] ?? '').toString().trim();

    return ReviewModel(
      id: document.id,
      userId: (data['userId'] ?? '').toString(),
      userName: userName.isEmpty ? 'Anonymous' : userName,
      hallId: (data['hallId'] ?? '').toString(),
      bookingId: (data['bookingId'] ?? '').toString(),
      rating: _toDouble(data['rating']),
      review: (data['review'] ?? data['comment'] ?? '').toString(),
      createdAt: _dateFromValue(data['createdAt'] ?? data['date']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'hallId': hallId,
      'bookingId': bookingId,
      'rating': rating,
      'review': review,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
    };
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static DateTime? _dateFromValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }
}
