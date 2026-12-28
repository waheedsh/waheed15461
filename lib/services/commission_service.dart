class CommissionService {
  // Platform commission percentage
  static const double commissionRate = 0.03;

  // Hall Owner percentage
  static const double ownerRate = 0.97;

  static const int commissionRatePercent = 3;

  static Map<String, int> calculateSplitPaise(num bookingAmount) {
    final totalAmountPaise = _toPaise(bookingAmount);
    final commissionAmountPaise =
        (totalAmountPaise * commissionRatePercent + 50) ~/ 100;
    return {
      'totalAmountPaise': totalAmountPaise,
      'commissionAmountPaise': commissionAmountPaise,
      'ownerSharePaise': totalAmountPaise - commissionAmountPaise,
    };
  }

  static int calculateCommissionPaise(num bookingAmount) {
    return calculateSplitPaise(bookingAmount)['commissionAmountPaise']!;
  }

  static int calculateOwnerSharePaise(num bookingAmount) {
    return calculateSplitPaise(bookingAmount)['ownerSharePaise']!;
  }

  static int _toPaise(num bookingAmount) {
    final paise = (bookingAmount * 100).round();
    if (paise <= 0) {
      throw ArgumentError('Booking amount must be greater than zero.');
    }
    return paise;
  }

  /// Calculate platform commission
  static double calculateCommission(double bookingAmount) {
    if (bookingAmount <= 0) {
      throw ArgumentError('Booking amount must be greater than zero.');
    }

    return calculateCommissionPaise(bookingAmount) / 100;
  }

  /// Calculate Hall Owner share
  static double calculateOwnerAmount(double bookingAmount) {
    if (bookingAmount <= 0) {
      throw ArgumentError('Booking amount must be greater than zero.');
    }

    return calculateOwnerSharePaise(bookingAmount) / 100;
  }

  /// Calculate both amounts together
  static Map<String, double> calculateSplit(double bookingAmount) {
    final splitPaise = calculateSplitPaise(bookingAmount);

    return {
      'totalAmount': splitPaise['totalAmountPaise']! / 100,
      'commissionAmount': splitPaise['commissionAmountPaise']! / 100,
      'ownerAmount': splitPaise['ownerSharePaise']! / 100,
    };
  }
}
