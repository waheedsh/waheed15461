import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/models/booking_model.dart';

void main() {
  test('booking serializes the preferred event time when present', () {
    final booking = BookingModel(
      id: 'booking-1',
      bookingId: 'booking-1',
      userId: 'customer-1',
      ownerId: 'owner-1',
      hallId: 'hall-1',
      customerName: 'Customer',
      customerEmail: 'customer@example.test',
      phone: '03000000000',
      hallName: 'Wedding Hall',
      hallPrice: '',
      eventType: 'Walima Ceremony',
      eventTime: '6:30 PM',
      guests: 250,
      bookingDate: DateTime(2026, 12, 31),
      packageName: 'Request a quote',
      totalPrice: 0,
      status: 'Pending',
      paymentStatus: 'Unpaid',
    );

    expect(booking.toMap(), containsPair('eventTime', '6:30 PM'));
  });

  test('legacy booking serialization omits an unspecified event time', () {
    final booking = BookingModel(
      id: 'booking-legacy',
      bookingId: 'booking-legacy',
      userId: 'customer-1',
      ownerId: 'owner-1',
      hallId: 'hall-1',
      customerName: 'Customer',
      customerEmail: 'customer@example.test',
      phone: '03000000000',
      hallName: 'Wedding Hall',
      hallPrice: '100000',
      eventType: 'Wedding',
      guests: 100,
      bookingDate: DateTime(2026, 12, 31),
      packageName: 'Basic Package',
      totalPrice: 100000,
      status: 'Pending',
      paymentStatus: 'Unpaid',
    );

    expect(booking.toMap(), isNot(contains('eventTime')));
  });
}
