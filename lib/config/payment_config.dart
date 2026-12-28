class PaymentConfig {
  PaymentConfig._();

  static const String bankName = String.fromEnvironment('PAYMENT_BANK_NAME');
  static const String accountTitle =
      String.fromEnvironment('PAYMENT_ACCOUNT_TITLE');
  static const String accountNumber = String.fromEnvironment(
    'PAYMENT_ACCOUNT_NUMBER',
  );

  static bool get bankTransferConfigured =>
      bankName.trim().isNotEmpty &&
      accountTitle.trim().isNotEmpty &&
      accountNumber.trim().isNotEmpty;
}
