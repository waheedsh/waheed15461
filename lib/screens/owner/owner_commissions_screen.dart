import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/payment_methods_config.dart';
import '../../services/payment_service.dart';
import 'commission_payment_screen.dart';

class OwnerCommissionsScreen extends StatefulWidget {
  const OwnerCommissionsScreen({super.key});

  @override
  State<OwnerCommissionsScreen> createState() => _OwnerCommissionsScreenState();
}

class _OwnerCommissionsScreenState extends State<OwnerCommissionsScreen> {
  static const darkPurple = Color(0xFF2D084B);
  static const royalPurple = Color(0xFF542080);
  static const gold = Color(0xFFE7C46A);

  final _paymentService = PaymentService();

  String _money(num value) =>
      'Rs. ${value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 2)}';

  int _amountDuePaise(Map<String, dynamic> data) {
    if (data['status'] == 'received' ||
        data['commissionStatus'] == 'received') {
      return 0;
    }
    final total = (data['commissionAmountPaise'] as num? ?? 0).toInt();
    final received = (data['receivedAmountPaise'] as num? ?? 0).toInt();
    return (total - received).clamp(0, total).toInt();
  }

  num _totalBookingAmount(Map<String, dynamic> data) =>
      data['totalBookingAmountPaise'] is num
          ? (data['totalBookingAmountPaise'] as num) / 100
          : (data['totalBookingAmount'] ?? data['bookingAmount'] ?? 0) as num;

  int _ownerSharePaise(Map<String, dynamic> data) {
    final storedPaise = data['ownerSharePaise'] as num?;
    if (storedPaise != null) return storedPaise.toInt();
    return ((data['ownerShare'] as num? ?? 0) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final ownerId = FirebaseAuth.instance.currentUser?.uid;
    if (ownerId == null) {
      return const Center(child: Text('Please log in again.'));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        title: const Text('Platform Commission'),
        backgroundColor: darkPurple,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('commissions')
            .where('ownerId', isEqualTo: ownerId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
                child: Text('Unable to load commissions: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          final due = docs.fold<double>(
            0,
            (running, doc) => running + _amountDuePaise(doc.data()) / 100,
          );
          final paid = docs.fold<double>(
            0,
            (running, doc) {
              final data = doc.data();
              final received = data['receivedAmountPaise'] as num?;
              if (received != null) return running + received.toInt() / 100;
              if (data['status'] == 'received') {
                final amount = data['commissionAmountPaise'] as num? ??
                    ((data['commissionAmount'] as num? ?? 0) * 100);
                return running + amount.toInt() / 100;
              }
              return running;
            },
          );
          final bookingTotal = docs.fold<double>(
              0,
              (running, d) =>
                  running + _totalBookingAmount(d.data()).toDouble());
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('settlements')
                .where('ownerId', isEqualTo: ownerId)
                .snapshots(),
            builder: (context, settlementSnapshot) {
              if (settlementSnapshot.hasError) {
                return Center(
                  child: Text(
                    'Unable to load settlement status: ${settlementSnapshot.error}',
                  ),
                );
              }
              final pendingCommissionIds = settlementSnapshot.data?.docs
                      .where((settlement) =>
                          settlement.data()['status'] == 'pending_verification')
                      .map((settlement) =>
                          settlement.data()['commissionId']?.toString() ?? '')
                      .toSet() ??
                  <String>{};
              final rejectionReasons = <String, String>{};
              for (final settlement in settlementSnapshot.data?.docs ?? []) {
                final data = settlement.data();
                final commissionId = data['commissionId']?.toString() ?? '';
                final reason = data['rejectionReason']?.toString() ?? '';
                if (data['status'] == 'rejected' &&
                    commissionId.isNotEmpty &&
                    reason.isNotEmpty) {
                  rejectionReasons[commissionId] = reason;
                }
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _receivingAccountCard(),
                  const SizedBox(height: 14),
                  const Text(
                    'Your platform commission is 3% of the eligible booking amount. Please transfer the commission separately to the platform owner.',
                    style: TextStyle(color: royalPurple, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _summaryCard('Total Commission Due', _money(due),
                          Icons.request_quote_outlined),
                      _summaryCard('Total Commission Paid', _money(paid),
                          Icons.verified_rounded),
                      _summaryCard('Total Booking Amount', _money(bookingTotal),
                          Icons.payments_outlined),
                      _summaryCard(
                          'Commission Rate', '3%', Icons.percent_rounded),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (docs.isEmpty)
                    const Card(
                        child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                                child: Text('No commission records yet.'))))
                  else
                    ...docs.map((doc) => _commissionCard(
                          doc,
                          pendingCommissionIds.contains(doc.id),
                          rejectionReasons[doc.id],
                        )),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _receivingAccountCard() {
    return StreamBuilder<PaymentMethodsConfig>(
      stream: _paymentService.paymentMethodsConfigStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('Receiving account is temporarily unavailable.'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: LinearProgressIndicator(),
            ),
          );
        }
        final methods =
            snapshot.data!.methods.where((method) => method.isAvailable);
        return Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Admin Commission Payment Accounts',
                  style: TextStyle(
                    color: darkPurple,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                if (methods.isEmpty)
                  const Text(
                    'No Admin receiving account is configured yet. Contact the administrator.',
                  )
                else
                  ...methods.map(
                    (method) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${method.name}: ${method.accountNumber}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text('Account holder: ${method.accountHolder}'),
                          if (method.bankName.isNotEmpty)
                            Text('Bank: ${method.bankName}'),
                          if (method.instructions.isNotEmpty)
                            Text('Instructions: ${method.instructions}'),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: method.accountNumber),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Account number copied.'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copy Account Number'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return SizedBox(
      width: 230,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(
                backgroundColor: gold.withValues(alpha: .25),
                child: Icon(icon, color: royalPurple)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title, style: const TextStyle(fontSize: 12)),
                  Text(value,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          color: darkPurple)),
                ])),
          ]),
        ),
      ),
    );
  }

  Widget _commissionCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool hasPendingSubmission,
    String? rejectionReason,
  ) {
    final data = doc.data();
    final status =
        (data['commissionStatus'] ?? data['status'] ?? 'pending').toString();
    final commissionPaise =
        (data['commissionAmountPaise'] as num? ?? 0).toInt();
    final receivedPaise = (data['receivedAmountPaise'] as num? ?? 0).toInt();
    final amountDuePaise = _amountDuePaise(data);
    final totalBookingAmount = _totalBookingAmount(data);
    final ownerShare = _ownerSharePaise(data) / 100;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            data['hallName']?.toString().isNotEmpty == true
                ? data['hallName'].toString()
                : 'Wedding Hall',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text('Booking ID: ${data['bookingId'] ?? doc.id}'),
          Text('Customer: ${data['customerName'] ?? 'Customer'}'),
          Text('Total booking amount: ${_money(totalBookingAmount)}'),
          Text('Owner share (97%): ${_money(ownerShare)}'),
          Text('Platform commission (3%): ${_money(commissionPaise / 100)}'),
          Text(
              'Customer payment status: ${data['customerPaymentStatus'] ?? 'Paid'}'),
          const SizedBox(height: 8),
          Chip(
            avatar: Icon(
              status == 'received' ? Icons.verified_rounded : Icons.schedule,
              size: 18,
              color: status == 'received' ? Colors.green : Colors.orange,
            ),
            label: Text(
              status == 'received'
                  ? 'Paid / Received'
                  : hasPendingSubmission
                      ? 'Pending Verification'
                      : receivedPaise > 0
                          ? 'Partially Received'
                          : 'Commission Due',
            ),
          ),
          if (rejectionReason != null)
            Text('Previous submission rejected: $rejectionReason'),
          const SizedBox(height: 8),
          if (amountDuePaise > 0 && !hasPendingSubmission)
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => CommissionPaymentScreen(
                      commissionId: doc.id,
                      commission: data,
                      amountDuePaise: amountDuePaise,
                    ),
                  ),
                );
                if (result == true && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Commission submitted for verification.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Pay Commission to Admin'),
              style: ElevatedButton.styleFrom(
                backgroundColor: royalPurple,
                foregroundColor: Colors.white,
              ),
            ),
        ]),
      ),
    );
  }
}
