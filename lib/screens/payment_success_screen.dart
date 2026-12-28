
import 'package:flutter/material.dart';

class PaymentSuccessScreen extends StatelessWidget {
  final String paymentId;
  final String paymentStatus;
  final double totalAmount;
  final String paymentMethod;

  const PaymentSuccessScreen({
    super.key,
    required this.paymentId,
    required this.paymentStatus,
    required this.totalAmount,
    required this.paymentMethod,
  });

  @override
  Widget build(BuildContext context) {
    final status = paymentStatus.toLowerCase();

    final bool isSuccess = status == 'success' || status == 'paid';
    final bool isPending = status == 'pending';

    final Color statusColor = isSuccess
        ? Colors.green
        : isPending
            ? Colors.orange
            : Colors.red;

    final IconData statusIcon = isSuccess
        ? Icons.check_circle
        : isPending
            ? Icons.hourglass_top
            : Icons.cancel;

    final String statusTitle = isSuccess
        ? 'Payment Successful'
        : isPending
            ? 'Payment Pending'
            : 'Payment Failed';

    final String statusMessage = isSuccess
        ? 'Your payment has been verified successfully.'
        : isPending
            ? 'Your payment request has been created. '
                'Please wait for payment verification.'
            : 'Your payment could not be completed. '
                'Please try again later.';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Result'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  statusIcon,
                  color: statusColor,
                  size: 90,
                ),

                const SizedBox(height: 20),

                Text(
                  statusTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 30),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.shade300,
                    ),
                  ),
                  child: Column(
                    children: [
                      _detailRow(
                        'Payment ID',
                        paymentId,
                      ),
                      const Divider(height: 24),
                      _detailRow(
                        'Payment Method',
                        paymentMethod,
                      ),
                      const Divider(height: 24),
                      _detailRow(
                        'Amount',
                        'Rs. ${totalAmount.toStringAsFixed(2)}',
                      ),
                      const Divider(height: 24),
                      _detailRow(
                        'Status',
                        paymentStatus.toUpperCase(),
                        valueColor: statusColor,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).popUntil(
                        (route) => route.isFirst,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B4513),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Back to Home',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(
    String title,
    String value, {
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.grey,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
