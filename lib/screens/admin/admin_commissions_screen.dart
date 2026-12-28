import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/commission_management_service.dart';

class AdminCommissionsScreen extends StatefulWidget {
  const AdminCommissionsScreen({super.key});

  @override
  State<AdminCommissionsScreen> createState() => _AdminCommissionsScreenState();
}

class _AdminCommissionsScreenState extends State<AdminCommissionsScreen> {
  static const darkPurple = Color(0xFF2D084B);
  static const royalPurple = Color(0xFF542080);
  static const gold = Color(0xFFE7C46A);
  static const background = Color(0xFFF8F6FA);

  final _service = CommissionManagementService();
  String _filter = 'all';

  String _money(num value) =>
      'Rs. ${value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 2)}';

  int _commissionPaise(Map<String, dynamic> data) {
    final storedPaise = data['commissionAmountPaise'] as num?;
    if (storedPaise != null) return storedPaise.toInt();
    return ((data['commissionAmount'] as num? ?? 0) * 100).round();
  }

  int _receivedPaise(Map<String, dynamic> data) {
    final received = data['receivedAmountPaise'] as num?;
    if (received != null) return received.toInt();
    return data['status'] == 'received' ? _commissionPaise(data) : 0;
  }

  int _bookingAmountPaise(Map<String, dynamic> data) {
    final storedPaise = data['totalBookingAmountPaise'] as num?;
    if (storedPaise != null) return storedPaise.toInt();
    return (((data['totalBookingAmount'] ?? data['bookingAmount'] ?? 0)
                as num) *
            100)
        .round();
  }

  int _ownerSharePaise(Map<String, dynamic> data) {
    final storedPaise = data['ownerSharePaise'] as num?;
    if (storedPaise != null) return storedPaise.toInt();
    return ((data['ownerShare'] as num? ?? 0) * 100).round();
  }

  int _settlementAmountPaise(Map<String, dynamic> data) {
    final storedPaise = data['amountPaise'] as num?;
    if (storedPaise != null) return storedPaise.toInt();
    return ((data['amount'] as num? ?? 0) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream:
            FirebaseFirestore.instance.collection('commissions').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
                child: Text('Unable to load commissions: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          final total = docs.fold<double>(
            0,
            (running, doc) =>
                running + _commissionPaise(doc.data()) / 100,
          );
          final pending = docs.fold<double>(
            0,
            (running, doc) {
              final data = doc.data();
              if (data['status'] == 'received') return running;
              return running +
                  (_commissionPaise(data) - _receivedPaise(data))
                          .clamp(0, _commissionPaise(data)) /
                      100;
            },
          );
          final received = docs.fold<double>(
            0,
            (running, doc) => running + _receivedPaise(doc.data()) / 100,
          );
          final filtered = docs.where((d) {
            final status = (d.data()['commissionStatus'] ??
                    d.data()['status'] ??
                    'pending')
                .toString();
            if (_filter == 'all') return true;
            return _filter == 'received'
                ? status == 'received'
                : status != 'received';
          }).toList();
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Platform Commission Management',
                style: TextStyle(
                  color: darkPurple,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Review submitted settlement details and verify the actual transfer before marking commission received.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 12, runSpacing: 12, children: [
                _card('Total Commission', _money(total),
                    Icons.account_balance_wallet_outlined),
                _card('Pending Commission', _money(pending),
                    Icons.schedule_rounded),
                _card('Received Commission', _money(received),
                    Icons.verified_rounded),
                _card('Number of Records', '${docs.length}',
                    Icons.numbers_rounded),
              ]),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'pending', label: Text('Pending')),
                  ButtonSegment(value: 'received', label: Text('Received')),
                ],
                selected: {_filter},
                onSelectionChanged: (values) =>
                    setState(() => _filter = values.first),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const Card(
                    child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('No commission records.'))))
              else
                ...filtered.map((doc) => _commissionTile(doc)),
            ],
          );
        },
      ),
    );
  }

  Widget _card(String title, String value, IconData icon) => SizedBox(
        width: 245,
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
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: darkPurple)),
                  ])),
            ]),
          ),
        ),
      );

  Widget _commissionTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text('Booking ${data['bookingId']}'),
        subtitle: Text(
          '${data['ownerName'] ?? data['ownerId'] ?? 'Owner'} • '
          '${data['hallName'] ?? 'Hall'} • '
          '${_money(_bookingAmountPaise(data) / 100)} • '
          'Owner share ${_money(_ownerSharePaise(data) / 100)} • '
          'Commission ${_money(_commissionPaise(data) / 100)}',
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Chip(label: Text('${data['commissionStatus'] ?? data['status']}')),
          const SizedBox(width: 8),
          TextButton(
              onPressed: () => _showDetails(doc), child: const Text('Details')),
        ]),
      ),
    );
  }

  Future<void> _showDetails(
      QueryDocumentSnapshot<Map<String, dynamic>> commission) async {
    final data = commission.data();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Commission Details'),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Booking ID: ${data['bookingId']}'),
                  Text('Owner: ${data['ownerName'] ?? data['ownerId'] ?? '-'}'),
                  Text('Hall: ${data['hallName'] ?? '-'}'),
                  Text(
                      'Customer: ${data['customerName'] ?? data['customerId'] ?? '-'}'),
                  Text(
                      'Booking Amount: ${_money(_bookingAmountPaise(data) / 100)}'),
                  Text(
                      'Owner Share (97%): ${_money(_ownerSharePaise(data) / 100)}'),
                  Text(
                      'Platform Commission Due (3%): ${_money(_commissionPaise(data) / 100)}'),
                  Text(
                      'Customer Payment Status: ${data['customerPaymentStatus'] ?? 'success'}'),
                  Text(
                      'Commission Status: ${data['commissionStatus'] ?? data['status'] ?? 'pending'}'),
                  if (data['verifiedBy'] != null)
                    Text('Verified by: ${data['verifiedBy']}'),
                  const Divider(),
                  const Text('Settlement submissions',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('settlements')
                        .where('commissionId', isEqualTo: commission.id)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Text(
                          'Unable to load settlement submissions: ${snapshot.error}',
                        );
                      }
                      final settlements = snapshot.data?.docs ?? [];
                      if (settlements.isEmpty) {
                        return const Text('No settlement submissions.');
                      }
                      return Column(
                          children: settlements.map((settlement) {
                        final s = settlement.data();
                        final pending = s['status'] == 'pending_verification';
                        return Card(
                            child: ListTile(
                          title: Text(
                            '${_money(_settlementAmountPaise(s) / 100)} • ${s['paymentMethod'] ?? '-'}',
                          ),
                          subtitle: Text(
                            'Sender: ${s['senderAccount'] ?? '-'}\n'
                            'Reference: ${s['transactionReference'] ?? '-'}\n'
                            'Submitted: ${_date(s['submittedAt'])}\n'
                            'Status: ${s['status'] ?? '-'}'
                            '${s['paymentNote'] == null ? '' : '\nNote: ${s['paymentNote']}'}'
                            '${s['rejectionReason'] == null ? '' : '\nReason: ${s['rejectionReason']}'}',
                          ),
                          isThreeLine: true,
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              if (pending) ...[
                                IconButton(
                                  tooltip: 'Verify and mark received',
                                  icon: const Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                  ),
                                  onPressed: () => _review(settlement.id, true),
                                ),
                                IconButton(
                                  tooltip: 'Reject',
                                  icon: const Icon(Icons.cancel,
                                      color: Colors.red),
                                  onPressed: () => _reject(settlement.id),
                                ),
                              ],
                            ],
                          ),
                        ));
                      }).toList());
                    },
                  ),
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }

  String _date(dynamic value) {
    final date = value is Timestamp ? value.toDate() : null;
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _review(String settlementId, bool approve) async {
    try {
      await _service.reviewSettlement(
          settlementId: settlementId, approve: approve);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                approve ? 'Settlement approved.' : 'Settlement rejected.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _reject(String settlementId) async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Reject Settlement'),
              content: TextField(
                  controller: controller,
                  decoration:
                      const InputDecoration(labelText: 'Rejection reason')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Reject')),
              ],
            ));
    if (result != true) {
      controller.dispose();
      return;
    }
    if (controller.text.trim().isEmpty) {
      controller.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a rejection reason.')),
        );
      }
      return;
    }
    try {
      await _service.reviewSettlement(
          settlementId: settlementId, approve: false, reason: controller.text);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      controller.dispose();
    }
  }
}
