import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentModel {
  final String id;
  final String bookingId;
  final String customerId;
  final String ownerId;
  final double totalAmount;
  final double commissionAmount;
  final double ownerAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String paymentMode;
  final String customerName;
  final String customerPhone;
  final String hallId;
  final String hallName;
  final DateTime? eventDate;
  final DateTime createdAt;
  final String? transactionReference;
  final String? senderNumber;
  final String? paymentNote;
  final String? proofStoragePath;
  final DateTime? submittedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? rejectionReason;

  const PaymentModel({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.ownerId,
    required this.totalAmount,
    required this.commissionAmount,
    required this.ownerAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.createdAt,
    this.paymentMode = '',
    this.customerName = '',
    this.customerPhone = '',
    this.hallId = '',
    this.hallName = '',
    this.eventDate,
    this.transactionReference,
    this.senderNumber,
    this.paymentNote,
    this.proofStoragePath,
    this.submittedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.rejectionReason,
  });

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.tryParse(value?.toString() ?? '');
  }

  factory PaymentModel.fromMap(
    Map<String, dynamic> map,
    String documentId,
  ) {
    final createdAtValue = map['createdAt'];
    final totalAmountPaise = map['totalAmountPaise'];
    final commissionAmountPaise = map['commissionAmountPaise'];
    final ownerSharePaise = map['ownerSharePaise'];
    return PaymentModel(
      id: documentId,
      bookingId: map['bookingId'] ?? '',
      customerId: map['customerId'] ?? '',
      ownerId: map['ownerId'] ?? '',
      totalAmount: totalAmountPaise is num
          ? totalAmountPaise.toInt() / 100
          : (map['totalAmount'] as num?)?.toDouble() ?? 0.0,
      commissionAmount: commissionAmountPaise is num
          ? commissionAmountPaise.toInt() / 100
          : (map['commissionAmount'] as num?)?.toDouble() ?? 0.0,
      ownerAmount: ownerSharePaise is num
          ? ownerSharePaise.toInt() / 100
          : (map['ownerAmount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: map['paymentMethod'] ?? '',
      paymentStatus: map['paymentStatus'] ?? 'pending',
      paymentMode: (map['paymentMode'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      customerPhone: (map['customerPhone'] ?? '').toString(),
      hallId: (map['hallId'] ?? '').toString(),
      hallName: (map['hallName'] ?? '').toString(),
      eventDate: _toDateTime(map['eventDate']),
      createdAt: _toDateTime(createdAtValue) ?? DateTime.now(),
      transactionReference: map['transactionReference']?.toString(),
      senderNumber: map['senderNumber']?.toString(),
      paymentNote: map['paymentNote']?.toString(),
      proofStoragePath: map['proofStoragePath']?.toString(),
      submittedAt: _toDateTime(map['submittedAt']),
      reviewedBy: map['reviewedBy']?.toString(),
      reviewedAt: _toDateTime(map['reviewedAt']),
      rejectionReason: map['rejectionReason']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bookingId': bookingId,
      'customerId': customerId,
      'ownerId': ownerId,
      'totalAmount': totalAmount,
      'commissionAmount': commissionAmount,
      'ownerAmount': ownerAmount,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
      if (paymentMode.isNotEmpty) 'paymentMode': paymentMode,
      if (customerName.isNotEmpty) 'customerName': customerName,
      if (customerPhone.isNotEmpty) 'customerPhone': customerPhone,
      if (hallId.isNotEmpty) 'hallId': hallId,
      if (hallName.isNotEmpty) 'hallName': hallName,
      if (eventDate != null) 'eventDate': Timestamp.fromDate(eventDate!),
      'createdAt': createdAt,
      if (transactionReference != null)
        'transactionReference': transactionReference,
      if (senderNumber != null) 'senderNumber': senderNumber,
      if (paymentNote != null) 'paymentNote': paymentNote,
      if (proofStoragePath != null) 'proofStoragePath': proofStoragePath,
      if (submittedAt != null) 'submittedAt': submittedAt,
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
      if (reviewedAt != null) 'reviewedAt': reviewedAt,
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
    };
  }
}
