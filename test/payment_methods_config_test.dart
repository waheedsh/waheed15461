import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/models/payment_methods_config.dart';

void main() {
  test('missing Firestore configuration keeps every method unavailable', () {
    final config = PaymentMethodsConfig.fromMap(null);

    expect(config.methods, hasLength(3));
    expect(config.methods.every((method) => !method.isAvailable), isTrue);
  });

  test('payment methods require admin enablement and complete account details',
      () {
    final config = PaymentMethodsConfig.fromMap({
      'easypaisa': {
        'enabled': true,
        'accountHolder': 'Venue Services',
        'accountNumber': '03001234567',
      },
      'jazzcash': {
        'enabled': false,
        'accountHolder': 'Venue Services',
        'accountNumber': '03111234567',
      },
      'bank_transfer': {
        'enabled': true,
        'accountHolder': 'Venue Services',
        'accountNumber': 'PK00TEST123',
        'bankName': 'Example Bank',
      },
    });

    expect(config.easypaisa.isAvailable, isTrue);
    expect(config.jazzcash.isAvailable, isFalse);
    expect(config.bankTransfer.isAvailable, isTrue);
  });

  test('bank transfer cannot be available without a bank name', () {
    final method = PaymentMethodDetails(
      id: 'bank_transfer',
      name: 'Bank Transfer',
      enabled: true,
      accountHolder: 'Venue Services',
      accountNumber: 'PK00TEST123',
    );

    expect(method.isConfigured, isFalse);
    expect(method.isAvailable, isFalse);
  });

  test('payment instructions are loaded from Firestore configuration', () {
    final config = PaymentMethodsConfig.fromMap({
      'easypaisa': {
        'enabled': true,
        'accountHolder': 'Venue Services',
        'accountNumber': '03001234567',
        'instructions': 'Include the booking ID in your payment note.',
      },
    });

    expect(
      config.easypaisa.instructions,
      'Include the booking ID in your payment note.',
    );
  });
}
