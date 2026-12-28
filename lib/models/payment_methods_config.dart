class PaymentMethodDetails {
  const PaymentMethodDetails({
    required this.id,
    required this.name,
    this.enabled = false,
    this.accountHolder = '',
    this.accountNumber = '',
    this.bankName = '',
    this.branchName = '',
    this.instructions = '',
  });

  final String id;
  final String name;
  final bool enabled;
  final String accountHolder;
  final String accountNumber;
  final String bankName;
  final String branchName;
  final String instructions;

  factory PaymentMethodDetails.fromMap(
    String id,
    String name,
    Map<String, dynamic>? map,
  ) {
    final data = map ?? const <String, dynamic>{};
    return PaymentMethodDetails(
      id: id,
      name: name,
      enabled: data['enabled'] == true,
      accountHolder: (data['accountHolder'] ?? '').toString(),
      accountNumber: (data['accountNumber'] ?? '').toString(),
      bankName: (data['bankName'] ?? '').toString(),
      branchName: (data['branchName'] ?? '').toString(),
      instructions: (data['instructions'] ?? '').toString(),
    );
  }

  bool get isConfigured =>
      accountHolder.trim().isNotEmpty &&
      accountNumber.trim().isNotEmpty &&
      (id != 'bank_transfer' || bankName.trim().isNotEmpty);

  bool get isAvailable => enabled && isConfigured;

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'accountHolder': accountHolder.trim(),
        'accountNumber': accountNumber.trim(),
        'bankName': bankName.trim(),
        'branchName': branchName.trim(),
        'instructions': instructions.trim(),
      };
}

class PaymentMethodsConfig {
  const PaymentMethodsConfig({
    required this.easypaisa,
    required this.jazzcash,
    required this.bankTransfer,
  });

  final PaymentMethodDetails easypaisa;
  final PaymentMethodDetails jazzcash;
  final PaymentMethodDetails bankTransfer;

  static const defaults = PaymentMethodsConfig(
    easypaisa: PaymentMethodDetails(
      id: 'easypaisa',
      name: 'Easypaisa',
    ),
    jazzcash: PaymentMethodDetails(
      id: 'jazzcash',
      name: 'JazzCash',
    ),
    bankTransfer: PaymentMethodDetails(
      id: 'bank_transfer',
      name: 'Bank Transfer',
    ),
  );

  factory PaymentMethodsConfig.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    return PaymentMethodsConfig(
      easypaisa: PaymentMethodDetails.fromMap(
        'easypaisa',
        'Easypaisa',
        data['easypaisa'] is Map<String, dynamic>
            ? data['easypaisa'] as Map<String, dynamic>
            : null,
      ),
      jazzcash: PaymentMethodDetails.fromMap(
        'jazzcash',
        'JazzCash',
        data['jazzcash'] is Map<String, dynamic>
            ? data['jazzcash'] as Map<String, dynamic>
            : null,
      ),
      bankTransfer: PaymentMethodDetails.fromMap(
        'bank_transfer',
        'Bank Transfer',
        data['bank_transfer'] is Map<String, dynamic>
            ? data['bank_transfer'] as Map<String, dynamic>
            : null,
      ),
    );
  }

  List<PaymentMethodDetails> get methods => [easypaisa, jazzcash, bankTransfer];

  PaymentMethodDetails? methodById(String id) {
    for (final method in methods) {
      if (method.id == id) return method;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
        'easypaisa': easypaisa.toMap(),
        'jazzcash': jazzcash.toMap(),
        'bank_transfer': bankTransfer.toMap(),
      };
}
