import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/models/payment_model.dart';

void main() {
  test('customer manual payment omits an absent proof path', () {
    final payment = PaymentModel(
      id: 'payment-optional-proof',
      bookingId: 'booking-1',
      customerId: 'customer-1',
      ownerId: 'owner-1',
      totalAmount: 100000,
      commissionAmount: 3000,
      ownerAmount: 97000,
      paymentMethod: 'Easypaisa',
      paymentStatus: 'pending_verification',
      paymentMode: 'manual_easypaisa',
      createdAt: DateTime(2026, 8, 12),
      submittedAt: DateTime(2026, 8, 12),
    );

    expect(payment.toMap(), containsPair('paymentMode', 'manual_easypaisa'));
    expect(payment.toMap(), isNot(contains('proofStoragePath')));
  });

  test('customer manual payment includes the supplied proof path', () {
    final payment = PaymentModel(
      id: 'payment-with-proof',
      bookingId: 'booking-1',
      customerId: 'customer-1',
      ownerId: 'owner-1',
      totalAmount: 100000,
      commissionAmount: 3000,
      ownerAmount: 97000,
      paymentMethod: 'JazzCash',
      paymentStatus: 'pending_verification',
      paymentMode: 'manual_jazzcash',
      proofStoragePath: 'payment_proofs/customer-1/payment-with-proof/proof',
      createdAt: DateTime(2026, 8, 12),
      submittedAt: DateTime(2026, 8, 12),
    );

    expect(
      payment.toMap(),
      containsPair(
        'proofStoragePath',
        'payment_proofs/customer-1/payment-with-proof/proof',
      ),
    );
  });

  test('owner payment request fields round-trip without a proof image', () {
    final createdAt = DateTime(2026, 8, 12, 14, 30);
    final eventDate = DateTime(2026, 10, 4);
    final payment = PaymentModel(
      id: 'payment-1',
      bookingId: 'booking-1',
      customerId: 'customer-1',
      ownerId: 'owner-1',
      totalAmount: 100000,
      commissionAmount: 3000,
      ownerAmount: 97000,
      paymentMethod: 'Easypaisa',
      paymentStatus: 'pending_verification',
      paymentMode: 'owner_manual_easypaisa',
      customerName: 'Customer',
      customerPhone: '+923001234567',
      hallId: 'hall-1',
      hallName: 'Wedding Hall',
      eventDate: eventDate,
      senderNumber: '03001234567',
      transactionReference: 'TXN-123',
      paymentNote: 'Transfer sent',
      createdAt: createdAt,
      submittedAt: createdAt,
    );

    final restored = PaymentModel.fromMap(payment.toMap(), payment.id);

    expect(restored.paymentMode, 'owner_manual_easypaisa');
    expect(restored.paymentStatus, 'pending_verification');
    expect(restored.hallId, 'hall-1');
    expect(restored.customerPhone, '+923001234567');
    expect(restored.senderNumber, '03001234567');
    expect(restored.transactionReference, 'TXN-123');
    expect(restored.paymentNote, 'Transfer sent');
    expect(restored.eventDate, eventDate);
    expect(restored.proofStoragePath, isNull);
  });

  test('paise fields override customer-supplied split aliases', () {
    final payment = PaymentModel.fromMap(
      {
        'bookingId': 'booking-1',
        'customerId': 'customer-1',
        'ownerId': 'owner-1',
        'totalAmount': 51000,
        'commissionAmount': 0,
        'ownerAmount': 51000,
        'totalAmountPaise': 5100000,
        'commissionAmountPaise': 153000,
        'ownerSharePaise': 4947000,
        'paymentMethod': 'Easypaisa',
        'paymentStatus': 'success',
        'paymentMode': 'owner_manual_easypaisa',
        'createdAt': DateTime(2026, 8, 12),
      },
      'payment-1',
    );

    expect(payment.totalAmount, 51000);
    expect(payment.commissionAmount, 1530);
    expect(payment.ownerAmount, 49470);
  });
}
