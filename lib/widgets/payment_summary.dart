
import 'package:flutter/material.dart';

import '../services/commission_service.dart';

class PaymentSummary extends StatelessWidget {
  final double totalAmount;

  const PaymentSummary({
    super.key,
    required this.totalAmount,
  });

  String formatAmount(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final split = CommissionService.calculateSplit(totalAmount);

    final commission = split['commissionAmount']!;
    final ownerAmount = split['ownerAmount']!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Payment Summary',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 18),

          _buildRow(
            'Total Booking Amount',
            formatAmount(totalAmount),
          ),

          const SizedBox(height: 12),

          _buildRow(
            'Platform Commission (3%)',
            formatAmount(commission),
            valueColor: Colors.green,
          ),

          const SizedBox(height: 12),

          _buildRow(
            'Hall Owner Share (97%)',
            formatAmount(ownerAmount),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(),
          ),

          _buildRow(
            'Total Payable',
            formatAmount(totalAmount),
            isBold: true,
          ),

          const SizedBox(height: 10),

          Text(
            'The platform commission and owner share are '
            'calculated from the booking amount.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(
    String title,
    String value, {
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
