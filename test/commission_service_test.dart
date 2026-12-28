import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/services/commission_service.dart';

void main() {
  test('splits Rs. 51,000 into an exact 3% commission and 97% share', () {
    final split = CommissionService.calculateSplit(51000);

    expect(split['totalAmount'], 51000);
    expect(split['commissionAmount'], 1530);
    expect(split['ownerAmount'], 49470);
  });

  test('exposes the financial split in canonical integer paise', () {
    expect(CommissionService.calculateSplitPaise(51000), {
      'totalAmountPaise': 5100000,
      'commissionAmountPaise': 153000,
      'ownerSharePaise': 4947000,
    });
  });

  test('rounds commission to the nearest paisa and preserves the total', () {
    final split = CommissionService.calculateSplit(10.17);

    expect(split['commissionAmount'], 0.31);
    expect(split['ownerAmount'], 9.86);
    expect(
      split['commissionAmount']! + split['ownerAmount']!,
      split['totalAmount'],
    );
  });
}
