import 'package:flutter/material.dart';

import '../models/payment_model.dart';
import '../services/payment_service.dart';

class PaymentHistoryScreen extends StatelessWidget {
  PaymentHistoryScreen({super.key});

  final PaymentService _paymentService = PaymentService();

  static const Color primaryColor = Color(0xFF7541D8);

  // ==========================================
  // FORMAT DATE
  // ==========================================

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day-$month-$year';
  }

  // ==========================================
  // PAYMENT STATUS COLOR
  // ==========================================

  Color _statusColor(String status) {
    switch (status.toLowerCase().trim()) {
      case 'success':
      case 'paid':
        return Colors.green;

      case 'pending':
      case 'pending_verification':
        return Colors.orange;

      case 'failed':
      case 'rejected':
        return Colors.red;

      case 'refunded':
        return Colors.blue;

      default:
        return Colors.grey;
    }
  }

  // ==========================================
  // PAYMENT STATUS ICON
  // ==========================================

  IconData _statusIcon(String status) {
    switch (status.toLowerCase().trim()) {
      case 'success':
      case 'paid':
        return Icons.check_circle;

      case 'pending':
      case 'pending_verification':
        return Icons.hourglass_top_rounded;

      case 'failed':
      case 'rejected':
        return Icons.cancel;

      case 'refunded':
        return Icons.currency_exchange;

      default:
        return Icons.info_outline;
    }
  }

  String _displayStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'success':
      case 'paid':
      case 'verified':
        return 'VERIFIED';
      case 'pending_verification':
      case 'pending verification':
        return 'PENDING VERIFICATION';
      case 'failed':
      case 'rejected':
        return 'REJECTED';
      case 'unpaid':
        return 'UNPAID';
      default:
        return status.replaceAll('_', ' ').toUpperCase();
    }
  }

  // ==========================================
  // BUILD SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5FC),
      appBar: AppBar(
        title: const Text(
          'Payment History',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF35234A),
        elevation: 0,
      ),
      body: StreamBuilder<List<PaymentModel>>(
        stream: _paymentService.getCustomerPayments(),
        builder: (context, snapshot) {
          // Error
          if (snapshot.hasError) {
            return _errorWidget();
          }

          // Loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: primaryColor,
              ),
            );
          }

          final payments = snapshot.data ?? [];

          // Empty history
          if (payments.isEmpty) {
            return _emptyWidget();
          }

          // Payment list
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: payments.length,
            separatorBuilder: (context, index) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final payment = payments[index];

              return _paymentCard(context, payment);
            },
          );
        },
      ),
    );
  }

  // ==========================================
  // PAYMENT CARD
  // ==========================================

  Future<void> _viewOwnProof(
    BuildContext context,
    PaymentModel payment,
  ) async {
    try {
      final bytes = await _paymentService.downloadCustomerPaymentProof(payment);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Submitted Payment Proof',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Flexible(
                  child: InteractiveViewer(
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text(
                        'The submitted image could not be displayed.',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load payment proof: $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Widget _paymentCard(BuildContext context, PaymentModel payment) {
    final color = _statusColor(payment.paymentStatus);

    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: Colors.grey.shade200,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: primaryColor,
                    size: 26,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payment.paymentMethod,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF35234A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Payment ID: ${payment.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                // Status badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _statusIcon(payment.paymentStatus),
                        color: color,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _displayStatus(payment.paymentStatus),
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 28),

            // Booking details
            _detailRow(
              Icons.confirmation_number_outlined,
              'Booking ID',
              payment.bookingId,
            ),

            _detailRow(
              Icons.calendar_today_outlined,
              'Payment Date',
              _formatDate(payment.createdAt),
            ),

            _detailRow(
              Icons.account_balance_wallet_outlined,
              'Payment Method',
              payment.paymentMethod,
            ),

            if (payment.transactionReference != null)
              _detailRow(
                Icons.receipt_long_outlined,
                'Transaction Reference',
                payment.transactionReference!,
              ),

            if (payment.senderNumber?.isNotEmpty == true)
              _detailRow(
                Icons.phone_android_rounded,
                'Sender Number',
                payment.senderNumber!,
              ),

            if (payment.rejectionReason != null)
              _detailRow(
                Icons.info_outline_rounded,
                'Review note',
                payment.rejectionReason!,
              ),

            if (payment.proofStoragePath?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _viewOwnProof(context, payment),
                  icon: const Icon(Icons.image_search_rounded),
                  label: const Text('View submitted proof'),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Amount summary
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F5FC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _amountRow(
                    'Total Booking Amount',
                    payment.totalAmount,
                  ),
                  const SizedBox(height: 12),
                  _amountRow(
                    'Platform Commission (3%)',
                    payment.commissionAmount,
                    valueColor: Colors.green,
                  ),
                  const SizedBox(height: 12),
                  _amountRow(
                    'Hall Owner Share (97%)',
                    payment.ownerAmount,
                  ),
                  const Divider(height: 24),
                  _amountRow(
                    payment.paymentStatus.toLowerCase() == 'success'
                        ? 'Verified Amount'
                        : 'Submitted Amount',
                    payment.totalAmount,
                    isBold: true,
                    valueColor: primaryColor,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            if (payment.paymentStatus.toLowerCase() == 'success')
              const Text(
                'Payment verification was completed by the hall owner.',
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              )
            else if (payment.paymentStatus.toLowerCase() ==
                    'pending_verification' ||
                payment.paymentStatus.toLowerCase() == 'pending')
              const Text(
                'Your transfer is awaiting verification by the hall owner.',
                style: TextStyle(
                  color: Colors.orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              )
            else if (payment.paymentStatus.toLowerCase() == 'failed')
              const Text(
                'Your payment request was rejected. Check the reason and contact the hall owner before resubmitting.',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DETAIL ROW
  // ==========================================

  Widget _detailRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: Colors.grey.shade600,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // AMOUNT ROW
  // ==========================================

  Widget _amountRow(
    String title,
    double amount, {
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: const Color(0xFF51475B),
            ),
          ),
        ),
        Text(
          'Rs. ${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor ?? const Color(0xFF35234A),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // EMPTY HISTORY
  // ==========================================

  Widget _emptyWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 85,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 18),
            const Text(
              'No Payment History Found',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your payment records will appear here after you create a payment request.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ERROR WIDGET
  // ==========================================

  Widget _errorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 65,
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to Load Payment History',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your internet connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
