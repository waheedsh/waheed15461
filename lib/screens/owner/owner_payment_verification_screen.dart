import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/payment_model.dart';
import '../../services/payment_service.dart';

class OwnerPaymentVerificationScreen extends StatefulWidget {
  const OwnerPaymentVerificationScreen({super.key});

  @override
  State<OwnerPaymentVerificationScreen> createState() =>
      _OwnerPaymentVerificationScreenState();
}

class _OwnerPaymentVerificationScreenState
    extends State<OwnerPaymentVerificationScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);

  final PaymentService _paymentService = PaymentService();
  final Set<String> _workingIds = <String>{};

  String _money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        )}';
  }

  String _date(DateTime? date) {
    if (date == null) return 'Not provided';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _message(String value, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
        backgroundColor: error ? const Color(0xFFB63A4A) : _deepPurple,
      ),
    );
  }

  Future<void> _confirm(PaymentModel payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Payment?'),
        content: Text(
          'Confirm that ${_money(payment.totalAmount)} was received for booking ${payment.bookingId}. This marks the booking payment as Paid.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF258454),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Payment'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runReview(
      payment.id,
      () => _paymentService.confirmOwnerPayment(payment.id),
      successMessage: 'Payment confirmed.',
    );
  }

  Future<void> _reject(PaymentModel payment) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Payment'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason for rejection',
            hintText: 'Explain what needs to be corrected',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(dialogContext, value);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB63A4A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Reject Payment'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    await _runReview(
      payment.id,
      () => _paymentService.rejectOwnerPayment(
        paymentId: payment.id,
        reason: reason,
      ),
      successMessage: 'Payment request rejected.',
    );
  }

  Future<void> _runReview(
    String paymentId,
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    if (_workingIds.contains(paymentId)) return;
    setState(() => _workingIds.add(paymentId));
    try {
      await action();
      if (mounted) _message(successMessage);
    } catch (error) {
      if (mounted) _message('Could not update payment: $error', error: true);
    } finally {
      if (mounted) setState(() => _workingIds.remove(paymentId));
    }
  }

  Future<void> _openProof(PaymentModel payment) async {
    try {
      final url = await _paymentService.getOwnerPaymentProofUrl(payment);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        _message('Could not open the payment proof.', error: true);
      }
    } catch (error) {
      if (mounted) {
        _message('Could not load payment proof: $error', error: true);
      }
    }
  }

  Widget _detail(String title, String value, {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Color(0xFF777080),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value.isEmpty ? 'Not provided' : value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: _deepPurple,
                fontSize: strong ? 14 : 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _requestCard(PaymentModel payment) {
    final working = _workingIds.contains(payment.id);
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _purple.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  payment.customerName.isEmpty
                      ? 'Customer'
                      : payment.customerName,
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3D0),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Verification Pending',
                  style: TextStyle(
                    color: _deepPurple,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _detail('Customer phone', payment.customerPhone),
          _detail('Booking ID', payment.bookingId),
          _detail('Hall', payment.hallName),
          _detail('Event date', _date(payment.eventDate)),
          _detail('Payment method', payment.paymentMethod),
          _detail('Amount', _money(payment.totalAmount), strong: true),
          _detail('Sender number', payment.senderNumber ?? ''),
          _detail('Transaction reference', payment.transactionReference ?? ''),
          _detail('Payment note', payment.paymentNote ?? ''),
          if (payment.proofStoragePath?.isNotEmpty == true) ...[
            const SizedBox(height: 7),
            OutlinedButton.icon(
              onPressed: working ? null : () => _openProof(payment),
              icon: const Icon(Icons.image_search_rounded),
              label: const Text('View payment proof'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _purple,
                side: const BorderSide(color: _purple),
              ),
            ),
          ],
          _detail(
            'Submitted',
            _date(payment.submittedAt ?? payment.createdAt),
          ),
          const Divider(height: 22),
          Text(
            'Settlement breakdown: ${_money(payment.commissionAmount)} platform commission (3%) and ${_money(payment.ownerAmount)} owner share (97%). This is not an automatic transfer.',
            style: const TextStyle(
              color: Color(0xFF716B78),
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: working ? null : () => _confirm(payment),
                icon: working
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: const Text('Confirm Payment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF258454),
                  foregroundColor: Colors.white,
                ),
              ),
              OutlinedButton.icon(
                onPressed: working ? null : () => _reject(payment),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Reject'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB63A4A),
                  side: const BorderSide(color: Color(0xFFB63A4A)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_user_outlined, size: 48, color: _purple),
            const SizedBox(height: 12),
            const Text(
              'No payment requests to verify',
              style: TextStyle(
                color: _deepPurple,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'New customer requests will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF777080)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        title: const Text(
          'Payment Verification',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: StreamBuilder<List<PaymentModel>>(
        stream: _paymentService.getOwnerPaymentRequests(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load payment requests: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFB63A4A)),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _purple),
            );
          }

          final requests = snapshot.data!
              .where((payment) =>
                  payment.paymentStatus.toLowerCase() == 'pending_verification')
              .toList();
          if (requests.isEmpty) return _emptyState();

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView.separated(
                padding: const EdgeInsets.all(18),
                itemCount: requests.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, index) => _requestCard(requests[index]),
              ),
            ),
          );
        },
      ),
    );
  }
}
